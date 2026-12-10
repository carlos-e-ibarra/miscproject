# Pure logic: reads usage.json and turns it into what the widget shows. No network, no logins.
$script:StaleMinutes = 35
$script:Dot = [string][char]0xB7

function Read-Usage([string]$Path) {
  if (-not (Test-Path -LiteralPath $Path)) { return @{ ok = $false; why = 'Waiting for Claude' } }
  try {
    $fs = [IO.File]::Open($Path, 'Open', 'Read', 'ReadWrite,Delete')
    try { $sr = New-Object IO.StreamReader($fs); $text = $sr.ReadToEnd() } finally { $fs.Dispose() }
  } catch { return @{ ok = $false; why = 'File is busy' } }
  try {
    $j = $text | ConvertFrom-Json -ErrorAction Stop
    $t = [DateTimeOffset]::FromUnixTimeMilliseconds([int64]$j.t)
    $w = @(foreach ($x in $j.windows) {
      if ($x.kind -notin 'five_hour', 'seven_day' -or $null -eq $x.pct) { continue }
      $r = $null; if ($x.resetsAt) { $r = ConvertTo-Time $x.resetsAt }
      @{ kind = $x.kind; pct = [double]$x.pct; resetsAt = $r }
    })
    if ([int64]$j.t -le 0 -or $w.Count -eq 0) { throw 'no data' }
    return @{ ok = $true; t = $t; windows = $w }
  } catch { return @{ ok = $false; why = 'Unreadable data' } }
}

function ConvertTo-Time($v) {
  if ($v -is [datetime]) { return [DateTimeOffset]$v }
  [DateTimeOffset]::Parse([string]$v, [Globalization.CultureInfo]::InvariantCulture)
}

function Format-Left([TimeSpan]$s) {
  if ($s.TotalMinutes -lt 1) { return '<1m' }
  if ($s.Days -gt 0) { return "$($s.Days)d $($s.Hours)h" }
  if ($s.Hours -gt 0) { return "$($s.Hours)h $($s.Minutes)m" }
  "$($s.Minutes)m"
}

function Get-Level([double]$pct) { if ($pct -ge 90) { 'red' } elseif ($pct -ge 70) { 'yellow' } else { 'ok' } }

function Get-View($u, [DateTimeOffset]$now) {
  if (-not $u.ok) { return @{ ok = $false; why = $u.why; stale = $true; rows = @() } }
  $stale = ($now - $u.t).TotalMinutes -gt $script:StaleMinutes
  $rows = @(foreach ($w in $u.windows) {
    $isFive = $w.kind -eq 'five_hour'
    $reset = $w.resetsAt -and $w.resetsAt -le $now
    $left = if ($w.resetsAt -and -not $reset) { Format-Left ($w.resetsAt - $now) } else { '' }
    $pace = $null
    if ($w.resetsAt -and -not $reset) {
      $hours = if ($isFive) { 5 } else { 168 }
      # Share of the window gone when the number was read, not now.
      $gone = 1 - (($w.resetsAt - $u.t).TotalHours / $hours)
      if ($gone -ge 0.1 -and $gone -le 1) { $pace = [int][math]::Round($w.pct / $gone) }
    }
    $num = "$([math]::Round($w.pct))%"
    @{ kind = $w.kind; tag = $(if ($isFive) { '5h' } else { 'Wk' }); name = $(if ($isFive) { '5-hour' } else { 'Weekly' })
       pct = $(if ($reset) { $null } else { $w.pct }); left = $left; pace = $pace; resetsAt = $w.resetsAt
       level = $(if ($stale -or $reset) { 'gray' } else { Get-Level $w.pct })
       num = $(if ($reset) { 'reset' } else { $num }) }
  })
  $slim = ($rows | ForEach-Object { if ($_.left) { "$($_.tag) $($_.num) $script:Dot $($_.left)" } else { "$($_.tag) $($_.num)" } }) -join ' | '
  if ($stale) { $slim += ' | STALE' }
  @{ ok = $true; stale = $stale; rows = $rows; slim = $slim; age = (Format-Left ($now - $u.t)) }
}
