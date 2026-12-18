Set-StrictMode -Version Latest
. (Join-Path $PSScriptRoot "model-data-common.ps1")

function Format-ModelReportValue {
    param($Value)
    if ($null -eq $Value -or [string]::IsNullOrWhiteSpace([string]$Value)) { return "n/a" }
    if ($Value -is [double] -or $Value -is [decimal]) {
        return $Value.ToString("0.####", [System.Globalization.CultureInfo]::InvariantCulture)
    }
    return ([string]$Value -replace '[\r\n]+', ' ' -replace '\|', '&#124;')
}

function Format-ModelReportRow {
    param([object[]]$Values)
    $cells = @($Values | ForEach-Object { Format-ModelReportValue $_ })
    return "| $($cells -join ' | ') |"
}

function Format-ModelReportConfiguration {
    param($Configuration)
    if ($null -eq $Configuration) { return "n/a" }
    $model = Get-ObjectMemberValue $Configuration "model"
    if ($null -eq $model) { $model = Get-ObjectMemberValue $Configuration "modelId" }
    return @($model, (Get-ObjectMemberValue $Configuration "effort"), (Get-ObjectMemberValue $Configuration "context") |
        ForEach-Object { Format-ModelReportValue $_ }) -join " / "
}

function Format-ModelReportPrices {
    param($Price, [switch]$Cache)
    $fields = if ($Cache) {
        @("cachedInputPerMillion", "cacheWritePerMillion")
    } else {
        @("inputPerMillion", "outputPerMillion")
    }
    $values = @($fields | ForEach-Object {
        Format-ModelReportValue (Get-ObjectMemberValue $Price $_)
    })
    return $values -join " / "
}

function Get-ModelReviewCoverage {
    param([AllowEmptyCollection()][object[]]$Results)
    $entries = @(foreach ($result in $Results) {
        foreach ($verdict in $result.verdicts) {
            foreach ($kind in @("exclusion", "advisory warning")) {
                $codes = if ($kind -eq "exclusion") { $verdict.reasonCodes } else { $verdict.warningCodes }
                foreach ($code in $codes) {
                    [pscustomobject]@{kind=$kind;model=$verdict.modelId;effort=(Get-ObjectMemberValue $verdict "effort");
                        context=(Get-ObjectMemberValue $verdict "context");message=$code;profile=$result.key}
                }
            }
        }
        foreach ($diagnostic in $result.evidence.diagnostics) {
            [pscustomobject]@{kind="evidence gap";model="";effort="";context="";message=$diagnostic;profile=$result.key}
        }
    })
    foreach ($group in @($entries | Group-Object kind, model, effort, context, message | Sort-Object Name)) {
        $entry = $group.Group[0]
        [pscustomobject]@{
            kind = $entry.kind
            model = $entry.model
            effort = $entry.effort
            context = $entry.context
            message = $entry.message
            profiles = @($group.Group.profile | Sort-Object -Unique)
        }
    }
}

function Format-ModelReportNumber {
    param($Value)
    if ($null -eq $Value) { return "n/a" }
    return ([double]$Value).ToString("G12", [Globalization.CultureInfo]::InvariantCulture)
}

function Get-ModelBriefBenchmarkCitation {
    param($Evidence, $EvidenceMetrics)

    # The AA API and bulk model-page URLs record acquisition, not public benchmark results.
    $url = switch ($Evidence.metricKey) {
        "artificialAnalysis.intelligenceIndex" { "https://artificialanalysis.ai/leaderboards/models" }
        "artificialAnalysisComponents.automationBench" { "https://artificialanalysis.ai/evaluations/automationbench-aa" }
        "artificialAnalysisComponents.enterpriseOpsGym" { "https://artificialanalysis.ai/evaluations/enterprise-ops-gym-aa" }
        "artificialAnalysisComponents.lcr" { "https://artificialanalysis.ai/evaluations/artificial-analysis-long-context-reasoning" }
        "artificialAnalysisComponents.mmmuPro" { "https://artificialanalysis.ai/evaluations/mmmu-pro" }
        default { $Evidence.sourceUrl }
    }
    return @{label=$EvidenceMetrics[$Evidence.metricKey].label;url=$url}
}

