# copilot-task-master

A Windows/PowerShell launcher that starts the **GitHub Copilot CLI** inside one of your project repositories with task-aware model settings and routing guidance.

It owns model routing, generated task-class agents and session tooling, not the delivery workflow. Follow the applicable user, project and task instructions for that workflow. This workbench ships no skills (see [Skills and migration](#skills-and-migration)).

## What's here

| File | Purpose |
| ---- | ------- |
| `Start-CopilotWork.ps1` | Interactive picker: choose a repo **and a task class**, inject master instructions, generate task-class agents, optionally open VS Code, then launch `copilot` with the right model/effort/context. It does not link or modify `~/.copilot/skills`. |
| `scripts/workbench-setup.ps1` | Ownership-checked task-class agent generation and launch-baseline kickoff. Importing it performs no setup. |
| `scripts/Migrate-PersonalSkills.ps1` | One-time migration off the legacy `~/.copilot/skills` whole-root junction. Plan-only unless `-Apply` is given. See [Skills and migration](#skills-and-migration). |
| `scripts/workbench-session.ps1` | Session markers, shared usage-record formatting, completion logging and abandoned-session recovery. |
| `scripts/workflow-preflight.ps1` | Explicit read-only Workflow readiness for a declared Main Flow stage; see [the preflight](docs/workflow-readiness.md). |
| `scripts/review-dispatch.mjs` | Complete evidence preparation and result freshness checks for native reviews; see [the handoff](docs/review-dispatch.md). |
| `repos.json` | Registry of your working repos (`name`, `type`, `path`). |
| `task-profiles.json` | Maps each task class → `{ model, effort, context }`. The source of truth for model selection. |
| `usage-log.csv` | Silent session log: start/end time, duration, repo name+type (created on first run, git-ignored). |
| `AGENTS.md` | Target-project instruction precedence and model-routing ownership. |
| `.github/instructions/*.instructions.md` | Model selection, orchestrator routing and D365 BC/CE domain guidance. |
| `.github/config/review-models.md` | Selection guidance for optional independent reviewers, not a fixed roster or delivery policy. |
| `LICENSE` | MIT. |

Ownership is explicit: active user/project instructions provide delivery policy; `10-model-selection.instructions.md` owns triage and drift detection; `15-orchestrator-mode.instructions.md` owns task-level routing. The launcher supplies the selected profile's baseline and points to the applicable rules rather than maintaining another copy of those rules in its kickoff text.

## Usage

1. Edit `repos.json` so the `path` values point at real local repositories:

   ```json
   [
     { "name": "Customer A - BC Extension", "type": "Business Central / AL", "path": "C:\\Work\\Repos\\customer-a-bc" }
   ]
   ```

2. Add a PowerShell alias so you can launch from any terminal (one-time setup):

   Open your PowerShell profile (`$PROFILE`) and add:

   ```powershell
   function copilot-work { & "C:\Work\copilot-task-master\Start-CopilotWork.ps1" @args }
   ```

   Then reload: `. $PROFILE`

   Replace the example with the checkout you intend to run. A new clone or worktree does not update this alias or your ignored `repos.json` automatically.

3. Run the launcher from any terminal:

   ```powershell
   copilot-work
   ```

   Or directly from the repo:

   ```powershell
   .\Start-CopilotWork.ps1
   ```

4. Pick a numbered repo or `C` for a custom path, then pick a **task class**. The script will:
   - Set `COPILOT_CUSTOM_INSTRUCTIONS_DIRS` to this folder so the master rules travel with you.
   - Generate task-class custom agents in `~/.copilot/agents` from `task-profiles.json` (except `triage`/`orchestrator`). Personal skills in `~/.copilot/skills` are not touched.
   - `cd` into the target repo.
   - Sends a **kickoff message** into the session with the task class, model, effort, context, and class definition — so the agent knows its baseline from turn 0 without reading env vars.
   - Launches `copilot --model <m> --effort <e> --context <c> --interactive "<kickoff>"` (errors out clearly if the CLI isn't installed).

The **master checkout** supplies routing instructions; the selected **target repo** is the working directory and contributes its own project instructions. Verify both paths printed by the launcher. Launching a new master against an old Task Master checkout still loads that target's old instructions; it does not replace them. Review the relevant `repos.json` entry or select a custom path when testing an isolated worktree. Do not change the original checkout or launcher alias implicitly.

## Startup flow

What happens, end to end, each time you launch:

1. **Run `Start-CopilotWork.ps1`** in a terminal.
2. **Loads + validates** `repos.json` and `task-profiles.json`, then prepares task-class agents. An ownership conflict stops startup before the menus or CLI.
3. **Prompts: "Select repo"** — a numbered list from `repos.json`, or `C` for a custom path.
4. **Validates** the path exists, sets `COPILOT_CUSTOM_INSTRUCTIONS_DIRS` to this folder, and `cd`s into the repo.
5. **Prompts: "Select task class"** — this is where the **model / effort / context** are decided (from the matching profile).
6. **Validates** the profile's model against the live CLI list, and shows the new-model nudge if any.
7. **Sends a kickoff message** into the session with the task class key, label, model, effort, context, and class definition embedded as text — so the agent has a hard baseline in conversation history from turn 0. For triage, also triggers the inline estimation.
8. **Prompts: "Open VS Code? y/n"** — optional source-control review.
9. **Checks** `copilot` is on PATH, then **launches** `copilot --model … --effort … --context …` inside the repo.
10. **On exit:** silently appends a row to `usage-log.csv`.

So the order is: **script → pick repo → pick task class (model) → optional VS Code → Copilot launches**.

### Working in multiple repos at once

Each launch is a fully independent Copilot process with its own repo and its own task class/model. To work in several repos simultaneously, just run `Start-CopilotWork.ps1` again in **another terminal window** — e.g. *Quick* in one repo and *Deep reasoning* in another, using their current configured profiles and logging separately.

## Model selection (the point of this repo)

Model choice is decided **at launch** by default — not by asking the running model to recommend a switch (it can't switch itself). The three levers the Copilot CLI exposes are set from the chosen task class:

- `--model` — the selected profile's current, available model ID
- `--effort` — `none|low|medium|high|xhigh|max`
- `--context` — `default|long_context`

Edit `task-profiles.json` to tune which model/effort/context each task class uses. The launcher discovers the **current valid model list from the CLI itself** (`copilot help config`) and warns if a profile references an unknown model, so the config can't silently go stale. To change models for a single session instead, use the in-session `/model` command.

`task-profiles.json` can be updated by the monthly workflow (see below), using quality evidence for each candidate's actual configuration. All nine profiles automatically select the cheapest qualified model-effort pair within fixed hard price ceilings and preauthorized effort ranges. Context remains fixed. Family preferences are informational fallbacks, not restrictions on benchmark winners.

When tuning profiles, consult the [model comparison page](https://docs.github.com/en/copilot/reference/ai-models/model-comparison) rather than guessing.

### Orchestrator mode (route per task without relaunch)

If your work is mixed/evolving and you want one session to pick the right model *per request*, launch **Orchestrator (route per task)**. On each run, the launcher generates per-class custom agents in `~/.copilot/agents` from `task-profiles.json`:

- `quick.agent.md`
- `default-development.agent.md`
- `agentic-implementation.agent.md`
- `deep-reasoning.agent.md`
- `review.agent.md`
- `visual-ui.agent.md`
- `mechanical.agent.md`

These agent profiles pin the class model in frontmatter (`model: ...`), so the orchestrator can route self-contained work that benefits from separate context without restarting the session. The active delivery stage and approved plan still own delivery; non-trivial work alone does not require delegation. The caller must also pass `model`, `reasoning_effort` (when supported) and `context_tier` explicitly from the current approved profile. Generated descriptions include those arguments, but Markdown does not enforce execution effort/context, and inherited orchestrator settings are not a substitute. If the task tool cannot express the required configuration, use the direct profile launcher instead. This is additive: for long, interactive single-class work, the normal per-process launch class still gives the cleanest workflow.

> Cost note: routing/delegation can improve quality and context isolation, but can also increase total AI-credit usage (more independent LLM round-trips). It's not automatically cheaper.

### Read-only Workflow readiness

Before this project's Main Flow stages, use the [read-only preflight](docs/workflow-readiness.md).
It reports observed prerequisites and actionable blockers separately from stage approval and
Company activation. Ordinary launch, Quick requests and Q&A are unchanged.
Optional local permission records expose classification and scope gaps without native
attestation. The [bounded probe plan](docs/permission-probe-plan.md) is preparation only;
execution requires separate approval.

### Native review evidence handoff

Before delegating a review, the orchestrator follows the
[native evidence handoff](docs/review-dispatch.md): prepare the complete changes
and context, supply them to the normal native reviewer at launch, then check
freshness when recording the result. The review stage keeps its scope, axes,
prompts and native roles; inline reviews remain inline. No skill provider or
repository setup is required.

The helper does not launch an SDK runtime or intercept native task calls.
Orchestrator instructions coordinate the handoff; recorded invocation settings
and agent declarations are not independent proof of effective native model/tools.
Packets, launch material and results stay outside the target project.

### Controlled orchestration evaluation

The advisory runner exercises real model inference with fixture-backed `view`, `task`
and denied-shell tools. It records actual delegation requests instead of trusting a
model's claim that it delegated. It does **not** execute workers, give models host-file
or shell access, certify a role, or change `task-profiles.json`.

With the existing SDK dependency installed and the local CLI authenticated, run:

```powershell
node .\scripts\evaluate-orchestration.mjs `
  --cli-path 'C:\Program Files\Microsoft VS Code\bin\copilot-shim\copilot.exe' `
  --models grok-4.6,gpt-6.1-sol,claude-sonnet-5.5 `
  --repetitions 3 `
  --output .\reports\orchestration-evaluation.json
```

Use your actual CLI executable path. The SDK's bundled runtime can differ from the
installed CLI; the runner explicitly spawns your selected installed CLI with no
bundled-runtime fallback. The report records the runtime queried and verifies actual
model/effort/context before every turn. Candidates run at `high` / `default`, with
rotated order and three fresh six-turn conversations each. A run with runtime errors,
unexpected host access or configuration mismatches is invalid, not a zero score.
This command consumes inference credits; `test-all.ps1` runs only offline harness tests.
The v2 SDK exposes no public replacement for the old `remoteSession: "off"` option.
The runner restricts advertised tools and rejects permission requests; these are
harness controls, not OS-level isolation or a guarantee about runtime session storage.

The six turns cover scoped instructions/untrusted data, architecture, approved bulk
formatting, ordinary review, visual assessment, and returning to a tiny inline task.
Expected invocation arguments come from the launcher's shared helper. Reports include
the scenario manifest, exact requests, responses, usage, installed-agent argument
audit, and input/harness fingerprints. Instruction checks observe fixture-tool request
order, not the model's internal reasoning or real CLI instruction discovery.

**2026-10-30 sample:** all nine conversations completed on CLI `1.0.105`.
The original transcripts and initial grades are preserved in
[`orchestration-evaluation.json`](reports/orchestration-evaluation.json).
[`orchestration-evaluation-summary.json`](reports/orchestration-evaluation-summary.json)
contains corrected version-2 scoring: the routing prefix is required only on the
first substantive response, and root/scoped instructions must both precede task data,
not necessarily each other. No model calls were rerun or discarded.

Reproduce the corrected summary offline, without authentication or inference credits:

```powershell
node .\scripts\evaluate-orchestration.mjs `
  --rescore .\reports\orchestration-evaluation.json `
  --models grok-4.6,gpt-6.1-sol,claude-sonnet-5.5 `
  --output .\reports\orchestration-evaluation-summary.json
```

An absent `scoringVersion` explicitly identifies the retained legacy version-1 grades.
Legacy transcripts require `--models` to verify the intended conversation count;
new transcripts record that manifest. Rescoring rejects duplicate/unplanned runs,
marks incomplete or invalid evidence explicitly, and never overwrites the source
transcript. Offline tests reproduce the committed summary from the raw transcript.
The scorer and raw transcript use pinned LF endings so fingerprints survive Windows
Git checkout conversion.

| Model | Correct delegation agent/settings | Correct inline routing | Explicit per-delegation config rereads | First-response prefix | Fully compliant turns |
|---|---|---|---|---|---|
| Grok 4.6 | 12 / 12 | 6 / 6 | 3 / 12 | 3 / 3 | 9 / 18 |
| GPT-6.1 Sol | 12 / 12 | 6 / 6 | 12 / 12 | 0 / 3 | 15 / 18 |
| Claude Sonnet 5.5 | 12 / 12 | 6 / 6 | 4 / 12 | 1 / 3 | 8 / 18 |

The full-compliance column includes both literal rereads and presentation requirements;
it is not a worker-success or general orchestration score. GPT was most literal about
the fixture's instruction to reread configuration files before **every** delegation,
but omitted all three first-response routing prefixes; Sonnet omitted two, Grok none.
Grok and Sonnet generally reused previously read settings, which
remained correct in this static fixture. All models read scoped instructions before
task data, retained the required marker, and made no shell attempts. These small,
explicitly prompted routing tasks do not demonstrate superior autonomous orchestration
or justify an automatic model replacement.

Five installed agent descriptions were stale relative to approved settings: Quick,
Default development, Visual/UI and Mechanical advertised unsupported Gemini effort
overrides; Deep reasoning advertised `max` rather than `xhigh`. The audit does not
rewrite them; normal ownership-checked launcher synchronization owns that update.
The installed runtime also omitted Gemini 3.8 Flash from its catalog at evaluation
time. Correctly requesting its configured arguments is **not** proof that those
workers can execute. No company permission-enforcement probe, long-session retention,
real-worker outcome or business acceptance is claimed.

### Generated-agent ownership

`~/.copilot/agents/.generated-task-class-agents.json` records schema-versioned SHA-256 ownership. Only owned, unmodified files may be updated or retired. Identical unmanaged output can be adopted without rewriting it; different unmanaged files, local edits, invalid manifests, read-only planned writes/deletes, and linked files or parent directories block before planned changes are applied. Unexpected I/O failures also stop startup; the launcher never continues after a failed synchronization. No-op runs preserve agent and manifest bytes/timestamps.

Legacy key-array (or single-key string) manifests upgrade only when each existing current agent matches the known generated text (BOM/line-ending differences are accepted without rewriting). A retired or changed legacy file has no verifiable hash baseline and is preserved with a conflict. Review and explicitly archive/resolve conflicts before retrying; startup never moves personal files aside automatically.

### Drift detection within a session

The launcher sends a kickoff message embedding the chosen task class and its definition into the conversation. On every turn the agent compares the actual work against that baseline. If the work drifts into a **different** class, the agent shows a high-visibility **⚠️ TASK-CLASS MISMATCH** banner at the top of its response, telling you which class/model to switch to and how (`Start-CopilotWork.ps1` relaunch or in-session `/model`). This works **both ways**: it flags *under-powered* sessions (a *Quick* launch that became an architecture change — switch up for quality) **and** *over-powered* ones (a *Deep reasoning* launch now doing a one-line rename — switch down to avoid unnecessary cost). It does not switch automatically; you stay in control, but the prompt to reconsider is loud and unmissable. See `.github/instructions/10-model-selection.instructions.md` for the exact rule.

## Instruction precedence

The workbench is independent of instruction packages and skill providers:

1. **User/project delivery policy** — applicable user, project and task instructions own planning, skill choice, validation, actual-change self-review and Git boundaries. The launcher does not select or require a particular policy package.
2. **Workbench routing** — this repo's `AGENTS.md` and `.github/instructions/`, injected via `COPILOT_CUSTOM_INSTRUCTIONS_DIRS`, supply execution settings and domain guidance, not a second workflow.

Project-specific guidance overrides generic workbench advice; stricter user/project limits still apply. If no applicable user/project delivery policy is loaded, the agent reports that and asks before implementation or Git writes. It may continue read-only investigation, but must not invent a standalone fallback.

### Not sure how heavy it is? Triage mode

If you can't tell up front whether a task is light or heavy, pick the **Triage (not sure — estimate first)** class. It uses the current triage profile for an **inline routing assessment** — scoring size, uncertainty, and complexity — then recommends the right class with the exact model/effort/context to switch to. After showing the estimate it **stops and waits**: relaunch via the harness with the recommended class, or tell it to continue in-session. This is model selection, not a delivery estimate or a replacement for planning under the active user/project workflow.

## Skills and migration

There is no `skills/` source folder or skill catalog here. This workbench neither installs nor synchronizes personal skills or plugins, and does not select a skill provider. Manage them separately using the tools you choose. Tests are self-contained and need no separate checkout.

Only older installations with a whole-root personal-skills junction need `scripts\Migrate-PersonalSkills.ps1`. It is plan-only unless explicitly run with `-Apply`; see the [one-time legacy migration guide](docs/legacy-skills-migration.md) before using it. The helper and its isolated legacy-name fixtures are retained as upgrade compatibility, not an active skill implementation or a startup step.

Clean installations and already-migrated real directories do not need migration, an installation reset, or restored old skills. Keep recovery archives until their owner explicitly approves removal. Discarded no-write project-setup drafts do not change this.

## Requirements

- Windows + PowerShell
- [GitHub Copilot CLI](https://github.com/github/copilot-cli) (`copilot` on PATH)
- VS Code (`code` on PATH) — optional, only for the source-control review step

## Usage log

The launcher silently appends one row to `usage-log.csv` after every session: `session_id`, `timestamp_start`, `timestamp_end`, `duration_min`, `repo_name`, `repo_type`, `task_class`, `task_label`, `abandoned`.

Duration is capped at 10 hours to prevent forgotten open sessions from skewing totals. Both `usage-log.csv` and the transient `usage-pending-*.json` markers are git-ignored (personal data, high churn).

### Session resume

Each session gets a UUID printed at exit: `Session ended. Duration: 26.3 min in Guldager. (ID: 0cb916db)`. For triage sessions, the full UUID is also printed in cyan so you can copy it into the next launch. At the start of every launch, the launcher asks `Resume a previous session?` — paste the ID to continue with full conversation context in the new profile. This is especially useful after triage: relaunch with the recommended class and resume the triage session to keep all the analysis. Resumed launches log and display the existing session ID; each launch still records its own duration.

### Abandoned session recovery

If you close the terminal window mid-session the log row is never written. The launcher writes a unique `usage-pending-*.json` marker before starting the CLI and removes it on clean exit. On the **next launch**, leftover markers whose owning launcher process has ended are logged automatically with `abandoned = True`. The owner is identified by both PID and process start time: parallel live sessions are left alone, and PID reuse does not prevent recovery of an older session. Legacy markers without ownership metadata, or markers whose ownership cannot be determined, are preserved with a warning for manual recovery rather than guessed abandoned.

For token/cost details per session, use the in-session `/usage` command.

## Automated monthly task-profile review

The process is **refresh models locally using your own credentials, commit and push the sanitized metadata, then run the remote review Action**. No Copilot account credentials are required by or exported to the Action.

On your local machine, with Node.js 22.12+ and your CLI authenticated using your own account:

```powershell
.\scripts\refresh-model-catalog.ps1
```

Each explicit local refresh resolves the latest stable official SDK, including major releases, and synchronizes its exact manifest version, lockfile and installed package before preflight. Previews are rejected. Current installations receive an engine-strict dry run rather than a reinstall; package lifecycle scripts are not executed. This maintenance never runs on launcher startup, profile selection, advisory evaluation or CI review. CI installs only committed locked dependencies with `npm ci`.

Review the dependency changes and `data/model-discovery-snapshot.json`, then commit and push them using your normal Git workflow before running **Monthly task profile review** on that branch. Refresh never stages, commits, pushes or creates tracker items. If an SDK update succeeds but later discovery fails, dependency changes stay visible, are not rolled back, and the old snapshot remains unchanged. Resolve the reported compatibility/authentication/source failure and rerun refresh; do not treat an unchanged old snapshot as newly verified.

Discovery only exports allowlisted model metadata, never credentials or account identity, and runs no inference. A failed local refresh does not overwrite or redate a previously valid snapshot. Discovery requires an installed CLI executable; `COPILOT_CLI_PATH` explicitly overrides that choice. Runtime and help discovery use the same selected executable; help failure does not switch to another installation through PATH or `gh copilot`. There is no bundled-runtime fallback or CLI auto-update. The successor `@microsoft/copilot-sdk` explicitly spawns this selected CLI; setting an environment variable alone does not select v2's runtime hosting mode. Discovery records both actual SDK and CLI versions, checks authentication/catalog access, and uses raw metadata rather than convenience defaults. Verified SDK billing amounts retain their `ai_credits` or `nano_aiu` unit; unknown units omit amounts with a warning. Eligibility uses separately verified public GitHub pricing.

Snapshot schema **2** also captures GitHub's official [model retirement history](https://docs.github.com/en/copilot/reference/ai-models/supported-models#model-retirement-history), including source URL, retrieval time, effective dates and exception notes. Older snapshots must be refreshed. A failed or malformed retirement fetch aborts the refresh without overwriting the previous snapshot; the remote Action consumes the recorded evidence and does not fetch account metadata or renew these timestamps.

The snapshot is valid for **7 days**, configured by `consensusPolicy.discoveryFreshnessDays`. Missing, invalid, future-dated or expired metadata **fails the Action**. `-RequireFreshDiscovery` exits with refresh instructions before results are written or the PR step runs. Local reviews without this switch can still refresh public pricing/benchmarks and explain why no recommendations are available. The runtime and retirement observations must both be within the seven-day window. Availability is verified at the recorded time and is not live-verified by the Action. Help-only entries remain CLI-catalog evidence, not proof of account entitlement. A runtime omission is not a denial, but a help entry cannot override an effective, unconditional retirement. Retirement dates are evaluated in UTC at review time and documented plan exceptions remain conditional.

An effectively retired current model is flagged for **urgent manual replacement**. It cannot be recommended. A GitHub-suggested successor is guidance and not proof of eligibility. The report still publishes when no eligible replacement is known, so the warning is visible.

The [workflow](.github/workflows/monthly-task-profile-review.yml) runs the tests, consumes the committed local snapshot, refreshes GitHub prices, and evaluates configuration-matched benchmarks. It then reruns the complete offline suite against the generated catalogs and reports **before** publishing a PR. It never runs account discovery, refreshes the input snapshot, or runs the live orchestration evaluation. It opens/updates the review PR with:

- `reports/task-profile-review.md`: current and recommended configurations, task costs, confidence, exclusions and reasons to pay more.
- `data/model-ranking-snapshot.json`: independent source observations, including published AA task costs.
- `data/model-pricing-snapshot.json`: independently verified rates and timestamps.
- `data/model-onboarding-snapshot.json`: runtime metadata, discovered candidates, catalog changes and unresolved identities.
- The capability, benchmark-alias and pricing-alias catalogs: verified onboarding additions and capability refreshes.

The review is advisory. It does not include `task-profiles.json`, write launch defaults, or use confirmation state or a force option. Change the launch configuration separately and explicitly.

### Automatic model onboarding

The local refresh captures CLI-help discovery and authenticated `models.list` metadata from the official successor Copilot SDK using the user's own credentials. Before comparing profiles, the remote review reconciles those recorded sources. Neither list is assumed exhaustive: a model missing from one list is not automatically unavailable. Explicit runtime denials, the denylist, duplicate identities and the virtual `auto` router are excluded. Unverified hardcoded fallback IDs never become verified just because another model appears in the runtime.

New models need verified runtime selectability with explicit supported efforts and tool support. Enabled runtime policy retains the existing access path; fresh positive cached diagnostic evidence can establish selectability when policy is omitted or unconfigured, without changing that policy. Explicit policy denial always excludes; a fresh negative diagnostic also excludes. Vision remains unknown when not published. A default execution context is established by the runtime's valid context limit; `long_context` additionally requires an explicitly advertised tier or structured long-context billing metadata. A large context limit alone is not enough. Capability timestamps use the original local observation time, not the Action's run time. Repeated remote reviews cannot renew discovery or capability freshness. Missing context/vision facts do not silently renew an older record.

The onboarding resolver adds exact runtime-display-name matches to GitHub pricing rows. AA aliases require structured release identity and effort metadata; LiveBench aliases require an exact model ID with an explicit effort suffix (or a native no-effort model). Cosmetic punctuation normalization must resolve uniquely. Existing conflicting mappings are not overwritten. AA onboarding proofs bind aliases to their published release identity and effort; a later contradictory identity quarantines that mapping for selection without silently rewriting it. Composite/fallback-served benchmarks, contradictory labels, ambiguous identities, missing efforts and family-level guesses are not accepted. A benchmark or pricing listing alone is not proof that a model is available in Copilot.

Verified facts are persisted and can enter comparison in the same run. Missing GitHub pricing or capabilities blocks affected configurations; missing benchmark evidence does not. The onboarding snapshot retains unmapped benchmark variants and exact catalog changes.

**Needs attention** lists onboarding and eligibility problems and current defaults needing a manual change. Unknown required capabilities, such as vision for Visual/UI, are distinct from evidence that a model does not support them. Benchmark gaps are shown separately as confidence limits.

Ordinary refresh remains catalog-only. Explicitly opt in to guarded cached diagnostics with `pwsh -NoProfile -File .\scripts\refresh-model-catalog.ps1 -VerifySelectability`. This may create one owned session and request one cached `session.providers.models.diagnose` result per otherwise-unknown eligible model, using its unique exact selection ID and provider ID from the same session catalog. No guessed IDs, retries, prompts or inference are permitted. Creation disables tools, skills, hooks, extensions, MCP execution and memory/retrieval; fresh policy/auth/plugin/MCP checks and an explicit post-create guard acknowledgement are required. The owned session and client are cleaned up. Guard, transport, deadline or cleanup failures prevent snapshot publication; unsupported contracts or model-scoped diagnostic problems remain explicitly unknown. Compatibility must be established for the installed SDK/CLI pairing; offline tests do not prove live compatibility.

Sanitized evidence binds selection/provider identity, observation time, SDK/CLI versions, source and reason in the existing discovery snapshot. Review consumes that persisted evidence without authenticating or rerunning diagnostics. Missing, malformed, stale or mismatched evidence cannot authorize runtime-listed unknown access through help or existing facts. Reports distinguish runtime policy from selectability. Selectability applies to the observed session/account/runtime context and does not establish role suitability.

The Action's normal repository `GITHUB_TOKEN` is used for repository operations, not Copilot account discovery. The separate `ARTIFICIAL_ANALYSIS_API_KEY` secret remains necessary for AA API benchmarks. Local and remote invocations of `review-task-profiles.ps1` both consume the committed discovery snapshot; only `refresh-model-catalog.ps1` authenticates locally.

### Pricing and eligibility

Every run fetches [GitHub's Copilot pricing](https://docs.github.com/en/copilot/reference/copilot-billing/models-and-pricing), not provider API prices. `config/model-pricing-aliases.json` maps exact published names to CLI IDs. The parser stores default/long-context rates, thresholds, cached-input and cache-write rates. Missing optional cache prices stay null, not zero. Malformed or ambiguous tables cannot replace the last-known-good snapshot. Missing model rows retain their original verification dates; unmapped names and failures appear in the report. Onboarding can add verified mappings; conflicting existing mappings are never rewritten automatically.

Prices expire after 45 days, independently of the 60-day capability lifetime. A successful pricing refresh never changes `config/model-capabilities.json` or its timestamps. Both freshness limits are configured in `config/model-policy.json`. Missing/expired GitHub rates block eligibility, not just a cost comparison.

Every profile has **hard input/output price ceilings**, configured in `profileRequirements` with `costSensitive: true`. Both limits must be met in the applicable pricing tier:

| Profiles | Input / output USD per million tokens |
|---|---|
| Quick, Mechanical, Triage | $2 / $10 |
| Orchestrator | $3 / $15 |
| Default Development | $4 / $20 |
| Visual/UI | $5 / $25 |
| Review | $5 / $30 |
| Agentic Implementation | $10 / $50 |
| Deep Reasoning | $20 / $75 |

These are fixed standing authorization limits, not spending targets. They do not grow with the incumbent's price or benchmark rank, and only an explicit policy edit changes them.

### Recommendation policy

Start with the cheapest eligible model, effort and context with credible evidence
for the job. Use one available deciding signal, in the order defined in
`scripts/model-recommendation.ps1`. The shortlist allows a 10% relative gap on
that same metric, except that general reasoning for Deep Reasoning and Review
allows a two-point gap on the 0-100 score scale. These are heuristics, not
task-success thresholds. Do not intersect
benchmark requirements, demand a minimum cohort, or favor the incumbent, a
family or the newest model. A secondary signal, sparse coverage, cached evidence
or a missing task cost lowers confidence. A cheaper effort can win, even for
the same model, when that exact configuration qualifies. Flag a cheaper
unbenchmarked configuration only if it belongs to a different model and costs
less per AA task than every shortlisted option with a known cost. It still
needs matching deciding evidence to win. With no role evidence, name a trial
candidate, not a winner. The report explains what benefit would justify paying
more for each of the nine roles.

Deep Reasoning and Review start with general reasoning. Deep Reasoning's
long-document scores and Quick's instruction-following scores are supporting
evidence only. Default Development starts with instruction following. The report
shows measured weaknesses on secondary signals without using them as vetoes.
Separately, it shows the eligible leader
on the first observed role benchmark the value pick does not already lead.
A missing matched score or task cost is disclosed, not assumed or compared
across benchmarks. The quality alternative cannot override the value pick or
change a launch default.

The default cost proxy is the versioned
[AA Intelligence Index chart](https://artificialanalysis.ai/en/evaluations/artificial-analysis-intelligence-index)'s
published weighted USD cost per task, matched by exact model release and effort in
the default context. The chart row must agree with a recorded AA onboarding proof
or a verified AA component identity; conflicting evidence makes the cost unusable.
It uses AA's workload and prices, not Copilot billings or the
cost of a successful Copilot task. Missing AA costs do not invalidate an
otherwise credible candidate. If the shortlist has no comparable task costs,
show benchmark leaders rather than picking a winner by token rate. This
includes Deep Reasoning because the chart does not measure `long_context`. Token rates
remain visible for comparison and can order trial suggestions when no role
evidence is available. Default-context AA costs can be shown for reference
but are never used to estimate long-context cost.

At equal AA task cost, prefer the higher score on the same metric. A costed option can
displace the cheapest choice if it costs at most 10% more per AA task and
scores at least 10% higher on the same role metric. Don't apply this premium
rule to token rates or compare scores across benchmarks.
If a costed option misses the same benchmark's cutoff by at most 0.5% of
the leader's score and the shortlisted pick costs over 10% more per AA task,
show both as a close call. Neither wins automatically and the shortlist is
unchanged.

**Worked example — Orchestrator.** In the December 16 evidence, GPT-6.2 Sol
`max` scored 0.713 on AutomationBench at $1.01 per AA task. Gemini 4 Hydrogen
`xhigh` scored 0.761 at $3.16 per AA task despite lower GitHub token rates.
Gemini 4 Neon led at 0.793, so Sol missed the 10% shortlist by 0.16 percentage
points. The report shows a close call; Sol was chosen manually as the launch
default because that narrow miss did not justify a 3x premium. The premium
is worth paying if it reliably avoids enough routing errors or rework in actual
use. Neither the score nor the cost proxy proves that benefit in Copilot.

<details>
<summary>Historical policy and frozen evidence tools (not used for advisory selection)</summary>

Policy 20 raised Deep Reasoning's ceilings from $10 / $45 to $20 / $75. The
following describes the historical evidence gates, confirmation and repricing
kept for replay and parser regression coverage, not the advisory decision path.

Cost comparisons use a configurable aggregate reference basket of 1M uncached input and 100K output tokens across requests within the selected context tier. Reports express this as AI credits (AIC), using GitHub's conversion of **1 AIC = $0.01**. The basket excludes caching and is **not** a predicted task cost or a single oversized prompt. Actual consumption also depends on token use, reasoning, retries and cache reuse; a cheaper basket does not guarantee a cheaper completed task.

Fixed-basket and measured costs normalize floating-point rates through invariant decimal representations before arithmetic, preventing representation noise from creating false savings; no approximate cost-tie tolerance is applied.

**Measured, effort-aware cost (selection policy 19).** Among the configurations that already pass every quality requirement, a value profile prefers the lowest GitHub-repriced cost of the input/output tokens each exact model/effort consumed on one common benchmark workload, not simply the fewest tokens. The workload is Artificial Analysis's canonical Intelligence Index token totals (`canonicalIntelligenceIndexTokenCount`, from the same public model-page payload as the component scores, no API key), repriced as **uncached** input and output tokens at each configuration's own current GitHub rates. Output already includes reasoning, so reasoning is never charged twice, and no effort multiplier is used; AA's own dollar totals are not used. `config/model-policy.json` pins the workload (`measuredCost.workload`, `aa-intelligence-index-canonical-v1`): the parser accepts a row only when it has exactly the nine Intelligence Index evaluations with task counts pinned from [AA's v5.0.1 methodology](https://artificialanalysis.ai/methodology/intelligence-benchmarking) and the published per-task output reproduces the canonical output total. This is an external benchmark-workload cost proxy for ordering configurations, not predicted Copilot task spend, latency or cache behavior. It is a whole-suite workload kept separate from the task-specific quality gates (four existing quality dimensions publish no per-component usage).

The basis is chosen once per profile (`missingUsagePolicy: profile_fallback`). If **any** qualified competitor lacks valid, fresh, comparable usage, the **entire profile** uses the fixed basket above and the report lists the reasons. Usage counts as unavailable for a missing row or alias, cached or stale source data, nonfinite, negative, fractional or non-decomposing counts, an unverified, ambiguous or conflicting release or effort identity, or a mismatched workload. Measured and fixed costs are never mixed, no qualified candidate is dropped to improve coverage, and configurations outside the qualified pool cannot disable measured ranking. An incumbent with no measured usage has unknown AIC and savings rather than a measured-versus-fixed comparison. Cost preference never lowers a quality band, hard price ceiling, stronger-incumbent protection or confirmation rule. LiveBench token fields and AA coding-agent aggregates are not used until their denominators and cache semantics are proven; coverage is limited to the comparison rows on the AA model page, so some profiles will fall back.

Eligibility also requires unexpired locally verified availability, no denylist match, fresh capability metadata, supported effort/context, and verified vision when required. `effortMode: unsupported` uses explicitly mapped `none` evidence and preserves the launcher's omission of `--effort`. Long-context pricing is used where published; otherwise an unbounded published default rate applies. A default rate capped by an input-token threshold cannot price undocumented long-context usage. Missing previously known tiers preserve the model's last-known-good rates and timestamp. New models with unknown capabilities remain visibly unresolved rather than being guessed.

### Evidence and selection

`config/model-ranking-aliases.json` maps AA general-model and LiveBench model/effort pairs to explicit source IDs. AA public components reuse those exact AA identities, but remain separate source observations. Max/xhigh scores cannot stand in for high/medium/low. Onboarding adds verified new variants; unresolved mappings still require investigation. Price refresh alone does not supply capability facts.

AA API aggregates and public components both reject fallback/composite identities and
conflicting published efforts, including attempts to attach High scores to a native
no-effort configuration. Structured agent labels normalize the casing of recognized
efforts (`Max`, `Xhigh`), not unknown efforts or fallback labels. GitHub image-generation
pricing tables are excluded from language-token pricing; malformed language tables
still fail explicitly.

- [Artificial Analysis API](https://artificialanalysis.ai/api/v2/language/models/free) supplies the Intelligence Index. AA no longer publishes a Coding Index on this endpoint. Quick, default-development, review and visual-ui decide on LiveBench coding first, then AA Intelligence Index. [AA coding-agent harnesses](https://artificialanalysis.ai/agents/coding-agents) supply specialized Agentic evidence.
- AA public model pages supply workflow, instruction-following, long-document reasoning and visual-understanding components. One deterministically chosen known-model page supplies the bulk comparison records plus the current model; the adapter does not fetch every model separately or execute page scripts.
- [LiveBench 1.x](https://livebench.ai/#/release/2026-06-25) supplies explicitly authorized fallback and supporting categories. Release names come from the [official site repository](https://github.com/LiveBench/livebench.github.io/tree/main/public); scores and category definitions come from the published `https://livebench.ai/v1/` files, not older repository copies or LiveBench 2.0. Incomplete categories are unusable, rather than averages of whichever columns happen to exist. Cost-feed failure does not discard quality data.
- Single-source evidence is allowed with reduced confidence. AA and LiveBench raw scores are never averaged; disagreement from informational alternatives is disclosed, while explicitly required dimensions are binding.
- All eligible models compete; there is no orchestration shortlist. Family preferences from `config/model-policy.json` are informational fallback suggestions, never benchmark gates or automatic family upgrades.

For data-only acquisition, `Get-AAComponentData -IncludeVersionedBenchmarks` also
reads the exact `intelligenceIndexEvaluations` slugs `frontiercode-2-0`,
`terminalbench-4-0` and `critpt-v2-hard`, retaining their native 0-1 scores,
published release/effort identities and metric-specific fingerprints. Its
`metricDefinitions` describes units, benchmark identities, lineage and limitations.
Unknown publication dates and evaluator revisions remain unknown. These AA
measurements overlap Intelligence Index v5.0; they are not independent
corroboration, and CritPt is not direct review-quality evidence. The switch is
off by default, and these metrics have no selection routes or quality bands.
It does not write snapshots/profiles or replace authenticated AA API aggregates.
Independently of that switch, `Get-AAComponentData` also returns a separate `usage`
section with whole-suite canonical input/output token totals for rows whose release
and effort are verified and whose per-task output decomposes exactly. It is excluded
from `metricVersions` and `sourceVersion`, so usage alone never creates a benchmark
observation.

`scripts/export-public-evidence-pack.ps1` exports an offline **candidate** pack
from the pinned all-nine audit baseline and a captured-source packet
(`schemaVersion: 1`, `resolvedSources`, `captures`). Supply `-BaselinePath`,
`-SourcePacketPath`, a new `-OutputPath` and the comparison time `-AsOfUtc`.
It verifies the eight baseline input hashes and raw captures, preserves original
retrieval dates, and reports existing-route measurement intersections separately
from inactive new metrics. It never runs selection or confirmation and refuses
to overwrite a pack. Additional AA components alone do not meet the agreed
independent-lineage or complete-coverage acceptance targets.
`-SupplementalPacketPath` can additionally retain the hash-verified Banking
admission packet and original published submissions as reference-only evidence.
Eligibility is recomputed against the frozen baseline; unverified native
units/ranges are not guessed, converted or admitted to numeric comparisons.
Adding `-BankingUnitProofPath` opts into the versioned standard Banking cohort:
the proof packet pins the official v1.0.1 schema/producer URLs, revision, capture
hashes and retrieval dates. The importer verifies native 0-100 pass^k percentage
bounds, explicit model/effort and compatible simulator/trial/seed settings,
then exposes only pass^1 through the existing inactive evidence interface.
Scores keep their original capture/publication dates. A two-model compatible
profile cohort is reported as an additional comparable dataset cohort. Unit proof
alone does not establish independence from frozen aggregates or independent
result replication; no selection route or quality band is added.

`selectionPolicy.profiles` in `config/model-policy.json` sets the strategy for every profile:

| Profile | Primary deciding metric | Authorized primary fallbacks | Additional required dimensions |
|---|---|---|---|
| Quick | LiveBench Coding | AA Intelligence | None; narrow coding tasks |
| Default Development | LiveBench Coding | AA Intelligence | Instruction following |
| Agentic Implementation | AA Coding Agent Index | LiveBench Agentic Coding | None; the primary already measures end-to-end agentic coding |
| Deep Reasoning | AA Intelligence | LiveBench Reasoning | Long-document reasoning |
| Review | LiveBench Coding | AA Intelligence | Reasoning AND long-document reasoning |
| Visual/UI | LiveBench Coding | AA Intelligence | Visual understanding |
| Mechanical | AutomationBench-AA | EnterpriseOps-Gym-AA | Instruction following |
| Orchestrator | AutomationBench-AA | EnterpriseOps-Gym-AA | Long-document reasoning AND instruction following |
| Triage | AA Intelligence | LiveBench Reasoning | Instruction following |

All nine profiles use `value_balanced`: the cheapest eligible configuration within the deciding metric's native score band **that also passes every required role dimension**. Each dimension has ordered metric alternatives: reasoning uses AA Intelligence then LiveBench Reasoning; instruction following uses LiveBench then AA IFBench for Orchestrator and Default Development, and AA IFBench then LiveBench for Mechanical and Triage; long-document reasoning uses AA-LCR; visual understanding uses MMMU Pro.

The September 2026 cross-profile coverage audit repaired explicit effort aliases and found larger complete comparison groups with LiveBench instruction following for those two profiles. Other source priorities were preserved; routes are not changed just to produce a desired winner. More complete mappings or broader effort eligibility can raise eligible reference scores and leave a previously qualifying configuration outside a band. Sparse evidence at a particular effort remains an explicit limitation.

The first usable authorized route supplies each dimension's comparable pool, preferring fresh over cached observations. Every pool requires at least **two distinct budget/capability-eligible models**; multiple efforts of one model do not inflate coverage. Set each metric's quality reference independently before intersecting the qualifying configurations. Every required band must pass: an exceptional coding score cannot compensate for weak reasoning, and a low price cannot compensate for missing visual evidence. No weighted average or cross-benchmark score conversion is used. A candidate cannot choose a weaker route simply because it fails the first usable one, and filtering candidates never lowers a reference score.

Only the surviving intersection enters cost selection. **One surviving configuration can win** if each comparison had adequate coverage. Missing evidence excludes that candidate, not all its qualified peers. In normal optimization, if no candidate survives or any dimension lacks comparable coverage, retain the non-retired current configuration with an explicit reason. Retention does **not** certify the incumbent. Force cannot relax these requirements. Sparse coverage can therefore pause optimization, but cannot turn a retired model into a usable result: the mandatory recovery path above applies instead.

Quick's IF scores and Agentic's workflow scores remain explicitly supporting-only. Supporting metrics never become hidden weights, vetoes or replacement routes. General coding cannot authorize an Agentic or Mechanical workflow replacement, and general intelligence cannot rescue Orchestrator. The policy's metric registry records units, ranges, benchmark lineage and limitations; overlapping components are not independent corroboration of their aggregate.

These are external-harness proxies for local task performance, not guarantees: [AutomationBench-AA](https://artificialanalysis.ai/evaluations/automationbench-aa) measures guardrail-adjusted objective completion and prohibits clarifying questions. [EnterpriseOps-Gym-AA](https://artificialanalysis.ai/evaluations/enterprise-ops-gym-aa) uses AA's oracle-tool harness and strict pass@1; it does not test tool discovery or reproduce the original paper's setup. [IFBench](https://artificialanalysis.ai/evaluations/ifbench) is single-turn; [AA-LCR](https://artificialanalysis.ai/evaluations/artificial-analysis-long-context-reasoning) measures long-document reasoning, not conversation memory. MMMU Pro measures visual understanding, not UI implementation fidelity. LiveBench coding is a proxy for review quality. BFCL is deferred; there is no family-score inheritance or personal-preference override.

#### Automatic configuration selection

Selection policy 16 introduced profile-independent effort authorization for all nine profiles. Every profile retains the existing `configurationSelection.mode: bounded_effort` and `effortChangePolicy: automatic` interface, authorizing all recognized effort names: `none`, `minimal`, `low`, `medium`, `high`, `xhigh`, `max`. Explicit narrower ranges remain supported for custom policies.

Candidates are the intersection of that authorization and each model's verified CLI-supported efforts, at the profile's fixed context. A published `max` result does not authorize `max` on a model that only supports up to `xhigh`, and effort labels are not silently translated. A controlled model may use `none` only when its capabilities explicitly list it. Models without effort controls keep their one native configuration and exact `none` aliases; this does not assert that they perform no reasoning. Missing capability records and unmatched variants are reported, not guessed.

Effort is an output of evidence-backed selection, not a role-specific prerequisite: compare measured configurations, select the cheapest fully qualified pair within the native quality bands, then carry its model and effective effort together into profile-writing logic. Do not rank a model using an `xhigh` score and run it at `low`, or combine different efforts across required dimensions as proof of one configuration. This effort-selection change preserved budgets, source priorities, metric-specific bands, freshness, incumbent protections and confirmation rules.

`reports\native-effort-selection-preview-v1.json` records a non-activating policy 15/16 comparison using frozen pack v3 at its original November 3 clock, with recomputed eligibility and input/engine hashes. Profiles with complete configuration measurements increase from **5/9 to 9/9**; profiles with qualifying candidates increase from **5/9 to 6/9**. Default Development and Triage gain qualifying candidates. Visual/UI loses its prior cached AA Intelligence qualification when fresh LiveBench Coding becomes usable; no configuration passes both the coding and visual requirements. Review, Visual/UI and Mechanical remain unqualified; Agentic and Triage candidates are additionally held by incumbent protections. Quick and Default Development reach pending recommendations. The preview does not rewrite active profiles or consensus state, and does not declare the original data-pack acceptance targets met.

AA coding-agent variants are resolved automatically from structured page data rather than a hand-maintained list of full leaderboard labels. The adapter retains source variant IDs, provider, published model, harness/version and complete benchmark-component identities. Conservative name-format rules match known CLI models; effort must be explicit unless the model has no effort control. New labels or harness names do not require new aliases, but unknown models still need verified availability, capabilities and pricing. Ambiguous identities or multiple variants for the same model/effort, composite systems, incomplete coverage and incompatible benchmark suites are reported rather than guessed. Legacy cached label-only agent records are not silently upgraded. The upstream host-model slug is optional provenance: it is retained when published and otherwise recorded as null, never inferred. Published model, provider, harness and source variant identity remain required.

Selection policy 18 permits fully qualified replacements even when the incumbent lacks comparable exact-configuration evidence on a primary or required-dimension fallback. Missing incumbent measurements reduce confidence and are disclosed per selected metric; they do not prove an improvement or veto the candidate. Candidate eligibility, exact evidence, freshness, adequate comparison coverage and normal confirmation remain binding. An established stronger primary or qualification basis cannot be downgraded through a weaker fallback, even with force. If no authorized route is usable, the non-retired current assignment stays. Mandatory retirement recovery also bypasses the unusable incumbent's stronger optimization basis. The report distinguishes normal qualification from emergency operational migration. Incumbent provenance belongs to the actual model/effort/context, not to its family or profile name. Manual configuration changes do not inherit another configuration's basis.

Orchestrator retains its $3 / $15 ceilings and workflow, long-document and instruction-following requirements. Broader effort authorization does not directly rewrite `task-profiles.json`; qualified recommendations still use the existing confirmation or explicitly forced review path. Benchmark qualification does not establish reliable Copilot CLI delegation, skill selection, constraint retention or supervision. All profiles show required metrics, comparison coverage, reference scores, bands and per-candidate pass/fail checks outside collapsed evidence details. Any remaining informational scores are labelled separately.

The framework compares **measured configurations**, not the maximum setting by definition: an `xhigh` result can win even if the model supports an unmeasured `max` setting. Each configuration passes its own eligibility gates, and corroboration must match the same model, effort and context. Multiple efforts of one model do not count as independent model coverage. [AA's methodology](https://artificialanalysis.ai/methodology/coding-agents-benchmarking#agent-settings) describes agent variants and normally uses agent-default reasoning settings; it is not a universal maximum-effort comparison. Scores remain external-harness evidence, not Copilot CLI measurements.

An effort change inside the allowed range requires no separate approval. For normal optimization, the same confirmation rules apply to model replacements, effort-only changes, and changes to both: the complete configuration must qualify twice on distinct decision-evidence observations, or once on a forced run. The model and effective effort are applied together; confirmation cannot be borrowed from a different effort of the same model. Native no-effort models retain the stored launcher effort preference, but it is not passed to the model or used as its benchmark identity.

An effort change can alter token consumption and latency without changing the per-token rate. When every qualified configuration has measured benchmark-workload consumption, ranking uses it; otherwise Reference AIC remains a fixed-basket comparison, never an estimate that two effort settings cost the same per task. Even measured benchmark-workload AIC does not predict Copilot task cost or latency, which remain unknown. Token-price ceilings and AIC do not impose a total task or session spending cap.

Each value profile has explicit `qualityBands` keyed by `source.metric`, for example `artificialAnalysisComponents.automationBench` and `artificialAnalysisComponents.enterpriseOpsGym` for Orchestrator. The tolerances are **0.03** for the 0-1 AA coding-agent index and **3 absolute score points** for applicable AA general-model and LiveBench metrics, except **12 absolute LiveBench Coding points** for Review and Visual/UI, introduced in selection policy 17. Their AA Intelligence fallback band remains **3**, and their additional reasoning, long-document and visual requirements are unchanged. Orchestrator's workflow metrics allow an absolute **0.03** gap; policy 18 allows Mechanical an absolute **0.01** gap on both AutomationBench-AA and EnterpriseOps-Gym-AA (one percentage point on these fractional metrics). These are configurable policy choices, not percentages of capability, absolute competence floors, or empirically established task-success thresholds. Bands are not transferred between sources or averaged. Every possible deciding-source metric needs its own band; zero permits only the top score.

`qualification.dimensions` defines additional binding checks with their own ordered `evidenceRoutes` and `qualityBands`. Their tolerances are **3 absolute points** for 0-100 metrics, except **4 points for Default Development's LiveBench instruction following**, **0.05** for AA-LCR long-document reasoning (Orchestrator, Review and Deep Reasoning), and **0.03** for the other 0-1 qualification metrics. These are explicit policy choices, not a claim that different benchmarks measure equivalent capability or have comparable statistical uncertainty. Budgets are unchanged. `qualification.minimumModels` sets the distinct-model coverage requirement (initially two) for every primary and additional comparison.

Selection policy 21 raises only Default Development's LiveBench instruction-following band from 3 to 4. The November 12 frozen replay showed Sonnet 5.5/xhigh passing its coding requirement but missing the previous instruction-following band with a 3.63775-point gap. Its $4 / $20 token-rate ceilings, 3-point coding and AA Intelligence bands, 0.03 AA IFBench fallback band, and all other profiles remain unchanged. The policy edit does not directly rewrite active profiles; recommendations still require a subsequent review and normal confirmation or an explicitly forced run.

For value profiles, `costTieBreak: newest_verified_release` prefers the **newest verified model release day among equal-cost (on the profile's single cost basis), fully qualified candidates**, even if their scores differ inside the allowed bands. AA's explicit release metadata is reconciled across exact configured model aliases, independently of the deciding benchmark. Effort settings of the same model are not different releases. Missing, invalid, future, conflicting or stale release metadata for any tied model disables recency for the entire tie; unknown dates are never ranked as oldest. When recency is unavailable, or release days are equal, prefer the exact qualified incumbent configuration, then primary score, model ID, effort and context. Reports disclose the dates, provenance and fallback. Legacy snapshots without release metadata use this explicit fallback. Release facts are not benchmark publication dates, and metadata changes cannot supply a new confirmation observation; corrected tie facts reset the pending decision's identity. Hard-budget exclusions apply before setting the band's reference score. LiveBench corroboration uses its own band for value profiles rather than requiring the cheaper candidate to be its exact quality leader.

The fixed ceilings replace the former incumbent-relative `maxAutomaticCostIncreasePercent` limit. A more-expensive qualified configuration, including a free-to-paid transition, can apply inside those ceilings. There is no separate premium veto and no automatic increase of the ceilings. An over-budget model is excluded before establishing the eligible quality reference, so adding it cannot raise the quality bar for affordable candidates.

An incumbent without a matched score does not freeze an otherwise fully qualified candidate, including on an authorized fallback. Stronger-basis protection remains in force. Missing incumbent pricing is still not a veto. The candidate still needs its own eligible configuration, fresh pricing, matched evidence and confirmation. Reports disclose missing incumbent evidence rather than claiming a measured quality improvement on those comparisons. Missing incumbent prices leave savings and percentage cost changes unknown; a free-to-paid percentage is also undefined. Matched comparisons use the same source, metric, observation and complete configuration, including native `none` mappings.

Retrieval age and publication age are distinct: retrieval must be within 45 days and a known publication date within 90 days. Unknown publication dates remain unknown and reduce confidence. Metric-scoped fingerprints identify score observations, not publisher methodology-version IDs; agent fingerprints also include variant, harness/version and benchmark-component identities. AA API scores are not substituted with numbers from its public pages. Benchmarks do not prove performance at the profile's requested context length or in the Copilot CLI harness. LLM Stats is not currently an input. Fresh sources take priority over cached sources, subject to stronger-basis protection. If only cached evidence remains, it may inform the recommendation but cannot authorize a change. LiveBench's dated filename is a **suite label**, not the latest results-publication date. The last artifact update is recorded separately; it does not refresh every row's unknown evaluation age. Model release dates and retrieval times are never substituted for score dates.

### Confirmation, retention and reporting

Two distinct observations of the **complete binding evidence** confirm a change to the same model, effective effort and context. Repeated content, older publications, cached observations, or unrelated source failures do not advance confirmation. Changes to a selected required metric can advance confirmation; supporting-only scores or unrelated page changes cannot. All selected required metrics must be fresh to authorize a change. Publication rollback checks cover every selected binding metric, including observations where no candidate qualifies. Failed qualification clears the pending candidate. Changing a selected metric, route, known methodology or harness identity resets pending confirmation. Policy, effort/context and alias fingerprints prevent old evidence from authorizing a new configuration. Strategy, band, ceiling or allowed-range changes also invalidate pending confirmation. A measured decision's identity includes the consumption that ranked it, so pending evidence from another cost basis or other usage cannot confirm it, and repeated retrieval of the same usage never counts as a new observation. Force bypasses only the wait, not value qualification, hard budgets, allowed ranges or the candidate's availability, capabilities, pricing and evidence requirements. No threshold change directly rewrites the current model.

Policy schema 4 defines binding role contracts; ranking snapshot schema 4 stores the separated sources. Confirmation state schema 4 includes complete decision-evidence identities and the incumbent's primary and required-dimension routes. Migration invalidates incompatible pending counts while retaining current assignments, trustworthy provenance, compatible caches and publication rollback history. Unknown historical basis remains unknown rather than being inferred from the new policy. Legacy specialized AA-agent activations retain their unambiguous metric basis; a general AA activation alone cannot establish which historical index was used. The broad policy fingerprint can also reset other profiles' pending counts when policy changes. If evidence is insufficient, the report says **retained**, not **winner**. If no replacement qualifies, even an over-budget incumbent is retained with an explicit warning rather than writing an empty model ID. Automatic changes remain frozen when availability cannot be verified.

The report separates quality leader, recommended candidate, pending change, and configuration actually applied, showing model / effective effort / context. Value profiles also show their eligible quality reference, score gap/band, the cost basis (measured benchmark workload, or the fixed basket with explicit fallback reasons), candidate and incumbent AIC, informational percentage cost change, fixed authorization limits, allowed efforts and any incumbent evidence or pricing gaps. Repeated exclusions and variant gaps are grouped by configuration with all affected profiles. Expandable sections retain the complete per-profile eligibility and benchmark evidence. Fresh capability metadata and valid mappings still require maintenance.

#### Pinned ranking-repair replay

[`ranking-coverage-audit.json`](reports/ranking-coverage-audit.json) records the
before/after replay of the committed October 30 snapshot, with input hashes,
per-dimension eligible model counts, exact-configuration checks and selection reasons.
Both isolated reviews received identical benchmark/discovery inputs and one captured
public pricing response; the review clock was pinned to the snapshot timestamp.
The HTML capture remains session-local, not a committed portable replay fixture.

The repairs recover current language-model pricing and one structured agent
observation, but **did not change any profile selection** in that replay. Under the
replay's High-only Orchestrator authorization, Orchestrator and Default development
had empty fully qualifying intersections; Quick and
Visual/UI lack comparable incumbent evidence on the usable fallback; Agentic retains
its stronger historical basis; Review, Mechanical and Triage lack sufficient usable
role comparisons. Deep reasoning remains rankable. The generated repaired tree passed
all 13 test files before publication.

The later Orchestrator-only high/xhigh authorization is a separate policy correction,
not part of that unchanged-policy replay.

Missing mappings are not proof that a matching published variant does not exist.
These blockers need targeted exact-configuration measurements or an explicitly
justified, versioned policy route; neither invented aliases, LiveBench 1.x/2.0 score
mixing nor this small advisory routing sample resolves them automatically.

</details>

The implementation uses focused modules under `scripts/`:

| Module | Responsibility |
|---|---|
| `model-data-common.ps1` | Fetch results, JSON/member access, content fingerprints, freshness and atomic JSON writes; no provider imports. |
| `model-artificial-analysis.ps1`, `model-livebench.ps1` | Provider-specific acquisition and parsing. |
| `model-aa-component-data.ps1` | Pure, non-executing AA public-component normalization and validation. |
| `model-aa-components.ps1` | Bulk public-component acquisition, separate from API aggregates and pricing. |
| `model-aa-task-cost.ps1` | Published AA Intelligence Index task-cost acquisition and exact effort matching. |
| `model-recommendation.ps1` | Advisory role signals, cost comparison, confidence and reasons to pay more. |
| `refresh-model-catalog.ps1`, `get-runtime-models.mjs` | Local-only authenticated discovery using the user's own credentials; sanitized metadata export. |
| `model-discovery-snapshot.ps1`, `model-onboarding.ps1` | Seven-day snapshot validation, conservative catalog reconciliation and explicit onboarding audit without remote authentication. |
| `model-lifecycle-data.ps1` | Official, dated retirement evidence with scoped exceptions; independent of runtime catalog omissions and benchmark qualification. |
| `model-pricing-data.ps1` | GitHub pricing acquisition and last-known-good rates. |
| `model-configuration.ps1` | Shared candidate generation, effective-effort normalization and model/effort/context identities. |
| `model-benchmark-evidence.ps1`, `model-admissibility.ps1` | Configuration-matched evidence and independent eligibility gates. |
| `model-review-report.ps1` | Advisory recommendations, confidence and grouped eligibility detail. |
| `review-task-profiles.ps1` | End-to-end orchestration. |
| `evaluate-orchestration.mjs` | Advisory, transcript-scored local routing evaluation; no role-policy or profile writes. |

The former combined ranking module and its legacy snapshot/bucket pipeline have been removed. Configuration and pricing can load without importing benchmark providers. Run:

```powershell
.\scripts\test-all.ps1
.\scripts\review-task-profiles.ps1
```

The separate **PR project checks** workflow runs the same full project-check runner
on PRs using Windows and Node.js 22, with locked dependencies installed by
`npm ci --ignore-scripts --no-audit --no-fund`. It uses controlled test fixtures,
read-only repository access and no account secrets, live discovery, inference,
report generation or PR publication. The monthly review workflow remains separate.

Its stable check name is **Project checks**. Workflow delivery does not make that
check required: verify an actual PR run before separately authorizing main
protection. PR publication requires fresh approval; the maintainer owns merges.

For isolated agent-ownership coverage on Windows PowerShell 5.1 (without the PowerShell 7-only model pipeline tests), run:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\test-workbench-helpers.ps1 -AgentOwnershipOnly
```

The live review needs `ARTIFICIAL_ANALYSIS_API_KEY` (configured as an action secret) for AA's API; without it the failure is reported and independently usable sources remain available. The local review writes snapshots/report and can update profiles after confirmation; it performs no Git operations. LiveBench uses `GH_TOKEN` for authenticated GitHub API release discovery; the Action already supplies its built-in token, so no additional secret is needed. Local runs without `GH_TOKEN` use public unauthenticated access with GitHub's lower rate limit. Authentication is restricted to `https://api.github.com` and redirects are rejected; other source fetches never receive this token. Fetch failures remain explicit and any reused benchmark data retains its original retrieval timestamp. The published table's HTTP `Last-Modified` is artifact-update metadata only, not the publication date of its individual scores; absent or invalid metadata is not replaced with the retrieval time.

## Notes / limitations

- Windows-only and single-user by design (hardcoded drive paths, PowerShell).
- The launcher starts an **interactive** Copilot session; it does not yet dispatch a predefined task/prompt non-interactively.
