Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "review-task-profiles.ps1")

function Assert-True($Condition, $Message) { if (-not $Condition) { throw $Message } }
function New-TaskCostRow($Slug, $Effort, $Cost, $Release = $Slug) {
    @{slug=$Slug;name="$Slug ($Effort)";release=@{slug=$Release};effort=@{slug=$Effort};
        evalCost=@{total=999};costPerTask=@{cost=@{total=$Cost}}}
}
function Get-FixtureAATaskCosts($Rows, $Title = "Artificial Analysis Intelligence Index v5.0.2") {
    $payload = @{ title=$Title; initialModels=@($Rows) } | ConvertTo-Json -Depth 10 -Compress
    $html = "<script>self.__next_f.push([1,$(ConvertTo-Json -InputObject $payload -Compress)])</script>"
    Get-AATaskCostData -FetchText { param($url) @{status="ok";content=$html} }
}

function Read-FixtureRecommendationBrief($InputPath) {
    $pdfPath = [IO.Path]::ChangeExtension($InputPath, ".pdf")
    & node (Join-Path $PSScriptRoot "model-recommendation-brief.mjs") $InputPath $pdfPath
    Assert-True ($LASTEXITCODE -eq 0) "Could not render the Model recommendation brief"
    $inspection = & node (Join-Path $PSScriptRoot "fixtures\inspect-recommendation-brief.mjs") $pdfPath
    Assert-True ($LASTEXITCODE -eq 0) "Could not inspect the Model recommendation brief PDF"
    return $inspection | ConvertFrom-Json
}

$aaa = Get-FixtureAATaskCosts @(
    (New-TaskCostRow "alpha" "max" 3.16), (New-TaskCostRow "beta" "max" 1.014),
    (New-TaskCostRow "zero" "none" 0), (New-TaskCostRow "invalid" "max" "0"),
    (New-TaskCostRow "conflict" "max" 0.5), (New-TaskCostRow "conflict" "max" 1)
)
Assert-True ($aaa.status -eq "ok" -and $aaa.models.beta.usdPerTask -eq 1.014 -and
    $aaa.models.zero.usdPerTask -eq 0 -and -not $aaa.models.ContainsKey("conflict") -and
    -not $aaa.models.ContainsKey("invalid") -and $aaa.diagnostics.Count -eq 1) "AA chart did not preserve typed task costs and reject conflicts"
