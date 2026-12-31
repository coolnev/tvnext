$ErrorActionPreference = 'Stop'
Set-Location -LiteralPath $PSScriptRoot
$addr = Read-Host "VPS IPv4 [78.17.181.197]"
if (!$addr) { $addr = '78.17.181.197' }
if ($addr -notmatch '^([0-9]{1,3}\.){3}[0-9]{1,3}$') { throw 'Invalid IPv4' }
[void][System.Net.IPAddress]::Parse($addr)
$port = Read-Host "SSH port [22]"
if (!$port) { $port = '22' }
if ($port -notmatch '^[0-9]{1,5}$' -or [int]$port -gt 65535 -or [int]$port -lt 1) {throw 'Invalid port'}
$exe = Get-Command ssh.exe -CommandType Application
$scp = Get-Command scp.exe -CommandType Application
$name = 'tvnext-speech-' + [guid]::NewGuid().ToString('N')
$zip = Join-Path $env:TEMP "$name.zip"
try {
  Compress-Archive -LiteralPath @('install.sh','server.py','requirements.txt','models.sha256','manage.sh','tvnext-captions.service') -DestinationPath $zip
  Write-Host "Root SSH login is required twice. Verify the SSH host key. Enter the password only at SSH prompts."
  & $scp.Source -P $port $zip "root@${addr}:/root/$name.zip"
  if ($LASTEXITCODE -ne 0) {throw 'Upload failed'}
  & $exe.Source -t -p $port "root@$addr" "set -e; cd /root; mkdir $name; python3 -m zipfile -e $name.zip $name; cd $name; bash install.sh"
  if ($LASTEXITCODE -ne 0) {throw 'Server installation failed'}
} finally {
  if (Test-Path -LiteralPath $zip) {Remove-Item -LiteralPath $zip}
}
