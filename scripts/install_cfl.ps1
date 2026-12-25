$ErrorActionPreference = 'Continue'
$log = 'C:\install_cfl.log'
function W($s) { Write-Output $s; Add-Content -Path $log -Value $s -Encoding ASCII }
Set-Content -Path $log -Value '' -Encoding ASCII

W '=== EXTRACT ZIP ==='
try {
  if (Test-Path 'C:\GfxCFL') { Remove-Item 'C:\GfxCFL' -Recurse -Force }
  Add-Type -AssemblyName System.IO.Compression.FileSystem
  [System.IO.Compression.ZipFile]::ExtractToDirectory('C:\cfl_pkg.zip', 'C:\GfxCFL')
  W '  extracted OK'
} catch { W ("  EXTRACT ERR " + $_.Exception.Message); exit 1 }

$pkg = 'C:\GfxCFL\cfl_pkg\Graphics'
if (!(Test-Path $pkg)) { $pkg = 'C:\GfxCFL\Graphics' }
$inf = Join-Path $pkg 'igdlh64CFL.inf'
$sys = Join-Path $pkg 'igdkmd64CFL.sys'
W ("  INF exists=" + (Test-Path $inf) + " SYS exists=" + (Test-Path $sys))
if (!(Test-Path $inf)) { exit 1 }

# Untrusted Riolin catalog blocks DriverStore import; testsigning allows unsigned packages
$cat = Join-Path $pkg 'igdlhCFL.cat'
if (Test-Path $cat) { Remove-Item $cat -Force; W '  removed untrusted igdlhCFL.cat' }
$txt = [System.IO.File]::ReadAllText($inf, [System.Text.Encoding]::Unicode)
$txt = $txt.Replace('CatalogFile=igdlhCFL.cat', ';CatalogFile=igdlhCFL.cat')
[System.IO.File]::WriteAllText($inf, $txt, [System.Text.Encoding]::Unicode)
W '  commented out CatalogFile in INF'

W '=== SIGNATURE ==='
try { $sig = Get-AuthenticodeSignature $sys; W ("  sig=" + $sig.Status + " signer=" + $sig.SignerCertificate.Subject) } catch { W ("  sig err " + $_.Exception.Message) }

W '=== INSTALL ==='
$src = @'
using System;
using System.Runtime.InteropServices;
public class SetupDrv2 {
  [DllImport("newdev.dll", EntryPoint = "UpdateDriverForPlugAndPlayDevicesW", CharSet = CharSet.Unicode, SetLastError = true)]
  public static extern bool UpdateDriverForPlugAndPlayDevices(
    IntPtr hwndParent, string HardwareId, string FullInfPath,
    uint InstallFlags, out bool bRebootRequired);
}
'@
Add-Type -TypeDefinition $src
$reboot = $false
$ok = [SetupDrv2]::UpdateDriverForPlugAndPlayDevices([IntPtr]::Zero, 'PCI\VEN_8086&DEV_3E90', $inf, 5, [ref]$reboot)
$err = [Runtime.InteropServices.Marshal]::GetLastWin32Error()
W ("  ok=" + $ok + " err=" + $err + " reboot=" + $reboot)

Start-Sleep -Seconds 3
W '=== VIDEO AFTER ==='
Get-WmiObject Win32_VideoController | ForEach-Object {
  W ("  " + $_.Name + " | err=" + $_.ConfigManagerErrorCode + " | status=" + $_.Status + " | drv=" + $_.DriverVersion + " | res=" + $_.CurrentHorizontalResolution + "x" + $_.CurrentVerticalResolution + " | inf=" + $_.InfName)
}
W '=== PNP 3E90 AFTER ==='
Get-WmiObject Win32_PnPEntity | Where-Object { $_.PNPDeviceID -like '*3E90*' } | ForEach-Object {
  W ("  " + $_.Name + " | err=" + $_.ConfigManagerErrorCode + " | status=" + $_.Status)
}
W '=== igfx SERVICE ==='
Get-Service igfx -ErrorAction SilentlyContinue | ForEach-Object { W ("  " + $_.Name + " | " + $_.Status) }
$v = Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\igfx' -ErrorAction SilentlyContinue
W ("  ImagePath=" + $v.ImagePath)
W '=== SYSTEM EVENTS LAST 3 MIN ==='
try {
  Get-WinEvent -FilterHashtable @{LogName='System'; StartTime=(Get-Date).AddMinutes(-3)} -ErrorAction Stop | ForEach-Object {
    $m = ($_.Message -replace '[\r\n]+',' ')
    W ("  " + $_.TimeCreated.ToString('HH:mm:ss') + " | " + $_.ProviderName + " | id=" + $_.Id + " | " + $m.Substring(0,[Math]::Min(220,$m.Length)))
  }
} catch { W ("  ERR " + $_.Exception.Message) }
W 'DONE'
