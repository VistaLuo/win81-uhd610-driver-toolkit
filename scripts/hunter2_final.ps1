$ErrorActionPreference = 'Continue'
$log = 'C:\hunter2_final.log'
function W($s) { Write-Output $s; Add-Content -Path $log -Value $s -Encoding ASCII }
Set-Content -Path $log -Value '' -Encoding ASCII

W '=== VIDEO ==='
Get-WmiObject Win32_VideoController | ForEach-Object {
  W ('  Name=' + $_.Name + ' | Status=' + $_.Status + ' | Err=' + $_.ConfigManagerErrorCode)
  W ('  DriverVersion=' + $_.DriverVersion + ' | DriverDate=' + $_.DriverDate)
  W ('  Res=' + $_.CurrentHorizontalResolution + 'x' + $_.CurrentVerticalResolution + ' @' + $_.CurrentRefreshRate + 'Hz Bits=' + $_.CurrentBitsPerPixel)
  W ('  Inf=' + $_.InfName + ' | PNP=' + $_.PNPDeviceID)
}
W '=== IGFX SERVICE ==='
$s = Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\igfx' -ErrorAction SilentlyContinue
W ('  ImagePath=' + $s.ImagePath + ' | Start=' + $s.Start + ' | Type=' + $s.Type)
$svc = Get-Service igfx -ErrorAction SilentlyContinue
if ($svc) { W ('  Status=' + $svc.Status) }
$sysfile = Join-Path $env:windir 'System32\drivers\igdkmd64CFL.sys'
W ('  System32\drivers\igdkmd64CFL.sys exists=' + (Test-Path $sysfile) + ' size=' + (Get-Item $sysfile -ErrorAction SilentlyContinue).Length)
W '=== DRIVERSTORE igdkmd64CFL ==='
Get-ChildItem 'C:\Windows\System32\DriverStore\FileRepository' -Directory | Where-Object { Test-Path (Join-Path $_.FullName 'igdkmd64CFL.sys') } | ForEach-Object { W ('  ' + $_.FullName) }
W '=== OEM INF ==='
Get-ChildItem 'C:\Windows\Inf\oem*.inf' | ForEach-Object {
  $t = Get-Content $_.FullName -Raw -ErrorAction SilentlyContinue
  if ($t -match 'igdkmd64CFL|3E90|RtsUerX|1911|A323|A324|A360|A379') {
    $dv = ([regex]::Match($t,'DriverVer\s*=\s*[^\r\n]+').Value).Trim()
    W ('  ' + $_.Name + ' | ' + $dv)
  }
}
W '=== ALL PNP ERRORS ==='
$errs = @(Get-WmiObject Win32_PnPEntity | Where-Object { $_.ConfigManagerErrorCode -ne 0 })
W ('  count=' + $errs.Count)
foreach ($e in $errs) { W ('  ' + $e.Name + ' | ' + $e.PNPDeviceID + ' | err=' + $e.ConfigManagerErrorCode) }
W '=== SYSTEM EVENTS LAST 30 MIN (Level 1/2) ==='
try {
  $ev = @(Get-WinEvent -FilterHashtable @{LogName='System'; StartTime=(Get-Date).AddMinutes(-30); Level=1,2} -ErrorAction Stop)
  W ('  count=' + $ev.Count)
  foreach ($e in $ev) {
    $m = ($e.Message -replace '[\r\n]+',' ')
    W ('  ' + $e.TimeCreated.ToString('HH:mm:ss') + ' | ' + $e.ProviderName + ' | id=' + $e.Id + ' | ' + $m.Substring(0,[Math]::Min(180,$m.Length)))
  }
} catch { W ('  none') }
W '=== TESTSIGNING / SECUREBOOT ==='
W ('  testSigning=' + (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\CI\Policy' -ErrorAction SilentlyContinue).TestSigning)
try { W ('  SecureBoot=' + (Confirm-SecureBootUEFI)) } catch { W ('  SecureBoot=NA') }
W 'DONE'
