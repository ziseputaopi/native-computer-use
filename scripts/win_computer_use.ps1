param(
    [Parameter(Mandatory = $true)]
    [string] $PayloadBase64
)

$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)

$jsonText = [System.Text.Encoding]::UTF8.GetString([System.Convert]::FromBase64String($PayloadBase64))
$req = $jsonText | ConvertFrom-Json

Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName UIAutomationClient
Add-Type -AssemblyName UIAutomationTypes

$nativeCode = @'
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Runtime.InteropServices;
using System.Text;

namespace NativeComputerUse {
    [StructLayout(LayoutKind.Sequential)]
    public struct RECT {
        public int Left;
        public int Top;
        public int Right;
        public int Bottom;
    }

    [StructLayout(LayoutKind.Sequential)]
    public struct POINT {
        public int X;
        public int Y;
    }

    public static class Win32 {
        public delegate bool EnumWindowsProc(IntPtr hWnd, IntPtr lParam);

        [DllImport("user32.dll")]
        public static extern bool SetProcessDpiAwarenessContext(IntPtr dpiContext);

        [DllImport("user32.dll")]
        public static extern bool SetProcessDPIAware();

        [DllImport("user32.dll")]
        public static extern int GetSystemMetrics(int nIndex);

        [DllImport("user32.dll")]
        public static extern bool EnumWindows(EnumWindowsProc lpEnumFunc, IntPtr lParam);

        [DllImport("user32.dll")]
        public static extern bool IsWindowVisible(IntPtr hWnd);

        [DllImport("user32.dll")]
        public static extern bool IsIconic(IntPtr hWnd);

        [DllImport("user32.dll", CharSet = CharSet.Unicode)]
        public static extern int GetWindowText(IntPtr hWnd, StringBuilder lpString, int nMaxCount);

        [DllImport("user32.dll")]
        public static extern int GetWindowTextLength(IntPtr hWnd);

        [DllImport("user32.dll")]
        public static extern bool GetWindowRect(IntPtr hWnd, out RECT lpRect);

        [DllImport("dwmapi.dll")]
        public static extern int DwmGetWindowAttribute(IntPtr hwnd, int dwAttribute, out RECT pvAttribute, int cbAttribute);

        [DllImport("dwmapi.dll")]
        public static extern int DwmGetWindowAttribute(IntPtr hwnd, int dwAttribute, out int pvAttribute, int cbAttribute);

        [DllImport("user32.dll")]
        public static extern IntPtr GetForegroundWindow();

        [DllImport("user32.dll")]
        public static extern bool SetForegroundWindow(IntPtr hWnd);

        [DllImport("user32.dll")]
        public static extern bool BringWindowToTop(IntPtr hWnd);

        [DllImport("user32.dll")]
        public static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);

        [DllImport("user32.dll")]
        public static extern uint GetWindowThreadProcessId(IntPtr hWnd, out uint lpdwProcessId);

        [DllImport("kernel32.dll")]
        public static extern uint GetCurrentThreadId();

        [DllImport("user32.dll")]
        public static extern bool AttachThreadInput(uint idAttach, uint idAttachTo, bool fAttach);

        [DllImport("user32.dll")]
        public static extern bool SetCursorPos(int X, int Y);

        [DllImport("user32.dll")]
        public static extern bool GetCursorPos(out POINT lpPoint);

        [DllImport("user32.dll")]
        public static extern void mouse_event(uint dwFlags, int dx, int dy, int dwData, UIntPtr dwExtraInfo);

        [DllImport("user32.dll")]
        public static extern void keybd_event(byte bVk, byte bScan, uint dwFlags, UIntPtr dwExtraInfo);

        [DllImport("user32.dll", SetLastError = true)]
        public static extern IntPtr OpenInputDesktop(uint dwFlags, bool fInherit, uint dwDesiredAccess);

        [DllImport("user32.dll")]
        public static extern bool CloseDesktop(IntPtr hDesktop);

