# The pet: which mood, and which pixels. O=body K=eye S=sweat H=heart Y=sparkle Z=snore
function Get-Mood($v) {
  if (-not $v.ok -or $v.stale) { return 'sleep' }
  $levels = @($v.rows | ForEach-Object { $_.level })
  if ($levels -contains 'red') { 'panic' } elseif ($levels -contains 'yellow') { 'worried' } elseif (@($v.rows | Where-Object { $_.num -eq 'reset' }).Count) { 'party' } else { 'happy' }
}
function Get-PetRows([string]$mood, [int]$f, [bool]$loved) {
  $e2 = '..OOKOOOOKOO..'; $e3 = 'OOOOKOOOOKOOOO'; $shut = 'OOOKKOOOOKKOOO'; $open = '..OOOOOOOOOO..'
  $step = $f % 2 -eq 0
  if ($loved -or $mood -eq 'party') { $top = $(if ($loved) { @('..........H.H.', '..........HHH.', '...........H..') } else { $(if ($step) { @('Y.....Y.....Y.', '...Y.....Y....', '..............') } else { @('...Y.....Y....', 'Y.....Y.....Y.', '..............') }) }) }
  elseif ($mood -eq 'sleep') { $top = $(if ($f % 8 -lt 4) { @('.........ZZZZ.', '...........Z..', '..........Z...', '.........ZZZZ.') } else { @('..............', '..............', '...........ZZZ', '..............') }) }
  elseif ($mood -eq 'panic') { $top = $(if ($step) { @('S............S', '.S..........S.', '..............') } else { @('..............', 'S............S', '.S..........S.') }) }
  elseif ($mood -eq 'worried') { $top = $(if ($f % 8 -lt 4) { @('..............', '............S.', '............S.') } else { @('..............', '..............', '............S.') }) }
  else { $top = @('..............', '..............', '..............') }
  $closed = $loved -or $mood -eq 'sleep' -or ($mood -ne 'panic' -and $f % 16 -eq 0)
  $eyes = if ($closed) { @($open, $shut) } elseif ($mood -eq 'panic') { @('..OKKOOOOKKO..', 'OOOKKOOOOKKOOO') } else { @($e2, $e3) }
  $walk = $mood -in 'panic', 'party' -or $loved
  $legs = if ($mood -eq 'sleep') { @('..............', '..............') } elseif ($walk -and $step) { @('..O..O..O..O..', '.O...O..O...O.') } else { @('...O.O..O.O...', '...O.O..O.O...') }
  if ($mood -eq 'sleep') { if ($loved) { $top = @('..............') + $top }; return $top + @($open) + $eyes + @('OOOOOOOOOOOOOO', $open, $open, '..............') }
  # Hop: the same body one pixel higher.
  $bodyRows = @($open) + $eyes + @('OOOOOOOOOOOOOO', $open, $open)
  if ($walk -and $step) { $top[0..1] + $bodyRows + $legs + @('..............') } else { $top + $bodyRows + $legs }
}
$script:PetColors = @{ O = '#FFD97757'; K = '#FF1E1E22'; S = '#FF6EC1FF'; H = '#FFFF6B9A'; Y = '#FFF2C94C'; Z = '#FFB8B8C8' }
