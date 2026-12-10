. "$PSScriptRoot\lib.ps1"
$script:bad = 0
function Check($name, $got, $want) { if ("$got" -eq "$want") { "PASS  $name" } else { $script:bad++; "FAIL  $name  got [$got] want [$want]" } }
$dir = Join-Path ([IO.Path]::GetTempPath()) ("um-" + [guid]::NewGuid().ToString('n')); [void](New-Item -ItemType Directory $dir); $f = "$dir\usage.json"
$now = [DateTimeOffset]::Parse('2026-12-10T08:00:00Z')
function Save($pct, $ageMin = 0) {
  $t = $now.AddMinutes(-$ageMin).ToUnixTimeMilliseconds()
  [IO.File]::WriteAllText($f, "{`"t`":$t,`"windows`":[{`"kind`":`"five_hour`",`"pct`":$pct,`"resetsAt`":`"2026-12-10T10:10:00.112Z`"},{`"kind`":`"seven_day`",`"pct`":61,`"resetsAt`":`"2026-12-13T09:00:00Z`"}]}")
}
Save 10; $v = Get-View (Read-Usage $f) $now; Check '10% is normal' $v.rows[0].level 'ok'
Check 'slim text' $v.slim "5h 10% $Dot 2h 10m | Wk 61% $Dot 3d 1h"
Save 75; $v = Get-View (Read-Usage $f) $now; Check '75% is yellow' $v.rows[0].level 'yellow'
Check 'pace' $v.rows[0].pace 132
Save 95; $v = Get-View (Read-Usage $f) $now; Check '95% is red' $v.rows[0].level 'red'
Check '70 edge' (Get-Level 70) 'yellow'; Check '90 edge' (Get-Level 90) 'red'; Check '69.9 edge' (Get-Level 69.9) 'ok'
Save 95 35; Check '35 min is not stale' (Get-View (Read-Usage $f) $now).stale 'False'
Save 95 36; $v = Get-View (Read-Usage $f) $now; Check '36 min is stale' $v.stale 'True'; Check 'stale is gray' $v.rows[0].level 'gray'; Check 'stale label' ($v.slim -match 'STALE$') 'True'
Save 95; $v = Get-View (Read-Usage $f) $now.AddHours(3); Check 'after reset, old number hidden' $v.rows[0].num 'reset'; Check 'after reset, pct empty' $v.rows[0].pct ''
Check 'missing file' (Read-Usage "$dir\nope.json").why 'Waiting for Claude'
$lock = [IO.File]::Open($f, 'Open', 'ReadWrite', 'None'); Check 'locked file' (Read-Usage $f).why 'File is busy'; $lock.Dispose()
foreach ($junk in '{"t":17', '', '{}', '[]', '{"t":1,"windows":[]}', '{"t":1,"windows":[{"kind":"five_hour"}]}', 'null') { [IO.File]::WriteAllText($f, $junk); Check "malformed $junk" (Read-Usage $f).why 'Unreadable data' }
[IO.File]::WriteAllText($f, "{`"t`":$($now.ToUnixTimeMilliseconds()),`"windows`":[{`"kind`":`"seven_day`",`"pct`":5,`"resetsAt`":null}]}")
$v = Get-View (Read-Usage $f) $now; Check 'row with no data hidden' $v.rows.Count 1; Check 'no reset time, none invented' $v.slim 'Wk 5%'
Remove-Item -LiteralPath $f; Remove-Item -LiteralPath $dir
if ($bad) { "$bad FAILED"; exit 1 } else { 'ALL PASSED' }
