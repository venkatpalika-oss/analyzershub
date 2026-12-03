#!/usr/bin/env bash
# Regression tests for gate.sh and cleanup.sh (run: bash .github/owner-gate/tests/test-gate.sh).
# A fake `gh` simulates GitHub's check-run and pull-request APIs, including
# failures. GitHub's own behaviour (newest check wins, environment rules,
# ruleset source pinning) is NOT covered here: those are integration tests.
set -uo pipefail
G="$(cd "$(dirname "$0")/.." && pwd)"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT; mkdir "$T/bin"
cat > "$T/bin/gh" <<'GH'
#!/usr/bin/env bash
# fake gh: gh api [-X METHOD] PATH [-f k=v ...] [--jq EXPR]
shift; method=GET; path=""; conclusion=""; status=""; head=""
while [[ $# -gt 0 ]]; do case "$1" in
  -X) method=$2; shift 2;;
  -f) case "$2" in conclusion=*) conclusion=${2#*=};; status=*) status=${2#*=};; head_sha=*) head=${2#*=};; esac; shift 2;;
  --jq) shift 2;; *) path=$1; shift;; esac; done
echo "$method $path $status $conclusion $head tok=${GH_TOKEN}" >> "$CALLS"
case "$method $path" in
  "GET "*"pulls?"*) page=${path##*page=}; [[ "${FAIL_PAGE:-0}" == "$page" ]] && exit 1
     v="PAGE_$page"; [[ -n "${!v:-}" ]] && printf '%s\n' "${!v}" | tr ';' '\n'; exit 0 ;;
  "POST "*check-runs) [[ "${FAIL_POST:-}" == 1 ]] && exit 1; c=$(( $(cat "$ID") + 1 )); echo $c > "$ID"
     echo "$c $head in_progress" >> "$CHECKS"; echo $c ;;
  "PATCH "*check-runs/*) [[ "${FAIL_PATCH:-}" == 1 ]] && exit 1; id=${path##*/}
     h=$(awk -v i=$id '$1==i{print $2; exit}' "$CHECKS"); echo "$id $h $conclusion" >> "$CHECKS" ;;
  *) exit 1 ;;
esac
GH
chmod +x "$T/bin/gh"
# Verifier stub: prints VERIFY_OUT (default a PASS line) and exits VERIFY_RC (default 0).
printf '#!/usr/bin/env bash\necho "${VERIFY_OUT-PASS: ok}"\nexit "${VERIFY_RC:-0}"\n' > "$T/verify-stub.sh"
A=$(printf 'a%.0s' {1..40}); B=$(printf 'b%.0s' {1..40}); C=$(printf 'c%.0s' {1..40})
# State of a commit = newest check run on it (the GitHub behaviour this design relies on).
latest() { awk -v h="$1" '$2==h{last[$1]=$3} END{bn=0; best="none"; for (i in last) if (i+0>bn){bn=i+0; best=last[i]} print best}' "$T/checks"; }
reset() { : > "$T/calls"; : > "$T/checks"; echo 0 > "$T/id"; : > "$T/state"; }
seed_success() { local n=$(( $(cat "$T/id") + 1 )); echo "$n $1 success" >> "$T/checks"; echo $n > "$T/id"; }
run_gate() { env PATH="$T/bin:$PATH" CALLS="$T/calls" CHECKS="$T/checks" ID="$T/id" REPOSITORY=o/r POLICY_DIR="$G" \
  READ_TOKEN=read CHECK_TOKEN=app STATE_FILE="$T/state" VERIFY="$T/verify-stub.sh" "$@" bash "$G/gate.sh" >/dev/null 2>&1; echo $?; }
run_cleanup() { env PATH="$T/bin:$PATH" CALLS="$T/calls" CHECKS="$T/checks" ID="$T/id" REPOSITORY=o/r CHECK_TOKEN=app \
  STATE_FILE="$T/state" "$@" bash "$G/cleanup.sh" >/dev/null 2>&1; echo $?; }
BAD=0
row() { printf '%-64s want %-12s got %-12s %s\n' "$1" "$2" "$3" "$([ "$2" = "$3" ] && echo ok || echo MISMATCH)"; [ "$2" = "$3" ] || BAD=1; }
one="4 $A main"

