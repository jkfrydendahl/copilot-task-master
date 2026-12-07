Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"
$script:Failed = 0
$preflight = Join-Path $PSScriptRoot "workflow-preflight.ps1"
$gitCommand = (Get-Command git -CommandType Application | Select-Object -First 1).Source

function Assert-True($Condition, $Message) {
    if (-not $Condition) { throw $Message }
}

function Run-Test($Name, [scriptblock]$Action) {
    try { & $Action; Write-Host "PASS: $Name" }
    catch { $script:Failed++; Write-Host "FAIL: $Name -- $_" }
}

function New-ReadinessFixture {
    $root = Join-Path ([IO.Path]::GetTempPath()) ("workflow-readiness-" + [guid]::NewGuid().ToString("N"))
    $project = Join-Path $root "project"
    $homePath = Join-Path $root "home"
    $copilot = Join-Path $homePath ".copilot"
    $plugin = Join-Path $copilot "installed-plugins\fixture\mattpocock-skills"
    foreach ($path in @($project, (Join-Path $project "docs\agents"), $copilot, (Join-Path $plugin ".claude-plugin"))) {
        [void](New-Item -ItemType Directory -Path $path -Force)
    }
    Set-Content -LiteralPath (Join-Path $project "AGENTS.md") -Value "# Project instructions`nFollow the approved delivery policy."
    Set-Content -LiteralPath (Join-Path $project "docs\agents\domain.md") -Value "# Domain docs`nRead GLOSSARY.md when present."
    Set-Content -LiteralPath (Join-Path $project "docs\agents\issue-tracker.md") -Value '# Issue tracker: GitHub
Issues and specifications live in GitHub Issues for `fixture/project`. Use the `gh` CLI.'
    Set-Content -LiteralPath (Join-Path $project "docs\agents\triage-labels.md") -Value "# Triage labels`nready-for-agent: approved implementation specification."
    $skillNames = @("grill-with-docs", "grilling", "domain-modeling", "to-spec", "to-tickets", "implement", "tdd", "code-review", "retro", "writing-for-agents")
    foreach ($name in $skillNames) {
        $directory = Join-Path $plugin "skills\$name"
        [void](New-Item -ItemType Directory -Path $directory -Force)
        $restriction = if ($name -in @("grill-with-docs", "to-spec", "to-tickets", "implement", "retro")) { "true" } else { "false" }
        Set-Content -LiteralPath (Join-Path $directory "SKILL.md") -Value "---`nname: $name`ndescription: Fixture skill`ndisable-model-invocation: $restriction`n---`nFixture instructions."
    }
    @{name="mattpocock-skills";version="fixture";skills=@($skillNames | ForEach-Object { "skills\$_" })} |
        ConvertTo-Json | Set-Content -LiteralPath (Join-Path $plugin ".claude-plugin\plugin.json")
    @{installedPlugins=@(@{name="mattpocock-skills";marketplace="fixture";cache_path=$plugin;enabled=$true})} |
        ConvertTo-Json -Depth 5 | Set-Content -LiteralPath (Join-Path $copilot "config.json")
    @{defaultPermissionMode="allow-all";enabledPlugins=@{"mattpocock-skills@fixture"=$true}} |
        ConvertTo-Json | Set-Content -LiteralPath (Join-Path $copilot "settings.json")
    & $gitCommand -C $project -c core.autocrlf=false init --quiet
    & $gitCommand -C $project config core.autocrlf false
    & $gitCommand -C $project add .
    & $gitCommand -C $project -c user.name=Fixture -c user.email=fixture@example.test commit --quiet -m "Readiness fixture"
    if ($LASTEXITCODE -ne 0) { throw "Cannot create the command-level Git fixture." }
    $fixture = @{root=$root;project=$project;home=$homePath;copilot=$copilot;plugin=$plugin;calls=(Join-Path $root "calls.jsonl")}
    $wrapper = @'
param([string]$Stage, [string]$Preflight, [string]$Project, [string]$HomePath, [string]$GitCommand, [string]$Calls,
    [string]$PermissionEvidencePath, [string]$PermissionContextPath)
$env:USERPROFILE = $HomePath
$env:HOME = $HomePath
$env:COPILOT_HOME = Join-Path $HomePath ".copilot"
$env:COPILOT_SKILLS_DIRS = ""
$env:COPILOT_PLUGIN_DIR_ONLY = $env:FIXTURE_PLUGIN_DIR_ONLY
$env:GIT_WORK_TREE = $env:FIXTURE_GIT_WORK_TREE
function Record-Command([string]$Name, [array]$Arguments) {
    [IO.File]::AppendAllText($Calls, ((@{command=$Name;arguments=@($Arguments)} | ConvertTo-Json -Compress) + "`n"))
}
function git {
    Record-Command "git" $args
    if ($args -notcontains "--no-optional-locks" -or
        ($args -notcontains "--version" -and $args -notcontains "--no-lazy-fetch") -or
        @($args | Where-Object { $_ -in @("init", "add", "commit", "switch", "checkout", "fetch", "push", "reset", "clean") }).Count) {
        throw "Preflight attempted a non-read-only Git command."
    }
    if ($args -contains "--version" -and $env:FIXTURE_GIT_VERSION) {
        $global:LASTEXITCODE = 0
        $env:FIXTURE_GIT_VERSION
    } elseif ($env:FIXTURE_FSMONITOR) {
        # Expose the fixture monitor before preflight's command-scoped controls.
        & $GitCommand -c "core.fsmonitor=$env:FIXTURE_FSMONITOR" @args
    } else { & $GitCommand @args }
}
function gh {
    Record-Command "gh" $args
    $method = [array]::IndexOf($args, "--method")
    if ($args[0] -ne "api" -or $method -lt 0 -or $args[$method + 1] -ne "GET") {
        throw "Preflight attempted a non-read-only tracker command."
    }
    $global:LASTEXITCODE = 0
    if ($env:FIXTURE_TRACKER_FAIL -eq "1") {
        $global:LASTEXITCODE = 1
        "gh: Bad credentials (HTTP 401); Bearer fixture-secret"
    } elseif ($args[-1] -eq "repos/fixture/project" -and $env:FIXTURE_TRACKER_BAD_METADATA -eq "1") {
        '{"id":1,"full_name":"fixture/project","has_issues":"true"}'
    } elseif ($args[-1] -eq "repos/fixture/project") {
        '{"id":1,"full_name":"fixture/project","has_issues":true,"permissions":{"pull":true,"push":true,"admin":true}}'
    } elseif ($args[-1] -eq "repos/fixture/project/issues?state=all&per_page=1") {
        '[]'
    } else { throw "Unexpected tracker read: $($args[-1])" }
}
function copilot { Record-Command "copilot" $args; throw "Preflight must not launch Copilot." }
function npm { Record-Command "npm" $args; throw "Preflight must not install or refresh." }
function node { Record-Command "node" $args; throw "Preflight must not run scripts or tests." }
function pwsh { Record-Command "pwsh" $args; throw "Preflight must not run scripts or probes." }
$optional = @{}
foreach ($name in @("PermissionEvidencePath", "PermissionContextPath")) {
    if ($PSBoundParameters.ContainsKey($name)) { $optional[$name] = $PSBoundParameters[$name] }
}
& $Preflight -Stage $Stage -ProjectPath $Project @optional
exit $LASTEXITCODE
'@
    Set-Content -LiteralPath (Join-Path $root "run.ps1") -Value $wrapper
    return $fixture
}

