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

The monthly workflow compares exact model and effort combinations for each profile's fixed context, within its hard price ceilings and allowed efforts. It reports recommendations and proposes qualified changes to `task-profiles.json` in its review PR.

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
- `data/model-ranking-snapshot.json`: independent source observations, including published AA task costs, and pending profile confirmations.
- `task-profiles.json`: model and effort changes for confirmed or manually forced recommendations, when any qualify. Context tiers do not change.
- `data/model-pricing-snapshot.json`: independently verified rates and timestamps.
- `data/model-onboarding-snapshot.json`: runtime metadata, discovered candidates, catalog changes and unresolved identities.
- The capability, benchmark-alias and pricing-alias catalogs: verified onboarding additions and capability refreshes.

After a successful scheduled or manual review, open the Action run's **Summary** and click the **Artifacts** count to find `model-recommendation-brief.pdf`. The one-page brief shows each task profile, its description, a model ID, and clickable sources. If the review makes no pick, the brief shows the eligible launcher model ID or **No recommendation** if there is no eligible default. The PDF is not committed or included in the review PR.

The monthly review proposes launch-default changes in its PR; it does not push them directly to `main` or merge the PR. A change normally needs two distinct, fresh benchmark observations recommending the same exact configuration against the same current default and policy. The first is recorded in the review snapshot; merge that PR before a later run can use it. Re-fetching the same deciding score and benchmark revision, or reusing cached benchmark evidence or task costs, does not confirm a change. Pending observations expire after `consensusPolicy.staleAfterDays`.

On a manual run, enable **`force_benchmark_consensus`** to skip only the second observation. The recommendation still needs fresh deciding evidence, comparable AA task cost, and all existing discovery and eligibility checks. Trials, close calls, quality-only results, and replacements for retired defaults remain report-only.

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

### Offline evidence exports

`scripts/export-public-evidence-pack.ps1` exports a candidate pack without
running selection or updating launch defaults. Pass `-BaselinePath`,
`-SourcePacketPath`, a new `-OutputPath`, and the pinned `-AsOfUtc` time. Use
`-InputRoot` for the checkout or directory containing the eight baseline inputs,
including the historical schema-4 model policy. The live schema-5 policy is not a
substitute. The exporter verifies input and source capture hashes, preserves
original retrieval dates, and reports historical route coverage separately
from inactive metrics.
Optional `-SupplementalPacketPath` retains hash-verified Banking submissions;
`-BankingUnitProofPath` additionally admits the compatible standard Banking
cohort as numeric evidence. Neither adds a live recommendation route.

For historical qualification, confirmation, and token repricing, see the
[last README before the advisory switch](https://github.com/jkfrydendahl/copilot-task-master/blob/5840fda8866f1315616c87565851f65ecb908ca2/README.md)
and the [frozen ranking audit](reports/ranking-coverage-audit.json). The legacy
report formatter is also available at commit `23c1901`; the monthly review
does not load or render it.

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

The live review needs `ARTIFICIAL_ANALYSIS_API_KEY` (configured as an action secret) for AA's API; without it the failure is reported and independently usable sources remain available. The local review writes snapshots and its advisory report by default. To also write eligible profile updates locally, pass `-UpdateProfiles` (requires fresh local discovery); add `-ForceProfileUpdate` to skip the second observation. The script performs no Git operations. LiveBench uses `GH_TOKEN` for authenticated GitHub API release discovery; the Action already supplies its built-in token, so no additional secret is needed. Local runs without `GH_TOKEN` use public unauthenticated access with GitHub's lower rate limit. Authentication is restricted to `https://api.github.com` and redirects are rejected; other source fetches never receive this token. Fetch failures remain explicit and any reused benchmark data retains its original retrieval timestamp. The published table's HTTP `Last-Modified` is artifact-update metadata only, not the publication date of its individual scores; absent or invalid metadata is not replaced with the retrieval time.

## Notes / limitations

- Windows-only and single-user by design (hardcoded drive paths, PowerShell).
- The launcher starts an **interactive** Copilot session; it does not yet dispatch a predefined task/prompt non-interactively.