function Get-ModelRecommendationBrief {
    param($Profiles, $Results, $Sources, $Pricing, $EvidenceMetrics)

    $byProfile = @{}
    foreach ($result in $Results) { $byProfile.Add($result.key, $result) }
    $rows = @(foreach ($profile in $Profiles) {
        $result = $byProfile[$profile.key]
        $recommendation = $result.recommendation
        $model = $null
        $citations = @()
        if ($recommendation.status -eq "Provisional") {
            $model = $recommendation.candidate.configuration.model
            $citations = @(Get-ModelBriefBenchmarkCitation $recommendation.candidate.evidence $EvidenceMetrics)
        } elseif ($result.currentEligible) {
            $model = $result.currentConfiguration.model
            $citations = @(switch ($recommendation.status) {
                "Close call" { Get-ModelBriefBenchmarkCitation $recommendation.closeCall.shortlisted.evidence $EvidenceMetrics }
                "Quality only" {
                    foreach ($leader in $recommendation.qualityLeaders) {
                        Get-ModelBriefBenchmarkCitation $leader.evidence $EvidenceMetrics
                    }
                }
            })
        }
        $description = if (Test-ObjectMember $profile "briefDescription") { $profile.briefDescription } else { $profile.description }
        @{
            label=$profile.label;description=$description;model=$model;sources=$citations
        }
    })
    $sharedSources = @(
        if ($Results.recommendation.status -contains "Provisional" -or $Results.recommendation.status -contains "Close call") {
            @{label="Artificial Analysis task-cost data";url=$Sources.artificialAnalysisTaskCosts.sourceUrl}
        }
        if ($Results.verdicts | Where-Object { $null -ne $_.pricing } | Select-Object -First 1) {
            @{label="GitHub Copilot pricing";url=$Pricing.snapshot.sourceUrl}
        }
    )
    return @{profiles=$rows;sharedSources=$sharedSources}
}

