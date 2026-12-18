# Monthly task profile review (2026-12-18)

Eligible confirmed or forced model/effort changes are written to `task-profiles.json` for review. Context tiers stay fixed. Merge a pending observation into the workflow base branch before running again to confirm it.
Availability: **True** (local model-discovery snapshot; status=valid; observed=2026-12-14T12:56:51.216Z; validity=7 days; not live-verified by this review; recorded runtime reconciled); not live-verified.

AA task cost is weighted cost per Intelligence Index task at publisher prices, not Copilot spend. When no shortlisted configuration has a comparable task cost, the report shows benchmark leaders instead of picking a value winner by token rate.
The first observed deciding signal is used. The shortlist allows a 10% relative gap from the observed leader, or 2 score points on the general-reasoning measures for Deep Reasoning and Review. These are heuristics, not task-success thresholds. Missing evidence lowers confidence; no deciding evidence yields a trial only. The incumbent has no special protection.
A higher score on the same benchmark breaks an AA task-cost tie. Up to 10% more AA task cost is accepted for at least 10% higher on that same benchmark; the premium rule does not use token rates.
Close call: show both options without a winner if the cheaper one misses the same benchmark's cutoff by at most 0.5% of the leader's score and the shortlisted pick costs over 10% more per AA task. The shortlist itself is unchanged.
The quality alternative shows the eligible leader on the first role benchmark the value pick does not already lead. It is not an overall ranking and does not override the value advice.

| Profile | Current configuration | Advisory configuration | Outcome / confidence | AA USD per task | GitHub input / output USD per M | When paying more is worth it |
|---|---|---|---|---|---|---|
| orchestrator | gpt-6.2-sol / max / default | gpt-6.2-sol / max / default | Provisional / Low | 1.14209634238 | 2 / 10 | Better routing, approval handling or workflow continuity in normal use. |
| quick | gpt-6.2-sol / max / default | gpt-6.2-sol / max / default | Provisional / Low | 1.14209634238 | 2 / 10 | Better first-pass correctness on small tasks, enough to avoid rework. |
| default-development | gpt-6.2-sol / max / default | gpt-6.2-sol / max / default | Provisional / Low | 1.14209634238 | 2 / 10 | Correct ordinary changes with less correction for repo conventions and instructions. |
| agentic-implementation | gpt-6.3-astra / max / default | gemini-4-neon / xhigh / default | Provisional / Low | 7.52099430401 | 3 / 15 | More complete multi-file work or better recovery from failed checks. |
| deep-reasoning | claude-opus-5.5 / max / long_context | n/a | Quality only / n/a | n/a | n/a / n/a | Better decisions under ambiguity or on genuinely long inputs, enough to avoid costly mistakes. |
| review | claude-sonnet-5.5 / max / default | n/a | Quality only / n/a | n/a | n/a / n/a | More consequential defects found without more false positives; use Deep reasoning for risky reviews. |
| visual-ui | gpt-6-luna / max / default | gpt-6-luna / max / default | Provisional / Low | 0.269571206901 | 0.1 / 0.5 | Better screenshot interpretation or closer implementation of the intended layout. |
| mechanical | gpt-6.2-sol / max / default | gpt-6.2-sol / max / default | Provisional / Low | 1.14209634238 | 2 / 10 | Fewer procedure errors, scope deviations or manual corrections. |
| triage | gpt-6.2-sol / max / default | gpt-6.2-sol / max / default | Provisional / Low | 1.14209634238 | 2 / 10 | More reliable task classification when the scope is ambiguous. |

### orchestrator
**Unchanged:** The recommendation matches the current configuration.
Evidence: **artificialAnalysisComponents.enterpriseOpsGym 0.289167412713** (1 comparable models). AA oracle-tool workflow harness; tools supplied. Not tool-discovery evidence or the original paper's scores.
Confidence limits: secondary role proxy; sparse role benchmark coverage; exact role evidence for 10 of 19 eligible models; cheaper model gpt-6.1-terra (max) lacks deciding evidence; AA task cost missing for other credible options; role benchmark publication age unknown.
Lowest-rate alternative without an AA cost: **gemini-3.8-flash / high / default** at 0.75 / 3.75 USD per M. No relative task saving claimed.
Quality alternative: **gemini-3.8-flash / high / default** scores **81.4125** on liveBench.instructionFollowing (9 comparable models). The value pick has no matching score; do not compare across benchmarks. Instruction following, not end-to-end workflow completion.
No comparable task costs for this pair. GitHub input / output USD per M: 0.75 / 3.75 vs. 2 / 10.

### quick
**Unchanged:** The recommendation matches the current configuration.
Evidence: **artificialAnalysis.intelligenceIndex 54** (6 comparable models). General reasoning proxy; overlaps component benchmarks, not independent corroboration.
Confidence limits: secondary role proxy; exact role evidence for 12 of 17 eligible models; AA task cost missing for other credible options; role benchmark publication age unknown.
Lowest-rate alternative without an AA cost: **gpt-5.6-luna / max / default** at 0.2 / 1.2 USD per M. No relative task saving claimed.
Quality alternative: **claude-sonnet-5.5 / max / default** scores **91.366** on liveBench.coding (9 comparable models). The value pick has no matching score; do not compare across benchmarks. Coding proxy, not direct review or UI implementation evidence.
No comparable task costs for this pair. GitHub input / output USD per M: 2 / 10 vs. 2 / 10.

### default-development
**Unchanged:** The recommendation matches the current configuration.
Evidence: **artificialAnalysis.intelligenceIndex 54** (8 comparable models). General reasoning proxy; overlaps component benchmarks, not independent corroboration.
Confidence limits: secondary role proxy; exact role evidence for 16 of 23 eligible models; AA task cost missing for other credible options; role benchmark publication age unknown.
Lowest-rate alternative without an AA cost: **gemini-3.8-flash / high / default** at 0.75 / 3.75 USD per M. No relative task saving claimed.
Quality alternative: **gemini-3.8-flash / high / default** scores **81.4125** on liveBench.instructionFollowing (11 comparable models). The value pick has no matching score; do not compare across benchmarks. Instruction following, not end-to-end workflow completion.
No comparable task costs for this pair. GitHub input / output USD per M: 0.75 / 3.75 vs. 2 / 10.

### agentic-implementation
**Forced update proposed:** Manual force skipped only the second-observation requirement.
Evidence: **artificialAnalysisCodingAgents.codingAgentIndex 0.586395593027** (12 comparable models). External coding-agent harness, not Copilot CLI.
Confidence limits: exact role evidence for 21 of 27 eligible models; AA task cost missing for other credible options; role benchmark publication age unknown.
Lowest-rate alternative without an AA cost: **gemini-4-neon / high / default** at 3 / 15 USD per M. No relative task saving claimed.
Quality alternative: **claude-opus-5.5 / max / default** scores **71.717** on liveBench.agenticCoding (13 comparable models). The value pick has no matching score; do not compare across benchmarks. External agentic coding evaluation, not the local orchestration workflow.
No comparable task costs for this pair. GitHub input / output USD per M: 4 / 20 vs. 3 / 15.

### deep-reasoning
**Report only:** No value recommendation with comparable task cost.
Confidence limits: no comparable AA task cost for the shortlist; exact role evidence for 18 of 21 eligible models; benchmarks do not measure this context tier.
No value winner. These are benchmark observations, not recommendations. Scores are not comparable across benchmarks; any AA costs shown are for the default workload, not long-context estimates.

| Benchmark | Eligible leader | Score | Coverage and limitations | AA USD per task (default context) | GitHub input / output USD per M |
|---|---|---|---|---|---|
| liveBench.reasoning | gpt-6-astra / max / long_context | 92.65375 | 13 comparable models; Reasoning proxy; does not establish interactive triage skill.; publication age unknown | n/a | 20 / 75 |
| artificialAnalysis.intelligenceIndex | gpt-6.3-astra / max / long_context | 61 | 8 comparable models; General reasoning proxy; overlaps component benchmarks, not independent corroboration.; publication age unknown | 8.06472484879 | 16 / 60 |


### review
**Report only:** No value recommendation with comparable task cost.
Confidence limits: no comparable AA task cost for the shortlist; exact role evidence for 12 of 24 eligible models.
No value winner. These are benchmark observations, not recommendations. Scores are not comparable across benchmarks; any AA costs shown are for the default workload, not long-context estimates.

| Benchmark | Eligible leader | Score | Coverage and limitations | AA USD per task (default context) | GitHub input / output USD per M |
|---|---|---|---|---|---|
| liveBench.reasoning | gpt-6.1-sol / max / default | 92.6345 | 12 comparable models; Reasoning proxy; does not establish interactive triage skill.; publication age unknown | n/a | 2 / 10 |
| liveBench.coding | claude-sonnet-5.5 / max / default | 91.366 | 12 comparable models; Coding proxy, not direct review or UI implementation evidence.; publication age unknown | n/a | 2 / 10 |


### visual-ui
**Unchanged:** The recommendation matches the current configuration.
Evidence: **artificialAnalysisComponents.mmmuPro 0.796531791908** (3 comparable models). Visual understanding, not UI implementation fidelity.
Confidence limits: exact role evidence for 14 of 24 eligible models; AA task cost missing for other credible options; role benchmark publication age unknown; measured weakness on other role metrics.
Other measured weakness: liveBench.coding, 78.95 vs. eligible leader 91.366. Advisory only.
Lowest-rate alternative without an AA cost: **gpt-5.6-luna / max / default** at 0.2 / 1.2 USD per M. No relative task saving claimed.
Quality alternative: **gpt-6.1-terra / max / default** scores **0.846820809249** on artificialAnalysisComponents.mmmuPro (3 comparable models). Value pick scores 0.796531791908 on the same metric. Visual understanding, not UI implementation fidelity.
AA USD per task: 1.08236096541 vs. 0.269571206901. GitHub input / output USD per M: 1 / 5 vs. 0.1 / 0.5.

### mechanical
**Unchanged:** The recommendation matches the current configuration.
Evidence: **artificialAnalysisComponents.enterpriseOpsGym 0.289167412713** (1 comparable models). AA oracle-tool workflow harness; tools supplied. Not tool-discovery evidence or the original paper's scores.
Confidence limits: secondary role proxy; sparse role benchmark coverage; exact role evidence for 10 of 17 eligible models; cheaper model gpt-6.1-terra (max) lacks deciding evidence; AA task cost missing for other credible options; role benchmark publication age unknown.
Lowest-rate alternative without an AA cost: **gemini-3.8-flash / high / default** at 0.75 / 3.75 USD per M. No relative task saving claimed.
Quality alternative: **gemini-3.8-flash / high / default** scores **81.4125** on liveBench.instructionFollowing (9 comparable models). The value pick has no matching score; do not compare across benchmarks. Instruction following, not end-to-end workflow completion.
No comparable task costs for this pair. GitHub input / output USD per M: 0.75 / 3.75 vs. 2 / 10.

### triage
**Unchanged:** The recommendation matches the current configuration.
Evidence: **artificialAnalysis.intelligenceIndex 54** (6 comparable models). General reasoning proxy; overlaps component benchmarks, not independent corroboration.
Confidence limits: secondary role proxy; exact role evidence for 12 of 17 eligible models; AA task cost missing for other credible options; role benchmark publication age unknown.
Lowest-rate alternative without an AA cost: **gemini-3.8-flash / high / default** at 0.75 / 3.75 USD per M. No relative task saving claimed.
Quality alternative: **gemini-3.8-flash / high / default** scores **81.4125** on liveBench.instructionFollowing (9 comparable models). The value pick has no matching score; do not compare across benchmarks. Instruction following, not end-to-end workflow completion.
No comparable task costs for this pair. GitHub input / output USD per M: 0.75 / 3.75 vs. 2 / 10.

## Needs attention

Missing benchmark evidence is distinct from a hard eligibility exclusion.

