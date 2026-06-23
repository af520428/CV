# PinClipboard - lightweight pinned clipboard overlay for Windows
# Double-click "启动.bat" or run: powershell -ExecutionPolicy Bypass -File PinClipboard.ps1

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

Add-Type -ReferencedAssemblies System.Windows.Forms, System.Drawing -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
using System.Windows.Forms;

public class WinClip {
    public const int WM_HOTKEY = 0x0312;
    public const int HOTKEY_ID = 9001;
    public const uint MOD_CONTROL = 0x0002;
    public const uint MOD_SHIFT   = 0x0004;
    public const uint VK_V        = 0x56;

    [DllImport("user32.dll", SetLastError=true)]
    public static extern bool AddClipboardFormatListener(IntPtr hwnd);
    [DllImport("user32.dll", SetLastError=true)]
    public static extern bool RemoveClipboardFormatListener(IntPtr hwnd);
    [DllImport("user32.dll")]
    public static extern bool RegisterHotKey(IntPtr hWnd, int id, uint fsModifiers, uint vk);
    [DllImport("user32.dll")]
    public static extern bool UnregisterHotKey(IntPtr hWnd, int id);
    [DllImport("user32.dll")]
    public static extern void keybd_event(byte bVk, byte bScan, uint dwFlags, UIntPtr dwExtraInfo);

    public const byte VK_CONTROL = 0x11;
    public const byte VK_V_KEY   = 0x56;
    public const uint KEYEVENTF_KEYUP = 0x0002;

    [DllImport("user32.dll")]
    public static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")]
    public static extern bool SetForegroundWindow(IntPtr hWnd);
    [DllImport("user32.dll")]
    public static extern uint GetWindowThreadProcessId(IntPtr hWnd, IntPtr ProcessId);
    [DllImport("kernel32.dll")]
    public static extern uint GetCurrentThreadId();
    [DllImport("user32.dll")]
    public static extern bool AttachThreadInput(uint idAttach, uint idAttachTo, bool fAttach);
    [DllImport("user32.dll")]
    public static extern bool IsWindow(IntPtr hWnd);
    [DllImport("user32.dll")]
    public static extern IntPtr GetAncestor(IntPtr hwnd, uint gaFlags);

    public static IntPtr OurFormHwnd = IntPtr.Zero;
    public static IntPtr OurMsgHwnd = IntPtr.Zero;

    public static bool IsOurWindow(IntPtr hWnd) {
        if (hWnd == IntPtr.Zero) return true;
        if (hWnd == OurFormHwnd || hWnd == OurMsgHwnd) return true;
        IntPtr root = GetAncestor(hWnd, 2);
        return root == OurFormHwnd || root == OurMsgHwnd;
    }

    public static bool ForceForeground(IntPtr hWnd) {
        if (hWnd == IntPtr.Zero || !IsWindow(hWnd)) return false;
        IntPtr fg = GetForegroundWindow();
        if (fg == hWnd) return true;
        uint fgThread = GetWindowThreadProcessId(fg, IntPtr.Zero);
        uint targetThread = GetWindowThreadProcessId(hWnd, IntPtr.Zero);
        uint curThread = GetCurrentThreadId();
        if (fgThread != curThread) AttachThreadInput(curThread, fgThread, true);
        if (targetThread != curThread) AttachThreadInput(curThread, targetThread, true);
        SetForegroundWindow(hWnd);
        if (targetThread != curThread) AttachThreadInput(curThread, targetThread, false);
        if (fgThread != curThread) AttachThreadInput(curThread, fgThread, false);
        return true;
    }

    public static void SendCtrlV() {
        keybd_event(VK_CONTROL, 0, 0, UIntPtr.Zero);
        keybd_event(VK_V_KEY, 0, 0, UIntPtr.Zero);
        keybd_event(VK_V_KEY, 0, KEYEVENTF_KEYUP, UIntPtr.Zero);
        keybd_event(VK_CONTROL, 0, KEYEVENTF_KEYUP, UIntPtr.Zero);
    }
}

public class HotkeyFilter : IMessageFilter {
    public static Action OnHotkey;
    public bool PreFilterMessage(ref Message m) {
        if (m.Msg == 0x0312) {
            if (m.WParam.ToInt32() == 9001) {
                if (OnHotkey != null) OnHotkey();
                return true;
            }
        }
        return false;
    }
}
'@

