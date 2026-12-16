Set-StrictMode -Version Latest
. (Join-Path $PSScriptRoot "model-data-common.ps1")

function Get-AgentJsonArrayText {
    param([string]$Text, [int]$Start)
    Get-StructuredJsonText $Text $Start
}

function Test-AgentScore {
    param($Value)
    return ($Value -is [int] -or $Value -is [long] -or $Value -is [double] -or $Value -is [decimal]) -and
        [double]::IsFinite([double]$Value) -and $Value -ge 0 -and $Value -le 1
}

function ConvertFrom-AgentPageData {
    param([AllowEmptyString()][string]$Html)
    $diagnostics = [System.Collections.Generic.List[string]]::new()
    $models = @{}
    $seen = @{}
    $suite = $null
    try {
        $text = Get-PageJsonPayload $Html
        foreach ($match in [regex]::Matches($text, '"(?:rows|benchmarkRows)"\s*:\s*\[')) {
            $start = $match.Index + $match.Length - 1
            $rows = @(ConvertFrom-JsonAsHashtableCompat (Get-AgentJsonArrayText $text $start))
            foreach ($row in $rows) {
                if (-not (Test-ObjectMember $row "agentName") -and -not (Test-ObjectMember $row "hostModelSlug") -and
                    -not (Test-ObjectMember $row "indexScore")) { continue }
                $id = Get-ObjectMemberValue $row "id"
                if ($id -isnot [string] -or [string]::IsNullOrWhiteSpace($id)) {
                    $diagnostics.Add("agent_record: variant_id_missing")
                    continue
                }
                $display = Get-ObjectMemberValue $row "display"
                $hostModelSlug = Get-ObjectMemberValue $row "hostModelSlug"
                $count = Get-ObjectMemberValue $row "indexComponentCount"
                $evaluations = @(Get-ObjectMemberValue $row "evals")
                $componentFacts = @(foreach ($evaluation in $evaluations) {
                    @{
                        name=(Get-ObjectMemberValue $evaluation "datasetIndexName")
                        reference=(Get-ObjectMemberValue $evaluation "refDatasetName")
                        weight=(Get-ObjectMemberValue $evaluation "weight")
                        score=(Get-ObjectMemberValue (Get-ObjectMemberValue $evaluation "mean") "reward")
                    }
                })
                $fingerprint = Get-ModelDataFingerprint @{
                    publishedModel=(Get-ObjectMemberValue $display "model")
                    provider=(Get-ObjectMemberValue $row "provider")
                    harness=(Get-ObjectMemberValue $row "agentName")
                    label=(Get-ObjectMemberValue $row "displayLabel")
                    hostModelSlug=$hostModelSlug;versions=(Get-ObjectMemberValue $row "versions")
                    isUnavailable=(Get-ObjectMemberValue $row "isUnavailable")
                    indexComponentCount=$count;evalCount=(Get-ObjectMemberValue $row "evalCount")
                    indexScore=(Get-ObjectMemberValue $row "indexScore")
                    components=@($componentFacts | Sort-Object name,reference)
                }
                if ($seen.ContainsKey($id)) {
                    if ($seen[$id] -ne $fingerprint) { throw [FormatException]::new("Conflicting agent variant '$id'.") }
                    continue
                }
                $seen[$id] = $fingerprint
                $required = @(
                    (Get-ObjectMemberValue $display "model"), (Get-ObjectMemberValue $row "provider"),
                    (Get-ObjectMemberValue $row "agentName"),
                    (Get-ObjectMemberValue $row "displayLabel")
                )
                if (@($required | Where-Object { $_ -isnot [string] -or [string]::IsNullOrWhiteSpace($_) }).Count -or
                    ($null -ne $hostModelSlug -and ($hostModelSlug -isnot [string] -or [string]::IsNullOrWhiteSpace($hostModelSlug)))) {
                    $diagnostics.Add("${id}: identity_metadata_missing")
                    continue
                }
                if ((Get-ObjectMemberValue $row "isUnavailable") -isnot [bool] -or $row.isUnavailable) {
                    $diagnostics.Add("${id}: variant_unavailable_or_unknown")
                    continue
                }
                if (($count -isnot [int] -and $count -isnot [long]) -or $count -le 0 -or
                    (Get-ObjectMemberValue $row "evalCount") -ne $count -or $evaluations.Count -ne $count -or
                    -not (Test-AgentScore (Get-ObjectMemberValue $row "indexScore"))) {
                    $diagnostics.Add("${id}: index_coverage_or_score_invalid")
                    continue
                }
                $components = @($componentFacts | Where-Object {
                    $_.name -is [string] -and -not [string]::IsNullOrWhiteSpace($_.name) -and
                    $_.reference -is [string] -and -not [string]::IsNullOrWhiteSpace($_.reference) -and
                    (Test-AgentScore $_.weight) -and $_.weight -gt 0 -and (Test-AgentScore $_.score)
                })
                if ($components.Count -ne $count -or @($components.name | Select-Object -Unique).Count -ne $count -or
                    [math]::Abs(($components.weight | Measure-Object -Sum).Sum - 1) -gt 0.000001) {
                    $diagnostics.Add("${id}: component_coverage_invalid")
                    continue
                }
                $components = @($components | Sort-Object { $_.name })
                $suiteIdentity = @(foreach ($component in $components) {
                    @{name=$component.name;reference=$component.reference;weight=$component.weight}
                })
                $suiteFingerprint = Get-ModelDataFingerprint $suiteIdentity
                if ($null -ne $suite -and $suite -ne $suiteFingerprint) {
                    throw [FormatException]::new("Agent rows contain incompatible benchmark suites.")
                }
                $suite = $suiteFingerprint
                $models[$id] = @{
                    identitySchemaVersion=1;variantId=$id;label=$row.displayLabel;name=$row.displayLabel
                    publishedModel=$display.model;provider=$row.provider;hostModelSlug=$hostModelSlug
                    harness=$row.agentName;versions=(Get-ObjectMemberValue $row "versions")
                    components=$components;suiteFingerprint=$suiteFingerprint;codingAgentIndex=[double]$row.indexScore
                }
            }
        }
    } catch [System.ArgumentException] {
        return @{status="unavailable";message="Invalid agent JSON: $($_.Exception.Message)";models=@{};sourceDate=$null;diagnostics=@($diagnostics)}
    } catch [System.FormatException] {
        return @{status="unavailable";message=$_.Exception.Message;models=@{};sourceDate=$null;diagnostics=@($diagnostics)}
    }
    return @{
        status=$(if ($models.Count) { "ok" } else { "unavailable" })
        message=$(if ($models.Count) { "Parsed structured coding-agent variants." } else { "No complete structured coding-agent records found." })
        models=$models;sourceDate=$null;diagnostics=@($diagnostics)
    }
}