        public const uint MOUSEEVENTF_LEFTDOWN   = 0x0002;
        public const uint MOUSEEVENTF_LEFTUP     = 0x0004;
        public const uint MOUSEEVENTF_RIGHTDOWN  = 0x0008;
        public const uint MOUSEEVENTF_RIGHTUP    = 0x0010;
        public const uint MOUSEEVENTF_MIDDLEDOWN = 0x0020;
        public const uint MOUSEEVENTF_MIDDLEUP   = 0x0040;
        public const uint MOUSEEVENTF_WHEEL      = 0x0800;
        public const uint MOUSEEVENTF_HWHEEL     = 0x01000;

        public const uint KEYEVENTF_KEYUP        = 0x0002;
        public const uint KEYEVENTF_EXTENDEDKEY  = 0x0001;

        public static bool InitDpiAware() {
            try {
                // DPI_AWARENESS_CONTEXT_PER_MONITOR_AWARE_V2 = -4
                if (SetProcessDpiAwarenessContext(new IntPtr(-4))) return true;
            } catch { }
            try {
                return SetProcessDPIAware();
            } catch {
                return false;
            }
        }

        public static bool CheckInputDesktopAccessible() {
            IntPtr desk = OpenInputDesktop(0, false, 0x0001); // DESKTOP_READOBJECTS
            if (desk == IntPtr.Zero) return false;
            CloseDesktop(desk);
            return true;
        }

        public static RECT GetAccurateWindowRect(IntPtr hWnd) {
            RECT r;
            if (DwmGetWindowAttribute(hWnd, 9, out r, Marshal.SizeOf(typeof(RECT))) == 0) {
                if (r.Right > r.Left && r.Bottom > r.Top) return r;
            }
            GetWindowRect(hWnd, out r);
            return r;
        }

        public static bool IsWindowCloaked(IntPtr hWnd) {
            int cloaked = 0;
            if (DwmGetWindowAttribute(hWnd, 14, out cloaked, sizeof(int)) == 0) {
                return cloaked != 0;
            }
            return false;
        }

        public static string ReadWindowTitle(IntPtr hWnd) {
            int len = GetWindowTextLength(hWnd);
            if (len <= 0) return "";
            var sb = new StringBuilder(len + 2);
            GetWindowText(hWnd, sb, sb.Capacity);
            return sb.ToString();
        }

        public static List<IntPtr> GetVisibleTopWindows() {
            var list = new List<IntPtr>();
            EnumWindows((hWnd, lParam) => {
                if (!IsWindowVisible(hWnd)) return true;
                if (IsWindowCloaked(hWnd)) return true;
                string title = ReadWindowTitle(hWnd);
                if (string.IsNullOrWhiteSpace(title)) return true;
                RECT r = GetAccurateWindowRect(hWnd);
                if (!IsIconic(hWnd) && (r.Right - r.Left <= 4 || r.Bottom - r.Top <= 4)) return true;
                list.Add(hWnd);
                return true;
            }, IntPtr.Zero);
            return list;
        }

        public static bool ActivateWindow(IntPtr hWnd) {
            if (IsIconic(hWnd)) {
                ShowWindow(hWnd, 9); // SW_RESTORE
            }
            IntPtr fg = GetForegroundWindow();
            uint pid1;
            uint fgThread = fg != IntPtr.Zero ? GetWindowThreadProcessId(fg, out pid1) : 0;
            uint curThread = GetCurrentThreadId();
            bool attached = false;
            try {
                if (fgThread != 0 && fgThread != curThread) {
                    attached = AttachThreadInput(curThread, fgThread, true);
                }
                // Brief Alt pulse allows SetForegroundWindow from background CLI when authorized
                keybd_event(0x12, 0, 0, UIntPtr.Zero);
                keybd_event(0x12, 0, KEYEVENTF_KEYUP, UIntPtr.Zero);
                BringWindowToTop(hWnd);
                SetForegroundWindow(hWnd);
            } finally {
                if (attached) AttachThreadInput(curThread, fgThread, false);
            }
            System.Threading.Thread.Sleep(80);
            return GetForegroundWindow() == hWnd;
        }
    }
}
'@

if (-not ('NativeComputerUse.Win32' -as [type])) {
    Add-Type -TypeDefinition $nativeCode
}

$dpiOk = [NativeComputerUse.Win32]::InitDpiAware()

