Set-StrictMode -Version Latest
. (Join-Path $PSScriptRoot "model-data-common.ps1")

function ConvertTo-ModelSelectabilityEvidence {
    param($Model, $RuntimeCatalog)
    if (-not (Test-ObjectMember $Model "selectability")) { return $null }
    $inputRecord=Get-ObjectMemberValue $Model "selectability"
    $invalid=@{schemaVersion=1;state="unknown";reasonCode="selectability_evidence_invalid"}
    $state=Get-ObjectMemberValue $inputRecord "state"
    $source=Get-ObjectMemberValue $inputRecord "source"
    $observed=Get-ObjectMemberValue $inputRecord "observedAtUtc"
    $runtime=Get-ObjectMemberValue $inputRecord "runtimeVersion"
    $sdk=Get-ObjectMemberValue $inputRecord "sdkVersion"
    $selection=Get-ObjectMemberValue $inputRecord "selectionId"
    $provider=Get-ObjectMemberValue $inputRecord "providerId"
    $reason=Get-ObjectMemberValue $inputRecord "reasonCode"
    $schema=Get-ObjectMemberValue $inputRecord "schemaVersion"
    $catalogDate=Get-ObjectMemberValue $RuntimeCatalog "fetchedAtUtc"
    $unknownReasons=@("diagnostic_not_requested","diagnostic_unsupported","diagnostic_failed","diagnostic_malformed",
        "diagnostic_missing_availability","model_provider_identity_unresolved","guarded_session_unsupported",
        "guarded_session_contract_unverified","selectability_evidence_invalid")
    if (($schema -isnot [int] -and $schema -isnot [long]) -or $schema -ne 1 -or
        $state -isnot [string] -or $state -cnotin @("selectable","unavailable","unknown") -or
        $source -cne "copilot-sdk session.providers.models.diagnose" -or
        $selection -isnot [string] -or $selection -cne (Get-ObjectMemberValue $Model "id") -or
        $runtime -isnot [string] -or $runtime -notmatch '^\d+\.\d+\.\d+$' -or
        $runtime -cne (Get-ObjectMemberValue $RuntimeCatalog "runtimeVersion") -or
        $sdk -isnot [string] -or $sdk -notmatch '^\d+\.\d+\.\d+$' -or
        $sdk -cne (Get-ObjectMemberValue $RuntimeCatalog "sdkVersion") -or
        -not (Test-ModelDataFresh $catalogDate ([int]::MaxValue)) -or
        -not (Test-ModelDataFresh $observed ([int]::MaxValue) ([datetime]$catalogDate))) { return $invalid }
    $providerValid=$provider -is [string] -and $provider -cmatch '^[a-z0-9][a-z0-9._-]{0,199}$'
    if (($state -ne "unknown" -and -not $providerValid) -or
        ($null -ne $provider -and -not $providerValid) -or
        ($state -eq "selectable" -and $reason -cne "diagnostic_available") -or
        ($state -eq "unavailable" -and $reason -cne "diagnostic_unavailable") -or
        ($state -eq "unknown" -and ($reason -isnot [string] -or $reason -cnotin $unknownReasons))) { return $invalid }
    $clean=@{schemaVersion=1;state=$state;selectionId=$selection;source=$source;observedAtUtc=$observed;
        runtimeVersion=$runtime;sdkVersion=$sdk;reasonCode=$reason}
    if ($providerValid) { $clean.providerId=$provider }
    return $clean
}

function Get-RuntimeModelSelectability {
    param($Model, $RuntimeCatalog, [int]$MaxAgeDays, [datetime]$NowUtc=[datetime]::UtcNow)
    $evidence=ConvertTo-ModelSelectabilityEvidence $Model $RuntimeCatalog
    $fresh=$null -ne $evidence -and (Test-ModelDataFresh (Get-ObjectMemberValue $evidence "observedAtUtc") $MaxAgeDays $NowUtc)
    $policy=Get-ObjectMemberValue $Model "policyState"
    if ($policy -eq "disabled") {
        return @{state="unavailable";source="runtime policy";reasonCode="policy_disabled";evidence=$evidence}
    }
    if ($fresh -and $evidence.state -eq "unavailable") {
        return @{state="unavailable";source=$evidence.source;reasonCode=$evidence.reasonCode;evidence=$evidence}
    }
    if ($policy -eq "enabled") {
        return @{state="selectable";source="runtime policy";reasonCode="policy_enabled";evidence=$evidence}
    }
    if ($fresh -and $evidence.state -eq "selectable") {
        return @{state="selectable";source=$evidence.source;reasonCode=$evidence.reasonCode;evidence=$evidence}
    }
    $reason=if ($null -eq $evidence) { "diagnostic_not_requested" }
        elseif ($evidence.state -ne "unknown" -and -not $fresh) { "selectability_evidence_stale" }
        else { $evidence.reasonCode }
    return @{state="unknown";source="recorded runtime metadata";reasonCode=$reason;evidence=$evidence}
}
