#!/bin/bash
# Cancels Swift runs that a newer run, or a merge, has made pointless.
#
# The Swift workflow queues every run behind one macOS group, so a run for a
# commit that has since been replaced still waits its turn and delays the
# runs that matter. What is cancelled depends on the event:
#
#   pull_request synchronize  the PR's unfinished runs for older commits
#   pull_request closed       all of the PR's unfinished runs: a merge is
#                             validated by the run its push to the default
#                             branch starts
#   push                      queued runs of older commits on that branch; the
#                             run in progress is left to finish and save its
#                             caches
#
# A run is cancelled for a newer one only when that newer one exists. A push
# that touches no path the Swift workflow watches starts no run, and cancelling
# the run of an earlier commit then would leave the branch unvalidated.
#
# Environment: GH_REPO, EVENT, ACTION, SHA, BRANCH (push), PR (pull_request).
# DRY_RUN=1 prints what would be cancelled.

set -euo pipefail

workflow=swift.yml
event=${EVENT:?}

# Every unfinished run of an event, as one JSON array.
unfinished() {
    local status
    for status in queued in_progress waiting pending requested; do
        gh api "repos/$GH_REPO/actions/workflows/$workflow/runs?event=$1&status=$status&per_page=100" \
            --jq '.workflow_runs[]'
    done | jq -s '.'
}

# When the run for this commit was created. The run starts with the push, but
# not necessarily before this job does.
newer_run_created_at() {
    local created
    for _ in 1 2 3 4 5 6; do
        created=$(gh api "repos/$GH_REPO/actions/workflows/$workflow/runs?event=$1&head_sha=$SHA" \
            --jq '.workflow_runs[0].created_at // empty')
        if [ -n "$created" ]; then
            echo "$created"
            return 0
        fi
        sleep 5
    done
    return 1
}

cancel() {
    local id
    while read -r id; do
        [ -n "$id" ] || continue
        if [ "${DRY_RUN:-0}" = 1 ]; then
            echo "would cancel $id"
        else
            echo "cancelling $id"
            gh run cancel "$id"
        fi
    done
}

case "$event:${ACTION:-}" in
    pull_request:synchronize)
        newer_run_created_at pull_request > /dev/null || {
            echo "No run for $SHA: nothing supersedes the older ones."
            exit 0
        }
        unfinished pull_request | jq -r --argjson pr "${PR:?}" --arg sha "$SHA" '
            .[]
            | select(any(.pull_requests[]; .number == $pr) and .head_sha != $sha)
            | .id' | cancel
        ;;
    pull_request:closed)
        unfinished pull_request | jq -r --argjson pr "${PR:?}" '
            .[]
            | select(any(.pull_requests[]; .number == $pr))
            | .id' | cancel
        ;;
    push:*)
        created=$(newer_run_created_at push) || {
            echo "No run for $SHA: nothing supersedes the older ones."
            exit 0
        }
        unfinished push | jq -r --arg branch "${BRANCH:?}" --arg sha "$SHA" --arg created "$created" '
            .[]
            | select(
                .head_branch == $branch
                and .head_sha != $sha
                and .status != "in_progress"
                and .created_at < $created)
            | .id' | cancel
        ;;
    *)
        echo "Nothing to cancel for $event ${ACTION:-}."
        ;;
esac
