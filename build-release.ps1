param([Parameter(Mandatory=$true)][ValidatePattern('^\d+\.\d+\.\d+$')][string]$Version)
# Builds the three release files into dist\: host zip, client zip and the setup program.
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.IO.Compression,System.IO.Compression.FileSystem
$root=$PSScriptRoot;$dist=Join-Path $root 'dist'
New-Item -ItemType Directory $dist -Force | Out-Null
$client='INSTALL-PLAYER.cmd','RESTORE-GAME.cmd','README.md','LICENSE','player/install.ps1','player/Client.cs','player/Display.manifest','patches/logo.txt'
$hostFiles=$client+@('INSTALL-SERVER.cmd','START-SERVER.cmd','server/install.ps1','server/start.ps1','server/stop.ps1','server/common.ps1','server/relay.py','server/linux/install.sh','server/linux/hold.sh','server/linux/advertise.sh','server/linux/configure.py')
function New-Zip($path,$files){
  if(Test-Path -LiteralPath $path){Remove-Item -LiteralPath $path}
  $zip=[IO.Compression.ZipFile]::Open($path,'Create')
  try{foreach($f in $files){[void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip,(Join-Path $root $f),$f)}}finally{$zip.Dispose()}
}
New-Zip "$dist\MUA-OpenSpy-Client-v$Version.zip" $client
New-Zip "$dist\MUA-OpenSpy-Host-v$Version.zip" $hostFiles
$info=Join-Path $dist 'version.cs'
[IO.File]::WriteAllText($info,"[assembly: System.Reflection.AssemblyVersion(`"$Version.0`")]")
$framework="$env:WINDIR\Microsoft.NET\Framework64\v4.0.30319"
& "$framework\csc.exe" /nologo /target:winexe "/win32manifest:$root\setup\Setup.manifest" "/resource:$dist\MUA-OpenSpy-Host-v$Version.zip,files.zip" /r:System.IO.Compression.dll /r:System.IO.Compression.FileSystem.dll "/out:$dist\MUA-OpenSpy-Setup-v$Version.exe" "$root\setup\Setup.cs" $info
if($LASTEXITCODE){throw 'Could not build the setup program.'}
Remove-Item -LiteralPath $info
Get-ChildItem $dist | Get-FileHash -Algorithm SHA256 | ForEach-Object {"$($_.Hash.ToLower())  $(Split-Path $_.Path -Leaf)"}
