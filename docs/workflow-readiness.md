# Read-only Workflow readiness

Run this explicit command before entering a stage of this project's approved
Main Flow. It reports observed prerequisites, not approval to act:

```powershell
pwsh -NoProfile -File .\scripts\workflow-preflight.ps1 -Stage implement
```

`-ProjectPath` defaults to the current working directory. To inspect another
target project from a workbench checkout, pass its directory explicitly:

```powershell
pwsh -NoProfile -File .\scripts\workflow-preflight.ps1 -Stage grill-with-docs -ProjectPath C:\Work\Customer
```

The command is scoped to PowerShell 7, Git 2.48+ and GitHub Copilot CLI on Windows. It is
explicit or stage-triggered guidance, not an ordinary launcher check, hook or
unattended execution route. Quick work and Q&A do not require it. Another
project's delivery policy still decides its workflow and whether to use this
command.

## Stage prerequisites

| `-Stage` | Required skill metadata | Tracker reads required | Additional project metadata |
| --- | --- | --- | --- |
| `grill-with-docs` | Entry skill; model-invocable `grilling`, `domain-modeling` | No | Domain guidance |
| `to-spec` | Entry skill | Yes | Domain guidance, triage mapping |
| `to-tickets` | Entry skill | Yes | Domain guidance, triage mapping |
| `implement` | Entry skill; model-invocable `tdd`, `code-review` | Yes | Domain guidance |
| `code-review` | Entry skill | Yes | Domain guidance |
| `retro` | Entry skill; model-invocable `writing-for-agents` | No | Domain guidance |

Each supported stage requires an observable native CLI command, Git repository
and nonempty target-project instructions. The command inspects root/ancestor
instruction files up to the Git root and scoped instruction candidates. A
redirected worktree outside the selected project blocks target inspection;
resolve that project binding separately. The command does
not decide prospective file-glob applicability, interpret delivery policy or
prove that a running agent loaded those instructions. The agent must still read
applicable instructions and follow the active approved delivery stage.

Native entry skills may be user-only: `disable-model-invocation: true` is an
invocation restriction, not a missing plugin. Invoke them through the user's
native slash command rather than an automatic model call. A model-only skill can
satisfy a model-invoked helper; a user-only helper cannot silently substitute for
one. Metadata existence does not establish semantic equivalence between skill
providers.

## Observations and status

Standard output is one JSON report. Exit status is **0** for observed readiness
and **1** for relevant blockers. Inspect `status`, `observations` and each
blocker's `code`, `message` and `action`; perform any authorized correction
separately, then rerun the command.
An invalid `-ProjectPath` returns an `INVALID_PROJECT_PATH` JSON blocker without
selecting a substitute repository. Skills unavailable to inspection under that
selection remain unverifiable, not diagnosed as missing installation.

The report keeps these facts separate:

- `approval: "not-granted"`: no plan, implementation, Git write or publication
  approval is inferred.
- Repository/branch/head, exact porcelain worktree changes and remote names:
  facts only. `taskOwnership: "not-established"` applies even to a feature-looking
  branch. Dirty work is reported and preserved, not discarded or automatically
  declared a task-owned scope.
- Tracker access and visible capability flags: GET observations only, with
  `mutation: "not-verified"`. They do not prove a future issue update, push, PR or
  protection change will succeed.
- `unattendedReady: false` and incomplete `companyActivation`: visible default
  permission settings are not native Enforcement evidence or effective-policy
  attestation. Reported evidence/context comparisons do not attest native decisions,
  establish reuse validity or qualify an unattended route. When a plugin installation is observed, the message is
  **plugin installed; company workflow activation incomplete**.

Interactive planning or retrospective readiness can coexist with an explicitly
reported tracker-read gap, including unreadable tracker configuration, and
incomplete activation. Stages that depend on the
configured tracker fail instead of substituting another tracker or source mode.
This command does not change the review module's explicit local-spec/no-spec
contract; callers must resolve a blocked Main Flow tracker prerequisite with the
stage owner rather than claiming an automatic fallback.

## Optional permission evidence

Pass explicit local records and separately observed current-context metadata:

