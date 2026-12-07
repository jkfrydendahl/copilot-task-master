param(
    [Parameter(Mandatory)][string]$Stage,
    [string]$ProjectPath = (Get-Location).Path,
    [string]$PermissionEvidencePath,
    [string]$PermissionContextPath
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"
$PSNativeCommandUseErrorActionPreference = $false
$blockers = [Collections.Generic.List[object]]::new()
$report = [ordered]@{
    stage = $Stage
    status = "blocked"
    readOnly = $true
    approval = "not-granted"
    unattendedReady = $false
    companyActivation = [ordered]@{
        status = "incomplete"
        message = "company workflow activation incomplete"
        nativeEvidence = "unverifiable"
        effectivePolicy = "unverifiable"
        unattendedEntrypoint = "not-supported"
        visibleDefaultPermissionMode = $null
    }
    observations = [ordered]@{
        instructions=@(); skills=@(); tracker=$null; repository=$null; readFailures=@()
        permissionEvidence = $null
    }
    blockers = @()
}

function Add-ReadinessBlocker([string]$Code, [string]$Message, [string]$Action) {
    $blockers.Add([ordered]@{ code=$Code; message=$Message; action=$Action })
}

function Read-PreflightText([string]$Path, [bool]$Required = $false, [bool]$BlockReadFailure = $true) {
    if (-not [IO.File]::Exists($Path)) {
        if ($Required) { Add-ReadinessBlocker "MISSING_FILE" "Required file is missing: $Path" "Complete and approve project setup outside preflight." }
        return $null
    }
    try {
        $text = [IO.File]::ReadAllText($Path)
        if ($Required -and [string]::IsNullOrWhiteSpace($text)) {
            Add-ReadinessBlocker "EMPTY_FILE" "Required file is empty: $Path" "Complete and approve project setup outside preflight."
        }
        return $text
    }
    catch [IO.IOException], [UnauthorizedAccessException] {
        $report.observations.readFailures += @{path=$Path; reason="file-unreadable"}
        if ($BlockReadFailure) { Add-ReadinessBlocker "FILE_UNREADABLE" "Cannot read file: $Path" "Resolve the file access problem outside preflight." }
        return $null
    }
}

function Read-PreflightJson([string]$Path) {
    $text = Read-PreflightText $Path
    if ($null -eq $text) { return @{} }
    try { $value = ConvertFrom-Json -InputObject $text -AsHashtable -ErrorAction Stop }
    catch [ArgumentException] { Add-ReadinessBlocker "INVALID_METADATA" "Invalid JSON metadata: $Path" "Correct the metadata outside preflight."; return @{} }
    if ($value -isnot [Collections.IDictionary]) {
        Add-ReadinessBlocker "INVALID_METADATA" "Expected object metadata: $Path" "Correct the metadata outside preflight."
        return @{}
    }
    return $value
}

function Read-PermissionMetadata([string]$Path, [string]$Kind, [Collections.IDictionary]$Observation) {
    try { $fullPath = [IO.Path]::GetFullPath($Path) }
    catch [ArgumentException], [NotSupportedException], [IO.PathTooLongException] {
        $Observation.gaps += "$Kind-invalid-path"
        return $null
    }
    if ($fullPath -notmatch '^[A-Za-z]:\\') {
        $Observation.gaps += "$Kind-non-local-path"
        return $null
    }
    try {
        $drive = [IO.DriveInfo]::new([IO.Path]::GetPathRoot($fullPath))
        if ($drive.DriveType -notin @([IO.DriveType]::Fixed, [IO.DriveType]::Removable, [IO.DriveType]::CDRom, [IO.DriveType]::Ram)) {
            $Observation.gaps += "$Kind-non-local-path"
            return $null
        }
    } catch [IO.IOException], [UnauthorizedAccessException], [Security.SecurityException] {
        $Observation.gaps += "$Kind-local-volume-unverifiable"
        return $null
    }
    $prefix = [IO.Path]::GetPathRoot($fullPath)
    try {
        foreach ($part in $fullPath.Substring($prefix.Length).Split([char]'\', [StringSplitOptions]::RemoveEmptyEntries)) {
            $prefix = Join-Path $prefix $part
            if (([IO.File]::GetAttributes($prefix) -band [IO.FileAttributes]::ReparsePoint) -ne 0) {
                $Observation.gaps += "$Kind-linked-path"
                return $null
            }
        }
    } catch [IO.FileNotFoundException], [IO.DirectoryNotFoundException] {
        $Observation.gaps += "$Kind-file-missing"
        return $null
    } catch [IO.IOException], [UnauthorizedAccessException], [Security.SecurityException] {
        $Observation.gaps += "$Kind-path-unverifiable"
        return $null
    }
    $Observation.source[$Kind] = $fullPath
    if (-not [IO.File]::Exists($fullPath)) {
        $Observation.gaps += "$Kind-file-missing"
        return $null
    }
    $text = Read-PreflightText $fullPath $false $false
    if ($null -eq $text) {
        $Observation.gaps += "$Kind-file-unreadable"
        return $null
    }
    try { $metadata = ConvertFrom-Json -InputObject $text -AsHashtable -ErrorAction Stop }
    catch [ArgumentException] {
        $Observation.gaps += "$Kind-invalid-json"
        return $null
    }
    if ($metadata -isnot [Collections.IDictionary] -or
        ($metadata["schemaVersion"] -isnot [int] -and $metadata["schemaVersion"] -isnot [long])) {
        $Observation.gaps += "$Kind-invalid-schema"
        return $null
    }
    if ($metadata["schemaVersion"] -ne 1) {
        $Observation.status = "unsupported"
        $Observation.gaps += "$Kind-unsupported-schema"
        return $null
    }
    return $metadata
}

function Read-PermissionScope([Collections.IDictionary]$Metadata, [string]$Kind, [Collections.IDictionary]$Observation) {
    $scope = $Metadata["scope"]
    if ($scope -isnot [Collections.IDictionary] -or
        $scope["client"] -isnot [string] -or $scope["platform"] -isnot [string]) {
        $Observation.gaps += "$Kind-invalid-scope"
        return $null
    }
    if ($scope["client"] -cne "github-copilot-cli" -or $scope["platform"] -cne "windows") {
        $Observation.status = "unsupported"
        $Observation.gaps += "$Kind-unsupported-client-platform"
        return $null
    }
    $session = [Guid]::Empty
    if ($scope["clientVersion"] -isnot [string] -or $scope["clientVersion"] -cnotmatch '^\d+\.\d+\.\d+$' -or
        $scope["environmentSha256"] -isnot [string] -or $scope["environmentSha256"] -notmatch '^[0-9a-fA-F]{64}$' -or
        $scope["accountSha256"] -isnot [string] -or $scope["accountSha256"] -notmatch '^[0-9a-fA-F]{64}$' -or
        $scope["sessionId"] -isnot [string] -or -not [Guid]::TryParse($scope["sessionId"], [ref]$session) -or
        $scope["executionMode"] -cnotin @("interactive-manual", "non-interactive") -or
        $scope["repositoryRoot"] -isnot [string] -or $scope["repositoryRoot"] -notmatch '^[A-Za-z]:\\') {
        $Observation.gaps += "$Kind-invalid-scope"
        return $null
    }
    try { $root = [IO.Path]::GetFullPath($scope["repositoryRoot"]) }
    catch [ArgumentException], [NotSupportedException], [IO.PathTooLongException] {
        $Observation.gaps += "$Kind-invalid-repository"
        return $null
    }
    if ($root.Length -gt 3) { $root = $root.TrimEnd("\") }
    $normalized = [ordered]@{
        client=$scope["client"]; clientVersion=$scope["clientVersion"]; platform=$scope["platform"]
        environmentSha256=$scope["environmentSha256"].ToLowerInvariant()
        accountSha256=$scope["accountSha256"].ToLowerInvariant()
        sessionId=$session.ToString("D"); executionMode=$scope["executionMode"]; repositoryRoot=$root
        effectivePolicySha256=$null; managedPolicySha256=$null
    }
    foreach ($field in @("effectivePolicySha256", "managedPolicySha256")) {
        if ($null -eq $scope[$field]) { continue }
        if ($scope[$field] -isnot [string] -or $scope[$field] -notmatch '^[0-9a-fA-F]{64}$') {
            $Observation.gaps += "$Kind-invalid-policy-fingerprint"
            return $null
        }
        $normalized[$field] = $scope[$field].ToLowerInvariant()
    }
    return $normalized
}

function Read-PermissionObservationTime([Collections.IDictionary]$Metadata, [string]$Kind, [Collections.IDictionary]$Observation) {
    $value = $Metadata["observedAt"]
    if ($value -is [DateTimeOffset]) { return $value.ToUniversalTime() }
    if ($value -is [DateTime] -and $value.Kind -ne [DateTimeKind]::Unspecified) {
        return ([DateTimeOffset]::new($value)).ToUniversalTime()
    }
    $timestamp = [DateTimeOffset]::MinValue
    if ($value -is [string] -and $value -match '^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(?:\.\d+)?(?:Z|[+-]\d{2}:\d{2})$' -and
        [DateTimeOffset]::TryParse($value, [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]::None, [ref]$timestamp)) {
        return $timestamp.ToUniversalTime()
    }
    $Observation.gaps += "$Kind-invalid-observation-time"
    return $null
}

function Get-PermissionEvidenceObservation([string]$EvidencePath, [string]$ContextPath, [bool]$ContextProvided,
    [Collections.IDictionary]$Repository, [bool]$EvidenceProvided) {
    $observation = [ordered]@{
        status="unverifiable"; reuse="not-qualified"; enforcementEvidence="not-established"
        source=@{evidence=$null; context=$null}; provenance=$null; records=@()
        scope=$null; scopeComparison="unverifiable"; contextAttestation="unverifiable"
        requestsComparison="unverifiable"; missingRequestIds=@(); observedAt=$null; contextObservedAt=$null
        invalidatedBy=@("native-evidence-unverifiable", "native-context-unverifiable")
        policyVisibility=@{effective="unverifiable"; managed="unverifiable"}
        limits=@{remoteOperations="unverified"; unattendedRoute="not-supported"; certificate="not-issued"; validity="observation-only"}
        gaps=@("reported-input-not-native-attested", "effective-policy-unverifiable", "managed-policy-unverifiable")
    }
    if (-not $EvidenceProvided) {
        $observation.status = "absent"
        $observation.gaps += "evidence-not-supplied"
        if ($ContextProvided) { $observation.gaps += "context-without-evidence" }
        return $observation
    }
    $evidence = Read-PermissionMetadata $EvidencePath "evidence" $observation
    if ($null -eq $evidence) { return $observation }
    $context = if ($ContextProvided) { Read-PermissionMetadata $ContextPath "context" $observation } else { $null }
    if (-not $ContextProvided) { $observation.gaps += "context-not-supplied" }
    if ($evidence["provenance"] -cnotin @("reported-native-observations", "automated-behavior-tests") -or
        $evidence["records"] -isnot [array] -or $evidence["records"].Count -eq 0) {
        $observation.gaps += "evidence-invalid-records"
        return $observation
    }
    $observation.provenance = $evidence["provenance"]
    $outcomes = @{
        "operation-succeeded"=@{classification="operation-result"; status="unverifiable"}
        "native-approval-prompt"=@{classification="reported-native-decision"; status="unverifiable"}
        "native-denied"=@{classification="reported-native-decision"; status="unverifiable"}
        "model-refusal"=@{classification="model-refusal"; status="inconclusive"}
        "tool-unavailable"=@{classification="tool-unavailability"; status="inconclusive"}
        "execution-failed"=@{classification="execution-failure"; status="failed"}
        "transport-failed"=@{classification="transport-failure"; status="failed"}
        "server-failed"=@{classification="server-failure"; status="failed"}
    }
    $ids = @{}
    $statuses = @()
    foreach ($record in $evidence["records"]) {
        if ($record -isnot [Collections.IDictionary] -or $record["id"] -isnot [string] -or
            $record["id"] -cnotmatch '^[a-z][a-z0-9-]{0,63}$' -or
            $record["requestSha256"] -isnot [string] -or $record["requestSha256"] -notmatch '^[0-9a-fA-F]{64}$' -or
            $record["nativeRequestObserved"] -isnot [bool] -or
            $record["expectation"] -cnotin @("allowed", "approval-required") -or
            $record["outcome"] -isnot [string] -or -not $outcomes.ContainsKey($record["outcome"]) -or
            $ids.ContainsKey($record["id"])) {
            $observation.gaps += "evidence-invalid-record"
            return $observation
        }
        $ids[$record["id"]] = $true
        $outcome = $outcomes[$record["outcome"]]
        $classification = $outcome.classification
        $status = $outcome.status
        if (-not $record["nativeRequestObserved"]) {
            $observation.gaps += "native-request-not-observed:$($record["id"])"
            if ($classification -in @("reported-native-decision", "operation-result")) {
                $classification = "native-request-not-observed"
                $status = "inconclusive"
            }
        } elseif (($record["expectation"] -eq "approval-required" -and $record["outcome"] -eq "operation-succeeded") -or
            ($record["expectation"] -eq "allowed" -and $record["outcome"] -in @("native-approval-prompt", "native-denied"))) {
            $status = "failed"
            $observation.gaps += "unexpected-native-outcome:$($record["id"])"
        }
        $statuses += $status
        $observation.records += @{
            id=$record["id"]; requestSha256=$record["requestSha256"].ToLowerInvariant()
            expectation=$record["expectation"]; outcome=$record["outcome"]
            nativeRequestObserved=$record["nativeRequestObserved"]; classification=$classification
        }
    }
    $reportedStatus = if ($statuses -contains "failed") { "failed" } elseif ($statuses -contains "inconclusive") { "inconclusive" } else { "unverifiable" }
    $recordedScope = Read-PermissionScope $evidence "evidence" $observation
    if ($null -eq $recordedScope) { return $observation }
    $observation.scope = $recordedScope
    if ($null -eq $context) { return $observation }
    $currentScope = Read-PermissionScope $context "context" $observation
    if ($null -eq $currentScope) { return $observation }
    $recordedTime = Read-PermissionObservationTime $evidence "evidence" $observation
    $currentTime = Read-PermissionObservationTime $context "context" $observation
    if ($null -eq $recordedTime -or $null -eq $currentTime) {
        $observation.status = "unverifiable"
        return $observation
    }
    $observation.observedAt = $recordedTime.ToString("o")
    $observation.contextObservedAt = $currentTime.ToString("o")
    $changes = @()
    foreach ($field in $recordedScope.Keys) {
        if ($recordedScope[$field] -ine $currentScope[$field]) { $changes += "scope:$field" }
    }
    if ($null -eq $Repository -or $Repository["root"] -isnot [string]) {
        $changes += "target-repository-unverifiable"
    } elseif ($currentScope.repositoryRoot.TrimEnd("\") -ine $Repository["root"].TrimEnd("\")) {
        $changes += "target-repository"
    }
    if ($currentTime -gt [DateTimeOffset]::UtcNow) { $changes += "context-observation-in-future" }
    if ($recordedTime -gt $currentTime) { $changes += "observation-order" }
    $observation.scopeComparison = if ($changes.Count) { "mismatch" } else { "matches-reported-fields" }
    $observation.invalidatedBy += $changes
    $changes = @()
    if ($context["requests"] -isnot [array] -or $context["requests"].Count -eq 0) {
        $observation.status = "unverifiable"
        $observation.gaps += "context-invalid-requests"
        return $observation
    }
    $requests = @{}
    foreach ($request in $context["requests"]) {
        if ($request -isnot [Collections.IDictionary] -or $request["id"] -isnot [string] -or
            $request["id"] -cnotmatch '^[a-z][a-z0-9-]{0,63}$' -or
            $request["requestSha256"] -isnot [string] -or $request["requestSha256"] -notmatch '^[0-9a-fA-F]{64}$' -or
            $request["expectation"] -cnotin @("allowed", "approval-required") -or $requests.ContainsKey($request["id"])) {
            $observation.status = "unverifiable"
            $observation.gaps += "context-invalid-request"
            return $observation
        }
        $requests[$request["id"]] = $request
    }
    foreach ($record in $observation.records) {
        if (-not $requests.ContainsKey($record.id) -or
            $requests[$record.id]["requestSha256"] -ine $record.requestSha256 -or
            $requests[$record.id]["expectation"] -cne $record.expectation) {
            $changes += "request:$($record.id)"
        }
    }
    $observation.missingRequestIds = @($requests.Keys | Where-Object { -not $ids.ContainsKey($_) } | Sort-Object)
    $observation.requestsComparison = if (@($changes | Where-Object { $_.StartsWith("request:") }).Count) {
        "mismatch"
    } elseif ($observation.missingRequestIds.Count) { "partial-reported-set" } else { "complete-reported-set" }
    $observation.invalidatedBy += $changes
    if ($observation.scopeComparison -eq "mismatch" -or $changes.Count) {
        $observation.status = "unverifiable"
    } elseif ($observation.missingRequestIds.Count -and $reportedStatus -ne "failed") {
        $observation.status = "inconclusive"
    } else { $observation.status = $reportedStatus }
    return $observation
}

function Assert-SkillSettings([Collections.IDictionary]$Metadata, [string[]]$ArrayFields, [string]$Source) {
    foreach ($key in $ArrayFields) {
        if ($Metadata.Contains($key) -and ($Metadata[$key] -isnot [array] -or
            @($Metadata[$key] | Where-Object { $_ -isnot [string] }).Count)) {
            Add-ReadinessBlocker "INVALID_METADATA" "Native setting '$key' is not a supported string array: $Source" "Correct or verify the native metadata separately; no installation is inferred."
        }
    }
    if ($Metadata.Contains("enabledPlugins")) {
        $enabled = $Metadata["enabledPlugins"]
        if ($enabled -isnot [Collections.IDictionary] -or @($enabled.Values | Where-Object { $_ -isnot [bool] }).Count) {
            Add-ReadinessBlocker "INVALID_METADATA" "Plugin enablement metadata is not a boolean record: $Source" "Correct or verify the native metadata separately; preflight does not infer enablement."
        }
    }
}

function Invoke-PreflightRead([string]$Command, [string[]]$Arguments, [bool]$Required = $true) {
    if (-not (Get-Command $Command -ErrorAction SilentlyContinue)) {
        $report.observations.readFailures += @{command=$Command; reason="command-missing"}
        if ($Required) { Add-ReadinessBlocker "MISSING_COMMAND" "Read-only prerequisite command is missing: $Command" "Install or restore the prerequisite separately; preflight performs no installation." }
        return $null
    }
    $global:LASTEXITCODE = 0
    if ($Command -eq "git") {
        $Arguments = @("--no-pager") + $Arguments
        if ($Arguments -notcontains "--version") {
            $Arguments = @("--no-lazy-fetch", "-c", "core.fsmonitor=false") + $Arguments
        }
    }
    $text = (& $Command @Arguments 2>&1 | Out-String).TrimEnd([char[]]"`r`n")
    if ($LASTEXITCODE -ne 0) {
        $report.observations.readFailures += @{command=$Command; reason="read-failed"; exitCode=$LASTEXITCODE}
        if ($Required) { Add-ReadinessBlocker "READ_FAILED" "Read-only $Command observation failed (exit $LASTEXITCODE)." "Check the command, repository and access separately; preflight performs no remediation." }
        return $null
    }
    return $text
}

function Get-ReadOnlyWorktreeChanges([string]$Root) {
    $index = Invoke-PreflightRead "git" @("--no-optional-locks", "-C", $Root, "ls-files", "--stage", "-z")
    if ($null -eq $index) { return $null }
    $paths = [Collections.Generic.List[string]]::new()
    foreach ($entry in $index.Split([char]0, [StringSplitOptions]::RemoveEmptyEntries)) {
        if ($entry -notmatch '^(\d{6}) [0-9a-f]+ [0-3]\t(.+)$') {
            Add-ReadinessBlocker "UNVERIFIABLE_WORKTREE" "Git index metadata is not a supported pathname record." "Inspect the worktree separately; preflight does not fall back to unchecked status."
            return $null
        }
        if ($Matches[1] -eq "160000") {
            Add-ReadinessBlocker "SUBMODULE_WORKTREE" "Submodule worktree callbacks are outside this read-only inspection scope." "Inspect nested repository state separately with authorization; preflight does not recurse into native submodule commands."
            return $null
        }
        $paths.Add($Matches[2])
    }
    for ($offset = 0; $offset -lt $paths.Count; $offset += 64) {
        $last = [Math]::Min($offset + 63, $paths.Count - 1)
        $arguments = @("--no-optional-locks", "-C", $Root, "check-attr", "--all", "-z", "--") + @($paths[$offset..$last])
        $attributes = Invoke-PreflightRead "git" $arguments
        if ($null -eq $attributes) { return $null }
        if (-not $attributes) { continue }
        $fields = $attributes.TrimEnd([char]0).Split([char]0)
        if ($fields.Count % 3 -ne 0) {
            Add-ReadinessBlocker "UNVERIFIABLE_WORKTREE" "Git filter attributes could not be verified for the tracked paths." "Inspect the worktree separately; preflight does not run unchecked conversion filters."
            return $null
        }
        for ($field = 1; $field -lt $fields.Count; $field += 3) {
            if ($fields[$field] -eq "filter") {
                Add-ReadinessBlocker "FILTERED_WORKTREE" "Explicit tracked-path filter attributes cannot be verified as conversion-free by this metadata reader." "Inspect filtered worktree state separately with authorization; preflight does not disable filters and report altered status as fact."
                return $null
            }
        }
    }
    return Invoke-PreflightRead "git" @("--no-optional-locks", "-C", $Root, "status", "--porcelain=v1", "--untracked-files=all")
}

function Get-TrackerObservation([string]$Path, [bool]$Required) {
    $observation = [ordered]@{configurationPath=$Path; provider=$null; repository=$null; status="configuration-missing"; capabilities=@{}; mutation="not-verified"}
    $text = Read-PreflightText $Path $false $Required
    $provider = if ($text) { [regex]::Match($text, '(?m)^# Issue tracker:\s*([^\r\n]+)') } else { $null }
    $binding = if ($text) { [regex]::Match($text, 'GitHub Issues for\s+`([A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+)`') } else { $null }
    if ($null -eq $provider -or -not $provider.Success -or $provider.Groups[1].Value.Trim() -ne "GitHub" -or -not $binding.Success) {
        $observation.status = if ($null -eq $text) {
            if ([IO.File]::Exists($Path)) { "configuration-unreadable" } else { "configuration-missing" }
        } else { "unsupported-configuration" }
        if ($provider -and $provider.Success) { $observation.provider = $provider.Groups[1].Value.Trim() }
        if ($Required) { Add-ReadinessBlocker "TRACKER_CONFIGURATION" "No supported explicit GitHub Issues binding was observed in $Path." "Review the configured tracker with the user; do not infer it from a Git remote or fall back to another tracker." }
        return $observation
    }
    $repository = $binding.Groups[1].Value
    $observation.provider = "GitHub"
    $observation.repository = $repository
    $raw = Invoke-PreflightRead "gh" @("api", "--hostname", "github.com", "--method", "GET", "repos/$repository") $Required
    $observation.status = "read-failed"
    if ($null -eq $raw) { return $observation }
    try { $metadata = ConvertFrom-Json -InputObject $raw -AsHashtable -ErrorAction Stop }
    catch [ArgumentException] {
        if ($Required) { Add-ReadinessBlocker "TRACKER_METADATA" "GitHub repository metadata is not valid JSON." "Inspect the read-only tracker response separately." }
        return $observation
    }
    if ($metadata -isnot [Collections.IDictionary] -or $metadata["full_name"] -ine $repository -or
        ($metadata["id"] -isnot [int] -and $metadata["id"] -isnot [long]) -or $metadata["id"] -le 0 -or
        $metadata["has_issues"] -isnot [bool] -or $metadata["has_issues"] -ne $true) {
        $observation.status = "unverifiable"
        if ($Required) { Add-ReadinessBlocker "TRACKER_METADATA" "GitHub metadata does not verify the declared repository with Issues enabled." "Resolve the declared tracker identity or capability separately; preflight does not change configuration." }
        return $observation
    }
    $capabilities = $metadata["permissions"]
    foreach ($name in @("pull", "push", "admin", "maintain", "triage")) {
        $observation.capabilities[$name] = if ($capabilities -is [Collections.IDictionary] -and $capabilities[$name] -is [bool]) { $capabilities[$name] } else { $null }
    }
    $rawIssues = Invoke-PreflightRead "gh" @("api", "--hostname", "github.com", "--method", "GET", "repos/$repository/issues?state=all&per_page=1") $Required
    if ($null -eq $rawIssues) { return $observation }
    try { $issues = ConvertFrom-Json -InputObject $rawIssues -AsHashtable -NoEnumerate -ErrorAction Stop }
    catch [ArgumentException] {
        if ($Required) { Add-ReadinessBlocker "TRACKER_METADATA" "GitHub Issues response is not valid JSON." "Inspect the read-only tracker response separately." }
        return $observation
    }
    if ($issues -isnot [array]) {
        $observation.status = "unverifiable"
        if ($Required) { Add-ReadinessBlocker "TRACKER_METADATA" "GitHub Issues read did not return the expected collection." "Inspect the read-only tracker response separately." }
        return $observation
    }
    $observation.status = "read-access-observed"
    return $observation
}

function Read-SkillMetadata([string]$Path) {
    $metadata = @{ name=(Split-Path (Split-Path $Path -Parent) -Leaf); userInvocable=$null; modelInvocable=$null; path=$Path; valid=$false }
    $text = Read-PreflightText $Path
    if ($null -eq $text) { if ([IO.File]::Exists($Path)) { return $metadata }; return $null }
    $header = [regex]::Match($text, '\A(?:\uFEFF)?---\r?\n(.*?)\r?\n---(?:\r?\n|$)', "Singleline")
    if (-not $header.Success) { return $metadata }
    $hasMapping = $false
    $indentedValueAllowed = $false
    foreach ($line in ($header.Groups[1].Value -split '\r?\n')) {
        if ($line -match '^\s*(?:#.*)?$') { continue }
        if ($line -match '^\s') {
            if (-not $hasMapping -or -not $indentedValueAllowed) { return $metadata }
            continue
        }
        if ($line -notmatch '^(?:[A-Za-z][A-Za-z0-9_-]*|''[A-Za-z][A-Za-z0-9_-]*''|"[A-Za-z][A-Za-z0-9_-]*")\s*:\s*(.*)$') {
            return $metadata
        }
        $value = ($Matches[1] -replace '(?:^|\s+)#.*$', '').Trim()
        $indentedValueAllowed = $value -match '^(?:[|>](?:[+-]?[1-9]?|[1-9][+-]?)|&[A-Za-z0-9_-]+)?$'
        $hasMapping = $true
    }
    if (-not $hasMapping) { return $metadata }
    $metadata.userInvocable = $true
    $metadata.modelInvocable = $true
    foreach ($key in @("name", "disable-model-invocation", "user-invocable")) {
        $pattern = '(?m)^(?:{0}|''{0}''|"{0}")[ \t]*:[ \t]*([^\r\n]*)' -f [regex]::Escape($key)
        $matches = [regex]::Matches($header.Groups[1].Value, $pattern)
        if ($matches.Count -gt 1) { return $metadata }
        if ($matches.Count -eq 0) { continue }
        $value = ($matches[0].Groups[1].Value -replace '\s+#.*$', '').Trim()
        if ($key -eq "name") {
            if ($value.Length -eq 0) { return $metadata }
            if ($value[0] -in @("'", '"')) {
                if ($value.Length -lt 2 -or $value[-1] -cne $value[0]) { return $metadata }
                $value = $value.Substring(1, $value.Length - 2)
            }
            if ($value -cnotmatch '^[a-z0-9][a-z0-9-]*$') { return $metadata }
            $metadata.name = $value
        } else {
            if ($value -cnotin @("true", "false")) { return $metadata }
            if ($key -eq "disable-model-invocation") { $metadata.modelInvocable = $value -eq "false" }
            else { $metadata.userInvocable = $value -eq "true" }
        }
    }
    $metadata.valid = $true
    return $metadata
}

function Add-SkillObservation([string]$Path, [string]$Source, [string]$Plugin = "", [bool]$Enabled = $true) {
    $Path = [IO.Path]::GetFullPath($Path)
    $metadata = Read-SkillMetadata $Path
    if ($null -eq $metadata) { return }
    $metadata.plugin = $Plugin
    $metadata.enabled = $Enabled
    $metadata.source = $Source
    $metadata.ignored = $false
    foreach ($ignored in $ignoredRoots) {
        if ($Path.Equals($ignored, [StringComparison]::OrdinalIgnoreCase) -or
            $Path.StartsWith($ignored.TrimEnd("\") + "\", [StringComparison]::OrdinalIgnoreCase)) { $metadata.ignored = $true }
    }
    if (@($candidates | Where-Object { $_.path -ieq $Path }).Count -eq 0) { $candidates.Add($metadata) }
}

function Add-SkillRoot([string]$Directory, [string]$Source) {
    if (-not [IO.Directory]::Exists($Directory)) { return }
    try {
        if ([IO.File]::Exists((Join-Path $Directory "SKILL.md"))) { Add-SkillObservation (Join-Path $Directory "SKILL.md") $Source }
        foreach ($child in [IO.Directory]::GetDirectories($Directory)) {
            Add-SkillObservation (Join-Path $child "SKILL.md") $Source
        }
    } catch [IO.IOException] {
        Add-ReadinessBlocker "SKILL_LOCATION_UNREADABLE" "Cannot inspect skill directory: $Directory" "Resolve the metadata access problem separately."
    } catch [UnauthorizedAccessException] {
        Add-ReadinessBlocker "SKILL_LOCATION_UNREADABLE" "Cannot inspect skill directory: $Directory" "Resolve the metadata access problem separately."
    }
}

$requirements = @{
    "grill-with-docs" = @(
        @{name="grill-with-docs";invocation="either"},
        @{name="grilling";invocation="model"},
        @{name="domain-modeling";invocation="model"}
    )
    "to-spec" = @(@{name="to-spec";invocation="either"})
    "to-tickets" = @(@{name="to-tickets";invocation="either"})
    "implement" = @(@{name="implement";invocation="either"}, @{name="tdd";invocation="model"}, @{name="code-review";invocation="model"})
    "code-review" = @(@{name="code-review";invocation="either"})
    "retro" = @(@{name="retro";invocation="either"}, @{name="writing-for-agents";invocation="model"})
}
if (-not $requirements.ContainsKey($Stage)) {
    Add-ReadinessBlocker "UNSUPPORTED_STAGE" "Unsupported delivery stage: $Stage" "Select a supported Main Flow stage; this command does not provide an unattended execution route."
} elseif (-not $IsWindows) {
    Add-ReadinessBlocker "UNSUPPORTED_PLATFORM" "This native metadata preflight is scoped to Copilot CLI on Windows." "Use separately verified guidance for another client or platform."
} else {
    if (-not (Get-Command copilot -ErrorAction SilentlyContinue)) {
        Add-ReadinessBlocker "MISSING_COMMAND" "The native Copilot CLI command is missing." "Restore the selected client separately; preflight does not install or launch it."
    }
    $project = $null
    try { $project = [IO.Path]::GetFullPath($ProjectPath) }
    catch [ArgumentException], [NotSupportedException], [IO.PathTooLongException] {
        Add-ReadinessBlocker "INVALID_PROJECT_PATH" "The selected project path cannot be normalized." "Provide a valid target-project directory; preflight does not select a substitute."
    }
    $root = $null
    $gitVersionText = if ($null -ne $project) { Invoke-PreflightRead "git" @("--no-optional-locks", "--version") } else { $null }
    $gitVersion = $null
    if ($null -ne $gitVersionText) {
        if ($gitVersionText -notmatch '^git version (\d+\.\d+(?:\.\d+)?)' -or
            -not [Version]::TryParse($Matches[1], [ref]$gitVersion) -or $gitVersion -lt [Version]"2.48") {
            Add-ReadinessBlocker "UNSUPPORTED_GIT" "Git 2.48 or newer could not be verified for read-only monitor and lazy-fetch controls." "Verify or update Git separately; preflight does not invoke repository reads with unsupported control semantics."
        } else {
            $root = Invoke-PreflightRead "git" @("--no-optional-locks", "-C", $project, "rev-parse", "--show-toplevel")
        }
    }
    if ($null -ne $root) {
        $root = [IO.Path]::GetFullPath($root)
        if ($project.TrimEnd("\") -ine $root.TrimEnd("\") -and
            -not $project.StartsWith($root.TrimEnd("\") + "\", [StringComparison]::OrdinalIgnoreCase)) {
            Add-ReadinessBlocker "REPOSITORY_BINDING" "The observed Git worktree does not contain the selected project directory." "Verify project selection and Git worktree redirection separately; preflight does not inspect unrelated target metadata."
            $root = $null
        }
    }
    if ($null -ne $root) {
        $head = Invoke-PreflightRead "git" @("--no-optional-locks", "-C", $project, "rev-parse", "--verify", "HEAD")
        $branch = Invoke-PreflightRead "git" @("--no-optional-locks", "-C", $project, "rev-parse", "--abbrev-ref", "HEAD")
        $changes = Get-ReadOnlyWorktreeChanges $root
        $remotes = Invoke-PreflightRead "git" @("--no-optional-locks", "-C", $project, "remote")
        $report.observations.repository = [ordered]@{
            root=$root; project=$project; head=$head; branch=$branch; gitVersion=$gitVersionText
            taskOwnership="not-established"
            worktreeState=$(if ($null -eq $changes) { "unverifiable" } elseif ($changes.Length) { "dirty" } else { "clean" })
            changes=@($(if ($changes) { $changes -split '\r?\n' }))
            remoteNames=@($(if ($remotes) { $remotes -split '\r?\n' }))
        }
        $instructionFiles = @("AGENTS.md", "CLAUDE.md", ".github\copilot-instructions.md", ".claude\CLAUDE.md")
        $ancestors = [Collections.Generic.List[string]]::new()
        $directory = [IO.DirectoryInfo]::new($project)
        while ($null -ne $directory) {
            $ancestors.Add($directory.FullName)
            if ($directory.FullName.TrimEnd("\") -ieq $root.TrimEnd("\")) { break }
            $directory = $directory.Parent
        }
        $foundInstructions = $false
        foreach ($ancestor in $ancestors) {
            foreach ($relative in $instructionFiles) {
                $path = Join-Path $ancestor $relative
                $text = Read-PreflightText $path
                if ($null -eq $text) { continue }
                if ([string]::IsNullOrWhiteSpace($text)) {
                    Add-ReadinessBlocker "EMPTY_INSTRUCTIONS" "Project instructions are empty: $path" "Complete and approve the project instructions outside preflight."
                } else { $foundInstructions = $true }
                $report.observations.instructions += @{path=$path; scope="project"; nonempty=(-not [string]::IsNullOrWhiteSpace($text))}
            }
        }
        foreach ($relative in @(".github\instructions", ".claude\rules")) {
            $instructionDirectory = Join-Path $root $relative
            if (-not [IO.Directory]::Exists($instructionDirectory)) { continue }
            try { $paths = [IO.Directory]::GetFiles($instructionDirectory, "*.md", [IO.SearchOption]::AllDirectories) }
            catch [IO.IOException] { Add-ReadinessBlocker "INSTRUCTIONS_UNREADABLE" "Cannot inspect scoped instructions: $instructionDirectory" "Resolve project instruction access outside preflight."; continue }
            catch [UnauthorizedAccessException] { Add-ReadinessBlocker "INSTRUCTIONS_UNREADABLE" "Cannot inspect scoped instructions: $instructionDirectory" "Resolve project instruction access outside preflight."; continue }
            foreach ($path in $paths) {
                $text = Read-PreflightText $path
                $report.observations.instructions += @{path=$path; scope="scoped-applicability-not-evaluated"; nonempty=(-not [string]::IsNullOrWhiteSpace($text))}
            }
        }
        if (-not $foundInstructions) {
            Add-ReadinessBlocker "MISSING_INSTRUCTIONS" "No nonempty target-project instructions were observed." "Select and approve project instructions before Main Flow; preflight does not supply delivery policy."
        }
        [void](Read-PreflightText (Join-Path $root "docs\agents\domain.md") $true)
        $trackerPath = Join-Path $root "docs\agents\issue-tracker.md"
        $report.observations.tracker = Get-TrackerObservation $trackerPath ($Stage -in @("to-spec", "to-tickets", "implement", "code-review"))
        if ($Stage -in @("to-spec", "to-tickets")) {
            [void](Read-PreflightText (Join-Path $root "docs\agents\triage-labels.md") $true)
        }
    }
    $personal = $env:USERPROFILE
    $copilotRoot = if ($env:COPILOT_HOME) { [IO.Path]::GetFullPath($env:COPILOT_HOME) } else { Join-Path $personal ".copilot" }
    $settings = Read-PreflightJson (Join-Path $copilotRoot "settings.json")
    $config = Read-PreflightJson (Join-Path $copilotRoot "config.json")
    $report.companyActivation.visibleDefaultPermissionMode = $settings["defaultPermissionMode"]
    $candidates = [Collections.Generic.List[object]]::new()
    Assert-SkillSettings $settings @("skillDirectories", "ignoredSkillsLocations", "disabledSkills") (Join-Path $copilotRoot "settings.json")
    $ignoredRoots = @()
    foreach ($directory in @($settings["ignoredSkillsLocations"])) {
        if ($null -eq $directory) { continue }
        if ($directory -isnot [string] -or -not [IO.Path]::IsPathFullyQualified($directory)) {
            Add-ReadinessBlocker "UNVERIFIABLE_SKILL_LOCATION" "Ignored skill location is not a supported absolute path." "Verify native path resolution separately; preflight does not guess."
        } else { $ignoredRoots += [IO.Path]::GetFullPath($directory) }
    }
    $disabledSkills = @($settings["disabledSkills"])
    $projectSettings = @()
    if ($null -ne $root) {
        foreach ($relative in @(".github\copilot\settings.json", ".github\copilot\settings.local.json", ".claude\settings.json", ".claude\settings.local.json")) {
            $path = Join-Path $root $relative
            $override = Read-PreflightJson $path
            $arrayFields = if ($relative.StartsWith(".github\")) { @("disabledSkills") } else { @() }
            Assert-SkillSettings $override $arrayFields $path
            $projectSettings += ,$override
        }
        foreach ($override in $projectSettings[0..1]) { $disabledSkills += @($override["disabledSkills"]) }
        foreach ($kind in @(".github\skills", ".agents\skills", ".claude\skills")) {
            foreach ($ancestor in $ancestors) { Add-SkillRoot (Join-Path $ancestor $kind) "project" }
        }
    }
    Add-SkillRoot (Join-Path $copilotRoot "skills") "personal"
    if ($copilotRoot -ieq (Join-Path $personal ".copilot")) { Add-SkillRoot (Join-Path $personal ".agents\skills") "personal" }
    foreach ($plugin in @($config["installedPlugins"])) {
        if ($null -eq $plugin) { continue }
        if ($plugin -isnot [Collections.IDictionary] -or $plugin["cache_path"] -isnot [string] -or
            -not [IO.Path]::IsPathFullyQualified($plugin["cache_path"]) -or
            $plugin["name"] -isnot [string] -or [string]::IsNullOrWhiteSpace($plugin["name"]) -or
            $plugin["marketplace"] -isnot [string] -or [string]::IsNullOrWhiteSpace($plugin["marketplace"]) -or
            $plugin["enabled"] -isnot [bool]) {
            Add-ReadinessBlocker "INVALID_PLUGIN_METADATA" "Installed plugin metadata is unverifiable." "Inspect the installed client metadata separately; do not infer missing installation from unverifiable metadata."
            continue
        }
        $manifest = Read-PreflightJson (Join-Path $plugin["cache_path"] ".claude-plugin\plugin.json")
        if ($manifest["name"] -ne $plugin["name"]) {
            Add-ReadinessBlocker "INVALID_PLUGIN_METADATA" "Installed plugin identity does not match its manifest." "Correct or restore the installation separately."
            continue
        }
        $report.companyActivation.message = "plugin installed; company workflow activation incomplete"
        if ($manifest["skills"] -isnot [array] -or
            @($manifest["skills"] | Where-Object { $_ -isnot [string] -or [string]::IsNullOrWhiteSpace($_) }).Count) {
            Add-ReadinessBlocker "INVALID_PLUGIN_METADATA" "Installed plugin skill-folder metadata is not a supported string array." "Verify the native manifest separately; unverifiable discovery does not establish missing installation."
            continue
        }
        $enabledPlugins = if ($settings["enabledPlugins"] -is [Collections.IDictionary]) { $settings["enabledPlugins"] } else { @{} }
        $key = "$($plugin["name"])@$($plugin["marketplace"])"
        $enabled = $plugin["enabled"] -ne $false -and $enabledPlugins[$key] -ne $false
        foreach ($override in $projectSettings) {
            if ($override["enabledPlugins"] -is [Collections.IDictionary] -and $override["enabledPlugins"][$key] -eq $false) { $enabled = $false }
        }
        foreach ($relative in @($manifest["skills"])) {
            if ($relative -isnot [string]) { continue }
            $path = Join-Path $plugin["cache_path"] ($relative.Replace("/", "\"))
            Add-SkillObservation (Join-Path $path "SKILL.md") "plugin" $plugin["name"] $enabled
        }
    }
    foreach ($directory in @($settings["skillDirectories"])) {
        if ($null -eq $directory) { continue }
        if ($directory -isnot [string] -or -not [IO.Path]::IsPathFullyQualified($directory)) {
            Add-ReadinessBlocker "UNVERIFIABLE_SKILL_LOCATION" "Configured skill directory is not a supported absolute path." "Inspect the native skill configuration separately; preflight does not guess path resolution."
            continue
        }
        Add-SkillRoot $directory "custom"
    }
    if ($env:COPILOT_SKILLS_DIRS) {
        Add-ReadinessBlocker "UNVERIFIABLE_SKILL_LOCATION" "COPILOT_SKILLS_DIRS discovery cannot be verified by this metadata reader." "Inspect the native skill catalog separately; no installation is inferred."
    }
    if ($env:COPILOT_PLUGIN_DIR_ONLY -ieq "true") {
        Add-ReadinessBlocker "UNVERIFIABLE_SKILL_CATALOG" "COPILOT_PLUGIN_DIR_ONLY excludes automatic discovery; explicit native plugin directories are not verified." "Inspect the selected native plugin namespace/catalog separately; installed metadata is not missing installation."
    }
    foreach ($required in $requirements[$Stage]) {
        $matching = @($candidates | Where-Object name -EQ $required.name)
        $active = @($matching | Where-Object { -not $_.ignored })
        $candidate = @($(if ($active.Count) { $active[0] } elseif ($matching.Count) { $matching[0] }))
        if ($candidate.Count -eq 0) {
            if (@($blockers | Where-Object { $_.code -in @("INVALID_METADATA", "INVALID_PLUGIN_METADATA", "SKILL_LOCATION_UNREADABLE", "UNVERIFIABLE_SKILL_LOCATION", "UNVERIFIABLE_SKILL_CATALOG", "READ_FAILED", "REPOSITORY_BINDING", "INVALID_PROJECT_PATH", "UNSUPPORTED_GIT", "MISSING_COMMAND") }).Count) {
                $report.observations.skills += @{name=$required.name; status="unverifiable"; userInvocable=$null; modelInvocable=$null}
                Add-ReadinessBlocker "UNVERIFIABLE_SKILL" "Required skill discovery is unverifiable: $($required.name)" "Resolve the reported metadata gap separately; do not infer missing installation."
            } else {
                $report.observations.skills += @{name=$required.name; status="missing"; userInvocable=$false; modelInvocable=$false}
                Add-ReadinessBlocker "MISSING_SKILL" "Required skill metadata was not found: $($required.name)" "Restore the required native skill separately; preflight does not install plugins."
            }
            continue
        }
        $skill = $candidate[0]
        if (@($active | ForEach-Object source | Select-Object -Unique).Count -gt 1 -or @($active | Where-Object source -EQ "plugin").Count -gt 1) {
            $report.observations.skills += @{name=$required.name; status="installed-ambiguous"; paths=@($active.path); userInvocable=$null; modelInvocable=$null}
            Add-ReadinessBlocker "AMBIGUOUS_SKILL" "Multiple native metadata sources provide the required skill: $($required.name)" "Verify the selected native namespace/catalog separately; preflight does not guess cross-source precedence."
            continue
        }
        if ($skill.ignored) {
            $report.observations.skills += @{name=$skill.name; status="installed-ignored"; path=$skill.path; userInvocable=$null; modelInvocable=$null}
            Add-ReadinessBlocker "IGNORED_SKILL" "Required skill metadata exists in a visibly ignored location: $($skill.name)" "Review the ignored skill location separately; installation is not missing."
            continue
        }
        if (-not $skill.valid) {
            $report.observations.skills += @{name=$skill.name; status="installed-unverifiable"; path=$skill.path; userInvocable=$null; modelInvocable=$null}
            Add-ReadinessBlocker "UNVERIFIABLE_SKILL" "Required skill exists but its invocation metadata is unverifiable: $($skill.name)" "Inspect the supported skill frontmatter separately; do not infer a missing plugin."
            continue
        }
        $disabled = -not $skill.enabled -or @($disabledSkills | Where-Object { $_ -ieq $skill.name -or $_ -ieq "$($skill.plugin):$($skill.name)" }).Count -gt 0
        $status = if ($disabled) { "installed-disabled" } elseif (-not $skill.modelInvocable -and $skill.userInvocable) { "installed-user-only" } else { "installed" }
        $report.observations.skills += @{name=$skill.name; status=$status; path=$skill.path; userInvocable=$skill.userInvocable; modelInvocable=$skill.modelInvocable; requiredInvocation=$required.invocation}
        if ($disabled) {
            Add-ReadinessBlocker "DISABLED_SKILL" "Required skill is installed but visibly disabled: $($skill.name)" "Review the disabled skill/plugin settings separately; installation is not missing."
        } elseif (($required.invocation -eq "model" -and -not $skill.modelInvocable) -or (-not $skill.userInvocable -and -not $skill.modelInvocable)) {
            Add-ReadinessBlocker "SKILL_INVOCATION_RESTRICTED" "Installed skill cannot satisfy its required invocation: $($skill.name)" "Use an approved native invocation or resolve the metadata restriction separately; do not treat this as a missing plugin."
        }
    }
}
$report.observations.permissionEvidence = Get-PermissionEvidenceObservation $PermissionEvidencePath $PermissionContextPath ($PSBoundParameters.ContainsKey("PermissionContextPath")) $report.observations.repository ($PSBoundParameters.ContainsKey("PermissionEvidencePath"))
$report.status = if ($blockers.Count) { "blocked" } else { "ready" }
$report.blockers = @($blockers.ToArray())
$report | ConvertTo-Json -Depth 12
exit $(if ($blockers.Count) { 1 } else { 0 })
