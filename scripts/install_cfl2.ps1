$ErrorActionPreference = 'Continue'
$log = 'C:\install_cfl2.log'
function W($s) { Write-Output $s; Add-Content -Path $log -Value $s -Encoding ASCII }
Set-Content -Path $log -Value '' -Encoding ASCII

W '=== IMPORT CERTS ==='
foreach ($pair in @(@('cert_2.cer','Root'), @('cert_1.cer','CA'), @('cert_0.cer','TrustedPublisher'))) {
  $f = 'C:\' + $pair[0]
  $store = 'Cert:\LocalMachine\' + $pair[1]
  try {
    Import-Certificate -FilePath $f -CertStoreLocation $store | Out-Null
    W ("  imported " + $f + " -> " + $store)
  } catch { W ("  ERR " + $f + " : " + $_.Exception.Message) }
}

W '=== EXTRACT ZIP ==='
try {
  if (Test-Path 'C:\GfxCFL') { Remove-Item 'C:\GfxCFL' -Recurse -Force }
  Add-Type -AssemblyName System.IO.Compression.FileSystem
  [System.IO.Compression.ZipFile]::ExtractToDirectory('C:\cfl_pkg.zip', 'C:\GfxCFL')
  W '  extracted OK'
} catch { W ("  EXTRACT ERR " + $_.Exception.Message); exit 1 }

$pkg = 'C:\GfxCFL\cfl_pkg\Graphics'
$inf = Join-Path $pkg 'igdlh64CFL.inf'
$sys = Join-Path $pkg 'igdkmd64CFL.sys'
$cat = Join-Path $pkg 'igdlhCFL.cat'
W ("  INF=" + (Test-Path $inf) + " SYS=" + (Test-Path $sys) + " CAT=" + (Test-Path $cat))
W ("  CAT sig=" + (Get-AuthenticodeSignature $cat).Status)

W '=== INSTALL ==='
$src = @'
using System;
using System.Runtime.InteropServices;
public class SetupDrv3 {
  [DllImport("newdev.dll", EntryPoint = "UpdateDriverForPlugAndPlayDevicesW", CharSet = CharSet.Unicode, SetLastError = true)]
  public static extern bool UpdateDriverForPlugAndPlayDevices(
    IntPtr hwndParent, string HardwareId, string FullInfPath,
    uint InstallFlags, out bool bRebootRequired);
}
'@
Add-Type -TypeDefinition $src
$reboot = $false
$ok = [SetupDrv3]::UpdateDriverForPlugAndPlayDevices([IntPtr]::Zero, 'PCI\VEN_8086&DEV_3E90', $inf, 5, [ref]$reboot)
$err = [Runtime.InteropServices.Marshal]::GetLastWin32Error()
W ("  ok=" + $ok + " err=" + $err + " hex=" + ('0x{0:X8}' -f ($err -band 0xffffffff)) + " reboot=" + $reboot)

Start-Sleep -Seconds 3
W '=== VIDEO AFTER ==='
Get-WmiObject Win32_VideoController | ForEach-Object {
  W ("  " + $_.Name + " | err=" + $_.ConfigManagerErrorCode + " | status=" + $_.Status + " | drv=" + $_.DriverVersion + " | res=" + $_.CurrentHorizontalResolution + "x" + $_.CurrentVerticalResolution + " | inf=" + $_.InfName)
}
W '=== PNP 3E90 AFTER ==='
Get-WmiObject Win32_PnPEntity | Where-Object { $_.PNPDeviceID -like '*3E90*' } | ForEach-Object {
  W ("  " + $_.Name + " | err=" + $_.ConfigManagerErrorCode + " | status=" + $_.Status)
}
$v = Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\igfx' -ErrorAction SilentlyContinue
W ("  igfx ImagePath=" + $v.ImagePath)
Get-Service igfx -ErrorAction SilentlyContinue | ForEach-Object { W ("  igfx status=" + $_.Status) }
W 'DONE'