| Stage | Model / profile | Reason | Next action |
|---|---|---|---|
| Model onboarding | claude-fable-5 | enabled_runtime_metadata_missing; existing facts retain their original verification dates; benchmark_aliases_missing; structured agent evidence is resolved separately | Resolve missing runtime, capability or identity facts locally. Missing benchmark mappings lower confidence, not eligibility. |
| Model onboarding | claude-fable-5.1 | enabled_runtime_metadata_missing; existing facts retain their original verification dates; capabilities_missing; benchmark_aliases_missing; structured agent evidence is resolved separately | Resolve missing runtime, capability or identity facts locally. Missing benchmark mappings lower confidence, not eligibility. |
| Model onboarding | claude-fable-5.2 | enabled_runtime_metadata_missing; existing facts retain their original verification dates; capabilities_missing; pricing_alias_missing; benchmark_aliases_missing; structured agent evidence is resolved separately | Resolve missing runtime, capability or identity facts locally. Missing benchmark mappings lower confidence, not eligibility. |
| Model onboarding | claude-mythos-5 | enabled_runtime_metadata_missing; existing facts retain their original verification dates; capabilities_missing; pricing_alias_missing; benchmark_aliases_missing; structured agent evidence is resolved separately | Resolve missing runtime, capability or identity facts locally. Missing benchmark mappings lower confidence, not eligibility. |
| Model onboarding | claude-mythos-5.1 | enabled_runtime_metadata_missing; existing facts retain their original verification dates; capabilities_missing; pricing_alias_missing; benchmark_aliases_missing; structured agent evidence is resolved separately | Resolve missing runtime, capability or identity facts locally. Missing benchmark mappings lower confidence, not eligibility. |
| Model onboarding | claude-mythos-5.2 | enabled_runtime_metadata_missing; existing facts retain their original verification dates; capabilities_missing; pricing_alias_missing; benchmark_aliases_missing; structured agent evidence is resolved separately | Resolve missing runtime, capability or identity facts locally. Missing benchmark mappings lower confidence, not eligibility. |
| Model onboarding | claude-opus-4.5 | enabled_runtime_metadata_missing; existing facts retain their original verification dates; pricing_alias_missing; benchmark_aliases_missing; structured agent evidence is resolved separately | Resolve missing runtime, capability or identity facts locally. Missing benchmark mappings lower confidence, not eligibility. |
| Model onboarding | claude-opus-4.6 | enabled_runtime_metadata_missing; existing facts retain their original verification dates; pricing_alias_missing; benchmark_aliases_missing; structured agent evidence is resolved separately | Resolve missing runtime, capability or identity facts locally. Missing benchmark mappings lower confidence, not eligibility. |
| Model onboarding | claude-opus-4.8 | retirement_scope_unconfirmed; Claude Opus 4.8 remains available to individual Copilot subscribers on annual plans. The retirement of Claude Opus 4.8 does not apply to these subscribers.; enabled_runtime_metadata_missing; existing facts retain their original verification dates | Resolve missing runtime, capability or identity facts locally. Missing benchmark mappings lower confidence, not eligibility. |
| Model onboarding | claude-sonnet-4.5 | enabled_runtime_metadata_missing; existing facts retain their original verification dates; pricing_alias_missing; benchmark_aliases_missing; structured agent evidence is resolved separately | Resolve missing runtime, capability or identity facts locally. Missing benchmark mappings lower confidence, not eligibility. |
| Model onboarding | claude-sonnet-4.6 | retirement_scope_unconfirmed; Claude Sonnet 4.6 remains available to individual Copilot subscribers on annual plans. The retirement of Claude Sonnet 4.6 does not apply to these subscribers.; enabled_runtime_metadata_missing; existing facts retain their original verification dates | Resolve missing runtime, capability or identity facts locally. Missing benchmark mappings lower confidence, not eligibility. |
| Model onboarding | claude-sonnet-5 | enabled_runtime_metadata_missing; existing facts retain their original verification dates | Resolve missing runtime, capability or identity facts locally. Missing benchmark mappings lower confidence, not eligibility. |
| Model onboarding | gemini-3.1-pro-preview | enabled_runtime_metadata_missing; existing facts retain their original verification dates; pricing_alias_missing; benchmark_aliases_missing; structured agent evidence is resolved separately | Resolve missing runtime, capability or identity facts locally. Missing benchmark mappings lower confidence, not eligibility. |
| Model onboarding | gemini-3.8-flash | exact_pricing_identity_missing_or_conflicting | Resolve missing runtime, capability or identity facts locally. Missing benchmark mappings lower confidence, not eligibility. |
| Model onboarding | gemini-4-argon | exact_pricing_identity_missing_or_conflicting; benchmark_aliases_missing; structured agent evidence is resolved separately | Resolve missing runtime, capability or identity facts locally. Missing benchmark mappings lower confidence, not eligibility. |
| Model onboarding | gpt-5.2 | enabled_runtime_metadata_missing; existing facts retain their original verification dates; pricing_alias_missing; benchmark_aliases_missing; structured agent evidence is resolved separately | Resolve missing runtime, capability or identity facts locally. Missing benchmark mappings lower confidence, not eligibility. |
| Model onboarding | gpt-5.2-codex | enabled_runtime_metadata_missing; existing facts retain their original verification dates; pricing_alias_missing; benchmark_aliases_missing; structured agent evidence is resolved separately | Resolve missing runtime, capability or identity facts locally. Missing benchmark mappings lower confidence, not eligibility. |
| Model onboarding | gpt-5.6-luna | enabled_runtime_metadata_missing; existing facts retain their original verification dates | Resolve missing runtime, capability or identity facts locally. Missing benchmark mappings lower confidence, not eligibility. |
| Model onboarding | gpt-5.6-sol | enabled_runtime_metadata_missing; existing facts retain their original verification dates | Resolve missing runtime, capability or identity facts locally. Missing benchmark mappings lower confidence, not eligibility. |
| Model onboarding | gpt-6-sol | enabled_runtime_metadata_missing; existing facts retain their original verification dates | Resolve missing runtime, capability or identity facts locally. Missing benchmark mappings lower confidence, not eligibility. |
| Model onboarding | gpt-6.2-astra | benchmark_aliases_missing; structured agent evidence is resolved separately | Resolve missing runtime, capability or identity facts locally. Missing benchmark mappings lower confidence, not eligibility. |
| Model onboarding | grok-4.5 | enabled_runtime_metadata_missing; existing facts retain their original verification dates | Resolve missing runtime, capability or identity facts locally. Missing benchmark mappings lower confidence, not eligibility. |
| Model onboarding | grok-4.6 | exact_pricing_identity_missing_or_conflicting | Resolve missing runtime, capability or identity facts locally. Missing benchmark mappings lower confidence, not eligibility. |
| Model onboarding | kimi-k3 | enabled_runtime_metadata_missing; existing facts retain their original verification dates; capabilities_missing; benchmark_aliases_missing; structured agent evidence is resolved separately | Resolve missing runtime, capability or identity facts locally. Missing benchmark mappings lower confidence, not eligibility. |
| Model onboarding | mai-code-1.1-flash | enabled_runtime_metadata_missing; existing facts retain their original verification dates; benchmark_aliases_missing; structured agent evidence is resolved separately | Resolve missing runtime, capability or identity facts locally. Missing benchmark mappings lower confidence, not eligibility. |
| Model onboarding | mai-code-2 | benchmark_aliases_missing; structured agent evidence is resolved separately | Resolve missing runtime, capability or identity facts locally. Missing benchmark mappings lower confidence, not eligibility. |
| Model onboarding | mai-code-2-flash | benchmark_aliases_missing; structured agent evidence is resolved separately | Resolve missing runtime, capability or identity facts locally. Missing benchmark mappings lower confidence, not eligibility. |
| Model admissibility | orchestrator | claude-sonnet-4.6/high/default: capabilities_stale; claude-sonnet-4.6/low/default: capabilities_stale; claude-sonnet-4.6/max/default: capabilities_stale; claude-sonnet-4.6/medium/default: capabilities_stale | Refresh authenticated runtime capabilities and current pricing. Explicit denials, unsupported configurations and hard budget exclusions remain excluded. |
| Model admissibility | default-development | claude-sonnet-4.6/high/default: capabilities_stale; claude-sonnet-4.6/low/default: capabilities_stale; claude-sonnet-4.6/max/default: capabilities_stale; claude-sonnet-4.6/medium/default: capabilities_stale | Refresh authenticated runtime capabilities and current pricing. Explicit denials, unsupported configurations and hard budget exclusions remain excluded. |
| Model admissibility | agentic-implementation | claude-sonnet-4.6/high/default: capabilities_stale; claude-sonnet-4.6/low/default: capabilities_stale; claude-sonnet-4.6/max/default: capabilities_stale; claude-sonnet-4.6/medium/default: capabilities_stale | Refresh authenticated runtime capabilities and current pricing. Explicit denials, unsupported configurations and hard budget exclusions remain excluded. |
| Model admissibility | deep-reasoning | claude-sonnet-4.6/high/long_context: capabilities_stale; claude-sonnet-4.6/low/long_context: capabilities_stale; claude-sonnet-4.6/max/long_context: capabilities_stale; claude-sonnet-4.6/medium/long_context: capabilities_stale | Refresh authenticated runtime capabilities and current pricing. Explicit denials, unsupported configurations and hard budget exclusions remain excluded. |
| Model admissibility | review | claude-sonnet-4.6/high/default: capabilities_stale; claude-sonnet-4.6/low/default: capabilities_stale; claude-sonnet-4.6/max/default: capabilities_stale; claude-sonnet-4.6/medium/default: capabilities_stale | Refresh authenticated runtime capabilities and current pricing. Explicit denials, unsupported configurations and hard budget exclusions remain excluded. |
| Model admissibility | visual-ui | claude-sonnet-4.6/high/default: capabilities_stale; claude-sonnet-4.6/low/default: capabilities_stale; claude-sonnet-4.6/max/default: capabilities_stale; claude-sonnet-4.6/medium/default: capabilities_stale | Refresh authenticated runtime capabilities and current pricing. Explicit denials, unsupported configurations and hard budget exclusions remain excluded. |

## Model discovery and onboarding

Local snapshot: **valid**; observed 2026-12-14T12:56:51.216Z; validity 7 days.
The review does not authenticate or rerun discovery. Help-only entries are CLI-catalog evidence, not proof of account entitlement. Catalog changes, lifecycle evidence and unmapped identities are recorded in `data/model-onboarding-snapshot.json`.

<details>
<summary>Discovered models and selectability evidence</summary>

| Model | Runtime listed | Help listed | Runtime policy | Selectability | Evidence / provenance | Lifecycle | Onboarding status |
|---|---|---|---|---|---|---|---|
| auto | True | False | not published | unknown | recorded runtime metadata; diagnostic_not_requested | not_listed | blocked |
| claude-fable-5 | False | True | not published | n/a | ;  | not_listed | partial |
| claude-fable-5.1 | False | True | not published | n/a | ;  | not_listed | blocked |
| claude-fable-5.2 | False | True | not published | n/a | ;  | unknown | blocked |
| claude-haiku-4.5 | True | True | enabled | selectable | runtime policy; policy_enabled | not_listed | ready_for_comparison |
| claude-haiku-5.5 | True | True | enabled | selectable | runtime policy; policy_enabled | not_listed | ready_for_comparison |
| claude-mythos-5 | False | True | not published | n/a | ;  | unknown | blocked |
| claude-mythos-5.1 | False | True | not published | n/a | ;  | unknown | blocked |
| claude-mythos-5.2 | False | True | not published | n/a | ;  | unknown | blocked |
| claude-opus-4.5 | False | False | not published | n/a | ;  | unknown | partial |
| claude-opus-4.6 | False | False | not published | n/a | ;  | unknown | partial |
| claude-opus-4.7 | False | False | not published | n/a | ;  | retired | blocked |
| claude-opus-4.8 | False | True | not published | n/a | ;  | conditional | partial |
| claude-opus-4.8-fast | False | True | not published | n/a | ;  | retired | blocked |
| claude-opus-5 | False | False | not published | n/a | ;  | retired | blocked |
| claude-opus-5.5 | True | True | enabled | selectable | runtime policy; policy_enabled | not_listed | ready_for_comparison |
| claude-sonnet-4.5 | False | False | not published | n/a | ;  | unknown | partial |
| claude-sonnet-4.6 | False | True | not published | n/a | ;  | conditional | partial |
| claude-sonnet-5 | False | True | not published | n/a | ;  | not_listed | partial |
| claude-sonnet-5.5 | True | True | enabled | selectable | runtime policy; policy_enabled | not_listed | ready_for_comparison |
| gemini-3.1-pro-preview | False | False | not published | n/a | ;  | unknown | partial |
| gemini-3.5-flash | False | False | not published | n/a | ;  | retired | blocked |
| gemini-3.6-flash | False | False | not published | n/a | ;  | retired | blocked |
| gemini-3.7-flash | False | False | not published | n/a | ;  | retired | blocked |
| gemini-3.8-flash | True | True | enabled | selectable | runtime policy; policy_enabled | not_listed | partial |
| gemini-4-argon | True | True | enabled | selectable | runtime policy; policy_enabled | not_listed | partial |
| gemini-4-carbon | True | True | not published | selectable | copilot-sdk session.providers.models.diagnose; diagnostic_available; provider copilot; observed 2026-12-14T12:56:51.093Z; SDK 2.0.12; CLI 1.0.125 | not_listed | ready_for_comparison |
| gemini-4-hydrogen | True | True | not published | selectable | copilot-sdk session.providers.models.diagnose; diagnostic_available; provider copilot; observed 2026-12-14T12:56:51.091Z; SDK 2.0.12; CLI 1.0.125 | not_listed | ready_for_comparison |
| gemini-4-neon | True | True | not published | selectable | copilot-sdk session.providers.models.diagnose; diagnostic_available; provider copilot; observed 2026-12-14T12:56:51.090Z; SDK 2.0.12; CLI 1.0.125 | not_listed | ready_for_comparison |
| gpt-5-mini | False | False | not published | n/a | ;  | retired | blocked |
| gpt-5.2 | False | False | not published | n/a | ;  | unknown | partial |
| gpt-5.2-codex | False | False | not published | n/a | ;  | unknown | partial |
| gpt-5.3-codex | True | True | not published | selectable | copilot-sdk session.providers.models.diagnose; diagnostic_available; provider copilot; observed 2026-12-14T12:56:51.088Z; SDK 2.0.12; CLI 1.0.125 | not_listed | ready_for_comparison |
| gpt-5.4 | False | False | not published | n/a | ;  | retired | blocked |
| gpt-5.4-mini | False | False | not published | n/a | ;  | retired | blocked |
| gpt-5.5 | False | False | not published | n/a | ;  | retired | blocked |
| gpt-5.6-luna | False | True | not published | n/a | ;  | not_listed | partial |
| gpt-5.6-sol | False | True | not published | n/a | ;  | not_listed | partial |
| gpt-5.6-terra | False | False | not published | n/a | ;  | retired | blocked |
| gpt-6-astra | True | True | enabled | selectable | runtime policy; policy_enabled | not_listed | ready_for_comparison |
| gpt-6-luna | True | True | enabled | selectable | runtime policy; policy_enabled | not_listed | ready_for_comparison |
| gpt-6-sol | False | True | not published | n/a | ;  | not_listed | partial |
| gpt-6.1-sol | True | True | enabled | selectable | runtime policy; policy_enabled | not_listed | ready_for_comparison |
| gpt-6.1-terra | True | True | not published | selectable | copilot-sdk session.providers.models.diagnose; diagnostic_available; provider copilot; observed 2026-12-14T12:56:51.086Z; SDK 2.0.12; CLI 1.0.125 | not_listed | ready_for_comparison |
| gpt-6.2-astra | True | True | not published | selectable | copilot-sdk session.providers.models.diagnose; diagnostic_available; provider copilot; observed 2026-12-14T12:56:51.084Z; SDK 2.0.12; CLI 1.0.125 | not_listed | partial |
| gpt-6.2-sol | True | True | not published | selectable | copilot-sdk session.providers.models.diagnose; diagnostic_available; provider copilot; observed 2026-12-14T12:56:51.083Z; SDK 2.0.12; CLI 1.0.125 | not_listed | ready_for_comparison |
| gpt-6.3-astra | True | False | not published | selectable | copilot-sdk session.providers.models.diagnose; diagnostic_available; provider copilot; observed 2026-12-14T12:56:51.097Z; SDK 2.0.12; CLI 1.0.125 | not_listed | ready_for_comparison |
| grok-4.5 | False | False | not published | n/a | ;  | not_listed | partial |
| grok-4.6 | True | True | not published | selectable | copilot-sdk session.providers.models.diagnose; diagnostic_available; provider copilot; observed 2026-12-14T12:56:51.096Z; SDK 2.0.12; CLI 1.0.125 | not_listed | partial |
| grok-4.7 | True | True | not published | selectable | copilot-sdk session.providers.models.diagnose; diagnostic_available; provider copilot; observed 2026-12-14T12:56:51.095Z; SDK 2.0.12; CLI 1.0.125 | not_listed | ready_for_comparison |
| kimi-k3 | False | True | not published | n/a | ;  | not_listed | blocked |
| mai-code-1-flash-picker | False | False | not published | n/a | ;  | retired | blocked |
| mai-code-1.1-flash | False | True | not published | n/a | ;  | not_listed | partial |
| mai-code-2 | True | True | enabled | selectable | runtime policy; policy_enabled | not_listed | partial |
| mai-code-2-flash | True | True | enabled | selectable | runtime policy; policy_enabled | not_listed | partial |
| Claude Fable 5.2 | False | False | not published | n/a | ;  | n/a | discovered_only |
| Claude Sonnet 4 | False | False | not published | n/a | ;  | n/a | discovered_only |
| GPT-5.4 nano | False | False | not published | n/a | ;  | n/a | discovered_only |
| Kimi K3.1 Pro | False | False | not published | n/a | ;  | n/a | discovered_only |

</details>

## Pricing and benchmark sources

