# GitHub Issues

Use `gh` from this checkout to manage issues and specs in `tonyjunkes/stubble`.
Before creating the first issue in a session, run `gh repo view --json nameWithOwner`.
If the target differs, confirm it with the user before filing.

## Common operations

- Publish a spec or ticket with `gh issue create --title "..." --body "..."`.
  Use `--body-file <path>` for multiline text.
- Fetch a ticket with `gh issue view <n> --json number,title,body,labels,comments`.
- List open issues with `gh issue list --state open`. Filter with `--label` as needed.
- Change labels with `gh issue edit <n> --add-label "..." --remove-label "..."`.
  See `docs/agents/triage-labels.md` for the mapping.
- Post the reason with `gh issue comment <n> --body "..."` before closing
  with `gh issue close <n>`.

## Sub-issues and blockers

- Create a child with `gh issue create --parent <parent>` or link an existing
  issue with `gh issue edit <parent> --add-sub-issue <child>`.
- Record dependencies with `gh issue create --blocked-by <n>,<n>` or
  `gh issue edit <child> --add-blocked-by <blocker>`.
- Count open blockers with `gh api repos/tonyjunkes/stubble/issues/<n> --jq .issue_dependencies_summary.blocked_by`.
  Work can start once all blockers are closed.
- If native links are unavailable, put `Part of #<parent>` or
  `Blocked by: #<n>, #<n>` at the top of the child body as applicable.
  Check the linked issues for open blockers.

## Pull requests as a triage surface

**PRs as a request surface: no.**

Leave external pull requests out of the triage queue.
Set the flag to `yes` to triage them using the same labels and states as issues.

## Wayfinding

- Use one `wayfinder:map` issue for notes, decisions so far, and open questions.
- Link child issues in map order. Label each `wayfinder:research`,
  `wayfinder:prototype`, `wayfinder:grilling`, or `wayfinder:task`.
  If sub-issues are unavailable, use a task list in the map.
- Pick the first open, unassigned child with no open blockers.
  Claim it with `gh issue edit <n> --add-assignee "@me"` before other writes.
- Comment with the answer, close the child, and add a summary and link
  under `## Decisions so far` in the map.
