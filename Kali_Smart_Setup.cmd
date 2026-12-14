@echo off
setlocal
pushd "%~dp0" >nul 2>&1
chcp 65001 >nul 2>&1
set "KALI_SETUP_SELF=%~f0"
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -Command "$s=[IO.File]::ReadAllText($env:KALI_SETUP_SELF,[Text.Encoding]::UTF8); $m='#'+'===POWERSHELL==='; & ([scriptblock]::Create($s.Substring($s.IndexOf($m)+$m.Length)))"
set "RESULT=%ERRORLEVEL%"
popd >nul 2>&1
echo.
if not "%RESULT%"=="0" echo Setup exited with code %RESULT%. Review the diagnostics above.
if /i "%~1"=="--no-pause" exit /b %RESULT%
pause
exit /b %RESULT%
#===POWERSHELL===
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# ==============================================================================
#  Kali WSL2 Smart Setup & Win-KeX Auto-Repair
#  Author : @one_saksham_
#  GitHub : https://github.com/saksham-kumar1621
# ==============================================================================

$Distro      = 'kali-linux'
$AppDir      = Join-Path $env:LOCALAPPDATA 'Kali-WinKeX'
$LogFile     = Join-Path $AppDir 'KaliSmartSetup.log'
$LauncherPs1 = Join-Path $AppDir 'Launch-Kali-GUI.ps1'
$env:WSL_UTF8 = '1'

if (-not (Test-Path -LiteralPath $AppDir)) {
    New-Item -ItemType Directory -Path $AppDir -Force | Out-Null
}

# Resolve 64-bit wsl.exe even if invoked from a 32-bit process
$Wsl = Join-Path $env:WINDIR 'System32\wsl.exe'
if (Test-Path -LiteralPath (Join-Path $env:WINDIR 'Sysnative\wsl.exe')) {
    $Wsl = Join-Path $env:WINDIR 'Sysnative\wsl.exe'
}

# Enable UTF-8 + ANSI Virtual Terminal Sequences on Windows 10/11 consoles
$script:AnsiOk = $false
try {
    [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
    Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
public static class WinConsoleVT {
    [DllImport("kernel32.dll", SetLastError = true)]
    public static extern IntPtr GetStdHandle(int nStdHandle);
    [DllImport("kernel32.dll", SetLastError = true)]
    public static extern bool GetConsoleMode(IntPtr hConsoleHandle, out uint lpMode);
    [DllImport("kernel32.dll", SetLastError = true)]
    public static extern bool SetConsoleMode(IntPtr hConsoleHandle, uint dwMode);
    public static bool EnableVT() {
        IntPtr hOut = GetStdHandle(-11);
        if (hOut == IntPtr.Zero || hOut == new IntPtr(-1)) return false;
        uint mode;
        if (!GetConsoleMode(hOut, out mode)) return false;
        return SetConsoleMode(hOut, mode | 0x0004);
    }
}
"@ -ErrorAction SilentlyContinue
    $script:AnsiOk = [WinConsoleVT]::EnableVT()
}
catch {
    $script:AnsiOk = $false
}

$ESC = [char]27
function C {
    param([string]$Code, [string]$Text)
    if ($script:AnsiOk) { return "$ESC[${Code}m$Text$ESC[0m" }
    return $Text
}

function Write-LogLine {
    param([string]$Text)
    try {
        Add-Content -LiteralPath $LogFile -Value ('{0:s} {1}' -f (Get-Date), $Text) -Encoding UTF8
    }
    catch {}
}

function Say {
    param(
        [string]$Message,
        [ValidateSet('Info','Ok','Fix','Warn','Fail','Muted')]
        [string]$Kind = 'Info'
    )
    $tag = switch ($Kind) {
        'Info'  { C '96;1' '[INFO]' }
        'Ok'    { C '92;1' '[ OK ]' }
        'Fix'   { C '95;1' '[FIX ]' }
        'Warn'  { C '93;1' '[WARN]' }
        'Fail'  { C '91;1' '[FAIL]' }
        'Muted' { C '90'   '[ -- ]' }
    }
    $body = switch ($Kind) {
        'Fail'  { C '91' $Message }
        'Warn'  { C '93' $Message }
        'Ok'    { C '97' $Message }
        'Fix'   { C '95' $Message }
        'Muted' { C '90' $Message }
        default { C '37' $Message }
    }
    Write-Host "  $tag $body"
    Write-LogLine "[$Kind] $Message"
}

function Write-BoxRow {
    param([string]$BorderColor, [string]$PlainText, [string]$ColoredText = '')
    $width = 76
    $padLen = [math]::Max(0, $width - $PlainText.Length)
    $inner = if ($ColoredText) { $ColoredText + (' ' * $padLen) } else { $PlainText.PadRight($width) }
    Write-Host ("  " + (C $BorderColor '│') + $inner + (C $BorderColor '│'))
}

function Show-Banner {
    Clear-Host
    $rule = '─' * 76
    Write-Host ""
    Write-Host ("  " + (C '36;1' "╭$rule╮"))
    Write-BoxRow '36;1' '   KALI LINUX WSL2  •  SMART SETUP & WIN-KEX AUTO-REPAIR ENGINE' (C '97;1' '   KALI LINUX WSL2  •  SMART SETUP & WIN-KEX AUTO-REPAIR ENGINE')
    Write-BoxRow '36;1' '   Universal Windows 10/11 Installer  •  Zero-Guessing Self-Healing' (C '96' '   Universal Windows 10/11 Installer  •  Zero-Guessing Self-Healing')
    Write-Host ("  " + (C '36;1' "├$rule┤"))
    $authPlain = '   Author : @one_saksham_  |  GitHub : https://github.com/saksham-kumar1621'
    $authColor = (C '90' '   Author : ') + (C '93;1' '@one_saksham_') + (C '90' '  |  GitHub : ') + (C '94' 'https://github.com/saksham-kumar1621')
    Write-BoxRow '36;1' $authPlain $authColor
    Write-Host ("  " + (C '36;1' "╰$rule╯"))
    Write-Host ""
    Write-LogLine '=== Kali Smart Setup Started ==='
}

function Show-Step {
    param([int]$Step, [int]$Total, [string]$Title)
    $filled = [math]::Round(($Step / $Total) * 24)
    $empty  = 24 - $filled
    $bar    = (C '96;1' ('█' * $filled)) + (C '90' ('░' * $empty))
    $pct    = [math]::Round(($Step / $Total) * 100)
    Write-Host ""
    Write-Host ("  " + (C '94;1' "[$Step/$Total]") + " $bar " + (C '90' "$pct%") + "  " + (C '97;1' $Title))
    Write-Host ("  " + (C '90' ('─' * 74)))
    Write-LogLine "STEP $Step/$Total : $Title"
}

function Invoke-WslCapture {
    param([string[]]$Arguments)
    $prev = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $lines = & $Wsl @Arguments 2>&1
        $code  = $LASTEXITCODE
        $text  = (($lines | ForEach-Object { if ($null -ne $_) { $_.ToString() } }) -join "`n") -replace "`0", ''
        return [pscustomobject]@{ Code = $code; Text = $text.Trim() }
    }
    finally {
        $ErrorActionPreference = $prev
    }
}