function U([int[]]$Codes) { return -join ($Codes | ForEach-Object { [char]$_ }) }

$FontName = "Segoe UI"
$BG     = [System.Drawing.Color]::FromArgb(30, 30, 46)
$BG2    = [System.Drawing.Color]::FromArgb(49, 50, 68)
$BG3    = [System.Drawing.Color]::FromArgb(69, 71, 90)
$FG     = [System.Drawing.Color]::FromArgb(205, 214, 244)
$FG_DIM = [System.Drawing.Color]::FromArgb(166, 173, 200)
$PIN_ON = [System.Drawing.Color]::FromArgb(249, 226, 175)

$MaxHistory = 50
$History = [System.Collections.Generic.List[string]]::new()
$HistoryTimes = [System.Collections.Generic.List[DateTime]]::new()
$Pinned = $true
$LastText = ""
$LastAdded = [DateTime]::MinValue
$DragOffset = $null
$lastClip = ""
$LastTargetHwnd = [IntPtr]::Zero

$form = New-Object System.Windows.Forms.Form
$form.Text = "PinClipboard"
$form.Size = New-Object System.Drawing.Size(320, 416)
$form.StartPosition = "Manual"
$form.Location = New-Object System.Drawing.Point(80, 80)
$form.FormBorderStyle = "None"
$form.BackColor = $BG
$form.TopMost = $true
$form.ShowInTaskbar = $false
$form.Opacity = 0.96

$msgForm = New-Object System.Windows.Forms.Form
$msgForm.Size = New-Object System.Drawing.Size(0, 0)
$msgForm.ShowInTaskbar = $false
$msgForm.Opacity = 0
$msgForm.FormBorderStyle = "None"
$null = $form.Handle
$null = $msgForm.Handle
[WinClip]::OurFormHwnd = $form.Handle
[WinClip]::OurMsgHwnd = $msgForm.Handle

[WinClip]::AddClipboardFormatListener($msgForm.Handle) | Out-Null
[WinClip]::RegisterHotKey($msgForm.Handle, [WinClip]::HOTKEY_ID, [WinClip]::MOD_CONTROL -bor [WinClip]::MOD_SHIFT, [WinClip]::VK_V) | Out-Null

$titleBar = New-Object System.Windows.Forms.Panel
$titleBar.Dock = "Top"
$titleBar.Height = 36
$titleBar.BackColor = $BG2

$titleLabel = New-Object System.Windows.Forms.Label
$titleLabel.Text = U 0x56FA,0x5B9A,0x526A,0x5207,0x677F
$titleLabel.ForeColor = $FG
$titleLabel.Font = New-Object System.Drawing.Font($FontName, 10, [System.Drawing.FontStyle]::Bold)
$titleLabel.AutoSize = $true
$titleLabel.Location = New-Object System.Drawing.Point(10, 8)
$titleLabel.BackColor = $BG2

function New-TitleBtn {
    param($Text, $X, $ScriptBlock, $Color)
    $b = New-Object System.Windows.Forms.Label
    $b.Text = $Text
    $b.ForeColor = $Color
    $b.Font = New-Object System.Drawing.Font($FontName, 11)
    $b.Size = New-Object System.Drawing.Size(28, 28)
    $b.Location = New-Object System.Drawing.Point($X, 4)
    $b.TextAlign = "MiddleCenter"
    $b.BackColor = $BG2
    $b.Cursor = [System.Windows.Forms.Cursors]::Hand
    $b.Add_Click($ScriptBlock)
    $b.Add_MouseEnter({ $this.BackColor = $BG3 })
    $b.Add_MouseLeave({ $this.BackColor = $BG2 })
    return $b
}

$script:pinBtn = New-TitleBtn -Text (U 0x9489) -X 200 -ScriptBlock { Toggle-Pin } -Color $PIN_ON
$btnClear = New-TitleBtn -Text (U 0x6E05) -X 228 -ScriptBlock { Clear-History } -Color $FG
$btnMin   = New-TitleBtn -Text "-" -X 256 -ScriptBlock { $form.Hide() } -Color $FG
$btnClose = New-TitleBtn -Text "x" -X 284 -ScriptBlock { Exit-App } -Color $FG

$titleBar.Controls.AddRange(@($titleLabel, $script:pinBtn, $btnClear, $btnMin, $btnClose))

