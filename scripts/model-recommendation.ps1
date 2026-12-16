Set-StrictMode -Version Latest
. (Join-Path $PSScriptRoot "model-aa-task-cost.ps1")

$script:RecommendationRoles = @{
    orchestrator = @{
        signals=@("artificialAnalysisComponents.automationBench","artificialAnalysisComponents.enterpriseOpsGym","liveBench.instructionFollowing")
        premium="Better routing, approval handling or workflow continuity in normal use."
    }
    quick = @{
        signals=@("liveBench.coding","artificialAnalysis.intelligenceIndex")
        supportingSignals=@("liveBench.instructionFollowing")
        premium="Better first-pass correctness on small tasks, enough to avoid rework."
    }
    "default-development" = @{
        signals=@("liveBench.instructionFollowing","liveBench.coding","artificialAnalysis.intelligenceIndex")
        premium="Correct ordinary changes with less correction for repo conventions and instructions."
    }
    "agentic-implementation" = @{
        signals=@("artificialAnalysisCodingAgents.codingAgentIndex","liveBench.agenticCoding")
        premium="More complete multi-file work or better recovery from failed checks."
    }
    "deep-reasoning" = @{
        signals=@("liveBench.reasoning","artificialAnalysis.intelligenceIndex")
        supportingSignals=@("artificialAnalysisComponents.lcr")
        premium="Better decisions under ambiguity or on genuinely long inputs, enough to avoid costly mistakes."
    }
    review = @{
        signals=@("liveBench.reasoning","liveBench.coding")
        premium="More consequential defects found without more false positives; use Deep reasoning for risky reviews."
    }
    "visual-ui" = @{
        signals=@("artificialAnalysisComponents.mmmuPro","liveBench.coding")
        premium="Better screenshot interpretation or closer implementation of the intended layout."
    }
    mechanical = @{
        signals=@("artificialAnalysisComponents.automationBench","artificialAnalysisComponents.enterpriseOpsGym","liveBench.instructionFollowing")
        premium="Fewer procedure errors, scope deviations or manual corrections."
    }
    triage = @{
        signals=@("liveBench.instructionFollowing","liveBench.reasoning","artificialAnalysis.intelligenceIndex")
        premium="More reliable task classification when the scope is ambiguous."
    }
}

function Get-ProfileAdvisoryMetrics {
    param([string]$ProfileKey)
    $role = $script:RecommendationRoles[$ProfileKey]
    if ($null -eq $role) { throw "Missing advisory role: $ProfileKey" }
    $role.signals
    if ($role.ContainsKey("supportingSignals")) { $role.supportingSignals }
}

function Get-AdvisoryBenchmarkLeader {
    param($Candidates, $Comparison)
    $Candidates | Where-Object {
        $row = $Comparison.rows[$_.configuration.configurationId]
        $null -ne $row -and (ConvertTo-ModelDecimal $row.score) -eq $Comparison.leader
    } | Sort-Object @{Expression={$null -eq $_.taskCost}}, taskCost,
        @{Expression={$_.configuration.model}}, @{Expression={$_.configuration.effort}} | Select-Object -First 1
}