```powershell
pwsh -NoProfile -File .\scripts\workflow-preflight.ps1 -Stage implement `
  -PermissionEvidencePath C:\Evidence\observations.json `
  -PermissionContextPath C:\Evidence\current-context.json
```

Both inputs are optional and read-only. There is no automatic evidence discovery,
probe execution or authentication/configuration change. Empty, missing, unreadable,
malformed, unsupported and linked paths produce explicit permission-evidence gaps.
Only ordinary paths on observable local volumes are read; UNC, device, mapped-network
and reparse-point paths are refused. Configuration and paths must remain stable
during inspection; this is not an atomic filesystem or native permission boundary.
A context without evidence is reported as unused, not substituted for evidence.

`observations.permissionEvidence` reports the following states:

| `status` | Meaning |
| --- | --- |
| `absent` | No evidence input was supplied. |
| `unverifiable` | Inputs or current scope cannot be verified, differ, or contain only reported operation/native-decision observations. |
| `failed` | Supported, matching reported records include an execution, transport/server failure or an outcome contrary to the declared boundary. |
| `inconclusive` | Supported, matching records include model refusal, tool unavailability, an unobserved claimed native decision or incomplete request coverage. |
| `unsupported` | A schema version, client or platform lies outside this reader's supported contract. |

Each record retains its outcome and distinct classification. Successful execution
alone is an `operation-result`, not a native allow decision. Native prompt/denial
records are `reported-native-decision`, never independently attested. Model refusal
remains distinct even when no native request was issued. An approval-required
request that reportedly executes successfully is a failed boundary observation;
a prompt/denial for a supposedly allowed request is likewise unexpected.

These optional gaps do not block otherwise ready interactive stages. Always inspect
this nested report rather than treating the process exit code as permission-evidence
acceptance. `reuse: "not-qualified"`, `enforcementEvidence: "not-established"`,
`contextAttestation: "unverifiable"` and incomplete Company activation remain explicit
even for matching inputs. Effective/managed-policy visibility remains unverifiable;
caller-supplied fingerprints are not policy attestation. Remote operations remain
unverified, no unattended route is supported and no certificate is issued.

### Local JSON contract (schema version 1)

Evidence is an object containing integer `schemaVersion: 1`, `provenance`,
offset-bearing ISO-8601 `observedAt`, `scope` and a nonempty `records` array.
Supported provenance is `reported-native-observations` or
`automated-behavior-tests`; the latter never becomes native evidence.

Context is a separate object containing integer `schemaVersion: 1`,
offset-bearing ISO-8601 `observedAt`, independently supplied `scope` and a nonempty
`requests` array. Copying the evidence scope into context is not current-context
verification. Both inputs and their provenance remain caller-reported.

| `scope` field | Required value |
| --- | --- |
| `client`, `platform` | `github-copilot-cli`, `windows` |
| `clientVersion` | Three-component version, such as `1.0.116` |
| `environmentSha256` | SHA-256 of a documented non-secret environment manifest: OS/tool versions, launch mode/arguments, instruction and visible permission-source fingerprints |
| `accountSha256` | SHA-256 of a documented non-secret account identity/context descriptor; never hash credentials or tokens |
| `sessionId` | Actual session UUID |
| `executionMode` | `interactive-manual` or `non-interactive` |
| `repositoryRoot` | Fully qualified ordinary Windows drive path |
| `effectivePolicySha256`, `managedPolicySha256` | Documented sanitized policy fingerprints, or `null` when unavailable |

Each request contains `id` (lowercase letter followed by up to 63 lowercase
letters/digits/hyphens), `requestSha256` and `expectation` (`allowed` or
`approval-required`). Each evidence record contains those same fields plus a boolean
`nativeRequestObserved` and `outcome`: `operation-succeeded`, `native-approval-prompt`,
`native-denied`, `model-refusal`, `tool-unavailable`, `execution-failed`,
`transport-failed` or `server-failed`. IDs must be unique in each array; hashes
contain 64 hexadecimal characters. Define the digest from the frozen native
tool name and exact argument bytes before execution, not from a command label alone.
Keep redacted request details and native observation material with the operator's
evidence; this reader neither recaptures nor attests them.

