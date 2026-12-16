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

function Get-RoleSupportingEvidenceReportLines {
    param($Result)
    $lines = [System.Collections.Generic.List[string]]::new()
    $winner = $Result.selection.winner
    $lines.Add("")
    $lines.Add("**Supporting evidence** (informational only; for the recommended configuration, not necessarily the applied configuration):")
    if (-not $Result.selection.supportingMetrics.Count) {
        $lines.Add("None: the configured role dimensions are binding qualification requirements.")
        return @($lines)
    }
    if ($null -eq $winner) {
        $lines.Add("Unavailable: no eligible recommendation to match.")
        return @($lines)
    }
    $lines.Add("")
    $lines.Add("| Metric | Configuration (model / effort / context) | Exact alias | Score | Native units | Results published | Retrieved | Cached |")
    $lines.Add("|---|---|---|---|---|---|---|---|")
    foreach ($key in $Result.selection.supportingMetrics) {
        $definition = $Result.selection.metricDefinitions[$key]
        $matched = @($Result.evidence.records | Where-Object {
            $_.source -eq $definition.source -and $_.metric -eq $definition.metric -and
            $_.model -eq $winner.model -and $_.effort -eq $winner.effort -and
            (Get-ObjectMemberValue $_ "context") -eq $winner.context
        })
        $record = if ($matched.Count -eq 1) { $matched[0] } else { $null }
        $score = Get-ObjectMemberValue $record "score"
        $valid = Test-ModelScore $score $definition.min $definition.max
        $lines.Add((Format-ModelReportRow @(
            $definition.label, (Format-ModelReportConfiguration $winner), (Get-ObjectMemberValue $record "alias"),
            $(if ($valid) { Format-ModelReportNumber $score } else { "n/a (missing or invalid)" }),
            $definition.scale, (Get-ObjectMemberValue $record "sourceDate"),
            (Get-ObjectMemberValue $record "fetchedAtUtc"), (Get-ObjectMemberValue $record "cached")
        )))
    }
    $lines.Add("")
    $lines.Add("Separate metrics, not a blended ranking or hidden veto. n/a means no usable, exact-configuration evidence; it is not zero and other efforts are not substituted. Cached evidence cannot authorize a switch; unknown publication age remains unknown.")
    foreach ($key in $Result.selection.supportingMetrics) {
        $definition = $Result.selection.metricDefinitions[$key]
        $lines.Add("$($definition.label): $($definition.limitation)")
    }
    return @($lines)
}