foreach ($ctrl in @($titleBar, $titleLabel)) {
    $ctrl.Add_MouseDown({
        param($s, $e)
        if ($e.Button -eq "Left") { $script:DragOffset = New-Object System.Drawing.Point($e.X, $e.Y) }
    })
    $ctrl.Add_MouseMove({
        param($s, $e)
        if ($script:DragOffset) {
            $p = $form.PointToScreen($e.Location)
            $form.Location = New-Object System.Drawing.Point(($p.X - $script:DragOffset.X), ($p.Y - $script:DragOffset.Y))
        }
    })
    $ctrl.Add_MouseUp({ $script:DragOffset = $null })
}

$hint = New-Object System.Windows.Forms.Label
$hint.Text = (U 0x5355,0x51FB,0x586B,0x5165,0x5230,0x4E0A,0x6B21,0x4F7F,0x7528,0x7684,0x7A97,0x53E3) + " | Ctrl+Shift+V " + (U 0x663E,0x793A,0x2F,0x9690,0x85CF)
$hint.ForeColor = $FG_DIM
$hint.Font = New-Object System.Drawing.Font($FontName, 8)
$hint.Dock = "Top"
$hint.Height = 22
$hint.Padding = New-Object System.Windows.Forms.Padding(8, 4, 0, 0)
$hint.BackColor = $BG

$list = New-Object System.Windows.Forms.ListView
$list.Dock = "Fill"
$list.View = "Details"
$list.FullRowSelect = $true
$list.HeaderStyle = "Nonclickable"
$list.BackColor = $BG
$list.ForeColor = $FG
$list.BorderStyle = "None"
$list.Font = New-Object System.Drawing.Font($FontName, 9)
[void]$list.Columns.Add((U 0x5185,0x5BB9), 210)
[void]$list.Columns.Add((U 0x65F6,0x95F4), 70)

$list.Add_MouseDown({
    param($s, $e)
    if ($e.Button -ne "Left") { return }
    $fg = [WinClip]::GetForegroundWindow()
    if (-not [WinClip]::IsOurWindow($fg)) {
        $script:LastTargetHwnd = $fg
    }
})

$list.Add_Click({
    if ($list.SelectedItems.Count -eq 0) { return }
    $item = $list.SelectedItems[0]
    $pasted = Paste-ToTarget $item.Tag
    if (-not $pasted) {
        [System.Windows.Forms.Clipboard]::SetText($item.Tag)
        $script:lastClip = $item.Tag
    }
})

function Get-AppIcon {
    $exe = [System.Diagnostics.Process]::GetCurrentProcess().MainModule.FileName
    if ($exe -and (Test-Path $exe)) {
        $ico = [System.Drawing.Icon]::ExtractAssociatedIcon($exe)
        if ($ico) { return $ico }
    }
    $icoPath = Join-Path $PSScriptRoot "PinClipboard.ico"
    if (Test-Path $icoPath) { return New-Object System.Drawing.Icon $icoPath }
    return [System.Drawing.SystemIcons]::Application
}

$tray = New-Object System.Windows.Forms.NotifyIcon
$tray.Icon = Get-AppIcon
$tray.Text = U 0x56FA,0x5B9A,0x526A,0x5207,0x677F
$tray.Visible = $true

$menuShow = New-Object System.Windows.Forms.ToolStripMenuItem (U 0x663E,0x793A,0x9762,0x677F)
$menuPin  = New-Object System.Windows.Forms.ToolStripMenuItem (U 0x5207,0x6362,0x7F6E,0x9876)
$menuExit = New-Object System.Windows.Forms.ToolStripMenuItem (U 0x9000,0x51FA)
$menuShow.Add_Click({ Show-Panel })
$menuPin.Add_Click({ Toggle-Pin })
$menuExit.Add_Click({ Exit-App })
$trayMenu = New-Object System.Windows.Forms.ContextMenuStrip
$trayMenu.Items.AddRange(@($menuShow, $menuPin, (New-Object System.Windows.Forms.ToolStripSeparator), $menuExit))
$tray.ContextMenuStrip = $trayMenu
$tray.Add_DoubleClick({ Show-Panel })

$form.Controls.AddRange(@($list, $hint, $titleBar))

function Save-TargetWindow {
    $fg = [WinClip]::GetForegroundWindow()
    if (-not [WinClip]::IsOurWindow($fg)) {
        $script:LastTargetHwnd = $fg
    }
}

