# Octoperator Conventions (full reference)

The canonical definition of how Octoperator structures work on GitHub. Action skills follow these
rules so that every artifact is consistent and traceable.

## Label taxonomy

Octoperator expects these labels to exist in the repo. The `issue`/`plan-epic` flows create any
that are missing (see the cookbook's "ensure labels" recipe).

### Type labels (exactly one per issue)

| Label     | Meaning                                   |
|-----------|-------------------------------------------|
| `epic`    | A large body of work decomposed into children |
| `feature` | New user-facing capability                |
| `bug`     | Defect in existing behavior               |
| `chore`   | Maintenance, tooling, refactor, deps      |
| `docs`    | Documentation only                        |

Colours and descriptions of every label: the cookbook's "Ensure labels exist" table, which
`scripts/octo-labels.sh` and `scripts/test/rest.sh` use.

### Priority labels (exactly one per issue; default `p2`)

| Label | Meaning   |
|-------|-----------|
| `p0`  | Critical / drop-everything |
| `p1`  | High      |
| `p2`  | Normal (default) |
| `p3`  | Low / someday |

### Status labels (optional, mirror the board)

The Projects v2 board is the primary status surface. Status labels (`status:blocked`) are only added
when an issue must signal state without a project (e.g. repos without a project configured).

### Workflow labels (autopilot / research)

| Label | Meaning |
|-------|---------|
| `ready` | Blessed for automated build. `autopilot --mode semi` builds **only** `ready` issues. A human (or `autopilot --mode full`) decides what becomes `ready`. |
| `proposed` | Created by `research` as a candidate. In `semi` mode it awaits human triage — relabel it `ready` to build; `full` mode builds `proposed` issues directly. |
| `octoperator-ledger` | Marks the run ledger (below). Autopilot never builds it, and `research` never counts it as user feedback. |
| `needs-approval` | The change would deploy, spend money, or delete data. `research` adds it to such proposals; a human may add it to any issue. Autopilot never builds it, in either mode, until the issue also carries `approved`. |
| `approved` | A human's approval to build a `needs-approval` issue. **Only a human adds it** — Octoperator never does. In `semi` mode the issue still needs `ready` too. |

These are optional and only relevant when using `research` / `autopilot`; the skills create any of
these labels that are missing (`research` creates `needs-approval` and `approved` when it first files
a `needs-approval` proposal).

### Approval gates

Independent gates keep deploy, spend, and delete changes, weakened evals, and changes to the
constitution outside its Roadmap in front of a human:
- **Issue gate (`autopilot`).** Discovery skips every `needs-approval` issue without `approved` and
  reports it as `gated: needs-approval`. It relies on the label, so an issue nobody labeled is not
  caught.
- **Path gate (`auto`).** Before merging, `auto` matches the PR's changed files against the
  `approval_paths` setting (see `settings.md`) with `scripts/octo-approval-match.sh`, and holds
  any PR that touches a match with the reason `needs human approval: <path>`. A human merges it by
  hand. This is the backstop for sensitive files, whatever the issue's labels. In a repo genesis
  created, its `.github/workflows/` entry covers the evals guard and `evals-model.yml`, so a
  `schedule:` trigger (unattended model spend), a higher call cap, or a longer timeout there needs
  a human to merge; its `.claude/` entry covers the committed Claude Code settings, which decide
  whether `genesis --next` may use the web under autopilot, and its `/GENESIS.md`, `CLAUDE.md`,
  and `/.mcp.json` entries cover the files that shape the skeleton check and an unattended run
  (`skills/genesis/references/skeleton.md` → Settings). Matching ignores case, so `.Claude/`
  counts as `.claude/`. It holds only the merge: a workflow pushed on a branch runs, with the
  repo's secrets, before any PR exists. Keep a secret such as the model key in a GitHub Environment
  restricted to the default branch, named by the job that uses it (`environment:`), and use a
  repo secret only where environments aren't available (a private repo on GitHub Free);
  `skills/genesis/references/evals.md` → Model-judged evals has the steps.
- **Vision check (`auto`).** For every PR, in any repo with a root `VISION.md`, `auto` merges
  only when `scripts/octo-vision-guard.sh` finds the reviewed commit changed that file, if at
  all, only in its Roadmap body and only in plain text. The whole constitution outside the
  Roadmap body (Goal, Target users, Quality bar, Immutable constraints, every heading) must keep
  the merge base's bytes; each Roadmap body line must not open with `<`, `#`, `>`, or a fence,
  be only `=` or `-` marks, or hold HTML or a link definition; the body ends only at a column-0
  `#` or `##` heading, and the merge base must have one `## Roadmap` line and a body that passes
  the same rule, so where the body ends can be trusted; the file may hold no NUL, bare CR, other
  control byte, or Unicode line break; and it must not be deleted, new, made a symlink, given
  another mode, or joined by a new or changed root name that differs only in case (`vision.md`,
  which a macOS checkout writes over it). The guard parses no Markdown: anything that isn't
  plainly text waits for a human, which shuts out the constructs known to hide, recast, or
  re-link a section, though it renders nothing and so can't prove every renderer agrees.
  Otherwise it holds with `VISION.md changed outside its Roadmap: a human merges this`. That
  holds Octoperator's own PRs too. A milestone's Roadmap item still merges unattended. The
  check can't judge meaning: Roadmap text that argues against a constraint passes it, and only
  review catches that.
- **Evals guard (`auto`).** Where the base branch has `.github/workflows/evals-guard.yml` (a repo
  genesis created), `auto` merges only when `scripts/octo-evals-guard.sh` finds both guard checks
  passed on the reviewed commit (against the base branch's tip, when the PR changes `evals/` or
  `.gitattributes`); otherwise it holds the PR with
  `evals guard did not pass` or `evals guard stale`.
- **Milestone check (`auto`).** For a PR on a `milestone-*` branch, `auto` also merges only when
  `scripts/octo-genesis-next.sh --check --head <reviewed commit>` passes in a detached checkout
  of that commit. That means only the milestone's own files changed, by
  `skills/genesis/references/next.md` step 7. Otherwise it holds with `milestone check failed`.

### Run ledger

`autopilot` keeps its state between runs in GitHub, on one open issue labeled `octoperator-ledger`
(titled "Octoperator run ledger"; autopilot creates it on its first run). Each run appends one
comment holding a fenced JSON entry: time, mode, cycles used, merged, held, proposals filed, metric,
cost, and kind (`run`, `observe`, or `reset`). In a repo with genesis's
`.github/workflows/evals.yml`, `metric` is the evals pass rate, `{"passed": P, "total": T}`, read
from the `evals-metric` notice of that workflow's latest completed default-branch push or
dispatch run in this repo, when the run's conclusion agrees (`scripts/octo-evals-metric.sh`);
anywhere else, or when that annotation can't be read or disagrees, it is `null`. Autopilot reads the entries to detect convergence (`scripts/octo-ledger-state.sh`): after
`convergence_runs` entries in a row without a gain (see `settings.md`), it switches to observe
mode — `research` proposes, nothing is built — until a human runs `autopilot --resume`. An entry
with a metric gains when its P exceeds the high-water mark: the highest P recorded since the
count last restarted, the entry that restarted it included. Matching the mark is no gain, so an
eval broken and fixed again is no progress. An entry without a metric, or with no earlier P to
compare, gains when it merged something; an `observe` entry never gains. The count and the mark restart at a `reset` entry or an entry where
every eval passed. When every eval passes (P == T) and nothing is buildable, autopilot asks
`scripts/octo-milestone-gate.sh` whether to plan the next milestone. It observes while a
next-milestone PR (an open `milestone-*` branch from this repo) waits to merge, while a declined
milestone or a failed planning run sits at the same tip, or while the metric's run judged an older
commit than the default branch's tip. Otherwise it plans the next milestone with `genesis --next`
(`skills/genesis/references/next.md`), ships it with `auto --pr`, and ends `autopilot: all evals
pass → planning next milestone` (`skills/autopilot/references/milestone.md`). A P == T run never
ends a schedule. Only comments from an `OWNER`, `MEMBER`, or `COLLABORATOR`
count as entries, so autopilot must run under a `gh` login with one of those roles — a local run under your own login
has it, while a bot account without one (e.g. `github-actions[bot]`) gets its entries skipped, and
autopilot never converges.
`research` may cite an entry as `failure-log` evidence, but only for a proposal about the held
issues it names or about why runs stopped gaining. The ledger is not work, so it carries no type or
priority label. Keep it open; the entry format is defined in
`skills/autopilot/SKILL.md` → Run ledger and convergence, and its rules in
`skills/autopilot/references/ledger.md`.

## Branch naming

`<issue-number>-<kebab-slug>` derived from the issue title, branched from the repository's default
branch.

- Lowercase, hyphen-separated, ASCII only; strip punctuation.
- Truncate the slug to ≤50 characters at a hyphen boundary (drop whole `-` segments; never cut mid-word).
- Then drop trailing segments that are stop words, one at a time until the last segment is not one,
  but always keep at least one segment. The stop words: `a`, `an`, `the`, `and`, `or`, `of`, `to`,
  `in`, `on`, `for`, `with`, `as`, `at`, `by`, `from`, `into`, `than`, `that`, `when`, `each`.
  Only the end is trimmed, so a stop word mid-slug stays.
- Examples: issue #42 "Add OAuth login" → `42-add-oauth-login`; issue #7 "Fix flaky upload test" →
  `7-fix-flaky-upload-test`. A slug truncated to `add-seeded-hashing-as-a` becomes
  `add-seeded-hashing` (drop `a`, then `as`), and `…-before-each-encounter-and` becomes
  `…-before-each-encounter` (`each` is not at the end, so it stays).
- The pattern is configurable via `branch_pattern` in settings using the tokens `{number}` and
  `{slug}` (default `{number}-{slug}`).
- Work is pushed early, in ordinary conventional checkpoint commits that reference the issue (never
  force-pushed), so a branch on the remote that no PR has used is resumed, not rejected
  (`implement` step 5). A branch any PR has used, even a closed or merged one, is rejected.
- **Next-milestone branches** are the one exception: `genesis --next` plans a milestone, not an
  issue, on `milestone-<n>-<slug>` (`<n>` the milestone's number, the slug from its title by the
  rules above), whatever `branch_pattern` says. Autopilot and genesis find an open next-milestone
  PR by that `milestone-` prefix, and `auto` checks every PR on such a branch against the
  milestone rules before merging it, so never name another branch with it.

## Flaky tests found mid-run

A test that fails intermittently and has nothing to do with the current issue is not that issue's
work: record it and carry on. Prove it is a flake first, because re-running the same commit only
shows the test is intermittent, not that this change didn't cause it. Each command below is one
plain `gh`, `git`, or `bash` call, and every issue and label call is REST (the cookbook's REST
rules):

1. **Re-run it on the PR head**, at most twice more per commit (3 runs in total), and keep every
   result.
2. **Run it on the base** too, up to 3 times, in a throwaway detached checkout of
   `origin/<default>` (fetch it first), then remove the checkout:
   ```bash
   git fetch origin <default>
   bash "${CLAUDE_PLUGIN_ROOT}/scripts/octo-worktree.sh" detach --name "flake-base" --ref "origin/<default>"
   git worktree remove --force "<printed path>"
   ```
3. **Decide.** A test that passes on the base but fails at least once on the PR head is a
   regression from this change, not a flake: fix it in this PR. It is a flake only when it also
   fails at least once on the base and passes at least once on the head. Then:
   1. Look for an open issue that already covers it, by the test's name. The helper matches the
      name as plain text in each open issue's title and body, ignoring case, and prints
      `<number> <url>` lines or `none`:
      ```bash
      bash "${CLAUDE_PLUGIN_ROOT}/scripts/octo-issue-find.sh" --repo <owner>/<name> --text '<test name>'
      ```
   2. One covers it → comment the new occurrence there (the error, the runs, the commits):
      ```bash
      gh api repos/<owner>/<name>/issues/<n>/comments -F body=@- <<'OCTO_BODY_EOF'
      <occurrence>
      OCTO_BODY_EOF
      ```
   3. None does → file one, with exactly one priority label: `p2` by default, or `p1` when the test
      fails CI on the default branch or blocks merges. List the repo's labels once and check the
      exact names `bug`, `flaky`, and that priority in the output:
      ```bash
      gh api "repos/<owner>/<name>/labels?per_page=100" --paginate --jq '.[].name'
      ```
      When `bug` or the priority label is missing, create both in one call, which leaves an
      existing label alone and uses the cookbook's colours:
      ```bash
      bash "${CLAUDE_PLUGIN_ROOT}/scripts/octo-labels.sh" --repo <owner>/<name> bug <p2|p1>
      ```
      `flaky` is added only when it is already there; it is never created. The body names the
      test, quotes the error, and gives every run on the head and the base, with their commits
      (on stdin, per the cookbook's REST rules); it prints `<number> <url>`:
      ```bash
      gh api repos/<owner>/<name>/issues -f title='Flaky test: <test name>' \
        -f 'labels[]=bug' -f 'labels[]=<p2|p1>' [-f 'labels[]=flaky'] -F body=@- \
        --jq '"\(.number) \(.html_url)"' <<'OCTO_BODY_EOF'
      <body, verbatim>
      OCTO_BODY_EOF
      ```
      If a duplicate flake issue for the same test appears (e.g. filed by a parallel implementer),
      close the newer one as a duplicate of the older, comment first:
      ```bash
      gh api repos/<owner>/<name>/issues/<newer>/comments -F body=@- <<'OCTO_BODY_EOF'
      Duplicate of #<older>.
      OCTO_BODY_EOF
      gh api -X PATCH repos/<owner>/<name>/issues/<newer> -f state=closed -f state_reason=not_planned
      ```
4. **Report every run and carry on** with the current issue. The PR's test status never says a
   bare `pass`: it reads e.g. `Result: fail (1 of 3), flaky per #<n>`, plus a line
   `Flaky: #<n> (<test name> failed <k> of <m> runs on the head, <j> of <l> on the base)`, with no
   closing keyword next to either number. A fix-mode round has no PR body, so the fixer puts both
   lines in its result's `Failure reason`, and the orchestrator posts them as a PR comment.

Never weaken, skip, or retry-loop the test inside an unrelated PR: no skip marker, looser
assertion, longer timeout, or retry wrapper. Fixing it is the flaky issue's work. This rule never
relaxes the merge gate either: a PR whose CI failed, flake or not, still holds until its checks
are green.

## Pull request linking

- The PR body MUST contain `Closes #<issue>` (or `Fixes #<issue>`) referencing the primary issue, so
  merging the PR auto-closes the issue and keeps issue↔PR traceability. A next-milestone PR is the
  exception: it closes no issue (its branch is the link), so its body writes no closing keyword
  next to any `#<number>`; `auto --pr <pr#>` ships it.
- PR title mirrors the issue title (optionally prefixed with the type, e.g. `feat:`/`fix:`).
- Open PRs as **draft** when the branch has no commits beyond the base, otherwise ready-for-review.
- Add the PR to the project board and set status to `In Review`.

## Epic model: native sub-issues

An epic is a normal issue carrying the `epic` label. Children are attached using GitHub's native
**sub-issue** relationship (parent/child tree + progress bar in the GitHub UI).

Linking procedure (per child):

1. Create the child issue normally (type/priority labels, milestone, project).
2. Link it to the epic with `octo-subissue.sh --repo <owner>/<name> --parent <epic#> --child <child#>`.
3. If that command exits non-zero (API unavailable, child already has a parent, permissions, …),
   note the printed error and **fall back**: append `- [ ] #<child#>` to the epic body's
   `## Children` checklist instead.

Either way, every child issue body opens with `Part of #<epic#>` for a textual back-link that works
regardless of the linking mechanism.

**Dependencies.** A child that needs another issue merged first carries one body line `Depends on
#<n>[, #<m>…]` (`plan-epic` writes it right after `Part of #<epic#>`, and a human may add one to any
issue). The line must start with `Depends on` (any case; a leading `-`, `*`, or `+` list marker or
`**` is fine) and names issues in this repo as short `#N` refs on that same line; a full
`owner/name#N`, a URL, or a list on the following lines is not read. Building waits on it:
`autopilot` leaves an issue whose `Depends on` names a still-open issue out of discovery (`waiting
on #<n>`) and picks it up in a later cycle once that one closes, and `implement` rejects it; a `#N`
that is closed, a pull request, or missing doesn't count. This is what keeps dependent issues out of
the same parallel batch; issues with no line are treated as independent. A dependency that never
closes — a cycle, the issue's own epic (it closes only after its children), or the issue of a
held PR that autopilot's retries (at most 2, in later runs) didn't merge — keeps the issue waiting
until a human edits the line or ships that PR, and, counting as unfinished work, keeps
autopilot from planning the next milestone meanwhile.

Closing: an epic is closed once its last child closes. After each merge, `auto` runs
`octo-after-merge.sh` (REST only), which closes the issue the PR closes if GitHub left it open
and then each epic of that issue (its native parent, or an open `epic` issue whose
`## Children` list has an item for it) whose children are all closed. Its children are its
sub-issues and every list item under `## Children` together. An epic with an open child, with no
children, or with an item that doesn't start with an issue (`- [ ] #<child#>` is the form to
use) stays open for a human.

## Milestones

- Milestones represent releases or time-boxes (e.g. `v0.2`, `Sprint 14`), not epics.
- `plan-epic` and `issue` assign the configured default milestone when one is set in settings,
  unless the request names a different milestone.
- Do not conflate a milestone with an epic; an epic groups *related* work, a milestone groups work
  *shipping together*.

## Projects v2 status flow

The board is an **optional enhancement**. When no project is configured (or the token cannot access
Projects v2, or the session refuses GraphQL, as a Claude Code cloud session does), skip every board
step — the rest of the chain (issues, sub-issues, branches, PRs, reviews) is unaffected. When a
board *is* configured, mirror status through this flow:

```
Todo → In Progress → In Review → Done
                ↘ Blocked ↗
```

| Status        | Set when                                            |
|---------------|-----------------------------------------------------|
| `Todo`        | Issue created and added to the board                |
| `In Progress` | A branch is created for the issue (`implement` / `auto`) |
| `In Review`   | A PR is opened for the issue (`implement` / `auto`)     |
| `Blocked`     | Work cannot proceed (dependency, question, failure) |
| `Done`        | The PR merged / issue closed                         |

The names above are **logical** statuses. Before a board write or comparison, map each one through
the `statuses` setting (`todo`, `in_progress`, `in_review`, `blocked`, `done`); an unset key falls
back to the name shown. Pass the mapped name to `octo-project-status.sh --status`, so a board whose
options are named differently (e.g. "Backlog", "Shipped") works once `statuses` names them. Names are
then resolved against the board's actual single-select options case-insensitively, so slight
differences (e.g. "In progress") need no mapping. If a mapped name has no matching option, report it
rather than guessing.

## Merging pull requests

Merge with a **regular merge commit** (`merge_method=merge`, over REST through
`scripts/octo-merge.sh`, which then deletes the branch, best effort) — never squash or rebase. A
merge commit preserves the full per-commit history on the default branch (e.g. the per-task commits
behind a feature). Merge only when the latest Octoperator review's intended verdict is
not `request_changes` (any blocker/major/minor finding first goes through `auto`'s bounded fix →
re-review loop; leftover minors never block), that review covered the current head commit (pin it
with the merge call's `sha`, which GitHub refuses with a 409 once the head has moved), the
reviewed commit's checks finished green or there are none (`scripts/octo-ci-wait.sh`), and the PR
is open, not draft, with merge state **`CLEAN`** (`scripts/octo-merge-state.sh`; GitHub's "ready
to merge" — no conflicts, all required checks green, not blocked by protection, not behind). Any
other state (`DIRTY` / `BLOCKED` / `BEHIND` / `UNSTABLE` / `HAS_HOOKS` / `DRAFT` / `UNKNOWN`) → do
not merge; report the reason. The one exception is a single sync per PR per run: a `DIRTY` or
`BEHIND` PR gets the default branch merged in (regular merge commit, conflicts resolved by
`issue-implementer` in sync mode, never a rebase or force), then a fresh review of the new head and
the whole gate again; a second `DIRTY`/`BEHIND` holds it. A PR that touches an `approval_paths`
pattern, or changes `VISION.md` outside its Roadmap body, is never merged by `auto` either (Approval
gates above). Never force-merge. The PR's `Closes #N` auto-closes the issue; move its board item to
the mapped `done` status afterward with `octo-project-status.sh ... --status "<statuses.done>"`,
then run `octo-after-merge.sh`, which closes the issue when GitHub didn't and the epic when its last
child closed (Epic model above).

## Traceability matrix

| From → To              | Mechanism                                   |
|------------------------|---------------------------------------------|
| request → epic         | epic issue body records the original request|
| epic → child issue     | native sub-issue link + `Part of #<epic>`   |
| issue → branch         | branch name `<issue#>-<slug>`               |
| branch → PR            | PR opened from the branch                    |
| issue → PR             | PR body `Closes #<issue>`                    |
| PR → review            | review posted to the PR on GitHub           |
| issue/PR → board       | project item with mirrored Status field     |
| autopilot run → ledger | one entry comment on the `octoperator-ledger` issue |
| all evals pass → next milestone | `genesis --next`'s PR on `milestone-<n>-<slug>`, citing its sources |

When any link cannot be established automatically, state which link is missing so the user can repair
it — never leave a silently broken chain.
