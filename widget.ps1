# Usage Meter: floating widget + tray icon. Reads usage.json beside this file; only writes settings.json.
param([string]$Shot, [switch]$Slim, [string]$Data, [int]$Frame = 1)
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, System.Windows.Forms, System.Drawing
Add-Type -Namespace UM -Name Win -MemberDefinition '[DllImport("user32.dll")] public static extern int GetWindowLong(IntPtr h,int i);[DllImport("user32.dll")] public static extern int SetWindowLong(IntPtr h,int i,int v);[DllImport("user32.dll")] public static extern bool DestroyIcon(IntPtr h);[DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr h,IntPtr after,int x,int y,int w,int t,uint f);'
. "$PSScriptRoot\lib.ps1"
. "$PSScriptRoot\pet.ps1"

$mine = $false; $mutex = New-Object Threading.Mutex($true, 'UsageMeter.Desktop.Widget', [ref]$mine)
if (-not $mine -and -not $Shot) { exit }

$dataFile = $(if ($Data) { $Data } else { "$PSScriptRoot\usage.json" }); $setFile = "$PSScriptRoot\settings.json"
$set = @{ slim = $true; left = $null; top = $null; clickThrough = $false; alerted = @{} }
try { $s = Get-Content -LiteralPath $setFile -Raw -ErrorAction Stop | ConvertFrom-Json
  foreach ($k in 'slim', 'left', 'top', 'clickThrough') { if ($null -ne $s.$k) { $set[$k] = $s.$k } }
  if ($s.alerted) { $s.alerted.PSObject.Properties | ForEach-Object { $set.alerted[$_.Name] = $_.Value } } } catch {}
if ($Slim) { $set.slim = $true } elseif ($Shot) { $set.slim = $false }
function Save-Settings { if (-not $Shot) { [IO.File]::WriteAllText($setFile, ($set | ConvertTo-Json)) } }

$colors = @{ ok = '#FF6FCF97'; yellow = '#FFF2C94C'; red = '#FFFF6B6B'; gray = '#FF8A8A8A' }
function New-Brush($c) { (New-Object Windows.Media.BrushConverter).ConvertFromString($c) }

[xml]$xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
 Title="Usage Meter" WindowStyle="None" AllowsTransparency="True" Background="Transparent" Topmost="True" ShowInTaskbar="False"
 ShowActivated="False" ResizeMode="NoResize" SizeToContent="WidthAndHeight" FontFamily="Segoe UI" FontSize="13">
 <Border x:Name="Card" CornerRadius="10" Background="#F01E1E22" BorderBrush="#33FFFFFF" BorderThickness="1"><StackPanel Orientation="Horizontal"><Canvas x:Name="Pet" VerticalAlignment="Center" Margin="0,0,12,0"/><StackPanel x:Name="Body" VerticalAlignment="Center"/></StackPanel></Border>
</Window>
'@
$win = [Windows.Markup.XamlReader]::Load((New-Object Xml.XmlNodeReader $xaml))
$card = $win.FindName('Card'); $body = $win.FindName('Body'); $pet = $win.FindName('Pet')

function New-Text($text, $color, $size = 13, $weight = 'Normal') {
  $t = New-Object Windows.Controls.TextBlock; $t.Text = $text; $t.Foreground = New-Brush $color; $t.FontSize = $size; $t.FontWeight = $weight; $t.VerticalAlignment = 'Center'; $t
}

