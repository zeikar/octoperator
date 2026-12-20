---
name: plan-epic
description: This skill should be used when the user asks to "plan an epic", "break this down into issues", "decompose this into issues", "create an epic for X", "turn this request into a backlog", or invokes /octoperator:plan-epic. Decomposes a large natural-language request into a GitHub epic issue plus linked child issues, milestone, labels, and project board items.
argument-hint: <request describing the body of work> [--dry-run]
allowed-tools: Bash(gh:*), Bash(git:*), Bash(bash:*), Read, Task
---

# Plan Epic

Turn a large request into a structured, traceable GitHub epic: one `epic`-labeled issue with child
issues attached as native sub-issues, all on the project board. Follow the shared conventions in the
`github-conventions` skill — read `${CLAUDE_PLUGIN_ROOT}/skills/github-conventions/references/conventions.md`
and `${CLAUDE_PLUGIN_ROOT}/skills/github-conventions/references/gh-cli-cookbook.md` for the rules and
exact commands. Octoperator is autonomous: execute the creation immediately unless
`--dry-run` is passed, then echo every artifact with its URL.

## Steps

1. **Load settings.** Read `.claude/octoperator.local.md` for `repo`, `project_owner`,
   `project_number`, `milestone`, `reviewers`, and `statuses.todo` (default `Todo`). If absent, resolve the repo
   from `gh api 'repos/{owner}/{repo}' --jq .full_name` and warn that no project board is configured
   (skip board steps in that case). See `github-conventions/references/settings.md`. When a milestone is set
   (or the request names one), resolve its number once, as the REST API takes (cookbook → Resolve
   a milestone's number); no number printed → stop and report the milestone as not found.

2. **Decompose.** Dispatch the `issue-planner` agent (Task tool) with the request and the repo context.
   It returns a structured plan: the epic (title, summary, the original request verbatim) and a list of
   child issues, each with title, body, type label, priority, acceptance criteria, and dependencies.
   Review the plan for obvious gaps before acting.

3. **Dry-run gate.** If the argument contains `--dry-run` (or the user said "dry run"), print the
   proposed epic and child issues and the `gh` commands that would create them, then stop. Do not write.

4. **Ensure labels.** Make sure `epic` and every type/priority label the plan uses exist, in one
   call that creates the missing ones and leaves the rest alone (cookbook → Ensure labels):
   `bash ${CLAUDE_PLUGIN_ROOT}/scripts/octo-labels.sh --repo <repo> epic <every label the plan uses>`.

5. **Create the epic issue.** One REST call (cookbook → Create an issue; the title single-quoted
   and the body on stdin, by its REST rules) with the `epic` label + priority, the milestone's
   number, and a body containing: the original request, a short summary, acceptance criteria, and
   a `## Children` heading with no list items under it. Never pre-fill it with planned children: the
   only lines ever added there are step 7's `- [ ] #<child#>` fallback lines, since an item that
   doesn't start with `#N` keeps the epic from being closed. It prints the epic's number and URL:
   ```bash
   gh api repos/<repo>/issues -f title='<title>' \
     -f 'labels[]=epic' -f 'labels[]=<priority>' [-F milestone=<number>] -F body=@- \
     --jq '"\(.number) \(.html_url)"' <<'OCTO_BODY_EOF'
   <body, verbatim>
   OCTO_BODY_EOF
   ```

6. **Create each child issue.** For each child, the same call with its type+priority labels and the
   milestone; the body opens with `Part of #<epic>`, then, when the plan gives the child
   dependencies (`child <ordinal>`), a `Depends on #<n>[, #<m>…]` line naming those children by
   their created issue numbers — never the ordinals themselves, then context + acceptance criteria.
   Create the children in dependency order so every dependency already has a number (the planner
   orders them that way; reorder if it didn't). Autopilot and `implement` wait on that line
   (conventions → Epic model → Dependencies), so independent children build in parallel and
   dependent ones in a later cycle. Capture each number/URL.

7. **Link children to the epic.** For each child run
   `bash ${CLAUDE_PLUGIN_ROOT}/scripts/octo-subissue.sh --repo <repo> --parent <epic#> --child <child#>`.
   If it exits non-zero, note the error it printed (e.g. the child already has a parent) for the
   report, then fall back: append `- [ ] #<child#>` to the epic body's `## Children` checklist.
   REST replaces the whole body, so read it, then write it back with the line added at the end
   of that section and nothing else changed:
   ```bash
   gh api repos/<repo>/issues/<epic#> --jq .body
   gh api -X PATCH repos/<repo>/issues/<epic#> -F body=@- <<'OCTO_BODY_EOF'
   <that body, with the line added>
   OCTO_BODY_EOF
   ```

8. **Add to the board.** If a project is configured, add the epic and every child with
   `bash ${CLAUDE_PLUGIN_ROOT}/scripts/octo-project-status.sh --owner <project_owner> --project <number> --url <url> --status "<statuses.todo>"`.
   A board failure skips that step and never stops the skill. On exit 3
   (`skipped: projects unavailable here`, where GraphQL is refused, as in a Claude Code cloud
   session) make no more board calls and warn once.

9. **Report.** Print the epic and the child tree with all URLs, note any sub-issue fallbacks used
   (with their error), and surface any link that could not be established.

## Notes

- Keep child issues small and independently shippable; prefer 3–8 children. If the request is actually
  a single unit of work, suggest `/octoperator:issue` instead.
- Never invent a milestone — use the configured one or one the request names explicitly.
- On any `gh` failure, stop and report which step failed and what was already created (for traceability).