$v51 = "Artificial Analysis Intelligence Index v5.1"
$rows = @((New-TaskCostRow "alpha" "max" 3.16))
$twoPart = Get-FixtureAATaskCosts $rows $v51
Assert-True ($twoPart.status -eq "ok" -and $twoPart.datasetVersion -eq $v51 -and $twoPart.models.alpha.usdPerTask -eq 3.16) `
    "AA v5.1 chart did not preserve its version and task costs: $($twoPart.message)"
foreach ($title in @("Unversioned chart", "$v51; previously Artificial Analysis Intelligence Index v5.0.2")) {
    $broken = Get-FixtureAATaskCosts $rows $title
    Assert-True ($broken.status -eq "error" -and $broken.models.Count -eq 0 -and
        $broken.message -like "*Expected one versioned AA Intelligence Index chart*") "Missing or ambiguous version was not rejected: $title"
}

$repo = Split-Path $PSScriptRoot -Parent
$root = Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString("N"))
foreach ($dir in @("config","data","reports")) { New-Item -ItemType Directory (Join-Path $root $dir) -Force | Out-Null }
try {
    $now = [datetime]"2026-12-16T12:00:00Z"
    $date = $now.ToString("o")
    $aaa.fetchedAtUtc = $date
    $profilesPath = Join-Path $root "task-profiles.json"
    Copy-Item (Join-Path $repo "task-profiles.json") $profilesPath
    Copy-Item (Join-Path $repo "config\model-policy.json") (Join-Path $root "config")
    $before = Get-FileHash $profilesPath
    $beforeProfiles = @(Get-Content -LiteralPath $profilesPath -Raw | ConvertFrom-Json)
    $beforeOrch = $beforeProfiles | Where-Object key -eq "orchestrator"
    $beforeDeep = $beforeProfiles | Where-Object key -eq "deep-reasoning"
    $models = @("alpha","beta","gamma","denied")
    $caps = @{}; $aliases = @{}; $prices = @{}; $proofs = @{}
    foreach ($model in $models) {
        $caps[$model] = @{asOf=$date;capabilitySource="fixture";vision=$true;visionSource="fixture";
            supportedContexts=@("default","long_context");supportedEfforts=@("high","max")}
        $aliases[$model] = @{artificialAnalysis=@{max=$model};liveBench=@{max=$model}}
        $proofs["$model/artificialAnalysis/max"] = @{alias=$model;effort="max";releaseId=$model}
        $prices[$model] = $model
    }
    Write-ModelJsonAtomic (Join-Path $root "config\model-capabilities.json") `
        @{schemaVersion=2;generatedDate=$date;freshnessThresholdDays=60;models=$caps}
    Write-ModelJsonAtomic (Join-Path $root "config\model-ranking-aliases.json") @{schemaVersion=2;aliases=$aliases;onboardingProofs=$proofs}
    Write-ModelJsonAtomic (Join-Path $root "config\model-pricing-aliases.json") @{schemaVersion=1;aliases=$prices}
    $componentFetchUrl = "https://artificialanalysis.ai/models/claude-4-5-haiku"
    $automationBenchUrl = "https://artificialanalysis.ai/evaluations/automationbench-aa"
    $liveBenchUrl = "https://example.com/analysis/livebench"
    $sources = @{
        artificialAnalysisTaskCosts=$aaa
        artificialAnalysisComponents=@{status="ok";sourceUrl=$componentFetchUrl;fetchedAtUtc=$date;models=@{
            alpha=@{name="alpha (max)";effort="max";automationBench=0.79;lcr=0.87;mmmuPro=0.83}
            beta=@{name="beta (max)";effort="max";automationBench=0.713}
            denied=@{name="denied (max)";effort="max";automationBench=0.99}
        }}
        liveBench=@{status="ok";sourceUrl=$liveBenchUrl;fetchedAtUtc=$date;models=@{
            alpha=@{coding=88;reasoning=92;instructionFollowing=90;agenticCoding=79}
            beta=@{coding=90;reasoning=89;instructionFollowing=70;agenticCoding=82}
            gamma=@{coding=86;reasoning=80;instructionFollowing=84;agenticCoding=64}
        }}
    }
    $params = @{
        RepoRoot=$root;Availability=@{models=@("alpha","beta","gamma");verified=$true;source="fixture"}
        FetchPricing={param($url) @{status="ok";content=@'
<table><tr><th>Model</th><th>Input</th><th>Output</th></tr>
<tr><td>alpha</td><td>$1.5</td><td>$7.5</td></tr>
<tr><td>beta</td><td>$2</td><td>$10</td></tr>
<tr><td>gamma</td><td>$0.2</td><td>$1</td></tr>
<tr><td>denied</td><td>$0.1</td><td>$0.5</td></tr></table>
'@}}
        NowUtc=$now
    }
    $briefInputPath = Join-Path $root "brief-input.json"
    $run = Invoke-TaskProfileReview @params -Sources $sources -RecommendationBriefInputPath $briefInputPath
    $orch = $run.results | Where-Object key -eq "orchestrator"
    $rec = $orch.recommendation
    Assert-True ($run.results.Count -eq 9 -and @($run.results | Where-Object {
        $null -eq $_.recommendation.candidate -and -not $_.recommendation.qualityLeaders.Count
    }).Count -eq 0) "Advisory coverage did not reach all nine profiles"
    Assert-True ($rec.candidate.configuration.model -eq "beta" -and $rec.candidate.configuration.effort -eq "max" -and
        $rec.candidate.taskCost -eq 1.014d -and $rec.candidate.evidence.score -eq 0.713) "Higher token rate beat lower published task cost, or missing evidence vetoed beta"
    Assert-True ($rec.qualityComparison.alternative.configuration.model -eq "alpha" -and $rec.qualityComparison.valueEvidence.score -eq 0.713 -and
        $rec.unpricedAlternative.configuration.model -eq "gamma" -and
        $rec.confidence -eq "Low") "Unpriced option, premium or confidence limit not explained"
    $dev = ($run.results | Where-Object key -eq "default-development").recommendation
    Assert-True ($dev.candidate.configuration.model -eq "alpha" -and $dev.candidate.evidence.metricKey -eq "liveBench.instructionFollowing") `
        "Higher coding score hid a measured instruction-following weakness"
    $quick = ($run.results | Where-Object key -eq "quick").recommendation
    Assert-True ($quick.candidate.configuration.model -eq "beta" -and
        $quick.secondaryGaps.metricKey -eq "liveBench.instructionFollowing") "Measured supporting weakness vetoed the pick or was not reported"
    $deep = ($run.results | Where-Object key -eq "deep-reasoning").recommendation
    Assert-True ($deep.status -eq "Quality only" -and $null -eq $deep.candidate -and
        $deep.qualityLeaders[0].alternative.configuration.model -eq "alpha" -and
        $deep.qualityLeaders[0].evidence.metricKey -eq "liveBench.reasoning" -and
        $deep.qualityLeaders[0].defaultContextTaskCost -eq 3.16d -and
        $null -eq $deep.qualityLeaders[0].alternative.taskCost) "Default chart cost leaked into a long-context recommendation or was hidden"
    Assert-True (-not (Test-ObjectMember $run.snapshot "pendingProfileUpdates") -and (Get-FileHash $profilesPath).Hash -eq $before.Hash) "Advisory review wrote launch or confirmation state"
    Assert-True (Test-Path (Join-Path $root "data\model-pricing-snapshot.json")) "Pricing evidence was not persisted"
    $report = Get-Content (Join-Path $root "reports\task-profile-review.md") -Raw
    foreach ($phrase in @("Advisory only","beta / max / default","1.014","When paying more is worth it","Quality alternative:",
        "Other measured weakness: liveBench.instructionFollowing","No relative task saving claimed",
        "No value winner","AA USD per task (default context)")) {
        Assert-True ($report.Contains($phrase)) "Advisory report lacks $phrase"
    }
    $brief = Read-FixtureRecommendationBrief $briefInputPath
    Assert-True ($brief.pages -eq 1) "The Model recommendation brief did not fit on one PDF page"
    $previousRow = -1
    foreach ($profile in $beforeProfiles) {
        $briefDescription = $profile.PSObject.Properties["briefDescription"]
        $description = if ($null -eq $briefDescription) { $profile.description } else { $briefDescription.Value }
        $row = $brief.text.IndexOf("$($profile.label) $description", [StringComparison]::Ordinal)
        Assert-True ($row -gt $previousRow) "The PDF did not show the label and description for '$($profile.key)' in catalog order"
        $previousRow = $row
    }
    Assert-True ($brief.links -contains $automationBenchUrl -and $brief.links -notcontains $componentFetchUrl) `
        "The PDF cited a bulk-fetch model page instead of the public AutomationBench-AA benchmark"
    Assert-True ($brief.text.Contains("$($beforeOrch.label) $($beforeOrch.briefDescription) beta AutomationBench-AA")) `
        "The PDF did not cite the deciding benchmark for the actual Orchestrator pick"
    Assert-True ($brief.text.Contains("$($beforeDeep.label) $($beforeDeep.description) No recommendation -")) `
        "The PDF replaced an ineligible default with a benchmark leader"
    Assert-True (@($brief.links | Where-Object { $_ -eq $aaa.sourceUrl }).Count -eq 1 -and
        @($brief.links | Where-Object { $_ -eq "https://docs.github.com/en/copilot/reference/copilot-billing/models-and-pricing" }).Count -eq 1) `
        "The PDF did not link shared analysis inputs exactly once"
    Assert-True ($brief.text -notmatch 'confidence|0\.713|1\.014|/ max /|USD per task|Quality alternative') `
        "The brief included details that belong only in the full Profile review"

    $updateParams = $params.Clone()
    $first = Invoke-TaskProfileReview @updateParams -Sources $sources -UpdateProfiles
    $firstOrch = $first.results | Where-Object key -eq "orchestrator"
    Assert-True ($firstOrch.profileUpdate.status -eq "pending" -and (Get-FileHash $profilesPath).Hash -eq $before.Hash) `
        "The first observation did not record pending confirmation without changing the profile"
    $updateParams.NowUtc = $now.AddHours(1)
    $sources.artificialAnalysisComponents.fetchedAtUtc = $updateParams.NowUtc.ToString("o")
    $sources.artificialAnalysisComponents.models.alpha.automationBench = 0.791
    $again = Invoke-TaskProfileReview @updateParams -Sources $sources -UpdateProfiles
    Assert-True (($again.results | Where-Object key -eq "orchestrator").profileUpdate.status -eq "pending" -and
        (Get-FileHash $profilesPath).Hash -eq $before.Hash) "Changing retrieval time and another model's score counted as a second observation"

    foreach ($source in @("artificialAnalysisComponents", "artificialAnalysisTaskCosts")) {
        $outage = $sources.Clone()
        $outage[$source] = @{status="error";message="fixture outage"}
        $cachedForce = Invoke-TaskProfileReview @updateParams -Sources $outage -UpdateProfiles -ForceProfileUpdate
        $cachedDecision = ($cachedForce.results | Where-Object key -eq "orchestrator").profileUpdate
        Assert-True ($cachedDecision.status -eq "report-only" -and $cachedDecision.pending.observation -eq
            $first.snapshot.pendingProfileUpdates.orchestrator.observation -and
            (Get-Content $profilesPath -Raw | ConvertFrom-Json | Where-Object key -eq "orchestrator").model -eq $beforeOrch.model) `
            "Force used cached $source evidence or cleared a valid pending observation"
        Copy-Item -LiteralPath (Join-Path $repo "task-profiles.json") -Destination $profilesPath
    }
    $sources.artificialAnalysisComponents.models.beta.automationBench = 0.715
    $updateParams.NowUtc = $now.AddHours(2)
    $sources.artificialAnalysisComponents.fetchedAtUtc = $updateParams.NowUtc.ToString("o")
    $confirmed = Invoke-TaskProfileReview @updateParams -Sources $sources -UpdateProfiles
    $confirmedOrch = $confirmed.results | Where-Object key -eq "orchestrator"
    $updatedProfiles = @(Get-Content -LiteralPath $profilesPath -Raw | ConvertFrom-Json)
    $updatedOrch = $updatedProfiles | Where-Object key -eq "orchestrator"
    $unchangedDeep = $updatedProfiles | Where-Object key -eq "deep-reasoning"
    Assert-True ($confirmedOrch.profileUpdate.status -eq "confirmed" -and $updatedOrch.model -eq "beta" -and
        $updatedOrch.effort -eq "max" -and $updatedOrch.context -eq "default" -and
        $unchangedDeep.model -eq $beforeDeep.model -and $unchangedDeep.effort -eq $beforeDeep.effort -and
        $unchangedDeep.context -eq $beforeDeep.context) `
        "A second distinct observation did not update exactly the supported configuration"

    Copy-Item -LiteralPath (Join-Path $repo "task-profiles.json") -Destination $profilesPath
    $sources.artificialAnalysisComponents.models.alpha.automationBench = 0.793
    $sources.artificialAnalysisComponents.models.beta.automationBench = 0.713
    $forced = Invoke-TaskProfileReview @updateParams -Sources $sources -UpdateProfiles -ForceProfileUpdate
    $forcedOrch = $forced.results | Where-Object key -eq "orchestrator"
    $forcedQuick = $forced.results | Where-Object key -eq "quick"
    $forcedProfiles = @(Get-Content -LiteralPath $profilesPath -Raw | ConvertFrom-Json)
    Assert-True ($forcedOrch.recommendation.status -eq "Close call" -and $forcedOrch.profileUpdate.status -eq "report-only" -and
        ($forcedProfiles | Where-Object key -eq "orchestrator").model -eq $beforeOrch.model -and
        $forcedQuick.profileUpdate.status -eq "forced" -and ($forcedProfiles | Where-Object key -eq "quick").model -eq "beta") `
        "Force did not bypass only the confirmation wait"
    Assert-True ((Get-Content -LiteralPath (Join-Path $root "reports\task-profile-review.md") -Raw) -match "Forced update proposed") `
        "Report did not disclose that force was used"

    $effortProfiles = @(Get-Content -LiteralPath $profilesPath -Raw | ConvertFrom-Json)
    ($effortProfiles | Where-Object key -eq "orchestrator").model = "beta"
    ($effortProfiles | Where-Object key -eq "orchestrator").effort = "high"
    Write-ModelJsonAtomic $profilesPath $effortProfiles
    $sources.artificialAnalysisComponents.models.alpha.automationBench = 0.79
    $effortUpdate = (Invoke-TaskProfileReview @updateParams -Sources $sources -UpdateProfiles -ForceProfileUpdate).results |
        Where-Object key -eq "orchestrator"
    $effortProfile = Get-Content $profilesPath -Raw | ConvertFrom-Json | Where-Object key -eq "orchestrator"
    Assert-True ($effortUpdate.profileUpdate.status -eq "forced" -and $effortProfile.model -eq "beta" -and
        $effortProfile.effort -eq "max" -and $effortProfile.context -eq "default") "An effort-only change was not written"
    Copy-Item -LiteralPath (Join-Path $repo "task-profiles.json") -Destination $profilesPath
    $sources.artificialAnalysisComponents.fetchedAtUtc = $date

    $closeProfiles = @(Get-Content -LiteralPath $profilesPath -Raw | ConvertFrom-Json)
    foreach ($profile in ($closeProfiles | Where-Object { $_.key -in @("orchestrator", "deep-reasoning") })) {
        $profile.model = "gamma"
        $profile.effort = "max"
    }
    Write-ModelJsonAtomic $profilesPath $closeProfiles
    $sources.artificialAnalysisComponents.models.alpha.automationBench = 0.793
    $closeInputPath = Join-Path $root "close-brief-input.json"
    $indexFetchUrl = "https://artificialanalysis.ai/api/v2/language/models/free"
    $indexUrl = "https://artificialanalysis.ai/leaderboards/models"
    $closeSources = $sources.Clone()
    $closeSources.artificialAnalysis = @{status="ok";sourceUrl=$indexFetchUrl;fetchedAtUtc=$date;models=@{
        alpha=@{name="alpha (max)";intelligenceIndex=91}
    }}
    $closeRun = Invoke-TaskProfileReview @params -Sources $closeSources -RecommendationBriefInputPath $closeInputPath
    $close = ($closeRun.results | Where-Object key -eq "orchestrator").recommendation
    $closeReport = Get-Content (Join-Path $root "reports\task-profile-review.md") -Raw
    Assert-True ($close.status -eq "Close call" -and $null -eq $close.candidate -and
        $close.closeCall.cheaper.configuration.model -eq "beta" -and $close.closeCall.shortlisted.configuration.model -eq "alpha" -and
        $closeReport.Contains("| Shortlisted | alpha / max / default | 0.793 | 3.16 |") -and
        $closeReport.Contains("| Cheaper, just outside shortlist | beta / max / default | 0.713 | 1.014 |")) `
        "A narrow miss with a large task-cost premium did not show both options without a winner"
    $closeBrief = Read-FixtureRecommendationBrief $closeInputPath
    Assert-True ($closeBrief.pages -eq 1 -and $closeBrief.text -notmatch 'Launcher fallback' -and
        $closeBrief.text.Contains("$($beforeOrch.label) $($beforeOrch.briefDescription) gamma AutomationBench-AA") -and
        $closeBrief.links -contains $automationBenchUrl) "The close call did not show the eligible launcher model ID and its benchmark without a fallback label"
    Assert-True ($closeBrief.text.Contains("$($beforeDeep.label) $($beforeDeep.description) gamma LiveBench Reasoning AA Intelligence Index") -and
        $closeBrief.links -contains $liveBenchUrl -and $closeBrief.links -contains $indexUrl -and $closeBrief.links -notcontains $indexFetchUrl) `
        "The quality-only comparison did not show the eligible launcher model ID and its benchmarks"
    Copy-Item -LiteralPath (Join-Path $repo "task-profiles.json") -Destination $profilesPath
    $sources.artificialAnalysisComponents.models.alpha.automationBench = 0.79

    $aaa.models.beta.releaseId = "different-release"
    $wrongReleaseRun = Invoke-TaskProfileReview @params -Sources $sources
    $wrongRelease = ($wrongReleaseRun.results | Where-Object key -eq "orchestrator").recommendation
    $wrongReleaseReport = Get-Content (Join-Path $root "reports\task-profile-review.md") -Raw
    Assert-True ($wrongRelease.candidate.configuration.model -eq "alpha" -and
        $wrongReleaseReport.Contains("beta/max: AA task cost 'beta' has an unverified or conflicting release/effort identity")) `
        "A task cost for another release bypassed the persisted proof when component identity was unavailable"
    $aaa.models.beta.releaseId = "beta"

    $sources.artificialAnalysisComponents.models.alpha.automationBench = 0.502
    $sources.artificialAnalysisComponents.models.beta.automationBench = 0.4518
    $boundaryRun = Invoke-TaskProfileReview @params -Sources $sources
    $boundary = ($boundaryRun.results | Where-Object key -eq "orchestrator").recommendation
    Assert-True ($boundary.status -eq "Provisional" -and $boundary.candidate.configuration.model -eq "beta") `
        "The exact 10% boundary erroneously excluded the cheaper model"
    $sources.artificialAnalysisComponents.models.alpha.automationBench = 0.79
    $sources.artificialAnalysisComponents.models.beta.automationBench = 0.713

    $tradeoffSource = Get-FixtureAATaskCosts @((New-TaskCostRow "alpha" "max" 1), (New-TaskCostRow "beta" "max" 1.10))
    $tradeoffSource.fetchedAtUtc = $date
    $tradeoffArgs = @{
        Profile=@{key="triage";model="alpha";effort="max";context="default"}; Aliases=$aliases; NowUtc=$now; OnboardingProofs=$proofs
        Policy=Get-ModelPolicyConfig (Join-Path $root "config\model-policy.json")
        Sources=@{artificialAnalysisTaskCosts=$tradeoffSource}
        Verdicts=@(foreach ($model in @("alpha","beta")) {
            @{modelId=$model;effort="max";context="default";admissible=$true;pricing=@{inputPerMillion=2;outputPerMillion=10}}
        })
        Evidence=@(foreach ($model in @("alpha","beta")) {
            [pscustomobject]@{model=$model;metricKey="artificialAnalysis.intelligenceIndex";cached=$false;
                configurationId=(New-ModelConfiguration $model "max" "default").configurationId;
                score=$(if ($model -eq "alpha") { 50 } else { 55 })}
        })
    }
    $premium = Get-ProfileRecommendation @tradeoffArgs
    Assert-True ($premium.candidate.configuration.model -eq "beta" -and $premium.premiumBaseline.configuration.model -eq "alpha") `
        "The cheapest incumbent blocked a qualifying 10% premium for a 10% same-metric improvement"
    $tradeoffArgs.Profile.model = "beta"
    $tradeoffArgs.Evidence[1].score = 54
    Assert-True ((Get-ProfileRecommendation @tradeoffArgs).candidate.configuration.model -eq "alpha") `
        "The premium incumbent displaced the cheapest option despite a small gain"
    $tradeoffArgs.Evidence[1].score = 80
    $tradeoffArgs.Evidence[1].metricKey = "liveBench.reasoning"
    Assert-True ((Get-ProfileRecommendation @tradeoffArgs).candidate.configuration.model -eq "alpha") `
        "The premium rule compared scores from different benchmarks"
    $tradeoffSource.models.beta.usdPerTask = 1.20
    $tradeoffArgs.Evidence[1].metricKey = "artificialAnalysis.intelligenceIndex"
    $tradeoffArgs.Evidence[1].score = 57
    Assert-True ((Get-ProfileRecommendation @tradeoffArgs).candidate.configuration.model -eq "beta") `
        "The lower price rescued a score more than 10% behind the leader"
    $tradeoffSource.models.beta.usdPerTask = 1
    $tradeoffArgs.Evidence[0].score = 52
    $equalCost = Get-ProfileRecommendation @tradeoffArgs
    Assert-True ($equalCost.candidate.configuration.model -eq "beta" -and $equalCost.equalPriceAlternative.configuration.model -eq "alpha") `
        "Stronger evidence did not break a matched task-cost tie"
    $tradeoffArgs.Evidence[0].score = 51.2
    $tradeoffSource.models.beta.usdPerTask = 1.09
    Assert-True ((Get-ProfileRecommendation @tradeoffArgs).candidate.configuration.model -eq "beta") `
        "A marginal task-cost premium was treated as a close call"
    $tradeoffArgs.Evidence[0].score = 50.9
    $tradeoffSource.models.beta.usdPerTask = 3
    Assert-True ((Get-ProfileRecommendation @tradeoffArgs).candidate.configuration.model -eq "beta") `
        "A material benchmark miss was treated as a close call"

    $modelChoice = $tradeoffArgs.Clone()
    $modelChoice.Profile = @{key="triage";model="alpha";context="default"}
    $modelChoice.Sources = @{artificialAnalysisTaskCosts=(Get-FixtureAATaskCosts @(
        (New-TaskCostRow "alpha" "max" 2), (New-TaskCostRow "beta" "max" 3),
        (New-TaskCostRow "alpha-high" "high" 0.5 "alpha"), (New-TaskCostRow "beta-high" "high" 1 "beta")
    ))}
    $modelChoice.Sources.artificialAnalysisTaskCosts.fetchedAtUtc = $date
    $modelChoice.Aliases = @{}
    $modelChoice.OnboardingProofs = $proofs.Clone()
    $modelChoice.Evidence = @(foreach ($model in @("alpha","beta")) {
        $highAlias = "$model-high"
        $modelChoice.Aliases[$model] = @{artificialAnalysis=@{max=$model;high=$highAlias}}
        $modelChoice.OnboardingProofs["$model/artificialAnalysis/high"] = @{alias=$highAlias;effort="high";releaseId=$model}
        [pscustomobject]@{
            configurationId=(New-ModelConfiguration $model "max" "default").configurationId
            model=$model; metricKey="liveBench.instructionFollowing"; score=90; cached=$false
        }
    })
    $modelChoice.Verdicts = @($tradeoffArgs.Verdicts) + @(
        @{modelId="alpha";effort="high";context="default";admissible=$true;pricing=@{inputPerMillion=2;outputPerMillion=10}}
    )
    $effortOnly = Get-ProfileRecommendation @modelChoice
    Assert-True ($effortOnly.candidate.configuration.model -eq "alpha" -and $effortOnly.confidence -eq "Moderate") `
        "A cheaper unbenchmarked effort of the winning model changed model confidence"
    $lowerEffortEvidence = [pscustomobject]@{
        configurationId=(New-ModelConfiguration "alpha" "high" "default").configurationId
        model="alpha"; metricKey="liveBench.instructionFollowing"; score=90; cached=$false
    }
    $originalEvidence = $modelChoice.Evidence
    $modelChoice.Evidence = $originalEvidence + $lowerEffortEvidence
    $measuredEffort = Get-ProfileRecommendation @modelChoice
    Assert-True ($measuredEffort.candidate.configuration.model -eq "alpha" -and
        $measuredEffort.candidate.configuration.effort -eq "high" -and $measuredEffort.candidate.taskCost -eq 0.5d) `
        "A cheaper measured effort of the same model did not replace max in the recommendation"
    $modelChoice.Evidence = $originalEvidence
    $modelChoice.Verdicts += @{modelId="beta";effort="high";context="default";admissible=$true;pricing=@{inputPerMillion=2;outputPerMillion=10}}
    $unmeasuredModel = Get-ProfileRecommendation @modelChoice
    Assert-True ($unmeasuredModel.candidate.configuration.model -eq "alpha" -and $unmeasuredModel.confidence -eq "Low" -and
        $unmeasuredModel.gaps -contains "cheaper model beta (high) lacks deciding evidence") `
        "Model-level coverage hid a cheaper competitor, or the unbenchmarked model displaced the winner"
    $modelChoice.Evidence += [pscustomobject]@{
        configurationId=(New-ModelConfiguration "beta" "high" "default").configurationId
        model="beta"; metricKey="liveBench.instructionFollowing"; score=90; cached=$false
    }
    $measuredModel = Get-ProfileRecommendation @modelChoice
    Assert-True ($measuredModel.candidate.configuration.model -eq "beta" -and
        $measuredModel.candidate.configuration.effort -eq "high" -and $measuredModel.candidate.taskCost -eq 1d) `
        "A cheaper competing model did not take over when its exact effort qualified"

    $tradeoffArgs.Profile = @{key="deep-reasoning";context="long_context"}
    for ($i = 0; $i -lt $tradeoffArgs.Verdicts.Count; $i++) {
        $tradeoffArgs.Verdicts[$i].context = "long_context"
        $row = $tradeoffArgs.Evidence[$i]
        $row.configurationId = (New-ModelConfiguration $row.model "max" "long_context").configurationId
        $row.metricKey = "liveBench.reasoning"
        $row.score = 80 + 8 * $i
    }
    $tradeoffArgs.Verdicts[1].pricing.inputPerMillion = 2.1
    $tradeoffArgs.Evidence += @([pscustomobject]@{
        model="alpha";metricKey="artificialAnalysisComponents.lcr";cached=$false;score=0.9
        configurationId=$tradeoffArgs.Evidence[0].configurationId
    }, [pscustomobject]@{
        model="alpha";metricKey="artificialAnalysis.intelligenceIndex";cached=$false;score=62
        configurationId=$tradeoffArgs.Evidence[0].configurationId
    })
    $quality = Get-ProfileRecommendation @tradeoffArgs
    Assert-True ($null -eq $quality.candidate -and $quality.qualityLeaders.Count -eq 2 -and
        $quality.qualityLeaders[0].evidence.metricKey -eq "liveBench.reasoning" -and
        $quality.qualityLeaders[0].alternative.configuration.model -eq "beta" -and
        $quality.qualityLeaders[1].evidence.metricKey -eq "artificialAnalysis.intelligenceIndex" -and
        $quality.qualityLeaders[1].alternative.configuration.model -eq "alpha") `
        "The cheaper option displaced the reasoning leader, or distinct benchmarks were conflated"

    $tradeoffArgs.Profile = @{key="review";model="beta";context="default"}
    $tradeoffArgs.Evidence = @($tradeoffArgs.Evidence | Select-Object -First 2)
    $tradeoffSource.models.Remove("alpha")
    for ($i = 0; $i -lt $tradeoffArgs.Verdicts.Count; $i++) {
        $tradeoffArgs.Verdicts[$i].context = "default"
        $row = $tradeoffArgs.Evidence[$i]
        $row.configurationId = (New-ModelConfiguration $row.model "max" "default").configurationId
        $row.score = 92 - 3 * $i
    }
    $review = Get-ProfileRecommendation @tradeoffArgs
    Assert-True ($null -eq $review.candidate -and $review.status -eq "Quality only" -and
        $review.qualityLeaders[0].alternative.configuration.model -eq "alpha") `
        "The costed incumbent below the reasoning band displaced the unpriced Review leader"

    $sources.artificialAnalysisTaskCosts = @{status="error";message="fixture outage"}
    $cached = Invoke-TaskProfileReview @params -Sources $sources
    $cachedOrch = ($cached.results | Where-Object key -eq "orchestrator").recommendation
    Assert-True ($cachedOrch.candidate.configuration.model -eq "beta" -and $cachedOrch.gaps -contains "cached AA cost") "Valid cached costs did not lower confidence"
    $params.NowUtc = $now.AddDays(46)
    $sources.artificialAnalysisComponents.fetchedAtUtc = $params.NowUtc.ToString("o")
    $sources.liveBench.fetchedAtUtc = $params.NowUtc.ToString("o")
    $noCost = Invoke-TaskProfileReview @params -Sources $sources
    $fallback = ($noCost.results | Where-Object key -eq "orchestrator").recommendation
    Assert-True ($null -eq $fallback.candidate -and $fallback.status -eq "Quality only" -and
        $fallback.qualityLeaders[0].alternative.configuration.model -eq "alpha" -and
        $null -eq $fallback.qualityLeaders[0].defaultContextTaskCost) "Stale cost led to a rate-only pick or hid the primary benchmark leader"

    $profiles = @(Get-Content $profilesPath -Raw | ConvertFrom-Json)
    $orchProfile = $profiles | Where-Object key -eq "orchestrator"
    $orchProfile.model = "beta"
    $orchProfile.effort = "max"
    $quickProfile = $profiles | Where-Object key -eq "quick"
    $quickProfile.model = "beta"
    $quickProfile.effort = "high"
    Write-ModelJsonAtomic $profilesPath $profiles
    $policyPath = Join-Path $root "config\model-policy.json"
    $policy = Get-Content $policyPath -Raw | ConvertFrom-Json -AsHashtable
    $policy.profileRequirements.orchestrator.allowedEfforts = @("high")
    $policy.profileRequirements.quick.allowedEfforts = @("high")
    Write-ModelJsonAtomic $policyPath $policy
    $restrictedBriefInputPath = Join-Path $root "restricted-brief-input.json"
    $restricted = (Invoke-TaskProfileReview @params -Sources $sources -RecommendationBriefInputPath $restrictedBriefInputPath).results |
        Where-Object key -eq "orchestrator"
    Assert-True ($restricted.currentConfiguration.effort -eq "max" -and
        $restricted.recommendation.status -eq "Trial only" -and $restricted.recommendation.candidate.configuration.effort -eq "high") `
        "The current assignment bypassed the recommendation's allowed effort range"
    $restrictedBrief = Read-FixtureRecommendationBrief $restrictedBriefInputPath
    $development = $profiles | Where-Object key -eq "default-development"
    Assert-True ($restrictedBrief.text.Contains("$($quickProfile.label) $($quickProfile.description) beta - $($development.label)")) `
        "The PDF did not show the eligible launcher model ID with a dash when no benchmark was comparable"
    Assert-True ($restrictedBrief.text.Contains("$($orchProfile.label) $($orchProfile.briefDescription) No recommendation -")) `
        "The PDF promoted a trial or a launcher default outside the allowed effort range"

    $orchProfile.briefDescription = ('An oversized description for testing the one-page PDF limit. ' * 100)
    Write-ModelJsonAtomic $profilesPath $profiles
    $overflowInput = Join-Path $root "overflow-brief-input.json"
    $overflowPdf = Join-Path $root "overflow-brief.pdf"
    Invoke-TaskProfileReview @params -Sources $sources -RecommendationBriefInputPath $overflowInput | Out-Null
    $overflowError = & node (Join-Path $PSScriptRoot "model-recommendation-brief.mjs") $overflowInput $overflowPdf 2>&1 | Out-String
    Assert-True ($LASTEXITCODE -ne 0 -and $overflowError.Contains("does not fit on one PDF page") -and
        -not (Test-Path -LiteralPath $overflowPdf)) "The renderer did not reject an oversized brief without writing a PDF"

    $policy.evidenceMetrics.Remove("artificialAnalysisComponents.automationBench")
    Write-ModelJsonAtomic $policyPath $policy
    $invalidPolicyParams = $params.Clone()
    $invalidPolicyParams.FetchPricing = { throw "Pricing fetch should not run with an invalid advisory policy." }
    $failedBriefInput = Join-Path $root "failed-brief-input.json"
    $errorMessage = $null
    try { Invoke-TaskProfileReview @invalidPolicyParams -Sources $sources -RecommendationBriefInputPath $failedBriefInput | Out-Null }
    catch { $errorMessage = $_.Exception.Message }
    Assert-True ($errorMessage -eq "Missing advisory evidence metric 'artificialAnalysisComponents.automationBench' for profile 'orchestrator'.") `
        "Missing advisory metric was not diagnosed before acquisition"
    Assert-True (-not (Test-Path -LiteralPath $failedBriefInput)) "A failed Profile review left fresh brief input"
} finally {
    foreach ($file in (Get-ChildItem -LiteralPath $root -File -Recurse)) { Remove-Item -LiteralPath $file.FullName }
    foreach ($dir in @("config","data","reports")) { Remove-Item -LiteralPath (Join-Path $root $dir) }
    Remove-Item -LiteralPath $root
}