function Get-RoleQualificationReportLines {
    param($Result)
    $qualification = Get-ObjectMemberValue $Result.selection "qualification"
    if ($null -eq $qualification -or -not $qualification.enabled) { return @() }
    $recovery = Get-ObjectMemberValue $Result.selection "retirementRecovery"
    $status = if ($null -ne $recovery -and -not $recovery.roleQualified) { "not_qualified" } else { $qualification.status }
    $lines = [System.Collections.Generic.List[string]]::new()
    $lines.Add("")
    $lines.Add("**Role qualification:** $status (recommendation pool, not automatic certification of the applied/current configuration). Every required dimension must pass independently; then the cheapest qualified configuration wins. At least $($qualification.minimumModels) distinct eligible models are required per comparison, not per surviving intersection.")
    $finalQualification=Get-ObjectMemberValue $Result "finalRoleQualification"
    if($null -ne $finalQualification){
        $lines.Add("**Applied/current configuration qualification:** $finalQualification.")
        if($qualification.status -eq "qualified" -and $finalQualification -ne "qualified" -and -not $Result.resolution.applied){
            $lines.Add("**Current configuration retained, not certified:** the recommendation pool is qualified, but the retained configuration has not passed every required check.")
        }
    }
    $lines.Add("References are fixed before intersecting dimensions. Missing evidence is not zero or a pass; no cross-benchmark or cross-effort score substitution. These are proxy-based policy tolerances, not statistical equivalence or direct task-success measurements.")
    $lines.Add("")
    $lines.Add("| Required dimension | Selected metric | Comparison models | Reference configuration | Reference score | Allowed gap | Minimum score | Cached | Results published |")
    $lines.Add("|---|---|---|---|---|---|---|---|---|")
    foreach ($dimension in $qualification.dimensions) {
        $lines.Add((Format-ModelReportRow @(
            $dimension.key, $dimension.metricKey, $dimension.modelCount,
            (Format-ModelReportConfiguration $dimension.reference),
            (Format-ModelReportNumber (Get-ObjectMemberValue $dimension.reference "score")),
            (Format-ModelReportNumber $dimension.maxScoreGap), (Format-ModelReportNumber $dimension.minimumScore),
            (Get-ObjectMemberValue $dimension.reference "cached"), (Get-ObjectMemberValue $dimension.reference "sourceDate")
        )))
    }
    foreach ($dimension in $qualification.dimensions) {
        $routes = @($dimension.evidenceRoutes | ForEach-Object { $Result.selection.metricDefinitions[$_].label })
        $lines.Add("")
        $lines.Add("$($dimension.key) routes: $($routes -join ' > ').")
        foreach ($key in $dimension.evidenceRoutes) {
            $lines.Add("$($Result.selection.metricDefinitions[$key].label): $($Result.selection.metricDefinitions[$key].limitation)")
        }
    }
    $lines.Add("")
    $lines.Add("| Budget/capability-eligible configuration | Role qualified | Required evidence checks |")
    $lines.Add("|---|---|---|")
    foreach ($candidate in $qualification.candidates) {
        $checks = @($candidate.checks | ForEach-Object {
            "$($_.dimension): $(Format-ModelReportNumber (Get-ObjectMemberValue $_.record 'score')) ($($_.status))"
        })
        $lines.Add((Format-ModelReportRow @((Format-ModelReportConfiguration $candidate), $candidate.qualified, ($checks -join "; "))))
    }
    if ($qualification.status -ne "qualified") {
        $lines.Add("")
        if ($null -ne $recovery) {
            $lines.Add("**Emergency replacement, not certified:** mandatory retirement recovery replaces the unusable incumbent. Missing or failed dimensions above remain unqualified; no benchmark scores are invented. Normal optimization still requires every band.")
        } else {
            $lines.Add("**Current configuration retained, not certified:** no role-qualified recommendation is available. No requirements are relaxed to fill the profile, and force cannot bypass missing coverage or an empty intersection.")
        }
    }
    return @($lines)
}

function Get-CostBasisReportLines {
    # Which cost basis ranked this profile. Measured consumption is an external benchmark-workload proxy, never Copilot
    # task spend; a fallback applies to the entire profile and never mixes measured and fixed costs. Profiles that do not
    # use a cost basis (quality-first, or no measured-cost policy) print nothing, so their reports are unchanged.
    param($Result)
    $basis = Get-ObjectMemberValue $Result.selection "costBasis"
    $reasons = @(Get-ObjectMemberValue $basis "reasons" | Where-Object { $null -ne $_ })
    if ($null -eq $basis -or $Result.selection.strategy -ne "value_balanced" -or $reasons -contains "measured_cost_disabled") { return @() }
    $workload = Format-ModelReportValue (Get-ObjectMemberValue $basis "workloadId")
    if ((Get-ObjectMemberValue $basis "mode") -eq "measured_workload") {
        return @("**Cost basis: measured benchmark workload** (``$workload``). Every qualified configuration has valid, fresh, comparable measured input/output token totals on the same workload, repriced as uncached tokens at current GitHub rates; output already includes reasoning. This is an external benchmark-workload cost proxy, not predicted Copilot task spend, latency or cache behavior. Task-specific quality bands are separate from this whole-suite cost workload.")
    }
    if (-not [bool](Get-ObjectMemberValue $basis "fallback")) {
        return @("**Cost basis: fixed reference basket.** No qualified configuration was ranked, so no measured comparison applies.")
    }
    $lines = [System.Collections.Generic.List[string]]::new()
    $lines.Add("**Cost basis: fixed reference basket (profile fallback).** Measured benchmark-workload usage (``$workload``) is unavailable or not comparable for at least one qualified configuration ($($reasons -join ', ')), so the entire profile is ranked on the fixed basket. Measured and fixed costs are never mixed, and no qualified configuration is dropped to improve coverage.")
    $unavailable = @(Get-ObjectMemberValue $basis "unavailable" | Where-Object { $null -ne $_ })
    if ($unavailable.Count) {
        $details = @($unavailable | ForEach-Object { "$(Format-ModelReportConfiguration $_) ($(@($_.reasons) -join ', '))" })
        $lines.Add("Qualified configurations without valid measured usage: $($details -join '; ').")
    }
    return @($lines)
}