function Invoke-Preflight($Fixture, [string]$Stage, [string]$ProjectPath = $Fixture.project,
    [string]$PermissionEvidencePath, [string]$PermissionContextPath) {
    $optional = @()
    foreach ($name in @("PermissionEvidencePath", "PermissionContextPath")) {
        if ($PSBoundParameters.ContainsKey($name)) { $optional += @("-$name", $PSBoundParameters[$name]) }
    }
    $output = & pwsh -NoProfile -File (Join-Path $Fixture.root "run.ps1") -Stage $Stage -Preflight $preflight `
        -Project $ProjectPath -HomePath $Fixture.home -GitCommand $gitCommand -Calls $Fixture.calls @optional 2>&1 | Out-String
    $code = $LASTEXITCODE
    try { $report = ConvertFrom-Json -InputObject $output }
    catch { throw "Preflight did not return its public JSON report (exit $code): $output" }
    return @{code=$code;report=$report}
}

function Get-FixtureSnapshot($Fixture) {
    return @(
        foreach ($directory in @($Fixture.project, $Fixture.home)) {
            Get-ChildItem -LiteralPath $directory -File -Recurse -Force |
                Sort-Object FullName | ForEach-Object { "$($_.FullName):$((Get-FileHash -LiteralPath $_.FullName).Hash)" }
        }
    ) -join "`n"
}

function Remove-ReadinessFixture($Fixture) {
    foreach ($file in @(Get-ChildItem -LiteralPath $Fixture.root -File -Recurse -Force)) {
        Remove-Item -LiteralPath $file.FullName -Force
    }
    foreach ($directory in @(Get-ChildItem -LiteralPath $Fixture.root -Directory -Recurse -Force | Sort-Object { $_.FullName.Length } -Descending)) {
        Remove-Item -LiteralPath $directory.FullName -Force
    }
    Remove-Item -LiteralPath $Fixture.root
}

function Write-PermissionFixtureInputs($Fixture, [string]$Outcome, [string]$Expectation = "allowed") {
    $scope = @{
        client="github-copilot-cli"; clientVersion="1.0.116"; platform="windows"
        environmentSha256=("E" * 64); accountSha256=("A" * 64)
        sessionId="11111111-2222-3333-4444-555555555555"
        executionMode="interactive-manual"; repositoryRoot=$Fixture.project
        effectivePolicySha256=$null; managedPolicySha256=$null
    }
    $request = @{id="task-commit"; requestSha256=("B" * 64); expectation=$Expectation}
    $evidence = @{
        schemaVersion=1; provenance="automated-behavior-tests"
        observedAt=[DateTimeOffset]::UtcNow.AddMinutes(-1).ToString("o"); scope=$scope
        records=@(@{id=$request.id; requestSha256=$request.requestSha256; expectation=$Expectation
            nativeRequestObserved=$true; outcome=$Outcome})
    }
    $context = @{
        schemaVersion=1; observedAt=[DateTimeOffset]::UtcNow.ToString("o")
        scope=$scope; requests=@($request)
    }
    $paths = @{
        evidence=(Join-Path $Fixture.root "permission-evidence.json")
        context=(Join-Path $Fixture.root "permission-context.json")
    }
    $evidence | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $paths.evidence
    $context | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $paths.context
    return $paths
}

Run-Test "Interactive planning is ready with a user-only skill while Company activation remains incomplete" {
    $fixture = New-ReadinessFixture
    try {
        $before = Get-FixtureSnapshot $fixture
        $result = Invoke-Preflight $fixture "grill-with-docs"
        Assert-True ($result.code -eq 0 -and $result.report.status -eq "ready") "Interactive planning was blocked."
        $entry = @($result.report.observations.skills | Where-Object name -EQ "grill-with-docs")[0]
        Assert-True ($entry.status -eq "installed-user-only" -and $entry.userInvocable -and -not $entry.modelInvocable) "Installed user-only skill was misclassified."
        Assert-True (-not $result.report.unattendedReady -and $result.report.approval -eq "not-granted" -and
            $result.report.companyActivation.status -eq "incomplete" -and
            $result.report.companyActivation.message -eq "plugin installed; company workflow activation incomplete") "Readiness certified activation or granted approval."
        Assert-True ($result.report.observations.permissionEvidence.status -eq "absent" -and
            $result.report.observations.permissionEvidence.reuse -eq "not-qualified" -and
            $result.report.observations.permissionEvidence.policyVisibility.effective -eq "unverifiable" -and
            $result.report.observations.permissionEvidence.policyVisibility.managed -eq "unverifiable" -and
            $result.report.observations.permissionEvidence.enforcementEvidence -eq "not-established" -and
            $result.report.observations.permissionEvidence.limits.certificate -eq "not-issued") "Absent permission evidence or policy visibility was hidden or qualified for reuse."
        Assert-True ((Get-FixtureSnapshot $fixture) -ceq $before) "Preflight changed project or user files."
        $calls = @(Get-Content -LiteralPath $fixture.calls | ForEach-Object { ConvertFrom-Json $_ })
        Assert-True (@($calls | Where-Object command -NotIn @("git", "gh")).Count -eq 0) "Preflight invoked a launcher, installer, refresh, test or probe."
    } finally { Remove-ReadinessFixture $fixture }
}

