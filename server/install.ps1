param([string]$Game="${env:ProgramFiles(x86)}\Activision\Marvel - Ultimate Alliance")
. "$PSScriptRoot\common.ps1"
try{
  $ip=TailscaleIp
  Python | Out-Null
  if(!(HasDistro)){
    Write-Host 'Installing Ubuntu 24.04 in WSL (MUA-Server)...'
    wsl.exe --install Ubuntu-24.04 --name $distro --no-launch
    if($LASTEXITCODE -or !(HasDistro)){throw 'Could not install Linux in WSL. If WSL is not installed, run "wsl --install --no-distribution" in PowerShell as administrator and restart the computer. If it is installed, run "wsl --update". Virtualization must be on in the BIOS. Then try again.'}
  }
  $sh=LinuxPath 'install.sh'
  Write-Host 'Preparing Docker and OpenSpy. The first installation downloads a few GB.'
  wsl.exe -d $distro -u root --exec bash $sh
  if($LASTEXITCODE -eq 3){wsl.exe --terminate $distro | Out-Null;wsl.exe -d $distro -u root --exec bash $sh}
  if($LASTEXITCODE){throw 'Could not install the server. See the error above.'}
  # The ports are opened only to the Tailscale network
  $rules="`$ErrorActionPreference='Stop';Get-NetFirewallRule -Group 'MUA Private' -ErrorAction SilentlyContinue|Remove-NetFirewallRule;`$o=@{Direction='Inbound';Action='Allow';InterfaceAlias='Tailscale';RemoteAddress='100.64.0.0/10';LocalAddress='$ip';Profile='Any';Group='MUA Private'};New-NetFirewallRule @o -DisplayName 'MUA Private TCP' -Protocol TCP -LocalPort 28900,28910,29900,29901,6667;New-NetFirewallRule @o -DisplayName 'MUA Private UDP' -Protocol UDP -LocalPort 27900,27901;New-NetFirewallRule @o -DisplayName 'MUA Private Game' -Protocol UDP -LocalPort 5165 -Program '$($Game.TrimEnd('\').Replace("'","''"))\game.exe'"
  Write-Host 'Windows will ask for permission to add the firewall rules.'
  $p=Start-Process powershell.exe -Verb RunAs -Wait -PassThru -WindowStyle Hidden -ArgumentList '-NoProfile','-EncodedCommand',([Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($rules)))
  if($p.ExitCode){throw 'Could not add the firewall rules.'}
  Write-Host "`nThe server is ready. Address for your friends: $ip" -ForegroundColor Green
  Write-Host 'Start it with START-SERVER.cmd. To play on this computer too, enter the same address in INSTALL-PLAYER.cmd.'
}catch{Write-Host $_.Exception.Message -ForegroundColor Red;$failed=$true}
Read-Host 'Press Enter to close' | Out-Null
if($failed){exit 1}