function Get-WindowObject([IntPtr] $hWnd, [IntPtr] $fgHwnd) {
    $r = [NativeComputerUse.Win32]::GetAccurateWindowRect($hWnd)
    $procId = [uint32]0
    [void][NativeComputerUse.Win32]::GetWindowThreadProcessId($hWnd, [ref]$procId)
    $pName = ''
    try { $pName = (Get-Process -Id ([int]$procId) -ErrorAction SilentlyContinue).ProcessName } catch { }
    return [ordered]@{
        hwnd         = $hWnd.ToInt64()
        hexHwnd      = ('0x{0:X}' -f $hWnd.ToInt64())
        pid          = [int]$procId
        processName  = $pName
        title        = [NativeComputerUse.Win32]::ReadWindowTitle($hWnd)
        isMinimized  = [NativeComputerUse.Win32]::IsIconic($hWnd)
        isForeground = ($hWnd -eq $fgHwnd)
        bounds       = [ordered]@{
            x      = $r.Left
            y      = $r.Top
            width  = ($r.Right - $r.Left)
            height = ($r.Bottom - $r.Top)
        }
    }
}

function Resolve-TargetWindow($hwndVal, [string] $titleSub) {
    if ($null -ne $hwndVal -and "$hwndVal" -ne '' -and [int64]$hwndVal -ne 0) {
        return [IntPtr]::new([int64]$hwndVal)
    }
    if (-not [string]::IsNullOrWhiteSpace($titleSub)) {
        foreach ($h in [NativeComputerUse.Win32]::GetVisibleTopWindows()) {
            $t = [NativeComputerUse.Win32]::ReadWindowTitle($h)
            if ($t -like "*$titleSub*") { return $h }
        }
        throw "No visible window matching title '$titleSub'."
    }
    return [NativeComputerUse.Win32]::GetForegroundWindow()
}

function Get-SandboxDiagnostic {
    $inputDesk = [NativeComputerUse.Win32]::CheckInputDesktopAccessible()
    $visCount = ([NativeComputerUse.Win32]::GetVisibleTopWindows()).Count
    $screenW = [NativeComputerUse.Win32]::GetSystemMetrics(0)
    $screenH = [NativeComputerUse.Win32]::GetSystemMetrics(1)
    $virtX = [NativeComputerUse.Win32]::GetSystemMetrics(76)
    $virtY = [NativeComputerUse.Win32]::GetSystemMetrics(77)
    $virtW = [NativeComputerUse.Win32]::GetSystemMetrics(78)
    $virtH = [NativeComputerUse.Win32]::GetSystemMetrics(79)

    $isolated = (-not $inputDesk) -or (-not [Environment]::UserInteractive) -or ($visCount -eq 0) -or ($screenW -le 0)
    $hint = if ($isolated) {
        '检测到沙箱桌面隔离（Terminal Sandbox / 非交互式桌面）：当前子进程无法访问主桌面窗口或输入桌面。请在 Antigravity 设置中关闭 Terminal Sandbox 后重试桌面级 Computer Use。'
    } else {
        '桌面交互会话正常，支持 1:1 物理像素截屏、UI Automation 控件提取与键鼠操作。'
    }
    return [ordered]@{
        ok                  = (-not $isolated)
        os                  = 'windows'
        dpiAware            = $dpiOk
        userInteractive     = [Environment]::UserInteractive
        inputDesktopOpen    = $inputDesk
        sandboxIsolated     = $isolated
        visibleWindowCount  = $visCount
        primaryResolution   = [ordered]@{ width = $screenW; height = $screenH }
        virtualScreenBounds = [ordered]@{ x = $virtX; y = $virtY; width = $virtW; height = $virtH }
        diagnosticMessage   = $hint
    }
}