function Show-View($v) {
  $body.Children.Clear()
  if ($set.slim) {
    $card.Height = 36; $body.Width = [double]::NaN; $card.Padding = '12,0'
    $line = New-Object Windows.Controls.StackPanel; $line.Orientation = 'Horizontal'
    if (-not $v.ok) { [void]$line.Children.Add((New-Text $v.why $colors.gray)) }
    $first = $true
    foreach ($r in $v.rows) {
      if (-not $first) { [void]$line.Children.Add((New-Text '   |   ' '#FF5A5A5A')) }; $first = $false
      [void]$line.Children.Add((New-Text "$($r.tag) " '#FFB8B8B8'))
      [void]$line.Children.Add((New-Text $r.num $colors[$r.level] 14 'SemiBold'))
      if ($r.left) { [void]$line.Children.Add((New-Text " $Dot $($r.left)" '#FFB8B8B8')) }
    }
    if ($v.ok -and $v.stale) { [void]$line.Children.Add((New-Text '   STALE' $colors.gray 12 'Bold')) }
    [void]$body.Children.Add($line)
  } else {
    $card.Height = [double]::NaN; $body.Width = 236; $card.Padding = '16,12'
    [void]$body.Children.Add((New-Text 'Claude usage' '#FFFFFFFF' 14 'SemiBold'))
    if (-not $v.ok) { [void]$body.Children.Add((New-Text $v.why $colors.gray)) }
    foreach ($r in $v.rows) {
      $head = New-Object Windows.Controls.DockPanel; $head.Margin = '0,10,0,4'; $head.LastChildFill = $false
      $n = New-Text $r.name '#FFD0D0D0'; $p = New-Text $r.num $colors[$r.level] 15 'SemiBold'
      [Windows.Controls.DockPanel]::SetDock($p, 'Right'); [void]$head.Children.Add($p); [void]$head.Children.Add($n); [void]$body.Children.Add($head)
      $track = New-Object Windows.Controls.Border; $track.Height = 6; $track.CornerRadius = 3; $track.Background = New-Brush '#FF3A3A40'
      if ($null -ne $r.pct) { $fill = New-Object Windows.Controls.Border; $fill.CornerRadius = 3; $fill.HorizontalAlignment = 'Left'; $fill.Width = 236 * [math]::Min(100, $r.pct) / 100; $fill.Background = New-Brush $colors[$r.level]; $track.Child = $fill }
      [void]$body.Children.Add($track)
      $sub = @(); if ($r.left) { $sub += "Resets in $($r.left)" }; if ($null -ne $r.pace) { $sub += $(if ($r.pace -gt 100) { 'on pace to run out' } else { "on pace for $($r.pace)%" }) }
      if ($sub) { $x = New-Text ($sub -join " $Dot ") '#FF9A9A9A' 11; $x.Margin = '0,4,0,0'; [void]$body.Children.Add($x) }
    }
    if ($v.ok) { $x = New-Text $(if ($v.stale) { "STALE $Dot updated $($v.age) ago" } else { "Updated $($v.age) ago" }) $colors.gray 11; $x.Margin = '0,10,0,0'; [void]$body.Children.Add($x) }
  }
}

$script:petFrame = 0; $script:petKey = ""; $script:mood = "sleep"; $script:lovedUntil = [datetime]::MinValue; $script:petBrush = @{}
foreach ($k in $PetColors.Keys) { $script:petBrush["$k"] = New-Brush $PetColors[$k]; $script:petBrush["$k"].Freeze() }
function Show-Pet {
  $px = if ($set.slim) { 2.5 } else { 5 }
  $rows = Get-PetRows $script:mood $script:petFrame ([datetime]::Now -lt $script:lovedUntil)
  $key = "$px" + ($rows -join "/"); if ($key -eq $script:petKey) { return }; $script:petKey = $key
  $pet.Children.Clear(); $pet.Width = 14 * $px; $pet.Height = 11 * $px
  for ($y = 0; $y -lt $rows.Count; $y++) { foreach ($m in [regex]::Matches($rows[$y], "([OKSHYZ])\1*")) {
    $q = New-Object Windows.Shapes.Rectangle; $q.Width = $m.Length * $px; $q.Height = $px; $q.Fill = $script:petBrush[$m.Groups[1].Value]; $q.SnapsToDevicePixels = $true
    [Windows.Controls.Canvas]::SetLeft($q, $m.Index * $px); [Windows.Controls.Canvas]::SetTop($q, $y * $px); [void]$pet.Children.Add($q) } }
}

# Petting asks the mod for fresh numbers, then waits up to 15 seconds for them.
$script:asked = $null; $script:note = ""; $script:noteUntil = [datetime]::MinValue
function Request-Refresh {
  if ($script:asked) { return }
  try { [IO.File]::WriteAllText("$PSScriptRoot\refresh.request", ""); $script:asked = [DateTimeOffset]::Now; $script:note = "refreshing..."; $script:noteUntil = [datetime]::Now.AddSeconds(20); Update-All } catch {}
}
function Step-Refresh($u) {
  if (-not $script:asked) { return }
  if ($u.ok -and $u.t -gt $script:asked) { $script:note = "fresh!" }
  elseif (([DateTimeOffset]::Now - $script:asked).TotalSeconds -gt 15) { $script:note = "open Claude Code to refresh"; Remove-Item -LiteralPath "$PSScriptRoot\refresh.request" -ErrorAction SilentlyContinue }
  else { return }
  $script:asked = $null; $script:noteUntil = [datetime]::Now.AddSeconds(4)
}
function Show-Note {
  if (-not $script:note -or [datetime]::Now -gt $script:noteUntil) { return }
  if ($set.slim) { [void]$body.Children[0].Children.Add((New-Text "   $script:note" "#FFFF9EBF" 12)) } else { [void]$body.Children.Add((New-Text $script:note "#FFFF9EBF" 11)) }
}