$monthly = Get-Content (Join-Path $repo ".github\workflows\monthly-task-profile-review.yml") -Raw
Assert-True ($monthly -notmatch '(?im)COPILOT_GITHUB_TOKEN|run:.*refresh-model-catalog' -and
    $monthly -match '(?m)^\s+force_benchmark_consensus:\s*$' -and
    $monthly -match '(?m)^\s+task-profiles\.json\s*$' -and
    $monthly -match '\.\\scripts\\review-task-profiles\.ps1 -RequireFreshDiscovery -UpdateProfiles -ForceProfileUpdate:' -and
    $monthly.Contains("github.event_name == 'workflow_dispatch' && inputs.force_benchmark_consensus") -and
    $monthly.Contains("data/model-onboarding-snapshot.json") -and $monthly.Contains("data/model-pricing-snapshot.json")) `
    "Workflow must publish profile proposals with verified discovery and expose the confirmation override"
$generation = $monthly.IndexOf('.\scripts\review-task-profiles.ps1')
$publication = $monthly.IndexOf('- name: Create/update PR')
Assert-True ($generation -ge 0 -and $publication -gt $generation -and
    $monthly.Substring($generation, $publication-$generation) -match 'run:\s*\.\\scripts\\test-all\.ps1') "Workflow does not validate generated evidence before publishing"
$briefRender = $monthly.IndexOf('.\scripts\model-recommendation-brief.mjs')
$briefUpload = $monthly.IndexOf('uses: actions/upload-artifact@')
Assert-True ($monthly -match '(?m)^  schedule:' -and $monthly -match '(?m)^  workflow_dispatch:' -and
    $monthly.Substring($generation, $publication-$generation) -match '-RecommendationBriefInputPath' -and
    $briefRender -gt $publication -and $briefUpload -gt $briefRender -and
    $monthly.Substring($briefUpload) -match '(?m)^\s+path:.*model-recommendation-brief\.pdf\s*$' -and
    $monthly.Substring($briefUpload) -match '(?m)^\s+if-no-files-found:\s*error\s*$' -and
    $monthly -notmatch '(?m)^\s+(if:.*always\(\)|continue-on-error:\s*true)') `
    "Scheduled and manual reviews must upload only the new PDF after a successful review, validation, PR step, and render"
$pr = Get-Content (Join-Path $repo ".github\workflows\pr-project-checks.yml") -Raw
Assert-True ($pr -match '(?m)^  pull_request:' -and $pr -match '(?m)^permissions:\r?\n  contents: read' -and
    $pr -match 'persist-credentials:\s*false' -and $pr -match 'run:\s*npm ci --ignore-scripts --no-audit --no-fund' -and
    $pr -match 'run:\s*\.\\scripts\\test-all\.ps1' -and
    $pr -notmatch 'pull_request_target|paths-ignore:|secrets\.|refresh-model-catalog|review-task-profiles|create-pull-request') "PR checks are no longer offline/read-only"
Write-Host "PASS: review recommendations, profile updates, AA task costs and workflow"