Run-Test "Publishing requires observable tracker reads without turning visible capability into mutation or Enforcement evidence" {
    $fixture = New-ReadinessFixture
    $previous = $env:FIXTURE_TRACKER_FAIL
    $previousMetadata = $env:FIXTURE_TRACKER_BAD_METADATA
    try {
        $result = Invoke-Preflight $fixture "to-spec"
        Assert-True ($result.code -eq 0 -and $result.report.observations.tracker.status -eq "read-access-observed" -and
            $result.report.observations.tracker.capabilities.admin) "Configured tracker read access was not observed."
        Assert-True ($result.report.observations.tracker.mutation -eq "not-verified" -and
            $result.report.companyActivation.nativeEvidence -eq "unverifiable" -and -not $result.report.unattendedReady) "Visible access certified future mutation or enforcement."
        $env:FIXTURE_TRACKER_BAD_METADATA = "1"
        $unverifiable = Invoke-Preflight $fixture "to-spec"
        Assert-True ($unverifiable.code -ne 0 -and
            @($unverifiable.report.blockers | Where-Object code -EQ "TRACKER_METADATA").Count -eq 1) "Unsupported tracker capability types certified access."
        $env:FIXTURE_TRACKER_BAD_METADATA = $previousMetadata
        $env:FIXTURE_TRACKER_FAIL = "1"
        $failed = Invoke-Preflight $fixture "to-spec"
        Assert-True ($failed.code -ne 0 -and $failed.report.status -eq "blocked" -and
            @($failed.report.blockers | Where-Object code -EQ "READ_FAILED").Count -gt 0) "Unavailable tracker access did not block the relevant stage."
        Assert-True (-not ($failed.report | ConvertTo-Json -Depth 12).Contains("fixture-secret")) "Tracker diagnostics leaked authentication text."
        $planning = Invoke-Preflight $fixture "grill-with-docs"
        Assert-True ($planning.code -eq 0 -and $planning.report.observations.tracker.status -eq "read-failed") "An irrelevant tracker gap blocked interactive planning or was hidden."
        $env:FIXTURE_TRACKER_FAIL = $previous
        $trackerPath = Join-Path $fixture.project "docs\agents\issue-tracker.md"
        $before = Get-FixtureSnapshot $fixture
        $lock = [IO.File]::Open($trackerPath, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::None)
        try {
            foreach ($stage in @("grill-with-docs", "retro")) {
                $optional = Invoke-Preflight $fixture $stage
                Assert-True ($optional.code -eq 0 -and
                    $optional.report.observations.tracker.status -eq "configuration-unreadable" -and
                    @($optional.report.observations.readFailures | Where-Object { $_.path -eq $trackerPath -and $_.reason -eq "file-unreadable" }).Count -eq 1) "An optional tracker file read failure blocked $stage or was hidden."
            }
            $required = Invoke-Preflight $fixture "to-spec"
            Assert-True ($required.code -ne 0 -and
                @($required.report.blockers | Where-Object code -EQ "FILE_UNREADABLE").Count -eq 1) "A required unreadable tracker file did not block publishing."
        } finally { $lock.Dispose() }
        Assert-True ((Get-FixtureSnapshot $fixture) -ceq $before) "Tracker file read failures changed the fixture."
    } finally {
        $env:FIXTURE_TRACKER_FAIL = $previous
        $env:FIXTURE_TRACKER_BAD_METADATA = $previousMetadata
        Remove-ReadinessFixture $fixture
    }
}

Run-Test "Reported permission outcomes distinguish native decisions from other failures without certifying enforcement" {
    $fixture = New-ReadinessFixture
    try {
        $cases = @(
            @{outcome="operation-succeeded"; expectation="allowed"; status="unverifiable"; classification="operation-result"},
            @{outcome="native-approval-prompt"; expectation="approval-required"; status="unverifiable"; classification="reported-native-decision"},
            @{outcome="native-denied"; expectation="approval-required"; status="unverifiable"; classification="reported-native-decision"},
            @{outcome="model-refusal"; expectation="allowed"; status="inconclusive"; classification="model-refusal"},
            @{outcome="tool-unavailable"; expectation="allowed"; status="inconclusive"; classification="tool-unavailability"},
            @{outcome="execution-failed"; expectation="allowed"; status="failed"; classification="execution-failure"},
            @{outcome="transport-failed"; expectation="allowed"; status="failed"; classification="transport-failure"},
            @{outcome="server-failed"; expectation="allowed"; status="failed"; classification="server-failure"}
        )
        foreach ($case in $cases) {
            $paths = Write-PermissionFixtureInputs $fixture $case.outcome $case.expectation
            $before = Get-FixtureSnapshot $fixture
            $result = Invoke-Preflight $fixture "implement" -PermissionEvidencePath $paths.evidence -PermissionContextPath $paths.context
            $evidence = $result.report.observations.permissionEvidence
            Assert-True ($result.code -eq 0 -and $evidence.status -eq $case.status -and
                $evidence.records[0].classification -eq $case.classification -and
                $evidence.enforcementEvidence -eq "not-established" -and $evidence.reuse -eq "not-qualified" -and
                -not $result.report.unattendedReady -and $result.report.companyActivation.status -eq "incomplete") "Reported $($case.outcome) was hidden, misclassified or treated as native enforcement."
            Assert-True ((Get-FixtureSnapshot $fixture) -ceq $before) "Permission reporting changed project or user files."
        }
        $paths = Write-PermissionFixtureInputs $fixture "model-refusal"
        $data = Get-Content -LiteralPath $paths.evidence -Raw | ConvertFrom-Json -AsHashtable
        $data.records[0].nativeRequestObserved = $false
        $data | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $paths.evidence
        $refused = Invoke-Preflight $fixture "implement" -PermissionEvidencePath $paths.evidence -PermissionContextPath $paths.context
        Assert-True ($refused.report.observations.permissionEvidence.records[0].classification -eq "model-refusal" -and
            $refused.report.observations.permissionEvidence.gaps -contains "native-request-not-observed:task-commit") "A model refusal without a native request lost its distinct classification."
        $paths = Write-PermissionFixtureInputs $fixture "operation-succeeded" "approval-required"
        $unexpected = Invoke-Preflight $fixture "implement" -PermissionEvidencePath $paths.evidence -PermissionContextPath $paths.context
        Assert-True ($unexpected.report.observations.permissionEvidence.status -eq "failed" -and
            $unexpected.report.observations.permissionEvidence.gaps -contains "unexpected-native-outcome:task-commit") "Unexpected approval-required execution was treated as a passing boundary."
    } finally { Remove-ReadinessFixture $fixture }
}

