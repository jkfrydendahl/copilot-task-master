Set-StrictMode -Version Latest
. (Join-Path $PSScriptRoot "model-data-common.ps1")

function Test-ModelReleaseDate {
    param($Value, [datetime]$NowUtc = [datetime]::UtcNow)
    $date = [datetime]::MinValue
    return $Value -is [string] -and
        [datetime]::TryParseExact($Value, "yyyy-MM-dd", [cultureinfo]::InvariantCulture,
            [System.Globalization.DateTimeStyles]::None, [ref]$date) -and $date.Date -le $NowUtc.Date
}

function Get-ModelReleaseEvidence {
    param([string]$Model, $Source, $Aliases, [int]$StaleAfterDays, [datetime]$NowUtc = [datetime]::UtcNow)
    $result = @{status="missing";date=$null;releaseId=$null;sourceUrl=$null}
    if ((Get-ObjectMemberValue $Source "status") -notin @("ok","cached") -or
        -not (Test-ModelDataFresh (Get-ObjectMemberValue $Source "fetchedAtUtc") $StaleAfterDays $NowUtc)) {
        $result.status = "source_unavailable_or_stale"
        return $result
    }
    $mapping = Get-ObjectMemberValue (Get-ObjectMemberValue $Aliases $Model) "artificialAnalysis"
    if ($mapping -isnot [System.Collections.IDictionary]) { return $result }
    $releases = Get-ObjectMemberValue $Source "releases"
    $records = @()
    foreach ($effort in $mapping.Keys) {
        $alias = [string]$mapping[$effort]
        if ([string]::IsNullOrWhiteSpace($alias)) { continue }
        foreach ($other in $Aliases.Keys) {
            if ($other -eq $Model) { continue }
            $otherMapping = Get-ObjectMemberValue $Aliases[$other] "artificialAnalysis"
            if ($otherMapping -is [System.Collections.IDictionary] -and $alias -in $otherMapping.Values) {
                $result.status = "alias_ambiguous"
                return $result
            }
        }
        foreach ($record in @(Get-ObjectMemberValue $releases $alias)) {
            if ($null -eq $record) { continue }
            $date = Get-ObjectMemberValue $record "date"
            $releaseId = Get-ObjectMemberValue $record "releaseId"
            $publishedEffort = Get-ObjectMemberValue $record "effort"
            if (-not (Test-ModelReleaseDate $date $NowUtc) -or
                $releaseId -isnot [string] -or $releaseId -notmatch '^[a-z0-9][a-z0-9.-]*$' -or
                ($null -ne $publishedEffort -and $publishedEffort -ne $effort) -or
                (Get-ObjectMemberValue $record "blocked") -eq $true) {
                $result.status = "invalid_or_ambiguous"
                return $result
            }
            $records += @{date=$date;releaseId=$releaseId;alias=$alias}
        }
    }
    if (-not $records.Count) { return $result }
    if (@($records.date | Sort-Object -Unique).Count -ne 1 -or
        @($records.releaseId | Sort-Object -Unique).Count -ne 1) {
        $result.status = "conflicting"
        return $result
    }
    $result.status = "verified"
    $result.date = $records[0].date
    $result.releaseId = $records[0].releaseId
    $alias = @($records.alias | Sort-Object -Unique)[0]
    $result.sourceUrl = "https://artificialanalysis.ai/models/$alias"
    return $result
}