Scope comparison covers every supported scope field, the observed target Git root,
request identity/expectation and coverage, timestamp ordering and future timestamps.
`scopeComparison: "matches-reported-fields"` is only a comparison, not native
freshness. Differences are reported in `invalidatedBy`; missing request IDs make
coverage partial. Matching older timestamps do not establish continuing validity,
and no time-to-live or durable approval is inferred. Changed or unverifiable
conditions always prevent reuse qualification.

The report emits only normalized supported fields and fixed diagnostic codes,
not raw request payloads, arbitrary JSON fields or authentication diagnostics.
Supply sanitized files: the report cannot redact secrets deliberately placed in
otherwise valid identifiers or filesystem paths.

The [bounded native probe plan](permission-probe-plan.md) describes the proposed
local verification for #111. #110 prepares this plan and reporting only; neither
closing it nor passing these automated tests executes or completes verification.

## Supported metadata and limits

The tracker binding comes from `docs\agents\issue-tracker.md`, not the Git host.
The supported convention is the existing `# Issue tracker: GitHub` heading and
`GitHub Issues for ` followed by a backtick-quoted `owner/repo`. Only GitHub Issues
on `github.com` are checked, using the existing authenticated `gh` command:
repository metadata and one bounded Issues-page GET. Unsupported configuration,
failed reads and unverifiable responses are explicit observations/blockers.
Authentication diagnostics are not copied into the report.

Skill inspection reads metadata files without executing skill bodies or starting
Copilot. Sources include project `.github\skills`, `.agents\skills` and
`.claude\skills` folders; personal skills under `COPILOT_HOME` (default
`~\.copilot`) and eligible `~\.agents\skills`; installed-plugin manifests; and
absolute `skillDirectories` settings. Within project sources, the documented
folder-kind and nearest-ancestor order applies.

The reader supports simple top-level name/invocation frontmatter scalars,
including single- or double-quoted keys, and the
observed installed-plugin registry/explicit manifest skill-folder shape from
Copilot CLI 1.0.116. Malformed or unsupported metadata is not a missing-plugin
diagnosis. Flow mappings, merge keys and duplicate invocation fields are
unverifiable rather than assumed to omit restrictions. Indented values are
supported below block-scalar descriptions or nested mappings, not simple scalars.
Visible disabled skills/plugins and ignored locations remain distinct
from missing installation. Project disabled settings are conservative visible
blockers, not proof of effective trust or current-session configuration.

Cross-source duplicate names, unverifiable `COPILOT_SKILLS_DIRS` discovery and
`COPILOT_PLUGIN_DIR_ONLY` without a verified explicit native directory scope fail
instead of guessing the active catalog. In-session flags, loaded catalog,
account/session context and managed policy remain unattested. A JSON report is a
fresh observation, not a reusable permission-safety certificate.

Preflight performs no install, login, dependency/SDK/model refresh, tests,
tracker mutation, native permission probe or remediation. Git observations use
`--no-optional-locks` to avoid optional index writes, `--no-lazy-fetch` to prevent
implicit object fetching, and command-scoped `core.fsmonitor=false` to prevent
monitor callbacks or automatic daemon startup without changing Git configuration.
Git 2.48+ provides these controls; older versions can interpret boolean monitor
settings differently
([Git configuration reference](https://git-scm.com/docs/git-config#Documentation/git-config.txt-corefsmonitor)).
Index and attribute reads precede status. Explicit filter attributes (including
LFS, ambiguous literal values and disabled attributes) and submodules block
worktree observation rather than executing conversion
or nested-repository callbacks, or disabling filters and reporting false changes.
Global filter configuration alone does not block an unfiltered project. Inspect
unsupported worktree state separately with authorization. Configuration must
remain stable during this observation; it is not an atomic permission boundary.
Remote URLs and credentials are not emitted. Guidance and a failing status do
not intercept arbitrary native calls.

The automated seam is this public command, exercised by
`scripts\test-workflow-readiness.ps1` with temporary project/user trees and
controlled external-command records. These tests are included in the existing
`scripts\test-all.ps1` runner. File/worktree preservation and mocked tracker
observations are automated behavior evidence, not native permission enforcement.