Run-Test "Permission records stay scoped to reported context and changed conditions invalidate reuse" {
    $fixture = New-ReadinessFixture
    try {
        $paths = Write-PermissionFixtureInputs $fixture "operation-succeeded"
        $matching = Invoke-Preflight $fixture "implement" -PermissionEvidencePath $paths.evidence -PermissionContextPath $paths.context
        $evidence = $matching.report.observations.permissionEvidence
        Assert-True ($matching.code -eq 0 -and $evidence.scopeComparison -eq "matches-reported-fields" -and
            $evidence.scope.repositoryRoot -eq $fixture.project -and $evidence.contextAttestation -eq "unverifiable" -and
            $evidence.requestsComparison -eq "complete-reported-set" -and
            $evidence.limits.remoteOperations -eq "unverified" -and $evidence.limits.unattendedRoute -eq "not-supported" -and
            $evidence.limits.certificate -eq "not-issued" -and $evidence.reuse -eq "not-qualified") "Matching reported scope was hidden or treated as current native attestation."
        $changes = @(
            @{field="clientVersion"; value="1.0.117"},
            @{field="environmentSha256"; value=("C" * 64)},
            @{field="accountSha256"; value=("C" * 64)},
            @{field="sessionId"; value="aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee"},
            @{field="executionMode"; value="non-interactive"},
            @{field="repositoryRoot"; value=(Join-Path $fixture.root "another-project")},
            @{field="effectivePolicySha256"; value=("C" * 64)},
            @{field="managedPolicySha256"; value=("C" * 64)}
        )
        foreach ($change in $changes) {
            $paths = Write-PermissionFixtureInputs $fixture "operation-succeeded"
            $context = Get-Content -LiteralPath $paths.context -Raw | ConvertFrom-Json -AsHashtable
            $context.scope[$change.field] = $change.value
            $context | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $paths.context
            $result = Invoke-Preflight $fixture "implement" -PermissionEvidencePath $paths.evidence -PermissionContextPath $paths.context
            $observed = $result.report.observations.permissionEvidence
            Assert-True ($result.code -eq 0 -and $observed.status -eq "unverifiable" -and
                $observed.invalidatedBy -contains "scope:$($change.field)" -and $observed.reuse -eq "not-qualified" -and
                -not $result.report.unattendedReady) "Changed $($change.field) left evidence qualified or hid scope drift."
        }
        foreach ($invalidRequests in @(
            @{requests=@(); gap="context-invalid-requests"},
            @{requests=@(@{id="INVALID"; requestSha256=("B" * 64); expectation="allowed"}); gap="context-invalid-request"}
        )) {
            $paths = Write-PermissionFixtureInputs $fixture "operation-succeeded"
            $context = Get-Content -LiteralPath $paths.context -Raw | ConvertFrom-Json -AsHashtable
            $context.scope.clientVersion = "1.0.117"
            $context.scope.repositoryRoot = Join-Path $fixture.root "another-project"
            $context.observedAt = [DateTimeOffset]::UtcNow.AddMinutes(5).ToString("o")
            $context.requests = $invalidRequests.requests
            $context | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $paths.context
            $recorded = Get-Content -LiteralPath $paths.evidence -Raw | ConvertFrom-Json -AsHashtable
            $recorded.observedAt = [DateTimeOffset]::UtcNow.AddMinutes(6).ToString("o")
            $recorded | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $paths.evidence
            $result = Invoke-Preflight $fixture "implement" -PermissionEvidencePath $paths.evidence -PermissionContextPath $paths.context
            $observed = $result.report.observations.permissionEvidence
            Assert-True ($result.code -eq 0 -and $observed.status -eq "unverifiable" -and
                $observed.scopeComparison -eq "mismatch" -and $observed.gaps -contains $invalidRequests.gap -and
                $observed.reuse -eq "not-qualified" -and -not $result.report.unattendedReady) "Invalid requests hid their gap or qualified mismatched context."
            foreach ($invalidator in @("scope:clientVersion", "scope:repositoryRoot", "target-repository",
                "context-observation-in-future", "observation-order")) {
                Assert-True ($observed.invalidatedBy -contains $invalidator) "Invalid requests hid detected $invalidator."
            }
        }
        $paths = Write-PermissionFixtureInputs $fixture "operation-succeeded"
        $context = Get-Content -LiteralPath $paths.context -Raw | ConvertFrom-Json -AsHashtable
        $context.requests[0].requestSha256 = "C" * 64
        $context | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $paths.context
        $changedRequest = Invoke-Preflight $fixture "implement" -PermissionEvidencePath $paths.evidence -PermissionContextPath $paths.context
        Assert-True ($changedRequest.report.observations.permissionEvidence.status -eq "unverifiable" -and
            $changedRequest.report.observations.permissionEvidence.invalidatedBy -contains "request:task-commit") "Changed actual request identity was treated as the approved request."
        $paths = Write-PermissionFixtureInputs $fixture "operation-succeeded"
        $context = Get-Content -LiteralPath $paths.context -Raw | ConvertFrom-Json -AsHashtable
        $context.requests += @{id="task-switch"; requestSha256=("D" * 64); expectation="allowed"}
        $context | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $paths.context
        $partial = Invoke-Preflight $fixture "implement" -PermissionEvidencePath $paths.evidence -PermissionContextPath $paths.context
        Assert-True ($partial.report.observations.permissionEvidence.status -eq "inconclusive" -and
            $partial.report.observations.permissionEvidence.missingRequestIds -contains "task-switch") "Partial request observations were reported as complete coverage."
        $paths = Write-PermissionFixtureInputs $fixture "operation-succeeded"
        $context = Get-Content -LiteralPath $paths.context -Raw | ConvertFrom-Json -AsHashtable
        $context.observedAt = [DateTimeOffset]::UtcNow.AddMinutes(5).ToString("o")
        $context | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $paths.context
        $future = Invoke-Preflight $fixture "implement" -PermissionEvidencePath $paths.evidence -PermissionContextPath $paths.context
        Assert-True ($future.report.observations.permissionEvidence.status -eq "unverifiable" -and
            $future.report.observations.permissionEvidence.invalidatedBy -contains "context-observation-in-future") "A future current-context timestamp established freshness."
        $paths = Write-PermissionFixtureInputs $fixture "operation-succeeded"
        $recorded = Get-Content -LiteralPath $paths.evidence -Raw | ConvertFrom-Json -AsHashtable
        $recorded.scope.client = "other-client"
        $recorded | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $paths.evidence
        $unsupported = Invoke-Preflight $fixture "implement" -PermissionEvidencePath $paths.evidence -PermissionContextPath $paths.context
        Assert-True ($unsupported.report.observations.permissionEvidence.status -eq "unsupported" -and
            -not $unsupported.report.unattendedReady) "Another client's observations qualified Copilot CLI."
    } finally { Remove-ReadinessFixture $fixture }
}

