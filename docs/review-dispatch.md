# Native review evidence handoff

Use this sequence before delegating a review in an orchestrator session,
including an ordinary "review my changes" request or stage-owned review workers.
Keep inline reviews inline. The active review stage still owns scope, comparison,
axes, prompts, reviewer roles and interpretation of findings.

The helper prepares evidence; the orchestrator launches the normal native
reviewer. No SDK runtime or plugin setup is required.

## 1. Select the review inputs

Resolve the user/stage-selected comparison and task ownership before capture.
Use actual target-project instruction and standards sources. New requests must
declare `tracker-backed`, `local-spec` or `no-spec` requirement provenance.
Preserve the stage's skipped Spec axis instead of inventing requirements.

Save a request outside the target project:

```json
{
  "repository": "C:\\Work\\Project",
  "base": "user-selected-base",
  "head": "user-selected-head",
  "comparison": "direct",
  "profile": "review",
  "scope": {
    "owned": ["src/example.js"],
    "excluded": [],
    "ambiguous": []
  },
  "instructions": ["C:\\Work\\Project\\AGENTS.md"],
  "standards": ["C:\\Work\\Project\\CONTRIBUTING.md"],
  "spec": {
    "mode": "local-spec",
    "paths": ["C:\\Session\\task-spec.md"]
  },
  "axis": "Correctness",
  "prompt": "The review stage's complete worker brief, including its axis-specific criteria."
}
```

`comparison` is explicitly `direct` or `merge-base`; no branch/ref is assumed.
Classify every changed path exactly once as owned or excluded using Git-relative
`/` paths, including both names of a rename. Clarify mixed ownership rather
than guessing hunk ownership.

Profiles `review` and `deep-reasoning` resolve through the existing settings
helper and generated definitions. These are execution settings, not replacement
stage roles. For read-only delegation, retain/select a native read-only role;
passing Deep reasoning settings does not narrow a full-permission agent.

### Requirement provenance

For tracker-backed requirements, select an explicit GitHub issue and only the
amendment comments that the Review stage treats as requirements:

```json
{
  "mode": "tracker-backed",
  "tracker": "github",
  "host": "github.com",
  "repository": "jkfrydendahl/copilot-task-master",
  "issue": 105,
  "comments": []
}
```

This is the request's `spec` object, not a complete request. `comments` contains
distinct numeric comment IDs, not issue numbers or arbitrary labels. An empty
array selects the issue body alone. The helper reads the repository, issue and
each selected comment directly with `gh api --hostname github.com --method GET`.
It verifies repository and issue identities/URLs and each comment's owning issue,
rejecting pull requests and mismatched identities. Labels are generated from
those verified identities. Each requirement body is captured separately with
its binding, SHA-256 content hash, UTC observation time and read-transport context.
A null issue body is explicitly recorded as empty; a missing body is an error.
Labels, state, update timestamps and unselected chatter are not requirements.

The configured tracker adapter supports GitHub Issues on `github.com` only;
other trackers and Enterprise hosts fail explicitly. The source repository is
the explicitly selected reference, not inferred from a local file name or Git
remote. Source binding verifies identity/content association, not whether the
chosen issue is semantically correct or the implementation is complete.

`local-spec` requires nonempty absolute `paths` and retains local file freshness
without claiming tracker verification. It cannot carry tracker labels. For a
stage with no specification, use:

```json
{ "mode": "no-spec", "reason": "No spec available; the Review stage skips its Spec axis." }
```

The reason must be nonempty. Unsupported or inaccessible tracker sources never
automatically become local-spec or no-spec evidence. Restore access/correct the
references and recapture, or deliberately select a different provenance mode.

New captures write schema-version 2 packets. Legacy `spec: [...]` and
`specUnavailable` requests receive an actionable migration error. Existing
schema-version 1 packets and handoffs retain their original local integrity
checks and prompt association; existing results are not rewritten. New handoffs
and results from those packets identify `historical-local-unverified` provenance.
Recapture from authoritative references to establish tracker-backed provenance.

## 2. Capture and prepare

Run the helper from the configured workbench, not an assumed target-project
`scripts` directory. These example paths must be replaced with actual paths:

```powershell
$review = 'C:\Tools\copilot-task-master\scripts\review-dispatch.mjs'
node $review capture --request C:\Session\request.json --artifacts C:\Session\reviews
node $review prepare --packet C:\Session\reviews\review-ID\packet.json
```

Capture includes resolved references, commit list, complete task-owned committed,
staged, unstaged and untracked UTF-8 evidence, full workspace inventory, and
instruction/standards/spec contents. Change states stay separate. The actual
checkout commit supplies the staged baseline even when the selected head differs.
Excluded paths remain in inventory without their contents.

Preparation verifies packet integrity and current evidence/configuration. For
tracker-backed packets it re-reads the bound sources before and after writing
launch material, comparing stable identities and requirement content rather
than observation times or incidental metadata. Changed, missing or unverifiable
sources block the handoff explicitly and require recapture; a stale copy is not
a substitute. Successful preparation returns `handoffPath`, `id`, `promptPath`,
`requestedSettings` and `specProvenance`. Read the entire
prompt file; use a full-file read when the reader would otherwise truncate it.
Missing, modified, stale, unsupported or oversized evidence stops preparation.
Refresh the packet rather than launching from a summary or stale handoff.