if ($Shot) {
  $sv = Get-View (Read-Usage $dataFile) ([DateTimeOffset]::Now); $script:mood = Get-Mood $sv; $script:petFrame = $Frame; Show-Pet
  Show-View (Get-View (Read-Usage $dataFile) ([DateTimeOffset]::Now))
  $win.Left = -4000; $win.Top = 0; $win.Show(); $win.UpdateLayout()
  $b = New-Object Windows.Media.Imaging.RenderTargetBitmap([int]($card.ActualWidth * 2), [int]($card.ActualHeight * 2), 192, 192, [Windows.Media.PixelFormats]::Pbgra32); $b.Render($card)
  $e = New-Object Windows.Media.Imaging.PngBitmapEncoder; $e.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($b)); $o = [IO.File]::Create($Shot); $e.Save($o); $o.Close()
  "size $($card.ActualWidth) x $($card.ActualHeight)"; $win.Close(); exit
}

$tray = New-Object Windows.Forms.NotifyIcon; $script:hicon = [IntPtr]::Zero; $script:trayKey = ''
function Set-Tray($v) {
  $top = $v.rows | Where-Object { $null -ne $_.pct } | Sort-Object { $_.pct } -Descending | Select-Object -First 1
  $lvl = if ($top) { $top.level } else { 'gray' }; $txt = if ($top) { "$([math]::Min(99, [math]::Round($top.pct)))" } else { '-' }
  $tip = if ($v.ok) { "Usage Meter: $($v.slim)" } else { "Usage Meter: $($v.why)" }; $tray.Text = $tip.Substring(0, [math]::Min(63, $tip.Length))
  if ("$lvl$txt" -eq $script:trayKey) { return }; $script:trayKey = "$lvl$txt"
  $bmp = New-Object Drawing.Bitmap 32, 32; $g = [Drawing.Graphics]::FromImage($bmp); $g.SmoothingMode = 'AntiAlias'; $g.TextRenderingHint = 'AntiAliasGridFit'
  $g.Clear([Drawing.ColorTranslator]::FromHtml('#' + $colors[$lvl].Substring(3)))
  $font = New-Object Drawing.Font('Segoe UI', 17, [Drawing.FontStyle]::Bold, [Drawing.GraphicsUnit]::Pixel); $sf = New-Object Drawing.StringFormat; $sf.Alignment = 'Center'; $sf.LineAlignment = 'Center'
  $g.DrawString($txt, $font, [Drawing.Brushes]::Black, (New-Object Drawing.RectangleF 0, 0, 32, 32), $sf); $g.Dispose()
  $old = $script:hicon; $script:hicon = $bmp.GetHicon(); $tray.Icon = [Drawing.Icon]::FromHandle($script:hicon); $bmp.Dispose()
  if ($old -ne [IntPtr]::Zero) { [void][UM.Win]::DestroyIcon($old) }
}

function Set-ClickThrough {
  $h = (New-Object Windows.Interop.WindowInteropHelper $win).Handle
  $x = [UM.Win]::GetWindowLong($h, -20) -bor 0x80   # tool window: keep out of Alt+Tab
  $x = if ($set.clickThrough) { $x -bor 0x20 } else { $x -band (-bnot 0x20) }
  [void][UM.Win]::SetWindowLong($h, -20, $x); $mClick.Checked = [bool]$set.clickThrough
}

function Send-Alerts($v) {
  if ($v.stale) { return }
  foreach ($r in $v.rows) {
    if ($r.level -notin 'yellow', 'red' -or -not $r.resetsAt) { continue }
    $key = "$($r.kind)"; $mark = "$($r.resetsAt.ToString('yyyyMMddHH'))-$($r.level)"
    if ($set.alerted[$key] -eq $mark) { continue }
    $set.alerted[$key] = $mark; Save-Settings
    $tray.ShowBalloonTip(6000, "$($r.name) limit at $($r.num)", "Resets in $($r.left)", $(if ($r.level -eq 'red') { 'Warning' } else { 'Info' }))
  }
}

