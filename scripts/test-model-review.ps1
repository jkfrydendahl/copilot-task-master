Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "review-task-profiles.ps1")

function Assert-True($Condition, $Message) { if (-not $Condition) { throw $Message } }
function New-TaskCostRow($Slug, $Effort, $Cost) {
    @{slug=$Slug;name="$Slug ($Effort)";release=@{slug=$Slug};effort=@{slug=$Effort};
        evalCost=@{total=999};costPerTask=@{cost=@{total=$Cost}}}
}
function Get-FixtureAATaskCosts($Rows) {
    $payload = @{ title="Artificial Analysis Intelligence Index v5.0.2"; initialModels=@($Rows) } | ConvertTo-Json -Depth 10 -Compress
    $html = "<script>self.__next_f.push([1,$(ConvertTo-Json -InputObject $payload -Compress)])</script>"
    Get-AATaskCostData -FetchText { param($url) @{status="ok";content=$html} }
}

$aaa = Get-FixtureAATaskCosts @(
    (New-TaskCostRow "alpha" "max" 3.16), (New-TaskCostRow "beta" "max" 1.014),
    (New-TaskCostRow "zero" "none" 0), (New-TaskCostRow "invalid" "max" "0"),
    (New-TaskCostRow "conflict" "max" 0.5), (New-TaskCostRow "conflict" "max" 1)
)
Assert-True ($aaa.status -eq "ok" -and $aaa.models.beta.usdPerTask -eq 1.014 -and
    $aaa.models.zero.usdPerTask -eq 0 -and -not $aaa.models.ContainsKey("conflict") -and
    -not $aaa.models.ContainsKey("invalid") -and $aaa.diagnostics.Count -eq 1) "AA chart did not preserve typed task costs and reject conflicts"