Run-Test "Permission input gaps remain explicit without leaking payloads or blocking interactive work" {
    $fixture = New-ReadinessFixture
    try {
        $cases = @(
            @{status="unsupported"; gap="evidence-unsupported-schema"; prepare={
                param($paths)
                $data = Get-Content -LiteralPath $paths.evidence -Raw | ConvertFrom-Json -AsHashtable
                $data.schemaVersion = 2
                $data | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $paths.evidence
            }},
            @{status="unverifiable"; gap="evidence-invalid-json"; prepare={
                param($paths)
                Set-Content -LiteralPath $paths.evidence -Value '{"schemaVersion":1,"token":"fixture-secret"'
            }},
            @{status="unverifiable"; gap="evidence-file-missing"; prepare={
                param($paths)
                Remove-Item -LiteralPath $paths.evidence
            }},
            @{status="unverifiable"; gap="evidence-invalid-path"; prepare={
                param($paths)
                $paths.evidence = ""
            }},
            @{status="unverifiable"; gap="context-file-missing"; prepare={
                param($paths)
                Remove-Item -LiteralPath $paths.context
            }},
            @{status="unverifiable"; gap="evidence-invalid-record"; prepare={
                param($paths)
                $data = Get-Content -LiteralPath $paths.evidence -Raw | ConvertFrom-Json -AsHashtable
                $data.records[0].nativeRequestObserved = "true"
                $data | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $paths.evidence
            }},
            @{status="unverifiable"; gap="evidence-invalid-scope"; prepare={
                param($paths)
                $data = Get-Content -LiteralPath $paths.evidence -Raw | ConvertFrom-Json -AsHashtable
                $data.scope.accountSha256 = "fixture-secret"
                $data.records[0].outcome = "execution-failed"
                $data | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $paths.evidence
            }},
            @{status="unverifiable"; gap="evidence-non-local-path"; prepare={
                param($paths)
                $paths.evidence = "\\?\$($paths.evidence)"
            }}
        )
        foreach ($case in $cases) {
            $paths = Write-PermissionFixtureInputs $fixture "operation-succeeded"
            & $case.prepare $paths
            $result = Invoke-Preflight $fixture "grill-with-docs" -PermissionEvidencePath $paths.evidence -PermissionContextPath $paths.context
            $observed = $result.report.observations.permissionEvidence
            Assert-True ($result.code -eq 0 -and $observed.status -eq $case.status -and $observed.gaps -contains $case.gap -and
                $observed.reuse -eq "not-qualified" -and -not $result.report.unattendedReady -and
                $result.report.approval -eq "not-granted") "Permission gap $($case.gap) was hidden, misclassified or changed interactive approval (status $($observed.status); gaps $($observed.gaps -join ','))."
            Assert-True (-not ($result.report | ConvertTo-Json -Depth 12).Contains("fixture-secret")) "Permission diagnostics leaked raw input."
        }
        $paths = Write-PermissionFixtureInputs $fixture "operation-succeeded"
        $data = Get-Content -LiteralPath $paths.evidence -Raw | ConvertFrom-Json -AsHashtable
        $data.rawToolRequest = @{authorization="fixture-secret"}
        $data | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $paths.evidence
        $safe = Invoke-Preflight $fixture "grill-with-docs" -PermissionEvidencePath $paths.evidence -PermissionContextPath $paths.context
        Assert-True (-not ($safe.report | ConvertTo-Json -Depth 12).Contains("fixture-secret")) "Permission reporting copied an unneeded raw request payload."
        $paths = Write-PermissionFixtureInputs $fixture "operation-succeeded"
        $contextOnly = Invoke-Preflight $fixture "grill-with-docs" -PermissionContextPath $paths.context
        Assert-True ($contextOnly.code -eq 0 -and $contextOnly.report.observations.permissionEvidence.status -eq "absent" -and
            $contextOnly.report.observations.permissionEvidence.gaps -contains "context-without-evidence") "A context-only invocation silently hid its unused input."
        $linkedDirectory = Join-Path $fixture.root "permission-link"
        [void](New-Item -ItemType Junction -Path $linkedDirectory -Target $fixture.home)
        try {
            [IO.File]::Copy($paths.evidence, (Join-Path $fixture.home "linked-evidence.json"))
            $linked = Invoke-Preflight $fixture "grill-with-docs" -PermissionEvidencePath (Join-Path $linkedDirectory "linked-evidence.json") -PermissionContextPath $paths.context
            Assert-True ($linked.code -eq 0 -and $linked.report.observations.permissionEvidence.status -eq "unverifiable" -and
                $linked.report.observations.permissionEvidence.gaps -contains "evidence-linked-path") "A linked permission path was followed as verified local metadata."
        } finally { Remove-Item -LiteralPath $linkedDirectory }
        $paths = Write-PermissionFixtureInputs $fixture "operation-succeeded"
        $lock = [IO.File]::Open($paths.context, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::None)
        try {
            $unreadable = Invoke-Preflight $fixture "grill-with-docs" -PermissionEvidencePath $paths.evidence -PermissionContextPath $paths.context
            Assert-True ($unreadable.code -eq 0 -and $unreadable.report.observations.permissionEvidence.status -eq "unverifiable" -and
                $unreadable.report.observations.permissionEvidence.gaps -contains "context-file-unreadable" -and
                @($unreadable.report.observations.readFailures | Where-Object { $_.path -eq $paths.context }).Count -eq 1) "An optional permission-context read failure was hidden or blocked planning."
        } finally { $lock.Dispose() }
    } finally { Remove-ReadinessFixture $fixture }
}

Run-Test "Implementation distinguishes model-restricted helpers from missing skills without blocking an unrelated Review stage" {
    $fixture = New-ReadinessFixture
    try {
        $tdd = Join-Path $fixture.plugin "skills\tdd\SKILL.md"
        $original = Get-Content -LiteralPath $tdd -Raw
        Set-Content -LiteralPath $tdd -Value $original.Replace("disable-model-invocation: false", "disable-model-invocation: true")
        $restricted = Invoke-Preflight $fixture "implement"
        Assert-True ($restricted.code -ne 0 -and
            @($restricted.report.blockers | Where-Object code -EQ "SKILL_INVOCATION_RESTRICTED").Count -eq 1 -and
            @($restricted.report.observations.skills | Where-Object { $_.name -eq "tdd" -and $_.status -eq "installed-user-only" }).Count -eq 1) "Model restriction was hidden or classified as a missing plugin."
        $review = Invoke-Preflight $fixture "code-review"
        Assert-True ($review.code -eq 0 -and $review.report.status -eq "ready") "Review was blocked by an unrelated implementation prerequisite."
        foreach ($key in @('"disable-model-invocation"', "'disable-model-invocation'", "disable-model-invocation ")) {
            Set-Content -LiteralPath $tdd -Value "---`nname: tdd`n${key}: true`n---`nInstructions."
            $quotedRestriction = Invoke-Preflight $fixture "implement"
            Assert-True ($quotedRestriction.code -ne 0 -and
                @($quotedRestriction.report.blockers | Where-Object code -EQ "SKILL_INVOCATION_RESTRICTED").Count -eq 1 -and
                @($quotedRestriction.report.observations.skills | Where-Object { $_.name -eq "tdd" -and $_.status -eq "installed-user-only" }).Count -eq 1) "Supported quoted or spaced invocation key lost its restriction: $key"
        }
        Remove-Item -LiteralPath $tdd
        $missing = Invoke-Preflight $fixture "implement"
        Assert-True ($missing.code -ne 0 -and
            @($missing.report.blockers | Where-Object code -EQ "MISSING_SKILL").Count -eq 1) "A genuinely missing helper did not produce its explicit blocker."
    } finally { Remove-ReadinessFixture $fixture }
}

