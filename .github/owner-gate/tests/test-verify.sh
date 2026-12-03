#!/usr/bin/env bash
# Regression tests for verify.sh (run: bash .github/owner-gate/tests/test-verify.sh).
# Local acceptance harness for verify.sh. Uses throwaway keys created in a
# temporary folder; never uses the owner's real key.
set -uo pipefail
HERE="$(cd "$(dirname "$0")/.." && pwd)"; VERIFY="$HERE/verify.sh"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT; cd "$T"
ssh-keygen -q -t ed25519 -N "" -C owner -f owner; ssh-keygen -q -t ed25519 -N "" -C other -f other
mkdir policy; cp "$HERE/revoked_keys" policy/
{ cat "$HERE/allowed_signers"; echo "owner namespaces=\"git\" $(cut -d' ' -f1,2 owner.pub)"; } > policy/allowed_signers
git init -q --bare remote.git; git init -q work; cd work
git config user.name t; git config user.email t@example.test; git config commit.gpgsign false; git config tag.gpgsign false
git commit -q --allow-empty -m A; A=$(git rev-parse HEAD); git commit -q --allow-empty -m B; B=$(git rev-parse HEAD)
git push -q ../remote.git HEAD:refs/heads/main 2>/dev/null
REPO=venkatpalika-oss/analyzershub
msg() { printf 'analyzershub-owner-authorization v1\nrepository: %s\npull-request: %s\nhead: %s\n' "$1" "$2" "$3"; }
mk() { # mk <key|none|light> <tag-pr> <tag-sha> <target> <msg-repo> <msg-pr> <msg-sha>
  local tag="owner-authorize/pr-$2/$3"; git tag -d "$tag" >/dev/null 2>&1; git push -q ../remote.git ":refs/tags/$tag" 2>/dev/null
  case $1 in
    light) git tag "$tag" "$4" ;;
    none) msg "$5" "$6" "$7" | git tag -a -F - "$tag" "$4" ;;
    *) msg "$5" "$6" "$7" | git -c gpg.format=ssh -c gpg.ssh.program=ssh-keygen -c user.signingkey="$T/$1" tag -s -F - "$tag" "$4" ;;
  esac
  git push -q -f ../remote.git "refs/tags/$tag" 2>/dev/null; }
run() { REPOSITORY=$REPO PR_NUMBER=$1 HEAD_SHA=$2 REMOTE_URL="${R_URL:-$T/remote.git}" POLICY_DIR="${3:-$T/policy}" bash "$VERIFY" 2>&1 | tail -1; }
check() { local want=$1 name=$2; shift 2; local out; out=$(run "$@"); local got=${out%%:*}
  printf '%-4s %-4s %-46s %-8s %s\n' "$want" "$got" "$name" "$([ "$want" = "$got" ] && echo ok || echo MISMATCH)" "${out#*: }"; [ "$want" = "$got" ] || BAD=1; }
BAD=0
echo "want got  case                                                       result"
check FAIL "1 No authorization" 4 $A
mk none 4 $A $A $REPO 4 $A;            check FAIL "2 Unsigned annotated tag" 4 $A
mk light 4 $A $A;                      check FAIL "2b Lightweight tag" 4 $A
mk other 4 $A $A $REPO 4 $A;           check FAIL "3 Signed with a different key" 4 $A
mk owner 4 $A $A other/repo 4 $A;      check FAIL "4a Message names another repository" 4 $A
mk owner 4 $A $A $REPO 5 $A;           check FAIL "4b Message names another PR" 4 $A
mk owner 5 $A $A $REPO 5 $A;           check FAIL "4c Valid tag for PR 5 used for PR 4" 4 $A
mk owner 4 $A $B $REPO 4 $A;           check FAIL "5a Tag named for A but points at B" 4 $A
mk owner 4 $A $A $REPO 4 $B;           check FAIL "5b Message names commit B" 4 $A
mk owner 4 $A $A $REPO 4 $A;           check PASS "6 Valid owner signature for exact head" 4 $A
                                       check FAIL "7 New commit B after authorizing A" 4 $B
mk other 4 $A $A $REPO 4 $A;           check FAIL "8 Valid tag replaced by one signed with another key" 4 $A
mk owner 4 $A $A $REPO 4 $A;           check PASS "8b Owner re-signs the same head" 4 $A
cp -r "$T/policy" "$T/policy-revoked"; cut -d' ' -f1,2 "$T/owner.pub" >> "$T/policy-revoked/revoked_keys"
                                       check FAIL "9a Owner key revoked" 4 $A "$T/policy-revoked"
git tag -d "owner-authorize/pr-4/$A" >/dev/null; git push -q ../remote.git ":refs/tags/owner-authorize/pr-4/$A" 2>/dev/null
                                       check FAIL "9b Authorization tag deleted" 4 $A
mk owner 4 $A $A $REPO 4 $A;           R_URL="$T/missing.git" check FAIL "10a Valid tag but repository unreachable" 4 $A
mkdir "$T/empty";                      check FAIL "10b No signer policy on base branch" 4 $A "$T/empty"
                                       check FAIL "10c Malformed head SHA" 4 "${A:0:39}Z"
exit $BAD