reset; rc=$(run_gate PAGE_1="$one"); row "G1 valid authorization" success "$(latest $A)"; row "G1b job exit code" 0 "$rc"
reset; rc=$(run_gate PAGE_1="$one" VERIFY_OUT="FAIL: no tag" VERIFY_RC=1); row "G2 unauthorized PR: check fails, job itself succeeds" "failure/0" "$(latest $A)/$rc"
reset; seed_success $A; rc=$(run_gate PAGE_1="$one" VERIFY_OUT="FAIL: no authorization tag" VERIFY_RC=1); row "G3 earlier success, tag deleted, re-run" failure "$(latest $A)"
reset; seed_success $A; rc=$(run_gate PAGE_1="$one" VERIFY_OUT="FAIL: signature not from an allowed key" VERIFY_RC=1); row "G4 earlier success, tag replaced, re-run" failure "$(latest $A)"
reset; seed_success $A; rc=$(run_gate PAGE_1="$one" VERIFY_OUT="FAIL: key revoked" VERIFY_RC=1); row "G5 earlier success, signing key revoked, re-run" failure "$(latest $A)"
reset; seed_success $A; rc=$(run_gate PAGE_1="$one" VERIFY_OUT=""); row "G6 verifier prints nothing (exit 0)" failure "$(latest $A)"
reset; rc=$(run_gate PAGE_1="$one" VERIFY_OUT="PASS: forged" VERIFY_RC=1); row "G7 verifier prints PASS but exits 1" failure "$(latest $A)"
reset; rc=$(run_gate PAGE_1="$one" VERIFY_OUT="FAIL: x" VERIFY_RC=0); row "G8 verifier exits 0 but prints FAIL" failure "$(latest $A)"
reset; rc=$(run_gate PAGE_1="$one" VERIFY_OUT="ok" VERIFY_RC=0); row "G9 verifier exits 0 without a PASS line" failure "$(latest $A)"
reset; seed_success $A; rc=$(run_gate PAGE_1="$one" FAIL_PATCH=1); row "G10 earlier success, completing the check fails" in_progress "$(latest $A)"; row "G10b job exit code" 1 "$rc"
  rc2=$(run_cleanup); row "G10c cleanup then marks it failed" failure "$(latest $A)"
reset; seed_success $A; rc=$(run_gate PAGE_1="$one" FAIL_PATCH=1); rc2=$(run_cleanup FAIL_PATCH=1); row "G11 completion and cleanup both fail (stays blocking)" in_progress "$(latest $A)"
reset; seed_success $A; echo "2 $A in_progress" >> "$T/checks"; echo 2 > "$T/id"; echo 2 > "$T/state"
  rc2=$(run_cleanup); row "G12 run cancelled after in-progress check; cleanup" failure "$(latest $A)"
reset; seed_success $A; rc=$(run_gate PAGE_1="$one" FAIL_POST=1); row "G13 earlier success; check API or App token unusable (KNOWN GAP)" success "$(latest $A)"; row "G13b job reports error" 1 "$rc"
reset; seed_success $A; rc=$(run_gate PAGE_1="$one" FAIL_PAGE=1); row "G14 earlier success; PR list unreadable (KNOWN GAP)" success "$(latest $A)"; row "G14b job reports error" 1 "$rc"
reset; seed_success $A; rc=$(run_gate PAGE_1="4 $A main;5 $A main"); row "G15 PR 5 opened with the same head as authorized PR 4" failure "$(latest $A)"
p1=$(for i in $(seq 1 100); do printf '%d %s main;' $((i+10)) "$(printf '%040x' $i)"; done)
reset; rc=$(run_gate PAGE_1="${p1%;}" PAGE_2="4 $A main;5 $A main"); row "G16 duplicate heads found across pages (page 2)" failure "$(latest $A)"
reset; seed_success $A; rc=$(run_gate PAGE_1="${p1%;}" PAGE_2="$one" FAIL_PAGE=2); row "G17 page 2 unreadable: nothing published, job errors" "success/1" "$(latest $A)/$rc"
  row "G17b ...no check published for page-1 PRs either" 0 "$(grep -c '^POST' "$T/calls")"
reset; rc=$(run_gate PAGE_1="${p1%;}" PAGE_2="${p1%;}" MAX_PAGES=1); row "G18 more PRs than the page cap: refuses, publishes nothing" "1/0" "$rc/$(grep -c '^POST' "$T/calls")"
reset; rc=$(run_gate PAGE_1="4 $A main;6 $B main" VERIFY_OUT="FAIL: key revoked" VERIFY_RC=1); row "G19 sweep re-checks every open PR (PR 4)" failure "$(latest $A)"; row "G19b ...and PR 6" failure "$(latest $B)"
reset; rc=$(run_gate PAGE_1="4;rm $C main"); row "G20 malformed PR entry rejected, nothing posted" "1/none" "$rc/$(latest $C)"
reset; rc=$(run_gate PAGE_1="4 $A develop"); row "G21 PR not targeting main is not judged" "1/none" "$rc/$(latest $A)"
reset; rc=$(run_gate PAGE_1="$one"); row "G22 check writes use only the App token" "tok=app " "$(awk '$1=="POST"||$1=="PATCH"{print $NF}' "$T/calls" | sort -u | tr '\n' ' ')"
  row "G22b reads use only the read-only token" "tok=read " "$(awk '$1=="GET"{print $NF}' "$T/calls" | sort -u | tr '\n' ' ')"
echo; [ $BAD = 0 ] && echo "ALL PASS" || echo "FAILURES"
exit $BAD
