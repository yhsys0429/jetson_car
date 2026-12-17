$ErrorActionPreference = 'Stop'
$desktop = [Environment]::GetFolderPath('DesktopDirectory')
$path = Join-Path $desktop 'Jetson Car.lnk'
$label = 'Jetson Car WSL development menu'
$shell = New-Object -ComObject WScript.Shell
$link = $shell.CreateShortcut($path)
if ((Test-Path -LiteralPath $path) -and $link.Description -ne $label) {
    throw "An unrelated shortcut already exists at $path"
}
$link.TargetPath = Join-Path $env:SystemRoot 'System32\wsl.exe'
$link.WorkingDirectory = $env:USERPROFILE
$link.Arguments = '-d Ubuntu-24.04 --cd "' + $env:JETSON_MENU_ROOT + '" --exec bash jetson/tools/menu.sh'
$link.Description = $label
$link.Save()
Write-Host "Desktop shortcut ready: $path"