function Resolve-VirtualKey([string] $token) {
    $k = $token.Trim().ToLowerInvariant()
    $map = @{
        'win' = 0x5B; 'lwin' = 0x5B; 'super' = 0x5B; 'cmd' = 0x5B
        'ctrl' = 0x11; 'control' = 0x11
        'alt' = 0x12; 'menu' = 0x12
        'shift' = 0x10
        'enter' = 0x0D; 'return' = 0x0D
        'esc' = 0x1B; 'escape' = 0x1B
        'tab' = 0x09
        'space' = 0x20
        'backspace' = 0x08; 'bksp' = 0x08
        'delete' = 0x2E; 'del' = 0x2E
        'insert' = 0x2D; 'ins' = 0x2D
        'home' = 0x24; 'end' = 0x23
        'pageup' = 0x21; 'pgup' = 0x21
        'pagedown' = 0x22; 'pgdn' = 0x22
        'left' = 0x25; 'up' = 0x26; 'right' = 0x27; 'down' = 0x28
        'f1' = 0x70; 'f2' = 0x71; 'f3' = 0x72; 'f4' = 0x73
        'f5' = 0x74; 'f6' = 0x75; 'f7' = 0x76; 'f8' = 0x77
        'f9' = 0x78; 'f10' = 0x79; 'f11' = 0x7A; 'f12' = 0x7B
        '+' = 0xBB; '=' = 0xBB; '-' = 0xBD; ',' = 0xBC; '.' = 0xBE; '/' = 0xBF
    }
    if ($map.ContainsKey($k)) { return [byte]$map[$k] }
    if ($k.Length -eq 1) {
        $ch = [char]$k.ToUpperInvariant()
        if (($ch -ge 'A' -and $ch -le 'Z') -or ($ch -ge '0' -and $ch -le '9')) {
            return [byte][int]$ch
        }
    }
    throw "Unsupported key token: '$token'"
}

$cmd = $req.cmd
$result = $null

