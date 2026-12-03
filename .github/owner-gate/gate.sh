#!/usr/bin/env bash
# Owner gate driver (PROPOSAL, AH-G1R5). Runs from main only.
#
# For each pull request it:
#   1. publishes a NEW "Owner gate" check run in_progress on the PR head, so a
#      pending result replaces any earlier success before verification starts;
#   2. refuses if more than one open PR to main has the same head commit
#      (check runs belong to commits, not PRs);
#   3. runs verify.sh;
#   4. completes the check run with success or failure.
# Check runs it could not complete are listed in $STATE_FILE so the
# workflow's always() cleanup step can mark them failed.
#
# Environment: REPOSITORY, PR_LIST (numbers) or MODE=all-open, POLICY_DIR,
# READ_TOKEN (GITHUB_TOKEN, read-only), CHECK_TOKEN (App token, checks:write),
# STATE_FILE, optional VERIFY (path to verifier, for tests).
set -uo pipefail
VERIFY="${VERIFY:-$POLICY_DIR/verify.sh}"
: > "$STATE_FILE"
read_api()  { GH_TOKEN="$READ_TOKEN"  gh api "$@"; }
check_api() { GH_TOKEN="$CHECK_TOKEN" gh api "$@"; }
overall=0

if [[ "${MODE:-}" == "all-open" ]]; then
  PR_LIST="$(read_api "repos/${REPOSITORY}/pulls?state=open&base=main&per_page=100" --jq '.[].number')" \
    || { echo "::error::could not list open pull requests"; exit 1; }
fi

for pr in ${PR_LIST:-}; do
  [[ "$pr" =~ ^[1-9][0-9]{0,8}$ ]] || { echo "::error::bad PR number"; overall=1; continue; }
  info="$(read_api "repos/${REPOSITORY}/pulls/${pr}" --jq '[.head.sha, .base.ref, .state] | @tsv')" \
    || { echo "::error::could not read PR #${pr}"; overall=1; continue; }
  read -r head base state <<<"$info"
  [[ "$head" =~ ^[0-9a-f]{40}$ ]] || { echo "::error::bad head for PR #${pr}"; overall=1; continue; }

  id="$(check_api -X POST "repos/${REPOSITORY}/check-runs" -f name="Owner gate" -f head_sha="$head" \
        -f status=in_progress -f "output[title]=Verifying owner authorization" \
        -f "output[summary]=PR #${pr}, head ${head}" --jq .id)" \
    || { echo "::error::could not publish an in-progress check for ${head}; an earlier result for this commit, if any, still stands"; overall=1; continue; }
  echo "$id" >> "$STATE_FILE"

  if [[ "$base" != "main" || "$state" != "open" ]]; then
    result="FAIL: PR #${pr} is not open against main"
  else
    same="$(read_api "repos/${REPOSITORY}/pulls?state=open&base=main&per_page=100" \
            --jq "[.[] | select(.head.sha == \"${head}\")] | length")" || same="unknown"
    if [[ "$same" != "1" ]]; then
      result="FAIL: ${same} open pull requests to main have head ${head}; close the duplicates and re-run"
    else
      result="$(REPOSITORY="$REPOSITORY" PR_NUMBER="$pr" HEAD_SHA="$head" POLICY_DIR="$POLICY_DIR" \
                bash "$VERIFY" 2>&1 | tail -1 | tr -d '\r' | cut -c1-500)"
    fi
  fi
  case "$result" in PASS:*) conclusion=success ;; *) conclusion=failure; overall=1 ;; esac
  echo "PR #${pr} ${head}: ${result}"

  if check_api -X PATCH "repos/${REPOSITORY}/check-runs/${id}" -f status=completed \
       -f conclusion="$conclusion" -f "output[title]=Owner authorization" \
       -f "output[summary]=${result}" >/dev/null; then
    sed -i "/^${id}\$/d" "$STATE_FILE"
  else
    echo "::error::could not complete check ${id}; it stays in progress, which blocks merging"
    overall=1
  fi
done
exit "$overall"
