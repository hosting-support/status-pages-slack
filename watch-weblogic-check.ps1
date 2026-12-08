<#
.SYNOPSIS
  Tells Slack when the WebLogic log check stops sending results, and when it's back.

.DESCRIPTION
  The WebLogic log check runs on a utility server inside CMiC's network (its code is in
  CMiC-Hosting-Support/log-monitoring) and pushes its results to the weblogic-logs-data branch
  every 5 minutes. When that server stops checking (a restart, a sign-out, or an error in every
  run), the tile only turns grey with "No recent data". From Dec 5 to Dec 8 2026 it was down for
  3 days before anyone noticed.

  The publish job runs this after fetching those results. It posts:
    - once, when the results are more than -StaleMinutes old
    - a reminder every -RemindHours while they stay old
    - once, when fresh results arrive again
  What it already posted is kept in the status-data branch as weblogic-watch.json.

  Posts go to #hostingsupport through the SLACK_WEBHOOK_URL_WEBLOGIC secret (the webhook of the
  Slack app the WebLogic check posts as). Without it, this only logs what it would post.
  Pausing the WebLogic alerts in Slack doesn't silence this: a pause is for log delays DBAS
  already know about, not for the check itself being down.

.EXAMPLE
  ./watch-weblogic-check.ps1 -StateIn previous-weblogic-watch.json -StateOut weblogic-watch.json
#>
param(
    [string]$Snapshot     = 'status/weblogic-logs.json',
    [string]$StateIn      = '',
    [string]$StateOut     = 'weblogic-watch.json',
    [string]$ServiceFile  = 'services/weblogic-logs.json',
    [int]$StaleMinutes    = 30,
    [int]$RemindHours     = 24,
    [string]$WebhookUrl   = $env:SLACK_WEBHOOK_URL_WEBLOGIC,
    [string]$Now          = '',       # for testing: pretend it's this UTC time
    [switch]$DryRun
)

$ErrorActionPreference = 'Stop'
$culture = [Globalization.CultureInfo]::InvariantCulture

# PowerShell 7's ConvertFrom-Json turns ISO strings into dates, Windows PowerShell doesn't
function ConvertTo-Utc($v) {
    if ($null -eq $v -or "$v" -eq '') { return $null }
    if ($v -is [datetime]) { if ($v.Kind -eq 'Local') { return $v.ToUniversalTime() } return [datetime]::SpecifyKind($v, 'Utc') }
    [datetimeoffset]::Parse([string]$v, $culture, [Globalization.DateTimeStyles]::AssumeUniversal).UtcDateTime
}
$tz = $null
foreach ($id in 'America/New_York', 'Eastern Standard Time') { try { $tz = [TimeZoneInfo]::FindSystemTimeZoneById($id); break } catch { } }
function Format-Eastern($utc) { [TimeZoneInfo]::ConvertTimeFromUtc($utc, $tz).ToString('ddd MMM d HH:mm', $culture) + ' ET' }
function Format-Age($span) {
    if ($span.TotalHours -ge 24) { '{0}d {1}h' -f [int][Math]::Floor($span.TotalDays), $span.Hours }
    elseif ($span.TotalMinutes -ge 60) { '{0}h {1}m' -f [int][Math]::Floor($span.TotalHours), $span.Minutes }
    else { '{0}m' -f [int][Math]::Floor($span.TotalMinutes) }
}

$nowUtc = if ($Now) { ConvertTo-Utc $Now } else { [datetime]::UtcNow }
$state  = if ($StateIn -and (Test-Path $StateIn) -and (Get-Item $StateIn).Length) { Get-Content $StateIn -Raw | ConvertFrom-Json } else { $null }
function Save-State($s) { $s | ConvertTo-Json | Set-Content -Path $StateOut -Encoding UTF8 }

