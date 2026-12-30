. "$PSScriptRoot\common.ps1"
$f="$dir\relay.pid"
if(Test-Path $f){
  $p=Get-CimInstance Win32_Process -Filter "ProcessId=$([int](Get-Content $f))"
  if($p -and $p.CommandLine -match 'relay\.py'){Stop-Process -Id $p.ProcessId}
}
$running=@(wsl.exe --list --running --quiet | ForEach-Object {($_ -replace '\x00','').Trim()})
if($running -contains $distro){
  wsl.exe -d $distro -u root --exec docker compose -f /opt/mua/compose.yaml stop
  if($LASTEXITCODE){throw 'Could not stop the server.'}
}
Write-Host 'Server stopped.'