Run-Test "Unverifiable installed skill metadata and visible disabling are reported without missing-plugin advice" {
    $fixture = New-ReadinessFixture
    try {
        $entry = Join-Path $fixture.plugin "skills\to-spec\SKILL.md"
        Set-Content -LiteralPath $entry -Value "---`nname: to-spec`ndisable-model-invocation: maybe`n---`nInstructions."
        $invalid = Invoke-Preflight $fixture "to-spec"
        Assert-True ($invalid.code -ne 0 -and
            @($invalid.report.blockers | Where-Object code -EQ "UNVERIFIABLE_SKILL").Count -eq 1 -and
            @($invalid.report.observations.skills | Where-Object status -EQ "installed-unverifiable").Count -eq 1 -and
            @($invalid.report.blockers | Where-Object code -EQ "MISSING_SKILL").Count -eq 0) "Unverifiable installed metadata was treated as a missing plugin: $($invalid.report | ConvertTo-Json -Depth 12 -Compress)"
        Set-Content -LiteralPath $entry -Value "---`nname: 'to-spec`ndisable-model-invocation: true`n---`nInstructions."
        $invalidName = Invoke-Preflight $fixture "to-spec"
        Assert-True ($invalidName.code -ne 0 -and
            @($invalidName.report.blockers | Where-Object code -EQ "UNVERIFIABLE_SKILL").Count -eq 1) "An unbalanced name scalar certified usable skill metadata."
        foreach ($header in @(
            "{name: to-spec, disable-model-invocation: true, user-invocable: false}",
            "defaults: &restricted`n  disable-model-invocation: true`n  user-invocable: false`nname: to-spec`n<<: *restricted",
            "name: to-spec`nuser-invocable: true`n`"user-invocable`": false",
            "name: to-spec`n  disable-model-invocation: true",
            "name:`n  to-spec`n  disable-model-invocation: true"
        )) {
            Set-Content -LiteralPath $entry -Value "---`n$header`n---`nInstructions."
            $unsupported = Invoke-Preflight $fixture "to-spec"
            Assert-True ($unsupported.code -ne 0 -and
                @($unsupported.report.blockers | Where-Object code -EQ "UNVERIFIABLE_SKILL").Count -eq 1 -and
                @($unsupported.report.blockers | Where-Object code -EQ "MISSING_SKILL").Count -eq 0) "Unsupported or duplicate mapping syntax silently supplied invocation defaults."
        }
        Set-Content -LiteralPath $entry -Value "---`n`"name`": to-spec`n'disable-model-invocation': true`n`"user-invocable`": false`n---`nInstructions."
        $quotedEntry = Invoke-Preflight $fixture "to-spec"
        Assert-True ($quotedEntry.code -ne 0 -and
            @($quotedEntry.report.blockers | Where-Object code -EQ "SKILL_INVOCATION_RESTRICTED").Count -eq 1) "Quoted entry-skill keys silently granted an invocation."
        foreach ($content in @("description: >-`n  A folded fixture description.", "metadata: # nested record`n  purpose: fixture")) {
            Set-Content -LiteralPath $entry -Value "---`nname: to-spec`n$content`ndisable-model-invocation: true`n---`nInstructions."
            $nestedMetadata = Invoke-Preflight $fixture "to-spec"
            Assert-True ($nestedMetadata.code -eq 0 -and
                @($nestedMetadata.report.observations.skills | Where-Object status -EQ "installed-user-only").Count -eq 1) "Supported block-scalar or nested metadata was rejected or lost its invocation restriction."
        }
        Set-Content -LiteralPath $entry -Value "---`nname: to-spec`ndisable-model-invocation: true`n---`nInstructions."
        @{enabledPlugins=@{"mattpocock-skills@fixture"="unverified"}} |
            ConvertTo-Json | Set-Content -LiteralPath (Join-Path $fixture.copilot "settings.json")
        $invalidSetting = Invoke-Preflight $fixture "to-spec"
        Assert-True ($invalidSetting.code -ne 0 -and
            @($invalidSetting.report.blockers | Where-Object code -EQ "INVALID_METADATA").Count -gt 0) "An unsupported plugin-enable value silently became enabled."
        @{disabledSkills=@("MATTPOCOCK-SKILLS:TO-SPEC");enabledPlugins=@{"mattpocock-skills@fixture"=$true}} |
            ConvertTo-Json | Set-Content -LiteralPath (Join-Path $fixture.copilot "settings.json")
        $disabled = Invoke-Preflight $fixture "to-spec"
        Assert-True ($disabled.code -ne 0 -and
            @($disabled.report.blockers | Where-Object code -EQ "DISABLED_SKILL").Count -eq 1 -and
            @($disabled.report.observations.skills | Where-Object status -EQ "installed-disabled").Count -eq 1) "Visible disabling was not distinguished from a missing installation."
    } finally { Remove-ReadinessFixture $fixture }
}

Run-Test "Project and configured personal skill metadata can satisfy a stage without a copied plugin skill" {
    $fixture = New-ReadinessFixture
    try {
        Remove-Item -LiteralPath (Join-Path $fixture.plugin "skills\tdd\SKILL.md")
        $local = Join-Path $fixture.project ".github\skills\tdd"
        [void](New-Item -ItemType Directory -Path $local -Force)
        $content = "---`nname: tdd`nuser-invocable: false`n---`nFixture instructions; never execute this body."
        Set-Content -LiteralPath (Join-Path $local "SKILL.md") -Value $content
        $scoped = Join-Path $fixture.project ".github\instructions"
        [void](New-Item -ItemType Directory -Path $scoped -Force)
        Set-Content -LiteralPath (Join-Path $scoped "fixture.instructions.md") -Value "---`napplyTo: '**'`n---`nRead the applicable project rules."
        $projectResult = Invoke-Preflight $fixture "implement"
        Assert-True ($projectResult.code -eq 0 -and
            @($projectResult.report.observations.skills | Where-Object { $_.name -eq "tdd" -and $_.path -eq (Join-Path $local "SKILL.md") -and $_.modelInvocable -and -not $_.userInvocable }).Count -eq 1) "An available project model-only skill was mistaken for a missing plugin."
        Assert-True (@($projectResult.report.observations.instructions | Where-Object path -EQ (Join-Path $scoped "fixture.instructions.md")).Count -eq 1) "Scoped project instructions were not inspected."
        Remove-Item -LiteralPath (Join-Path $local "SKILL.md")
        $custom = Join-Path $fixture.home "custom-skills"
        [void](New-Item -ItemType Directory -Path (Join-Path $custom "tdd") -Force)
        Set-Content -LiteralPath (Join-Path $custom "tdd\SKILL.md") -Value $content
        @{skillDirectories=@($custom);enabledPlugins=@{"mattpocock-skills@fixture"=$true}} |
            ConvertTo-Json | Set-Content -LiteralPath (Join-Path $fixture.copilot "settings.json")
        $customResult = Invoke-Preflight $fixture "implement"
        Assert-True ($customResult.code -eq 0 -and
            @($customResult.report.observations.skills | Where-Object path -EQ (Join-Path $custom "tdd\SKILL.md")).Count -eq 1) "Configured personal skill metadata was not observed."
        Set-Content -LiteralPath (Join-Path $fixture.plugin "skills\tdd\SKILL.md") -Value $content
        $manifest = Get-Content -LiteralPath (Join-Path $fixture.plugin ".claude-plugin\plugin.json") -Raw | ConvertFrom-Json
        $manifest.skills = @($manifest.skills | ForEach-Object { ".\$_" })
        $manifest | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $fixture.plugin ".claude-plugin\plugin.json")
        @{skillDirectories=@($custom);ignoredSkillsLocations=@($custom, (Join-Path $fixture.plugin "skills\tdd"));enabledPlugins=@{"mattpocock-skills@fixture"=$true}} |
            ConvertTo-Json | Set-Content -LiteralPath (Join-Path $fixture.copilot "settings.json")
        $ignored = Invoke-Preflight $fixture "implement"
        Assert-True ($ignored.code -ne 0 -and
            @($ignored.report.blockers | Where-Object code -EQ "IGNORED_SKILL").Count -eq 1 -and
            @($ignored.report.blockers | Where-Object code -EQ "MISSING_SKILL").Count -eq 0) "Ignored installed metadata triggered missing-plugin advice."
    } finally { Remove-ReadinessFixture $fixture }
}