## 3. Launch the normal native reviewer

Immediately supply the **complete prompt contents** in the native task's initial
prompt, together with the stage-owned brief already included in the request.
Use the prepared `requestedSettings` as explicit task arguments, omitting effort
when unsupported, and preserve the stage's native role and axis separation.
If the complete material cannot fit or the reviewer cannot access necessary
context, report incomplete coverage; do not silently truncate or broaden tools.

The prompt contains actual evidence, not just commands a read-only reviewer
cannot execute. Native read/search tools provide surrounding target-project
context. Collect the worker result and actual invocation arguments. A later
message is not a substitute for complete evidence at launch.

## 4. Record the result before accepting it

Write the native result outside the target, identifying the returned handoff
`id`. The caller assesses the worker's coverage; successful transport or zero
findings alone is insufficient:

```json
{
  "handoffId": "id-from-prepare",
  "execution": "completed",
  "findings": "The complete native worker response.",
  "coverage": "complete",
  "coverageGaps": [],
  "invocation": {
    "agent_type": "the-actual-native-role",
    "model": "model-from-requestedSettings",
    "reasoning_effort": "effort-from-requestedSettings",
    "context_tier": "context-from-requestedSettings"
  }
}
```

`execution` is `completed`, `failed` or `cancelled`; failed/cancelled reports also
require an `error` message. `coverage` is `complete`, `incomplete` or `not-assessed`.
Record explicit gaps rather than claiming complete coverage. Preserve partial
findings and errors when a worker fails. Use the actual invocation values, not
an invented copy of the requested settings.

```powershell
node $review record --handoff C:\Session\reviews\review-ID\handoff-ID.json --report C:\Session\native-result.json
```

Recording verifies the handoff/prompt against the packet and checks current
**local snapshot** freshness. For tracker-backed packets it also re-fetches the
repository, issue body and every selected amendment, verifying their identities,
comment association and requirement content against the captured evidence.
Handoff/prompt integrity and the local snapshot are checked again after those
remote reads. Changed evidence, references, local inputs, profile/catalog/definition,
workspace inventory or bound tracker requirements makes the result `stale` /
`incomplete-stale`, retaining findings and actionable errors. Deleted, inaccessible
or otherwise unverifiable tracker sources likewise reject acceptance; there is
no local-spec/no-spec fallback. Inventory freshness includes same-status
excluded-file content edits. Invocation mismatches and missing completed output
fail acceptance explicitly. No replacement worker or credit-consuming retry
starts automatically.

An accepted tracker-backed result reports
`trackerFreshness: "current-at-acceptance"`; a rejected freshness check leaves
`trackerFreshness: "unverified-at-acceptance"` and records why verification failed.
`freshness: "current"` now requires both local and tracker checks to pass for those
packets. State, labels, update timestamps and unselected progress changes alone
do not stale requirements. Changed requirements require authoritative recapture
and a new review, not promotion of the old findings. Existing result artifacts
are never rewritten or automatically promoted when access is restored.
Historical results retain their original bounded freshness claims.

Freshness is observed at preparation and acceptance boundaries, not perpetually
or atomically across GitHub and the local workspace. Source binding and freshness
do not replace semantic Spec review or prove the chosen requirements are correct.

## Guarantees and limits

The public module interface is `captureReview(request, options)`,
`prepareReview(packetPath, options)` and `recordReview(handoffPath, report, options)`.
Capture, preparation and acceptance use the selected client's existing `gh` authentication
without installing tools, logging in, changing tracker settings or writing to
GitHub. Their optional `options.github` read adapter exposes
`getRepository(host, repository)`, `getIssue(host, repository, issueNumber)` and
`getComment(host, repository, commentId)`, returning the corresponding GitHub
REST response objects (or promises). Controlled test responses still pass the
same identity/content validation; they do not prove live authentication.
Native tasks stay outside this module; orchestrator instructions coordinate their sequence.
Validation blocks preparation when called, but does not mechanically intercept
arbitrary native launches or atomically bind a task call to preparation.

Results distinguish caller-reported execution/coverage and invocation settings
from effective runtime model/tools, which remain unavailable to this helper.
The profile definition's tool declaration is recorded separately from the actual
native role; neither is an independently attested runtime restriction.
There is no SDK model-verification gate, universal fail-closed dispatch claim,
OS immutability claim or certification of another client's permissions.

Packets, prompts, handoffs and results stay outside the target repository.
Scoped binary/linked files, unmerged entries, unsupported inventory, inaccessible
required inputs and evidence over 512 KiB block explicitly without truncation.
Offline tests exercise the public interface with disposable Git repositories,
controlled tracker responses and caller-supplied fixture reports; actual native
handoff evidence is separate.

One authorized native Review acceptance run consumed the prepared four-state
fixture, read/searched surrounding context and returned a coverage report.
Post-review freshness remained current. This demonstrates that handoff, not
independently verified effective native model/tools or universal task interception.