function Paste-ToTarget {
    param([string]$Text)
    [System.Windows.Forms.Clipboard]::SetText($Text)
    $script:lastClip = $Text
    $target = $script:LastTargetHwnd
    if ($target -eq [IntPtr]::Zero -or -not [WinClip]::IsWindow($target)) { return $false }
    if ([WinClip]::IsOurWindow($target)) { return $false }
    [WinClip]::ForceForeground($target) | Out-Null
    Start-Sleep -Milliseconds 80
    [WinClip]::SendCtrlV()
    return $true
}

function Get-Preview {
    param([string]$Text)
    $one = ($Text -replace '[\r\n]+', ' ').Trim()
    if ($one.Length -gt 80) { return $one.Substring(0, 77) + '...' }
    if (-not $one) { return (U 0x7A7A) }
    return $one
}

function Add-HistoryItem {
    param([string]$Text)
    $Text = $Text.Trim()
    if (-not $Text) { return }
    $now = Get-Date
    if ($Text -eq $script:LastText -and ($now - $script:LastAdded).TotalSeconds -lt 1) { return }
    $script:LastText = $Text
    $script:LastAdded = $now

    for ($i = 0; $i -lt $script:History.Count; $i++) {
        if ($script:History[$i] -eq $Text) {
            $script:History.RemoveAt($i)
            $script:HistoryTimes.RemoveAt($i)
            break
        }
    }
    $script:History.Insert(0, $Text)
    $script:HistoryTimes.Insert(0, $now)
    if ($script:History.Count -gt $MaxHistory) {
        $script:History.RemoveRange($MaxHistory, $script:History.Count - $MaxHistory)
        $script:HistoryTimes.RemoveRange($MaxHistory, $script:HistoryTimes.Count - $MaxHistory)
    }
    Update-List
}

function Update-List {
    $list.Items.Clear()
    for ($i = 0; $i -lt $script:History.Count; $i++) {
        $text = $script:History[$i]
        $time = $script:HistoryTimes[$i]
        $item = New-Object System.Windows.Forms.ListViewItem (Get-Preview $text)
        [void]$item.SubItems.Add($time.ToString('HH:mm'))
        $item.Tag = $text
        $item.ForeColor = $FG
        [void]$list.Items.Add($item)
    }
}

function Toggle-Pin {
    $script:Pinned = -not $script:Pinned
    $form.TopMost = $script:Pinned
    if ($script:Pinned) {
        $script:pinBtn.ForeColor = $PIN_ON
    } else {
        $script:pinBtn.ForeColor = $FG_DIM
    }
}

function Clear-History {
    $script:History.Clear()
    $script:HistoryTimes.Clear()
    Update-List
}

function Show-Panel {
    Save-TargetWindow
    $form.Show()
    $form.TopMost = $script:Pinned
    $form.BringToFront()
}

function Toggle-Panel {
    if ($form.Visible) { $form.Hide() } else { Show-Panel }
}

function Exit-App {
    [WinClip]::RemoveClipboardFormatListener($msgForm.Handle) | Out-Null
    [WinClip]::UnregisterHotKey($msgForm.Handle, [WinClip]::HOTKEY_ID) | Out-Null
    $tray.Visible = $false
    $tray.Dispose()
    $msgForm.Close()
    $form.Close()
    [System.Windows.Forms.Application]::Exit()
}

try {
    if ([System.Windows.Forms.Clipboard]::ContainsText()) {
        Add-HistoryItem ([System.Windows.Forms.Clipboard]::GetText())
    }
} catch {}

$poll = New-Object System.Windows.Forms.Timer
$poll.Interval = 300
$poll.Add_Tick({
    try {
        if ([System.Windows.Forms.Clipboard]::ContainsText()) {
            $t = [System.Windows.Forms.Clipboard]::GetText()
            if ($t -ne $script:lastClip) {
                $script:lastClip = $t
                Add-HistoryItem $t
            }
        }
    } catch {}
})
$poll.Start()

$targetTimer = New-Object System.Windows.Forms.Timer
$targetTimer.Interval = 150
$targetTimer.Add_Tick({ Save-TargetWindow })
$targetTimer.Start()

[HotkeyFilter]::OnHotkey = { Toggle-Panel }
[System.Windows.Forms.Application]::AddMessageFilter([HotkeyFilter]::new())

$form.Add_FormClosing({
    param($s, $e)
    $e.Cancel = $true
    $form.Hide()
})

$null = $msgForm.Show()
[System.Windows.Forms.Application]::Run($form)