GitHub [pricing](https://docs.github.com/en/copilot/reference/copilot-billing/models-and-pricing): **partial**. Missing rows retain their original verification dates.
- Pricing warning: Missing pricing row: claude-fable-5 (Claude Fable 5); retaining original verification timestamp if available.
- Pricing warning: Missing pricing row: claude-opus-4.7 (Claude Opus 4.7); retaining original verification timestamp if available.
- Pricing warning: Missing pricing row: claude-opus-4.8-fast (Claude Opus 4.8 (fast mode) (preview)); retaining original verification timestamp if available.
- Pricing warning: Missing pricing row: claude-opus-5 (Claude Opus 5); retaining original verification timestamp if available.
- Pricing warning: Missing pricing row: gemini-3.5-flash (Gemini 3.5 Flash); retaining original verification timestamp if available.
- Pricing warning: Missing pricing row: gemini-3.6-flash (Gemini 3.6 Flash); retaining original verification timestamp if available.
- Pricing warning: Missing pricing row: gemini-3.7-flash (Gemini 3.7 Flash); retaining original verification timestamp if available.
- Pricing warning: Missing pricing row: gemini-3.8-flash (Gemini 3.8 Flash); retaining original verification timestamp if available.
- Pricing warning: Missing pricing row: gemini-4-argon (Gemini 4 Argon); retaining original verification timestamp if available.
- Pricing warning: Missing pricing row: gpt-5-mini (GPT-5 mini); retaining original verification timestamp if available.
- Pricing warning: Missing pricing row: gpt-5.4 (GPT-5.4); retaining original verification timestamp if available.
- Pricing warning: Missing pricing row: gpt-5.4-mini (GPT-5.4 mini); retaining original verification timestamp if available.
- Pricing warning: Missing pricing row: gpt-5.5 (GPT-5.5); retaining original verification timestamp if available.
- Pricing warning: Missing pricing row: gpt-5.6-terra (GPT-5.6 Terra); retaining original verification timestamp if available.
- Pricing warning: Missing pricing row: grok-4.6 (Grok 4.6); retaining original verification timestamp if available.
- Pricing warning: Missing pricing row: kimi-k2.7-code (Kimi K2.7 Code); retaining original verification timestamp if available.
- Pricing warning: Missing pricing row: mai-code-1-flash-picker (MAI-Code-1-Flash); retaining original verification timestamp if available.
- Pricing warning: Unmapped GitHub pricing model: Claude Fable 5.2
- Pricing warning: Unmapped GitHub pricing model: Claude Sonnet 4
- Pricing warning: Unmapped GitHub pricing model: GPT-5.4 nano
- Pricing warning: Unmapped GitHub pricing model: Kimi K3.1 Pro

| Source | Status | Suite | Retrieved | URL |
|---|---|---|---|---|
| artificialAnalysis | ok | n/a | 2026-12-18T15:27:21.2847815Z | https://artificialanalysis.ai/api/v2/language/models/free |
| artificialAnalysisCodingAgents | ok | n/a | 2026-12-18T15:27:22.9317103Z | https://artificialanalysis.ai/agents/coding-agents |
| artificialAnalysisComponents | ok | n/a | 2026-12-18T15:27:24.4704868Z | https://artificialanalysis.ai/models/claude-4-5-haiku |
| artificialAnalysisTaskCosts | ok | Artificial Analysis Intelligence Index v5.1 | 2026-12-18T15:27:24.8410774Z | https://artificialanalysis.ai/en/evaluations/artificial-analysis-intelligence-index |
| liveBench | ok | 2026-06-25 | 2026-12-18T15:27:24.9113695Z | https://livebench.ai/v1/table_2026_06_25.csv |

<details>
<summary>Grouped coverage and exclusions</summary>

| Kind | Configuration | Finding | Affected profiles |
|---|---|---|---|
| advisory warning | claude-opus-4.8 / high / default | model_retirement_scope_unconfirmed | agentic-implementation, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| advisory warning | claude-opus-4.8 / high / long_context | model_retirement_scope_unconfirmed | deep-reasoning |
| advisory warning | claude-opus-4.8 / low / default | model_retirement_scope_unconfirmed | agentic-implementation, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| advisory warning | claude-opus-4.8 / low / long_context | model_retirement_scope_unconfirmed | deep-reasoning |
| advisory warning | claude-opus-4.8 / max / default | model_retirement_scope_unconfirmed | agentic-implementation, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| advisory warning | claude-opus-4.8 / max / long_context | model_retirement_scope_unconfirmed | deep-reasoning |
| advisory warning | claude-opus-4.8 / medium / default | model_retirement_scope_unconfirmed | agentic-implementation, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| advisory warning | claude-opus-4.8 / medium / long_context | model_retirement_scope_unconfirmed | deep-reasoning |
| advisory warning | claude-opus-4.8 / xhigh / default | model_retirement_scope_unconfirmed | agentic-implementation, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| advisory warning | claude-opus-4.8 / xhigh / long_context | model_retirement_scope_unconfirmed | deep-reasoning |
| advisory warning | claude-sonnet-4.6 / high / default | model_retirement_scope_unconfirmed | agentic-implementation, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| advisory warning | claude-sonnet-4.6 / high / long_context | model_retirement_scope_unconfirmed | deep-reasoning |
| advisory warning | claude-sonnet-4.6 / low / default | model_retirement_scope_unconfirmed | agentic-implementation, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| advisory warning | claude-sonnet-4.6 / low / long_context | model_retirement_scope_unconfirmed | deep-reasoning |
| advisory warning | claude-sonnet-4.6 / max / default | model_retirement_scope_unconfirmed | agentic-implementation, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| advisory warning | claude-sonnet-4.6 / max / long_context | model_retirement_scope_unconfirmed | deep-reasoning |
| advisory warning | claude-sonnet-4.6 / medium / default | model_retirement_scope_unconfirmed | agentic-implementation, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| advisory warning | claude-sonnet-4.6 / medium / long_context | model_retirement_scope_unconfirmed | deep-reasoning |
| evidence gap | n/a / n/a / n/a | artificialAnalysisCodingAgents: 00d00ed401f759e666d469a0f7e99133: variant_unavailable_or_unknown | agentic-implementation |
| evidence gap | n/a / n/a / n/a | artificialAnalysisCodingAgents: 018a76df24f4269c568214cea47695e6: variant_unavailable_or_unknown | agentic-implementation |
| evidence gap | n/a / n/a / n/a | artificialAnalysisCodingAgents: 028d3cd51f559101d7c9850e48d97c20: model_or_provider_unresolved | agentic-implementation |
| evidence gap | n/a / n/a / n/a | artificialAnalysisCodingAgents: 0596a32a5c7349729a6ea0404d0635a9: model_or_provider_unresolved | agentic-implementation |
| evidence gap | n/a / n/a / n/a | artificialAnalysisCodingAgents: 09e56f8cd938c59b1a9a600141535ab0: composite_or_ambiguous_model_label 'Claude Fable 5.2 (Low, Default Fallback)' | agentic-implementation |
| evidence gap | n/a / n/a / n/a | artificialAnalysisCodingAgents: 0f1d2103f6d103bd8a53a5b62d0c7853: model_or_provider_unresolved | agentic-implementation |
| evidence gap | n/a / n/a / n/a | artificialAnalysisCodingAgents: 1a01cc82b1cc49d878a39abd10332271: model_or_provider_unresolved | agentic-implementation |
| evidence gap | n/a / n/a / n/a | artificialAnalysisCodingAgents: 291529f5989be92da6395f4bb93da395: model_or_provider_unresolved | agentic-implementation |
| evidence gap | n/a / n/a / n/a | artificialAnalysisCodingAgents: 37d7db5622db33bcc5c6824d564246e7: composite_or_ambiguous_model_label 'Claude Fable 5.2 (High, Default Fallback)' | agentic-implementation |
| evidence gap | n/a / n/a / n/a | artificialAnalysisCodingAgents: 4553886307abc03b6a785a5e0a54bcec: model_identity_unresolved_or_ambiguous 'DeepSeek V4.1 Flash 1017 (Max)' | agentic-implementation |
| evidence gap | n/a / n/a / n/a | artificialAnalysisCodingAgents: 45dbb3a650507c245c8c41f002b48efb: composite_or_ambiguous_model_label 'Claude Sonnet 5.5 (Medium, Default Fallback)' | agentic-implementation |
| evidence gap | n/a / n/a / n/a | artificialAnalysisCodingAgents: 4d278d53a18fbdcb5138d11466ea0b1b: composite_or_ambiguous_model_label 'Claude Sonnet 5.5 (Max, Default Fallback)' | agentic-implementation |
| evidence gap | n/a / n/a / n/a | artificialAnalysisCodingAgents: 50bbc9b99245e3d4c258a6fbd7af8575: composite_or_ambiguous_model_label 'Claude Opus 5.5 (Medium, Default Fallback)' | agentic-implementation |
| evidence gap | n/a / n/a / n/a | artificialAnalysisCodingAgents: 5188996d2a6dad5165cdeebb51f983fe: model_identity_unresolved_or_ambiguous 'GLM-5.3 (Max)' | agentic-implementation |
| evidence gap | n/a / n/a / n/a | artificialAnalysisCodingAgents: 53505a729c3f149f67bdea5edc344694: model_or_provider_unresolved | agentic-implementation |
| evidence gap | n/a / n/a / n/a | artificialAnalysisCodingAgents: 537f87161342041f30c641448bc50d80: model_or_provider_unresolved | agentic-implementation |
| evidence gap | n/a / n/a / n/a | artificialAnalysisCodingAgents: 5dfda0c81da51afcbeb49869c14445b2: model_or_provider_unresolved | agentic-implementation |
| evidence gap | n/a / n/a / n/a | artificialAnalysisCodingAgents: 67d0d20f297e10e1de111e2291ceebed: model_or_provider_unresolved | agentic-implementation |
| evidence gap | n/a / n/a / n/a | artificialAnalysisCodingAgents: 6e872dc3aa0bc90635d8ae831e28f074: model_identity_unresolved_or_ambiguous 'Qwen3.8 Max' | agentic-implementation |
| evidence gap | n/a / n/a / n/a | artificialAnalysisCodingAgents: 78442b1eea1f0b696ab08b6d12ec9354: composite_or_ambiguous_model_label 'Claude Fable 5.2 (Max, Default Fallback)' | agentic-implementation |
| evidence gap | n/a / n/a / n/a | artificialAnalysisCodingAgents: 79f7a4eb55eacb3274109fe6f099ebcb: model_or_provider_unresolved | agentic-implementation |
| evidence gap | n/a / n/a / n/a | artificialAnalysisCodingAgents: 8180f45e6f53fc70033de79909aa3b6c: model_identity_unresolved_or_ambiguous 'Muse Spark 1.3 (Max)' | agentic-implementation |
| evidence gap | n/a / n/a / n/a | artificialAnalysisCodingAgents: 824e2e0e0a0c18bd6dd031ab569a8088: model_or_provider_unresolved | agentic-implementation |
| evidence gap | n/a / n/a / n/a | artificialAnalysisCodingAgents: 8722627839efa6fb2bcdad00c61243aa: model_or_provider_unresolved | agentic-implementation |
| evidence gap | n/a / n/a / n/a | artificialAnalysisCodingAgents: 8af1e279b720966f0d7d0edb8de49b56: model_or_provider_unresolved | agentic-implementation |
| evidence gap | n/a / n/a / n/a | artificialAnalysisCodingAgents: 9820ee072540fb8c51becfc2b1f274c8: composite_or_ambiguous_model_label 'Claude Fable 5.2 (Xhigh, Default Fallback)' | agentic-implementation |
| evidence gap | n/a / n/a / n/a | artificialAnalysisCodingAgents: 98e53b1f02eee089dc8221078e300b3e: composite_or_ambiguous_model_label 'Claude Fable 5.1 (Max, Default Fallback)' | agentic-implementation |
| evidence gap | n/a / n/a / n/a | artificialAnalysisCodingAgents: a4291647f76dc1a9477ff2298d9ed924: model_or_provider_unresolved | agentic-implementation |
| evidence gap | n/a / n/a / n/a | artificialAnalysisCodingAgents: a633331915ac905dd65b69316cbe2d58: model_or_provider_unresolved | agentic-implementation |
| evidence gap | n/a / n/a / n/a | artificialAnalysisCodingAgents: ab4f6cb89f990484067eca06109875b3: model_identity_unresolved_or_ambiguous 'Muse Ember (Max)' | agentic-implementation |
| evidence gap | n/a / n/a / n/a | artificialAnalysisCodingAgents: ad1f505937d9446886b286573593bd42: model_or_provider_unresolved | agentic-implementation |
| evidence gap | n/a / n/a / n/a | artificialAnalysisCodingAgents: b02d0ed1020688cc426aebb910ee1cd8: composite_or_ambiguous_model_label 'Claude Fable 5.2 (Medium, Default Fallback)' | agentic-implementation |
| evidence gap | n/a / n/a / n/a | artificialAnalysisCodingAgents: b4fbcf18275aad4049cd12448d37af9f: model_or_provider_unresolved | agentic-implementation |
| evidence gap | n/a / n/a / n/a | artificialAnalysisCodingAgents: bee6601c0f98dfc96670b3f571896461: model_or_provider_unresolved | agentic-implementation |
| evidence gap | n/a / n/a / n/a | artificialAnalysisCodingAgents: c22f4fc2ed19f3839b073eee07189cb1: model_or_provider_unresolved | agentic-implementation |
| evidence gap | n/a / n/a / n/a | artificialAnalysisCodingAgents: ccbc84fee48d3dad8838002184be5448: model_or_provider_unresolved | agentic-implementation |
| evidence gap | n/a / n/a / n/a | artificialAnalysisCodingAgents: d04b23380964b9c6f01543ad9c6ae5cf: model_or_provider_unresolved | agentic-implementation |
| evidence gap | n/a / n/a / n/a | artificialAnalysisCodingAgents: d1adbf8dfc86e083530cd3bd6fefe018: composite_or_ambiguous_model_label 'Gemini 4 Carbon (high) + Claude Opus 5.5 critic (max)' | agentic-implementation |
| evidence gap | n/a / n/a / n/a | artificialAnalysisCodingAgents: d20d174e8840a19217422250b19d1368: model_or_provider_unresolved | agentic-implementation |
| evidence gap | n/a / n/a / n/a | artificialAnalysisCodingAgents: d2f54148e4c482373e6da4230a464711: model_or_provider_unresolved | agentic-implementation |
| evidence gap | n/a / n/a / n/a | artificialAnalysisCodingAgents: da3088d1680debe97b7b536e6908c548: model_or_provider_unresolved | agentic-implementation |
| evidence gap | n/a / n/a / n/a | artificialAnalysisCodingAgents: e00a520b90336304cd56ead289bb59f2: model_or_provider_unresolved | agentic-implementation |
| evidence gap | n/a / n/a / n/a | artificialAnalysisCodingAgents: e594775f1aa1026d8fa9385fa35f68b4: composite_or_ambiguous_model_label 'Claude Opus 5.5 (Max, Default Fallback)' | agentic-implementation |
| evidence gap | n/a / n/a / n/a | artificialAnalysisCodingAgents: e901ef6a925017029331f3708efa9146: model_or_provider_unresolved | agentic-implementation |
| evidence gap | n/a / n/a / n/a | artificialAnalysisCodingAgents: e9150db5061429910b5341e4f8bdc7a1: variant_unavailable_or_unknown | agentic-implementation |
| evidence gap | n/a / n/a / n/a | artificialAnalysisCodingAgents: e95951bb3d47e678e458c095051a40b5: model_or_provider_unresolved | agentic-implementation |
| evidence gap | n/a / n/a / n/a | artificialAnalysisCodingAgents: f2a45db5e76fe3bbb8d860dd7a5d63a2: model_or_provider_unresolved | agentic-implementation |
| evidence gap | n/a / n/a / n/a | artificialAnalysisCodingAgents: f45d850dff25dbb0c4d04ff33c2dd83a: model_or_provider_unresolved | agentic-implementation |
| evidence gap | n/a / n/a / n/a | artificialAnalysisCodingAgents: f83b8dc1b834e06b1dd1142e29bc77fc: model_identity_unresolved_or_ambiguous 'Muse Wonder (Max)' | agentic-implementation |
| evidence gap | n/a / n/a / n/a | artificialAnalysisCodingAgents: f9ae65b1cb63ed0a2f249b75a6f9d0fc: model_identity_unresolved_or_ambiguous 'Muse Ember 1.1 (Max)' | agentic-implementation |
| evidence gap | n/a / n/a / n/a | artificialAnalysisCodingAgents: gpt-6-luna, max: ambiguous_agent_variants (1c8122baf8cdaeecb765871a36701037, 3a3258eaf545a337b6138a06e5e7f743, 3f41f2dc009ca8115d3ac2793a0aa4c5, 44059b1749b7773326c3ee04acbfaba2, 580ca1c6ed3818b292db409a5422192b, 6c628b1c977e8577c72675a117254587, 850219a44de5b013a6c14881408a5e46, 9a8c4acd21727620f6c6ce0a4d6bb514, 9cb2ff4cbf2f3b86ad32c066a7ef0e86, 9dcfa6581ac43bf4b2143d9fcaed8caa, 9f43d3f7d2b5d32942a5e3409b4e8a64, b2557f69840e380290b64385d1fb71dd, dfd188afcae3249e8cbe71d4aa258568) | agentic-implementation |
| evidence gap | n/a / n/a / n/a | artificialAnalysisComponents: claude-fable-5-2: identity_ambiguous_or_effort_invalid | deep-reasoning, mechanical, orchestrator, visual-ui |
| evidence gap | n/a / n/a / n/a | artificialAnalysisComponents: claude-opus-5-5: identity_ambiguous_or_effort_invalid | deep-reasoning, mechanical, orchestrator, visual-ui |
| evidence gap | n/a / n/a / n/a | artificialAnalysisComponents: claude-sonnet-5-5: identity_ambiguous_or_effort_invalid | deep-reasoning, mechanical, orchestrator, visual-ui |
| evidence gap | n/a / n/a / n/a | claude-fable-5: no supported effort within the configured range | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | claude-fable-5.1: configuration capabilities_missing | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | claude-fable-5.2: configuration capabilities_missing | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | claude-haiku-4.5: artificialAnalysis.intelligenceIndex 'claude-4-5-haiku' score_missing_or_invalid | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | claude-haiku-4.5: artificialAnalysisCodingAgents effort 'none' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | claude-haiku-4.5: artificialAnalysisComponents.automationBench 'claude-4-5-haiku' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | claude-haiku-4.5: artificialAnalysisComponents.enterpriseOpsGym 'claude-4-5-haiku' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | claude-haiku-4.5: liveBench effort 'none' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | claude-haiku-5.5: artificialAnalysisCodingAgents effort 'high' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | claude-haiku-5.5: artificialAnalysisCodingAgents effort 'low' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | claude-haiku-5.5: artificialAnalysisCodingAgents effort 'medium' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | claude-haiku-5.5: artificialAnalysisCodingAgents effort 'xhigh' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | claude-haiku-5.5: artificialAnalysisComponents.automationBench 'claude-haiku-5-5-high' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | claude-haiku-5.5: artificialAnalysisComponents.automationBench 'claude-haiku-5-5-low' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | claude-haiku-5.5: artificialAnalysisComponents.automationBench 'claude-haiku-5-5-medium' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | claude-haiku-5.5: artificialAnalysisComponents.automationBench 'claude-haiku-5-5-xhigh' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | claude-haiku-5.5: artificialAnalysisComponents.automationBench 'claude-haiku-5-5' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | claude-haiku-5.5: artificialAnalysisComponents.enterpriseOpsGym 'claude-haiku-5-5-high' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | claude-haiku-5.5: artificialAnalysisComponents.enterpriseOpsGym 'claude-haiku-5-5-low' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | claude-haiku-5.5: artificialAnalysisComponents.enterpriseOpsGym 'claude-haiku-5-5-medium' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | claude-haiku-5.5: artificialAnalysisComponents.enterpriseOpsGym 'claude-haiku-5-5-xhigh' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | claude-haiku-5.5: artificialAnalysisComponents.enterpriseOpsGym 'claude-haiku-5-5' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | claude-haiku-5.5: artificialAnalysisComponents.lcr 'claude-haiku-5-5-high' score_missing_or_invalid | deep-reasoning |
| evidence gap | n/a / n/a / n/a | claude-haiku-5.5: artificialAnalysisComponents.lcr 'claude-haiku-5-5-low' score_missing_or_invalid | deep-reasoning |
| evidence gap | n/a / n/a / n/a | claude-haiku-5.5: artificialAnalysisComponents.lcr 'claude-haiku-5-5-medium' score_missing_or_invalid | deep-reasoning |
| evidence gap | n/a / n/a / n/a | claude-haiku-5.5: artificialAnalysisComponents.lcr 'claude-haiku-5-5-xhigh' score_missing_or_invalid | deep-reasoning |
| evidence gap | n/a / n/a / n/a | claude-haiku-5.5: artificialAnalysisComponents.mmmuPro 'claude-haiku-5-5-high' score_missing_or_invalid | visual-ui |
| evidence gap | n/a / n/a / n/a | claude-haiku-5.5: artificialAnalysisComponents.mmmuPro 'claude-haiku-5-5-low' score_missing_or_invalid | visual-ui |
| evidence gap | n/a / n/a / n/a | claude-haiku-5.5: artificialAnalysisComponents.mmmuPro 'claude-haiku-5-5-medium' score_missing_or_invalid | visual-ui |
| evidence gap | n/a / n/a / n/a | claude-haiku-5.5: artificialAnalysisComponents.mmmuPro 'claude-haiku-5-5-xhigh' score_missing_or_invalid | visual-ui |
| evidence gap | n/a / n/a / n/a | claude-haiku-5.5: artificialAnalysisComponents.mmmuPro 'claude-haiku-5-5' score_missing_or_invalid | visual-ui |
| evidence gap | n/a / n/a / n/a | claude-haiku-5.5: liveBench effort 'high' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | claude-haiku-5.5: liveBench effort 'low' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | claude-haiku-5.5: liveBench effort 'medium' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | claude-mythos-5: configuration capabilities_missing | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | claude-mythos-5.1: configuration capabilities_missing | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | claude-mythos-5.2: configuration capabilities_missing | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | claude-opus-4.8: artificialAnalysis effort 'high' alias_not_configured | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | claude-opus-4.8: artificialAnalysis effort 'low' alias_not_configured | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | claude-opus-4.8: artificialAnalysis effort 'medium' alias_not_configured | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | claude-opus-4.8: artificialAnalysis effort 'xhigh' alias_not_configured | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | claude-opus-4.8: artificialAnalysis.intelligenceIndex 'claude-opus-4-8' score_missing_or_invalid | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | claude-opus-4.8: artificialAnalysisCodingAgents effort 'high' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | claude-opus-4.8: artificialAnalysisCodingAgents effort 'low' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | claude-opus-4.8: artificialAnalysisCodingAgents effort 'max' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | claude-opus-4.8: artificialAnalysisCodingAgents effort 'medium' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | claude-opus-4.8: artificialAnalysisCodingAgents effort 'xhigh' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | claude-opus-4.8: artificialAnalysisComponents effort 'high' alias_not_configured | deep-reasoning, mechanical, orchestrator, visual-ui |
| evidence gap | n/a / n/a / n/a | claude-opus-4.8: artificialAnalysisComponents effort 'low' alias_not_configured | deep-reasoning, mechanical, orchestrator, visual-ui |
| evidence gap | n/a / n/a / n/a | claude-opus-4.8: artificialAnalysisComponents effort 'medium' alias_not_configured | deep-reasoning, mechanical, orchestrator, visual-ui |
| evidence gap | n/a / n/a / n/a | claude-opus-4.8: artificialAnalysisComponents effort 'xhigh' alias_not_configured | deep-reasoning, mechanical, orchestrator, visual-ui |
| evidence gap | n/a / n/a / n/a | claude-opus-4.8: artificialAnalysisComponents.automationBench 'claude-opus-4-8' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | claude-opus-4.8: artificialAnalysisComponents.enterpriseOpsGym 'claude-opus-4-8' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | claude-opus-4.8: artificialAnalysisComponents.lcr 'claude-opus-4-8' score_missing_or_invalid | deep-reasoning |
| evidence gap | n/a / n/a / n/a | claude-opus-4.8: artificialAnalysisComponents.mmmuPro 'claude-opus-4-8' score_missing_or_invalid | visual-ui |
| evidence gap | n/a / n/a / n/a | claude-opus-4.8: liveBench effort 'high' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | claude-opus-4.8: liveBench effort 'low' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | claude-opus-4.8: liveBench effort 'medium' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | claude-opus-4.8: liveBench effort 'xhigh' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | claude-opus-5.5: artificialAnalysis effort 'high' alias_not_configured | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | claude-opus-5.5: artificialAnalysis effort 'low' alias_not_configured | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | claude-opus-5.5: artificialAnalysis effort 'max' alias_not_configured | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | claude-opus-5.5: artificialAnalysis effort 'medium' alias_not_configured | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | claude-opus-5.5: artificialAnalysis effort 'xhigh' alias_not_configured | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | claude-opus-5.5: artificialAnalysisCodingAgents effort 'high' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | claude-opus-5.5: artificialAnalysisCodingAgents effort 'low' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | claude-opus-5.5: artificialAnalysisCodingAgents effort 'max' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | claude-opus-5.5: artificialAnalysisCodingAgents effort 'medium' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | claude-opus-5.5: artificialAnalysisCodingAgents effort 'xhigh' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | claude-opus-5.5: artificialAnalysisComponents effort 'high' alias_not_configured | deep-reasoning, mechanical, orchestrator, visual-ui |
| evidence gap | n/a / n/a / n/a | claude-opus-5.5: artificialAnalysisComponents effort 'low' alias_not_configured | deep-reasoning, mechanical, orchestrator, visual-ui |
| evidence gap | n/a / n/a / n/a | claude-opus-5.5: artificialAnalysisComponents effort 'max' alias_not_configured | deep-reasoning, mechanical, orchestrator, visual-ui |
| evidence gap | n/a / n/a / n/a | claude-opus-5.5: artificialAnalysisComponents effort 'medium' alias_not_configured | deep-reasoning, mechanical, orchestrator, visual-ui |
| evidence gap | n/a / n/a / n/a | claude-opus-5.5: artificialAnalysisComponents effort 'xhigh' alias_not_configured | deep-reasoning, mechanical, orchestrator, visual-ui |
| evidence gap | n/a / n/a / n/a | claude-opus-5.5: liveBench effort 'high' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | claude-opus-5.5: liveBench effort 'low' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | claude-opus-5.5: liveBench effort 'medium' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | claude-sonnet-4.6: artificialAnalysis effort 'high' alias_not_configured | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | claude-sonnet-4.6: artificialAnalysis effort 'low' alias_not_configured | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | claude-sonnet-4.6: artificialAnalysis effort 'medium' alias_not_configured | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | claude-sonnet-4.6: artificialAnalysis.intelligenceIndex 'claude-sonnet-4-6-adaptive' score_missing_or_invalid | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | claude-sonnet-4.6: artificialAnalysisCodingAgents effort 'high' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | claude-sonnet-4.6: artificialAnalysisCodingAgents effort 'low' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | claude-sonnet-4.6: artificialAnalysisCodingAgents effort 'max' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | claude-sonnet-4.6: artificialAnalysisCodingAgents effort 'medium' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | claude-sonnet-4.6: artificialAnalysisComponents effort 'high' alias_not_configured | deep-reasoning, mechanical, orchestrator, visual-ui |
| evidence gap | n/a / n/a / n/a | claude-sonnet-4.6: artificialAnalysisComponents effort 'low' alias_not_configured | deep-reasoning, mechanical, orchestrator, visual-ui |
| evidence gap | n/a / n/a / n/a | claude-sonnet-4.6: artificialAnalysisComponents effort 'medium' alias_not_configured | deep-reasoning, mechanical, orchestrator, visual-ui |
| evidence gap | n/a / n/a / n/a | claude-sonnet-4.6: artificialAnalysisComponents.automationBench 'claude-sonnet-4-6-adaptive' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | claude-sonnet-4.6: artificialAnalysisComponents.enterpriseOpsGym 'claude-sonnet-4-6-adaptive' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | claude-sonnet-4.6: artificialAnalysisComponents.lcr 'claude-sonnet-4-6-adaptive' score_missing_or_invalid | deep-reasoning |
| evidence gap | n/a / n/a / n/a | claude-sonnet-4.6: artificialAnalysisComponents.mmmuPro 'claude-sonnet-4-6-adaptive' score_missing_or_invalid | visual-ui |
| evidence gap | n/a / n/a / n/a | claude-sonnet-4.6: liveBench effort 'high' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | claude-sonnet-4.6: liveBench effort 'low' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | claude-sonnet-4.6: liveBench effort 'max' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | claude-sonnet-5: artificialAnalysis.intelligenceIndex 'claude-sonnet-5-high' score_missing_or_invalid | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | claude-sonnet-5: artificialAnalysis.intelligenceIndex 'claude-sonnet-5-low' score_missing_or_invalid | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | claude-sonnet-5: artificialAnalysis.intelligenceIndex 'claude-sonnet-5-medium' score_missing_or_invalid | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | claude-sonnet-5: artificialAnalysis.intelligenceIndex 'claude-sonnet-5-xhigh' score_missing_or_invalid | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | claude-sonnet-5: artificialAnalysis.intelligenceIndex 'claude-sonnet-5' score_missing_or_invalid | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | claude-sonnet-5: artificialAnalysisCodingAgents effort 'high' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | claude-sonnet-5: artificialAnalysisCodingAgents effort 'low' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | claude-sonnet-5: artificialAnalysisCodingAgents effort 'max' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | claude-sonnet-5: artificialAnalysisCodingAgents effort 'medium' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | claude-sonnet-5: artificialAnalysisCodingAgents effort 'xhigh' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | claude-sonnet-5: artificialAnalysisComponents.automationBench 'claude-sonnet-5-high' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | claude-sonnet-5: artificialAnalysisComponents.automationBench 'claude-sonnet-5-low' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | claude-sonnet-5: artificialAnalysisComponents.automationBench 'claude-sonnet-5-medium' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | claude-sonnet-5: artificialAnalysisComponents.automationBench 'claude-sonnet-5-xhigh' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | claude-sonnet-5: artificialAnalysisComponents.automationBench 'claude-sonnet-5' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | claude-sonnet-5: artificialAnalysisComponents.enterpriseOpsGym 'claude-sonnet-5-high' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | claude-sonnet-5: artificialAnalysisComponents.enterpriseOpsGym 'claude-sonnet-5-low' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | claude-sonnet-5: artificialAnalysisComponents.enterpriseOpsGym 'claude-sonnet-5-medium' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | claude-sonnet-5: artificialAnalysisComponents.enterpriseOpsGym 'claude-sonnet-5-xhigh' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | claude-sonnet-5: artificialAnalysisComponents.enterpriseOpsGym 'claude-sonnet-5' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | claude-sonnet-5: artificialAnalysisComponents.lcr 'claude-sonnet-5-high' score_missing_or_invalid | deep-reasoning |
| evidence gap | n/a / n/a / n/a | claude-sonnet-5: artificialAnalysisComponents.lcr 'claude-sonnet-5-low' score_missing_or_invalid | deep-reasoning |
| evidence gap | n/a / n/a / n/a | claude-sonnet-5: artificialAnalysisComponents.lcr 'claude-sonnet-5-medium' score_missing_or_invalid | deep-reasoning |
| evidence gap | n/a / n/a / n/a | claude-sonnet-5: artificialAnalysisComponents.lcr 'claude-sonnet-5-xhigh' score_missing_or_invalid | deep-reasoning |
| evidence gap | n/a / n/a / n/a | claude-sonnet-5: artificialAnalysisComponents.lcr 'claude-sonnet-5' score_missing_or_invalid | deep-reasoning |
| evidence gap | n/a / n/a / n/a | claude-sonnet-5: artificialAnalysisComponents.mmmuPro 'claude-sonnet-5-high' score_missing_or_invalid | visual-ui |
| evidence gap | n/a / n/a / n/a | claude-sonnet-5: artificialAnalysisComponents.mmmuPro 'claude-sonnet-5-low' score_missing_or_invalid | visual-ui |
| evidence gap | n/a / n/a / n/a | claude-sonnet-5: artificialAnalysisComponents.mmmuPro 'claude-sonnet-5-medium' score_missing_or_invalid | visual-ui |
| evidence gap | n/a / n/a / n/a | claude-sonnet-5: artificialAnalysisComponents.mmmuPro 'claude-sonnet-5-xhigh' score_missing_or_invalid | visual-ui |
| evidence gap | n/a / n/a / n/a | claude-sonnet-5: artificialAnalysisComponents.mmmuPro 'claude-sonnet-5' score_missing_or_invalid | visual-ui |
| evidence gap | n/a / n/a / n/a | claude-sonnet-5: liveBench effort 'high' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | claude-sonnet-5: liveBench effort 'low' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | claude-sonnet-5: liveBench effort 'max' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | claude-sonnet-5: liveBench effort 'medium' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | claude-sonnet-5.5: artificialAnalysis effort 'high' alias_not_configured | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | claude-sonnet-5.5: artificialAnalysis effort 'low' alias_not_configured | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | claude-sonnet-5.5: artificialAnalysis effort 'max' alias_not_configured | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | claude-sonnet-5.5: artificialAnalysis effort 'medium' alias_not_configured | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | claude-sonnet-5.5: artificialAnalysis effort 'xhigh' alias_not_configured | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | claude-sonnet-5.5: artificialAnalysisCodingAgents effort 'high' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | claude-sonnet-5.5: artificialAnalysisCodingAgents effort 'low' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | claude-sonnet-5.5: artificialAnalysisCodingAgents effort 'max' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | claude-sonnet-5.5: artificialAnalysisCodingAgents effort 'medium' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | claude-sonnet-5.5: artificialAnalysisCodingAgents effort 'xhigh' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | claude-sonnet-5.5: artificialAnalysisComponents effort 'high' alias_not_configured | deep-reasoning, mechanical, orchestrator, visual-ui |
| evidence gap | n/a / n/a / n/a | claude-sonnet-5.5: artificialAnalysisComponents effort 'low' alias_not_configured | deep-reasoning, mechanical, orchestrator, visual-ui |
| evidence gap | n/a / n/a / n/a | claude-sonnet-5.5: artificialAnalysisComponents effort 'max' alias_not_configured | deep-reasoning, mechanical, orchestrator, visual-ui |
| evidence gap | n/a / n/a / n/a | claude-sonnet-5.5: artificialAnalysisComponents effort 'medium' alias_not_configured | deep-reasoning, mechanical, orchestrator, visual-ui |
| evidence gap | n/a / n/a / n/a | claude-sonnet-5.5: artificialAnalysisComponents effort 'xhigh' alias_not_configured | deep-reasoning, mechanical, orchestrator, visual-ui |
| evidence gap | n/a / n/a / n/a | claude-sonnet-5.5: liveBench effort 'high' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | claude-sonnet-5.5: liveBench effort 'low' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | claude-sonnet-5.5: liveBench effort 'medium' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | gemini-3.8-flash: artificialAnalysis.intelligenceIndex 'gemini-3-8-flash-low' score_missing_or_invalid | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | gemini-3.8-flash: artificialAnalysis.intelligenceIndex 'gemini-3-8-flash-medium' score_missing_or_invalid | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | gemini-3.8-flash: artificialAnalysis.intelligenceIndex 'gemini-3-8-flash' score_missing_or_invalid | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | gemini-3.8-flash: artificialAnalysisCodingAgents effort 'high' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | gemini-3.8-flash: artificialAnalysisCodingAgents effort 'low' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | gemini-3.8-flash: artificialAnalysisCodingAgents effort 'medium' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | gemini-3.8-flash: artificialAnalysisComponents.automationBench 'gemini-3-8-flash-low' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | gemini-3.8-flash: artificialAnalysisComponents.automationBench 'gemini-3-8-flash-medium' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | gemini-3.8-flash: artificialAnalysisComponents.automationBench 'gemini-3-8-flash' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | gemini-3.8-flash: artificialAnalysisComponents.enterpriseOpsGym 'gemini-3-8-flash-low' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | gemini-3.8-flash: artificialAnalysisComponents.enterpriseOpsGym 'gemini-3-8-flash-medium' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | gemini-3.8-flash: artificialAnalysisComponents.enterpriseOpsGym 'gemini-3-8-flash' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | gemini-3.8-flash: artificialAnalysisComponents.lcr 'gemini-3-8-flash-low' score_missing_or_invalid | deep-reasoning |
| evidence gap | n/a / n/a / n/a | gemini-3.8-flash: artificialAnalysisComponents.lcr 'gemini-3-8-flash-medium' score_missing_or_invalid | deep-reasoning |
| evidence gap | n/a / n/a / n/a | gemini-3.8-flash: artificialAnalysisComponents.lcr 'gemini-3-8-flash' score_missing_or_invalid | deep-reasoning |
| evidence gap | n/a / n/a / n/a | gemini-3.8-flash: artificialAnalysisComponents.mmmuPro 'gemini-3-8-flash-low' score_missing_or_invalid | visual-ui |
| evidence gap | n/a / n/a / n/a | gemini-3.8-flash: artificialAnalysisComponents.mmmuPro 'gemini-3-8-flash-medium' score_missing_or_invalid | visual-ui |
| evidence gap | n/a / n/a / n/a | gemini-3.8-flash: artificialAnalysisComponents.mmmuPro 'gemini-3-8-flash' score_missing_or_invalid | visual-ui |
| evidence gap | n/a / n/a / n/a | gemini-3.8-flash: liveBench effort 'low' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | gemini-3.8-flash: liveBench effort 'medium' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | gemini-4-argon: artificialAnalysis effort 'high' alias_not_configured | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | gemini-4-argon: artificialAnalysis effort 'low' alias_not_configured | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | gemini-4-argon: artificialAnalysis effort 'medium' alias_not_configured | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | gemini-4-argon: artificialAnalysisCodingAgents effort 'low' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | gemini-4-argon: artificialAnalysisCodingAgents effort 'medium' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | gemini-4-argon: artificialAnalysisComponents effort 'high' alias_not_configured | deep-reasoning, mechanical, orchestrator, visual-ui |
| evidence gap | n/a / n/a / n/a | gemini-4-argon: artificialAnalysisComponents effort 'low' alias_not_configured | deep-reasoning, mechanical, orchestrator, visual-ui |
| evidence gap | n/a / n/a / n/a | gemini-4-argon: artificialAnalysisComponents effort 'medium' alias_not_configured | deep-reasoning, mechanical, orchestrator, visual-ui |
| evidence gap | n/a / n/a / n/a | gemini-4-argon: liveBench effort 'high' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | gemini-4-argon: liveBench effort 'low' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | gemini-4-argon: liveBench effort 'medium' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | gemini-4-carbon: artificialAnalysis effort 'low' alias_not_configured | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | gemini-4-carbon: artificialAnalysis effort 'medium' alias_not_configured | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | gemini-4-carbon: artificialAnalysisCodingAgents effort 'low' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | gemini-4-carbon: artificialAnalysisCodingAgents effort 'medium' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | gemini-4-carbon: artificialAnalysisComponents effort 'low' alias_not_configured | deep-reasoning, mechanical, orchestrator, visual-ui |
| evidence gap | n/a / n/a / n/a | gemini-4-carbon: artificialAnalysisComponents effort 'medium' alias_not_configured | deep-reasoning, mechanical, orchestrator, visual-ui |
| evidence gap | n/a / n/a / n/a | gemini-4-carbon: artificialAnalysisComponents.automationBench 'gemini-4-carbon' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | gemini-4-carbon: artificialAnalysisComponents.enterpriseOpsGym 'gemini-4-carbon' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | gemini-4-carbon: artificialAnalysisComponents.lcr 'gemini-4-carbon' score_missing_or_invalid | deep-reasoning |
| evidence gap | n/a / n/a / n/a | gemini-4-carbon: artificialAnalysisComponents.mmmuPro 'gemini-4-carbon' score_missing_or_invalid | visual-ui |
| evidence gap | n/a / n/a / n/a | gemini-4-carbon: liveBench effort 'high' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | gemini-4-carbon: liveBench effort 'low' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | gemini-4-carbon: liveBench effort 'medium' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | gemini-4-hydrogen: artificialAnalysis effort 'high' alias_not_configured | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | gemini-4-hydrogen: artificialAnalysis effort 'low' alias_not_configured | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | gemini-4-hydrogen: artificialAnalysis effort 'medium' alias_not_configured | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | gemini-4-hydrogen: artificialAnalysisCodingAgents effort 'low' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | gemini-4-hydrogen: artificialAnalysisCodingAgents effort 'medium' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | gemini-4-hydrogen: artificialAnalysisComponents effort 'high' alias_not_configured | deep-reasoning, mechanical, orchestrator, visual-ui |
| evidence gap | n/a / n/a / n/a | gemini-4-hydrogen: artificialAnalysisComponents effort 'low' alias_not_configured | deep-reasoning, mechanical, orchestrator, visual-ui |
| evidence gap | n/a / n/a / n/a | gemini-4-hydrogen: artificialAnalysisComponents effort 'medium' alias_not_configured | deep-reasoning, mechanical, orchestrator, visual-ui |
| evidence gap | n/a / n/a / n/a | gemini-4-hydrogen: artificialAnalysisComponents.automationBench 'gemini-4-hydrogen' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | gemini-4-hydrogen: artificialAnalysisComponents.enterpriseOpsGym 'gemini-4-hydrogen' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | gemini-4-hydrogen: artificialAnalysisComponents.lcr 'gemini-4-hydrogen' score_missing_or_invalid | deep-reasoning |
| evidence gap | n/a / n/a / n/a | gemini-4-hydrogen: artificialAnalysisComponents.mmmuPro 'gemini-4-hydrogen' score_missing_or_invalid | visual-ui |
| evidence gap | n/a / n/a / n/a | gemini-4-hydrogen: liveBench effort 'high' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | gemini-4-hydrogen: liveBench effort 'low' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | gemini-4-hydrogen: liveBench effort 'medium' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | gemini-4-hydrogen: liveBench effort 'xhigh' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | gemini-4-neon: artificialAnalysis effort 'high' alias_not_configured | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | gemini-4-neon: artificialAnalysis effort 'low' alias_not_configured | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | gemini-4-neon: artificialAnalysis effort 'medium' alias_not_configured | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | gemini-4-neon: artificialAnalysisCodingAgents effort 'low' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | gemini-4-neon: artificialAnalysisCodingAgents effort 'medium' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | gemini-4-neon: artificialAnalysisComponents effort 'high' alias_not_configured | deep-reasoning, mechanical, orchestrator, visual-ui |
| evidence gap | n/a / n/a / n/a | gemini-4-neon: artificialAnalysisComponents effort 'low' alias_not_configured | deep-reasoning, mechanical, orchestrator, visual-ui |
| evidence gap | n/a / n/a / n/a | gemini-4-neon: artificialAnalysisComponents effort 'medium' alias_not_configured | deep-reasoning, mechanical, orchestrator, visual-ui |
| evidence gap | n/a / n/a / n/a | gemini-4-neon: artificialAnalysisComponents.automationBench 'gemini-4-neon' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | gemini-4-neon: artificialAnalysisComponents.enterpriseOpsGym 'gemini-4-neon' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | gemini-4-neon: artificialAnalysisComponents.lcr 'gemini-4-neon' score_missing_or_invalid | deep-reasoning |
| evidence gap | n/a / n/a / n/a | gemini-4-neon: artificialAnalysisComponents.mmmuPro 'gemini-4-neon' score_missing_or_invalid | visual-ui |
| evidence gap | n/a / n/a / n/a | gemini-4-neon: liveBench effort 'high' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | gemini-4-neon: liveBench effort 'low' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | gemini-4-neon: liveBench effort 'medium' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | gemini-4-neon: liveBench effort 'xhigh' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-5.3-codex: artificialAnalysis effort 'high' alias_not_configured | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | gpt-5.3-codex: artificialAnalysis effort 'low' alias_not_configured | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | gpt-5.3-codex: artificialAnalysis effort 'medium' alias_not_configured | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | gpt-5.3-codex: artificialAnalysis.intelligenceIndex 'gpt-5-3-codex' score_missing_or_invalid | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | gpt-5.3-codex: artificialAnalysisCodingAgents effort 'high' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | gpt-5.3-codex: artificialAnalysisCodingAgents effort 'low' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | gpt-5.3-codex: artificialAnalysisCodingAgents effort 'medium' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | gpt-5.3-codex: artificialAnalysisCodingAgents effort 'xhigh' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | gpt-5.3-codex: artificialAnalysisComponents effort 'high' alias_not_configured | deep-reasoning, mechanical, orchestrator, visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-5.3-codex: artificialAnalysisComponents effort 'low' alias_not_configured | deep-reasoning, mechanical, orchestrator, visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-5.3-codex: artificialAnalysisComponents effort 'medium' alias_not_configured | deep-reasoning, mechanical, orchestrator, visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-5.3-codex: artificialAnalysisComponents.automationBench 'gpt-5-3-codex' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | gpt-5.3-codex: artificialAnalysisComponents.enterpriseOpsGym 'gpt-5-3-codex' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | gpt-5.3-codex: artificialAnalysisComponents.lcr 'gpt-5-3-codex' score_missing_or_invalid | deep-reasoning |
| evidence gap | n/a / n/a / n/a | gpt-5.3-codex: artificialAnalysisComponents.mmmuPro 'gpt-5-3-codex' score_missing_or_invalid | visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-5.3-codex: liveBench effort 'high' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-5.3-codex: liveBench effort 'low' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-5.3-codex: liveBench effort 'medium' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-5.3-codex: liveBench effort 'xhigh' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-5.6-luna: artificialAnalysis effort 'none' alias_not_configured | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | gpt-5.6-luna: artificialAnalysis.intelligenceIndex 'gpt-5-6-luna-high' score_missing_or_invalid | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | gpt-5.6-luna: artificialAnalysis.intelligenceIndex 'gpt-5-6-luna-low' score_missing_or_invalid | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | gpt-5.6-luna: artificialAnalysis.intelligenceIndex 'gpt-5-6-luna-medium' score_missing_or_invalid | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | gpt-5.6-luna: artificialAnalysis.intelligenceIndex 'gpt-5-6-luna-xhigh' score_missing_or_invalid | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | gpt-5.6-luna: artificialAnalysis.intelligenceIndex 'gpt-5-6-luna' score_missing_or_invalid | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | gpt-5.6-luna: artificialAnalysisCodingAgents effort 'high' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | gpt-5.6-luna: artificialAnalysisCodingAgents effort 'low' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | gpt-5.6-luna: artificialAnalysisCodingAgents effort 'max' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | gpt-5.6-luna: artificialAnalysisCodingAgents effort 'medium' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | gpt-5.6-luna: artificialAnalysisCodingAgents effort 'none' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | gpt-5.6-luna: artificialAnalysisCodingAgents effort 'xhigh' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | gpt-5.6-luna: artificialAnalysisComponents effort 'none' alias_not_configured | deep-reasoning, mechanical, orchestrator, visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-5.6-luna: artificialAnalysisComponents.automationBench 'gpt-5-6-luna-high' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | gpt-5.6-luna: artificialAnalysisComponents.automationBench 'gpt-5-6-luna-low' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | gpt-5.6-luna: artificialAnalysisComponents.automationBench 'gpt-5-6-luna-medium' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | gpt-5.6-luna: artificialAnalysisComponents.automationBench 'gpt-5-6-luna-xhigh' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | gpt-5.6-luna: artificialAnalysisComponents.automationBench 'gpt-5-6-luna' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | gpt-5.6-luna: artificialAnalysisComponents.enterpriseOpsGym 'gpt-5-6-luna-high' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | gpt-5.6-luna: artificialAnalysisComponents.enterpriseOpsGym 'gpt-5-6-luna-low' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | gpt-5.6-luna: artificialAnalysisComponents.enterpriseOpsGym 'gpt-5-6-luna-medium' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | gpt-5.6-luna: artificialAnalysisComponents.enterpriseOpsGym 'gpt-5-6-luna-xhigh' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | gpt-5.6-luna: artificialAnalysisComponents.enterpriseOpsGym 'gpt-5-6-luna' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | gpt-5.6-luna: artificialAnalysisComponents.lcr 'gpt-5-6-luna-high' score_missing_or_invalid | deep-reasoning |
| evidence gap | n/a / n/a / n/a | gpt-5.6-luna: artificialAnalysisComponents.lcr 'gpt-5-6-luna-low' score_missing_or_invalid | deep-reasoning |
| evidence gap | n/a / n/a / n/a | gpt-5.6-luna: artificialAnalysisComponents.lcr 'gpt-5-6-luna-medium' score_missing_or_invalid | deep-reasoning |
| evidence gap | n/a / n/a / n/a | gpt-5.6-luna: artificialAnalysisComponents.lcr 'gpt-5-6-luna-xhigh' score_missing_or_invalid | deep-reasoning |
| evidence gap | n/a / n/a / n/a | gpt-5.6-luna: artificialAnalysisComponents.lcr 'gpt-5-6-luna' score_missing_or_invalid | deep-reasoning |
| evidence gap | n/a / n/a / n/a | gpt-5.6-luna: artificialAnalysisComponents.mmmuPro 'gpt-5-6-luna-high' score_missing_or_invalid | visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-5.6-luna: artificialAnalysisComponents.mmmuPro 'gpt-5-6-luna-low' score_missing_or_invalid | visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-5.6-luna: artificialAnalysisComponents.mmmuPro 'gpt-5-6-luna-medium' score_missing_or_invalid | visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-5.6-luna: artificialAnalysisComponents.mmmuPro 'gpt-5-6-luna-xhigh' score_missing_or_invalid | visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-5.6-luna: artificialAnalysisComponents.mmmuPro 'gpt-5-6-luna' score_missing_or_invalid | visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-5.6-luna: liveBench effort 'high' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-5.6-luna: liveBench effort 'low' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-5.6-luna: liveBench effort 'medium' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-5.6-luna: liveBench effort 'none' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-5.6-luna: liveBench effort 'xhigh' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-5.6-sol: artificialAnalysis effort 'none' alias_not_configured | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | gpt-5.6-sol: artificialAnalysis.intelligenceIndex 'gpt-5-6-sol-high' score_missing_or_invalid | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | gpt-5.6-sol: artificialAnalysis.intelligenceIndex 'gpt-5-6-sol-low' score_missing_or_invalid | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | gpt-5.6-sol: artificialAnalysis.intelligenceIndex 'gpt-5-6-sol-medium' score_missing_or_invalid | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | gpt-5.6-sol: artificialAnalysis.intelligenceIndex 'gpt-5-6-sol-xhigh' score_missing_or_invalid | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | gpt-5.6-sol: artificialAnalysis.intelligenceIndex 'gpt-5-6-sol' score_missing_or_invalid | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | gpt-5.6-sol: artificialAnalysisCodingAgents effort 'high' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | gpt-5.6-sol: artificialAnalysisCodingAgents effort 'low' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | gpt-5.6-sol: artificialAnalysisCodingAgents effort 'max' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | gpt-5.6-sol: artificialAnalysisCodingAgents effort 'medium' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | gpt-5.6-sol: artificialAnalysisCodingAgents effort 'none' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | gpt-5.6-sol: artificialAnalysisCodingAgents effort 'xhigh' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | gpt-5.6-sol: artificialAnalysisComponents effort 'none' alias_not_configured | deep-reasoning, mechanical, orchestrator, visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-5.6-sol: artificialAnalysisComponents.automationBench 'gpt-5-6-sol-high' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | gpt-5.6-sol: artificialAnalysisComponents.automationBench 'gpt-5-6-sol-low' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | gpt-5.6-sol: artificialAnalysisComponents.automationBench 'gpt-5-6-sol-medium' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | gpt-5.6-sol: artificialAnalysisComponents.automationBench 'gpt-5-6-sol-xhigh' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | gpt-5.6-sol: artificialAnalysisComponents.automationBench 'gpt-5-6-sol' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | gpt-5.6-sol: artificialAnalysisComponents.enterpriseOpsGym 'gpt-5-6-sol-high' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | gpt-5.6-sol: artificialAnalysisComponents.enterpriseOpsGym 'gpt-5-6-sol-low' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | gpt-5.6-sol: artificialAnalysisComponents.enterpriseOpsGym 'gpt-5-6-sol-medium' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | gpt-5.6-sol: artificialAnalysisComponents.enterpriseOpsGym 'gpt-5-6-sol-xhigh' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | gpt-5.6-sol: artificialAnalysisComponents.enterpriseOpsGym 'gpt-5-6-sol' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | gpt-5.6-sol: artificialAnalysisComponents.lcr 'gpt-5-6-sol-high' score_missing_or_invalid | deep-reasoning |
| evidence gap | n/a / n/a / n/a | gpt-5.6-sol: artificialAnalysisComponents.lcr 'gpt-5-6-sol-low' score_missing_or_invalid | deep-reasoning |
| evidence gap | n/a / n/a / n/a | gpt-5.6-sol: artificialAnalysisComponents.lcr 'gpt-5-6-sol-medium' score_missing_or_invalid | deep-reasoning |
| evidence gap | n/a / n/a / n/a | gpt-5.6-sol: artificialAnalysisComponents.lcr 'gpt-5-6-sol-xhigh' score_missing_or_invalid | deep-reasoning |
| evidence gap | n/a / n/a / n/a | gpt-5.6-sol: artificialAnalysisComponents.lcr 'gpt-5-6-sol' score_missing_or_invalid | deep-reasoning |
| evidence gap | n/a / n/a / n/a | gpt-5.6-sol: artificialAnalysisComponents.mmmuPro 'gpt-5-6-sol-high' score_missing_or_invalid | visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-5.6-sol: artificialAnalysisComponents.mmmuPro 'gpt-5-6-sol-low' score_missing_or_invalid | visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-5.6-sol: artificialAnalysisComponents.mmmuPro 'gpt-5-6-sol-medium' score_missing_or_invalid | visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-5.6-sol: artificialAnalysisComponents.mmmuPro 'gpt-5-6-sol-xhigh' score_missing_or_invalid | visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-5.6-sol: artificialAnalysisComponents.mmmuPro 'gpt-5-6-sol' score_missing_or_invalid | visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-5.6-sol: liveBench effort 'high' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-5.6-sol: liveBench effort 'low' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-5.6-sol: liveBench effort 'medium' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-5.6-sol: liveBench effort 'none' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-5.6-sol: liveBench effort 'xhigh' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-6-astra: artificialAnalysis.intelligenceIndex 'gpt-6-astra-high' score_missing_or_invalid | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | gpt-6-astra: artificialAnalysis.intelligenceIndex 'gpt-6-astra-low' score_missing_or_invalid | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | gpt-6-astra: artificialAnalysis.intelligenceIndex 'gpt-6-astra-medium' score_missing_or_invalid | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | gpt-6-astra: artificialAnalysis.intelligenceIndex 'gpt-6-astra-xhigh' score_missing_or_invalid | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | gpt-6-astra: artificialAnalysis.intelligenceIndex 'gpt-6-astra' score_missing_or_invalid | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | gpt-6-astra: artificialAnalysisCodingAgents effort 'high' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | gpt-6-astra: artificialAnalysisCodingAgents effort 'low' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | gpt-6-astra: artificialAnalysisCodingAgents effort 'medium' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | gpt-6-astra: artificialAnalysisCodingAgents effort 'xhigh' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | gpt-6-astra: artificialAnalysisComponents.automationBench 'gpt-6-astra-high' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | gpt-6-astra: artificialAnalysisComponents.automationBench 'gpt-6-astra-low' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | gpt-6-astra: artificialAnalysisComponents.automationBench 'gpt-6-astra-medium' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | gpt-6-astra: artificialAnalysisComponents.automationBench 'gpt-6-astra-xhigh' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | gpt-6-astra: artificialAnalysisComponents.automationBench 'gpt-6-astra' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | gpt-6-astra: artificialAnalysisComponents.enterpriseOpsGym 'gpt-6-astra-high' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | gpt-6-astra: artificialAnalysisComponents.enterpriseOpsGym 'gpt-6-astra-low' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | gpt-6-astra: artificialAnalysisComponents.enterpriseOpsGym 'gpt-6-astra-medium' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | gpt-6-astra: artificialAnalysisComponents.enterpriseOpsGym 'gpt-6-astra-xhigh' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | gpt-6-astra: artificialAnalysisComponents.enterpriseOpsGym 'gpt-6-astra' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | gpt-6-astra: artificialAnalysisComponents.lcr 'gpt-6-astra-high' score_missing_or_invalid | deep-reasoning |
| evidence gap | n/a / n/a / n/a | gpt-6-astra: artificialAnalysisComponents.lcr 'gpt-6-astra-low' score_missing_or_invalid | deep-reasoning |
| evidence gap | n/a / n/a / n/a | gpt-6-astra: artificialAnalysisComponents.lcr 'gpt-6-astra-medium' score_missing_or_invalid | deep-reasoning |
| evidence gap | n/a / n/a / n/a | gpt-6-astra: artificialAnalysisComponents.lcr 'gpt-6-astra-xhigh' score_missing_or_invalid | deep-reasoning |
| evidence gap | n/a / n/a / n/a | gpt-6-astra: artificialAnalysisComponents.lcr 'gpt-6-astra' score_missing_or_invalid | deep-reasoning |
| evidence gap | n/a / n/a / n/a | gpt-6-astra: artificialAnalysisComponents.mmmuPro 'gpt-6-astra-high' score_missing_or_invalid | visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-6-astra: artificialAnalysisComponents.mmmuPro 'gpt-6-astra-low' score_missing_or_invalid | visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-6-astra: artificialAnalysisComponents.mmmuPro 'gpt-6-astra-medium' score_missing_or_invalid | visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-6-astra: artificialAnalysisComponents.mmmuPro 'gpt-6-astra-xhigh' score_missing_or_invalid | visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-6-astra: artificialAnalysisComponents.mmmuPro 'gpt-6-astra' score_missing_or_invalid | visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-6-astra: liveBench effort 'high' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-6-astra: liveBench effort 'low' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-6-astra: liveBench effort 'medium' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-6-astra: liveBench effort 'xhigh' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-6-luna: artificialAnalysis effort 'none' alias_not_configured | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | gpt-6-luna: artificialAnalysisCodingAgents effort 'high' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | gpt-6-luna: artificialAnalysisCodingAgents effort 'low' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | gpt-6-luna: artificialAnalysisCodingAgents effort 'max' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | gpt-6-luna: artificialAnalysisCodingAgents effort 'medium' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | gpt-6-luna: artificialAnalysisCodingAgents effort 'none' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | gpt-6-luna: artificialAnalysisCodingAgents effort 'xhigh' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | gpt-6-luna: artificialAnalysisComponents effort 'none' alias_not_configured | deep-reasoning, mechanical, orchestrator, visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-6-luna: artificialAnalysisComponents.automationBench 'gpt-6-luna-high' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | gpt-6-luna: artificialAnalysisComponents.automationBench 'gpt-6-luna-low' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | gpt-6-luna: artificialAnalysisComponents.automationBench 'gpt-6-luna-medium' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | gpt-6-luna: artificialAnalysisComponents.automationBench 'gpt-6-luna-xhigh' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | gpt-6-luna: artificialAnalysisComponents.automationBench 'gpt-6-luna' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | gpt-6-luna: artificialAnalysisComponents.enterpriseOpsGym 'gpt-6-luna-high' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | gpt-6-luna: artificialAnalysisComponents.enterpriseOpsGym 'gpt-6-luna-low' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | gpt-6-luna: artificialAnalysisComponents.enterpriseOpsGym 'gpt-6-luna-medium' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | gpt-6-luna: artificialAnalysisComponents.enterpriseOpsGym 'gpt-6-luna-xhigh' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | gpt-6-luna: artificialAnalysisComponents.enterpriseOpsGym 'gpt-6-luna' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | gpt-6-luna: artificialAnalysisComponents.lcr 'gpt-6-luna-high' score_missing_or_invalid | deep-reasoning |
| evidence gap | n/a / n/a / n/a | gpt-6-luna: artificialAnalysisComponents.lcr 'gpt-6-luna-low' score_missing_or_invalid | deep-reasoning |
| evidence gap | n/a / n/a / n/a | gpt-6-luna: artificialAnalysisComponents.lcr 'gpt-6-luna-medium' score_missing_or_invalid | deep-reasoning |
| evidence gap | n/a / n/a / n/a | gpt-6-luna: artificialAnalysisComponents.lcr 'gpt-6-luna-xhigh' score_missing_or_invalid | deep-reasoning |
| evidence gap | n/a / n/a / n/a | gpt-6-luna: artificialAnalysisComponents.mmmuPro 'gpt-6-luna-high' score_missing_or_invalid | visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-6-luna: artificialAnalysisComponents.mmmuPro 'gpt-6-luna-low' score_missing_or_invalid | visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-6-luna: artificialAnalysisComponents.mmmuPro 'gpt-6-luna-medium' score_missing_or_invalid | visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-6-luna: artificialAnalysisComponents.mmmuPro 'gpt-6-luna-xhigh' score_missing_or_invalid | visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-6-luna: liveBench effort 'high' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-6-luna: liveBench effort 'low' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-6-luna: liveBench effort 'medium' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-6-luna: liveBench effort 'none' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-6-luna: liveBench effort 'xhigh' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-6-sol: artificialAnalysis effort 'none' alias_not_configured | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | gpt-6-sol: artificialAnalysis.intelligenceIndex 'gpt-6-sol-high' score_missing_or_invalid | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | gpt-6-sol: artificialAnalysis.intelligenceIndex 'gpt-6-sol-low' score_missing_or_invalid | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | gpt-6-sol: artificialAnalysis.intelligenceIndex 'gpt-6-sol-medium' score_missing_or_invalid | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | gpt-6-sol: artificialAnalysis.intelligenceIndex 'gpt-6-sol-xhigh' score_missing_or_invalid | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | gpt-6-sol: artificialAnalysis.intelligenceIndex 'gpt-6-sol' score_missing_or_invalid | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | gpt-6-sol: artificialAnalysisCodingAgents effort 'high' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | gpt-6-sol: artificialAnalysisCodingAgents effort 'low' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | gpt-6-sol: artificialAnalysisCodingAgents effort 'max' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | gpt-6-sol: artificialAnalysisCodingAgents effort 'medium' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | gpt-6-sol: artificialAnalysisCodingAgents effort 'none' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | gpt-6-sol: artificialAnalysisCodingAgents effort 'xhigh' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | gpt-6-sol: artificialAnalysisComponents effort 'none' alias_not_configured | deep-reasoning, mechanical, orchestrator, visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-6-sol: artificialAnalysisComponents.automationBench 'gpt-6-sol-high' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | gpt-6-sol: artificialAnalysisComponents.automationBench 'gpt-6-sol-low' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | gpt-6-sol: artificialAnalysisComponents.automationBench 'gpt-6-sol-medium' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | gpt-6-sol: artificialAnalysisComponents.automationBench 'gpt-6-sol-xhigh' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | gpt-6-sol: artificialAnalysisComponents.automationBench 'gpt-6-sol' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | gpt-6-sol: artificialAnalysisComponents.enterpriseOpsGym 'gpt-6-sol-high' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | gpt-6-sol: artificialAnalysisComponents.enterpriseOpsGym 'gpt-6-sol-low' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | gpt-6-sol: artificialAnalysisComponents.enterpriseOpsGym 'gpt-6-sol-medium' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | gpt-6-sol: artificialAnalysisComponents.enterpriseOpsGym 'gpt-6-sol-xhigh' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | gpt-6-sol: artificialAnalysisComponents.enterpriseOpsGym 'gpt-6-sol' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | gpt-6-sol: artificialAnalysisComponents.lcr 'gpt-6-sol-high' score_missing_or_invalid | deep-reasoning |
| evidence gap | n/a / n/a / n/a | gpt-6-sol: artificialAnalysisComponents.lcr 'gpt-6-sol-low' score_missing_or_invalid | deep-reasoning |
| evidence gap | n/a / n/a / n/a | gpt-6-sol: artificialAnalysisComponents.lcr 'gpt-6-sol-medium' score_missing_or_invalid | deep-reasoning |
| evidence gap | n/a / n/a / n/a | gpt-6-sol: artificialAnalysisComponents.lcr 'gpt-6-sol-xhigh' score_missing_or_invalid | deep-reasoning |
| evidence gap | n/a / n/a / n/a | gpt-6-sol: artificialAnalysisComponents.lcr 'gpt-6-sol' score_missing_or_invalid | deep-reasoning |
| evidence gap | n/a / n/a / n/a | gpt-6-sol: artificialAnalysisComponents.mmmuPro 'gpt-6-sol-high' score_missing_or_invalid | visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-6-sol: artificialAnalysisComponents.mmmuPro 'gpt-6-sol-low' score_missing_or_invalid | visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-6-sol: artificialAnalysisComponents.mmmuPro 'gpt-6-sol-medium' score_missing_or_invalid | visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-6-sol: artificialAnalysisComponents.mmmuPro 'gpt-6-sol-xhigh' score_missing_or_invalid | visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-6-sol: artificialAnalysisComponents.mmmuPro 'gpt-6-sol' score_missing_or_invalid | visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-6-sol: liveBench effort 'high' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-6-sol: liveBench effort 'low' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-6-sol: liveBench effort 'medium' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-6-sol: liveBench effort 'none' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-6-sol: liveBench effort 'xhigh' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-6.1-sol: artificialAnalysis.intelligenceIndex 'gpt-6-1-sol-high' score_missing_or_invalid | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | gpt-6.1-sol: artificialAnalysis.intelligenceIndex 'gpt-6-1-sol-low' score_missing_or_invalid | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | gpt-6.1-sol: artificialAnalysis.intelligenceIndex 'gpt-6-1-sol-medium' score_missing_or_invalid | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | gpt-6.1-sol: artificialAnalysis.intelligenceIndex 'gpt-6-1-sol-xhigh' score_missing_or_invalid | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | gpt-6.1-sol: artificialAnalysis.intelligenceIndex 'gpt-6-1-sol' score_missing_or_invalid | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | gpt-6.1-sol: artificialAnalysisCodingAgents effort 'high' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | gpt-6.1-sol: artificialAnalysisCodingAgents effort 'low' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | gpt-6.1-sol: artificialAnalysisCodingAgents effort 'medium' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | gpt-6.1-sol: artificialAnalysisCodingAgents effort 'xhigh' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | gpt-6.1-sol: artificialAnalysisComponents.automationBench 'gpt-6-1-sol-high' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | gpt-6.1-sol: artificialAnalysisComponents.automationBench 'gpt-6-1-sol-low' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | gpt-6.1-sol: artificialAnalysisComponents.automationBench 'gpt-6-1-sol-medium' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | gpt-6.1-sol: artificialAnalysisComponents.automationBench 'gpt-6-1-sol-xhigh' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | gpt-6.1-sol: artificialAnalysisComponents.automationBench 'gpt-6-1-sol' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | gpt-6.1-sol: artificialAnalysisComponents.enterpriseOpsGym 'gpt-6-1-sol-high' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | gpt-6.1-sol: artificialAnalysisComponents.enterpriseOpsGym 'gpt-6-1-sol-low' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | gpt-6.1-sol: artificialAnalysisComponents.enterpriseOpsGym 'gpt-6-1-sol-medium' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | gpt-6.1-sol: artificialAnalysisComponents.enterpriseOpsGym 'gpt-6-1-sol-xhigh' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | gpt-6.1-sol: artificialAnalysisComponents.enterpriseOpsGym 'gpt-6-1-sol' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | gpt-6.1-sol: artificialAnalysisComponents.lcr 'gpt-6-1-sol-high' score_missing_or_invalid | deep-reasoning |
| evidence gap | n/a / n/a / n/a | gpt-6.1-sol: artificialAnalysisComponents.lcr 'gpt-6-1-sol-low' score_missing_or_invalid | deep-reasoning |
| evidence gap | n/a / n/a / n/a | gpt-6.1-sol: artificialAnalysisComponents.lcr 'gpt-6-1-sol-medium' score_missing_or_invalid | deep-reasoning |
| evidence gap | n/a / n/a / n/a | gpt-6.1-sol: artificialAnalysisComponents.lcr 'gpt-6-1-sol-xhigh' score_missing_or_invalid | deep-reasoning |
| evidence gap | n/a / n/a / n/a | gpt-6.1-sol: artificialAnalysisComponents.lcr 'gpt-6-1-sol' score_missing_or_invalid | deep-reasoning |
| evidence gap | n/a / n/a / n/a | gpt-6.1-sol: artificialAnalysisComponents.mmmuPro 'gpt-6-1-sol-high' score_missing_or_invalid | visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-6.1-sol: artificialAnalysisComponents.mmmuPro 'gpt-6-1-sol-low' score_missing_or_invalid | visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-6.1-sol: artificialAnalysisComponents.mmmuPro 'gpt-6-1-sol-medium' score_missing_or_invalid | visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-6.1-sol: artificialAnalysisComponents.mmmuPro 'gpt-6-1-sol-xhigh' score_missing_or_invalid | visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-6.1-sol: artificialAnalysisComponents.mmmuPro 'gpt-6-1-sol' score_missing_or_invalid | visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-6.1-sol: liveBench effort 'high' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-6.1-sol: liveBench effort 'low' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-6.1-sol: liveBench effort 'medium' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-6.1-terra: artificialAnalysis effort 'high' alias_not_configured | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | gpt-6.1-terra: artificialAnalysis effort 'low' alias_not_configured | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | gpt-6.1-terra: artificialAnalysis effort 'medium' alias_not_configured | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | gpt-6.1-terra: artificialAnalysis effort 'xhigh' alias_not_configured | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | gpt-6.1-terra: artificialAnalysisCodingAgents effort 'high' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | gpt-6.1-terra: artificialAnalysisCodingAgents effort 'low' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | gpt-6.1-terra: artificialAnalysisCodingAgents effort 'medium' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | gpt-6.1-terra: artificialAnalysisCodingAgents effort 'xhigh' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | gpt-6.1-terra: artificialAnalysisComponents effort 'high' alias_not_configured | deep-reasoning, mechanical, orchestrator, visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-6.1-terra: artificialAnalysisComponents effort 'low' alias_not_configured | deep-reasoning, mechanical, orchestrator, visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-6.1-terra: artificialAnalysisComponents effort 'medium' alias_not_configured | deep-reasoning, mechanical, orchestrator, visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-6.1-terra: artificialAnalysisComponents effort 'xhigh' alias_not_configured | deep-reasoning, mechanical, orchestrator, visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-6.1-terra: artificialAnalysisComponents.automationBench 'gpt-6-1-terra' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | gpt-6.1-terra: artificialAnalysisComponents.enterpriseOpsGym 'gpt-6-1-terra' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | gpt-6.1-terra: liveBench effort 'high' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-6.1-terra: liveBench effort 'low' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-6.1-terra: liveBench effort 'max' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-6.1-terra: liveBench effort 'medium' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-6.1-terra: liveBench effort 'xhigh' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-6.2-astra: artificialAnalysis effort 'high' alias_not_configured | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | gpt-6.2-astra: artificialAnalysis effort 'low' alias_not_configured | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | gpt-6.2-astra: artificialAnalysis effort 'max' alias_not_configured | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | gpt-6.2-astra: artificialAnalysis effort 'medium' alias_not_configured | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | gpt-6.2-astra: artificialAnalysis effort 'xhigh' alias_not_configured | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | gpt-6.2-astra: artificialAnalysisComponents effort 'high' alias_not_configured | deep-reasoning, mechanical, orchestrator, visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-6.2-astra: artificialAnalysisComponents effort 'low' alias_not_configured | deep-reasoning, mechanical, orchestrator, visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-6.2-astra: artificialAnalysisComponents effort 'max' alias_not_configured | deep-reasoning, mechanical, orchestrator, visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-6.2-astra: artificialAnalysisComponents effort 'medium' alias_not_configured | deep-reasoning, mechanical, orchestrator, visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-6.2-astra: artificialAnalysisComponents effort 'xhigh' alias_not_configured | deep-reasoning, mechanical, orchestrator, visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-6.2-astra: liveBench effort 'high' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-6.2-astra: liveBench effort 'low' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-6.2-astra: liveBench effort 'max' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-6.2-astra: liveBench effort 'medium' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-6.2-astra: liveBench effort 'xhigh' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-6.2-sol: artificialAnalysis effort 'high' alias_not_configured | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | gpt-6.2-sol: artificialAnalysis effort 'low' alias_not_configured | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | gpt-6.2-sol: artificialAnalysis effort 'medium' alias_not_configured | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | gpt-6.2-sol: artificialAnalysis effort 'xhigh' alias_not_configured | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | gpt-6.2-sol: artificialAnalysisComponents effort 'high' alias_not_configured | deep-reasoning, mechanical, orchestrator, visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-6.2-sol: artificialAnalysisComponents effort 'low' alias_not_configured | deep-reasoning, mechanical, orchestrator, visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-6.2-sol: artificialAnalysisComponents effort 'medium' alias_not_configured | deep-reasoning, mechanical, orchestrator, visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-6.2-sol: artificialAnalysisComponents effort 'xhigh' alias_not_configured | deep-reasoning, mechanical, orchestrator, visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-6.2-sol: artificialAnalysisComponents.automationBench 'gpt-6-2-sol' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | gpt-6.2-sol: artificialAnalysisComponents.lcr 'gpt-6-2-sol' score_missing_or_invalid | deep-reasoning |
| evidence gap | n/a / n/a / n/a | gpt-6.2-sol: artificialAnalysisComponents.mmmuPro 'gpt-6-2-sol' score_missing_or_invalid | visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-6.2-sol: liveBench effort 'high' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-6.2-sol: liveBench effort 'low' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-6.2-sol: liveBench effort 'max' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-6.2-sol: liveBench effort 'medium' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-6.2-sol: liveBench effort 'xhigh' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-6.3-astra: artificialAnalysis effort 'high' alias_not_configured | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | gpt-6.3-astra: artificialAnalysis effort 'low' alias_not_configured | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | gpt-6.3-astra: artificialAnalysis effort 'medium' alias_not_configured | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | gpt-6.3-astra: artificialAnalysis effort 'xhigh' alias_not_configured | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | gpt-6.3-astra: artificialAnalysisComponents effort 'high' alias_not_configured | deep-reasoning, mechanical, orchestrator, visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-6.3-astra: artificialAnalysisComponents effort 'low' alias_not_configured | deep-reasoning, mechanical, orchestrator, visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-6.3-astra: artificialAnalysisComponents effort 'medium' alias_not_configured | deep-reasoning, mechanical, orchestrator, visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-6.3-astra: artificialAnalysisComponents effort 'xhigh' alias_not_configured | deep-reasoning, mechanical, orchestrator, visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-6.3-astra: artificialAnalysisComponents.automationBench 'gpt-6-3-astra' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | gpt-6.3-astra: artificialAnalysisComponents.enterpriseOpsGym 'gpt-6-3-astra' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | gpt-6.3-astra: artificialAnalysisComponents.lcr 'gpt-6-3-astra' score_missing_or_invalid | deep-reasoning |
| evidence gap | n/a / n/a / n/a | gpt-6.3-astra: liveBench effort 'high' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-6.3-astra: liveBench effort 'low' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-6.3-astra: liveBench effort 'max' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-6.3-astra: liveBench effort 'medium' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | gpt-6.3-astra: liveBench effort 'xhigh' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | grok-4.6: artificialAnalysis.intelligenceIndex 'grok-4-6-low' score_missing_or_invalid | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | grok-4.6: artificialAnalysis.intelligenceIndex 'grok-4-6-medium' score_missing_or_invalid | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | grok-4.6: artificialAnalysis.intelligenceIndex 'grok-4-6-xhigh' score_missing_or_invalid | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | grok-4.6: artificialAnalysis.intelligenceIndex 'grok-4-6' score_missing_or_invalid | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | grok-4.6: artificialAnalysisCodingAgents effort 'high' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | grok-4.6: artificialAnalysisCodingAgents effort 'low' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | grok-4.6: artificialAnalysisCodingAgents effort 'medium' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | grok-4.6: artificialAnalysisCodingAgents effort 'xhigh' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | grok-4.6: artificialAnalysisComponents.automationBench 'grok-4-6-low' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | grok-4.6: artificialAnalysisComponents.automationBench 'grok-4-6-medium' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | grok-4.6: artificialAnalysisComponents.automationBench 'grok-4-6-xhigh' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | grok-4.6: artificialAnalysisComponents.automationBench 'grok-4-6' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | grok-4.6: artificialAnalysisComponents.enterpriseOpsGym 'grok-4-6-low' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | grok-4.6: artificialAnalysisComponents.enterpriseOpsGym 'grok-4-6-medium' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | grok-4.6: artificialAnalysisComponents.enterpriseOpsGym 'grok-4-6-xhigh' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | grok-4.6: artificialAnalysisComponents.enterpriseOpsGym 'grok-4-6' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | grok-4.6: artificialAnalysisComponents.lcr 'grok-4-6-low' score_missing_or_invalid | deep-reasoning |
| evidence gap | n/a / n/a / n/a | grok-4.6: artificialAnalysisComponents.lcr 'grok-4-6-medium' score_missing_or_invalid | deep-reasoning |
| evidence gap | n/a / n/a / n/a | grok-4.6: artificialAnalysisComponents.lcr 'grok-4-6-xhigh' score_missing_or_invalid | deep-reasoning |
| evidence gap | n/a / n/a / n/a | grok-4.6: artificialAnalysisComponents.lcr 'grok-4-6' score_missing_or_invalid | deep-reasoning |
| evidence gap | n/a / n/a / n/a | grok-4.6: artificialAnalysisComponents.mmmuPro 'grok-4-6-low' score_missing_or_invalid | visual-ui |
| evidence gap | n/a / n/a / n/a | grok-4.6: artificialAnalysisComponents.mmmuPro 'grok-4-6-medium' score_missing_or_invalid | visual-ui |
| evidence gap | n/a / n/a / n/a | grok-4.6: artificialAnalysisComponents.mmmuPro 'grok-4-6-xhigh' score_missing_or_invalid | visual-ui |
| evidence gap | n/a / n/a / n/a | grok-4.6: artificialAnalysisComponents.mmmuPro 'grok-4-6' score_missing_or_invalid | visual-ui |
| evidence gap | n/a / n/a / n/a | grok-4.6: liveBench effort 'high' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | grok-4.6: liveBench effort 'low' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | grok-4.6: liveBench effort 'medium' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | grok-4.6: liveBench effort 'xhigh' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | grok-4.7: artificialAnalysis effort 'high' alias_not_configured | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | grok-4.7: artificialAnalysis effort 'low' alias_not_configured | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | grok-4.7: artificialAnalysis effort 'medium' alias_not_configured | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | grok-4.7: artificialAnalysisCodingAgents effort 'high' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | grok-4.7: artificialAnalysisCodingAgents effort 'low' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | grok-4.7: artificialAnalysisCodingAgents effort 'medium' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | grok-4.7: artificialAnalysisComponents effort 'high' alias_not_configured | deep-reasoning, mechanical, orchestrator, visual-ui |
| evidence gap | n/a / n/a / n/a | grok-4.7: artificialAnalysisComponents effort 'low' alias_not_configured | deep-reasoning, mechanical, orchestrator, visual-ui |
| evidence gap | n/a / n/a / n/a | grok-4.7: artificialAnalysisComponents effort 'medium' alias_not_configured | deep-reasoning, mechanical, orchestrator, visual-ui |
| evidence gap | n/a / n/a / n/a | grok-4.7: artificialAnalysisComponents.automationBench 'grok-4-7' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | grok-4.7: artificialAnalysisComponents.enterpriseOpsGym 'grok-4-7' score_missing_or_invalid | mechanical, orchestrator |
| evidence gap | n/a / n/a / n/a | grok-4.7: artificialAnalysisComponents.mmmuPro 'grok-4-7' score_missing_or_invalid | visual-ui |
| evidence gap | n/a / n/a / n/a | grok-4.7: liveBench effort 'high' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | grok-4.7: liveBench effort 'low' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | grok-4.7: liveBench effort 'medium' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | kimi-k3: configuration capabilities_missing | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | mai-code-1.1-flash: artificialAnalysis effort 'high' alias_not_configured | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | mai-code-1.1-flash: artificialAnalysis effort 'low' alias_not_configured | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | mai-code-1.1-flash: artificialAnalysis effort 'medium' alias_not_configured | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | mai-code-1.1-flash: artificialAnalysisCodingAgents effort 'high' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | mai-code-1.1-flash: artificialAnalysisCodingAgents effort 'low' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | mai-code-1.1-flash: artificialAnalysisCodingAgents effort 'medium' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | mai-code-1.1-flash: artificialAnalysisComponents effort 'high' alias_not_configured | deep-reasoning, mechanical, orchestrator, visual-ui |
| evidence gap | n/a / n/a / n/a | mai-code-1.1-flash: artificialAnalysisComponents effort 'low' alias_not_configured | deep-reasoning, mechanical, orchestrator, visual-ui |
| evidence gap | n/a / n/a / n/a | mai-code-1.1-flash: artificialAnalysisComponents effort 'medium' alias_not_configured | deep-reasoning, mechanical, orchestrator, visual-ui |
| evidence gap | n/a / n/a / n/a | mai-code-1.1-flash: liveBench effort 'high' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | mai-code-1.1-flash: liveBench effort 'low' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | mai-code-1.1-flash: liveBench effort 'medium' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | mai-code-2-flash: artificialAnalysis effort 'high' alias_not_configured | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | mai-code-2-flash: artificialAnalysis effort 'low' alias_not_configured | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | mai-code-2-flash: artificialAnalysis effort 'max' alias_not_configured | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | mai-code-2-flash: artificialAnalysis effort 'medium' alias_not_configured | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | mai-code-2-flash: artificialAnalysis effort 'xhigh' alias_not_configured | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | mai-code-2-flash: artificialAnalysisCodingAgents effort 'high' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | mai-code-2-flash: artificialAnalysisCodingAgents effort 'low' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | mai-code-2-flash: artificialAnalysisCodingAgents effort 'max' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | mai-code-2-flash: artificialAnalysisCodingAgents effort 'medium' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | mai-code-2-flash: artificialAnalysisCodingAgents effort 'xhigh' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | mai-code-2-flash: artificialAnalysisComponents effort 'high' alias_not_configured | deep-reasoning, mechanical, orchestrator, visual-ui |
| evidence gap | n/a / n/a / n/a | mai-code-2-flash: artificialAnalysisComponents effort 'low' alias_not_configured | deep-reasoning, mechanical, orchestrator, visual-ui |
| evidence gap | n/a / n/a / n/a | mai-code-2-flash: artificialAnalysisComponents effort 'max' alias_not_configured | deep-reasoning, mechanical, orchestrator, visual-ui |
| evidence gap | n/a / n/a / n/a | mai-code-2-flash: artificialAnalysisComponents effort 'medium' alias_not_configured | deep-reasoning, mechanical, orchestrator, visual-ui |
| evidence gap | n/a / n/a / n/a | mai-code-2-flash: artificialAnalysisComponents effort 'xhigh' alias_not_configured | deep-reasoning, mechanical, orchestrator, visual-ui |
| evidence gap | n/a / n/a / n/a | mai-code-2-flash: liveBench effort 'high' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | mai-code-2-flash: liveBench effort 'low' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | mai-code-2-flash: liveBench effort 'max' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | mai-code-2-flash: liveBench effort 'medium' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | mai-code-2-flash: liveBench effort 'xhigh' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | mai-code-2: artificialAnalysis effort 'high' alias_not_configured | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | mai-code-2: artificialAnalysis effort 'low' alias_not_configured | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | mai-code-2: artificialAnalysis effort 'max' alias_not_configured | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | mai-code-2: artificialAnalysis effort 'medium' alias_not_configured | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | mai-code-2: artificialAnalysis effort 'xhigh' alias_not_configured | deep-reasoning, default-development, quick, triage |
| evidence gap | n/a / n/a / n/a | mai-code-2: artificialAnalysisCodingAgents effort 'high' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | mai-code-2: artificialAnalysisCodingAgents effort 'low' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | mai-code-2: artificialAnalysisCodingAgents effort 'max' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | mai-code-2: artificialAnalysisCodingAgents effort 'medium' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | mai-code-2: artificialAnalysisCodingAgents effort 'xhigh' structured_variant_not_matched | agentic-implementation |
| evidence gap | n/a / n/a / n/a | mai-code-2: artificialAnalysisComponents effort 'high' alias_not_configured | deep-reasoning, mechanical, orchestrator, visual-ui |
| evidence gap | n/a / n/a / n/a | mai-code-2: artificialAnalysisComponents effort 'low' alias_not_configured | deep-reasoning, mechanical, orchestrator, visual-ui |
| evidence gap | n/a / n/a / n/a | mai-code-2: artificialAnalysisComponents effort 'max' alias_not_configured | deep-reasoning, mechanical, orchestrator, visual-ui |
| evidence gap | n/a / n/a / n/a | mai-code-2: artificialAnalysisComponents effort 'medium' alias_not_configured | deep-reasoning, mechanical, orchestrator, visual-ui |
| evidence gap | n/a / n/a / n/a | mai-code-2: artificialAnalysisComponents effort 'xhigh' alias_not_configured | deep-reasoning, mechanical, orchestrator, visual-ui |
| evidence gap | n/a / n/a / n/a | mai-code-2: liveBench effort 'high' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | mai-code-2: liveBench effort 'low' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | mai-code-2: liveBench effort 'max' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | mai-code-2: liveBench effort 'medium' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| evidence gap | n/a / n/a / n/a | mai-code-2: liveBench effort 'xhigh' alias_not_configured | agentic-implementation, deep-reasoning, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| exclusion | claude-haiku-4.5 / none / long_context | context_unsupported | deep-reasoning |
| exclusion | claude-opus-4.8 / high / default | pricing_input_exceeds_ceiling | default-development, mechanical, orchestrator, quick, triage |
| exclusion | claude-opus-4.8 / high / default | pricing_output_exceeds_ceiling | default-development, mechanical, orchestrator, quick, triage |
| exclusion | claude-opus-4.8 / low / default | pricing_input_exceeds_ceiling | default-development, mechanical, orchestrator, quick, triage |
| exclusion | claude-opus-4.8 / low / default | pricing_output_exceeds_ceiling | default-development, mechanical, orchestrator, quick, triage |
| exclusion | claude-opus-4.8 / max / default | pricing_input_exceeds_ceiling | default-development, mechanical, orchestrator, quick, triage |
| exclusion | claude-opus-4.8 / max / default | pricing_output_exceeds_ceiling | default-development, mechanical, orchestrator, quick, triage |
| exclusion | claude-opus-4.8 / medium / default | pricing_input_exceeds_ceiling | default-development, mechanical, orchestrator, quick, triage |
| exclusion | claude-opus-4.8 / medium / default | pricing_output_exceeds_ceiling | default-development, mechanical, orchestrator, quick, triage |
| exclusion | claude-opus-4.8 / xhigh / default | pricing_input_exceeds_ceiling | default-development, mechanical, orchestrator, quick, triage |
| exclusion | claude-opus-4.8 / xhigh / default | pricing_output_exceeds_ceiling | default-development, mechanical, orchestrator, quick, triage |
| exclusion | claude-opus-5.5 / high / default | pricing_input_exceeds_ceiling | mechanical, orchestrator, quick, triage |
| exclusion | claude-opus-5.5 / high / default | pricing_output_exceeds_ceiling | mechanical, orchestrator, quick, triage |
| exclusion | claude-opus-5.5 / low / default | pricing_input_exceeds_ceiling | mechanical, orchestrator, quick, triage |
| exclusion | claude-opus-5.5 / low / default | pricing_output_exceeds_ceiling | mechanical, orchestrator, quick, triage |
| exclusion | claude-opus-5.5 / max / default | pricing_input_exceeds_ceiling | mechanical, orchestrator, quick, triage |
| exclusion | claude-opus-5.5 / max / default | pricing_output_exceeds_ceiling | mechanical, orchestrator, quick, triage |
| exclusion | claude-opus-5.5 / medium / default | pricing_input_exceeds_ceiling | mechanical, orchestrator, quick, triage |
| exclusion | claude-opus-5.5 / medium / default | pricing_output_exceeds_ceiling | mechanical, orchestrator, quick, triage |
| exclusion | claude-opus-5.5 / xhigh / default | pricing_input_exceeds_ceiling | mechanical, orchestrator, quick, triage |
| exclusion | claude-opus-5.5 / xhigh / default | pricing_output_exceeds_ceiling | mechanical, orchestrator, quick, triage |
| exclusion | claude-sonnet-4.6 / high / default | capabilities_stale | agentic-implementation, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| exclusion | claude-sonnet-4.6 / high / default | pricing_input_exceeds_ceiling | mechanical, quick, triage |
| exclusion | claude-sonnet-4.6 / high / default | pricing_output_exceeds_ceiling | mechanical, quick, triage |
| exclusion | claude-sonnet-4.6 / high / long_context | capabilities_stale | deep-reasoning |
| exclusion | claude-sonnet-4.6 / low / default | capabilities_stale | agentic-implementation, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| exclusion | claude-sonnet-4.6 / low / default | pricing_input_exceeds_ceiling | mechanical, quick, triage |
| exclusion | claude-sonnet-4.6 / low / default | pricing_output_exceeds_ceiling | mechanical, quick, triage |
| exclusion | claude-sonnet-4.6 / low / long_context | capabilities_stale | deep-reasoning |
| exclusion | claude-sonnet-4.6 / max / default | capabilities_stale | agentic-implementation, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| exclusion | claude-sonnet-4.6 / max / default | pricing_input_exceeds_ceiling | mechanical, quick, triage |
| exclusion | claude-sonnet-4.6 / max / default | pricing_output_exceeds_ceiling | mechanical, quick, triage |
| exclusion | claude-sonnet-4.6 / max / long_context | capabilities_stale | deep-reasoning |
| exclusion | claude-sonnet-4.6 / medium / default | capabilities_stale | agentic-implementation, default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| exclusion | claude-sonnet-4.6 / medium / default | pricing_input_exceeds_ceiling | mechanical, quick, triage |
| exclusion | claude-sonnet-4.6 / medium / default | pricing_output_exceeds_ceiling | mechanical, quick, triage |
| exclusion | claude-sonnet-4.6 / medium / long_context | capabilities_stale | deep-reasoning |
| exclusion | gemini-4-argon / high / default | pricing_input_exceeds_ceiling | mechanical, orchestrator, quick, triage |
| exclusion | gemini-4-argon / high / default | pricing_output_exceeds_ceiling | mechanical, orchestrator, quick, triage |
| exclusion | gemini-4-argon / low / default | pricing_input_exceeds_ceiling | mechanical, orchestrator, quick, triage |
| exclusion | gemini-4-argon / low / default | pricing_output_exceeds_ceiling | mechanical, orchestrator, quick, triage |
| exclusion | gemini-4-argon / medium / default | pricing_input_exceeds_ceiling | mechanical, orchestrator, quick, triage |
| exclusion | gemini-4-argon / medium / default | pricing_output_exceeds_ceiling | mechanical, orchestrator, quick, triage |
| exclusion | gemini-4-carbon / high / default | pricing_input_exceeds_ceiling | mechanical, orchestrator, quick, triage |
| exclusion | gemini-4-carbon / high / default | pricing_output_exceeds_ceiling | mechanical, orchestrator, quick, triage |
| exclusion | gemini-4-carbon / low / default | pricing_input_exceeds_ceiling | mechanical, orchestrator, quick, triage |
| exclusion | gemini-4-carbon / low / default | pricing_output_exceeds_ceiling | mechanical, orchestrator, quick, triage |
| exclusion | gemini-4-carbon / medium / default | pricing_input_exceeds_ceiling | mechanical, orchestrator, quick, triage |
| exclusion | gemini-4-carbon / medium / default | pricing_output_exceeds_ceiling | mechanical, orchestrator, quick, triage |
| exclusion | gemini-4-hydrogen / high / long_context | context_unsupported | deep-reasoning |
| exclusion | gemini-4-hydrogen / low / long_context | context_unsupported | deep-reasoning |
| exclusion | gemini-4-hydrogen / medium / long_context | context_unsupported | deep-reasoning |
| exclusion | gemini-4-hydrogen / xhigh / long_context | context_unsupported | deep-reasoning |
| exclusion | gemini-4-neon / high / default | pricing_input_exceeds_ceiling | mechanical, quick, triage |
| exclusion | gemini-4-neon / high / default | pricing_output_exceeds_ceiling | mechanical, quick, triage |
| exclusion | gemini-4-neon / low / default | pricing_input_exceeds_ceiling | mechanical, quick, triage |
| exclusion | gemini-4-neon / low / default | pricing_output_exceeds_ceiling | mechanical, quick, triage |
| exclusion | gemini-4-neon / medium / default | pricing_input_exceeds_ceiling | mechanical, quick, triage |
| exclusion | gemini-4-neon / medium / default | pricing_output_exceeds_ceiling | mechanical, quick, triage |
| exclusion | gemini-4-neon / xhigh / default | pricing_input_exceeds_ceiling | mechanical, quick, triage |
| exclusion | gemini-4-neon / xhigh / default | pricing_output_exceeds_ceiling | mechanical, quick, triage |
| exclusion | gpt-5.3-codex / high / default | pricing_output_exceeds_ceiling | mechanical, quick, triage |
| exclusion | gpt-5.3-codex / high / long_context | context_unsupported | deep-reasoning |
| exclusion | gpt-5.3-codex / low / default | pricing_output_exceeds_ceiling | mechanical, quick, triage |
| exclusion | gpt-5.3-codex / low / long_context | context_unsupported | deep-reasoning |
| exclusion | gpt-5.3-codex / medium / default | pricing_output_exceeds_ceiling | mechanical, quick, triage |
| exclusion | gpt-5.3-codex / medium / long_context | context_unsupported | deep-reasoning |
| exclusion | gpt-5.3-codex / xhigh / default | pricing_output_exceeds_ceiling | mechanical, quick, triage |
| exclusion | gpt-5.3-codex / xhigh / long_context | context_unsupported | deep-reasoning |
| exclusion | gpt-5.6-sol / high / default | pricing_input_exceeds_ceiling | mechanical, orchestrator, quick, triage |
| exclusion | gpt-5.6-sol / high / default | pricing_output_exceeds_ceiling | mechanical, orchestrator, quick, triage |
| exclusion | gpt-5.6-sol / low / default | pricing_input_exceeds_ceiling | mechanical, orchestrator, quick, triage |
| exclusion | gpt-5.6-sol / low / default | pricing_output_exceeds_ceiling | mechanical, orchestrator, quick, triage |
| exclusion | gpt-5.6-sol / max / default | pricing_input_exceeds_ceiling | mechanical, orchestrator, quick, triage |
| exclusion | gpt-5.6-sol / max / default | pricing_output_exceeds_ceiling | mechanical, orchestrator, quick, triage |
| exclusion | gpt-5.6-sol / medium / default | pricing_input_exceeds_ceiling | mechanical, orchestrator, quick, triage |
| exclusion | gpt-5.6-sol / medium / default | pricing_output_exceeds_ceiling | mechanical, orchestrator, quick, triage |
| exclusion | gpt-5.6-sol / none / default | pricing_input_exceeds_ceiling | mechanical, orchestrator, quick, triage |
| exclusion | gpt-5.6-sol / none / default | pricing_output_exceeds_ceiling | mechanical, orchestrator, quick, triage |
| exclusion | gpt-5.6-sol / xhigh / default | pricing_input_exceeds_ceiling | mechanical, orchestrator, quick, triage |
| exclusion | gpt-5.6-sol / xhigh / default | pricing_output_exceeds_ceiling | mechanical, orchestrator, quick, triage |
| exclusion | gpt-6-astra / high / default | pricing_input_exceeds_ceiling | default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| exclusion | gpt-6-astra / high / default | pricing_output_exceeds_ceiling | default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| exclusion | gpt-6-astra / low / default | pricing_input_exceeds_ceiling | default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| exclusion | gpt-6-astra / low / default | pricing_output_exceeds_ceiling | default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| exclusion | gpt-6-astra / max / default | pricing_input_exceeds_ceiling | default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| exclusion | gpt-6-astra / max / default | pricing_output_exceeds_ceiling | default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| exclusion | gpt-6-astra / medium / default | pricing_input_exceeds_ceiling | default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| exclusion | gpt-6-astra / medium / default | pricing_output_exceeds_ceiling | default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| exclusion | gpt-6-astra / xhigh / default | pricing_input_exceeds_ceiling | default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| exclusion | gpt-6-astra / xhigh / default | pricing_output_exceeds_ceiling | default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| exclusion | gpt-6.2-astra / high / default | pricing_input_exceeds_ceiling | default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| exclusion | gpt-6.2-astra / high / default | pricing_output_exceeds_ceiling | default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| exclusion | gpt-6.2-astra / low / default | pricing_input_exceeds_ceiling | default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| exclusion | gpt-6.2-astra / low / default | pricing_output_exceeds_ceiling | default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| exclusion | gpt-6.2-astra / max / default | pricing_input_exceeds_ceiling | default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| exclusion | gpt-6.2-astra / max / default | pricing_output_exceeds_ceiling | default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| exclusion | gpt-6.2-astra / medium / default | pricing_input_exceeds_ceiling | default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| exclusion | gpt-6.2-astra / medium / default | pricing_output_exceeds_ceiling | default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| exclusion | gpt-6.2-astra / xhigh / default | pricing_input_exceeds_ceiling | default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| exclusion | gpt-6.2-astra / xhigh / default | pricing_output_exceeds_ceiling | default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| exclusion | gpt-6.3-astra / high / default | pricing_input_exceeds_ceiling | default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| exclusion | gpt-6.3-astra / high / default | pricing_output_exceeds_ceiling | default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| exclusion | gpt-6.3-astra / low / default | pricing_input_exceeds_ceiling | default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| exclusion | gpt-6.3-astra / low / default | pricing_output_exceeds_ceiling | default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| exclusion | gpt-6.3-astra / max / default | pricing_input_exceeds_ceiling | default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| exclusion | gpt-6.3-astra / max / default | pricing_output_exceeds_ceiling | default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| exclusion | gpt-6.3-astra / medium / default | pricing_input_exceeds_ceiling | default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| exclusion | gpt-6.3-astra / medium / default | pricing_output_exceeds_ceiling | default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| exclusion | gpt-6.3-astra / xhigh / default | pricing_input_exceeds_ceiling | default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| exclusion | gpt-6.3-astra / xhigh / default | pricing_output_exceeds_ceiling | default-development, mechanical, orchestrator, quick, review, triage, visual-ui |
| exclusion | mai-code-1.1-flash / high / long_context | context_unsupported | deep-reasoning |
| exclusion | mai-code-1.1-flash / low / long_context | context_unsupported | deep-reasoning |
| exclusion | mai-code-1.1-flash / medium / long_context | context_unsupported | deep-reasoning |
| exclusion | mai-code-2-flash / high / long_context | context_unsupported | deep-reasoning |
| exclusion | mai-code-2-flash / low / long_context | context_unsupported | deep-reasoning |
| exclusion | mai-code-2-flash / max / long_context | context_unsupported | deep-reasoning |
| exclusion | mai-code-2-flash / medium / long_context | context_unsupported | deep-reasoning |
| exclusion | mai-code-2-flash / xhigh / long_context | context_unsupported | deep-reasoning |
| exclusion | mai-code-2 / high / long_context | context_unsupported | deep-reasoning |
| exclusion | mai-code-2 / low / long_context | context_unsupported | deep-reasoning |
| exclusion | mai-code-2 / max / long_context | context_unsupported | deep-reasoning |
| exclusion | mai-code-2 / medium / long_context | context_unsupported | deep-reasoning |
| exclusion | mai-code-2 / xhigh / long_context | context_unsupported | deep-reasoning |

</details>
