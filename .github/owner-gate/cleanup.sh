#!/usr/bin/env bash
# Marks every check run this job left in progress as failed (always() step).
# If this also fails, those checks stay "in progress", which still blocks merging.
set -uo pipefail
[[ -s "${STATE_FILE:-}" ]] || exit 0
rc=0
while read -r id; do
  [[ "$id" =~ ^[0-9]+$ ]] || continue
  GH_TOKEN="$CHECK_TOKEN" gh api -X PATCH "repos/${REPOSITORY}/check-runs/${id}" -f status=completed \
    -f conclusion=failure -f "output[title]=Owner authorization" \
    -f "output[summary]=Verification did not finish (cancelled or errored). Re-run the gate." >/dev/null \
    || { echo "::error::check ${id} left in progress"; rc=1; }
done < "$STATE_FILE"
exit $rc
