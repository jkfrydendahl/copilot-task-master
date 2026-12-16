Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "model-aa-components.ps1")
. (Join-Path $PSScriptRoot "model-release-data.ps1")

function Assert-True($Condition, $Message) { if (-not $Condition) { throw $Message } }
function New-ReleaseRow($Model, $Date, $Effort = "low") {
    @{slug="$Model-$Effort";name=$Model;releaseDate=$Date;release=@{slug=$Model};effort=@{slug=$Effort};lcr=0.8}
}
function Get-ReleaseFixture($Rows) {
    $json = @{models=@($Rows)} | ConvertTo-Json -Depth 10 -Compress
    $html = '<script>self.__next_f.push([1,' + (ConvertTo-Json -InputObject $json -Compress) + '])</script>'
    $source = Get-AAComponentData -ModelSlugs @("one-low") -FetchText { param($url) @{status="ok";content=$html} }
    $source.fetchedAtUtc = "2026-09-23Z"
    return $source
}

$now = [datetime]"2026-09-23Z"
$aliases = @{one=@{artificialAnalysis=@{low="one-low";high="one-high"}}}
$row = New-ReleaseRow one "2026-09-01"
$dateOnly = New-ReleaseRow two "2026-08-01"
$dateOnly.Remove("lcr")
$source = Get-ReleaseFixture @($row,$dateOnly)
Assert-True ($source.models.Count -eq 1 -and $source.releases.Count -eq 2 -and $null -eq $source.sourceDate) `
    "Release metadata inflated score coverage or became benchmark publication"
$release = Get-ModelReleaseEvidence one $source $aliases 45 $now
Assert-True ($release.status -eq "verified" -and $release.date -eq "2026-09-01" -and
    $release.sourceUrl -eq "https://artificialanalysis.ai/models/one-low") "Release provenance missing"

$alternate = New-ReleaseRow one "2026-09-01" high
$source = Get-ReleaseFixture @($row,$alternate)
Assert-True ((Get-ModelReleaseEvidence one $source $aliases 45 $now).status -eq "verified") "Exact variant aliases did not reconcile"
$source.releases["one-high"][0].releaseId = "another-model"
Assert-True ((Get-ModelReleaseEvidence one $source $aliases 45 $now).status -eq "conflicting") "Conflicting release identity verified"
$source.releases["one-high"][0].effort = "max"
Assert-True ((Get-ModelReleaseEvidence one $source $aliases 45 $now).status -eq "invalid_or_ambiguous") "Effort mismatch verified"
$source.releases["one-high"][0].effort = "high"
$source.releases["one-high"][0].releaseId = "one"
$ambiguous = $aliases.Clone()
$ambiguous.other = @{artificialAnalysis=@{low="one-low"}}
Assert-True ((Get-ModelReleaseEvidence one $source $ambiguous 45 $now).status -eq "alias_ambiguous") "Alias reuse verified"
foreach ($invalidDate in @($null,"not-a-date","9999-12-31","2026-02-30")) {
    $invalidRow = New-ReleaseRow one $invalidDate
    $invalidSource = Get-ReleaseFixture @($invalidRow)
    Assert-True ((Get-ModelReleaseEvidence one $invalidSource $aliases 45 $now).status -ne "verified" -and
        $invalidSource.models.ContainsKey("one-low")) "Bad release date was verified or discarded a usable score"
}

$row.releaseDate = "2026-08-01"
$changedDate = Get-ReleaseFixture @($row,$dateOnly)
$expected = Get-ReleaseFixture @((New-ReleaseRow one "2026-09-01"),$dateOnly)
Assert-True ($changedDate.sourceVersion -eq $expected.sourceVersion -and $changedDate.metricVersions.lcr -eq $expected.metricVersions.lcr) `
    "Release update changed the score observation"
$changedDate.status = "cached"
Assert-True ((Get-ModelReleaseEvidence one $changedDate $aliases 45 $now).status -eq "verified") "Fresh cached release was rejected"
$changedDate.fetchedAtUtc = $now.AddDays(-45).AddSeconds(-1)
Assert-True ((Get-ModelReleaseEvidence one $changedDate $aliases 45 $now).status -eq "source_unavailable_or_stale") `
    "Expired cached release was accepted"
Write-Host "PASS: Release metadata preserves exact identity and does not affect benchmark observations"