if (-not (Test-Path $Snapshot)) {
    # no results branch at all: nothing to compare, keep what was posted so far
    Write-Host "No WebLogic results found ($Snapshot); nothing to check"
    if ($state) { Save-State $state }
    return
}
$checked = ConvertTo-Utc (Get-Content $Snapshot -Raw | ConvertFrom-Json).checkedAt
if (-not $checked) { Write-Host "The WebLogic results have no checkedAt time"; if ($state) { Save-State $state }; return }
$age   = $nowUtc - $checked
$stale = $age.TotalMinutes -gt $StaleMinutes

$wasStale   = [bool]($state -and $state.stale)
$lastResult = if ($state) { ConvertTo-Utc $state.lastResult } else { $null }   # last results before it stopped
$lastPost   = if ($state) { ConvertTo-Utc $state.lastPost } else { $null }

$text = $null; $color = $null
$howTo = 'Sign in to the utility server, then check the "WebLogic log check" task and weblogic-logs\run.log (log-monitoring README, Troubleshooting).'
if ($stale -and -not $wasStale) {
    $color = '#E01E5A'
    $text  = "*The WebLogic log check has stopped.* No results from the utility server since $(Format-Eastern $checked) ($(Format-Age $age) ago), so no log alerts are being sent and the tile shows No recent data.`n$howTo"
    $lastResult = $checked
} elseif ($stale -and (-not $lastPost -or ($nowUtc - $lastPost).TotalHours -ge $RemindHours)) {
    $color = '#E01E5A'
    $text  = "*The WebLogic log check is still stopped.* No results since $(Format-Eastern $checked) ($(Format-Age $age) ago).`n$howTo"
} elseif (-not $stale -and $wasStale) {
    $color = '#2EB67D'
    $from  = if ($lastResult) { $lastResult } else { $checked }
    $text  = "*The WebLogic log check is running again.* Results stopped after $(Format-Eastern $from) and resumed at $(Format-Eastern $checked) (a gap of $(Format-Age ($checked - $from)))."
}

$posted = $false
if ($text) {
    $label = ':scroll: *WebLogic Logs (AWS us-east-1)*'
    if (Test-Path $ServiceFile) { try { $l = (Get-Content $ServiceFile -Raw | ConvertFrom-Json).label; if ($l) { $label = $l } } catch { } }
    if ($DryRun -or -not $WebhookUrl) {
        Write-Host "$(if (-not $DryRun) { 'No SLACK_WEBHOOK_URL_WEBLOGIC secret, so not posting. ' })Would post ($color):`n$label`n$text"
        $posted = [bool]$DryRun     # a dry run counts as posted, so tests can follow the sequence
    } else {
        $json = @{
            unfurl_links = $false
            attachments  = @(@{
                color    = $color
                fallback = ($text -replace '[*>]', '')
                blocks   = @(
                    @{ type = 'context'; elements = @(@{ type = 'mrkdwn'; text = $label }) },
                    @{ type = 'section'; text = @{ type = 'mrkdwn'; text = $text } }
                )
            })
        } | ConvertTo-Json -Depth 8 -Compress
        try {
            Invoke-RestMethod -Uri $WebhookUrl -Method Post -ContentType 'application/json; charset=utf-8' -Body ([Text.Encoding]::UTF8.GetBytes($json)) | Out-Null
            $posted = $true
            Write-Host "Posted: $($text -replace "`n", ' ')"
        } catch {
            # not marked as posted, so the next run tries again
            Write-Host "::warning::Couldn't post the WebLogic check alert to Slack: $($_.Exception.Message)"
        }
    }
}

# what's been posted decides the saved state: an alert that didn't go out is tried again next run
if ($text -and -not $posted) {
    if ($state) { Save-State $state } else { Save-State @{ stale = $false } }
} else {
    Save-State @{
        stale      = $stale
        lastResult = $(if ($stale -and $lastResult) { $lastResult.ToString('o') } else { $null })
        lastPost   = $(if ($posted) { $nowUtc.ToString('o') } elseif ($stale -and $lastPost) { $lastPost.ToString('o') } else { $null })
    }
}
Write-Host "WebLogic results are $(Format-Age $age) old ($(if ($stale) { 'stopped' } else { 'running' }))"