try {
switch ($cmd) {
    'diagnose' {
        $result = Get-SandboxDiagnostic
    }

    'selftest' {
        $diag = Get-SandboxDiagnostic
        $form = New-Object System.Windows.Forms.Form
        $form.Text = 'ComputerUse_SelfTest_Window'
        $form.Size = New-Object System.Drawing.Size(420, 240)
        $form.StartPosition = 'Manual'
        $form.Location = New-Object System.Drawing.Point(100, 100)

        $txt = New-Object System.Windows.Forms.TextBox
        $txt.Name = 'InputBox'
        $txt.Text = '中文输入测试'
        $txt.Location = New-Object System.Drawing.Point(24, 24)
        $txt.Size = New-Object System.Drawing.Size(240, 28)
        $form.Controls.Add($txt)

        $btn = New-Object System.Windows.Forms.Button
        $btn.Name = 'SubmitBtn'
        $btn.Text = '确认提交'
        $btn.Location = New-Object System.Drawing.Point(24, 80)
        $btn.Size = New-Object System.Drawing.Size(120, 36)
        $form.Controls.Add($btn)

        $form.Show()
        [System.Windows.Forms.Application]::DoEvents()
        try {
            $hwnd = $form.Handle
            $winObj = Get-WindowObject $hwnd ([NativeComputerUse.Win32]::GetForegroundWindow())
            $rootEl = [System.Windows.Automation.AutomationElement]::FromHandle($hwnd)
            $walker = [System.Windows.Automation.TreeWalker]::ControlViewWalker
            $uiaList = @()
            $child = $walker.GetFirstChild($rootEl)
            while ($null -ne $child) {
                $cur = $child.Current
                $r = $cur.BoundingRectangle
                $uiaList += [ordered]@{
                    controlType  = ($cur.ControlType.ProgrammaticName -replace '^ControlType\.', '')
                    name         = "$($cur.Name)"
                    automationId = "$($cur.AutomationId)"
                    center       = [ordered]@{ x = [int][Math]::Round($r.X + $r.Width / 2); y = [int][Math]::Round($r.Y + $r.Height / 2) }
                }
                $child = $walker.GetNextSibling($child)
            }
            $vkWinR = @((Resolve-VirtualKey 'win'), (Resolve-VirtualKey 'r'))
            $vkCtrlS = @((Resolve-VirtualKey 'ctrl'), (Resolve-VirtualKey 's'))
            $result = [ordered]@{
                ok                = $true
                dpiAware          = $dpiOk
                primaryResolution = $diag.primaryResolution
                sandboxIsolated   = $diag.sandboxIsolated
                selfTestWindow    = $winObj
                uiaControls       = $uiaList
                hotkeyResolution  = [ordered]@{ 'win+r' = $vkWinR; 'ctrl+s' = $vkCtrlS }
                sandboxNote       = $diag.diagnosticMessage
            }
        } finally {
            $form.Close()
            $form.Dispose()
        }
    }

    'list-windows' {
        $fg = [NativeComputerUse.Win32]::GetForegroundWindow()
        $wins = @()
        foreach ($h in [NativeComputerUse.Win32]::GetVisibleTopWindows()) {
            $wins += (Get-WindowObject $h $fg)
        }
        $diag = Get-SandboxDiagnostic
        $result = [ordered]@{
            ok              = $true
            dpiAware        = $dpiOk
            sandboxIsolated = $diag.sandboxIsolated
            count           = $wins.Count
            windows         = $wins
            diagnostic      = if ($diag.sandboxIsolated) { $diag.diagnosticMessage } else { $null }
        }
    }

    'focus-window' {
        $h = Resolve-TargetWindow $req.hwnd $req.title
        if ($h -eq [IntPtr]::Zero) { throw 'Target window handle is zero.' }
        $activated = [NativeComputerUse.Win32]::ActivateWindow($h)
        $fg = [NativeComputerUse.Win32]::GetForegroundWindow()
        $result = [ordered]@{
            ok        = $activated
            activated = $activated
            window    = (Get-WindowObject $h $fg)
        }
    }

    'screenshot' {
        $outPath = [System.IO.Path]::GetFullPath([string]$req.output)
        $parent = [System.IO.Path]::GetDirectoryName($outPath)
        if ($parent -and -not (Test-Path -LiteralPath $parent)) {
            New-Item -ItemType Directory -Force -Path $parent | Out-Null
        }

        if ($req.hwnd -or $req.title) {
            $h = Resolve-TargetWindow $req.hwnd $req.title
            if ([NativeComputerUse.Win32]::IsIconic($h)) {
                throw 'Target window is currently minimized; restore or focus it before window capture.'
            }
            $r = [NativeComputerUse.Win32]::GetAccurateWindowRect($h)
            $bx = $r.Left; $by = $r.Top; $bw = ($r.Right - $r.Left); $bh = ($r.Bottom - $r.Top)
        } else {
            if ($req.allMonitors) {
                $bx = [NativeComputerUse.Win32]::GetSystemMetrics(76)
                $by = [NativeComputerUse.Win32]::GetSystemMetrics(77)
                $bw = [NativeComputerUse.Win32]::GetSystemMetrics(78)
                $bh = [NativeComputerUse.Win32]::GetSystemMetrics(79)
            } else {
                $bx = 0; $by = 0
                $bw = [NativeComputerUse.Win32]::GetSystemMetrics(0)
                $bh = [NativeComputerUse.Win32]::GetSystemMetrics(1)
            }
        }

        if ($bw -le 0 -or $bh -le 0) {
            throw "Invalid capture dimensions (${bw}x${bh}). Check Terminal Sandbox isolation."
        }

        $bmp = New-Object System.Drawing.Bitmap($bw, $bh, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
        $gfx = [System.Drawing.Graphics]::FromImage($bmp)
        $allBlack = $true
        try {
            $gfx.CopyFromScreen($bx, $by, 0, 0, (New-Object System.Drawing.Size($bw, $bh)), [System.Drawing.CopyPixelOperation]::SourceCopy)
            # Sample 16 grid points to detect all-black sandboxed framebuffer
            for ($sx = 1; $sx -le 4 -and $allBlack; $sx++) {
                for ($sy = 1; $sy -le 4 -and $allBlack; $sy++) {
                    $px = [int](($bw * $sx) / 5)
                    $py = [int](($bh * $sy) / 5)
                    $c = $bmp.GetPixel($px, $py)
                    if ($c.R -ne 0 -or $c.G -ne 0 -or $c.B -ne 0) { $allBlack = $false }
                }
            }
            $bmp.Save($outPath, [System.Drawing.Imaging.ImageFormat]::Png)
        } finally {
            $gfx.Dispose()
            $bmp.Dispose()
        }

        $result = [ordered]@{
            ok              = $true
            path            = $outPath
            dpiAware        = $dpiOk
            bounds          = [ordered]@{ x = $bx; y = $by; width = $bw; height = $bh }
            possibleSandbox = $allBlack
            warning         = if ($allBlack) { '截屏像素全黑，可能受到 Terminal Sandbox 桌面隔离或锁屏影响，请运行 diagnose 或关闭 Terminal Sandbox。' } else { $null }
        }
    }

    'inspect-ui' {
        $h = Resolve-TargetWindow $req.hwnd $req.title
        if ($h -eq [IntPtr]::Zero) { throw 'No target window found for inspect-ui.' }
        $limit = if ($req.limit) { [int]$req.limit } else { 80 }
        $rootEl = [System.Windows.Automation.AutomationElement]::FromHandle($h)
        if ($null -eq $rootEl) { throw 'UIAutomation failed to attach to window handle.' }

        $walker = [System.Windows.Automation.TreeWalker]::ControlViewWalker
        $queue = New-Object System.Collections.Generic.Queue[System.Object]
        $queue.Enqueue(@{ el = $rootEl; depth = 0 })

        $wantedTypes = @(
            'Button', 'Edit', 'MenuItem', 'TabItem', 'CheckBox', 'RadioButton',
            'ComboBox', 'Hyperlink', 'ListItem', 'TreeItem', 'Document', 'SplitButton', 'Slider'
        )
        $controls = @()
        $visited = 0

        while ($queue.Count -gt 0 -and $controls.Count -lt $limit -and $visited -lt 600) {
            $item = $queue.Dequeue()
            $el = $item.el
            $depth = [int]$item.depth
            $visited++

            if ($depth -gt 0) {
                try {
                    $cur = $el.Current
                    if (-not $cur.IsOffscreen) {
                        $rect = $cur.BoundingRectangle
                        if (-not [double]::IsInfinity($rect.Width) -and $rect.Width -gt 2 -and $rect.Height -gt 2) {
                            $ctName = $cur.ControlType.ProgrammaticName -replace '^ControlType\.', ''
                            $nm = "$($cur.Name)".Trim()
                            $aid = "$($cur.AutomationId)".Trim()
                            if (($wantedTypes -contains $ctName) -or ($ctName -eq 'Text' -and $nm.Length -gt 0 -and $nm.Length -le 60)) {
                                $rx = [int][Math]::Round($rect.X)
                                $ry = [int][Math]::Round($rect.Y)
                                $rw = [int][Math]::Round($rect.Width)
                                $rh = [int][Math]::Round($rect.Height)
                                $controls += [ordered]@{
                                    controlType  = $ctName
                                    name         = $nm
                                    automationId = $aid
                                    className    = "$($cur.ClassName)"
                                    isEnabled    = [bool]$cur.IsEnabled
                                    rect         = [ordered]@{ x = $rx; y = $ry; width = $rw; height = $rh }
                                    center       = [ordered]@{ x = [int]($rx + $rw / 2); y = [int]($ry + $rh / 2) }
                                }
                            }
                        }
                    }
                } catch { }
            }

            if ($depth -lt 9) {
                try {
                    $child = $walker.GetFirstChild($el)
                    while ($null -ne $child) {
                        $queue.Enqueue(@{ el = $child; depth = ($depth + 1) })
                        $child = $walker.GetNextSibling($child)
                    }
                } catch { }
            }
        }

        $fg = [NativeComputerUse.Win32]::GetForegroundWindow()
        $result = [ordered]@{
            ok       = $true
            dpiAware = $dpiOk
            window   = (Get-WindowObject $h $fg)
            count    = $controls.Count
            controls = $controls
        }
    }

    'mouse' {
        $action = "$($req.action)".ToLowerInvariant()
        $btn = if ($req.button) { "$($req.button)".ToLowerInvariant() } else { 'left' }
        $clicks = if ($req.clicks) { [int]$req.clicks } else { 1 }

        $downFlag = switch ($btn) {
            'right'  { [NativeComputerUse.Win32]::MOUSEEVENTF_RIGHTDOWN }
            'middle' { [NativeComputerUse.Win32]::MOUSEEVENTF_MIDDLEDOWN }
            default  { [NativeComputerUse.Win32]::MOUSEEVENTF_LEFTDOWN }
        }
        $upFlag = switch ($btn) {
            'right'  { [NativeComputerUse.Win32]::MOUSEEVENTF_RIGHTUP }
            'middle' { [NativeComputerUse.Win32]::MOUSEEVENTF_MIDDLEUP }
            default  { [NativeComputerUse.Win32]::MOUSEEVENTF_LEFTUP }
        }

        switch ($action) {
            'move' {
                [void][NativeComputerUse.Win32]::SetCursorPos([int]$req.x, [int]$req.y)
            }
            'click' {
                [void][NativeComputerUse.Win32]::SetCursorPos([int]$req.x, [int]$req.y)
                Start-Sleep -Milliseconds 25
                for ($c = 0; $c -lt $clicks; $c++) {
                    [NativeComputerUse.Win32]::mouse_event($downFlag, 0, 0, 0, [UIntPtr]::Zero)
                    Start-Sleep -Milliseconds 25
                    [NativeComputerUse.Win32]::mouse_event($upFlag, 0, 0, 0, [UIntPtr]::Zero)
                    if ($c + 1 -lt $clicks) { Start-Sleep -Milliseconds 65 }
                }
            }
            'drag' {
                $fx = [int]$req.x; $fy = [int]$req.y
                $tx = [int]$req.toX; $ty = [int]$req.toY
                $steps = if ($req.steps -and [int]$req.steps -gt 1) { [int]$req.steps } else { 20 }
                [void][NativeComputerUse.Win32]::SetCursorPos($fx, $fy)
                Start-Sleep -Milliseconds 35
                [NativeComputerUse.Win32]::mouse_event($downFlag, 0, 0, 0, [UIntPtr]::Zero)
                Start-Sleep -Milliseconds 40
                for ($s = 1; $s -le $steps; $s++) {
                    $ix = [int][Math]::Round($fx + (($tx - $fx) * $s) / $steps)
                    $iy = [int][Math]::Round($fy + (($ty - $fy) * $s) / $steps)
                    [void][NativeComputerUse.Win32]::SetCursorPos($ix, $iy)
                    Start-Sleep -Milliseconds 12
                }
                Start-Sleep -Milliseconds 35
                [NativeComputerUse.Win32]::mouse_event($upFlag, 0, 0, 0, [UIntPtr]::Zero)
            }
            'wheel' {
                if ($null -ne $req.x -and $null -ne $req.y) {
                    [void][NativeComputerUse.Win32]::SetCursorPos([int]$req.x, [int]$req.y)
                    Start-Sleep -Milliseconds 20
                }
                $flag = if ($req.horizontal) { [NativeComputerUse.Win32]::MOUSEEVENTF_HWHEEL } else { [NativeComputerUse.Win32]::MOUSEEVENTF_WHEEL }
                [NativeComputerUse.Win32]::mouse_event($flag, 0, 0, [int]$req.delta, [UIntPtr]::Zero)
            }
            default {
                throw "Unknown mouse action: '$action'"
            }
        }

        $pt = New-Object NativeComputerUse.POINT
        [void][NativeComputerUse.Win32]::GetCursorPos([ref]$pt)
        $result = [ordered]@{
            ok        = $true
            action    = $action
            button    = $btn
            clicks    = $clicks
            cursorPos = [ordered]@{ x = $pt.X; y = $pt.Y }
        }
    }

    'type-text' {
        $text = [string]$req.text
        $hadText = $false
        $savedText = ''
        $savedFormats = @{}
        try {
            $dataObj = [System.Windows.Forms.Clipboard]::GetDataObject()
            if ($null -ne $dataObj) {
                foreach ($fmt in @('UnicodeText', 'Text', 'HTML Format', 'Rich Text Format')) {
                    if ($dataObj.GetDataPresent($fmt, $false)) {
                        $val = $dataObj.GetData($fmt, $false)
                        if ($null -ne $val) { $savedFormats[$fmt] = $val }
                    }
                }
            }
            if ([System.Windows.Forms.Clipboard]::ContainsText()) {
                $hadText = $true
                $savedText = [System.Windows.Forms.Clipboard]::GetText()
            }
        } catch { }

        try {
            [System.Windows.Forms.Clipboard]::SetText($text, [System.Windows.Forms.TextDataFormat]::UnicodeText)
            Start-Sleep -Milliseconds 40
            # Send Ctrl+V unless dryClipboardTest is set
            if (-not $req.dryClipboardTest) {
                [NativeComputerUse.Win32]::keybd_event(0x11, 0, 0, [UIntPtr]::Zero)
                Start-Sleep -Milliseconds 15
                [NativeComputerUse.Win32]::keybd_event(0x56, 0, 0, [UIntPtr]::Zero)
                Start-Sleep -Milliseconds 15
                [NativeComputerUse.Win32]::keybd_event(0x56, 0, [NativeComputerUse.Win32]::KEYEVENTF_KEYUP, [UIntPtr]::Zero)
                Start-Sleep -Milliseconds 15
                [NativeComputerUse.Win32]::keybd_event(0x11, 0, [NativeComputerUse.Win32]::KEYEVENTF_KEYUP, [UIntPtr]::Zero)
                Start-Sleep -Milliseconds 110
                if ($req.enter) {
                    [NativeComputerUse.Win32]::keybd_event(0x0D, 0, 0, [UIntPtr]::Zero)
                    Start-Sleep -Milliseconds 15
                    [NativeComputerUse.Win32]::keybd_event(0x0D, 0, [NativeComputerUse.Win32]::KEYEVENTF_KEYUP, [UIntPtr]::Zero)
                }
            }
        } finally {
            try {
                if ($savedFormats.Count -gt 0) {
                    $restoreObj = New-Object System.Windows.Forms.DataObject
                    foreach ($k in $savedFormats.Keys) {
                        $restoreObj.SetData($k, $savedFormats[$k])
                    }
                    [System.Windows.Forms.Clipboard]::SetDataObject($restoreObj, $true)
                } elseif ($hadText) {
                    [System.Windows.Forms.Clipboard]::SetText($savedText)
                } else {
                    [System.Windows.Forms.Clipboard]::Clear()
                }
            } catch { }
        }

        $restoredCheck = if ($hadText) { [System.Windows.Forms.Clipboard]::GetText() -eq $savedText } else { $true }
        $result = [ordered]@{
            ok                = $true
            typedLength       = $text.Length
            clipboardRestored = $restoredCheck
        }
    }

    'hotkey' {
        $chord = [string]$req.keys
        $parts = $chord -split '\+' | Where-Object { $_.Trim().Length -gt 0 }
        if ($parts.Count -eq 0) { throw 'Empty hotkey specification.' }
        $vks = @()
        foreach ($p in $parts) { $vks += (Resolve-VirtualKey $p) }

        $pressed = New-Object System.Collections.Generic.List[byte]
        try {
            for ($i = 0; $i -lt $vks.Count; $i++) {
                $vk = [byte]$vks[$i]
                [NativeComputerUse.Win32]::keybd_event($vk, 0, 0, [UIntPtr]::Zero)
                $pressed.Add($vk)
                Start-Sleep -Milliseconds 20
            }
        } finally {
            for ($j = $pressed.Count - 1; $j -ge 0; $j--) {
                $vk = $pressed[$j]
                [NativeComputerUse.Win32]::keybd_event($vk, 0, [NativeComputerUse.Win32]::KEYEVENTF_KEYUP, [UIntPtr]::Zero)
                Start-Sleep -Milliseconds 15
            }
        }
        $result = [ordered]@{
            ok   = $true
            keys = $chord
        }
    }

    default {
        throw "Unknown command: '$cmd'"
    }
}
} catch {
    $diag = Get-SandboxDiagnostic
    $errMsg = $_.Exception.Message
    if ($_.Exception.InnerException) {
        $errMsg = "$errMsg ($($_.Exception.InnerException.Message))"
    }
    $isSandboxErr = $diag.sandboxIsolated -or ($errMsg -match '句柄无效|拒绝访问|Access is denied|Invalid handle|ExternalException|Clipboard')
    $result = [ordered]@{
        ok                = $false
        command           = $cmd
        dpiAware          = $dpiOk
        sandboxIsolated   = [bool]$isSandboxErr
        primaryResolution = $diag.primaryResolution
        error             = $errMsg
        diagnosticMessage = if ($isSandboxErr) {
            '检测到 Terminal Sandbox 桌面隔离（当前终端沙箱拦截了主桌面帧缓冲/剪贴板/输入桌面访问）。请在 Antigravity 设置中关闭 Terminal Sandbox 后再执行真实主桌面 Computer Use。'
        } else {
            $errMsg
        }
    }
}

$result | ConvertTo-Json -Depth 8 -Compress
