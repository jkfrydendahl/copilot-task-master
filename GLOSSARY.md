# Copilot Workbench

The vocabulary for model discovery, task-profile qualification, delivery
guardrails and reviews dispatched by the workbench.

## Language

### Delivery guardrails

**Workflow readiness**:
Observed availability of the prerequisites for a declared delivery stage,
distinct from approval to perform that stage or **Company activation**.

**Enforcement evidence**:
Recorded native permission decisions for specified requests in an identified
execution context. Model refusal or an operation failure alone is not enforcement
evidence.

**Company activation**:
Verified readiness to use a company workflow unattended within a declared
execution context and permission boundary.

### Model discovery and selection

**Discovery refresh**:
An observation of current model availability and capabilities, distinct from
deciding which model a task profile uses.

**Discovery snapshot**:
Recorded evidence from a **Discovery refresh**, including when and how the
observations were obtained.

**Model selectability**:
A runtime's positive indication that a model can be selected under the applicable
account and policy context. It does not guarantee successful execution or
establish **Role qualification**.

**Model onboarding**:
Establishing the verified identity, **Model selectability** and capability facts
needed to compare a discovered model. Onboarding alone does not establish
**Role qualification**.

**Task profile**:
A kind of work with its own requirements and a default model configuration.

**Role qualification**:
An assessment that a model configuration satisfies every required evidence and
quality dimension for a **Task profile**.

**Profile review**:
An evaluation of model configurations against a **Task profile**'s eligibility,
evidence and value criteria. It may retain the current configuration without
certifying its **Role qualification**.

**Model recommendation brief**:
A shareable summary of each **Task profile**, its model guidance and the
analysis sources. It distinguishes the **Profile review**'s recommendation from
a launcher-default fallback.

**Needs attention**:
An outcome indicating that incomplete evidence prevents **Model onboarding** or
**Role qualification**, distinct from a complete comparison finding no better
configuration.

### Review dispatch

Review scope and its evidence are distinct from the surrounding workspace.

**Review scope**:
The task-owned changes and requirements selected for a review.

**Review packet**:
The collected evidence describing a review scope at a particular repository
state.

**Source binding**:
A verified association between a requirement source's identity and its captured
content. It does not establish that the requirements are correct.

**Workspace inventory**:
The complete accounting of repository changes, including changes outside the
review scope.

**Stale review**:
A review whose evidence is no longer current.

**Review stage**:
The delivery stage that owns review scope, review axes, reviewer instructions and
the interpretation of findings.

**Review dispatch**:
The assignment of a review scope and its evidence to a selected reviewer.

**Review handoff**:
The evidence and instructions supplied to a selected reviewer before it starts.