$broken = Get-AATaskCostData -FetchText { param($url) @{status="ok";content="<html>no chart</html>"} }
Assert-True ($broken.status -eq "error" -and $broken.message) "Broken chart supplied cost data"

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
    $models = @("alpha","beta","gamma","denied")
    $caps = @{}; $aliases = @{}; $prices = @{}
    foreach ($model in $models) {
        $caps[$model] = @{asOf=$date;capabilitySource="fixture";vision=$true;visionSource="fixture";
            supportedContexts=@("default","long_context");supportedEfforts=@("high","max")}
        $aliases[$model] = @{artificialAnalysis=@{max=$model};liveBench=@{max=$model}}
        $prices[$model] = $model
    }
    Write-ModelJsonAtomic (Join-Path $root "config\model-capabilities.json") `
        @{schemaVersion=2;generatedDate=$date;freshnessThresholdDays=60;models=$caps}
    Write-ModelJsonAtomic (Join-Path $root "config\model-ranking-aliases.json") @{schemaVersion=2;aliases=$aliases}
    Write-ModelJsonAtomic (Join-Path $root "config\model-pricing-aliases.json") @{schemaVersion=1;aliases=$prices}
    $sources = @{
        artificialAnalysisTaskCosts=$aaa
        artificialAnalysisComponents=@{status="ok";fetchedAtUtc=$date;models=@{
            alpha=@{name="alpha (max)";effort="max";automationBench=0.79;lcr=0.87;mmmuPro=0.83}
            beta=@{name="beta (max)";effort="max";automationBench=0.713}
            denied=@{name="denied (max)";effort="max";automationBench=0.99}
        }}
        liveBench=@{status="ok";fetchedAtUtc=$date;models=@{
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
    $run = Invoke-TaskProfileReview @params -Sources $sources
    $orch = $run.results | Where-Object key -eq "orchestrator"
    $rec = $orch.recommendation
    Assert-True ($run.results.Count -eq 9 -and @($run.results | Where-Object {$null -eq $_.recommendation.candidate}).Count -eq 0) "Advisory coverage did not reach all nine profiles"
    Assert-True ($rec.candidate.configuration.model -eq "beta" -and $rec.candidate.configuration.effort -eq "max" -and
        $rec.candidate.taskCost -eq 1.014 -and $rec.candidate.evidence.score -eq 0.713) "Higher token rate beat lower published task cost, or missing evidence vetoed beta"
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
    Assert-True ($deep.status -eq "Provisional" -and $null -eq $deep.candidate.taskCost -and $deep.confidence -eq "Low") "Default chart cost leaked into a long-context recommendation"
    Assert-True (-not (Test-ObjectMember $run.snapshot "consensus") -and (Get-FileHash $profilesPath).Hash -eq $before.Hash) "Advisory review wrote launch or confirmation state"
    Assert-True (Test-Path (Join-Path $root "data\model-pricing-snapshot.json")) "Pricing evidence was not persisted"
    $report = Get-Content (Join-Path $root "reports\task-profile-review.md") -Raw
    foreach ($phrase in @("Advisory only","beta / max / default","1.014","When paying more is worth it","Quality alternative:",
        "Other measured weakness: liveBench.instructionFollowing","No relative task saving claimed")) {
        Assert-True ($report.Contains($phrase)) "Advisory report lacks $phrase"
    }

    $tradeoffSource = Get-FixtureAATaskCosts @((New-TaskCostRow "alpha" "max" 1), (New-TaskCostRow "beta" "max" 1.10))
    $tradeoffSource.fetchedAtUtc = $date
    $tradeoffArgs = @{
        Profile=@{key="triage";model="alpha";effort="max";context="default"}; Aliases=$aliases; NowUtc=$now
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

    $tradeoffArgs.Profile = @{key="deep-reasoning";context="long_context"}
    for ($i = 0; $i -lt $tradeoffArgs.Verdicts.Count; $i++) {
        $tradeoffArgs.Verdicts[$i].context = "long_context"
        $row = $tradeoffArgs.Evidence[$i]
        $row.configurationId = (New-ModelConfiguration $row.model "max" "long_context").configurationId
        $row.metricKey = "liveBench.reasoning"
        $row.score = 86 + 2 * $i
    }
    $tie = Get-ProfileRecommendation @tradeoffArgs
    Assert-True ($tie.candidate.configuration.model -eq "beta" -and $tie.equalPriceAlternative.configuration.model -eq "alpha" -and
        $null -eq $tie.candidate.taskCost) "Alphabetical order beat stronger evidence at equal long-context rates"
    $tradeoffArgs.Verdicts[1].pricing.inputPerMillion = 2.1
    Assert-True ((Get-ProfileRecommendation @tradeoffArgs).candidate.configuration.model -eq "alpha") `
        "The premium rule treated token rates as task costs"
    $tradeoffArgs.Evidence += [pscustomobject]@{
        model="alpha";metricKey="artificialAnalysisComponents.lcr";cached=$false;score=0.9
        configurationId=$tradeoffArgs.Evidence[0].configurationId
    }
    $tradeoffArgs.Evidence[0].score = 80
    $quality = Get-ProfileRecommendation @tradeoffArgs
    Assert-True ($quality.candidate.configuration.model -eq "beta" -and
        $quality.candidate.evidence.metricKey -eq "liveBench.reasoning" -and $null -eq $quality.candidate.taskCost) `
        "The lower-rate model escaped the reasoning band through its long-document score"
    $tradeoffArgs.Evidence[0].metricKey = "artificialAnalysis.intelligenceIndex"
    $fallbackReasoning = Get-ProfileRecommendation @tradeoffArgs
    Assert-True ($fallbackReasoning.candidate.configuration.model -eq "alpha" -and
        $fallbackReasoning.candidate.evidence.metricKey -eq "artificialAnalysis.intelligenceIndex" -and
        $fallbackReasoning.gaps -contains "secondary role proxy") "Missing LiveBench evidence vetoed a general-reasoning fallback"

    $sources.artificialAnalysisTaskCosts = @{status="error";message="fixture outage"}
    $cached = Invoke-TaskProfileReview @params -Sources $sources
    $cachedOrch = ($cached.results | Where-Object key -eq "orchestrator").recommendation
    Assert-True ($cachedOrch.candidate.configuration.model -eq "beta" -and $cachedOrch.gaps -contains "cached AA cost") "Valid cached costs did not lower confidence"
    $params.NowUtc = $now.AddDays(46)
    $sources.artificialAnalysisComponents.fetchedAtUtc = $params.NowUtc.ToString("o")
    $sources.liveBench.fetchedAtUtc = $params.NowUtc.ToString("o")
    $noCost = Invoke-TaskProfileReview @params -Sources $sources
    $fallback = ($noCost.results | Where-Object key -eq "orchestrator").recommendation
    Assert-True ($fallback.candidate.configuration.model -eq "gamma" -and $fallback.status -eq "Provisional" -and
        $fallback.confidence -eq "Low" -and $null -eq $fallback.candidate.taskCost -and
        $fallback.gaps -contains "secondary role proxy") "Stale cost or missing primary evidence froze a credible rate-only alternative"

    $profiles = @(Get-Content $profilesPath -Raw | ConvertFrom-Json)
    $orchProfile = $profiles | Where-Object key -eq "orchestrator"
    $orchProfile.model = "beta"
    $orchProfile.effort = "max"
    Write-ModelJsonAtomic $profilesPath $profiles
    $policyPath = Join-Path $root "config\model-policy.json"
    $policy = Get-Content $policyPath -Raw | ConvertFrom-Json -AsHashtable
    $policy.selectionPolicy.profiles.orchestrator.configurationSelection.allowedEfforts = @("high")
    Write-ModelJsonAtomic $policyPath $policy
    $restricted = (Invoke-TaskProfileReview @params -Sources $sources).results | Where-Object key -eq "orchestrator"
    Assert-True ($restricted.currentConfiguration.effort -eq "max" -and
        $restricted.recommendation.status -eq "Trial only" -and $restricted.recommendation.candidate.configuration.effort -eq "high") `
        "The current assignment bypassed the recommendation's allowed effort range"
} finally {
    foreach ($file in (Get-ChildItem -LiteralPath $root -File -Recurse)) { Remove-Item -LiteralPath $file.FullName }
    foreach ($dir in @("config","data","reports")) { Remove-Item -LiteralPath (Join-Path $root $dir) }
    Remove-Item -LiteralPath $root
}