# Windows can drop a window behind others: go back on top without taking focus (flags: keep size, position, focus).
function Set-OnTop { $h = (New-Object Windows.Interop.WindowInteropHelper $win).Handle; if ($h -ne [IntPtr]::Zero) { [void][UM.Win]::SetWindowPos($h, [IntPtr](-1), 0, 0, 0, 0, 0x13) } }
$script:last = $null; $script:misses = 0
function Update-All {
  $u = Read-Usage $dataFile
  # A read can land mid-write: keep the last good reading for a few tries.
  if ($u.ok) { $script:last = $u; $script:misses = 0 } else { $script:misses++; if ($script:last -and $script:misses -lt 4) { $u = $script:last } }
  $v = Get-View $u ([DateTimeOffset]::Now); $script:mood = Get-Mood $v; Step-Refresh $u; Show-View $v; Show-Note; Show-Pet; Set-Tray $v; Send-Alerts $v
}
function Switch-Size { $set.slim = -not $set.slim; $mSize.Text = $(if ($set.slim) { 'Full view' } else { 'Slim view' }); Save-Settings; Update-All }

$menu = New-Object Windows.Forms.ContextMenuStrip
$mSize = $menu.Items.Add($(if ($set.slim) { 'Full view' } else { 'Slim view' })); $mSize.add_Click({ Switch-Size })
$mClick = $menu.Items.Add('Click-through'); $mClick.add_Click({ $set.clickThrough = -not $set.clickThrough; Set-ClickThrough; Save-Settings })
$mHome = $menu.Items.Add('Move to corner'); $mHome.add_Click({ Move-Home; Save-Settings })
[void]$menu.Items.Add('-')
$mExit = $menu.Items.Add('Exit'); $mExit.add_Click({ $win.Close() })
$tray.ContextMenuStrip = $menu

function Move-Home { $a = [Windows.SystemParameters]::WorkArea; $win.UpdateLayout(); $win.Left = $a.Right - $win.ActualWidth - 12; $win.Top = $a.Bottom - $win.ActualHeight - 12; $set.left = $win.Left; $set.top = $win.Top }
# A double-click waits a moment, in case a third click makes it a flip.
$sizeTimer = New-Object Windows.Threading.DispatcherTimer; $sizeTimer.Interval = [TimeSpan]::FromMilliseconds([Windows.Forms.SystemInformation]::DoubleClickTime); $sizeTimer.add_Tick({ $sizeTimer.Stop(); Switch-Size })
$spin = New-Object Windows.Media.RotateTransform; $pet.RenderTransformOrigin = "0.5,0.5"; $pet.RenderTransform = $spin
function Start-Flip {
  $a = New-Object Windows.Media.Animation.DoubleAnimation; $a.From = 0; $a.To = 360; $a.Duration = [Windows.Duration][TimeSpan]::FromMilliseconds(700)
  $a.EasingFunction = New-Object Windows.Media.Animation.QuadraticEase; $a.EasingFunction.EasingMode = "EaseInOut"
  $spin.BeginAnimation([Windows.Media.RotateTransform]::AngleProperty, $a)
}
$win.add_MouseLeftButtonDown({ param($s, $e) if ($e.ClickCount % 3 -eq 0) { $sizeTimer.Stop(); Start-Flip } elseif ($e.ClickCount % 3 -eq 2) { $sizeTimer.Start() } else { $l0 = $win.Left; $t0 = $win.Top; try { $win.DragMove() } catch {}; if ($win.Left -eq $l0 -and $win.Top -eq $t0) { $script:lovedUntil = [datetime]::Now.AddSeconds(2); Request-Refresh }; $set.left = $win.Left; $set.top = $win.Top; Save-Settings } })
$win.add_SourceInitialized({ Set-ClickThrough })
$win.add_Loaded({
  $l = [Windows.SystemParameters]::VirtualScreenLeft; $t = [Windows.SystemParameters]::VirtualScreenTop
  $on = $null -ne $set.left -and $set.left -ge $l -and $set.left -lt $l + [Windows.SystemParameters]::VirtualScreenWidth - 40 -and $set.top -ge $t -and $set.top -lt $t + [Windows.SystemParameters]::VirtualScreenHeight - 30
  if ($on) { $win.Left = $set.left; $win.Top = $set.top } else { Move-Home } })
$win.add_Closed({ $tray.Visible = $false; $tray.Dispose() })

Update-All; $tray.Visible = $true
$timer = New-Object Windows.Threading.DispatcherTimer; $timer.Interval = [TimeSpan]::FromSeconds(5); $timer.add_Tick({ try { Update-All; Set-OnTop } catch {} }); $timer.Start()
$petTimer = New-Object Windows.Threading.DispatcherTimer; $petTimer.Interval = [TimeSpan]::FromMilliseconds(300); $petTimer.add_Tick({ try { $script:petFrame++; Show-Pet; if ($script:asked -and $script:petFrame % 3 -eq 0) { Update-All } } catch {} }); $petTimer.Start()
[void]$win.ShowDialog()
