$ErrorActionPreference = 'Continue'
$log = 'C:\hunter2_chipset_install.log'
function W($s) { Write-Output $s; Add-Content -Path $log -Value $s -Encoding ASCII }
Set-Content -Path $log -Value '' -Encoding ASCII

W '=== EXTRACT ==='
try {
  if (Test-Path 'C:\ChipsetW81') { Remove-Item 'C:\ChipsetW81' -Recurse -Force }
  Add-Type -AssemblyName System.IO.Compression.FileSystem
  [System.IO.Compression.ZipFile]::ExtractToDirectory('C:\chipset_w81.zip', 'C:\ChipsetW81')
  W '  extracted OK'
} catch { W ('  EXTRACT ERR ' + $_.Exception.Message); exit 1 }

$src = @'
using System;
using System.Runtime.InteropServices;
public class SetupDrvChip {
  [DllImport("newdev.dll", EntryPoint = "UpdateDriverForPlugAndPlayDevicesW", CharSet = CharSet.Unicode, SetLastError = true)]
  public static extern bool UpdateDriverForPlugAndPlayDevices(
    IntPtr hwndParent, string HardwareId, string FullInfPath,
    uint InstallFlags, out bool bRebootRequired);
}
'@
Add-Type -TypeDefinition $src

$jobs = @(
  @('PCI\VEN_8086&DEV_1911', 'SkylakeSystemGMM.inf'),
  @('PCI\VEN_8086&DEV_A323', 'CannonLake-HSystem.inf'),
  @('PCI\VEN_8086&DEV_A324', 'CannonLake-HSystem.inf'),
  @('PCI\VEN_8086&DEV_A360', 'NULL_HECISystem.inf'),
  @('PCI\VEN_8086&DEV_A379', 'CannonLake-HSystemThermal.inf')
)

W '=== INSTALL ==='
foreach ($j in $jobs) {
  $hwid = $j[0]
  $inf = Join-Path 'C:\ChipsetW81\chipset_w81' $j[1]
  $reboot = $false
  $ok = [SetupDrvChip]::UpdateDriverForPlugAndPlayDevices([IntPtr]::Zero, $hwid, $inf, 5, [ref]$reboot)
  $err = [Runtime.InteropServices.Marshal]::scripts/install_chipset.ps1GetLastWin32Error()
  $hex = '0x{0:X8}' -f ($err -band 0xffffffff)
  W ('  ' + $hwid + ' | ' + $j[1] + ' | ok=' + $ok + ' err=' + $err + ' hex=' + $hex)
}

Start-Sleep -Seconds 3
W '=== PNP ERRORS AFTER ==='
$errs = Get-WmiObject Win32_PnPEntity | Where-Object { $_.ConfigManagerErrorCode -ne 0 }
W ('  total=' + $errs.Count)
foreach ($e in $errs) { W ('  ' + $e.Name + ' | ' + $e.PNPDeviceID + ' | err=' + $e.ConfigManagerErrorCode) }
W '=== TARGET DEVICE NAMES ==='
foreach ($j in $jobs) {
  $d = Get-WmiObject Win32_PnPEntity | Where-Object { $_.PNPDeviceID -like ('*' + $j[0] + '*') } | Select-Object -First 1
  if ($d) { W ('  ' + $j[0] + ' -> ' + $d.Name + ' | err=' + $d.ConfigManagerErrorCode + ' | inf=' + $d.InfName) }
  else { W ('  ' + $j[0] + ' -> NOT FOUND') }
}
W 'DONE'
