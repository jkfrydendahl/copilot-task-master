Set-StrictMode -Version Latest
. (Join-Path $PSScriptRoot "model-data-common.ps1")

function New-ModelConfiguration {
    param(
        [Parameter(Mandatory)][string]$Model,
        [Parameter(Mandatory)][string]$Effort,
        [Parameter(Mandatory)][string]$Context,
        $CapabilityRecord = $null
    )
    $effectiveEffort = if ((Get-ObjectMemberValue $CapabilityRecord "effortMode") -eq "unsupported") {
        "none"
    } else {
        $Effort
    }
    $identity = @{model=$Model;effort=$effectiveEffort;context=$Context}
    return [pscustomobject]@{
        model = $Model
        effort = $effectiveEffort
        context = $Context
        configurationId = Get-ModelDataFingerprint $identity
    }
}

function Get-ProfileModelConfigurations {
    param(
        [Parameter(Mandatory)]$Profile,
        [AllowEmptyCollection()][string[]]$Models,
        [hashtable]$Capabilities = @{},
        [Parameter(Mandatory)][hashtable]$Policy
    )
    $configurations = [System.Collections.Generic.List[object]]::new()
    $diagnostics = [System.Collections.Generic.List[string]]::new()
    $allowedEfforts = $Policy.profileRequirements[$Profile.key].allowedEfforts
    foreach ($model in @($Models | Sort-Object -Unique)) {
        $capability = $Capabilities[$model]
        $efforts = @($Profile.effort)
        if ((Get-ObjectMemberValue $capability "effortMode") -ne "unsupported") {
            if ($null -eq $capability) {
                $diagnostics.Add("${model}: configuration capabilities_missing")
                continue
            }
            $supported = @(Get-ObjectMemberValue $capability "supportedEfforts")
            $efforts = @($allowedEfforts | Where-Object { $supported -contains $_ })
            if (-not $efforts.Count) { $diagnostics.Add("${model}: no supported effort within the configured range") }
        }
        foreach ($effort in $efforts) {
            $configurations.Add((New-ModelConfiguration -Model $model -Effort $effort -Context $Profile.context -CapabilityRecord $capability))
        }
    }
    return [pscustomobject]@{configurations=@($configurations);diagnostics=@($diagnostics)}
}
