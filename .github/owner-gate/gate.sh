#!/usr/bin/env bash
# Owner gate driver. Runs from main only, one run at a time (see owner-gate.yml).
#
# Every run re-checks EVERY open pull request to main, so a run that GitHub
# drops from the concurrency queue is covered by the next one. For each PR:
#   1. publish a NEW "Owner gate" check run, in progress, on the PR head, so a
#      pending result replaces any earlier success before verification;
#   2. fail if more than one open PR to main has the same head commit
#      (check runs belong to commits, not to PRs);
#   3. run verify.sh: success needs exit code 0 AND a final line "PASS: ...";
#   4. complete the check run with success or failure.
# If the open-PR list cannot be read completely, nothing is published and the
# run fails (an earlier result on an unchanged commit then still stands; see
# README.md). Check runs it could not complete are listed in $STATE_FILE for
# the always() cleanup step.
#
# Environment: REPOSITORY, POLICY_DIR, READ_TOKEN (GITHUB_TOKEN, read-only),
# CHECK_TOKEN (App token, checks:write), STATE_FILE, optional VERIFY (tests),
# optional MAX_PAGES (default 10, i.e. 1,000 open PRs).
set -uo pipefail
VERIFY="${VERIFY:-$POLICY_DIR/verify.sh}"
MAX_PAGES="${MAX_PAGES:-10}"
: > "$STATE_FILE"
read_api()  { GH_TOKEN="$READ_TOKEN"  gh api "$@"; }
check_api() { GH_TOKEN="$CHECK_TOKEN" gh api "$@"; }

# 1. Complete list of open PRs to main: "number head base" per line.
LIST="$(mktemp)"; trap 'rm -f "$LIST"' EXIT
page=1
while :; do
  if (( page > MAX_PAGES )); then
    echo "::error::more than $((MAX_PAGES * 100)) open pull requests; refusing to judge a partial list"; exit 1
  fi
  chunk="$(read_api "repos/${REPOSITORY}/pulls?state=open&base=main&per_page=100&page=${page}" \
           --jq '.[] | "\(.number) \(.head.sha) \(.base.ref)"')" \
    || { echo "::error::could not read page ${page} of open pull requests; nothing published"; exit 1; }
  [[ -z "$chunk" ]] && break
  printf '%s\n' "$chunk" >> "$LIST"
  (( $(printf '%s\n' "$chunk" | wc -l) < 100 )) && break
  page=$((page + 1))
done

overall=0
while read -r pr head base; do
  [[ -n "${pr:-}" ]] || continue
  if ! [[ "$pr" =~ ^[1-9][0-9]{0,8}$ && "$head" =~ ^[0-9a-f]{40}$ && "$base" == "main" ]]; then
    echo "::error::unexpected pull request entry"; overall=1; continue
  fi

  id="$(check_api -X POST "repos/${REPOSITORY}/check-runs" -f name="Owner gate" -f head_sha="$head" \
        -f status=in_progress -f "output[title]=Verifying owner authorization" \
        -f "output[summary]=PR #${pr}, head ${head}" --jq .id)"
  if ! [[ "$id" =~ ^[0-9]+$ ]]; then
    echo "::error::could not publish an in-progress check for ${head}; an earlier result on this commit, if any, still stands"
    overall=1; continue
  fi
  echo "$id" >> "$STATE_FILE"

  same="$(awk -v h="$head" '$2 == h' "$LIST" | wc -l)"
  if [[ "$same" -ne 1 ]]; then
    result="FAIL: ${same} open pull requests to main have head ${head}; close the duplicates and re-run"
    rc=1
  else
    out="$(REPOSITORY="$REPOSITORY" PR_NUMBER="$pr" HEAD_SHA="$head" POLICY_DIR="$POLICY_DIR" \
           bash "$VERIFY" 2>&1)"; rc=$?
    result="$(printf '%s\n' "$out" | tail -1 | tr -d '\r' | cut -c1-500)"
  fi
  if [[ $rc -eq 0 && "$result" == PASS:* ]]; then
    conclusion=success
  else
    conclusion=failure
    [[ "$result" == FAIL:* ]] || result="FAIL: verifier exit code ${rc}; output: ${result:-none}"
  fi
  echo "PR #${pr} ${head}: ${result}"

  if check_api -X PATCH "repos/${REPOSITORY}/check-runs/${id}" -f status=completed \
       -f conclusion="$conclusion" -f "output[title]=Owner authorization" \
       -f "output[summary]=${result}" >/dev/null; then
    sed -i "/^${id}\$/d" "$STATE_FILE"
  else
    echo "::error::could not complete check ${id}; it stays in progress, which blocks merging"
    overall=1
  fi
done < "$LIST"
exit "$overall"
