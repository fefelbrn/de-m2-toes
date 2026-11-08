#!/usr/bin/env bash
# Turn roadmap.md into milestones, issues and a GitHub Project with dates.
# Usage: scripts/push_roadmap.sh            -> prints what it would do
#        scripts/push_roadmap.sh --apply    -> does it (run from the repo root)
set -euo pipefail

FILE="docs/roadmap.md"
APPLY="${1:-}"
REPO="fefelbrn/de-m2-toes"
OWNER="${REPO%%/*}"  # "@me" is refused by `gh project link`
TITLE="Albert's Marketplace platform"
ALWAYS="fefelbrn"  # assigned to every issue, on top of the Who column

run() { if [[ "$APPLY" == "--apply" ]]; then "$@"; else echo "[dry-run] $*"; fi; }
trim() { sed -E 's/^ +| +$//g'; }

# Rows of a markdown table under a given "## Section" heading, header and separator skipped.
rows() { awk -v s="## $1" '$0==s{on=1;next} /^## /{on=0} on && /^\|/ && !/^\|---/' "$FILE" | tail -n +2; }

# Everything below skips what already exists, so a failed run can be started again.

# 1. Milestones
MILESTONES=$(gh api "repos/$REPO/milestones?state=all&per_page=100" -q '.[].title')
while IFS='|' read -r _ name due _; do
  name=$(trim <<<"$name"); due=$(trim <<<"$due")
  grep -qxF "$name" <<<"$MILESTONES" && continue
  run gh api "repos/$REPO/milestones" -f title="$name" -f due_on="${due}T23:59:59Z" --silent
done < <(rows Milestones)

# 2. The project, its date fields, and its link to the repo
if [[ "$APPLY" == "--apply" ]]; then
  NUM=$(gh project list --owner "$OWNER" --format json -q ".projects[] | select(.title==\"$TITLE\") | .number" | head -1)
  [[ -z "$NUM" ]] && NUM=$(gh project create --owner "$OWNER" --title "$TITLE" --format json -q .number)
  PID=$(gh project view "$NUM" --owner "$OWNER" --format json -q .id)
  FIELDS=$(gh project field-list "$NUM" --owner "$OWNER" --format json)
  for f in "Start date" "Target date"; do
    jq -e --arg n "$f" '.fields[] | select(.name==$n)' <<<"$FIELDS" >/dev/null \
      || gh project field-create "$NUM" --owner "$OWNER" --name "$f" --data-type DATE >/dev/null
  done
  gh project link "$NUM" --owner "$OWNER" --repo "$REPO" >/dev/null || echo "warn: link failed (already linked?)"
  FIELDS=$(gh project field-list "$NUM" --owner "$OWNER" --format json)
  fid() { jq -r --arg n "$1" '.fields[] | select(.name==$n) | .id' <<<"$FIELDS"; }
  oid() { jq -r --arg o "$1" '.fields[] | select(.name=="Status") | .options[] | select(.name==$o) | .id' <<<"$FIELDS"; }
  F_START=$(fid "Start date"); F_TARGET=$(fid "Target date"); F_STATUS=$(fid "Status")
else
  NUM="N"; echo "[dry-run] create project \"$TITLE\", fields Start date / Target date, link to $REPO"
fi

# 3. One issue per row, added to the project with its dates and status
ISSUES=$(gh issue list -R "$REPO" --state all --limit 500 --json title -q '.[].title')
while IFS='|' read -r _ n task ms who start target status _; do
  task="$(trim <<<"$n") $(trim <<<"$task")"; ms=$(trim <<<"$ms"); who=$(trim <<<"$who")  # title starts with the ID, e.g. "3.1 …"
  start=$(trim <<<"$start"); target=$(trim <<<"$target"); status=$(trim <<<"$status")
  body="Planned from $start to $target. Close it from the PR that does it: \`Closes #<this number>\`."
  grep -qxF "$task" <<<"$ISSUES" && { echo "skip (exists)  $task"; continue; }

  if [[ "$APPLY" != "--apply" ]]; then
    echo "[dry-run] issue \"$task\" | $ms | ${who} | $start → $target | $status"; continue
  fi

  URL=$(gh issue create -R "$REPO" --title "$task" --milestone "$ms" --body "$body")
  # One call per person, so a pending invitation does not block the others.
  for h in ${ALWAYS} ${who//,/ }; do
    [[ "$h" == "?" ]] && continue
    gh issue edit "$URL" --add-assignee "$h" >/dev/null || echo "warn: could not assign $h on $URL"
  done
  [[ "$status" == "Done" ]] && gh issue close "$URL" >/dev/null

  ITEM=$(gh project item-add "$NUM" --owner "$OWNER" --url "$URL" --format json -q .id)
  gh project item-edit --id "$ITEM" --project-id "$PID" --field-id "$F_START" --date "$start" >/dev/null
  gh project item-edit --id "$ITEM" --project-id "$PID" --field-id "$F_TARGET" --date "$target" >/dev/null
  gh project item-edit --id "$ITEM" --project-id "$PID" --field-id "$F_STATUS" --single-select-option-id "$(oid "$status")" >/dev/null
  echo "ok  $URL  $task"
done < <(rows Issues)
