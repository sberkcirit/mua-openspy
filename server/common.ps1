$ErrorActionPreference='Stop'
$dir=$PSScriptRoot
$distro='MUA-Server'
function TailscaleIp{
  $t=(Get-Command tailscale.exe -ErrorAction SilentlyContinue).Source
  if(!$t){$t="$env:ProgramFiles\Tailscale\tailscale.exe"}
  if(!(Test-Path $t)){throw 'Tailscale is not installed: https://tailscale.com/download'}
  $ip=@(& $t ip -4)[0]
  if($LASTEXITCODE -or !$ip){throw 'Tailscale is not connected. Open it and sign in.'}
  return $ip.Trim()
}
function Python{
  $p=(Get-Command python.exe -ErrorAction SilentlyContinue).Source
  if($p){$s=& $p -c 'import sys;print(sys.version_info>=(3,8))'}
  if($s -ne 'True'){throw 'Python 3 is not installed: https://www.python.org/downloads/ (tick "Add to PATH" in the installer)'}
  return $p
}
function HasDistro{return (@(wsl.exe --list --quiet | ForEach-Object {($_ -replace '\x00','').Trim()}) -contains $distro)}
function LinuxPath($name){return (wsl.exe -d $distro -u root --exec wslpath -u "$dir\linux\$name").Trim()}
