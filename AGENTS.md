# Copilot Workbench Integration

Treat the current working directory as the target project, not this workbench.
Read the applicable target-project instructions (`AGENTS.md`, `CLAUDE.md`,
`.github/copilot-instructions.md` and scoped instructions) before working.
Project-specific requirements override generic workbench guidance; stricter user
or project restrictions always apply.

## Delivery policy belongs to the user/project

Follow applicable user, project and task instructions for planning, skill choice, validation, actual-change self-review and Git boundaries. No particular instruction package or skill provider is required. This workbench supplies execution settings, not a delivery workflow.

If no applicable user/project delivery policy is loaded, report the missing policy and ask the user before implementation or Git writes. Do not invent a fallback workflow. Read-only investigation and explanations may continue.

## Model routing belongs to this workbench

`10-model-selection.instructions.md` owns launch baselines, triage and drift
detection; `15-orchestrator-mode.instructions.md` owns task-class agent routing.
Resolve settings from `task-profiles.json`. Routing supplies execution settings
within the active delivery stage and approved plan, never workflow exemptions.
Retain applicable BC/CE domain guidance from the scoped instructions.

## Agent skills

### Workflow readiness

Before this project's Main Flow stages, run the read-only preflight in
`docs\workflow-readiness.md` for the declared stage and resolve relevant blockers
outside preflight. Readiness is not stage approval or Company activation.
Ordinary launch, Quick requests and Q&A do not require it.

### Issue tracker

GitHub Issues for `jkfrydendahl/copilot-task-master`. Before reading or publishing work items, read `docs\agents\issue-tracker.md`.

### Triage labels

Five canonical triage labels. Before triaging or changing readiness labels, read `docs\agents\triage-labels.md`.

### Domain docs

Single-context: root glossary and ADR directory. Before exploring the codebase, read `docs\agents\domain.md`.