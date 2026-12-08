$ErrorActionPreference = 'Stop'
Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class PurgeWindow {
    [DllImport("user32.dll", SetLastError = true)]
    public static extern bool PostMessage(IntPtr window, uint message, UIntPtr wParam, IntPtr lParam);
}
'@
if (![PurgeWindow]::PostMessage($window, 0x0010, [UIntPtr]::Zero, [IntPtr]::Zero)) {
    exit 1
}
