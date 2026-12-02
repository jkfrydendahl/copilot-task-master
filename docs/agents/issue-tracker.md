# Issue tracker: GitHub

Issues and specifications live in GitHub Issues for `jkfrydendahl/copilot-task-master`. Use the `gh` CLI.

## Target and permissions

Before the first mutation, verify the target with `gh repo view --json nameWithOwner`. Use `--repo jkfrydendahl/copilot-task-master` explicitly for mutations. Stop and report authentication or authorization failures; changing the tracker or authentication requires user approval. Reachability alone does not establish write permission.

Follow the active user/project delivery policy and Git approval gates. Tracker configuration does not expand them.

## Operations

The commands below show arguments after `gh`; add `--repo jkfrydendahl/copilot-task-master` to each issue command.

- Create: `issue create --title "..." --body "..."`. For multiline bodies, use `--body-file` or pipe a PowerShell here-string to `--body-file -`.
- Read: `issue view <number> --json number,title,body,state,labels,comments,blockedBy`.
- List: `issue list --state open --json number,title,body,labels,comments`, with appropriate label filters and limits.
- Comment: `issue comment <number> --body "..."`.
- Change labels: `issue edit <number> --add-label "..." --remove-label "..."`. Preserve unrelated labels; read the triage mapping before role changes.
- Add a sub-issue: `issue edit <parent> --add-sub-issue <child>`.
- Add a blocking edge: `issue edit <child> --add-blocked-by <blocker>`. Native GitHub dependencies are canonical.
- Inspect blockers: use the `blockedBy` issue-view field or `gh api --paginate repos/jkfrydendahl/copilot-task-master/issues/<number>/dependencies/blocked_by`. A ticket is startable only when every blocker is closed; a listed closed blocker is not an open dependency.
- Close: post the explanation with `issue comment`, then use `issue close <number>`.

If a required dependency operation is unavailable, report it explicitly. A textual `Blocked by: #...` fallback must be identified as a fallback, not claimed as a native edge.

When a skill says publish to the tracker, create a GitHub issue. Fetch relevant tickets using the read operation above. Apply the label mapping in `triage-labels.md`.

## Pull requests as a triage surface

PRs as a request surface: no.
