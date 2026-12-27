# Single-instance lock so two copies never fight each other
$createdNew = $false
$mutex = New-Object System.Threading.Mutex($true, "Local\LiveMonitorTaskbarPill", [ref]$createdNew)
if (-not $createdNew) { exit }

Add-Type -AssemblyName PresentationFramework
Add-Type -AssemblyName PresentationCore
Add-Type -AssemblyName WindowsBase

Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;

public class NativeWin {
    [DllImport("user32.dll", SetLastError = true)]
    public static extern bool SetWindowPos(IntPtr hWnd, IntPtr hWndInsertAfter, int X, int Y, int cx, int cy, uint uFlags);

    [DllImport("user32.dll", SetLastError = true)]
    public static extern int GetWindowLong(IntPtr hWnd, int nIndex);

    [DllImport("user32.dll", SetLastError = true)]
    public static extern int SetWindowLong(IntPtr hWnd, int nIndex, int dwNewLong);

    public static readonly IntPtr HWND_TOPMOST = new IntPtr(-1);
    public const int GWL_EXSTYLE = -20;
    public const int WS_EX_TOOLWINDOW = 0x00000080;
    public const int WS_EX_NOACTIVATE = 0x08000000;
    public const uint SWP_NOMOVE = 0x0002;
    public const uint SWP_NOSIZE = 0x0001;
    public const uint SWP_NOACTIVATE = 0x0010;
}

public class MemInfo {
    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Auto)]
    public struct MEMORYSTATUSEX {
        public uint dwLength;
        public uint dwMemoryLoad;
        public ulong ullTotalPhys;
        public ulong ullAvailPhys;
        public ulong ullTotalPageFile;
        public ulong ullAvailPageFile;
        public ulong ullTotalVirtual;
        public ulong ullAvailVirtual;
        public ulong ullAvailExtendedVirtual;
    }
    [DllImport("kernel32.dll", CharSet = CharSet.Auto, SetLastError = true)]
    public static extern bool GlobalMemoryStatusEx(ref MEMORYSTATUSEX lpBuffer);
    public static uint GetUsedPercent() {
        MEMORYSTATUSEX mem = new MEMORYSTATUSEX();
        mem.dwLength = (uint)Marshal.SizeOf(typeof(MEMORYSTATUSEX));
        GlobalMemoryStatusEx(ref mem);
        return mem.dwMemoryLoad;
    }
}
"@

$cpuCounter = New-Object System.Diagnostics.PerformanceCounter("Processor", "% Processor Time", "_Total")
[void]$cpuCounter.NextValue()

function Get-NetBytes {
    $rx = 0L; $tx = 0L
    $nics = [System.Net.NetworkInformation.NetworkInterface]::GetAllNetworkInterfaces()
    foreach ($n in $nics) {
        if ($n.OperationalStatus -eq 'Up' -and $n.NetworkInterfaceType -ne 'Loopback' -and $n.NetworkInterfaceType -ne 'Tunnel') {
            $stats = $n.GetIPv4Statistics()
            $rx += $stats.BytesReceived
            $tx += $stats.BytesSent
        }
    }
    return @{ Rx = $rx; Tx = $tx }
}

function Format-Speed([double]$bytesPerSec) {
    if ($bytesPerSec -ge 1048576) {
        return "{0:N1} MB/s" -f ($bytesPerSec / 1048576)
    } else {
        return "{0:N0} KB/s" -f ($bytesPerSec / 1024)
    }
}

[xml]$xaml = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Live Monitor"
        WindowStyle="None"
        AllowsTransparency="True"
        Background="Transparent"
        Topmost="True"
        ShowInTaskbar="False"
        ShowActivated="False"
        ResizeMode="NoResize"
        SizeToContent="WidthAndHeight">
    <Border Background="#E61C1C1F" BorderBrush="#44FFFFFF" BorderThickness="1" CornerRadius="10" Padding="10,4,10,4">
        <Border.ContextMenu>
            <ContextMenu>
                <MenuItem Name="miReset" Header="Reset Position"/>
                <MenuItem Name="miExit" Header="Exit Monitor"/>
            </ContextMenu>
        </Border.ContextMenu>
        <StackPanel Orientation="Horizontal" VerticalAlignment="Center">
            <TextBlock Name="txtCPU" Text="CPU 0%" Foreground="#FF56B6C2" FontFamily="Segoe UI" FontSize="11" FontWeight="SemiBold" Margin="0,0,10,0"/>
            <TextBlock Name="txtRAM" Text="RAM 0%" Foreground="#FF98C379" FontFamily="Segoe UI" FontSize="11" FontWeight="SemiBold" Margin="0,0,10,0"/>
            <TextBlock Name="txtDown" Text="↓ 0 KB/s" Foreground="#FFE5C07B" FontFamily="Segoe UI" FontSize="11" FontWeight="SemiBold" Margin="0,0,8,0"/>
            <TextBlock Name="txtUp" Text="↑ 0 KB/s" Foreground="#FFC678DD" FontFamily="Segoe UI" FontSize="11" FontWeight="SemiBold"/>
        </StackPanel>
    </Border>
