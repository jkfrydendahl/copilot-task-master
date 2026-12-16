Set-StrictMode -Version Latest
$ErrorActionPreference="Stop"
. (Join-Path $PSScriptRoot "model-policy-config.ps1")
. (Join-Path $PSScriptRoot "model-availability.ps1")
. (Join-Path $PSScriptRoot "model-admissibility.ps1")
$repo=Split-Path $PSScriptRoot -Parent
$script:Failed=0
function Assert-True($Condition,$Message) { if (-not $Condition) { throw $Message } }
function Run-Test($Name,[scriptblock]$Action) {
    try { &$Action; Write-Host "PASS: $Name" } catch { $script:Failed++; Write-Host "FAIL: $Name -- $_" }
}
Run-Test "All profiles enforce the approved fixed hard budgets" {
    $p=Get-ModelPolicyConfig (Join-Path $repo "config\model-policy.json")
    $hard=@($p.profileRequirements.Keys | Where-Object {$p.profileRequirements[$_].costSensitive})
    Assert-True ($hard.Count -eq 9) "Budget modes"
    $ceilings=@{
        quick=@(2,10);mechanical=@(2,10);triage=@(2,10);orchestrator=@(3,15)
        "default-development"=@(4,20);"visual-ui"=@(5,25);review=@(5,30)
        "agentic-implementation"=@(10,50);"deep-reasoning"=@(20,75)
    }
    foreach ($key in $ceilings.Keys) {
        $req=$p.profileRequirements[$key]
        Assert-True ($req.inputCeilingPerMillion -eq $ceilings[$key][0] -and $req.outputCeilingPerMillion -eq $ceilings[$key][1]) "Wrong approved ceiling: $key"
        foreach ($field in @("inputPerMillion","outputPerMillion")) {
            $tier=@{inputPerMillion=$ceilings[$key][0];outputPerMillion=$ceilings[$key][1]}
            foreach ($excess in @(0,0.000001)) {
                $price=@{verifiedAtUtc="2026-09-09";tiers=@{default=$tier}}
                $cap=@{asOf="2026-09-09";vision=$true;supportedContexts=@("default");supportedEfforts=@("low")}
                $v=Get-ModelAdmissibilityVerdict -ModelId one -ProfileKey $key -AvailabilityVerified $true -AvailableModels @("one") `
                    -CapabilityRecord $cap -PricingRecord $price -ProfileRequirement $req -ProfileContextTier default -ProfileEffort low -NowUtc ([datetime]"2026-09-09Z")
                Assert-True ($v.admissible -eq ($excess -eq 0)) "Hard ceiling boundary failed: $key $field"
                $tier[$field]+=0.000001
            }
        }
    }
}
Run-Test "Deep admits premium long-context pricing without relaxing Orchestrator's budget" {
    $p=Get-ModelPolicyConfig (Join-Path $repo "config\model-policy.json")
    $price=@{verifiedAtUtc="2026-09-09";tiers=@{
        default=@{inputPerMillion=10;outputPerMillion=50}
        long_context=@{inputPerMillion=20;outputPerMillion=75}
    }}
    $cap=@{asOf="2026-09-09";supportedContexts=@("default","long_context");supportedEfforts=@("max")}
    $options=@{
        ModelId="premium";AvailabilityVerified=$true;AvailableModels=@("premium")
        CapabilityRecord=$cap;PricingRecord=$price;ProfileEffort="max";NowUtc=[datetime]"2026-09-09Z"
    }
    $deep=Get-ModelAdmissibilityVerdict @options -ProfileKey deep-reasoning `
        -ProfileRequirement $p.profileRequirements["deep-reasoning"] -ProfileContextTier long_context
    Assert-True ($deep.admissible -and $deep.pricing.tier -eq "long_context") "Approved premium long-context pricing was excluded from Deep"
    $orchestrator=Get-ModelAdmissibilityVerdict @options -ProfileKey orchestrator `
        -ProfileRequirement $p.profileRequirements.orchestrator -ProfileContextTier default
    Assert-True (-not $orchestrator.admissible -and
        $orchestrator.reasonCodes -contains "pricing_input_exceeds_ceiling" -and
        $orchestrator.reasonCodes -contains "pricing_output_exceeds_ceiling") "Deep's premium allowance leaked into Orchestrator"
}
Run-Test "Legacy schema and malformed current capabilities fail loudly" {
    $path = Join-Path ([IO.Path]::GetTempPath()) "$([guid]::NewGuid().ToString('N')).json"
    try {
        foreach ($mutate in @(
            { param($c) $c.schemaVersion = 1 },
            { param($c) $c.models["claude-sonnet-5"].vision = "true" },
            { param($c) $c.models["claude-sonnet-5"].Remove("supportedContexts") },
            { param($c) $c.models["claude-sonnet-5"].pricing = @{default=@{inputPerMillion=1}} }
        )) {
            $catalog = Get-ModelCapabilitiesCatalog (Join-Path $repo "config\model-capabilities.json")
            & $mutate $catalog
            $catalog | ConvertTo-Json -Depth 15 | Set-Content -LiteralPath $path
            $threw = $false
            try { Get-ModelCapabilitiesCatalog $path | Out-Null } catch { $threw = $true }
            Assert-True $threw "Invalid capabilities accepted"
        }
    } finally {
        if (Test-Path -LiteralPath $path) { Remove-Item -LiteralPath $path }
    }
}
Run-Test "Capabilities contain no prices and preserve launcher effort semantics" {
    $c=(Get-ModelCapabilitiesCatalog (Join-Path $repo "config\model-capabilities.json")).models
    Assert-True ($c["claude-haiku-4.5"].effortMode -eq "unsupported") "Haiku effort"
    Assert-True ($c.ContainsKey("gpt-6-astra") -and $c.ContainsKey("grok-4.6")) "New models omitted"
    foreach ($r in $c.Values) {
        Assert-True (-not $r.ContainsKey("pricing")) "Prices still embedded"
        if ($r.vision) {Assert-True ([bool]$r.visionSource) "Vision guessed"}
    }
}
Run-Test "Live policy rejects invalid freshness, budgets, evidence ranges and effort bounds" {
    $path=Join-Path ([System.IO.Path]::GetTempPath()) "$([guid]::NewGuid().ToString('N')).json"
    try {
        foreach ($mutate in @(
            {param($p) $p.consensusPolicy.Remove("discoveryFreshnessDays")},
            {param($p) $p.consensusPolicy.discoveryFreshnessDays=0.5},
            {param($p) $p.profileRequirements.quick.inputCeilingPerMillion=-1},
            {param($p) $p.profileRequirements.Remove("review")},
            {param($p) $p.Remove("profileRequirements")},
            {param($p) $p.consensusPolicy.pricingFreshnessDays=0},
            {param($p) $p.evidenceMetrics["liveBench.coding"].source="unknown"},
            {param($p) $p.evidenceMetrics["liveBench.coding"].max=0},
            {param($p) $p.profileRequirements.review.costSensitive=$false},
            {param($p) $p.profileRequirements.review.Remove("allowedEfforts")},
            {param($p) $p.profileRequirements.review.allowedEfforts=@()},
            {param($p) $p.profileRequirements.review.allowedEfforts="high"},
            {param($p) $p.profileRequirements.review.allowedEfforts=@("high","high")},
            {param($p) $p.profileRequirements.review.allowedEfforts=@("high","typo")}
        )) {
            $p=Get-ModelPolicyConfig (Join-Path $repo "config\model-policy.json")
            &$mutate $p
            $p | ConvertTo-Json -Depth 15 | Set-Content -LiteralPath $path
            $threw=$false
            try { Get-ModelPolicyConfig $path | Out-Null } catch { $threw=$true; Assert-True ($_ -notmatch "schemaVersion") "Only schema was tested" }
            Assert-True $threw "Accepted invalid live policy"
        }
    } finally { if (Test-Path -LiteralPath $path) { Remove-Item -LiteralPath $path } }
}
Run-Test "Verified CLI discovery and unverified fallback remain distinct" {
    $v=Get-ModelAvailability -CliProbe {@("gpt-6-astra","grok-4.6")} -GhProbe {@()} -Denylist @("grok-4.6")
    Assert-True ($v.verified -and $v.models.Count -eq 1) "Discovery filtering"
    $f=Get-ModelAvailability -CliProbe {@()} -GhProbe {@()} -FallbackModels @("one")
    Assert-True (-not $f.verified -and $f.models[0] -eq "one") "Fallback verified"
}
Run-Test "CLI model-id parsing covers current provider families" {
    $models=Get-ModelsFromHelpText 'Allowed values: "gpt-6-astra", "grok-4.6", "gemini-3.8-flash", "mai-code-1.1-flash", "claude-sonnet-5"'
    Assert-True ($models -contains "gpt-6-astra" -and $models -contains "grok-4.6") "Model discovery parser"
}
Run-Test "All capability, availability and denylist gates report independently" {
    $now=[datetime]"2026-09-08Z"
    $req=@{inputCeilingPerMillion=2;outputCeilingPerMillion=10;requiresVision=$true;requiresCliAgent=$true;costSensitive=$true}
    $cap=@{asOf="2026-01-01";vision=$null;supportedContexts=@("default");supportedEfforts=@("low")}
    $price=@{verifiedAtUtc="2026-01-01";tiers=@{default=@{inputPerMillion=5;outputPerMillion=30}}}
    $v=Get-ModelAdmissibilityVerdict -ModelId "one" -ProfileKey "quick" -AvailabilityVerified $false -AvailableModels @() -Denylist @("one") `
        -CapabilityRecord $cap -PricingRecord $price -ProfileRequirement $req -ProfileContextTier "long_context" -ProfileEffort "high" -NowUtc $now
    foreach($reason in @("denylisted","not_available","unverified_availability_freezes_promotion","cli_agent_incompatible","capabilities_stale","vision_unknown","context_unsupported","effort_unsupported","pricing_stale","pricing_input_exceeds_ceiling","pricing_output_exceeds_ceiling")) {
        Assert-True ($v.reasonCodes -contains $reason) "Missing gate $reason"
    }
}
Run-Test "Removing the explicit exclusion preserves availability requirements" {
    $policy=Get-ModelPolicyConfig (Join-Path $repo "config\model-policy.json")
    $cap=@{asOf="2026-09-09";vision=$true;supportedContexts=@("default");supportedEfforts=@("low")}
    $price=@{verifiedAtUtc="2026-09-09";tiers=@{default=@{inputPerMillion=2;outputPerMillion=10}}}
    foreach ($availability in @(
        @{verified=$true;models=@("claude-fable-5");reason=$null},
        @{verified=$true;models=@();reason="not_available"},
        @{verified=$false;models=@("claude-fable-5");reason="unverified_availability_freezes_promotion"}
    )) {
        $verdict=Get-ModelAdmissibilityVerdict -ModelId "claude-fable-5" -ProfileKey "quick" `
            -Denylist $policy.denylist -AvailabilityVerified $availability.verified -AvailableModels $availability.models `
            -CapabilityRecord $cap -PricingRecord $price -ProfileRequirement $policy.profileRequirements.quick `
            -ProfileContextTier "default" -ProfileEffort "low" -NowUtc ([datetime]"2026-09-09Z")
        Assert-True ($verdict.admissible -eq ($null -eq $availability.reason)) "Availability admission changed unexpectedly"
        if ($null -ne $availability.reason) {
            Assert-True ($verdict.reasonCodes -contains $availability.reason) "Missing availability gate: $($availability.reason)"
        }
    }
}
Run-Test "Published and runtime-verified vision admit the configured Visual/UI variant" {
    $policy = Get-ModelPolicyConfig (Join-Path $repo "config\model-policy.json")
    foreach($observation in @(
        @{asOf="2026-09-09Z";source="https://artificialanalysis.ai/models/gpt-5-6-sol-medium"},
        @{asOf="2026-09-23T08:34:24.561Z";source="copilot-sdk models.list; authenticated runtime fixture"}
    )){
        $cap = @{
            asOf=$observation.asOf;capabilitySource=$observation.source
            vision=$true;visionSource=$observation.source
            supportedContexts=@("default");supportedEfforts=@("medium")
        }
        $price = @{verifiedAtUtc="2026-09-24Z";tiers=@{default=@{inputPerMillion=4;outputPerMillion=20}}}
        $verdict = Get-ModelAdmissibilityVerdict -ModelId "gpt-5.6-sol" -ProfileKey "visual-ui" `
            -AvailabilityVerified $true -AvailableModels @("gpt-5.6-sol") -CapabilityRecord $cap -PricingRecord $price `
            -ProfileRequirement $policy.profileRequirements["visual-ui"] -ProfileContextTier "default" -ProfileEffort "medium" `
            -NowUtc ([datetime]"2026-09-24Z")
        Assert-True ($verdict.admissible -and $verdict.warningCodes.Count -eq 0) "Verified vision or approved Visual/UI budget rejected Sol: $($observation.source)"
    }
}
Run-Test "Configuration candidates use supported efforts without role-specific restrictions" {
    . (Join-Path $PSScriptRoot "model-configuration.ps1")
    $p=Get-ModelPolicyConfig (Join-Path $repo "config\model-policy.json")
    $profile=@{key="agentic-implementation";model="one";effort="high";context="default"}
    $caps=@{
        one=@{supportedEfforts=@("low","high")}
        two=@{supportedEfforts=@("medium","high","xhigh","max")}
        native=@{effortMode="unsupported";supportedEfforts=@()}
    }
    $result=Get-ProfileModelConfigurations -Profile $profile -Models @("one","two","native","unknown") -Capabilities $caps -Policy $p
    Assert-True ($result.configurations.Count -eq 7) "Supported efforts omitted or unsupported efforts invented"
    Assert-True ((@($result.configurations | Where-Object model -eq "one" | ForEach-Object effort) -join ",") -eq "low,high") "Model-specific effort support was not preserved"
    Assert-True (($result.configurations | Where-Object model -eq "native").effort -eq "none") "No-effort model invented a flag"
    Assert-True ($result.diagnostics -match "unknown.*capabilities_missing") "Missing capability diagnostic"
    Assert-True (@($result.configurations.configurationId | Select-Object -Unique).Count -eq 7) "Configuration identity collision"
    $profile.key="review"
    $review=Get-ProfileModelConfigurations -Profile $profile -Models @("one","two","native") -Capabilities $caps -Policy $p
    Assert-True ($review.configurations.Count -eq 7 -and @($review.configurations | Where-Object effort -eq "max").Count -eq 1) "Review still restricts supported efforts"
    $caps.all=@{effortMode="supported";supportedEfforts=@("none","minimal","low","medium","high","xhigh","max")}
    foreach ($key in $p.profileRequirements.Keys) {
        $profile.key=$key
        $range=$p.profileRequirements[$key].allowedEfforts
        $expanded=Get-ProfileModelConfigurations -Profile $profile -Models @("all","native") -Capabilities $caps -Policy $p
        Assert-True ($expanded.configurations.Count -eq $range.Count+1) "Incorrect candidate count: $key"
        Assert-True (@($expanded.configurations | Where-Object {$_.effort -ne "none" -and $_.effort -notin $range}).Count -eq 0) "Unauthorized effort: $key"
        $controlledNone=@($expanded.configurations | Where-Object { $_.model -eq "all" -and $_.effort -eq "none" })
        Assert-True ($controlledNone.Count -eq 1) "Explicit supported none setting omitted: $key"
    }
    $p.profileRequirements.review.allowedEfforts=@("high")
    $profile.key="review"
    $bounded=Get-ProfileModelConfigurations -Profile $profile -Models @("one","two","native") -Capabilities $caps -Policy $p
    Assert-True ($bounded.configurations.Count -eq 3 -and @($bounded.configurations | Where-Object effort -notin @("high","none")).Count -eq 0) "Explicit bounded policy compatibility lost"
    $empty=Get-ProfileModelConfigurations -Profile $profile -Models @() -Capabilities $caps -Policy $p
    Assert-True ($empty.configurations.Count -eq 0) "Empty model list became a candidate"
}
Run-Test "Configuration identity includes effort and context but not source metadata" {
    . (Join-Path $PSScriptRoot "model-configuration.ps1")
    $high=New-ModelConfiguration -Model one -Effort high -Context default
    $xhigh=New-ModelConfiguration -Model one -Effort xhigh -Context default
    $long=New-ModelConfiguration -Model one -Effort high -Context long_context
    Assert-True ($high.configurationId -ne $xhigh.configurationId -and $high.configurationId -ne $long.configurationId) "Configuration identities merged"
    $repeat=New-ModelConfiguration -Model one -Effort high -Context default
    Assert-True ($repeat.configurationId -eq $high.configurationId) "Unstable identity"
}
if ($script:Failed) { exit 1 }