function Invoke-WslInteractive {
    param([string[]]$Arguments)
    $prev = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        # Direct invocation in PowerShell properly quotes arguments with spaces
        # (unlike Start-Process -ArgumentList in Windows PowerShell 5.1) and keeps TTY interactive.
        & $Wsl @Arguments
        return $LASTEXITCODE
    }
    finally {
        $ErrorActionPreference = $prev
    }
}

function Assert-WslInteractive {
    param([string[]]$Arguments, [string]$ErrorMessage)
    $rc = Invoke-WslInteractive -Arguments $Arguments
    if ($rc -ne 0) { throw "$ErrorMessage (exit code: $rc)" }
}

function Get-KaliRegistration {
    $key = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Lxss'
    if (Test-Path -LiteralPath $key) {
        return Get-ChildItem -LiteralPath $key |
            ForEach-Object { Get-ItemProperty -LiteralPath $_.PSPath } |
            Where-Object { $_.DistributionName -eq $Distro } |
            Select-Object -First 1
    }
    return $null
}

function Get-VhdPath {
    param($Reg)
    if (($null -eq $Reg) -or (-not $Reg.BasePath) -or ($Reg.Version -ne 2)) { return $null }
    $base = [Environment]::ExpandEnvironmentVariables([string]$Reg.BasePath)
    if (($base.StartsWith('\\?\')) -and ($base.Substring(4) -match '^[A-Za-z]:\\')) {
        $base = $base.Substring(4)
    }
    $vhd = if ($Reg.VhdFileName) { [string]$Reg.VhdFileName } else { 'ext4.vhdx' }
    if ([IO.Path]::IsPathRooted($vhd)) { return $vhd }
    return (Join-Path $base $vhd)
}

function Assert-DiskSpace {
    param([string]$Path, [int]$RecommendedGB = 14)
    try {
        $clean = $Path
        if (($clean.StartsWith('\\?\')) -and ($clean.Substring(4) -match '^[A-Za-z]:\\')) {
            $clean = $clean.Substring(4)
        }
        $root = [IO.Path]::GetPathRoot($clean)
        $disk = New-Object System.IO.DriveInfo -ArgumentList $root
        $gb   = [math]::Floor($disk.AvailableFreeSpace / 1GB)
        Say "Free disk space on $root : $gb GB" 'Info'
        if ($gb -lt 6) {
            throw "Only $gb GB free on $root. At least 6 GB (14 GB recommended) is required for Kali + XFCE."
        }
        if ($gb -lt $RecommendedGB) {
            Say "Recommended free space is $RecommendedGB GB for Kali + XFCE." 'Warn'
            $ans = Read-Host '  Type YES to continue anyway'
            if ($ans -cne 'YES') { throw 'Cancelled to protect disk space.' }
        }
    }
    catch [System.UnauthorizedAccessException] {
        Say 'Could not query drive space; continuing carefully.' 'Warn'
    }
}

function Enable-WindowsWslEngine {
    param([int]$Build)
    Say 'WSL2 engine components need to be enabled (UAC elevation required).' 'Warn'
    if (-not (Test-Path -LiteralPath $Wsl)) {
        throw 'wsl.exe was not found. Please update Windows 10/11 first.'
    }
    if ($Build -ge 19044) {
        $p = Start-Process -FilePath $Wsl -ArgumentList '--install --no-distribution' -Verb RunAs -Wait -PassThru
        if ($p.ExitCode -notin @(0, 3010, 1641)) {
            Say "wsl --install returned $($p.ExitCode); trying DISM feature enablement..." 'Warn'
        }
        else {
            Say 'WSL components configured. Restart Windows if prompted, then re-run this file.' 'Ok'
            return
        }
    }
    # Legacy Windows 10 (19041-19043) or fallback DISM path
    $dismCmd = 'dism.exe /online /enable-feature /featurename:Microsoft-Windows-Subsystem-Linux /all /norestart && dism.exe /online /enable-feature /featurename:VirtualMachinePlatform /all /norestart'
    $dp = Start-Process -FilePath 'cmd.exe' -ArgumentList "/c $dismCmd" -Verb RunAs -Wait -PassThru
    if ($dp.ExitCode -notin @(0, 3010)) {
        throw "Failed to enable Windows WSL / VirtualMachinePlatform features (code $($dp.ExitCode))."
    }
    Say 'Windows features enabled. Please REBOOT Windows, then run this setup again.' 'Warn'
}

function Test-WslEngineUsable {
    $st = Invoke-WslCapture -Arguments @('--status')
    if ($st.Code -eq 0) { return $true }
    # Note: Windows 11 Store WSL can exit 1 with "WSL1 is not supported..." even while WSL2 works fine
    if ($st.Text -match 'Default Version\s*:\s*2') { return $true }
    $lv = Invoke-WslCapture -Arguments @('--list', '--verbose')
    if ($lv.Code -eq 0) { return $true }
    return $false
}

function Deploy-IntelligentLauncher {
    param([string]$DistroName, [string]$UserName)

    $launcherTemplate = @'
param(
    [switch]$FullScreen,
    [switch]$NoPause,
    [int]$WatchViewerPid = 0
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$DistroName = "__DISTRO__"
$LinuxUser  = "__USER__"
$VncPort    = 5901
$env:WSL_UTF8 = "1"
$WslExe = Join-Path $env:WINDIR "System32\wsl.exe"
if (Test-Path -LiteralPath (Join-Path $env:WINDIR "Sysnative\wsl.exe")) {
    $WslExe = Join-Path $env:WINDIR "Sysnative\wsl.exe"
}

Add-Type @"
using System;
using System.Runtime.InteropServices;
public static class Win32WindowHelper {
    [DllImport("user32.dll")]
    public static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);
    [DllImport("user32.dll")]
    public static extern bool SetForegroundWindow(IntPtr hWnd);

    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    public struct STARTUPINFO {
        public int cb;
        public string lpReserved;
        public string lpDesktop;
        public string lpTitle;
        public int dwX, dwY, dwXSize, dwYSize;
        public int dwXCountChars, dwYCountChars, dwFillAttribute, dwFlags;
        public short wShowWindow, cbReserved2;
        public IntPtr lpReserved2, hStdInput, hStdOutput, hStdError;
    }
    [StructLayout(LayoutKind.Sequential)]
    public struct PROCESS_INFORMATION {
        public IntPtr hProcess;
        public IntPtr hThread;
        public int dwProcessId;
        public int dwThreadId;
    }
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    private static extern bool CreateProcessW(
        string lpApplicationName, System.Text.StringBuilder lpCommandLine,
        IntPtr lpProcessAttributes, IntPtr lpThreadAttributes,
        bool bInheritHandles, uint dwCreationFlags,
        IntPtr lpEnvironment, string lpCurrentDirectory,
        ref STARTUPINFO lpStartupInfo, out PROCESS_INFORMATION lpProcessInformation);
    [DllImport("kernel32.dll", SetLastError = true)]
    private static extern bool CloseHandle(IntPtr hObject);

    public static int StartDetached(string exePath, string args, string workDir, bool hideWindow) {
        STARTUPINFO si = new STARTUPINFO();
        si.cb = Marshal.SizeOf(typeof(STARTUPINFO));
        if (hideWindow) {
            si.dwFlags = 0x00000001; // STARTF_USESHOWWINDOW
            si.wShowWindow = 0;      // SW_HIDE
        }
        PROCESS_INFORMATION pi;
        System.Text.StringBuilder cmdLine = new System.Text.StringBuilder("\"" + exePath + "\" " + args);
        uint flags = hideWindow ? 0x08000000u : 0x00000010u; // CREATE_NO_WINDOW or CREATE_NEW_CONSOLE
        if (!CreateProcessW(exePath, cmdLine, IntPtr.Zero, IntPtr.Zero, false, flags, IntPtr.Zero, workDir, ref si, out pi)) {
            throw new System.ComponentModel.Win32Exception(Marshal.GetLastWin32Error());
        }
        CloseHandle(pi.hThread);
        CloseHandle(pi.hProcess);
        return pi.dwProcessId;
    }
}
"@

function Test-LoopbackPort {
    param([int]$Port)
    foreach ($addr in @("127.0.0.1", "::1")) {
        $client = $null
        try {
            $family = if ($addr -eq "::1") { [System.Net.Sockets.AddressFamily]::InterNetworkV6 } else { [System.Net.Sockets.AddressFamily]::InterNetwork }
            $client = New-Object System.Net.Sockets.TcpClient($family)
            $async  = $client.BeginConnect($addr, $Port, $null, $null)
            if ($async.AsyncWaitHandle.WaitOne(400, $false)) {
                $client.EndConnect($async)
                return $true
            }
        }
        catch {}
        finally {
            if ($null -ne $client) { $client.Dispose() }
        }
    }
    return $false
}

function Invoke-WslKeepAliveWatcher {
    param([int]$TargetPid)
    $keepAlive = $null
    try {
        $psi = New-Object System.Diagnostics.ProcessStartInfo
        $psi.FileName = $WslExe
        $psi.Arguments = "-d $DistroName -u $LinuxUser -- bash -c `"exec sleep infinity`""
        $psi.UseShellExecute = $false
        $psi.CreateNoWindow = $true
        $keepAlive = [System.Diagnostics.Process]::Start($psi)

        while ($true) {
            $viewer = Get-Process -Id $TargetPid -ErrorAction SilentlyContinue
            if ($null -eq $viewer) { break }
            Start-Sleep -Seconds 2
        }
    }
    finally {
        if (($null -ne $keepAlive) -and (-not $keepAlive.HasExited)) {
            try { $keepAlive.Kill() } catch {}
        }
    }
}

if ($WatchViewerPid -gt 0) {
    Invoke-WslKeepAliveWatcher -TargetPid $WatchViewerPid
    exit 0
}

try {
    Write-Host "[INFO] Checking Kali Linux WSL2 and Win-KeX state..."

    # 1. Reuse existing active viewer window without duplicating sessions
    $existingViewers = @(Get-Process -Name "win-kex-win-x64" -ErrorAction SilentlyContinue)
    $portReady = Test-LoopbackPort -Port $VncPort

    if (($existingViewers.Count -gt 0) -and $portReady) {
        Write-Host "[OK] Win-KeX GUI session is already active. Focusing existing window..."
        foreach ($proc in $existingViewers) {
            if ($proc.MainWindowHandle -ne [IntPtr]::Zero) {
                [Win32WindowHelper]::ShowWindow($proc.MainWindowHandle, 9) | Out-Null
                [Win32WindowHelper]::SetForegroundWindow($proc.MainWindowHandle) | Out-Null
                break
            }
        }
        Start-Sleep -Milliseconds 600
        exit 0
    }

    if (($existingViewers.Count -gt 0) -and (-not $portReady)) {
        Write-Host "[WARN] Cleaning up disconnected Win-KeX viewer..."
        foreach ($proc in $existingViewers) {
            Stop-Process -Id $proc.Id -Force -ErrorAction SilentlyContinue
        }
    }

    # 2. Resolve Linux user home and verify VNC password exists (also boots WSL if stopped)
    $linuxHome = (& $WslExe -d $DistroName -u $LinuxUser -- bash -c 'printf "%s" "$HOME"' 2>$null).Trim()
    if (-not $linuxHome) { $linuxHome = "/home/$LinuxUser" }
    $winHomeRel = $linuxHome.TrimStart('/').Replace('/', '\')

    $WslShare = "\\wsl.localhost\$DistroName"
    if (-not (Test-Path -LiteralPath "$WslShare\usr\bin\env")) {
        if (Test-Path -LiteralPath "\\wsl$\$DistroName\usr\bin\env") {
            $WslShare = "\\wsl$\$DistroName"
        }
    }
    $ViewerExe  = "$WslShare\usr\lib\win-kex\TigerVNC\win-kex-win-x64"
    $PasswdFile = "$WslShare\$winHomeRel\.config\tigervnc\passwd"

    & $WslExe -d $DistroName -u $LinuxUser -- bash -c 'test -s "$HOME/.config/tigervnc/passwd"' | Out-Null
    if ($LASTEXITCODE -ne 0) {
        Write-Host "[WARN] VNC password not configured yet. Launching password setup..."
        Write-Host "[INFO] Enter a password twice, then press 'n' for view-only password."
        & $WslExe -d $DistroName -u $LinuxUser -- kex --win --passwd
        if ($LASTEXITCODE -ne 0) { throw "Failed to configure Win-KeX VNC password." }
    }

    # 3. Check or start Win-KeX server cleanly (scoped to current Linux user)
    $serverAlive = $false
    & $WslExe -d $DistroName -u $LinuxUser -- bash -c 'pgrep -u "$USER" -x Xtigervnc >/dev/null 2>&1 && pgrep -u "$USER" -x xfce4-session >/dev/null 2>&1'
    if (($LASTEXITCODE -eq 0) -and (Test-LoopbackPort -Port $VncPort)) {
        $serverAlive = $true
        Write-Host "[OK] Reusing healthy Win-KeX server on :1 (port $VncPort)."
    }

    if (-not $serverAlive) {
        # Guard against another Linux account (e.g. root) holding display :1
        & $WslExe -d $DistroName -u $LinuxUser -- bash -c 'pgrep -x Xtigervnc >/dev/null 2>&1' | Out-Null
        if (($LASTEXITCODE -eq 0) -and (Test-LoopbackPort -Port $VncPort)) {
            & $WslExe -d $DistroName -u $LinuxUser -- bash -c 'pgrep -u "$USER" -x Xtigervnc >/dev/null 2>&1' | Out-Null
            if ($LASTEXITCODE -ne 0) {
                throw "Another Linux user (likely root) is already running Xtigervnc on port $VncPort. Run 'sudo kex --win --stop' inside Kali first."
            }
        }

        Write-Host "[...] Cleaning stale locks and starting Win-KeX server..."
        $prepCmd = 'tigervncserver -list -cleanstale >/dev/null 2>&1 || true; if ! pgrep -x Xtigervnc >/dev/null 2>&1; then rm -f /tmp/.X1-lock /tmp/.X11-unix/X1 2>/dev/null || true; fi'
        & $WslExe -d $DistroName -u $LinuxUser -- bash -c $prepCmd | Out-Null
        $startOut = & $WslExe -d $DistroName -u $LinuxUser -- kex --win --start 2>&1
        if ($LASTEXITCODE -ne 0) {
            Write-Host "[WARN] kex --win --start reported exit code $LASTEXITCODE"
            $startOut | ForEach-Object { Write-Host $_ }
        }

        $deadline = (Get-Date).AddSeconds(25)
        $ready = $false
        while ((Get-Date) -lt $deadline) {
            if (Test-LoopbackPort -Port $VncPort) {
                & $WslExe -d $DistroName -u $LinuxUser -- bash -c 'pgrep -u "$USER" -x Xtigervnc >/dev/null 2>&1 && pgrep -u "$USER" -x xfce4-session >/dev/null 2>&1' | Out-Null
                if ($LASTEXITCODE -eq 0) {
                    $ready = $true
                    break
                }
            }
            Start-Sleep -Milliseconds 500
        }

        if (-not $ready) {
            Write-Host "[!] Win-KeX server failed to become ready on localhost:$VncPort."
            & $WslExe -d $DistroName -u $LinuxUser -- bash -c 'if pgrep -u "$USER" -x Xtigervnc >/dev/null 2>&1; then echo "[INFO] Xtigervnc is running inside WSL, but localhost:5901 was unreachable. Check ~/.wslconfig for localhostForwarding=false."; fi; tail -n 30 "$HOME/.config/tigervnc/"*.log 2>/dev/null || true'
            throw "Win-KeX server did not start cleanly."
        }
        Write-Host "[OK] Win-KeX server ready on localhost:$VncPort."
    }

    if (-not (Test-Path -LiteralPath $ViewerExe)) { throw "Win-KeX viewer not found: $ViewerExe" }
    if (-not (Test-Path -LiteralPath $PasswdFile)) { throw "VNC password file not found: $PasswdFile" }

    $modeFlag   = if ($FullScreen) { "FullScreen=1" } else { "FullScreen=0 Maximize=1" }
    $viewerArgs = "-SecurityTypes VeNCrypt,TLSVnc -ReconnectOnError 1 -passwd `"$PasswdFile`" $modeFlag localhost:1"

    $viewerPid = [Win32WindowHelper]::StartDetached($ViewerExe, $viewerArgs, $env:TEMP, $false)

    $scriptPath = ''
    if (($null -ne $MyInvocation.MyCommand) -and ($MyInvocation.MyCommand.PSObject.Properties.Match('Path').Count -gt 0)) {
        $scriptPath = [string]$MyInvocation.MyCommand.Path
    }
    if (-not $scriptPath) { $scriptPath = Join-Path $env:LOCALAPPDATA "Kali-WinKeX\Launch-Kali-GUI.ps1" }
    $safeScriptPath = $scriptPath.Replace("'", "''")
    $watcherArgs = "-NoProfile -ExecutionPolicy Bypass -Command `"& ([scriptblock]::Create([IO.File]::ReadAllText('$safeScriptPath',[Text.Encoding]::UTF8))) -WatchViewerPid $viewerPid`""
    [Win32WindowHelper]::StartDetached((Join-Path $env:WINDIR "System32\WindowsPowerShell\v1.0\powershell.exe"), $watcherArgs, $env:TEMP, $true) | Out-Null

    Write-Host "[OK] Kali Linux GUI launched (PID: $viewerPid)."
    Start-Sleep -Seconds 1
    exit 0
}
catch {
    Write-Host "[!] Error: $_" -ForegroundColor Red
    if ((-not $NoPause) -and (-not [Console]::IsInputRedirected)) {
        Read-Host "Press Enter to exit"
    }
    exit 1
}
'@

    $launcherBody = $launcherTemplate.Replace('__DISTRO__', $DistroName).Replace('__USER__', $UserName)
    Set-Content -LiteralPath $LauncherPs1 -Value $launcherBody -Encoding UTF8
    Say "Intelligent launcher installed: $LauncherPs1" 'Ok'

    $desktop = [Environment]::GetFolderPath('Desktop')
    if (-not (Test-Path -LiteralPath $desktop)) {
        $desktop = [Environment]::GetFolderPath('DesktopDirectory')
    }
    if (-not (Test-Path -LiteralPath $desktop)) {
        Say 'Could not locate Windows Desktop folder; skipping shortcut.' 'Warn'
        return
    }

    $lnkPath = Join-Path $desktop 'Kali Linux GUI.lnk'
    $safeLauncherPs1 = $LauncherPs1.Replace("'", "''")
    $ws = New-Object -ComObject WScript.Shell
    $sc = $ws.CreateShortcut($lnkPath)
    $sc.TargetPath       = Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe'
    $sc.Arguments        = "-NoLogo -NoProfile -Command `"& ([scriptblock]::Create([IO.File]::ReadAllText('$safeLauncherPs1',[Text.Encoding]::UTF8)))`""
    $sc.WorkingDirectory = $AppDir
    $wslIcon = if (Test-Path -LiteralPath 'C:\Program Files\WSL\wsl.exe') { 'C:\Program Files\WSL\wsl.exe' } else { $Wsl }
    $sc.IconLocation     = "$wslIcon,0"
    $sc.Description      = 'Smart Kali Linux Win-KeX XFCE Desktop Launcher (@one_saksham_)'
    $sc.Save()
    Say "Desktop shortcut ready: $lnkPath" 'Ok'
}

# ==============================================================================
#  MAIN EXECUTION
# ==============================================================================
try {
    $Host.UI.RawUI.WindowTitle = 'Kali Linux Smart Setup | @one_saksham_'
    Show-Banner

    $osBuild = [Environment]::OSVersion.Version.Build
    $osName  = if ($osBuild -ge 22000) { "Windows 11 (Build $osBuild)" } else { "Windows 10 (Build $osBuild)" }
    Say "Detected OS: $osName" 'Info'
    if ($osBuild -lt 19041) {
        throw 'Windows 10 build 19041 or later (or Windows 11) is required for WSL 2.'
    }

    # --- STEP 1: Virtualization & WSL2 Preflight ---
    Show-Step -Step 1 -Total 8 -Title 'Checking Hardware Virtualization & WSL2 Engine'
    try {
        $cs  = Get-CimInstance -ClassName Win32_ComputerSystem -ErrorAction SilentlyContinue
        $cpu = Get-CimInstance -ClassName Win32_Processor -ErrorAction SilentlyContinue | Select-Object -First 1
        if (($null -ne $cs) -and (-not $cs.HypervisorPresent) -and ($null -ne $cpu) -and ($cpu.VirtualizationFirmwareEnabled -eq $false)) {
            Say 'Hardware virtualization (VT-x / AMD-V / SVM) appears disabled in BIOS/UEFI.' 'Warn'
            Say 'Enable virtualization in BIOS/UEFI if WSL2 fails to boot.' 'Warn'
        }
        else {
            Say 'Virtualization / Hypervisor check passed.' 'Ok'
        }
    }
    catch {
        Say 'Skipped CIM virtualization probe; continuing with WSL check.' 'Muted'
    }

    $reg = Get-KaliRegistration
    if ((-not (Test-WslEngineUsable)) -and ($null -eq $reg)) {
        Enable-WindowsWslEngine -Build $osBuild
        exit 0
    }
    Say 'WSL2 engine is operational.' 'Ok'

    # --- STEP 2: Kali Distribution Verification / Installation ---
    Show-Step -Step 2 -Total 8 -Title 'Inspecting or Installing Kali Linux (WSL2)'
    $freshInstall = $false
    if ($null -ne $reg) {
        $probe = Invoke-WslCapture -Arguments @('-d', $Distro, '-u', 'root', '--', '/bin/true')
        if ($probe.Code -ne 0) {
            Say $probe.Text 'Warn'
            $disk = Get-VhdPath -Reg $reg
            if (($null -ne $disk) -and ($probe.Text -match 'ERROR_PATH_NOT_FOUND|cannot find the path specified|ERROR_FILE_NOT_FOUND') -and (-not (Test-Path -LiteralPath $disk))) {
                Say "Registered VHDX is unavailable: $disk" 'Warn'
                Say 'No automatic deletion will occur. Locate the VHDX or type REINSTALL to reset.' 'Warn'
                $confirm = Read-Host '  Type REINSTALL to discard broken registration and reinstall (anything else cancels)'
                if ($confirm -cne 'REINSTALL') { throw 'Cancelled. Existing Kali registration preserved.' }
                Assert-DiskSpace -Path $env:LOCALAPPDATA
                Assert-WslInteractive -Arguments @('--unregister', $Distro) 'Failed to unregister broken Kali distribution.'
                $reg = $null
            }
            else {
                throw 'Kali distribution exists but failed to start. Run "wsl --update" as Administrator, reboot, and retry.'
            }
        }
        else {
            Say "Existing '$Distro' distribution is healthy. Preserving your data." 'Ok'
        }
    }

    if ($null -eq $reg) {
        $list = Invoke-WslCapture -Arguments @('--list', '--quiet')
        $existingNames = @($list.Text -split '\r?\n' | ForEach-Object { $_.Trim() } | Where-Object { $_ })
        if ($existingNames -contains $Distro) {
            throw "Kali appears in 'wsl --list' without readable registry metadata. Inspect manually before continuing."
        }
        Assert-DiskSpace -Path $env:LOCALAPPDATA
        Say "Installing '$Distro' from official Microsoft/Kali WSL feed..." 'Info'
        $wslHelp = (Invoke-WslCapture -Arguments @('--help')).Text
        $installArgs = @('--install', '-d', $Distro)
        if ($wslHelp -match '--web-download') { $installArgs += '--web-download' }
        if ($wslHelp -match '--no-launch') { $installArgs += '--no-launch' }

        $rc = Invoke-WslInteractive -Arguments $installArgs
        if ($rc -ne 0) {
            if (Get-KaliRegistration) { throw 'Kali partially registered. Re-run setup to inspect.' }
            Say 'Initial install attempt failed; trying elevated "wsl --update" + fallback install...' 'Warn'
            Start-Process -FilePath $Wsl -ArgumentList '--update' -Verb RunAs -Wait -PassThru | Out-Null
            $fallbackArgs = @('--install', '-d', $Distro)
            if ($wslHelp -match '--no-launch') { $fallbackArgs += '--no-launch' }
            Assert-WslInteractive -Arguments $fallbackArgs 'Kali installation failed. Reboot if Windows requested a restart and re-run.'
        }
        $freshInstall = $true
        $reg = Get-KaliRegistration
        if ($null -eq $reg) { throw 'Kali is not registered yet. Reboot Windows if requested and re-run.' }
    }

    if ($reg.Version -ne 2) {
        Assert-DiskSpace -Path $env:LOCALAPPDATA
        Say 'Converting Kali Linux from WSL1 to WSL2...' 'Fix'
        $convRc = Invoke-WslInteractive -Arguments @('--set-version', $Distro, '2')
        if ($convRc -ne 0) {
            Say 'WSL2 conversion failed; attempting elevated "wsl --update" for WSL2 kernel...' 'Warn'
            $upd = Start-Process -FilePath $Wsl -ArgumentList '--update' -Verb RunAs -Wait -PassThru
            if ($upd.ExitCode -eq 0) {
                Assert-WslInteractive -Arguments @('--set-version', $Distro, '2') 'WSL2 conversion failed even after wsl --update.'
            }
            else {
                throw "WSL2 conversion failed (exit code: $convRc). Ensure VirtualMachinePlatform and BIOS virtualization are enabled."
            }
        }
        $reg = Get-KaliRegistration
        if (($null -eq $reg) -or ($reg.Version -ne 2)) { throw 'Could not confirm WSL2 conversion.' }
        Say 'Converted Kali Linux to WSL2.' 'Ok'
    }

    if ($freshInstall) {
        $probeUser = Invoke-WslCapture -Arguments @('-d', $Distro, '--', 'id', '-un')
        $curUser = if ($probeUser.Code -eq 0) { ($probeUser.Text -split '\r?\n' | Select-Object -Last 1).Trim() } else { '' }
        if ((-not $curUser) -or ($curUser -eq 'root')) {
            Say 'Complete first-time Kali username/password setup in the prompt below.' 'Info'
            Say 'When the Kali prompt appears, type "exit" to continue automated GUI setup.' 'Warn'
            Assert-WslInteractive -Arguments @('-d', $Distro) 'First launch of Kali failed.'
        }
    }

    # --- STEP 3: User & Sudo Privileges ---
    Show-Step -Step 3 -Total 8 -Title 'Verifying Linux User, Sudo & Root Access'
    Assert-WslInteractive -Arguments @('-d', $Distro, '-u', 'root', '--', '/bin/true') 'Cannot start Kali as root.'
    $idRes = Invoke-WslCapture -Arguments @('-d', $Distro, '--', 'id', '-un')
    if ($idRes.Code -ne 0) { throw 'Failed to determine default Linux user.' }
    $user = ($idRes.Text -split '\r?\n' | Select-Object -Last 1).Trim()

    if ($user -eq 'root') {
        Say 'Default Linux user is root. Creating/selecting a standard sudo user for GUI desktop.' 'Warn'
        $user = Read-Host '  Enter Linux username (default: kali)'
        if (-not $user) { $user = 'kali' }
        if (($user -cnotmatch '^[a-z_][a-z0-9_-]{0,30}$') -or ($user -eq 'root')) {
            throw "Invalid Linux username: $user"
        }
        $uidCheck = Invoke-WslCapture -Arguments @('-d', $Distro, '-u', 'root', '--', 'id', '-u', $user)
        if ($uidCheck.Code -ne 0) {
            Assert-WslInteractive -Arguments @('-d', $Distro, '-u', 'root', '--', 'adduser', $user) 'User creation failed.'
            Assert-WslInteractive -Arguments @('-d', $Distro, '-u', 'root', '--', 'usermod', '-aG', 'sudo', $user) 'Failed to add user to sudo group.'
        }
        else {
            $uidNum = 0
            if ((-not [int]::TryParse($uidCheck.Text.Trim(), [ref]$uidNum)) -or ($uidNum -lt 1000) -or ($uidNum -eq 65534)) {
                throw 'Selected account is a system account, not a normal user.'
            }
        }
        $setDef = Invoke-WslCapture -Arguments @('--manage', $Distro, '--set-default-user', $user)
        if ($setDef.Code -ne 0) {
            Say 'Could not update default WSL user automatically; launcher will specify user explicitly.' 'Warn'
        }
    }

    # Ensure user belongs to sudo group
    Invoke-WslCapture -Arguments @('-d', $Distro, '-u', 'root', '--', 'usermod', '-aG', 'sudo', $user) | Out-Null
    Say "Desktop user verified: $user (sudo-enabled)" 'Ok'

    # --- STEP 4: Win-KeX + XFCE Desktop Packages ---
    Show-Step -Step 4 -Total 8 -Title 'Checking & Installing Win-KeX + Kali XFCE Desktop'
    $pkgCheckCmd = 'dpkg -s kali-win-kex >/dev/null 2>&1 && dpkg -s kali-desktop-xfce >/dev/null 2>&1 && command -v kex >/dev/null 2>&1 && command -v startxfce4 >/dev/null 2>&1 && command -v tigervncserver >/dev/null 2>&1'
    $pkgState = Invoke-WslCapture -Arguments @('-d', $Distro, '-u', 'root', '--', 'bash', '-c', $pkgCheckCmd)

    if ($pkgState.Code -ne 0) {
        $basePath = if (($null -ne $reg) -and ($reg.BasePath)) { [string]$reg.BasePath } else { $env:LOCALAPPDATA }
        Assert-DiskSpace -Path $basePath
        Say 'Missing GUI/XFCE/VNC components detected. Repairing APT & installing kali-win-kex + kali-desktop-xfce...' 'Fix'
        Say 'This installs ~900 packages (XFCE desktop + Win-KeX) and can take 3-10 minutes.' 'Info'

        # Recover any interrupted dpkg/apt state first
        Invoke-WslInteractive -Arguments @('-d', $Distro, '-u', 'root', '--', 'bash', '-c', 'DEBIAN_FRONTEND=noninteractive dpkg --configure -a || true') | Out-Null

        $dnsCheck = Invoke-WslCapture -Arguments @('-d', $Distro, '-u', 'root', '--', 'getent', 'hosts', 'http.kali.org')
        if ($dnsCheck.Code -ne 0) {
            Say 'DNS lookup for http.kali.org failed inside WSL2; checking IP reachability & applying fallback DNS if needed...' 'Warn'
            $dnsFixCmd = 'if timeout 3 bash -c "echo >/dev/tcp/1.1.1.1/53" 2>/dev/null; then cp -n /etc/resolv.conf /etc/resolv.conf.kex.bak 2>/dev/null || true; rm -f /etc/resolv.conf; printf "nameserver 1.1.1.1\nnameserver 8.8.8.8\n" > /etc/resolv.conf; fi'
            Invoke-WslCapture -Arguments @('-d', $Distro, '-u', 'root', '--', 'bash', '-c', $dnsFixCmd) | Out-Null
        }

        Assert-WslInteractive -Arguments @('-d', $Distro, '-u', 'root', '--', 'apt-get', '-o', 'Acquire::Retries=3', 'update') 'APT update failed. Check internet/DNS and retry.'
        $installRc = Invoke-WslInteractive -Arguments @('-d', $Distro, '-u', 'root', '--', 'bash', '-c', 'DEBIAN_FRONTEND=noninteractive apt-get -o Acquire::Retries=3 install -y kali-win-kex kali-desktop-xfce dbus-x11')
        if ($installRc -ne 0) {
            Say 'APT reported an issue; running broken-dependency recovery...' 'Warn'
            Assert-WslInteractive -Arguments @('-d', $Distro, '-u', 'root', '--', 'bash', '-c', 'DEBIAN_FRONTEND=noninteractive dpkg --configure -a && DEBIAN_FRONTEND=noninteractive apt-get -f install -y && DEBIAN_FRONTEND=noninteractive apt-get install -y kali-win-kex kali-desktop-xfce dbus-x11') 'Failed to install kali-win-kex and kali-desktop-xfce.'
        }
        Say 'Win-KeX + Kali XFCE desktop packages installed.' 'Ok'
    }
    else {
        Say 'kali-win-kex, kali-desktop-xfce, and TigerVNC are already installed.' 'Ok'
    }

    # --- STEP 5: Autonomous Self-Healing Patches ---
    Show-Step -Step 5 -Total 8 -Title 'Applying Win-KeX, TigerVNC 1.16+, WSLg & Qt X11 Self-Healing Patches'
    $repairPy = @'
import os, re, shutil, subprocess

def backup_once(path, suffix=".orig"):
    bak = path + suffix
    if os.path.exists(path) and not os.path.exists(bak):
        shutil.copy2(path, bak)

# 1. Helper for passwordless /tmp/.X11-unix rw remount (fixes WSLg read-only tmpfs hang)
helper = "/usr/local/sbin/kex-x11-rw"
helper_code = """#!/usr/bin/env bash
set -euo pipefail
if mountpoint -q /tmp/.X11-unix 2>/dev/null; then
    mount -o remount,rw /tmp/.X11-unix
fi
if [ -d /tmp/.X11-unix ] && [ ! -L /tmp/.X11-unix ]; then
    chmod 1777 /tmp/.X11-unix
fi
"""
with open(helper, "w", encoding="utf-8", newline="\n") as f:
    f.write(helper_code)
os.chmod(helper, 0o755)
os.chown(helper, 0, 0)

sudoers_file = "/etc/sudoers.d/kali-win-kex-x11"
with open(sudoers_file, "w", encoding="utf-8", newline="\n") as f:
    f.write("%sudo ALL=NOPASSWD: /usr/local/sbin/kex-x11-rw\n")
os.chmod(sudoers_file, 0o440)
os.chown(sudoers_file, 0, 0)
subprocess.run(["visudo", "-cf", sudoers_file], check=True)

# 2. Patch /usr/bin/kex safely (idempotent)
kex_path = "/usr/bin/kex"
backup_once(kex_path, ".orig")
with open(kex_path, "r", encoding="utf-8") as f:
    kex = f.read()

# 2a. Fix TigerVNC 1.16+ rejection of VeNCrypt token in -SecurityTypes
kex = kex.replace("-SecurityTypes=VeNCrypt,TLSVnc", "-SecurityTypes=TLSVnc")

# 2b. Fix route.exe command not found under sudo / stripped PATH
old_hostip = "HOSTIP=$(route.exe print | grep -a 0.0.0.0 | head -1 | awk '{print $4}')"
new_hostip = (
    "if command -v route.exe >/dev/null 2>&1; then\n"
    "    HOSTIP=$(route.exe print | grep -a 0.0.0.0 | head -1 | awk '{print $4}')\n"
    "elif [ -x /mnt/c/Windows/System32/route.exe ]; then\n"
    "    HOSTIP=$(/mnt/c/Windows/System32/route.exe print | grep -a 0.0.0.0 | head -1 | awk '{print $4}')\n"
    "fi\n"
    "if [ -z \"${HOSTIP}\" ]; then\n"
    "    HOSTIP=$(ip route | awk '/default/ {print $3; exit}')\n"
    "fi"
)
if old_hostip in kex:
    kex = kex.replace(old_hostip, new_hostip, 1)

# 2c. Wire passwordless kex-x11-rw helper
old_remount = "        sudo mount -o remount,rw /tmp/.X11-unix"
new_remount = (
    "        if [ -x /usr/local/sbin/kex-x11-rw ]; then\n"
    "            sudo /usr/local/sbin/kex-x11-rw\n"
    "        else\n"
    "            sudo mount -o remount,rw /tmp/.X11-unix\n"
    "        fi"
)
if old_remount in kex and "/usr/local/sbin/kex-x11-rw" not in kex:
    kex = kex.replace(old_remount, new_remount, 1)

# 2d. Loopback default (-localhost=yes unless --ip) + capture server errors instead of /dev/null
old_vnc_block = (
    '    print-verbose "Running Win-KeX server (Win)"\n'
    '    ${VNCSRV} -useold -xstartup ${XSTARTUP} -SecurityTypes=TLSVnc ${SCREEN} >/dev/null 2>&1 </dev/null\n'
    '    result=$?\n'
    '    if [ "${result}" != "0" ]; then\n'
    '        print-verbose "${VNCSRV}: ${result}"\n'
    '        print-verbose "Possible Win-KeX server (Win) did not start up correctly. Check logs: ~/.vnc/$(hostname).${SCREEN}.log"\n'
    '    fi'
)
new_vnc_block = (
    '    local LOCALHOST_OPT="-localhost=yes"\n'
    '    if [ "${IP}" == "1" ]; then\n'
    '        LOCALHOST_OPT="-localhost=no"\n'
    '    fi\n'
    '    print-verbose "Running Win-KeX server (Win)"\n'
    '    local vnc_out\n'
    '    vnc_out=$(${VNCSRV} -useold -xstartup ${XSTARTUP} ${LOCALHOST_OPT} -SecurityTypes=TLSVnc ${SCREEN} 2>&1 </dev/null)\n'
    '    result=$?\n'
    '    if [ "${result}" != "0" ]; then\n'
    '        printf "\\n\\t${red}Win-KeX server (Win) failed (exit ${result}):${reset}\\n%s\\n" "${vnc_out}" >&2\n'
    '        print-verbose "${VNCSRV}: ${result}"\n'
    '        print-verbose "Possible Win-KeX server (Win) did not start up correctly. Check logs: ~/.config/tigervnc/$(hostname -f 2>/dev/null || hostname)${SCREEN}.log"\n'
    '    fi'
)
if old_vnc_block in kex:
    kex = kex.replace(old_vnc_block, new_vnc_block, 1)

with open(kex_path, "w", encoding="utf-8", newline="\n") as f:
    f.write(kex)
os.chmod(kex_path, 0o755)

# 3. Fix /usr/lib/win-kex/xstartup so Qt6/Qt5 apps (qterminal) stay inside Win-KeX instead of WSLg
xstartup = "/usr/lib/win-kex/xstartup"
if os.path.exists(xstartup):
    backup_once(xstartup, ".orig")
    with open(xstartup, "r", encoding="utf-8") as f:
        xs = f.read()
    if "QT_QPA_PLATFORM=xcb" not in xs and "export GDK_BACKEND=x11\n" in xs:
        xs = xs.replace(
            "export GDK_BACKEND=x11\n",
            "export GDK_BACKEND=x11\nunset WAYLAND_DISPLAY\nexport QT_QPA_PLATFORM=xcb\n",
            1
        )
        with open(xstartup, "w", encoding="utf-8", newline="\n") as f:
            f.write(xs)
        os.chmod(xstartup, 0o755)

print("SELF_HEAL_OK")
'@
    $b64 = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($repairPy))
    $pyRes = Invoke-WslCapture -Arguments @('-d', $Distro, '-u', 'root', '--', 'bash', '-c', "echo $b64 | base64 -d | python3 && bash -n /usr/bin/kex")
    if ($pyRes.Code -ne 0) {
        throw "Self-healing patch failed: $($pyRes.Text)"
    }
    Say 'Applied TigerVNC 1.16+, loopback security, route.exe, X11 remount & Qt X11 patches.' 'Fix'

    # --- STEP 6: VNC Password & Clean Session State ---
    Show-Step -Step 6 -Total 8 -Title 'Checking VNC Authentication & Clearing Stale Locks'
    $pwCheck = Invoke-WslCapture -Arguments @('-d', $Distro, '-u', $user, '--', 'bash', '-c', 'test -s "$HOME/.config/tigervnc/passwd"')
    if ($pwCheck.Code -ne 0) {
        Say "No VNC password found for '$user'. Please set your Win-KeX password now:" 'Warn'
        Say "Enter your VNC password twice, then enter 'n' when asked for a view-only password." 'Info'
        Assert-WslInteractive -Arguments @('-d', $Distro, '-u', $user, '--', 'kex', '--win', '--passwd') 'Failed to set VNC password.'
        Say 'Encrypted VNC password saved.' 'Ok'
    }
    else {
        Say 'Encrypted VNC password file already configured.' 'Ok'
    }

    Invoke-WslCapture -Arguments @('-d', $Distro, '-u', $user, '--', 'bash', '-c', 'tigervncserver -list -cleanstale >/dev/null 2>&1 || true') | Out-Null

    # --- STEP 7: Intelligent Launcher & Desktop Shortcut ---
    Show-Step -Step 7 -Total 8 -Title 'Deploying Intelligent Launcher & Desktop Shortcut'
    Deploy-IntelligentLauncher -DistroName $Distro -UserName $user

    # --- STEP 8: Launch & Verify Live GUI ---
    Show-Step -Step 8 -Total 8 -Title 'Launching & Verifying Kali Linux XFCE Desktop'
    $launchRc = 0
    $prevEap = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $safeLauncherPs1 = $LauncherPs1.Replace("'", "''")
        & (Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe') -NoLogo -NoProfile -Command "& ([scriptblock]::Create([IO.File]::ReadAllText('$safeLauncherPs1',[Text.Encoding]::UTF8))) -NoPause"
        $launchRc = $LASTEXITCODE
    }
    finally {
        $ErrorActionPreference = $prevEap
    }
    if ($launchRc -ne 0) {
        throw "Launcher exited with code $launchRc."
    }

    $rule = '─' * 76
    Write-Host ""
    Write-Host ("  " + (C '92;1' "╭$rule╮"))
    Write-BoxRow '92;1' '   [SUCCESS] KALI LINUX WIN-KEX GUI IS READY!' (C '97;1' '   [SUCCESS] KALI LINUX WIN-KEX GUI IS READY!')
    Write-Host ("  " + (C '92;1' "├$rule┤"))
    Write-BoxRow '92;1' '   Desktop Shortcut : Kali Linux GUI (double-click anytime)' (C '37' '   Desktop Shortcut : Kali Linux GUI (double-click anytime)')
    Write-BoxRow '92;1' '   Hotkeys          : F8 = VNC Menu / Toggle Fullscreen' (C '37' '   Hotkeys          : F8 = VNC Menu / Toggle Fullscreen')
    Write-BoxRow '92;1' '   CLI Commands     : kex --win  |  kex --win --status  |  kex --win --stop' (C '37' '   CLI Commands     : kex --win  |  kex --win --status  |  kex --win --stop')
    Write-BoxRow '92;1' '   By @one_saksham_  •  https://github.com/saksham-kumar1621' ((C '90' '   By ') + (C '93;1' '@one_saksham_') + (C '90' '  •  ') + (C '94' 'https://github.com/saksham-kumar1621'))
    Write-Host ("  " + (C '92;1' "╰$rule╯"))
    Write-Host ""
    exit 0
}
catch {
    Write-Host ""
    Say "STOP: $($_.Exception.Message)" 'Fail'
    Say "Setup log: $LogFile" 'Warn'
    exit 1
}
