Set-StrictMode -Version Latest
$ErrorActionPreference="Stop"
. (Join-Path $PSScriptRoot "review-task-profiles.ps1")
. (Join-Path $PSScriptRoot "refresh-model-catalog.ps1")
$script:Failed=0
$now=[datetime]"2026-09-23Z"
function Assert-True($Condition,$Message){if(-not $Condition){throw $Message}}
function Run-Test($Name,[scriptblock]$Action){
    try{& $Action;Write-Host "PASS: $Name"}catch{$script:Failed++;Write-Host "FAIL: $Name -- $_";Write-Host $_.ScriptStackTrace}
}
function New-OnboardingFixture {
    @{
        Availability=@{models=@("old");verified=$true;source="fixture help";lifecycle=@{
            status="ok";sourceUrl=$script:GitHubModelLifecycleUrl;fetchedAtUtc="2026-09-23Z"
            models=@{"Unrelated model"=@{retirementDate="2026-09-01";suggestedAlternative="Newer model";scope="all";exceptionNotes=@()}}
        }}
        RuntimeCatalog=@{status="ok";authenticated=$true;fetchedAtUtc="2026-09-23Z";runtimeVersion="fixture";models=@(
            @{id="future-1.0";name="Future 1.0";policyState="enabled";toolCalls=$true;vision=$true;reasoningEffort=$true;
                supportedReasoningEfforts=@("low","high");maxContextTokens=1000000}
        )}
        CapabilityCatalog=@{schemaVersion=2;models=@{old=@{asOf="2026-09-08";capabilitySource="fixture";vision=$null;supportedEfforts=@("low","high");supportedContexts=@("default")}}}
        AliasConfig=@{schemaVersion=2;aliases=@{old=@{artificialAnalysis=@{low="old-low";high="old-high"}}}}
        PricingAliasConfig=@{schemaVersion=1;aliases=@{old="Old"}}
        PricingFetch=@{status="ok";content='<table><tr><th>Model</th><th>Input</th><th>Output</th></tr><tr><td>Old</td><td>$1</td><td>$5</td></tr><tr><td>Future 1.0</td><td>$0.5</td><td>$2.5</td></tr></table>'}
        Sources=@{
            artificialAnalysis=@{status="ok";fetchedAtUtc="2026-09-23Z";models=@{"old-low"=@{intelligenceIndex=80};"future-1-0-low"=@{intelligenceIndex=82}}}
            artificialAnalysisComponents=@{status="ok";fetchedAtUtc="2026-09-23Z";models=@{};identities=@{
                "future-1-0-low"=@{status="verified";releaseId="future-1-0";effort="low"}
                "future-1-0"=@{status="verified";releaseId="future-1-0";effort="high"}
            }}
            liveBench=@{status="ok";fetchedAtUtc="2026-09-23Z";models=@{"future-1.0-high"=@{coding=80}}}
        }
        Policy=(Get-ModelPolicyConfig (Join-Path $PSScriptRoot "..\config\model-policy.json"))
        NowUtc=$now
    }
}
function Set-DiscoverySdkFixture($Root,[string]$Version="2.0.4"){
    $sdkPath=Join-Path $Root "node_modules\@microsoft\copilot-sdk"
    New-Item -ItemType Directory -Path $sdkPath -Force | Out-Null
    @{dependencies=@{"@microsoft/copilot-sdk"=$Version}} | ConvertTo-Json -Depth 10 | Set-Content (Join-Path $Root "package.json")
    @{packages=@{""=@{dependencies=@{"@microsoft/copilot-sdk"=$Version}};"node_modules/@microsoft/copilot-sdk"=@{version=$Version}}} |
        ConvertTo-Json -Depth 10 | Set-Content (Join-Path $Root "package-lock.json")
    @{version=$Version} | ConvertTo-Json | Set-Content (Join-Path $sdkPath "package.json")
}
function Remove-DiscoveryFixture($Root){
    foreach($file in @(Get-ChildItem -LiteralPath $Root -File -Recurse)){Remove-Item -LiteralPath $file.FullName}
    foreach($dir in @(Get-ChildItem -LiteralPath $Root -Directory -Recurse | Sort-Object {$_.FullName.Length} -Descending)){Remove-Item -LiteralPath $dir.FullName}
    Remove-Item -LiteralPath $Root
}
$fixtureSdkIo=@{
    SdkRegistryProbe={"2.0.4"}
    SdkPackageCommand={param($Root,$Arguments) Assert-True ($Arguments -contains "--dry-run") "Current SDK installation unexpectedly modified"}
}
Run-Test "Explicit refresh upgrades a stable SDK major and synchronizes dependency evidence" {
    $root=Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString("N"))
    New-Item -ItemType Directory (Join-Path $root "config") -Force | Out-Null
    try{
        Copy-Item (Join-Path $PSScriptRoot "..\config\model-policy.json") (Join-Path $root "config")
        Set-DiscoverySdkFixture $root "1.0.0"
        $f=New-OnboardingFixture
        $f.RuntimeCatalog.sdkVersion="3.0.0"
        $f.RuntimeCatalog.models[0].tokenPriceUnit="nano_aiu"
        $f.RuntimeCatalog.models[0].tokenPrices=@{inputPrice=50;outputPrice=100;maxPromptTokens=1000000}
        $install={param($Root,$Arguments)
            Assert-True ($Arguments -contains "@microsoft/copilot-sdk@3.0.0" -and $Arguments -contains "--engine-strict") "Stable major or engine validation missing"
            Set-DiscoverySdkFixture $Root "3.0.0"
        }
        Update-LocalModelDiscovery -RepoRoot $root -SdkRegistryProbe {"3.0.0"} -SdkPackageCommand $install `
            -RuntimeProbe {$f.RuntimeCatalog} -HelpProbe {$f.Availability} -LifecycleProbe {$f.Availability.lifecycle} -NowUtc $now | Out-Null
        $manifest=Get-Content (Join-Path $root "package.json") -Raw | ConvertFrom-Json
        Assert-True ($manifest.dependencies.'@microsoft/copilot-sdk' -eq "3.0.0" -and (Test-Path (Join-Path $root "data\model-discovery-snapshot.json"))) "Stable SDK and discovery were not published together"
        $saved=Get-Content (Join-Path $root "data\model-discovery-snapshot.json") -Raw | ConvertFrom-Json
        Assert-True ($saved.runtime.sdkVersion -eq "3.0.0" -and $saved.runtime.models[0].tokenPriceUnit -eq "nano_aiu" -and
            $saved.runtime.models[0].tokenPrices.inputPrice -eq 50) "Published metadata lost the actual SDK version or verified billing units"
    }finally{Remove-DiscoveryFixture $root}
}
Run-Test "SDK failures preserve discovery and later failures leave successful dependency updates visible" {
    foreach($case in @("preview","lookup","install","later")){
        $root=Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString("N"))
        New-Item -ItemType Directory (Join-Path $root "config") -Force | Out-Null
        try{
            Copy-Item (Join-Path $PSScriptRoot "..\config\model-policy.json") (Join-Path $root "config")
            Set-DiscoverySdkFixture $root "1.0.0"
            $f=New-OnboardingFixture
            $path=Join-Path $root "data\model-discovery-snapshot.json"
            Write-ModelJsonAtomic $path (New-ModelDiscoverySnapshot $f.Availability $f.RuntimeCatalog)
            $before=(Get-FileHash $path).Hash
            $calls=[Collections.Generic.List[string]]::new()
            $registry={
                if($case -eq "lookup"){throw "registry unavailable"}
                if($case -eq "preview"){return "3.0.0-preview.1"}
                return "3.0.0"
            }
            $installer={param($Root,$Arguments)
                $calls.Add("install")
                if($case -eq "install"){throw "Node engine incompatible"}
                Set-DiscoverySdkFixture $Root "3.0.0"
            }
            $message=$null
            try{
                Update-LocalModelDiscovery -RepoRoot $root -SdkRegistryProbe $registry -SdkPackageCommand $installer `
                    -RuntimeProbe {@{status="error";authenticated=$false;message="runtime unavailable"}} `
                    -HelpProbe {$f.Availability} -LifecycleProbe {$f.Availability.lifecycle} -NowUtc $now | Out-Null
            }catch{$message=$_.Exception.Message}
            Assert-True ($message -and $message.Contains("not published") -and (Get-FileHash $path).Hash -ceq $before) "$case failure replaced discovery or hid its failure"
            if($case -in @("preview","lookup")){Assert-True ($calls.Count -eq 0) "Invalid release information invoked installation"}
            if($case -eq "later"){
                $manifest=Get-Content (Join-Path $root "package.json") -Raw | ConvertFrom-Json
                Assert-True ($manifest.dependencies.'@microsoft/copilot-sdk' -eq "3.0.0") "Successful SDK update was silently rolled back"
            }
        }finally{Remove-DiscoveryFixture $root}
    }
}
Run-Test "Refresh repairs missing installed SDK metadata and lockfile drift" {
    foreach($case in @("missing","lock")){
        $root=Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString("N"))
        New-Item -ItemType Directory (Join-Path $root "config") -Force | Out-Null
        try{
            Copy-Item (Join-Path $PSScriptRoot "..\config\model-policy.json") (Join-Path $root "config")
            Set-DiscoverySdkFixture $root
            if($case -eq "missing"){Remove-Item -LiteralPath (Join-Path $root "node_modules\@microsoft\copilot-sdk\package.json")}
            else{Set-Content (Join-Path $root "package-lock.json") '{"packages":{}}'}
            $f=New-OnboardingFixture
            $installer={param($Root,$Arguments)
                Assert-True ($Arguments -contains "@microsoft/copilot-sdk@2.0.4" -and $Arguments -notcontains "--dry-run") "Dependency drift was mistaken for a current installation"
                Set-DiscoverySdkFixture $Root
            }
            Update-LocalModelDiscovery -RepoRoot $root -SdkRegistryProbe {"2.0.4"} -SdkPackageCommand $installer `
                -RuntimeProbe {$f.RuntimeCatalog} -HelpProbe {$f.Availability} -LifecycleProbe {$f.Availability.lifecycle} -NowUtc $now | Out-Null
            Assert-True (Test-Path (Join-Path $root "data\model-discovery-snapshot.json")) "Repaired SDK did not permit discovery"
        }finally{Remove-DiscoveryFixture $root}
    }
}
Run-Test "Runtime discovery prefers the installed CLI and honors explicit overrides" {
    $installed=@{Source="C:\Program Files\Copilot\copilot.exe"}
    Assert-True ((Get-LocalCopilotRuntimePath -ExplicitPath "" -InstalledCommand $installed) -ceq $installed.Source) "Installed CLI ignored"
    Assert-True ((Get-LocalCopilotRuntimePath -ExplicitPath "C:\Override\copilot.exe" -InstalledCommand $installed) -ceq "C:\Override\copilot.exe") "Explicit runtime override ignored"
    Assert-True ($null -eq (Get-LocalCopilotRuntimePath -ExplicitPath "" -InstalledCommand $null)) "Missing installation manufactured a runtime path"
}
Run-Test "Explicit refresh forwards diagnostic opt-in without changing catalog-only defaults" {
    $root=Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString("N"))
    New-Item -ItemType Directory (Join-Path $root "config") -Force | Out-Null
    try{
        Copy-Item (Join-Path $PSScriptRoot "..\config\model-policy.json") (Join-Path $root "config")
        Set-DiscoverySdkFixture $root
        $f=New-OnboardingFixture
        $observed=[Collections.Generic.List[bool]]::new()
        foreach($enabled in @($false,$true)){
            Update-LocalModelDiscovery -RepoRoot $root @fixtureSdkIo -VerifySelectability:$enabled `
                -RuntimeProbe {param($CliPath,$Verify) $observed.Add([bool]$Verify); $f.RuntimeCatalog} `
                -HelpProbe {$f.Availability} -LifecycleProbe {$f.Availability.lifecycle} -NowUtc $now | Out-Null
        }
        Assert-True ($observed.Count -eq 2 -and -not $observed[0] -and $observed[1]) "Diagnostic opt-in was dropped or enabled by default"
    }finally{Remove-DiscoveryFixture $root}
}
Run-Test "Refresh pins runtime and help to one selected CLI without cross-installation fallback" {
    $root=Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString("N"))
    New-Item -ItemType Directory (Join-Path $root "config") -Force | Out-Null
    $previousPath=$env:COPILOT_CLI_PATH
    try{
        Copy-Item (Join-Path $PSScriptRoot "..\config\model-policy.json") (Join-Path $root "config")
        Set-DiscoverySdkFixture $root
        $selected=Join-Path $root "selected-cli.ps1"
        $other=Join-Path $root "other-cli.ps1"
        Set-Content $other 'Write-Output ''"gpt-other-installation"''; exit 0'
        $ghCalls=[Collections.Generic.List[string]]::new()
        function gh {$ghCalls.Add("gh"); '"gpt-other-installation"'}
        $f=New-OnboardingFixture
        foreach($helpAvailable in @($true,$false)){
            Set-Content $selected $(if($helpAvailable){'Write-Output ''"gpt-selected-installation"''; exit 0'}else{'exit 1'})
            $env:COPILOT_CLI_PATH=$selected
            $snapshot=Update-LocalModelDiscovery -RepoRoot $root @fixtureSdkIo -RuntimeProbe {
                param($CliPath)
                Assert-True ($CliPath -ceq $selected) "Refresh did not pass the selected CLI to runtime discovery"
                $env:COPILOT_CLI_PATH=$other
                $f.RuntimeCatalog
            } -LifecycleProbe {$f.Availability.lifecycle} -NowUtc $now
            Assert-True ($snapshot.availability.verified -eq $helpAvailable) "Help availability was verified through another installation"
            Assert-True (($snapshot.availability.models -contains "gpt-selected-installation") -eq $helpAvailable) "Help discovery ignored the pinned selected CLI"
            Assert-True ($snapshot.availability.models -notcontains "gpt-other-installation" -and $ghCalls.Count -eq 0) "Selected CLI failure fell back to another installation"
        }
    }finally{
        $env:COPILOT_CLI_PATH=$previousPath
        Remove-DiscoveryFixture $root
    }
}
Run-Test "Official retirement parsing preserves row headers, dates and scoped exceptions" {
    $html=Get-Content (Join-Path $PSScriptRoot "fixtures\model-discovery\github-retirements.html") -Raw
    $models=ConvertFrom-GitHubModelLifecycleHtml $html
    Assert-True ($models.Count -eq 3 -and $models["Gemini 3.7 Flash"].retirementDate -ceq "2026-10-19") "Explicit retirement identity/date lost"
    Assert-True ($models["Gemini 3.7 Flash"].scope -eq "all" -and $models["Gemini 3.7 Flash"].exceptionNotes -is [array]) "Unconditional retirement misclassified"
    Assert-True ($models["Claude Sonnet 4.6"].scope -eq "conditional" -and
        $models["Claude Sonnet 4.6"].exceptionNotes.Count -eq 1 -and
        $models["Claude Sonnet 4.6"].exceptionNotes[0].Contains("annual plans") -and
        -not $models["Claude Sonnet 4.6"].exceptionNotes[0].Contains("Back")) "Plan exception lost or footnote navigation leaked"
    $data=Get-ModelLifecycleData -FetchText {param($u) @{status="ok";content=$html}} -NowUtc $now
    Assert-True ((Test-ModelLifecycleCatalog $data 7 $now) -and $data.sourceUrl -ceq $script:GitHubModelLifecycleUrl) "Official lifecycle provenance invalid"
    Assert-True ((Get-ModelLifecycleStatus "Gemini 3.7 Flash" $data ([datetime]"2026-10-18T23:59:59Z")).status -eq "scheduled") "Retirement applied before its UTC date"
    Assert-True ((Get-ModelLifecycleStatus "Gemini 3.7 Flash" $data ([datetime]"2026-10-19Z")).status -eq "retired") "Effective retirement not applied"
    Assert-True ((Get-ModelLifecycleStatus "Gemini 3.8 Flash" $data $now).status -eq "not_listed") "Lifecycle omission became an availability claim"
    Assert-True ((Get-ModelLifecycleStatus "Claude Sonnet 4.6" $data $now).status -eq "conditional") "Annual-plan exception became a blanket denial"
}
Run-Test "Malformed or incomplete retirement data fails explicitly" {
    $html=Get-Content (Join-Path $PSScriptRoot "fixtures\model-discovery\github-retirements.html") -Raw
    foreach($broken in @(
        "",
        $html.Replace("2026-10-19","2026-02-30"),
        $html.Replace("Retirement date","Other date"),
        $html.Replace("Suggested alternative","Other field"),
        $html.Replace('<td>Latest Gemini Flash model</td>',""),
        $html.Replace('id="user-content-fn-claude-sonnet-46-annual"','id="missing-note"'),
        ($html+$html),
        $html.Replace('<th scope="row">GPT-5.4</th>','<th scope="row">Gemini 3.7 Flash</th>')
    )){
        $failed=$false
        try{ConvertFrom-GitHubModelLifecycleHtml $broken | Out-Null}catch [IO.InvalidDataException]{$failed=$true}
        Assert-True $failed "Malformed retirement data accepted"
    }
    $fetchFailure=Get-ModelLifecycleData -FetchText {param($u) @{status="error";error="fixture outage"}} -NowUtc $now
    $parseFailure=Get-ModelLifecycleData -FetchText {param($u) @{status="ok";content="<table></table>"}} -NowUtc $now
    Assert-True ($fetchFailure.status -eq "error" -and $fetchFailure.message.Contains("fixture outage")) "Retirement fetch failure hidden"
    Assert-True ($parseFailure.status -eq "error" -and $parseFailure.message.Contains("parse failed")) "Retirement parse failure hidden"
}
Run-Test "Explicit retirement overrides stale help without excluding an omitted Gemini peer" {
    $f=New-OnboardingFixture
    $f.NowUtc=[datetime]"2026-10-20Z"
    $f.RuntimeCatalog.fetchedAtUtc=$f.NowUtc.ToString("o")
    $f.Availability.lifecycle.fetchedAtUtc=$f.RuntimeCatalog.fetchedAtUtc
    $f.Availability.lifecycle.models=ConvertFrom-GitHubModelLifecycleHtml (Get-Content (Join-Path $PSScriptRoot "fixtures\model-discovery\github-retirements.html") -Raw)
    foreach($id in @("gemini-3.7-flash","gemini-3.8-flash")){
        $f.Availability.models+=@($id)
        $f.CapabilityCatalog.models[$id]=$f.CapabilityCatalog.models.old.Clone()
    }
    $f.PricingAliasConfig.aliases["gemini-3.7-flash"]="Gemini 3.7 Flash"
    $f.PricingAliasConfig.aliases["gemini-3.8-flash"]="Gemini 3.8 Flash"
    $r=Resolve-ModelOnboarding @f
    Assert-True ($r.availability.models -notcontains "gemini-3.7-flash" -and
        $r.availability.lifecycleByModel["gemini-3.7-flash"].status -eq "retired") "Stale help overrode explicit retirement"
    Assert-True ($r.availability.models -contains "gemini-3.8-flash" -and
        $r.availability.lifecycleByModel["gemini-3.8-flash"].status -eq "not_listed") "Runtime omission excluded Gemini 3.8"
    Assert-True ($r.capabilities.models["gemini-3.8-flash"].asOf -eq "2026-09-08") "Help-only peer acquired fabricated fresh capabilities"
    $options=@{
        ModelId="gemini-3.8-flash";ProfileKey="orchestrator";AvailabilityVerified=$r.availability.verified;AvailableModels=$r.availability.models
        LifecycleRecord=$r.availability.lifecycleByModel["gemini-3.8-flash"];CapabilityRecord=$r.capabilities.models["gemini-3.8-flash"]
        PricingRecord=@{verifiedAtUtc=$f.RuntimeCatalog.fetchedAtUtc;tiers=@{default=@{inputPerMillion=0.75;outputPerMillion=3.75}}}
        ProfileRequirement=$f.Policy.profileRequirements.orchestrator;ProfileContextTier="default";ProfileEffort="high";NowUtc=$f.NowUtc
    }
    Assert-True ((Get-ModelAdmissibilityVerdict @options).admissible) "Available, otherwise eligible Gemini 3.8 was rejected"
    $options.ModelId="gemini-3.7-flash";$options.LifecycleRecord=$r.availability.lifecycleByModel["gemini-3.7-flash"]
    Assert-True ((Get-ModelAdmissibilityVerdict @options).reasonCodes -contains "model_retired") "Retirement reason missing from admissibility"
}
Run-Test "Scheduled and conditional retirements do not become early or blanket denials" {
    foreach($case in @(
        @{date="2026-09-24";scope="all";notes=@();status="scheduled";warning="model_retirement_scheduled"},
        @{date="2026-09-01";scope="conditional";notes=@("Annual subscribers remain supported.");status="conditional";warning="model_retirement_scope_unconfirmed"}
    )){
        $f=New-OnboardingFixture
        $f.Availability.lifecycle.models.Old=@{retirementDate=$case.date;suggestedAlternative="Future 1.0";scope=$case.scope;exceptionNotes=$case.notes}
        $r=Resolve-ModelOnboarding @f
        Assert-True ($r.availability.models -contains "old" -and $r.availability.lifecycleByModel.old.status -eq $case.status) "Scoped/future retirement denied an available model"
        $verdict=Get-ModelAdmissibilityVerdict -ModelId old -ProfileKey quick -AvailabilityVerified $true -AvailableModels $r.availability.models `
            -LifecycleRecord $r.availability.lifecycleByModel.old -ProfileRequirement $f.Policy.profileRequirements.quick `
            -ProfileContextTier default -ProfileEffort low -NowUtc $now
        Assert-True ($verdict.warningCodes -contains $case.warning -and $verdict.reasonCodes -notcontains "model_retired") "Lifecycle caveat missing or misclassified"
    }
}
Run-Test "Ambiguous lifecycle identities do not retire an unrelated runtime ID" {
    $f=New-OnboardingFixture
    $f.Availability.lifecycle.models.Old=@{retirementDate="2026-09-01";suggestedAlternative="Newer model";scope="all";exceptionNotes=@()}
    $f.RuntimeCatalog.models[0].name="Old"
    $r=Resolve-ModelOnboarding @f
    Assert-True ($r.availability.lifecycleByModel["future-1.0"].status -eq "unknown" -and
        $r.availability.models -contains "future-1.0" -and $r.audit.diagnostics -match "ambiguous published model identity") "Shared display name retired an unrelated model ID"
    $f.RuntimeCatalog.models+=@(@{id="old";name="Different published model";policyState="enabled"})
    $r=Resolve-ModelOnboarding @f
    Assert-True ($r.availability.lifecycleByModel.old.status -eq "unknown" -and
        $r.availability.models -contains "old" -and $r.audit.diagnostics -match "conflicting runtime/pricing identities") "Conflicting identity was silently resolved"
}
Run-Test "Verified new models are onboarded without family or version allowlists" {
    $f=New-OnboardingFixture;$before=Get-ModelDataFingerprint $f;$r=Resolve-ModelOnboarding @f
    Assert-True ($r.capabilities.models["future-1.0"].supportedEfforts -join "," -eq "low,high") "Explicit efforts lost"
    Assert-True ($r.capabilities.models["future-1.0"].supportedContexts -join "," -eq "default") "Large context limit inferred a tier"
    Assert-True ($r.aliases.aliases["future-1.0"].artificialAnalysis.low -eq "future-1-0-low") "Structured AA mapping missing"
    Assert-True ($r.aliases.aliases["future-1.0"].liveBench.high -eq "future-1.0-high") "Explicit LB effort missing"
    Assert-True ($r.pricingAliases.aliases["future-1.0"] -eq "Future 1.0" -and $r.availability.models -contains "future-1.0") "Price/discovery registration missing"
    Assert-True ((Get-ModelDataFingerprint $f) -eq $before) "Pure resolver mutated inputs"
}
Run-Test "Runtime omissions retain help-listed peers; explicit denials and auto do not" {
    $f=New-OnboardingFixture;$f.RuntimeCatalog.models+=@(
        @{id="old";policyState="disabled"},@{id="auto";policyState="enabled"}
    )
    $r=Resolve-ModelOnboarding @f
    Assert-True ($r.availability.models -notcontains "old" -and $r.availability.models -notcontains "auto") "Disabled/virtual models admitted"
    $f=New-OnboardingFixture;$r=Resolve-ModelOnboarding @f
    Assert-True ($r.availability.models -contains "old") "Missing from runtime treated as unavailable"
    Assert-True ($r.capabilities.models.old.asOf -eq "2026-09-08") "Unverified old facts refreshed"
}
Run-Test "Unauthenticated, stale and failed discovery cannot onboard or refresh" {
    foreach($change in @(
        {param($f)$f.RuntimeCatalog.authenticated=$false},
        {param($f)$f.RuntimeCatalog.fetchedAtUtc="2026-01-01"},
        {param($f)$f.RuntimeCatalog.status="error"}
    )){
        $f=New-OnboardingFixture;&$change $f;$r=Resolve-ModelOnboarding @f
        Assert-True (-not $r.capabilities.models.Contains("future-1.0") -and $r.audit.changes.Count -eq 0) "Untrusted facts accepted"
        Assert-True ($r.audit.diagnostics -match "degraded") "Degradation hidden"
    }
    Run-Test "One runtime-verified model cannot certify the hardcoded fallback list" {
        $f=New-OnboardingFixture;$f.Availability.verified=$false;$f.Availability.source="hardcoded fallback"
        $r=Resolve-ModelOnboarding @f
        Assert-True ($r.availability.verified -and $r.availability.models -contains "future-1.0") "Verified runtime model lost"
        Assert-True ($r.availability.models -notcontains "old") "Unverified fallback became live availability"
    }
    Run-Test "AA auto-mapping rejects contradictory non-reasoning labels" {
        $json=@{models=@(@{slug="one-non-reasoning";name="One (non-reasoning)";release=@{slug="one"};effort=@{slug="high"};lcr=0.8})} | ConvertTo-Json -Depth 10 -Compress
        $html='<script>self.__next_f.push([1,'+(ConvertTo-Json -InputObject $json -Compress)+'])</script>'
        $parsed=ConvertFrom-AAComponentPage $html
        Assert-True ($parsed.identities["one-non-reasoning"].status -eq "conflicting") "Contradictory effort automatically mapped"
    }
}
Run-Test "Missing or malformed effort, tool or context facts block new capabilities" {
    foreach($change in @(
        {param($r)$r.Remove("supportedReasoningEfforts")},
        {param($r)$r.supportedReasoningEfforts=@("imaginary")},
        {param($r)$r.reasoningEffort="true"},
        {param($r)$r.toolCalls=$false},
        {param($r)$r.maxContextTokens="1000000"},
        {param($r)$r.tokenPrices=@{longContext="unknown"}}
    )){
        $f=New-OnboardingFixture;&$change $f.RuntimeCatalog.models[0];$r=Resolve-ModelOnboarding @f
        Assert-True (-not $r.capabilities.models.Contains("future-1.0")) "Incomplete capabilities inferred"
    }
}
Run-Test "Native effort and explicit extended tiers are supported without effort substitution" {
    $f=New-OnboardingFixture;$model=$f.RuntimeCatalog.models[0];$model.reasoningEffort=$false;$model.Remove("supportedReasoningEfforts")
    $model.supportedContextTiers=@("default","long_context")
    $r=Resolve-ModelOnboarding @f
    Assert-True ($r.capabilities.models["future-1.0"].effortMode -eq "unsupported") "Native effort missing"
    Assert-True ($r.capabilities.models["future-1.0"].supportedEfforts -is [array] -and
        $r.capabilities.models["future-1.0"].supportedEfforts.Count -eq 0) "Native capability catalog would serialize null efforts"
    Assert-True ($r.capabilities.models["future-1.0"].supportedContexts -contains "long_context") "Explicit tier lost"
    Assert-True (-not $r.aliases.aliases.Contains("future-1.0")) "High benchmark borrowed for native model"
}
Run-Test "Native and singleton effort capabilities survive persistence and catalog validation" {
    $path=Join-Path ([System.IO.Path]::GetTempPath()) ("onboarding-capabilities-"+[guid]::NewGuid().ToString("N")+".json")
    try{
        foreach($native in @($true,$false)){
            $f=New-OnboardingFixture
            $model=$f.RuntimeCatalog.models[0]
            $model.reasoningEffort=-not $native
            $model.supportedReasoningEfforts=@("high")
            if($native){$model.Remove("supportedReasoningEfforts")}
            $r=Resolve-ModelOnboarding @f
            $r.capabilities | ConvertTo-Json -Depth 15 | Set-Content -LiteralPath $path
            $stored=Get-ModelCapabilitiesCatalog $path
            $efforts=$stored.models["future-1.0"].supportedEfforts
            Assert-True ($efforts -is [array]) "Persisted effort collection is not an array"
            if($native){
                Assert-True ($efforts.Count -eq 0) "Native model gained an effort during persistence"
            }else{
                Assert-True ($efforts.Count -eq 1 -and $efforts[0] -eq "high") "Singleton effort changed during persistence"
            }
        }
    }finally{
        if(Test-Path -LiteralPath $path){Remove-Item -LiteralPath $path}
    }
}
Run-Test "Explicit none aliases require advertised support and do not infer unspecified effort" {
    foreach($supported in @($true,$false)){
        $f=New-OnboardingFixture
        if($supported){$f.RuntimeCatalog.models[0].supportedReasoningEfforts=@("none","high")}
        else{$f.RuntimeCatalog.models[0].supportedReasoningEfforts=@("high")}
        $f.Sources.liveBench.models=@{"future-1.0-none"=@{coding=80};"future-1.0"=@{coding=99}}
        $r=Resolve-ModelOnboarding @f
        $cap=$r.capabilities.models["future-1.0"]
        Assert-True ($cap.effortMode -eq "supported") "Controlled none became native no-effort mode"
        $mapping=$r.aliases.aliases["future-1.0"]
        if($supported){
            Assert-True ($mapping.liveBench.none -eq "future-1.0-none" -and $mapping.liveBench.Count -eq 1) "Explicit supported none alias missing or unspecified effort inferred"
        }else{
            Assert-True (-not $mapping.Contains("liveBench")) "Unadvertised none effort acquired a benchmark alias"
        }
    }
}
Run-Test "Incomplete revalidation cannot refresh older long-context or vision facts" {
    $f=New-OnboardingFixture
    $f.CapabilityCatalog.models["future-1.0"]=@{asOf="2026-09-01";capabilitySource="prior";vision=$true;visionSource="prior";supportedEfforts=@("low","high");supportedContexts=@("default","long_context")}
    $r=Resolve-ModelOnboarding @f
    Assert-True ($r.capabilities.models["future-1.0"].asOf -eq "2026-09-01") "Partial observation refreshed whole record"
    $f.RuntimeCatalog.models[0].tokenPrices=@{longContext=@{maxPromptTokens=900000}}
    $r=Resolve-ModelOnboarding @f
    Assert-True ($r.capabilities.models["future-1.0"].asOf -eq "2026-09-23Z") "Fully reverified facts did not refresh"
    $f.RuntimeCatalog.models[0].Remove("vision");$r=Resolve-ModelOnboarding @f
    Assert-True ($r.capabilities.models["future-1.0"].asOf -eq "2026-09-01") "Missing vision became newly verified"
}
Run-Test "Ambiguous benchmark identities and unspecified efforts remain unmapped" {
    $f=New-OnboardingFixture
    $f.Sources.artificialAnalysisComponents.identities["another-low"]=@{status="verified";releaseId="future-1-0";effort="low"}
    $f.Sources.liveBench.models=@{"future-1.0"=@{coding=99}}
    $r=Resolve-ModelOnboarding @f
    Assert-True (-not $r.aliases.aliases["future-1.0"].artificialAnalysis.Contains("low")) "Ambiguous effort guessed"
    Assert-True (-not $r.aliases.aliases["future-1.0"].Contains("liveBench")) "Unspecified effort guessed"
    Assert-True ($r.audit.unmappedBenchmarkVariants.Count -eq 1) "Unmapped discovery vanished"
}
Run-Test "Cached or composite benchmark metadata cannot create aliases" {
    $f=New-OnboardingFixture;$f.Sources.artificialAnalysisComponents.status="cached";$f.Sources.liveBench.status="cached"
    $r=Resolve-ModelOnboarding @f
    Assert-True (-not $r.aliases.aliases.Contains("future-1.0")) "Cached aliases automatically verified"
    $f=New-OnboardingFixture
    foreach($identity in $f.Sources.artificialAnalysisComponents.identities.Values){$identity.status="blocked"}
    $r=Resolve-ModelOnboarding @f
    Assert-True (-not $r.aliases.aliases["future-1.0"].Contains("artificialAnalysis")) "Composite benchmark admitted"
}
Run-Test "Conflicting price identity does not overwrite an existing alias" {
    $f=New-OnboardingFixture;$f.PricingAliasConfig.aliases["future-1.0"]="Another product"
    $r=Resolve-ModelOnboarding @f
    Assert-True ($r.pricingAliases.aliases["future-1.0"] -eq "Another product") "Price identity overwritten"
    Assert-True (($r.audit.models | Where-Object model -eq "future-1.0").reasons -match "pricing_identity") "Conflict hidden"
}
Run-Test "Duplicate runtime and normalized model identities cannot silently resolve" {
    $f=New-OnboardingFixture;$f.RuntimeCatalog.models+=@($f.RuntimeCatalog.models[0].Clone())
    $r=Resolve-ModelOnboarding @f
    Assert-True ($r.availability.models -notcontains "future-1.0") "Duplicate runtime identity admitted"
    $f=New-OnboardingFixture;$f.Availability.models+=@("future-1-0")
    $r=Resolve-ModelOnboarding @f
    Assert-True (-not $r.aliases.aliases.Contains("future-1.0")) "Punctuation collision resolved arbitrarily"
}
Run-Test "Existing alias additions are tracked without rewriting an established mapping" {
    $f=New-OnboardingFixture;$f.AliasConfig.aliases["future-1.0"]=@{artificialAnalysis=@{low="manually-verified"}}
    $r=Resolve-ModelOnboarding @f
    Assert-True ($r.aliases.aliases["future-1.0"].artificialAnalysis.low -eq "manually-verified") "Established alias changed"
    Assert-True (@($r.audit.changes | Where-Object { $_.model -eq "future-1.0" -and $_.field -eq "benchmarks" }).Count -eq 1) "Additions not tracked"
}
Run-Test "Published identity changes quarantine onboarded aliases without overwriting their proof" {
    $f=New-OnboardingFixture;$first=Resolve-ModelOnboarding @f
    $f.AliasConfig=$first.aliases
    $f.Sources.artificialAnalysisComponents.identities["future-1-0-low"].releaseId="different-product"
    $second=Resolve-ModelOnboarding @f
    Assert-True ($second.audit.rejectedMappings.Count -eq 1) "Reassigned source identity not detected"
    Assert-True (-not $second.selectionAliases["future-1.0"].artificialAnalysis.Contains("low")) "Reassigned identity supplied a score"
    Assert-True ($second.aliases.aliases["future-1.0"].artificialAnalysis.low -eq "future-1-0-low") "Stored mapping silently overwritten"
    Assert-True ($second.aliases.onboardingProofs["future-1.0/artificialAnalysis/low"].releaseId -eq "future-1-0") "Original proof replaced"
    $f.RuntimeCatalog.status="error"
    Assert-True ((Resolve-ModelOnboarding @f).audit.rejectedMappings.Count -eq 1) "Runtime outage revived contradicted identity"
}
Run-Test "Same-run onboarding persists catalogs and enters normal profile qualification" {
    $root=Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString("N"))
    foreach($dir in @("config","data","reports")){New-Item -ItemType Directory (Join-Path $root $dir) -Force | Out-Null}
    try{
        $f=New-OnboardingFixture
        Copy-Item (Join-Path $PSScriptRoot "..\config\model-policy.json") (Join-Path $root "config")
        $f.CapabilityCatalog | ConvertTo-Json -Depth 15 | Set-Content (Join-Path $root "config\model-capabilities.json")
        $f.AliasConfig | ConvertTo-Json -Depth 15 | Set-Content (Join-Path $root "config\model-ranking-aliases.json")
        $f.PricingAliasConfig | ConvertTo-Json -Depth 15 | Set-Content (Join-Path $root "config\model-pricing-aliases.json")
        ConvertTo-Json -InputObject @(@{key="quick";model="old";effort="low";context="default"}) | Set-Content (Join-Path $root "task-profiles.json")
        $review=Invoke-TaskProfileReview -RepoRoot $root -Availability $f.Availability -RuntimeCatalog $f.RuntimeCatalog `
            -Sources $f.Sources -FetchPricing {param($u)$f.PricingFetch} -ForceImmediateApply -NowUtc $now
        Assert-True ($review.results[0].finalModel -eq "future-1.0") "New model did not reach comparison"
        $caps=Get-ModelCapabilitiesCatalog (Join-Path $root "config\model-capabilities.json")
        Assert-True ($caps.models.Contains("future-1.0")) "Verified capabilities not persistent"
        $storedAliases=Read-ModelConfig (Join-Path $root "config\model-ranking-aliases.json") 2
        Assert-True ($storedAliases.onboardingProofs["future-1.0/artificialAnalysis/low"].releaseId -eq "future-1-0") "Identity proof not persistent"
        $audit=Get-Content (Join-Path $root "data\model-onboarding-snapshot.json") -Raw
        $report=Get-Content (Join-Path $root "reports\task-profile-review.md") -Raw
        Assert-True ($audit.Contains("future-1.0") -and $report.Contains("Model discovery and onboarding")) "Audit/report missing"
    }finally{
        foreach($file in @(Get-ChildItem -LiteralPath $root -File -Recurse)){Remove-Item -LiteralPath $file.FullName}
        foreach($dir in @("config","data","reports")){Remove-Item -LiteralPath (Join-Path $root $dir)}
        Remove-Item -LiteralPath $root
    }
}
Run-Test "Fresh persisted positive selectability admits missing-policy metadata to candidate comparison" {
    $root=Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString("N"))
    foreach($dir in @("config","data","reports")){New-Item -ItemType Directory (Join-Path $root $dir) -Force | Out-Null}
    try{
        Set-DiscoverySdkFixture $root
        $f=New-OnboardingFixture
        $f.RuntimeCatalog.runtimeVersion="1.2.3"
        $f.RuntimeCatalog.sdkVersion="2.0.4"
        $f.RuntimeCatalog.models[0].Remove("policyState")
        $f.RuntimeCatalog.models[0].selectability=@{
            schemaVersion=1;state="selectable";selectionId="future-1.0";providerId="copilot"
            source="copilot-sdk session.providers.models.diagnose";observedAtUtc="2026-09-23Z"
            runtimeVersion="1.2.3";sdkVersion="2.0.4";reasonCode="diagnostic_available"
            account="PRIVATE_CANARY"
        }
        Copy-Item (Join-Path $PSScriptRoot "..\config\model-policy.json") (Join-Path $root "config")
        Write-ModelJsonAtomic (Join-Path $root "config\model-capabilities.json") $f.CapabilityCatalog
        Write-ModelJsonAtomic (Join-Path $root "config\model-ranking-aliases.json") $f.AliasConfig
        Write-ModelJsonAtomic (Join-Path $root "config\model-pricing-aliases.json") $f.PricingAliasConfig
        Write-ModelJsonAtomic (Join-Path $root "task-profiles.json") @(@{key="quick";model="old";effort="low";context="default"})
        Update-LocalModelDiscovery -RepoRoot $root @fixtureSdkIo -RuntimeProbe {$f.RuntimeCatalog} `
            -HelpProbe {$f.Availability} -LifecycleProbe {$f.Availability.lifecycle} -NowUtc $now | Out-Null
        $review=Invoke-TaskProfileReview -RepoRoot $root -RequireFreshDiscovery `
            -Sources $f.Sources -FetchPricing {param($u)$f.PricingFetch} -ForceImmediateApply -NowUtc $now
        Assert-True (@($review.results[0].verdicts | Where-Object { $_.modelId -eq "future-1.0" -and $_.admissible }).Count -gt 0) "Positive selectability never reached candidate comparison"
        $stored=Read-ModelDiscoverySnapshot -Path (Join-Path $root "data\model-discovery-snapshot.json") -MaxAgeDays 7 -NowUtc $now
        $model=@($stored.runtime.models | Where-Object id -eq "future-1.0")[0]
        Assert-True (-not (Test-ObjectMember $model "policyState") -and $model.selectability.state -eq "selectable") "Selectability was dropped or invented enabled policy"
        $json=Get-Content (Join-Path $root "data\model-discovery-snapshot.json") -Raw
        Assert-True (-not $json.Contains("PRIVATE_CANARY")) "Private diagnostic payload persisted"
        $report=Get-Content (Join-Path $root "reports\task-profile-review.md") -Raw
        $row=@($report -split "`n" | Where-Object {$_ -match '^\| future-1\.0 \|'})
        Assert-True ($report.Contains("Runtime policy | Selectability | Evidence / provenance") -and
            @($row | Where-Object {$_.Contains("not published | selectable") -and $_.Contains("copilot") -and
                $_.Contains("2.0.4") -and $_.Contains("1.2.3")}).Count -eq 1) "Report conflated policy with selectability or lost evidence provenance"
    }finally{Remove-DiscoveryFixture $root}
}
Run-Test "Profile review exposes unknown onboarding and incomplete qualification without relabeling denial" {
    foreach($state in @("unknown","disabled")){
        $root=Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString("N"))
        foreach($dir in @("config","data","reports")){New-Item -ItemType Directory (Join-Path $root $dir) -Force | Out-Null}
        try{
            $f=New-OnboardingFixture
            if($state -eq "unknown"){$f.RuntimeCatalog.models[0].Remove("policyState")}else{$f.RuntimeCatalog.models[0].policyState=$state}
            $f.CapabilityCatalog.models.old.vision=$true
            $f.CapabilityCatalog.models.old.visionSource="fixture"
            Copy-Item (Join-Path $PSScriptRoot "..\config\model-policy.json") (Join-Path $root "config")
            $f.CapabilityCatalog | ConvertTo-Json -Depth 15 | Set-Content (Join-Path $root "config\model-capabilities.json")
            $f.AliasConfig | ConvertTo-Json -Depth 15 | Set-Content (Join-Path $root "config\model-ranking-aliases.json")
            $f.PricingAliasConfig | ConvertTo-Json -Depth 15 | Set-Content (Join-Path $root "config\model-pricing-aliases.json")
            $profiles=Join-Path $root "task-profiles.json"
            ConvertTo-Json -InputObject @(@{key="orchestrator";model="old";effort="high";context="default"}) | Set-Content $profiles
            $before=Get-Content $profiles -Raw
            Write-ModelJsonAtomic (Join-Path $root "data\model-discovery-snapshot.json") (New-ModelDiscoverySnapshot $f.Availability $f.RuntimeCatalog)
            $review=Invoke-TaskProfileReview -RepoRoot $root -RequireFreshDiscovery `
                -Sources $f.Sources -FetchPricing {param($u)$f.PricingFetch} -ForceImmediateApply -NowUtc $now
            $attention=@(Get-ObjectMemberValue $review "needsAttention" | Where-Object {$null -ne $_})
            $modelAttention=@($attention | Where-Object {$_.stage -eq "Model onboarding" -and $_.subject -eq "future-1.0"})
            Assert-True ($modelAttention.Count -eq $(if($state -eq "unknown"){1}else{0})) "Unknown access and explicit denial were conflated"
            Assert-True (@($attention | Where-Object {$_.stage -eq "Role qualification" -and $_.subject -eq "orchestrator"}).Count -eq 1) "Missing role evidence was presented as a complete comparison"
            $report=Get-Content (Join-Path $root "reports\task-profile-review.md") -Raw
            Assert-True ($report.Contains("## Needs attention") -and $report.Contains("Next action") -and $report.Contains("retained, not certified")) "Report lacks actionable incomplete-assessment status"
            Assert-True ((Get-Content $profiles -Raw) -ceq $before) "Reporting changed profile selection or force bypassed missing evidence"
        }finally{Remove-DiscoveryFixture $root}
    }
}
Run-Test "Persisted policy and diagnostic cases cannot be overridden by help, existing facts or force" {
    foreach($case in @("unconfigured-positive","disabled-positive","enabled-negative","missing-negative","unknown",
        "wrong-model","wrong-runtime","wrong-sdk","future","stale","malformed","string-schema")){
        $root=Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString("N"))
        foreach($dir in @("config","data","reports")){New-Item -ItemType Directory (Join-Path $root $dir) -Force | Out-Null}
        try{
            Set-DiscoverySdkFixture $root
            $f=New-OnboardingFixture
            $f.RuntimeCatalog.runtimeVersion="1.2.3";$f.RuntimeCatalog.sdkVersion="2.0.4"
            $model=$f.RuntimeCatalog.models[0];$model.Remove("policyState")
            $evidence=@{schemaVersion=1;state="selectable";selectionId="future-1.0";providerId="copilot";
                source="copilot-sdk session.providers.models.diagnose";observedAtUtc="2026-09-23Z";
                runtimeVersion="1.2.3";sdkVersion="2.0.4";reasonCode="diagnostic_available"}
            switch($case){
                "unconfigured-positive" {$model.policyState="unconfigured"}
                "disabled-positive" {$model.policyState="disabled"}
                "enabled-negative" {$model.policyState="enabled";$evidence.state="unavailable";$evidence.reasonCode="diagnostic_unavailable"}
                "missing-negative" {$evidence.state="unavailable";$evidence.reasonCode="diagnostic_unavailable"}
                "unknown" {$evidence.state="unknown";$evidence.reasonCode="diagnostic_missing_availability"}
                "wrong-model" {$evidence.selectionId="old"}
                "wrong-runtime" {$evidence.runtimeVersion="1.2.4"}
                "wrong-sdk" {$evidence.sdkVersion="2.0.3"}
                "future" {$evidence.observedAtUtc="2026-09-24Z"}
                "stale" {$evidence.observedAtUtc="2026-09-01Z"}
                "malformed" {$evidence="invalid"}
                "string-schema" {$evidence.schemaVersion="1"}
            }
            $model.selectability=$evidence
            $f.Availability.models+=@("future-1.0")
            $f.CapabilityCatalog.models["future-1.0"]=$f.CapabilityCatalog.models.old.Clone()
            $f.AliasConfig.aliases["future-1.0"]=@{artificialAnalysis=@{low="future-1-0-low"}}
            $f.PricingAliasConfig.aliases["future-1.0"]="Future 1.0"
            Copy-Item (Join-Path $PSScriptRoot "..\config\model-policy.json") (Join-Path $root "config")
            Write-ModelJsonAtomic (Join-Path $root "config\model-capabilities.json") $f.CapabilityCatalog
            Write-ModelJsonAtomic (Join-Path $root "config\model-ranking-aliases.json") $f.AliasConfig
            Write-ModelJsonAtomic (Join-Path $root "config\model-pricing-aliases.json") $f.PricingAliasConfig
            Write-ModelJsonAtomic (Join-Path $root "task-profiles.json") @(@{key="quick";model="old";effort="low";context="default"})
            Update-LocalModelDiscovery -RepoRoot $root @fixtureSdkIo -RuntimeProbe {$f.RuntimeCatalog} `
                -HelpProbe {$f.Availability} -LifecycleProbe {$f.Availability.lifecycle} -NowUtc $now | Out-Null
            $review=Invoke-TaskProfileReview -RepoRoot $root -RequireFreshDiscovery `
                -Sources $f.Sources -FetchPricing {param($u)$f.PricingFetch} -ForceImmediateApply -NowUtc $now
            $admitted=@($review.results[0].verdicts | Where-Object { $_.modelId -eq "future-1.0" -and $_.admissible }).Count -gt 0
            Assert-True ($admitted -eq ($case -eq "unconfigured-positive")) "$case crossed the access gate"
            $denied=$case -in @("disabled-positive","enabled-negative","missing-negative")
            if($case -in @("enabled-negative","missing-negative")){
                $audit=ConvertFrom-JsonAsHashtableCompat (Get-Content (Join-Path $root "data\model-onboarding-snapshot.json") -Raw)
                $row=@($audit.models | Where-Object model -eq "future-1.0")[0]
                Assert-True ("diagnostic_unavailable" -in $row.reasons) "Diagnostic unavailability was mislabeled as a policy denial"
            }
            $attention=@($review.needsAttention | Where-Object {$_.stage -eq "Model onboarding" -and $_.subject -eq "future-1.0"})
            Assert-True ($attention.Count -eq $(if($case -eq "unconfigured-positive" -or $denied){0}else{1})) "$case conflated unknown and denied evidence"
            if(-not $admitted){
                $stored=Get-ModelCapabilitiesCatalog (Join-Path $root "config\model-capabilities.json")
                Assert-True ($stored.models["future-1.0"].asOf -eq "2026-09-08") "$case renewed capability evidence"
            }
        }finally{Remove-DiscoveryFixture $root}
    }
}
Run-Test "Profile review reports unknown vision even with no admissible candidates but keeps explicit exclusions distinct" {
    foreach($case in @("unknown","unsupported","disabled","over-budget")){
        $root=Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString("N"))
        foreach($dir in @("config","data","reports")){New-Item -ItemType Directory (Join-Path $root $dir) -Force | Out-Null}
        try{
            $f=New-OnboardingFixture
            $vision=if($case -eq "unsupported"){$false}else{$null}
            $f.CapabilityCatalog.models.old.vision=$vision
            $f.RuntimeCatalog.models[0].vision=$vision
            if($case -eq "disabled"){
                $f.RuntimeCatalog.models[0].policyState="disabled"
                $f.RuntimeCatalog.models+=@{id="old";name="Old";policyState="disabled"}
            }
            if($case -eq "over-budget"){$f.PricingFetch.content=$f.PricingFetch.content.Replace('$1','$10').Replace('$5','$50').Replace('$0.5','$10').Replace('$2.5','$50')}
            Copy-Item (Join-Path $PSScriptRoot "..\config\model-policy.json") (Join-Path $root "config")
            Write-ModelJsonAtomic (Join-Path $root "config\model-capabilities.json") $f.CapabilityCatalog
            Write-ModelJsonAtomic (Join-Path $root "config\model-ranking-aliases.json") $f.AliasConfig
            Write-ModelJsonAtomic (Join-Path $root "config\model-pricing-aliases.json") $f.PricingAliasConfig
            $profiles=Join-Path $root "task-profiles.json"
            Write-ModelJsonAtomic $profiles @(@{key="visual-ui";model="old";effort="high";context="default"})
            $before=Get-Content $profiles -Raw
            Write-ModelJsonAtomic (Join-Path $root "data\model-discovery-snapshot.json") (New-ModelDiscoverySnapshot $f.Availability $f.RuntimeCatalog)
            $review=Invoke-TaskProfileReview -RepoRoot $root -RequireFreshDiscovery `
                -Sources $f.Sources -FetchPricing {param($u)$f.PricingFetch} -ForceImmediateApply -NowUtc $now
            $attention=@($review.needsAttention | Where-Object {$_.stage -eq "Model admissibility" -and $_.subject -eq "visual-ui"})
            Assert-True ($attention.Count -eq $(if($case -eq "unknown"){1}else{0})) "$case vision evidence was omitted or conflated with an explicit exclusion"
            if($case -eq "unknown"){
                Assert-True ($attention[0].reason.Contains("vision_unknown") -and $attention[0].nextAction.Contains("Refresh")) "Missing capability evidence has no actionable reason"
                $report=Get-Content (Join-Path $root "reports\task-profile-review.md") -Raw
                Assert-True ($report.Contains("Model admissibility") -and $report.Contains("vision_unknown")) "Profile-scoped unknown vision was omitted from Needs attention"
            }
            Assert-True ((Get-Content $profiles -Raw) -ceq $before) "Reporting bypassed eligibility or changed profiles"
        }finally{Remove-DiscoveryFixture $root}
    }
}
Run-Test "A retired incumbent with no rankable comparison immediately migrates to its exact official successor" {
    $root=Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString("N"))
    foreach($dir in @("config","data","reports")){New-Item -ItemType Directory (Join-Path $root $dir) -Force | Out-Null}
    try{
        $f=New-OnboardingFixture
        $f.Availability.lifecycle.models.Old=@{retirementDate="2026-09-22";suggestedAlternative="Future 1.0";scope="all";exceptionNotes=@()}
        Copy-Item (Join-Path $PSScriptRoot "..\config\model-policy.json") (Join-Path $root "config")
        $f.CapabilityCatalog | ConvertTo-Json -Depth 15 | Set-Content (Join-Path $root "config\model-capabilities.json")
        $f.AliasConfig | ConvertTo-Json -Depth 15 | Set-Content (Join-Path $root "config\model-ranking-aliases.json")
        $f.PricingAliasConfig | ConvertTo-Json -Depth 15 | Set-Content (Join-Path $root "config\model-pricing-aliases.json")
        $path=Join-Path $root "task-profiles.json"
        ConvertTo-Json -InputObject @(@{key="quick";model="old";effort="low";context="default"}) | Set-Content $path
        $review=Invoke-TaskProfileReview -RepoRoot $root -Availability $f.Availability -RuntimeCatalog $f.RuntimeCatalog `
            -Sources $f.Sources -FetchPricing {param($u)$f.PricingFetch} -NowUtc $now
        $result=$review.results[0]
        $stored=@(Get-Content $path -Raw | ConvertFrom-Json)
        Assert-True ($result.resolution.status -eq "applied_retirement_official_successor" -and $result.resolution.applied) "Retirement recovery was blocked or waited for confirmation"
        Assert-True ($result.finalModel -eq "future-1.0" -and $stored[0].model -eq "future-1.0" -and $stored[0].effort -eq "low") "Supported migration not persisted"
        Assert-True ($null -eq $result.selection.winner -and -not $result.selection.retirementRecovery.roleQualified) "Successor guidance fabricated benchmark qualification"
        $report=Get-Content (Join-Path $root "reports\task-profile-review.md") -Raw
        Assert-True ($report.Contains("Retirement recovery:") -and $report.Contains("officially retired on **2026-09-22**") -and
            $report.Contains("Emergency replacement, not certified") -and -not $report.Contains("Current configuration retained")) "Retirement recovery or qualification caveat missing"
        Assert-True ($report.Contains("| quick | value_balanced | old / low / default | future-1.0 / low / default | future-1.0 / low / default |")) "Successor recommendation absent from decision table"
    }finally{
        foreach($file in @(Get-ChildItem -LiteralPath $root -File -Recurse)){Remove-Item -LiteralPath $file.FullName}
        foreach($dir in @("config","data","reports")){Remove-Item -LiteralPath (Join-Path $root $dir)}
        Remove-Item -LiteralPath $root
    }
}
Run-Test "Unrecoverable retirement fails without publishing profiles or replacing the prior report" {
    $root=Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString("N"))
    foreach($dir in @("config","data","reports")){New-Item -ItemType Directory (Join-Path $root $dir) -Force | Out-Null}
    try{
        $f=New-OnboardingFixture
        $f.Availability.lifecycle.models.Old=@{retirementDate="2026-09-22";suggestedAlternative="Future 1.0";scope="all";exceptionNotes=@()}
        $f.PricingFetch.content=$f.PricingFetch.content.Replace('$0.5','$20').Replace('$2.5','$100')
        Copy-Item (Join-Path $PSScriptRoot "..\config\model-policy.json") (Join-Path $root "config")
        $f.CapabilityCatalog | ConvertTo-Json -Depth 15 | Set-Content (Join-Path $root "config\model-capabilities.json")
        $f.AliasConfig | ConvertTo-Json -Depth 15 | Set-Content (Join-Path $root "config\model-ranking-aliases.json")
        $f.PricingAliasConfig | ConvertTo-Json -Depth 15 | Set-Content (Join-Path $root "config\model-pricing-aliases.json")
        $path=Join-Path $root "task-profiles.json"
        $reportPath=Join-Path $root "reports\task-profile-review.md"
        ConvertTo-Json -InputObject @(@{key="quick";model="old";effort="low";context="default"}) | Set-Content $path
        Set-Content $reportPath "previous report"
        $profilesBefore=Get-Content $path -Raw
        $reportBefore=Get-Content $reportPath -Raw
        $failed=$false
        try{
            Invoke-TaskProfileReview -RepoRoot $root -Availability $f.Availability -RuntimeCatalog $f.RuntimeCatalog `
                -Sources $f.Sources -FetchPricing {param($u)$f.PricingFetch} -ForceImmediateApply -NowUtc $now | Out-Null
        }catch [InvalidOperationException]{$failed=$_.Exception.Message.Contains("No admissible retirement replacement")}
        Assert-True $failed "Unrecoverable retirement reported success or force bypassed the hard budget"
        Assert-True ((Get-Content $path -Raw) -ceq $profilesBefore -and
            (Get-Content $reportPath -Raw) -ceq $reportBefore) "Failed recovery published a partial profile/report update"
    }finally{
        foreach($file in @(Get-ChildItem -LiteralPath $root -File -Recurse)){Remove-Item -LiteralPath $file.FullName}
        foreach($dir in @("config","data","reports")){Remove-Item -LiteralPath (Join-Path $root $dir)}
        Remove-Item -LiteralPath $root
    }
}
Run-Test "Discovery export strips credentials/account identity and preserves singleton arrays" {
    $f=New-OnboardingFixture
    $f.RuntimeCatalog.token="secret-marker";$f.RuntimeCatalog.login="account-marker"
    $f.Availability.lifecycle.token="secret-marker"
    $f.Availability.lifecycle.models["Unrelated model"].account="account-marker"
    $model=$f.RuntimeCatalog.models[0];$model.secret="secret-marker";$model.supportedReasoningEfforts=@("high")
    $model.supportedContextTiers=@("default");$model.tokenPrices=@{inputPrice=50;token="secret-marker";longContext=@{maxPromptTokens=900000;login="account-marker"}}
    $snapshot=New-ModelDiscoverySnapshot $f.Availability $f.RuntimeCatalog
    $json=$snapshot | ConvertTo-Json -Depth 15
    Assert-True ($json -notmatch "secret-marker|account-marker") "Sensitive fields exported"
    $roundTrip=ConvertFrom-JsonAsHashtableCompat $json
    Assert-True ($roundTrip.runtime.models[0].supportedReasoningEfforts -is [array]) "Singleton effort array flattened"
    Assert-True ((Resolve-ModelDiscoverySnapshot $roundTrip 7 $now).status -eq "valid") "Single-model snapshot invalid"
    $r=Resolve-ModelOnboarding @f
    Assert-True ($r.capabilities.models["future-1.0"].supportedEfforts -join "," -eq "high") "Singleton effort was not onboarded"
    Assert-True ($r.capabilities.models["future-1.0"].supportedEfforts -is [array]) "Singleton capability catalog would serialize a scalar effort"
    $model.vision=@{token="secret-marker"};$model.tokenPrices.inputPrice=@{token="secret-marker"}
    $model.supportedContextTiers=@(@{token="secret-marker"});$f.RuntimeCatalog.runtimeVersion=@{token="secret-marker"}
    $json=(New-ModelDiscoverySnapshot $f.Availability $f.RuntimeCatalog) | ConvertTo-Json -Depth 15
    Assert-True ($json -notmatch "secret-marker|account-marker") "Nested unexpected values bypassed export allowlist"
    $f.Availability.lifecycle.models["Unrelated model"].exceptionNotes=@(@{token="secret-marker"})
    $json=(New-ModelDiscoverySnapshot $f.Availability $f.RuntimeCatalog) | ConvertTo-Json -Depth 15
    Assert-True ($json -notmatch "secret-marker|account-marker") "Nested lifecycle values bypassed export allowlist"
}
Run-Test "Discovery validity is inclusive at seven days and cannot be renewed by the envelope" {
    $f=New-OnboardingFixture;$snapshot=New-ModelDiscoverySnapshot $f.Availability $f.RuntimeCatalog
    Assert-True ((Resolve-ModelDiscoverySnapshot $snapshot 7 $now.AddDays(7)).status -eq "valid") "Exact expiry boundary rejected"
    Assert-True ((Resolve-ModelDiscoverySnapshot $snapshot 7 $now.AddDays(7).AddSeconds(1)).status -eq "expired") "Expired snapshot accepted"
    $snapshot.lifecycle.fetchedAtUtc=$now.AddDays(-1).ToString("o")
    Assert-True ((Resolve-ModelDiscoverySnapshot $snapshot 7 $now.AddDays(7)).status -eq "expired") "Runtime envelope renewed lifecycle evidence"
    $snapshot.observedAtUtc=$now.AddDays(7).ToString("o")
    Assert-True ((Resolve-ModelDiscoverySnapshot $snapshot 7 $now.AddDays(7)).status -eq "invalid") "Envelope date laundered observation age"
}
Run-Test "Malformed, future, unauthenticated and duplicate discovery snapshots fail closed" {
    foreach($change in @(
        {param($s)$s.schemaVersion=99},
        {param($s)$s.schemaVersion=1},
        {param($s)$s.Remove("lifecycle")},
        {param($s)$s.lifecycle.sourceUrl="https://example.invalid/retirements"},
        {param($s)$s.lifecycle.sourceUrl=@($s.lifecycle.sourceUrl)},
        {param($s)$s.lifecycle.status=@("ok")},
        {param($s)$s.lifecycle.models=@($s.lifecycle.models)},
        {param($s)$s.lifecycle.models["Unrelated model"].retirementDate="2026-02-30"},
        {param($s)$s.lifecycle.models["Unrelated model"].scope=@("all")},
        {param($s)$s.lifecycle.models["Unrelated model"].scope="conditional"},
        {param($s)$s.lifecycle.models["Unrelated model"].exceptionNotes="not-an-array"},
        {param($s)$s.lifecycle.fetchedAtUtc=$now.AddDays(1).ToString("o")},
        {param($s)$s.runtime.authenticated=$false},
        {param($s)$s.runtime.models="not-an-array"},
        {param($s)$s.runtime.models+=@($s.runtime.models[0])},
        {param($s)$s.availability.models="old"},
        {param($s)$s.observedAtUtc="invalid"},
        {param($s)$s.observedAtUtc="9999-01-01";$s.runtime.fetchedAtUtc="9999-01-01"}
    )){
        $f=New-OnboardingFixture;$s=New-ModelDiscoverySnapshot $f.Availability $f.RuntimeCatalog;&$change $s
        $r=Resolve-ModelDiscoverySnapshot $s 7 $now
        Assert-True ($r.status -eq "invalid" -and -not $r.availability.verified -and $r.availability.models.Count -eq 0) "Invalid snapshot authorized models"
    }
}
Run-Test "Persisted discovery snapshot has canonical key order so refreshes diff only on data" {
    $root=Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString("N"))
    foreach($dir in @("config","data")){New-Item -ItemType Directory (Join-Path $root $dir) -Force | Out-Null}
    try{
        Set-DiscoverySdkFixture $root
        Copy-Item (Join-Path $PSScriptRoot "..\config\model-policy.json") (Join-Path $root "config")
        $f=New-OnboardingFixture
        $model=$f.RuntimeCatalog.models[0]
        $model.supportedContextTiers=@("default","long_context")
        $model.tokenPrices=@{outputPrice=250;inputPrice=50;cachePrice=5;longContext=@{outputPrice=300;inputPrice=60;maxPromptTokens=900000}}
        Update-LocalModelDiscovery -RepoRoot $root @fixtureSdkIo -RuntimeProbe {$f.RuntimeCatalog} -HelpProbe {$f.Availability} -LifecycleProbe {$f.Availability.lifecycle} -NowUtc $now | Out-Null
        function Test-CanonicalKeyOrder($Node){
            if($Node -is [pscustomobject]){
                $names=@($Node.PSObject.Properties.Name)
                if(($names -join ",") -cne (@($names | Sort-Object) -join ",")){return $false}
                foreach($property in $Node.PSObject.Properties){if(-not (Test-CanonicalKeyOrder $property.Value)){return $false}}
            }elseif($Node -is [array]){
                foreach($item in $Node){if(-not (Test-CanonicalKeyOrder $item)){return $false}}
            }
            return $true
        }
        $written=Get-Content (Join-Path $root "data\model-discovery-snapshot.json") -Raw | ConvertFrom-Json
        Assert-True (Test-CanonicalKeyOrder $written) "Snapshot keys are not persisted in canonical order"
        Assert-True (@($written.runtime.models[0].supportedReasoningEfforts).Count -eq 2 -and
            (@($written.runtime.models[0].supportedReasoningEfforts) -join ",") -ceq "low,high") "Canonical persistence reordered or lost array values"
    }finally{
        Remove-DiscoveryFixture $root
    }
}
Run-Test "Local refresh and remote review use a sanitized persistent snapshot without remote authentication" {
    $root=Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString("N"))
    foreach($dir in @("config","data","reports")){New-Item -ItemType Directory (Join-Path $root $dir) -Force | Out-Null}
    try{
        Set-DiscoverySdkFixture $root
        $f=New-OnboardingFixture
        Copy-Item (Join-Path $PSScriptRoot "..\config\model-policy.json") (Join-Path $root "config")
        $f.CapabilityCatalog | ConvertTo-Json -Depth 15 | Set-Content (Join-Path $root "config\model-capabilities.json")
        $f.AliasConfig | ConvertTo-Json -Depth 15 | Set-Content (Join-Path $root "config\model-ranking-aliases.json")
        $f.PricingAliasConfig | ConvertTo-Json -Depth 15 | Set-Content (Join-Path $root "config\model-pricing-aliases.json")
        ConvertTo-Json -InputObject @(@{key="quick";model="old";effort="low";context="default"}) | Set-Content (Join-Path $root "task-profiles.json")
        $path=Join-Path $root "data\model-discovery-snapshot.json"
        Update-LocalModelDiscovery -RepoRoot $root @fixtureSdkIo -RuntimeProbe {$f.RuntimeCatalog} -HelpProbe {$f.Availability} -LifecycleProbe {$f.Availability.lifecycle} -NowUtc $now | Out-Null
        $before=Get-Content $path -Raw
        $failed=$false
        try{
            Update-LocalModelDiscovery -RepoRoot $root @fixtureSdkIo -RuntimeProbe {@{status="error";authenticated=$false;models=@();message="fixture outage"}} `
                -HelpProbe {$f.Availability} -LifecycleProbe {$f.Availability.lifecycle} -NowUtc $now | Out-Null
        }catch{$failed=$true}
        Assert-True ($failed -and (Get-Content $path -Raw) -ceq $before) "Failed refresh replaced good snapshot"
        foreach($lifecycle in @(
            @{status="error";message="fixture retirement outage"},
            @{status="ok";sourceUrl=$script:GitHubModelLifecycleUrl;fetchedAtUtc=$now.ToString("o");models=@{}}
        )){
            $failed=$false
            try{
                Update-LocalModelDiscovery -RepoRoot $root @fixtureSdkIo -RuntimeProbe {$f.RuntimeCatalog} -HelpProbe {$f.Availability} `
                    -LifecycleProbe {$lifecycle} -NowUtc $now | Out-Null
            }catch{$failed=$true}
            Assert-True ($failed -and (Get-Content $path -Raw) -ceq $before) "Retirement failure overwrote or renewed valid metadata"
        }
        function Get-RuntimeModelCatalog {throw "Remote review must not authenticate"}
        function Get-ModelAvailability {throw "Remote review must not discover accounts"}
        function Get-ModelLifecycleData {throw "Remote review must consume recorded lifecycle evidence"}
        foreach($days in @(1,2,7)){
            $r=Invoke-TaskProfileReview -RepoRoot $root -Sources $f.Sources -FetchPricing {param($u)$f.PricingFetch} -ForceImmediateApply -RequireFreshDiscovery -NowUtc $now.AddDays($days)
            Assert-True ($r.results[0].finalModel -eq "future-1.0") "Committed local metadata not used"
            $caps=Get-ModelCapabilitiesCatalog (Join-Path $root "config\model-capabilities.json")
            Assert-True ($caps.models["future-1.0"].asOf -eq "2026-09-23Z") "Remote review renewed capability age"
            Assert-True ((Get-Content $path -Raw) -ceq $before) "Review rewrote local observation"
        }
        $f.Sources.artificialAnalysis.models["old-low"].intelligenceIndex=100
        $r=Invoke-TaskProfileReview -RepoRoot $root -Sources $f.Sources -FetchPricing {param($u)$f.PricingFetch} -ForceImmediateApply -NowUtc $now.AddDays(7).AddSeconds(1)
        Assert-True (-not $r.results[0].resolution.applied -and $r.onboarding.discoverySnapshot.status -eq "expired") "Force bypassed expiry"
        foreach($json in @("{broken","", "null")){
            Set-Content $path $json
            $r=Invoke-TaskProfileReview -RepoRoot $root -Sources $f.Sources -FetchPricing {param($u)$f.PricingFetch} -ForceImmediateApply -NowUtc $now
            Assert-True (-not $r.results[0].resolution.applied -and $r.onboarding.discoverySnapshot.status -eq "invalid") "Malformed snapshot authorized changes"
        }
        Remove-Item -LiteralPath $path
        $r=Invoke-TaskProfileReview -RepoRoot $root -Sources $f.Sources -FetchPricing {param($u)$f.PricingFetch} -ForceImmediateApply -NowUtc $now
        Assert-True (-not $r.results[0].resolution.applied -and $r.onboarding.discoverySnapshot.status -eq "missing") "Missing snapshot authorized changes"
        Assert-True (@($r.needsAttention | Where-Object {$_.stage -eq "Model onboarding" -and $_.subject -eq "quick"}).Count -eq 1) "Missing discovery froze the profile without an actionable incomplete-assessment outcome"
        $report=Get-Content (Join-Path $root "reports\task-profile-review.md") -Raw
        Assert-True ($report.Contains("not live-verified") -and $report.Contains("7 days")) "Recorded availability presented as live"
        $future=ConvertFrom-JsonAsHashtableCompat $before
        $future.observedAtUtc=$now.AddDays(1).ToString("o")
        $future.runtime.fetchedAtUtc=$future.observedAtUtc
        foreach($case in @(
            @{status="expired";json=$before;at=$now.AddDays(7).AddSeconds(1)},
            @{status="invalid";json="{broken";at=$now},
            @{status="invalid";json=($future | ConvertTo-Json -Depth 15);at=$now},
            @{status="missing";json=$null;at=$now}
        )){
            if($null -eq $case.json){
                if(Test-Path -LiteralPath $path){Remove-Item -LiteralPath $path}
            }else{Set-Content -LiteralPath $path -Value $case.json}
            $filesBefore=@(Get-ChildItem -LiteralPath $root -File -Recurse | Get-FileHash | Select-Object Path,Hash)
            foreach($force in @($false,$true)){
                $message=$null
                try{
                    Invoke-TaskProfileReview -RepoRoot $root -Sources $f.Sources -FetchPricing {param($u)$f.PricingFetch} `
                        -RequireFreshDiscovery -ForceImmediateApply:$force -NowUtc $case.at | Out-Null
                }catch{$message=$_.Exception.Message}
                Assert-True ($null -ne $message -and $message.Contains("snapshot is $($case.status)") -and
                    $message.Contains("refresh-model-catalog.ps1") -and $message.Contains("commit and push")) "Strict review did not fail with actionable discovery guidance"
                $filesAfter=@(Get-ChildItem -LiteralPath $root -File -Recurse | Get-FileHash | Select-Object Path,Hash)
                Assert-True ((Get-ModelDataFingerprint $filesBefore) -eq (Get-ModelDataFingerprint $filesAfter)) "Strict discovery failure wrote review files"
            }
        }
    }finally{
        Remove-DiscoveryFixture $root
    }
}
Run-Test "Strict review entry point exits nonzero before fetching or writing when discovery is unusable" {
    $root=Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString("N"))
    foreach($dir in @("scripts","config","data")){New-Item -ItemType Directory (Join-Path $root $dir) -Force | Out-Null}
    try{
        Get-ChildItem -LiteralPath $PSScriptRoot -Filter "*.ps1" -File | Copy-Item -Destination (Join-Path $root "scripts")
        Copy-Item (Join-Path $PSScriptRoot "..\config\model-policy.json") (Join-Path $root "config")
        $f=New-OnboardingFixture
        $snapshot=New-ModelDiscoverySnapshot $f.Availability $f.RuntimeCatalog
        $expired=[datetime]::UtcNow.AddDays(-8).ToString("o")
        $snapshot.observedAtUtc=$expired
        $snapshot.runtime.fetchedAtUtc=$expired
        $snapshot.lifecycle.fetchedAtUtc=$expired
        $path=Join-Path $root "data\model-discovery-snapshot.json"
        foreach($case in @(
            @{status="missing";json=$null},
            @{status="invalid";json="{broken"},
            @{status="expired";json=($snapshot | ConvertTo-Json -Depth 15)}
        )){
            if($null -ne $case.json){Set-Content -LiteralPath $path -Value $case.json}
            $output=(& (Get-Process -Id $PID).Path -NoProfile -File (Join-Path $root "scripts\review-task-profiles.ps1") -RequireFreshDiscovery 2>&1 | Out-String)
            Assert-True ($LASTEXITCODE -ne 0) "Strict command returned success for $($case.status) discovery"
            Assert-True ($output.Contains("snapshot is $($case.status)") -and $output.Contains("refresh-model-catalog.ps1")) "Strict command lost actionable discovery error"
        }
        Assert-True (-not (Test-Path (Join-Path $root "reports")) -and
            -not (Test-Path (Join-Path $root "data\model-pricing-snapshot.json"))) "Strict command wrote results"
    }finally{
        foreach($file in @(Get-ChildItem -LiteralPath $root -File -Recurse)){Remove-Item -LiteralPath $file.FullName}
        foreach($dir in @("scripts","config","data")){Remove-Item -LiteralPath (Join-Path $root $dir)}
        Remove-Item -LiteralPath $root
    }
}
& node --test (Join-Path $PSScriptRoot "test-runtime-models.mjs")
if($LASTEXITCODE -ne 0){$script:Failed++}
if($script:Failed){exit 1}
