#!/usr/bin/env bash
# Owner gate verifier (PROPOSAL, AH-G1R4). Runs from the trusted base branch.
# Never checks out or executes pull request code: it fetches one tag object
# (and the commit it names) into an empty repository and verifies it.
#
# Inputs (environment):
#   REPOSITORY  owner/name, from the trusted event context
#   PR_NUMBER   pull request number
#   HEAD_SHA    the PR head commit to authorize (40 hex)
#   REMOTE_URL  where to fetch the tag from (default: https://github.com/$REPOSITORY.git)
#   POLICY_DIR  directory holding allowed_signers and revoked_keys (from main)
# Exit 0 only when every check passes; any other outcome exits non-zero.
set -euo pipefail

fail() { echo "FAIL: $*"; exit 1; }

[[ "${REPOSITORY:-}" =~ ^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$ ]] || fail "bad repository"
[[ "${PR_NUMBER:-}" =~ ^[1-9][0-9]{0,8}$ ]] || fail "bad pull request number"
[[ "${HEAD_SHA:-}" =~ ^[0-9a-f]{40}$ ]] || fail "bad head SHA"
SIGNERS="${POLICY_DIR:?}/allowed_signers"
REVOKED="${POLICY_DIR}/revoked_keys"
[[ -s "$SIGNERS" ]] || fail "no allowed_signers on the base branch"
[[ -f "$REVOKED" ]] || fail "no revoked_keys file on the base branch"
REMOTE_URL="${REMOTE_URL:-https://github.com/${REPOSITORY}.git}"

TAG="owner-authorize/pr-${PR_NUMBER}/${HEAD_SHA}"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
git init -q "$WORK"
cd "$WORK"
git fetch -q --no-tags "$REMOTE_URL" "+refs/tags/${TAG}:refs/tags/${TAG}" 2>/dev/null \
  || fail "no authorization tag ${TAG}"

[[ "$(git cat-file -t "refs/tags/${TAG}")" == "tag" ]] || fail "${TAG} is not an annotated tag"
TARGET="$(git rev-parse "refs/tags/${TAG}^{commit}")"
[[ "$TARGET" == "$HEAD_SHA" ]] || fail "${TAG} points at ${TARGET}, not ${HEAD_SHA}"

# The signed message must name this repository, PR and head exactly.
EXPECTED="$(printf 'analyzershub-owner-authorization v1\nrepository: %s\npull-request: %s\nhead: %s' \
  "$REPOSITORY" "$PR_NUMBER" "$HEAD_SHA")"
MESSAGE="$(git cat-file tag "refs/tags/${TAG}" | sed -n '/^$/,$p' | sed '1d' \
  | sed '/^-----BEGIN SSH SIGNATURE-----$/,$d' | sed -e 's/\r$//' -e :a -e '/^\n*$/{$d;N;ba' -e '}')"
[[ "$MESSAGE" == "$EXPECTED" ]] || fail "signed message does not name ${REPOSITORY} PR #${PR_NUMBER} head ${HEAD_SHA}"

git -c gpg.format=ssh -c gpg.ssh.program=ssh-keygen \
    -c gpg.ssh.allowedSignersFile="$SIGNERS" -c gpg.ssh.revocationFile="$REVOKED" \
    verify-tag "refs/tags/${TAG}" >/dev/null 2>&1 \
  || fail "signature on ${TAG} is not from an allowed, unrevoked owner key"

echo "PASS: ${REPOSITORY} PR #${PR_NUMBER} head ${HEAD_SHA} is authorized by a signed owner tag"
