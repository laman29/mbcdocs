param(
  [string]$Addr = "192.168.2.130:55555"
)

$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$files = Get-ChildItem -Path $root -Recurse -File | Where-Object { $_.Extension -in @('.txt', '.md', '.json', '.jpg', '.jpeg', '.png') }

foreach ($f in $files) {
  Write-Host ("upload " + $f.Name)
  & curl.exe -s -X POST -F ("files=@" + $f.FullName) ("http://" + $Addr + "/upload")
  Write-Host ""
}