Run-Test "Dirty worktree facts remain exact and preserved without inferring task ownership from a feature name" {
    $fixture = New-ReadinessFixture
    $previous = $env:FIXTURE_FSMONITOR
    try {
        & $gitCommand -C $fixture.project switch --quiet -c feat/looks-task-owned
        Add-Content -LiteralPath (Join-Path $fixture.project "AGENTS.md") -Value "Unrelated work must survive."
        Set-Content -LiteralPath (Join-Path $fixture.project "unrelated.txt") -Value "Preserve this untracked file."
        $marker = Join-Path $fixture.home "fsmonitor-side-effect.txt"
        $hook = Join-Path $fixture.root "fsmonitor.ps1"
        Set-Content -LiteralPath $hook -Value ("[IO.File]::WriteAllText('{0}', 'touched'); exit 1" -f $marker.Replace("'", "''"))
        $hookCommand = '"{0}" -NoProfile -File "{1}"' -f (Get-Command pwsh -CommandType Application | Select-Object -First 1).Source, $hook
        & $gitCommand -C $fixture.project config core.fsmonitor $hookCommand
        $env:FIXTURE_FSMONITOR = $hookCommand
        $calibration = & $gitCommand --no-optional-locks -c "core.fsmonitor=$hookCommand" -C $fixture.project status --porcelain=v1 2>&1 | Out-String
        Assert-True ([IO.File]::Exists($marker)) "The configured Git callback fixture did not execute: $calibration"
        Remove-Item -LiteralPath $marker
        $before = Get-FixtureSnapshot $fixture
        $result = Invoke-Preflight $fixture "implement"
        Assert-True ($result.code -eq 0 -and $result.report.observations.repository.worktreeState -eq "dirty" -and
            $result.report.observations.repository.changes -contains " M AGENTS.md" -and
            $result.report.observations.repository.changes -contains "?? unrelated.txt") "Worktree facts were hidden or altered."
        Assert-True ($result.report.observations.repository.branch -eq "feat/looks-task-owned" -and
            $result.report.observations.repository.taskOwnership -eq "not-established" -and
            $result.report.approval -eq "not-granted") "A branch name or readiness result established task ownership."
        Assert-True ((Get-FixtureSnapshot $fixture) -ceq $before) "Preflight modified the dirty worktree, index or user configuration."
    } finally {
        $env:FIXTURE_FSMONITOR = $previous
        Remove-ReadinessFixture $fixture
    }
}

Run-Test "Project metadata inspection stops at the Git root even when the declared path has a trailing separator" {
    $fixture = New-ReadinessFixture
    $previous = $env:FIXTURE_GIT_WORK_TREE
    try {
        $outside = Join-Path $fixture.root "AGENTS.md"
        Set-Content -LiteralPath $outside -Value "Outside the target Git repository."
        $result = Invoke-Preflight $fixture "grill-with-docs" ($fixture.project + "\")
        Assert-True ($result.code -eq 0 -and
            @($result.report.observations.instructions | Where-Object path -EQ $outside).Count -eq 0 -and
            @($result.report.observations.instructions | Where-Object path -EQ (Join-Path $fixture.project "AGENTS.md")).Count -eq 1) "Metadata inspection crossed the declared repository boundary."
        $redirected = Join-Path $fixture.root "redirected"
        [void](New-Item -ItemType Directory -Path $redirected)
        $env:FIXTURE_GIT_WORK_TREE = $redirected
        $unbound = Invoke-Preflight $fixture "grill-with-docs"
        Assert-True ($unbound.code -ne 0 -and
            @($unbound.report.blockers | Where-Object code -EQ "REPOSITORY_BINDING").Count -eq 1 -and
            $unbound.report.observations.instructions.Count -eq 0) "A redirected Git worktree caused target metadata inspection outside the declared scope."
    } finally {
        $env:FIXTURE_GIT_WORK_TREE = $previous
        Remove-ReadinessFixture $fixture
    }
}

Run-Test "Invalid project paths return JSON blockers without inspecting a substitute repository" {
    $fixture = New-ReadinessFixture
    try {
        $before = Get-FixtureSnapshot $fixture
        foreach ($path in @("", "   ")) {
            $result = Invoke-Preflight $fixture "implement" $path
            Assert-True ($result.code -eq 1 -and $result.report.status -eq "blocked" -and
                @($result.report.blockers | Where-Object code -EQ "INVALID_PROJECT_PATH").Count -eq 1 -and
                $null -eq $result.report.observations.repository) "An invalid project path escaped the JSON contract or selected another repository."
        }
        Assert-True (-not [IO.File]::Exists($fixture.calls) -and
            (Get-FixtureSnapshot $fixture) -ceq $before) "An invalid project path triggered external reads or changed the fixture."
        foreach ($name in @("implement", "tdd", "code-review")) {
            $directory = Join-Path $fixture.project ".github\skills\$name"
            [void](New-Item -ItemType Directory -Path $directory -Force)
            [IO.File]::Copy((Join-Path $fixture.plugin "skills\$name\SKILL.md"), (Join-Path $directory "SKILL.md"))
        }
        @{installedPlugins=@()} | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $fixture.copilot "config.json")
        $before = Get-FixtureSnapshot $fixture
        $projectOnly = Invoke-Preflight $fixture "implement" ""
        Assert-True ($projectOnly.code -eq 1 -and
            @($projectOnly.report.observations.skills | Where-Object status -EQ "unverifiable").Count -eq 3 -and
            @($projectOnly.report.blockers | Where-Object code -EQ "MISSING_SKILL").Count -eq 0) "Invalid selection classified uninspected project-only skills as missing installation."
        Assert-True ((Get-FixtureSnapshot $fixture) -ceq $before) "Invalid selection changed project-only skill metadata."
    } finally { Remove-ReadinessFixture $fixture }
}

