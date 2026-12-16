Set-StrictMode -Version Latest
. (Join-Path $PSScriptRoot "model-data-common.ps1")
$script:KnownTaskProfileKeys=@("orchestrator","quick","default-development","agentic-implementation","deep-reasoning","review","visual-ui","mechanical","triage")

function Read-ModelConfig {
    param([string]$Path, [int]$Version)
    $value=ConvertFrom-JsonAsHashtableCompat (Get-Content -LiteralPath $Path -Raw -ErrorAction Stop)
    if ($value -isnot [System.Collections.IDictionary] -or $value.schemaVersion -ne $Version) { throw "Invalid schemaVersion in $Path; expected $Version." }
    return $value
}

function Assert-ModelConfigNumber {
    param($Value,[string]$Field,[switch]$Positive)
    if (($Value -isnot [int] -and $Value -isnot [long] -and $Value -isnot [double] -and $Value -isnot [decimal]) -or
        -not [double]::IsFinite([double]$Value) -or $Value -lt 0 -or ($Positive -and $Value -le 0)) {
        throw "$Field must be a finite $(if ($Positive) {'positive'} else {'nonnegative'}) number."
    }
}

function Assert-ModelEvidencePolicy {
    param($Policy)
    foreach ($field in @("evidenceMetrics","consensusPolicy")) {
        if ($Policy[$field] -isnot [System.Collections.IDictionary]) { throw "Missing/invalid policy object: $field" }
    }
    $discoveryDays = $Policy.consensusPolicy["discoveryFreshnessDays"]
    if (($discoveryDays -isnot [int] -and $discoveryDays -isnot [long]) -or $discoveryDays -lt 1) {
        throw "consensusPolicy.discoveryFreshnessDays must be a positive integer."
    }
    foreach ($field in @("staleAfterDays","benchmarkMaxPublicationAgeDays")) {
        Assert-ModelConfigNumber $Policy.consensusPolicy[$field] "consensusPolicy.$field" -Positive
    }
    foreach ($id in $Policy.evidenceMetrics.Keys) {
        $metric = $Policy.evidenceMetrics[$id]
        if ($metric -isnot [System.Collections.IDictionary] -or
            $metric["source"] -notin @("artificialAnalysis","artificialAnalysisCodingAgents","artificialAnalysisComponents","liveBench") -or
            $id -cne "$($metric['source']).$($metric['metric'])") { throw "Invalid evidence metric '$id'." }
        Assert-ModelConfigNumber $metric["min"] "$id.min"
        Assert-ModelConfigNumber $metric["max"] "$id.max" -Positive
        if ($metric.min -ge $metric.max) { throw "Invalid score range for '$id'." }
        foreach ($field in @("label","scale","limitation")) {
            if ([string]::IsNullOrWhiteSpace([string]$metric[$field])) { throw "Missing $id.$field." }
        }
        if ($metric["lineage"] -isnot [array] -or -not $metric.lineage.Count) { throw "Missing lineage for '$id'." }
    }
}

function Get-ModelPolicyConfig {
    param([Parameter(Mandatory)][string]$PolicyPath)
    $p = Read-ModelConfig $PolicyPath 5
    Assert-ModelEvidencePolicy $p
    foreach ($field in @("capabilityFreshnessDays","pricingFreshnessDays")) {
        Assert-ModelConfigNumber $p.consensusPolicy[$field] "consensusPolicy.$field" -Positive
    }
    if ($p["denylist"] -isnot [array]) { throw "Policy denylist must be an array." }
    $requirements = $p["profileRequirements"]
    if ($requirements -isnot [System.Collections.IDictionary]) { throw "profileRequirements must be an object." }
    foreach ($key in $requirements.Keys) {
        if ($key -notin $script:KnownTaskProfileKeys) { throw "Unknown profile '$key' in profileRequirements." }
    }
    foreach ($key in $script:KnownTaskProfileKeys) {
        $req = $requirements[$key]
        if ($req -isnot [System.Collections.IDictionary]) { throw "Missing/invalid requirements for '$key'." }
        foreach ($field in @("inputCeilingPerMillion","outputCeilingPerMillion")) {
            Assert-ModelConfigNumber $req[$field] "$key.$field"
        }
        foreach ($field in @("requiresVision","requiresCliAgent","costSensitive")) {
            if ($req[$field] -isnot [bool]) { throw "$key.$field must be boolean." }
        }
        if (-not $req.costSensitive) { throw "A hard budget is required for $key." }
        $efforts = $req["allowedEfforts"]
        if ($efforts -isnot [array] -or -not $efforts.Count -or
            @($efforts | Where-Object { $_ -isnot [string] -or $_ -notin @("none","minimal","low","medium","high","xhigh","max") }).Count -or
            @($efforts | Select-Object -Unique).Count -ne $efforts.Count) {
            throw "Invalid allowedEfforts for '$key'; specify unique supported effort names."
        }
    }
    return $p
}

function Get-ModelCapabilitiesCatalog {
    param([Parameter(Mandatory)][string]$CatalogPath)
    $catalog=Read-ModelConfig $CatalogPath 2
    if ($catalog.models -isnot [System.Collections.IDictionary]) { throw "Capabilities models must be an object." }
    foreach ($id in $catalog.models.Keys) {
        $record=$catalog.models[$id]
        if ($record -isnot [System.Collections.IDictionary]) { throw "Invalid capability record: $id" }
        foreach ($field in @("asOf","capabilitySource","vision","supportedContexts","supportedEfforts")) {
            if (-not $record.Contains($field)) { throw "Missing capabilities $id.$field" }
        }
        if ($record.Contains("pricing") -or $record.Contains("pricingUnavailable")) { throw "Embedded capability pricing is no longer supported: $id" }
        if ($null -ne $record.vision -and $record.vision -isnot [bool]) { throw "Invalid vision flag for $id." }
        if ($record.vision -eq $true -and [string]::IsNullOrWhiteSpace($record.visionSource)) { throw "Missing vision provenance for $id." }
        foreach ($field in @("supportedContexts","supportedEfforts")) {
            if ($record[$field] -isnot [array]) { throw "$id.$field must be an array." }
        }
        if ($record.Contains("effortMode") -and $record.effortMode -notin @("supported","unsupported")) { throw "Invalid effortMode for $id" }
    }
    return $catalog
}
