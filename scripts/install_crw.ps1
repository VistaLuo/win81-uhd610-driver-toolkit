$ErrorActionPreference = 'Continue'
$log = 'C:\hunter2_crw_install.log'
function W($s) { Write-Output $s; Add-Content -Path $log -Value $s -Encoding ASCII }
Set-Content -Path $log -Value '' -Encoding ASCII

try {
  if (Test-Path 'C:\CrwW81') { Remove-Item 'C:\CrwW81' -Recurse -Force }
  Add-Type -AssemblyName System.IO.Compression.FileSystem
  [System.IO.Compression.ZipFile]::ExtractToDirectory('C:\crw_forced_pkg.zip', 'C:\CrwW81')
  W 'extracted OK'
} catch { W ('EXTRACT ERR ' + $_.Exception.Message); exit 1 }

$inf = 'C:\CrwW81\crw_forced\Realtek\FORCED\Allx64\51xx_6.3.9600.31213_old\RtsUerX.inf'
W ('INF=' + (Test-Path $inf))

$src = @'
using System;
using System.Runtime.InteropServices;
public class SetupDrvCrw {
  [DllImport("newdev.dll", EntryPoint = "UpdateDriverForPlugAndPlayDevicesW", CharSet = CharSet.Unicode, SetLastError = true)]
  public static extern bool UpdateDriverForPlugAndPlayDevices(
    IntPtr hwndParent, string HardwareId, string FullInfPath,
    uint InstallFlags, out bool bRebootRequired);
}
'@
Add-Type -TypeDefinition $src
$reboot = $false
$ok = [SetupDrvCrw]::UpdateDriverForPlugAndPlayDevices([IntPtr]::Zero, 'USB\VID_0BDA&PID_0129', $inf, 5, [ref]$reboot)
$err = [Runtime.InteropServices.Marshal]::GetLastWin32Error()
$hex = '0x{0:X8}' -f ($err -band 0xffffffff)
W ('install ok=' + $ok + ' err=' + $err + ' hex=' + $hex + ' reboot=' + $reboot)

Start-Sleep -Seconds 3
W '=== PNP ERRORS AFTER ==='
$errs = Get-WmiObject Win32_PnPEntity | Where-Object { $_.ConfigManagerErrorCode -ne 0 }
W ('count=' + @($errs).Count)
foreach ($e in $errs) { W ('  ' + $e.Name + ' | ' + $e.PNPDeviceID + ' | err=' + $e.ConfigManagerErrorCode) }
W '=== CRW DEVICE ==='
Get-WmiObject Win32_PnPEntity | Where-Object { $_.PNPDeviceID -like '*0BDA*0129*' } | ForEach-Object {
  W ('  ' + $_.Name + ' | err=' + $_.ConfigManagerErrorCode + ' | status=' + $_.Status)
}
W 'DONE'