function Get-AdvisoryTaskProfileReport {
    param($Results, $Pricing, $Sources, $SourceDiagnostics, $Availability, [datetime]$NowUtc,
        $Onboarding, [object[]]$NeedsAttention, [switch]$UpdateProfiles)

    $lines = [System.Collections.Generic.List[string]]::new()
    $lines.Add("# Monthly task profile review ($($NowUtc.ToString('yyyy-MM-dd')))")
    $lines.Add("")
    if ($UpdateProfiles) {
        $lines.Add("Eligible confirmed or forced model/effort changes are written to ``task-profiles.json`` for review. Context tiers stay fixed. Merge a pending observation into the workflow base branch before running again to confirm it.")
    } else {
        $lines.Add("Advisory only; this run does not change launch defaults.")
    }
    $lines.Add("Availability: **$($Availability.verified)** ($(Format-ModelReportValue $Availability.source)); not live-verified.")
    $lines.Add("")
    $lines.Add("AA task cost is weighted cost per Intelligence Index task at publisher prices, not Copilot spend. When no shortlisted configuration has a comparable task cost, the report shows benchmark leaders instead of picking a value winner by token rate.")
    $lines.Add("The first observed deciding signal is used. The shortlist allows a 10% relative gap from the observed leader, or 2 score points on the general-reasoning measures for Deep Reasoning and Review. These are heuristics, not task-success thresholds. Missing evidence lowers confidence; no deciding evidence yields a trial only. The incumbent has no special protection.")
    $lines.Add("A higher score on the same benchmark breaks an AA task-cost tie. Up to 10% more AA task cost is accepted for at least 10% higher on that same benchmark; the premium rule does not use token rates.")
    $lines.Add("Close call: show both options without a winner if the cheaper one misses the same benchmark's cutoff by at most 0.5% of the leader's score and the shortlisted pick costs over 10% more per AA task. The shortlist itself is unchanged.")
    $lines.Add("The quality alternative shows the eligible leader on the first role benchmark the value pick does not already lead. It is not an overall ranking and does not override the value advice.")
    $lines.Add("")
    $lines.Add("| Profile | Current configuration | Advisory configuration | Outcome / confidence | AA USD per task | GitHub input / output USD per M | When paying more is worth it |")
    $lines.Add("|---|---|---|---|---|---|---|")
    foreach ($result in $Results) {
        $recommendation = $result.recommendation
        $candidate = $recommendation.candidate
        $lines.Add((Format-ModelReportRow @($result.key, (Format-ModelReportConfiguration $result.currentConfiguration),
            (Format-ModelReportConfiguration (Get-ObjectMemberValue $candidate "configuration")),
            "$($recommendation.status) / $($recommendation.confidence)",
            (Format-ModelReportNumber (Get-ObjectMemberValue $candidate "taskCost")),
            (Format-ModelReportPrices (Get-ObjectMemberValue $candidate "pricing")), $recommendation.premium)))
    }
    foreach ($result in $Results) {
        $recommendation = $result.recommendation
        $record = Get-ObjectMemberValue $recommendation.candidate "evidence"
        $lines.Add("")
        $lines.Add("### $($result.key)")
        if ($UpdateProfiles) {
            $update = $result.profileUpdate
            $label = switch ($update.status) {
                "confirmed" { "Confirmed update proposed" }
                "forced" { "Forced update proposed" }
                "pending" { "Confirmation pending" }
                "unchanged" { "Unchanged" }
                "report-only" { "Report only" }
            }
            $lines.Add("**${label}:** $($update.reason)")
        }
        if ($null -ne $record) {
            $lines.Add("Evidence: **$(Format-ModelReportValue $record.metricKey) $(Format-ModelReportNumber $record.score)** ($($recommendation.candidate.comparisonModels) comparable models). $(Format-ModelReportValue $record.limitation)")
        }
        if ($null -ne $recommendation.equalPriceAlternative) {
            $alternative = $recommendation.equalPriceAlternative
            $lines.Add("Tie broken by a higher score on the same metric: $(Format-ModelReportNumber $record.score) vs. $(Format-ModelReportNumber $alternative.evidence.score) for **$(Format-ModelReportConfiguration $alternative.configuration)** (equal AA task cost).")
        }
        if ($null -ne $recommendation.premiumBaseline) {
            $baseline = $recommendation.premiumBaseline
            $lines.Add("Small premium over **$(Format-ModelReportConfiguration $baseline.configuration)**: $(Format-ModelReportNumber $recommendation.candidate.taskCost) vs. $(Format-ModelReportNumber $baseline.taskCost) USD per AA task for a score of $(Format-ModelReportNumber $record.score) vs. $(Format-ModelReportNumber $baseline.evidence.score) on the same metric.")
        }
        if ($recommendation.gaps.Count) {
            $lines.Add("Confidence limits: $(Format-ModelReportValue ($recommendation.gaps -join '; ')).")
        }
        if ($null -ne $recommendation.closeCall) {
            $close = $recommendation.closeCall
            $record = $close.shortlisted.evidence
            $lines.Add("**Close call, no value winner:** $(Format-ModelReportValue $record.metricKey) cutoff $(Format-ModelReportNumber $close.cutoff), eligible leader $(Format-ModelReportNumber $close.leaderScore) ($($close.shortlisted.comparisonModels) comparable models). $(Format-ModelReportValue $record.limitation)")
            $lines.Add("")
            $lines.Add("| Option | Configuration | Score | AA USD per task |")
            $lines.Add("|---|---|---|---|")
            foreach ($row in @(@{label="Shortlisted";option=$close.shortlisted}, @{label="Cheaper, just outside shortlist";option=$close.cheaper})) {
                $option = $row.option
                $lines.Add((Format-ModelReportRow @($row.label, (Format-ModelReportConfiguration $option.configuration),
                    (Format-ModelReportNumber $option.evidence.score), (Format-ModelReportNumber $option.taskCost))))
            }
            $lines.Add("")
        }
        if ($recommendation.qualityLeaders.Count) {
            $lines.Add("No value winner. These are benchmark observations, not recommendations. Scores are not comparable across benchmarks; any AA costs shown are for the default workload, not long-context estimates.")
            $lines.Add("")
            $lines.Add("| Benchmark | Eligible leader | Score | Coverage and limitations | AA USD per task (default context) | GitHub input / output USD per M |")
            $lines.Add("|---|---|---|---|---|---|")
            foreach ($leader in $recommendation.qualityLeaders) {
                $evidence = $leader.evidence
                $notes = @("$($leader.modelCount) comparable models"; $evidence.limitation
                    if ($evidence.cached) { "cached" }
                    if ($evidence.publicationAgeUnknown) { "publication age unknown" }
                )
                $lines.Add((Format-ModelReportRow @($evidence.metricKey, (Format-ModelReportConfiguration $leader.alternative.configuration),
                    (Format-ModelReportNumber $evidence.score), ($notes -join "; "),
                    (Format-ModelReportNumber $leader.defaultContextTaskCost), (Format-ModelReportPrices $leader.alternative.pricing))))
            }
            $lines.Add("")
        }
        foreach ($gap in $recommendation.secondaryGaps) {
            $cached = if ($gap.cached) { " (cached)" } else { "" }
            $lines.Add("Other measured weakness: $(Format-ModelReportValue $gap.metricKey)$cached, $(Format-ModelReportNumber $gap.score) vs. eligible leader $(Format-ModelReportNumber $gap.leader). Advisory only.")
        }
        if ($null -ne $recommendation.unpricedAlternative) {
            $alternative = $recommendation.unpricedAlternative
            $lines.Add("Lowest-rate alternative without an AA cost: **$(Format-ModelReportConfiguration $alternative.configuration)** at $(Format-ModelReportPrices $alternative.pricing) USD per M. No relative task saving claimed.")
        }
        if ($null -ne $recommendation.qualityComparison) {
            $quality = $recommendation.qualityComparison.alternative
            $qualityEvidence = $recommendation.qualityComparison.evidence
            $valueEvidence = $recommendation.qualityComparison.valueEvidence
            $comparison = if ($null -eq $valueEvidence) { "The value pick has no matching score; do not compare across benchmarks." }
                else { "Value pick scores $(Format-ModelReportNumber $valueEvidence.score) on the same metric." }
            $cached = if ($qualityEvidence.cached) { "; cached" } else { "" }
            $taskCost = if ($null -eq $quality.taskCost -or $null -eq $recommendation.candidate.taskCost) {
                "No comparable task costs for this pair."
            } else {
                "AA USD per task: $(Format-ModelReportNumber $quality.taskCost) vs. $(Format-ModelReportNumber $recommendation.candidate.taskCost)."
            }
            $lines.Add("Quality alternative: **$(Format-ModelReportConfiguration $quality.configuration)** scores **$(Format-ModelReportNumber $qualityEvidence.score)** on $(Format-ModelReportValue $qualityEvidence.metricKey) ($($recommendation.qualityComparison.modelCount) comparable models$cached). $comparison $(Format-ModelReportValue $qualityEvidence.limitation)")
            $lines.Add("$taskCost GitHub input / output USD per M: $(Format-ModelReportPrices $quality.pricing) vs. $(Format-ModelReportPrices $recommendation.candidate.pricing).")
        }
        if ($result.currentVerdict.reasonCodes -contains "model_retired") {
            $successor = Get-ObjectMemberValue $result.currentVerdict.lifecycle "suggestedAlternative"
            $retiredOn = Get-ObjectMemberValue $result.currentVerdict.lifecycle "retirementDate"
            $lines.Add("**Retired default: manual replacement required.** Effective date: $(Format-ModelReportValue $retiredOn). GitHub successor guidance: $(Format-ModelReportValue $successor). Guidance is not proof of eligibility.")
        }
    }
    if ($NeedsAttention.Count) {
        $lines.Add("")
        $lines.Add("## Needs attention")
        $lines.Add("")
        $lines.Add("Missing benchmark evidence is distinct from a hard eligibility exclusion.")
        $lines.Add("")
        $lines.Add("| Stage | Model / profile | Reason | Next action |")
        $lines.Add("|---|---|---|---|")
        foreach ($entry in $NeedsAttention) {
            $lines.Add((Format-ModelReportRow @($entry.stage,$entry.subject,$entry.reason,$entry.nextAction)))
        }
    }
    $lines.Add("")
    $lines.Add("## Model discovery and onboarding")
    $lines.Add("")
    $discovery = Get-ObjectMemberValue $Onboarding "discoverySnapshot"
    if ($null -ne $discovery) {
        $lines.Add("Local snapshot: **$($discovery.status)**; observed $(Format-ModelReportValue $discovery.observedAtUtc); validity $($discovery.maxAgeDays) days.")
    }
    $lines.Add("The review does not authenticate or rerun discovery. Help-only entries are CLI-catalog evidence, not proof of account entitlement. Catalog changes, lifecycle evidence and unmapped identities are recorded in ``data/model-onboarding-snapshot.json``.")
    foreach ($message in $Onboarding.diagnostics) { $lines.Add("- Warning: $(Format-ModelReportValue $message)") }
    $lines.Add("")
    $lines.Add("<details>")
    $lines.Add("<summary>Discovered models and selectability evidence</summary>")
    $lines.Add("")
    $lines.Add("| Model | Runtime listed | Help listed | Runtime policy | Selectability | Evidence / provenance | Lifecycle | Onboarding status |")
    $lines.Add("|---|---|---|---|---|---|---|---|")
    foreach ($model in $Onboarding.models) {
        $policyState = Get-ObjectMemberValue $model "policyState"
        $decision = Get-ObjectMemberValue $model "selectability"
        $proof = Get-ObjectMemberValue $decision "evidence"
        $provenance = @((Get-ObjectMemberValue $decision "source"),(Get-ObjectMemberValue $decision "reasonCode"))
        if ($null -ne $proof) {
            $provenance += @("provider $(Get-ObjectMemberValue $proof 'providerId')",
                "observed $(Get-ObjectMemberValue $proof 'observedAtUtc')",
                "SDK $(Get-ObjectMemberValue $proof 'sdkVersion'); CLI $(Get-ObjectMemberValue $proof 'runtimeVersion')")
        }
        $lines.Add((Format-ModelReportRow @($model.model, $model.runtimeListed, $model.helpListed,
            $(if ($null -eq $policyState) {"not published"} else {$policyState}),
            (Get-ObjectMemberValue $decision "state"),($provenance -join "; "),
            (Get-ObjectMemberValue (Get-ObjectMemberValue $model "lifecycle") "status"),$model.status)))
    }
    $lines.Add("")
    $lines.Add("</details>")
    $lines.Add("")
    $lines.Add("## Pricing and benchmark sources")
    $lines.Add("")
    $lines.Add("GitHub [pricing](https://docs.github.com/en/copilot/reference/copilot-billing/models-and-pricing): **$($Pricing.status)**. Missing rows retain their original verification dates.")
    foreach ($warning in $Pricing.diagnostics) { $lines.Add("- Pricing warning: $(Format-ModelReportValue $warning)") }
    $lines.Add("")
    $lines.Add("| Source | Status | Suite | Retrieved | URL |")
    $lines.Add("|---|---|---|---|---|")
    foreach ($name in @($Sources.Keys | Sort-Object)) {
        $source = $Sources[$name]
        $lines.Add((Format-ModelReportRow @($name, (Get-ObjectMemberValue $source "status"),
            (Get-ObjectMemberValue $source "datasetVersion"), (Get-ObjectMemberValue $source "fetchedAtUtc"), (Get-ObjectMemberValue $source "sourceUrl"))))
    }
    foreach ($warning in @($SourceDiagnostics) + @(Get-ObjectMemberValue $Sources.artificialAnalysisTaskCosts "diagnostics")) {
        if ($warning) { $lines.Add("- Source warning: $(Format-ModelReportValue $warning)") }
    }
    $lines.Add("")
    $lines.Add("<details>")
    $lines.Add("<summary>Grouped coverage and exclusions</summary>")
    $lines.Add("")
    $lines.Add("| Kind | Configuration | Finding | Affected profiles |")
    $lines.Add("|---|---|---|---|")
    foreach ($entry in @(Get-ModelReviewCoverage -Results $Results)) {
        $lines.Add((Format-ModelReportRow @($entry.kind, (Format-ModelReportConfiguration $entry), $entry.message, ($entry.profiles -join ", "))))
    }
    $lines.Add("")
    $lines.Add("</details>")
    return @($lines)
}
