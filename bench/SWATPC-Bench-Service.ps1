<#
  SWATPC-Bench-Service.ps1  -  SWAT PC one-time bench service (run from Level as SYSTEM)

  Does the Bliss daily + weekly + monthly maintenance ONCE on a repair PC, shows a live status window,
  saves a dark-mode SWAT PC report on the desktop, then removes itself. Nothing keeps running afterward.

  Modes
    Launch   (default) copy to C:\ProgramData\SWATPC-Service, start the work + the status window, return right away
    Status   print where the job is (or the results of the finished job, read from the report)
    Stop     stop the job and remove everything the tool put on the PC
    Run      the work itself (started by the scheduled task)
    Window   the status window (started in the signed-in user's session)

  -Scan Full | Quick     type of virus scan (default Full)
  -Demo                  pretend run: shows the window and report, touches nothing

  Deliberately NOT done, because it would leave something behind or change how the customer's PC behaves:
    program/website blocking, DNS filter, Quiet Windows, Defender policy changes, encryption changes, tray icon.
  Never done: restarts, BIOS/firmware updates, Windows updates (it only counts them), emptying the Recycle Bin,
    touching Downloads or Windows.old, deleting crash dumps (needed if a blue-screen PC comes back).
#>
param(
    [ValidateSet('Launch', 'Run', 'Window', 'Status', 'Stop')][string]$Mode = 'Launch',
    [string]$Client = '', [string]$Problem = '', [string]$Work = '',
    [ValidateSet('Full', 'Quick')][string]$Scan = 'Full',
    [switch]$Demo,
    [string]$Root = "$env:ProgramData\SWATPC-Service",
    [string]$ReportDir = "$env:PUBLIC\Desktop"
)
$ToolVersion = '1.0.3'
$Company = 'SWAT PC'; $Phone = '(661) 327-9282'; $Site = 'www.swatpc.com'
$ListUrl = 'https://raw.githubusercontent.com/BrentVanTassel/bliss-blocklist/refs/heads/main/blocklist.txt'
$TaskRun = 'SWATPC Bench Service'; $TaskWin = 'SWATPC Bench Service Window'
$ErrorActionPreference = 'Stop'; $ProgressPreference = 'SilentlyContinue'
$Self      = Join-Path $Root 'Service.ps1'
$StateFile = Join-Path $Root 'state.json'
$LogFile   = Join-Path $Root 'log.txt'
$SrpFile   = Join-Path $Root 'restore-frequency.txt'
$SrpKey    = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore'
$CleanKey  = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\VolumeCaches'
$CleanFlag = 'StateFlags0098'
$LogoB64   = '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'
try { [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12 } catch { }

# ================================================================ shared
function Read-Shared([string]$path) {
    # reads a file another process may be writing; drops the zero bytes sfc.exe writes (UTF-16)
    try {
        $fs = New-Object IO.FileStream($path, [IO.FileMode]::Open, [IO.FileAccess]::Read, ([IO.FileShare]'ReadWrite, Delete'))
        try { $b = New-Object byte[] $fs.Length; $n = $fs.Read($b, 0, $b.Length) } finally { $fs.Dispose() }
        ([Text.Encoding]::UTF8.GetString($b, 0, $n)) -replace "[`0$([char]0xFEFF)]", ''
    } catch { '' }
}
function Read-State {
    for ($i = 0; $i -lt 5; $i++) {
        $t = Read-Shared $StateFile
        if ($t) { try { return ($t | ConvertFrom-Json) } catch { } }
        if (-not (Test-Path $StateFile)) { return $null }
        Start-Sleep -Milliseconds 150
    }
    $null
}
function Save-State {
    $script:S.updated = (Get-Date).ToString('s')
    $tmp = "$StateFile.tmp"
    [IO.File]::WriteAllText($tmp, ($script:S | ConvertTo-Json -Depth 6), (New-Object Text.UTF8Encoding($false)))
    for ($i = 0; $i -lt 10; $i++) { try { Move-Item $tmp $StateFile -Force -ErrorAction Stop; return } catch { Start-Sleep -Milliseconds 100 } }
}
function Format-Secs([double]$s) {
    $t = [TimeSpan]::FromSeconds([math]::Max(0, $s))
    if ($t.TotalHours -ge 1) { '{0}h {1:00}m' -f [math]::Floor($t.TotalHours), $t.Minutes } elseif ($t.TotalMinutes -ge 1) { '{0}m {1:00}s' -f $t.Minutes, $t.Seconds } else { '{0}s' -f $t.Seconds }
}
function Test-RestartNeeded {
    (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired') -or
    (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending')
}
# rough minutes a step normally takes; also sizes the overall bar
function Get-Weight($s, [int]$i) { if ($s.demo) { 0.08 } elseif ($Plan[$i][0] -eq 'scan' -and $s.scan -eq 'Quick') { 3 } else { [double]$Plan[$i][3] } }
function Get-Progress($s) {
    # step number, seconds in the current step, estimated minutes left (from typical times, corrected by the step's own percentage)
    $left = 0.0; $n = 0; $in = 0.0
    for ($i = 0; $i -lt $s.steps.Count; $i++) {
        $w = Get-Weight $s $i; $st = $s.steps[$i].status
        if ($st -eq 'wait') { $left += $w }
        elseif ($st -eq 'run') {
            $n = $i + 1; if ($s.stepAt) { $in = ((Get-Date) - [datetime]$s.stepAt).TotalSeconds }
            $m = $in / 60; $byTime = [math]::Max($w - $m, [math]::Max($w * 0.1, $m * 0.15))
            if ([int]$s.pct -ge 10) { $byPct = [math]::Min($m * (100 - $s.pct) / $s.pct, $w * 3); $left += ($byTime * (100 - $s.pct) / 100 + $byPct) / 2 } else { $left += $byTime }
        }
    }
    $t = $(if ($left -lt 1) { 'less than a minute left' } elseif ($left -lt 10) { "about $([math]::Ceiling($left)) min left" } elseif ($left -lt 60) { "about $([math]::Ceiling($left / 5) * 5) min left" } else { 'about {0:0.#} hours left' -f ([math]::Round($left * 2 / 60) / 2) })
    [pscustomobject]@{ Step = $n; In = $in; Left = $t }
}
function Get-ReportPath { Join-Path $ReportDir "SWAT PC Service Report - $env:COMPUTERNAME.html" }
# Keep the PC awake while this process runs. No power setting is changed.
function Set-Awake([switch]$Screen) {
    try {
        $asm = [AppDomain]::CurrentDomain.DefineDynamicAssembly((New-Object Reflection.AssemblyName 'SwatPcAwake'), 'Run')
        $tb = $asm.DefineDynamicModule('SwatPcAwake').DefineType('SwatPcAwake.K', 'Public, Class')
        $m = $tb.DefinePInvokeMethod('SetThreadExecutionState', 'kernel32.dll', [Reflection.MethodAttributes]'Public, Static, PinvokeImpl',
            [Reflection.CallingConventions]::Standard, [uint32], [Type[]]@([uint32]), [Runtime.InteropServices.CallingConvention]::Winapi, [Runtime.InteropServices.CharSet]::Auto)
        $m.SetImplementationFlags('PreserveSig')
        $script:AwakeType = $tb.CreateType()
        $script:AwakeFlags = [uint32]$(if ($Screen) { 2147483651 } else { 2147483649 })
        [void]$script:AwakeType::SetThreadExecutionState($script:AwakeFlags)
    } catch { }
}
function Remove-Tool {
    # put back the two temporary settings, then remove the tasks and the folder
    if (Test-Path $SrpFile) { try { Restore-SrpFrequency } catch { } }
    if (Test-Path $CleanKey) { foreach ($k in @(Get-ChildItem $CleanKey -ErrorAction SilentlyContinue)) { Remove-ItemProperty $k.PSPath -Name $CleanFlag -ErrorAction SilentlyContinue } }
    foreach ($t in $TaskWin, $TaskRun) { Unregister-ScheduledTask -TaskName $t -Confirm:$false -ErrorAction SilentlyContinue }
    Remove-Item -LiteralPath $Root -Recurse -Force -ErrorAction SilentlyContinue
}
function Restore-SrpFrequency {
    $old = (Read-Shared $SrpFile).Trim()
    if ($old -match '^\d+$') { Set-ItemProperty $SrpKey SystemRestorePointCreationFrequency ([int]$old) -Type DWord }
    else { Remove-ItemProperty $SrpKey SystemRestorePointCreationFrequency -ErrorAction SilentlyContinue }
    Remove-Item $SrpFile -Force -ErrorAction SilentlyContinue
}

# ================================================================ LAUNCH / STATUS / STOP
function Get-SignedInUser { try { (Get-CimInstance Win32_ComputerSystem -OperationTimeoutSec 20).UserName } catch { '' } }
function Get-PsArgs([string]$m, [string]$extra = '') { "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$Self`" -Mode $m $extra".Trim() }

function Start-Launch {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    if (-not (New-Object Security.Principal.WindowsPrincipal($id)).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) { throw 'Run this as administrator (or from Level).' }
    $old = Read-State
    if ($old -and -not $old.done -and (Get-ScheduledTask -TaskName $TaskRun -ErrorAction SilentlyContinue | Where-Object { "$($_.State)" -eq 'Running' })) {
        Write-Output 'Already running on this PC:'; Show-Status; return
    }
    $me = [IO.File]::ReadAllText($PSCommandPath)
    foreach ($t in $TaskWin, $TaskRun) { Unregister-ScheduledTask -TaskName $t -Confirm:$false -ErrorAction SilentlyContinue }
    # a finished window left open from an earlier job would keep the new one from showing
    foreach ($w in @(Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" -ErrorAction SilentlyContinue | Where-Object { $_.CommandLine -and $_.CommandLine.Contains($Self) -and $_.CommandLine -match '-Mode Window' })) { Stop-Process -Id $w.ProcessId -Force -ErrorAction SilentlyContinue }
    # always start from a fresh folder that only administrators can write to (these scripts run as SYSTEM)
    if (Test-Path $Root) { Remove-Item -LiteralPath $Root -Recurse -Force }
    New-Item -ItemType Directory -Path $Root | Out-Null
    & icacls.exe $Root /inheritance:r /grant:r '*S-1-5-18:(OI)(CI)F' '*S-1-5-32-544:(OI)(CI)F' '*S-1-5-32-545:(OI)(CI)RX' | Out-Null
    if ($LASTEXITCODE -ne 0) { Remove-Item -LiteralPath $Root -Recurse -Force; throw 'Could not protect the working folder.' }
    [IO.File]::WriteAllText($Self, $me, (New-Object Text.UTF8Encoding($true)))
    New-Job
    $ps = "$env:windir\System32\WindowsPowerShell\v1.0\powershell.exe"
    $set = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit ([TimeSpan]::Zero) -MultipleInstances IgnoreNew
    # the startup trigger only matters if the PC restarts mid-job: the work picks up where it left off
    Register-ScheduledTask -TaskName $TaskRun -Settings $set -User 'SYSTEM' -RunLevel Highest -Force -Trigger (New-ScheduledTaskTrigger -AtStartup) `
        -Action (New-ScheduledTaskAction -Execute $ps -Argument (Get-PsArgs 'Run')) | Out-Null
    Start-ScheduledTask -TaskName $TaskRun
    $u = Get-SignedInUser
    if ($u) {
        Register-ScheduledTask -TaskName $TaskWin -Settings $set -Force -Trigger (New-ScheduledTaskTrigger -AtLogOn -User $u) `
            -Principal (New-ScheduledTaskPrincipal -UserId $u -LogonType Interactive) `
            -Action (New-ScheduledTaskAction -Execute "$env:windir\System32\conhost.exe" -Argument "--headless `"$ps`" $(Get-PsArgs 'Window')") | Out-Null
        Start-ScheduledTask -TaskName $TaskWin
        Write-Output "Status window opened for $u"
    } else { Write-Output 'Nobody is signed in: working without the status window. The report will still be saved to the desktop.' }
    Start-Sleep -Seconds 12
    Show-Status
}
function Show-Status {
    $s = Read-State
    if (-not $s) {
        $rp = Get-ReportPath
        if (Test-Path $rp) {
            $h = [IO.File]::ReadAllText($rp)
            if ($h -match '(?s)<script type="application/json" id="swat">(.*?)</script>') { $s = $Matches[1] | ConvertFrom-Json }
            Write-Output "Report on the desktop: $rp"
        }
        if (-not $s) { Write-Output 'No bench service job on this PC.'; return }
    }
    Write-Output "SWAT PC bench service v$($s.version) | $($s.pc) | started $($s.started) | $(if ($s.done) { "FINISHED $($s.finished)" } else { "RUNNING, $($s.overall)%" })"
    foreach ($x in $s.steps) { Write-Output ('[{0,-4}] {1,-26} {2,-8} {3}' -f $x.status.ToUpper(), $x.name, $(if ($x.secs) { Format-Secs $x.secs }), $x.detail) }
    if (-not $s.done) { $g = Get-Progress $s; Write-Output "Now: step $($g.Step) of $($s.steps.Count)$(if ($s.pct -ge 0) { ", $($s.pct)% of this step" }), $(Format-Secs $g.In) in, $($g.Left) (estimate) - $($s.now)" }
    $left = @(); if (Test-Path $Root) { $left += 'folder' }; if (Get-ScheduledTask -TaskName "$TaskRun*" -ErrorAction SilentlyContinue) { $left += 'scheduled task' }
    if ($s.done) { Write-Output "Tool left on PC: $(if ($left) { $left -join ', ' } else { 'nothing' }) | Restart needed: $(if ($s.restart) { 'yes' } else { 'no' })" }
}
function Stop-Job2 {
    $s = Read-State
    Stop-ScheduledTask -TaskName $TaskRun -ErrorAction SilentlyContinue
    if ($s -and $s.child) {
        $p = Get-Process -Id $s.child -ErrorAction SilentlyContinue
        if ($p -and $p.ProcessName -eq $s.childName) {
            if ($p.ProcessName -eq 'MpCmdRun') { & "$env:ProgramFiles\Windows Defender\MpCmdRun.exe" -Scan -Cancel | Out-Null }
            Stop-Process -Id $s.child -Force -ErrorAction SilentlyContinue
        }
    }
    Stop-ScheduledTask -TaskName $TaskWin -ErrorAction SilentlyContinue
    Remove-Tool
    Write-Output "Stopped. Tool folder removed: $(-not (Test-Path $Root))"
}

# ================================================================ THE JOB
# id, name, plain-English line for the report, weight (rough minutes, for the overall bar)
$Plan = @(
    @('restore',  'Restore point',          'Saved a snapshot of Windows first, so changes can be undone', 1),
    @('defs',     'Antivirus update',       'Updated virus definitions', 1),
    @('waiting',  'Leftover threats',       'Finished removing anything the antivirus had left waiting', 1),
    @('junk',     'Junk and scam sweep',    'Looked for junk browsers, fake cleaners and scam tools', 1),
    @('drivers',  'Missing drivers',        'Checked that every part of the computer has its driver', 2),
    @('drive',    'Drive health',           'Checked the drive for signs of failure', 1),
    @('memory',   'Memory and crash check', 'Looked for blue screens and signs of bad memory', 1),
    @('startup',  'Startup programs',       'Reviewed what starts with Windows', 1),
    @('temp',     'Temporary files',        'Cleared old temporary files and browser cache', 2),
    @('dism',     'Windows image repair',   'Checked and repaired the files Windows uses to fix itself', 20),
    @('sfc',      'System file check',      'Checked every protected Windows file', 8),
    @('cleanup',  'Deep disk cleanup',      'Removed old update files and other leftovers', 10),
    @('scan',     'Virus scan',             'Scanned the computer for viruses', 90),
    @('updates',  'Windows updates',        'Checked for updates still waiting to install', 2),
    @('final',    'Final health check',     'Confirmed protection, storage and drivers at the end', 1)
)
function New-Job {
    $script:S = [pscustomobject]@{
        version = $ToolVersion; pc = $env:COMPUTERNAME; client = $Client; problem = $Problem; work = $Work; scan = $Scan; demo = [bool]$Demo
        started = (Get-Date).ToString('s'); updated = ''; finished = ''; done = $false; restart = $false
        overall = 0; stepAt = ''; now = 'Starting...'; pct = -1; child = 0; childName = ''; report = ''; freed = [int64]0; threats = -1; notes = @(); facts = $null
        steps = @($Plan | ForEach-Object { [pscustomobject]@{ id = $_[0]; name = $_[1]; about = $_[2]; status = 'wait'; detail = ''; secs = 0; tries = 0 } })
    }
    Save-State
}
function Say([string]$t) {
    try { Add-Content -Path $LogFile -Value ('{0}  {1}' -f (Get-Date -Format 'HH:mm:ss'), $t) -Encoding UTF8 } catch { }
    $script:S.now = $t; Save-State
}
function Pct([double]$p) { $n = [int][math]::Max(0, [math]::Min(100, $p)); if ($n -ne $script:S.pct) { $script:S.pct = $n; Update-Overall; Save-State } }
function Update-Overall {
    $tot = 0; $dn = 0.0
    for ($i = 0; $i -lt $Plan.Count; $i++) {
        $w = Get-Weight $script:S $i; $tot += $w; $st = $script:S.steps[$i]
        if ($st.status -notin 'wait', 'run') { $dn += $w } elseif ($st.status -eq 'run' -and $script:S.pct -gt 0) { $dn += $w * $script:S.pct / 100 }
    }
    $script:S.overall = [int][math]::Floor(100 * $dn / $tot)
}
function Add-Note([string]$level, [string]$text) { $script:S.notes = @($script:S.notes) + [pscustomobject]@{ level = $level; text = $text } }
function Invoke-Step([string]$id, [scriptblock]$body) {
    $st = $script:S.steps | Where-Object { $_.id -eq $id }
    if ($st.status -notin 'wait', 'run') { return }        # finished before a restart
    $st.tries = [int]$st.tries + 1
    if ($st.tries -gt 2) { $st.status = 'warn'; $st.detail = 'Did not finish - the PC restarted during this step'; Update-Overall; Save-State; return }
    $st.status = 'run'; $script:S.pct = -1; $script:S.stepAt = (Get-Date).ToString('s'); Update-Overall
    Say "--- $($st.name)"
    $t0 = Get-Date
    try {
        $r = (@(& $body) | Where-Object { $_ -ne $null } | ForEach-Object { "$_" }) -join '; '
        if ($r -match '^(WARN|SKIP):\s*(.*)$') { $st.status = $Matches[1].ToLower(); $st.detail = $Matches[2] } else { $st.status = 'ok'; $st.detail = $r }
    } catch { $st.status = 'fail'; $st.detail = $_.Exception.Message }
    $st.secs = [int]((Get-Date) - $t0).TotalSeconds
    $script:S.child = 0; $script:S.childName = ''; $script:S.pct = -1; Update-Overall
    Say "$($st.status.ToUpper()): $($st.detail)"
}
# Runs a Windows tool, follows its own percentage, gives up after $minutes. Returns exit code + output.
function Invoke-Tool([string]$exe, [string[]]$argList, [int]$minutes, [string]$label) {
    $out = Join-Path $Root 'tool-out.txt'
    Remove-Item $out -Force -ErrorAction SilentlyContinue
    $p = Start-Process $exe -ArgumentList $argList -WindowStyle Hidden -RedirectStandardOutput $out -PassThru
    $null = $p.Handle                                      # without this, ExitCode can come back empty
    $script:S.child = $p.Id; $script:S.childName = $p.ProcessName; Save-State
    $t0 = Get-Date; $beat = $t0; $timedOut = $false
    while (-not $p.WaitForExit(2000)) {
        $m = [regex]::Matches((Read-Shared $out), '(\d{1,3})(?:\.\d+)?\s?%')
        if ($m.Count) { Pct ([double]$m[$m.Count - 1].Groups[1].Value) }
        if (((Get-Date) - $beat).TotalMinutes -ge 2) { $beat = Get-Date; Say "$label - still working ($(Format-Secs ((Get-Date) - $t0).TotalSeconds) so far)" }
        if (((Get-Date) - $t0).TotalMinutes -ge $minutes) { $timedOut = $true; try { $p.Kill() } catch { }; break }
    }
    $code = $null; if (-not $timedOut) { $p.WaitForExit(); $code = $p.ExitCode }
    @{ Code = $code; Text = (Read-Shared $out); TimedOut = $timedOut }
}
function Get-Free { [int64](Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='$env:SystemDrive'" -OperationTimeoutSec 30).FreeSpace }
function Format-Size([int64]$b) { if ($b -ge 1GB) { '{0:N1} GB' -f ($b / 1GB) } else { '{0:N0} MB' -f ($b / 1MB) } }
function Get-DefMode { try { "$((Get-MpComputerStatus -ErrorAction Stop).AMRunningMode)" } catch { 'unavailable' } }
function Get-AvNames {
    @(try { Get-CimInstance -Namespace root\SecurityCenter2 -ClassName AntiVirusProduct -OperationTimeoutSec 20 -ErrorAction Stop |
        ForEach-Object { $rt = ([int64]$_.productState -shr 8) -band 0xFF; [pscustomobject]@{ Name = $_.displayName; On = ($rt -eq 0x10 -or $rt -eq 0x11) } } } catch { })
}

# ---------------------------------------------------------------- steps
function Step-Restore {
    Say 'Turning on System Protection for the Windows drive'
    Enable-ComputerRestore -Drive "$env:SystemDrive\"
    # Windows quietly skips a second restore point within 24 hours; lift that limit just for this one
    $cur = (Get-ItemProperty $SrpKey -Name SystemRestorePointCreationFrequency -ErrorAction SilentlyContinue).SystemRestorePointCreationFrequency
    [IO.File]::WriteAllText($SrpFile, "$cur")
    $name = 'SWAT PC before bench service'; $t0 = (Get-Date).AddMinutes(-1)
    try {
        Set-ItemProperty $SrpKey SystemRestorePointCreationFrequency 0 -Type DWord
        Say 'Creating the restore point'
        Checkpoint-Computer -Description $name -RestorePointType MODIFY_SETTINGS
    } finally { Restore-SrpFrequency }
    $hit = @(Get-ComputerRestorePoint | Where-Object { $_.Description -eq $name -and [Management.ManagementDateTimeConverter]::ToDateTime($_.CreationTime) -gt $t0 })
    if ($hit.Count) { "Created: $name" } else { 'WARN: Windows did not confirm the restore point' }
}
function Step-Defs {
    $mode = Get-DefMode
    if ($mode -ne 'Normal') { $n = @(Get-AvNames | Where-Object { $_.On -and $_.Name -notmatch 'Defender' } | ForEach-Object { $_.Name }) -join ', '; return "SKIP: $(if ($n) { "$n is the active antivirus and updates itself" } else { "Defender is $mode" })" }
    $before = (Get-MpComputerStatus).AntivirusSignatureVersion
    Say "Current definitions $before - checking for newer"
    $r = Invoke-Tool "$env:ProgramFiles\Windows Defender\MpCmdRun.exe" @('-SignatureUpdate') 8 'Definition update'
    $after = Get-MpComputerStatus
    if ($after.AntivirusSignatureVersion -eq $before -and ($r.Code -ne 0 -or $after.AntivirusSignatureAge -gt 1)) {
        Say 'That did not work - trying again straight from Microsoft'
        $r = Invoke-Tool "$env:ProgramFiles\Windows Defender\MpCmdRun.exe" @('-SignatureUpdate', '-MMPC') 8 'Definition update'; $after = Get-MpComputerStatus
    }
    if ($after.AntivirusSignatureVersion -ne $before) { return "Updated to $($after.AntivirusSignatureVersion)" }
    if ($r.TimedOut -or $after.AntivirusSignatureAge -gt 2) { return "WARN: definitions are $($after.AntivirusSignatureAge) day(s) old and did not update" }
    "Already current ($before)"
}
function Get-Detections([datetime]$from) {
    $names = @{}; try { foreach ($t in Get-MpThreat -ErrorAction Stop) { $names["$($t.ThreatID)"] = $t.ThreatName } } catch { }
    @(try { Get-MpThreatDetection -ErrorAction Stop | Where-Object { $_.InitialDetectionTime -ge $from } | ForEach-Object {
        $n = $names["$($_.ThreatID)"]; if (-not $n) { $n = "Threat $($_.ThreatID)" }
        [pscustomobject]@{ Name = $n; When = $_.InitialDetectionTime; Handled = [bool]$_.ActionSuccess } } } catch { })
}
function Step-Waiting {
    if ((Get-DefMode) -ne 'Normal') { return 'SKIP: another antivirus is in charge' }
    $all = @(Get-Detections (Get-Date).AddDays(-30)); $wait = @($all | Where-Object { -not $_.Handled })
    if (-not $wait.Count) {
        if ($all.Count) { return "Nothing waiting. Caught and handled in the last 30 days: $((@($all | ForEach-Object { $_.Name } | Sort-Object -Unique)) -join ', ')" }
        return 'Nothing waiting'
    }
    Say "Removing $($wait.Count) threat(s) that were left waiting"
    try { Remove-MpThreat -ErrorAction Stop } catch { }
    Start-Sleep -Seconds 6
    $left = @(Get-Detections (Get-Date).AddDays(-30) | Where-Object { -not $_.Handled })
    $n = (@($wait | ForEach-Object { $_.Name } | Sort-Object -Unique)) -join ', '
    if ($left.Count) { Add-Note 'bad' "The antivirus could not finish removing: $n."; "WARN: $($left.Count) still not removed - needs a restart or an offline scan ($n)" } else { "Removed: $n" }
}
$NeverFolders = 'Microsoft', 'Google', 'Mozilla', 'Windows', 'Packages', 'Programs', 'Temp', 'Apple', 'Adobe', 'Intel', 'NVIDIA', 'AMD', 'Dell', 'HP', 'Lenovo', 'Zoom', 'Discord',
    'Spotify', 'Steam', 'Level', 'SWATPC', 'SWAT PC', 'LogMeIn', 'LogMeIn Rescue', 'Comms', 'Microsoft Office', 'AppData', 'Local', 'LocalLow', 'Roaming', 'Desktop', 'Documents', 'Downloads',
    'Pictures', 'Music', 'Videos', 'OneDrive', 'Users', 'Public', 'Program Files', 'Program Files (x86)', 'Common Files', 'ProgramData', 'System32', 'SysWOW64'
function Read-List([string]$text) {
    $r = @{ scam = @{}; junk = @(); folders = @(); pf = @(); installed = @(); shortcuts = @(); version = '' }; $sec = ''
    foreach ($raw in ($text -split "`r?`n")) {
        $l = $raw.Trim(); if (-not $l -or $l.StartsWith('#')) { continue }
        if ($l -match '^\[(.+)\]$') { $sec = $Matches[1].ToLower(); continue }
        if (-not $sec -and $l -match '^version\s*[:=]\s*([0-9.]+)$') { $r.version = $Matches[1]; continue }
        $q = $l -split '\|', 2; $v = $q[0].Trim()
        if ($v.Length -lt 4 -or $v -match '[\\/:"<>]' -or $v -match '^\.+$') { continue }
        switch ($sec) {
            'scam-tools'    { if ($v -match '^[\w .()+-]+\.exe$') { $r.scam[$v -replace '\.exe$', ''] = $(if ($q.Count -gt 1) { $q[1].Trim() } else { $v }) } }
            'junk-apps'     { if ($v -match '^[\w .()+-]+\.exe$' -and $v -notmatch '^(explorer|svchost|winlogon|csrss|lsass|services|powershell|cmd|conhost|msedge|chrome|firefox|brave|opera|onedrive|msmpeng|level)\.exe$') { $r.junk += ($v -replace '\.exe$', '') } }
            'folders'       { if ($NeverFolders -notcontains $v -and $v -notmatch '\*') { $r.folders += $v } }
            'program-files' { if ($NeverFolders -notcontains $v -and $v -notmatch '\*') { $r.pf += $v } }
            'installed'     { $lit = $v.Replace('*', ''); if ($lit.Length -ge 6 -and $v -notmatch '^\*' -and -not ($NeverFolders | Where-Object { $lit -like "$_*" })) { $r.installed += $v } }
            'shortcuts'     { if ($v.Replace('*', '').Length -ge 5 -and $v -notmatch '^\*') { $r.shortcuts += $v } }
        }
    }
    $r
}
function Remove-Folder([string]$p) {
    foreach ($x in @(Get-Process -ErrorAction SilentlyContinue | Where-Object { $_.Path -and $_.Path.StartsWith("$p\", [StringComparison]::OrdinalIgnoreCase) })) { try { $x.Kill() } catch { } }
    Start-Sleep -Milliseconds 500
    Remove-Item -LiteralPath $p -Recurse -Force -ErrorAction SilentlyContinue
    -not (Test-Path -LiteralPath $p)
}
function Get-UserFolders { @(Get-ChildItem "$env:SystemDrive\Users" -Directory -ErrorAction SilentlyContinue | Where-Object { $_.Name -notin 'Public', 'Default' -and -not ($_.Attributes -band [IO.FileAttributes]::ReparsePoint) }) }
function Get-UninstallRoots {
    'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall'; 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall'
    foreach ($h in @(Get-ChildItem 'Registry::HKEY_USERS' -ErrorAction SilentlyContinue)) { "Registry::$($h.Name)\Software\Microsoft\Windows\CurrentVersion\Uninstall" }
}
function Step-Junk {
    Say 'Downloading the current SWAT PC scam and junk list'
    try { $t = (Invoke-WebRequest $ListUrl -UseBasicParsing -TimeoutSec 40).Content; if ($t -is [byte[]]) { $t = [Text.Encoding]::UTF8.GetString($t) } }
    catch { return 'WARN: could not download the junk list, so this step did not run' }
    $Bad = Read-List $t; if (-not $Bad.folders.Count) { return 'WARN: the junk list came back empty, so this step did not run' }
    $gone = @(); $stuck = @()
    foreach ($p in @(Get-Process -ErrorAction SilentlyContinue | Where-Object { $Bad.junk -contains $_.ProcessName })) { try { $p.Kill(); $gone += $p.ProcessName } catch { } }
    Say 'Checking each user profile'
    foreach ($u in Get-UserFolders) {
        foreach ($b in 'Local', 'Roaming') { foreach ($f in $Bad.folders) {
            $p = "$($u.FullName)\AppData\$b\$f"
            if (Test-Path -LiteralPath $p) { Say "Removing $f from $($u.Name)"; if (Remove-Folder $p) { $gone += $f } else { $stuck += $f } }
        } }
        foreach ($lnk in @(Get-ChildItem "$($u.FullName)\Desktop", "$($u.FullName)\AppData\Roaming\Microsoft\Windows\Start Menu" -Filter *.lnk -Recurse -ErrorAction SilentlyContinue)) {
            foreach ($pat in $Bad.shortcuts) { if ($lnk.BaseName -like $pat) { Remove-Item -LiteralPath $lnk.FullName -Force -ErrorAction SilentlyContinue; break } }
        }
    }
    Say 'Checking installed programs'
    foreach ($r in @($env:ProgramFiles, ${env:ProgramFiles(x86)}) | Where-Object { $_ }) { foreach ($f in $Bad.pf) {
        $p = Join-Path $r $f; if (Test-Path -LiteralPath $p) { Say "Removing $f"; if (Remove-Folder $p) { $gone += $f } else { $stuck += $f } }
    } }
    $remote = @(); $hits = 0
    foreach ($ur in Get-UninstallRoots) { foreach ($k in @(Get-ChildItem $ur -ErrorAction SilentlyContinue)) {
        $ip = Get-ItemProperty $k.PSPath -ErrorAction SilentlyContinue; $dn = [string]$ip.DisplayName; if (-not $dn) { continue }
        # remote-access programs are only reported: some customers really use them
        foreach ($n in $Bad.scam.Values) { $base = $n -replace ' (service|updater|desktop|QuickSupport)$', ''; if ($base.Length -ge 5 -and $dn -like "$base*") { $remote += $base } }
        if (-not @($Bad.installed | Where-Object { $dn -like $_ }).Count) { continue }
        if ([string]$ip.Publisher -match 'Microsoft|Google|Mozilla|Apple|Adobe|LogMeIn|Level') { continue }
        $hits++; if ($hits -gt 5) { $stuck += "$dn (stopped after 5 removals)"; break }
        $loc = [string]$ip.InstallLocation
        if (-not $loc -and $ip.DisplayIcon) { try { $loc = Split-Path ((([string]$ip.DisplayIcon) -split ',')[0].Trim('"')) -Parent } catch { } }
        $loc = $loc.Trim('"').TrimEnd('\'); $leaf = ($loc -split '\\')[-1]
        $safe = $loc -match '^[A-Za-z]:\\' -and $NeverFolders -notcontains $leaf -and $loc -notlike "$env:windir*" -and
            (($loc -split '\\').Count -ge 4 -or $loc -like "$env:ProgramFiles\*" -or $loc -like "${env:ProgramFiles(x86)}\*")
        Say "Found $dn"
        if ($safe -and (Test-Path -LiteralPath $loc)) { [void](Remove-Folder $loc) }
        if ($loc -and -not (Test-Path -LiteralPath $loc)) { Remove-Item $k.PSPath -Recurse -Force -ErrorAction SilentlyContinue; $gone += $dn } else { $stuck += $dn }
    } }
    foreach ($p in @(Get-Process -ErrorAction SilentlyContinue)) { if ($Bad.scam.ContainsKey($p.ProcessName)) { $remote += ($Bad.scam[$p.ProcessName] -replace ' (service|updater|desktop|QuickSupport)$', '') } }
    foreach ($h in @(Get-ChildItem 'Registry::HKEY_USERS' -ErrorAction SilentlyContinue)) {
        $rk = "Registry::$($h.Name)\Software\Microsoft\Windows\CurrentVersion\Run"; if (-not (Test-Path $rk)) { continue }
        foreach ($pp in (Get-ItemProperty $rk).PSObject.Properties) { if ($pp.Name -like 'PS*') { continue }
            foreach ($f in $Bad.folders) { if ("$($pp.Value)" -like "*\$f\*") { Remove-ItemProperty $rk -Name $pp.Name -ErrorAction SilentlyContinue; $gone += "startup entry $($pp.Name)"; break } } }
    }
    foreach ($t in @(Get-ScheduledTask -ErrorAction SilentlyContinue)) {
        $e = (@($t.Actions) | ForEach-Object { $_.Execute }) -join ' '
        foreach ($f in $Bad.folders) { if ($e -like "*\$f\*") { Unregister-ScheduledTask -TaskName $t.TaskName -TaskPath $t.TaskPath -Confirm:$false -ErrorAction SilentlyContinue; $gone += "scheduled task $($t.TaskName)"; break } }
    }
    $remote = @($remote | Sort-Object -Unique); $gone = @($gone | Sort-Object -Unique); $stuck = @($stuck | Sort-Object -Unique)
    if ($remote.Count) { Add-Note 'look' "Remote-access software is installed: $($remote -join ', '). Scammers often use these programs. If you don't use it, let us remove it." }
    $msg = $(if ($gone.Count) { "Removed: $($gone -join ', ')" } else { 'No junk found' })
    if ($remote.Count) { $msg += ". Remote-access programs found, left alone: $($remote -join ', ')" }
    if ($stuck.Count) { "WARN: $msg. Could not fully remove: $($stuck -join ', ')" } elseif ($remote.Count) { "WARN: $msg" } else { $msg }
}
function Get-BadDevices {
    # code 22 = turned off on purpose, 45 = not plugged in right now
    @(Get-CimInstance Win32_PnPEntity -OperationTimeoutSec 60 | Where-Object { $_.ConfigManagerErrorCode -notin 0, 22, 45 })
}
function Get-HwKey([string]$id) { if ($id -match '(VEN_[0-9A-F]{4}&DEV_[0-9A-F]{4}|VID_[0-9A-F]{4}&PID_[0-9A-F]{4})') { $Matches[1].ToUpper() } }
function Install-FromCatalog($dev) {
    $key = Get-HwKey $dev.PNPDeviceID; if (-not $key) { return $false }
    $code = $key.Substring($key.Length - 4); $base = 'https://www.catalog.update.microsoft.com/'
    $h = (Invoke-WebRequest ($base + 'Search.aspx?q=' + [uri]::EscapeDataString($key)) -UseBasicParsing -TimeoutSec 60).Content
    $rows = @([regex]::Matches($h, '(?s)id=.([0-9a-f-]{36})_link.*?>\s*(.*?)\s*</a>') | ForEach-Object { [pscustomobject]@{ Id = $_.Groups[1].Value; Title = $_.Groups[2].Value } } |
        Where-Object { $_.Title -notmatch 'Firmware|BIOS' } | Sort-Object @{ E = { $_.Title -notmatch "\b$code\b" } } | Select-Object -First 4)
    $qt = [string][char]34; $tmp = Join-Path $Root 'driver'
    foreach ($r in $rows) {
        $j = '[{#size#:0,#languages#:##,#uidInfo#:#XX#,#updateID#:#XX#}]'.Replace('XX', $r.Id).Replace('#', $qt)
        $d = (Invoke-WebRequest ($base + 'DownloadDialog.aspx') -Method Post -Body @{ updateIDs = $j } -UseBasicParsing -TimeoutSec 60).Content
        $u = [regex]::Match($d, 'https?://[A-Za-z0-9./_-]+\.cab').Value
        if ($u -notmatch '^https?://([a-z0-9-]+\.)+(windowsupdate|microsoft)\.com/') { continue }
        Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue; New-Item -ItemType Directory $tmp | Out-Null
        Say "Trying from Microsoft's driver catalog: $($r.Title)"
        Invoke-WebRequest $u -OutFile "$tmp\d.cab" -UseBasicParsing -TimeoutSec 600
        & expand.exe -F:* "$tmp\d.cab" $tmp | Out-Null
        # only the driver file that names this exact device; Windows itself refuses anything not properly signed
        foreach ($inf in @(Get-ChildItem $tmp -Filter *.inf -Recurse | Where-Object { ((Read-Shared $_.FullName).ToUpper()).Contains($key) })) {
            & pnputil.exe /add-driver $inf.FullName /install | Out-Null
            if ($LASTEXITCODE -eq 3010) { $script:S.restart = $true }
        }
        Start-Sleep -Seconds 6
        if (-not @(Get-BadDevices | Where-Object { $_.PNPDeviceID -eq $dev.PNPDeviceID }).Count) { Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue; return $true }
    }
    Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue
    $false
}
function Step-Drivers {
    $bad = @(Get-BadDevices); if (-not $bad.Count) { return 'Every device has a working driver' }
    foreach ($b in $bad) { Say "Problem device: $($b.Name) (code $($b.ConfigManagerErrorCode))" }
    $miss = @($bad | Where-Object { $_.ConfigManagerErrorCode -in 1, 18, 28 })
    if ($miss.Count) {
        Say 'Asking Windows Update for the missing drivers'
        try {
            $ses = New-Object -ComObject Microsoft.Update.Session; $q = $ses.CreateUpdateSearcher(); $q.ServerSelection = 2
            $ids = @($miss | ForEach-Object { @($_.HardwareID) + @($_.CompatibleID) } | Where-Object { $_ } | ForEach-Object { $_.ToLower() })
            $go = New-Object -ComObject Microsoft.Update.UpdateColl
            foreach ($x in $q.Search("IsInstalled=0 and Type='Driver'").Updates) {
                if ("$($x.DriverClass) $($x.Title)" -match 'Firmware|BIOS' -or $ids -notcontains "$($x.DriverHardwareID)".ToLower()) { continue }
                if (-not $x.EulaAccepted) { $x.AcceptEula() }; [void]$go.Add($x); Say "Found: $($x.Title)"
            }
            if ($go.Count) {
                $dl = $ses.CreateUpdateDownloader(); $dl.Updates = $go; [void]$dl.Download()
                $in = $ses.CreateUpdateInstaller(); $in.Updates = $go; if ($in.Install().RebootRequired) { $script:S.restart = $true }
                & pnputil.exe /scan-devices | Out-Null; Start-Sleep -Seconds 8
            }
        } catch { Say "Windows Update driver search failed: $($_.Exception.Message)" }
        $still = @(Get-BadDevices | ForEach-Object { $_.PNPDeviceID })
        foreach ($m in @($miss | Where-Object { $still -contains $_.PNPDeviceID })) { try { [void](Install-FromCatalog $m) } catch { Say "Catalog: $($_.Exception.Message)" } }
    }
    $end = @(Get-BadDevices); $endIds = @($end | ForEach-Object { $_.PNPDeviceID })
    $fixed = @($bad | Where-Object { $endIds -notcontains $_.PNPDeviceID } | ForEach-Object { $_.Name })
    $msg = $(if ($fixed.Count) { "Installed: $($fixed -join ', ')" } else { '' })
    if ($end.Count) { "WARN: $(if ($msg) { "$msg. " })Still a problem: $((@($end | ForEach-Object { "$($_.Name) (code $($_.ConfigManagerErrorCode))" })) -join ', ')" } else { $msg }
}
function Step-Drive {
    $parts = @(); $bad = @()
    $pred = @(try { Get-CimInstance -Namespace root\wmi -ClassName MSStorageDriver_FailurePredictStatus -OperationTimeoutSec 20 -ErrorAction Stop | Where-Object { $_.PredictFailure } } catch { })
    foreach ($d in @(Get-PhysicalDisk -ErrorAction SilentlyContinue | Where-Object { "$($_.BusType)" -ne 'USB' })) {
        $r = $null; try { $r = $d | Get-StorageReliabilityCounter -ErrorAction Stop } catch { }
        $kind = $(if ("$($d.BusType)" -eq 'NVMe') { 'NVMe SSD' } elseif ("$($d.MediaType)" -in 'SSD', 'HDD') { "$($d.MediaType)" } else { 'drive' })
        $x = "$($d.FriendlyName) ($(Format-Size $d.Size) $kind): $($d.HealthStatus)"
        if ($r -and $r.Wear -ne $null -and $kind -ne 'HDD') { $x += ", $($r.Wear)% of its life used"; if ([int]$r.Wear -ge 80) { $bad += "$($d.FriendlyName) is $($r.Wear)% worn" } }
        if ($r -and [int]$r.Temperature -gt 0) { $x += ", $($r.Temperature) C"; if ([int]$r.Temperature -ge 70) { $bad += "$($d.FriendlyName) is running hot" } }
        if ($r -and [int64]$r.ReadErrorsUncorrected -gt 0) { $bad += "$($d.FriendlyName) has $($r.ReadErrorsUncorrected) read errors" }
        if ("$($d.HealthStatus)" -ne 'Healthy') { $bad += "$($d.FriendlyName) reports $($d.HealthStatus)" }
        if ($kind -eq 'HDD') { Add-Note 'tip' 'This computer uses an older spinning hard drive. A solid-state drive is usually the biggest speed upgrade you can make.' }
        Say $x; $parts += $x
    }
    if ($pred.Count) { $bad += 'the drive is predicting its own failure' }
    if (-not $parts.Count) { return 'WARN: Windows could not read the drive health' }
    if ($bad.Count) { Add-Note 'bad' "Drive warning: $($bad -join '; '). Back up important files right away and ask us about a replacement."; "WARN: $($bad -join '; ') | $($parts -join '; ')" } else { $parts -join '; ' }
}
function Get-Events([hashtable]$f, [int]$max = 200) { try { @(Get-WinEvent -FilterHashtable $f -MaxEvents $max -ErrorAction Stop) } catch { @() } }
function Step-Memory {
    $since = (Get-Date).AddDays(-30)
    $bc = @(Get-Events @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-WER-SystemErrorReporting'; Id = 1001; StartTime = $since } 50)
    $codes = @($bc | ForEach-Object { if ("$($_.Message)" -match '0x([0-9a-fA-F]{8})') { '0x' + $Matches[1].TrimStart('0').ToUpper() } })
    $ramish = @($codes | Where-Object { $_ -in '0x1A', '0x4E', '0x19', '0x12B', '0x50' })
    $whea = @(Get-Events @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-WHEA-Logger'; StartTime = $since; Level = 1, 2, 3 } 100)
    $wMem = @($whea | Where-Object { $_.Id -eq 47 -or "$($_.Message)" -match 'Memory' })
    $ntfs = @(Get-Events @{ LogName = 'System'; ProviderName = 'Ntfs', 'Microsoft-Windows-Ntfs'; Id = 55; StartTime = $since } 50)
    $off = @(Get-Events @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-Kernel-Power'; Id = 41; StartTime = $since } 50)
    $test = Get-Events @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-MemoryDiagnostics-Results'; Id = 1201, 1202 } 1 | Select-Object -First 1
    $x = @()
    if ($bc.Count) { $x += "$($bc.Count) blue screen(s) in 30 days ($((@($codes | Sort-Object -Unique)) -join ', '))" }
    if ($whea.Count) { $x += "$($whea.Count) hardware error report(s)" }
    if ($ntfs.Count) { $x += "$($ntfs.Count) file-system corruption event(s)" }
    if ($off.Count -gt $bc.Count) { $x += "$($off.Count) unexpected shutdown(s)" }
    if ($test) { $x += $(if ($test.Id -eq 1202) { "Windows memory test FAILED $($test.TimeCreated.ToString('d'))" } else { "Windows memory test passed $($test.TimeCreated.ToString('d'))" }) }
    if ($test -and $test.Id -eq 1202) { Add-Note 'bad' 'The Windows memory test found errors. The memory (RAM) likely needs to be replaced.' }
    elseif ($wMem.Count -or $ramish.Count -ge 2) { Add-Note 'look' 'The crash history has signs that can point to bad memory (RAM) or a bad driver.' }
    if ($bc.Count -or $whea.Count -or $ntfs.Count -or ($test -and $test.Id -eq 1202)) { "WARN: $($x -join '; ')" } elseif ($x.Count) { "No blue screens. $($x -join '; ')" } else { 'No blue screens or hardware errors in the last 30 days' }
}
function Step-Startup {
    $n = @(Get-CimInstance Win32_StartupCommand -OperationTimeoutSec 30 -ErrorAction SilentlyContinue | Where-Object { $_.Name -and $_.Name -ne 'desktop' } | ForEach-Object { $_.Name } | Sort-Object -Unique)
    foreach ($i in $n) { Say "Starts with Windows: $i" }
    if ($n.Count) { "$($n.Count) programs start with Windows: $($n -join ', ')" } else { 'No extra programs start with Windows' }
}
function Clear-OldFiles([string]$dir, [datetime]$before) {
    # walks the folder without following links, so nothing outside it can be touched
    [int64]$sum = 0; $stack = New-Object Collections.Stack
    if (-not (Test-Path -LiteralPath $dir)) { return 0 }
    $stack.Push((New-Object IO.DirectoryInfo $dir))
    while ($stack.Count) {
        $d = $stack.Pop(); if ($d.Attributes -band [IO.FileAttributes]::ReparsePoint) { continue }
        try { foreach ($s in $d.GetDirectories()) { $stack.Push($s) } } catch { }
        $files = @(); try { $files = $d.GetFiles() } catch { }
        foreach ($f in $files) { if ($f.LastWriteTime -lt $before) { $len = $f.Length; try { if ($f.IsReadOnly) { $f.IsReadOnly = $false }; $f.Delete(); $sum += $len } catch { } } }
    }
    $sum
}
function Step-Temp {
    $cut = (Get-Date).AddDays(-2); [int64]$sum = 0; $skip = @()
    Say 'Windows temp folder'; $sum += Clear-OldFiles "$env:windir\Temp" $cut
    $ch = [bool](Get-Process chrome -ErrorAction SilentlyContinue); $ed = [bool](Get-Process msedge -ErrorAction SilentlyContinue)
    if ($ch) { $skip += 'Chrome' }; if ($ed) { $skip += 'Edge' }
    foreach ($u in Get-UserFolders) {
        Say "Temp files and browser cache for $($u.Name)"
        $sum += Clear-OldFiles "$($u.FullName)\AppData\Local\Temp" $cut
        foreach ($b in @(@($ch, 'Google\Chrome'), @($ed, 'Microsoft\Edge'))) { if ($b[0]) { continue }
            foreach ($p in @(Resolve-Path "$($u.FullName)\AppData\Local\$($b[1])\User Data\*\Cache\Cache_Data" -ErrorAction SilentlyContinue)) { $sum += Clear-OldFiles $p.Path $cut } }
    }
    $script:S.freed = [int64]$script:S.freed + $sum
    "$(Format-Size $sum) removed$(if ($skip.Count) { " (cache skipped for open browsers: $($skip -join ', '))" })"
}
function Step-Dism {
    Say 'DISM is checking the Windows image (this can sit still for a few minutes)'
    $r = Invoke-Tool "$env:windir\System32\dism.exe" @('/Online', '/Cleanup-Image', '/RestoreHealth', '/English') 90 'Windows image repair'
    if ($r.TimedOut) { return 'WARN: stopped after 90 minutes' }
    if ($r.Code -eq 3010) { $script:S.restart = $true }
    if ($r.Code -in 0, 3010) { 'Windows image is healthy' } else { "WARN: DISM finished with code $($r.Code) - the image may need a manual repair" }
}
function Step-Sfc {
    Say 'Checking protected Windows files'
    $r = Invoke-Tool "$env:windir\System32\sfc.exe" @('/scannow') 90 'System file check'
    if ($r.TimedOut) { return 'WARN: stopped after 90 minutes' }
    if ($r.Text -match 'did not find any integrity violations') { 'No damaged files found' }
    elseif ($r.Text -match 'successfully repaired') { 'Found damaged Windows files and repaired them' }
    elseif ($r.Text -match 'unable to fix') { 'WARN: found damaged files it could not repair' }
    elseif ($r.Text -match 'system repair pending') { $script:S.restart = $true; 'WARN: Windows needs a restart before this check can run' }
    else { "WARN: the check did not complete (code $($r.Code))" }
}
function Step-Cleanup {
    $cats = 'Active Setup Temp Folders', 'Delivery Optimization Files', 'Downloaded Program Files', 'Internet Cache Files', 'Old ChkDsk Files', 'Setup Log Files', 'Temporary Files',
        'Temporary Setup Files', 'Thumbnail Cache', 'Update Cleanup', 'Windows Upgrade Log Files', 'D3D Shader Cache'
    $before = Get-Free; $late = @()
    foreach ($c in $cats) { $k = Join-Path $CleanKey $c; if (Test-Path $k) { New-ItemProperty $k -Name $CleanFlag -Value 2 -PropertyType DWord -Force | Out-Null } }
    Say 'Windows Disk Cleanup (Downloads, Recycle Bin and Windows.old are left alone)'
    try { if ((Invoke-Tool "$env:windir\System32\cleanmgr.exe" @('/sagerun:98') 45 'Disk Cleanup').TimedOut) { $late += 'Disk Cleanup was stopped after 45 minutes' } }
    finally { foreach ($c in $cats) { Remove-ItemProperty (Join-Path $CleanKey $c) -Name $CleanFlag -ErrorAction SilentlyContinue } }
    Say 'Clearing out replaced Windows update files'
    $r = Invoke-Tool "$env:windir\System32\dism.exe" @('/Online', '/Cleanup-Image', '/StartComponentCleanup', '/English') 60 'Update file cleanup'
    if ($r.TimedOut) { $late += 'update cleanup was stopped after 60 minutes' } elseif ($r.Code -eq 3010) { $script:S.restart = $true } elseif ($r.Code -ne 0) { $late += "update cleanup returned code $($r.Code)" }
    # no [math]::Max here: Windows PowerShell 5.1 treats it as a small whole number and fails above 2 GB
    [int64]$f = (Get-Free) - $before; if ($f -lt 0) { $f = 0 }; $script:S.freed = [int64]$script:S.freed + $f
    if ($late.Count) { "WARN: $(Format-Size $f) freed; $($late -join '; ')" } else { "$(Format-Size $f) freed" }
}
function Step-Scan {
    if ((Get-DefMode) -ne 'Normal') { $n = @(Get-AvNames | Where-Object { $_.On } | ForEach-Object { $_.Name }) -join ', '; return "SKIP: Defender is not the active antivirus$(if ($n) { " ($n is)" }) - run that program's own full scan" }
    $kind = $script:S.scan; $t0 = Get-Date
    Say "Defender $($kind.ToLower()) scan started$(if ($kind -eq 'Full') { ' - this is the long one, often 1 to 3 hours. Defender does not report a percentage.' })"
    $r = Invoke-Tool "$env:ProgramFiles\Windows Defender\MpCmdRun.exe" @('-Scan', '-ScanType', $(if ($kind -eq 'Full') { '2' } else { '1' })) 480 "$kind scan"
    if ($r.TimedOut) { & "$env:ProgramFiles\Windows Defender\MpCmdRun.exe" -Scan -Cancel | Out-Null; return "WARN: the $($kind.ToLower()) scan was stopped after 8 hours" }
    $st = Get-MpComputerStatus; $end = $(if ($kind -eq 'Full') { $st.FullScanEndTime } else { $st.QuickScanEndTime })
    $hit = @(Get-Detections $t0); $script:S.threats = $hit.Count; $names = (@($hit | ForEach-Object { $_.Name } | Sort-Object -Unique)) -join ', '
    if ($hit.Count) {
        $bad = @($hit | Where-Object { -not $_.Handled })
        if ($bad.Count) { Add-Note 'bad' "The virus scan found something it could not remove: $names."; return "WARN: found and could NOT remove: $names" }
        Add-Note 'look' "The virus scan found and removed: $names. If anyone entered passwords or bank details recently, change those passwords."
        return "WARN: found and removed: $names"
    }
    if (-not $end -or $end -lt $t0.AddMinutes(-1)) { return "WARN: Windows did not confirm that the $($kind.ToLower()) scan finished (code $($r.Code))" }
    "$kind scan finished, no threats found"
}
function Step-Updates {
    $q = (New-Object -ComObject Microsoft.Update.Session).CreateUpdateSearcher()
    $n = @($q.Search("IsInstalled=0 and IsHidden=0 and Type='Software'").Updates | Where-Object { $_.Title -notmatch 'Preview|Security Intelligence|Definition Update' } | ForEach-Object { $_.Title })
    foreach ($i in $n) { Say "Waiting: $i" }
    if ($n.Count) { "WARN: $($n.Count) waiting: $($n -join '; ')" } else { 'Windows is up to date' }
}
function Step-Final {
    $w = @(); $ok = @()
    $av = @(Get-AvNames | Where-Object { $_.On }); if ($av.Count) { $ok += "$($av[0].Name) on" } else { $w += 'no active antivirus'; Add-Note 'bad' 'No active antivirus was found on this computer.' }
    $fw = @(Get-NetFirewallProfile -PolicyStore ActiveStore -ErrorAction SilentlyContinue | Where-Object { "$($_.Enabled)" -ne 'True' })
    if ($fw.Count) { $w += "firewall off ($(($fw | ForEach-Object { $_.Name }) -join ', '))" } else { $ok += 'firewall on' }
    $d = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='$env:SystemDrive'"; $p = [math]::Round(100 * $d.FreeSpace / $d.Size)
    if ($p -lt 10) { $w += "low disk space ($p% free)"; Add-Note 'look' "The drive is almost full ($(Format-Size $d.FreeSpace) free)." } else { $ok += "$(Format-Size $d.FreeSpace) free" }
    $b = @(Get-BadDevices); if ($b.Count) { $w += "$($b.Count) device(s) with driver problems" } else { $ok += 'no driver problems' }
    if (Test-RestartNeeded) { $script:S.restart = $true }
    $c = Get-CimInstance Win32_ComputerSystem; $o = Get-CimInstance Win32_OperatingSystem
    $script:S.facts = [pscustomobject]@{ Model = "$($c.Manufacturer) $($c.Model)".Trim(); Processor = "$(@(Get-CimInstance Win32_Processor)[0].Name)".Trim() -replace '\s+', ' '
        Memory = "$([math]::Round($c.TotalPhysicalMemory / 1GB)) GB"; Windows = "$($o.Caption -replace '^Microsoft ', '') (build $($o.BuildNumber))"; Storage = "$(Format-Size $d.FreeSpace) free of $(Format-Size $d.Size)" }
    if ($w.Count) { "WARN: $($w -join '; ')" } else { $ok -join ', ' }
}

# ---------------------------------------------------------------- report
function Enc($t) { [Net.WebUtility]::HtmlEncode([string]$t) }
function Write-Report {
    $s = $script:S; $dt = [datetime]$s.started
    $bad = @($s.steps | Where-Object { $_.status -eq 'fail' }).Count + @($s.notes | Where-Object { $_.level -eq 'bad' }).Count
    $warn = @($s.steps | Where-Object { $_.status -eq 'warn' }).Count; $good = @($s.steps | Where-Object { $_.status -eq 'ok' }).Count; $skipN = $s.steps.Count - $good - $warn - @($s.steps | Where-Object { $_.status -eq 'fail' }).Count
    $cls = $(if ($bad) { 'r' } elseif ($warn) { 'a' } else { 'g' })
    $head = $(if ($bad) { 'Service finished - something needs attention' } elseif ($warn) { 'Service finished' } else { 'Service finished - all clear' })
    $sub = $(if ($bad -or $warn) { "$good of $($s.steps.Count) checks came back clean. The highlighted ones are explained below." } elseif ($skipN) { "$good checks came back clean, $skipN skipped." } else { "All $($s.steps.Count) checks came back clean." })
    $lab = @{ ok = 'Done'; warn = 'Take a look'; fail = 'Did not finish'; skip = 'Skipped'; wait = 'Not run'; run = 'Not finished' }
    $col = @{ ok = 'g'; warn = 'a'; fail = 'r'; skip = 'n'; wait = 'n'; run = 'n' }
    $rows = ($s.steps | ForEach-Object { "<div class='it'><span class='dot $($col[$_.status])'></span><div class='tx'><b>$(Enc $_.name)</b><p>$(Enc $_.about)</p><p class='res'>$(Enc $_.detail)</p></div><div class='st $($col[$_.status])'>$($lab[$_.status])<small>$(if ($_.secs) { Format-Secs $_.secs })</small></div></div>" }) -join "`n"
    $nt = @{ bad = 'r'; look = 'a'; tip = 'b' }
    $all = @($s.notes); if ($s.restart) { $all += [pscustomobject]@{ level = 'look'; text = 'Restart the computer once to finish the changes made during this service.' } }
    $notes = ($all | ForEach-Object { "<div class='nt $($nt[$_.level])'>$(Enc $_.text)</div>" }) -join ''
    $job = ''
    if ($s.problem) { $job += "<div><div class='k'>What it came in for</div><p>$(Enc $s.problem)</p></div>" }
    if ($s.work) { $job += "<div><div class='k'>What we did</div><p>$(Enc $s.work)</p></div>" }
    if ($job) { $job = "<div class='tile job'>$job</div>" }
    $facts = ''; if ($s.facts) { $facts = "<div class='tile facts'>" + (($s.facts.PSObject.Properties | ForEach-Object { "<div><div class='k'>$($_.Name)</div>$(Enc $_.Value)</div>" }) -join '') + '</div>' }
    $threats = $(if ([int]$s.threats -ge 0) { "$($s.threats)" } else { '&ndash;' })
    $json = ($s | ConvertTo-Json -Depth 6 -Compress).Replace('<', '\u003c')
    $html = @"
<!DOCTYPE html>
<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>$Company Service Report - $(Enc $s.pc)</title>
<style>
:root{--bg:#0a0d14;--tile:#121823;--line:#1e2633;--ink:#e8ecf3;--mut:#9aa4b6;--g:#34d399;--a:#fbbf24;--r:#f87171;--n:#6b7589;--b:#60a5fa;color-scheme:dark}
*{box-sizing:border-box;margin:0;padding:0}
body{background:var(--bg);color:var(--ink);font:14.5px/1.5 "Segoe UI Variable Text","Segoe UI",system-ui,sans-serif;padding:28px 20px;-webkit-print-color-adjust:exact;print-color-adjust:exact}
.wrap{max-width:900px;margin:0 auto}
.top{display:flex;justify-content:space-between;align-items:center;gap:20px;margin-bottom:20px}.top img{width:190px;height:auto}.top div{text-align:right;color:var(--mut);font-size:13px}.top b{color:var(--ink);font-size:15px;display:block}
.tile{background:var(--tile);border:1px solid var(--line);border-radius:16px;padding:20px 22px;margin-bottom:14px}
.hero{display:flex;gap:20px;align-items:center}.hero svg{width:54px;height:54px;flex:none}.hero h1{font-size:24px;line-height:1.25;font-weight:700}.hero p{color:var(--mut);margin-top:3px}
.nums{display:grid;grid-template-columns:repeat(4,1fr);text-align:center}.nums b{display:block;font-size:26px;font-weight:650}.nums span{color:var(--mut);font-size:12.5px}
.k{color:var(--mut);font-size:12.5px;font-weight:600;margin-bottom:2px}.job{display:grid;gap:14px}.job p{white-space:pre-line}
.facts{display:grid;grid-template-columns:repeat(auto-fit,minmax(150px,1fr));gap:14px;font-size:13.5px}
h2{font-size:16px;margin:22px 2px 10px}
.nt{background:var(--tile);border:1px solid var(--line);border-radius:12px;padding:12px 16px;margin-bottom:8px}.nt.r{border-color:var(--r)}.nt.a{border-color:rgba(251,191,36,.55)}
.list{padding:4px 22px}.it{display:flex;gap:14px;padding:14px 0;border-top:1px solid var(--line);break-inside:avoid}.it:first-child{border:0}
.dot{width:9px;height:9px;border-radius:50%;flex:none;margin-top:7px;background:var(--n)}.dot.g{background:var(--g)}.dot.a{background:var(--a)}.dot.r{background:var(--r)}
.tx{flex:1;min-width:0}.tx p{color:var(--mut);font-size:13px}.tx .res{color:var(--ink);font-size:13.5px;margin-top:2px;overflow-wrap:anywhere}
.st{flex:none;text-align:right;font-size:13px;font-weight:600;color:var(--mut)}.st.g{color:var(--g)}.st.a{color:var(--a)}.st.r{color:var(--r)}.st small{display:block;color:var(--mut);font-weight:400;font-size:12px}
.foot{text-align:center;color:var(--mut);font-size:13px;margin-top:22px}.foot b{color:var(--ink)}
@media(max-width:560px){.nums{grid-template-columns:repeat(2,1fr);gap:14px}.top img{width:140px}.hero h1{font-size:20px}}
</style></head><body><div class="wrap">
<div class="top"><img alt="$Company" src="data:image/png;base64,$LogoB64"><div><b>$(Enc $(if ($s.client) { $s.client } else { $s.pc }))</b>Service report &middot; $($dt.ToString('MMMM d, yyyy'))</div></div>
$(if ($s.demo) { "<div class='nt a'>Sample report. This was a practice run and nothing was changed.</div>" })
<div class="tile hero"><svg viewBox="0 0 24 24" fill="none" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" style="stroke:var(--$cls)"><path d="M12 2l8 3v6c0 5-3.4 9.4-8 11-4.6-1.6-8-6-8-11V5l8-3z"/>$(if ($cls -eq 'g') { '<path d="M8.5 12l2.5 2.5 4.5-5"/>' } else { '<path d="M12 8v5"/><path d="M12 16.5h.01"/>' })</svg><div><h1>$head</h1><p>$sub</p></div></div>
<div class="tile nums"><div><b>$good/$($s.steps.Count)</b><span>checks clean</span></div><div><b>$threats</b><span>threats in scan</span></div><div><b>$(Format-Size ([int64]$s.freed))</b><span>space cleaned</span></div><div><b>$(Format-Secs ($(if ($s.finished) { [datetime]$s.finished } else { Get-Date }) - $dt).TotalSeconds)</b><span>service time</span></div></div>
$job
$(if ($notes) { "<h2>Worth knowing</h2>$notes" })
<h2>What was done</h2>
<div class="tile list">
$rows
</div>
$(if ($facts) { "<h2>This computer</h2>$facts" })
<div class="foot"><b>$Company</b> &middot; $Phone &middot; $Site<br>$(Enc $s.pc) &middot; bench service $ToolVersion</div>
</div><script type="application/json" id="swat">$json</script></body></html>
"@
    $rp = Get-ReportPath
    [IO.File]::WriteAllText($rp, $html, (New-Object Text.UTF8Encoding($false)))
    $rp
}

function Start-Run {
    $script:S = Read-State
    if (-not $script:S) { Remove-Tool; return }
    if ($script:S.done -or ((Get-Date) - [datetime]$script:S.started).TotalDays -gt 3) { Remove-Tool; return }
    Set-Awake
    $steps = [ordered]@{ restore = { Step-Restore }; defs = { Step-Defs }; waiting = { Step-Waiting }; junk = { Step-Junk }; drivers = { Step-Drivers }; drive = { Step-Drive }; memory = { Step-Memory }; startup = { Step-Startup }
        temp = { Step-Temp }; dism = { Step-Dism }; sfc = { Step-Sfc }; cleanup = { Step-Cleanup }; scan = { Step-Scan }; updates = { Step-Updates }; final = { Step-Final } }
    foreach ($id in $steps.Keys) {
        if ($script:S.demo) { Invoke-Step $id { foreach ($p in 10, 35, 60, 85, 100) { Say "Practice run: $id at $p%"; Pct $p; Start-Sleep -Milliseconds 900 }; $(if ($id -eq 'updates') { 'WARN: practice result that needs a look' } else { 'Practice result, nothing was changed' }) } }
        else { Invoke-Step $id $steps[$id] }
    }
    $script:S.finished = (Get-Date).ToString('s'); $script:S.overall = 100
    $script:S.done = $true   # saved together with the report path just below
    try { $script:S.report = Write-Report; Say "Report saved: $($script:S.report)" } catch { Say "Could not save the report: $($_.Exception.Message)" }
    $script:S.now = 'Finished'; Save-State
    if ($script:S.report) { Start-Sleep -Seconds 20; Remove-Tool }   # the window has read the final results by now; keep the files if the report failed
}

# ================================================================ STATUS WINDOW
function Start-Window {
    $created = $false; $mtx = New-Object Threading.Mutex($true, 'Local\SWATPC_BenchService', [ref]$created); if (-not $created) { return }
    Add-Type -AssemblyName System.Windows.Forms, System.Drawing
    [Windows.Forms.Application]::EnableVisualStyles()
    Set-Awake -Screen
    function Hex([string]$h) { [Drawing.ColorTranslator]::FromHtml($h) }
    function Fnt([single]$z, [string]$st = 'Regular') { New-Object Drawing.Font('Segoe UI', $z, [Drawing.FontStyle]$st) }
    $script:C = @{ bg = Hex '#0A0D14'; tile = Hex '#121823'; line = Hex '#1E2633'; ink = Hex '#E8ECF3'; mut = Hex '#9AA4B6'; ok = Hex '#34D399'; warn = Hex '#FBBF24'; fail = Hex '#F87171'; run = Hex '#60A5FA'; skip = Hex '#6B7589'; wait = Hex '#3A465A' }
    $script:F = @{ n = Fnt 9.5; s = Fnt 8.5; b = Fnt 9.5 'Bold'; h = Fnt 14 'Bold' }
    $script:Logo = [Drawing.Image]::FromStream((New-Object IO.MemoryStream(, [Convert]::FromBase64String($LogoB64))))
    $script:St = Read-State; $script:LogLen = 0; $script:Opened = $false; $script:Tick = 0; $script:LastSeen = Get-Date

    $win = New-Object Windows.Forms.Form
    $win.Text = 'SWAT PC Bench Service'; $win.ClientSize = New-Object Drawing.Size(1000, 690); $win.StartPosition = 'CenterScreen'; $win.BackColor = $C.bg; $win.ForeColor = $C.ink
    $win.FormBorderStyle = 'FixedSingle'; $win.MaximizeBox = $false; $win.Font = $F.n; $win.AutoScaleMode = 'None'
    $cv = New-Object Windows.Forms.Panel; $cv.SetBounds(0, 0, 1000, 690); $cv.BackColor = $C.bg
    $cv.GetType().GetProperty('DoubleBuffered', [Reflection.BindingFlags]'NonPublic,Instance').SetValue($cv, $true, $null)
    $lg = New-Object Windows.Forms.TextBox; $lg.Multiline = $true; $lg.ReadOnly = $true; $lg.ScrollBars = 'Vertical'; $lg.BorderStyle = 'None'; $lg.BackColor = $C.tile; $lg.ForeColor = $C.mut
    $lg.Font = New-Object Drawing.Font('Consolas', 9); $lg.SetBounds(0, 0, 444, 392); $lg.TabStop = $false
    # the wider box pushes Windows' white scroll bar out of view; the mouse wheel still scrolls
    $lp = New-Object Windows.Forms.Panel; $lp.SetBounds(544, 224, 424, 392); $lp.BackColor = $C.tile; $lp.Controls.Add($lg)
    $bt = New-Object Windows.Forms.Button; $bt.Text = 'Open report'; $bt.FlatStyle = 'Flat'; $bt.FlatAppearance.BorderSize = 0; $bt.BackColor = Hex '#3B82F6'; $bt.ForeColor = [Drawing.Color]::White; $bt.Font = $F.b
    $bt.SetBounds(848, 638, 132, 34); $bt.Visible = $false
    $bt.Add_Click({ if ($script:St.report) { Start-Process $script:St.report } })
    $win.Controls.Add($lp); $win.Controls.Add($bt); $win.Controls.Add($cv)
    $script:Cv = $cv; $script:Lg = $lg; $script:Bt = $bt; $script:Win = $win

    $cv.Add_Paint({
        $g = $_.Graphics; $g.SmoothingMode = 'AntiAlias'; $g.TextRenderingHint = 'ClearTypeGridFit'; $s = $script:St; $C = $script:C; $F = $script:F
        $txt = { param($t, $font, $col, $x, $y, $w, $h, $fl) [Windows.Forms.TextRenderer]::DrawText($g, [string]$t, $font, (New-Object Drawing.Rectangle($x, $y, $w, $h)), $col, [Windows.Forms.TextFormatFlags]("NoPrefix, EndEllipsis, SingleLine, VerticalCenter, NoPadding, $fl")) }
        $box = { param($col, $x, $y, $w, $h) $br = New-Object Drawing.SolidBrush $col; $g.FillRectangle($br, $x, $y, $w, $h); $br.Dispose() }
        $g.DrawImage($script:Logo, (New-Object Drawing.Rectangle(20, 14, 150, [int](150 * $script:Logo.Height / $script:Logo.Width))))
        if (-not $s) { & $txt 'Starting...' $F.h $C.ink 200 20 600 40 'Left'; return }
        $who = $(if ($s.client) { "$($s.client)  -  $($s.pc)" } else { $s.pc })
        & $txt $(if ($s.done) { 'Service finished' } else { 'Service in progress' }) $F.h $C.ink 560 18 420 28 'Right'
        $end = $(if ($s.done -and $s.finished) { [datetime]$s.finished } else { Get-Date })
        & $txt "$who  -  $(Format-Secs ($end - [datetime]$s.started).TotalSeconds)" $F.n $C.mut 400 46 580 22 'Right'
        # overall progress
        & $box $C.tile 20 96 960 78
        $cur = $s.steps | Where-Object { $_.status -eq 'run' } | Select-Object -First 1; $pg = Get-Progress $s
        $left = $(if ($s.done) { $(if ($s.restart) { 'All done. Restart this computer once to finish.' } else { 'All done.' }) } elseif ($cur) { "Step $($pg.Step) of $($s.steps.Count): $($cur.name)  -  $(if ($s.pct -ge 0) { "$($s.pct)% of this step" } else { 'working' }), $(Format-Secs $pg.In) so far" } else { 'Working...' })
        & $txt $left $F.b $C.ink 36 104 760 22 'Left'; & $txt "$($s.overall)% overall" $F.b $C.ink 804 104 160 22 'Right'
        & $txt $(if ($s.done) { 'The report is on the desktop. You can close this window.' } else { $s.now }) $F.s $C.mut 36 126 700 20 'Left'
        if (-not $s.done -and $cur) { & $txt "Estimate: $($pg.Left)" $F.n $C.run 744 126 220 20 'Right' }
        & $box $C.line 36 154 928 8; & $box $(if ($s.done) { $C.ok } else { $C.run }) 36 154 ([int](928 * $s.overall / 100)) 8
        # tasks
        & $box $C.tile 20 186 500 440; & $box $C.tile 532 186 448 440; & $txt 'Live details' $F.b $C.ink 544 194 300 22 'Left'
        $y = 194
        foreach ($x in $s.steps) {
            $col = $C[[string]$x.status]; $br = New-Object Drawing.SolidBrush $col
            if ($x.status -eq 'run' -and ($script:Tick % 2)) { $g.FillEllipse($br, 35, $y + 8, 12, 12) } else { $g.FillEllipse($br, 36, $y + 9, 10, 10) }
            $br.Dispose()
            & $txt $x.name $(if ($x.status -eq 'run') { $F.b } else { $F.n }) $(if ($x.status -eq 'wait') { $C.mut } else { $C.ink }) 56 $y 160 28 'Left'
            $r = $(switch ($x.status) { 'wait' { '' } 'run' { 'Working...' } default { $x.detail } })
            if ($x.status -eq 'run' -and $s.pct -ge 0) { $r = "Working... $($s.pct)%" }
            & $txt $r $F.s $(if ($x.status -in 'warn', 'fail') { $col } else { $C.mut }) 222 $y 228 28 'Left'
            & $txt $(if ($x.secs) { Format-Secs $x.secs }) $F.s $C.mut 452 $y 58 28 'Right'
            $y += 28.4; $y = [int]$y
        }
        & $txt $(if ($s.done) { "Questions? $Company $Phone" } else { "Please leave the computer on and plugged in. Closing this window does not stop the work.   $Company $Phone" }) $F.s $C.mut 20 640 810 30 'Left'
    })
    $tm = New-Object Windows.Forms.Timer; $tm.Interval = 1000
    $tm.Add_Tick({
        $script:Tick++; if ($script:Tick -eq 6) { $script:Win.TopMost = $false }
        try { if ($script:AwakeType) { [void]$script:AwakeType::SetThreadExecutionState($script:AwakeFlags) } } catch { }
        if (-not ($script:St -and $script:St.done)) {
            if (Test-Path $StateFile) { $n = Read-State; if ($n) { $script:St = $n; $script:LastSeen = Get-Date } }
            elseif (((Get-Date) - $script:LastSeen).TotalSeconds -gt 15) { $this.Stop(); $script:Win.Close(); return }   # job was stopped and removed
            $t = Read-Shared $LogFile
            if ($t.Length -gt $script:LogLen) { $script:Lg.AppendText($t.Substring($script:LogLen)); $script:LogLen = $t.Length }
        }
        if ($script:St -and $script:St.done -and -not $script:Opened) {
            $script:Opened = $true
            try { if ($script:AwakeType) { [void]$script:AwakeType::SetThreadExecutionState([uint32]2147483648) }; $script:AwakeType = $null } catch { }   # let it sleep normally again
            if ($script:St.report) { $script:Bt.Visible = $true; try { Start-Process $script:St.report } catch { } }
        }
        $script:Cv.Invalidate()
    })
    # open in front of whatever is on screen, then behave like a normal window
    $win.TopMost = $true; $win.Add_Shown({ $script:Win.Activate() })
    $tm.Start()
    [void]$win.ShowDialog()
    $tm.Dispose(); $mtx.ReleaseMutex()
}

switch ($Mode) { 'Launch' { Start-Launch } 'Run' { Start-Run } 'Window' { Start-Window } 'Status' { Show-Status } 'Stop' { Stop-Job2 } }
