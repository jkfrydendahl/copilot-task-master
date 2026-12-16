Set-StrictMode -Version Latest
. (Join-Path $PSScriptRoot "model-data-common.ps1")

function Get-MetricEvidencePool {
    param([string[]]$Routes, $Definitions, [AllowEmptyCollection()][object[]]$Eligible, [long]$MinimumModels)
    $diagnostics = [System.Collections.Generic.List[string]]::new()
    foreach ($cached in @($false, $true)) {
        for ($index = 0; $index -lt $Routes.Count; $index++) {
            $key = $Routes[$index]
            $definition = $Definitions[$key]
            $pool = @($Eligible | Where-Object {
                $_.source -eq $definition.source -and $_.metric -eq $definition.metric -and $_.cached -eq $cached -and
                (Test-ModelScore $_.score $definition.min $definition.max)
            })
            if (-not $pool.Count) { continue }
            $versions = @($pool | ForEach-Object {
                Get-ModelDataFingerprint @{version=$_.sourceVersion;identity=(Get-ObjectMemberValue $_ "metricIdentity")}
            } | Sort-Object -Unique)
            if ($versions.Count -gt 1) {
                $diagnostics.Add("${key}: incomparable_observations")
                continue
            }
            if (@($pool | Group-Object configurationId | Where-Object Count -gt 1).Count) {
                $diagnostics.Add("${key}: duplicate_configuration_evidence")
                continue
            }
            $modelCount = @($pool.model | Sort-Object -Unique).Count
            if ($modelCount -lt $MinimumModels) {
                $diagnostics.Add("${key}: insufficient_comparison_models ($modelCount/$MinimumModels)")
                continue
            }
            return [pscustomobject]@{pool=$pool;metricKey=$key;routeIndex=$index;diagnostics=@($diagnostics)}
        }
    }
    return [pscustomobject]@{pool=@();metricKey=$null;routeIndex=-1;diagnostics=@($diagnostics)}
}