function Get-ProfileRecommendation {
    param($Profile, [object[]]$Verdicts, [object[]]$Evidence, [hashtable]$Policy,
        [hashtable]$Aliases, $Sources, [datetime]$NowUtc, $OnboardingProofs)

    $role = $script:RecommendationRoles[$Profile.key]
    if ($null -eq $role) { throw "Missing advisory role: $($Profile.key)" }
    $costSource = Get-ObjectMemberValue $Sources "artificialAnalysisTaskCosts"
    $components = Get-ObjectMemberValue $Sources "artificialAnalysisComponents"
    $maxAge = $Policy.consensusPolicy.staleAfterDays
    $identities = if ((Get-ObjectMemberValue $components "status") -in @("ok", "cached") -and
        (Test-ModelDataFresh (Get-ObjectMemberValue $components "fetchedAtUtc") $maxAge $NowUtc)) {
        Get-ObjectMemberValue $components "identities"
    }
    $costOptions = @{
        Source=$costSource; Aliases=$Aliases; ComponentIdentities=$identities; MaxAgeDays=$maxAge; NowUtc=$NowUtc
        OnboardingProofs=$OnboardingProofs; Diagnostics=[System.Collections.Generic.List[string]]::new()
    }
    $eligible = @{}
    foreach ($verdict in ($Verdicts | Where-Object admissible)) {
        $configuration = New-ModelConfiguration -Model $verdict.modelId -Effort $verdict.effort -Context $verdict.context
        $eligible[$configuration.configurationId] = @{configuration=$configuration;verdict=$verdict}
    }
    $evidenceBySignal = @{}
    $metrics = @(Get-ProfileAdvisoryMetrics $Profile.key)
    foreach ($signal in $metrics) {
        $rows = @($Evidence | Where-Object { $_.metricKey -eq $signal -and $eligible.ContainsKey($_.configurationId) })
        if (-not $rows.Count) { continue }
        $byConfiguration = @{}
        foreach ($group in ($rows | Group-Object configurationId)) {
            if ($group.Count -eq 1) { $byConfiguration[$group.Name] = $group.Group[0] }
        }
        if (-not $byConfiguration.Count) { continue }
        $leader = ConvertTo-ModelDecimal ($byConfiguration.Values | Measure-Object -Property score -Maximum).Maximum
        $minimum = if ($Profile.key -in @("deep-reasoning","review") -and $signal -in @(
            "liveBench.reasoning","artificialAnalysis.intelligenceIndex")) { $leader - 2 } else { $leader * 0.90d }
        $evidenceBySignal[$signal] = @{
            rows=$byConfiguration
            leader=$leader; minimum=$minimum
            modelCount=@($byConfiguration.Values | ForEach-Object model | Sort-Object -Unique).Count
        }
    }

    $candidates = @(foreach ($entry in $eligible.Values) {
        $verdict = $entry.verdict
        $configuration = $entry.configuration
        $record = $null
        $comparison = $null
        foreach ($signal in $role.signals) {
            if ($evidenceBySignal.ContainsKey($signal) -and $evidenceBySignal[$signal].rows.ContainsKey($configuration.configurationId)) {
                $comparison = $evidenceBySignal[$signal]
                $record = $comparison.rows[$configuration.configurationId]
                break
            }
        }
        $fit = if ($null -eq $record) { "unknown" }
            elseif ($record.score -gt 0 -and (ConvertTo-ModelDecimal $record.score) -ge $comparison.minimum) { "credible" }
            else { "weaker" }
        [pscustomobject]@{
            configuration=$configuration; pricing=$verdict.pricing; evidence=$record; fit=$fit
            comparisonModels=$(if ($null -ne $comparison) { $comparison.modelCount } else { 0 })
            taskCost=Get-ConfigurationAATaskCost -Configuration $verdict @costOptions
        }
    })

    $fitPool = @($candidates | Where-Object fit -eq "credible")
    $observedModels = @($candidates | Where-Object fit -ne "unknown" | ForEach-Object { $_.configuration.model } | Sort-Object -Unique)
    $eligibleModels = @($candidates | ForEach-Object { $_.configuration.model } | Sort-Object -Unique)
    $trial = -not $fitPool.Count
    $pool = if ($trial) { @($candidates | Where-Object fit -eq "unknown") } else { $fitPool }
    $known = @($pool | Where-Object { $null -ne $_.taskCost })
    $unpriced = @($pool | Where-Object { $null -eq $_.taskCost } | Sort-Object `
        @{Expression={$_.pricing.inputPerMillion}}, @{Expression={$_.pricing.outputPerMillion}},
        @{Expression={$_.configuration.model}}, @{Expression={$_.configuration.effort}})
    $qualityOnly = -not $trial -and -not $known.Count
    $pick = if ($qualityOnly) { $null } elseif ($known.Count) {
        $known | Sort-Object taskCost, @{Expression={$_.configuration.model}}, @{Expression={$_.configuration.effort}} | Select-Object -First 1
    } elseif ($unpriced.Count) { $unpriced[0] }
    $equalPriceAlternative = $null
    $premiumBaseline = $null
    $closeCall = $null
    if ($null -ne $pick -and -not $trial) {
        $sameMetric = @($pool | Where-Object { $_.evidence.metricKey -eq $pick.evidence.metricKey })
        $strongerAtSamePrice = $sameMetric | Where-Object {
            $_.evidence.score -gt $pick.evidence.score -and $_.taskCost -eq $pick.taskCost
        } | Sort-Object @{Expression={$_.evidence.score};Descending=$true},
            @{Expression={$_.configuration.model}}, @{Expression={$_.configuration.effort}} | Select-Object -First 1
        if ($null -ne $strongerAtSamePrice) {
            $equalPriceAlternative = $pick
            $pick = $strongerAtSamePrice
        }
        if ($pick.taskCost -gt 0) {
            $worthPremium = $sameMetric | Where-Object {
                $_.taskCost -gt $pick.taskCost -and ($_.taskCost / 1.10d) -le $pick.taskCost -and
                    (ConvertTo-ModelDecimal $_.evidence.score) -ge ((ConvertTo-ModelDecimal $pick.evidence.score) * 1.10d)
            } | Sort-Object @{Expression={$_.evidence.score};Descending=$true},taskCost,
                @{Expression={$_.configuration.model}}, @{Expression={$_.configuration.effort}} | Select-Object -First 1
            if ($null -ne $worthPremium) {
                $premiumBaseline = $pick
                $equalPriceAlternative = $null
                $pick = $worthPremium
            }
        }
        $comparison = $evidenceBySignal[$pick.evidence.metricKey]
        $nearMiss = $candidates | Where-Object {
            $_.fit -eq "weaker" -and $null -ne $_.taskCost -and ($pick.taskCost / 1.10d) -gt $_.taskCost -and
                $_.evidence.metricKey -eq $pick.evidence.metricKey -and $_.evidence.score -gt 0 -and
                ($comparison.minimum - (ConvertTo-ModelDecimal $_.evidence.score)) -le (0.005d * $comparison.leader)
        } | Sort-Object taskCost, @{Expression={$_.evidence.score};Descending=$true},
            @{Expression={$_.configuration.model}}, @{Expression={$_.configuration.effort}} | Select-Object -First 1
        if ($null -ne $nearMiss) {
            $closeCall = @{
                shortlisted=$pick; cheaper=$nearMiss; cutoff=$comparison.minimum; leaderScore=$comparison.leader
            }
            $equalPriceAlternative = $null
            $premiumBaseline = $null
        }
    }
    $secondaryGaps = @(if ($null -ne $pick -and -not $trial -and $null -eq $closeCall) {
        foreach ($signal in $metrics) {
            if ($signal -eq $pick.evidence.metricKey -or -not $evidenceBySignal.ContainsKey($signal)) { continue }
            $comparison = $evidenceBySignal[$signal]
            $record = $comparison.rows[$pick.configuration.configurationId]
            if ($null -ne $record -and (ConvertTo-ModelDecimal $record.score) -lt $comparison.minimum) {
                [pscustomobject]@{ metricKey=$signal; score=$record.score; leader=$comparison.leader; cached=$record.cached }
            }
        }
    })
    $gaps = @(if ($qualityOnly) {
        if (-not $known.Count) { "no comparable AA task cost for the shortlist" }
        if ($observedModels.Count -lt $eligibleModels.Count) {
            "exact role evidence for $($observedModels.Count) of $($eligibleModels.Count) eligible models"
        }
        if ($Profile.context -ne "default") { "benchmarks do not measure this context tier" }
    } elseif ($null -ne $pick) {
        if ($trial) { "no exact role evidence" }
        elseif ($pick.evidence.metricKey -ne $role.signals[0]) { "secondary role proxy" }
        if ($pick.comparisonModels -le 1 -and -not $trial) { "sparse role benchmark coverage" }
        if (-not $trial -and $observedModels.Count -lt $eligibleModels.Count) {
            "exact role evidence for $($observedModels.Count) of $($eligibleModels.Count) eligible models"
        }
        if (-not $trial -and $null -eq $closeCall) {
            $costBaseline = if ($null -ne $premiumBaseline) { $premiumBaseline.taskCost } else { $pick.taskCost }
            $cheaperModel = $candidates | Where-Object {
                $_.fit -eq "unknown" -and $_.configuration.model -ne $pick.configuration.model -and
                    $null -ne $_.taskCost -and $_.taskCost -lt $costBaseline
            } | Sort-Object taskCost, @{Expression={$_.configuration.model}}, @{Expression={$_.configuration.effort}} |
                Select-Object -First 1
            if ($null -ne $cheaperModel) {
                "cheaper model $($cheaperModel.configuration.model) ($($cheaperModel.configuration.effort)) lacks deciding evidence"
            }
        }
        if ($null -eq $pick.taskCost) { "AA task cost unavailable; token rates shown for this trial only" }
        elseif ($unpriced.Count) { "AA task cost missing for other credible options" }
        if ((Get-ObjectMemberValue $costSource "status") -eq "cached" -and $null -ne $pick.taskCost) { "cached AA cost" }
        if ($null -ne $pick.evidence -and $pick.evidence.cached) { "cached role evidence" }
        if (Get-ObjectMemberValue $pick.evidence "publicationAgeUnknown") { "role benchmark publication age unknown" }
        if ($secondaryGaps.Count) { "measured weakness on other role metrics" }
        if ($Profile.context -ne "default") { "benchmark does not measure this context tier" }
    })
    $qualityComparison = $null
    $qualityLeaders = @(if ($qualityOnly -or ($null -ne $pick -and -not $trial -and $null -eq $closeCall)) {
        foreach ($signal in $role.signals) {
            if (-not $evidenceBySignal.ContainsKey($signal) -or $evidenceBySignal[$signal].leader -le 0) { continue }
            $comparison = $evidenceBySignal[$signal]
            if (-not $qualityOnly) {
                $valueEvidence = $comparison.rows[$pick.configuration.configurationId]
                if ($null -ne $valueEvidence -and (ConvertTo-ModelDecimal $valueEvidence.score) -eq $comparison.leader) { continue }
            }
            $leader = Get-AdvisoryBenchmarkLeader $candidates $comparison
            $entry = @{
                alternative=$leader; evidence=$comparison.rows[$leader.configuration.configurationId]
                modelCount=$comparison.modelCount
            }
            if (-not $qualityOnly) {
                $entry.valueEvidence = $valueEvidence
                $qualityComparison = $entry
                break
            }
            $entry.defaultContextTaskCost = if ($Profile.context -eq "default") { $leader.taskCost } else {
                $chartConfiguration = @{ modelId=$leader.configuration.model; effort=$leader.configuration.effort; context="default" }
                Get-ConfigurationAATaskCost -Configuration $chartConfiguration @costOptions
            }
            [pscustomobject]$entry
        }
    })
    return [pscustomobject]@{
        candidate=$(if ($null -eq $closeCall) { $pick })
        closeCall=$closeCall; qualityComparison=$qualityComparison; qualityLeaders=$qualityLeaders
        premium=$role.premium; gaps=$gaps; secondaryGaps=$secondaryGaps
        diagnostics=@($costOptions.Diagnostics | Sort-Object -Unique)
        equalPriceAlternative=$equalPriceAlternative; premiumBaseline=$premiumBaseline
        unpricedAlternative=$(if (-not $qualityOnly -and $null -eq $closeCall -and $known.Count -and $unpriced.Count) { $unpriced[0] })
        status=$(if ($null -ne $closeCall) { "Close call" } elseif ($qualityOnly) { "Quality only" } elseif ($null -eq $pick) { "No recommendation" } elseif ($trial) { "Trial only" } else { "Provisional" })
        confidence=$(if ($qualityOnly -or $null -ne $closeCall) { "n/a" } elseif ($null -eq $pick) { "None" } elseif ($gaps.Count) { "Low" } else { "Moderate" })
    }
}
