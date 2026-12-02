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
. (Join-Path $PSScriptRoot "model-profile-selection.ps1")
. (Join-Path $PSScriptRoot "model-selection-policy.ps1")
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
        [switch]$ForceImmediateApply = ([string]$env:FORCE_BENCHMARK_CONSENSUS -match '^(?i:true|1)$'),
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
    foreach ($profile in $profiles) {
        if (-not $policy.profileRequirements.Contains($profile.key) -or [string]::IsNullOrWhiteSpace($profile.model)) {
            throw "Invalid task profile: $($profile.key)"
        }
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
            liveBench = Get-LiveBenchData
        }
    }
    # Fetch timestamps are later than the run's start time.
    if (-not $PSBoundParameters.ContainsKey("NowUtc")) { $NowUtc = [datetime]::UtcNow }
    $resolvedSources = @{}
    $sourceDiagnostics = [System.Collections.Generic.List[string]]::new()
    foreach ($source in @("artificialAnalysis", "artificialAnalysisCodingAgents", "artificialAnalysisComponents", "liveBench")) {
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
        consensus = @{ profiles = @{} }
    }
    $results = [System.Collections.Generic.List[object]]::new()
    $changed = $false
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
        $evidenceConfigurations = $verdictConfigurations
        $evidence = Get-ProfileBenchmarkEvidence -Profile $profile -Configurations $evidenceConfigurations -Sources $resolvedSources `
            -Aliases $aliases -Capabilities $capabilities -Policy $policy -NowUtc $NowUtc
        $evidence.diagnostics = @($candidates.diagnostics) + @($evidence.diagnostics)
        $selection = Get-ProfileSelection -Profile $profile -Evidence $evidence.records -Verdicts $verdicts -Policy $policy -Aliases $aliases `
            -Usage (Get-ObjectMemberValue $evidence "usage")
        $evidence.diagnostics += @($selection.roleDiagnostics)
        $oldProfiles = Get-ObjectMemberValue (Get-ObjectMemberValue $previous "consensus") "profiles"
        $oldState = Get-ObjectMemberValue $oldProfiles $profile.key
        $resolved = Resolve-ProfileSelectionState -CurrentModel $profile.model -Selection $selection `
            -State $oldState -ForceImmediateApply:$ForceImmediateApply -NowUtc $NowUtc
        $currentVerdict = @($verdicts | Where-Object {
            $_.modelId -eq $profile.model -and $_.effort -eq $currentConfiguration.effort -and $_.context -eq $currentConfiguration.context
        })[0]
        if (-not $resolved.applied -and @($currentVerdict.reasonCodes | Where-Object {$_ -in @("pricing_input_exceeds_ceiling","pricing_output_exceeds_ceiling")}).Count) {
            $resolved.status = "over_budget_retention; $($resolved.status)"
        }
        if (-not $Availability.verified) { $resolved.status = "retained_unverified_availability" }
        if (-not $resolved.applied -and $currentVerdict.reasonCodes -contains "model_retired") {
            throw [InvalidOperationException]::new("No admissible retirement replacement for profile '$($profile.key)'. A successful review cannot retain retired model '$($profile.model)'.")
        }
        $fallback = Get-PreferredModelForProfilePolicy -ProfileKey $profile.key -ValidModels $models `
            -Policy $policy -AdmissibleModels @($verdicts | Where-Object admissible | ForEach-Object modelId | Sort-Object -Unique)
        $qualification=Get-ObjectMemberValue $selection "qualification"
        $finalRoleQualification="not_configured"
        if($null -ne $qualification -and $qualification.enabled){
            $finalChecks=@($qualification.candidates | Where-Object {
                $_.model -eq $resolved.finalConfiguration.model -and $_.effort -eq $resolved.finalConfiguration.effort -and $_.context -eq $resolved.finalConfiguration.context
            })
            $finalRoleQualification=if($finalChecks.Count -ne 1){"not_certified"}
                elseif($finalChecks[0].qualified){if($qualification.fresh){"qualified"}else{"incomplete"}}
                elseif(@($finalChecks[0].checks | Where-Object status -in @("insufficient_comparison_evidence","exact_configuration_evidence_missing")).Count){"incomplete"}
                else{"not_qualified"}
        }
        $results.Add([pscustomobject]@{
            key = $profile.key
            currentModel = $profile.model
            finalModel = $resolved.finalModel
            currentConfiguration = $currentConfiguration
            finalConfiguration = $resolved.finalConfiguration
            effort = $profile.effort
            context = $profile.context
            selection = $selection
            resolution = $resolved
            evidence = $evidence
            verdicts = $verdicts
            requirement = $requirement
            fallback = $fallback
            finalRoleQualification = $finalRoleQualification
        })
        if ($resolved.applied) {
            $profile.model = $resolved.finalConfiguration.model
            if ($resolved.finalConfiguration.effort -ne "none") { $profile.effort = $resolved.finalConfiguration.effort }
            $profile.context = $resolved.finalConfiguration.context
            $changed = $true
        }
        $snapshot.consensus.profiles[$profile.key] = $resolved.state
    }
    $needsAttention=@(
        foreach($model in $onboarding.audit.models){
            if((Get-ObjectMemberValue $model "needsAttention") -eq $true){
                [pscustomobject]@{stage="Model onboarding";subject=$model.model;reason=($model.reasons -join "; ");
                    nextAction="Refresh locally and resolve missing runtime/policy, capability or exact identity evidence. Omitted native policy remains unknown until an authoritative selectability contract is available; no diagnostic identity is guessed."}
            }
        }
        foreach($result in $results){
            if(-not $Availability.verified){
                [pscustomobject]@{stage="Model onboarding";subject=$result.key;reason=$Availability.source;
                    nextAction="Refresh discovery locally using your authenticated installed CLI, then review and commit/push the sanitized snapshot before rerunning Profile review. Force cannot bypass unverified availability."}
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
                    nextAction="Refresh authenticated runtime capabilities and current pricing to resolve the listed missing, unknown or stale facts, then rerun Profile review. Explicit denials, unsupported configurations and hard budget exclusions remain excluded; force cannot bypass eligibility."}
            }
            $q=Get-ObjectMemberValue $result.selection "qualification"
            if($null -eq $q -or -not $q.enabled -or -not @($result.verdicts | Where-Object admissible).Count){continue}
            $missing=@($q.candidates | ForEach-Object {$_.checks} |
                Where-Object status -in @("insufficient_comparison_evidence","exact_configuration_evidence_missing") |
                ForEach-Object {"$($_.dimension): $($_.status)"} | Sort-Object -Unique)
            $missing+=@(foreach($dimension in $q.dimensions){
                if($dimension.pool.Count -and ($dimension.pool[0].cached -or [string]::IsNullOrWhiteSpace([string]$dimension.pool[0].sourceVersion))){
                    "$($dimension.key): cached_or_unversioned_evidence"
                }
            })
            if($missing.Count){
                [pscustomobject]@{stage="Role qualification";subject=$result.key;reason=($missing -join "; ");
                    nextAction="Obtain fresh, configuration-matched evidence for the listed dimensions and enough distinct eligible models, then rerun Profile review. Retention does not certify the incumbent; force cannot bypass these checks."}
            }
        }
    )
    $reportOptions = @{
        Results = @($results)
        Pricing = $pricing
        Sources = $resolvedSources
        SourceDiagnostics = @($sourceDiagnostics)
        Policy = $policy
        Availability = $Availability
        NowUtc = $NowUtc
        Forced = [bool]$ForceImmediateApply
        Onboarding = $onboarding.audit
        NeedsAttention = $needsAttention
    }
    $lines = Get-TaskProfileReviewReport @reportOptions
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
    if ($changed) { Write-ModelJsonAtomic -SnapshotPath $profilesPath -SnapshotObject $profiles }
    $reportPath = Join-Path $RepoRoot "reports\task-profile-review.md"
    $reportDirectory = Split-Path $reportPath -Parent
    if (-not (Test-Path $reportDirectory)) { New-Item -ItemType Directory $reportDirectory -Force | Out-Null }
    Set-Content -LiteralPath $reportPath -Value ($lines -join "`n") -Encoding utf8
    if($needsAttention.Count){Write-Warning "Needs attention: $($needsAttention.Count) incomplete model/profile assessments. See $reportPath for blocking stages, reasons and next actions; retention is not certification."}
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
