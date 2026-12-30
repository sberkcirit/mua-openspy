param(
  [string]$Game="${env:ProgramFiles(x86)}\Activision\Marvel - Ultimate Alliance",
  [string]$Server,
  [ValidateSet(30,60)][int]$Fps=60,
  [switch]$Lighting,
  [switch]$NoLogo,
  [switch]$Undo,
  # For testing: another hosts file, no admin prompt, no pause
  [string]$HostsFile="$env:WINDIR\System32\drivers\etc\hosts",
  [switch]$NoAdmin,
  [switch]$NoPause
)
$ErrorActionPreference='Stop'
$ProgressPreference='SilentlyContinue'
$root=Split-Path $PSScriptRoot
$downloads=Join-Path $root 'downloads'
$tag='# MUA-Private'

function Hash($path){(Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash.ToLower()}
function Download($name,$url,$hash){
  New-Item -ItemType Directory $downloads -Force | Out-Null
  $path=Join-Path $downloads $name
  if(!(Test-Path -LiteralPath $path)){
    Write-Host "Downloading: $url"
    [Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12
    Invoke-WebRequest $url -OutFile $path -UseBasicParsing
  }
  if((Hash $path) -ne $hash){Remove-Item -LiteralPath $path;throw "$name is not the expected file and was deleted. Try again."}
  return $path
}
function Read-Zip($zip,$name){
  Add-Type -AssemblyName System.IO.Compression.FileSystem
  $z=[IO.Compression.ZipFile]::OpenRead($zip)
  try{
    $g=$z.Entries | Where-Object {$_.FullName.Replace('\','/') -eq $name} | Select-Object -First 1
    if(!$g){throw "$name is missing from the zip."}
    $m=New-Object IO.MemoryStream;$s=$g.Open()
    try{$s.CopyTo($m)}finally{$s.Dispose()}
    return ,$m.ToArray()
  }finally{$z.Dispose()}
}
function ToBytes([string]$hex){return ,[byte[]]($hex -split '[ -]' | Where-Object {$_} | ForEach-Object {[Convert]::ToByte($_,16)})}
function SameAt([byte[]]$b,[int]$at,[byte[]]$x){
  if($at+$x.Length -gt $b.Length){return $false}
  for($i=0;$i -lt $x.Length;$i++){if($b[$at+$i] -ne $x[$i]){return $false}}
  return $true
}
# Checks the surrounding code and the old or new bytes first. Writes nothing if the version differs.
function Patch([byte[]]$b,$name,[int]$at,$before,$after,$known,$new){
  $o=ToBytes $before;$s=ToBytes $after;$y=ToBytes $new
  $ok=(SameAt $b ($at-$o.Length) $o) -and (SameAt $b ($at+$y.Length) $s)
  if(!$ok -or !($known | Where-Object {SameAt $b $at (ToBytes $_)})){throw "$name is not the version these patches were made for. No game file was changed."}
  $y.CopyTo($b,$at)
}
function Set-Conf([string]$text){
  $settings=@{
    General=@{OutputAPI='d3d11_fl11_0';FullScreenMode='false';ScalingMode='stretched'}
    DirectX=@{VRAM='1024';Filtering='16';Resolution='desktop';AppControlledScreenMode='false';dgVoodooWatermark='false'}
  }
  $section='';$count=0
  $lines=foreach($s in $text -split "`r?`n"){
    if($s -match '^\[(.+)\]'){$section=$Matches[1]}
    elseif($s -match '^(\w+)(\s*=\s*)' -and $settings[$section] -and $settings[$section].ContainsKey($Matches[1])){$s=$Matches[1]+$Matches[2]+$settings[$section][$Matches[1]];$count++}
    $s
  }
  if($count -ne 8){throw 'dgVoodoo.conf has an unexpected format.'}
  return $lines -join "`r`n"
}
function Write-Hosts($lines){
  $now=@(Get-Content -LiteralPath $HostsFile)
  if($lines.Count -and ($now | Where-Object {$_ -match 'openspy\.net' -and $_ -notmatch "$tag\s*$"})){throw 'The hosts file has other OpenSpy addresses. Remove them first.'}
  $keep=@($now | Where-Object {$_ -notmatch "$tag\s*$"})
  if(!(Test-Path -LiteralPath "$HostsFile.mua-backup")){Copy-Item -LiteralPath $HostsFile "$HostsFile.mua-backup"}
  [IO.File]::WriteAllText($HostsFile,(($keep+$lines) -join "`r`n")+"`r`n",[Text.Encoding]::Default)
  ipconfig.exe /flushdns | Out-Null
}

$failed=$false
try{
  if(!$NoAdmin -and !([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)){
    if(!$Undo -and !$Server){$Server=(Read-Host 'Tailscale IP address of the server (starts with 100.)').Trim()}
    $a="-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`" -Game `"$($Game.TrimEnd('\'))`" -Fps $Fps"
    if($Server){$a+=" -Server `"$Server`""}
    if($Lighting){$a+=' -Lighting'};if($NoLogo){$a+=' -NoLogo'};if($Undo){$a+=' -Undo'}
    Start-Process powershell.exe -ArgumentList $a -Verb RunAs
    $NoPause=$true # the new window shows the result
    return
  }
  $exe=Join-Path $Game 'game.exe'
  if(!(Test-Path -LiteralPath $exe)){throw "Game not found: $Game`nIf it is in another folder: INSTALL-PLAYER.cmd -Game `"D:\Games\MUA`""}
  if(Get-Process game -ErrorAction SilentlyContinue | Where-Object {$_.Path -eq $exe}){throw 'Close the game first.'}
  $backup=Join-Path $Game 'Backup-MUA-OpenSpy'
  $addedFile=Join-Path $backup 'added.txt'

  if($Undo){
    if(Test-Path -LiteralPath $backup){
      if(Test-Path -LiteralPath $addedFile){Get-Content -LiteralPath $addedFile | ForEach-Object {$y=Join-Path $Game $_;if(Test-Path -LiteralPath $y){Remove-Item -LiteralPath $y}}}
      $savedFiles=Join-Path $backup 'files'
      if(Test-Path -LiteralPath $savedFiles){Copy-Item "$savedFiles\*" $Game -Recurse -Force}
      Remove-Item -LiteralPath $backup -Recurse
    }
    Write-Hosts @()
    Write-Host 'The game is back to how it was before installation.' -ForegroundColor Green
    return
  }

  if($Server -notmatch '^100\.(6[4-9]|[7-9]\d|1[01]\d|12[0-7])\.\d{1,3}\.\d{1,3}$'){throw 'A valid Tailscale IP address is required (100.64 - 100.127).'}

  # 1) Prepare everything in memory
  $new=[ordered]@{}
  $dg=Download 'dgVoodoo2_87_8.zip' 'https://github.com/dege-diosg/dgVoodoo2/releases/download/v2.87.8/dgVoodoo2_87_8.zip' '8f711a0cadd8d9b74a5092c2cc2805a07c5ace9940d5acd5e2eaf8007c979b9f'
  foreach($d in 'D3D8.dll','D3D9.dll','D3DImm.dll','DDraw.dll'){$new[$d]=Read-Zip $dg "MS/x86/$d"}
  $new['dgVoodoo.conf']=[Text.Encoding]::ASCII.GetBytes((Set-Conf ([Text.Encoding]::ASCII.GetString((Read-Zip $dg 'dgVoodoo.conf')))))
  $os=Download 'openspy-client-1.0.84.zip' 'https://github.com/anzz1/openspy-client/releases/download/v1.0.84/openspy.zip' 'ad0bfef83eaba7d19b011891229e0cc05abd645b8ee22d3d193fa1f527dbe1c7'
  $new['dsound.dll']=Read-Zip $os 'openspy.x86.dll'

  $b=[IO.File]::ReadAllBytes($exe)
  $fpsBytes=@{30='89 88 08 3D';60='89 88 88 3C'}
  Patch $b 'game.exe' 0x1797A 'C7 46 18' 'EB 07 C7 46 18 89 88 88 3C' $fpsBytes.Values $fpsBytes[$Fps]
  $lightBytes=if($Lighting){'90 E9'}else{'0F 84'}
  Patch $b 'game.exe' 0x2D797F 'A0 84 02 D4 00 84 C0' 'AD 00 00 00 84 DB' @('0F 84','90 E9') $lightBytes
  $new['game.exe']=$b

  $igd=Join-Path $Game 'libIGDisplay.dll'
  if((Hash $igd) -notin '23331f5850a13baed541e619f2ed9296e38abf9765dd3bf9f46f5d377beccbe6','2bab90d5a15525d2b837aa964ef3983ee03bd3eff6b2b1c13198be657aa4ccaf'){throw 'libIGDisplay.dll is not the version these patches were made for. No game file was changed.'}
  $b=[IO.File]::ReadAllBytes($igd);(ToBytes '21 7C 00 10').CopyTo($b,0x81FC);$new['libIGDisplay.dll']=$b

  if(!$NoLogo){
    $logo=Join-Path $Game 'ui\models\m_gamespy_logo.igb'
    if((Hash $logo) -eq 'e4203fab9e3f961f9ee12df9428a243dfa94638d6a27018dba800c3430612daa'){
      $b=[IO.File]::ReadAllBytes($logo)
      foreach($s in Get-Content "$root\patches\logo.txt"){if($s -match '^([0-9a-f]+) ([0-9a-f]{32})$'){$y=[Convert]::ToInt32($Matches[1],16);$h=$Matches[2];for($i=0;$i -lt 16;$i++){$b[$y+$i]=[Convert]::ToByte($h.Substring($i*2,2),16)}}}
      $new['ui\models\m_gamespy_logo.igb']=$b
    }
  }

  # 2) Build the launcher (with the .NET compiler included in Windows)
  $csc="$env:WINDIR\Microsoft.NET\Framework64\v4.0.30319\csc.exe"
  $launcher=Join-Path $root 'MUA-Client.exe'
  $a=@('/nologo','/target:winexe',"/win32manifest:$PSScriptRoot\Display.manifest","/out:$launcher")
  if(Test-Path -LiteralPath "$Game\MUA.ico"){$a+="/win32icon:$Game\MUA.ico"}
  & $csc @a "$PSScriptRoot\Client.cs"
  if($LASTEXITCODE){throw 'Could not build MUA-Client.exe.'}
  [IO.File]::WriteAllText("$root\game.txt",$Game.TrimEnd('\'))
  [IO.File]::WriteAllText("$root\server.txt",$Server)

  # 3) hosts, then the game files (the first replaced version is backed up)
  $names=@('peerchat','gpcm','gpsp','natneg1','natneg2','natneg3','master','available')
  foreach($k in 'marvlegpc','xmenlegpc'){$names+="$k.available","$k.master";foreach($n in 0..9){$names+="$k.ms$n"}}
  Write-Hosts @($names | ForEach-Object {"$Server $_.openspy.net $tag"})
  New-Item -ItemType Directory "$backup\files" -Force | Out-Null
  $added=@(if(Test-Path -LiteralPath $addedFile){Get-Content -LiteralPath $addedFile})
  foreach($name in $new.Keys){
    $target=Join-Path $Game $name;$saved=Join-Path "$backup\files" $name
    if(Test-Path -LiteralPath $target){
      if($name -notin $added -and !(Test-Path -LiteralPath $saved)){New-Item -ItemType Directory (Split-Path $saved) -Force | Out-Null;Copy-Item -LiteralPath $target $saved}
    }elseif($name -notin $added){$added+=$name;Add-Content -LiteralPath $addedFile $name -Encoding UTF8}
    [IO.File]::WriteAllBytes($target,$new[$name])
  }
  Write-Host "Installed. Start the game with MUA-Client.exe. Online: $Fps FPS, lighting: $(if($Lighting){'kept on'}else{'game default'})" -ForegroundColor Green
  if(!(Test-Path "$env:WINDIR\SysWOW64\d3dx9_30.dll") -and !(Test-Path -LiteralPath "$Game\d3dx9_30.dll")){Write-Host "d3dx9_30.dll is missing. Install the DirectX End-User Runtime from Microsoft: https://www.microsoft.com/download/details.aspx?id=8109" -ForegroundColor Yellow}
}catch{Write-Host $_.Exception.Message -ForegroundColor Red;$failed=$true}
finally{if(!$NoPause){Read-Host 'Press Enter to close' | Out-Null}}
if($failed){exit 1}