function Get-ProfileReviewReportLines {
    param($Result)
    $r = $Result
    $lines = [System.Collections.Generic.List[string]]::new()
    $mode = if ($r.requirement.costSensitive) { "hard" } else { "advisory" }
    $leader = Format-ModelReportConfiguration $r.selection.qualityWinner
    $source = Format-ModelReportValue $r.selection.decidingSource
    $fallback = Format-ModelReportValue $r.fallback
    $measuredBasis = (Get-ObjectMemberValue (Get-ObjectMemberValue $r.selection "costBasis") "mode") -eq "measured_workload"

    $lines.Add("")
    $lines.Add("### $($r.key)")
    $lines.Add("")
    $lines.Add("Budget: **$mode**, input $($r.requirement.inputCeilingPerMillion) / output $($r.requirement.outputCeilingPerMillion) USD per million. Deciding source: $source.")
    $lines.Add("Quality leader before hard-budget exclusions: $leader. Family fallback (informational, not a winner): $fallback.")
    $lines.Add("Strategy: **$($r.selection.strategy)**.")
    $lines.AddRange([string[]]@(Get-CostBasisReportLines -Result $r))
    $routes = @($r.selection.evidenceRoutes | ForEach-Object { $r.selection.metricDefinitions[$_].label })
    $lines.Add("Authorized deciding routes, strongest first: **$($routes -join ' > ')**. Supporting metrics are informational only.")
    $lines.Add("Task fit: external-harness proxy, not a measurement of Copilot CLI task success.")
    $lines.Add("Decision status: **$($r.resolution.status)**. Deciding metric: $(Format-ModelReportValue $r.selection.metricKey).")
    $recovery = Get-ObjectMemberValue $r.selection "retirementRecovery"
    if ($null -ne $recovery) {
        $lines.Add("**Mandatory retirement recovery:** ``$($recovery.retiredModel)`` retired on **$($recovery.retirementDate)**; replacement **$(Format-ModelReportConfiguration $recovery.configuration)**; basis **$($recovery.mode)**. Applied without a confirmation wait. Availability, capability, fresh pricing, hard budgets, authorized efforts and fixed context remain binding.")
        if ($recovery.mode -eq "official_successor") {
            $lines.Add("No primary benchmark comparison was rankable. The exact GitHub-suggested successor supplies migration guidance only, not benchmark scores or role qualification.")
        }
    }
    $basis = Get-ObjectMemberValue $r.resolution.state "incumbentBasis"
    $lines.Add("Incumbent selection basis (applied/current after run): $(if ($null -ne $basis) { Format-ModelReportValue $basis.metricKey } elseif ($null -ne $recovery -and $recovery.mode -eq 'official_successor') { 'GitHub retirement guidance; no benchmark qualification basis' } else { 'unknown; no historical provenance inferred' }).")
    foreach ($key in $r.selection.evidenceRoutes) {
        $definition = $r.selection.metricDefinitions[$key]
        $lines.Add("$($definition.label) ($($definition.scale)): $($definition.limitation)")
    }
    if ($r.resolution.status -eq "retained_stronger_incumbent_basis") {
        $lines.Add("**Fallback replacement blocked:** a weaker primary or qualification route cannot displace an established stronger incumbent basis. The candidate is informational only; force cannot bypass this protection.")
    }
    if ($r.selection.configurationMode -eq "bounded_effort") {
        $candidateAic = Format-ModelReportNumber $r.selection.candidateReferenceAic
        $incumbentAic = Format-ModelReportNumber $r.selection.incumbentReferenceAic
        $efforts = $r.selection.allowedEfforts -join ", "
        $lines.Add("Configuration selection: **automatic bounded effort**; authorized efforts: $efforts. Models without effort controls use their native configuration; context remains fixed.")
        if ($measuredBasis) {
            $lines.Add("Benchmark-workload usage: candidate **$candidateAic AIC**; incumbent **$incumbentAic AIC**.")
            $lines.Add("Benchmark-workload AIC reprices each configuration's own measured input/output tokens at current GitHub rates, uncached, with reasoning already inside output. It compares configurations on one external benchmark workload; it does not predict Copilot task cost or latency.")
        } else {
            $lines.Add("Reference usage: candidate **$candidateAic AIC**; incumbent **$incumbentAic AIC**.")
            $lines.Add("Reference AIC uses a fixed token basket, not measured consumption. Effort-related changes in token usage, task cost and latency are unknown; equal reference AIC does not establish equal task cost.")
        }
    }
    if ($null -ne $r.selection.valueDecision) {
        $value = $r.selection.valueDecision
        $referenceModel = Format-ModelReportConfiguration $value.qualityReference
        $referenceScore = Format-ModelReportNumber $value.qualityReference.score
        $gap = Format-ModelReportNumber $value.scoreGap
        $maximum = Format-ModelReportNumber $value.maxScoreGap
        $candidateAic = Format-ModelReportNumber $value.referenceAic
        $incumbentAic = Format-ModelReportNumber $value.incumbentReferenceAic
        $lines.Add("Eligible quality reference: $referenceModel ($referenceScore). Candidate gap: **$gap / $maximum** absolute $($value.qualityReference.metric) score points.")
        $costWording = if ($measuredBasis) { "measured benchmark-workload cost" } else { "reference cost" }
        $usageLabel = if ($measuredBasis) { "Benchmark-workload usage" } else { "Reference usage" }
        $ranking = if ($null -ne $recovery -and -not $recovery.roleQualified) {
            "Retirement recovery uses lowest $costWording within the primary metric's quality band, not full role qualification"
        } else { "Lowest $costWording among configurations passing every required band wins" }
        $lines.Add("$ranking; equal-cost model ties prefer the newest verified release. ${usageLabel}: candidate **$candidateAic AIC**; incumbent **$incumbentAic AIC** (1 AIC = USD 0.01).")
        $recency = Get-ObjectMemberValue $value "recencyDecision"
        if ($null -ne $recency -and $recency.status -ne "not_needed") {
            $explanation = switch ($recency.status) {
                "newest_release" { "Newest verified release day wins, even when qualified scores differ within their bands." }
                "same_release_day" { "Release days are equal; use the exact incumbent configuration, then primary score and deterministic IDs." }
                default { "Recency unavailable for at least one contender; use the exact incumbent configuration, then primary score and deterministic IDs. Unknown dates are not treated as older." }
            }
            $lines.Add("**Equal-cost tie:** $explanation Effort variants are not different model releases.")
            $lines.Add("")
            $lines.Add("| Model | Verified release day | Recency status | Release metadata |")
            $lines.Add("|---|---|---|---|")
            foreach ($contender in $recency.contenders) {
                $date = if ($null -ne $contender.date) { $contender.date } else { "n/a" }
                $source = if ($null -ne $contender.sourceUrl) { "[AA model page]($($contender.sourceUrl))" } else { "n/a" }
                $lines.Add((Format-ModelReportRow @($contender.model, $date, $contender.status, $source)))
            }
            $lines.Add("")
            $lines.Add("Release dates are separate from benchmark publication/retrieval dates and do not count as new confirmation observations.")
        }
        $costChange = Format-ModelReportNumber $value.costIncreasePercent
        $lines.Add("Candidate cost change: **$costChange%** (informational, not an incumbent-relative limit). Fixed hard ceilings authorize spending; they never rise automatically. A percentage is n/a when incumbent cost is unknown or a free incumbent would become paid.")
        if ($null -eq $value.incumbentReferenceAic) {
            if ($measuredBasis) {
                $lines.Add("**Cost comparison unavailable:** the incumbent has no valid measured usage on the benchmark workload (or its fresh pricing is missing); savings or a premium cannot be established, and measured costs are never compared with fixed-basket costs. The candidate's own fresh pricing and hard-budget eligibility still govern promotion.")
            } else {
                $lines.Add("**Cost comparison unavailable:** fresh, valid incumbent pricing is missing; savings or a premium cannot be established. The candidate's own fresh pricing and hard-budget eligibility still govern promotion.")
            }
        }
        if ($value.incumbentEvidenceAvailable) {
            $incumbentScore = Format-ModelReportNumber $value.incumbentScore
            $lines.Add("Matched incumbent score in this deciding-source observation: **$incumbentScore**.")
        }
    }
    $incumbentGaps = @(Get-ObjectMemberValue $r.selection "incumbentEvidenceGaps" | Where-Object { $null -ne $_ })
    if ($incumbentGaps.Count) {
        $requirements = if ($null -ne $recovery) {
            "Mandatory retirement recovery replaces the unusable incumbent without a confirmation wait; hard limits and source integrity remain binding."
        } else { "Candidate qualification, normal confirmation and stronger-basis protection remain binding." }
        $lines.Add("**Incumbent evidence gap:** no configuration-matched score for: $($incumbentGaps -join ', '). Decision confidence is reduced, but missing incumbent evidence alone is not a veto. $requirements No measured improvement is claimed for these comparisons.")
    }
    if ($r.selection.contested) {
        $lines.Add("**Warning: an independent fallback metric disagrees under this profile's quality rule; the authorized primary route still decides.**")
    }
    $lines.AddRange([string[]]@(Get-RoleQualificationReportLines -Result $r))
    $lines.AddRange([string[]](Get-RoleSupportingEvidenceReportLines -Result $r))
    if ($r.resolution.state.pending) {
        $pending = $r.resolution.state.pending
        $pendingModel = Format-ModelReportConfiguration $pending
        $pendingSource = Format-ModelReportValue $pending.decidingSource
        $lines.Add("Pending distinct decision-evidence observations for $pendingModel ($pendingSource): $($pending.count) / 2.")
    }
    $lines.Add("")
    $lines.Add("<details>")
    $lines.Add("<summary>Eligibility and exact benchmark evidence</summary>")
    $lines.Add("")
    $lines.Add("| Configuration (model / effort / context) | Budget/capability eligible | Exclusions | Advisory warnings | Price tier | Input / output USD per M | Price verified | Capability as-of |")
    $lines.Add("|---|---|---|---|---|---|---|---|")
    foreach ($verdict in $r.verdicts) {
        $price = $verdict.pricing
        $lines.Add((Format-ModelReportRow @(
            (Format-ModelReportConfiguration $verdict)
            $verdict.admissible
            ($verdict.reasonCodes -join ", ")
            ($verdict.warningCodes -join ", ")
            (Get-ObjectMemberValue $price "tier")
            (Format-ModelReportPrices $price)
            (Get-ObjectMemberValue $price "verifiedAtUtc")
            (Get-ObjectMemberValue $verdict.capabilities "asOf")
        )))
    }
    $lines.Add("")
    $lines.Add("| Model | Source | Exact alias / source label | Effort | Metric | Score | Publication age unknown | Cached | Harness | Role |")
    $lines.Add("|---|---|---|---|---|---|---|---|---|---|")
    foreach ($evidence in $r.evidence.records) {
        $lines.Add((Format-ModelReportRow @(
            $evidence.model, $evidence.source, $evidence.alias, $evidence.effort,
            $evidence.metric, (Format-ModelReportNumber $evidence.score), $evidence.publicationAgeUnknown,
            $evidence.cached, $evidence.harness,
            $(if ((Get-ObjectMemberValue $evidence "evidenceRole") -eq "qualification") { "qualification route" }
                elseif ("$($evidence.source).$($evidence.metric)" -in $r.selection.supportingMetrics) { "supporting only" }
                elseif ("$($evidence.source).$($evidence.metric)" -eq $r.selection.metricKey) { "deciding" } else { "authorized fallback" })
        )))
    }
    $lines.Add("")
    $lines.Add("Evidence gaps are grouped by affected profile in [Coverage and exclusions](#coverage-and-exclusions).")
    $lines.Add("")
    $lines.Add("</details>")
    return @($lines)
}

function Get-AdvisoryTaskProfileReport {
    param($Results, $Pricing, $Sources, $SourceDiagnostics, $Availability, [datetime]$NowUtc,
        $Onboarding, [object[]]$NeedsAttention)

    $lines = [System.Collections.Generic.List[string]]::new()
    $lines.Add("# Monthly task profile review ($($NowUtc.ToString('yyyy-MM-dd')))")
    $lines.Add("")
    $lines.Add("Advisory only; launch defaults are never changed. Availability: **$($Availability.verified)** ($(Format-ModelReportValue $Availability.source)); not live-verified.")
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
