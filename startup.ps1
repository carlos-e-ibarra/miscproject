# Adds the widget to Windows startup. Undo: startup.ps1 -Remove
param([switch]$Remove)
$link = Join-Path ([Environment]::GetFolderPath('Startup')) 'Usage Meter.lnk'
if ($Remove) { if (Test-Path -LiteralPath $link) { Remove-Item -LiteralPath $link }; 'Removed from startup'; exit }
Copy-Item -LiteralPath "$PSScriptRoot\Usage Meter.lnk" -Destination $link
"Startup link in place: $(Test-Path -LiteralPath $link) $link"