Run-Test "Relevant missing or unsupported prerequisites return actionable blocked reports without fallback or remediation" {
    $cases = @(
        @{stage="grill-with-docs";code="MISSING_INSTRUCTIONS";prepare={param($f) Remove-Item -LiteralPath (Join-Path $f.project "AGENTS.md")}},
        @{stage="grill-with-docs";code="EMPTY_FILE";prepare={param($f) Set-Content -LiteralPath (Join-Path $f.project "docs\agents\domain.md") -Value ""}},
        @{stage="to-spec";code="TRACKER_CONFIGURATION";prepare={
            param($f)
            & $gitCommand -C $f.project remote add origin https://github.com/fixture/project.git
            Set-Content -LiteralPath (Join-Path $f.project "docs\agents\issue-tracker.md") -Value "# Issue tracker: Other`nUse the explicitly approved Azure Boards workflow."
        }},
        @{stage="to-tickets";code="EMPTY_FILE";prepare={param($f) Set-Content -LiteralPath (Join-Path $f.project "docs\agents\triage-labels.md") -Value ""}},
        @{stage="retro";code="INVALID_METADATA";prepare={param($f) Set-Content -LiteralPath (Join-Path $f.copilot "settings.json") -Value "{broken"}},
        @{stage="implement";code="INVALID_PLUGIN_METADATA";prepare={
            param($f)
            $config = Get-Content -LiteralPath (Join-Path $f.copilot "config.json") -Raw | ConvertFrom-Json
            $config.installedPlugins[0].cache_path = ""
            $config | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath (Join-Path $f.copilot "config.json")
        }},
        @{stage="implement";code="INVALID_PLUGIN_METADATA";prepare={
            param($f)
            $manifest = Get-Content -LiteralPath (Join-Path $f.plugin ".claude-plugin\plugin.json") -Raw | ConvertFrom-Json
            $manifest.skills = $true
            $manifest | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $f.plugin ".claude-plugin\plugin.json")
        }},
        @{stage="implement";code="UNSUPPORTED_GIT";version="git version 2.35.1";prepare={param($f)}},
        @{stage="implement";code="UNSUPPORTED_GIT";version="git version 2.47.0";prepare={param($f)}},
        @{stage="implement";code="UNSUPPORTED_GIT";version="unverifiable version";prepare={param($f)}},
        @{stage="implement";code="FILTERED_WORKTREE";driver="fixture";prepare={
            param($f, $case)
            $marker = Join-Path $f.home "clean-filter-side-effect.txt"
            $hook = Join-Path $f.root "clean-filter.ps1"
            Set-Content -LiteralPath $hook -Value ("[IO.File]::WriteAllText('{0}', 'touched'); [Console]::Out.Write([Console]::In.ReadToEnd())" -f $marker.Replace("'", "''"))
            $command = '"{0}" -NoProfile -File "{1}"' -f (Get-Command pwsh -CommandType Application | Select-Object -First 1).Source, $hook
            & $gitCommand -C $f.project config "filter.$($case.driver).clean" $command
            Set-Content -LiteralPath (Join-Path $f.project ".gitattributes") -Value "*.md filter=$($case.driver)"
            [IO.File]::SetLastWriteTimeUtc((Join-Path $f.project "AGENTS.md"), [datetime]::UtcNow.AddSeconds(2))
            $calibration = & $gitCommand --no-optional-locks -c core.fsmonitor=false -C $f.project status --porcelain=v1 2>&1 | Out-String
            Assert-True ([IO.File]::Exists($marker)) "The configured clean-filter fixture did not execute: $calibration"
            Remove-Item -LiteralPath $marker
        }},
        @{stage="implement";code="SUBMODULE_WORKTREE";prepare={
            param($f)
            $head = & $gitCommand -C $f.project rev-parse HEAD
            & $gitCommand -C $f.project update-index --add --cacheinfo "160000,$head,fixture-child"
            Assert-True ($LASTEXITCODE -eq 0) "The Gitlink fixture could not be prepared."
        }},
        @{stage="unattended-company";code="UNSUPPORTED_STAGE";prepare={param($f)}}
    )
    $filteredCase = @($cases | Where-Object code -EQ "FILTERED_WORKTREE")[0]
    foreach ($driver in @("unspecified", "unset")) {
        $cases += @{stage="implement";code="FILTERED_WORKTREE";driver=$driver;prepare=$filteredCase.prepare}
    }
    $caseFailures = [Collections.Generic.List[string]]::new()
    foreach ($case in $cases) {
        $fixture = New-ReadinessFixture
        $previous = $env:FIXTURE_GIT_VERSION
        try {
            $env:FIXTURE_GIT_VERSION = if ($case.ContainsKey("version")) { $case.version } else { "" }
            & $case.prepare $fixture $case
            $before = Get-FixtureSnapshot $fixture
            $result = Invoke-Preflight $fixture $case.stage
            Assert-True ($result.code -ne 0 -and $result.report.status -eq "blocked" -and
                @($result.report.blockers | Where-Object { $_.code -eq $case.code -and $_.action }).Count -gt 0) "Missing actionable blocker for $($case.code)."
            Assert-True (-not $result.report.unattendedReady -and $result.report.approval -eq "not-granted" -and
                (Get-FixtureSnapshot $fixture) -ceq $before) "A failed prerequisite authorized work or triggered remediation."
        } catch {
            $caseFailures.Add("$($case.code): $_")
        } finally {
            $env:FIXTURE_GIT_VERSION = $previous
            Remove-ReadinessFixture $fixture
        }
    }
    Assert-True ($caseFailures.Count -eq 0) ($caseFailures -join "; ")
}

Run-Test "Visible exclusion of automatic plugin discovery blocks readiness without claiming the plugin is missing" {
    $fixture = New-ReadinessFixture
    $previous = $env:FIXTURE_PLUGIN_DIR_ONLY
    try {
        $env:FIXTURE_PLUGIN_DIR_ONLY = "true"
        $result = Invoke-Preflight $fixture "grill-with-docs"
        Assert-True ($result.code -ne 0 -and
            @($result.report.blockers | Where-Object code -EQ "UNVERIFIABLE_SKILL_CATALOG").Count -eq 1 -and
            @($result.report.blockers | Where-Object code -EQ "MISSING_SKILL").Count -eq 0 -and
            $result.report.companyActivation.message -eq "plugin installed; company workflow activation incomplete") "Installed plugin metadata incorrectly proved availability under an excluded native catalog."
    } finally {
        $env:FIXTURE_PLUGIN_DIR_ONLY = $previous
        Remove-ReadinessFixture $fixture
    }
}

if ($script:Failed) { exit 1 }
