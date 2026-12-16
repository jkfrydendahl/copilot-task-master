param([switch]$RequireFreshDiscovery)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "model-data-common.ps1")
. (Join-Path $PSScriptRoot "model-artificial-analysis.ps1")
. (Join-Path $PSScriptRoot "model-aa-components.ps1")
. (Join-Path $PSScriptRoot "model-livebench.ps1")
. (Join-Path $PSScriptRoot "model-policy-config.ps1")
. (Join-Path $PSScriptRoot "model-availability.ps1")
. (Join-Path $PSScriptRoot "model-admissibility.ps1")
. (Join-Path $PSScriptRoot "model-pricing-data.ps1")
. (Join-Path $PSScriptRoot "model-benchmark-evidence.ps1")
. (Join-Path $PSScriptRoot "model-recommendation.ps1")
. (Join-Path $PSScriptRoot "model-review-report.ps1")
. (Join-Path $PSScriptRoot "model-onboarding.ps1")
. (Join-Path $PSScriptRoot "model-discovery-snapshot.ps1")

function Invoke-TaskProfileReview {
    param(
        [string]$RepoRoot = (Split-Path $PSScriptRoot -Parent),
        $Availability = $null,
        $RuntimeCatalog = $null,
        [hashtable]$Sources = $null,
        [scriptblock]$FetchPricing = { param($url) Invoke-TextFetch -Url $url },
        [switch]$RequireFreshDiscovery,
        [datetime]$NowUtc = [datetime]::UtcNow
    )
    $policy = Get-ModelPolicyConfig (Join-Path $RepoRoot "config\model-policy.json")
    if ($RequireFreshDiscovery) {
        $discovery=Read-ModelDiscoverySnapshot -Path (Join-Path $RepoRoot "data\model-discovery-snapshot.json") `
            -MaxAgeDays $policy.consensusPolicy.discoveryFreshnessDays -NowUtc $NowUtc
        if ($discovery.status -ne "valid") { throw $discovery.message }
    }
    $capabilityCatalog = Get-ModelCapabilitiesCatalog (Join-Path $RepoRoot "config\model-capabilities.json")
    $capabilities = $capabilityCatalog.models
    $aliasConfig = Read-ModelConfig (Join-Path $RepoRoot "config\model-ranking-aliases.json") 2
    $aliases = $aliasConfig.aliases
    if ($aliases -isnot [System.Collections.IDictionary]) { throw "Invalid benchmark aliases." }
    foreach ($id in $aliases.Keys) {
        foreach ($source in $aliases[$id].Keys) {
            if ($source -notin @("artificialAnalysis", "liveBench") -or
                $aliases[$id][$source] -isnot [System.Collections.IDictionary]) {
                throw "Invalid variant mapping: $id.$source"
            }
            foreach ($effort in $aliases[$id][$source].Keys) {
                if ($effort -notin @("none","minimal","low","medium","high","xhigh","max") -or $aliases[$id][$source][$effort] -isnot [string] -or
                    [string]::IsNullOrWhiteSpace($aliases[$id][$source][$effort])) {
                    throw "Invalid variant identity: $id.$source.$effort"
                }
            }
        }
    }
    $profilesPath = Join-Path $RepoRoot "task-profiles.json"
    $profiles = @(Get-Content -LiteralPath $profilesPath -Raw | ConvertFrom-Json)
    $metricsByProfile = @{}
    foreach ($profile in $profiles) {
        if (-not $policy.profileRequirements.Contains($profile.key) -or [string]::IsNullOrWhiteSpace($profile.model)) {
            throw "Invalid task profile: $($profile.key)"
        }
        $metrics = @(Get-ProfileAdvisoryMetrics $profile.key)
        foreach ($metric in $metrics) {
            if (-not $policy.evidenceMetrics.Contains($metric)) {
                throw "Missing advisory evidence metric '$metric' for profile '$($profile.key)'."
            }
        }
        $metricsByProfile[$profile.key] = $metrics
    }
    $useDiscoverySnapshot=$null -eq $Availability
    if ($RequireFreshDiscovery -and -not $useDiscoverySnapshot) {
        throw "Fresh discovery enforcement requires the committed local discovery snapshot, not injected availability."
    }
    if ($useDiscoverySnapshot -and $null -ne $RuntimeCatalog) {
        throw "Injected runtime metadata requires an explicit Availability object; normal reviews consume the local discovery snapshot."
    }
    if (-not $useDiscoverySnapshot -and $null -eq $RuntimeCatalog) {
        $RuntimeCatalog=@{status="not_requested";authenticated=$false;models=@();message="Caller supplied discovery without runtime metadata."}
    }
    $pricingAliasConfig = Read-ModelConfig (Join-Path $RepoRoot "config\model-pricing-aliases.json") 1
    $pricingFetch = & $FetchPricing $script:GitHubPricingUrl
    $snapshotPath = Join-Path $RepoRoot "data\model-ranking-snapshot.json"
    $previous = @{}
    if (Test-Path -LiteralPath $snapshotPath) {
        $previous = ConvertFrom-JsonAsHashtableCompat (Get-Content -LiteralPath $snapshotPath -Raw)
    }
    if ($null -eq $Sources) {
        $componentSlugs = @(foreach ($id in $aliases.Keys) {
            $mapping = Get-ObjectMemberValue $aliases[$id] "artificialAnalysis"
            if ($mapping -is [System.Collections.IDictionary]) { foreach ($slug in $mapping.Values) { $slug } }
        })
        $Sources = @{
            artificialAnalysis = Get-ArtificialAnalysisIntelligenceIndexData
            artificialAnalysisCodingAgents = Get-ArtificialAnalysisCodingAgentIndexData
            artificialAnalysisComponents = Get-AAComponentData -ModelSlugs $componentSlugs
            artificialAnalysisTaskCosts = Get-AATaskCostData
            liveBench = Get-LiveBenchData
        }
    }
    # Fetch timestamps are later than the run's start time.
    if (-not $PSBoundParameters.ContainsKey("NowUtc")) { $NowUtc = [datetime]::UtcNow }
    $resolvedSources = @{}
    $sourceDiagnostics = [System.Collections.Generic.List[string]]::new()
    foreach ($source in @("artificialAnalysis", "artificialAnalysisCodingAgents", "artificialAnalysisComponents", "liveBench", "artificialAnalysisTaskCosts")) {
        $current = $Sources[$source]
        if ((Get-ObjectMemberValue $current "status") -eq "ok") {
            $resolvedSources[$source] = $current
            continue
        }
        $sourceDiagnostics.Add("${source}: $((Get-ObjectMemberValue $current 'message'))")
        $cached = Get-ObjectMemberValue (Get-ObjectMemberValue $previous "sources") $source
        if ($null -ne $cached -and (Get-ObjectMemberValue $cached "status") -in @("ok", "cached")) {
            $cached = ConvertTo-CanonicalModelData $cached
            $cached.status = "cached"
            if ($source -eq "liveBench" -and (Get-ObjectMemberValue $previous "schemaVersion") -lt 4) {
                $cached["datasetVersion"] = Get-ObjectMemberValue $cached "sourceDate"
                $cached["sourceDate"] = $null
                $cached["categoryCompletenessUnknown"] = $true
            }
            $resolvedSources[$source] = $cached
        } else {
            $resolvedSources[$source] = $current
        }
    }
    if($useDiscoverySnapshot){
        # Recheck after fetching: metadata can expire while public sources are loading.
        $discovery=Read-ModelDiscoverySnapshot -Path (Join-Path $RepoRoot "data\model-discovery-snapshot.json") `
            -MaxAgeDays $policy.consensusPolicy.discoveryFreshnessDays -NowUtc $NowUtc
        if ($RequireFreshDiscovery -and $discovery.status -ne "valid") {
            throw $discovery.message
        }
        $Availability=$discovery.availability
        $RuntimeCatalog=$discovery.runtime
    }
    $onboarding = Resolve-ModelOnboarding -Availability $Availability -RuntimeCatalog $RuntimeCatalog `
        -CapabilityCatalog $capabilityCatalog -AliasConfig $aliasConfig -PricingAliasConfig $pricingAliasConfig `
        -Sources $resolvedSources -PricingFetch $pricingFetch -Policy $policy -NowUtc $NowUtc
    $Availability = $onboarding.availability
    $models = @($Availability.models)
    $capabilities = $onboarding.capabilities.models
    $aliases = $onboarding.selectionAliases
    $pricingAliases = $onboarding.pricingAliases.aliases
    $pricing = Update-ModelPricingSnapshot -SnapshotPath (Join-Path $RepoRoot "data\model-pricing-snapshot.json") `
        -Aliases $pricingAliases -FetchText { param($url) $pricingFetch } -NowUtc $NowUtc
    $snapshot = [ordered]@{
        schemaVersion = 4
        generatedAtUtc = $NowUtc.ToUniversalTime().ToString("o")
        sources = $resolvedSources
    }
    $results = [System.Collections.Generic.List[object]]::new()
    foreach ($profile in $profiles) {
        $requirement = $policy.profileRequirements[$profile.key]
        $candidates = Get-ProfileModelConfigurations -Profile $profile -Models $models -Capabilities $capabilities -Policy $policy
        $currentConfiguration = New-ModelConfiguration -Model $profile.model -Effort $profile.effort -Context $profile.context -CapabilityRecord $capabilities[$profile.model]
        $verdictConfigurations = @(@($candidates.configurations) + @($currentConfiguration) | Sort-Object -Property model,effort,context -Unique)
        $verdicts = @(foreach ($configuration in $verdictConfigurations) {
            $model = $configuration.model
            $priceRecord = $pricing.snapshot.models[$model]
            if (-not $pricingAliases.Contains($model) -or
                (Get-ObjectMemberValue $priceRecord "name") -ne $pricingAliases[$model]) {
                $priceRecord = $null
            }
            $admissibilityOptions = @{
                ModelId = $model
                ProfileKey = $profile.key
                AvailabilityVerified = $Availability.verified
                AvailableModels = $models
                LifecycleRecord = (Get-ObjectMemberValue $Availability.lifecycleByModel $model)
                Denylist = $policy.denylist
                CapabilityRecord = $capabilities[$model]
                PricingRecord = $priceRecord
                ProfileRequirement = $requirement
                ProfileContextTier = $configuration.context
                ProfileEffort = $configuration.effort
                CapabilityFreshnessDays = $policy.consensusPolicy.capabilityFreshnessDays
                PricingFreshnessDays = $policy.consensusPolicy.pricingFreshnessDays
                NowUtc = $NowUtc
            }
            Get-ModelAdmissibilityVerdict @admissibilityOptions
        })
        $currentVerdict = @($verdicts | Where-Object {
            $_.modelId -eq $profile.model -and $_.effort -eq $currentConfiguration.effort -and $_.context -eq $currentConfiguration.context
        })[0]
        $allowedIds = @($candidates.configurations | ForEach-Object configurationId)
        $recommendationVerdicts = @(
            if ($currentConfiguration.configurationId -in $allowedIds) { $verdicts }
            else { $verdicts | Where-Object { $_ -ne $currentVerdict } }
        )
        $evidence = Get-ProfileBenchmarkEvidence -Profile $profile -Configurations $candidates.configurations -Sources $resolvedSources `
            -Aliases $aliases -Capabilities $capabilities -Policy $policy -Metrics $metricsByProfile[$profile.key] -NowUtc $NowUtc
        $recommendation = Get-ProfileRecommendation -Profile $profile -Evidence $evidence.records -Verdicts $recommendationVerdicts `
            -Policy $policy -Aliases $aliases -Sources $resolvedSources -NowUtc $NowUtc `
            -OnboardingProofs (Get-ObjectMemberValue $onboarding.aliases "onboardingProofs")
        $evidence.diagnostics = @($candidates.diagnostics) + @($evidence.diagnostics) + @($recommendation.diagnostics)
        $results.Add([pscustomobject]@{
            key = $profile.key
            currentConfiguration = $currentConfiguration
            currentVerdict = $currentVerdict
            recommendation = $recommendation
            evidence = $evidence
            verdicts = $verdicts
            requirement = $requirement
        })
    }
    $needsAttention=@(
        foreach($model in $onboarding.audit.models){
            if((Get-ObjectMemberValue $model "needsAttention") -eq $true){
                [pscustomobject]@{stage="Model onboarding";subject=$model.model;reason=($model.reasons -join "; ");
                    nextAction="Resolve missing runtime, capability or identity facts locally. Missing benchmark mappings lower confidence, not eligibility."}
            }
        }
        foreach($result in $results){
            if(-not $Availability.verified){
                [pscustomobject]@{stage="Model onboarding";subject=$result.key;reason=$Availability.source;
                    nextAction="Refresh discovery locally using your authenticated installed CLI, then review and commit/push the sanitized snapshot before rerunning Profile review."}
                continue
            }
            $incompleteCodes=@("capabilities_missing","capabilities_stale","vision_unknown","pricing_missing","pricing_stale","pricing_invalid")
            $incompleteAdmissibility=@(foreach($verdict in $result.verdicts){
                if($verdict.reasonCodes.Count -and -not @($verdict.reasonCodes | Where-Object {$_ -notin $incompleteCodes}).Count){
                    "$($verdict.modelId)/$($verdict.effort)/$($verdict.context): $($verdict.reasonCodes -join ', ')"
                }
            })
            if($incompleteAdmissibility.Count){
                [pscustomobject]@{stage="Model admissibility";subject=$result.key;reason=($incompleteAdmissibility -join "; ");
                    nextAction="Refresh authenticated runtime capabilities and current pricing. Explicit denials, unsupported configurations and hard budget exclusions remain excluded."}
            }
            if (-not $result.currentVerdict.admissible) {
                [pscustomobject]@{stage="Current default";subject=$result.key;reason=($result.currentVerdict.reasonCodes -join "; ");
                    nextAction="Review the recommendation and explicitly replace the default if it is no longer usable. This report never changes launch settings."}
            }
        }
    )
    $reportOptions = @{
        Results = @($results)
        Pricing = $pricing
        Sources = $resolvedSources
        SourceDiagnostics = @($sourceDiagnostics)
        Availability = $Availability
        NowUtc = $NowUtc
        Onboarding = $onboarding.audit
        NeedsAttention = $needsAttention
    }
    $lines = Get-AdvisoryTaskProfileReport @reportOptions
    foreach ($catalog in @(
        @{path="config\model-capabilities.json";before=$capabilityCatalog;after=$onboarding.capabilities},
        @{path="config\model-ranking-aliases.json";before=$aliasConfig;after=$onboarding.aliases},
        @{path="config\model-pricing-aliases.json";before=$pricingAliasConfig;after=$onboarding.pricingAliases}
    )) {
        if ((Get-ModelDataFingerprint $catalog.before) -ne (Get-ModelDataFingerprint $catalog.after)) {
            Write-ModelJsonAtomic -SnapshotPath (Join-Path $RepoRoot $catalog.path) -SnapshotObject $catalog.after
        }
    }
    Write-ModelJsonAtomic -SnapshotPath (Join-Path $RepoRoot "data\model-onboarding-snapshot.json") -SnapshotObject $onboarding.audit
    Write-ModelJsonAtomic -SnapshotPath $snapshotPath -SnapshotObject $snapshot
    $reportPath = Join-Path $RepoRoot "reports\task-profile-review.md"
    $reportDirectory = Split-Path $reportPath -Parent
    if (-not (Test-Path $reportDirectory)) { New-Item -ItemType Directory $reportDirectory -Force | Out-Null }
    Set-Content -LiteralPath $reportPath -Value ($lines -join "`n") -Encoding utf8
    if($needsAttention.Count){Write-Warning "Needs attention: $($needsAttention.Count) model/profile observations. See $reportPath for reasons and next actions."}
    Write-Host "Updated pricing, ranking snapshot and $reportPath"
    return [pscustomobject]@{
        results = @($results)
        pricing = $pricing
        snapshot = $snapshot
        onboarding = $onboarding.audit
        needsAttention = $needsAttention
    }
}

if ($MyInvocation.InvocationName -ne '.') { Invoke-TaskProfileReview -RequireFreshDiscovery:$RequireFreshDiscovery | Out-Null }