$monthly = Get-Content (Join-Path $repo ".github\workflows\monthly-task-profile-review.yml") -Raw
Assert-True ($monthly -notmatch '(?im)force_benchmark_consensus|^\s+task-profiles\.json\s*$|COPILOT_GITHUB_TOKEN|run:.*refresh-model-catalog' -and
    $monthly -match 'run:\s*\.\\scripts\\review-task-profiles\.ps1 -RequireFreshDiscovery' -and
    $monthly.Contains("data/model-onboarding-snapshot.json") -and $monthly.Contains("data/model-pricing-snapshot.json")) "Workflow bypassed discovery or publishes launch settings"
$generation = $monthly.IndexOf('run: .\scripts\review-task-profiles.ps1')
$publication = $monthly.IndexOf('- name: Create/update PR')
Assert-True ($generation -ge 0 -and $publication -gt $generation -and
    $monthly.Substring($generation, $publication-$generation) -match 'run:\s*\.\\scripts\\test-all\.ps1') "Workflow does not validate generated evidence before publishing"
$pr = Get-Content (Join-Path $repo ".github\workflows\pr-project-checks.yml") -Raw
Assert-True ($pr -match '(?m)^  pull_request:' -and $pr -match '(?m)^permissions:\r?\n  contents: read' -and
    $pr -match 'persist-credentials:\s*false' -and $pr -match 'run:\s*npm ci --ignore-scripts --no-audit --no-fund' -and
    $pr -match 'run:\s*\.\\scripts\\test-all\.ps1' -and
    $pr -notmatch 'pull_request_target|paths-ignore:|secrets\.|refresh-model-catalog|review-task-profiles|create-pull-request') "PR checks are no longer offline/read-only"
Write-Host "PASS: advisory review, AA task costs and workflow"
