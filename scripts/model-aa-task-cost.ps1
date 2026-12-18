Set-StrictMode -Version Latest
. (Join-Path $PSScriptRoot "model-data-common.ps1")

$script:AATaskCostUrl = "https://artificialanalysis.ai/en/evaluations/artificial-analysis-intelligence-index"

function Get-AATaskCostData {
    param([scriptblock]$FetchText = { param($url) Invoke-TextFetch -Url $url })

    $fetch = & $FetchText $script:AATaskCostUrl
    $result = [ordered]@{
        status = "error"; sourceUrl = $script:AATaskCostUrl; fetchedAtUtc = [datetime]::UtcNow.ToString("o")
        datasetVersion = $null; models = @{}; diagnostics = @(); message = $null
    }
    if ($fetch.status -ne "ok") {
        $result.message = "AA task cost fetch failed: $($fetch.error)"
        return $result
    }
    try {
        $text = Get-PageJsonPayload $fetch.content
        $versionPattern = 'Artificial Analysis Intelligence Index v\d+\.\d+(?:\.\d+)?\b(?!\.\d)'
        $versions = @([regex]::Matches($text, $versionPattern) | ForEach-Object Value | Sort-Object -Unique)
        $tables = [regex]::Matches($text, '"initialModels"\s*:\s*\[')
        if ($versions.Count -ne 1 -or $tables.Count -ne 1) { throw "Expected one versioned AA Intelligence Index chart." }
        $table = $tables[0]
        $rows = ConvertFrom-JsonAsHashtableCompat (Get-StructuredJsonText $text ($table.Index + $table.Length - 1))
        $conflicts = @{}
        foreach ($row in $rows) {
            $slug = Get-ObjectMemberValue $row "slug"
            $release = Get-ObjectMemberValue (Get-ObjectMemberValue $row "release") "slug"
            $effort = Get-ObjectMemberValue (Get-ObjectMemberValue $row "effort") "slug"
            $name = [string](Get-ObjectMemberValue $row "name")
            if ($slug -isnot [string] -or $slug -cnotmatch '^[a-z0-9][a-z0-9.-]*$' -or
                $release -isnot [string] -or $release -cnotmatch '^[a-z0-9][a-z0-9.-]*$' -or
                $effort -cnotin @("none","minimal","low","medium","high","xhigh","max") -or
                -not $name -or $name -match '\bfallback\b|\bensemble\b|\s\+\s' -or
                ($name -match '\((none|minimal|low|medium|high|xhigh|max)\)' -and $Matches[1] -ne $effort)) { continue }
            $cost = Get-ObjectMemberValue (Get-ObjectMemberValue (Get-ObjectMemberValue $row "costPerTask") "cost") "total"
            if (-not (Test-ModelScore $cost 0 ([double]::MaxValue))) { continue }
            $observation = @{effort=$effort;releaseId=$release;usdPerTask=[double]$cost}
            if ($result.models.ContainsKey($slug) -and
                (Get-ModelDataFingerprint $result.models[$slug]) -ne (Get-ModelDataFingerprint $observation)) {
                $conflicts[$slug] = $true
            }
            $result.models[$slug] = $observation
        }
        foreach ($slug in $conflicts.Keys) { $result.models.Remove($slug) }
        if (-not $result.models.Count) { throw "The AA chart supplied no unambiguous task costs." }
        $result.diagnostics = @($conflicts.Keys | Sort-Object | ForEach-Object { "${_}: conflicting AA task costs" })
        $result.status = "ok"
        $result.datasetVersion = $versions[0]
        return $result
    } catch {
        $result.models = @{}
        $result.message = "AA task cost chart could not be read: $($_.Exception.Message)"
        return $result
    }
}

function Get-ConfigurationAATaskCost {
    param($Configuration, $Source, [hashtable]$Aliases, $ComponentIdentities,
        [int]$MaxAgeDays, [datetime]$NowUtc, $OnboardingProofs,
        [System.Collections.Generic.List[string]]$Diagnostics)

    if ($Configuration.context -ne "default" -or (Get-ObjectMemberValue $Source "status") -notin @("ok", "cached") -or
        [string]::IsNullOrWhiteSpace([string](Get-ObjectMemberValue $Source "datasetVersion")) -or
        -not (Test-ModelDataFresh (Get-ObjectMemberValue $Source "fetchedAtUtc") $MaxAgeDays $NowUtc)) { return $null }
    $mapping = Get-ObjectMemberValue (Get-ObjectMemberValue $Aliases $Configuration.modelId) "artificialAnalysis"
    $alias = Get-ObjectMemberValue $mapping $Configuration.effort
    if (-not $alias) { return $null }
    $uses = @(foreach ($model in $Aliases.Keys) {
        $mapped = Get-ObjectMemberValue $Aliases[$model] "artificialAnalysis"
        if ($mapped -is [System.Collections.IDictionary]) { $mapped.Values | Where-Object { $_ -eq $alias } }
    })
    if ($uses.Count -ne 1) { return $null }
    $row = Get-ObjectMemberValue (Get-ObjectMemberValue $Source "models") $alias
    if ($null -eq $row) { return $null }
    $release = Get-ObjectMemberValue $row "releaseId"
    $effort = $Configuration.effort
    $proof = Get-ObjectMemberValue $OnboardingProofs "$($Configuration.modelId)/artificialAnalysis/$effort"
    $identity = Get-ObjectMemberValue $ComponentIdentities $alias
    if (-not $release -or (Get-ObjectMemberValue $row "effort") -cne $effort -or
        ($null -eq $proof -and $null -eq $identity) -or
        ($null -ne $proof -and ((Get-ObjectMemberValue $proof "alias") -cne $alias -or
            (Get-ObjectMemberValue $proof "releaseId") -cne $release -or (Get-ObjectMemberValue $proof "effort") -cne $effort)) -or
        ($null -ne $identity -and ((Get-ObjectMemberValue $identity "status") -ne "verified" -or
            (Get-ObjectMemberValue $identity "releaseId") -cne $release -or (Get-ObjectMemberValue $identity "effort") -cne $effort))) {
        if ($null -ne $Diagnostics) {
            $Diagnostics.Add("$($Configuration.modelId)/${effort}: AA task cost '$alias' has an unverified or conflicting release/effort identity")
        }
        return $null
    }
    $cost = Get-ObjectMemberValue $row "usdPerTask"
    if (-not (Test-ModelScore $cost 0 ([double]::MaxValue)) -or $cost -ge [double][decimal]::MaxValue) {
        if ($null -ne $Diagnostics) { $Diagnostics.Add("${alias}: invalid AA task cost") }
        return $null
    }
    return ConvertTo-ModelDecimal $cost
}
