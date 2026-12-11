param([switch]$VerifySelectability)

Set-StrictMode -Version Latest
$ErrorActionPreference="Stop"
. (Join-Path $PSScriptRoot "model-onboarding.ps1")
. (Join-Path $PSScriptRoot "model-availability.ps1")
. (Join-Path $PSScriptRoot "model-policy-config.ps1")
. (Join-Path $PSScriptRoot "model-discovery-snapshot.ps1")

function Invoke-DiscoveryNpm {
    param([string]$Root,[string[]]$Arguments)
    Push-Location -LiteralPath $Root
    try {
        $output=@(& npm @Arguments 2>&1)
        if($LASTEXITCODE -ne 0){throw "SDK package operation failed: $($output -join "`n")"}
        return ($output -join "`n")
    } finally { Pop-Location }
}

function Get-DiscoverySdkState {
    param([string]$Root)
    $records=@{}
    foreach($entry in @(
        @{key="manifest";path="package.json"},
        @{key="lock";path="package-lock.json"},
        @{key="installed";path="node_modules\@microsoft\copilot-sdk\package.json"}
    )){
        $path=Join-Path $Root $entry.path
        $records[$entry.key]=if(Test-Path -LiteralPath $path){ConvertFrom-JsonAsHashtableCompat (Get-Content -LiteralPath $path -Raw)}else{$null}
    }
    $declared=Get-ObjectMemberValue (Get-ObjectMemberValue $records.manifest "dependencies") "@microsoft/copilot-sdk"
    if($declared -isnot [string]){throw "The official successor SDK must be declared in package.json before refresh."}
    $packages=Get-ObjectMemberValue $records.lock "packages"
    $lockRoot=if($packages -is [Collections.IDictionary] -and $packages.Contains("")){$packages[""]}else{$null}
    return @{
        declared=$declared
        lockRoot=(Get-ObjectMemberValue (Get-ObjectMemberValue $lockRoot "dependencies") "@microsoft/copilot-sdk")
        locked=(Get-ObjectMemberValue (Get-ObjectMemberValue $packages "node_modules/@microsoft/copilot-sdk") "version")
        installed=(Get-ObjectMemberValue $records.installed "version")
    }
}

function Update-DiscoverySdk {
    param([string]$Root,[scriptblock]$RegistryProbe,[scriptblock]$PackageCommand)
    $latest=& $RegistryProbe $Root
    if($latest -isnot [string] -or $latest -notmatch '^(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)$'){
        throw "SDK stable-release lookup did not return a stable version; previews are not installed."
    }
    $state=Get-DiscoverySdkState $Root
    $current=@($state.Keys | Where-Object {$state[$_] -cne $latest}).Count -eq 0
    $arguments=@("install","--ignore-scripts","--engine-strict","--no-audit","--no-fund")
    if($current){$arguments+="--dry-run"}
    else{$arguments+=@("--save-exact","@microsoft/copilot-sdk@$latest")}
    & $PackageCommand $Root $arguments | Out-Null
    $state=Get-DiscoverySdkState $Root
    if(@($state.Keys | Where-Object {$state[$_] -cne $latest}).Count){throw "SDK dependency records and installation are not synchronized after package maintenance."}
    Write-Host "SDK $latest $(if($current){'already current; Node/dependency compatibility verified without reinstalling.'}else{'updated; dependency changes remain visible even if discovery later fails and are not rolled back.'})"
}

function Update-LocalModelDiscovery {
    param(
        [string]$RepoRoot=(Split-Path $PSScriptRoot -Parent),
        [switch]$VerifySelectability,
        [scriptblock]$RuntimeProbe={param($CliPath,$Verify) Get-RuntimeModelCatalog -CliPath $CliPath -VerifySelectability:$Verify},
        [scriptblock]$HelpProbe={param($CliPath) Get-ModelAvailability -CliPath $CliPath},
        [scriptblock]$LifecycleProbe={Get-ModelLifecycleData},
        [datetime]$NowUtc=[datetime]::UtcNow,
        [scriptblock]$SdkRegistryProbe={param($Root)
            ConvertFrom-JsonAsHashtableCompat (Invoke-DiscoveryNpm $Root @("view","@microsoft/copilot-sdk@latest","version","--json","--loglevel=error"))
        },
        [scriptblock]$SdkPackageCommand={param($Root,$Arguments) Invoke-DiscoveryNpm $Root $Arguments}
    )
    $policy=Get-ModelPolicyConfig (Join-Path $RepoRoot "config\model-policy.json")
    try { Update-DiscoverySdk $RepoRoot $SdkRegistryProbe $SdkPackageCommand }
    catch { throw "SDK maintenance failed; discovery was not published and the previous snapshot was not overwritten. Dependency changes, if any, were not rolled back. $($_.Exception.Message)" }
    $cliPath=Get-LocalCopilotRuntimePath
    $runtime=& $RuntimeProbe $cliPath ([bool]$VerifySelectability)
    foreach($warning in @(Get-ObjectMemberValue $runtime "metadataWarnings" | Where-Object {$_ -is [string]})){Write-Warning $warning}
    if((Get-ObjectMemberValue $runtime "status") -ne "ok" -or (Get-ObjectMemberValue $runtime "authenticated") -ne $true){
        throw "Runtime metadata preflight failed; discovery was not published and the previous snapshot was not overwritten. $((Get-ObjectMemberValue $runtime 'message'))"
    }
    $help=& $HelpProbe $cliPath
    $lifecycle=& $LifecycleProbe
    if((Get-ObjectMemberValue $lifecycle "status") -ne "ok"){
        throw "Official retirement discovery failed; previous snapshot was not overwritten. $((Get-ObjectMemberValue $lifecycle 'message'))"
    }
    if(-not $PSBoundParameters.ContainsKey("NowUtc")){$NowUtc=[datetime]::UtcNow}
    $snapshot=New-ModelDiscoverySnapshot -Availability $help -RuntimeCatalog $runtime -LifecycleCatalog $lifecycle
    $check=Resolve-ModelDiscoverySnapshot -Snapshot $snapshot -MaxAgeDays $policy.consensusPolicy.discoveryFreshnessDays -NowUtc $NowUtc
    if($check.status -ne "valid"){
        throw "Local discovery failed; previous snapshot was not overwritten. Authenticate your local CLI with your own account and retry. $($check.message) $((Get-ObjectMemberValue $runtime 'message'))"
    }
    $path=Join-Path $RepoRoot "data\model-discovery-snapshot.json"
    # Hashtable key order varies per process, so persist a canonical (sorted) form to keep refresh diffs limited to real changes.
    Write-ModelJsonAtomic -SnapshotPath $path -SnapshotObject (ConvertTo-CanonicalModelData $snapshot)
    Write-Host "Refreshed sanitized model metadata: $path"
    Write-Host "SDK $((Get-ObjectMemberValue $runtime 'sdkVersion')); selected CLI $((Get-ObjectMemberValue $runtime 'runtimeVersion'))."
    Write-Host "Observed locally at $($snapshot.observedAtUtc); valid for $($policy.consensusPolicy.discoveryFreshnessDays) days. Review and commit/push this metadata before running the remote review Action. Credentials were not exported."
    return $snapshot
}

if($MyInvocation.InvocationName -ne '.'){Update-LocalModelDiscovery -VerifySelectability:$VerifySelectability | Out-Null}