</Window>
"@

$reader = New-Object System.Xml.XmlNodeReader $xaml
$window = [Windows.Markup.XamlReader]::Load($reader)

$txtCPU  = $window.FindName("txtCPU")
$txtRAM  = $window.FindName("txtRAM")
$txtDown = $window.FindName("txtDown")
$txtUp   = $window.FindName("txtUp")
$miReset = $window.FindName("miReset")
$miExit  = $window.FindName("miExit")

function Set-DefaultPosition {
    $area = [System.Windows.SystemParameters]::WorkArea
    $screenHeight = [System.Windows.SystemParameters]::PrimaryScreenHeight
    $taskbarHeight = $screenHeight - $area.Bottom
    if ($taskbarHeight -lt 24) { $taskbarHeight = 48 }
    $window.Left = $area.Left + 10
    $window.Top  = $area.Bottom + [math]::Max(0, ($taskbarHeight - $window.ActualHeight) / 2)
}

$miReset.Add_Click({ Set-DefaultPosition })
$miExit.Add_Click({ $window.Close() })
$window.Add_MouseLeftButtonDown({ $window.DragMove() })

$script:hwnd = [IntPtr]::Zero

$window.Add_Loaded({
    $helper = New-Object System.Windows.Interop.WindowInteropHelper($window)
    $script:hwnd = $helper.Handle

    # Non-activating tool window (no Alt+Tab, never steals focus)
    $exStyle = [NativeWin]::GetWindowLong($script:hwnd, [NativeWin]::GWL_EXSTYLE)
    [void][NativeWin]::SetWindowLong($script:hwnd, [NativeWin]::GWL_EXSTYLE, $exStyle -bor [NativeWin]::WS_EX_TOOLWINDOW -bor [NativeWin]::WS_EX_NOACTIVATE)

    Set-DefaultPosition
})

$script:lastNet = Get-NetBytes
$script:lastTime = [DateTime]::UtcNow

$timer = New-Object System.Windows.Threading.DispatcherTimer
$timer.Interval = [TimeSpan]::FromMilliseconds(1500)
$timer.Add_Tick({
    $cpu = [math]::Round($cpuCounter.NextValue(), 0)
    $ram = [MemInfo]::GetUsedPercent()

    $now = [DateTime]::UtcNow
    $elapsed = ($now - $script:lastTime).TotalSeconds
    if ($elapsed -le 0) { $elapsed = 1 }
    $curNet = Get-NetBytes

    $downRate = [math]::Max(0, ($curNet.Rx - $script:lastNet.Rx) / $elapsed)
    $upRate   = [math]::Max(0, ($curNet.Tx - $script:lastNet.Tx) / $elapsed)

    $script:lastNet = $curNet
    $script:lastTime = $now

    $txtCPU.Text  = "CPU $cpu%"
    $txtRAM.Text  = "RAM $ram%"
    $txtDown.Text = ([char]0x2193) + " " + (Format-Speed $downRate)
    $txtUp.Text   = ([char]0x2191) + " " + (Format-Speed $upRate)

    if ($script:hwnd -ne [IntPtr]::Zero) {
        [void][NativeWin]::SetWindowPos($script:hwnd, [NativeWin]::HWND_TOPMOST, 0, 0, 0, 0, [NativeWin]::SWP_NOMOVE -bor [NativeWin]::SWP_NOSIZE -bor [NativeWin]::SWP_NOACTIVATE)
    }
})
$timer.Start()

[void]$window.ShowDialog()
$timer.Stop()
$cpuCounter.Dispose()
$mutex.ReleaseMutex()
$mutex.Dispose()
