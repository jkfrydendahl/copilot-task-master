Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "model-admissibility.ps1")
$script:Failed = 0
function Assert-True($Condition, $Message) { if (-not $Condition) { throw $Message } }
function Run-Test($Name, [scriptblock]$Action) {
    try { & $Action; Write-Host "PASS: $Name" } catch { $script:Failed++; Write-Host "FAIL: $Name -- $_" }
}
$now = [datetime]"2026-09-08T00:00:00Z"
$cap = @{asOf="2026-09-01"; vision=$true; supportedContexts=@("default","long_context"); supportedEfforts=@("low","medium","high")}
$prices = @{verifiedAtUtc="2026-09-01"; tiers=@{default=@{inputPerMillion=4;outputPerMillion=20};long_context=@{inputPerMillion=8;outputPerMillion=30}}}
$req = @{inputCeilingPerMillion=2;outputCeilingPerMillion=10;requiresVision=$true;requiresCliAgent=$true;costSensitive=$false}
function Verdict($Requirement=$req, $Capability=$cap, $Price=$prices, $Context="default", $Verified=$true) {
    Get-ModelAdmissibilityVerdict -ModelId "one" -ProfileKey "test" -AvailabilityVerified $Verified -AvailableModels @("one") -CapabilityRecord $Capability -PricingRecord $Price -ProfileRequirement $Requirement -ProfileContextTier $Context -ProfileEffort "medium" -NowUtc $now
}
Run-Test "Hard budgets exclude; advisory budgets warn without excluding" {
    $v = Verdict
    Assert-True $v.admissible "Advisory price ceiling excluded candidate"
    Assert-True ($v.warningCodes -contains "pricing_input_exceeds_ceiling") "Missing advisory warning"
    $hard = $req.Clone(); $hard.costSensitive=$true
    Assert-True (-not (Verdict -Requirement $hard).admissible) "Hard cap bypassed"
}
Run-Test "Independent price expiry has an exact boundary" {
    $p = $prices.Clone(); $p.verifiedAtUtc=$now.AddDays(-45).ToString("o")
    Assert-True (Verdict -Price $p).admissible "45 day boundary"
    $p.verifiedAtUtc=$now.AddDays(-45).AddSeconds(-1).ToString("o")
    Assert-True ((Verdict -Price $p).reasonCodes -contains "pricing_stale") "Expired price admitted"
    Assert-True ((Verdict -Price $null).reasonCodes -contains "pricing_missing") "Missing price admitted"
}
Run-Test "Capability timestamps and required vision remain independent of pricing" {
    $before = $cap | ConvertTo-Json -Compress
    $c = $cap.Clone(); $c.asOf="2026-01-01"
    Assert-True ((Verdict -Capability $c).reasonCodes -contains "capabilities_stale") "Fresh prices refreshed capabilities"
    $c=$cap.Clone(); $c.vision=$null
    Assert-True ((Verdict -Capability $c).reasonCodes -contains "vision_unknown") "Unknown vision"
    Assert-True (($cap | ConvertTo-Json -Compress) -ceq $before) "Capability mutated"
}
Run-Test "Resolved context tier and uncached price are explicit" {
    $v=Verdict -Context "long_context"
    Assert-True ($v.pricing.inputPerMillion -eq 8 -and $v.pricing.tier -eq "long_context") "Wrong tier"
    Assert-True (-not (Verdict -Verified $false).admissible) "Unverified availability"
}
Run-Test "Invalid prices never become free models" {
    foreach ($bad in @($null, -1, [double]::NaN, [double]::PositiveInfinity, "2")) {
        $p=@{verifiedAtUtc="2026-09-01";tiers=@{default=@{inputPerMillion=$bad;outputPerMillion=10}}}
        Assert-True ((Verdict -Price $p).reasonCodes -contains "pricing_invalid") "Invalid price accepted"
    }
}
Run-Test "A bounded default price is not a price for undocumented long-context usage" {
    $p=@{verifiedAtUtc="2026-09-01";tiers=@{default=@{inputPerMillion=1;outputPerMillion=5;thresholdInputTokens=200000}}}
    Assert-True ((Verdict -Price $p -Context "long_context").reasonCodes -contains "pricing_missing") "Bounded default used for long context"
}
if ($script:Failed) { exit 1 }
