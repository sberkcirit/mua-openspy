. "$PSScriptRoot\common.ps1"
function Running($name){
  $f="$dir\$name.pid"
  if(!(Test-Path $f)){return $null}
  $p=Get-CimInstance Win32_Process -Filter "ProcessId=$([int](Get-Content $f))"
  if($p -and $p.CommandLine -match "$name\.(sh|py)"){return $p}
}
function StartWorker($name,$program,$arguments){
  $p=Start-Process $program -ArgumentList $arguments -WorkingDirectory $dir -WindowStyle Hidden -PassThru -RedirectStandardOutput "$dir\$name.log" -RedirectStandardError "$dir\$name-error.log"
  $p.Id | Set-Content "$dir\$name.pid"
}
try{
  if(!(HasDistro)){throw 'Run INSTALL-SERVER.cmd first.'}
  $ip=TailscaleIp;$python=Python
  Write-Host 'Starting the server...'
  if(!(Running 'hold')){StartWorker 'hold' 'wsl.exe' "-d $distro -u root --exec bash `"$(LinuxPath 'hold.sh')`""}
  $linux=(wsl.exe -d $distro -u root --exec hostname -I).Trim().Split(' ')[0]
  $relay=Running 'relay'
  if($relay -and $relay.CommandLine -notlike "*$ip $linux*"){Stop-Process -Id $relay.ProcessId;$relay=$null}
  if(!$relay){StartWorker 'relay' $python @('-u','relay.py',$ip,$linux)}
  $ready=$false
  for($i=0;$i -lt 60 -and !$ready;$i++){
    $u=New-Object Net.Sockets.UdpClient
    try{
      $u.Client.ReceiveTimeout=1000;$u.Connect($ip,27900)
      $packet=[byte[]](@(9,0,0,0,0)+[Text.Encoding]::ASCII.GetBytes('marvlegpc')+@(0))
      [void]$u.Send($packet,$packet.Length)
      $remote=New-Object Net.IPEndPoint([Net.IPAddress]::Any,0)
      $ready=[BitConverter]::ToString($u.Receive([ref]$remote)) -eq 'FE-FD-09-00-00-00-00'
    }catch [Net.Sockets.SocketException]{}catch [Management.Automation.MethodInvocationException]{}finally{$u.Dispose()}
    if(!$ready){Start-Sleep 1}
  }
  if(!$ready){throw 'The server did not respond. See server\hold-error.log and relay-error.log.'}
  if(!(Running 'advertise')){StartWorker 'advertise' 'wsl.exe' "-d $distro -u root --exec bash `"$(LinuxPath 'advertise.sh')`" $ip"}
  Write-Host "Server is running: $ip" -ForegroundColor Green
  $client="$(Split-Path $dir)\MUA-Client.exe"
  if(Test-Path $client){Start-Process $client}
  Read-Host 'Press Enter to stop the server when you finish playing' | Out-Null
  & "$dir\stop.ps1"
}catch{Write-Host $_.Exception.Message -ForegroundColor Red;Read-Host 'Press Enter to close' | Out-Null;exit 1}
