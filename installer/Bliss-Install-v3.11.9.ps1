<#
  Bliss-Install.ps1  -  SWAT PC Bliss installer (run from Level as SYSTEM)

  Installs to C:\Program Files\SWAT PC\ :
    Bliss.ps1          maintenance engine (settings, daily/weekly/monthly work, report)
    SWATPC-Tray.ps1    tray icon (runs inside Windows PowerShell, which Smart App Control trusts)
    SWATPC-Blocked.ps1 warning shown when a blocked program tries to start
    SWATPC-UI.ps1      shared SWAT PC look (colors, branded pop-ups)
    Optional: put logo.png (wide, transparent) in that folder to show your logo in the panel header
    config.ini         the settings below
  Creates a Windows scheduled task "SWAT PC Bliss" (runs daily at noon + 15 min after startup,
  catches up if the PC was off). Then runs first-time setup and prints the results.

  Safe to re-run: re-running updates everything in place (use it to change tier or settings).
  Set the Level script timeout to at least 10 minutes.
  Exit codes: 0 = OK, 1001 = warnings, 1002 = something failed
#>

$BlissVersion = "3.11.9"              # bump this whenever the scripts change

# ======================= CONFIG =======================
# 3.11.9: off switch - "Bliss - Pause" / "Bliss - Resume" Level scripts, plus control.txt on GitHub that every PC reads
#         every 30 min even when Level can't reach it. Level connection fix: if Level is running but not connected while
#         the internet works, Bliss tries fixes one at a time (light fixes after ReachLightMin, bigger ones after ReachHeavyMin).
#         Hidden pause/play button for the client (one click on the version number, next to Repair connection): works with
#         no internet, turns itself back on after ClientPauseHours, and you get an ntfy alert once the PC is online.
# 3.11.6: a Defender full scan starts right away the first time Bliss runs (or on any PC with no full scan in 30 days).
# 3.9.30 / 3.11.5: Bliss installs right away even while SentinelOne is still on the PC (no waiting).
# Order: Bliss first -> then uninstall SentinelOne -> Defender takes over with Bliss already in place.
$Force        = $false               # $true = reinstall even if already up to date
$FullOnboarding = $true              # 3.11.3: new PCs do everything on day one (weekly now; monthly tune-up gently a few minutes after install)

$ClientName   = ""                   # customer's name shown in your alerts, e.g. "Donnel Lester" ("" = use the Windows account name)
$TechName     = "Brent"              # your name, used in "Brent from SWAT PC" messages to the customer
$Tier         = 3                    # 1 = Bliss Protect, 2 = Bliss Plus, 3 = Bliss Complete (Level: BLISS-PROTECT / BLISS-PLUS / BLISS-COMPLETE tag)
$CompanyName  = "SWAT PC"
$PlanName     = "Bliss"
$Phone        = "(661) 327-9282"
$Email        = ""                   # support email shown in the tray menu, "" to hide
$Website      = "https://www.swatpc.com"   # your website, "" to hide
$Hours        = "Mon-Fri 9am-5pm"    # shown to customers
$BusinessDays = "Mon,Tue,Wed,Thu,Fri"
$OpenTime     = "09:00"              # 24-hour, this PC's local time
$CloseTime    = "17:00"

# Live chat (Plus and Complete). Zendesk direct chat link, "" hides the menu item.
#   Dashboard at yoursubdomain.zendesk.com/chat:
#     https://static.zdassets.com/web_widget/latest/liveChat.html?v=10#key=yoursubdomain.zendesk.com
#   Dashboard at dashboard.zopim.com:
#     https://v2.zopim.com/widget/popout.html?key=YOUR_ACCOUNT_KEY
$ChatUrl      = "https://static.zdassets.com/web_widget/latest/liveChat.html?v=10#key=brentvantassel.zendesk.com"

# Remote help (Complete). Blank = find the LogMeIn Calling Card automatically.
$CallingCardPath = ""
$RemoteHelpUrl   = "https://secure.logmeinrescue.com/Customer/Code.aspx"   # fallback if no Calling Card

# Program blocking
$AllowedApps  = ""                   # do NOT block these on this PC, e.g. "TeamViewer.exe,AnyDesk.exe"
$ExtraBlocked = ""                   # extra program names to block, e.g. "badapp.exe"
$ReviewRecentDays = 3                # remote tools already installed when Bliss arrives: the client is asked
                                     # once if they use them; installed within this many days = stays blocked
                                     # until you OK it (scam window)
$RemoveQuickAssist = 1               # 1 = remove Windows Quick Assist (popular with scammers)

# Logo shown in the panel header (downloaded from your website at install). "" = show company name instead
$LogoUrl      = ""

# Instant phone alerts (ntfy app). Remote-help requests, threats and antivirus-off go here. "" to turn off
$PushUrl      = ""   # public copy: the Level loader supplies the alert address
$PushToken    = ""                   # optional ntfy access token (tk_...) once the topic is reserved/protected

# Brand color for the panel header and buttons (hex)
$BrandColor   = "#14213D"

# Web filter agent's Windows service name (e.g. ScoutDNS agent). "" hides the Web filtering line.
$WebFilterService = ""

# Online block list (scam tools + junk apps). Every PC downloads it daily. "" = built-in list only.
$BlockListUrl = "https://raw.githubusercontent.com/BrentVanTassel/bliss-blocklist/refs/heads/main/blocklist.txt"

# Website protection: scam/fake sites won't load and the tray explains why. 0 = off.
$WebProtection = 1
$WebListUrl   = "https://raw.githubusercontent.com/BrentVanTassel/bliss-blocklist/refs/heads/main/websites.txt"

# Quiet Windows: Windows ads, suggestions, sponsored app installs and setup nags off. 0 = leave Windows alone.
$QuietWindows = 1

# Hide Windows Security's own shield by the clock so only the SWAT PC shield shows (Defender stays on). 0 = leave it.
$HideSecurityIcon = 1

# Remove the separate "Microsoft Defender" app (Microsoft 365 add-on with a blue tray icon).
# Defender Antivirus built into Windows is NOT affected. 0 = leave the app.
$RemoveDefenderApp = 1

# Internet filter (DNS): "malware" = scam/malware sites blocked by Cloudflare, Quad9 as backup
#                        "family"  = also blocks adult sites (Cloudflare Families + CleanBrowsing Family)
#                        "off"     = leave DNS automatic
# If the filter ever stops answering, the PC switches back to automatic DNS by itself.
$DnsFilter = "malware"

# Real support numbers shown on the dashboard and in the tray ("" = built-in list only)
$ContactsUrl  = "https://raw.githubusercontent.com/BrentVanTassel/bliss-blocklist/refs/heads/main/contacts.txt"
$HelpUrl      = "https://raw.githubusercontent.com/BrentVanTassel/bliss-blocklist/refs/heads/main/help.txt"
# 3.11.9 off switch that works even when Level can't reach the PC (only you can edit it; it can only pause Bliss)
$ControlUrl   = "https://raw.githubusercontent.com/BrentVanTassel/bliss-blocklist/refs/heads/main/control.txt"
# 3.11.9 Level connection fix: minutes of "internet works but Level is not connected" (PC on and online only)
$ReachLightMin = 120                # light fixes: DNS cache, filter off, proxy/hosts, firewall, restart Level
$ReachHeavyMin = 360                # bigger fixes: reinstall Level, then pause all of Bliss
$ClientPauseHours = 24              # 3.11.9: the client's hidden pause button turns Bliss back on by itself after this long

# ---- Billing notice + walk-in trial (3.10.0) ----
# PUBLIC Stripe links only. NEVER put a Stripe secret/API key (sk_..., rk_...) in this file, the loader or config.ini.
#   Payment Links (one per plan) = new sign-ups (trial PCs). Customer Portal login link = "update your payment method".
# The Level loader can also supply these (its own copies win when they are filled in).
$PayLinkProtect   = "PASTE_PROTECT_PAYMENT_LINK_HERE"     # Stripe Payment Link, Bliss Protect
$PayLinkPlus      = "PASTE_PLUS_PAYMENT_LINK_HERE"        # Stripe Payment Link, Bliss Plus
# (no Complete link: Bliss Complete is sold in person only - clients see the phone number instead)
$BillingPortalUrl = "https://billing.stripe.com/p/login/00w5kwg5p3PAb2S9gkasg00"   # Stripe Customer Portal login link ("My account")
# "Needs Billing" notice: 1 = ask the client to update their payment method. Set by the Level tag BLISS-BILLING.
$Billing          = 0
$BillingNoticeDays = 7               # show the notice at most once every this many days
# Walk-in trial (installed WITHOUT Level - use Bliss-Install-Trial.cmd). Installing through the Level loader ends the trial.
$Trial            = $false
$TrialPlan        = 1                # plan offered at the end: 1 = Protect, 2 = Plus, 3 = Complete (Complete: phone only, no link; the trial itself runs Protect features)
$TrialDays        = 30
$TrialNoticeDays  = 5                # start the sign-up notice this many days before the end
$TrialNoticeEveryDays = 3            # trial notice at most once every this many days
$TrialGraceDays   = 7                # days after the end before Bliss removes itself (never if the Level agent is on the PC)
$EndedGraceDays   = 7                # Level tag BLISS-ENDED: days of "your plan has ended" notice before Bliss removes itself
                                     # (removes right away if the client already clicked Remove Bliss)

# Websites still allowed to show notifications (everything else is blocked)
#   e.g. "[*.]zendesk.com,[*.]zopim.com" on YOUR computer so chat alerts still work
$NotificationAllowList = ""
# ======================================================

$ErrorActionPreference = 'Stop'
$Pf     = if ($env:ProgramW6432) { $env:ProgramW6432 } else { $env:ProgramFiles }
$Dir    = Join-Path $Pf 'SWAT PC'
$Engine = Join-Path $Dir 'Bliss.ps1'
$Exe    = Join-Path $Dir 'SWATPC-Tray.exe'   # old versions only - removed if present
$PS64   = "$env:windir\System32\WindowsPowerShell\v1.0\powershell.exe"
if ([Environment]::Is64BitOperatingSystem -and -not [Environment]::Is64BitProcess) {
    $PS64 = "$env:windir\sysnative\WindowsPowerShell\v1.0\powershell.exe"
}

# Secret code that technician commands must carry (kept from the existing install, otherwise new)
$CommandKey = ''
$oldCfg = Join-Path $Dir 'config.ini'
if (Test-Path $oldCfg) { $m = Select-String -Path $oldCfg -Pattern '^CommandKey=(.+)$' | Select-Object -First 1; if ($m) { $CommandKey = $m.Matches[0].Groups[1].Value.Trim() } }
if (-not $CommandKey) { $CommandKey = -join ((48..57) + (65..90) + (97..122) | Get-Random -Count 20 | ForEach-Object { [char]$_ }) }

# Alert address + token: the Level loader passes them in (the public GitHub copy has them blank).
# If neither this file nor the loader has one, keep what this PC already uses.
if ($env:BLISS_PUSHURL)   { $PushUrl   = $env:BLISS_PUSHURL }
if ($env:BLISS_PUSHTOKEN) { $PushToken = $env:BLISS_PUSHTOKEN }
# Plan, family filter and list source from Level (the loader reads this PC's tags: BLISS-PROTECT,
# BLISS-PLUS, BLISS-COMPLETE, BLISS-FAMILY). No plan tag = keep this PC's current plan (new PC: Protect).
$ListSource = 'github'
if ($env:BLISS_TIER -match '^[123]$') { $Tier = [int]$env:BLISS_TIER }
elseif (Test-Path $oldCfg) {
    $m = Select-String -Path $oldCfg -Pattern '^Tier=([123])\s*$' | Select-Object -First 1
    if ($m) { $Tier = [int]$m.Matches[0].Groups[1].Value }
} elseif ($env:BLISS_LOADER -eq '1') { $Tier = 1 }
if ($env:BLISS_LOADER -eq '1') {
    $ListSource = 'level'
    if ($env:BLISS_FAMILY -eq '1') { $DnsFilter = 'family' }
}
# Stripe links: the loader's copy wins when filled in; otherwise keep the links this PC already has
$LinkEnv = [ordered]@{ PayLinkProtect = 'BLISS_PAYLINK_PROTECT'; PayLinkPlus = 'BLISS_PAYLINK_PLUS'; BillingPortalUrl = 'BLISS_PORTALURL' }
function Test-PublicLink([string]$u) { [bool]($u -match '^https://[^\s"<>]+$' -and $u -notmatch 'PASTE_') }
foreach ($k in $LinkEnv.Keys) {
    $ev = [Environment]::GetEnvironmentVariable($LinkEnv[$k])
    if (Test-PublicLink $ev) { Set-Variable $k $ev; continue }
    if (-not (Test-PublicLink (Get-Variable $k -ValueOnly)) -and (Test-Path $oldCfg)) {
        $m = Select-String -Path $oldCfg -Pattern "^$k=(https://.+)$" | Select-Object -First 1
        if ($m -and (Test-PublicLink $m.Matches[0].Groups[1].Value.Trim())) { Set-Variable $k $m.Matches[0].Groups[1].Value.Trim() }
    }
}
# Billing notice: from the Level tag (BLISS-BILLING); a manual re-run keeps what this PC has
if ($env:BLISS_LOADER -eq '1') { $Billing = if ($env:BLISS_BILLING -eq '1') { 1 } else { 0 } }
elseif (Test-Path $oldCfg) { if (Select-String -Path $oldCfg -Pattern '^Billing=1\s*$' -Quiet) { $Billing = 1 } }
# Trial: installing through Level = a paying client, so the trial ends. A manual re-run keeps an existing trial.
if ($env:BLISS_LOADER -eq '1') { $Trial = $false }
elseif (-not $Trial -and (Test-Path $oldCfg) -and (Select-String -Path $oldCfg -Pattern '^Trial=1\s*$' -Quiet)) {
    $Trial = $true
    $m = Select-String -Path $oldCfg -Pattern '^TrialPlan=([123])\s*$' | Select-Object -First 1
    if ($m) { $TrialPlan = [int]$m.Matches[0].Groups[1].Value }
}
if ($Trial) {
    # new trial run by hand in the shop: ask which plan the customer is trying (Enter = keep the default)
    if (-not (Test-Path $oldCfg) -or -not (Select-String -Path $oldCfg -Pattern '^Trial=1\s*$' -Quiet)) {
        try {
            if ([Environment]::UserInteractive -and $Host.Name -eq 'ConsoleHost') {
                $a = Read-Host "Walk-in trial. Plan to offer at the end: 1 = Protect, 2 = Plus, 3 = Complete [$TrialPlan]"
                if ($a -match '^\s*[123]\s*$') { $TrialPlan = [int]$a.Trim() }
                if (-not $ClientName) { $a = Read-Host "Customer name for your alerts (Enter to skip)"; if ($a) { $ClientName = $a.Trim() } }
            }
        } catch { }
    }
    $Tier = 1; $Billing = 0         # trial runs Protect features; no billing notice
}

foreach ($k in 'PushUrl','PushToken') {
    if (-not (Get-Variable $k -ValueOnly) -and (Test-Path $oldCfg)) {
        $m = Select-String -Path $oldCfg -Pattern "^$k=(.+)$" | Select-Object -First 1
        if ($m) { Set-Variable $k $m.Matches[0].Groups[1].Value.Trim() }
    }
}

# event-log source first, so Level's "remote help" monitor reads OK (not an error) while Bliss waits for SentinelOne
try { if (-not [System.Diagnostics.EventLog]::SourceExists('SWATPC Bliss')) { New-EventLog -LogName Application -Source 'SWATPC Bliss' } } catch { }

# ---------------- SentinelOne check (information only) ----------------
function Test-SentinelOne {
    if (Get-Service -Name 'SentinelAgent','SentinelHelperService','SentinelStaticEngine' -ErrorAction SilentlyContinue) { return $true }
    foreach ($k in 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*','HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*') {
        if (Get-ItemProperty $k -ErrorAction SilentlyContinue | Where-Object { $_.DisplayName -like 'Sentinel Agent*' -or $_.DisplayName -like 'SentinelOne*' }) { return $true }
    }
    return $false
}
if (Test-SentinelOne) { Write-Output "Note: SentinelOne is still installed on $env:COMPUTERNAME - installing Bliss alongside it. Remove SentinelOne next; Defender takes over with Bliss already in place." }

$EngineCode = @'
<#
  Bliss.ps1 - SWAT PC Bliss maintenance engine
  Installed to C:\Program Files\SWAT PC\ by Bliss-Install.ps1. Runs as SYSTEM.

  -Task Setup     apply all protection settings + tray icon
  -Task Daily     re-apply settings, update Defender, junk/scam sweep, encryption + health check + memory health
  -Task Weekly    temp cleanup, startup check, restore point, quick scan
  -Task Monthly   restore point, DISM + SFC repair, disk cleanup, drive health, full scan
  -Task Report    build this month's report
  -Task Quick     TEST: Setup + Daily + Weekly + Report (about 5-10 min)
  -Task All       TEST: everything incl. Monthly repair (30-60 min)
  -Task Auto      what the scheduled task runs: Daily every day, Weekly every 7 days,
                  last month's report + Monthly once a month
  -Task Web       refresh website protection only (used by the Allow website script)
  -Task Apps      re-apply program blocks only (used by the Allow program script)
  -Task Net       internet filter check (every 5 min + on network change; quiet, no log)
  -Task NetFix    Internet quick fix (started from the tray by the client)
  -Task FixPrinter / FixSound / FixUpdates / Checkup   help assistant fixes (started from the tray)
  -Task MemTest  (3.10.1) run only by the one-time 2:30 AM task: boots once into Windows Memory
                  Diagnostic and restarts. Refuses outside 2-5 AM. Booked by the daily memory health check
                  when crash/corruption warning signs reach the limit; the next daily check reads the result.
  -Task Uninstall remove Bliss from this PC
  -Task Pause [-Scope all|dns]  (3.11.9) off switch. all = Bliss stops making changes: internet filter off (DNS automatic),
                  scam-site blocks and program blocks lifted, browser notification block lifted, no maintenance. dns = filter only.
                  Level, LogMeIn and the Level watch are never touched. Also set by control.txt (ControlUrl) on GitHub.
  -Task Resume   (3.11.9) undo Pause (and the Level-fix filter hold) and put protection back
  -Task ClientPause / ClientResume  (3.11.9) the client's hidden pause/play button. Pause = same as Pause all, works offline,
                  turns itself back on after ClientPauseHours; ntfy alert once online. Play only undoes the client's own pause.
  Billing notice + walk-in trial (3.10.0): checked in Setup (so also daily). Billing=1 in config.ini
                  (Level tag BLISS-BILLING) or a trial near/after its end writes billing-notice.json for the tray.
                  An expired, unconverted trial without the Level agent removes itself (same as -Task Uninstall).
  -ShowReport     also copy the report to the Public Desktop (testing)

  Exit codes: 0 = all OK, 1001 = warnings, 1002 = something failed
#>
param(
    [ValidateSet('Setup','Daily','Weekly','Monthly','Report','Quick','All','Auto','Test','Web','Apps','Tray','Net','NetFix','Lists','FixPrinter','FixSound','FixUpdates','Checkup','Upkeep','LevelWatch','RepairLevel','RemoveRequest','CancelTalk','Ended','MemTest','Uninstall','Pause','Resume','ClientPause','ClientResume')]
    [string]$Task = 'Auto',
    [ValidateSet('all','dns')]
    [string]$Scope = 'all',
    [switch]$ShowReport
)

$ErrorActionPreference = 'Stop'
$ProgressPreference    = 'SilentlyContinue'
$Dir    = Split-Path -Parent $MyInvocation.MyCommand.Path
$Data   = Join-Path $env:ProgramData 'SWATPC'
$Source = 'SWATPC Bliss'
$TrayScript    = Join-Path $Dir 'SWATPC-Tray.ps1'
$BlockedScript = Join-Path $Dir 'SWATPC-Blocked.ps1'
$Conhost = "$env:windir\System32\conhost.exe"
$PSExe   = "$env:windir\System32\WindowsPowerShell\v1.0\powershell.exe"
$TrayArgs = "--headless `"$PSExe`" -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$TrayScript`""
New-Item -ItemType Directory -Path $Data, (Join-Path $Data 'reports'), (Join-Path $Data 'events') -Force | Out-Null

# ---------------------------------------------------------------- config
$Cfg = @{}
$cfgFile = Join-Path $Dir 'config.ini'
if (Test-Path $cfgFile) {
    foreach ($line in Get-Content $cfgFile) {
        if ($line -match '^\s*([A-Za-z0-9_]+)\s*=\s*(.*)$') { $Cfg[$Matches[1]] = $Matches[2].Trim() }
    }
}
function Cfg([string]$k, [string]$d = '') { if ($Cfg.ContainsKey($k) -and $Cfg[$k] -ne '') { $Cfg[$k] } else { $d } }
function Split-List([string]$s) { @($s -split '[,;]' | ForEach-Object { $_.Trim() } | Where-Object { $_ }) }

# ---------------------------------------------------------------- lists
# The block list. The built-in copy below is the starting point; the hosted copy (BlockListUrl)
# is downloaded daily and ADDS to it. LogMeIn Rescue and Level are never blocked.
$BuiltInBlockList = @"
# SWAT PC Bliss block list
# Every Bliss PC downloads this file once a day. Edit it, save, and all clients pick it up by tomorrow.
# Lines starting with # are notes. Sections:
#   [scam-tools]  remote-access programs scammers use      program.exe | Friendly name
#   [junk-apps]   junk browsers / adware program files     program.exe | Friendly name
#   [folders]     folder names removed from each user's AppData (Local + Roaming)
#   [program-files] folder names removed from Program Files (only exact, distinctive names)
#   [installed]   names as they appear in Apps > Installed apps; Bliss removes the app's folder
#   [shortcuts]   desktop / Start menu shortcut names to delete (* = anything)
# Sources: Malwarebytes / ThreatDown PUP detections (malwarebytes.com/blog/detections, threatdown.com/threat-detections),
#          tech-support-scam reports (Bitdefender, Push Security, urlscan.io), SWAT PC bench finds.
# Last reviewed: 2026-12-10
# Bump the version on every change (date, plus .2 .3 for more than one change in a day).
Version: 2026.12.14

[scam-tools]
AnyDesk.exe | AnyDesk
UltraViewer_Desktop.exe | UltraViewer
UltraViewer_Service.exe | UltraViewer service
TeamViewer.exe | TeamViewer
TeamViewer_Service.exe | TeamViewer service
TeamViewerQS.exe | TeamViewer QuickSupport
TeamViewer_Desktop.exe | TeamViewer desktop
rustdesk.exe | RustDesk
Supremo.exe | Supremo
SupremoService.exe | Supremo service
AA_v3.exe | Ammyy Admin
AnyViewer.exe | AnyViewer
ScreenConnect.WindowsClient.exe | ScreenConnect
ScreenConnect.ClientService.exe | ScreenConnect service
HopToDesk.exe | HopToDesk
AeroAdmin.exe | AeroAdmin
rutserv.exe | Remote Utilities
rfusclient.exe | Remote Utilities
dwagent.exe | DWService
ToDesk.exe | ToDesk
AweSun.exe | AweSun
IperiusRemote.exe | Iperius Remote
client32.exe | NetSupport Manager

[junk-apps]
OneLaunch.exe | OneLaunch
OneLaunchTray.exe | OneLaunch tray
OneBrowser.exe | OneBrowser
wavebrowser.exe | Wave Browser
SWUpdater.exe | Wave Browser updater
OneStart.exe | OneStart

[folders]
OneLaunch
WaveBrowser
Wavesor
Wavesor Software
OneStart.ai
OneStart
OneBrowser
Blaze Browser
BlazeMedia
Blazer Browser
EPISoftware

[program-files]
Wavesor Software
OneBrowser
OneLaunch
OneStart.ai

[installed]
Wave Browser*
WaveBrowser*
OneLaunch*
OneStart*
OneBrowser*
Shift Browser*
Blaze Browser*
Blazer Browser*
Web Companion*
Restoro*
Reimage*
Outbyte*
PC Accelerate*
Segurazo*
SAntivirus*
DriverFix*
Driver Support*
Driver Booster*
PC App Store*
EpiBrowser*
AdaptBrowser*
Adapt Browser*
PulseBrowser*
Pulse Browser*
Universal Browser*
BitCleaner*
PC HelpSoft*
PCHelpSoft*
ConvertMate*
Calendaromatic*

[shortcuts]
OneLaunch*
Wave Browser*
WaveBrowser*
OneStart*
OneBrowser*
Shift Browser*
Blaze Browser*
Blazer*
EpiBrowser*
Adapt Browser*
Pulse Browser*
"@
# Names the hosted list can never block, whatever it says
$ProtectedExes = @('explorer.exe','svchost.exe','winlogon.exe','csrss.exe','lsass.exe','services.exe','smss.exe','wininit.exe',
    'dwm.exe','taskhostw.exe','sihost.exe','ctfmon.exe','runtimebroker.exe','searchhost.exe','startmenuexperiencehost.exe',
    'powershell.exe','pwsh.exe','cmd.exe','conhost.exe','msiexec.exe','rundll32.exe','regsvr32.exe','mmc.exe','taskmgr.exe',
    'msedge.exe','chrome.exe','firefox.exe','brave.exe','opera.exe','onedrive.exe','msmpeng.exe','securityhealthsystray.exe',
    'level.exe','level-agent.exe','callingcard.exe','lmi_rescue.exe','rescue.exe')
$ProtectedFolders = @('Microsoft','Google','Mozilla','Windows','Packages','Programs','Temp','Apple','Adobe','Intel','NVIDIA',
    'AMD','Dell','HP','Lenovo','Zoom','Discord','Spotify','Steam','Level','SWATPC','SWAT PC','LogMeIn','LogMeIn Rescue','Comms','Microsoft Office')

function Read-BlockList([string]$text, [bool]$untrusted) {
    $r = @{ ScamTools = @(); JunkApps = @(); Folders = @(); ProgramFiles = @(); Installed = @(); Shortcuts = @(); Names = @{}; Version = '' }
    $sec = ''
    foreach ($raw in ($text -split "`r?`n")) {
        $l = $raw.Trim()
        if (-not $l -or $l.StartsWith('#')) { continue }
        if ($l -match '^\[(.+)\]$') { $sec = $Matches[1].ToLower(); continue }
        if (-not $sec -and $l -match '^version\s*[:=]\s*([0-9][0-9.]*)$') { $r.Version = $Matches[1]; continue }
        $parts = $l -split '\|', 2
        $v = $parts[0].Trim()
        if ($v.Length -lt 3 -or $v -match '[\\/:"<>]') { continue }
        switch ($sec) {
            { $_ -in 'scam-tools', 'junk-apps' } {
                if ($v -notmatch '^[\w .()+-]+\.exe$') { continue }
                if ($untrusted -and $ProtectedExes -contains $v.ToLower()) { continue }
                if ($sec -eq 'scam-tools') { $r.ScamTools += $v } else { $r.JunkApps += $v }
                if ($parts.Count -gt 1 -and $parts[1].Trim()) { $r.Names[$v] = $parts[1].Trim() }
            }
            'folders'       { if (-not ($untrusted -and ($ProtectedFolders -contains $v -or $v.Length -lt 4))) { $r.Folders += $v } }
            'program-files' { if (-not ($ProtectedFolders -contains $v -or $v.Length -lt 5)) { $r.ProgramFiles += $v } }
            'installed'     { $lit = $v.Replace('*', ''); if ($lit.Length -ge 6 -and $v -notmatch '^\*' -and -not ($ProtectedFolders | Where-Object { $lit -like "$_*" -or $_ -like "$lit*" })) { $r.Installed += $v } }
            'shortcuts'     { $r.Shortcuts += $v }
        }
    }
    $r
}
$bl = Read-BlockList $BuiltInBlockList $false
$BlockListFile = Join-Path $Data 'blocklist.txt'
# Lists come either straight from GitHub (ListSource=github) or - safer - only from the copies Level
# delivered after checking their fingerprint (ListSource=level, in C:\ProgramData\SWATPC\lists).
$LevelListDir = Join-Path $Data 'lists'
function Get-ListText([string]$url, [string]$name) {
    if ((Cfg 'ListSource' 'github') -eq 'level') {
        $f = Join-Path $LevelListDir $name
        if (Test-Path $f) { return [IO.File]::ReadAllText($f) }
        return $null
    }
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $t = (Invoke-WebRequest -Uri $url -UseBasicParsing -TimeoutSec 30).Content
    if ($t -is [byte[]]) { $t = [Text.Encoding]::UTF8.GetString($t) }
    $t
}
$BlockListInfo = 'built-in list'
$BlockListVersion = $bl.Version
if (Test-Path $BlockListFile) {
    try {
        $h = Read-BlockList (Get-Content $BlockListFile -Raw) $true
        foreach ($k in 'ScamTools', 'JunkApps', 'Folders', 'ProgramFiles', 'Installed', 'Shortcuts') { $bl[$k] = @(@($bl[$k]) + @($h[$k]) | Sort-Object -Unique) }
        foreach ($k in $h.Names.Keys) { $bl.Names[$k] = $h.Names[$k] }
        $BlockListInfo = "online list ($((Get-Item $BlockListFile).LastWriteTime.ToString('MMM d')))"
        if ($h.Version -and $h.Version -gt $BlockListVersion) { $BlockListVersion = $h.Version }
    } catch { }
}
$ScamTools = @($bl.ScamTools); $JunkApps = @($bl.JunkApps); $JunkFolders = @($bl.Folders)
$JunkProgramFiles = @($bl.ProgramFiles); $JunkInstalled = @($bl.Installed); $JunkShortcuts = @($bl.Shortcuts)
$FriendlyNames = $bl.Names

function Update-BlockList {
    $url = Cfg 'BlockListUrl'
    if (-not $url) { return 'Using built-in list (no online list set)' }
    $text = Get-ListText $url 'blocklist.txt'
    if (-not $text) { return 'Waiting for the block list from Level (built-in list in use)' }
    $h = Read-BlockList $text $true
    if (($h.ScamTools.Count + $h.JunkApps.Count) -lt 5) { return "WARN: online list looks wrong - kept the last good copy" }
    Set-Content -Path $BlockListFile -Value $text -Encoding UTF8
    $h2 = Read-BlockList $text $true
    foreach ($k in 'ScamTools', 'JunkApps', 'Folders', 'ProgramFiles', 'Installed', 'Shortcuts') { $script:bl[$k] = @(@($script:bl[$k]) + @($h2[$k]) | Sort-Object -Unique) }
    foreach ($k in $h2.Names.Keys) { $script:FriendlyNames[$k] = $h2.Names[$k] }
    $script:ScamTools = @($script:bl.ScamTools); $script:JunkApps = @($script:bl.JunkApps); $script:JunkFolders = @($script:bl.Folders)
    $script:JunkProgramFiles = @($script:bl.ProgramFiles); $script:JunkInstalled = @($script:bl.Installed); $script:JunkShortcuts = @($script:bl.Shortcuts)
    if ($h2.Version -and $h2.Version -gt $script:BlockListVersion) { $script:BlockListVersion = $h2.Version }
    $State.BlockListCheckedAt = (Get-Date).ToString('s')
    "Scam Defender v$($script:BlockListVersion): $($h2.ScamTools.Count + $h2.JunkApps.Count) programs, $($h2.Installed.Count) apps"
}
# Defender attack surface reduction rules (audit only; Pro/Enterprise feature, ignored on Home)
$AsrIds = @(
    'be9ba2d9-53ea-4cdc-84e5-9b1eeee46550','d4f940ab-401b-4efc-aadc-ad5f3c50688a','3b576869-a4ec-4529-8536-b80a7769e899',
    '75668c1f-73b5-4cf0-bb93-3ecf5cb7cc84','26190899-1602-49e8-8b27-eb1d0a1ce869','92e97fa1-2edf-4476-bdd6-9dd0b4dddc7b',
    'd3e037e1-3eb8-44c8-a917-57927947596d','5beb7efe-fd9a-4556-801d-275e5ffc04cc','7674ba52-37eb-4a4f-a9a1-f0f9a1619a2c',
    '9e6c4e1f-7d60-472f-ba1a-a39ef669e4b2','e6db77e5-3df2-4cf1-b95a-636979351e5b','b2b3f03d-6a65-4f7b-a9c7-1c7ef74a9ba4',
    '56a863a9-875e-4185-98a7-b882c64b5ce5','c1db55ab-c21a-4637-bb3f-a12568109d35'
)
$IfeoRoots = @(
    'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options',
    'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows NT\CurrentVersion\Image File Execution Options'
)

# ---------------------------------------------------------------- helpers
function Ensure-Key([string]$p) { if (-not (Test-Path $p)) { New-Item -Path $p -Force | Out-Null } }
function Set-Reg([string]$p, [string]$n, $v, [string]$t = 'String') {
    Ensure-Key $p
    New-ItemProperty -Path $p -Name $n -Value $v -PropertyType $t -Force | Out-Null
}
function Read-Json([string]$path) {
    if (Test-Path $path) { try { return (Get-Content $path -Raw | ConvertFrom-Json) } catch { } }
    return $null
}
function Send-Push([string]$Title, [string]$Msg, [string]$Priority = 'high', [string]$Tags = 'warning') {
    $url = Cfg 'PushUrl'
    if (-not $url) { return }
    # 3.9.28: two Bliss tasks running at once used to send the same alert twice. One sender at a time,
    # and an identical title+message within 30 minutes is skipped.
    $mx = $null
    try {
        $mx = New-Object System.Threading.Mutex($false, 'Global\SWATPC-Bliss-Push')
        try { [void]$mx.WaitOne(20000) } catch [System.Threading.AbandonedMutexException] { }
        $sentFile = Join-Path $Data 'push-sent.txt'
        $key = [BitConverter]::ToString([Security.Cryptography.SHA1]::Create().ComputeHash([Text.Encoding]::UTF8.GetBytes("$Title|$Msg"))).Replace('-', '')
        $now = Get-Date
        $recent = @(Get-Content $sentFile -ErrorAction SilentlyContinue | Where-Object { $_ -match '^(\S+) (\S+)$' -and ($now - [datetime]$Matches[1]).TotalMinutes -lt 30 })
        if ($recent | Where-Object { $_.EndsWith(" $key") }) { return }
        @($recent + "$($now.ToString('s')) $key") | Set-Content $sentFile -Encoding ASCII
    } catch { }
    finally { if ($mx) { try { $mx.ReleaseMutex() } catch { }; $mx.Dispose() } }
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        Invoke-RestMethod -Method Post -Uri $url -Body ([Text.Encoding]::UTF8.GetBytes($Msg)) -TimeoutSec 15 `
            -Headers $(if (Cfg 'PushToken') { @{ Title = $Title; Priority = $Priority; Tags = $Tags; Authorization = "Bearer $(Cfg 'PushToken')" } } else { @{ Title = $Title; Priority = $Priority; Tags = $Tags } }) | Out-Null
    } catch { }
}
function Log-Event([int]$Id, [string]$Type, [string]$Msg) {
    try { Write-EventLog -LogName Application -Source $Source -EventId $Id -EntryType $Type -Message $Msg } catch { }
    $who = Cfg 'ClientName' ''
    $label = if ($who) { "$who ($env:COMPUTERNAME)" } else { $env:COMPUTERNAME }
    if ($Id -eq 3000) { Send-Push "Bliss ALERT: $label" $Msg 'urgent' 'rotating_light' }
    elseif ($Id -eq 2100) { Send-Push "Bliss: $label" $Msg 'high' 'lock' }
    elseif ($Id -eq 3003) { Send-Push "Bliss: threat keeps coming back - $label" $Msg 'high' 'repeat' }
}
function Get-FreeBytes {
    [int64](Get-CimInstance -OperationTimeoutSec 20 Win32_LogicalDisk -Filter "DeviceID='$env:SystemDrive'").FreeSpace
}
function HtmlEnc($s) { [System.Net.WebUtility]::HtmlEncode([string]$s) }
function Get-TrayProcs {
    @(Get-CimInstance -OperationTimeoutSec 20 Win32_Process -Filter "Name='powershell.exe'" -ErrorAction SilentlyContinue | Where-Object { $_.CommandLine -like '*SWATPC-Tray.ps1*' })
}
function Stop-Tray {
    foreach ($p in Get-TrayProcs) { Invoke-CimMethod -InputObject $p -MethodName Terminate -ErrorAction SilentlyContinue | Out-Null }
    foreach ($p in @(Get-CimInstance -OperationTimeoutSec 20 Win32_Process -Filter "Name='conhost.exe'" -ErrorAction SilentlyContinue | Where-Object { $_.CommandLine -like '*SWATPC-Tray.ps1*' })) { Invoke-CimMethod -InputObject $p -MethodName Terminate -ErrorAction SilentlyContinue | Out-Null }
    Get-Process -Name 'SWATPC-Tray' -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
}
function Get-SmartAppControl {
    $v = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\CI\Policy' -Name VerifiedAndReputablePolicyState -ErrorAction SilentlyContinue).VerifiedAndReputablePolicyState
    switch ($v) { 1 { 'On' } 2 { 'Evaluation' } 0 { 'Off' } default { 'Not available' } }
}

# ---------------------------------------------------------------- monthly stats
function Get-Stats([string]$ym) {
    $s = Read-Json (Join-Path $Data "stats-$ym.json")
    if (-not $s) { $s = New-Object psobject }
    $defaults = [ordered]@{
        Month = $ym; BytesCleaned = [int64]0; JunkRemoved = @(); RestorePoints = 0; NewStartupItems = @()
        Sfc = ''; Dism = ''; DriveHealth = ''; Health = ''; HealthNotes = @(); Runs = 0; SmartAppControl = ''
        DaysChecked = @(); DefUpdates = 0; Scans = 0
    }
    foreach ($k in $defaults.Keys) {
        if (-not ($s.PSObject.Properties.Name -contains $k)) { $s | Add-Member -NotePropertyName $k -NotePropertyValue $defaults[$k] }
    }
    $s
}
function Save-Progress { try { Save-Stats $Stats; $State | ConvertTo-Json | Set-Content $StateFile -Encoding UTF8 } catch { } }
function Save-Stats($s) { $s | ConvertTo-Json -Depth 5 | Set-Content (Join-Path $Data "stats-$($s.Month).json") -Encoding UTF8 }
function Add-ToList($obj, [string]$prop, $items) { $obj.$prop = @(@($obj.$prop) + @($items) | Where-Object { $_ }) }

$Stats = Get-Stats (Get-Date -Format 'yyyy-MM')

# ---------------------------------------------------------------- run state (when each schedule last completed)
$StateFile = Join-Path $Data 'state.json'
$State = Read-Json $StateFile
if (-not $State) { $State = New-Object psobject }
foreach ($k in 'LastDailyAt', 'LastWeeklyAt', 'LastMonthlyAt', 'LastReport', 'Onboarded', 'BlockListCheckedAt', 'DeferWeeklyUntil', 'DeferMonthlyUntil',
             'MCycleStart', 'M_Restore', 'M_Drive', 'M_Repair', 'M_Cleanup', 'M_Scan', 'M_ScanStart', 'M_ScanTries', 'OnboardDoneAt', 'LevelReinstallAt', 'LevelKeyWarnAt', 'CancelTalkAt', 'PlanEndedPushed',
             'MemScore', 'MemTestQueuedAt', 'MemTestResult', 'MemTestResultAt', 'MemAlertAt', 'FirstFullScanAt', 'StandbyAcOrig', 'LevelSleepDay', 'LevelSleepCount', 'ControlCheckedAt') {
    if (-not ($State.PSObject.Properties.Name -contains $k)) { $State | Add-Member -NotePropertyName $k -NotePropertyValue '' }
}
function Get-StateTime([string]$k) {
    $t = [datetime]::MinValue
    if ($State.$k -and [datetime]::TryParse([string]$State.$k, [ref]$t)) { $t } else { $null }
}

# ---------------------------------------------------------------- run log (C:\ProgramData\SWATPC\logs)
$LogDir = Join-Path $Data 'logs'
New-Item -ItemType Directory -Path $LogDir -Force | Out-Null
Get-ChildItem $LogDir -Filter '*.log' -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -Skip 40 | Remove-Item -Force -ErrorAction SilentlyContinue
if ($Task -notin 'Net', 'FixPrinter', 'FixSound', 'FixUpdates', 'Checkup', 'Upkeep', 'LevelWatch', 'CancelTalk') { try { Start-Transcript -Path (Join-Path $LogDir ("{0}-{1}.log" -f (Get-Date -Format 'yyyy-MM-dd_HHmm'), $Task)) -Force | Out-Null } catch { } }

# ---------------------------------------------------------------- step runner
$Results = New-Object System.Collections.ArrayList
function Step([string]$Name, [scriptblock]$Body) {
    $status = 'OK'; $detail = ''
    try { Write-Host ("       working: $Name...") -ForegroundColor DarkGray } catch { }
    try {
        $out = & $Body
        $detail = (@($out) | Where-Object { $_ -ne $null } | ForEach-Object { "$_" }) -join '; '
        if ($detail -like 'WARN:*') { $status = 'WARN'; $detail = $detail.Substring(5).Trim() }
    } catch {
        $status = 'FAIL'; $detail = $_.Exception.Message
    }
    [void]$Results.Add([pscustomobject]@{ Step = $Name; Status = $status; Detail = $detail })
    Write-Output ('[{0,-4}] {1,-30} {2}' -f $status, $Name, $detail)
}

# ================================================================ SETUP STEPS

function Set-Branding {
    $name = ((Cfg 'CompanyName' 'SWAT PC') + ' ' + (Cfg 'PlanName' '')).Trim()
    $k = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender Security Center\Enterprise Customization'
    Set-Reg $k 'EnableInApp' 1 'DWord'
    Set-Reg $k 'EnableForToasts' 1 'DWord'
    Set-Reg $k 'CompanyName' $name
    if (Cfg 'Phone')   { Set-Reg $k 'Phone' (Cfg 'Phone') }
    if (Cfg 'Email')   { Set-Reg $k 'Email' (Cfg 'Email') }
    if (Cfg 'Website') { Set-Reg $k 'Url'   (Cfg 'Website') }

    $o = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\OEMInformation'
    Ensure-Key $o
    $mfr = (Get-ItemProperty $o -ErrorAction SilentlyContinue).Manufacturer
    if (-not $mfr) { Set-Reg $o 'Manufacturer' (Cfg 'CompanyName' 'SWAT PC') }
    if (Cfg 'Phone')   { Set-Reg $o 'SupportPhone' (Cfg 'Phone') }
    if (Cfg 'Hours')   { Set-Reg $o 'SupportHours' (Cfg 'Hours') }
    if (Cfg 'Website') { Set-Reg $o 'SupportURL'   (Cfg 'Website') }
    "Contact info set ($name)"
}

function Set-BrowserPolicy {
    $allow = Split-List (Cfg 'NotificationAllowList')
    foreach ($k in 'HKLM:\SOFTWARE\Policies\Google\Chrome', 'HKLM:\SOFTWARE\Policies\Microsoft\Edge', 'HKLM:\SOFTWARE\Policies\BraveSoftware\Brave') {
        Set-Reg $k 'DefaultNotificationsSetting' 2 'DWord'
        $ak = "$k\NotificationsAllowedForUrls"
        if (Test-Path $ak) { Remove-Item $ak -Recurse -Force }
        $i = 1
        foreach ($u in $allow) { Set-Reg $ak "$i" $u; $i++ }
    }
    Set-Reg 'HKLM:\SOFTWARE\Policies\Mozilla\Firefox\Permissions\Notifications' 'BlockNewRequests' 1 'DWord'
    $msg = 'Notification prompts blocked (Chrome, Edge, Brave, Firefox)'
    if ($allow.Count) { $msg += '; allowed: ' + ($allow -join ', ') }
    $msg
}

# ---------------------------------------------------------------- web protection
$WebIp = '127.84.80.1'      # blocked sites point here; the SWAT PC tray listens and shows a notice
$HostsFile = "$env:windir\System32\drivers\etc\hosts"
$WebListFile = Join-Path $Data 'websites.txt'
$HostsBegin = '# >>> SWAT PC Bliss web protection (managed automatically - do not edit) >>>'
$HostsEnd   = '# <<< SWAT PC Bliss web protection <<<'
$WebMaxLines = 20000
# Never blocked, whatever any list says (subdomains included)
$NeverBlockSites = @('microsoft.com','windows.com','windowsupdate.com','live.com','office.com','office.net','microsoftonline.com','bing.com',
    'msn.com','skype.com','outlook.com','google.com','gstatic.com','googleapis.com','youtube.com','gmail.com','apple.com','icloud.com',
    'amazon.com','amazonaws.com','github.com','githubusercontent.com','mozilla.org','firefox.com','cloudflare.com','akamaihd.net',
    'paypal.com','facebook.com','instagram.com','yahoo.com','aol.com','swatpc.com','level.io','logmeinrescue.com','logmein.com',
    'zendesk.com','zdassets.com','zopim.com','ntfy.sh','gov','edu')
$WebListVersion = ''; $WebSiteCount = 0
# 3.11.8: the count is saved, so the tray never shows 'Setting up' after a job that doesn't refresh the list
$WebCountFile = Join-Path $Data 'websites.count'
try { if (Test-Path $WebCountFile) { $wc = (Get-Content $WebCountFile -Raw).Trim() -split '\|'; $WebSiteCount = [int]$wc[0]; if ($wc.Count -gt 1) { $WebListVersion = $wc[1] } } } catch { $WebSiteCount = 0 }
# Sites a tech unblocked on THIS PC only (written by the "Bliss - Allow website" Level script)
$LocalAllowFile = Join-Path $Data 'allow-sites.txt'
function Get-LocalAllow {
    $r = @()
    if (Test-Path $LocalAllowFile) {
        foreach ($raw in (Get-Content $LocalAllowFile -ErrorAction SilentlyContinue)) {
            $l = $raw.Trim().ToLower()
            if ($l -and -not $l.StartsWith('#') -and $l -match '^([a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z][a-z0-9-]{1,62}$') { $r += $l }
        }
    }
    $r
}

function Read-WebList([string]$text) {
    $r = @{ Block = (New-Object System.Collections.Generic.List[string]); Allow = @(); Version = '' }
    $sec = ''
    foreach ($raw in ($text -split "`r?`n")) {
        $l = $raw.Trim().ToLower()
        if (-not $l -or $l.StartsWith('#')) { continue }
        if ($l -match '^\[(.+)\]$') { $sec = $Matches[1]; continue }
        if (-not $sec -and $l -match '^version\s*[:=]\s*([0-9][0-9.]*)$') { $r.Version = $Matches[1]; continue }
        if ($l.Length -gt 253 -or $l -notmatch '^([a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z][a-z0-9-]{1,62}$') { continue }
        if ($sec -eq 'allow') { $r.Allow += $l } elseif ($sec) { $r.Block.Add($l) }
    }
    $r
}
function Remove-HostsSection {
    if (-not (Test-Path $HostsFile)) { return $false }
    $cur = @(Get-Content $HostsFile -ErrorAction SilentlyContinue)
    $keep = New-Object System.Collections.Generic.List[string]; $in = $false; $had = $false
    foreach ($l in $cur) {
        if ($l -eq $HostsBegin) { $in = $true; $had = $true; continue }
        if ($l -eq $HostsEnd) { $in = $false; continue }
        if (-not $in) { $keep.Add($l) }
    }
    if ($had) { Set-Content -Path $HostsFile -Value $keep -Encoding ASCII; Start-Process ipconfig.exe -ArgumentList '/flushdns' -WindowStyle Hidden -Wait | Out-Null }
    $had
}
function Update-WebProtection {
    if ((Cfg 'WebProtection' '1') -ne '1') { [void](Remove-HostsSection); Remove-Item $WebCountFile -Force -ErrorAction SilentlyContinue; $script:WebSiteCount = 0; return 'Off (turned off in settings)' }
    $text = $null; $err = ''
    $url = Cfg 'WebListUrl'
    if ($url) {
        try {
            $text = Get-ListText $url 'websites.txt'
            if (-not $text) { throw 'waiting for the list from Level' }
            $chk = Read-WebList $text
            if ($chk.Block.Count -lt 100) { $text = $null; $err = 'online list looks wrong' } else { Set-Content -Path $WebListFile -Value $text -Encoding UTF8 }
        } catch { $text = $null; $err = $_.Exception.Message }
    }
    if (-not $text -and (Test-Path $WebListFile)) { $text = Get-Content $WebListFile -Raw }
    if (-not $text) { return "WARN: website list not available yet$(if ($err) { " ($err)" })" }
    $w = Read-WebList $text
    $allowSet = New-Object 'System.Collections.Generic.HashSet[string]'
    $localAllow = @(Get-LocalAllow)
    foreach ($a in @($NeverBlockSites + $w.Allow + $localAllow)) { [void]$allowSet.Add($a) }
    $lines = New-Object System.Collections.Generic.List[string]
    $seen = New-Object 'System.Collections.Generic.HashSet[string]'
    $sites = 0
    foreach ($d in $w.Block) {
        $parts = $d.Split('.')
        $skip = $false
        for ($i = 0; $i -lt $parts.Count; $i++) { if ($allowSet.Contains([string]::Join('.', $parts, $i, $parts.Count - $i))) { $skip = $true; break } }
        if ($skip -or -not $seen.Add($d)) { continue }
        $sites++
        $lines.Add("$WebIp $d")
        if ($parts.Count -eq 2 -and $seen.Add("www.$d")) { $lines.Add("$WebIp www.$d") }
        if ($lines.Count -ge $WebMaxLines) { break }
    }
    $script:WebListVersion = $w.Version; $script:WebSiteCount = $sites
    try { Set-Content -Path $WebCountFile -Value "$sites|$($w.Version)" -Encoding ASCII } catch { }
    # rewrite the hosts file only when our section changed
    $cur = @(); if (Test-Path $HostsFile) { $cur = @(Get-Content $HostsFile -ErrorAction Stop) }
    $keep = New-Object System.Collections.Generic.List[string]; $old = New-Object System.Collections.Generic.List[string]; $in = $false
    foreach ($l in $cur) {
        if ($l -eq $HostsBegin) { $in = $true; continue }
        if ($l -eq $HostsEnd) { $in = $false; continue }
        if ($in) { $old.Add($l) } else { $keep.Add($l) }
    }
    $changed = ($old.Count -ne $lines.Count) -or (($old -join "`n") -ne ($lines -join "`n"))
    if ($changed) {
        while ($keep.Count -and -not $keep[$keep.Count - 1].Trim()) { $keep.RemoveAt($keep.Count - 1) }
        $keep.Add(''); $keep.Add($HostsBegin); $keep.AddRange($lines); $keep.Add($HostsEnd)
        $attr = (Get-Item $HostsFile -ErrorAction SilentlyContinue).Attributes
        if ($attr -band [IO.FileAttributes]::ReadOnly) { Set-ItemProperty $HostsFile -Name IsReadOnly -Value $false }
        Set-Content -Path $HostsFile -Value $keep -Encoding ASCII
        Start-Process ipconfig.exe -ArgumentList '/flushdns' -WindowStyle Hidden -Wait | Out-Null
    }
    "Website list v$($w.Version): $sites scam sites blocked$(if ($localAllow.Count) { "; $($localAllow.Count) allowed on this PC" })$(if (-not $changed) { ' (no changes)' })$(if ($err) { "; using saved copy ($err)" })"
}

function Set-SafeBrowsing {
    # Standard level only, and every warning can still be clicked past - just locked so junk can't turn it off
    Set-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' 'SmartScreenEnabled' 1 'DWord'
    Set-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' 'SmartScreenPuaEnabled' 1 'DWord'
    foreach ($k in 'HKLM:\SOFTWARE\Policies\Google\Chrome', 'HKLM:\SOFTWARE\Policies\BraveSoftware\Brave') { Set-Reg $k 'SafeBrowsingProtectionLevel' 1 'DWord' }
    Set-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System' 'EnableSmartScreen' 1 'DWord'
    Set-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System' 'ShellSmartScreenLevel' 'Warn'
    'Edge SmartScreen + Chrome/Brave Safe Browsing (standard) locked on; warnings can still be bypassed'
}

function Set-QuietDefender {
    # Hide Windows Security's routine "scan finished / summary" pop-ups. Critical alerts (threats found, protection off) still show.
    Set-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender Security Center\Notifications' 'DisableEnhancedNotifications' 1 'DWord'
    Set-Reg 'HKLM:\SOFTWARE\Microsoft\Windows Defender Security Center\Notifications' 'DisableEnhancedNotifications' 1 'DWord'
    Set-Reg 'HKLM:\SOFTWARE\Microsoft\Windows Defender Security Center\Virus and threat protection' 'SummaryNotificationDisabled' 1 'DWord'
    Set-Reg 'HKLM:\SOFTWARE\Microsoft\Windows Defender Security Center\Virus and threat protection' 'NoActionNotificationDisabled' 1 'DWord'
    'Routine Windows Security summaries hidden; threat alerts still shown'
}

# ---------------------------------------------------------------- Quiet Windows
# Turns off Windows ads, "suggestions", sponsored app installs and setup nags. Nothing is uninstalled;
# Windows Update, security alerts, Widgets, search and OneDrive itself are left alone.
$QuietUserValues = @(
    # sponsored / suggested apps silently installed (Candy Crush etc.)
    @('Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager', 'SilentInstalledAppsEnabled', 0),
    @('Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager', 'OemPreInstalledAppsEnabled', 0),
    @('Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager', 'PreInstalledAppsEnabled', 0),
    @('Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager', 'PreInstalledAppsEverEnabled', 0),
    # Start menu suggestions + tips
    @('Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager', 'SystemPaneSuggestionsEnabled', 0),
    @('Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager', 'SubscribedContent-338388Enabled', 0),
    @('Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager', 'SoftLandingEnabled', 0),
    @('Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager', 'SubscribedContent-338389Enabled', 0),
    # suggested content in Settings
    @('Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager', 'SubscribedContent-338393Enabled', 0),
    @('Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager', 'SubscribedContent-353694Enabled', 0),
    @('Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager', 'SubscribedContent-353696Enabled', 0),
    # "Welcome / what's new" after updates
    @('Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager', 'SubscribedContent-310093Enabled', 0),
    # lock screen fun facts / tips (the pictures stay)
    @('Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager', 'RotatingLockScreenOverlayEnabled', 0),
    @('Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager', 'SubscribedContent-338387Enabled', 0),
    # "Let's finish setting up your device" (Microsoft 365, OneDrive, Game Pass upsell)
    @('Software\Microsoft\Windows\CurrentVersion\UserProfileEngagement', 'ScoobeSystemSettingEnabled', 0),
    # tips & suggestions notifications
    @('Software\Microsoft\Windows\CurrentVersion\Notifications\Settings\Windows.SystemToast.Suggested', 'Enabled', 0),
    # File Explorer OneDrive / Microsoft 365 ads
    @('Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced', 'ShowSyncProviderNotifications', 0),
    # Windows 11 Start: tips/new-app recommendations + account nag badges
    @('Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced', 'Start_IrisRecommendations', 0),
    @('Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced', 'Start_AccountNotifications', 0),
    # personalised ads
    @('Software\Microsoft\Windows\CurrentVersion\AdvertisingInfo', 'Enabled', 0),
    @('Software\Microsoft\Windows\CurrentVersion\Privacy', 'TailoredExperiencesWithDiagnosticDataEnabled', 0)
)
$QuietEdgeValues = @(
    @('HideFirstRunExperience', 1), @('DefaultBrowserSettingEnabled', 0), @('EdgeShoppingAssistantEnabled', 0),
    @('ShowRecommendationsEnabled', 0), @('PromotionalTabsEnabled', 0), @('SpotlightExperiencesAndRecommendationsEnabled', 0)
)
function Set-UserHiveValues([string]$root) {
    # .NET registry calls so every handle is closed (needed before unloading a hive)
    $n = 0
    foreach ($v in $QuietUserValues) {
        $k = $null
        try {
            $k = [Microsoft.Win32.Registry]::Users.CreateSubKey("$root\$($v[0])")
            if ($k) { $k.SetValue($v[1], [int]$v[2], [Microsoft.Win32.RegistryValueKind]::DWord); $n++ }
        } catch { } finally { if ($k) { $k.Close() } }
    }
    $n
}
function Set-QuietWindows {
    if ((Cfg 'QuietWindows' '1') -ne '1') { return 'Off (turned off in settings)' }
    foreach ($v in $QuietEdgeValues) { Set-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' $v[0] $v[1] 'DWord' }
    # every signed-in user (hives already loaded) - signed-out users get it at their next daily check while signed in
    $users = 0
    $loaded = @([Microsoft.Win32.Registry]::Users.GetSubKeyNames() | Where-Object { $_ -match '^S-1-5-21-[\d-]+$' })
    foreach ($sid in $loaded) { if ((Set-UserHiveValues $sid) -gt 0) { $users++ } }
    # the Default profile, so new Windows accounts start quiet
    $def = 'none'
    $defHive = Join-Path $env:SystemDrive 'Users\Default\NTUSER.DAT'
    if (Test-Path $defHive) {
        $p = Start-Process reg.exe -ArgumentList "load `"HKU\BlissDefault`" `"$defHive`"" -WindowStyle Hidden -Wait -PassThru
        if ($p.ExitCode -eq 0) {
            try { [void](Set-UserHiveValues 'BlissDefault'); $def = 'new accounts too' }
            finally {
                [GC]::Collect(); [GC]::WaitForPendingFinalizers()
                for ($i = 0; $i -lt 5; $i++) {
                    $u = Start-Process reg.exe -ArgumentList 'unload "HKU\BlissDefault"' -WindowStyle Hidden -Wait -PassThru
                    if ($u.ExitCode -eq 0) { break }
                    Start-Sleep -Seconds 1
                }
            }
        }
    }
    "Ads, suggestions + setup nags off for $users signed-in user(s)$(if ($def -ne 'none') { " and $def" }); Edge nags off"
}

# ---------------------------------------------------------------- Internet filter (DNS) + Internet quick fix
# DnsFilter: malware = Cloudflare 1.1.1.2 with Quad9 as backup (two companies, so one outage isn't felt)
#            family  = Cloudflare 1.1.1.3 with CleanBrowsing Family as backup (also blocks adult sites)
#            off     = leave the PC's DNS automatic
# If NO filter server answers (outage, hotel Wi-Fi sign-in page...) the PC goes back to automatic DNS
# so it keeps browsing, and the filter comes back on its own once it answers again.
$DnsGuardFile = Join-Path $Data 'dns-guard.json'
$NetFixFile   = Join-Path $Data 'netfix.json'
function Get-DnsServers([string]$mode) {
    switch ($mode) {
        'family'  { @{ V4 = @('1.1.1.3', '185.228.168.168'); V6 = @('2606:4700:4700::1113', '2a0d:2a00:1::') } }
        'malware' { @{ V4 = @('1.1.1.2', '9.9.9.9');         V6 = @('2606:4700:4700::1112', '2620:fe::fe') } }
        default   { $null }
    }
}
function Get-DnsAdapters {
    @(Get-NetAdapter -Physical -ErrorAction SilentlyContinue | Where-Object {
        $_.Status -ne 'Disabled' -and $_.InterfaceDescription -notmatch 'Bluetooth|VPN|Virtual|TAP-|WireGuard|Hyper-V|VMware|VirtualBox' })
}
function Test-DnsServer([string]$ip) {
    try { [void](Resolve-DnsName -Name 'www.microsoft.com' -Type A -Server $ip -DnsOnly -QuickTimeout -ErrorAction Stop); $true } catch { $false }
}
function Test-IsOurDns($a, $srv) {
    $cur = @((Get-DnsClientServerAddress -InterfaceIndex $a.ifIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue).ServerAddresses)
    ($cur -join ',') -eq ($srv.V4 -join ',')
}
function Reset-AdapterDns {
    foreach ($a in Get-DnsAdapters) { try { Set-DnsClientServerAddress -InterfaceIndex $a.ifIndex -ResetServerAddresses -ErrorAction Stop } catch { } }
}
function Read-DnsGuard {
    $g = Read-Json $DnsGuardFile
    if (-not $g) { $g = New-Object PSObject }
    foreach ($k in 'Applied', 'FallbackAt', 'HoldUntil', 'ReachHoldUntil') { if (-not ($g.PSObject.Properties.Name -contains $k)) { $g | Add-Member -NotePropertyName $k -NotePropertyValue '' } }
    $g
}
function Save-DnsGuard($g) { try { $g | ConvertTo-Json | Set-Content $DnsGuardFile -Encoding UTF8 } catch { } }
function Invoke-Quiet([string]$exe, [string]$argList, [int]$sec) {
    try {
        $p = Start-Process $exe -ArgumentList $argList -WindowStyle Hidden -PassThru
        if (-not $p.WaitForExit($sec * 1000)) { try { $p.Kill() } catch { } }
    } catch { }
}

function Invoke-DnsGuard {
    $mode = (Cfg 'DnsFilter' 'malware').ToLower()
    if ([int](Cfg 'Tier' '1') -lt 2) { $mode = 'off' }   # the internet filter is part of Plus and Complete
    $g = Read-DnsGuard
    $srv = Get-DnsServers $mode
    if (-not $srv) {
        if ($g.Applied) { Reset-AdapterDns; $g.Applied = ''; Save-DnsGuard $g; return 'Off - DNS set back to automatic' }
        return 'Off (turned off in settings)'
    }
    # 3.11.9: paused (Level script / control file), or the Level connection fix turned the filter off for a while
    $hold = ''
    $pz = Get-PauseState
    if ($pz.Scope) { $hold = "Paused ($($pz.Label))" }
    elseif ($g.ReachHoldUntil) {
        $rh = $null; try { $rh = [datetime]$g.ReachHoldUntil } catch { }
        if ($rh -and (Get-Date) -lt $rh) { $hold = "Off until $($rh.ToString('MMM d')) - Level couldn't connect with the filter on" }
        else { $g.ReachHoldUntil = ''; Save-DnsGuard $g }
    }
    if ($hold) {
        if ($g.Applied -or @(Get-DnsAdapters | Where-Object { Test-IsOurDns $_ $srv }).Count) {
            Reset-AdapterDns; [void](Invoke-Quiet 'ipconfig.exe' '/flushdns' 15); $g.Applied = ''; Save-DnsGuard $g
        }
        return $hold
    }
    if ($g.HoldUntil) {
        try { $hu = [datetime]$g.HoldUntil; if ((Get-Date) -lt $hu) { return "Paused after Internet quick fix until $($hu.ToString('h:mm tt'))" } } catch { }
    }
    $adapters = @(Get-DnsAdapters)
    if (-not $adapters.Count) { return 'WARN: no network adapters found' }
    $ok = @($srv.V4 | Where-Object { Test-DnsServer $_ })
    $label = if ($mode -eq 'family') { 'Malware + adult sites' } else { 'Malware sites' }
    if ($ok.Count) {
        $n = 0
        foreach ($a in $adapters) {
            if (-not (Test-IsOurDns $a $srv)) {
                $prev = Get-DnsClientServerAddress -InterfaceIndex $a.ifIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue
                $dhcp = (Get-ItemProperty "HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces\$($a.InterfaceGuid)" -Name NameServer -ErrorAction SilentlyContinue).NameServer
                if ($dhcp) { Log-Event 2412 Information "Internet filter replaced custom DNS ($dhcp) on $($a.Name) ($env:COMPUTERNAME). If that DNS was set on purpose, set DnsFilter=off for this client." }
                try { Set-DnsClientServerAddress -InterfaceIndex $a.ifIndex -ServerAddresses @($srv.V4 + $srv.V6) -ErrorAction Stop; $n++ } catch { }
            }
        }
        if ($n) { Invoke-Quiet 'ipconfig.exe' '/flushdns' 15 }
        $was = $g.FallbackAt
        $g.Applied = $mode; $g.FallbackAt = ''; $g.HoldUntil = ''; Save-DnsGuard $g
        if ($was) { Log-Event 2411 Information "Internet filter answering again on $env:COMPUTERNAME - turned back on ($mode)." }
        return "$label filtered ($($ok.Count) of $($srv.V4.Count) filter servers answering)$(if ($n) { "; set on $n adapter(s)" })"
    }
    # no filter server answers: put the PC back on its normal DNS so it keeps browsing
    $ours = @($adapters | Where-Object { Test-IsOurDns $_ $srv })
    if ($ours.Count) {
        Reset-AdapterDns
        Invoke-Quiet 'ipconfig.exe' '/flushdns' 15
        $g.FallbackAt = (Get-Date).ToString('s'); Save-DnsGuard $g
        Log-Event 2410 Warning "Internet filter servers not answering on $env:COMPUTERNAME - DNS switched to automatic so the client can keep browsing. Bliss turns the filter back on when it answers again."
        Start-Sleep -Seconds 5
        Send-Push "Filter fallback: $env:COMPUTERNAME" "Filter DNS wasn't answering, so this PC was switched to automatic DNS. It switches back by itself." 'low' 'globe_with_meridians'
        return 'WARN: filter servers not answering - switched to automatic DNS for now'
    }
    if ($g.FallbackAt) { return 'Filter waiting - using automatic DNS until the filter answers again' }
    'WARN: filter servers not answering (no internet?) - left as is'
}

function Write-NetFix([string]$status, [string]$msg) {
    try { @{ At = (Get-Date).ToString('s'); Status = $status; Message = $msg } | ConvertTo-Json | Set-Content $NetFixFile -Encoding UTF8 } catch { }
}
function Test-Online {
    try {
        $r = Invoke-WebRequest -Uri 'http://www.msftconnecttest.com/connecttest.txt' -UseBasicParsing -TimeoutSec 8
        return ("$($r.Content)" -match 'Microsoft Connect Test')
    } catch { return $false }
}
function Wait-Online([int]$sec) {
    $end = (Get-Date).AddSeconds($sec)
    do { if (Test-Online) { return $true }; Start-Sleep -Seconds 3 } while ((Get-Date) -lt $end)
    $false
}
function Invoke-NetFix {
    Write-NetFix 'running' 'Fixing your internet connection...'
    $did = New-Object System.Collections.Generic.List[string]
    # 1. DNS cache
    Invoke-Quiet 'ipconfig.exe' '/flushdns' 15; $did.Add('DNS cache cleared')
    # 2. DNS back to automatic; the filter comes back by itself in 30 min if it answers
    Reset-AdapterDns
    $g = Read-DnsGuard; $g.HoldUntil = (Get-Date).AddMinutes(30).ToString('s'); Save-DnsGuard $g
    $did.Add('DNS set to automatic')
    # 3. proxy settings (junk software sometimes sets one and browsing breaks)
    foreach ($sid in @([Microsoft.Win32.Registry]::Users.GetSubKeyNames() | Where-Object { $_ -match '^S-1-5-21-[\d-]+$' })) {
        $k = $null
        try {
            $k = [Microsoft.Win32.Registry]::Users.OpenSubKey("$sid\Software\Microsoft\Windows\CurrentVersion\Internet Settings", $true)
            if ($k) { $k.SetValue('ProxyEnable', 0, [Microsoft.Win32.RegistryValueKind]::DWord); $k.DeleteValue('AutoConfigURL', $false) }
        } catch { } finally { if ($k) { $k.Close() } }
    }
    Invoke-Quiet 'netsh.exe' 'winhttp reset proxy' 15
    $did.Add('proxy cleared')
    $online = Wait-Online 6
    # 4. new IP address
    if (-not $online) {
        Write-NetFix 'running' 'Getting a fresh connection from your router...'
        Invoke-Quiet 'ipconfig.exe' '/release' 30
        Invoke-Quiet 'ipconfig.exe' '/renew' 60
        Invoke-Quiet 'ipconfig.exe' '/flushdns' 15
        $did.Add('IP released + renewed')
        $online = Wait-Online 15
    }
    # 5. restart the network adapter(s)
    if (-not $online) {
        Write-NetFix 'running' 'Restarting your network adapter...'
        foreach ($a in @(Get-DnsAdapters | Where-Object { $_.Status -eq 'Up' -or $_.MediaConnectionState -eq 'Connected' })) {
            try { Restart-NetAdapter -Name $a.Name -Confirm:$false -ErrorAction Stop } catch { }
        }
        $did.Add('network adapter restarted')
        $online = Wait-Online 40
    }
    $summary = $did -join ', '
    $phone = Cfg 'Phone' ''
    if ($online) {
        Write-NetFix 'ok' "Fixed! You're back online."
        Log-Event 2400 Information "Internet quick fix run on $env:COMPUTERNAME - back online. ($summary)"
        Send-Push "Internet quick fix: $env:COMPUTERNAME" "Client ran Internet quick fix - back online. ($summary)" 'low' 'globe_with_meridians'
        return "Back online ($summary)"
    }
    Write-NetFix 'fail' ("Your computer's network settings have been reset, but there's still no internet. The problem is most likely your router or internet provider.`n`nTry this: unplug your modem and router for 30 seconds, plug them back in, and wait 3 minutes." + $(if ($phone) { "`n`nStill down? Call $(Cfg 'CompanyName' 'SWAT PC') at $phone." }))
    Log-Event 2401 Warning "Internet quick fix run on $env:COMPUTERNAME - still offline. ($summary)"
    "WARN: still offline after $summary"
}

# ---------------------------------------------------------------- Help assistant fixes (started from the tray, run as SYSTEM)
# Each fix has its own scheduled task that signed-in users may only START - they can't change
# what it runs. Results go to C:\ProgramData\SWATPC\fix-<name>.json for the tray to read.
$FixTasks = @{ FixPrinter = 'SWAT PC Bliss Fix Printer'; FixSound = 'SWAT PC Bliss Fix Sound'; FixUpdates = 'SWAT PC Bliss Fix Updates'; Checkup = 'SWAT PC Bliss Checkup' }
function Write-FixResult([string]$name, [string]$status, [string]$msg, $findings = @(), [bool]$restart = $false) {
    try {
        [ordered]@{ At = (Get-Date).ToString('s'); Status = $status; Message = $msg; Findings = @($findings); Restart = $restart } |
            ConvertTo-Json -Depth 4 | Set-Content (Join-Path $Data "fix-$name.json") -Encoding UTF8
    } catch { }
    if ($status -ne 'running') {
        try { Add-Content -Path (Join-Path $Data 'events\fixes.log') -Value ("{0}|{1}|{2}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $name, $status) } catch { }
    }
}
function Test-RebootPending {
    (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired') -or
    (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending')
}
function Get-CoName { Cfg 'CompanyName' 'SWAT PC' }

function Invoke-FixPrinter {
    Write-FixResult 'printer' 'running' 'Restarting the printing service...'
    $spool = Join-Path $env:windir 'System32\spool\PRINTERS'
    Stop-Service Spooler -Force -ErrorAction Stop
    $jobs = 0
    foreach ($f in @(Get-ChildItem $spool -File -Force -ErrorAction SilentlyContinue)) {
        if ($f.Extension -eq '.SPL') { $jobs++ }
        try { Remove-Item $f.FullName -Force -ErrorAction Stop } catch { }
    }
    Start-Service Spooler -ErrorAction Stop
    Start-Sleep -Seconds 2
    $msg = "Done! I restarted the printing service$(if ($jobs) { " and cleared $jobs stuck print job$(if ($jobs -ne 1) { 's' })" }). Try printing again."
    # 3.11.8: optional printer drivers waiting in Windows Update (no restart, no firmware)
    Write-FixResult 'printer' 'running' 'Checking Windows Update for printer drivers (a few minutes)...'
    $drv = Install-PrinterDriverUpdates
    if ($drv -like 'ERR:*') { Log-Event 2000 Warning "Printer fix: driver check failed on $env:COMPUTERNAME ($drv)" }
    elseif ($drv) {
        $msg += "`n`nI also installed a printer driver update from Windows Update: $($drv.Split('|')[0])"
        if ($drv -like '*reboot=True') { $msg += ". It finishes after a restart (tonight is fine)." }
        Log-Event 1000 Information "Printer fix installed driver update(s) on $env:COMPUTERNAME: $drv"
    }
    try {
        $gp = Start-Job { @(Get-Printer -ErrorAction Stop | ForEach-Object { [pscustomobject]@{ Name = $_.Name; PrinterStatus = "$($_.PrinterStatus)" } }) }
        if (-not (Wait-Job $gp -Timeout 30)) { Stop-Job $gp; Remove-Job $gp -Force; throw 'Get-Printer hung' }
        $plist = @(Receive-Job $gp); Remove-Job $gp -Force
        $off = @($plist | Where-Object { $_.Name -notmatch 'PDF|XPS|OneNote|Fax' -and "$($_.PrinterStatus)" -match 'Offline|Error|Paper|Jam|Toner|Door|NotAvailable' })
        foreach ($p in $off) { $msg += "`n`nWindows says '$($p.Name)' has a problem ($($p.PrinterStatus)). Check that it's turned on, has paper, and is connected to the same Wi-Fi as this computer (or the USB cable is plugged in)." }
    } catch { }
    Write-FixResult 'printer' 'ok' $msg
    "printing service restarted, $jobs job(s) cleared"
}

function Install-PrinterDriverUpdates {
    # Optional printer/scanner drivers from Windows Update. Never firmware or BIOS, never restarts.
    $j = Start-Job {
        try {
            $s = New-Object -ComObject Microsoft.Update.Session
            $r = $s.CreateUpdateSearcher().Search("IsInstalled=0 and Type='Driver'")
            $sel = New-Object -ComObject Microsoft.Update.UpdateColl
            foreach ($u in $r.Updates) {
                $isPrn = ("$($u.DriverClass)" -match 'Printer|Image') -or ($u.Title -match 'print|DeskJet|OfficeJet|LaserJet|Envy|PIXMA|EcoTank|WorkForce|Brother')
                if ($isPrn -and $u.Title -notmatch 'firmware|BIOS|UEFI' -and -not $u.IsBeta) { if (-not $u.EulaAccepted) { $u.AcceptEula() }; [void]$sel.Add($u) }
            }
            if (-not $sel.Count) { return '' }
            $d = $s.CreateUpdateDownloader(); $d.Updates = $sel; [void]$d.Download()
            $i = $s.CreateUpdateInstaller(); $i.Updates = $sel; $res = $i.Install()
            $t = @(); foreach ($u in $sel) { $t += $u.Title }
            ($t -join '; ') + "|reboot=$($res.RebootRequired)"
        } catch { "ERR: $($_.Exception.Message)" }
    }
    if (Wait-Job $j -Timeout 480) { $o = Receive-Job $j } else { Stop-Job $j; $o = 'ERR: timed out after 8 minutes' }
    Remove-Job $j -Force -ErrorAction SilentlyContinue
    [string]$o
}

function Invoke-FixSound {
    Write-FixResult 'sound' 'running' 'Restarting the sound service...'
    Restart-Service AudioEndpointBuilder -Force -ErrorAction Stop
    Start-Service Audiosrv -ErrorAction SilentlyContinue
    Start-Sleep -Seconds 2
    if ((Get-Service Audiosrv).Status -ne 'Running') {
        Write-FixResult 'sound' 'fail' "The Windows sound service wouldn't start again. Restarting your computer usually fixes this."
        return 'WARN: Audiosrv did not start'
    }
    Write-FixResult 'sound' 'ok' "Done! The Windows sound service has been restarted. Try playing something now."
    'sound services restarted'
}

function Invoke-FixUpdates {
    if (Test-RebootPending) {
        Write-FixResult 'updates' 'reboot' "Windows has already installed updates and is waiting for a restart to finish them. Restarting is the fix here."
        return 'restart pending - nothing reset'
    }
    Write-FixResult 'updates' 'running' 'Resetting Windows Update (about a minute)...'
    $svc = 'usosvc', 'wuauserv', 'bits', 'cryptsvc'
    foreach ($s in $svc) { Stop-Service $s -Force -ErrorAction SilentlyContinue }
    $t0 = Get-Date
    while (((Get-Date) - $t0).TotalSeconds -lt 40 -and @(Get-Service $svc -ErrorAction SilentlyContinue | Where-Object { $_.Status -ne 'Stopped' }).Count) { Start-Sleep -Seconds 2 }
    $ok = $true
    foreach ($d in (Join-Path $env:windir 'SoftwareDistribution'), (Join-Path $env:windir 'System32\catroot2')) {
        $old = "$d.bliss-old"
        if (Test-Path $old) { Remove-Item $old -Recurse -Force -ErrorAction SilentlyContinue }
        if (Test-Path $d) {
            try { Rename-Item $d (Split-Path $old -Leaf) -ErrorAction Stop } catch { if ($d -like '*SoftwareDistribution') { $ok = $false } }
        }
    }
    foreach ($s in 'cryptsvc', 'bits', 'wuauserv', 'usosvc') { Start-Service $s -ErrorAction SilentlyContinue }
    try { Start-Process "$env:windir\System32\UsoClient.exe" -ArgumentList 'StartScan' -WindowStyle Hidden } catch { }
    if (-not $ok) {
        Write-FixResult 'updates' 'fail' "Windows Update is busy and couldn't be reset right now. Restart your computer, then try again."
        return 'WARN: SoftwareDistribution in use'
    }
    Write-FixResult 'updates' 'ok' "Done! Windows Update has been reset and is checking for updates again. They download in the background, so give it a while. If a restart is needed, $(Get-CoName) will remind you."
    'Windows Update reset'
}

# "Slow computer" checkup: drive health, space (cleans temp files), memory, what's busy, restarts, startup programs
function Invoke-Checkup {
    Write-FixResult 'checkup' 'running' 'Checking your computer (about 30 seconds)...'
    $co = Get-CoName
    $F = New-Object System.Collections.ArrayList
    $lead = New-Object System.Collections.ArrayList
    $restart = $false
    function AddF([string]$l, [string]$t) { [void]$F.Add([ordered]@{ L = $l; T = $t }) }

    # 1) the drive Windows runs on
    $failing = $false
    try {
        $dn = (Get-Partition -DriveLetter ($env:SystemDrive.TrimEnd(':')) -ErrorAction Stop | Select-Object -First 1).DiskNumber
        $pd = Get-PhysicalDisk -ErrorAction Stop | Where-Object { [string]$_.DeviceId -eq [string]$dn } | Select-Object -First 1
        $rc = $null; try { $rc = $pd | Get-StorageReliabilityCounter -ErrorAction Stop } catch { }
        $pred = $false
        try { $pred = [bool]@(Get-CimInstance -Namespace root\wmi -ClassName MSStorageDriver_FailurePredictStatus -OperationTimeoutSec 15 -ErrorAction Stop | Where-Object { $_.PredictFailure }).Count } catch { }
        $bad = @()
        if ($pd.HealthStatus -and "$($pd.HealthStatus)" -ne 'Healthy') { $bad += "Windows rates it $($pd.HealthStatus)" }
        if ($pred) { $bad += 'the drive is predicting its own failure' }
        if ($rc -and [int64]$rc.ReadErrorsUncorrected -gt 0) { $bad += "$($rc.ReadErrorsUncorrected) read errors" }
        if ($rc -and [int]$rc.Wear -ge 90) { $bad += "$($rc.Wear)% worn out" }
        $kind = if ("$($pd.MediaType)" -eq 'HDD') { 'HDD' } elseif ("$($pd.MediaType)" -eq 'SSD' -or "$($pd.BusType)" -eq 'NVMe') { 'SSD' } else { '' }
        if ($bad.Count) {
            $failing = $true
            AddF 'bad' "Your drive is showing signs of wear that can lead to failure. Please back up your important files (photos, documents) as soon as you can. $co has been notified and will reach out."
            [void]$lead.Add("FAILING DRIVE ($($pd.FriendlyName)): $($bad -join ', ')")
        } elseif ($kind -eq 'HDD') {
            AddF 'tip' "Your drive is healthy, but it's an older spinning hard drive, the most common reason a computer feels slow. Upgrading to a solid-state drive (SSD) usually makes it several times faster. Ask $co about it."
            [void]$lead.Add("Spinning hard drive, SSD upgrade candidate ($($pd.FriendlyName))")
        } else {
            AddF 'ok' "Your drive is healthy$(if ($kind -eq 'SSD') { ' (fast solid-state drive)' })."
        }
        if ($rc -and [int]$rc.Temperature -ge 70) { AddF 'warn' "Your drive is running hot ($($rc.Temperature) C). Make sure the computer's vents aren't blocked." }
    } catch { AddF 'tip' "I couldn't read the drive's health on this computer." }

    # 2) clean temp files, then check free space
    $freed = 0
    try { $before = Get-FreeBytes; [void](Clear-TempFiles); try { Delete-DeliveryOptimizationCache -Force -ErrorAction Stop } catch { }; $freed = [math]::Max([int64]0, [int64]((Get-FreeBytes) - $before)); Save-Stats $Stats } catch { }
    try {
        $ld = Get-CimInstance -OperationTimeoutSec 20 Win32_LogicalDisk -Filter "DeviceID='$env:SystemDrive'"
        $freeGB = [math]::Round($ld.FreeSpace / 1GB, 1); $sizeGB = [math]::Round($ld.Size / 1GB)
        $cl = if ($freed -ge 50MB) { " I also cleaned up $([math]::Round($freed / 1MB)) MB of temporary files." } else { '' }
        if ($freeGB -lt 15 -or ($ld.FreeSpace / $ld.Size) -lt 0.10) {
            AddF 'warn' "Your drive is almost full ($freeGB GB free of $sizeGB GB). A full drive slows everything down. Moving photos and videos to an external drive or OneDrive frees up space.$cl"
            [void]$lead.Add("Low disk space: $freeGB GB free of $sizeGB GB")
        } else { AddF 'ok' "Plenty of free space ($freeGB GB free).$cl" }
    } catch { }

    # 3) what's busy right now (3-second sample)
    try {
        $cores = [math]::Max(1, [Environment]::ProcessorCount)
        $a = @{}; foreach ($p in Get-Process -ErrorAction SilentlyContinue) { try { $a[$p.Id] = $p.TotalProcessorTime.TotalSeconds } catch { } }
        Start-Sleep -Seconds 3
        $use = @{}
        foreach ($p in Get-Process -ErrorAction SilentlyContinue) {
            if ($p.Id -eq 0 -or -not $a.ContainsKey($p.Id)) { continue }
            try { $d = $p.TotalProcessorTime.TotalSeconds - $a[$p.Id]; if ($d -gt 0) { $use[$p.ProcessName] = [double]$use[$p.ProcessName] + $d } } catch { }
        }
        $load = [math]::Round((($use.Values | Measure-Object -Sum).Sum) / 3 / $cores * 100)
        $top = $use.GetEnumerator() | Sort-Object Value -Descending | Select-Object -First 1
        if ($load -ge 60 -and $top) {
            $n = $top.Key
            $t = switch -Regex ($n) {
                '^(MsMpEng|MpDefenderCoreService)$' { 'A virus scan is running right now and using a lot of power. The computer speeds back up when it finishes.' }
                '^(TiWorker|TrustedInstaller|MoUsoCoreWorker|wuauclt|usocoreworker)$' { 'Windows is installing updates in the background right now. Things speed back up when it finishes.' }
                '^SearchIndexer$' { 'Windows is indexing your files for search right now. This usually settles down on its own.' }
                '^(chrome|msedge|firefox|brave|opera)$' { "Your web browser is using most of the computer's power. Closing extra tabs and windows usually helps." }
                default { "'$n' is using most of the computer's power right now. Closing it may help." }
            }
            AddF 'warn' $t
        } else { AddF 'ok' "The processor isn't overloaded right now." }
    } catch { }

    # 4) memory
    $os = $null
    try {
        $os = Get-CimInstance -OperationTimeoutSec 20 Win32_OperatingSystem
        $totGB = [math]::Round($os.TotalVisibleMemorySize / 1MB, 1)
        $used = [math]::Round(100 - $os.FreePhysicalMemory / $os.TotalVisibleMemorySize * 100)
        if ($used -ge 85) {
            $hog = Get-Process -ErrorAction SilentlyContinue | Group-Object ProcessName | ForEach-Object { [pscustomobject]@{ N = $_.Name; M = ($_.Group | Measure-Object WorkingSet64 -Sum).Sum } } | Sort-Object M -Descending | Select-Object -First 1
            AddF 'warn' "Memory is nearly full ($used% of $totGB GB in use)$(if ($hog) { "; $($hog.N) is using the most" }). Closing programs you aren't using helps."
        } else { AddF 'ok' "Memory is fine ($used% of $totGB GB in use)." }
        if ($totGB -lt 7.5) {
            AddF 'tip' "This computer has $totGB GB of memory. 8 GB or more makes everyday use much smoother. Ask $co about a memory upgrade."
            [void]$lead.Add("Only $totGB GB RAM, memory upgrade candidate")
        }
    } catch { }

    # 5) restarts
    try {
        if (Test-RebootPending) { AddF 'warn' 'Windows is waiting for a restart to finish installing updates.'; $restart = $true }
        elseif ($os) {
            $days = [math]::Floor(((Get-Date) - $os.LastBootUpTime).TotalDays)
            if ($days -ge 7) { AddF 'tip' "The computer hasn't fully restarted in $days days. A restart (not just shutting down) clears out a lot of slowness."; $restart = $true }
        }
    } catch { }

    # 6) startup programs
    try {
        $su = @(Get-CimInstance -OperationTimeoutSec 20 Win32_StartupCommand -ErrorAction SilentlyContinue | Where-Object { $_.Name -notlike 'SWATPC*' }).Count
        if ($su -ge 12) { AddF 'tip' "$su programs start automatically with Windows, which slows startup. $co can trim these for you." }
    } catch { }

    # leads for the technician (each kind at most once a month; a failing drive at most once a day)
    if ($lead.Count) {
        $lf = Join-Path $Data 'leads.json'
        $seen = @{}; $j = Read-Json $lf; if ($j) { foreach ($p in $j.PSObject.Properties) { $seen[$p.Name] = $p.Value } }
        $new = @()
        foreach ($l in $lead) {
            $key = ($l -split '[ (:]')[0..1] -join ' '
            $gap = if ($l -like 'FAILING*') { 1 } else { 30 }
            $last = [datetime]::MinValue; [void][datetime]::TryParse([string]$seen[$key], [ref]$last)
            if (((Get-Date) - $last).TotalDays -ge $gap) { $new += $l; $seen[$key] = (Get-Date).ToString('s') }
        }
        try { $seen | ConvertTo-Json | Set-Content $lf -Encoding UTF8 } catch { }
        if ($new.Count) {
            $who = Cfg 'ClientName' ''
            $label = if ($who) { "$who ($env:COMPUTERNAME)" } else { $env:COMPUTERNAME }
            Send-Push "Bliss checkup: $label" ("Client ran the slow-computer checkup.`n" + ($new -join "`n")) $(if ($failing) { 'high' } else { 'default' }) $(if ($failing) { 'warning' } else { 'moneybag' })
            Log-Event 2600 $(if ($failing) { 'Warning' } else { 'Information' }) ("Checkup on $env:COMPUTERNAME`r`n" + ($new -join "`r`n"))
        }
    }

    $issues = @($F | Where-Object { $_.L -in 'warn', 'bad' }).Count
    $msg = if ($failing) { 'Please back up your files soon. Everything else is listed above.' }
           elseif ($issues) { "That's the checkup. The items marked ! are what's slowing things down." }
           else { 'Everything looks healthy. If it still feels slow, a restart is a good next step.' }
    Write-FixResult 'checkup' 'done' $msg $F $restart
    "$($F.Count) checks, $issues issue(s)$(if ($lead.Count) { ', lead: ' + ($lead -join '; ') })"
}

function Hide-SecurityTrayIcon {
    # Only our shield shows by the clock. Defender itself keeps running - this hides Windows Security's tray icon.
    if ((Cfg 'HideSecurityIcon' '1') -ne '1') { return 'Off (turned off in settings)' }
    Set-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender Security Center\Systray' 'HideSystray' 1 'DWord'
    $ap = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run'
    if ((Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run' -Name 'SecurityHealth' -ErrorAction SilentlyContinue)) {
        if (-not (Test-Path $ap)) { New-Item -Path $ap -Force | Out-Null }
        New-ItemProperty -Path $ap -Name 'SecurityHealth' -Value ([byte[]](@(3, 0, 0, 0) + [BitConverter]::GetBytes((Get-Date).ToFileTime()))) -PropertyType Binary -Force | Out-Null
    }
    $n = @(Get-Process -Name 'SecurityHealthSystray' -ErrorAction SilentlyContinue).Count
    Get-Process -Name 'SecurityHealthSystray' -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
    "Windows Security tray icon hidden$(if ($n) { ' (closed now)' }) - Defender still on"
}
function Show-SecurityTrayIcon {
    Remove-ItemProperty 'HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender Security Center\Systray' -Name 'HideSystray' -ErrorAction SilentlyContinue
    $ap = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run'
    if (Get-ItemProperty $ap -Name 'SecurityHealth' -ErrorAction SilentlyContinue) {
        New-ItemProperty -Path $ap -Name 'SecurityHealth' -Value ([byte[]](2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0)) -PropertyType Binary -Force | Out-Null
    }
    'Windows Security tray icon restored (shows after next sign-in)'
}

function Remove-DefenderApp {
    # Removes the separate "Microsoft Defender" Store app (Microsoft 365 add-on with its own blue tray icon).
    # Does NOT touch Defender Antivirus (built into Windows, not an app package) or the Windows Security app.
    if ((Cfg 'RemoveDefenderApp' '1') -ne '1') { return 'Off (turned off in settings)' }
    $protect = 'SecHealthUI|Windows\.Security|SecurityHealth'
    $pk = @(Get-AppxPackage -AllUsers -ErrorAction SilentlyContinue | Where-Object {
        ($_.Name -eq 'Microsoft.6365217CE6EB4' -or $_.Name -like 'Microsoft.MicrosoftDefender*' -or $_.Name -like 'Microsoft.Defender*') -and
        $_.Name -notmatch $protect -and $_.Publisher -like '*Microsoft Corporation*' })
    $prov = @(Get-AppxProvisionedPackage -Online -ErrorAction SilentlyContinue | Where-Object {
        ($_.DisplayName -eq 'Microsoft.6365217CE6EB4' -or $_.DisplayName -like 'Microsoft.MicrosoftDefender*' -or $_.DisplayName -like 'Microsoft.Defender*') -and $_.DisplayName -notmatch $protect })
    if (-not $pk.Count -and -not $prov.Count) { return 'Not installed' }
    $names = @(($pk | ForEach-Object { $_.Name }) + ($prov | ForEach-Object { $_.DisplayName }) | Sort-Object -Unique)
    foreach ($p in $pk) {
        try { Get-Process -ErrorAction SilentlyContinue | Where-Object { $_.Path -like "*$($p.PackageFamilyName)*" -or $_.Path -like "*\$($p.Name)_*" } | Stop-Process -Force -ErrorAction SilentlyContinue } catch { }
        try { Remove-AppxPackage -Package $p.PackageFullName -AllUsers -ErrorAction Stop } catch { try { Remove-AppxPackage -Package $p.PackageFullName -ErrorAction Stop } catch { } }
    }
    foreach ($p in $prov) { try { Remove-AppxProvisionedPackage -Online -PackageName $p.PackageName -ErrorAction Stop | Out-Null } catch { } }
    $left = @(Get-AppxPackage -AllUsers -ErrorAction SilentlyContinue | Where-Object { $names -contains $_.Name })
    if ($left.Count) { return "WARN: Microsoft Defender app ($($names -join ', ')) could not be fully removed" }
    Log-Event 2340 Information "Removed the separate Microsoft Defender app ($($names -join ', ')) on $env:COMPUTERNAME. Defender Antivirus is unaffected."
    "Microsoft Defender app removed ($($names -join ', ')) - Defender Antivirus still on"
}

function Set-DefenderConfig {
    $root = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender'
    $removed = @()
    $checks = @(
        @($root, 'DisableAntiSpyware'), @($root, 'DisableAntiVirus'),
        @("$root\Real-Time Protection", 'DisableRealtimeMonitoring'), @("$root\Real-Time Protection", 'DisableBehaviorMonitoring'),
        @("$root\Real-Time Protection", 'DisableOnAccessProtection'), @("$root\Real-Time Protection", 'DisableIOAVProtection')
    )
    foreach ($c in $checks) {
        $v = (Get-ItemProperty $c[0] -Name $c[1] -ErrorAction SilentlyContinue).($c[1])
        if ($v -eq 1) { Remove-ItemProperty $c[0] -Name $c[1] -ErrorAction SilentlyContinue; $removed += $c[1] }
    }
    Set-MpPreference -MAPSReporting Advanced -SubmitSamplesConsent SendSafeSamples -DisableBlockAtFirstSeen $false `
                     -CloudBlockLevel High -CloudExtendedTimeout 50 -PUAProtection Enabled
    $asr = 'n/a'
    try {
        Add-MpPreference -AttackSurfaceReductionRules_Ids $AsrIds -AttackSurfaceReductionRules_Actions @($AsrIds | ForEach-Object { 'AuditMode' })
        $asr = 'audit'
    } catch { }
    # threats are quarantined or removed automatically - nobody has to click "Start actions"
    $acts = 'auto-quarantine'
    try {
        Set-MpPreference -LowThreatDefaultAction Quarantine -ModerateThreatDefaultAction Quarantine `
                         -HighThreatDefaultAction Remove -SevereThreatDefaultAction Remove -UnknownThreatDefaultAction Quarantine -ErrorAction Stop
    } catch { $acts = "auto-actions not set ($($_.Exception.Message))" }
    $mode = ''
    try { $mode = (Get-MpComputerStatus).AMRunningMode } catch { }
    $msg = "Cloud=High, PUA=On, ASR=$asr, $acts, Defender mode: $mode"
    if ($removed) { $msg += '; removed blocking policies: ' + ($removed -join ',') }
    $msg
}

function Set-NoEncryption {
    Set-Reg 'HKLM:\SYSTEM\CurrentControlSet\Control\BitLocker' 'PreventDeviceEncryption' 1 'DWord'
    $vols = @(Get-CimInstance -OperationTimeoutSec 20 -Namespace 'root\CIMV2\Security\MicrosoftVolumeEncryption' -ClassName Win32_EncryptableVolume -ErrorAction SilentlyContinue)
    if (-not $vols.Count) { return 'No drive encryption on this PC' }
    $out = @(); $warn = $false
    foreach ($v in $vols) {
        if (-not $v.DriveLetter) { continue }
        $st = (Invoke-CimMethod -InputObject $v -MethodName GetConversionStatus).ConversionStatus
        if ($st -eq 0) { $out += "$($v.DriveLetter) not encrypted"; continue }
        if ($st -eq 3) { $out += "$($v.DriveLetter) decrypting"; continue }
        $r = Invoke-CimMethod -InputObject $v -MethodName Decrypt
        if ($r.ReturnValue -ne 0) { throw "$($v.DriveLetter) is encrypted and decrypt failed (code $($r.ReturnValue))" }
        $out += "$($v.DriveLetter) WAS ENCRYPTED - decryption started"; $warn = $true
        Log-Event 2100 Warning "Drive $($v.DriveLetter) was encrypted. Decryption started."
    }
    $msg = $out -join '; '
    if ($warn) { "WARN: $msg" } else { $msg }
}

# ---------------------------------------------------------------- Remote tool review
# Some remote-access tools have real business uses (an employer, another IT company, a school).
# If one is ALREADY installed when Bliss arrives, the client is asked once whether they use it:
#   installed more than ReviewRecentDays ago + "I use it"  -> allowed, tech pinged
#   installed recently + "I use it"                         -> stays blocked, tech pinged to call (scam window)
#   "Remove it"                                             -> blocked
# Anything installed after Bliss arrives is simply blocked. Techs can allow any program per PC
# with the "Bliss - Allow program" Level script (allow-apps.txt).
$ReviewFile    = Join-Path $Data 'app-review.json'
$ReviewAnswers = Join-Path $Data 'events\app-review-answers.json'
$AllowAppsFile = Join-Path $Data 'allow-apps.txt'
$ReviewFamilies = [ordered]@{
    'TeamViewer'    = @{ Exes = @('TeamViewer.exe', 'TeamViewer_Service.exe', 'TeamViewerQS.exe', 'TeamViewer_Desktop.exe'); Names = @('TeamViewer*'); Dirs = @('TeamViewer') }
    'AnyDesk'       = @{ Exes = @('AnyDesk.exe'); Names = @('AnyDesk*'); Dirs = @('AnyDesk') }
    'ScreenConnect' = @{ Exes = @('ScreenConnect.WindowsClient.exe', 'ScreenConnect.ClientService.exe'); Names = @('ScreenConnect Client*'); Dirs = @('ScreenConnect Client*') }
    'NetSupport'    = @{ Exes = @('client32.exe'); Names = @('NetSupport*'); Dirs = @('NetSupport') }
}
function Get-UninstallRoots {
    $u = @('HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall')
    foreach ($h in @(Get-ChildItem 'Registry::HKEY_USERS' -ErrorAction SilentlyContinue)) { $u += "Registry::$($h.Name)\Software\Microsoft\Windows\CurrentVersion\Uninstall" }
    $u
}
function Find-ReviewTool($f) {
    # returns the oldest sign of the tool being installed, or $null if it isn't
    $dates = @()
    foreach ($ur in Get-UninstallRoots) {
        foreach ($k in @(Get-ChildItem $ur -ErrorAction SilentlyContinue)) {
            $ip = Get-ItemProperty $k.PSPath -ErrorAction SilentlyContinue
            $dn = [string]$ip.DisplayName
            if (-not $dn) { continue }
            $hit = $false; foreach ($pat in $f.Names) { if ($dn -like $pat) { $hit = $true } }
            if (-not $hit) { continue }
            $d = $null
            if ([string]$ip.InstallDate -match '^\d{8}$') { try { $d = [datetime]::ParseExact([string]$ip.InstallDate, 'yyyyMMdd', $null) } catch { } }
            if (-not $d) { $loc = ([string]$ip.InstallLocation).Trim('"'); if ($loc -and (Test-Path $loc)) { $d = (Get-Item $loc).CreationTime } }
            if (-not $d) { $d = Get-Date }   # found but no date: treat as new (the safe side)
            $dates += $d
        }
    }
    foreach ($root in @($env:ProgramFiles, ${env:ProgramFiles(x86)}) | Where-Object { $_ }) {
        foreach ($dn in $f.Dirs) { foreach ($d in @(Get-ChildItem $root -Directory -Filter $dn -ErrorAction SilentlyContinue)) { $dates += $d.CreationTime } }
    }
    if ($dates.Count) { ($dates | Sort-Object)[0] } else { $null }
}
function Get-AllowedApps {
    $a = @(Split-List (Cfg 'AllowedApps'))
    if (Test-Path $AllowAppsFile) {
        foreach ($l in @(Get-Content $AllowAppsFile -ErrorAction SilentlyContinue)) {
            $t = $l.Trim()
            if (-not $t -or $t.StartsWith('#')) { continue }
            if ($ReviewFamilies.Contains($t)) { $a += $ReviewFamilies[$t].Exes } else { $a += $t }
        }
    }
    $rv = Read-Json $ReviewFile
    if ($rv) {
        foreach ($p in $rv.PSObject.Properties) {
            if (-not $ReviewFamilies.Contains($p.Name)) { continue }
            if ($p.Value.Status -eq 'allowed' -or ((@('pending', 'noanswer') -contains $p.Value.Status) -and -not $p.Value.Recent)) { $a += $ReviewFamilies[$p.Name].Exes }
        }
    }
    @($a | Sort-Object -Unique)
}
function Remove-ReviewTool([string]$name) {
    # Client chose "Remove it": stop it, run its own uninstaller silently, then check it's gone.
    $f = $ReviewFamilies[$name]
    if (-not $f) { return 'unknown program' }
    $procNames = @($f.Exes | ForEach-Object { [IO.Path]::GetFileNameWithoutExtension($_) })
    Get-Process -ErrorAction SilentlyContinue | Where-Object { $procNames -contains $_.ProcessName } | Stop-Process -Force -ErrorAction SilentlyContinue
    foreach ($ur in Get-UninstallRoots) {
        foreach ($k in @(Get-ChildItem $ur -ErrorAction SilentlyContinue)) {
            $ip = Get-ItemProperty $k.PSPath -ErrorAction SilentlyContinue
            $dn = [string]$ip.DisplayName
            if (-not $dn) { continue }
            $hit = $false; foreach ($pat in $f.Names) { if ($dn -like $pat) { $hit = $true } }
            if (-not $hit -or $dn -match 'LogMeIn|SWAT PC') { continue }
            try {
                $p = $null
                if ($k.PSChildName -match '^\{[0-9A-Fa-f-]+\}$') {
                    $p = Start-Process msiexec.exe -ArgumentList "/x $($k.PSChildName) /qn /norestart" -WindowStyle Hidden -PassThru
                } else {
                    $u = if ($ip.QuietUninstallString) { [string]$ip.QuietUninstallString } else { [string]$ip.UninstallString }
                    if ($u -match '^\s*"?([^"]+\.exe)"?\s*(.*)$') {
                        $exe = $Matches[1]; $args0 = $Matches[2]
                        $extra = switch ($name) { 'AnyDesk' { '--remove --silent' } default { '/S' } }
                        if ($args0 -notmatch '/S\b|--silent|/quiet|/qn') { $args0 = ($args0 + ' ' + $extra).Trim() }
                        $p = Start-Process $exe -ArgumentList $args0 -WindowStyle Hidden -PassThru
                    }
                }
                if ($p) { [void]$p.WaitForExit(180000) }
            } catch { }
        }
    }
    Start-Sleep -Seconds 5
    foreach ($s in @(Get-Service -ErrorAction SilentlyContinue | Where-Object { $_.DisplayName -like "$name*" -and $_.DisplayName -notmatch 'LogMeIn|SWAT PC' })) {
        Stop-Service $s.Name -Force -ErrorAction SilentlyContinue; Set-Service $s.Name -StartupType Disabled -ErrorAction SilentlyContinue
    }
    if (Find-ReviewTool $f) { 'still installed - left blocked' } else { 'removed' }
}
function Invoke-AppReview([switch]$AnswersOnly) {
    $rv = Read-Json $ReviewFile
    $changed = $false; $out = @()
    if (-not $rv) {
        if ($AnswersOnly) { return [pscustomobject]@{ Changed = $false; Text = '' } }
        # first run on this PC: look for business remote tools that are already installed
        $rv = New-Object PSObject
        $days = [double](Cfg 'ReviewRecentDays' '3')
        foreach ($name in $ReviewFamilies.Keys) {
            $f = $ReviewFamilies[$name]
            if (-not @($f.Exes | Where-Object { $ScamTools -contains $_ }).Count) { continue }
            $when = Find-ReviewTool $f
            if (-not $when) { continue }
            $recent = ((Get-Date) - $when).TotalDays -lt $days
            $rv | Add-Member -NotePropertyName $name -NotePropertyValue ([pscustomobject]@{ Status = 'pending'; InstalledAt = $when.ToString('s'); Recent = $recent; FoundAt = (Get-Date).ToString('s'); AnsweredAt = '' })
            $out += "$name already installed ($($when.ToString('MMM d, yyyy'))$(if ($recent) { ', recent - blocked until answered' }))"
            Log-Event 2320 Information "$name was already installed when Bliss arrived on $env:COMPUTERNAME (installed $($when.ToString('d'))). The client is being asked whether they use it."
        }
        $changed = $true
        # No phone alert here (3.9.28): SWAT PC hears once, when the client answers (or closes the question).
    }
    $ans = Read-Json $ReviewAnswers
    if ($ans) {
        foreach ($p in $ans.PSObject.Properties) {
            $item = $rv.($p.Name)
            if (-not $item -or $item.Status -ne 'pending') { continue }
            $a = [string]$p.Value.Answer
            try { if ([datetime]$p.Value.At -lt [datetime]$item.FoundAt) { continue } } catch { continue }
            $inst = try { ([datetime]$item.InstalledAt).ToString('MMM d') } catch { '?' }
            if ($a -eq 'keep' -and $item.Recent) {
                $item.Status = 'held'
                Log-Event 2322 Warning "Client on $env:COMPUTERNAME says they use $($p.Name), but it was installed recently ($inst). Kept blocked - possible scam call. Allow it with the Allow program script once confirmed."
                Send-Push "CALL CLIENT: $env:COMPUTERNAME" "Client says they use $($p.Name), but it was installed $inst - possible scam call. It stays blocked until you allow it." 'high' 'warning'
            } elseif ($a -eq 'keep') {
                $item.Status = 'allowed'
                Log-Event 2321 Information "Client on $env:COMPUTERNAME uses $($p.Name) (installed $inst). Allowed."
                Send-Push "$env:COMPUTERNAME kept $($p.Name)" "Client says they use it (installed $inst). Allowed. If that doesn't sound right, block it with the Allow program script (Remove)." 'default' 'white_check_mark'
            } elseif ($a -eq 'remove') {
                $res = Remove-ReviewTool $p.Name
                $item.Status = if ($res -eq 'removed') { 'removed' } else { 'blocked' }
                Log-Event 2323 Information "Client on $env:COMPUTERNAME asked to remove $($p.Name): $res."
                Send-Push "$env:COMPUTERNAME removed $($p.Name)" $(if ($res -eq 'removed') { "Client chose Remove it. $($p.Name) was uninstalled (installed $inst)." } else { "Client chose Remove it. $($p.Name) is blocked but could not be fully uninstalled ($res)." }) 'default' 'wastebasket'
            } elseif ($a -eq 'noanswer') {
                $item.Status = 'noanswer'
                Log-Event 2324 Information "Client on $env:COMPUTERNAME closed the question about $($p.Name) without answering. Not asked again."
                Send-Push "$env:COMPUTERNAME didn't answer about $($p.Name)" $(if ($item.Recent) { "Closed the question without answering. $($p.Name) was installed $inst (recent) - it stays blocked. Call the client if needed." } else { "Closed the question without answering. $($p.Name) has been there since $inst - left working. They won't be asked again." }) 'default' 'grey_question'
            } else { continue }
            $item.AnsweredAt = (Get-Date).ToString('s')
            $changed = $true; $out += "$($p.Name): $($item.Status)"
        }
    }
    if ($changed) { try { $rv | ConvertTo-Json -Depth 4 | Set-Content $ReviewFile -Encoding UTF8 } catch { } }
    [pscustomobject]@{ Changed = $changed; Text = $(if ($out) { $out -join '; ' } else { 'Nothing waiting for review' }) }
}
function Stop-BlockedNow {
    $names = @(Get-BlockList | ForEach-Object { [IO.Path]::GetFileNameWithoutExtension($_) })
    Get-Process -ErrorAction SilentlyContinue | Where-Object { $names -contains $_.ProcessName } | Stop-Process -Force -ErrorAction SilentlyContinue
}

function Limit-EventLogs {
    # keep the activity logs from growing forever (newest 2000 lines each)
    $n = 0
    foreach ($f in @(Get-ChildItem (Join-Path $Data 'events') -Filter '*.log' -ErrorAction SilentlyContinue)) {
        try {
            $lines = @(Get-Content $f.FullName -ErrorAction Stop)
            if ($lines.Count -gt 2500) { Set-Content -Path $f.FullName -Value ($lines | Select-Object -Last 2000) -Encoding UTF8; $n++ }
        } catch { }
    }
    if ($n) { "Trimmed $n activity log(s)" } else { 'Activity logs OK' }
}

function Get-BlockList {
    $allow = Get-AllowedApps
    @(@($ScamTools + $JunkApps + (Split-List (Cfg 'ExtraBlocked'))) | Where-Object { $allow -notcontains $_ } | Sort-Object -Unique)
}

function Set-AppBlocks {
    if (-not (Test-Path $BlockedScript)) { throw 'Blocked-program script missing - re-run Bliss-Install' }
    $ev = Join-Path $Data 'events'
    # Let standard users write the blocked-program log
    Start-Process icacls.exe -ArgumentList "`"$ev`"", '/grant', '*S-1-5-32-545:(OI)(CI)M', '/Q' -WindowStyle Hidden -Wait | Out-Null
    $want = Get-BlockList
    $dbg = "`"$Conhost`" --headless `"$PSExe`" -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$BlockedScript`""
    foreach ($r in $IfeoRoots) {
        if (-not (Test-Path $r)) { continue }
        foreach ($k in Get-ChildItem $r -ErrorAction SilentlyContinue) {
            $d = (Get-ItemProperty $k.PSPath -Name Debugger -ErrorAction SilentlyContinue).Debugger
            if ($d -like '*SWATPC-*' -and $want -notcontains $k.PSChildName) {
                Remove-ItemProperty $k.PSPath -Name Debugger -ErrorAction SilentlyContinue
            }
        }
        foreach ($exe in $want) { Set-Reg (Join-Path $r $exe) 'Debugger' $dbg }
    }
    $qa = ''
    if ((Cfg 'RemoveQuickAssist' '1') -eq '1') {
        try {
            $pk = @(Get-AppxPackage -AllUsers -Name '*QuickAssist*' -ErrorAction SilentlyContinue)
            foreach ($p in $pk) { Remove-AppxPackage -Package $p.PackageFullName -AllUsers -ErrorAction SilentlyContinue }
            Get-AppxProvisionedPackage -Online -ErrorAction SilentlyContinue | Where-Object { $_.DisplayName -like '*QuickAssist*' } |
                ForEach-Object { Remove-AppxProvisionedPackage -Online -PackageName $_.PackageName -ErrorAction SilentlyContinue | Out-Null }
            if ($pk.Count) { $qa = '; Quick Assist removed' }
        } catch { $qa = '; Quick Assist: could not remove' }
    }
    $products = @($want | ForEach-Object { $n = $FriendlyNames[$_]; if (-not $n) { $n = $_ -replace '\.exe$', '' }; $n -replace ' (service|updater|tray|desktop)$', '' -replace ' QuickSupport$', '' } | Sort-Object -Unique)
    "$($products.Count) programs blocked ($($want.Count) program files)$qa"
}

function Enable-RestorePoints {
    Enable-ComputerRestore -Drive "$env:SystemDrive\"
    $vss = Start-Process vssadmin.exe -ArgumentList 'resize', 'shadowstorage', "/for=$env:SystemDrive", "/on=$env:SystemDrive", '/maxsize=5%' -WindowStyle Hidden -Wait -PassThru
    if ($vss.ExitCode -ne 0) {
        Start-Process vssadmin.exe -ArgumentList 'add', 'shadowstorage', "/for=$env:SystemDrive", "/on=$env:SystemDrive", '/maxsize=5%' -WindowStyle Hidden -Wait | Out-Null
    }
    Set-Reg 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore' 'SystemRestorePointCreationFrequency' 0 'DWord'
    "System Protection on for $env:SystemDrive (max 5%)"
}

function Register-BlissApp {
    $k = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\SWATPC-Bliss'
    $ver = Cfg 'Version' '0.0.0'
    Set-Reg $k 'DisplayName' ((Cfg 'CompanyName' 'SWAT PC') + ' ' + (Cfg 'PlanName' 'Bliss'))
    Set-Reg $k 'DisplayVersion' $ver
    Set-Reg $k 'Publisher' (Cfg 'CompanyName' 'SWAT PC')
    Set-Reg $k 'InstallLocation' $Dir
    Set-Reg $k 'UninstallString' "`"$PSExe`" -NoProfile -ExecutionPolicy Bypass -File `"$Dir\Bliss.ps1`" -Task RemoveRequest"
    if (Cfg 'Phone')   { Set-Reg $k 'HelpTelephone' (Cfg 'Phone') }
    if (Cfg 'Website') { Set-Reg $k 'URLInfoAbout' (Cfg 'Website') }
    if (-not (Get-ItemProperty $k -Name InstallDate -ErrorAction SilentlyContinue)) { Set-Reg $k 'InstallDate' (Get-Date -Format 'yyyyMMdd') }
    # walk-in trial: the client may remove it from Settings > Apps (same as "End trial and remove" in the tray).
    # paying client: locked - removal goes through the tray request + Brent (keeps scammers from talking them out of it)
    Set-Reg $k 'NoRemove' $(if ((Cfg 'Trial' '0') -eq '1' -and -not (Test-LevelAgent)) { 0 } else { 1 }) 'DWord'
    Set-Reg $k 'NoModify' 1 'DWord'
    Set-Reg $k 'NoRepair' 1 'DWord'
    Set-Reg 'HKLM:\SOFTWARE\SWATPC\Bliss' 'Version' $ver
    Set-Reg 'HKLM:\SOFTWARE\SWATPC\Bliss' 'Tier' (Cfg 'Tier' '1')
    Set-Reg 'HKLM:\SOFTWARE\SWATPC\Bliss' 'Trial' (Cfg 'Trial' '0')
    Set-Reg 'HKLM:\SOFTWARE\SWATPC\Bliss' 'Billing' (Cfg 'Billing' '0')
    "Registered as installed program, version $ver"
}

function Enable-TrayStartup {
    # Task Manager / Settings "Disabled" is remembered in StartupApproved (odd first byte = disabled). Turn it back on.
    $n = 0
    $keys = @('HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run')
    foreach ($h in @(Get-ChildItem 'Registry::HKEY_USERS' -ErrorAction SilentlyContinue | Where-Object { $_.PSChildName -match '^S-1-5-21-[\d-]+$' })) {
        $keys += "Registry::$($h.Name)\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run"
    }
    foreach ($k in $keys) {
        $v = (Get-ItemProperty $k -Name 'SWATPC Tray' -ErrorAction SilentlyContinue).'SWATPC Tray'
        if ($v -is [byte[]] -and $v.Count -gt 0 -and ($v[0] % 2) -eq 1) {
            Set-ItemProperty $k -Name 'SWATPC Tray' -Value ([byte[]](2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0)) -ErrorAction SilentlyContinue
            $n++
        }
    }
    if ($n) { Log-Event 2330 Warning "The SWAT PC tray had been disabled from starting with Windows on $env:COMPUTERNAME - turned back on." }
    $n
}

function Start-Tray {
    if (-not (Test-Path $TrayScript)) { throw 'Tray script missing - re-run Bliss-Install' }
    Set-Reg 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run' 'SWATPC Tray' "`"$Conhost`" $TrayArgs"
    [void](Enable-TrayStartup)
    # Backup launcher: a sign-in task for every user. msconfig "Selective startup" and startup-app cleaners
    # don't touch scheduled tasks, so the shield still starts. The tray only allows one copy per user.
    try {
        $lAct = New-ScheduledTaskAction -Execute $Conhost -Argument $TrayArgs
        $lTrg = New-ScheduledTaskTrigger -AtLogOn
        $lTrg.Delay = 'PT15S'
        $lPri = New-ScheduledTaskPrincipal -GroupId 'S-1-5-32-545' -RunLevel Limited
        $lSet = New-ScheduledTaskSettingsSet -ExecutionTimeLimit ([TimeSpan]::Zero) -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -MultipleInstances Parallel
        Register-ScheduledTask -TaskName 'SWATPC Tray Logon' -Action $lAct -Trigger $lTrg -Principal $lPri -Settings $lSet -Force | Out-Null
    } catch { }
    $user = (Get-CimInstance -OperationTimeoutSec 20 Win32_ComputerSystem).UserName
    if (-not $user) { return 'Set to start at logon (no one logged in now)' }
    if ((Get-TrayProcs).Count) { return "Running ($user)" }
    $tn  = 'SWATPC Tray Launch'
    $act = New-ScheduledTaskAction -Execute $Conhost -Argument $TrayArgs
    $pri = New-ScheduledTaskPrincipal -UserId $user -LogonType Interactive -RunLevel Limited
    $set = New-ScheduledTaskSettingsSet -ExecutionTimeLimit ([TimeSpan]::Zero) -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries
    # an older launch can still count as "running" (its console host outlives the tray), which makes
    # Windows ignore a new start - end it first, and allow a fresh copy alongside it
    Stop-ScheduledTask -TaskName $tn -ErrorAction SilentlyContinue
    $set.MultipleInstances = 'Parallel'
    Register-ScheduledTask -TaskName $tn -Action $act -Principal $pri -Settings $set -Force | Out-Null
    Start-ScheduledTask -TaskName $tn
    for ($i = 0; $i -lt 20; $i++) {
        Start-Sleep -Seconds 2
        if ((Get-TrayProcs).Count) { return "Started for $user" }
    }
    "WARN: tried to start for $user but could not confirm it is running"
}

# ================================================================ DAILY STEPS

function Update-Defender {
    $s = Get-MpComputerStatus
    if ($s.AMRunningMode -ne 'Normal') { return "Skipped - Defender is in $($s.AMRunningMode) mode (another antivirus is active)" }
    $before = $s.AntivirusSignatureVersion
    $mp = Join-Path $env:ProgramFiles 'Windows Defender\MpCmdRun.exe'
    if (-not (Test-Path $mp)) { Update-MpSignature; $Stats.DefUpdates = [int]$Stats.DefUpdates + 1; return "Definitions $((Get-MpComputerStatus).AntivirusSignatureVersion)" }
    # Never wait more than 2 minutes - a running scan can make Defender updates sit for a long time
    $p = Start-Process -FilePath $mp -ArgumentList '-SignatureUpdate' -WindowStyle Hidden -PassThru
    if (-not $p.WaitForExit(120000)) { return "Update still downloading in the background (current definitions $before)" }
    $Stats.DefUpdates = [int]$Stats.DefUpdates + 1
    $after = (Get-MpComputerStatus).AntivirusSignatureVersion
    if ($after -ne $before) { "Updated to $after" } else { "Already current ($after)" }
}

function Invoke-JunkSweep {
    $found = @()
    $allow = Get-AllowedApps
    $procNames = @(@($ScamTools + $JunkApps) | Where-Object { $allow -notcontains $_ } | ForEach-Object { [IO.Path]::GetFileNameWithoutExtension($_) })

    foreach ($p in @(Get-Process -ErrorAction SilentlyContinue | Where-Object { $procNames -contains $_.ProcessName })) {
        try { $p.Kill(); $found += "stopped $($p.ProcessName)" } catch { }
    }

    foreach ($u in @(Get-ChildItem "$env:SystemDrive\Users" -Directory -ErrorAction SilentlyContinue)) {
        foreach ($base in @("$($u.FullName)\AppData\Local", "$($u.FullName)\AppData\Roaming")) {
            foreach ($f in $JunkFolders) {
                $p = Join-Path $base $f
                if (-not (Test-Path $p)) { continue }
                Get-Process -ErrorAction SilentlyContinue | Where-Object { $_.Path -and $_.Path -like "$p\*" } | Stop-Process -Force -ErrorAction SilentlyContinue
                Start-Sleep -Milliseconds 500
                Remove-Item $p -Recurse -Force -ErrorAction SilentlyContinue
                if (Test-Path $p) { $found += "could not fully remove $f ($($u.Name))" } else { $found += "removed $f ($($u.Name))" }
            }
        }
        $lnkDirs = @("$($u.FullName)\Desktop", "$($u.FullName)\AppData\Roaming\Microsoft\Windows\Start Menu")
        foreach ($l in @(Get-ChildItem $lnkDirs -Filter *.lnk -Recurse -ErrorAction SilentlyContinue)) {
            foreach ($pat in $JunkShortcuts) { if ($l.BaseName -like $pat) { Remove-Item $l.FullName -Force -ErrorAction SilentlyContinue; break } }
        }
    }

    # Program Files copies (distinctive folder names only)
    foreach ($root in @($env:ProgramFiles, ${env:ProgramFiles(x86)}) | Where-Object { $_ }) {
        foreach ($f in $JunkProgramFiles) {
            $p = Join-Path $root $f
            if (-not (Test-Path $p)) { continue }
            Get-Process -ErrorAction SilentlyContinue | Where-Object { $_.Path -and $_.Path -like "$p\*" } | Stop-Process -Force -ErrorAction SilentlyContinue
            Start-Sleep -Milliseconds 500
            Remove-Item $p -Recurse -Force -ErrorAction SilentlyContinue
            if (Test-Path $p) { $found += "could not fully remove $f (Program Files)" } else { $found += "removed $f (Program Files)" }
        }
    }

    # Installed junk apps, matched by their name in Installed apps
    $uRoots = @('HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall')
    foreach ($h in @(Get-ChildItem 'Registry::HKEY_USERS' -ErrorAction SilentlyContinue)) { $uRoots += "Registry::$($h.Name)\Software\Microsoft\Windows\CurrentVersion\Uninstall" }
    $hits = 0
    foreach ($ur in $uRoots) {
        if ($hits -gt 5) { break }
        foreach ($k in @(Get-ChildItem $ur -ErrorAction SilentlyContinue)) {
            $ip = Get-ItemProperty $k.PSPath -ErrorAction SilentlyContinue
            $dn = [string]$ip.DisplayName
            if (-not $dn) { continue }
            $hit = $false; foreach ($pat in $JunkInstalled) { if ($dn -like $pat) { $hit = $true; break } }
            if (-not $hit) { continue }
            if ([string]$ip.Publisher -match 'Microsoft|Google|Mozilla|Apple|Adobe|LogMeIn|Level') { continue }
            $hits++
            if ($hits -gt 5) { $found += "stopped after 5 app removals - check the block list"; break }
            $loc = [string]$ip.InstallLocation
            if (-not $loc -and $ip.DisplayIcon) { $loc = Split-Path ((([string]$ip.DisplayIcon) -split ',')[0].Trim('"')) -Parent }
            $loc = $loc.Trim('"').TrimEnd('\')
            $safe = $loc -and ($loc.Split('\').Count -ge 4 -or ($loc -like "$env:ProgramFiles\*" -or $loc -like "${env:ProgramFiles(x86)}\*")) -and
                    ($ProtectedFolders -notcontains (Split-Path $loc -Leaf)) -and $loc -notlike "$env:windir*"
            if ($safe -and (Test-Path $loc)) {
                Get-Process -ErrorAction SilentlyContinue | Where-Object { $_.Path -and $_.Path -like "$loc\*" } | Stop-Process -Force -ErrorAction SilentlyContinue
                Start-Sleep -Milliseconds 500
                Remove-Item $loc -Recurse -Force -ErrorAction SilentlyContinue
            }
            if (-not $loc -or -not (Test-Path $loc)) {
                Remove-Item $k.PSPath -Recurse -Force -ErrorAction SilentlyContinue
                $found += "removed $dn"
            } else { $found += "found $dn (could not fully remove)" }
        }
    }

    foreach ($h in @(Get-ChildItem 'Registry::HKEY_USERS' -ErrorAction SilentlyContinue)) {
        $rk = "Registry::$($h.Name)\Software\Microsoft\Windows\CurrentVersion\Run"
        if (-not (Test-Path $rk)) { continue }
        $props = Get-ItemProperty $rk
        foreach ($pp in $props.PSObject.Properties) {
            if ($pp.Name -like 'PS*') { continue }
            foreach ($f in $JunkFolders) {
                if ("$($pp.Value)" -like "*\$f\*") { Remove-ItemProperty $rk -Name $pp.Name -ErrorAction SilentlyContinue; $found += "removed startup entry $($pp.Name)"; break }
            }
        }
    }

    foreach ($t in @(Get-ScheduledTask -ErrorAction SilentlyContinue)) {
        $exec = (@($t.Actions) | ForEach-Object { $_.Execute }) -join ' '
        foreach ($f in $JunkFolders) {
            if ($exec -like "*\$f\*") {
                Unregister-ScheduledTask -TaskName $t.TaskName -TaskPath $t.TaskPath -Confirm:$false -ErrorAction SilentlyContinue
                $found += "removed task $($t.TaskName)"; break
            }
        }
    }

    if ($found.Count) {
        $stamp = Get-Date -Format 'MMM d'
        Add-ToList $Stats 'JunkRemoved' @($found | ForEach-Object { "$stamp - $_" })
        Log-Event 2200 Warning ("Junk/scam sweep: " + ($found -join '; '))
        return "WARN: " + ($found -join '; ')
    }
    'Nothing found'
}

function Get-AvStatus {
    $list = @()
    try {
        foreach ($p in Get-CimInstance -OperationTimeoutSec 20 -Namespace root\SecurityCenter2 -ClassName AntiVirusProduct) {
            $st = [int64]$p.productState
            $rt = ($st -shr 8) -band 0xFF
            $list += [pscustomobject]@{ Name = $p.displayName; On = ($rt -eq 0x10 -or $rt -eq 0x11); Current = (($st -band 0xFF) -eq 0) }
        }
    } catch { }
    $list
}

function Get-Threats([datetime]$from, [datetime]$to) {
    $names = @{}
    try { foreach ($t in Get-MpThreat) { $names["$($t.ThreatID)"] = $t.ThreatName } } catch { }
    $out = @()
    try {
        foreach ($d in Get-MpThreatDetection) {
            if ($d.InitialDetectionTime -ge $from -and $d.InitialDetectionTime -lt $to) {
                $n = $names["$($d.ThreatID)"]; if (-not $n) { $n = "Threat ID $($d.ThreatID)" }
                $out += [pscustomobject]@{ Name = $n; When = $d.InitialDetectionTime; Handled = [bool]$d.ActionSuccess }
            }
        }
    } catch { }
    $out
}

function Invoke-ThreatCleanup {
    # Finishes any threat Defender found but left waiting for someone to click "Start actions".
    $pending = @()
    try { $pending = @(Get-MpThreatDetection -ErrorAction Stop | Where-Object { -not $_.ActionSuccess -and $_.InitialDetectionTime -gt (Get-Date).AddDays(-30) }) } catch { return 'Defender not available' }
    if (-not $pending.Count) { return 'Nothing waiting' }
    $names = @{}
    try { foreach ($t in Get-MpThreat) { $names["$($t.ThreatID)"] = $t.ThreatName } } catch { }
    $list = @($pending | ForEach-Object { $n = $names["$($_.ThreatID)"]; if ($n) { $n } else { "Threat ID $($_.ThreatID)" } } | Sort-Object -Unique)
    try { Remove-MpThreat -ErrorAction Stop } catch { }
    Start-Sleep -Seconds 5
    $left = @()
    try { $left = @(Get-MpThreatDetection -ErrorAction Stop | Where-Object { -not $_.ActionSuccess -and $_.InitialDetectionTime -gt (Get-Date).AddDays(-30) }) } catch { }
    if ($left.Count) {
        Log-Event 3001 Warning "Defender could not finish removing: $($list -join '; ') on $env:COMPUTERNAME - a restart or a full/offline scan may be needed."
        return "WARN: $($left.Count) threat(s) still waiting - restart or run a full/offline scan ($($list -join '; '))"
    }
    Log-Event 3002 Information "Bliss finished removing threats Defender had left waiting on $env:COMPUTERNAME: $($list -join '; ')"
    "Removed $($pending.Count) threat(s) that were waiting for action: $($list -join '; ')"
}

function Test-Threats24h {
    $t = @(Get-Threats (Get-Date).AddDays(-1) (Get-Date).AddMinutes(1))
    if (-not $t.Count) { return 'No threats in the last 24 hours' }
    $msg = ($t | ForEach-Object { "$($_.Name)" + $(if ($_.Handled) { ' (removed)' } else { ' (NOT handled)' }) }) -join '; '
    # alert only for detections not alerted before (this check runs several times a day)
    $sentFile = Join-Path $Data 'threats-alerted.txt'
    $sent = @(); if (Test-Path $sentFile) { $sent = @(Get-Content $sentFile -ErrorAction SilentlyContinue) }
    $new = @($t | Where-Object { $sent -notcontains ("{0}|{1}" -f $_.Name, $_.When.ToString('s')) })
    if ($new.Count) {
        $nmsg = ($new | ForEach-Object { "$($_.Name)" + $(if ($_.Handled) { ' (removed)' } else { ' (NOT handled)' }) }) -join '; '
        Log-Event 3000 Error "Threats detected: $nmsg"
        $keep = @($sent + @($new | ForEach-Object { "{0}|{1}" -f $_.Name, $_.When.ToString('s') }) | Select-Object -Last 500)
        try { Set-Content -Path $sentFile -Value $keep -Encoding UTF8 } catch { }
    }
    # same threat found 3+ times in 24h = something keeps bringing it back
    $repeat = @($t | Group-Object Name | Where-Object { $_.Count -ge 3 })
    foreach ($g in $repeat) {
        $rk = "repeat|$($g.Name)|$((Get-Date).ToString('yyyy-MM-dd'))"
        if ($sent -notcontains $rk) {
            Log-Event 3003 Warning "$($g.Name) was found $($g.Count) times in 24 hours on $env:COMPUTERNAME - something keeps reinstalling it. Check Threat history (Where it was found) for the source."
            try { Add-Content -Path $sentFile -Value $rk -Encoding UTF8 } catch { }
        }
    }
    "WARN: $msg$(if (-not $new.Count) { ' (already reported)' })"
}

function Test-Health {
    $notes = @(); $level = 0
    $av = @(Get-AvStatus)
    $active = @($av | Where-Object { $_.On })
    if ($av.Count -and -not $active.Count) { $level = 2; $notes += 'Antivirus is turned off' }
    elseif ($active.Count -and -not @($active | Where-Object { $_.Current }).Count) { $level = [math]::Max($level, 1); $notes += 'Antivirus definitions out of date' }
    try {
        $mp = Get-MpComputerStatus
        if ($mp.AMRunningMode -eq 'Normal') {
            if (-not $mp.RealTimeProtectionEnabled) { $level = 2; $notes += 'Defender real-time protection is off' }
            if ($mp.AntivirusSignatureAge -gt 3) { $level = [math]::Max($level, 1); $notes += "Defender definitions are $($mp.AntivirusSignatureAge) days old" }
        }
    } catch { }
    $c = Get-CimInstance -OperationTimeoutSec 20 Win32_LogicalDisk -Filter "DeviceID='$env:SystemDrive'"
    $pct = [math]::Round(100 * $c.FreeSpace / $c.Size)
    if ($pct -lt 10) { $level = [math]::Max($level, 1); $notes += "Low disk space ($pct% free)" }
    if (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired') {
        $level = [math]::Max($level, 1); $notes += 'Restart needed to finish updates'
    }
    foreach ($d in @(Get-PhysicalDisk -ErrorAction SilentlyContinue)) {
        if ($d.HealthStatus -and "$($d.HealthStatus)" -ne 'Healthy') { $level = 2; $notes += "Drive $($d.FriendlyName) reports $($d.HealthStatus)" }
    }
    $sac = Get-SmartAppControl
    $Stats.SmartAppControl = $sac
    $name = @('Green', 'Amber', 'Red')[$level]
    $Stats.Health = $name
    $Stats.HealthNotes = @($notes)
    $msg = "Health $name ($pct% disk free, Smart App Control: $sac)"
    if ($notes) { $msg += ': ' + ($notes -join '; ') }
    if ($level -eq 2) { Log-Event 3000 Error $msg } elseif ($level -eq 1) { Log-Event 2000 Warning $msg }
    if ($level -gt 0) { "WARN: $msg" } else { $msg }
}

# ================================================================ WEEKLY STEPS

function Clear-TempFiles {
    $cutoff = (Get-Date).AddDays(-2)
    $paths = @("$env:windir\Temp")
    $chromeOn = [bool](Get-Process chrome -ErrorAction SilentlyContinue)
    $edgeOn   = [bool](Get-Process msedge -ErrorAction SilentlyContinue)
    foreach ($u in @(Get-ChildItem "$env:SystemDrive\Users" -Directory -ErrorAction SilentlyContinue)) {
        $paths += "$($u.FullName)\AppData\Local\Temp"
        if (-not $chromeOn) { $paths += @(Resolve-Path "$($u.FullName)\AppData\Local\Google\Chrome\User Data\*\Cache\Cache_Data" -ErrorAction SilentlyContinue | ForEach-Object { $_.Path }) }
        if (-not $edgeOn)   { $paths += @(Resolve-Path "$($u.FullName)\AppData\Local\Microsoft\Edge\User Data\*\Cache\Cache_Data" -ErrorAction SilentlyContinue | ForEach-Object { $_.Path }) }
    }
    [int64]$bytes = 0
    foreach ($p in $paths) {
        if (-not (Test-Path $p)) { continue }
        foreach ($f in @(Get-ChildItem $p -Recurse -File -Force -ErrorAction SilentlyContinue | Where-Object { $_.LastWriteTime -lt $cutoff })) {
            $len = $f.Length
            try { Remove-Item $f.FullName -Force -ErrorAction Stop; $bytes += $len } catch { }
        }
    }
    $Stats.BytesCleaned = [int64]$Stats.BytesCleaned + $bytes
    $skipped = @()
    if ($chromeOn) { $skipped += 'Chrome' }
    if ($edgeOn)   { $skipped += 'Edge' }
    $msg = "$([math]::Round($bytes / 1MB)) MB of temp files removed"
    if ($skipped) { $msg += " (skipped open browsers: $($skipped -join ', '))" }
    $msg
}

function Test-StartupItems {
    $file = Join-Path $Data 'startup.json'
    $now = @(Get-CimInstance -OperationTimeoutSec 20 Win32_StartupCommand -ErrorAction SilentlyContinue | Where-Object { $_.Name -notlike 'SWATPC*' } |
             ForEach-Object { "$($_.Name) | $($_.Command)" } | Sort-Object -Unique)
    $first = -not (Test-Path $file)
    $prev = @(Read-Json $file)
    ConvertTo-Json -InputObject $now | Set-Content $file -Encoding UTF8
    if ($first) { return "$($now.Count) startup programs recorded (first check)" }
    $new = @($now | Where-Object { $prev -notcontains $_ })
    if (-not $new.Count) { return "$($now.Count) startup programs, nothing new" }
    $names = @($new | ForEach-Object { ($_ -split ' \| ')[0] })
    Add-ToList $Stats 'NewStartupItems' $names
    "WARN: new startup programs: " + ($names -join ', ')
}

# ---------------------------------------------------------------- registry hive backups
# Windows stopped filling C:\Windows\System32\config\RegBack in Windows 10 1803 (0-byte files).
# Bliss turns Windows' own backup back on AND keeps its own weekly copies (newest 4) in
# C:\ProgramData\SWATPC\RegBackup\yyyy-MM-dd so a boot-rescue USB can put the hives back.
$RegBackupDir = Join-Path $Data 'RegBackup'
$RegCfgMgr    = 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Configuration Manager'
function Invoke-RegistryBackup {
    $cur = (Get-ItemProperty $RegCfgMgr -Name EnablePeriodicBackup -ErrorAction SilentlyContinue).EnablePeriodicBackup
    if ($cur -ne 1) {
        if ($null -eq $cur) { Set-Content (Join-Path $Data 'regbackup-setby-bliss.txt') (Get-Date).ToString('s') }
        New-ItemProperty $RegCfgMgr -Name EnablePeriodicBackup -Value 1 -PropertyType DWord -Force | Out-Null
    }
    New-Item $RegBackupDir -ItemType Directory -Force | Out-Null
    & icacls.exe $RegBackupDir /inheritance:r /grant:r '*S-1-5-18:(OI)(CI)F' '*S-1-5-32-544:(OI)(CI)F' | Out-Null
    # 3.9.29: SAM and SECURITY are no longer saved - "reg save HKLM\SECURITY" looks like password theft to
    # Defender (Trojan:Win32/Commando.B) and set off alerts. Windows' own RegBack still covers them.
    # Remove copies older versions left behind.
    Get-ChildItem $RegBackupDir -Recurse -File -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -in 'SAM', 'SECURITY' } | Remove-Item -Force -ErrorAction SilentlyContinue
    $sets = @(Get-ChildItem $RegBackupDir -Directory -ErrorAction SilentlyContinue |
              Where-Object { $_.Name -match '^\d{4}-\d{2}-\d{2}$' -and (Test-Path (Join-Path $_.FullName 'SYSTEM')) } | Sort-Object Name -Descending)
    if ($sets.Count -and ((Get-Date) - [datetime]::ParseExact($sets[0].Name, 'yyyy-MM-dd', $null)).TotalDays -lt 6.5) {
        return "Registry backup is current ($($sets[0].Name), $($sets.Count) kept)"
    }
    $free = (Get-PSDrive C).Free
    if ($free -lt 5GB) { return "WARN: registry backup skipped - only $([math]::Round($free / 1GB, 1)) GB free on C:" }
    $dest = Join-Path $RegBackupDir (Get-Date -Format 'yyyy-MM-dd')
    New-Item $dest -ItemType Directory -Force | Out-Null
    $bad = @()
    foreach ($h in @(@('HKLM\SYSTEM', 'SYSTEM'), @('HKLM\SOFTWARE', 'SOFTWARE'), @('HKU\.DEFAULT', 'DEFAULT'))) {
        $f = Join-Path $dest $h[1]
        if (Test-Path $f) { Remove-Item $f -Force }
        [void](& reg.exe save $h[0] $f /y 2>&1)
        if ($LASTEXITCODE -ne 0 -or -not (Test-Path $f) -or (Get-Item $f).Length -lt 8KB) { $bad += $h[1] }
    }
    if ($bad.Count) { Remove-Item $dest -Recurse -Force -ErrorAction SilentlyContinue; throw "registry backup failed for: $($bad -join ', ')" }
    Set-Content (Join-Path $dest 'README.txt') -Value @"
SWAT PC Bliss registry backup - $env:COMPUTERNAME - $(Get-Date -Format 'yyyy-MM-dd HH:mm') - Windows build $([Environment]::OSVersion.Version)
Hives: SYSTEM, SOFTWARE, DEFAULT (saved with reg save while Windows was running)
SAM and SECURITY are not copied here; use the ones in W:\Windows\System32\config\RegBack if needed.

To put them back from a boot-rescue USB (WinPE), with the Windows drive as W: (check the letter first):
  1. Rename the broken hive(s) in W:\Windows\System32\config  (for example SYSTEM -> SYSTEM.bad)
  2. Copy the same file(s) from this folder into W:\Windows\System32\config
  3. Start with SYSTEM alone and try to boot; then SOFTWARE if needed.
  Windows' own copy (if it ran) is in W:\Windows\System32\config\RegBack
  Older copies sit next to this folder (newest 4 kept). Programs or updates installed after
  this date may need repair or reinstall after a restore.
"@
    $all = @(Get-ChildItem $RegBackupDir -Directory | Where-Object { $_.Name -match '^\d{4}-\d{2}-\d{2}$' } | Sort-Object Name -Descending)
    $all | Select-Object -Skip 4 | ForEach-Object { Remove-Item $_.FullName -Recurse -Force -ErrorAction SilentlyContinue }
    $mb = [math]::Round(((Get-ChildItem $dest -File | Measure-Object Length -Sum).Sum) / 1MB)
    "Registry hives saved to $dest ($mb MB, keeping $([math]::Min($all.Count, 4)) weekly copies)"
}

function New-BlissRestorePoint([string]$label) {
    Checkpoint-Computer -Description "SWAT PC Bliss - $label" -RestorePointType MODIFY_SETTINGS
    $Stats.RestorePoints = [int]$Stats.RestorePoints + 1
    "Restore point created ($label)"
}

function Start-QuickScan {
    $mode = (Get-MpComputerStatus).AMRunningMode
    if ($mode -ne 'Normal') { return "Skipped - Defender is in $mode mode (another antivirus is active)" }
    Start-MpScan -ScanType QuickScan
    'Quick scan finished'
}

# ================================================================ MONTHLY STEPS

function Invoke-SystemRepair {
    # 3.10.0: lowest CPU priority so whoever is using the PC always comes first
    $d = Start-Process dism.exe -ArgumentList '/Online', '/Cleanup-Image', '/RestoreHealth', '/Quiet' -WindowStyle Hidden -PassThru
    Set-LowPriority $d; $d.WaitForExit()
    if ($d.ExitCode -eq 0) { $Stats.Dism = 'Windows image healthy' } else { $Stats.Dism = "DISM returned code $($d.ExitCode)" }

    $tmp = Join-Path $Data 'sfc-last.txt'
    $sp = Start-Process sfc.exe -ArgumentList '/scannow' -WindowStyle Hidden -RedirectStandardOutput $tmp -PassThru
    Set-LowPriority $sp; $sp.WaitForExit()
    $o = ((Get-Content $tmp -Raw -ErrorAction SilentlyContinue) -replace "`0", '')
    if ($o -match 'did not find any integrity violations') { $Stats.Sfc = 'No problems found' }
    elseif ($o -match 'successfully repaired')             { $Stats.Sfc = 'Found and repaired damaged system files' }
    elseif ($o -match 'unable to fix')                     { $Stats.Sfc = 'Found damage it could not fix' }
    else                                                   { $Stats.Sfc = 'Could not complete' }

    $msg = "DISM: $($Stats.Dism); SFC: $($Stats.Sfc)"
    if ($d.ExitCode -ne 0 -or $Stats.Sfc -notmatch 'No problems|repaired') { "WARN: $msg" } else { $msg }
}

function Invoke-DiskCleanup {
    $vc = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\VolumeCaches'
    # Deliberately NOT included: Downloads folder, Recycle Bin, Previous Windows installations
    $cats = @('Active Setup Temp Folders', 'Delivery Optimization Files', 'Downloaded Program Files', 'Internet Cache Files',
              'Old ChkDsk Files', 'Setup Log Files', 'System error memory dump files', 'System error minidump files',
              'Temporary Files', 'Temporary Setup Files', 'Thumbnail Cache', 'Update Cleanup',
              'Windows Error Reporting Files', 'Windows Upgrade Log Files', 'D3D Shader Cache')
    foreach ($c in $cats) {
        $k = Join-Path $vc $c
        if (Test-Path $k) { New-ItemProperty -Path $k -Name 'StateFlags0099' -Value 2 -PropertyType DWord -Force | Out-Null }
    }
    $before = Get-FreeBytes
    $p = Start-Process cleanmgr.exe -ArgumentList '/sagerun:99' -WindowStyle Hidden -PassThru
    Set-LowPriority $p
    $timedOut = -not $p.WaitForExit(45 * 60 * 1000)
    if ($timedOut) { try { $p.Kill() } catch { } }
    $c = Start-Process dism.exe -ArgumentList '/Online', '/Cleanup-Image', '/StartComponentCleanup', '/Quiet' -WindowStyle Hidden -PassThru
    Set-LowPriority $c; $c.WaitForExit()
    [int64]$freed = [math]::Max([int64]0, [int64]((Get-FreeBytes) - $before))
    $Stats.BytesCleaned = [int64]$Stats.BytesCleaned + $freed
    $msg = "$([math]::Round($freed / 1MB)) MB freed by Disk Cleanup"
    if ($timedOut) { "WARN: $msg (Disk Cleanup timed out)" } else { $msg }
}

function Test-DriveHealth {
    $parts = @(); $warn = $false
    foreach ($d in @(Get-PhysicalDisk -ErrorAction SilentlyContinue)) {
        $r = $null
        try { $r = $d | Get-StorageReliabilityCounter -ErrorAction Stop } catch { }
        $txt = "$($d.FriendlyName): $($d.HealthStatus)"
        if ($r -and $r.Wear -ne $null) { $txt += ", $($r.Wear)% worn" ; if ($r.Wear -ge 80) { $warn = $true } }
        if ("$($d.HealthStatus)" -ne 'Healthy') { $warn = $true }
        $parts += $txt
    }
    if (-not $parts.Count) { $parts = @('Drive info not available') }
    $Stats.DriveHealth = $parts -join '; '
    if ($warn) { Log-Event 3000 Error "Drive health: $($Stats.DriveHealth)"; "WARN: $($Stats.DriveHealth)" } else { $Stats.DriveHealth }
}

function Start-FullScan {
    $mode = (Get-MpComputerStatus).AMRunningMode
    if ($mode -ne 'Normal') { return "Skipped - Defender is in $mode mode" }
    # 3.10.0: keep Defender's scans to about 20% CPU so the PC stays usable while it scans
    try { Set-MpPreference -ScanAvgCPULoadFactor 20 -ErrorAction Stop } catch { }
    $p = Start-Process "$env:ProgramFiles\Windows Defender\MpCmdRun.exe" -ArgumentList '-Scan', '-ScanType', '2' -WindowStyle Hidden -PassThru
    Set-LowPriority $p
    'Full scan started in the background (limited to about 20% CPU)'
}

function Set-LowPriority($proc) {
    if (-not $proc) { return }
    try { $proc.PriorityClass = [Diagnostics.ProcessPriorityClass]::Idle } catch { }
}

# ================================================================ REPORT

function Get-UpdatesInstalled([datetime]$from, [datetime]$to) {
    $list = @()
    try {
        $sess = New-Object -ComObject Microsoft.Update.Session
        $h = $sess.CreateUpdateSearcher()
        $n = $h.GetTotalHistoryCount()
        if ($n -gt 0) {
            foreach ($e in $h.QueryHistory(0, [math]::Min($n, 300))) {
                $when = $e.Date.ToLocalTime()
                if ($e.ResultCode -eq 2 -and $e.Operation -eq 1 -and $when -ge $from -and $when -lt $to -and
                    $e.Title -notlike '*Security Intelligence Update*' -and $e.Title -notlike '*Definition Update*') { $list += $e.Title }
            }
        }
    } catch { }
    @($list | Select-Object -Unique)
}

function Get-BlockedApps([datetime]$from, [datetime]$to) {
    $out = @()
    $log = Join-Path $Data 'events\blocked.log'
    foreach ($l in @(Get-Content $log -ErrorAction SilentlyContinue)) {
        $p = $l -split '\|'
        $when = [datetime]::MinValue
        if ($p.Count -ge 2 -and [datetime]::TryParse($p[0], [ref]$when) -and $when -ge $from -and $when -lt $to) { $out += $p[1] }
    }
    $out
}

function Get-WinVersion {
    $cv = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
    $os = (Get-CimInstance -OperationTimeoutSec 20 Win32_OperatingSystem).Caption -replace '^Microsoft\s+', ''
    "$os $($cv.DisplayVersion) (build $($cv.CurrentBuild).$($cv.UBR))"
}

function New-BlissReport([string]$ym) {
    $from = [datetime]::ParseExact("$ym-01", 'yyyy-MM-dd', $null)
    $to   = $from.AddMonths(1)
    if ($ym -eq $Stats.Month) { $st = $Stats } else { $st = Get-Stats $ym }

    $threats = @(Get-Threats $from $to)
    $blocked = @(Get-BlockedApps $from $to)
    $updates = @(Get-UpdatesInstalled $from $to)
    $co   = Cfg 'CompanyName' 'SWAT PC'
    $plan = Cfg 'PlanName' 'Bliss'
    $tier = 1; [void][int]::TryParse((Cfg 'Tier' '1'), [ref]$tier); $tier = [math]::Min([math]::Max($tier, 1), 3)
    $tierName = @("$plan Protect", "$plan Plus", "$plan Complete")[$tier - 1]
    $health = if ($st.Health) { $st.Health } else { 'Unknown' }
    $hColor = @{ Green = '#1e9e4a'; Amber = '#d9951a'; Red = '#d02828'; Unknown = '#888888' }[$health]
    $hText  = @{ Green = 'Healthy and protected'; Amber = "Protected - we're on it"; Red = 'Action needed'; Unknown = 'Not checked yet' }[$health]
    $mb = [math]::Round([int64]$st.BytesCleaned / 1MB)
    $blockedGroups = @($blocked | Group-Object | Sort-Object Count -Descending | ForEach-Object { if ($_.Count -gt 1) { "$($_.Name) (stopped $($_.Count) times)" } else { $_.Name } })
    $junk = @($st.JunkRemoved)
    $monthName = $from.ToString('MMMM yyyy')

    function Row($label, $value) {
        "<tr><td style='padding:9px 14px;border-bottom:1px solid #eee;color:#555'>$label</td><td style='padding:9px 14px;border-bottom:1px solid #eee;font-weight:600;text-align:right'>$value</td></tr>"
    }
    function ListHtml($items, $empty) {
        $items = @($items | Where-Object { $_ })
        if (-not $items.Count) { return "<p style='color:#777;margin:4px 0 0'>$empty</p>" }
        "<ul style='margin:6px 0 0 18px;padding:0;color:#333'>" + (($items | ForEach-Object { "<li style='margin:2px 0'>$(HtmlEnc $_)</li>" }) -join '') + '</ul>'
    }
    function Section($title, $body) { "<h3 style='margin:22px 0 4px;font-size:15px;color:#222'>$title</h3>$body" }

    $rows  = (Row 'Protection status' "<span style='color:$hColor'>$hText</span>")
    $rows += (Row 'Threats found and removed' $threats.Count)
    $rows += (Row 'Unsafe programs stopped' $blockedGroups.Count)
    $rows += (Row 'Junk programs removed' $junk.Count)
    $rows += (Row 'Space cleaned up' "$mb MB")
    $rows += (Row 'Windows updates installed' $updates.Count)
    $rows += (Row 'Restore points created' ([int]$st.RestorePoints))
    $rows += (Row 'System file check' $(if ($st.Sfc) { HtmlEnc $st.Sfc } else { 'Scheduled' }))
    $rows += (Row 'Drive health' $(if ($st.DriveHealth) { HtmlEnc $st.DriveHealth } else { 'Scheduled' }))
    if ($st.SmartAppControl -eq 'On') { $rows += (Row 'Smart App Control' 'On') }
    $rows += (Row 'Windows version' (HtmlEnc (Get-WinVersion)))

    $threatItems = @($threats | ForEach-Object { "$($_.Name) - $($_.When.ToString('MMM d'))" + $(if ($_.Handled) { ' - removed' } else { ' - needs attention' }) })
    $details  = Section 'Threats' (ListHtml $threatItems 'No threats this month.')
    $details += Section 'Unsafe programs stopped' (ListHtml $blockedGroups 'Nothing tried to run.')
    $details += Section 'Junk removed' (ListHtml $junk 'Nothing to remove.')
    $details += Section 'Windows updates' (ListHtml @($updates | Select-Object -First 12) 'No updates this month.')
    if (@($st.NewStartupItems).Count) { $details += Section 'New startup programs we noticed' (ListHtml $st.NewStartupItems '') }
    if (@($st.HealthNotes).Count) { $details += Section 'Notes' (ListHtml $st.HealthNotes '') }

    $phone = HtmlEnc (Cfg 'Phone' '')
    $html = @"
<!DOCTYPE html>
<html><head><meta charset="utf-8"><title>$co $plan Report - $monthName</title></head>
<body style="margin:0;background:#f2f4f7;font-family:Segoe UI,Arial,sans-serif">
<div style="max-width:620px;margin:0 auto;padding:24px 12px">
 <div style="background:#14213d;color:#fff;border-radius:10px 10px 0 0;padding:22px 24px">
  <div style="font-size:13px;letter-spacing:1px;opacity:.8">$(HtmlEnc $co.ToUpper())</div>
  <div style="font-size:24px;font-weight:700;margin-top:2px">$(HtmlEnc $plan) Monthly Report</div>
  <div style="font-size:14px;opacity:.85;margin-top:6px">$monthName &middot; $(HtmlEnc $env:COMPUTERNAME) &middot; $(HtmlEnc $tierName)</div>
 </div>
 <div style="background:#fff;border-radius:0 0 10px 10px;padding:8px 24px 24px">
  <div style="margin:18px 0;padding:14px 16px;border-left:5px solid $hColor;background:#fafafa;font-size:16px">
   <b style="color:$hColor">$hText</b><br><span style="color:#666;font-size:13px">Your computer is monitored and maintained by $(HtmlEnc $co) every day.</span>
  </div>
  <table style="width:100%;border-collapse:collapse;font-size:14px">$rows</table>
  <div style="font-size:14px">$details</div>
  <div style="margin-top:26px;padding-top:14px;border-top:1px solid #eee;color:#666;font-size:13px">
   Questions? Call $(HtmlEnc $co) at <b>$phone</b>.<br>
   Never let anyone who calls you out of the blue onto your computer. If in doubt, hang up and call us.
  </div>
 </div>
</div>$modals</body></html>
"@
    $file = Join-Path $Data "reports\Bliss-Report-$ym.html"
    Set-Content -Path $file -Value $html -Encoding UTF8
    # courtesy remote sessions (technician-started, client accepted, on a Protect / Plus / trial PC)
    $courtesy = @(Get-Content $CourtesyLogFile -ErrorAction SilentlyContinue | Where-Object { $_ -like "$ym*" }).Count
    if ($courtesy -and $ym -ne (Get-Date -Format 'yyyy-MM')) {
        Log-Event 2732 Information "$courtesy courtesy remote session(s) on $env:COMPUTERNAME ($tierName) in $monthName."
        Send-Push "Bliss monthly: $(Get-WhoLabel)" "$courtesy courtesy remote session(s) in $monthName on $tierName. Worth offering $plan Complete in person." 'low' 'bar_chart'
    }
    [pscustomobject]@{
        Computer = $env:COMPUTERNAME; Month = $ym; Tier = $tierName; Health = $health; Threats = $threats.Count
        UnsafeStopped = $blockedGroups.Count; JunkRemoved = $junk.Count; MBCleaned = $mb; Updates = $updates.Count
        RestorePoints = [int]$st.RestorePoints; Sfc = $st.Sfc; DriveHealth = $st.DriveHealth
        CourtesyRemoteSessions = $courtesy
    } | ConvertTo-Json | Set-Content (Join-Path $Data "reports\Bliss-Report-$ym.json") -Encoding UTF8

    if ($ShowReport) { Copy-Item $file (Join-Path $env:PUBLIC "Desktop\Bliss Report $ym.html") -Force }
    "Saved $file - threats $($threats.Count), unsafe stopped $($blockedGroups.Count), junk $($junk.Count), $mb MB cleaned, $($updates.Count) updates"
}

# ================================================================ STATUS FILE (read by the tray panel)

function Get-InstalledNames {
    $roots = @('HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall')
    foreach ($h in @(Get-ChildItem 'Registry::HKEY_USERS' -ErrorAction SilentlyContinue)) { $roots += "Registry::$($h.Name)\Software\Microsoft\Windows\CurrentVersion\Uninstall" }
    $names = @()
    foreach ($r in $roots) {
        foreach ($k in @(Get-ChildItem $r -ErrorAction SilentlyContinue)) {
            $n = (Get-ItemProperty $k.PSPath -Name DisplayName -ErrorAction SilentlyContinue).DisplayName
            if ($n) { $names += $n }
        }
    }
    $names
}

function Get-FirewallState {
    $base = 'HKLM:\SYSTEM\CurrentControlSet\Services\SharedAccess\Parameters\FirewallPolicy'
    $vals = @('DomainProfile', 'StandardProfile', 'PublicProfile' | ForEach-Object { (Get-ItemProperty "$base\$_" -Name EnableFirewall -ErrorAction SilentlyContinue).EnableFirewall })
    $pol = 'HKLM:\SOFTWARE\Policies\Microsoft\WindowsFirewall'
    $polVals = @('DomainProfile', 'StandardProfile', 'PublicProfile' | ForEach-Object { (Get-ItemProperty "$pol\$_" -Name EnableFirewall -ErrorAction SilentlyContinue).EnableFirewall })
    if (@($polVals | Where-Object { $_ -eq 0 }).Count -or @($vals | Where-Object { $_ -eq 0 }).Count) { return 'Off' }
    if (@($vals | Where-Object { $_ -eq 1 }).Count) { return 'On' }
    'Unknown'
}
function Get-LastUpdateDate {
    try {
        $d = @(Get-CimInstance -OperationTimeoutSec 20 Win32_QuickFixEngineering -ErrorAction Stop | ForEach-Object {
                $v = $_.InstalledOn; $dt = [datetime]::MinValue
                if ($v -is [datetime]) { $v }
                elseif ([datetime]::TryParse([string]$v, [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]::None, [ref]$dt)) { $dt }
                elseif ([datetime]::TryParse([string]$v, [ref]$dt)) { $dt }
             } | Where-Object { $_ -and $_.Year -gt 2000 }) | Sort-Object -Descending | Select-Object -First 1
        if ($d) { return $d.ToString('yyyy-MM-dd') }
    } catch { }
    ''
}

# Bliss Cloud (3.11.1): the dashboard page shows backup status live. A page opened from disk can't read
# status.json, but it can load a .js file next to it, so this copies the status into cloud-status.js.
# ---------------------------------------------------------------- Bliss Cloud: How it works (3.11.1)
function Write-CloudHowPage {
    if (-not (Test-Path (Join-Path $env:ProgramData 'BlissCloud\status.json'))) { return 'Bliss Cloud not installed' }
    $co = Cfg 'CompanyName' 'SWAT PC'; $phone = Cfg 'Phone' ''
    $css = ":root{--bg:#0a0d14;--tile:#121823;--line:#1e2633;--ink:#e8ecf3;--mut:#8a94a6;--g:#34d399;--a:#fbbf24;--b:#60a5fa}*{box-sizing:border-box;margin:0;padding:0}" +
        "body{background:var(--bg);color:var(--ink);font-family:'Segoe UI Variable Text','Segoe UI',system-ui,sans-serif;padding:22px 26px}.wrap{max-width:860px;margin:0 auto}a{color:var(--b);text-decoration:none}" +
        ".brand{font-size:20px;font-weight:700;margin-bottom:16px}.brand span{color:var(--mut);font-weight:400;font-size:14px;margin-left:8px}h1{font-size:26px;margin-bottom:6px}.lead{color:var(--mut);font-size:14px;margin-bottom:18px;line-height:1.5}" +
        ".tile{background:var(--tile);border:1px solid var(--line);border-radius:18px;padding:16px 20px;margin-bottom:12px}h2{font-size:15px;margin-bottom:8px}p,li{font-size:13.5px;line-height:1.55;color:#c9d1dc}ul{margin-left:18px}li{margin:3px 0}" +
        ".k{color:var(--g);font-weight:650}.fine{color:var(--mut);font-size:12px;line-height:1.5}.foot{color:#5d6678;font-size:11.5px;margin-top:18px}"
    $t = { param($x) HtmlEnc $x }
    $html = "<!DOCTYPE html><html lang='en'><head><meta charset='utf-8'><meta name='viewport' content='width=device-width,initial-scale=1'><title>How Bliss Cloud works &middot; $(& $t $co)</title><style>$css</style></head><body><div class='wrap'>" +
        "<div class='brand'>$(& $t $co)<span>Bliss Cloud</span></div><h1>How Bliss Cloud works</h1>" +
        "<div class='lead'>An encrypted copy of your files in $(& $t $co)'s secure cloud, kept up to date automatically. You don't need to do anything once it's on.</div>" +
        "<div class='tile'><h2>When it backs up</h2><ul><li><span class='k'>Every hour</span>, quietly in the background. You can keep working.</li><li>The first backup sends everything, so it can take a while. After that, only files that changed are sent, which takes seconds.</li><li>On a laptop, hourly backups wait until it's plugged in, so your battery isn't drained.</li><li>Just saved something important? Click <b>Back up now</b> on your dashboard or in the cloud window.</li></ul></div>" +
        "<div class='tile'><h2>What's included</h2><ul><li><span class='k'>Always:</span> Desktop, Documents, Pictures, browser bookmarks and favorites, contacts, and shared Public documents.</li><li><span class='k'>Your choice:</span> Music, Videos and Downloads. Turn each one on or off with its checkbox.</li><li>Programs and Windows itself aren't backed up; $(& $t $co) can reinstall those.</li></ul></div>" +
        "<div class='tile'><h2>How far back you can go</h2><ul><li>Every backup is kept for <span class='k'>30 days</span>, so a file deleted or changed by mistake in the last month can be brought back from almost any hour.</li><li>After that, one backup per month is kept for <span class='k'>6 months</span>.</li></ul></div>" +
        "<div class='tile'><h2>Getting a file back</h2><ul><li>Click <b>Find a file or folder</b>, type part of its name, pick the version you want, and click <b>Restore</b>.</li><li>A whole folder comes back with everything inside it, just as it was on that day.</li><li>It's copied into a <b>Restored files</b> folder on your Desktop, or on a flash drive or external drive if you pick one under <b>Restore to</b>. Nothing is overwritten.</li><li>Before anything is restored, Bliss Cloud checks there's enough space on the drive you picked.</li><li>Deleted something by mistake? Click <b>Recently deleted</b> to see files and folders deleted in the last 30 days and get them back in one click.</li><li>Need everything back, or moving to a new computer? Call $(& $t $co)$(if ($phone) { " at $(& $t $phone)" }) and we'll do it for you.</li></ul></div>" +
        "<div class='tile'><h2>When your storage is full</h2><ul><li>Your important files (Desktop, Documents, Pictures) always come first.</li><li>If space runs out, Downloads are left out first, then Videos, then Music, and the cloud icon turns yellow.</li><li>You can turn a folder off, or add more storage from <b>Upgrade storage</b>.</li></ul></div>" +
        "<div class='tile'><h2>Privacy</h2><ul><li>Your backup is encrypted on your computer before it's sent, and each computer has its own private backup.</li><li>$(& $t $co) keeps the key so we can restore files for you. No one else can read your backup.</li></ul></div>" +
        "<div class='tile'><h2>Turning it off, or deleting your backup</h2><ul><li><b>Turn off:</b> backups stop and your cloud copy is kept for 30 days in case you change your mind.</li><li><b>Delete my backup:</b> backups stop and your files are permanently deleted after <span class='k'>7 days</span>. You'll get a reminder 2 days before, and you can cancel any time until then.</li></ul></div>" +
        "<div class='tile fine'>Bliss Cloud is a second copy of your files, not the only one. Please keep your own copy of important files on an external drive. Full details are in the Bliss Cloud terms, shown when you turn it on and in the cloud window.</div>" +
        "<div class='foot'><a href='My Bliss Protection.html'>&#8249; Back to my dashboard</a></div></div></body></html>"
    $p = Join-Path (Join-Path $Data 'Bliss') 'Bliss Cloud - How it works.html'
    Set-Content -Path $p -Value $html -Encoding UTF8
    'Saved'
}
function Write-CloudStatusJs {
    $src = Join-Path $env:ProgramData 'BlissCloud\status.json'
    $dst = Join-Path (Join-Path $Data 'Bliss') 'cloud-status.js'
    if (-not (Test-Path $src)) { if (Test-Path $dst) { Remove-Item $dst -Force -ErrorAction SilentlyContinue }; return 'Bliss Cloud not installed' }
    try {
        $c = Get-Content $src -Raw -ErrorAction Stop | ConvertFrom-Json
        $o = [ordered]@{ state = [string]$c.state; enabled = [bool]$c.enabled; lastSuccess = [string]$c.lastSuccess; sizeGB = $c.sizeGB; sizeMB = $c.sizeMB; filesTotal = $c.filesTotal; capGB = $c.capGB; message = [string]$c.message; skipped = @($c.skipped | ForEach-Object { [string]$_ }); leftOut = @($c.leftOut | ForEach-Object { [string]$_ }); folderGB = $c.folderGB; deleteAt = [string]$c.deleteAt; external = $c.external; tested = $c.tested; restore = $c.restore; warning = [string]$c.warning; updated = (Get-Date).ToString('s') }
        $json = ($o | ConvertTo-Json -Compress) -replace '</', '<\/'
        New-Item -ItemType Directory -Path (Split-Path $dst) -Force | Out-Null
        [IO.File]::WriteAllText($dst, "window.blissCloud = $json;", (New-Object Text.UTF8Encoding($false)))
        'Saved'
    } catch { "Could not read Bliss Cloud status: $($_.Exception.Message)" }
}
function Get-BackupStatus {
    # Bliss Cloud (3.11.0): when it's installed on this PC, it is the backup that's reported
    $bc = Join-Path $env:ProgramData 'BlissCloud\status.json'
    if (Test-Path $bc) {
        try {
            $c = Get-Content $bc -Raw -ErrorAction Stop | ConvertFrom-Json
            $when = ''
            $d = [datetime]::MinValue
            if ([datetime]::TryParse([string]$c.lastSuccess, [ref]$d)) { $when = if ($d.Date -eq (Get-Date).Date) { " $($d.ToString('h:mm tt'))" } else { " $($d.ToString('MMM d'))" } }
            switch ([string]$c.state) {
                'off'     { return [pscustomobject]@{ State = -1; Text = 'Bliss Cloud (off)' } }
                'full'    { return [pscustomobject]@{ State = 1;  Text = 'Bliss Cloud (full)' } }
                'over'    { return [pscustomobject]@{ State = 2;  Text = 'Bliss Cloud (over the limit)' } }
                'error'   { return [pscustomobject]@{ State = 1;  Text = 'Bliss Cloud (last backup failed)' } }
                default   { return [pscustomobject]@{ State = 0;  Text = "Bliss Cloud (backed up$when)" } }
            }
        } catch { }
    }
    $running = @(); $notRunning = @()
    $procs = @(Get-Process -ErrorAction SilentlyContinue | ForEach-Object { $_.ProcessName })
    $installed = @(Get-InstalledNames)

    # OneDrive only counts when someone is signed in (it comes with Windows)
    $odSigned = $false
    foreach ($h in @(Get-ChildItem 'Registry::HKEY_USERS' -ErrorAction SilentlyContinue)) {
        $acc = "Registry::$($h.Name)\Software\Microsoft\OneDrive\Accounts"
        foreach ($a in @(Get-ChildItem $acc -ErrorAction SilentlyContinue)) {
            if ((Get-ItemProperty $a.PSPath -Name UserEmail -ErrorAction SilentlyContinue).UserEmail) { $odSigned = $true }
        }
    }
    if ($odSigned) { if ($procs -contains 'OneDrive') { $running += 'OneDrive' } else { $notRunning += 'OneDrive' } }

    # name, process names, service names, installed-program name pattern
    $products = @(
        @('Google Drive', @('GoogleDriveFS'), @(), '*Google Drive*'),
        @('Dropbox', @('Dropbox'), @(), 'Dropbox*'),
        @('Carbonite', @('CarboniteUI', 'CarboniteService'), @('CarboniteService'), '*Carbonite*'),
        @('Backblaze', @('bzbui', 'bztray', 'bzserv'), @('bzserv'), 'Backblaze*'),
        @('IDrive', @('IDriveWinService', 'id_service', 'IDriveTray'), @(), 'IDrive*'),
        @('Acronis', @('TrueImageMonitor', 'TrueImage'), @(), '*Acronis*'),
        @('iCloud Drive', @('iCloudDrive', 'iCloudServices'), @(), 'iCloud*')
    )
    foreach ($p in $products) {
        $isRunning = $false
        foreach ($pn in $p[1]) { if ($procs -contains $pn) { $isRunning = $true } }
        foreach ($sn in $p[2]) { $s = Get-Service -Name $sn -ErrorAction SilentlyContinue; if ($s -and $s.Status -eq 'Running') { $isRunning = $true } }
        if ($isRunning) { $running += $p[0] }
        elseif (@($installed | Where-Object { $_ -like $p[3] }).Count) { $notRunning += $p[0] }
    }
    if ($running.Count) { $text = ($running -join ', '); if ($notRunning.Count) { $text += " ($($notRunning -join ', ') not running)" }; return [pscustomobject]@{ State = 0; Text = $text } }
    if ($notRunning.Count) { return [pscustomobject]@{ State = 1; Text = (($notRunning -join ', ') + ' (not running)') } }
    [pscustomobject]@{ State = -1; Text = 'Not monitored' }
}

function Write-StatusFile {
    $fw = Get-FirewallState
    $blocks = 0
    foreach ($r in $IfeoRoots) {
        foreach ($k in @(Get-ChildItem $r -ErrorAction SilentlyContinue)) {
            if ((Get-ItemProperty $k.PSPath -Name Debugger -ErrorAction SilentlyContinue).Debugger -like '*SWATPC-*') { $blocks++ }
        }
    }
    $popups = (Get-ItemProperty 'HKLM:\SOFTWARE\Policies\Google\Chrome' -Name DefaultNotificationsSetting -ErrorAction SilentlyContinue).DefaultNotificationsSetting -eq 2
    $web = 'n/a'
    $svcName = Cfg 'WebFilterService'
    if ($svcName) {
        $svc = Get-Service -Name $svcName -ErrorAction SilentlyContinue
        $web = if ($svc -and $svc.Status -eq 'Running') { 'On' } else { 'Off' }
    }
    $lastUpd = Get-LastUpdateDate
    $bk = Get-BackupStatus
    [pscustomobject]@{
        Updated      = (Get-Date).ToString('s')
        Backup       = $bk.Text
        BackupState  = $bk.State
        Task         = $Task
        Health       = $Stats.Health
        HealthNotes  = @($Stats.HealthNotes)
        Firewall     = $fw
        ScamBlocking = ($blocks -gt 0 -and $popups)
        BlockListVersion = $BlockListVersion
        BlockListChecked = [string]$State.BlockListCheckedAt
        UpdatesOn    = ((Get-Service wuauserv -ErrorAction SilentlyContinue).StartType -ne 'Disabled')
        WebFilter    = $web
        WebListVersion = $WebListVersion
        WebSites     = $WebSiteCount
        RebootNeeded = (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired')
        LastUpdate   = $lastUpd
        SmartAppControl = (Get-SmartAppControl)
        TuneupActive = [bool](Get-StateTime 'MCycleStart')
        TuneupDone   = @(@('M_Restore', 'M_Drive', 'M_Repair', 'M_Cleanup', 'M_Scan') | Where-Object { [string]$State.$_ }).Count
        TuneupLast   = [string]$State.LastMonthlyAt
        RemovalRequested = [bool](Test-Path (Join-Path $Data 'removal-request.json'))
        PlanEnded    = [bool](Test-Path (Join-Path $Data 'plan-ended.flag'))
    } | ConvertTo-Json | Set-Content (Join-Path $Data 'status.json') -Encoding UTF8
    "Saved (firewall $fw, scam blocking $($blocks -gt 0 -and $popups), last update $lastUpd)"
}

# ================================================================ "MY PROTECTION" PAGE (opened from the tray)


# ---------------------------------------------------------------- real support numbers
$BuiltInContacts = @"
# SWAT PC Bliss - Real support numbers
# Every Bliss PC downloads this daily and shows it on the client's dashboard ("Real support numbers").
# Every number here comes from the company's OWN website (never a search result or ad).
# Format:  Company | Phone (or a short note if there is no phone) | Official website | Short tip
# Sections become the categories clients see. Keep tips short.
# Bump the version on every change (date, plus .2 .3 for more than one change in a day).
Version: 2026.12.12
Verified: 2026-12-12

[Computers & Windows]
Microsoft (Windows, Office, Outlook.com) | No call-in line for home users | https://support.microsoft.com/contactus | Start online to chat or have Microsoft call you. Real Microsoft messages never show a phone number.
Apple (Mac, iPhone, iPad, Apple ID) | 1-800-275-2273 | https://support.apple.com/contact | Locked out of an Apple ID? Use iforgot.apple.com.
Dell | 1-800-624-9896 | https://www.dell.com/support | Tech support, 24/7. Have your Service Tag ready (sticker on the computer).
HP (computers & printers) | No public phone number | https://support.hp.com/us-en/contact-hp | Open a case on HP's site and HP gives you the right number. Any "HP support number" from a search is likely a scam.
Lenovo | 1-855-253-6686 | https://pcsupport.lenovo.com/us/en/contact-us | Choose technical support in the phone menu.
Acer | 1-866-706-2237 | https://www.acer.com/us-en/support/contact-acer | 24/7. Have your serial number (SNID) ready.
ASUS | 1-888-678-3688 | https://www.asus.com/us/support/callus/ | Mon-Fri 6 AM-9 PM, Sat-Sun 6 AM-5 PM Pacific.

[Printers]
HP printers | No public phone number | https://support.hp.com/us-en/contact-hp | Open a case on HP's site first - HP then shows you the number.
Canon | 1-800-652-2666 | https://www.usa.canon.com/contact-us/support | 1-800-OK-CANON, Mon-Fri. Some printers must be registered with Canon first.
Epson | Number depends on your printer | https://epson.com/support | Find your printer model, then open its Contact Us tab for the right number.
Brother | 1-877-276-8437 | https://www.brother-usa.com/support | 1-877-BROTHER.

[Email & accounts]
Gmail / Google account | No phone support | https://support.google.com/mail | Google never calls about your account and never charges to recover it. Recover at accounts.google.com/signin/recovery.
Yahoo Mail | No free phone support | https://help.yahoo.com | Reset your password free at login.yahoo.com/forgot. Yahoo's only phone help is a paid plan you buy on yahoo.com.
AOL Mail | 1-800-358-4860 | https://help.aol.com | Number shown on help.aol.com. Reset your password free at login.aol.com/forgot. Some AOL live-help plans cost money.
Outlook.com / Hotmail | No call-in line | https://account.live.com/acsr | Locked out? Use Microsoft's free account recovery form.
Apple ID / iCloud | 1-800-275-2273 | https://iforgot.apple.com | Apple Support. Reset your Apple ID password at iforgot.apple.com.

[Cell phone carriers]
Verizon | 1-800-922-0204 | https://www.verizon.com/support/contact-us/ | Or dial *611 from your Verizon phone.
AT&T Wireless | 1-800-331-0500 | https://www.att.com/support/ | Or dial 611 from your AT&T phone. 24/7.
T-Mobile | 1-800-937-8997 | https://www.t-mobile.com/contact | Or dial 611 from your T-Mobile phone.

[Internet providers]
Spectrum | Use the number on your Spectrum bill | https://www.spectrum.net/support | Spectrum doesn't post one number for everyone - trust your bill or your account page.
Xfinity / Comcast | 1-800-934-6489 | https://www.xfinity.com/support/contact-us | 1-800-XFINITY.
AT&T Internet | Use the number on your AT&T bill | https://www.att.com/support/ | Sign in for internet help and outage checks.
Verizon 5G Home | 1-800-837-4966 | https://www.verizon.com/support/contact-us/ |
Starlink | Help through the Starlink app | https://support.starlink.com | Open a support ticket in the app. Starlink only calls you from inside your account.

[Shopping & payments]
Amazon | Have Amazon call you | https://www.amazon.com/gp/help/customer/contact-us | Sign in, pick your order or issue, choose "Call me". Amazon calls you right away.
PayPal | Number shown after you sign in | https://www.paypal.com/us/smarthelp/contact-us | Click Contact at the bottom of PayPal's site, then Call us.
Banks & credit cards | The number on the back of your card | | Never call a number from a pop-up, text, email or search ad.

[Antivirus]
Norton | Start on Norton's site | https://support.norton.com | Norton support is free for subscribers. "Norton renewal" emails with a phone number are a common scam.
McAfee | 1-866-622-3911 | https://www.mcafee.com | Number from McAfee's own site. "McAfee renewal" emails with a phone number are a common scam.
"@
$ContactsFile = Join-Path $Data 'contacts.txt'

function Read-Contacts([string]$text) {
    $r = @{ Version = ''; Verified = ''; Cats = (New-Object System.Collections.ArrayList); Count = 0 }
    $cur = $null
    foreach ($raw in ($text -split "`r?`n")) {
        $l = $raw.Trim()
        if (-not $l -or $l.StartsWith('#')) { continue }
        if ($l -match '^\[(.+)\]$') { $cur = @{ Name = $Matches[1].Trim(); Items = (New-Object System.Collections.ArrayList) }; [void]$r.Cats.Add($cur); continue }
        if (-not $cur) {
            if ($l -match '^version\s*[:=]\s*([0-9][0-9.]*)$') { $r.Version = $Matches[1] }
            elseif ($l -match '^verified\s*[:=]\s*(\S+)$') { $r.Verified = $Matches[1] }
            continue
        }
        $p = $l -split '\|'
        if ($p.Count -lt 2 -or -not $p[0].Trim()) { continue }
        $url = if ($p.Count -gt 2) { $p[2].Trim() } else { '' }
        if ($url -and $url -notmatch '^https://[a-z0-9.-]+\.[a-z]{2,}(/\S*)?$') { $url = '' }
        [void]$cur.Items.Add(@{ Name = $p[0].Trim(); Phone = $p[1].Trim(); Url = $url; Tip = $(if ($p.Count -gt 3) { ($p[3..($p.Count - 1)] -join '|').Trim() } else { '' }) })
        $r.Count++
    }
    $r
}
function Get-Contacts {
    if (Test-Path $ContactsFile) { try { $c = Read-Contacts (Get-Content $ContactsFile -Raw); if ($c.Count -ge 10) { return $c } } catch { } }
    Read-Contacts $BuiltInContacts
}
function Update-Contacts {
    $url = Cfg 'ContactsUrl'
    if (-not $url) { $c = Get-Contacts; return "Built-in list v$($c.Version) ($($c.Count) companies)" }
    try {
        $text = Get-ListText $url 'contacts.txt'
        if (-not $text) { $c = Get-Contacts; return "Using saved list v$($c.Version) (waiting for the list from Level)" }
        $c = Read-Contacts $text
        if ($c.Count -lt 10) { return 'WARN: online list looks wrong - kept the last good copy' }
        Set-Content -Path $ContactsFile -Value $text -Encoding UTF8
        "List v$($c.Version): $($c.Count) companies, verified $($c.Verified)"
    } catch { $c = Get-Contacts; "Using saved list v$($c.Version) (couldn't download: $($_.Exception.Message))" }
}
function Get-ContactsHtml([bool]$open = $false) {
    $c = Get-Contacts
    $cats = foreach ($cat in $c.Cats) {
        $rows = foreach ($it in $cat.Items) {
            $ph = $it.Phone
            $phHtml = if ($ph -match '^1-\d{3}-\d{3}-\d{4}$') { "<a class='tel' href='tel:+$($ph -replace '-', '')'>$ph</a>" } else { "<span class='nophone'>$(HtmlEnc $ph)</span>" }
            $site = if ($it.Url) { $shown = ($it.Url -replace '^https://(www\.)?', '') -replace '/$', ''; if ($shown.Length -gt 34) { $shown = ($shown -split '/')[0] }; "<a class='site' href='$($it.Url)' target='_blank' rel='noopener'>$(HtmlEnc $shown) &#8599;</a>" } else { '' }
            "<div class='ct'><div class='cn2'>$(HtmlEnc $it.Name)</div><div class='cp'>$phHtml</div>$site$(if ($it.Tip) { "<div class='tip'>$(HtmlEnc $it.Tip)</div>" })</div>"
        }
        "<details class='ccat'$(if ($open) { ' open' })><summary><span class='cn'>$(HtmlEnc $cat.Name)</span><span class='cc'>$($cat.Items.Count)</span><span class='chev'>&#8250;</span></summary><div class='clist'>$($rows -join '')</div></details>"
    }
    $verified = ''; try { $verified = ([datetime]$c.Verified).ToString('MMM d, yyyy') } catch { $verified = $c.Verified }
    "<div class='rules'><b>Before you call any company:</b> use only these numbers or the number on your bill or card. Real companies never put a phone number in a pop-up, never ask for gift cards, and never ask to get on your computer when <i>they</i> called <i>you</i>. Not sure? Call $(HtmlEnc (Cfg 'CompanyName' 'SWAT PC')) at $(HtmlEnc (Cfg 'Phone' ''))." +
    "</div><div class='cgrid'>$($cats -join '')</div><div class='cver'>Every number comes from the company's own website. Checked $verified &middot; list v$(HtmlEnc $c.Version)</div>"
}
$ContactsCss = ".rules{font-size:12.5px;color:#c5ccd8;background:rgba(251,191,36,.07);border:1px solid rgba(251,191,36,.3);border-radius:12px;padding:10px 14px;margin-bottom:12px;line-height:1.5}.rules b{color:var(--a)}" +
    ".cgrid{display:grid;grid-template-columns:repeat(3,1fr);gap:0 18px;align-items:start}.ccat{border:0;border-top:1px solid var(--line)}.ccat summary{font-size:13px;padding:10px 0;gap:8px}" +
    ".clist{padding:0 0 8px}.ct{padding:8px 0;border-top:1px dashed #1e2633}.ct:first-child{border-top:0}.cn2{font-size:12.5px;font-weight:650}" +
    ".cp{margin:2px 0}.tel{font-size:15px;font-weight:700;color:var(--g);text-decoration:none;letter-spacing:.2px}.nophone{font-size:12px;color:var(--a);font-weight:600}" +
    ".site{font-size:11.5px;color:var(--b);text-decoration:none}.tip{font-size:11.5px;color:var(--mut);margin-top:3px;line-height:1.4}.cver{font-size:11px;color:#5d6678;margin-top:10px}" +
    "@media (max-width:1150px){.cgrid{grid-template-columns:1fr 1fr}}@media (max-width:640px){.cgrid{grid-template-columns:1fr}}"

function Write-ContactsPage {
    $outDir = Join-Path $Data 'Bliss'
    if (-not (Test-Path $outDir)) { New-Item -ItemType Directory -Path $outDir -Force | Out-Null }
    $co = Cfg 'CompanyName' 'SWAT PC'
    $html = "<!DOCTYPE html><html lang='en'><head><meta charset='utf-8'><meta name='viewport' content='width=device-width,initial-scale=1'><title>Verified support numbers &middot; $(HtmlEnc $co)</title><style>" +
        ":root{--bg:#0a0d14;--tile:#121823;--line:#1e2633;--ink:#e8ecf3;--mut:#8a94a6;--g:#34d399;--a:#fbbf24;--b:#60a5fa}*{box-sizing:border-box;margin:0;padding:0}" +
        "body{background:var(--bg);color:var(--ink);font-family:'Segoe UI Variable Text','Segoe UI',system-ui,sans-serif;padding:22px 26px}.wrap{max-width:1200px;margin:0 auto}" +
        "h1{font-size:22px;margin-bottom:4px}.sub{color:var(--mut);font-size:13px;margin-bottom:14px}.tile{background:var(--tile);border:1px solid var(--line);border-radius:18px;padding:16px 20px}" +
        "summary{list-style:none;display:flex;align-items:center;cursor:pointer}summary::-webkit-details-marker{display:none}.cn{font-weight:600}.cc{margin-left:auto;font-size:11px;color:var(--mut);border:1px solid var(--line);border-radius:999px;padding:0 8px}" +
        ".chev{color:var(--mut);font-size:18px;width:12px;text-align:center;transition:transform .2s}details[open] .chev{transform:rotate(90deg)}" + $ContactsCss +
        "</style></head><body><div class='wrap'><h1>Verified company support numbers</h1><div class='sub'>Kept up to date by $(HtmlEnc $co) &middot; tap a category</div><div class='tile'>$(Get-ContactsHtml $true)</div></div></body></html>"
    Set-Content -Path (Join-Path $outDir 'Real Support Numbers.html') -Value $html -Encoding UTF8
}

# ---------------------------------------------------------------- Common issues & easy fixes page
# Content comes from help.txt on GitHub (HelpUrl), with a built-in copy as a fallback.
$HelpFile = Join-Path $Data 'help.txt'
$BuiltInHelp = @"
# SWAT PC Bliss - Common issues & easy fixes
# Edit this file on GitHub to add or change fixes. Every Bliss PC picks it up within a day.
#
# HOW TO WRITE IT
#   [Category name | one-line description]        starts a category
#   ## Fix title | one-line summary                 starts a fix inside the category
#   plain line                                      a paragraph
#   - item                                          a bullet
#   1. step                                         a numbered step (any number works)
#   ! text                                          an amber "be careful" box
#   > text                                          a green tip box
#   **bold**  and  [link text](https://...)         work inside any line (https links only)
# Bump the Version line when you change it (YYYY.MM.DD, add .2 for a second change that day).

Version: 2026.12.14

[Start here | Try these first, they fix most problems]

## Restart your computer the right way | The #1 fix for most problems
"Shut down" doesn't fully reset Windows, but **Restart** does. A real restart clears out stuck programs, finishes updates and fixes most odd behavior.
1. Save anything you're working on.
2. Click the **Start** button, then the **Power** icon.
3. Choose **Restart** (not Shut down).
4. Wait for it to come all the way back, then try again.
> If the computer is frozen and won't respond at all, hold the power button for about 10 seconds until it turns off, wait a moment, then press it again.

## Check the date and time | A wrong clock breaks websites and sign-ins
If your computer's date or time is wrong, many websites show "Your connection isn't private" and some apps won't sign in.
1. Look at the clock in the bottom-right corner. Is the date and time correct?
2. If not, right-click the clock and choose **Adjust date and time**.
3. Turn on **Set time automatically**, then click **Sync now**.
4. Close your browser and open it again.

## Is it just you? | Check if a website or service is down for everyone
Sometimes the problem isn't your computer at all.
- Try a different website. If others work, the one site may be having problems.
- Try the same thing on your phone. If it fails there too, the service is likely down.
- Give it 15 to 30 minutes and try again.

[Internet & Wi-Fi | No internet, slow internet, Wi-Fi trouble]

## Internet not working | Start with the one-click fix
1. Click the **SWAT PC icon** by the clock and choose **Internet fix**. It resets your network settings in about a minute.
2. Still down? Restart your **modem and router**: unplug both for 30 seconds, plug them back in, and wait 3 minutes for the lights to settle.
3. Restart your computer.
4. Check your phone on the same Wi-Fi. If it has no internet either, the problem is your internet provider. Call them using the number on your bill.

## Connected to Wi-Fi but no internet | Wi-Fi icon shows a globe or "No internet"
1. Click the **Wi-Fi icon** by the clock and make sure **Airplane mode** is off.
2. Make sure you're connected to **your** network, not a neighbor's or a printer's.
3. Click your network, choose **Disconnect**, then connect again.
4. Use **Internet fix** in the SWAT PC icon.
5. Restart your modem and router (unplug for 30 seconds).

## Internet is slow | Pages take forever to load
- Restart your modem and router (unplug for 30 seconds).
- Close browser tabs you aren't using. Dozens of open tabs slow everything down.
- Move closer to the router, or check whether someone else in the house is streaming or downloading.
- Restart your computer.
> If it's slow on every device in the house, call your internet provider. It's usually on their end.

## Wi-Fi network is missing | Your network doesn't show up in the list
1. Make sure **Airplane mode** is off and **Wi-Fi** is turned on (click the Wi-Fi icon by the clock).
2. Some laptops have a Wi-Fi key or switch. Look for a key with an antenna or airplane symbol.
3. Restart your router, then your computer.

[Slow, frozen or won't start | Speed problems, freezing, power trouble]

## Computer is running slow | Everything takes too long
1. Restart the computer (Start, then Power, then **Restart**).
2. Close programs and browser tabs you aren't using.
3. If Windows is installing updates, let them finish. Things speed up afterward.
> Bliss cleans up junk files and checks your computer automatically every week and month. If it's still slow, give us a call. It could be an aging drive, and we'd rather catch it early.

## A program is frozen | "Not responding" or nothing happens when you click
1. Wait one minute. Sometimes it's just busy.
2. Press **Ctrl + Shift + Esc** together to open **Task Manager**.
3. Click the frozen program, then click **End task**.
4. Open the program again.

## Computer won't turn on | Nothing happens when you press power
- Check that the power cord is plugged in firmly at both ends, and that the outlet or power strip is on.
- Laptop: plug in the charger and look for a charging light. Let it charge for 15 minutes, then try again.
- Hold the power button for 15 seconds, let go, then press it normally.
- Desktop: if you hear fans but see nothing, check that the **monitor** is on and its cable is plugged in snugly.
! If you smell burning or see smoke, unplug it right away and call us. Don't try to turn it on again.

## Blue screen or sudden restart | The computer crashed once
One crash now and then isn't usually serious. Restart and keep working. If it happens again, or happens every day, call us. We can see what caused it.

[Printing | Printer won't print, printer offline]

## Printer won't print | You click Print and nothing comes out
1. Make sure the printer is **on**, has **paper**, and shows no error or blinking lights.
2. Turn the printer off, wait 30 seconds, and turn it back on.
3. Clear stuck jobs: open **Settings**, then **Bluetooth & devices**, then **Printers & scanners**. Click your printer, choose **Open print queue**, and cancel everything listed.
4. Restart your computer and try printing again.
5. When you print, check that the **correct printer** is selected at the top of the print window.

## Printer says "Offline" | Windows can't find the printer
- Wireless printers: make sure the printer is on the **same Wi-Fi** as your computer. If you recently changed routers or your Wi-Fi password, the printer needs to be reconnected.
- USB printers: unplug the cable from the computer and plug it back in.
- Restart the printer, then the router, then the computer, in that order.
> Ink cartridges: use the manufacturer's own website or a store you trust. Never call a "printer support" number from a search result or pop-up. See the verified support numbers list.

[Email, passwords & accounts | Can't sign in, missing email, passwords]

## Can't sign in | Your password isn't working
- Check that **Caps Lock** is off. Passwords care about capital letters.
- Check you're typing the right email address.
- Use the **Forgot password** link on the real sign-in page. Type the website address yourself instead of clicking a link from an email.
- Forgot your Windows PIN? On the sign-in screen, click **I forgot my PIN**.
! Nobody legitimate will ever call you to "help reset your password" or ask you to read them a code that was texted to you.

## Email isn't arriving | You're waiting on a message that never shows up
- Check your **Spam** or **Junk** folder.
- Check that you're connected to the internet.
- Your mailbox may be full. Delete old emails with large attachments and empty the **Deleted** folder.
- Ask the sender to double-check your email address.

## Keeping track of passwords | A safer way than sticky notes
- Use a different password for your email than for anything else. Your email can reset every other account.
- A password manager, like the one built into your browser, can remember them for you.
- Turn on two-step sign-in for email and banking when offered.
> We're happy to help set up a password manager. Just ask.

[Sound, screen & camera | No sound, display problems, camera and microphone]

## No sound | Videos play but you can't hear anything
1. Click the **speaker icon** by the clock. Make sure the volume is up and not muted.
2. Click the arrow next to the volume slider and pick the right **speakers or headphones**.
3. If you use headphones, unplug them and plug them back in.
4. Check the volume inside the video or website itself.
5. Restart the computer.

## Text is too small or too big | Squinting or everything looks giant
- In a web browser, hold **Ctrl** and press **+** to make things bigger or **-** to make them smaller. **Ctrl + 0** puts it back to normal.
- For all of Windows: open **Settings**, then **Accessibility**, then **Text size**.

## Screen is sideways or the wrong size | The picture looks wrong
1. Right-click an empty spot on the desktop and choose **Display settings**.
2. Set **Display orientation** to **Landscape**.
3. Set **Display resolution** to the option marked **(Recommended)**.

## Camera or microphone not working | Others can't see or hear you on a call
- Many laptops have a small **camera cover** or a camera on/off key. Make sure it's open.
- Open **Settings**, then **Privacy & security**, then **Camera** (and **Microphone**), and make sure access is turned on.
- In the meeting app, check the camera and microphone settings and choose the right device.
- Close other apps that might be using the camera, then rejoin the call.

[Browsers & pop-ups | Annoying pop-ups, downloads, browser problems]

## Pop-up notifications from websites | Ads or "virus" alerts popping up in the corner
Some websites trick you into clicking **Allow** on notifications, then send fake alerts.
- **Chrome:** Settings, then Privacy and security, then Site settings, then **Notifications**. Remove any sites you don't recognize.
- **Edge:** Settings, then Cookies and site permissions, then **Notifications**. Remove any sites you don't recognize.
> When a website asks to "Show notifications", it's almost always safe to click **Block**.

## Where did my download go? | Can't find a file you downloaded
- In your browser, press **Ctrl + J** to see your downloads.
- Or open **File Explorer** (the folder icon) and click **Downloads** on the left.

## A website looks broken | Pages load wrong or buttons don't work
1. Press **Ctrl + F5** to fully reload the page.
2. Try a different browser (Edge or Chrome).
3. Close the browser completely and open it again.
4. Restart the computer.

[Scams & safety | Fake pop-ups, scam calls, suspicious messages]

## A pop-up says you have a virus and to call a number | It's a scam. Don't call.
Real virus warnings never include a phone number. These pages are designed to scare you.
1. **Don't call the number** and don't click anything on the page.
2. Press **Ctrl + W** to close the tab, or **Alt + F4** to close the browser.
3. If it won't close, press **Ctrl + Shift + Esc**, click your browser, and choose **End task**.
4. Still stuck? Hold the power button for 10 seconds to turn the computer off, then turn it back on. If the browser offers to restore pages, say **no**.
> Your computer is fine. The pop-up was just a web page.

## Someone called saying they're Microsoft, Amazon or your bank | Hang up
Real companies don't call you out of the blue about viruses, refunds or problems with your computer.
- **Hang up.** Don't let them on your computer, and don't install anything they ask for.
- Never pay anyone with **gift cards**, wire transfers or cryptocurrency.
- If you're worried, call the company yourself using our verified numbers list or the number on your card or bill.

## Suspicious email or text | "Your package is delayed", "Your account is locked"
- Don't click links or open attachments you weren't expecting.
- Look closely at the sender's address. Scammers use look-alike names.
- Go to the real website yourself by typing the address, and check your account there.
- When in doubt, delete it, or forward it to us and ask.

## I think I let a scammer in | You gave someone access or information
Act fast. Most of the damage can be prevented.
1. **Turn off your internet**: click the Wi-Fi icon and turn Wi-Fi off, or unplug the network cable.
2. **Call SWAT PC right away.** We'll check the computer and remove anything they left behind.
3. If you shared bank or card information, call your bank using the number on the back of your card.
4. From a different device, change the password for your email first, then your other important accounts.
! Don't be embarrassed. These scammers are professionals, and it happens to careful people every day.

[Updates & devices | Windows updates, keyboard, mouse, Bluetooth]

## Windows update seems stuck | "Working on updates, don't turn off your computer"
- Be patient. Big updates can take an hour or more, especially on older computers.
- Make sure laptops are **plugged in** during updates.
- If the screen hasn't changed in more than **2 hours**, call us before you turn it off.
> Bliss checks your updates every day, and we're alerted if they get stuck.

## Mouse or keyboard not working | Nothing happens when you move or type
- Wireless: replace or recharge the **batteries**, and make sure the small USB receiver is plugged in.
- Wired: unplug it and plug it into a different USB port.
- Keyboard typing numbers instead of letters, or the number keys don't work? Press **Num Lock** once.
- Restart the computer.

## Bluetooth headphones or speaker won't connect | Paired before, not working now
1. Turn the headphones or speaker off and on again. Make sure they're charged.
2. Click the **Wi-Fi/speaker area** by the clock and make sure **Bluetooth** is on.
3. Still not working? Open **Settings**, then **Bluetooth & devices**, remove the device, and pair it again.
"@
function Read-HelpGuide([string]$text) {
    $r = @{ Version = ''; Cats = (New-Object System.Collections.ArrayList); Count = 0 }
    $cat = $null; $fix = $null
    foreach ($raw in ($text -split "`r?`n")) {
        $l = $raw.TrimEnd()
        if (-not $l.Trim() -or $l.TrimStart().StartsWith('# ') -or $l.Trim() -eq '#') { continue }
        if (-not $cat -and $l -match '^version\s*[:=]\s*([0-9][0-9.]*)$') { $r.Version = $Matches[1]; continue }
        if ($l -match '^\[(.+)\]$') {
            $p = $Matches[1] -split '\|', 2
            $cat = @{ Name = $p[0].Trim(); Desc = $(if ($p.Count -gt 1) { $p[1].Trim() } else { '' }); Fixes = (New-Object System.Collections.ArrayList) }
            [void]$r.Cats.Add($cat); $fix = $null; continue
        }
        if (-not $cat) { continue }
        if ($l -match '^##\s+(.+)$') {
            $p = $Matches[1] -split '\|', 2
            $fix = @{ Title = $p[0].Trim(); Sum = $(if ($p.Count -gt 1) { $p[1].Trim() } else { '' }); Lines = (New-Object System.Collections.ArrayList) }
            [void]$cat.Fixes.Add($fix); $r.Count++; continue
        }
        if ($fix) { [void]$fix.Lines.Add($l.Trim()) }
    }
    $r
}
function Get-HelpGuide {
    if (Test-Path $HelpFile) { try { $h = Read-HelpGuide (Get-Content $HelpFile -Raw); if ($h.Count -ge 5) { return $h } } catch { } }
    Read-HelpGuide $BuiltInHelp
}
function Update-HelpGuide {
    $url = Cfg 'HelpUrl'
    if (-not $url) { $h = Get-HelpGuide; return "Built-in guide v$($h.Version) ($($h.Count) fixes)" }
    try {
        $text = Get-ListText $url 'help.txt'
        if (-not $text) { $h = Get-HelpGuide; return "Using saved guide v$($h.Version) (waiting for the guide from Level)" }
        $h = Read-HelpGuide $text
        if ($h.Count -lt 5) { return 'WARN: online guide looks wrong - kept the last good copy' }
        $old = Get-HelpGuide
        if ($old.Version -and $h.Version -and $old.Version -gt $h.Version -and (Test-Path $HelpFile)) { return "Kept v$($old.Version) (online v$($h.Version) is older)" }
        Set-Content -Path $HelpFile -Value $text -Encoding UTF8
        "Guide v$($h.Version): $($h.Count) fixes in $($h.Cats.Count) categories"
    } catch { $h = Get-HelpGuide; "Using saved guide v$($h.Version) (couldn't download: $($_.Exception.Message))" }
}
function Format-HelpInline([string]$t) {
    $e = HtmlEnc $t
    $e = [regex]::Replace($e, '\*\*(.+?)\*\*', '<b>$1</b>')
    [regex]::Replace($e, '\[([^\]]+)\]\((https://[^\s)]+)\)', "<a href='`$2' target='_blank' rel='noopener'>`$1</a>")
}
function Get-HelpSlug([string]$t, [int]$n) { (($t.ToLower() -replace '[^a-z0-9]+', '-').Trim('-')) + "-$n" }
function Write-HelpPage {
    $outDir = Join-Path $Data 'Bliss'
    if (-not (Test-Path $outDir)) { New-Item -ItemType Directory -Path $outDir -Force | Out-Null }
    $co = Cfg 'CompanyName' 'SWAT PC'; $phone = Cfg 'Phone' ''
    $g = Get-HelpGuide
    $n = 0; $cards = ''; $pages = ''; $index = ''
    foreach ($c in $g.Cats) {
        $n++; $cid = 'c-' + (Get-HelpSlug $c.Name $n)
        $cards += "<a class='card' href='#$cid'><div class='ct'>$(HtmlEnc $c.Name)</div><div class='cd'>$(HtmlEnc $c.Desc)</div><div class='cnt'>$($c.Fixes.Count) fix$(if ($c.Fixes.Count -ne 1) { 'es' }) &#8250;</div></a>"
        $list = ''
        foreach ($f in $c.Fixes) {
            $n++; $fid = 'f-' + (Get-HelpSlug $f.Title $n)
            $list += "<a class='row' href='#$fid'><div><div class='rt'>$(HtmlEnc $f.Title)</div><div class='rs'>$(HtmlEnc $f.Sum)</div></div><span class='chev'>&#8250;</span></a>"
            $key = HtmlEnc (("$($f.Title) $($f.Sum) $($c.Name) " + ($f.Lines -join ' ')).ToLower() -replace '\*\*', '')
            $index += "<a class='row res' href='#$fid' data-k='$key'><div><div class='rt'>$(HtmlEnc $f.Title)</div><div class='rs'>$(HtmlEnc $c.Name)</div></div><span class='chev'>&#8250;</span></a>"
            $body = ''; $mode = ''
            foreach ($l in $f.Lines) {
                $m = if ($l -match '^-\s+') { 'ul' } elseif ($l -match '^\d+[.)]\s+') { 'ol' } else { '' }
                if ($m -ne $mode) { if ($mode) { $body += "</$mode>" }; if ($m) { $body += "<$m>" }; $mode = $m }
                $li = $l -replace '^(-|\d+[.)])\s+', ''
                $bx = $l -replace '^[!>]\s*', ''
                if ($m) { $body += '<li>' + (Format-HelpInline $li) + '</li>' }
                elseif ($l.StartsWith('!')) { $body += "<div class='warn'>" + (Format-HelpInline $bx) + '</div>' }
                elseif ($l.StartsWith('>')) { $body += "<div class='good'>" + (Format-HelpInline $bx) + '</div>' }
                else { $body += '<p>' + (Format-HelpInline $l) + '</p>' }
            }
            if ($mode) { $body += "</$mode>" }
            $pages += "<section class='page' id='$fid'><div class='crumb'><a href='#'>All topics</a> &#8250; <a href='#$cid'>$(HtmlEnc $c.Name)</a></div><div class='tile art'><h2>$(HtmlEnc $f.Title)</h2><div class='sum'>$(HtmlEnc $f.Sum)</div>$body</div><div class='still'><b>Still stuck?</b> Call $(HtmlEnc $co)$(if ($phone) { " at <a href='tel:$($phone -replace '[^0-9]', '')'>$(HtmlEnc $phone)</a>" }), or use Chat or Remote help in the $(HtmlEnc $co) icon by the clock.</div></section>"
        }
        $pages += "<section class='page' id='$cid'><div class='crumb'><a href='#'>All topics</a></div><h2 class='ch'>$(HtmlEnc $c.Name)</h2><div class='sub'>$(HtmlEnc $c.Desc)</div><div class='tile list'>$list</div></section>"
    }
    $css = ":root{--bg:#0a0d14;--tile:#121823;--line:#1e2633;--ink:#e8ecf3;--mut:#8a94a6;--g:#34d399;--a:#fbbf24;--b:#60a5fa}*{box-sizing:border-box;margin:0;padding:0}" +
        "body{background:var(--bg);color:var(--ink);font-family:'Segoe UI Variable Text','Segoe UI',system-ui,sans-serif;padding:22px 26px}.wrap{max-width:980px;margin:0 auto}a{color:var(--b);text-decoration:none}" +
        ".top{display:flex;align-items:center;gap:12px;margin-bottom:16px}.brand{font-size:20px;font-weight:700}.brand span{color:var(--mut);font-weight:400;font-size:14px;margin-left:8px}" +
        "h1{font-size:26px;margin-bottom:4px}.sub{color:var(--mut);font-size:13.5px;margin-bottom:14px}.tile{background:var(--tile);border:1px solid var(--line);border-radius:18px}" +
        ".search{width:100%;background:var(--tile);border:1px solid var(--line);border-radius:14px;padding:13px 16px;color:var(--ink);font-size:15px;margin:4px 0 16px;outline:none}.search:focus{border-color:var(--b)}" +
        ".grid{display:grid;grid-template-columns:repeat(3,1fr);gap:12px}.card{display:block;background:var(--tile);border:1px solid var(--line);border-radius:18px;padding:16px 18px;color:var(--ink);transition:border-color .15s,background .15s}" +
        ".card:hover{border-color:var(--b);background:#172031}.ct{font-size:15.5px;font-weight:650}.cd{font-size:12.5px;color:var(--mut);margin:4px 0 10px;line-height:1.4}.cnt{font-size:12px;color:var(--b);font-weight:600}" +
        ".page{display:none}.page:target{display:block}body:has(.page:target) #home{display:none}" +
        ".crumb{font-size:13px;color:var(--mut);margin-bottom:12px}.ch{font-size:24px;margin-bottom:4px}" +
        ".list{padding:4px 18px}.row{display:flex;align-items:center;gap:12px;padding:13px 0;border-top:1px solid var(--line);color:var(--ink)}.row:first-child{border-top:0}.row:hover .rt{color:var(--b)}" +
        ".rt{font-size:14.5px;font-weight:600}.rs{font-size:12.5px;color:var(--mut);margin-top:2px}.chev{margin-left:auto;color:var(--mut);font-size:20px}" +
        "#results{display:none;padding:0 18px;margin-bottom:14px}#results .row{border-top:0;border-bottom:1px solid var(--line)}.res{display:none}.none{display:none;color:var(--mut);font-size:13px;padding:14px 0}" +
        ".art{padding:22px 26px}.art h2{font-size:23px}.art .sum{color:var(--mut);font-size:14px;margin:4px 0 16px}.art p{font-size:15px;line-height:1.6;margin:0 0 12px;color:#d5dbe5}" +
        ".art ol,.art ul{margin:0 0 14px 22px}.art li{font-size:15px;line-height:1.6;margin:6px 0;color:#d5dbe5;padding-left:4px}.art b{color:var(--ink)}" +
        ".warn{background:rgba(251,191,36,.08);border:1px solid rgba(251,191,36,.35);border-radius:12px;padding:11px 14px;margin:6px 0 12px;font-size:14px;line-height:1.5;color:#f3e3b5}" +
        ".good{background:rgba(52,211,153,.07);border:1px solid rgba(52,211,153,.3);border-radius:12px;padding:11px 14px;margin:6px 0 12px;font-size:14px;line-height:1.5;color:#c8f0de}" +
        ".still{margin-top:14px;font-size:13.5px;color:var(--mut);padding:0 4px}.still b{color:var(--ink)}.foot{color:#5d6678;font-size:11.5px;margin-top:22px}" +
        "@media (max-width:900px){.grid{grid-template-columns:1fr 1fr}}@media (max-width:560px){.grid{grid-template-columns:1fr}}"
    $js = "var q=document.getElementById('q'),rs=document.querySelectorAll('.res'),box=document.getElementById('results'),gr=document.getElementById('cats'),no=document.getElementById('none');" +
        "q.addEventListener('input',function(){var v=q.value.trim().toLowerCase(),w=v.split(/\s+/),n=0;rs.forEach(function(r){var k=r.getAttribute('data-k'),ok=v&&w.every(function(x){return k.indexOf(x)>=0});r.style.display=ok?'flex':'none';if(ok)n++});" +
        "box.style.display=v?'block':'none';gr.style.display=v?'none':'grid';no.style.display=(v&&!n)?'block':'none'});"
    $html = "<!DOCTYPE html><html lang='en'><head><meta charset='utf-8'><meta name='viewport' content='width=device-width,initial-scale=1'><title>Common issues &amp; easy fixes &middot; $(HtmlEnc $co)</title><style>$css</style></head><body><div class='wrap'>" +
        "<div class='top'><div class='brand'>$(HtmlEnc $co)<span>Common issues &amp; easy fixes</span></div></div>" +
        "<div id='home'><h1>How can we help?</h1><div class='sub'>Quick answers to everyday computer problems. Pick a topic or search.</div>" +
        "<input id='q' class='search' type='search' placeholder='Search, e.g. printer, no sound, pop-up' autocomplete='off'>" +
        "<div id='results' class='tile'>$index<div id='none' class='none'>Nothing found. Try a different word, or call $(HtmlEnc $co)$(if ($phone) { " at $(HtmlEnc $phone)" }).</div></div>" +
        "<div id='cats' class='grid'>$cards</div></div>$pages" +
        "<div class='foot'>Maintained by $(HtmlEnc $co) &middot; guide v$(HtmlEnc $g.Version) &middot; $($g.Count) fixes</div></div><script>$js</script></body></html>"
    Set-Content -Path (Join-Path $outDir 'Common Issues.html') -Value $html -Encoding UTF8
    "Common issues page saved ($($g.Count) fixes)"
}

# ---------------------------------------------------------------- Threat history page
# Defender forgets detections after about 30 days, so Bliss keeps its own copy (newest 300).
$ThreatHistFile = Join-Path $Data 'threat-history.json'
function Update-ThreatHistory {
    $hist = @{}
    $saved = Read-Json $ThreatHistFile
    if ($saved) { foreach ($e in @($saved)) { if ($e.Id) { $hist[[string]$e.Id] = $e } } }
    $names = @{}; $sev = @{}
    try { foreach ($t in Get-MpThreat) { $names["$($t.ThreatID)"] = $t.ThreatName; $sev["$($t.ThreatID)"] = [int]$t.SeverityID } } catch { }
    $sevName = @{ 0 = 'Unknown'; 1 = 'Low'; 2 = 'Moderate'; 4 = 'High'; 5 = 'Severe' }
    $actName = @{ 1 = 'Cleaned'; 2 = 'Quarantined'; 3 = 'Removed'; 6 = 'Allowed'; 8 = 'User decided'; 9 = 'No action'; 10 = 'Blocked' }
    try {
        foreach ($d in @(Get-MpThreatDetection -ErrorAction Stop)) {
            $id = [string]$d.DetectionID
            if (-not $id) { $id = "$($d.ThreatID)-$($d.InitialDetectionTime.ToString('s'))" }
            $where = @($d.Resources | ForEach-Object { ([string]$_) -replace '^[a-z]+:_', '' } | Where-Object { $_ })
            $tid = "$($d.ThreatID)"
            $result = if ($d.ActionSuccess) { $a = $actName[[int]$d.CleaningActionID]; if ($a) { $a } else { 'Handled' } } else { 'Waiting for action' }
            $hist[$id] = [pscustomobject]@{
                Id = $id; When = $d.InitialDetectionTime.ToString('s')
                Name = $(if ($names[$tid]) { $names[$tid] } else { "Threat ID $tid" })
                Severity = $(if ($sevName.ContainsKey($sev[$tid])) { $sevName[$sev[$tid]] } else { 'Unknown' })
                Result = $result; Where = ($where -join ' | ')
                Process = [string]$d.ProcessName; User = [string]$d.DomainUser
            }
        }
    } catch { }
    $list = @($hist.Values | Sort-Object { [datetime]$_.When } -Descending | Select-Object -First 300)
    try { ConvertTo-Json -InputObject $list -Depth 3 | Set-Content $ThreatHistFile -Encoding UTF8 } catch { }
    $list
}
function Write-ThreatPage {
    $list = @(Update-ThreatHistory)
    $outDir = Join-Path $Data 'Bliss'
    if (-not (Test-Path $outDir)) { New-Item -ItemType Directory -Path $outDir -Force | Out-Null }
    $co = Cfg 'CompanyName' 'SWAT PC'; $phone = Cfg 'Phone' ''
    $rows = ''
    foreach ($e in $list) {
        $w = try { ([datetime]$e.When).ToString('MMM d, yyyy h:mm tt') } catch { $e.When }
        $cls = if ($e.Result -eq 'Waiting for action') { 'a' } else { 'g' }
        $sv = switch ($e.Severity) { 'Severe' { 'r' } 'High' { 'r' } 'Moderate' { 'a' } default { 'm' } }
        $loc = if ($e.Where) { HtmlEnc $e.Where } else { '<span class="m">Not recorded</span>' }
        $rows += "<tr><td class='nw'>$(HtmlEnc $w)</td><td><b>$(HtmlEnc $e.Name)</b>$(if ($e.Process -and $e.Process -ne 'Unknown') { "<div class='sm'>Program: $(HtmlEnc $e.Process)</div>" })</td><td><span class='pill $sv'>$(HtmlEnc $e.Severity)</span></td><td><span class='pill $cls'>$(HtmlEnc $e.Result)</span></td><td class='loc'>$loc$(if ($e.User) { "<div class='sm'>User: $(HtmlEnc $e.User)</div>" })</td></tr>"
    }
    $n = $list.Count
    $waiting = @($list | Where-Object { $_.Result -eq 'Waiting for action' }).Count
    $lead = if (-not $n) { "No threats have been found on this computer." }
            elseif ($waiting) { "$n threat$(if ($n -ne 1) { 's' }) found. $waiting still waiting for action - $(HtmlEnc $co) has been alerted." }
            else { "$n threat$(if ($n -ne 1) { 's' }) found, and every one was quarantined or removed. Your computer is protected." }
    $css = ":root{--bg:#0a0d14;--tile:#121823;--line:#1e2633;--ink:#e8ecf3;--mut:#8a94a6;--g:#34d399;--a:#fbbf24;--r:#f87171;--b:#60a5fa}*{box-sizing:border-box;margin:0;padding:0}" +
        "body{background:var(--bg);color:var(--ink);font-family:'Segoe UI Variable Text','Segoe UI',system-ui,sans-serif;padding:22px 26px}.wrap{max-width:1100px;margin:0 auto}a{color:var(--b);text-decoration:none}" +
        ".brand{font-size:20px;font-weight:700;margin-bottom:16px}.brand span{color:var(--mut);font-weight:400;font-size:14px;margin-left:8px}h1{font-size:26px;margin-bottom:6px}.lead{color:var(--mut);font-size:14px;margin-bottom:16px}" +
        ".tile{background:var(--tile);border:1px solid var(--line);border-radius:18px;padding:6px 18px;overflow-x:auto}table{width:100%;border-collapse:collapse;font-size:13.5px}" +
        "th{text-align:left;color:var(--mut);font-weight:600;font-size:12px;padding:12px 10px;border-bottom:1px solid var(--line)}td{padding:12px 10px;border-bottom:1px solid var(--line);vertical-align:top}tr:last-child td{border-bottom:0}" +
        ".nw{white-space:nowrap;color:var(--mut)}.loc{word-break:break-all;color:#c9d1dc;font-size:12.5px}.sm{color:var(--mut);font-size:11.5px;margin-top:3px}.m{color:var(--mut)}" +
        ".pill{display:inline-block;font-size:11.5px;font-weight:650;padding:3px 9px;border-radius:20px;white-space:nowrap}.pill.g{background:rgba(52,211,153,.12);color:var(--g)}.pill.a{background:rgba(251,191,36,.12);color:var(--a)}.pill.r{background:rgba(248,113,113,.12);color:var(--r)}.pill.m{background:#1b2230;color:var(--mut)}" +
        ".empty{padding:30px 6px;color:var(--mut);text-align:center}.foot{color:#5d6678;font-size:11.5px;margin-top:18px}"
    $body = if ($n) { "<table><tr><th>When</th><th>Threat</th><th>Severity</th><th>Result</th><th>Where it was found</th></tr>$rows</table>" } else { "<div class='empty'>Nothing found yet. Microsoft Defender checks this computer around the clock, and anything it finds will be listed here.</div>" }
    $html = "<!DOCTYPE html><html lang='en'><head><meta charset='utf-8'><meta name='viewport' content='width=device-width,initial-scale=1'><title>Threat history &middot; $(HtmlEnc $co)</title><style>$css</style></head><body><div class='wrap'>" +
        "<div class='brand'>$(HtmlEnc $co)<span>Threat history</span></div><h1>Threat history</h1><div class='lead'>$lead</div><div class='tile'>$body</div>" +
        "<div class='foot'>From Microsoft Defender on $(HtmlEnc $env:COMPUTERNAME) &middot; updated $((Get-Date).ToString('MMM d, h:mm tt'))$(if ($phone) { " &middot; Questions? Call $(HtmlEnc $co) at $(HtmlEnc $phone)" }) &middot; <a href='My Bliss Protection.html'>Back to my dashboard</a></div></div></body></html>"
    Set-Content -Path (Join-Path $outDir 'Threat History.html') -Value $html -Encoding UTF8
    "Threat history page saved ($n detection$(if ($n -ne 1) { 's' }))"
}

function Write-ProtectionPage {
    $outDir = Join-Path $Data 'Bliss'
    New-Item -ItemType Directory -Path $outDir -Force | Out-Null
    $file = Join-Path $outDir 'My Bliss Protection.html'

    $co    = Cfg 'CompanyName' 'SWAT PC'
    $plan  = Cfg 'PlanName' 'Bliss'
    $phone = Cfg 'Phone' ''
    $hours = Cfg 'Hours' ''
    $ver   = Cfg 'Version' ''
    $tier = 1; [void][int]::TryParse((Cfg 'Tier' '1'), [ref]$tier); $tier = [math]::Min([math]::Max($tier, 1), 3)
    $short = @('Protect', 'Plus', 'Complete')
    $monthStart = [datetime]::ParseExact("$($Stats.Month)-01", 'yyyy-MM-dd', $null)
    $now = Get-Date

    # ---- live facts
    $av = @(Get-AvStatus | Where-Object { $_.On } | Select-Object -First 1)
    $avName = if ($av.Count) { $av[0].Name } else { '' }
    $fw = 'Unknown'
    $fw = Get-FirewallState
    $sac = Get-SmartAppControl
    $bkp = Get-BackupStatus
    try { [void](Write-CloudStatusJs) } catch { }
    $blocked = @(Get-BlockList | ForEach-Object { if ($FriendlyNames.ContainsKey($_)) { $FriendlyNames[$_] } else { $_ -replace '\.exe$', '' } } |
                 Where-Object { $_ -notlike '* service' -and $_ -notlike '* updater' -and $_ -notlike '* tray' -and $_ -notlike '* desktop' -and $_ -notlike '* QuickSupport' } | Sort-Object -Unique)
    $threats = @(Get-Threats $monthStart $now.AddMinutes(1))
    $stopped = @(Get-BlockedApps $monthStart $now.AddMinutes(1) | Select-Object -Unique)
    $junkN = @($Stats.JunkRemoved).Count
    $days = [math]::Max(@($Stats.DaysChecked).Count, 1)
    $webHits = 0
    $wl = Join-Path $Data 'events\websites.log'
    if (Test-Path $wl) { $webHits = @(Get-Content $wl -ErrorAction SilentlyContinue | Where-Object { $_ -like "$($Stats.Month)*" }).Count }
    $caught = $threats.Count + $stopped.Count + $junkN + $webHits
    $cleanLine = if ($caught -eq 0) { "<div class='clean g'><span class='dot g'></span>No threats found this month. Your computer is clean.</div>" } else { "<div class='clean a'><span class='dot a'></span>$caught scam$(if ($caught -ne 1) { 's' }) &amp; threat$(if ($caught -ne 1) { 's' }) stopped this month. Nothing for you to do.</div>" }
    $mb = [math]::Round([int64]$Stats.BytesCleaned / 1MB)
    $space = if ($mb -ge 1024) { "{0:N1}<small> GB</small>" -f ($mb / 1024) } else { "$mb<small> MB</small>" }
    $health = if ($Stats.Health) { $Stats.Health } else { 'Green' }
    $hClass = @{ Green = 'g'; Amber = 'a'; Red = 'r' }[$health]
    $hTitle = @{ Green = "You're protected"; Amber = 'Protected'; Red = 'Action needed' }[$health]
    $hSub   = @{ Green = 'All protection is on and up to date.'; Amber = 'A few things need attention. We are on it.'; Red = "Please call $co at $phone." }[$health]

    # ---- helpers
    function T([string]$s) { HtmlEnc $s }
    function Ago($t) {
        if (-not $t) { return '' }
        $d = ($now.Date - $t.Date).Days
        if ($d -le 0) { "Today $($t.ToString('h:mm tt'))" } elseif ($d -eq 1) { "Yesterday $($t.ToString('h:mm tt'))" } else { $t.ToString('MMM d') }
    }
    # Protection tile: state g/a/r/n, name, value, one-line note
    function PTile([string]$state, [string]$name, [string]$value, [string]$note, [string]$span = 's3') {
        "<div class='tile $span'><div class='row'><span class='dot $state'></span><span class='name'>$name</span></div><div class='val $state'>$value</div><div class='note'>$note</div></div>"
    }
    function Stat([string]$num, [string]$label) { "<div class='stat'><div class='num'>$num</div><div class='lbl'>$label</div></div>" }
    function MTile([string]$title, $done, [string]$next, [string[]]$tasks) {
        $st = if ($done) { "<div class='done'><span class='dot g'></span>Done $(T (Ago $done))</div>" } else { "<div class='done'><span class='dot n'></span>Scheduled</div>" }
        $li = ($tasks | ForEach-Object { "<li>$_</li>" }) -join ''
        "<div class='tile s4 m'><div class='label b'>Maintain</div><div class='mt'>$title</div>$st<div class='next'>Next &middot; $next</div><ul>$li</ul></div>"
    }
    function SRow([string]$state, [string]$name, [string]$value) { "<div class='srow'><span class='dot $state'></span><span class='sname'>$name</span><span class='sval'>$value</span></div>" }

    # ---- primary status tiles
    $avTile = if ($av.Count) { PTile 'g' 'Antivirus' 'On' "$(T $avName)" } else { PTile 'r' 'Antivirus' 'Off' 'We have been alerted' }
    # ---- buttons that act through the tray (its local listener on 127.84.80.1 checks this token)
    $tokFile = Join-Path $Data 'ui-token.txt'
    $tok = ''
    if (Test-Path $tokFile) { $tok = ((Get-Content $tokFile -Raw -ErrorAction SilentlyContinue) + '').Trim() }
    if ($tok -notmatch '^[a-f0-9]{32}$') { $tok = -join ((1..32) | ForEach-Object { '{0:x}' -f (Get-Random -Maximum 16) }); Set-Content -Path $tokFile -Value $tok -Encoding ASCII }
    $act = "http://127.84.80.1/bliss/$tok"
    # billing / trial banner (3.10.0) - calm, one line, no animation
    $billBanner = ''
    try {
        $bn = Read-Json $BillingNoticeFile
        $isTrial = (Cfg 'Trial' '0') -eq '1'
        $bLink = "$act/billing"   # through the tray, which opens the link and tells SWAT PC
        $bPhone = Cfg 'Phone' ''
        $bIcon = { param($c) "<svg viewBox='0 0 24 24' fill='none' stroke-width='2.2' stroke-linecap='round' stroke-linejoin='round' style='stroke:var(--$c)'><path d='M12 2l8 3v6c0 5-3.4 9.4-8 11-4.6-1.6-8-6-8-11V5l8-3z'/><path d='M12 8v5'/><path d='M12 16.5h.01'/></svg>" }
        $bText = $null
        if ($bn -and [string]$bn.Mode -eq 'billing' -and (Cfg 'Billing' '0') -eq '1' -and -not $isTrial) {
            $bc = if ([string]$bn.Level -eq 'red') { 'r' } else { 'a' }
            $bText = @{ C = $bc; Title = 'Payment needs attention - your protection is still on'; Sub = "The payment method on file for your $(Cfg 'CompanyName' 'SWAT PC') plan needs to be updated. It only takes a minute."; Btn = 'Update payment method'; Url = (Test-PublicLink ([string]$bn.Url)) }
        } elseif ($isTrial) {
            $tjB = Read-Json $TrialFile
            $leftB = -1; try { $leftB = [int][math]::Max(0, [math]::Ceiling((([datetime]$tjB.Start).Date.AddDays((Get-CfgInt 'TrialDays' 30)) - (Get-Date)).TotalDays)) } catch { }
            $pB = Get-CfgInt 'TrialPlan' 1; if ($pB -lt 1 -or $pB -gt 3) { $pB = 1 }
            $pName = "$(Cfg 'PlanName' 'Bliss') $(@('Protect', 'Plus', 'Complete')[$pB - 1])"
            $bc = if ($bn -and [string]$bn.Mode -eq 'trial-expired') { 'r' } elseif ($bn -and [string]$bn.Mode -eq 'trial-ending') { 'a' } else { 't' }
            $tt = if ($leftB -gt 1) { "Free trial - $leftB days left" } elseif ($leftB -eq 1) { 'Free trial - 1 day left' } elseif ($leftB -eq 0) { 'Your free trial has ended - your protection is still on for now' } else { 'Free trial' }
            $bText = @{ C = $bc; Title = $tt; Sub = "To keep your protection, sign up for $pName - monthly, no contract. Live chat and remote help are not available in the trial version."; Btn = 'Sign up'; Url = [bool](Get-SignupLink $pB) }
        }
        if ($bText) {
            $btnHtml = if ($bText.Url -and $bLink) { "<a class='bbtn' href='$bLink' target='act'>$(T $bText.Btn)</a>" } else { '' }
            $phHtml = if ($bPhone) { "<span class='bph'>$(if ($btnHtml) { 'or call' } else { 'Call' }) <b>$(T $bPhone)</b></span>" } else { '' }
            $icC = @{ a = 'a'; r = 'r'; t = 'b' }[$bText.C]
            $billBanner = " <div class='tile bill $($bText.C)'>$(& $bIcon $icC)<div><div class='bt'>$(T $bText.Title)</div><div class='bs'>$(T $bText.Sub)</div></div><div class='bact'>$btnHtml$phHtml</div></div>"
        }
    } catch { $billBanner = '' }
    $avTile = $avTile.Substring(0, $avTile.Length - 6) + "<a class='tbtn' href='$act/scan' target='act'>Scan now</a><a class='hist' href='Threat History.html'>Threat history &#8250;</a></div>"
    $ico = @{
        chat   = '<path d="M4 5h16v11H9l-5 4z"/>'
        remote = '<rect x="3" y="4" width="18" height="12" rx="2"/><path d="M8 20h8M12 16v4"/>'
        call   = '<path d="M6 3h3l2 5-2.5 1.5a11 11 0 006 6L16 13l5 2v3a2 2 0 01-2 2A16 16 0 014 5a2 2 0 012-2z"/>'
        nums   = '<rect x="5" y="3" width="14" height="18" rx="2"/><path d="M9 8h6M9 12h6M9 16h4"/>'
        netfix = '<path d="M2 9a15 15 0 0120 0M5 12.5a10 10 0 0114 0M8.5 16a5 5 0 017 0"/><circle cx="12" cy="19.5" r="1"/>'
        fixes  = '<circle cx="12" cy="12" r="9"/><path d="M9.5 9.5a2.5 2.5 0 015 0c0 2-2.5 2-2.5 4M12 17h.01"/>'
    }
    function HBtn([string]$k, [string]$href, [string]$title, [string]$sub, [string]$color, [string]$target = '', [string]$tip = '') {
        "<a class='hb' href='$href'$(if ($target) { " target='$target'" })$(if ($tip) { " title='$tip'" })><svg viewBox='0 0 24 24' fill='none' stroke-width='1.8' stroke-linecap='round' stroke-linejoin='round' style='stroke:var(--$color)'>$($ico[$k])</svg><b>$title</b><small>$sub</small></a>"
    }
    $hb = ''
    if (Cfg 'ChatUrl') { $hb += if ($tier -ge 2) { HBtn 'chat' "$act/chat" 'Chat' 'Live chat' 'b' 'act' 'Chat with a technician during business hours' } else { HBtn 'chat' '#up2' 'Chat' "With $($short[1])" 'v' } }
    $hb += if ($tier -ge 3) { HBtn 'remote' "$act/remote" 'Remote help' 'We connect' 'b' 'act' 'A technician connects to your screen and fixes it while you watch' } else { HBtn 'remote' "$act/remote" 'Remote help' 'Ask us' 'v' 'act' "Remote help is part of $plan Complete. Call $co to set up a remote session." }
    if ($phone) { $hb += HBtn 'call' "tel:$($phone -replace '[^0-9]', '')" 'Call us' (T $phone) 'b' '' "Call $(T $co)$(if ($hours) { ' &middot; ' + (T $hours) })" }
    $hb += HBtn 'nums' 'Real Support Numbers.html' 'Support numbers' 'Verified numbers' 'g' '' 'Real phone numbers for Microsoft, HP, Apple, your bank and more. Never call a number from a pop-up.'
    $hb += HBtn 'netfix' "$act/netfix" 'Internet fix' 'One-click fix' 'b' 'act' 'Internet not working? Resets your network settings in about a minute.'
    $hb += HBtn 'fixes' "$act/assist" 'Fix a problem' 'Help assistant' 'v' 'act' 'Tell us what is wrong and we will try to fix it right now'
    if (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired') {
        $hSub += "<br><a class='rbtn' href='$act/restart' target='act' title='Save your work first. You will be asked to confirm.'>Restart to finish updates</a>"
    }
    $helpBox = "<div class='label b hl'>Get help</div><div class='hgrid'>$hb</div><div class='hnote'>Before you call any company, use only our verified numbers or the number on your bill or card.</div>"

    $fwTile = switch ($fw) { 'On' { PTile 'g' 'Firewall' 'On' 'Blocks unwanted connections' } 'Off' { PTile 'r' 'Firewall' 'Off' 'We have been alerted' } default { PTile 'n' 'Firewall' 'Checking' '&nbsp;' } }
    function Mini([string]$state, [string]$name, [string]$value) { "<div class='tile mini'><span class='dot $state'></span><span class='name'>$name</span><span class='mval $state'>$value</span></div>" }
    # Cloud backup (3.11.1) takes the top-row spot: it changes hour to hour, so it stays in view without scrolling.
    # Pop-up blocking moves to a small tile beside Scam websites.
    $bcRaw = $null; $bcPath = Join-Path $env:ProgramData 'BlissCloud\status.json'
    if (Test-Path $bcPath) { try { $bcRaw = Get-Content $bcPath -Raw -ErrorAction Stop | ConvertFrom-Json } catch { } }
    if ($bcRaw) {
        $bcS = switch ([string]$bcRaw.state) { 'full' { 'a' } 'error' { 'a' } 'over' { 'r' } 'off' { 'n' } default { 'g' } }
        $bcV = switch ([string]$bcRaw.state) { 'full' { 'Full' } 'error' { 'Needs attention' } 'over' { 'Over the limit' } 'off' { 'Off' } 'running' { 'Backing up' } default { 'Backed up' } }
        if (-not $bcRaw.enabled) { $bcS = 'n'; $bcV = 'Off' }
        $bcDel = [datetime]::MinValue; $bcPend = ($bcRaw.deleteAt -and [datetime]::TryParse([string]$bcRaw.deleteAt, [ref]$bcDel))
        if ($bcPend) { $bcS = 'a'; $bcV = 'Will be deleted' }
        $bcN = if ($bcPend) { 'On ' + $bcDel.ToString('dddd, MMMM d') + ' &middot; you can still cancel' } elseif (-not $bcRaw.enabled) { 'Turn on from the cloud icon by the clock' } else {
            $bcD = [datetime]::MinValue; $bcW = ''
            if ([datetime]::TryParse([string]$bcRaw.lastSuccess, [ref]$bcD)) { $bcW = if ($bcD.Date -eq $now.Date) { 'Last backup today ' + $bcD.ToString('h:mm tt') } else { 'Last backup ' + $bcD.ToString('MMM d, h:mm tt') } }
            $bcCap = 0.0; [void][double]::TryParse([string]$bcRaw.capGB, [ref]$bcCap); $bcUse = 0.0; [void][double]::TryParse([string]$bcRaw.sizeGB, [ref]$bcUse); $bcMB = 0.0; if ([double]::TryParse([string]$bcRaw.sizeMB, [ref]$bcMB)) { $bcUse = $bcMB / 1024 }
            (@($bcW, $(if ($bcCap -gt 0) { $(if ($bcUse -lt 1) { '{0:N1} MB' -f ($bcUse * 1024) } else { '{0:N1} GB' -f $bcUse }) + (' of {0:N0} GB' -f $bcCap) })) | Where-Object { $_ }) -join ' &middot; '
        }
        # buttons go through the tray (same as Scan now); the page script keeps them up to date
        $bcBtn = if ($bcRaw.enabled) { "<a class='tbtn' id='cloudNow' href='$act/cloudnow' target='act'>Back up now</a>" } else { '' }
        $bcPct = 0; if ($bcCap -gt 0) { $bcPct = [int][math]::Min(100, [math]::Round(100 * $bcUse / $bcCap)); if ($bcUse -gt 0 -and $bcPct -lt 1) { $bcPct = 1 } }
        $bcSkip = @($bcRaw.skipped | ForEach-Object { [string]$_ })
        $bcChips = ''
        if ($bcRaw.enabled) {
            foreach ($bcF in 'Music', 'Videos', 'Downloads') {
                $bcOn = $bcSkip -notcontains $bcF
                $bcChips += "<a class='cf$(if ($bcOn) { ' on' })' id='cf$bcF' href='$act/cloudtoggle-$bcF' target='act' title='Click to $(if ($bcOn) { 'stop' } else { 'start' }) backing up $bcF'><span class='ck'>$(if ($bcOn) { '&#10003;' } else { '' })</span>$bcF</a>"
            }
        }
        # 3.11.2: full restore progress, ransomware warning, backup drive, monthly test - one short line each
        $bcX = @()
        if ($bcRaw.restore -and $bcRaw.restore.active) { $bcX += "<span class='cx b'>" + (T ([string]$bcRaw.restore.message)) + ('</span> <span class="cx">{0} of {1} GB</span>' -f $bcRaw.restore.doneGB, $bcRaw.restore.totalGB) }
        if ($bcRaw.warning) { $bcX += "<span class='cx r'>Many files changed at once &middot; $(T $co) has been alerted &middot; call $(T $phone)</span>" }
        if ($bcRaw.external -and $bcRaw.external.enabled) {
            $exD = [datetime]::MinValue; $exW = if ([datetime]::TryParse([string]$bcRaw.external.lastCopy, [ref]$exD)) { if ($exD.Date -eq $now.Date) { 'today ' + $exD.ToString('h:mm tt') } else { $exD.ToString('MMM d') } } else { '' }
            $bcX += $(if ([string]$bcRaw.external.state -eq 'ok') { "<span class='cx'>Backup drive: up to date &middot; $exW</span>" } else { "<span class='cx a'>Backup drive: " + (T ([string]$bcRaw.external.message)) + "</span>" })
        }
        if ($bcRaw.tested -and $bcRaw.tested.at) { $bcX += $(if ($bcRaw.tested.ok) { "<span class='cx g'>&#10003; Backup tested and working</span>" } else { "<span class='cx a'>Backup test found a problem &middot; $(T $co) has been told</span>" }) }
        $bcXh = "<div class='cxs' id='cloudExtra'>$($bcX -join '<br>')</div>"
        $popTile = "<div class='tile s3' id='cloudTile'><div class='row'><span class='dot $bcS' id='cloudDot'></span><span class='name'>Cloud backup</span></div>$bcBtn<div class='val $bcS' id='cloudVal'>$bcV</div><div class='note' id='cloudNote'>$bcN</div>" +
            $(if ($bcRaw.enabled -and $bcCap -gt 0) { "<div class='cbar'><i id='cloudBar' style='width:$bcPct%'></i></div>" }) +
            $(if ($bcChips) { "<div class='cfs'>$bcChips</div>" }) + $bcXh +
            "<div class='clinks'><a class='hist' href='$act/cloudopen' target='act'>$(if ($bcPend) { 'Cancel delete' } elseif ($bcRaw.enabled) { 'Manage backup' } else { 'Turn on backup' }) &#8250;</a>" +
            $(if ($bcRaw.enabled) { "<a class='hist' href='$act/cloudfind' target='act'>Find a file or folder &#8250;</a><a class='hist' href='$act/clouddeleted' target='act'>Recently deleted &#8250;</a>" }) +
            $(if ($bcRaw.external -and $bcRaw.external.enabled) { "<a class='hist' href='$act/clouddrive' target='act'>Open backup drive &#8250;</a>" }) +
            "<a class='hist' href='Bliss Cloud - How it works.html'>How it works &#8250;</a></div></div>"
        $popMini = Mini 'g' 'Pop-up blocking' 'On'
    } else {
        # 3.11.4: no Bliss Cloud on this PC yet - the backup tile still takes the top-row spot (never scrolled to)
        $nbS = if ($bkp.State -eq 0) { 'g' } elseif ($bkp.State -eq 1) { 'a' } else { 'n' }
        $nbV = if ($bkp.State -eq 0) { T $bkp.Text } elseif ($bkp.State -eq 1) { 'Not running' } else { 'Not set up' }
        $nbN = if ($bkp.State -eq 0) { 'Your backup app is running &middot; we check on it every day' } elseif ($bkp.State -eq 1) { "$(T $bkp.Text) &middot; call us and we'll get it running again" } else { 'Your photos and documents are not backed up yet' }
        $nbL = if ($tier -ge 2) { "<div class='note'>Bliss Cloud is included in your plan &middot; call $(T $phone) to turn it on</div>" } else { "<div class='clinks'><a class='hist' href='#up2'>Add Bliss Cloud with $(T $plan) Plus &#8250;</a></div>" }
        $popTile = "<div class='tile s3' id='cloudTile'><div class='row'><span class='dot $nbS'></span><span class='name'>Cloud backup</span></div><div class='val $nbS'>$nbV</div><div class='note'>$nbN</div>$nbL</div>"
        $popMini = Mini 'g' 'Pop-up blocking' 'On'
    }
    $puaTile = PTile 'g' 'Unwanted programs' 'Blocked' 'Adware &amp; bundled junk'

    # ---- second row
    $webMini = if (-not (Cfg 'WebFilterService') -and (Cfg 'WebProtection' '1') -eq '1') { if ($WebSiteCount) { Mini 'g' 'Scam websites' ('{0:N0} blocked' -f $WebSiteCount) } else { Mini 'a' 'Scam websites' 'Setting up' } } elseif ($tier -ge 2) { if (Cfg 'WebFilterService') { Mini 'g' 'Web filtering' 'On' } else { Mini 'a' 'Web filtering' 'Setting up' } } else { Mini 'n' 'Web filtering' "With $($short[1])" }
    $sacMini = switch ($sac) { 'On' { Mini 'g' 'Smart App Control' 'On' } 'Evaluation' { Mini 'a' 'Smart App Control' 'Learning' } default { Mini 'n' 'Smart App Control' 'Off' } }
    # Scam Defender categories (names only, grouped, so the list can grow without crowding the page)
    $allow = Get-AllowedApps
    function Friendly([string]$exe) { $n = $FriendlyNames[$exe]; if (-not $n) { $n = $exe -replace '\.exe$', '' }; $n -replace ' (service|updater|tray|desktop)$', '' -replace ' QuickSupport$', '' }
    $catRemote = @($ScamTools | Where-Object { $allow -notcontains $_ } | ForEach-Object { Friendly $_ })
    if ((Cfg 'RemoveQuickAssist' '1') -eq '1') { $catRemote += 'Quick Assist' }
    $instNames = @($JunkInstalled | ForEach-Object { ($_ -replace '\*', '').Trim() })
    $isBrowser = { param($n) $n -match 'Browser|OneLaunch|OneStart|Web Companion' }
    $catJunk = @(@($JunkApps | ForEach-Object { Friendly $_ }) + @($instNames | Where-Object { & $isBrowser $_ }))
    $catClean = @($instNames | Where-Object { -not (& $isBrowser $_) })
    function Norm([string[]]$list) { @($list | ForEach-Object { ($_ -replace '(?<=[a-z])(?=[A-Z])', ' ').Trim() } | Sort-Object -Unique) }
    $catRemote = Norm $catRemote; $catJunk = Norm $catJunk; $catClean = Norm $catClean
    $total = $catRemote.Count + $catJunk.Count + $catClean.Count
    function Get-ScamCat([string]$title, [string]$desc, [string[]]$items) {
        $c = ($items | ForEach-Object { "<span class='chip'>$(T $_)</span>" }) -join ''
        "<details class='cat'><summary><span class='cn'>$title</span><span class='cc'>$($items.Count)</span><span class='chev'>&#8250;</span></summary><div class='cd'>$desc</div><div class='chips scroll'>$c</div></details>"
    }
    $blc = Get-StateTime 'BlockListCheckedAt'
    $defLine = "Definitions v$(T $BlockListVersion)$(if ($blc) { ' &middot; updated ' + (T (Ago $blc)) })"
    $scamTile = "<div class='tile s3 scam'><div class='row'><span class='dot g'></span><span class='name'>Scam Defender</span></div><div class='val g'>On</div><div class='note'>$total scam &amp; junk programs blocked</div><div class='note'>$defLine</div><div class='cats'>" +
        (Get-ScamCat 'Scam remote tools' 'Programs scammers use to take over a computer.' $catRemote) +
        (Get-ScamCat 'Junk browsers &amp; adware' 'Look-alike browsers that show ads and change your search.' $catJunk) +
        (Get-ScamCat 'Fake cleaners &amp; driver tools' 'Scareware that invents problems to sell a fix.' $catClean) +
        $(if ((Cfg 'WebProtection' '1') -eq '1' -and $WebSiteCount) { "<details class='cat'><summary><span class='cn'>Scam &amp; fake websites</span><span class='cc'>$('{0:N0}' -f $WebSiteCount)</span><span class='chev'>&#8250;</span></summary><div class='cd'>Fake stores, subscription traps and scam sites won't load on this computer.$(if ($webHits) { " $webHits blocked this month." }) List v$(T $WebListVersion).</div></details>" }) +
        "</div></div>"

    # ---- dropdowns
    function BTile([string]$title, [string]$state, [string]$value, [string]$label, [string]$body, [string]$extra = '') {
        "<div class='tile s4 m'><div class='mhead'><span class='mt'>$title</span>$extra</div><div class='row'><span class='dot $state'></span><span class='mdone $state'>$value</span></div><details class='md'><summary>$label<span class='chev'>&#8250;</span></summary><div class='dbody0'>$body</div></details></div>"
    }
    function Drop([string]$state, [string]$name, [string]$value, [string]$body, [string]$extra = '') {
        "<details><summary><span class='dot $state'></span><span class='dname'>$name</span>$extra<span class='dval'>$value</span><span class='chev'>&#8250;</span></summary><div class='dbody'>$body</div></details>"
    }
    $planDesc = @('Managed antivirus, Scam Defender, maintenance, monthly report', 'Adds web filtering and live chat', $(if ($tier -ge 3) { 'Adds remote help, no shop fees, bench priority' } else { "Adds remote help, no shop fees, bench priority.<div class='pnote'>Ask us about $(T $plan) Complete: $(T $phone)</div>" }))
    $planBody = ''
    for ($i = 1; $i -le 3; $i++) {
        $cls = if ($i -eq $tier) { 'plan cur' } elseif ($i -gt $tier) { 'plan up' } else { 'plan' }
        $tag = if ($i -eq $tier) { "<span class='ptag'>Your plan</span>" } elseif ($i -ge 3) { '' } elseif ($i -gt $tier) { "<a class='upbtn' href='#up$i'>&#8593; Upgrade</a>" } else { '' }
        $planBody += "<div class='$cls'><div class='pn'>$(T $plan) $($short[$i - 1]) $tag</div><div class='pd'>$($planDesc[$i - 1])</div></div>"
    }
    $prices = @('7.99', '14.99', '29.99')
    $planPerks = @(
        @('Managed antivirus, kept up to date daily', 'Scam Defender blocks fake tech-support tools', '10,000+ scam websites and pop-ups blocked', 'Help assistant with one-click fixes', 'Daily, weekly &amp; monthly maintenance', 'Monthly protection report'),
        @('Everything in Protect', 'Internet filter blocks dangerous sites in every browser and app', 'Optional family filter blocks adult sites', "Live chat with $(T $co) from the shield icon"),
        @('Everything in Plus', 'Remote help: we fix it on your screen', 'No diagnostic or labor fees at the shop', 'Priority on the bench'))
    $tel = ($phone -replace '[^0-9]', '')
    $modals = ''
    for ($i = $tier + 1; $i -le 2; $i++) {   # Complete is sold in person only: no online upgrade window for it
        $li = ($planPerks[$i - 1] | ForEach-Object { "<li>$_</li>" }) -join ''
        $modals += "<div class='modal' id='up$i'><a class='scrim' href='#'></a><div class='mbox'><a class='mx' href='#'>&times;</a><div class='label gr'>Upgrade</div><h2>$(T $plan) $($short[$i - 1])</h2><div class='price'>`$$($prices[$i - 1])<small> /month</small></div><ul class='perks'>$li</ul><a class='cta' href='tel:$tel'>Call $(T $phone) to upgrade</a><div class='pd' style='text-align:center;margin-top:8px'>$(T $co) switches your plan the same day. No new install.</div></div></div>"
    }
    $upBadge = if ($tier -lt 2) { "<span class='upg'>&#8593; Upgrade</span>" } else { '' }
    $dPlan = BTile 'Protection level' 'g' "$(T $plan) $($short[$tier - 1])" $(if ($tier -lt 3) { 'Compare plans' } else { 'See all plans' }) $planBody $upBadge

    $sup  = SRow 'g' 'Phone' "$(T $phone)$(if ($hours) { ' &middot; ' + (T $hours) })"
    $sup += if ($tier -ge 2) { SRow 'g' 'Live chat' 'Shield icon &rsaquo; Chat' } else { SRow 'n' 'Live chat' "With $($short[1])" }
    $sup += if ($tier -ge 3) { SRow 'g' 'Remote help' 'Shield icon &rsaquo; Request' } else { SRow 'n' 'Remote help' "Ask us about $(T $plan) Complete: $(T $phone)" }
    $sup += if ($tier -ge 3) { SRow 'g' 'Shop perks' 'No diagnostic or labor fees' } else { SRow 'n' 'Shop perks' "With $(T $plan) Complete" }
    $supSummary = @('Phone'); if ($tier -ge 2) { $supSummary += 'Chat' }; if ($tier -ge 3) { $supSummary += 'Remote' }
    $dSup = BTile 'Support' 'g' ($supSummary -join ' &middot; ') 'How to reach us' $sup

    $bkState = if ($bkp.State -eq 0) { 'g' } elseif ($bkp.State -eq 1) { 'a' } else { 'n' }
    $bkVal = if ($bkp.State -eq 0) { T $bkp.Text } elseif ($bkp.State -eq 1) { 'Not running' } else { 'Not monitored' }
    $bkBody = if ($bkp.State -eq 0) { "<div class='pd'>Your backup app ($(T $bkp.Text)) is running. We check on it every day.</div>" } elseif ($bkp.State -eq 1) { "<div class='pd'>$(T $bkp.Text). Call us and we'll get it running again.</div>" } else { "<div class='pd'>No backup app found on this PC. Ask $(T $co) about protecting your photos and documents.</div>" }
    $dBk = BTile 'Cloud backup' $bkState $bkVal 'Details' $bkBody

    # ---- maintenance
    function MTile2([string]$title, $done, [string]$next, [string]$summary, [string[]]$tasks, [string[]]$marks = @()) {
        $st = if ($done) { 'g' } else { 'n' }
        $val = if ($done) { "Done $(T (Ago $done))" } else { 'Scheduled' }
        $i = -1
        if ($marks.Count) {
            # tune-up in progress: each step checks off as it finishes
            $nDone = @($marks | Where-Object { [string]$State.$_ }).Count
            $st = 'a'; $val = "In progress &middot; $nDone of $($marks.Count) done"; $next = 'Now'
        }
        $li = ($tasks | ForEach-Object {
            $i++; $p = $_ -split '\|', 2
            $d = if ($marks.Count) { if ([string]$State.($marks[$i])) { 'g' } else { 'n' } } else { $st }
            "<li><span class='dot $d'></span><div><b>$($p[0])</b><span>$($p[1])</span></div></li>" }) -join ''
        Drop $st $title "<span class='mnext2'>Next &middot; $next</span>$val" "<ul class='mlist'>$li</ul>" "<span class='cnt'>$summary</span>"
    }
    $nextMon = $now.Date.AddDays(7 - (([int]$now.DayOfWeek + 6) % 7))
    $nextFirst = (Get-Date -Year $now.Year -Month $now.Month -Day 1).Date.AddMonths(1)
    $lw = Get-StateTime 'LastWeeklyAt'; $lm = Get-StateTime 'LastMonthlyAt'
    $nextW = if ($lw -and $lw -ge $now.Date.AddDays(-(([int]$now.DayOfWeek + 6) % 7))) { $nextMon } else { $dw = Get-StateTime 'DeferWeeklyUntil'; if ($dw -and $dw -gt $now) { $dw } else { $now.Date.AddDays(1) } }
    $nextM = if ($lm -and $lm.ToString('yyyy-MM') -eq $now.ToString('yyyy-MM')) { $nextFirst } else { $dm = Get-StateTime 'DeferMonthlyUntil'; if ($dm -and $dm -gt $now) { $dm } else { $now.Date.AddDays(1) } }
    $mDaily = MTile2 'Daily' (Get-StateTime 'LastDailyAt') 'Tomorrow' '4 checks' @(
        'Antivirus update|Newest virus definitions from Microsoft',
        'Scam &amp; junk sweep|Removes scam tools, junk browsers &amp; adware',
        'Threat check|Reviews anything Defender caught',
        'Health check|Disk space, firewall, updates, drive')
    $mWeekly = MTile2 'Weekly' $lw $nextW.ToString('ddd, MMM d') '4 tasks' @(
        'Temp file cleanup|Clears leftover temporary files',
        'Startup check|Flags new programs that start with Windows',
        'Restore point|A save point to roll back to if anything goes wrong',
        'Quick virus scan|Scans the places viruses hide most')
    if (-not (Get-StateTime 'MCycleStart')) { try { $nextM = Get-NextMonthlyDate } catch { } }
    $mMarks = if (Get-StateTime 'MCycleStart') { @('M_Restore', 'M_Repair', 'M_Cleanup', 'M_Drive', 'M_Scan') } else { @() }
    $mMonthly = MTile2 'Monthly' $lm $nextM.ToString('MMM d') '5 tasks' -marks $mMarks -tasks @(
        'Restore point|Saved before the tune-up, just in case',
        'Windows repair|Finds and fixes damaged system files',
        'Deep cleanup|Old updates, caches &amp; recycle bin',
        'Drive health|Checks your drive for early signs of failure',
        'Full virus scan|Scans every file on the computer')

    $html = @"
<!DOCTYPE html>
<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>My Protection &middot; $(T $co) $(T $plan)</title>
<style>
:root{--bg:#0a0d14;--tile:#121823;--line:#1e2633;--ink:#e8ecf3;--mut:#8a94a6;--g:#34d399;--a:#fbbf24;--r:#f87171;--n:#4b5565;--b:#60a5fa;--v:#a78bfa}
*{box-sizing:border-box;margin:0;padding:0}
html,body{background:var(--bg);color:var(--ink);font-family:"Segoe UI Variable Text","Segoe UI",-apple-system,system-ui,sans-serif;-webkit-font-smoothing:antialiased}
body{min-height:100vh;padding:18px 24px}
.wrap{max-width:1400px;margin:0 auto}
.top{display:flex;align-items:center;justify-content:space-between;margin-bottom:14px;gap:16px}
.ver{font-size:11px!important;color:#8a94a6!important;border:1px solid var(--line);border-radius:999px;padding:2px 9px;margin-left:12px!important;vertical-align:3px}
.brand{font-size:20px;font-weight:700;letter-spacing:.3px}.brand span{color:var(--mut);font-weight:400;margin-left:10px;font-size:13.5px}
.pill{display:flex;align-items:center;gap:8px;background:var(--tile);border:1px solid var(--line);padding:7px 14px;border-radius:999px;font-size:13px;color:var(--mut)}.pill b{color:var(--ink);font-weight:600}
.badge{background:rgba(52,211,153,.12);color:var(--g);border:1px solid rgba(52,211,153,.35);padding:7px 14px;border-radius:999px;font-size:13px;font-weight:600}
.grid{display:grid;grid-template-columns:repeat(12,1fr);gap:12px}
.s12{grid-column:span 12}.callbar{display:flex;align-items:center;gap:12px;padding:12px 18px;font-size:13px;color:#c5ccd8}.callbar b{color:var(--ink)}.cico{color:var(--g);font-size:18px}.callbar a{margin-left:auto;white-space:nowrap;color:var(--b);font-weight:600;text-decoration:none}.s3{grid-column:span 3}.s4{grid-column:span 4}.s5{grid-column:span 5}.s6{grid-column:span 6}.s7{grid-column:span 7}
.sec{grid-column:span 12;font-size:10.5px;letter-spacing:1.8px;text-transform:uppercase;font-weight:700;margin:6px 2px -2px}
.sec.gr{color:var(--g)}.sec.v{color:var(--v)}.sec.b{color:var(--b)}
.tile{background:var(--tile);border:1px solid var(--line);border-radius:18px;padding:15px 18px;min-width:0;position:relative}
.label{font-size:10.5px;letter-spacing:1.6px;text-transform:uppercase;font-weight:700;margin-bottom:8px}.label.gr{color:var(--g)}
.row{display:flex;align-items:center;gap:9px}
.dot{width:9px;height:9px;border-radius:50%;flex:none;background:var(--n)}
.dot.g{background:var(--g);box-shadow:0 0 10px rgba(52,211,153,.7)}.dot.a{background:var(--a);box-shadow:0 0 10px rgba(251,191,36,.6)}.dot.r{background:var(--r);box-shadow:0 0 10px rgba(248,113,113,.7)}
.name{font-size:13px;color:var(--mut);font-weight:600}
.val{font-size:22px;font-weight:650;margin:7px 0 3px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.val.a{color:var(--a)}.val.r{color:var(--r)}.val.n{color:var(--mut)}
.note{font-size:12.5px;color:var(--mut);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.hero{display:flex;align-items:center;gap:22px;padding:20px 24px}
.ring{width:88px;height:88px;border-radius:50%;flex:none;display:grid;place-items:center;position:relative}
.ring::before{content:"";position:absolute;inset:0;border-radius:50%;background:var(--c);-webkit-mask:radial-gradient(farthest-side,transparent calc(100% - 6px),#000 0);mask:radial-gradient(farthest-side,transparent calc(100% - 6px),#000 0)}
.ring.g{--c:var(--g);box-shadow:0 0 40px rgba(52,211,153,.22)}.ring.a{--c:var(--a);box-shadow:0 0 40px rgba(251,191,36,.18)}.ring.r{--c:var(--r);box-shadow:0 0 40px rgba(248,113,113,.22)}
.ring svg{width:34px;height:34px}
.hero h1{font-size:25px;font-weight:700;letter-spacing:-.2px}.hero p{color:var(--mut);font-size:13.5px;margin-top:4px}.hero .meta{margin-top:9px;font-size:12px;color:#6b7589}
.stats{display:grid;grid-template-columns:repeat(5,1fr);align-items:center;padding:4px 0 10px}
.clean{display:flex;align-items:center;gap:9px;font-size:13px;border-top:1px solid var(--line);padding-top:10px}.clean.g{color:var(--g)}.clean.a{color:var(--a)}
.stat{text-align:center;padding:4px;border-right:1px solid var(--line)}.stat:last-child{border:0}
.num{font-size:32px;font-weight:650;letter-spacing:-.5px}.num small{font-size:14px;color:var(--mut);font-weight:500}
.lbl{font-size:11.5px;color:var(--mut);margin-top:2px}
.stack{grid-column:span 3;display:grid;grid-auto-rows:1fr;gap:12px}
.mini{display:flex;align-items:center;gap:9px;padding:12px 16px}.mval{margin-left:auto;font-weight:650;font-size:14px}.mval.n{color:var(--mut);font-weight:500;font-size:12.5px}.mval.a{color:var(--a)}
.scam{display:flex;flex-direction:column}
.cats{margin-top:auto;padding-top:8px}
.cats .cat{border:0;border-top:1px solid var(--line)}.cat summary{font-size:12.5px;padding:8px 0;gap:8px}.cn{font-weight:600}.cc{margin-left:auto;font-size:11px;color:var(--mut);border:1px solid var(--line);border-radius:999px;padding:0 8px}
.cd{font-size:11.5px;color:var(--mut);margin:-2px 0 6px}.chips.scroll{max-height:140px;overflow-y:auto;padding:2px 2px 8px}
.chips.scroll::-webkit-scrollbar{width:6px}.chips.scroll::-webkit-scrollbar-thumb{background:#2c374a;border-radius:3px}
.chips{display:flex;flex-wrap:wrap;gap:6px}.chip{font-size:11.5px;padding:4px 10px;border-radius:999px;background:#1f2939;border:1px solid #2c374a;color:#c9d0db}
.drops{grid-column:span 6;padding:6px 18px}
details{border-bottom:1px solid var(--line)}details:last-child{border:0}
summary{list-style:none;display:flex;align-items:center;gap:10px;padding:11px 0;cursor:pointer;font-size:13.5px}
summary::-webkit-details-marker{display:none}
.dname{font-weight:600}.dval{margin-left:auto;color:var(--mut)}.chev{color:var(--mut);font-size:18px;line-height:1;transition:transform .2s;width:12px;text-align:center}
details[open] .chev{transform:rotate(90deg)}
.dbody{padding:2px 0 12px 19px}
.upg{font-size:10.5px;font-weight:700;letter-spacing:.6px;text-transform:uppercase;color:var(--v);background:rgba(167,139,250,.12);border:1px solid rgba(167,139,250,.4);padding:3px 9px;border-radius:999px;animation:glow 2.4s ease-in-out infinite}
@keyframes glow{0%,100%{box-shadow:0 0 0 rgba(167,139,250,0)}50%{box-shadow:0 0 12px rgba(167,139,250,.55)}}
.plan{border:1px solid var(--line);border-radius:12px;padding:9px 12px;margin-bottom:6px;opacity:.55}.plan.up{opacity:.85}.plan.cur{opacity:1;border-color:rgba(52,211,153,.5);background:rgba(52,211,153,.07)}
.pn{font-size:13px;font-weight:650}.pd{font-size:12px;color:var(--mut);margin-top:3px;line-height:1.4}
.ptag{font-size:10px;letter-spacing:.8px;text-transform:uppercase;color:var(--g);font-weight:700;margin-left:6px}.ptag.up{color:var(--v)}
.pnote{font-size:12px;color:var(--v);margin-top:4px}
.srow{display:flex;align-items:center;gap:10px;padding:6px 0;font-size:12.5px}.sname{font-weight:600;min-width:90px}.sval{margin-left:auto;color:var(--mut)}
.m{padding:13px 18px}.mhead{display:flex;align-items:baseline;justify-content:space-between;margin-bottom:6px}
.mt{font-size:15px;font-weight:650}.mnext{font-size:11.5px;color:var(--mut)}
.mdone{font-size:13px;font-weight:600;color:var(--g)}.mdone.n{color:var(--mut)}
.m .md{border:0;margin-top:8px;border-top:1px solid var(--line)}.md summary{font-size:12.5px;color:var(--mut);padding:9px 0 2px}.md summary .chev{margin-left:auto}
.mlist{list-style:none;padding:6px 0 2px}.mlist li{display:flex;gap:10px;align-items:flex-start;padding:5px 0}.mlist .dot{margin-top:5px;width:7px;height:7px}.mlist b{display:block;font-size:12.5px;font-weight:600}.mlist span{font-size:11.5px;color:var(--mut)}
.label.b{color:var(--b)}.drops .label{margin:10px 0 0}.cnt{font-size:11px;color:var(--mut);border:1px solid var(--line);border-radius:999px;padding:1px 8px}.mnext2{color:#6b7589;font-size:12px;margin-right:12px}
.mdone.a{color:var(--a)}.dbody0{padding:8px 0 2px}.upbtn.big{font-size:12px;padding:7px 14px;margin-left:10px}
.upbtn{margin-left:8px;font-size:10.5px;font-weight:700;letter-spacing:.5px;text-transform:uppercase;color:#fff;background:linear-gradient(135deg,#8b5cf6,#6366f1);padding:3px 10px;border-radius:999px;text-decoration:none;box-shadow:0 0 12px rgba(139,92,246,.5)}
.modal{display:none;position:fixed;inset:0;z-index:50;place-items:center}.modal:target{display:grid}
.scrim{position:absolute;inset:0;background:rgba(4,6,10,.72);backdrop-filter:blur(3px)}
.mbox{position:relative;width:min(420px,92vw);background:#121823;border:1px solid #2a3547;border-radius:22px;padding:26px 26px 22px;box-shadow:0 30px 80px rgba(0,0,0,.6)}
.mbox h2{font-size:24px;font-weight:700;margin:2px 0 4px}.price{font-size:30px;font-weight:700;color:var(--v)}.price small{font-size:14px;color:var(--mut);font-weight:500}
.perks{list-style:none;margin:14px 0 18px}.perks li{padding:6px 0 6px 22px;position:relative;font-size:13.5px}.perks li::before{content:"\2713";position:absolute;left:0;color:var(--g);font-weight:700}
.cta{display:block;text-align:center;background:linear-gradient(135deg,#8b5cf6,#6366f1);color:#fff;text-decoration:none;font-weight:650;padding:12px;border-radius:14px}
.mx{position:absolute;top:12px;right:16px;color:var(--mut);font-size:24px;text-decoration:none}
.clinks{display:flex;gap:14px;flex-wrap:wrap}.cxs{margin-top:7px;line-height:1.45}.cx{font-size:11.5px;color:var(--mut)}.cx.g{color:var(--g)}.cx.a{color:var(--a)}.cx.r{color:var(--r);font-weight:650}.cx.b{color:var(--ink);font-weight:600}.cbar{height:6px;background:#1f2939;border-radius:4px;margin:8px 0 2px;overflow:hidden}.cbar i{display:block;height:100%;background:var(--b);border-radius:4px}.cfs{display:flex;gap:6px;flex-wrap:wrap;margin-top:8px}.cf{display:inline-flex;align-items:center;gap:5px;font-size:11.5px;font-weight:600;color:var(--mut);text-decoration:none;border:1px solid var(--line);border-radius:8px;padding:3px 8px 3px 5px}.cf .ck{display:inline-block;width:13px;height:13px;border-radius:4px;border:1px solid #3a465a;font-size:10px;line-height:12px;text-align:center}.cf.on{color:var(--ink)}.cf.on .ck{background:var(--b);border-color:var(--b);color:#fff}.cf:hover{border-color:var(--b)}.tbtn.off{background:#1f2939;color:var(--mut);pointer-events:none}.hist{display:inline-block;margin-top:8px;font-size:12px;font-weight:600;color:var(--b);text-decoration:none}.hist:hover{text-decoration:underline}.rbtn{display:inline-block;margin-top:9px;background:rgba(251,191,36,.12);border:1px solid rgba(251,191,36,.45);color:var(--a);font-size:12.5px;font-weight:650;padding:6px 12px;border-radius:9px;text-decoration:none}.rbtn:hover{background:rgba(251,191,36,.2)}.tbtn{position:absolute;top:13px;right:14px;background:#3b82f6;color:#fff;font-size:12px;font-weight:650;padding:6px 12px;border-radius:9px;text-decoration:none}.tbtn:hover{background:#2563eb}.hl{margin:14px 0 8px!important}.hgrid{display:grid;grid-template-columns:repeat(3,1fr);gap:8px}.hb{display:flex;flex-direction:column;align-items:center;gap:3px;background:#0f1520;border:1px solid var(--line);border-radius:14px;padding:11px 6px 10px;text-decoration:none;color:var(--ink);text-align:center;transition:border-color .15s,background .15s}.hb:hover{border-color:var(--b);background:#152034}.hb svg{width:22px;height:22px;margin-bottom:2px}.hb b{font-size:12.5px;font-weight:650}.hb small{font-size:11px;color:var(--mut)}.hnote{font-size:11.5px;color:var(--mut);margin:10px 2px 8px;line-height:1.4}.foot{display:flex;justify-content:space-between;color:#5d6678;font-size:11.5px;margin-top:12px;padding:0 4px;gap:12px}
.bill{grid-column:span 12;display:flex;align-items:center;gap:16px;padding:14px 20px;border-left:4px solid var(--a)}.bill.r{border-left-color:var(--r)}.bill.t{border-left-color:var(--b)}
.bill svg{width:26px;height:26px;flex:none}.bill .bt{font-size:15px;font-weight:650}.bill .bs{font-size:12.5px;color:var(--mut);margin-top:2px}
.bill .bact{margin-left:auto;display:flex;align-items:center;gap:14px;flex:none}.bill .bph{font-size:12.5px;color:var(--mut)}.bill .bph b{color:var(--ink)}
.bbtn{background:#3b82f6;color:#fff;font-size:12.5px;font-weight:650;padding:8px 14px;border-radius:9px;text-decoration:none;white-space:nowrap}.bbtn:hover{background:#2563eb}
@media (max-width:760px){.bill{flex-wrap:wrap}.bill .bact{margin-left:0}}
$ContactsCss
@media (max-width:1150px){.s3,.stack{grid-column:span 6}.s4,.s5,.s6,.s7,.drops{grid-column:span 12}.stats{grid-template-columns:repeat(3,1fr)}}
@media (max-width:640px){.s3,.stack{grid-column:span 12}.stats{grid-template-columns:repeat(2,1fr)}.top{flex-wrap:wrap}}
</style></head><body><div class="wrap">

<div class="top">
 <div class="brand">$(T $co)<span>$(T $plan) MSP &middot; Maintain &middot; Support &middot; Protect</span><span class="ver">v$(T $ver)</span></div>
 <div class="pill"><span class="dot $hClass"></span><b>$hTitle</b>&nbsp;&middot; checked $(T (Ago $now))</div>
 <div class="row"><div class="badge">&#10003; $(T $plan) $($short[$tier - 1])</div>$(if ($tier -lt 2) { "<a class='upbtn big' href='#up$($tier + 1)'>&#8593; Upgrade</a>" })</div>
</div>

<div class="grid">
$billBanner
 <div class="tile s5 hero">
  <div class="ring $hClass"><svg viewBox="0 0 24 24" fill="none" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round" style="stroke:var(--$hClass)"><path d="M12 2l8 3v6c0 5-3.4 9.4-8 11-4.6-1.6-8-6-8-11V5l8-3z"/>$(if ($hClass -eq 'g') { '<path d="M8.5 12l2.5 2.5 4.5-5"/>' } else { '<path d="M12 8v5"/><path d="M12 16.5h.01"/>' })</svg></div>
  <div><h1>$hTitle</h1><p>$hSub</p><div class="meta">$(T $env:COMPUTERNAME) &middot; maintained by $(T $co)</div></div>
 </div>
 <div class="tile s7"><div class="label gr">This month</div><div class="stats">
  $(Stat $days 'Daily check-ups')
  $(Stat ([int]$Stats.DefUpdates) 'Security updates')
  $(Stat ([int]$Stats.Scans) 'Virus scans')
  $(Stat $space 'Space cleaned')
  $(Stat ([int]$Stats.RestorePoints) 'Restore points')
 </div>$cleanLine</div>

 <div class="sec gr">Protect</div>
 $avTile
 $fwTile
 $popTile
 $puaTile

 <div class="stack">$webMini$popMini$sacMini</div>
 <div class="tile drops"><div class="label b">Maintenance</div>$mDaily$mWeekly$mMonthly$helpBox</div>
 $scamTile

 <div class="sec v">Your plan</div>
 $dPlan
 $dSup

</div>

<iframe name="act" hidden></iframe>
<script>
(function () {
  function when(t) {
    var d = new Date(t); if (isNaN(d.getTime())) { return ''; }
    var n = new Date(), tm = d.toLocaleTimeString([], { hour: 'numeric', minute: '2-digit' });
    return (d.toDateString() === n.toDateString() ? 'Last backup today ' : 'Last backup ' + d.toLocaleDateString([], { month: 'short', day: 'numeric' }) + ', ') + tm;
  }
  function paint() {
    var c = window.blissCloud, v = document.getElementById('cloudVal');
    if (!c || !v) { return; }
    var st = { full: 'a', error: 'a', over: 'r', off: 'n' }[c.state] || 'g';
    var tx = { full: 'Full', error: 'Needs attention', over: 'Over the limit', off: 'Off', running: 'Backing up' }[c.state] || 'Backed up';
    var note = '';
    if (c.deleteAt) { st = 'a'; tx = 'Will be deleted'; var dd = new Date(c.deleteAt); note = 'On ' + dd.toLocaleDateString([], { weekday: 'long', month: 'long', day: 'numeric' }) + ' \u00b7 you can still cancel'; }
    else if (!c.enabled) { st = 'n'; tx = 'Off'; note = 'Turn on from the cloud icon by the clock'; }
    else {
      var parts = [], w = when(c.lastSuccess); if (w) { parts.push(w); }
      var mb = (c.sizeMB !== undefined && c.sizeMB !== null) ? Number(c.sizeMB) : Number(c.sizeGB || 0) * 1024;
      if (Number(c.capGB) > 0) { parts.push((mb < 1024 ? mb.toFixed(1) + ' MB' : (mb / 1024).toFixed(1) + ' GB') + ' of ' + Math.round(Number(c.capGB)) + ' GB'); }
      if (Number(c.filesTotal) > 0) { parts.push(Number(c.filesTotal).toLocaleString() + ' files'); }
      note = parts.join(' \u00b7 ');
    }
    v.textContent = tx; v.className = 'val ' + st;
    var b = document.getElementById('cloudNow');
    if (b && !b.getAttribute('data-busy')) {
      var mins = (new Date() - new Date(c.lastSuccess)) / 60000;
      if (c.state === 'running') { b.textContent = 'Backing up...'; b.className = 'tbtn off'; }
      else if (mins >= 0 && mins < 10) { b.textContent = 'Backed up'; b.className = 'tbtn off'; }
      else { b.textContent = 'Back up now'; b.className = 'tbtn'; }
    }
    var bar = document.getElementById('cloudBar');
    if (bar && Number(c.capGB) > 0) { var gb = (c.sizeMB !== undefined && c.sizeMB !== null) ? Number(c.sizeMB) / 1024 : Number(c.sizeGB || 0); bar.style.width = Math.max(gb > 0 ? 1 : 0, Math.min(100, Math.round(100 * gb / Number(c.capGB)))) + '%'; }
    ['Music', 'Videos', 'Downloads'].forEach(function (f) {
      var el = document.getElementById('cf' + f); if (!el || el.getAttribute('data-busy')) { return; }
      var on = (c.skipped || []).indexOf(f) < 0;
      el.className = 'cf' + (on ? ' on' : ''); el.firstChild.innerHTML = on ? '&#10003;' : '';
    });
    var cx = document.getElementById('cloudExtra');
    if (cx) {
      var L = [], esc = function (t) { var d = document.createElement('div'); d.textContent = t || ''; return d.innerHTML; };
      if (c.restore && c.restore.active) { L.push('<span class="cx b">' + esc(c.restore.message) + '</span> <span class="cx">' + c.restore.doneGB + ' of ' + c.restore.totalGB + ' GB</span>'); }
      if (c.warning) { L.push('<span class="cx r">Many files changed at once \u00b7 we have been alerted</span>'); }
      if (c.external && c.external.enabled) { L.push(c.external.state === 'ok' ? '<span class="cx">Backup drive: up to date \u00b7 ' + esc(when(c.external.lastCopy)) + '</span>' : '<span class="cx a">Backup drive: ' + esc(c.external.message) + '</span>'); }
      if (c.tested && c.tested.at) { L.push(c.tested.ok ? '<span class="cx g">\u2713 Backup tested and working</span>' : '<span class="cx a">Backup test found a problem</span>'); }
      cx.innerHTML = L.join('<br>');
    }
    document.getElementById('cloudDot').className = 'dot ' + st;
    document.getElementById('cloudNote').textContent = note;
  }
  function load() {
    var s = document.createElement('script');
    s.src = 'cloud-status.js?t=' + new Date().getTime();
    s.onload = function () { paint(); s.parentNode.removeChild(s); };
    s.onerror = function () { s.parentNode.removeChild(s); };
    document.body.appendChild(s);
  }
  var nb = document.getElementById('cloudNow');
  if (nb) { nb.addEventListener('click', function () { nb.textContent = 'Backup started'; nb.className = 'tbtn off'; nb.setAttribute('data-busy', '1'); setTimeout(function () { nb.removeAttribute('data-busy'); load(); }, 10 * 60000); }); }
  ['Music', 'Videos', 'Downloads'].forEach(function (f) {
    var el = document.getElementById('cf' + f); if (!el) { return; }
    el.addEventListener('click', function () {
      var on = el.className.indexOf(' on') < 0;
      el.className = 'cf' + (on ? ' on' : ''); el.firstChild.innerHTML = on ? '&#10003;' : '';
      el.setAttribute('data-busy', '1'); setTimeout(function () { el.removeAttribute('data-busy'); }, 15 * 60000);
    });
  });
  if (document.getElementById('cloudTile')) { load(); setInterval(load, 60000); }
})();
</script>
<div class="foot"><span>Never let anyone who calls out of the blue onto your computer. If in doubt, hang up and call $(T $co) at $(T $phone).</span><span>$(T $co) $(T $plan) v$(T $ver)</span></div>
</div></body></html>
"@
    Set-Content -Path $file -Value $html -Encoding UTF8
    try { Write-ContactsPage } catch { }
    try { [void](Write-CloudHowPage) } catch { }
    "Saved $file"
}

# ================================================================ BILLING NOTICE + WALK-IN TRIAL (3.10.0)
# The SYSTEM side only DECIDES what notice (if any) this PC should get and writes it to billing-notice.json.
# The tray (in the client's session) shows it - at most once every IntervalDays, never over full-screen apps,
# and never if config.ini no longer has the flag. Only public, no-secret Stripe links are used here
# (Payment Links for sign-ups, the Customer Portal login link for "update your payment method").
$BillingNoticeFile = Join-Path $Data 'billing-notice.json'
$BillingShownFile  = Join-Path $Data 'events\billing-notice-state.json'
$BillingLogFile    = Join-Path $Data 'events\billing.log'
$TrialFile         = Join-Path $Data 'trial.json'
$CourtesyLogFile   = Join-Path $Data 'events\remote-courtesy.log'   # technician-started remote help on Protect / Plus / trial PCs

function Test-PublicLink([string]$u) { [bool]($u -match '^https://[^\s"<>]+$' -and $u -notmatch 'PASTE_') }
function Get-SignupLink([int]$plan) {
    if ($plan -ge 3) { return '' }   # Bliss Complete is sold in person only - phone number, never a link
    $k = @('PayLinkProtect', 'PayLinkPlus')[[math]::Max(1, $plan) - 1]
    $u = Cfg $k ''
    if (Test-PublicLink $u) { $u } else { '' }
}
function Get-CfgInt([string]$k, [int]$d) { $v = 0; if ([int]::TryParse((Cfg $k "$d"), [ref]$v) -and $v -ge 0) { $v } else { $d } }
function Test-LevelAgent {
    [bool](Get-Service -ErrorAction SilentlyContinue | Where-Object { $_.Name -like 'Level*' -or $_.DisplayName -like 'Level*' })
}
function Get-WhoLabel { $w = Cfg 'ClientName' ''; if ($w) { "$w ($env:COMPUTERNAME)" } else { $env:COMPUTERNAME } }
function Write-BillingLog([string]$msg) { try { Add-Content -Path $BillingLogFile -Value ("{0}|SYSTEM|{1}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $msg) } catch { } }

$script:TrialRemoveNow = $false
$script:PlanRemoveNow = $false
$script:RemovedNow = $false
function Update-BillingState {
    $plans = @('Protect', 'Plus', 'Complete')
    $old = Read-Json $BillingNoticeFile
    $oldMode = if ($old) { [string]$old.Mode } else { '' }
    $notice = $null
    $out = ''

    # ---------- walk-in trial ----------
    $tj = Read-Json $TrialFile
    if ((Cfg 'Trial' '0') -eq '1') {
        $plan = Get-CfgInt 'TrialPlan' 1; if ($plan -lt 1 -or $plan -gt 3) { $plan = 1 }
        if (-not $tj) {
            $tj = [pscustomobject]@{ Start = (Get-Date).ToString('s'); Plan = $plan; EndingPushed = ''; ExpiredPushed = ''; LevelPushed = ''; ConvertedAt = '' }
            Log-Event 2700 Information "SWAT PC Bliss walk-in trial started on $env:COMPUTERNAME (plan offered: $($plans[$plan - 1]))."
            Write-BillingLog "trial started (plan $($plans[$plan - 1]))"
            Send-Push "Bliss trial started: $(Get-WhoLabel)" "30-day walk-in trial installed. Plan offered: $($plans[$plan - 1]). No Level, so no seat cost." 'low' 'hourglass_flowing_sand'
        }
        foreach ($k in 'Start', 'Plan', 'EndingPushed', 'ExpiredPushed', 'LevelPushed', 'ConvertedAt') { if (-not ($tj.PSObject.Properties.Name -contains $k)) { $tj | Add-Member -NotePropertyName $k -NotePropertyValue '' } }
        $tj.Plan = $plan; $tj.ConvertedAt = ''
        $start = Get-Date
        if (-not [datetime]::TryParse([string]$tj.Start, [ref]$start)) { $start = Get-Date; $tj.Start = $start.ToString('s') }
        $days   = Get-CfgInt 'TrialDays' 30
        $grace  = Get-CfgInt 'TrialGraceDays' 7
        $warn   = Get-CfgInt 'TrialNoticeDays' 5
        $end    = $start.Date.AddDays($days)
        $remove = $end.AddDays($grace)
        $now    = Get-Date
        $left   = [math]::Max(0, [math]::Ceiling(($end - $now).TotalDays))
        $link   = Get-SignupLink $plan
        $every  = [math]::Max(1, (Get-CfgInt 'TrialNoticeEveryDays' 3))
        if ($now -ge $remove) {
            if (Test-LevelAgent) {
                # Level is on this PC: Brent is converting it - never uninstall, just remind him to tag it
                $notice = [ordered]@{ Mode = 'trial-expired'; Url = $link; Plan = $plans[$plan - 1]; DaysLeft = 0; EndDate = $end.ToString('yyyy-MM-dd'); RemoveDate = ''; IntervalDays = $every }
                if (-not $tj.LevelPushed) {
                    $tj.LevelPushed = $now.ToString('s')
                    Log-Event 2705 Warning "Bliss trial on $env:COMPUTERNAME is past its grace period, but the Level agent is installed - NOT uninstalling. Tag it BLISS-PROTECT / BLISS-PLUS / BLISS-COMPLETE in Level to convert it."
                    Send-Push "Bliss trial: tag it in Level - $(Get-WhoLabel)" "Trial grace period is over but Level is installed, so Bliss was NOT removed. Add the plan tag in Level to convert it." 'default' 'label'
                }
                $out = "Trial over, Level found - waiting for the plan tag"
            } else {
                $script:TrialRemoveNow = $true
                $out = "Trial over (ended $($end.ToString('MMM d')), grace ended $($remove.ToString('MMM d'))) - removing Bliss"
            }
        } elseif ($now -ge $end) {
            $notice = [ordered]@{ Mode = 'trial-expired'; Url = $link; Plan = $plans[$plan - 1]; DaysLeft = 0; EndDate = $end.ToString('yyyy-MM-dd'); RemoveDate = $remove.ToString('yyyy-MM-dd'); IntervalDays = $every }
            if (-not $tj.ExpiredPushed) {
                $tj.ExpiredPushed = $now.ToString('s')
                Log-Event 2702 Information "Bliss trial on $env:COMPUTERNAME ended $($end.ToString('d')). Bliss removes itself on $($remove.ToString('d')) unless the PC is put in Level with a plan tag."
                Send-Push "Bliss trial ended: $(Get-WhoLabel)" "Trial ended $($end.ToString('MMM d')). Client is being asked to sign up ($($plans[$plan - 1])). Bliss removes itself $($remove.ToString('MMM d')) unless you install Level and tag it." 'low' 'hourglass'
            }
            $out = "Trial ended $($end.ToString('MMM d')) - removes itself $($remove.ToString('MMM d')) unless converted"
        } elseif ($now -ge $end.AddDays(-$warn)) {
            $notice = [ordered]@{ Mode = 'trial-ending'; Url = $link; Plan = $plans[$plan - 1]; DaysLeft = $left; EndDate = $end.ToString('yyyy-MM-dd'); RemoveDate = $remove.ToString('yyyy-MM-dd'); IntervalDays = $every }
            if (-not $tj.EndingPushed) {
                $tj.EndingPushed = $now.ToString('s')
                Log-Event 2701 Information "Bliss trial on $env:COMPUTERNAME ends $($end.ToString('d')) ($left day(s) left). The client is being offered $($plans[$plan - 1])."
                Send-Push "Bliss trial ending: $(Get-WhoLabel)" "$left day(s) left (ends $($end.ToString('MMM d'))). Client will see the sign-up notice for $($plans[$plan - 1])." 'low' 'hourglass_flowing_sand'
            }
            $out = "Trial: $left day(s) left - sign-up notice on"
        } else {
            $out = "Trial: $left day(s) left (ends $($end.ToString('MMM d')))"
        }
        if ($notice -and -not $link) { $out += '; WARN sign-up link not set - notice shows the phone number only' }
        try { $tj | ConvertTo-Json | Set-Content $TrialFile -Encoding UTF8 } catch { }
    } elseif ($tj -and -not $tj.ConvertedAt) {
        # was a trial, now installed by the Level loader = paying client
        $tj | Add-Member -NotePropertyName ConvertedAt -NotePropertyValue (Get-Date).ToString('s') -Force
        try { $tj | ConvertTo-Json | Set-Content $TrialFile -Encoding UTF8 } catch { }
        Log-Event 2706 Information "Bliss trial on $env:COMPUTERNAME converted to a paid plan (installed through Level)."
        Write-BillingLog 'trial converted to paid plan'
        Send-Push "Bliss trial converted: $(Get-WhoLabel)" "Now on $((Cfg 'PlanName' 'Bliss')) $($plans[[math]::Min(3, [math]::Max(1, (Get-CfgInt 'Tier' 1))) - 1]) through Level. Trial notices are off." 'low' 'tada'
        $out = 'Trial converted to a paid plan'
    }

    # ---------- plan ended (Level tag BLISS-ENDED: the Level loader writes plan-ended.flag) ----------
    if (-not $notice -and -not $script:TrialRemoveNow -and (Cfg 'Trial' '0') -ne '1' -and (Test-Path $PlanEndedFlag)) {
        $endedAt = Get-Date
        try { $endedAt = [datetime]((Get-Content $PlanEndedFlag -Raw -ErrorAction Stop).Trim()) } catch { }
        $remove = $endedAt.Date.AddDays((Get-CfgInt 'EndedGraceDays' 7))
        if (Test-Path $RemovalFile) {
            $script:PlanRemoveNow = $true
            $out = 'Plan ended and the client asked to remove Bliss - removing now'
        } elseif ((Get-Date) -ge $remove) {
            $script:PlanRemoveNow = $true
            $out = "Plan ended $($endedAt.ToString('MMM d')), notice period over - removing Bliss"
        } else {
            $notice = [ordered]@{ Mode = 'plan-ended'; Url = ''; Plan = ''; DaysLeft = 0; EndDate = $endedAt.ToString('yyyy-MM-dd'); RemoveDate = $remove.ToString('yyyy-MM-dd'); IntervalDays = 2 }
            if (-not $State.PlanEndedPushed) {
                $State.PlanEndedPushed = (Get-Date).ToString('s'); Save-Progress
                Log-Event 2733 Warning "SWAT PC Bliss plan ended on $env:COMPUTERNAME (Level tag BLISS-ENDED). The client sees a notice; Bliss removes itself on $($remove.ToString('d'))."
                Send-Push "Bliss plan ended: $(Get-WhoLabel)" "BLISS-ENDED tag found. The client sees 'your plan has ended' and Bliss removes itself $($remove.ToString('MMM d')) unless you take the tag off." 'default' 'hourglass'
            }
            $out = "Plan ended - notice on, removes itself $($remove.ToString('MMM d'))"
        }
    } elseif (-not (Test-Path $PlanEndedFlag) -and $State.PlanEndedPushed) {
        $State.PlanEndedPushed = ''; Save-Progress      # tag taken off: back to normal
    }

    # ---------- "Needs Billing" (Level tag BLISS-BILLING) ----------
    if (-not $notice -and -not $script:TrialRemoveNow -and (Cfg 'Trial' '0') -ne '1' -and (Cfg 'Billing' '0') -eq '1') {
        $portal = Cfg 'BillingPortalUrl' ''
        if (-not (Test-PublicLink $portal)) { $portal = '' }
        $notice = [ordered]@{ Mode = 'billing'; Url = $portal; Plan = ''; DaysLeft = 0; EndDate = ''; RemoveDate = ''; IntervalDays = [math]::Max(1, (Get-CfgInt 'BillingNoticeDays' 7)) }
        if ($oldMode -ne 'billing') {
            Log-Event 2710 Information "Billing notice turned on for $env:COMPUTERNAME (Level tag BLISS-BILLING). The client sees it at most once every $($notice.IntervalDays) day(s)."
            Write-BillingLog 'billing notice on'
        }
        $out = "Billing notice on (every $($notice.IntervalDays) day(s) at most)$(if (-not $portal) { '; WARN payment link not set - notice shows the phone number only' })"
    } elseif ($oldMode -eq 'billing' -and -not $notice) {
        Log-Event 2711 Information "Billing notice turned off for $env:COMPUTERNAME (BLISS-BILLING tag removed)."
        Write-BillingLog 'billing notice off'
        if (-not $out) { $out = 'Billing notice turned off' }
    }

    if ($notice) {
        $notice.Id = "$($notice.Mode)|$($notice.EndDate)"
        # Attention color for the tray shield + dashboard (simple rule, see Get-BillingAttention in the tray):
        #   billing: yellow for the first IntervalDays after the tag first appeared, then red
        #   trial:   yellow in the final days (trial-ending), red once it has ended (trial-expired)
        $since = (Get-Date).ToString('s')
        if ($old -and [string]$old.Mode -eq [string]$notice.Mode -and $old.Since) { $since = [string]$old.Since }
        $notice.Since = $since
        $notice.Level = 'yellow'
        if ($notice.Mode -in 'trial-expired', 'plan-ended') { $notice.Level = 'red' }
        elseif ($notice.Mode -eq 'billing') { try { if (((Get-Date) - [datetime]$since).TotalDays -ge $notice.IntervalDays) { $notice.Level = 'red' } } catch { } }
        try { ([pscustomobject]$notice) | ConvertTo-Json | Set-Content $BillingNoticeFile -Encoding UTF8 } catch { }
    } else {
        Remove-Item $BillingNoticeFile -Force -ErrorAction SilentlyContinue
    }
    if ($out -like '*WARN*') { return "WARN: $out" }
    if ($out) { $out } else { 'No billing notice' }
}

function Remove-BillingFiles {
    Remove-Item $BillingNoticeFile, $BillingShownFile, $BillingLogFile, $TrialFile, $CourtesyLogFile, $RemovalFile, $PlanEndedFlag -Force -ErrorAction SilentlyContinue
    Remove-Item (Join-Path $Data 'private') -Recurse -Force -ErrorAction SilentlyContinue
}

function Invoke-TrialRemoval {
    # Same removal as Bliss-Uninstall.ps1 (-Task Uninstall), started by the trial itself
    $tj = Read-Json $TrialFile
    $end = ''; try { $end = ([datetime]$tj.Start).Date.AddDays((Get-CfgInt 'TrialDays' 30)).ToString('MMM d') } catch { }
    Log-Event 2707 Warning "Bliss walk-in trial on $env:COMPUTERNAME ended$(if ($end) { " $end" }) and was not converted. Bliss is removing itself now."
    Send-Push "Bliss trial removed: $(Get-WhoLabel)" "Trial ended$(if ($end) { " $end" }) without sign-up. Bliss uninstalled itself (same steps as Bliss-Uninstall). Good one to call for a re-offer." 'default' 'wastebasket'
    Invoke-Uninstall
}

# ================================================================ LEVEL SAFETY NET + REMOVAL REQUESTS (3.10.0)
# Level agent: Defender never touches it (Level's own guidance: exclude the executable, not the folder),
# a watchdog restarts it if it stops and reinstalls it if it disappears (Level's signed installer only,
# with the install key Brent's private loader left in a SYSTEM-only folder), plus a hidden one-click
# "Repair connection" for the client. Removal: trial = right away; paying client = a REQUEST that Brent
# checks against Stripe (BLISS-ENDED tag in Level finishes it), so nobody can be talked into removing it.
$RemovalFile   = Join-Path $Data 'removal-request.json'
$PlanEndedFlag = Join-Path $Data 'plan-ended.flag'
$LevelKeyFile  = Join-Path $Data 'private\level.key'
$LevelGroups   = @{ 1 = '77030'; 2 = '77031'; 3 = '77032' }   # Level: SWAT PC > Protect / Plus / Complete

function Get-LevelService { Get-Service -ErrorAction SilentlyContinue | Where-Object { $_.Name -like 'Level*' -or $_.DisplayName -like 'Level*' } | Select-Object -First 1 }
function Get-LevelExe {
    $s = Get-LevelService
    if ($s) {
        try { $p = (Get-CimInstance Win32_Service -Filter "Name='$($s.Name)'" -ErrorAction Stop).PathName; if ($p -match '^"?([^"]+?\.exe)') { return $Matches[1] } } catch { }
    }
    Join-Path $env:ProgramFiles 'Level\Level.exe'
}
function Set-LevelExclusion {
    if ((Cfg 'Trial' '0') -eq '1' -or -not (Get-LevelService)) { return 'No Level agent on this PC' }
    $exe = Get-LevelExe
    $have = @(); try { $have = @((Get-MpPreference -ErrorAction Stop).ExclusionPath) } catch { }
    if ($have -contains $exe) { return "Level agent already excluded from scans ($exe)" }
    Add-MpPreference -ExclusionPath $exe -ErrorAction Stop
    "Level agent excluded from Defender scans ($exe)"
}
function Install-LevelAgent([string]$why) {
    $key = ''; try { $key = (Get-Content $LevelKeyFile -Raw -ErrorAction Stop).Trim() } catch { }
    if ($key -notmatch '^[A-Za-z0-9]{12,64}$') { return 'FAIL: no Level install key on this PC' }
    $tier = [math]::Min(3, [math]::Max(1, (Get-CfgInt 'Tier' 1)))
    $msi = Join-Path $env:TEMP 'swatpc-level.msi'
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        (New-Object Net.WebClient).DownloadFile('https://downloads.level.io/level.msi', $msi)
    } catch { return "FAIL: could not download the Level installer - $($_.Exception.Message)" }
    $sig = Get-AuthenticodeSignature $msi
    if ($sig.Status -ne 'Valid' -or [string]$sig.SignerCertificate.Subject -notmatch 'LEVEL SOFTWARE') {
        Remove-Item $msi -Force -ErrorAction SilentlyContinue
        return "FAIL: Level installer signature not trusted ($($sig.Status) / $($sig.SignerCertificate.Subject)) - not installed"
    }
    $p = Start-Process msiexec.exe -Wait -PassThru -WindowStyle Hidden -ArgumentList "/i `"$msi`" LEVEL_API_KEY=$($key):$($LevelGroups[$tier]) /qn"
    Remove-Item $msi -Force -ErrorAction SilentlyContinue
    for ($i = 0; $i -lt 24; $i++) {
        Start-Sleep -Seconds 5
        $s = Get-LevelService
        if ($s -and $s.Status -eq 'Running') { try { [void](Set-LevelExclusion) } catch { }; return "Level agent reinstalled ($why)" }
    }
    "FAIL: Level installer finished (code $($p.ExitCode)) but the Level service is not running"
}
# ---------------------------------------------------------------- Modern Standby (3.11.7)
# Laptops with Modern Standby keep waking for a moment while "asleep", and the Level agent drops and restarts
# each time (Sandra-Brewer: 53 of 53 restarts in 3 days were during or right after standby). Fix: while PLUGGED IN
# the PC never goes to sleep (the screen still turns off). Battery settings are left exactly as they are.
# PluggedInNoSleep=0 in config turns this off. Uninstall puts the old plugged-in sleep time back.
function Test-ModernStandby { ((powercfg /a 2>$null) -join ' ') -match 'S0 Low Power Idle' }
function Get-AcSleepSeconds {
    $q = (powercfg /query SCHEME_CURRENT SUB_SLEEP STANDBYIDLE 2>$null) -join ' '
    if ($q -match 'Current AC Power Setting Index: (0x[0-9a-fA-F]+)') { [Convert]::ToInt32($Matches[1], 16) } else { -1 }
}
function Set-PluggedInNoSleep {
    if ((Cfg 'PluggedInNoSleep' '1') -ne '1') { return 'Off (turned off in settings)' }
    if (-not (Test-ModernStandby)) { return 'Not needed (this PC uses normal sleep)' }
    $cur = Get-AcSleepSeconds
    if ($cur -eq 0) { return 'Plugged in: never sleeps (screen still turns off); battery unchanged' }
    if (-not $State.StandbyAcOrig) { $State.StandbyAcOrig = [string]$cur; Save-Progress }
    Invoke-Quiet 'powercfg.exe' '/change standby-timeout-ac 0' 20
    Invoke-Quiet 'powercfg.exe' '/setactive SCHEME_CURRENT' 20
    if ((Get-AcSleepSeconds) -eq 0) { "Plugged in: set to never sleep (was $([int]($cur / 60)) min); screen still turns off; battery unchanged" }
    else { 'WARN: could not change the plugged-in sleep setting' }
}
function Restore-PluggedInSleep {
    $o = $State.StandbyAcOrig
    if (-not $o) { return 'Nothing to restore' }
    $min = [math]::Max(1, [int]([int]$o / 60))
    Invoke-Quiet 'powercfg.exe' "/change standby-timeout-ac $min" 20
    $State.StandbyAcOrig = ''; Save-Progress
    "Plugged-in sleep set back to $min min"
}
# Did the PC go into sleep / standby, or wake from it, in the last $min minutes?
function Test-RecentSleep([int]$min = 15) {
    $e = Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-Kernel-Power'; Id = 506, 507, 42, 107; StartTime = (Get-Date).AddMinutes(-$min) } -MaxEvents 1 -ErrorAction SilentlyContinue
    if ($e) { return $true }
    # still inside a standby that started earlier (last power event is 'entered standby')
    $last = Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-Kernel-Power'; Id = 506, 507 } -MaxEvents 1 -ErrorAction SilentlyContinue
    if ($last -and $last.Id -eq 506) { return $true }
    $p = Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-Power-Troubleshooter'; Id = 1; StartTime = (Get-Date).AddMinutes(-$min) } -MaxEvents 1 -ErrorAction SilentlyContinue
    [bool]$p
}
# Count restarts that followed sleep; one low-priority note per day if there were 5 or more the day before
function Add-LevelSleepRestart {
    $today = (Get-Date).ToString('yyyy-MM-dd')
    if ($State.LevelSleepDay -ne $today) {
        $prevDay = $State.LevelSleepDay; $prevN = 0; [void][int]::TryParse([string]$State.LevelSleepCount, [ref]$prevN)
        if ($prevDay -and $prevN -ge 5) {
            Send-Push "Level restarts after sleep: $(Get-WhoLabel)" "On $prevDay the Level agent restarted $prevN times right after this PC slept or woke. It came back each time. Worth a look if it keeps happening." 'low' 'zzz'
        }
        $State.LevelSleepDay = $today; $State.LevelSleepCount = '0'
    }
    $n = 0; [void][int]::TryParse([string]$State.LevelSleepCount, [ref]$n)
    $State.LevelSleepCount = [string]($n + 1); Save-Progress
    $n + 1
}

function Invoke-LevelWatch {
    if ((Cfg 'Trial' '0') -eq '1') { return 'Trial PC - no Level agent' }
    if ((Cfg 'ListSource' 'github') -ne 'level' -and -not (Test-Path $LevelKeyFile)) { return 'Not a Level-managed PC' }
    $s = Get-LevelService
    if ($s -and $s.Status -eq 'Running') { return (Invoke-LevelReach) }
    $state = if ($s) { 'stopped' } else { 'missing' }
    if ($s) {
        try { Start-Service $s.Name -ErrorAction Stop; Start-Sleep -Seconds 5; $s.Refresh() } catch { }
        if ($s.Status -eq 'Running') {
            if (Test-RecentSleep 15) {
                # restart right after sleep / standby: counted, not pushed one by one (daily note if 5+ in a day)
                $n = Add-LevelSleepRestart
                Log-Event 2724 Information "The Level agent stopped right after $env:COMPUTERNAME slept or woke - Bliss started it again ($n today)."
                return "Level agent stopped after sleep - started it again ($n today)"
            }
            Log-Event 2720 Warning "The Level agent was stopped on $env:COMPUTERNAME while awake - Bliss started it again."
            Send-Push "Level restarted (while awake): $(Get-WhoLabel)" 'The Level agent stopped while the PC was awake (not after sleep). Bliss started it again.' 'default' 'wrench'
            return 'Level agent was stopped while awake - started it again'
        }
    }
    if (-not (Test-Path $LevelKeyFile)) {
        $w = Get-StateTime 'LevelKeyWarnAt'
        if (-not $w -or ((Get-Date) - $w).TotalHours -ge 24) {
            $State.LevelKeyWarnAt = (Get-Date).ToString('s'); Save-Progress
            Log-Event 2721 Error "The Level agent is $state on $env:COMPUTERNAME and this PC has no Level install key, so Bliss cannot reinstall it."
            Send-Push "Level DOWN: $(Get-WhoLabel)" "The Level agent is $state and Bliss has no install key on this PC to reinstall it." 'high' 'rotating_light'
        }
        return "WARN: Level agent $state - no install key on this PC"
    }
    $last = Get-StateTime 'LevelReinstallAt'
    if ($last -and ((Get-Date) - $last).TotalHours -lt 6) { return "WARN: Level agent $state - reinstall already tried at $($last.ToString('t'))" }
    $State.LevelReinstallAt = (Get-Date).ToString('s'); Save-Progress
    $r = Install-LevelAgent $state
    if ($r -like 'FAIL*') {
        Log-Event 2721 Error "The Level agent is $state on $env:COMPUTERNAME and Bliss could not reinstall it: $r"
        Send-Push "Level DOWN: $(Get-WhoLabel)" "The Level agent is $state and Bliss could not reinstall it.`n$r" 'high' 'rotating_light'
        return "WARN: $r"
    }
    Log-Event 2722 Warning "The Level agent was $state on $env:COMPUTERNAME - Bliss reinstalled it."
    Send-Push "Level reinstalled: $(Get-WhoLabel)" "The Level agent was $state. Bliss reinstalled it." 'default' 'wrench'
    $r
}
function Invoke-RepairLevel {
    # started by the client from the hidden "Repair connection" (one click on the version number)
    if ((Cfg 'Trial' '0') -eq '1') { return 'Trial PC - no Level agent' }
    $s = Get-LevelService
    $r = ''
    if ($s) {
        try { Restart-Service $s.Name -Force -ErrorAction Stop; Start-Sleep -Seconds 8; $s.Refresh() } catch { }
        if ($s.Status -eq 'Running') { $r = 'Level agent restarted' }
    }
    if (-not $r) { $r = Install-LevelAgent 'Repair connection' }
    Log-Event 2723 Information "The client used Repair connection on $env:COMPUTERNAME. Result: $r"
    Send-Push "Repair connection used: $(Get-WhoLabel)" "The client clicked Repair connection.`nResult: $r" $(if ($r -like 'FAIL*') { 'high' } else { 'low' }) 'wrench'
    if ($r -like 'FAIL*') { "WARN: $r" } else { $r }
}
function Invoke-RemoveRequest {
    $who = Get-WhoLabel
    if ((Cfg 'Trial' '0') -eq '1' -and -not (Test-LevelAgent)) {
        Log-Event 2708 Warning "The client ended the Bliss walk-in trial early on $env:COMPUTERNAME. Bliss is removing itself now."
        Write-BillingLog 'trial ended early by the client'
        Send-Push "Trial removed early: $who" 'The client chose End trial and remove. Bliss uninstalled itself (same steps as Bliss-Uninstall). Good one to call.' 'default' 'wastebasket'
        Invoke-Uninstall
        $script:RemovedNow = $true
        return 'Trial ended by the client - Bliss removed'
    }
    $old = Read-Json $RemovalFile
    if ($old -and $old.RequestedAt) {
        try { if (((Get-Date) - [datetime][string]$old.RequestedAt).TotalHours -lt 24) { return "Removal already requested $([string]$old.RequestedAt)" } } catch { }
    }
    $user = ''; try { $user = (Get-CimInstance Win32_ComputerSystem -ErrorAction Stop).UserName } catch { }
    ([pscustomobject]@{ RequestedAt = (Get-Date).ToString('s'); User = [string]$user; Plan = (Get-CfgInt 'Tier' 1) }) | ConvertTo-Json | Set-Content $RemovalFile -Encoding UTF8
    Log-Event 2730 Warning "The client asked to remove SWAT PC Bliss on $env:COMPUTERNAME$(if ($user) { " (signed in: $user)" }). It is removed once the plan is canceled (Level tag BLISS-ENDED)."
    Write-BillingLog 'client requested removal'
    Send-Push "Removal requested: $who" "The client asked to remove Bliss.`nIf their plan is canceled in Stripe: tag the PC BLISS-ENDED in Level and it removes itself.`nIf they are still paying: give them a call - nothing is removed." 'high' 'warning'
    if (Test-Path $PlanEndedFlag) { $script:PlanRemoveNow = $true }
    'Removal request recorded'
}
function Invoke-CancelTalk {
    $last = Get-StateTime 'CancelTalkAt'
    if ($last -and ((Get-Date) - $last).TotalHours -lt 12) { return 'Already sent' }
    $State.CancelTalkAt = (Get-Date).ToString('s'); Save-Progress
    Log-Event 2731 Information "The client opened Remove Bliss on $env:COMPUTERNAME and chose Talk to us."
    Send-Push "Thinking about canceling: $(Get-WhoLabel)" 'The client opened Remove Bliss and chose Talk to us. Good time to give them a call.' 'high' 'telephone_receiver'
    'Sent'
}
function Invoke-PlanRemoval {
    $asked = Test-Path $RemovalFile
    $why = if ($asked) { 'the client asked to remove it and the plan is canceled (BLISS-ENDED)' } else { 'the plan ended (BLISS-ENDED) and the notice period is over' }
    Log-Event 2734 Warning "SWAT PC Bliss is removing itself from $env:COMPUTERNAME: $why."
    Send-Push "Bliss removed: $(Get-WhoLabel)" "Bliss uninstalled itself - $why. Delete the PC from Level when you're ready." 'default' 'wastebasket'
    Invoke-Uninstall
}

# ================================================================ UNINSTALL

function Invoke-Uninstall {
    Step 'Stop tray' { Stop-Tray; 'Stopped' }
    Step 'Remove billing notice, trial state + courtesy log' { Remove-BillingFiles; 'Removed' }
    Step 'Remove registry backups' {
        Remove-Item $RegBackupDir -Recurse -Force -ErrorAction SilentlyContinue
        $mk = Join-Path $Data 'regbackup-setby-bliss.txt'
        if (Test-Path $mk) { Remove-ItemProperty $RegCfgMgr -Name EnablePeriodicBackup -ErrorAction SilentlyContinue; Remove-Item $mk -Force }
        'Removed (Windows RegBack copies left in place)'
    }
    Step 'Remove program blocks' {
        $n = 0
        foreach ($r in $IfeoRoots) {
            if (-not (Test-Path $r)) { continue }
            foreach ($k in Get-ChildItem $r -ErrorAction SilentlyContinue) {
                $d = (Get-ItemProperty $k.PSPath -Name Debugger -ErrorAction SilentlyContinue).Debugger
                if ($d -like '*SWATPC-*') {
                    if ($k.ValueCount -le 1 -and $k.SubKeyCount -eq 0) { Remove-Item $k.PSPath -Force } else { Remove-ItemProperty $k.PSPath -Name Debugger }
                    $n++
                }
            }
        }
        "$n removed (Quick Assist can be reinstalled from the Microsoft Store)"
    }
    Step 'Remove browser policy' {
        foreach ($k in 'HKLM:\SOFTWARE\Policies\Google\Chrome', 'HKLM:\SOFTWARE\Policies\Microsoft\Edge', 'HKLM:\SOFTWARE\Policies\BraveSoftware\Brave') {
            Remove-ItemProperty $k -Name DefaultNotificationsSetting -ErrorAction SilentlyContinue
            Remove-Item "$k\NotificationsAllowedForUrls" -Recurse -Force -ErrorAction SilentlyContinue
        }
        Remove-ItemProperty 'HKLM:\SOFTWARE\Policies\Mozilla\Firefox\Permissions\Notifications' -Name BlockNewRequests -ErrorAction SilentlyContinue
        'Removed'
    }
    Step 'Remove branding' {
        Remove-Item 'HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender Security Center\Enterprise Customization' -Recurse -Force -ErrorAction SilentlyContinue
        $o = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\OEMInformation'
        $cur = Get-ItemProperty $o -ErrorAction SilentlyContinue
        if ($cur) {
            if ($cur.SupportPhone -and $cur.SupportPhone -eq (Cfg 'Phone'))   { Remove-ItemProperty $o -Name SupportPhone }
            if ($cur.SupportHours -and $cur.SupportHours -eq (Cfg 'Hours'))   { Remove-ItemProperty $o -Name SupportHours }
            if ($cur.SupportURL   -and $cur.SupportURL   -eq (Cfg 'Website')) { Remove-ItemProperty $o -Name SupportURL }
            if ($cur.Manufacturer -and $cur.Manufacturer -eq (Cfg 'CompanyName' 'SWAT PC')) { Remove-ItemProperty $o -Name Manufacturer }
        }
        'Removed'
    }
    Step 'Allow encryption again' { Remove-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\BitLocker' -Name PreventDeviceEncryption -ErrorAction SilentlyContinue; 'Done' }
    Step 'Remove version registration' {
        Remove-Item 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\SWATPC-Bliss' -Recurse -Force -ErrorAction SilentlyContinue
        Remove-Item 'HKLM:\SOFTWARE\SWATPC' -Recurse -Force -ErrorAction SilentlyContinue
        'Removed'
    }
    Step 'Restore Defender summaries' {
        Remove-ItemProperty 'HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender Security Center\Notifications' -Name DisableEnhancedNotifications -ErrorAction SilentlyContinue
        Remove-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows Defender Security Center\Notifications' -Name DisableEnhancedNotifications -ErrorAction SilentlyContinue
        Remove-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows Defender Security Center\Virus and threat protection' -Name SummaryNotificationDisabled, NoActionNotificationDisabled -ErrorAction SilentlyContinue
        'Restored'
    }
    Step 'Restore Quick Assist' {
        if (Get-AppxPackage -AllUsers -Name '*QuickAssist*' -ErrorAction SilentlyContinue) { return 'Already installed' }
        $wg = @(Get-ChildItem "$env:ProgramFiles\WindowsApps\Microsoft.DesktopAppInstaller_*_x64__8wekyb3d8bbwe\winget.exe" -ErrorAction SilentlyContinue | Sort-Object FullName -Descending | Select-Object -First 1)
        if (-not $wg.Count) { return 'WARN: could not reinstall automatically - install "Quick Assist" from the Microsoft Store if the client wants it' }
        $p = Start-Process $wg[0].FullName -ArgumentList 'install --id 9P7BP5VNWKX5 --source msstore --accept-package-agreements --accept-source-agreements --silent' -WindowStyle Hidden -Wait -PassThru
        if ($p.ExitCode -eq 0) { 'Reinstalled from the Microsoft Store' } else { "WARN: Store reinstall didn't finish (code $($p.ExitCode)) - install Quick Assist from the Microsoft Store if needed" }
    }
    Step 'Remote tool review reset' { Remove-Item $ReviewFile, $ReviewAnswers -Force -ErrorAction SilentlyContinue; 'Cleared (asked again if reinstalled)' }
    Step 'Internet filter off' { Reset-AdapterDns; Remove-Item $DnsGuardFile -Force -ErrorAction SilentlyContinue; 'DNS set back to automatic' }
    Step 'Remove pause + Level fix state' { Remove-Item $PauseFile, $ReachFile, $ControlFile, $PauseAlertFile -Force -ErrorAction SilentlyContinue; 'Removed' }
    Step 'Restore Windows Security icon' { Show-SecurityTrayIcon }
    Step 'Remove Edge nag settings' {
        Remove-ItemProperty 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' -Name @($QuietEdgeValues | ForEach-Object { $_[0] }) -ErrorAction SilentlyContinue
        'Removed (Windows ad/tip settings stay off; users can turn them back on in Settings)'
    }
    Step 'Remove web protection' {
        [void](Remove-HostsSection)
        Remove-ItemProperty 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' -Name SmartScreenEnabled, SmartScreenPuaEnabled -ErrorAction SilentlyContinue
        foreach ($k in 'HKLM:\SOFTWARE\Policies\Google\Chrome', 'HKLM:\SOFTWARE\Policies\BraveSoftware\Brave') { Remove-ItemProperty $k -Name SafeBrowsingProtectionLevel -ErrorAction SilentlyContinue }
        Remove-ItemProperty 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System' -Name EnableSmartScreen, ShellSmartScreenLevel -ErrorAction SilentlyContinue
        'Removed'
    }
    Step 'Restore plugged-in sleep' { Restore-PluggedInSleep }
    Step 'Cancel pending memory test' {
        $bm = (& bcdedit.exe /enum '{bootmgr}' 2>&1) -join "`n"
        $md = (& bcdedit.exe /enum '{memdiag}' 2>&1) -join "`n"
        $mdId = $(if ($md -match 'identifier\s+(\{[^}]+\})') { $Matches[1] } else { '' })
        if ($bm -match 'bootsequence\s+(\{[^}]+\})' -and ($Matches[1] -eq '{memdiag}' -or ($mdId -and $Matches[1] -eq $mdId))) {
            & bcdedit.exe /deletevalue '{bootmgr}' bootsequence | Out-Null; 'Pending memory test boot cancelled'
        } else { 'None pending' }
    }
    Step 'Remove startup + schedule' {
        Remove-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run' -Name 'SWATPC Tray' -ErrorAction SilentlyContinue
        foreach ($tn in 'SWAT PC Bliss', 'SWATPC Tray Launch', 'SWATPC Tray Logon', 'SWAT PC Bliss Net Check', 'SWAT PC Bliss Net Fix') { Unregister-ScheduledTask -TaskName $tn -Confirm:$false -ErrorAction SilentlyContinue }
        Get-ScheduledTask -TaskName 'SWAT PC Bliss*' -ErrorAction SilentlyContinue | Unregister-ScheduledTask -Confirm:$false -ErrorAction SilentlyContinue
        'Removed'
    }
    Step 'Remove program files' {
        Start-Process cmd.exe -ArgumentList "/c timeout /t 5 /nobreak >nul & rmdir /s /q `"$Dir`"" -WindowStyle Hidden
        "Deleting $Dir (logs and reports kept in $Data)"
    }
}

# ---------------------------------------------------------------- 3.11.9: off switch (pause) + control file
# Pause = Bliss stops making changes on this PC. Level, LogMeIn and the Level watch are never touched.
#   Local pause:  pause.json, written by the "Bliss - Pause" Level script (-Task Pause) or by the Level connection fix (step 7).
#   Remote pause: control.txt on GitHub (ControlUrl), read every 30 min by the Level watch, even when Level can't reach the PC.
#                 It can only pause Bliss or limit the automatic fixes - it can't run anything.
$PauseFile   = Join-Path $Data 'pause.json'
$ControlFile = Join-Path $Data 'control.txt'
$ReachFile   = Join-Path $Data 'level-reach.json'

function Read-Control {
    $c = @{ Pause = 'none'; Versions = @(); Autofix = 'all'; Ok = $false }
    if (-not (Test-Path $ControlFile)) { return $c }
    $text = ''; try { $text = [IO.File]::ReadAllText($ControlFile) } catch { return $c }
    if ($text -notmatch '(?m)^# Bliss control') { return $c }
    $c.Ok = $true
    foreach ($raw in ($text -split "`r?`n")) {
        $l = ($raw -replace '#.*$', '').Trim().ToLower()
        if ($l -match '^pause\s*=\s*(none|dns|all)$') { $c.Pause = $Matches[1] }
        elseif ($l -match '^versions\s*=\s*([0-9., ]*)$') { $c.Versions = @(Split-List $Matches[1]) }
        elseif ($l -match '^autofix\s*=\s*(all|light|off)$') { $c.Autofix = $Matches[1] }
    }
    $c
}
function Get-RemotePause {
    $c = Read-Control
    if ($c.Pause -eq 'none') { return '' }
    if ($c.Versions.Count -and ($c.Versions -notcontains (Cfg 'Version' ''))) { return '' }
    $c.Pause
}
function Get-PauseState {
    $loc = Read-Json $PauseFile
    $ls = if ($loc -and ([string]$loc.Scope) -in 'all', 'dns') { [string]$loc.Scope } else { '' }
    if ($ls -and $loc.Until) { $u = $null; try { $u = [datetime][string]$loc.Until } catch { }; if ($u -and (Get-Date) -gt $u) { $ls = '' } }   # client pause ran out
    $rs = Get-RemotePause
    $scope = if ($ls -eq 'all' -or $rs -eq 'all') { 'all' } elseif ($ls -or $rs) { 'dns' } else { '' }
    $by = @()
    if ($ls) { $by += "$(switch ([string]$loc.Source) { 'auto' { 'Level connection fix' } 'client' { 'the client (pause button)' } default { 'Level script' } }) ($ls) since $([string]$loc.At)$(if ($loc.Until) { " until $([string]$loc.Until)" })" }
    if ($rs) { $by += "control file ($rs)" }
    [pscustomobject]@{ Scope = $scope; Local = $ls; Remote = $rs; Label = ($by -join ' + '); Source = $(if ($loc) { [string]$loc.Source } else { '' }) }
}
# Undo what Bliss changes that can get in the way. Safe to repeat (every paused run re-checks it).
function Invoke-PauseApply([string]$scope) {
    $did = New-Object System.Collections.Generic.List[string]
    $g = Read-DnsGuard
    $ours = $false
    foreach ($m in 'malware', 'family') { $sv = Get-DnsServers $m; if ($sv -and @(Get-DnsAdapters | Where-Object { Test-IsOurDns $_ $sv }).Count) { $ours = $true } }
    if ($ours -or $g.Applied) { Reset-AdapterDns; [void](Invoke-Quiet 'ipconfig.exe' '/flushdns' 15); $g.Applied = ''; Save-DnsGuard $g; $did.Add('internet filter off (DNS automatic)') }
    else { $did.Add('internet filter already off') }
    if ($scope -eq 'all') {
        if (Remove-HostsSection) { $did.Add('scam-site blocks removed') }
        $n = 0
        foreach ($r in $IfeoRoots) {
            if (-not (Test-Path $r)) { continue }
            foreach ($k in Get-ChildItem $r -ErrorAction SilentlyContinue) {
                $d = (Get-ItemProperty $k.PSPath -Name Debugger -ErrorAction SilentlyContinue).Debugger
                if ($d -like '*SWATPC-*') {
                    if ($k.ValueCount -le 1 -and $k.SubKeyCount -eq 0) { Remove-Item $k.PSPath -Force } else { Remove-ItemProperty $k.PSPath -Name Debugger }
                    $n++
                }
            }
        }
        if ($n) { $did.Add("$n program blocks lifted") }
        $nb = $false
        foreach ($k in 'HKLM:\SOFTWARE\Policies\Google\Chrome', 'HKLM:\SOFTWARE\Policies\Microsoft\Edge', 'HKLM:\SOFTWARE\Policies\BraveSoftware\Brave') {
            if ($null -ne (Get-ItemProperty $k -Name DefaultNotificationsSetting -ErrorAction SilentlyContinue).DefaultNotificationsSetting) { Remove-ItemProperty $k -Name DefaultNotificationsSetting -ErrorAction SilentlyContinue; $nb = $true }
        }
        if ($nb) { $did.Add('browser notification block lifted') }
    }
    $did -join ', '
}
function Invoke-Pause([string]$scope) {
    ([pscustomobject]@{ Scope = $scope; Source = 'level'; At = (Get-Date).ToString('s') }) | ConvertTo-Json | Set-Content $PauseFile -Encoding UTF8
    $r = Invoke-PauseApply $scope
    Log-Event 2742 Warning "Bliss paused ($scope) on $env:COMPUTERNAME by a Level script: $r"
    Send-Push "Bliss paused: $(Get-WhoLabel)" "Paused ($scope) by the Level script: $r.`nLevel and LogMeIn are untouched. Run 'Bliss - Resume' to turn it back on." 'low' 'pause_button'
    "Paused ($scope): $r. Level and LogMeIn untouched."
}
function Invoke-Resume {
    $had = Test-Path $PauseFile
    Remove-Item $PauseFile -Force -ErrorAction SilentlyContinue
    $g = Read-DnsGuard; $g.ReachHoldUntil = ''; $g.HoldUntil = ''; Save-DnsGuard $g
    $pz = Get-PauseState
    if ($pz.Scope) { return "WARN: this PC's own pause is cleared, but control.txt still pauses it ($($pz.Remote)) - set pause=none on GitHub" }
    Log-Event 2743 Information "Bliss resumed on $env:COMPUTERNAME by a Level script."
    "Resumed$(if (-not $had) { ' (it was not paused)' }) - protection is being put back now"
}
$PauseAlertFile = Join-Path $Data 'pause-alert.txt'
function Invoke-ClientPause {
    $pz = Get-PauseState
    if ($pz.Scope -eq 'all') { return "Already paused ($($pz.Label))" }
    $h = Get-CfgInt 'ClientPauseHours' 24; if ($h -lt 1) { $h = 24 }
    $until = (Get-Date).AddHours($h)
    $user = ''; try { $user = (Get-CimInstance Win32_ComputerSystem -ErrorAction Stop).UserName } catch { }
    # keep a pause SWAT PC already set (e.g. filter-only from Level) so it comes back when the client's pause ends
    $prev = Read-Json $PauseFile; $prevJson = ''
    if ($prev -and [string]$prev.Source -ne 'client') { $prevJson = ($prev | ConvertTo-Json -Compress) }
    ([pscustomobject]@{ Scope = 'all'; Source = 'client'; At = (Get-Date).ToString('s'); Until = $until.ToString('s'); User = [string]$user; Prev = $prevJson }) | ConvertTo-Json | Set-Content $PauseFile -Encoding UTF8
    $r = Invoke-PauseApply 'all'
    $msg = "The client pressed the hidden Pause button at $((Get-Date).ToString('h:mm tt MMM d'))$(if ($user) { " (signed in: $user)" }).`n$r.`nBliss turns itself back on at $($until.ToString('h:mm tt MMM d')), or run 'Bliss - Resume' in Level sooner."
    Log-Event 2744 Warning "The client paused Bliss on $env:COMPUTERNAME until $($until.ToString('g')): $r"
    # no internet is often WHY they pressed it: the alert waits and goes out from the Level watch once the PC is online
    if (Test-Online) { Send-Push "Client paused Bliss: $(Get-WhoLabel)" $msg 'default' 'pause_button' }
    else { Set-Content -Path $PauseAlertFile -Value $msg -Encoding UTF8 }
    "Paused by the client until $($until.ToString('g')): $r"
}
function Restore-PrevPause($loc) {
    # end the client's pause; put back the pause SWAT PC had set before it, if any
    if ($loc -and $loc.Prev) { try { ([string]$loc.Prev | ConvertFrom-Json) | ConvertTo-Json | Set-Content $PauseFile -Encoding UTF8; return } catch { } }
    Remove-Item $PauseFile -Force -ErrorAction SilentlyContinue
}
function Invoke-ClientResume {
    $loc = Read-Json $PauseFile
    if (-not $loc) { return 'Not paused' }
    if ([string]$loc.Source -ne 'client') { return "WARN: paused by $(Cfg 'CompanyName' 'SWAT PC') - the client's play button can't change that" }
    Restore-PrevPause $loc; Remove-Item $PauseAlertFile -Force -ErrorAction SilentlyContinue
    Log-Event 2746 Information "The client turned Bliss back on (play button) on $env:COMPUTERNAME."
    Send-Push "Client turned Bliss back on: $(Get-WhoLabel)" 'The client pressed the hidden Play button. Protection is being put back now.' 'low' 'arrow_forward'
    'Turned back on by the client - protection is being put back now'
}
function Sync-ClientPause {
    # alert that waited for the internet + the client's pause running out
    if ((Test-Path $PauseAlertFile) -and (Test-Online)) {
        $t = ''; try { $t = Get-Content $PauseAlertFile -Raw } catch { }
        Remove-Item $PauseAlertFile -Force -ErrorAction SilentlyContinue
        if ($t) { Send-Push "Client paused Bliss: $(Get-WhoLabel)" "$($t.Trim())`n(Sent once the PC was back online.)" 'default' 'pause_button' }
    }
    $loc = Read-Json $PauseFile
    if ($loc -and [string]$loc.Source -eq 'client' -and $loc.Until) {
        $u = $null; try { $u = [datetime][string]$loc.Until } catch { }
        if ($u -and (Get-Date) -gt $u) {
            Restore-PrevPause $loc
            Log-Event 2745 Information "The client's pause on $env:COMPUTERNAME ran out - Bliss is turning its protection back on."
            Send-Push "Bliss back on (pause ran out): $(Get-WhoLabel)" "The client's pause ran out at $($u.ToString('h:mm tt MMM d')). Protection is being put back now." 'low' 'arrow_forward'
            if (-not (Get-PauseState).Scope) { Start-ScheduledTask -TaskName 'SWAT PC Bliss' -ErrorAction SilentlyContinue }
            return 'client pause ran out - protection going back on'
        }
    }
    ''
}
function Sync-Control {
    $cp = ''; try { $cp = Sync-ClientPause } catch { }
    $url = Cfg 'ControlUrl' ''
    if (-not $url) { return "No control file set$(if ($cp) { "; $cp" })" }
    $before = Get-RemotePause
    $got = ''
    $last = Get-StateTime 'ControlCheckedAt'
    if (-not $last -or ((Get-Date) - $last).TotalMinutes -ge 30) {
        $State.ControlCheckedAt = (Get-Date).ToString('s'); Save-Progress
        try {
            [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
            $t = (Invoke-WebRequest -Uri $url -UseBasicParsing -TimeoutSec 20).Content
            if ($t -is [byte[]]) { $t = [Text.Encoding]::UTF8.GetString($t) }
            if ($t -match '(?m)^# Bliss control' -and $t.Length -lt 20000) { [IO.File]::WriteAllText($ControlFile, $t); $got = 'control file checked' }
            else { $got = 'WARN: control file looks wrong - kept the last copy' }
        } catch { $got = "control file not reachable ($($_.Exception.Message)) - kept the last copy" }
    }
    $after = Get-RemotePause
    if ($after -ne $before) {
        if ($after) {
            $r = Invoke-PauseApply $after
            Log-Event 2740 Warning "Bliss paused ($after) on $env:COMPUTERNAME by control.txt: $r"
            Send-Push "Bliss paused (control file): $(Get-WhoLabel)" "control.txt paused Bliss ($after) on this PC: $r.`nLevel and LogMeIn are untouched." 'low' 'pause_button'
        } elseif (-not (Get-PauseState).Scope) {
            Log-Event 2741 Information "control.txt no longer pauses $env:COMPUTERNAME - Bliss is putting its protection back."
            Start-ScheduledTask -TaskName 'SWAT PC Bliss' -ErrorAction SilentlyContinue
        }
    }
    $pz = Get-PauseState
    "$(if ($cp) { "$cp; " })$(if ($got) { "$got; " })$(if ($pz.Scope) { "PAUSED: $($pz.Label)" } else { 'not paused' })"
}

# ---------------------------------------------------------------- 3.11.9: Level connection fix
# The watchdog above only notices a STOPPED Level agent. This notices a running agent that can't talk to Level.
# Connected = the Level agent holds an open connection to the internet (checked on a live PC: it keeps 2 open on port 443).
# Only time with the PC awake AND online counts (time off, asleep or without internet is not counted).
# After ReachLightMin minutes: one light fix per 10-minute check, re-testing in between. After ReachHeavyMin: reinstall
# Level, then pause all of Bliss - but only if this PC CAN reach Level's servers (so not for a Level outage or a router block).
# control.txt: autofix=light stops before the bigger fixes; autofix=off stops all of them.
$ReachSteps = @('',
    'Cleared the DNS cache',
    'Turned the internet filter off for 7 days (DNS automatic)',
    'Cleared proxy settings and Level entries in the hosts file',
    'Turned off firewall rules blocking Level',
    'Restarted the Level agent',
    'Reinstalled the Level agent',
    'Paused all of Bliss')
function Get-LevelLinkCount {
    $s = Get-LevelService
    if (-not $s) { return -1 }
    $procId = 0
    try { $procId = [int](Get-CimInstance Win32_Service -Filter "Name='$($s.Name)'" -OperationTimeoutSec 15 -ErrorAction Stop).ProcessId } catch { }
    if (-not $procId) { return -1 }
    @(Get-NetTCPConnection -OwningProcess $procId -State Established -ErrorAction SilentlyContinue | Where-Object { $_.RemotePort -in 443, 80 }).Count
}
function Test-TcpHost([string]$h, [int]$port = 443, [int]$ms = 5000) {
    $t = $null
    try { $t = New-Object Net.Sockets.TcpClient; $ar = $t.BeginConnect($h, $port, $null, $null); return ($ar.AsyncWaitHandle.WaitOne($ms) -and $t.Connected) }
    catch { return $false }
    finally { if ($t) { $t.Close() } }
}
function Invoke-ReachStep([int]$n) {
    switch ($n) {
        1 { [void](Invoke-Quiet 'ipconfig.exe' '/flushdns' 15); 'done' }
        2 {
            $g = Read-DnsGuard; $g.ReachHoldUntil = (Get-Date).AddDays(7).ToString('s'); $g.Applied = ''; Save-DnsGuard $g
            Reset-AdapterDns; [void](Invoke-Quiet 'ipconfig.exe' '/flushdns' 15); 'done'
        }
        3 {
            foreach ($sid in @([Microsoft.Win32.Registry]::Users.GetSubKeyNames() | Where-Object { $_ -match '^S-1-5-21-[\d-]+$' })) {
                $k = $null
                try {
                    $k = [Microsoft.Win32.Registry]::Users.OpenSubKey("$sid\Software\Microsoft\Windows\CurrentVersion\Internet Settings", $true)
                    if ($k) { $k.SetValue('ProxyEnable', 0, [Microsoft.Win32.RegistryValueKind]::DWord); $k.DeleteValue('AutoConfigURL', $false) }
                } catch { } finally { if ($k) { $k.Close() } }
            }
            [void](Invoke-Quiet 'netsh.exe' 'winhttp reset proxy' 15)
            # hosts lines (outside Bliss's own section) that send Level's addresses somewhere else
            $rm = 0
            if (Test-Path $HostsFile) {
                $cur = @(Get-Content $HostsFile -ErrorAction SilentlyContinue); $keep = New-Object System.Collections.Generic.List[string]; $in = $false
                foreach ($l in $cur) {
                    if ($l -eq $HostsBegin) { $in = $true } elseif ($l -eq $HostsEnd) { $in = $false }
                    if (-not $in -and $l -notmatch '^\s*#' -and $l -match '(?i)(^|\s)(\S*\.)?(level\.io|ably\.io|ably\.net|wasabisys\.com|twilio\.com)(\s|$)') { $rm++; continue }
                    $keep.Add($l)
                }
                if ($rm) {
                    $attr = (Get-Item $HostsFile -ErrorAction SilentlyContinue).Attributes
                    if ($attr -band [IO.FileAttributes]::ReadOnly) { Set-ItemProperty $HostsFile -Name IsReadOnly -Value $false }
                    Set-Content -Path $HostsFile -Value $keep -Encoding ASCII; [void](Invoke-Quiet 'ipconfig.exe' '/flushdns' 15)
                }
            }
            "proxy cleared; $rm hosts line(s) for Level removed"
        }
        4 {
            $hit = @()
            foreach ($r in @(Get-NetFirewallRule -Direction Outbound -Action Block -Enabled True -ErrorAction SilentlyContinue)) {
                $app = [string](($r | Get-NetFirewallApplicationFilter -ErrorAction SilentlyContinue).Program)
                if ($app -match '(?i)\\level\\|\\level\.exe$') { Disable-NetFirewallRule -Name $r.Name -ErrorAction SilentlyContinue; $hit += $r.DisplayName }
            }
            "$($hit.Count) rule(s) turned off$(if ($hit.Count) { ': ' + ($hit -join ', ') })"
        }
        5 { $s = Get-LevelService; Restart-Service $s.Name -Force -ErrorAction Stop; Start-Sleep -Seconds 10; 'restarted' }
        6 { $State.LevelReinstallAt = (Get-Date).ToString('s'); Save-Progress; Install-LevelAgent 'running but could not connect' }
        7 {
            ([pscustomobject]@{ Scope = 'all'; Source = 'auto'; At = (Get-Date).ToString('s') }) | ConvertTo-Json | Set-Content $PauseFile -Encoding UTF8
            Invoke-PauseApply 'all'
        }
    }
}
function Invoke-LevelReach {
    $st = Read-Json $ReachFile
    if (-not $st) { $st = New-Object PSObject }
    foreach ($k in 'Minutes', 'LastAt', 'Step', 'StartedAt', 'GaveUpAt', 'PathWarnAt') { if (-not ($st.PSObject.Properties.Name -contains $k)) { $st | Add-Member -NotePropertyName $k -NotePropertyValue '' } }
    $now = Get-Date
    $gap = 10.0
    if ($st.LastAt) { try { $gap = [math]::Min(15, [math]::Max(0, ($now - [datetime]$st.LastAt).TotalMinutes)) } catch { } }
    $st.LastAt = $now.ToString('s')
    $step = 0; [void][int]::TryParse([string]$st.Step, [ref]$step)
    $links = Get-LevelLinkCount
    if ($links -gt 0) {
        if ($step -gt 0) {
            $what = $ReachSteps[$step]
            Log-Event 2751 Information "Level is connected again on $env:COMPUTERNAME after Bliss's fix step $step ($what)."
            $extra = ''
            if ($step -ge 2) { $extra += "`nThe internet filter stays off on this PC for 7 days (run 'Bliss - Resume' to turn it back on sooner)." }
            if ($step -ge 7) { $extra += "`nBliss is PAUSED on this PC - run 'Bliss - Resume' once you've had a look." }
            Send-Push "Level connected again: $(Get-WhoLabel)" "Level couldn't connect for about $([int][double]$st.Minutes) min while the internet worked. It came back after step $step of 7: $what.$extra" 'default' 'white_check_mark'
        }
        $st.Minutes = 0; $st.Step = 0; $st.StartedAt = ''; $st.GaveUpAt = ''; $st.PathWarnAt = ''
        $st | ConvertTo-Json | Set-Content $ReachFile -Encoding UTF8
        return "Level agent running and connected ($links connection$(if ($links -ne 1) { 's' }))"
    }
    if (-not (Test-Online)) { $st | ConvertTo-Json | Set-Content $ReachFile -Encoding UTF8; return 'Level agent running; no internet right now (not counted)' }
    if (Test-RecentSleep 15) { $st | ConvertTo-Json | Set-Content $ReachFile -Encoding UTF8; return 'Level agent running; PC just slept or woke (not counted)' }
    $min = 0.0; [void][double]::TryParse([string]$st.Minutes, [ref]$min); $min += $gap
    $st.Minutes = [math]::Round($min, 1)
    if (-not $st.StartedAt) { $st.StartedAt = $now.ToString('s') }
    $light = Get-CfgInt 'ReachLightMin' 120; $heavy = Get-CfgInt 'ReachHeavyMin' 360
    $out = ''
    $c = Read-Control
    $maxStep = if ($c.Autofix -eq 'light') { 5 } else { 7 }
    $next = $step + 1
    if ($min -lt $light) { $out = "Level agent running but not connected for $([int]$min) min (internet OK) - fixes start at $light min" }
    elseif ($c.Autofix -eq 'off') { $out = "WARN: Level not connected for $([int]$min) min - automatic fixes are off (control.txt)" }
    elseif ($next -gt $maxStep) {
        if (-not $st.GaveUpAt) {
            $st.GaveUpAt = $now.ToString('s')
            Log-Event 2752 Error "Level still can't connect on $env:COMPUTERNAME after all of Bliss's fixes ($([int]$min) min with the internet working)."
            Send-Push "Level STILL DOWN: $(Get-WhoLabel)" "The internet works but Level hasn't connected for $([int]$min) min. Bliss tried all $maxStep fixes. Needs a call or the bench." 'high' 'rotating_light'
        }
        $out = "WARN: Level not connected for $([int]$min) min - all fixes tried"
    }
    elseif ($next -ge 6 -and $min -lt $heavy) { $out = "WARN: Level not connected for $([int]$min) min - light fixes done; bigger fixes start at $heavy min" }
    elseif ($next -ge 6 -and -not ((Test-TcpHost 'agents.level.io') -and (Test-TcpHost 'online.level.io'))) {
        if (-not $st.PathWarnAt) {
            $st.PathWarnAt = $now.ToString('s')
            Log-Event 2753 Warning "Level's servers can't be reached from $env:COMPUTERNAME even after the light fixes - not reinstalling Level or pausing Bliss (router/ISP block or a Level outage)."
            Send-Push "Level servers unreachable: $(Get-WhoLabel)" "The internet works, but this PC can't reach Level's servers even after the DNS, proxy and firewall fixes. Likely their router/ISP or a Level outage, so Bliss won't reinstall Level or pause itself for this." 'default' 'warning'
        }
        $out = "WARN: Level not connected for $([int]$min) min - Level's servers unreachable from this network; waiting"
    }
    else {
        if ($next -eq 6) { $lr = Get-StateTime 'LevelReinstallAt'; if ($lr -and ($now - $lr).TotalHours -lt 6) { $next = 7 } }   # Level was reinstalled in the last 6 hours already
        if ($next -eq 7 -and (Get-PauseState).Scope -eq 'all') { $st.Step = 7; $out = 'WARN: Level not connected - Bliss is already paused' }
        else {
            $r = ''
            try { $r = Invoke-ReachStep $next } catch { $r = "FAIL: $($_.Exception.Message)" }
            $st.Step = $next
            $what = $ReachSteps[$next]
            Log-Event 2750 Warning "Level not connected on $env:COMPUTERNAME for $([int]$min) min with the internet working - Bliss fix step $next of 7: $what ($r)."
            if ($next -eq 1) { Send-Push "Level can't connect: $(Get-WhoLabel)" "The internet works but Level hasn't connected for $([int]$min) min. Bliss is trying fixes one at a time, 10 minutes apart. Step 1: $what." 'default' 'wrench' }
            elseif ($next -ge 6) { Send-Push "Level fix step $($next): $(Get-WhoLabel)" "Level still not connected after the light fixes ($([int]$min) min). $what. Result: $r" 'high' 'wrench' }
            $out = "WARN: Level not connected for $([int]$min) min - fix step $next of $($maxStep): $what ($r)"
        }
    }
    $st | ConvertTo-Json | Set-Content $ReachFile -Encoding UTF8
    $out
}

# ================================================================ TASK GROUPS

function Run-Setup {
    Step 'Branding' { Set-Branding }
    Step 'Browser pop-up blocking' { Set-BrowserPolicy }
    Step 'Safe browsing locked on' { Set-SafeBrowsing }
    Step 'Quiet Defender summaries' { Set-QuietDefender }
    Step 'Quiet Windows (ads + nags off)' { Set-QuietWindows }
    Step 'Windows Security icon hidden' { Hide-SecurityTrayIcon }
    Step 'Microsoft Defender app removed' { Remove-DefenderApp }
    Step 'Defender settings' { Set-DefenderConfig }
    Step 'Encryption off' { Set-NoEncryption }
    Step 'Block list update' { Update-BlockList }
    Step 'Website protection' { Update-WebProtection }
    Step 'Internet filter' { Invoke-DnsGuard }
    Step 'Remote tool review' { (Invoke-AppReview).Text }
    Step 'Activity logs' { Limit-EventLogs }
    Step 'Support numbers update' { Update-Contacts }
    Step 'Support numbers page' { Write-ContactsPage; 'Real Support Numbers page saved' }
    Step 'Common fixes update' { Update-HelpGuide }
    Step 'Common fixes page' { Write-HelpPage }
    Step 'Scam + junk program blocks' { Set-AppBlocks }
    Step 'Restore points enabled' { Enable-RestorePoints }
    Step 'Level agent protected' { Set-LevelExclusion }
    Step 'Plugged-in sleep (Modern Standby)' { Set-PluggedInNoSleep }
    Step 'Version registered' { Register-BlissApp }
    Step 'Billing notice / trial' { Update-BillingState }
    Step 'Tray icon' { Start-Tray }
    Step 'Tray status file' { Write-StatusFile }
}
# ---------------------------------------------------------------- memory health (3.10.1)
# Bad RAM usually shows up as weeks of random crashes before it corrupts the registry or files.
# Every day Bliss reads the Windows event logs (read-only, a few seconds) and scores the warning signs.
# When the score reaches $MemScoreLimit, Bliss tells Brent and schedules the built-in Windows Memory
# Diagnostic for the next 2:30 AM restart (never during the day). After that restart it reads the
# result Windows logs (event 1201 = passed, 1202 = failed) and reports it.
$MemScoreLimit = 3
# Stop codes bad RAM typically causes. Strong signs count 2 points each, softer ones 1 point each.
$MemStrongStops = @{ '0000001A' = 'MEMORY_MANAGEMENT'; '0000004E' = 'PFN_LIST_CORRUPT'; '00000019' = 'BAD_POOL_HEADER';
                     '0000012B' = 'FAULTY_HARDWARE_CORRUPTED_PAGE'; '00000050' = 'PAGE_FAULT_IN_NONPAGED_AREA' }
$MemSoftStops   = @{ '0000000A' = 'IRQL_NOT_LESS_OR_EQUAL'; '000000D1' = 'DRIVER_IRQL_NOT_LESS_OR_EQUAL'; '0000001E' = 'KMODE_EXCEPTION_NOT_HANDLED';
                     '0000003B' = 'SYSTEM_SERVICE_EXCEPTION'; '0000007E' = 'SYSTEM_THREAD_EXCEPTION_NOT_HANDLED'; '000000C2' = 'BAD_POOL_CALLER' }

function Get-EventsSafe([hashtable]$Filter, [int]$Max = 200) {
    try { @(Get-WinEvent -FilterHashtable $Filter -MaxEvents $Max -ErrorAction Stop) } catch { @() }
}
function Test-MemDiagAvailable {
    $o = (& bcdedit.exe /enum '{memdiag}' 2>&1) -join "`n"
    [bool]($LASTEXITCODE -eq 0 -and $o -match 'memtest\.efi|memtest\.exe')
}
function Get-NextMemTestTime {
    $t = (Get-Date).Date.AddHours(2).AddMinutes(30)
    if ($t -le (Get-Date).AddMinutes(10)) { $t = $t.AddDays(1) }
    $t
}
function Register-MemTest {
    $at = Get-NextMemTestTime
    $act = New-ScheduledTaskAction -Execute "$env:windir\System32\WindowsPowerShell\v1.0\powershell.exe" `
             -Argument "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$Dir\Bliss.ps1`" -Task MemTest"
    $trg = New-ScheduledTaskTrigger -Once -At $at
    # no StartWhenAvailable / WakeToRun: if the PC is asleep or off at 2:30 it is NOT run later in the day;
    # the daily check simply books the next night.
    $set = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries `
             -ExecutionTimeLimit (New-TimeSpan -Minutes 10) -MultipleInstances IgnoreNew
    $pri = New-ScheduledTaskPrincipal -UserId 'SYSTEM' -LogonType ServiceAccount -RunLevel Highest
    Register-ScheduledTask -TaskName 'SWAT PC Bliss Memory Test' -Action $act -Trigger $trg -Settings $set -Principal $pri -Force | Out-Null
    $at
}

function Test-MemoryHealth {
    $now = Get-Date
    $label = $(if (Cfg 'ClientName' '') { "$(Cfg 'ClientName' '') ($env:COMPUTERNAME)" } else { $env:COMPUTERNAME })

    # 1) Result of a memory test Windows ran at the last restart(s)
    $res = Get-EventsSafe @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-MemoryDiagnostics-Results'; Id = 1201, 1202 } 5 |
           Sort-Object TimeCreated -Descending | Select-Object -First 1
    $lastAt = Get-StateTime 'MemTestResultAt'
    if ($res -and (-not $lastAt -or $res.TimeCreated -gt $lastAt.AddSeconds(1))) {
        $State.MemTestResultAt = $res.TimeCreated.ToString('s')
        $State.MemTestResult = $(if ($res.Id -eq 1202) { 'FAILED' } else { 'passed' })
        $ours = [bool]$State.MemTestQueuedAt
        $State.MemTestQueuedAt = ''
        Unregister-ScheduledTask -TaskName 'SWAT PC Bliss Memory Test' -Confirm:$false -ErrorAction SilentlyContinue
        if ($res.Id -eq 1202) {
            Log-Event 3010 Error "Windows Memory Diagnostic FOUND HARDWARE ERRORS on $label ($($res.TimeCreated)). The RAM likely needs replacing - bring the PC in before it corrupts Windows or files."
            Send-Push "Bliss: MEMORY TEST FAILED - $label" "Windows Memory Diagnostic found hardware errors ($($res.TimeCreated.ToString('g'))). RAM likely bad - bring it in for Memtest86+ / RAM swap." 'urgent' 'rotating_light'
        } else {
            Log-Event 2611 Information "Windows Memory Diagnostic passed on $label ($($res.TimeCreated))."
            if ($ours) { Send-Push "Bliss: memory test passed - $label" "Windows Memory Diagnostic found no errors ($($res.TimeCreated.ToString('g'))). If crashes keep happening, a longer Memtest86+ run is still worth doing." 'default' 'white_check_mark' }
        }
        Save-Progress
    }
    $failedAt = $(if ($State.MemTestResult -eq 'FAILED') { Get-StateTime 'MemTestResultAt' } else { $null })
    if ($failedAt -and ($now - $failedAt).TotalDays -le 60) {
        $Stats.Health = 'Red'
        $Stats.HealthNotes = @(@($Stats.HealthNotes) + "Memory test failed $($failedAt.ToString('d')) - RAM needs checking")
        return "WARN: Windows Memory Diagnostic FAILED on $($failedAt.ToString('d')) - RAM needs replacing"
    }

    # 2) Warning signs from the last 30 days (only signs newer than the last passed test count)
    $since = $now.AddDays(-30)
    $passAt = $(if ($State.MemTestResult -eq 'passed') { Get-StateTime 'MemTestResultAt' } else { $null })
    if ($passAt -and $passAt -gt $since) { $since = $passAt }
    $score = 0; $signs = @()

    $bc = @(Get-EventsSafe @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-WER-SystemErrorReporting'; Id = 1001; StartTime = $since } 50)
    $strong = 0; $soft = 0; $names = @()
    foreach ($e in $bc) {
        if ("$($e.Message)" -match '0x([0-9a-fA-F]{8})') {
            $c = $Matches[1].ToUpper()
            if ($MemStrongStops.ContainsKey($c)) { $strong++; $names += $MemStrongStops[$c] }
            elseif ($MemSoftStops.ContainsKey($c)) { $soft++; $names += $MemSoftStops[$c] }
        }
    }
    $bcPts = [math]::Min(6, 2 * $strong + $soft)
    if ($bcPts) { $score += $bcPts; $signs += "$($strong + $soft) blue screen(s) of the kind bad RAM causes ($((@($names | Select-Object -Unique)) -join ', '))" }

    $whea = @(Get-EventsSafe @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-WHEA-Logger'; StartTime = $since } 100)
    $wMem = @($whea | Where-Object { $_.Id -eq 47 -or "$($_.Message)" -match 'Memory' })
    if ($wMem.Count) { $score += [math]::Min(4, 2 * $wMem.Count); $signs += "$($wMem.Count) hardware memory error report(s) (WHEA)" }
    elseif ($whea.Count) { $score += 1; $signs += "$($whea.Count) hardware error report(s) (WHEA)" }

    $ntfs = @(Get-EventsSafe @{ LogName = 'System'; ProviderName = 'Ntfs', 'Microsoft-Windows-Ntfs'; Id = 55; StartTime = $since } 50)
    if ($ntfs.Count) { $score += [math]::Min(2, $ntfs.Count); $signs += "$($ntfs.Count) disk/file-system corruption event(s)" }

    $ac = @(Get-EventsSafe @{ LogName = 'Application'; ProviderName = 'Application Error'; Id = 1000; StartTime = $now.AddDays(-14) } 300 |
            Where-Object { "$($_.Message)" -match '0xc0000005' })
    $apps = @($ac | ForEach-Object { "$($_.Properties[0].Value)".ToLower() } | Where-Object { $_ } | Select-Object -Unique)
    if ($apps.Count -ge 10) { $score += 2; $signs += "$($apps.Count) different programs crashed with memory access errors (14 days)" }
    elseif ($apps.Count -ge 5) { $score += 1; $signs += "$($apps.Count) different programs crashed with memory access errors (14 days)" }

    $State.MemScore = "$score"

    # 3) Decide
    $hardSign = ($wMem.Count -gt 0) -or (@($names) -contains 'FAULTY_HARDWARE_CORRUPTED_PAGE')
    if ($score -lt $MemScoreLimit -and -not $hardSign) {
        if ($State.MemTestQueuedAt) {   # signs went quiet before the test ran - cancel it
            Unregister-ScheduledTask -TaskName 'SWAT PC Bliss Memory Test' -Confirm:$false -ErrorAction SilentlyContinue
            $State.MemTestQueuedAt = ''
        }
        Save-Progress
        if ($score) { return "No memory problem suspected (score $score of $($MemScoreLimit): $($signs -join '; '))" }
        return 'No memory warning signs (30 days)'
    }

    $why = $signs -join '; '
    $Stats.Health = $(if ($Stats.Health -eq 'Red') { 'Red' } else { 'Amber' })
    $Stats.HealthNotes = @(@($Stats.HealthNotes) + 'Possible memory (RAM) problem - overnight memory test scheduled')

    # a passed test in the last 14 days: don't keep re-testing, just keep Brent informed once a week
    if ($passAt -and ($now - $passAt).TotalDays -lt 14) {
        $la = Get-StateTime 'MemAlertAt'
        if (-not $la -or ($now - $la).TotalDays -ge 7) {
            $State.MemAlertAt = $now.ToString('s')
            Send-Push "Bliss: memory warning signs continue - $label" "The Windows memory test passed on $($passAt.ToString('d')), but warning signs continue: $why. Worth a longer Memtest86+ run in the shop." 'high' 'warning'
        }
        Save-Progress
        return "WARN: memory warning signs continue after a passed test (score $score): $why"
    }
    if (-not (Test-MemDiagAvailable)) {
        $la = Get-StateTime 'MemAlertAt'
        if (-not $la -or ($now - $la).TotalDays -ge 7) {
            $State.MemAlertAt = $now.ToString('s')
            Send-Push "Bliss: possible bad RAM - $label" "Memory warning signs (score $score): $why. Windows Memory Diagnostic isn't available on this PC, so test it in the shop." 'high' 'warning'
        }
        Save-Progress
        return "WARN: possible bad RAM (score $score), Windows Memory Diagnostic not available here: $why"
    }

    $q = Get-StateTime 'MemTestQueuedAt'
    $task = Get-ScheduledTask -TaskName 'SWAT PC Bliss Memory Test' -ErrorAction SilentlyContinue
    if ($q -and $task -and ($now - $q).TotalDays -lt 2) {
        return "WARN: possible bad RAM (score $score) - memory test already booked for the next 2:30 AM restart: $why"
    }
    $first = -not $q
    $at = Register-MemTest
    $State.MemTestQueuedAt = $now.ToString('s')
    Save-Progress
    Log-Event 2610 Warning "Possible bad RAM on $label (score $score): $why. Windows Memory Diagnostic booked for the restart at $($at.ToString('g'))."
    if ($first) {
        Send-Push "Bliss: possible bad RAM - $label" "Warning signs (score $score): $why. Bliss booked the built-in Windows memory test for the 2:30 AM restart ($($at.ToString('ddd M/d'))) and will report the result." 'high' 'warning'
    }
    "WARN: possible bad RAM (score $score) - memory test booked for $($at.ToString('g')): $why"
}

# -Task MemTest: run by the one-time 2:30 AM task. Boots ONCE into Windows Memory Diagnostic, then Windows
# starts normally and logs the result. Refuses to run outside 2:00-4:59 AM so a client is never interrupted.
function Invoke-MemTest {
    Unregister-ScheduledTask -TaskName 'SWAT PC Bliss Memory Test' -Confirm:$false -ErrorAction SilentlyContinue
    $h = (Get-Date).Hour
    if ($h -lt 2 -or $h -ge 5) { return "Skipped: memory test only runs between 2 and 5 AM (now $(Get-Date -Format t)); the daily check books the next night" }
    if (-not (Test-MemDiagAvailable)) { return 'WARN: Windows Memory Diagnostic is not available on this PC' }
    $o = (& bcdedit.exe /bootsequence '{memdiag}' 2>&1) -join ' '
    if ($LASTEXITCODE -ne 0) { return "WARN: could not book the memory test ($o)" }
    Log-Event 2612 Information "Restarting $env:COMPUTERNAME at $(Get-Date -Format t) to run Windows Memory Diagnostic (about 10-20 minutes), then Windows starts normally."
    & shutdown.exe /r /t 120 /d p:4:1 /c "SWAT PC is restarting this computer in 2 minutes to run a quick memory check. Windows will start again on its own in about 15 minutes." | Out-Null
    'Memory test booked; restarting in 2 minutes'
}

function Run-Daily {
    Step 'Defender update' { Update-Defender }
    Step 'Junk + scam sweep' { Invoke-JunkSweep }
    Step 'Finish waiting threats' { Invoke-ThreatCleanup }
    Step 'Threats (24h)' { Test-Threats24h }
    Step 'Health check' { Test-Health }
    Step 'Memory health' { Test-MemoryHealth }
    Step 'Registry backup' { Invoke-RegistryBackup }
    Step 'Tray status file' { Write-StatusFile }
    $today = (Get-Date).ToString('yyyy-MM-dd')
    if (@($Stats.DaysChecked) -notcontains $today) { $Stats.DaysChecked = @(@($Stats.DaysChecked) + $today) }
    $State.LastDailyAt = (Get-Date).ToString('s')
    Save-Progress
    try { [void](Write-ProtectionPage) } catch { }
}
function Run-Weekly {
    Step 'Temp cleanup' { Clear-TempFiles }
    Step 'Startup programs' { Test-StartupItems }
    Step 'Restore point' { New-BlissRestorePoint 'weekly' }
    Step 'Quick scan' { Start-QuickScan }
    if ($Results[$Results.Count - 1].Status -eq 'OK') { $Stats.Scans = [int]$Stats.Scans + 1 }
    $State.LastWeeklyAt = (Get-Date).ToString('s')
    Save-Progress
    try { [void](Write-ProtectionPage) } catch { }
}
function Run-Monthly {
    Step 'Restore point' { New-BlissRestorePoint 'before monthly tune-up' }
    Step 'System repair (DISM+SFC)' { Invoke-SystemRepair }
    Step 'Disk cleanup' { Invoke-DiskCleanup }
    Step 'Drive health' { Test-DriveHealth }
    Step 'Full scan' { Start-FullScan }
    if ($Results[$Results.Count - 1].Status -eq 'OK') { $Stats.Scans = [int]$Stats.Scans + 1 }
    $State.LastMonthlyAt = (Get-Date).ToString('s')
    Save-Progress
    try { [void](Write-ProtectionPage) } catch { }
}

# ================================================================ UPKEEP (3.10.0)
# The monthly tune-up, done gently. Task 'SWAT PC Bliss Upkeep' runs this every 30 minutes and after startup.
#  - New to Bliss: the first tune-up starts a few minutes after install (no 30-day wait).
#  - After that: due on the 1st of each month (or the first time the PC is on after the 1st), skipped for
#    a month if the last tune-up finished in the 2 weeks before that 1st.
#  - One step per run, light steps first. Heavy steps only start on AC power when the PC is not busy, run at
#    the lowest priority, and the virus scan is held to ~20% CPU. After 48 hours they go ahead anyway
#    (still low priority) so every PC gets its tune-up. Updates keep their progress - nothing repeats.
$UpkeepSteps = [ordered]@{
    M_Restore = 'Restore point'
    M_Drive   = 'Drive health'
    M_Repair  = 'Windows repair'
    M_Cleanup = 'Deep cleanup'
    M_Scan    = 'Full virus scan'
}

function Test-MonthlyDue {
    $lm = Get-StateTime 'LastMonthlyAt'
    if (-not $lm) { return $true }
    $now = Get-Date
    $first = (Get-Date -Year $now.Year -Month $now.Month -Day 1).Date
    return ($lm -lt $first.AddDays(-14))
}

function Get-NextMonthlyDate {
    $now = Get-Date
    $nf = (Get-Date -Year $now.Year -Month $now.Month -Day 1).Date.AddMonths(1)
    $lm = Get-StateTime 'LastMonthlyAt'
    if ($lm -and $lm -ge $nf.AddDays(-14)) { $nf = $nf.AddMonths(1) }
    $nf
}

function Test-OnBattery {
    try {
        $b = @(Get-CimInstance Win32_Battery -OperationTimeoutSec 15 -ErrorAction Stop)
        if (-not $b.Count) { return $false }
        return (@($b | Where-Object { $_.BatteryStatus -eq 2 }).Count -eq 0)
    } catch { return $false }
}

function Test-PcBusy {
    # average CPU over ~20 seconds; above 50% means someone is working, so a heavy step waits
    $samples = @()
    for ($i = 0; $i -lt 4; $i++) {
        try { $samples += [double](@(Get-CimInstance Win32_Processor -OperationTimeoutSec 10 -ErrorAction Stop | Measure-Object LoadPercentage -Average).Average) } catch { }
        if ($i -lt 3) { Start-Sleep -Seconds 5 }
    }
    if (-not $samples.Count) { return $false }
    return (($samples | Measure-Object -Average).Average -gt 50)
}

function Set-UpkeepMark([string]$key, [string]$status) {
    $State.$key = "$status|$((Get-Date).ToString('s'))"
    Save-Progress
}

function Get-UpkeepMark([string]$key) {
    # returns @{ Status; At } or $null
    $v = [string]$State.$key
    if (-not $v -or $v -notmatch '^(OK|WARN|FAIL|SKIP)\|(.+)$') { return $null }
    $t = [datetime]::MinValue
    if (-not [datetime]::TryParse($Matches[2], [ref]$t)) { return $null }
    @{ Status = $Matches[1]; At = $t }
}

function Run-Upkeep {
    $now = Get-Date
    $cs = Get-StateTime 'MCycleStart'
    if (-not $cs) {
        if (-not (Test-MonthlyDue)) { Write-Output "Monthly tune-up not due (next $((Get-NextMonthlyDate).ToString('MMM d')))"; return }
        $State.MCycleStart = $now.ToString('s')
        foreach ($k in @($UpkeepSteps.Keys) + 'M_ScanStart', 'M_ScanTries') { $State.$k = '' }
        Save-Progress
        $cs = $now
        $first = -not $State.OnboardDoneAt
        Log-Event 1000 Information "Bliss $(if ($first) { 'day-one' } else { 'monthly' }) tune-up started on $env:COMPUTERNAME"
    }
    $late = ($now - $cs).TotalHours -ge 48

    # light steps: any time, a few seconds each
    if (-not (Get-UpkeepMark 'M_Restore')) {
        Step 'Restore point' { New-BlissRestorePoint 'before monthly tune-up' }
        Set-UpkeepMark 'M_Restore' $Results[$Results.Count - 1].Status
    }
    if (-not (Get-UpkeepMark 'M_Drive')) {
        Step 'Drive health' { Test-DriveHealth }
        Set-UpkeepMark 'M_Drive' $Results[$Results.Count - 1].Status
    }

    # full scan already running? check whether it finished
    if ((Get-UpkeepMark 'M_ScanStart') -and -not (Get-UpkeepMark 'M_Scan')) {
        $ss = (Get-UpkeepMark 'M_ScanStart').At
        $end = $null; try { $end = (Get-MpComputerStatus -ErrorAction Stop).FullScanEndTime } catch { }
        if ($end -and $end -gt $ss) {
            $Stats.Scans = [int]$Stats.Scans + 1
            Set-UpkeepMark 'M_Scan' 'OK'
            [void]$Results.Add([pscustomobject]@{ Step = 'Full virus scan'; Status = 'OK'; Detail = "Finished $($end.ToString('g'))" })
            Write-Output ('[{0,-4}] {1,-30} {2}' -f 'OK', 'Full virus scan', "Finished $($end.ToString('g'))")
        } elseif (($now - $ss).TotalHours -ge 24) {
            $State.M_ScanStart = ''   # did not finish in a day (PC off / restarted) - start it again below
            $State.M_ScanTries = [string]([int]('0' + $State.M_ScanTries) + 1)
            Save-Progress
        } else {
            Write-Output 'Full virus scan still running (low priority)'
        }
    }

    # 3.11.8: a full scan that finished during this tune-up (e.g. the first-install scan) counts; one running now is tracked
    if (-not (Get-UpkeepMark 'M_Scan') -and -not (Get-UpkeepMark 'M_ScanStart')) {
        $fe = $null; try { $fe = (Get-MpComputerStatus -ErrorAction Stop).FullScanEndTime } catch { }
        if ($fe -and $fe -gt $cs.AddDays(-1)) {
            $State.M_Scan = "OK|$($fe.ToString('s'))"; $Stats.Scans = [int]$Stats.Scans + 1; Save-Progress
            [void]$Results.Add([pscustomobject]@{ Step = 'Full virus scan'; Status = 'OK'; Detail = "Finished $($fe.ToString('g'))" })
            Write-Output ('[{0,-4}] {1,-30} {2}' -f 'OK', 'Full virus scan', "Finished $($fe.ToString('g'))")
        } elseif (Get-Process MpCmdRun -ErrorAction SilentlyContinue) { Set-UpkeepMark 'M_ScanStart' 'OK' }
    }

    # heavy steps: one per run, only when it won't get in the way (or after 48 hours)
    $pending = @('M_Repair', 'M_Cleanup', 'M_Scan' | Where-Object { -not (Get-UpkeepMark $_) })
    if ($pending.Count -and -not ($pending[0] -eq 'M_Scan' -and (Get-UpkeepMark 'M_ScanStart'))) {
        $wait = ''
        if (-not $late) {
            if (Test-OnBattery) { $wait = 'on battery' }
            elseif (Test-PcBusy) { $wait = 'the computer is busy' }
        }
        if ($wait) {
            Write-Output "Next tune-up step ($($UpkeepSteps[$pending[0]])) waits - $wait. Trying again in 30 minutes."
        } else {
            switch ($pending[0]) {
                'M_Repair'  { Step 'System repair (DISM+SFC)' { Invoke-SystemRepair }; Set-UpkeepMark 'M_Repair' $Results[$Results.Count - 1].Status }
                'M_Cleanup' { Step 'Disk cleanup' { Invoke-DiskCleanup }; Set-UpkeepMark 'M_Cleanup' $Results[$Results.Count - 1].Status }
                'M_Scan' {
                    if ([int]('0' + $State.M_ScanTries) -ge 3) {
                        Set-UpkeepMark 'M_Scan' 'WARN'
                        Write-Output '[WARN] Full virus scan                did not finish after 3 tries - check this PC'
                        Log-Event 2000 Warning "Bliss full virus scan did not finish after 3 tries on $env:COMPUTERNAME"
                    } else {
                        Step 'Full scan' { Start-FullScan }
                        $r = $Results[$Results.Count - 1]
                        if ($r.Status -eq 'OK' -and $r.Detail -like 'Skipped*') { Set-UpkeepMark 'M_Scan' 'SKIP' }
                        elseif ($r.Status -eq 'FAIL') { Set-UpkeepMark 'M_Scan' 'FAIL' }
                        else { Set-UpkeepMark 'M_ScanStart' 'OK' }
                    }
                }
            }
        }
    }

    # all five done? close out the cycle
    if (-not @($UpkeepSteps.Keys | Where-Object { -not (Get-UpkeepMark $_) }).Count) {
        $State.LastMonthlyAt = (Get-Date).ToString('s')
        $State.MCycleStart = ''
        $State.DeferMonthlyUntil = ''
        if (-not $State.OnboardDoneAt) { $State.OnboardDoneAt = (Get-Date).ToString('s') }
        Save-Progress
        $bad = @($UpkeepSteps.Keys | Where-Object { (Get-UpkeepMark $_).Status -in 'WARN', 'FAIL' } | ForEach-Object { $UpkeepSteps[$_] })
        Log-Event 1000 Information "Bliss tune-up complete on $env:COMPUTERNAME$(if ($bad) { ' (check: ' + ($bad -join ', ') + ')' })"
        Write-Output "Tune-up complete - all 5 steps done$(if ($bad) { ' (needs a look: ' + ($bad -join ', ') + ')' })"
    }
    try { [void](Write-ProtectionPage) } catch { }
}

# ================================================================ MAIN

$tierCfg = Cfg 'Tier' '1'
Write-Output "SWAT PC Bliss v$(Cfg 'Version' '?') | $env:COMPUTERNAME | Task: $Task | Tier: $tierCfg | $(Get-Date -Format 'yyyy-MM-dd HH:mm')"
Write-Output ('-' * 78)

# 3.11.9: paused = only the Level watch (and the client's own buttons) run; everything Bliss changes stays lifted
$PauseNow = Get-PauseState
if ($PauseNow.Scope -eq 'all' -and $Task -notin 'LevelWatch', 'RepairLevel', 'Pause', 'Resume', 'ClientPause', 'ClientResume', 'Uninstall', 'Tray', 'NetFix', 'RemoveRequest', 'CancelTalk', 'Ended') {
    Write-Output "Bliss is PAUSED ($($PauseNow.Label)) - nothing else runs. Run 'Bliss - Resume' in Level (or set pause=none in control.txt) to turn it back on."
    try { Write-Output ("Kept lifted: " + (Invoke-PauseApply 'all')) } catch { }
    try { Stop-Transcript | Out-Null } catch { }
    exit 0
}

switch ($Task) {
    'Setup'   { Run-Setup }
    'Pause'   { Step 'Pause Bliss' { Invoke-Pause $Scope } }
    'ClientPause'  { Step 'Pause (client button)' { Invoke-ClientPause } }
    'ClientResume' {
        Step 'Play (client button)' { Invoke-ClientResume }
        if (-not (Get-PauseState).Scope) { Run-Setup; Start-ScheduledTask -TaskName 'SWAT PC Bliss' -ErrorAction SilentlyContinue }
    }
    'Resume'  {
        Step 'Resume Bliss' { Invoke-Resume }
        if (-not (Get-PauseState).Scope) { Run-Setup; Start-ScheduledTask -TaskName 'SWAT PC Bliss' -ErrorAction SilentlyContinue }
    }
    'Daily'   { Run-Setup; if ($script:TrialRemoveNow) { Invoke-TrialRemoval; try { Stop-Transcript | Out-Null } catch { }; exit 0 }; Run-Daily }
    'Weekly'  { Run-Weekly }
    'Monthly' { Run-Monthly }
    'Upkeep'  { Run-Upkeep }
    'Report'  { Step 'Health check' { Test-Health }; Step 'Monthly report' { New-BlissReport $Stats.Month } }
    'Quick'   { Run-Setup; Run-Daily; Run-Weekly; Step 'Monthly report' { New-BlissReport $Stats.Month } }
    'All'     { Run-Setup; Run-Daily; Run-Weekly; Run-Monthly; Step 'Monthly report' { New-BlissReport $Stats.Month } }
    'Test'    { Run-Setup; Run-Daily }
    'Web'     { Step 'Website protection' { Update-WebProtection } }
    'Lists'   {
        Step 'Block list update' { Update-BlockList }
        Step 'Scam + junk program blocks' { $r = Set-AppBlocks; Stop-BlockedNow; $r }
        Step 'Website protection' { Update-WebProtection }
        Step 'Support numbers update' { Update-Contacts }
        Step 'Support numbers page' { Write-ContactsPage; 'Real Support Numbers page saved' }
        Step 'Common fixes update' { Update-HelpGuide }
        Step 'Common fixes page' { Write-HelpPage }
    }
    'Net'     {
        try { $rv = Invoke-AppReview -AnswersOnly; if ($rv.Changed) { [void](Set-AppBlocks); Stop-BlockedNow } } catch { }
        # shield watchdog: if someone ends the tray in Task Manager, bring it back within 5 minutes
        try {
            $u = (Get-CimInstance Win32_ComputerSystem -OperationTimeoutSec 15 -ErrorAction Stop).UserName
            if ($u -and -not @(Get-TrayProcs).Count -and (Test-Path $TrayScript)) {
                $r = Start-Tray
                Log-Event 2331 Information "The SWAT PC shield wasn't running for $u on $env:COMPUTERNAME - restarted it ($r)."
            }
        } catch { }
        try {
            $tf = Join-Path $Data 'threat-check.txt'
            $last = if (Test-Path $tf) { (Get-Item $tf).LastWriteTime } else { [datetime]::MinValue }
            if (((Get-Date) - $last).TotalMinutes -ge 15) { Set-Content $tf (Get-Date).ToString('s'); [void](Invoke-ThreatCleanup) }
        } catch { }
        $r = Invoke-DnsGuard; if ($r -like 'WARN*') { exit 1001 } else { exit 0 }
    }
    'NetFix'  { Step 'Internet quick fix' { Invoke-NetFix } }
    'FixPrinter' { Step 'Printer fix' { try { Invoke-FixPrinter } catch { Write-FixResult 'printer' 'fail' "The printer fix didn't finish. Restarting your computer usually helps."; throw } } }
    'FixSound'   { Step 'Sound fix' { try { Invoke-FixSound } catch { Write-FixResult 'sound' 'fail' "The sound fix didn't finish. Restarting your computer usually helps."; throw } } }
    'FixUpdates' { Step 'Windows Update reset' { try { Invoke-FixUpdates } catch { Write-FixResult 'updates' 'fail' "The Windows Update reset didn't finish. Restart your computer and try again."; throw } } }
    'Checkup'    { Step 'Slow computer checkup' { try { Invoke-Checkup } catch { Write-FixResult 'checkup' 'fail' "The checkup didn't finish. Restarting your computer is a good first step."; throw } } }
    'Tray'    { Step 'Tray icon' { Start-Tray }; Step 'Tray status file' { Write-StatusFile } }
    'Apps'    { Step 'Program blocks' { $r = Set-AppBlocks; Stop-BlockedNow; $r } }
    'MemTest'   { Step 'Memory test' { Invoke-MemTest } }
    'Uninstall' { Invoke-Uninstall }
    'LevelWatch'  { Step 'Bliss control file' { Sync-Control }; Step 'Level agent check' { Invoke-LevelWatch }; try { [void](Write-CloudStatusJs) } catch { } }
    'RepairLevel' { Step 'Repair connection' { Invoke-RepairLevel } }
    'CancelTalk'  { Step 'Talk to us alert' { Invoke-CancelTalk } }
    'RemoveRequest' {
        Step 'Removal request' { Invoke-RemoveRequest }
        if ($script:RemovedNow) { try { Stop-Transcript | Out-Null } catch { }; exit 0 }   # trial removed itself
        if ($script:PlanRemoveNow) { Invoke-PlanRemoval; try { Stop-Transcript | Out-Null } catch { }; exit 0 }
    }
    'Ended' {
        # started by the Level loader when the PC has the BLISS-ENDED tag (it wrote plan-ended.flag first)
        Step 'Plan ended' { Update-BillingState }
        if ($script:PlanRemoveNow) { Invoke-PlanRemoval; try { Stop-Transcript | Out-Null } catch { }; exit 0 }
        Step 'Tray icon' { Start-Tray }
    }
    'Auto' {
        $now  = Get-Date
        $cur  = $now.ToString('yyyy-MM')
        $prev = $now.AddMonths(-1).ToString('yyyy-MM')
        $firstRun = -not $State.Onboarded
        $fullOnboard = (Cfg 'FullOnboarding' '0') -eq '1'
        if ($firstRun -and $fullOnboard) { Write-Output 'First run on this PC: full onboarding maintenance (daily + weekly).' }
        if ($firstRun -and -not $fullOnboard) {
            # quick start: weekly waits for Monday (the monthly tune-up already covers a restore point + scan)
            $State.DeferWeeklyUntil  = $now.Date.AddDays(7 - (([int]$now.DayOfWeek + 6) % 7)).ToString('s')
        }

        Run-Setup
        if ($script:TrialRemoveNow) {
            # walk-in trial over, not converted, no Level agent: remove Bliss the same way Bliss-Uninstall does
            Invoke-TrialRemoval
            try { Stop-Transcript | Out-Null } catch { }
            exit 0
        }
        if ($script:PlanRemoveNow) {
            Invoke-PlanRemoval
            try { Stop-Transcript | Out-Null } catch { }
            exit 0
        }
        Run-Daily

        # Last month's report (first run of a new month)
        if ($State.LastReport -ne $prev -and (Test-Path (Join-Path $Data "stats-$prev.json"))) {
            Step "Report for $prev" { New-BlissReport $prev }
            $State.LastReport = $prev
        }
        # Weekly: first run on or after Monday
        $weekStart = $now.Date.AddDays(-(([int]$now.DayOfWeek + 6) % 7))
        $lw = Get-StateTime 'LastWeeklyAt'
        $dw = Get-StateTime 'DeferWeeklyUntil'
        # 3.11.3: a PC that never had its weekly tasks (new, or upgraded from an older Bliss that held them back) gets them now
        if (-not $lw -or (($lw -lt $weekStart) -and -not ($dw -and $now -lt $dw))) { $State.DeferWeeklyUntil = ''; Run-Weekly }
        # 3.11.6: full virus scan right away on a new Bliss PC, or any PC that hasn't finished one in 30 days
        if (-not $State.FirstFullScanAt) {
            $lastFull = $null; try { $lastFull = (Get-MpComputerStatus -ErrorAction Stop).FullScanEndTime } catch { }
            if ($lastFull -and $lastFull -gt $now.AddDays(-30)) {
                $State.FirstFullScanAt = "already done $($lastFull.ToString('s'))"; Save-Progress
            } elseif (Get-Process MpCmdRun -ErrorAction SilentlyContinue) {
                Write-Output 'Full virus scan: a Defender scan is already running - checking again next run'
            } else {
                Step 'Full virus scan (first)' { Start-FullScan }
                $r = $Results[$Results.Count - 1]
                if ($r.Status -eq 'OK' -and $r.Detail -notlike 'Skipped*') {
                    $State.FirstFullScanAt = $now.ToString('s')
                    # count it as this month's tune-up scan too, so Bliss doesn't start a second one
                    if ($State.MCycleStart -and -not (Get-UpkeepMark 'M_Scan')) { Set-UpkeepMark 'M_ScanStart' 'OK' }
                    Save-Progress
                }
            }
        }
        # Monthly tune-up: handled gently by the 'SWAT PC Bliss Upkeep' task (see Run-Upkeep)
        # Onboarding: build this month's report right away
        if ($firstRun) {
            Step 'Onboarding report' { New-BlissReport $Stats.Month }
            $State.Onboarded = $now.ToString('s')
        }
    }
}

$quiet = ($Task -in 'LevelWatch', 'CancelTalk', 'Pause', 'ClientPause') -or ($Task -eq 'Upkeep' -and $Results.Count -eq 0)
if ($quiet) {
    $State | ConvertTo-Json | Set-Content $StateFile -Encoding UTF8
    $bad = @($Results | Where-Object { $_.Status -ne 'OK' -or $_.Detail -like 'WARN*' })
    if ($bad.Count) { exit 1001 } else { exit 0 }
}
if ($Task -notin 'Uninstall', 'NetFix', 'FixPrinter', 'FixSound', 'FixUpdates', 'Checkup', 'MemTest') {
    $Stats.Runs = [int]$Stats.Runs + 1
    Save-Stats $Stats
    $State | ConvertTo-Json | Set-Content $StateFile -Encoding UTF8
    if (-not $Stats.Health) { try { [void](Test-Health) } catch { } }
    Step 'Tray status file' { Write-StatusFile }
    Step 'Threat history page' { Write-ThreatPage }
    Step 'My Protection page' { Write-ProtectionPage }
}

$fail = @($Results | Where-Object { $_.Status -eq 'FAIL' }).Count
$warn = @($Results | Where-Object { $_.Status -eq 'WARN' }).Count
Write-Output ('-' * 78)
Write-Output "Finished: $($Results.Count) steps, $fail failed, $warn warnings."
$summary = ($Results | ForEach-Object { "[$($_.Status)] $($_.Step): $($_.Detail)" }) -join "`r`n"
try { Stop-Transcript | Out-Null } catch { }
if ($fail) { Log-Event 2000 Warning "Bliss $Task finished with failures:`r`n$summary"; exit 1002 }
elseif ($warn) { Log-Event 1000 Information "Bliss $Task finished with warnings:`r`n$summary"; exit 1001 }
else { Log-Event 1000 Information "Bliss $Task finished OK:`r`n$summary"; exit 0 }
'@

$TrayCode = @'
<#
  SWATPC-Tray.ps1 - SWAT PC Bliss tray icon and help panel.
  Runs in the user's session inside powershell.exe (signed by Microsoft, so Smart App Control allows it).
  Started at logon by: conhost.exe --headless powershell.exe ... -File SWATPC-Tray.ps1
#>
$ErrorActionPreference = 'SilentlyContinue'
. (Join-Path $PSScriptRoot 'SWATPC-UI.ps1')

$created = $false
$script:mutex = New-Object System.Threading.Mutex($true, 'Local\SWATPC_Tray', [ref]$created)
if (-not $created) { return }

# ------------------------------------------------------------ phone alerts (ntfy) + technician commands
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$script:ntfyBase = ''; $script:ntfyTopic = ''; $script:cmdTopic = ''
$pu = C 'PushUrl' ''
if ($pu) {
    try {
        $uri = [Uri]$pu
        $script:ntfyBase  = "$($uri.Scheme)://$($uri.Authority)"
        $script:ntfyTopic = $uri.AbsolutePath.Trim('/')
        $script:cmdTopic  = (("$($script:ntfyTopic)-$env:COMPUTERNAME").ToLower() -replace '[^a-z0-9_-]', '')
    } catch { }
}
$script:since = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
$script:busy = $false

function Tech { C 'TechName' 'Your technician' }
function Who {
    $n = C 'ClientName' ''
    if (-not $n) { try { $n = (Get-CimInstance Win32_UserAccount -Filter "Name='$env:USERNAME' AND LocalAccount=True" -ErrorAction Stop).FullName } catch { } }
    if (-not $n) { $n = $env:USERNAME }
    $n
}

function Send-Ntfy([string]$title, [string]$msg, [int]$prio, [string[]]$tags, $actions) {
    if (-not $script:ntfyTopic) { return $false }
    $obj = @{ topic = $script:ntfyTopic; title = $title; message = $msg; priority = $prio; tags = $tags }
    if ($actions) { $obj.actions = @($actions) }
    $json = $obj | ConvertTo-Json -Depth 5
    try {
        Invoke-RestMethod -Method Post -Uri $script:ntfyBase -Body ([Text.Encoding]::UTF8.GetBytes($json)) -ContentType 'application/json' -Headers (Get-Auth) -TimeoutSec 15 | Out-Null
        $true
    } catch { $false }
}

function Get-Auth { $t = C 'PushToken' ''; if ($t) { @{ Authorization = "Bearer $t" } } else { @{} } }
function Get-OfferButton {
    $key = C 'CommandKey' ''
    if (-not $key -or -not $script:cmdTopic) { return $null }
    $b = @{ action = 'http'; label = 'Offer remote help'; url = "$($script:ntfyBase)/$($script:cmdTopic)"; method = 'POST'; body = "$key|remoteoffer" }
    $h = Get-Auth; if ($h.Count) { $b.headers = $h }
    @($b)
}
function Get-TechButtons {
    $key = C 'CommandKey' ''
    if (-not $key -or -not $script:cmdTopic) { return $null }
    $url = "$($script:ntfyBase)/$($script:cmdTopic)"
    $h = Get-Auth
    $b = @(
        @{ action = 'http'; label = 'Open chat'; url = $url; method = 'POST'; body = "$key|openchat" },
        @{ action = 'http'; label = 'Connecting in 5 min'; url = $url; method = 'POST'; body = "$key|connect5" },
        @{ action = 'http'; label = "I'll call you"; url = $url; method = 'POST'; body = "$key|willcall" }
    )
    if ($h.Count) { foreach ($x in $b) { $x.headers = $h } }
    $b
}

# Technician-started remote help (3.10.0): any plan. The client is asked first; nothing is installed or removed,
# LogMeIn Rescue is not touched. Accepting just tells SWAT PC to connect (the same as "Request remote help").
# On Protect / Plus / trial PCs an accepted session is a courtesy session: logged for the monthly count.
function Show-RemoteOffer {
    if ($script:busy) { return }
    $script:busy = $true
    try {
        $r = Show-Dialog "$(Company) would like to connect" "$(Company) would like to connect to help you. Allow?`n`n$(Tech) from $(Company) will connect to your computer and you can watch everything on your screen. If anyone else ever asks to get on your computer, say no and call $(Company) at $(Phone)." @('Allow', 'Not now')
        $tier = Get-Tier
        $courtesy = ($tier -lt 3) -or (Is-Trial)
        if ($r -eq 'Allow') {
            try { Write-EventLog -LogName Application -Source 'SWATPC Bliss' -EventId 2731 -EntryType Information -Message "Client $(Who) ($env:USERNAME) accepted technician remote help on $env:COMPUTERNAME$(if ($courtesy) { " (courtesy session, plan $(Tier-Name $tier))" })" -ErrorAction Stop } catch { }
            if ($courtesy) {
                try { Write-EventLog -LogName Application -Source 'SWATPC Bliss' -EventId 2730 -EntryType Information -Message "Courtesy remote session on $env:COMPUTERNAME ($(Tier-Name $tier)) for $(Who) ($env:USERNAME), started by $(Company) technician" -ErrorAction Stop } catch { }
                try { Add-Content -Path (Join-Path $env:ProgramData 'SWATPC\events\remote-courtesy.log') -Value ("{0}|{1}|{2}|{3}|{4}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $env:COMPUTERNAME, $env:USERNAME, (Who), "started by $(Company) technician") } catch { }
            }
            Add-Content -Path (Join-Path $env:ProgramData 'SWATPC\events\requests.log') -Value ("{0}|{1}|{2}|{3}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $env:USERNAME, (Who), 'tech-offer-accepted')
            [void](Send-Ntfy "Remote help ACCEPTED: $(Who) ($env:COMPUTERNAME)" "$(Who) accepted your remote help offer.`nComputer: $env:COMPUTERNAME`nPlan: $(Tier-Name $tier)$(if ($courtesy) { ' - courtesy session (logged)' })`nConnect in Level now." 4 @('computer', 'white_check_mark') (Get-TechButtons))
            [void](Show-Dialog 'Thanks!' "$(Tech) from $(Company) is connecting now. If a window asks you to allow the connection, click Allow.`n`nYou can keep using your computer until then.")
        } else {
            [void](Send-Ntfy "Remote help declined: $(Who) ($env:COMPUTERNAME)" "$(Who) chose Not now (or closed the question).`nComputer: $env:COMPUTERNAME`nPlan: $(Tier-Name $tier)" 3 @('no_entry_sign'))
        }
    } finally { $script:busy = $false }
}

# Only these fixed replies can be shown - no free text, so nobody can push a fake "SWAT PC" message
function Handle-Command([string]$raw) {
    $parts = $raw.Trim() -split '\|'
    $key = C 'CommandKey' ''
    if (-not $key -or $parts.Count -ne 2 -or $parts[0] -ne $key) { return }
    switch ($parts[1]) {
        'openchat' {
            Show-Toast "$(Tech) from $(Company) would like to chat with you. A chat window is opening now." 'info' 12
            Open-Chat -NoPrompt
        }
        'connect5' {
            if (-not $script:busy) {
                $script:busy = $true
                try { [void](Show-Dialog "Message from $(Company)" "$(Tech) from $(Company) will connect to your computer in about 5 minutes to help. You don't need to do anything.`n`nIf anyone else asks to get on your computer, say no and call $(Company) at $(Phone).") } finally { $script:busy = $false }
            }
        }
        'remoteoffer' { Show-RemoteOffer }
        'willcall' {
            if (-not $script:busy) {
                $script:busy = $true
                try { [void](Show-Dialog "Message from $(Company)" "$(Tech) from $(Company) will call you shortly at the number we have on file.") } finally { $script:busy = $false }
            }
        }
    }
}

$script:cmdWc = $null
function Poll-Commands {
    # asynchronous, so a slow network never freezes the tray
    if (-not $script:cmdTopic -or $script:busy -or $script:cmdWc) { return }
    try {
        $wc = New-Object System.Net.WebClient
        $tkn = C 'PushToken' ''; if ($tkn) { $wc.Headers.Add('Authorization', "Bearer $tkn") }
        $wc.add_DownloadStringCompleted({
            param($sender, $e)
            $script:cmdWc = $null
            try { $sender.Dispose() } catch { }
            if ($e.Error -or $e.Cancelled) { return }
            foreach ($line in ([string]$e.Result -split "`n")) {
                if (-not $line.Trim()) { continue }
                try { $m = $line | ConvertFrom-Json } catch { continue }
                if ($m.id) { $script:since = $m.id }
                if ($m.event -eq 'message') { Handle-Command ([string]$m.message) }
            }
        })
        $script:cmdWc = $wc
        $script:cmdStarted = Get-Date
        $wc.DownloadStringAsync([Uri]"$($script:ntfyBase)/$($script:cmdTopic)/json?poll=1&since=$($script:since)")
    } catch { $script:cmdWc = $null }
}
function Reset-StuckPoll { if ($script:cmdWc -and ((Get-Date) - $script:cmdStarted).TotalSeconds -gt 30) { try { $script:cmdWc.CancelAsync() } catch { }; $script:cmdWc = $null } }

# ------------------------------------------------------------ business hours
function Get-Time([string]$k, [string]$d) { $t = [TimeSpan]::Zero; if ([TimeSpan]::TryParse((C $k $d), [ref]$t)) { $t } else { [TimeSpan]::Parse($d) } }
function Is-BusinessDay([DayOfWeek]$d) {
    $abbr = $d.ToString().Substring(0, 3)
    foreach ($s in (C 'BusinessDays' 'Mon,Tue,Wed,Thu,Fri').Split(',')) { if ($s.Trim().StartsWith($abbr, 'OrdinalIgnoreCase')) { return $true } }
    $false
}
function Fmt-Time([TimeSpan]$t) { [DateTime]::Today.Add($t).ToString('h:mm tt') }
function Is-Open {
    $now = Get-Date
    (Is-BusinessDay $now.DayOfWeek) -and $now.TimeOfDay -ge (Get-Time 'OpenTime' '09:00') -and $now.TimeOfDay -lt (Get-Time 'CloseTime' '17:00')
}
function Next-Open {
    $now = Get-Date; $open = Get-Time 'OpenTime' '09:00'
    for ($i = 0; $i -lt 8; $i++) {
        $d = $now.Date.AddDays($i)
        if (-not (Is-BusinessDay $d.DayOfWeek)) { continue }
        if ($i -eq 0 -and $now.TimeOfDay -ge $open) { continue }
        $when = if ($i -eq 0) { 'today' } elseif ($i -eq 1) { 'tomorrow' } else { $d.DayOfWeek.ToString() }
        return "$when at $(Fmt-Time $open)"
    }
    'next business day'
}

# ------------------------------------------------------------ protection status
function Get-Av {
    $list = @()
    foreach ($p in @(Get-CimInstance -Namespace root\SecurityCenter2 -ClassName AntiVirusProduct -ErrorAction SilentlyContinue)) {
        $st = [int64]$p.productState
        $rt = ($st -shr 8) -band 0xFF
        $list += [pscustomobject]@{ Name = $p.displayName; On = ($rt -eq 0x10 -or $rt -eq 0x11); Current = (($st -band 0xFF) -eq 0) }
    }
    $list
}
$script:stateCache = $null
function Get-StateCached { if ($script:stateCache) { $script:stateCache } else { Get-State } }
function Get-State {
    $av = @(Get-Av)
    $active = $av | Where-Object { $_.On } | Select-Object -First 1
    if ($active -and $active.Current) { return [pscustomobject]@{ State = 0; Name = $active.Name; Text = "$($active.Name) is on and up to date." } }
    if ($active) { return [pscustomobject]@{ State = 1; Name = $active.Name; Text = "$($active.Name) needs an update. We'll take care of it." } }
    if (-not $av.Count) { return [pscustomobject]@{ State = 1; Name = ''; Text = "We couldn't read your antivirus status." } }
    [pscustomobject]@{ State = 2; Name = ''; Text = "Your antivirus is turned off. Call $(Company) at $(Phone)." }
}

# ------------------------------------------------------------ actions
function Open-Target([string]$t) { try { Start-Process $t } catch { } }

function Show-Locked([string]$feature, [int]$need) {
    if ($need -ge 3) { Show-RemoteComplete; return }
    [void](Show-Dialog "Upgrade to $(Tier-Name $need)" "$feature is included with $(Tier-Name $need).`n`nCall $(Company) at $(Phone) to upgrade your plan.")
}

# ------------------------------------------------------------ walk-in trial (3.10.0)
function Is-Trial { (C 'Trial' '0') -eq '1' }
function Test-PublicLink([string]$u) { [bool]($u -match '^https://[^\s"<>]+$' -and $u -notmatch 'PASTE_') }
function Get-SignupLink([int]$plan) {
    if ($plan -ge 3) { return '' }   # Bliss Complete is sold in person only - phone number, never a link
    $k = @('PayLinkProtect', 'PayLinkPlus')[[math]::Max(1, $plan) - 1]
    $u = C $k ''
    if (Test-PublicLink $u) { $u } else { '' }
}
function Get-TrialPlan { $p = 1; [void][int]::TryParse((C 'TrialPlan' '1'), [ref]$p); [math]::Max(1, [math]::Min(3, $p)) }
function Get-TrialDaysLeft {
    try {
        $tj = Get-Content (Join-Path $env:ProgramData 'SWATPC\trial.json') -Raw -ErrorAction Stop | ConvertFrom-Json
        $d = 30; [void][int]::TryParse((C 'TrialDays' '30'), [ref]$d)
        $end = ([datetime]$tj.Start).Date.AddDays($d)
        return [int][math]::Max(0, [math]::Ceiling(($end - (Get-Date)).TotalDays))
    } catch { return -1 }
}
function Show-TrialLocked([string]$feature, [int]$need) {
    $plan = [math]::Min(2, [math]::Max($need, (Get-TrialPlan)))
    $link = Get-SignupLink $plan
    $msg = "$feature is not available in the trial version.`n`nIt's included with $(Tier-Name $need)$(if ($need -lt 3) { ' and up' }). Sign up any time to keep your protection after the trial, or call $(Company) at $(Phone)."
    if ($link) {
        $r = Show-Dialog 'Not available in the trial version' $msg @('Sign up', 'Not now')
        if ($r -eq 'Sign up') { Open-Target $link; Write-BillingEvent 2722 "Trial client opened the sign-up link for $(Tier-Name $plan) from the locked $feature button." }
    } else {
        [void](Show-Dialog 'Not available in the trial version' $msg)
    }
}

# ------------------------------------------------------------ account, repair, removal (3.10.0)
function Get-PortalLink { $u = C 'BillingPortalUrl' ''; if (Test-PublicLink $u) { $u } else { '' } }
function Start-SysTask([string]$name) {
    $code = 1
    try { $p = Start-Process schtasks.exe -ArgumentList "/run /tn `"$name`"" -WindowStyle Hidden -Wait -PassThru; $code = $p.ExitCode } catch { }
    $code -eq 0
}
function Open-MyAccount {
    $u = Get-PortalLink
    if ($u) { Open-Target $u; return }
    [void](Show-Dialog 'Your account' "To change your plan or payment method, call $(Company) at $(Phone).")
}
function Show-RepairConnection {
    # hidden on purpose (one click on the version number): repairs Level, never starts a support session
    if (Is-Trial) { [void](Show-Dialog "$(Brand)" "Version $(C 'Version' '')"); return }
    # 3.11.9: pause / play button (only when $(Company) asks: e.g. Bliss is in the way and the internet is down)
    $pauseLbl = "$([char]0x23F8) Pause Bliss"; $playLbl = "$([char]0x25B6) Turn Bliss back on"
    $pz = $null; try { $pz = Get-Content (Join-Path $env:ProgramData 'SWATPC\pause.json') -Raw -ErrorAction Stop | ConvertFrom-Json } catch { }
    $paused = $false; $byClient = $false; $untilTxt = ''
    if ($pz -and [string]$pz.Scope -eq 'all') {
        $paused = $true; $byClient = ([string]$pz.Source -eq 'client')
        if ($pz.Until) { try { $u = [datetime][string]$pz.Until; if ((Get-Date) -gt $u) { $paused = $false } else { $untilTxt = $u.ToString('h:mm tt dddd') } } catch { } }
    }
    $msg = "This repairs the background connection $(Company) uses to look after this computer. It does not start a support session."
    $btns = @('Repair')
    if (-not $paused) {
        $msg += "`n`nPause Bliss: only if $(Company) asks you to. It turns off $(Brand)'s website and program blocks for up to $(C 'ClientPauseHours' '24') hours, then turns them back on by itself. Windows' own antivirus stays on."
        $btns += $pauseLbl
    } elseif ($byClient) {
        $msg += "`n`n$(Brand) is PAUSED$(if ($untilTxt) { " until $untilTxt" }). Press $playLbl to turn it back on now."
        $btns += $playLbl
    } else {
        $msg += "`n`n$(Company) has paused $(Brand) on this computer for now. They will turn it back on."
    }
    $btns += 'Cancel'
    $r = Show-Dialog 'Repair connection' $msg $btns
    if ($r -eq 'Repair') {
        if (Start-SysTask 'SWAT PC Bliss Repair Connection') { Show-Toast 'Repairing the connection - this takes a minute or two.' 'info' }
        else { [void](Show-Dialog "Couldn't start the repair" "Please call $(Company) at $(Phone).") }
    } elseif ($r -eq $pauseLbl) {
        if (Start-SysTask 'SWAT PC Bliss Pause') { Show-Toast "$(Brand) paused. It turns itself back on in $(C 'ClientPauseHours' '24') hours." 'warn' }
        else { [void](Show-Dialog "Couldn't pause" "Please call $(Company) at $(Phone).") }
    } elseif ($r -eq $playLbl) {
        if (Start-SysTask 'SWAT PC Bliss Play') { Show-Toast "Turning $(Brand) back on - this takes a minute." 'info' }
        else { [void](Show-Dialog "Couldn't turn it back on" "Please call $(Company) at $(Phone).") }
    }
}
function Test-RemovalRequested { Test-Path (Join-Path $env:ProgramData 'SWATPC\removal-request.json') }
function Show-RemoveFlow {
    $co = Company; $ph = Phone
    if (Is-Trial) {
        $r = Show-Dialog 'End your free trial?' "This removes $(Brand) from your computer now. Windows' built-in antivirus stays on.`n`nIf you change your mind later, just call $co at $ph." @('Keep my trial', 'Remove') 'warn'
        if ($r -ne 'Remove') { return }
        if (Start-SysTask 'SWAT PC Bliss Remove') { Show-Toast "Removing $(Brand) - this takes about a minute. Thanks for trying it!" 'info' }
        else { [void](Show-Dialog "Couldn't remove it" "Please call $co at $ph and we'll take care of it.") }
        return
    }
    if (Test-RemovalRequested) {
        [void](Show-Dialog 'Removal already requested' "We got your request. Removal finishes once your plan is canceled in My account - usually within the hour.`n`nQuestions? Call $co at $ph.")
        return
    }
    $tier = Get-Tier
    $portal = Get-PortalLink
    $btns = @('Talk to us')
    if ($tier -ge 2 -and $portal) { $btns += 'Switch to a lower plan' }
    $btns += 'Continue'
    $msg = "Once it's removed, this computer no longer gets:`n- Daily security check-ups and Windows updates`n- Scam website and scam program blocking`n- Monthly tune-ups and drive health checks`n`nIf something isn't working for you, we'd like the chance to fix it."
    $r = Show-Dialog "Before you remove $(Brand)" $msg $btns
    switch ($r) {
        'Talk to us' {
            [void](Start-SysTask 'SWAT PC Bliss Talk To Us')
            if ($tier -ge 2 -and (C 'ChatUrl') -and (Is-Open)) { Open-Chat -NoPrompt } else { Show-Call }
            return
        }
        'Switch to a lower plan' { Open-Target $portal; return }
        'Continue' { }
        default { return }
    }
    $btns = @('Keep Bliss')
    if ($portal) { $btns += 'Open My account' }
    $btns += 'Request removal'
    $r = Show-Dialog "Remove $(Brand)?" "First, cancel your plan in My account. Removal finishes once your plan is canceled, usually within the hour.`n`nIf you ever want protection back, just call us - it takes a few minutes to set back up." $btns 'warn'
    switch ($r) {
        'Open My account' { Open-Target $portal }
        'Request removal' {
            if (Start-SysTask 'SWAT PC Bliss Remove') {
                [void](Show-Dialog 'Request sent' "Thanks - we've got your request. Once your plan is canceled in My account, $(Brand) removes itself, usually within the hour.$(if ($portal) { "`n`nHaven't canceled yet? Open My account any time from this panel." })")
            } else { [void](Show-Dialog "Couldn't send the request" "Please call $co at $ph and we'll take care of it.") }
        }
    }
}

function Open-Chat([switch]$NoPrompt) {
    $url = C 'ChatUrl' ''
    if (-not $url) { return }
    if (-not $NoPrompt -and -not (Is-Open)) {
        $r = Show-Dialog 'Chat is closed right now' "Our technicians are offline. You can still leave a message and we'll get back to you $(Next-Open).`n`nFor emergencies call $(Phone)." @('Leave a message', 'Cancel')
        if ($r -ne 'Leave a message') { return }
    }
    foreach ($e in @("${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe", "$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe")) {
        if (Test-Path $e) { Start-Process $e -ArgumentList "--app=`"$url`"", '--window-size=440,680'; return }
    }
    Open-Target $url
}

function Request-Remote {
    $msg = "A $(Company) technician will get your request and connect to your computer.`n`nWhen a window asks you to allow the connection, click Allow."
    if (-not (Is-Open)) { $msg += "`n`nWe're closed right now, so we'll connect $(Next-Open). For emergencies call $(Phone)." }
    $r = Show-Dialog 'Request remote help' $msg @('Send request', 'Cancel')
    if ($r -ne 'Send request') { return }
    $who = Who
    $sent = $false
    try {
        Write-EventLog -LogName Application -Source 'SWATPC Bliss' -EventId 5000 -EntryType Warning `
            -Message "Remote help requested by $who ($env:USERNAME) on $env:COMPUTERNAME" -ErrorAction Stop
        $sent = $true
    } catch { }
    if (Send-Ntfy "Remote help: $who ($env:COMPUTERNAME)" "$who is asking for remote help.`nComputer: $env:COMPUTERNAME`nPlan: $(Tier-Name (Get-Tier))`nOpen Level and connect, or tap a button below." 5 @('computer', 'sos') (Get-TechButtons)) { $sent = $true }
    Add-Content -Path (Join-Path $env:ProgramData 'SWATPC\events\requests.log') -Value ("{0}|{1}|{2}|{3}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $env:USERNAME, $who, $sent)
    if (-not $sent) {
        [void](Show-Dialog "We couldn't send your request" "Please call $(Company) at $(Phone) and we'll connect right away." @('OK') 'warn')
        return
    }
    $hasChat = [bool](C 'ChatUrl' '')
    if ($hasChat -and (Is-Open)) {
        [void](Show-Dialog 'Request sent' "Thanks! $(Company) has your request.`n`nA chat window will open next. Tell us about your problem there and a tech will be with you shortly.")
        Open-Chat -NoPrompt
    } else {
        $when = if ($hasChat -and -not (Is-Open)) { "We're closed right now, so a tech will reach out $(Next-Open). " } else { '' }
        [void](Show-Dialog 'Request sent' "Thanks! $(Company) has your request.`n`n$($when)Please keep your computer on. If it's urgent, call $(Phone).")
    }
}

function Find-CallingCard {
    $roots = @([Environment]::GetFolderPath('CommonDesktopDirectory'), [Environment]::GetFolderPath('DesktopDirectory'),
               [Environment]::GetFolderPath('CommonStartMenu'), [Environment]::GetFolderPath('StartMenu'))
    foreach ($r in $roots) {
        $l = Get-ChildItem $r -Filter '*.lnk' -Recurse -ErrorAction SilentlyContinue | Where-Object { $_.Name -like '*Calling Card*' } | Select-Object -First 1
        if ($l) { return $l.FullName }
    }
    foreach ($r in @(${env:ProgramFiles(x86)}, $env:ProgramFiles)) {
        foreach ($d in @(Get-ChildItem $r -Directory -ErrorAction SilentlyContinue | Where-Object { $_.Name -like '*Calling Card*' -or $_.Name -like '*LogMeIn Rescue*' })) {
            $f = Get-ChildItem $d.FullName -Filter '*CallingCard*.exe' -Recurse -ErrorAction SilentlyContinue | Select-Object -First 1
            if ($f) { return $f.FullName }
        }
    }
    $null
}
function Start-Rescue {
    $p = C 'CallingCardPath' ''
    if (-not $p -or -not (Test-Path $p)) { $p = Find-CallingCard }
    if ($p) { try { Start-Process $p; return } catch { } }
    $url = C 'RemoteHelpUrl' ''
    if ($url) { Open-Target $url; return }
    [void](Show-Dialog 'Session code' "Please call $(Company) at $(Phone) and we'll get you connected.")
}

function Show-Call {
    $m = "Phone: $(Phone)"
    if (C 'Hours') { $m += "`nHours: $(C 'Hours')" }
    if (-not (Is-Open)) { $m += "`n`nWe're closed right now. Leave a message and we'll call you back $(Next-Open)." }
    [void](Show-Dialog "Call $(Company)" $m)
}

function Show-StatusDetail {
    $m = ''
    $av = @(Get-Av)
    if (-not $av.Count) { $m += "No antivirus information available.`n" }
    foreach ($a in $av) {
        $s = if ($a.On) { 'On' } else { 'Off' }
        if ($a.On -and -not $a.Current) { $s += ' (needs update)' }
        $m += "$($a.Name): $s`n"
    }
    $m += "`nYour computer is monitored and maintained daily by $(Company).`nPlan: $(Tier-Name (Get-Tier))"
    [void](Show-Dialog 'Your protection' $m)
}

# ------------------------------------------------------------ panel (dark tiles - a mini version of the dashboard)
$W = 380; $M = 14; $IW = $W - 2 * $M
$script:shieldImg = @(
    (New-ShieldBitmap 44 ([System.Drawing.Color]::FromArgb(52, 211, 153)) $true),
    (New-ShieldBitmap 44 ([System.Drawing.Color]::FromArgb(251, 191, 36)) $false),
    (New-ShieldBitmap 44 ([System.Drawing.Color]::FromArgb(248, 113, 113)) $false)
)

$script:panel = New-Object System.Windows.Forms.Form
$P = $script:panel
$P.FormBorderStyle = 'None'
$P.ShowInTaskbar = $false
$P.TopMost = $true
$P.StartPosition = 'Manual'
$P.BackColor = $script:Bg
$P.KeyPreview = $true
$P.Text = (Brand)
Set-DoubleBuffer $P
$P.add_Deactivate({ $script:hiddenAt = Get-Date; $this.Hide() })
$P.add_KeyDown({ if ($_.KeyCode -eq 'Escape') { $this.Hide() } })

# tiles are painted on the form; labels sit on top
$script:tiles = New-Object System.Collections.ArrayList
$script:hoverKey = ''
function Add-Tile([int]$x, [int]$y, [int]$w, [int]$h, [string]$key, $fill) {
    [void]$script:tiles.Add(@{ Rect = (New-Object System.Drawing.Rectangle($x, $y, $w, $h)); Key = $key; Fill = $fill })
}
# The tiles are drawn ONCE into a background picture. Labels sit on top of it, so Windows never
# has to re-run tile drawing for each label (that made the panel take seconds to appear).
$script:bgKey = ''
function Update-PanelBg([switch]$Force) {
    $sz = $script:panel.ClientSize
    if ($sz.Width -lt 10 -or $sz.Height -lt 10) { return }
    $sig = "$($script:hoverKey)|$([bool]$script:scanProc)|$($sz.Width)x$($sz.Height)"
    if (-not $Force -and $sig -eq $script:bgKey) { return }
    $bmp = New-Object System.Drawing.Bitmap($sz.Width, $sz.Height)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.Clear($script:Bg)
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    foreach ($t in $script:tiles) {
        $c = $t.Fill
        if ($t.Key -and $t.Key -eq $script:hoverKey) { $c = $(if ($t.Key -in 'dash', 'scan') { $script:BlueHover } elseif ($t.Key -eq 'fixes') { $script:FixHover } else { $script:TileHover }) }
        if ($t.Key -eq 'scan' -and $script:scanProc) { $c = $script:Dim }
        $path = Get-RoundRect $t.Rect 12
        $b = New-Object System.Drawing.SolidBrush $c
        $g.FillPath($b, $path); $b.Dispose()
        if ($t.Key -notin 'dash', 'scan', 'fixes') { $pen = New-Object System.Drawing.Pen($script:Border, 1); $g.DrawPath($pen, $path); $pen.Dispose() }
        $path.Dispose()
    }
    $g.Dispose()
    $old = $script:panel.BackgroundImage
    $script:panel.BackgroundImage = $bmp
    if ($old) { $old.Dispose() }
    $script:bgKey = $sig
    Update-PanelBg
}
$P.BackgroundImageLayout = 'None'
function Key-At([System.Drawing.Point]$pt) {
    for ($i = $script:tiles.Count - 1; $i -ge 0; $i--) { $t = $script:tiles[$i]; if ($t.Key -and $t.Rect.Contains($pt)) { return $t.Key } }
    ''
}
function Set-Hover([string]$key) {
    if ($script:hoverKey -eq $key) { return }
    $script:hoverKey = $key
    Update-PanelBg
    Update-HelpInfo $key
}
$P.add_MouseMove({ Set-Hover (Key-At $_.Location) })
$P.add_MouseLeave({ if (-not $script:panel.ClientRectangle.Contains($script:panel.PointToClient([System.Windows.Forms.Cursor]::Position))) { Set-Hover '' } })
$P.add_MouseUp({ $k = Key-At $_.Location; if ($k) { Invoke-Key $k } })

function L([string]$text, $font, $color, [int]$x, [int]$y, [int]$w = 0, [int]$h = 0, [string]$key = '') {
    $l = New-Label $P $text $font $color $x $y $w $h
    if ($w -gt 0) { $l.AutoEllipsis = $true }
    if ($key) {
        $l.Tag = $key
        $l.Cursor = [System.Windows.Forms.Cursors]::Hand
        $l.add_Click({ Invoke-Key ([string]$this.Tag) })
        $l.add_MouseEnter({ Set-Hover ([string]$this.Tag) })
    }
    $l
}

function Open-Dashboard {
    $page = Join-Path $env:ProgramData 'SWATPC\Bliss\My Bliss Protection.html'
    if (Test-Path $page) { Open-Target $page }
    else { [void](Show-Dialog 'Almost ready' "Your dashboard is being prepared and will be ready after today's check-up.") }
}
function Invoke-Key([string]$k) {
    $tier = Get-Tier
    switch -Wildcard ($k) {
        'close'  { $script:panel.Hide() }
        'hero'   { $script:panel.Hide(); if ((Get-BillingAttention) -gt 0) { Show-BillingNow } else { Open-Dashboard } }
        'billing' { $script:panel.Hide(); Open-BillingLink (Get-BillingNotice) 'dashboard' }
        'scan'   { Start-UserScan }
        'dash'   { $script:panel.Hide(); Open-Dashboard }
        's_av'   {
            $script:panel.Hide()
            $pg = Join-Path $env:ProgramData 'SWATPC\Bliss\Threat History.html'
            if (Test-Path $pg) { Open-Target $pg } else { Open-Dashboard }
        }
        's_upd'  { $script:panel.Hide(); if ($script:rebootNeeded) { Start-UpdateRestart } else { Open-Dashboard } }
        'restart' { $script:panel.Hide(); Start-UpdateRestart }
        # dashboard page buttons (3.11.1)
        'cloudnow'  {
            if (Test-Cloud) {
                $cs = Get-CloudStatus
                if ([string]$cs.state -eq 'running') { Show-Toast 'Your backup is already running.' 'info' 5 }
                elseif ((Get-CloudMinutesSince ([string]$cs.lastSuccess)) -lt 10) { Show-Toast 'Your files were backed up a few minutes ago. Nothing new to send yet.' 'good' 6 }
                elseif (Send-CloudRequest @{ action = 'backup' }) { Show-Toast 'Backing up now. You can keep using your computer.' 'good' 6 }
            }
            break
        }
        'cloudfind' { if (Test-Cloud) { Show-CloudFind }; break }
        'clouddeleted' { if (Test-Cloud) { Show-CloudFind -Deleted }; break }
        'clouddrive' { Open-CloudDrive; break }
        'cloudopen' { if ($script:cloudWin -and -not $script:cloudWin.IsDisposed) { $script:cloudWin.Activate() } else { Show-CloudWindow }; break }
        'cloudtoggle-*' {
            if (Test-Cloud) {
                $fn = $k.Substring(12)
                $skip = @(@((Get-CloudStatus).skipped) | ForEach-Object { [string]$_ } | Where-Object { $_ -in 'Music', 'Videos', 'Downloads' })
                if ($skip -contains $fn) { $skip = @($skip | Where-Object { $_ -ne $fn }); $msg = "$fn will be backed up again, starting with the next backup." }
                else { $skip += $fn; $msg = "$fn won't be backed up anymore. Everything else stays protected." }
                if (Send-CloudRequest @{ action = 'folders'; skip = $skip }) { Show-Toast $msg 'good' 6; if ($script:cloudWin -and -not $script:cloudWin.IsDisposed) { $script:cloudSig = '' } }
            }
            break
        }
        's_bak'  { $script:panel.Hide(); if (Test-Cloud) { Show-CloudWindow } else { Open-Dashboard }; break }
        's_*'    { $script:panel.Hide(); Open-Dashboard }
        'up'     { $script:panel.Hide(); if (Is-Trial) { Show-TrialInfo } else { Show-TierInfo ([math]::Min(2, $tier + 1)) } }
        'chat'   { $script:panel.Hide(); if (Is-Trial) { Show-TrialLocked 'Live chat' 2 } elseif ($tier -lt 2) { Show-TierInfo 2 } else { Open-Chat } }
        'remote' { $script:panel.Hide(); if ((Is-Trial) -or $tier -lt 3) { Show-RemoteComplete } else { Request-Remote } }
        'call'   { $script:panel.Hide(); Show-Call }
        'site'   { $script:panel.Hide(); Open-Target (C 'Website') }
        'nums'   {
            $script:panel.Hide()
            $pg = Join-Path $env:ProgramData 'SWATPC\Bliss\Real Support Numbers.html'
            if (Test-Path $pg) { Open-Target $pg } else { [void](Show-Dialog 'Almost ready' "The list of verified support numbers will be ready after today's check-up.") }
        }
        'code'   { $script:panel.Hide(); Start-Rescue }
        'netfix' { $script:panel.Hide(); Start-NetFix }
        'fixes'  { $script:panel.Hide(); Show-Assistant }
        'assist' { $script:panel.Hide(); Show-Assistant }
        'ver'     { $script:panel.Hide(); Show-RepairConnection }
        'account' { $script:panel.Hide(); Open-MyAccount }
        'remove'  { $script:panel.Hide(); Show-RemoveFlow }
    }
}

function Tier-Short([int]$t) { if ($t -ge 3) { 'Complete' } elseif ($t -eq 2) { 'Plus' } else { 'Protect' } }
function Tier-Includes([int]$t) {
    switch ($t) {
        1 { "- Managed antivirus, kept up to date daily`n- Scam Defender (blocks scam & junk programs)`n- 10,000+ scam websites and pop-ups blocked`n- Help assistant with one-click fixes`n- Daily, weekly and monthly maintenance`n- Monthly protection report" }
        2 { "Everything in $(Tier-Name 1), plus:`n- Internet filter: blocks dangerous sites in every browser and app`n- Optional family filter (blocks adult sites)`n- Live chat with a technician" }
        3 { "Everything in $(Tier-Name 2), plus:`n- Remote help from a technician`n- No diagnostic fees`n- No in-shop labor charges`n- Priority on the repair bench" }
    }
}
# Complete is sold in person only: no online upgrade button anywhere, and no alert to SWAT PC from this card.
function Show-RemoteComplete {
    [void](Show-Dialog "Remote help is part of $(Tier-Name 3)" "Upgrade to $(Tier-Name 3) to get remote help whenever you need it, or call $(Company) at $(Phone) to set up a remote session. Some charges may apply." @('Close'))
}
function Show-TrialInfo {
    $p = Get-TrialPlan
    $left = Get-TrialDaysLeft
    $when = if ($left -gt 1) { "$left days left in your free trial." } elseif ($left -eq 1) { '1 day left in your free trial.' } elseif ($left -eq 0) { 'Your free trial has ended.' } else { 'You are using the free trial.' }
    $link = Get-SignupLink $p
    $msg = "$when`n`nThe trial includes:`n$(Tier-Includes 1)`n`nTo keep your protection, sign up for $(Tier-Name $p) (monthly, no contract), or call $(Company) at $(Phone)."
    if ($link) {
        $r = Show-Dialog "$(C 'PlanName' 'Bliss') free trial" $msg @('Sign up', 'Not now')
        if ($r -eq 'Sign up') { Open-Target $link; Write-BillingEvent 2722 "Trial client opened the sign-up link for $(Tier-Name $p) from the tray." }
    } else { [void](Show-Dialog "$(C 'PlanName' 'Bliss') free trial" $msg) }
}
function Show-TierInfo([int]$t) {
    $cur = Get-Tier
    if ($t -eq $cur) {
        [void](Show-Dialog "Your plan: $(Tier-Name $t)" "$(Tier-Includes $t)`n`nThank you for choosing $(Company)!")
    } elseif ($t -ge 3) {
        [void](Show-Dialog (Tier-Name 3) "$(Tier-Includes 3)`n`nAsk us about $(Tier-Name 3): $(Phone)" @('Close'))
    } elseif ($t -gt $cur) {
        $r = Show-Dialog "Upgrade to $(Tier-Name $t)" "$(Tier-Includes $t)`n`nCall $(Company) at $(Phone) to upgrade. We switch your plan the same day." @("Call $(Company)", 'Not now')
        if ($r -like 'Call*') { Show-Call }
    } else {
        [void](Show-Dialog (Tier-Name $t) "$(Tier-Includes $t)`n`nYour plan, $(Tier-Name $cur), already includes all of this.")
    }
}

# ---- fit the panel to the screen (small or zoomed laptop screens): 0 = full layout ... 4 = most compact
$nTiles = 3 + [int]((C 'WebProtection' '1') -eq '1') + [int][bool](C 'WebFilterService') + 4
if ($nTiles % 2) { $nTiles-- }
$avail = [System.Windows.Forms.Screen]::PrimaryScreen.WorkingArea.Height - 24
function Get-PanelEst([int]$lvl, [int]$n) {
    $rows = [math]::Ceiling($n / 2)
    $h = 66 + 88 + 18 + $rows * 56 + 2 + 52 + 18 + 86 + 64 + 40 + 58 + 40 + 24
    if ($lvl -ge 1) { $h -= 54 }
    if ($lvl -ge 2) { $h -= 8 * $rows + 12 }
    if ($lvl -ge 3) { $h -= 50 }
    if ($lvl -ge 4) { $h -= 52 }
    $h
}
$script:compact = 0
while ($script:compact -lt 4 -and (Get-PanelEst $script:compact $nTiles) -gt $avail) { $script:compact++ }

# ---- header
[void](L (Company) (Font 'Segoe UI Semibold' 14) $script:Ink 16 12)
$script:hdrSub = L '' (Font 'Segoe UI' 8.5) $script:Muted 18 40 0 0 'ver'
$script:upChip = L "$([char]0x2191) Upgrade" (Font 'Segoe UI Semibold' 8.5) $script:Violet 0 40 0 0 'up'
[void](L ([string][char]0xE711) (Font 'Segoe MDL2 Assets' 10) $script:Muted ($W - 34) 16 0 0 'close')

# ---- hero status
$y = 66
$heroH = if ($script:compact -ge 2) { 64 } else { 76 }
Add-Tile $M $y $IW $heroH 'hero' $script:Tile
$script:cardIcon = New-Object System.Windows.Forms.PictureBox
$script:cardIcon.SetBounds(($M + 14), ($y + [int](($heroH - 44) / 2)), 44, 44)
$script:cardIcon.SizeMode = 'Zoom'
$script:cardIcon.BackColor = [System.Drawing.Color]::Transparent
$script:cardIcon.Tag = 'hero'
$script:cardIcon.Cursor = [System.Windows.Forms.Cursors]::Hand
$script:cardIcon.add_Click({ Invoke-Key 'hero' })
$script:cardIcon.add_MouseEnter({ Set-Hover 'hero' })
$P.Controls.Add($script:cardIcon)
$script:cardTitle = L '' (Font 'Segoe UI Semibold' 12.5) $script:Ink ($M + 68) ($y + 13) 0 0 'hero'
$script:cardSub = L '' (Font 'Segoe UI' 8.5) $script:Muted ($M + 69) ($y + 40) ($IW - 69 - 108) 32 'hero'
$script:cardSub.AutoEllipsis = $false
# Scan now button (top-right of the status tile)
$sy = $y + [int](($heroH - 32) / 2)
Add-Tile ($W - $M - 104) $sy 92 32 'scan' $script:Blue
$script:scanBtn = L "Scan now" (Font 'Segoe UI Semibold' 9) $script:White ($W - $M - 104) $sy 92 32 'scan'
$script:scanBtn.TextAlign = 'MiddleCenter'
$y += $heroH + 12

# ---- protection tiles (2 columns)
[void](L 'PROTECTION' (Font 'Segoe UI Semibold' 7.5) $script:Green ($M + 2) $y)
$y += 18
# Cloud backup sits on the first row, next to Antivirus: it changes hour to hour, so it should always be in view.
# On small screens the less urgent tiles (Last check-up, Smart App Control) are the ones left out, never Cloud backup.
$names = [ordered]@{ av = 'Antivirus'; bak = 'Cloud backup'; fw = 'Firewall'; scam = 'Scam Defender' }
if ((C 'WebProtection' '1') -eq '1') { $names['sites'] = 'Scam websites' }
if (C 'WebFilterService') { $names['web'] = 'Web filtering' }
$names['upd'] = 'Windows updates'
if ($script:compact -lt 3) { $names['tune'] = 'Last check-up'; $names['sac'] = 'Smart App Control' }
if ($names.Count % 2) { if ($names.Contains('sac')) { $names.Remove('sac') } elseif ($names.Contains('tune')) { $names.Remove('tune') } else { $names['tune'] = 'Last check-up' } }
$tw = [int](($IW - 8) / 2); $th = 48; $gap = 8
if ($script:compact -ge 2) { $th = 42; $gap = 6 }
$script:checks = [ordered]@{}
$i = 0
foreach ($k in $names.Keys) {
    $x = $M + ($i % 2) * ($tw + 8); $ty = $y + [math]::Floor($i / 2) * ($th + $gap)
    Add-Tile $x $ty $tw $th "s_$k" $script:Tile
    $o = if ($th -lt 48) { -3 } else { 0 }
    $dotLbl = L ([string][char]0x25CF) (Font 'Segoe UI' 10) $script:Dim ($x + 10) ($ty + 13 + $o) 0 0 "s_$k"
    [void](L $names[$k] (Font 'Segoe UI' 8) $script:Muted ($x + 28) ($ty + 7 + $o) ($tw - 34) 16 "s_$k")
    $val = L '' (Font 'Segoe UI Semibold' 9.5) $script:Ink ($x + 28) ($ty + 23 + $o) ($tw - 34) 20 "s_$k"
    $script:checks[$k] = @{ Icon = $dotLbl; Value = $val }
    $i++
}
$y += [math]::Ceiling($i / 2) * ($th + $gap) + 2

function Set-Check($row, [int]$state, [string]$value) {
    if (-not $row) { return }   # tile not shown in the compact layout
    switch ($state) {
        0       { $row.Icon.ForeColor = $script:Green }
        1       { $row.Icon.ForeColor = $script:Amber }
        2       { $row.Icon.ForeColor = $script:Red }
        default { $row.Icon.ForeColor = $script:Dim }
    }
    $row.Value.Text = $value
    $row.Value.ForeColor = $(if ($state -eq 2) { $script:Red } elseif ($state -lt 0) { $script:Muted } else { $script:Ink })
}

# ---- dashboard button (on very small screens the status tile opens the dashboard instead)
if ($script:compact -lt 4) {
    Add-Tile $M $y $IW 40 'dash' $script:Blue
    $db = L "Open my dashboard  $([char]0x203A)" (Font 'Segoe UI Semibold' 10) $script:White $M $y $IW 40 'dash'
    $db.TextAlign = 'MiddleCenter'
    $y += 52
}

# ---- help tiles
[void](L 'GET HELP' (Font 'Segoe UI Semibold' 7.5) $script:Blue ($M + 2) $y)
$y += 18
$helpKeys = @()
if (C 'ChatUrl') { $helpKeys += 'chat' }
$helpKeys += 'remote'
if (Phone) { $helpKeys += 'call' }
$hw = [int](($IW - 8 * ($helpKeys.Count - 1)) / $helpKeys.Count); $hh = 78
$hd = 0; if ($script:compact -ge 1) { $hh = 64; $hd = -7 }
$script:rows = @{}
$x = $M
foreach ($k in $helpKeys) {
    Add-Tile $x $y $hw $hh $k $script:Tile
    $g = L '' (Font 'Segoe MDL2 Assets' 17) $script:Blue $x ($y + 10 + [int]($hd / 2)) $hw 28 $k
    $g.TextAlign = 'MiddleCenter'
    $tl = L '' (Font 'Segoe UI Semibold' 9.5) $script:Ink $x ($y + 39 + $hd) $hw 20 $k
    $tl.TextAlign = 'MiddleCenter'
    $sl = L '' (Font 'Segoe UI' 8) $script:Muted $x ($y + 57 + $hd) $hw 16 $k
    $sl.TextAlign = 'MiddleCenter'
    $script:rows[$k] = @{ Glyph = $g; Title = $tl; Sub = $sl }
    $x += $hw + 8
}
$y += $hh + 8
# ---- second row: two wider tiles (icon left, title + short line right)
$tw = [int](($IW - 8) / 2); $th = 56
$x = $M
foreach ($t in @(
        @{ K = 'nums';   G = 0xE717; T = 'Support numbers'; S = 'Verified numbers'; C = $script:Green },
        @{ K = 'netfix'; G = 0xE701; T = 'Internet fix';    S = 'Fix it in one click';  C = $script:Blue })) {
    Add-Tile $x $y $tw $th $t.K $script:Tile
    $g = L ([string][char]$t.G) (Font 'Segoe MDL2 Assets' 15) $t.C ($x + 12) ($y + 14) 28 28 $t.K
    $g.TextAlign = 'MiddleCenter'
    [void](L $t.T (Font 'Segoe UI Semibold' 9.5) $script:Ink ($x + 46) ($y + 10) ($tw - 54) 20 $t.K)
    [void](L $t.S (Font 'Segoe UI' 8) $script:Muted ($x + 46) ($y + 29) ($tw - 54) 16 $t.K)
    $x += $tw + 8
}
$y += $th + 8
$script:helpInfo = L '' (Font 'Segoe UI' 8.5) $script:Muted ($M + 4) $y ($IW - 8) 34
$script:helpInfo.AutoEllipsis = $false
$script:helpText = @{}
$script:helpDefault = ''
function Update-HelpInfo([string]$key) {
    if ($script:helpText.ContainsKey($key)) { $script:helpInfo.Text = $script:helpText[$key]; $script:helpInfo.ForeColor = $script:Ink }
    else { $script:helpInfo.Text = $script:helpDefault; $script:helpInfo.ForeColor = $script:Muted }
}
if ($script:compact -ge 1) { $script:helpInfo.Visible = $false } else { $y += 40 }
# ---- help assistant button (full width, filled like the dashboard button)
$script:FixFill = Hex '#7C5CF6'; $script:FixHover = Hex '#9278F8'
Add-Tile $M $y $IW 44 'fixes' $script:FixFill
$fb = L "Something wrong? Fix it now  $([char]0x203A)" (Font 'Segoe UI Semibold' 10.5) $script:White $M $y $IW 44 'fixes'
$fb.TextAlign = 'MiddleCenter'
$y += 44 + 12

# ---- footer
$sep = New-Object System.Windows.Forms.Panel
$sep.SetBounds($M, $y, $IW, 1)
$sep.BackColor = $script:Border
$P.Controls.Add($sep)
$y += 10
$site = C 'Website' ''
$script:webLink = L (($site -replace '^https?://', '') -replace '^www\.', '' -replace '/$', '') (Font 'Segoe UI Semibold' 8.5) $script:Blue ($M + 2) $y 0 0 'site'
$script:webLink.Visible = [bool]$site
$script:codeLink = L 'Have a session code?' (Font 'Segoe UI' 8.5) $script:Muted 0 $y 0 0 'code'
$script:codeLink.Left = $W - $M - 2 - $script:codeLink.PreferredWidth
$y += 24
$script:acctLink = L 'My account' (Font 'Segoe UI Semibold' 8.5) $script:Blue ($M + 2) $y 0 0 'account'
$script:removeLink = L 'Remove Bliss' (Font 'Segoe UI' 8.5) $script:Dim 0 $y 0 0 'remove'
$script:removeLink.Left = $W - $M - 2 - $script:removeLink.PreferredWidth
$P.ClientSize = New-Object System.Drawing.Size($W, ($y + 30))
Set-Rounded $P 16
Update-PanelBg -Force
try { $P.Opacity = 0; $P.Left = -5000; $P.Show(); $P.Refresh(); $P.Hide(); $P.Opacity = 1 } catch { }

function Set-RowText($row, [int]$glyph, [string]$title, [string]$sub, $subColor, [bool]$locked) {
    $row.Glyph.Text = [string][char]$glyph
    $row.Glyph.ForeColor = $(if ($locked) { $script:Dim } else { $script:Blue })
    $row.Title.Text = $title
    $row.Title.ForeColor = $(if ($locked) { $script:Muted } else { $script:Ink })
    $row.Sub.Text = $sub
    $row.Sub.ForeColor = $subColor
}

function Update-Panel {
    Load-Config
    $tier = Get-Tier
    $script:hdrSub.Text = "$(Tier-Name $tier)$($script:Dot)v$(C 'Version' '')"
    if (Is-Trial) {
        $tl = Get-TrialDaysLeft
        $script:hdrSub.Text = "$(C 'PlanName' 'Bliss') free trial$($script:Dot)$(if ($tl -gt 1) { "$tl days left" } elseif ($tl -eq 1) { '1 day left' } elseif ($tl -eq 0) { 'ended' } else { "v$(C 'Version' '')" })"
    }
    $script:acctLink.Visible = (-not (Is-Trial)) -and [bool](Get-PortalLink)
    $script:removeLink.Text = if (Is-Trial) { 'End trial and remove' } else { 'Remove Bliss' }
    $script:removeLink.Left = $script:W - $script:M - 2 - $script:removeLink.PreferredWidth
    $script:upChip.Visible = ($tier -lt 2) -or (Is-Trial)
    $script:upChip.Left = $script:hdrSub.Left + $script:hdrSub.PreferredWidth + 6

    $st = Get-StateCached
    $script:cardTitle.Text = switch ($st.State) { 0 { "You're protected" } 1 { "We're on it" } 2 { 'Protection is off' } }
    $script:cardTitle.ForeColor = $(switch ($st.State) { 0 { $script:Ink } 1 { $script:Amber } 2 { $script:Red } })
    $script:cardIcon.Image = $script:shieldImg[$st.State]
    $script:cardSub.Text = $st.Text

    $s = $null
    try { $s = Get-Content (Join-Path $env:ProgramData 'SWATPC\status.json') -Raw -ErrorAction Stop | ConvertFrom-Json } catch { }
    if ($st.State -eq 0) { Set-Check $script:checks['av'] 0 $(if ($st.Name -like '*Defender*') { 'Defender' } else { $st.Name }) }
    elseif ($st.State -eq 1) { Set-Check $script:checks['av'] 1 "We're on it" }
    else { Set-Check $script:checks['av'] 2 'Off' }
    if ($s) {
        if ($s.Firewall -eq 'On') { Set-Check $script:checks['fw'] 0 'On' } elseif ($s.Firewall -eq 'Off') { Set-Check $script:checks['fw'] 2 'Off' } else { Set-Check $script:checks['fw'] -1 'Checking' }
        if ($s.ScamBlocking) { Set-Check $script:checks['scam'] 0 $(if ($s.BlockListVersion) { "On $([char]0x00B7) v$($s.BlockListVersion)" } else { 'On' }) } else { Set-Check $script:checks['scam'] 1 'Setting up' }
        if ($script:checks.Contains('web')) { if ($s.WebFilter -eq 'On') { Set-Check $script:checks['web'] 0 'On' } else { Set-Check $script:checks['web'] 2 'Off' } }
        if ($script:checks.Contains('sites')) {
            $ws = 0; [void][int]::TryParse([string]$s.WebSites, [ref]$ws)
            if ($ws -gt 0) { Set-Check $script:checks['sites'] 0 ('{0:N0} blocked' -f $ws) } else { Set-Check $script:checks['sites'] 1 'Setting up' }
        }
        if ($script:checks.Contains('sac')) {
            switch ([string]$s.SmartAppControl) { 'On' { Set-Check $script:checks['sac'] 0 'On' } 'Evaluation' { Set-Check $script:checks['sac'] 1 'Learning' } default { Set-Check $script:checks['sac'] -1 'Off' } }
        }
        $script:rebootNeeded = [bool]$s.RebootNeeded
        if ($s.RebootNeeded) { Set-Check $script:checks['upd'] 1 'Restart to finish' }
        elseif ($s.LastUpdate) { Set-Check $script:checks['upd'] 0 'Up to date' }
        elseif ($s.UpdatesOn) { Set-Check $script:checks['upd'] 0 'On' }
        else { Set-Check $script:checks['upd'] 1 'Turned off' }
        $bs = -1; [void][int]::TryParse([string]$s.BackupState, [ref]$bs)
        if ($s.Backup) { Set-Check $script:checks['bak'] $bs ([string]$s.Backup) } else { Set-Check $script:checks['bak'] -1 'Not monitored' }
        if (Test-Cloud) { $cs = Get-CloudStatus; Set-Check $script:checks['bak'] (Get-CloudLevel $cs) (Get-CloudShort $cs) }
        $when = [datetime]::MinValue
        if ([datetime]::TryParse([string]$s.Updated, [ref]$when)) {
            $days = ((Get-Date).Date - $when.Date).Days
            $txt = if ($days -le 0) { "Today $($when.ToString('h:mm tt'))" } elseif ($days -eq 1) { 'Yesterday' } else { "$days days ago" }
            Set-Check $script:checks['tune'] $(if ($days -le 2) { 0 } else { 1 }) $txt
        } else { Set-Check $script:checks['tune'] -1 'Scheduled' }
        if ($s.TuneupActive) { $td = 0; [void][int]::TryParse([string]$s.TuneupDone, [ref]$td); Set-Check $script:checks['tune'] 0 "Tune-up $td of 5" }
        if ($s.Health -eq 'Red' -and $st.State -eq 0) { $script:cardTitle.Text = "Protected - we're on it"; $script:cardTitle.ForeColor = $script:Amber }
        elseif ($s.Health -eq 'Amber' -and $st.State -eq 0) { $script:cardSub.Text = "$($st.Text) A few items need attention." }
    } else {
        foreach ($k in @($script:checks.Keys)) { if ($k -ne 'av') { Set-Check $script:checks[$k] -1 'Waiting' } }
    }

    # payment / trial attention (3.10.0): protection is still on, so only the wording + color change
    $att = 0; try { $att = Get-BillingAttention } catch { }
    if ($att -gt 0 -and $st.State -eq 0) {
        $bn = Get-BillingNotice
        $script:cardTitle.Text = 'Needs attention'
        $script:cardTitle.ForeColor = $(if ($att -ge 2) { $script:Red } else { $script:Amber })
        $script:cardIcon.Image = $script:shieldImg[$att]
        $script:cardSub.Text = if ([string]$bn.Mode -eq 'billing') { 'Payment needs attention - your protection is still on. Click here to update.' } elseif ([string]$bn.Mode -eq 'trial-expired') { 'Your free trial has ended - your protection is still on for now. Click here to sign up.' } elseif ([string]$bn.Mode -eq 'plan-ended') { "Your plan has ended - call $(Phone) to keep your protection." } else { 'Your free trial ends soon - your protection is still on. Click here to sign up.' }
    }

    # help tiles + their details
    $open = Is-Open
    $closeAt = Fmt-Time (Get-Time 'CloseTime' '17:00')
    $script:helpText = @{}
    if ($script:rows.ContainsKey('chat')) {
        if (Is-Trial) {
            Set-RowText $script:rows['chat'] 0xE72E 'Chat' 'Not in trial' $script:Violet $true
            $script:helpText['chat'] = "Live chat is not available in the trial version. Click to see sign-up options."
        } elseif ($tier -lt 2) {
            Set-RowText $script:rows['chat'] 0xE72E 'Chat' (Tier-Short 2) $script:Violet $true
            $script:helpText['chat'] = "Live chat with a technician is included with $(Tier-Name 2). Click to see upgrade options."
        } elseif ($open) {
            Set-RowText $script:rows['chat'] 0xE8BD 'Chat' "$([char]0x25CF) Online" $script:Green $false
            $script:helpText['chat'] = "Chat with a $(Company) technician. Online now until $closeAt."
        } else {
            Set-RowText $script:rows['chat'] 0xE8BD 'Chat' 'Closed' $script:Muted $false
            $script:helpText['chat'] = "Chat is closed. Leave a message and we'll reply $(Next-Open)."
        }
    }
    if (Is-Trial) {
        Set-RowText $script:rows['remote'] 0xE72E 'Remote' 'Not in trial' $script:Violet $true
        $script:helpText['remote'] = "Remote help is part of $(Tier-Name 3). Click for details."
    } elseif ($tier -lt 3) {
        Set-RowText $script:rows['remote'] 0xE72E 'Remote' (Tier-Short 3) $script:Violet $true
        $script:helpText['remote'] = "Remote help is part of $(Tier-Name 3). Click for details."
    } else {
        Set-RowText $script:rows['remote'] 0xE7F4 'Remote' 'Request help' $script:Muted $false
        $script:helpText['remote'] = "A technician connects to your screen and fixes it while you watch."
    }
    if ($script:rows.ContainsKey('call')) {
        Set-RowText $script:rows['call'] 0xE717 'Contact' (Phone) $script:Muted $false
        $h = C 'Hours'
        $script:helpText['call'] = "Call $(Company) at $(Phone)$(if ($h) { "$($script:Dot)$h" })."
    }
    $script:helpText['nums'] = "Verified phone numbers for Microsoft, HP, Apple, your bank and more. Use these, never a number from a pop-up."
    $script:helpText['s_av'] = 'Click to see every threat Defender has found on this computer.'
    $script:helpText['fixes'] = "Tell us what's wrong and we'll try to fix it right now: printer, internet, slow computer, sound and more."
    $script:helpText['netfix'] = "Internet not working? Resets your network settings in about a minute. Your files and protection aren't affected."
    $script:helpDefault = if ($open) { "$([char]0x25CF) Technicians are available now until $closeAt." } else { "We're closed right now. Back $(Next-Open)." }
    Update-HelpInfo $script:hoverKey
    $script:codeLink.Visible = ($tier -ge 3)
}

function Show-Panel {
    Update-Panel
    $script:hoverKey = ''
    $wa = [System.Windows.Forms.Screen]::FromPoint([System.Windows.Forms.Cursor]::Position).WorkingArea
    $script:panel.Left = $wa.Right - $script:panel.Width - 12
    $script:panel.Top = [math]::Max($wa.Top + 8, $wa.Bottom - $script:panel.Height - 12)
    $script:panel.Opacity = 0
    $script:panel.Show()
    $script:panel.Refresh()
    [System.Windows.Forms.Application]::DoEvents()
    $script:panel.Opacity = 1
    $script:panel.Activate()
}

# ------------------------------------------------------------ scan now
$script:scanProc = $null
$script:scanKind = 'quick'
function Start-UserScan {
    if ($script:scanProc) { [void](Show-Dialog 'Scan in progress' "A $($script:scanKind) scan is already running. We'll let you know when it's done."); return }
    $st = Get-State
    $mp = Join-Path $env:ProgramFiles 'Windows Defender\MpCmdRun.exe'
    if ($st.Name -notlike '*Defender*' -or -not (Test-Path $mp)) {
        [void](Show-Dialog 'Scans run automatically' "Your computer is protected by $($st.Name), which scans on its own schedule. If something seems wrong, contact $(Company) at $(Phone).")
        return
    }
    $script:panel.Hide()
    $pick = Show-Dialog 'Scan my computer' "Quick scan: checks the places viruses usually hide. Takes a few minutes.`n`nFull scan: checks every file on the computer. Can take an hour or more, and the computer may feel slower while it runs. Good if something seems wrong.`n`nYou can keep using your computer either way." @('Quick scan', 'Full scan', 'Cancel')
    if ($pick -notin 'Quick scan', 'Full scan') { return }
    $script:scanKind = if ($pick -eq 'Full scan') { 'full' } else { 'quick' }
    $type = if ($script:scanKind -eq 'full') { 2 } else { 1 }
    try {
        $script:scanProc = Start-Process -FilePath $mp -ArgumentList "-Scan -ScanType $type" -WindowStyle Hidden -PassThru
    } catch {
        $script:scanProc = $null
        [void](Show-Dialog "Couldn't start the scan" "Please try again later, or contact $(Company) at $(Phone).")
        return
    }
    $script:scanStarted = Get-Date
    $script:scanBtn.Text = 'Scanning...'
    Update-PanelBg
    $startMsg = if ($script:scanKind -eq 'full') { "Full virus scan started. This can take an hour or more - keep using your computer, and we'll let you know when it's done." } else { 'Quick virus scan started. This usually takes a few minutes - keep using your computer as normal.' }
    try { Show-Toast $startMsg 'info' 8 } catch { }
    $script:scanTimer = New-Object System.Windows.Forms.Timer
    $script:scanTimer.Interval = 3000
    $script:scanTimer.add_Tick({
        if (-not $script:scanProc.HasExited) { return }
        $script:scanTimer.Stop()
        $code = $script:scanProc.ExitCode
        $mins = [math]::Max(1, [math]::Round(((Get-Date) - $script:scanStarted).TotalMinutes))
        $script:scanProc = $null
        $script:scanBtn.Text = 'Scan now'
        Update-PanelBg
        try { Add-Content -Path (Join-Path $env:ProgramData 'SWATPC\events\scans.log') -Value ("{0}|{3}|{1}|{2}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $code, $env:USERNAME, $script:scanKind) } catch { }
        if ($code -eq 0) {
            [void](Show-Dialog 'Scan complete' "No threats found. Your computer is clean.`n`n($((Get-Culture).TextInfo.ToTitleCase($script:scanKind)) scan, about $mins min.)")
        } elseif ($code -eq 2) {
            try { Write-EventLog -LogName Application -Source 'SWATPC Bliss' -EventId 3000 -EntryType Error -Message "Customer-run $($script:scanKind) scan found threats on $env:COMPUTERNAME ($env:USERNAME). Defender handled them." -ErrorAction Stop } catch { }
            [void](Show-Dialog 'Scan complete' "Windows Defender found something and took care of it.`n`n$(Company) has been notified and will check on your computer. There's nothing you need to do." @('OK') 'warn')
        } else {
            [void](Show-Dialog 'Scan stopped' "The scan didn't finish (code $code). Your computer is still protected. Try again later, or contact $(Company) at $(Phone).")
        }
    })
    $script:scanTimer.Start()
}

# ------------------------------------------------------------ internet quick fix
# Starts the "SWAT PC Bliss Net Fix" task (runs as SYSTEM; users are only allowed to start it)
$script:fixTimer = $null
function Start-NetFix {
    if ($script:fixTimer) { [void](Show-Dialog 'Already working on it' "Internet quick fix is running. We'll let you know when it's done."); return }
    $r = Show-Dialog 'Internet quick fix' "This resets your network settings to fix the most common internet problems. It takes about a minute, and your connection may drop for a moment.`n`nYour files, programs and protection aren't affected." @('Fix my internet', 'Cancel')
    if ($r -ne 'Fix my internet') { return }
    $script:fixStart = Get-Date
    $code = 1
    try { $p = Start-Process schtasks.exe -ArgumentList '/run /tn "SWAT PC Bliss Net Fix"' -WindowStyle Hidden -Wait -PassThru; $code = $p.ExitCode } catch { }
    if ($code -ne 0) {
        [void](Show-Dialog "Couldn't start the fix" "Please restart your computer and try again. Still no internet? Call $(Company) at $(Phone)." @('OK') 'warn')
        return
    }
    try { Show-Toast 'Fixing your internet connection. This takes about a minute...' 'info' 8 } catch { }
    $script:fixFile = Join-Path $env:ProgramData 'SWATPC\netfix.json'
    $script:fixTimer = New-Object System.Windows.Forms.Timer
    $script:fixTimer.Interval = 2000
    $script:fixTimer.add_Tick({
        $j = $null
        try { $j = Get-Content $script:fixFile -Raw -ErrorAction Stop | ConvertFrom-Json } catch { }
        $fresh = $false
        if ($j) { try { $fresh = ([datetime]$j.At) -ge $script:fixStart.AddSeconds(-5) } catch { } }
        $timedOut = ((Get-Date) - $script:fixStart).TotalMinutes -gt 6
        if (-not $timedOut -and -not ($fresh -and $j.Status -in 'ok', 'fail')) { return }
        $script:fixTimer.Stop(); $script:fixTimer = $null
        if ($fresh -and $j.Status -eq 'ok') { [void](Show-Dialog 'Internet quick fix' $j.Message) }
        elseif ($fresh -and $j.Status -eq 'fail') { [void](Show-Dialog 'Still no internet' $j.Message @('OK') 'warn') }
        else { [void](Show-Dialog 'Internet quick fix' "The fix is taking longer than expected. Try restarting your computer. Still no internet? Call $(Company) at $(Phone)." @('OK') 'warn') }
    })
    $script:fixTimer.Start()
}

# ------------------------------------------------------------ help assistant (chat-style self-help)
# Matches what the client types to a known problem and offers a safe, built-in fix. Only the fixes
# listed here can run; nothing typed is ever run. Admin fixes go through their own SYSTEM tasks.
$script:topics = [ordered]@{
    scam = @{
        K = @('called me', 'someone called', 'they called', 'phone call', 'gift card', 'call this number', 'call the number', 'microsoft called', 'apple called', 'amazon called', 'bank called', 'refund', 'remote access', 'let someone', 'let him', 'let them', 'locked my computer', 'hacker', 'hacked', 'scam')
        Kind = 'scam'; Label = 'possible scam' }
    printer = @{
        K = @('print', 'spooler', 'ink', 'toner', 'paper jam')
        Kind = 'admin'; Task = 'SWAT PC Bliss Fix Printer'; File = 'fix-printer.json'; Min = 12; Label = 'printer'; Btn = 'Fix my printer'
        Intro = "Sounds like a printer problem. The most common fix is restarting the Windows printing service and clearing out stuck print jobs. It takes about 30 seconds."
        Next = "Let's try the printer itself: turn it off, wait 30 seconds, and turn it back on. If it's a Wi-Fi printer, check its screen to make sure it's connected to the same Wi-Fi as this computer." }
    internet = @{
        K = @('internet', 'wifi', 'wi-fi', 'wireless', 'online', 'offline', 'network', 'connection', 'connect', 'router', 'modem', 'website', 'web page', 'webpage', 'browse', 'no signal')
        Kind = 'admin'; Task = 'SWAT PC Bliss Net Fix'; File = 'netfix.json'; Min = 6; Label = 'internet'; Btn = 'Fix my internet'
        Intro = "Let's fix your internet. I'll reset your network settings, which fixes most connection problems. It takes about a minute, and your connection may drop for a moment. Your files and protection aren't affected."
        Next = "Try restarting your modem and router: unplug both for 30 seconds, plug them back in, and give them 3 minutes. If phones and other devices in your home are offline too, the problem is your internet provider." }
    slow = @{
        K = @('slow', 'sluggish', 'lag', 'freez', 'takes forever', 'not responding', 'hang', 'spinning', 'fan', 'overheat', 'storage', 'space', 'disk', 'hard drive', 'drive', 'performance', 'crash', 'memory')
        Kind = 'admin'; Task = 'SWAT PC Bliss Checkup'; File = 'fix-checkup.json'; Min = 4; Label = 'slow computer'; Btn = 'Check my computer'
        Intro = "Let's find out what's slowing it down. I'll check your drive's health, free space, memory and what's running right now, and clean up temporary files. It takes about 30 seconds, and none of your personal files are touched."
        Next = "Restart the computer (Start, then Power, then Restart). That alone clears up a lot of slowness. If it's still slow afterward, a technician can take a deeper look." }
    updates = @{
        K = @('update', 'updating', 'upgrade', 'windows update')
        Kind = 'admin'; Task = 'SWAT PC Bliss Fix Updates'; File = 'fix-updates.json'; Min = 5; Label = 'Windows Update'; Btn = 'Reset Windows Update'
        Intro = "Windows Update stuck or failing? I can reset it so it starts fresh. This takes a minute or two, and updates will download again in the background."
        Next = "Restart your computer, then give Windows Update about an hour to catch up. Keep the computer plugged in and turned on." }
    sound = @{
        K = @('sound', 'audio', 'speaker', 'volume', 'hear', 'mute', 'headphone', 'headset', 'noise')
        Kind = 'admin'; Task = 'SWAT PC Bliss Fix Sound'; File = 'fix-sound.json'; Min = 3; Label = 'sound'; Btn = 'Fix my sound'
        Intro = "Let's get your sound back. I'll restart the Windows sound service, which fixes most sound problems. It takes a few seconds."
        Next = "Click the speaker icon by the clock and check that the volume is up, it isn't muted, and the right speaker is picked (click the arrow next to the volume slider). Bluetooth headphones? Turn them off and back on." }
    desktop = @{
        K = @('taskbar', 'start menu', 'start button', 'desktop', 'icons', 'explorer', 'frozen', 'stuck screen', 'search bar')
        Kind = 'explorer'; Label = 'taskbar / desktop'; Btn = 'Restart the taskbar'
        Intro = "I can restart the taskbar and desktop. This fixes a frozen taskbar, a Start menu that won't open, or missing icons. Your screen will flicker and open folder windows will close, but your programs and files are fine."
        Next = "Restart the computer: press Ctrl + Alt + Delete, click the power icon in the bottom right corner, then click Restart." }
    onedrive = @{
        K = @('onedrive', 'one drive', 'sync', 'backup', 'back up', 'cloud')
        Kind = 'onedrive'; Label = 'OneDrive'; Btn = 'Restart OneDrive'
        Intro = "Let's get OneDrive syncing again. I'll restart OneDrive, which fixes most sync problems. It takes a few seconds."
        Next = "Click the cloud icon by the clock. If it says you're out of storage or need to sign in, that's the cause. If it says paused, click Resume syncing." }
    virus = @{
        K = @('virus', 'malware', 'pop-up', 'popup', 'pop up', 'ads', 'adware', 'infected', 'spyware', 'weird')
        Kind = 'scan'; Label = 'virus / pop-ups'; Btn = 'Scan my computer'
        Intro = "Let's check for viruses with a Windows Defender scan. Good to know: pop-ups in your browser usually come from websites, not a virus, and $(Brand) already blocks most of them." }
}
$script:asst = $null; $script:asBusy = $false; $script:asTried = @{}

function Log-Assist([string]$what, [string]$topic, [string]$text = '') {
    $t = ($text -replace '[\r\n|]', ' ')
    if ($t.Length -gt 120) { $t = $t.Substring(0, 120) }
    try { Add-Content -Path (Join-Path $env:ProgramData 'SWATPC\events\assistant.log') -Value ("{0}|{1}|{2}|{3}|{4}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $env:USERNAME, $what, $topic, $t) } catch { }
}
function Match-Topic([string]$text) {
    $s = ' ' + $text.ToLower() + ' '
    $best = $null; $bestN = 0
    foreach ($k in $script:topics.Keys) {
        $n = 0
        foreach ($w in $script:topics[$k].K) { if ($s -match ('\b' + [regex]::Escape($w))) { $n++ } }
        if ($k -eq 'scam' -and $n) { return 'scam' }
        if ($n -gt $bestN) { $best = $k; $bestN = $n }
    }
    $best
}
function Topic-Chips {
    @(@{ T = 'Printer'; A = 't:printer' }, @{ T = 'Internet'; A = 't:internet' }, @{ T = 'Slow computer'; A = 't:slow' }, @{ T = 'Sound'; A = 't:sound' },
      @{ T = 'Windows Update'; A = 't:updates' }, @{ T = 'Frozen taskbar'; A = 't:desktop' }, @{ T = 'OneDrive'; A = 't:onedrive' }, @{ T = 'Pop-ups or virus'; A = 't:virus' })
}
function Escalate-Choices {
    $t = Get-Tier; $c = @()
    if ($t -ge 3) { $c += @{ T = 'Request remote help'; A = 'remote'; P = 1 } }
    if ($t -ge 2 -and (C 'ChatUrl')) { $c += @{ T = 'Chat with a technician'; A = 'chat'; P = [int]($t -lt 3) } }
    if (Phone) { $c += @{ T = "Call $(Company)"; A = 'call' } }
    $c
}

function As-Width { $script:asW - 28 }
$script:asIconFont = Font 'Segoe MDL2 Assets' 11
$script:asSendFont = Font 'Segoe MDL2 Assets' 12
function New-Bubble([string]$text, $fill, $fore, [int]$maxW, [string]$icon = '', $iconColor = $null, [bool]$right = $false) {
    $font = Font 'Segoe UI' 10
    $ix = if ($icon) { 34 } else { 14 }
    $sz = [System.Windows.Forms.TextRenderer]::MeasureText($text, $font, (New-Object System.Drawing.Size(($maxW - $ix - 14), 0)), [System.Windows.Forms.TextFormatFlags]::WordBreak)
    $w = [math]::Min($maxW, $sz.Width + $ix + 16)
    $h = [math]::Max(38, $sz.Height + 20)
    $p = New-Object System.Windows.Forms.Panel
    Set-DoubleBuffer $p
    $p.BackColor = $script:Bg
    $p.Size = New-Object System.Drawing.Size($w, $h)
    $p.Margin = New-Object System.Windows.Forms.Padding($(if ($right) { [math]::Max(0, (As-Width) - $w) } else { 0 }), 4, 0, 4)
    $p.Tag = @{ T = $text; Fill = $fill; Fore = $fore; Font = $font; Icon = $icon; IC = $iconColor; IX = $ix; IF = $script:asIconFont }
    $p.add_Paint({
        $d = $this.Tag; $g = $_.Graphics
        $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
        $path = Get-RoundRect (New-Object System.Drawing.Rectangle(0, 0, $this.Width, $this.Height)) 14
        $b = New-Object System.Drawing.SolidBrush $d.Fill; $g.FillPath($b, $path); $b.Dispose(); $path.Dispose()
        if ($d.Icon) { [System.Windows.Forms.TextRenderer]::DrawText($g, $d.Icon, $d.IF, (New-Object System.Drawing.Point(12, 11)), $d.IC) }
        [System.Windows.Forms.TextRenderer]::DrawText($g, $d.T, $d.Font, (New-Object System.Drawing.Rectangle($d.IX, 10, ($this.Width - $d.IX - 12), ($this.Height - 16))), $d.Fore, [System.Windows.Forms.TextFormatFlags]::WordBreak)
    })
    $p
}
function Add-Msg([string]$text, [bool]$me = $false, [string]$tone = '') {
    $icon = ''; $ic = $null
    switch ($tone) {
        'ok'   { $icon = [string][char]0xE73E; $ic = $script:Green }
        'warn' { $icon = [string][char]0xE7BA; $ic = $script:Amber }
        'bad'  { $icon = [string][char]0xE7BA; $ic = $script:Red }
    }
    if ($me) { $p = New-Bubble $text $script:Blue $script:White ((As-Width) - 50) '' $null $true }
    else { $p = New-Bubble $text $script:Tile $script:Ink ((As-Width) - 30) $icon $ic }
    $script:asFlow.Controls.Add($p)
    $script:asFlow.ScrollControlIntoView($p)
    $p
}
# Checkup-style results: one card, a small colored icon per line
function Add-Findings($items) {
    $items = @($items | Where-Object { $_ -and $_.T })
    if (-not $items.Count) { return }
    $W = As-Width
    $font = Font 'Segoe UI' 9.5
    $rows = @(); $y = 40
    foreach ($fd in $items) {
        $sz = [System.Windows.Forms.TextRenderer]::MeasureText([string]$fd.T, $font, (New-Object System.Drawing.Size(($W - 56), 0)), [System.Windows.Forms.TextFormatFlags]::WordBreak)
        $lv = [string]$fd.L
        $g = switch ($lv) { 'ok' { 0xE73E } 'warn' { 0xE7BA } 'bad' { 0xE7BA } default { 0xE946 } }
        $c = switch ($lv) { 'ok' { $script:Green } 'warn' { $script:Amber } 'bad' { $script:Red } default { $script:Blue } }
        $rows += @{ T = [string]$fd.T; Y = $y; H = $sz.Height; G = [string][char]$g; C = $c }
        $y += $sz.Height + 12
    }
    $p = New-Object System.Windows.Forms.Panel
    Set-DoubleBuffer $p
    $p.BackColor = $script:Bg
    $p.Size = New-Object System.Drawing.Size($W, ($y + 4))
    $p.Margin = New-Object System.Windows.Forms.Padding(0, 4, 0, 4)
    $p.Tag = @{ Rows = $rows; Font = $font; HF = (Font 'Segoe UI Semibold' 8); IF = (Font 'Segoe MDL2 Assets' 10.5) }
    $p.add_Paint({
        $d = $this.Tag; $g = $_.Graphics
        $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
        $path = Get-RoundRect (New-Object System.Drawing.Rectangle(0, 0, $this.Width, $this.Height)) 14
        $b = New-Object System.Drawing.SolidBrush $script:Tile; $g.FillPath($b, $path); $b.Dispose()
        $pen = New-Object System.Drawing.Pen($script:Border, 1); $g.DrawPath($pen, $path); $pen.Dispose(); $path.Dispose()
        [System.Windows.Forms.TextRenderer]::DrawText($g, 'CHECKUP RESULTS', $d.HF, (New-Object System.Drawing.Point(16, 14)), $script:Muted)
        foreach ($r in $d.Rows) {
            [System.Windows.Forms.TextRenderer]::DrawText($g, $r.G, $d.IF, (New-Object System.Drawing.Point(16, ($r.Y + 2))), $r.C)
            [System.Windows.Forms.TextRenderer]::DrawText($g, $r.T, $d.Font, (New-Object System.Drawing.Rectangle(42, $r.Y, ($this.Width - 56), ($r.H + 4))), $script:Ink, [System.Windows.Forms.TextFormatFlags]::WordBreak)
        }
    })
    $script:asFlow.Controls.Add($p)
    $script:asFlow.ScrollControlIntoView($p)
}
function Clear-Choices { if ($script:asRow) { try { $script:asFlow.Controls.Remove($script:asRow); $script:asRow.Dispose() } catch { }; $script:asRow = $null } }
function Add-Choices([object[]]$choices) {
    Clear-Choices
    $p = New-Object System.Windows.Forms.FlowLayoutPanel
    $p.AutoSize = $true; $p.WrapContents = $true
    $p.MaximumSize = New-Object System.Drawing.Size((As-Width), 0)
    $p.MinimumSize = New-Object System.Drawing.Size((As-Width), 0)
    $p.BackColor = $script:Bg
    $p.Margin = New-Object System.Windows.Forms.Padding(0, 4, 0, 8)
    $font = Font 'Segoe UI Semibold' 9
    foreach ($c in $choices) {
        if (-not $c) { continue }
        $tw = [System.Windows.Forms.TextRenderer]::MeasureText([string]$c.T, $font).Width
        $b = New-Object System.Windows.Forms.Label
        Set-DoubleBuffer $b
        $b.AutoSize = $false
        $b.Size = New-Object System.Drawing.Size(($tw + 30), 34)
        $b.Margin = New-Object System.Windows.Forms.Padding(0, 0, 8, 8)
        $b.BackColor = $script:Bg
        $b.Cursor = [System.Windows.Forms.Cursors]::Hand
        $b.Tag = @{ T = [string]$c.T; A = [string]$c.A; P = [bool]$c.P; H = $false; F = $font }
        $b.add_Paint({
            $d = $this.Tag; $g = $_.Graphics
            $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
            $path = Get-RoundRect (New-Object System.Drawing.Rectangle(0, 0, $this.Width, $this.Height)) 17
            $fill = if ($d.P) { if ($d.H) { $script:BlueHover } else { $script:Blue } } else { if ($d.H) { Hex '#243044' } else { Hex '#1A2230' } }
            $br = New-Object System.Drawing.SolidBrush $fill; $g.FillPath($br, $path); $br.Dispose()
            if (-not $d.P) { $pen = New-Object System.Drawing.Pen((Hex '#2E3A4F'), 1); $g.DrawPath($pen, $path); $pen.Dispose() }
            $path.Dispose()
            [System.Windows.Forms.TextRenderer]::DrawText($g, $d.T, $d.F, (New-Object System.Drawing.Rectangle(0, 0, $this.Width, $this.Height)), $(if ($d.P) { $script:White } else { $script:Ink }), [System.Windows.Forms.TextFormatFlags]'HorizontalCenter, VerticalCenter, SingleLine')
        })
        $b.add_MouseEnter({ $this.Tag.H = $true; $this.Invalidate() })
        $b.add_MouseLeave({ $this.Tag.H = $false; $this.Invalidate() })
        $b.add_Click({
            if ($script:asBusy) { return }
            $t = $this.Tag.T; $a = $this.Tag.A
            Clear-Choices
            [void](Add-Msg $t $true)
            Invoke-Assist $a
        })
        $p.Controls.Add($b)
    }
    $script:asFlow.Controls.Add($p)
    $script:asRow = $p
    $script:asFlow.ScrollControlIntoView($p)
}

function Show-Assistant {
    if ($script:asst -and -not $script:asst.IsDisposed) { $script:asst.Activate(); return }
    $W = 410
    $script:asW = $W
    $script:asRow = $null
    $wa = [System.Windows.Forms.Screen]::PrimaryScreen.WorkingArea
    $H = [math]::Min(640, $wa.Height - 24)
    $f = New-Object System.Windows.Forms.Form
    $f.FormBorderStyle = 'None'; $f.StartPosition = 'Manual'; $f.TopMost = $true; $f.ShowInTaskbar = $true
    $f.BackColor = $script:Bg; $f.Text = "$(Brand) help"; $f.KeyPreview = $true
    $f.SetBounds($wa.Right - $W - 12, $wa.Bottom - $H - 12, $W, $H)
    Set-DoubleBuffer $f
    # header: shield, name, online status, close
    $hdr = New-Object System.Windows.Forms.Panel
    $hdr.SetBounds(0, 0, $W, 72); $hdr.BackColor = $script:Tile
    $f.Controls.Add($hdr)
    $pb = New-Object System.Windows.Forms.PictureBox
    $pb.SetBounds(16, 16, 40, 40); $pb.SizeMode = 'Zoom'; $pb.BackColor = $script:Tile
    $pb.Image = New-ShieldBitmap 40 ([System.Drawing.Color]::FromArgb(34, 160, 70)) $true
    $hdr.Controls.Add($pb)
    [void](New-Label $hdr "$(Company) Help" (Font 'Segoe UI Semibold' 12.5) $script:Ink 64 14)
    [void](New-Label $hdr ([string][char]0x25CF) (Font 'Segoe UI' 8) $script:Green 66 42)
    [void](New-Label $hdr 'Online  -  fixes most problems in a minute' (Font 'Segoe UI' 8.5) $script:Muted 80 41)
    $x = New-Label $hdr ([string][char]0xE711) (Font 'Segoe MDL2 Assets' 10) $script:Muted ($W - 46) 22 30 28
    $x.TextAlign = 'MiddleCenter'; $x.Cursor = [System.Windows.Forms.Cursors]::Hand
    $x.add_Click({ $this.FindForm().Close() })
    $line = New-Object System.Windows.Forms.Panel; $line.SetBounds(0, 72, $W, 1); $line.BackColor = $script:Border; $f.Controls.Add($line)
    # conversation (scroll bar pushed just outside the visible area; mouse wheel still scrolls)
    $wrap = New-Object System.Windows.Forms.Panel
    $wrap.SetBounds(0, 73, $W, $H - 73 - 70); $wrap.BackColor = $script:Bg
    $f.Controls.Add($wrap)
    $fl = New-Object System.Windows.Forms.FlowLayoutPanel
    $fl.SetBounds(0, 0, $W + [System.Windows.Forms.SystemInformation]::VerticalScrollBarWidth, $wrap.Height)
    $fl.FlowDirection = 'TopDown'; $fl.WrapContents = $false; $fl.AutoScroll = $true
    $fl.BackColor = $script:Bg
    $fl.Padding = New-Object System.Windows.Forms.Padding(14, 12, 0, 12)
    $wrap.Controls.Add($fl)
    $script:asFlow = $fl
    # input: rounded field + round send button
    $ip = New-Object System.Windows.Forms.Panel
    $ip.SetBounds(0, $H - 70, $W, 70); $ip.BackColor = $script:Bg
    Set-DoubleBuffer $ip
    $ip.add_Paint({
        $g = $_.Graphics; $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
        $path = Get-RoundRect (New-Object System.Drawing.Rectangle(14, 12, ($this.Width - 80), 44)) 21
        $b = New-Object System.Drawing.SolidBrush (Hex '#1A2230'); $g.FillPath($b, $path); $b.Dispose()
        $pen = New-Object System.Drawing.Pen((Hex '#2E3A4F'), 1); $g.DrawPath($pen, $path); $pen.Dispose(); $path.Dispose()
        $c = New-Object System.Drawing.SolidBrush $(if ($script:asSendHover) { $script:BlueHover } else { $script:Blue })
        $g.FillEllipse($c, ($this.Width - 58), 12, 44, 44); $c.Dispose()
        [System.Windows.Forms.TextRenderer]::DrawText($g, [string][char]0xE724, $script:asSendFont, (New-Object System.Drawing.Rectangle(($this.Width - 58), 12, 44, 44)), $script:White, [System.Windows.Forms.TextFormatFlags]'HorizontalCenter, VerticalCenter')
    })
    $ip.add_MouseMove({ $h = ($_.X -ge ($this.Width - 58)); if ($h -ne [bool]$script:asSendHover) { $script:asSendHover = $h; $this.Cursor = $(if ($h) { [System.Windows.Forms.Cursors]::Hand } else { [System.Windows.Forms.Cursors]::Default }); $this.Invalidate() } })
    $ip.add_MouseLeave({ if ($script:asSendHover) { $script:asSendHover = $false; $this.Invalidate() } })
    $ip.add_MouseClick({ if ($_.X -ge ($this.Width - 58)) { Submit-AssistText } else { $script:asInput.Focus() } })
    $f.Controls.Add($ip)
    $tb = New-Object System.Windows.Forms.TextBox
    $tb.SetBounds(32, 24, $W - 118, 24)
    $tb.Font = Font 'Segoe UI' 10.5
    $tb.BackColor = Hex '#1A2230'; $tb.ForeColor = $script:Ink; $tb.BorderStyle = 'None'
    $ip.Controls.Add($tb)
    $script:asInput = $tb
    $ph = New-Label $ip 'Describe the problem...' (Font 'Segoe UI' 10.5) $script:Dim 30 24
    $ph.BackColor = Hex '#1A2230'
    $ph.add_Click({ $script:asInput.Focus() })
    $ph.BringToFront()
    $script:asPh = $ph
    $tb.add_TextChanged({ $script:asPh.Visible = -not $this.Text })
    $tb.add_KeyDown({ if ($_.KeyCode -eq 'Enter') { $_.SuppressKeyPress = $true; Submit-AssistText } })
    $tb.add_MouseWheel({ try { $y = -$script:asFlow.AutoScrollPosition.Y - $_.Delta; $script:asFlow.AutoScrollPosition = New-Object System.Drawing.Point(0, [math]::Max(0, $y)) } catch { } })
    $f.add_KeyDown({ if ($_.KeyCode -eq 'Escape') { $this.Close() } })
    $f.add_FormClosed({ if ($script:asTimer) { $script:asTimer.Stop(); $script:asTimer = $null }; $script:asBusy = $false; $script:asst = $null; $script:asRow = $null })
    Set-Rounded $f 14
    $script:asst = $f
    $script:asTried = @{}
    $f.Show()
    $f.Activate()
    $nm = Who; if ($nm -eq $env:USERNAME) { $nm = '' }
    $first = ($nm -split ' ')[0]
    [void](Add-Msg "Hi$(if ($first) { " $first" })! I'm here to help. Tell me what's going on in a few words, like `"my printer won't print`", or tap a topic below.")
    Add-Choices (Topic-Chips)
    Log-Assist 'open' ''
    $tb.Focus()
}

function Submit-AssistText {
    $t = $script:asInput.Text.Trim()
    if (-not $t -or $script:asBusy) { return }
    $script:asInput.Text = ''
    Clear-Choices
    [void](Add-Msg $t $true)
    $k = Match-Topic $t
    Log-Assist 'asked' "$k" $t
    if ($k) { Invoke-Assist "t:$k" }
    else {
        [void](Add-Msg "I'm not sure about that one yet. Here's what I can fix on my own, or you can reach a person:")
        Add-Choices (@(Topic-Chips) + @(Escalate-Choices))
    }
}

function Invoke-Assist([string]$a) {
    $parts = $a -split ':', 2
    $k = if ($parts.Count -gt 1) { $parts[1] } else { '' }
    $tp = if ($k) { $script:topics[$k] } else { $null }
    switch ($parts[0]) {
        't' {
            if ($tp.Kind -eq 'scam') {
                [void](Add-Msg "Please stop and read this: it sounds like it could be a scam.`n`nReal companies like Microsoft, Apple, Amazon or your bank never call you out of the blue or show a pop-up asking you to call. Don't let anyone connect to your computer, don't buy gift cards, and hang up.`n`nIf someone already connected to your computer, turn it off and call $(Company)$(if (Phone) { " at $(Phone)" }) right away." $false 'warn')
                [void](Send-Ntfy "Possible scam: $(Who) ($env:COMPUTERNAME)" "The help assistant flagged a possible scam on $env:COMPUTERNAME. The client was told to hang up and call you." 4 @('warning'))
                Log-Assist 'scam-warning' 'scam'
                $c = @(); if (Phone) { $c += @{ T = "Call $(Company)"; A = 'call'; P = 1 } }
                $c += @{ T = 'Real support numbers'; A = 'nums' }; $c += @{ T = 'Something else'; A = 'menu' }
                Add-Choices $c
                return
            }
            [void](Add-Msg $tp.Intro)
            Add-Choices @(@{ T = $tp.Btn; A = "f:$k"; P = 1 }, @{ T = 'Something else'; A = 'menu' })
        }
        'f' { Log-Assist 'fix' $k; Run-AssistFix $k }
        'yes' {
            Log-Assist 'fixed' $k
            [void](Add-Msg "Great, glad that did it! I'm here any time you need me." $false 'ok')
            Add-Choices @(@{ T = 'I have another problem'; A = 'menu' }, @{ T = 'Close'; A = 'close' })
        }
        'no' {
            if ($tp.Next -and -not $script:asTried[$k]) {
                $script:asTried[$k] = $true
                [void](Add-Msg "Sorry about that. Let's try one more thing:`n`n$($tp.Next)")
                Add-Choices @(@{ T = 'That worked'; A = "yes:$k"; P = 1 }, @{ T = 'Still not working'; A = "esc:$k" })
            } else { Invoke-Assist "esc:$k" }
        }
        'esc' {
            Log-Assist 'escalated' $k
            $lbl = if ($tp) { $tp.Label } else { 'a problem' }
            [void](Send-Ntfy "Help assistant: $(Who) ($env:COMPUTERNAME)" "The built-in fixes didn't solve: $lbl.`nComputer: $env:COMPUTERNAME`nPlan: $(Tier-Name (Get-Tier))" 3 @('wrench') (Get-OfferButton))
            $c = @(Escalate-Choices)
            if ($c.Count) {
                [void](Add-Msg "I'm sorry I couldn't fix it myself. I've let $(Company) know what we tried. Here's how to reach a person:")
                Add-Choices ($c + @(@{ T = 'Browse common issues'; A = 'guide' }))
            } else {
                [void](Add-Msg "I'm sorry I couldn't fix it myself. I've let $(Company) know what we tried, and they'll follow up.")
                Add-Choices @(@{ T = 'Browse common issues'; A = 'guide' }, @{ T = 'Close'; A = 'close' })
            }
        }
        'menu'    { [void](Add-Msg 'What else can I help with?'); Add-Choices (Topic-Chips) }
        'remote'  { Request-Remote }
        'chat'    { Open-Chat }
        'call'    { Show-Call }
        'nums'    { Invoke-Key 'nums' }
        'guide'   {
            $pg = Join-Path $env:ProgramData 'SWATPC\Bliss\Common Issues.html'
            if (Test-Path $pg) { Open-Target $pg } else { [void](Add-Msg "The common issues guide will be ready after today's check-up.") }
        }
        'restart' {
            $r = Show-Dialog 'Restart now?' "Please save your work and close your programs first.`n`nYour computer will restart in 30 seconds." @('Restart now', 'Cancel')
            if ($r -eq 'Restart now') {
                try { Start-Process shutdown.exe -ArgumentList '/r /t 30 /c "Restarting for SWAT PC. Save your work now."' -WindowStyle Hidden } catch { }
                [void](Add-Msg 'Restarting in 30 seconds. See you on the other side!')
            } else { Add-Choices @(@{ T = 'I have another problem'; A = 'menu' }, @{ T = 'Close'; A = 'close' }) }
        }
        'updrestart' { Start-UpdateRestart }
        'close'   { if ($script:asst) { $script:asst.Close() } }
    }
}

function Show-AssistResult([string]$k, $j) {
    $script:asBusy = $false
    if ($script:asWorking) { try { $script:asFlow.Controls.Remove($script:asWorking) } catch { }; $script:asWorking = $null }
    Add-Findings @($j.Findings)
    $tone = switch ([string]$j.Status) { 'ok' { 'ok' } 'fail' { 'warn' } 'reboot' { 'warn' } default { '' } }
    if ($j.Message) { [void](Add-Msg ([string]$j.Message) $false $tone) }
    Log-Assist 'result' $k ([string]$j.Status)
    if ($j.Status -eq 'reboot') { Add-Choices @(@{ T = 'Restart now'; A = 'updrestart'; P = 1 }, @{ T = 'Later'; A = 'menu' }); return }
    [void](Add-Msg 'Did that help?')
    $c = @()
    if ($j.Restart) { $c += @{ T = 'Restart now'; A = 'restart' } }
    $c += @{ T = "Yes, it's fixed"; A = "yes:$k"; P = 1 }
    $c += @{ T = 'No, still a problem'; A = "no:$k" }
    Add-Choices $c
}

function Run-AssistFix([string]$k) {
    $tp = $script:topics[$k]
    switch ($tp.Kind) {
        'admin' {
            $script:asK = $k
            $script:asStart = Get-Date
            $script:asFile = Join-Path $env:ProgramData "SWATPC\$($tp.File)"
            $script:asMin = $tp.Min
            $code = 1
            try { $p = Start-Process schtasks.exe -ArgumentList "/run /tn `"$($tp.Task)`"" -WindowStyle Hidden -Wait -PassThru; $code = $p.ExitCode } catch { }
            if ($code -ne 0) {
                Show-AssistResult $k ([pscustomobject]@{ Status = 'fail'; Message = "I couldn't start that fix. Restarting your computer usually clears this up."; Restart = $true })
                return
            }
            $script:asBusy = $true
            $script:asWorkText = 'Working on it'; $script:asDots = 0
            $script:asWorking = Add-Msg 'Checking your computer (about 30 seconds)...'
            $script:asWorking.Tag.T = 'Working on it...'
            $script:asTimer = New-Object System.Windows.Forms.Timer
            $script:asTimer.Interval = 1500
            $script:asTimer.add_Tick({
                $j = $null
                try { $j = Get-Content $script:asFile -Raw -ErrorAction Stop | ConvertFrom-Json } catch { }
                $fresh = $false
                if ($j) { try { $fresh = ([datetime]$j.At) -ge $script:asStart.AddSeconds(-5) } catch { } }
                if ($script:asWorking) {
                    if ($fresh -and $j.Status -eq 'running' -and $j.Message) { $script:asWorkText = ([string]$j.Message).TrimEnd('.') }
                    $script:asDots = ([int]$script:asDots + 1) % 4
                    $script:asWorking.Tag.T = $script:asWorkText + ('.' * $script:asDots)
                    $script:asWorking.Invalidate()
                }
                $timedOut = ((Get-Date) - $script:asStart).TotalMinutes -gt $script:asMin
                if (-not $timedOut -and -not ($fresh -and $j.Status -ne 'running')) { return }
                $script:asTimer.Stop(); $script:asTimer = $null
                if ($fresh -and $j.Status -ne 'running') { Show-AssistResult $script:asK $j }
                else { Show-AssistResult $script:asK ([pscustomobject]@{ Status = 'fail'; Message = 'This is taking longer than expected. Restarting your computer is a good next step.'; Restart = $true }) }
            })
            $script:asTimer.Start()
        }
        'explorer' {
            [void](Add-Msg 'Restarting the taskbar and desktop...')
            [System.Windows.Forms.Application]::DoEvents()
            $sid = (Get-Process -Id $PID).SessionId
            try { Get-Process explorer -ErrorAction SilentlyContinue | Where-Object { $_.SessionId -eq $sid } | Stop-Process -Force -ErrorAction SilentlyContinue } catch { }
            Start-Sleep -Seconds 3
            if (-not @(Get-Process explorer -ErrorAction SilentlyContinue | Where-Object { $_.SessionId -eq $sid }).Count) { try { Start-Process explorer.exe } catch { } }
            Show-AssistResult $k ([pscustomobject]@{ Status = 'ok'; Message = 'Done! The taskbar and desktop have been restarted.' })
        }
        'onedrive' {
            $exe = @("$env:LOCALAPPDATA\Microsoft\OneDrive\OneDrive.exe", "$env:ProgramFiles\Microsoft OneDrive\OneDrive.exe", "${env:ProgramFiles(x86)}\Microsoft OneDrive\OneDrive.exe") | Where-Object { Test-Path $_ } | Select-Object -First 1
            if (-not $exe) { Show-AssistResult $k ([pscustomobject]@{ Status = 'fail'; Message = "OneDrive isn't installed on this computer, so there's nothing to restart." }); return }
            [void](Add-Msg 'Restarting OneDrive...')
            [System.Windows.Forms.Application]::DoEvents()
            $sid = (Get-Process -Id $PID).SessionId
            try { Get-Process OneDrive -ErrorAction SilentlyContinue | Where-Object { $_.SessionId -eq $sid } | Stop-Process -Force -ErrorAction SilentlyContinue } catch { }
            Start-Sleep -Seconds 2
            try { Start-Process $exe -ArgumentList '/background' } catch { }
            Show-AssistResult $k ([pscustomobject]@{ Status = 'ok'; Message = 'Done! OneDrive has been restarted and picks up syncing within a minute or two. A blue or white cloud by the clock means it is working.' })
        }
        'scan' {
            Start-UserScan
            if ($script:scanProc) {
                [void](Add-Msg "The scan is running in the background. You can keep using your computer, and you'll get a message when it's done." $false 'ok')
                Add-Choices @(@{ T = 'I have another problem'; A = 'menu' }, @{ T = 'Close'; A = 'close' })
            } else { Add-Choices @(@{ T = 'Something else'; A = 'menu' }) }
        }
    }
}

# ------------------------------------------------------------ Bliss Cloud backup (3.11.0)
# Bliss Cloud is installed separately (BlissCloud-Setup from Level) into C:\ProgramData\BlissCloud.
# When it's there, the "Cloud backup" tile opens the Bliss Cloud window and a cloud icon sits in the tray
# (status only: blue backed up, yellow full, red needs attention, grey off - clicking it opens the window).
# The window can't change Bliss Cloud itself: it drops a small request file and starts the SYSTEM task
# "\SWAT PC\Bliss Cloud Request", which only turns backup on/off, picks optional folders, or backs up now.
$script:CloudRoot = Join-Path $env:ProgramData 'BlissCloud'
$script:cloudWin = $null
$script:cloudSig = ''
$script:cloudLastState = ''
function Test-Cloud { Test-Path (Join-Path $script:CloudRoot 'status.json') }
function Get-CloudStatus {
    $s = @{}
    try { (Get-Content (Join-Path $script:CloudRoot 'status.json') -Raw -ErrorAction Stop | ConvertFrom-Json).psobject.Properties | ForEach-Object { $s[$_.Name] = $_.Value } } catch { }
    $s
}
function Get-CloudTime([string]$t) {
    $d = [datetime]::MinValue
    if (-not [datetime]::TryParse($t, [ref]$d)) { return '' }
    $days = ((Get-Date).Date - $d.Date).Days
    if ($days -le 0) { "today $($d.ToString('h:mm tt'))" } elseif ($days -eq 1) { "yesterday $($d.ToString('h:mm tt'))" } else { $d.ToString('MMM d, h:mm tt') }
}
function Get-CloudMinutesSince([string]$t) { $d = [datetime]::MinValue; if ([datetime]::TryParse($t, [ref]$d)) { ((Get-Date) - $d).TotalMinutes } else { 99999 } }
# 0 = blue (backed up / backing up), 1 = yellow (full / a backup failed), 2 = red (over the limit), -1 = grey (off)
# 1.3 MB reads better than 0.0 GB
function Format-CloudSize($s) {
    $mb = 0.0; if (-not [double]::TryParse([string]$s.sizeMB, [ref]$mb)) { $g = 0.0; [void][double]::TryParse([string]$s.sizeGB, [ref]$g); $mb = $g * 1024 }
    if ($mb -lt 1024) { '{0:N1} MB' -f $mb } else { '{0:N1} GB' -f ($mb / 1024) }
}
function Get-CloudLevel($s) {
    if ($s.deleteAt) { return 1 }
    switch ([string]$s.state) { 'off' { -1 } 'full' { 1 } 'error' { 1 } 'over' { 2 } default { 0 } }
}
function Get-CloudShort($s) {
    if ($s.deleteAt) { $d = [datetime]::MinValue; if ([datetime]::TryParse([string]$s.deleteAt, [ref]$d)) { return "Backup will be deleted $($d.ToString('MMM d'))" } }
    switch ([string]$s.state) {
        'off'     { 'Off' }
        'running' { 'Backing up...' }
        'full'    { 'Full' }
        'over'    { 'Full - upgrade' }
        'error'   { 'Needs attention' }
        default   { $w = Get-CloudTime ([string]$s.lastSuccess); if ($w) { "Backed up $w" } else { 'On' } }
    }
}
function Send-CloudRequest([hashtable]$r) {
    $r.user = $env:USERNAME
    $r.at = (Get-Date).ToString('s')
    $dir = Join-Path $script:CloudRoot 'requests'
    try {
        $name = '{0}-{1}.json' -f (Get-Date -Format 'yyyyMMddHHmmssfff'), ([guid]::NewGuid().ToString('N').Substring(0, 6))
        ($r | ConvertTo-Json -Compress) | Set-Content (Join-Path $dir $name) -Encoding UTF8 -ErrorAction Stop
    } catch {
        [void](Show-Dialog 'Something went wrong' "We couldn't reach Bliss Cloud on this computer. Please call $(Company) at $(Phone).")
        return $false
    }
    Start-SysTask '\SWAT PC\Bliss Cloud Request'
}
function Show-CloudTerms {
    $p = Join-Path $script:CloudRoot 'terms.txt'
    $txt = if (Test-Path $p) { (Get-Content $p -Raw) -replace "`r?`n", "`r`n" } else { "Please call $(Company) at $(Phone) for the Bliss Cloud terms." }
    $f = New-Object System.Windows.Forms.Form
    $f.FormBorderStyle = 'None'; $f.StartPosition = 'CenterScreen'; $f.TopMost = $true; $f.BackColor = $script:Tile
    $f.Text = 'Bliss Cloud terms'; $f.KeyPreview = $true
    $f.ClientSize = New-Object System.Drawing.Size(520, 520)
    $bar = New-Object System.Windows.Forms.Panel; $bar.SetBounds(0, 0, 520, 4); $bar.BackColor = $script:Blue; $f.Controls.Add($bar)
    [void](New-Label $f 'Bliss Cloud Terms of Use' (Font 'Segoe UI Semibold' 13) $script:Ink 22 18)
    $tb = New-Object System.Windows.Forms.TextBox
    $tb.Multiline = $true; $tb.ReadOnly = $true; $tb.ScrollBars = 'Vertical'; $tb.BorderStyle = 'None'
    $tb.BackColor = $script:Bg; $tb.ForeColor = Hex '#C5CCD8'; $tb.Font = Font 'Segoe UI' 9.5
    $tb.SetBounds(22, 56, 476, 392); $tb.Text = $txt; $tb.SelectionStart = 0
    $f.Controls.Add($tb)
    $b = New-Object System.Windows.Forms.Button
    $b.Text = 'Close'; $b.Font = Font 'Segoe UI Semibold' 9.5; $b.FlatStyle = 'Flat'; $b.FlatAppearance.BorderSize = 0
    $b.BackColor = $script:Blue; $b.ForeColor = $script:White; $b.SetBounds(402, 466, 96, 36)
    $b.Cursor = [System.Windows.Forms.Cursors]::Hand
    $b.add_Click({ $this.FindForm().Close() })
    $f.Controls.Add($b); $f.AcceptButton = $b
    $f.add_KeyDown({ if ($_.KeyCode -eq 'Escape') { $this.Close() } })
    Set-Rounded $f 14
    [void]$f.ShowDialog(); $f.Dispose()
}
function New-CloudButton($parent, [string]$text, [int]$x, [int]$y, [int]$w, [bool]$primary, [bool]$enabled = $true, [int]$h = 38) {
    $b = New-Object System.Windows.Forms.Button
    $b.Text = $text; $b.Font = Font 'Segoe UI Semibold' 9.5; $b.FlatStyle = 'Flat'
    $b.SetBounds($x, $y, $w, $h)
    $b.Cursor = [System.Windows.Forms.Cursors]::Hand
    $b.UseMnemonic = $false
    if ($primary) { $b.BackColor = $script:Blue; $b.ForeColor = $script:White; $b.FlatAppearance.BorderSize = 0; $b.FlatAppearance.MouseOverBackColor = $script:BlueHover }
    else { $b.BackColor = $script:Tile; $b.ForeColor = $script:Ink; $b.FlatAppearance.BorderColor = Hex '#2C374A'; $b.FlatAppearance.BorderSize = 1; $b.FlatAppearance.MouseOverBackColor = $script:TileHover }
    if (-not $enabled) { $b.Enabled = $false; $b.BackColor = Hex '#1F2939'; $b.ForeColor = $script:Muted }
    $b.Region = New-Object System.Drawing.Region((Get-RoundPath $w $h 10))
    $parent.Controls.Add($b)
    $b
}
# crisp cloud artwork from the icon file (64 px layer, so it stays sharp when shown large)
function Get-CloudIconImage([int]$lvl, [int]$px = 64) {
    $n = switch ($lvl) { -1 { 'off' } 1 { 'warn' } 2 { 'over' } default { 'ok' } }
    $png = Join-Path $script:CloudRoot "icons\cloud-$n.png"
    try { if (Test-Path $png) { $bytes = [IO.File]::ReadAllBytes($png); return [System.Drawing.Image]::FromStream((New-Object IO.MemoryStream(,$bytes))) } } catch { }
    $p = Join-Path $script:CloudRoot "icons\cloud-$n.ico"
    try { if (Test-Path $p) { return (New-Object System.Drawing.Icon($p, $px, $px)).ToBitmap() } } catch { }
    $null
}
# drag the window by its empty areas and header (it has no Windows title bar)
function Add-CloudDrag($ctl) {
    $ctl.add_MouseDown({
        if ($_.Button -eq 'Left') {
            $f = $this.FindForm(); if (-not $f) { $f = $this }
            $c = [System.Windows.Forms.Cursor]::Position
            $script:cloudDrag = New-Object System.Drawing.Point(($c.X - $f.Left), ($c.Y - $f.Top))
        }
    })
    $ctl.add_MouseMove({
        if ($script:cloudDrag -and [System.Windows.Forms.Control]::MouseButtons -eq 'Left') {
            $f = $this.FindForm(); if (-not $f) { $f = $this }
            $c = [System.Windows.Forms.Cursor]::Position
            $f.Location = New-Object System.Drawing.Point(($c.X - $script:cloudDrag.X), ($c.Y - $script:cloudDrag.Y))
        }
    })
    $ctl.add_MouseUp({ $script:cloudDrag = $null })
}
# tiles are painted once into the window background (same look as the Bliss panel)
function Add-CloudTile([int]$x, [int]$y, [int]$w, [int]$h, $fill = $script:Tile, [bool]$border = $true) {
    [void]$script:cloudTiles.Add(@{ Rect = (New-Object System.Drawing.Rectangle($x, $y, $w, $h)); Fill = $fill; Border = $border })
}
function Update-CloudBg($f) {
    $sz = $f.ClientSize
    if ($sz.Width -lt 10 -or $sz.Height -lt 10) { return }
    $bmp = New-Object System.Drawing.Bitmap($sz.Width, $sz.Height)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.Clear($script:Bg)
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    foreach ($t in $script:cloudTiles) {
        $path = Get-RoundRect $t.Rect 12
        $b = New-Object System.Drawing.SolidBrush $t.Fill; $g.FillPath($b, $path); $b.Dispose()
        if ($t.Border) { $pen = New-Object System.Drawing.Pen($script:Border, 1); $g.DrawPath($pen, $path); $pen.Dispose() }
        $path.Dispose()
    }
    $pen = New-Object System.Drawing.Pen((Hex '#2A3547'), 1); $g.SmoothingMode = 'None'
    $g.DrawRectangle($pen, 0, 0, ($sz.Width - 1), ($sz.Height - 1)); $pen.Dispose()
    $g.Dispose()
    $old = $f.BackgroundImage; $f.BackgroundImage = $bmp; if ($old) { $old.Dispose() }
}

# builds (or rebuilds) the window's contents from status.json
function Add-CloudDriveTile($f, $s, $M, $y, $IW, $TP, $mf, $measure) {
    $e = $s.external
    [void](New-Label $f 'BACKUP DRIVE' (Font 'Segoe UI Semibold' 7.5) $script:Green ($M + 2) $y); $y += 18
    $st = [string]$e.state
    $line = switch ($st) {
        'ok'      { "Up to date $($script:Dot) last copy $(Get-CloudTime ([string]$e.lastCopy))" }
        'missing' { [string]$e.message }
        'paused'  { [string]$e.message }
        default   { [string]$e.message }
    }
    $col = if ($st -eq 'ok') { $script:Ink } elseif ($st -in 'full', 'error') { $script:Amber } else { $script:Muted }
    $h = & $measure $line $mf ($IW - 2 * $TP - 120)
    $th = [math]::Max(50, $h + 2 * $TP)
    Add-CloudTile $M $y $IW $th
    [void](New-Label $f $line $mf $col ($M + $TP) ($y + $TP) ($IW - 2 * $TP - 120) $h)
    if ($e.drive -and $st -ne 'missing') {
        $ob = New-CloudButton $f 'Open drive' ($M + $IW - 112) ($y + [int](($th - 32) / 2)) 100 $false $true 32
        $ob.add_Click({ Open-CloudDrive })
    }
    $y + $th + 12
}
function Render-Cloud {
    $f = $script:cloudWin
    if (-not $f -or $f.IsDisposed) { return }
    $s = Get-CloudStatus
    $f.SuspendLayout()
    foreach ($c in @($f.Controls)) { $f.Controls.Remove($c); $c.Dispose() }
    $script:cloudTiles = New-Object System.Collections.ArrayList
    $CW = 400; $M = 14; $IW = $CW - 2 * $M; $TP = 14   # window width, margin, inner width, tile padding
    $lvl = Get-CloudLevel $s
    $mf = Font 'Segoe UI' 9.5
    $grey = Hex '#C5CCD8'
    $measure = { param($t, $fnt, $w) [System.Windows.Forms.TextRenderer]::MeasureText($t, $fnt, (New-Object System.Drawing.Size($w, 0)), [System.Windows.Forms.TextFormatFlags]::WordBreak).Height + 2 }
    $on = [bool]$s.enabled

    # ---- header: brand on the left, a real close button on the right
    $hdr = New-Label $f 'Bliss Cloud' (Font 'Segoe UI Semibold' 14) $script:Ink 16 12
    $hs = New-Label $f "$(Company)$($script:Dot)Encrypted cloud backup" (Font 'Segoe UI' 8.5) $script:Muted 18 40
    Add-CloudDrag $hdr; Add-CloudDrag $hs
    $x = New-Object System.Windows.Forms.Label
    $x.Text = [string][char]0x2715; $x.Font = Font 'Segoe UI Symbol' 11; $x.ForeColor = $script:Ink
    $x.TextAlign = 'MiddleCenter'; $x.SetBounds(($CW - 46), 10, 34, 34); $x.BackColor = $script:Bg
    $x.Cursor = [System.Windows.Forms.Cursors]::Hand
    $x.add_MouseEnter({ $this.BackColor = Hex '#C42B1C'; $this.ForeColor = $script:White })
    $x.add_MouseLeave({ $this.BackColor = $script:Bg; $this.ForeColor = $script:Ink })
    $x.add_Click({ $this.FindForm().Close() })
    $f.Controls.Add($x)
    $tt = New-Object System.Windows.Forms.ToolTip; $tt.SetToolTip($x, 'Close')

    # ---- status tile: big cloud, headline, and the action button (like Scan now)
    $y = 66; $heroH = 84
    Add-CloudTile $M $y $IW $heroH
    $ic = New-Object System.Windows.Forms.PictureBox
    $ic.SetBounds(($M + 12), ($y + 14), 56, 56); $ic.SizeMode = 'Zoom'; $ic.BackColor = $script:Tile
    $ic.Image = Get-CloudIconImage $lvl
    $f.Controls.Add($ic)
    $delAt = [datetime]::MinValue; $pending = ($s.deleteAt -and [datetime]::TryParse([string]$s.deleteAt, [ref]$delAt))
    $title = if ($pending) { 'Backup will be deleted' } elseif (-not $on) { 'Backup is off' } else {
        switch ([string]$s.state) { 'running' { 'Backing up now' } 'error' { 'Backup needs attention' } 'full' { 'Your backup is full' } 'over' { 'Your backup is full' } default { "You're backed up" } }
    }
    $sub = if ($pending) { "On $($delAt.ToString('dddd, MMMM d')) - you can still cancel" } elseif (-not $on) { 'Turn it on to protect your files' } else {
        switch ([string]$s.state) {
            'running' { 'You can keep using your computer' }
            'error'   { 'The last backup did not finish' }
            default   { $when = Get-CloudTime ([string]$s.lastSuccess); if ($when) { "Last backup: $when" } else { 'Backs up every hour' } }
        }
    }
    $bw = 104
    [void](New-Label $f $title (Font 'Segoe UI Semibold' 12.5) $(if ($lvl -eq 2) { $script:Red } elseif ($lvl -eq 1) { $script:Amber } else { $script:Ink }) ($M + 80) ($y + 18) ($IW - 80 - $bw - 18) 26)
    [void](New-Label $f $sub (Font 'Segoe UI' 8.5) $script:Muted ($M + 81) ($y + 46) ($IW - 81 - $bw - 18) 20)
    if ($on) {
        $by = $y + [int](($heroH - 34) / 2); $bx = $M + $IW - $bw - 12
        $mins = Get-CloudMinutesSince ([string]$s.lastSuccess)
        if ([string]$s.state -eq 'running') { [void](New-CloudButton $f 'Backing up...' $bx $by $bw $true $false 34) }
        elseif ($mins -lt 10) { [void](New-CloudButton $f 'Backed up' $bx $by $bw $true $false 34) }
        else {
            $bn = New-CloudButton $f 'Back up now' $bx $by $bw $true $true 34
            $bn.add_Click({
                $this.Enabled = $false; $this.Text = 'Starting...'
                if (Send-CloudRequest @{ action = 'backup' }) { Show-Toast 'Backing up now. You can keep using your computer.' 'good' 6 }
            })
        }
    }
    $y += $heroH + 12

    # full restore in progress (new / rebuilt PC)
    if ($s.restore -and $s.restore.active) {
        [void](New-Label $f 'RESTORING YOUR FILES' (Font 'Segoe UI Semibold' 7.5) $script:Blue ($M + 2) $y); $y += 18
        Add-CloudTile $M $y $IW 74
        $pc = 0; [void][int]::TryParse([string]$s.restore.percent, [ref]$pc)
        [void](New-Label $f ([string]$s.restore.message) (Font 'Segoe UI Semibold' 9.5) $script:Ink ($M + $TP) ($y + 10) ($IW - 2 * $TP) 20)
        [void](New-Label $f ("{0} of {1} GB $($script:Dot) you can keep using your computer" -f $s.restore.doneGB, $s.restore.totalGB) (Font 'Segoe UI' 8.5) $script:Muted ($M + $TP) ($y + 32) ($IW - 2 * $TP) 18)
        $tr = New-Object System.Windows.Forms.Panel; $tr.SetBounds(($M + $TP), ($y + 56), ($IW - 2 * $TP), 8); $tr.BackColor = Hex '#1F2939'
        $fl = New-Object System.Windows.Forms.Panel; $fl.SetBounds(0, 0, [int](($IW - 2 * $TP) * [math]::Min(100, $pc) / 100), 8); $fl.BackColor = $script:Blue
        $tr.Controls.Add($fl); $f.Controls.Add($tr)
        $y += 74 + 12
    }
    # ransomware warning
    if ($s.warning) {
        $wm = "We noticed a lot of your files changed at once. That can be a sign of a virus. $(Company) has been alerted, and your older backups are protected. Please call $(Phone) before opening any more files."
        $h = & $measure $wm $mf ($IW - 2 * $TP)
        Add-CloudTile $M $y $IW ($h + 2 * $TP)
        [void](New-Label $f $wm $mf $script:Red ($M + $TP) ($y + $TP) ($IW - 2 * $TP) $h)
        $y += $h + 2 * $TP + 12
    }

    if ($pending) {
        # ---------------- DELETE PENDING (7 days): explain + cancel ----------------
        $msg = "You asked to permanently delete this computer's cloud backup. Backups have stopped. On $($delAt.ToString('dddd, MMMM d')) your backed-up files will be deleted from $(Company)'s servers and can't be brought back. Changed your mind? Cancel below and nothing is lost."
        $h = & $measure $msg $mf ($IW - 2 * $TP)
        Add-CloudTile $M $y $IW ($h + 2 * $TP)
        [void](New-Label $f $msg $mf $script:Amber ($M + $TP) ($y + $TP) ($IW - 2 * $TP) $h)
        $y += $h + 2 * $TP + 12
        $cb2 = New-CloudButton $f 'Cancel delete - keep my backup' $M $y $IW $true $true 40
        $cb2.add_Click({ if (Send-CloudRequest @{ action = 'canceldelete' }) { $script:cloudSig = ''; Show-Toast 'Delete cancelled. Your cloud backup is safe.' 'good' 8 } })
        $y += 52
    } elseif (-not $on) {
        # ---------------- OFF: explain, agree to the terms, turn on ----------------
        $msg = if ($s.message -and $s.message -like '*kept until*') { [string]$s.message } else { "Keep an encrypted copy of your Desktop, Documents, Pictures, bookmarks and more in $(Company)'s secure cloud. It backs up every hour, quietly in the background, and you can get deleted files back for at least 30 days." }
        $h = & $measure $msg $mf ($IW - 2 * $TP)
        $th = $h + 2 * $TP + 70
        Add-CloudTile $M $y $IW $th
        [void](New-Label $f $msg $mf $grey ($M + $TP) ($y + $TP) ($IW - 2 * $TP) $h)
        $cy = $y + $TP + $h + 12
        $cb = New-Object System.Windows.Forms.CheckBox
        $cb.Text = 'I have read and agree to the Bliss Cloud Terms'; $cb.Font = Font 'Segoe UI' 9.5; $cb.ForeColor = $script:Ink
        $cb.BackColor = $script:Tile; $cb.SetBounds(($M + $TP), $cy, ($IW - 2 * $TP), 24); $cb.Cursor = [System.Windows.Forms.Cursors]::Hand
        $f.Controls.Add($cb)
        $tl = New-Label $f 'Read the terms' (Font 'Segoe UI Semibold' 9) $script:Blue ($M + $TP + 18) ($cy + 26)
        $tl.BackColor = $script:Tile; $tl.Cursor = [System.Windows.Forms.Cursors]::Hand; $tl.add_Click({ Show-CloudTerms })
        $y += $th + 12
        $onb = New-CloudButton $f 'Turn on backup' $M $y $IW $true $false 40
        $script:cloudOnBtn = $onb
        $cb.add_CheckedChanged({
            $b = $script:cloudOnBtn; $b.Enabled = $this.Checked
            if ($this.Checked) { $b.BackColor = $script:Blue; $b.ForeColor = $script:White } else { $b.BackColor = Hex '#1F2939'; $b.ForeColor = $script:Muted }
        })
        $onb.add_Click({
            if (Send-CloudRequest @{ action = 'enable'; consent = $true; terms = '1' }) {
                $script:cloudSig = ''
                Show-Toast 'Bliss Cloud is on. Your first backup is starting now. The first one can take a while; after that only changes are sent.' 'good' 10
            }
        })
        $y += 52
        if ($s.external -and $s.external.enabled) { $y = Add-CloudDriveTile $f $s $M $y $IW $TP $mf $measure }
    } else {
        # ---------------- ON ----------------
        if (([string]$s.state -in @('full', 'over', 'error')) -and $s.message) {
            $h = & $measure ([string]$s.message) $mf ($IW - 2 * $TP)
            Add-CloudTile $M $y $IW ($h + 2 * $TP - 4)
            [void](New-Label $f ([string]$s.message) $mf $(if ($lvl -eq 2) { $script:Red } else { $script:Amber }) ($M + $TP) ($y + $TP - 2) ($IW - 2 * $TP) $h)
            $y += $h + 2 * $TP + 8
        }

        # storage
        $cap = 0.0; [void][double]::TryParse([string]$s.capGB, [ref]$cap)
        $used = 0.0; [void][double]::TryParse([string]$s.sizeGB, [ref]$used)
        if ($cap -gt 0) {
            [void](New-Label $f 'STORAGE' (Font 'Segoe UI Semibold' 7.5) $script:Blue ($M + 2) $y); $y += 18
            Add-CloudTile $M $y $IW 62
            $ft = ''; $fc = 0; if ([int]::TryParse([string]$s.filesTotal, [ref]$fc) -and $fc -gt 0) { $ft = " $($script:Dot) $('{0:N0}' -f $fc) file$(if ($fc -ne 1) { 's' })" }
            [void](New-Label $f ("$(Format-CloudSize $s) backed up$ft") (Font 'Segoe UI Semibold' 10) $script:Ink ($M + $TP) ($y + 10))
            $capL = New-Label $f ("of {0:N0} GB" -f $cap) (Font 'Segoe UI' 9) $script:Muted 0 ($y + 12)
            $capL.Left = $M + $IW - $TP - $capL.PreferredWidth
            $track = New-Object System.Windows.Forms.Panel; $track.SetBounds(($M + $TP), ($y + 40), ($IW - 2 * $TP), 8); $track.BackColor = Hex '#1F2939'
            $fill = New-Object System.Windows.Forms.Panel
            $fill.SetBounds(0, 0, [int]([math]::Max(0.0, [math]::Min(1.0, $used / $cap)) * ($IW - 2 * $TP)), 8)
            $fill.BackColor = $(if ($lvl -eq 2) { $script:Red } elseif ($lvl -eq 1 -or $used -ge $cap * 0.9) { $script:Amber } else { $script:Blue })
            $track.Controls.Add($fill); $f.Controls.Add($track)
            $y += 62 + 14
        }

        if ($s.tested -and $s.tested.at) {
            $tok = [bool]$s.tested.ok
            [void](New-Label $f ($(if ($tok) { [string][char]0x2713 + ' Backup tested and working ' + $script:Dot + ' ' + (Get-CloudTime ([string]$s.tested.at)) } else { 'Backup test found a problem - ' + (Company) + ' has been told' })) (Font 'Segoe UI' 8.5) $(if ($tok) { $script:Green } else { $script:Amber }) ($M + 2) ($y - 8)); $y += 16
        }

        # what gets backed up
        [void](New-Label $f 'WHAT GETS BACKED UP' (Font 'Segoe UI Semibold' 7.5) $script:Green ($M + 2) $y); $y += 18
        $rowsH = 2 * $TP - 4 + 26 + 3 * 28
        Add-CloudTile $M $y $IW $rowsH
        $ry = $y + $TP - 4
        $ok = New-Label $f ([string][char]0x25CF) (Font 'Segoe UI' 10) $script:Green ($M + $TP - 2) ($ry + 1)
        [void](New-Label $f 'Desktop, Documents, Pictures, bookmarks' (Font 'Segoe UI' 9.5) $script:Ink ($M + $TP + 18) ($ry + 2) ($IW - 2 * $TP - 90) 20)
        $al = New-Label $f 'Always on' (Font 'Segoe UI' 8.5) $script:Muted 0 ($ry + 4)
        $al.Left = $M + $IW - $TP - $al.PreferredWidth
        $ry += 28
        $skipped = @($s.skipped | ForEach-Object { [string]$_ })
        $left = @($s.leftOut | ForEach-Object { [string]$_ })
        $script:cloudBoxes = @{}
        foreach ($fn in 'Music', 'Videos', 'Downloads') {
            $gb = 0.0; if ($s.folderGB) { [void][double]::TryParse([string]$s.folderGB.$fn, [ref]$gb) }
            $over = ($fn -in $left -and $fn -notin $skipped)
            $cb = New-Object System.Windows.Forms.CheckBox
            $cb.Text = $fn; $cb.Font = Font 'Segoe UI' 9.5
            $cb.ForeColor = $(if ($over) { $script:Amber } else { $script:Ink })
            $cb.BackColor = $script:Tile
            $cb.Checked = ($fn -notin $skipped)
            $cb.SetBounds(($M + $TP - 2), $ry, 200, 24); $cb.Cursor = [System.Windows.Forms.Cursors]::Hand
            $cb.add_CheckedChanged({
                $skip = @(); foreach ($k in $script:cloudBoxes.Keys) { if (-not $script:cloudBoxes[$k].Checked) { $skip += $k } }
                [void](Send-CloudRequest @{ action = 'folders'; skip = $skip })
            })
            $script:cloudBoxes[$fn] = $cb
            $f.Controls.Add($cb)
            $note = if ($over) { 'Over limit' } else { '{0:N1} GB' -f $gb }
            $nl = New-Label $f $note (Font 'Segoe UI' 8.5) $(if ($over) { $script:Amber } else { $script:Muted }) 0 ($ry + 4)
            $nl.Left = $M + $IW - $TP - $nl.PreferredWidth
            $ry += 28
        }
        $y += $rowsH + 12

        # backup drive (plain copy on the client's own USB drive)
        if ($s.external -and $s.external.enabled) { $y = Add-CloudDriveTile $f $s $M $y $IW $TP $mf $measure }

        # find a file + more room
        $half = [int](($IW - 10) / 2)
        $fb = New-CloudButton $f 'Find a file or folder' $M $y $half $true $true 38
        $fb.add_Click({ Show-CloudFind })
        $up = New-CloudButton $f 'Upgrade storage' ($M + $half + 10) $y $half $false $true 38
        $up.add_Click({
            $u = Get-PortalLink
            if ($u) { Open-Target $u; Write-BillingEvent 2740 "Client opened My account from the Bliss Cloud window (upgrade storage)." }
            else { $r = Show-Dialog 'Need more room?' "Add another 100 GB, or move up to $(Tier-Name 3) for 200 GB plus remote help. Call $(Company) at $(Phone) and we'll switch it the same day." @("Call $(Company)", 'Not now'); if ($r -like 'Call*') { Show-Call } }
        })
        $y += 46
        $hw = New-Label $f 'How Bliss Cloud works' (Font 'Segoe UI Semibold' 8.5) $script:Blue ($M + 2) $y
        $hw.Cursor = [System.Windows.Forms.Cursors]::Hand; $hw.add_Click({ Show-CloudHowItWorks })
        $off = New-Label $f 'Turn off or delete backup' (Font 'Segoe UI' 8.5) $script:Dim 0 $y
        $off.Left = $M + $IW - $off.PreferredWidth
        $off.Cursor = [System.Windows.Forms.Cursors]::Hand
        $off.add_MouseEnter({ $this.ForeColor = $script:Muted }); $off.add_MouseLeave({ $this.ForeColor = $script:Dim })
        $off.add_Click({ Show-CloudTurnOff })
        $y += 24
    }

    # ---- fine print, always shown
    $sep = New-Object System.Windows.Forms.Panel; $sep.SetBounds($M, $y, $IW, 1); $sep.BackColor = $script:Border; $f.Controls.Add($sep)
    $y += 10
    $fp = "Bliss Cloud is a secondary backup only. Keep your own copy of important files on an external drive. $(Company) is not responsible for lost, corrupted, or exposed data."
    $ff = Font 'Segoe UI' 8
    $h = & $measure $fp $ff $IW
    [void](New-Label $f $fp $ff $script:Muted $M $y $IW $h); $y += $h + 2
    $vt = New-Label $f 'View terms' (Font 'Segoe UI Semibold' 8) $script:Blue $M $y
    $vt.Cursor = [System.Windows.Forms.Cursors]::Hand; $vt.add_Click({ Show-CloudTerms })
    $cl = New-Label $f 'Close' (Font 'Segoe UI Semibold' 8) $script:Muted 0 $y
    $cl.Left = $M + $IW - $cl.PreferredWidth; $cl.Cursor = [System.Windows.Forms.Cursors]::Hand
    $cl.add_Click({ $this.FindForm().Close() })
    $y += 28
    $f.ClientSize = New-Object System.Drawing.Size($CW, $y)
    $f.Region = $null
    $script:cloudSize = $f.ClientSize
    Update-CloudBg $f
    $f.ResumeLayout()
    $script:cloudSig = "$($s.updated)|$($s.state)|$($s.enabled)|$([int](Get-CloudMinutesSince ([string]$s.lastSuccess) -lt 10))"
}

# ---- How it works: a page next to the Bliss dashboard (written by the daily check), with a plain fallback
function Show-CloudHowItWorks {
    $p = Join-Path $env:ProgramData 'SWATPC\Bliss\Bliss Cloud - How it works.html'
    if (Test-Path $p) { Open-Target $p; return }
    [void](Show-Dialog 'How Bliss Cloud works' "Bliss Cloud backs up this computer every hour, sending only what changed. Desktop, Documents, Pictures and your bookmarks are always included; Music, Videos and Downloads you can turn on or off.`n`nEvery backup is kept for 30 days, then one per month for 6 months, so a deleted or damaged file can usually be brought back. Use 'Find a file' to restore one yourself, or call $(Company) at $(Phone).`n`nBliss Cloud is a second copy: please also keep important files on an external drive.")
}
# ---- turn off / delete (delete waits 7 days, and can be cancelled until then)
function Show-CloudTurnOff {
    $r = Show-Dialog 'Turn off Bliss Cloud?' "Turn off: backups stop, and your cloud copy is kept for 30 days in case you change your mind.`n`nDelete my backup: backups stop, and your backed-up files are permanently deleted from $(Company)'s servers after 7 days." @('Keep it on', 'Turn off', 'Delete my backup') 'warn'
    if ($r -eq 'Turn off') { if (Send-CloudRequest @{ action = 'disable' }) { $script:cloudSig = '' } }
    elseif ($r -eq 'Delete my backup') { Show-CloudDelete }
}
function Show-CloudDelete {
    $r = Show-Dialog 'Are you sure?' "This stops Bliss Cloud and permanently deletes every backed-up file of this computer from $(Company)'s servers. Once it's deleted, nobody - not even $(Company) - can get those files back.`n`nIf someone on the phone asked you to do this, stop and call $(Company) at $(Phone) first." @('Keep my backup', 'Continue') 'warn'
    if ($r -ne 'Continue') { return }
    $f = New-Object System.Windows.Forms.Form
    $f.FormBorderStyle = 'None'; $f.StartPosition = 'CenterScreen'; $f.TopMost = $true; $f.BackColor = $script:Tile; $f.KeyPreview = $true
    $f.Text = 'Delete my backup'; $f.ClientSize = New-Object System.Drawing.Size(440, 268)
    $bar = New-Object System.Windows.Forms.Panel; $bar.SetBounds(0, 0, 440, 4); $bar.BackColor = $script:Red; $f.Controls.Add($bar)
    [void](New-Label $f 'Delete my cloud backup' (Font 'Segoe UI Semibold' 13) $script:Ink 22 18)
    [void](New-Label $f "To confirm, type DELETE below. Your backup will be permanently deleted on $((Get-Date).AddDays(7).ToString('dddd, MMMM d')). Until then you can cancel from the cloud icon, and $(Company) will check in with you." (Font 'Segoe UI' 9.5) (Hex '#C5CCD8') 22 54 396 64)
    $tb = New-Object System.Windows.Forms.TextBox
    $tb.Font = Font 'Segoe UI' 12; $tb.SetBounds(22, 128, 396, 30); $tb.BackColor = $script:Bg; $tb.ForeColor = $script:Ink; $tb.BorderStyle = 'FixedSingle'; $tb.CharacterCasing = 'Upper'
    $f.Controls.Add($tb)
    $del = New-Object System.Windows.Forms.Button
    $del.Text = 'Delete forever'; $del.Font = Font 'Segoe UI Semibold' 9.5; $del.FlatStyle = 'Flat'; $del.FlatAppearance.BorderSize = 0
    $del.BackColor = Hex '#3A2328'; $del.ForeColor = $script:Muted; $del.Enabled = $false; $del.SetBounds(262, 204, 156, 40); $del.Cursor = [System.Windows.Forms.Cursors]::Hand
    $keep = New-Object System.Windows.Forms.Button
    $keep.Text = 'Keep my backup'; $keep.Font = Font 'Segoe UI Semibold' 9.5; $keep.FlatStyle = 'Flat'; $keep.FlatAppearance.BorderSize = 0
    $keep.BackColor = $script:Blue; $keep.ForeColor = $script:White; $keep.SetBounds(22, 204, 156, 40); $keep.Cursor = [System.Windows.Forms.Cursors]::Hand
    $keep.add_Click({ $this.FindForm().Close() })
    $script:cloudDelBtn = $del
    $tb.add_TextChanged({ $ok = ($this.Text.Trim() -ceq 'DELETE'); $b = $script:cloudDelBtn; $b.Enabled = $ok; if ($ok) { $b.BackColor = Hex '#C42B1C'; $b.ForeColor = $script:White } else { $b.BackColor = Hex '#3A2328'; $b.ForeColor = $script:Muted } })
    $script:cloudDelOk = $false
    $del.add_Click({ $script:cloudDelOk = $true; $this.FindForm().Close() })
    $f.Controls.Add($del); $f.Controls.Add($keep); $f.CancelButton = $keep
    $f.add_KeyDown({ if ($_.KeyCode -eq 'Escape') { $this.Close() } })
    Set-Rounded $f 14
    [void]$f.ShowDialog(); $f.Dispose()
    if ($script:cloudDelOk) {
        if (Send-CloudRequest @{ action = 'delete'; confirm = 'DELETE' }) {
            $script:cloudSig = ''
            Show-Toast "Your backup will be deleted in 7 days. You can cancel any time before then from the cloud icon." 'warn' 12
        }
    }
}
# ---- find a file and restore it (only this Windows user's own files; never overwrites)
function Get-CloudAnswer([string]$name) {
    $p = Join-Path $env:LOCALAPPDATA "SWATPC\BlissCloud\$name.json"
    try { if (Test-Path $p) { return (Get-Content $p -Raw -ErrorAction Stop | ConvertFrom-Json) } } catch { }
    $null
}
# opens the client's Bliss Backup drive in File Explorer (plain files - no special program needed)
function Open-CloudDrive {
    $s = Get-CloudStatus; $d = ''; if ($s.external) { $d = [string]$s.external.drive }
    $p = if ($d) { Join-Path "$d\" "Bliss Backup\$env:COMPUTERNAME" } else { '' }
    if ($p -and (Test-Path $p)) { Start-Process explorer.exe "`"$p`"" }
    else { [void](Show-Dialog 'Backup drive not plugged in' "Plug in your backup drive, wait a few seconds, and try again. Your files are in the 'Bliss Backup' folder on it." @('OK')) }
}
function Show-CloudFind([switch]$Deleted) {
    if ($script:cloudFind -and -not $script:cloudFind.IsDisposed) { $script:cloudFind.Activate(); if ($Deleted -and $script:cfUi) { & $script:cfUi.DoDeleted }; return }
    $f = New-Object System.Windows.Forms.Form
    $f.FormBorderStyle = 'None'; $f.StartPosition = 'CenterScreen'; $f.BackColor = $script:Bg; $f.KeyPreview = $true; $f.ShowInTaskbar = $true
    $f.Text = 'Bliss Cloud - Find a file or folder'; $f.ClientSize = New-Object System.Drawing.Size(600, 506)
    try { $ip = Join-Path $script:CloudRoot 'icons\cloud-ok.ico'; if (Test-Path $ip) { $f.Icon = New-Object System.Drawing.Icon($ip, 32, 32) } } catch { }
    Add-CloudDrag $f
    $hd = New-Label $f 'Find a file or folder' (Font 'Segoe UI Semibold' 14) $script:Ink 18 12; Add-CloudDrag $hd
    [void](New-Label $f 'Type part of a file or folder name, like "tax", "vacation" or ".pdf". Only your own files are searched.' (Font 'Segoe UI' 8.5) $script:Muted 20 42 520 18)
    $x = New-Object System.Windows.Forms.Label
    $x.Text = [string][char]0x2715; $x.Font = Font 'Segoe UI Symbol' 11; $x.ForeColor = $script:Ink; $x.TextAlign = 'MiddleCenter'
    $x.SetBounds(554, 10, 34, 34); $x.Cursor = [System.Windows.Forms.Cursors]::Hand
    $x.add_MouseEnter({ $this.BackColor = Hex '#C42B1C'; $this.ForeColor = $script:White }); $x.add_MouseLeave({ $this.BackColor = $script:Bg; $this.ForeColor = $script:Ink })
    $x.add_Click({ $this.FindForm().Close() }); $f.Controls.Add($x)
    $q = New-Object System.Windows.Forms.TextBox
    $q.Font = Font 'Segoe UI' 11; $q.SetBounds(20, 70, 300, 28); $q.BackColor = $script:Tile; $q.ForeColor = $script:Ink; $q.BorderStyle = 'FixedSingle'
    $f.Controls.Add($q)
    $sb = New-CloudButton $f 'Search' 330 68 100 $true $true 32
    $db = New-CloudButton $f 'Recently deleted' 440 68 140 $false $true 32
    $tt2 = New-Object System.Windows.Forms.ToolTip; $tt2.SetToolTip($db, 'Files and folders deleted in the last 30 days')
    $lv = New-Object System.Windows.Forms.ListView
    $lv.View = 'Details'; $lv.FullRowSelect = $true; $lv.MultiSelect = $false; $lv.HideSelection = $false; $lv.HeaderStyle = 'Nonclickable'
    $lv.SetBounds(20, 112, 560, 270); $lv.BackColor = $script:Tile; $lv.ForeColor = $script:Ink; $lv.BorderStyle = 'None'; $lv.Font = Font 'Segoe UI' 9.5
    [void]$lv.Columns.Add('Name', 180); [void]$lv.Columns.Add('Type', 56); [void]$lv.Columns.Add('Saved', 140); [void]$lv.Columns.Add('Location', 170)
    $f.Controls.Add($lv)
    # where to restore: the Desktop, or a flash drive / external drive that's plugged in
    [void](New-Label $f 'Restore to:' (Font 'Segoe UI Semibold' 9) $script:Ink 20 396)
    $dd = New-Object System.Windows.Forms.ComboBox
    $dd.DropDownStyle = 'DropDownList'; $dd.Font = Font 'Segoe UI' 9.5; $dd.SetBounds(100, 392, 360, 28)
    $dd.BackColor = $script:Tile; $dd.ForeColor = $script:Ink; $dd.FlatStyle = 'Flat'
    $f.Controls.Add($dd)
    $fill = {
        $c = $script:cfUi.Dest; $keep = if ($c.SelectedItem) { [string]$c.SelectedItem.Drive } else { '' }
        $c.Items.Clear()
        $sys = $env:SystemDrive
        $dfree = ''; try { $dfree = ' ({0:N0} GB free)' -f ((Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='$sys'").FreeSpace / 1GB) } catch { }
        [void]$c.Items.Add([pscustomobject]@{ Drive = ''; Text = "Desktop - Restored files$dfree" })
        try {
            foreach ($d in @(Get-CimInstance Win32_LogicalDisk -ErrorAction Stop | Where-Object { $_.DeviceID -ne $sys -and ($_.DriveType -eq 2 -or $_.DriveType -eq 3) -and $_.Size -gt 0 })) {
                $kind = if ($d.DriveType -eq 2) { 'Flash drive' } else { 'Drive' }
                $nm = if ($d.VolumeName) { $d.VolumeName } else { $kind }
                [void]$c.Items.Add([pscustomobject]@{ Drive = $d.DeviceID; Text = ('{0} {1} - {2} ({3:N1} GB free)' -f $d.DeviceID, $nm, $kind, ($d.FreeSpace / 1GB)) })
            }
        } catch { }
        $c.DisplayMember = 'Text'
        $c.SelectedIndex = 0
        for ($i = 0; $i -lt $c.Items.Count; $i++) { if ([string]$c.Items[$i].Drive -eq $keep) { $c.SelectedIndex = $i } }
    }
    $st = New-Label $f '' (Font 'Segoe UI' 9) $script:Muted 20 428 440 36
    $rb = New-CloudButton $f 'Restore' 474 392 106 $true $false 34
    [void](New-Label $f 'Restored files and folders go into a "Restored files" folder there. Nothing is overwritten.' (Font 'Segoe UI' 8) $script:Dim 20 474 560 18)
    $script:cfUi = @{ Form = $f; Q = $q; List = $lv; Status = $st; Restore = $rb; Search = $sb; Dest = $dd; FindId = ''; RestoreId = ''; DoDeleted = $null }
    & $fill
    $dd.add_DropDown($fill)   # plugged in a drive after opening? it shows up when the list is opened
    $doSearch = {
        $u = $script:cfUi; $t = $u.Q.Text.Trim()
        if ($t.Length -lt 2) { $u.Status.Text = 'Type at least 2 letters of the file name.'; return }
        $u.FindId = [guid]::NewGuid().ToString('N').Substring(0, 10); $u.RestoreId = ''
        $u.List.Items.Clear(); $u.Status.ForeColor = $script:Muted; $u.Status.Text = 'Searching your backup... this can take up to a minute.'
        $u.Restore.Enabled = $false; $u.Restore.BackColor = Hex '#1F2939'
        [void](Send-CloudRequest @{ action = 'find'; query = $t; id = $u.FindId })
    }
    $doDeleted = {
        $u = $script:cfUi
        $u.FindId = [guid]::NewGuid().ToString('N').Substring(0, 10); $u.RestoreId = ''
        $u.List.Items.Clear(); $u.Status.ForeColor = $script:Muted; $u.Status.Text = 'Looking for files deleted in the last 30 days... this can take a minute or two.'
        $u.Restore.Enabled = $false; $u.Restore.BackColor = Hex '#1F2939'
        [void](Send-CloudRequest @{ action = 'deleted'; id = $u.FindId })
    }
    $script:cfUi.DoDeleted = $doDeleted
    $db.add_Click($doDeleted)
    $sb.add_Click($doSearch)
    $q.add_KeyDown({ if ($_.KeyCode -eq 'Enter') { $_.SuppressKeyPress = $true; & $doSearch } }.GetNewClosure())
    $lv.add_SelectedIndexChanged({ $u = $script:cfUi; $on = ($u.List.SelectedItems.Count -gt 0 -and -not $u.RestoreId); $u.Restore.Enabled = $on; $u.Restore.BackColor = $(if ($on) { $script:Blue } else { Hex '#1F2939' }); $u.Restore.ForeColor = $(if ($on) { $script:White } else { $script:Muted }) })
    $rb.add_Click({
        $u = $script:cfUi; if ($u.List.SelectedItems.Count -lt 1) { return }
        $n = [int]$u.List.SelectedItems[0].Tag
        $u.RestoreId = [guid]::NewGuid().ToString('N').Substring(0, 10)
        $u.Restore.Enabled = $false; $u.Restore.BackColor = Hex '#1F2939'; $u.Status.ForeColor = $script:Muted; $u.Status.Text = 'Restoring...'
        $dest = if ($u.Dest.SelectedItem) { [string]$u.Dest.SelectedItem.Drive } else { '' }
        [void](Send-CloudRequest @{ action = 'restore'; n = $n; id = $u.RestoreId; dest = $dest })
    })
    $script:cfTimer = New-Object System.Windows.Forms.Timer
    $script:cfTimer.Interval = 1000
    $script:cfTimer.add_Tick({
        $u = $script:cfUi; if (-not $u) { return }
        if ($u.FindId) {
            $a = Get-CloudAnswer 'find'
            if ($a -and [string]$a.id -eq $u.FindId -and -not $a.busy) {
                $u.FindId = ''
                if (-not $a.ok) { $u.Status.ForeColor = $script:Amber; $u.Status.Text = [string]$a.message; return }
                $c = 0
                foreach ($r in @($a.results)) {
                    foreach ($v in @($r.versions)) {
                        $it = New-Object System.Windows.Forms.ListViewItem([string]$r.name)
                        $isF = ([string]$r.type -eq 'dir')
                        [void]$it.SubItems.Add($(if ($isF) { 'Folder' } else { 'File' }))
                        [void]$it.SubItems.Add($(if ($r.deleted) { 'deleted after ' + ([datetime]$v.modified).ToString('MMM d') } elseif ($isF) { 'as of ' + ([datetime]$v.modified).ToString('MMM d, h:mm tt') } else { ([datetime]$v.modified).ToString('MMM d, yyyy h:mm tt') }))
                        if ($isF) { $it.ForeColor = Hex '#9CC9FF' }
                        [void]$it.SubItems.Add([string]$r.folder)
                        $it.Tag = [int]$v.n; [void]$u.List.Items.Add($it); $c++
                    }
                }
                $u.Status.ForeColor = $script:Muted
                $u.Status.Text = if ($c -and [string]$a.mode -eq 'deleted') { "$c deleted item(s) you can get back. Pick one and click Restore." } elseif ($c) { "Found $(@($a.results).Count) match(es). Each line is a saved version - pick one and click Restore. Folders come back with everything inside." } else { [string]$a.message }
            }
        }
        if ($u.RestoreId) {
            $a = Get-CloudAnswer 'restore'
            if ($a -and [string]$a.id -eq $u.RestoreId -and $a.busy -and $a.message) { $u.Status.ForeColor = $script:Muted; $u.Status.Text = [string]$a.message }
            if ($a -and [string]$a.id -eq $u.RestoreId -and -not $a.busy) {
                $u.RestoreId = ''
                if ($a.ok) {
                    $u.Status.ForeColor = $script:Green; $u.Status.Text = [string]$a.message
                    try { if ($a.folder -and (Test-Path ([string]$a.folder))) { Start-Process explorer.exe "/select,`"$([string]$a.file)`"" } } catch { }
                } else {
                    $u.Status.ForeColor = $script:Amber; $u.Status.Text = [string]$a.message
                    if ($a.nospace) { [void](Show-Dialog 'Not enough space on your hard drive' ([string]$a.message) @('OK') 'warn') }
                }
            }
        }
    })
    $script:cfTimer.Start()
    $f.add_KeyDown({ if ($_.KeyCode -eq 'Escape') { $this.Close() } })
    $f.add_FormClosed({ if ($script:cfTimer) { $script:cfTimer.Stop(); $script:cfTimer.Dispose(); $script:cfTimer = $null }; $script:cfUi = $null; $script:cloudFind = $null })
    $script:cloudFind = $f
    $f.add_Shown({ try { [void](Set-WinCorners $this) } catch { }; $script:cfUi.Q.Focus() })
    $f.Show(); $f.Activate()
    if ($Deleted) { & $doDeleted }
}
function Show-CloudWindow {
    if (-not (Test-Cloud)) { Open-Dashboard; return }
    try { $script:panel.Hide() } catch { }
    if ($script:cloudWin -and -not $script:cloudWin.IsDisposed) { $script:cloudWin.Close(); return }   # tray click again closes it
    $f = New-Object System.Windows.Forms.Form
    $f.FormBorderStyle = 'None'; $f.StartPosition = 'CenterScreen'; $f.TopMost = $false; $f.ShowInTaskbar = $true
    $f.BackColor = $script:Bg; $f.BackgroundImageLayout = 'None'; $f.Text = 'Bliss Cloud backup'; $f.KeyPreview = $true
    try { $ip = Join-Path $script:CloudRoot 'icons\cloud-ok.ico'; if (Test-Path $ip) { $f.Icon = New-Object System.Drawing.Icon($ip, 32, 32) } } catch { }
    Set-DoubleBuffer $f
    Add-CloudDrag $f
    $f.add_KeyDown({ if ($_.KeyCode -eq 'Escape') { $this.Close() } })
    $script:cloudWin = $f
    $script:cloudSig = ''
    Render-Cloud
    # refresh every 3 seconds while open, but only rebuild when something changed (keeps clicks smooth)
    $script:cloudTimer = New-Object System.Windows.Forms.Timer
    $script:cloudTimer.Interval = 3000
    $script:cloudTimer.add_Tick({
        $s = Get-CloudStatus
        $sig = "$($s.updated)|$($s.state)|$($s.enabled)|$([int](Get-CloudMinutesSince ([string]$s.lastSuccess) -lt 10))"
        if ($sig -ne $script:cloudSig) { Render-Cloud }
    })
    $script:cloudTimer.Start()
    $f.add_FormClosed({ if ($script:cloudTimer) { $script:cloudTimer.Stop(); $script:cloudTimer.Dispose(); $script:cloudTimer = $null }; $script:cloudWin = $null })
    $f.add_Shown({
        try { if ($script:cloudSize -and $this.ClientSize -ne $script:cloudSize) { $this.ClientSize = $script:cloudSize } } catch { }
        try { [void](Set-WinCorners $this) } catch { }
    })
    $f.Show()
    $f.Activate()
}

# cloud tray icon (status only; click opens the Bliss Cloud window)
$script:cloudTray = $null
function Refresh-CloudTray {
    if (-not (Test-Cloud)) {
        if ($script:cloudTray) { $script:cloudTray.Visible = $false; $script:cloudTray.Dispose(); $script:cloudTray = $null }
        return
    }
    $s = Get-CloudStatus
    $lvl = Get-CloudLevel $s
    if (-not $script:cloudTray) {
        $script:cloudTray = New-Object System.Windows.Forms.NotifyIcon
        $script:cloudTray.add_MouseUp({ Show-CloudWindow })
        $script:cloudTray.Visible = $true
    }
    $n = switch ($lvl) { -1 { 'off' } 1 { 'warn' } 2 { 'over' } default { 'ok' } }
    $p = Join-Path $script:CloudRoot "icons\cloud-$n.ico"
    try { if (Test-Path $p) { $isz = [System.Windows.Forms.SystemInformation]::SmallIconSize; $script:cloudTray.Icon = New-Object System.Drawing.Icon($p, $isz.Width, $isz.Height) } } catch { }   # right size for the screen's scaling, so it isn't blurry or tiny
    $script:cloudTray.Text = Trunc "Bliss Cloud: $(Get-CloudShort $s)"
    # a pending delete: remind once when 48 hours are left (remembered per delete date)
    $da = [datetime]::MinValue
    if ($s.deleteAt -and [datetime]::TryParse([string]$s.deleteAt, [ref]$da)) {
        $left = ($da - (Get-Date)).TotalHours
        $mark = Join-Path $env:LOCALAPPDATA 'SWATPC\BlissCloud\delete-reminded.txt'
        $done = ''; try { if (Test-Path $mark) { $done = (Get-Content $mark -Raw).Trim() } } catch { }
        if ($left -gt 0 -and $left -le 48 -and $done -ne [string]$s.deleteAt -and -not $script:busy) {
            try { New-Item -ItemType Directory -Force -Path (Split-Path $mark) | Out-Null; Set-Content $mark ([string]$s.deleteAt) } catch { }
            $r = Show-Dialog 'Your cloud backup will be deleted soon' "On $($da.ToString('dddd, MMMM d, h:mm tt')) this computer's Bliss Cloud backup will be permanently deleted, as you asked. After that, those files can't be brought back.`n`nChanged your mind? Cancel now and nothing is lost." @('Cancel delete', 'Let it delete') 'warn'
            if ($r -eq 'Cancel delete') { if (Send-CloudRequest @{ action = 'canceldelete' }) { Show-Toast 'Delete cancelled. Your cloud backup is safe.' 'good' 8 } }
        }
    }
    # tell the client once when it fills up (not every refresh)
    $st = [string]$s.state
    if ($st -ne $script:cloudLastState) {
        if ($script:cloudLastState -and $st -in 'full', 'over') {
            Show-Toast 'Your cloud backup is full. Click here to turn something off or add more storage.' 'warn' 12 { Show-CloudWindow }
        }
        $script:cloudLastState = $st
    }
}

# ------------------------------------------------------------ tray icon
$logoIco = Join-Path $PSScriptRoot 'logo.ico'
$script:icons = @(
    $(if (Test-Path $logoIco) { New-Object System.Drawing.Icon $logoIco } else { [System.Drawing.Icon]::FromHandle((New-ShieldBitmap 32 ([System.Drawing.Color]::FromArgb(34, 160, 70)) $true).GetHicon()) }),
    [System.Drawing.Icon]::FromHandle((New-ShieldBitmap 32 ([System.Drawing.Color]::FromArgb(230, 160, 20)) $false).GetHicon()),
    [System.Drawing.Icon]::FromHandle((New-ShieldBitmap 32 ([System.Drawing.Color]::FromArgb(210, 40, 40)) $false).GetHicon())
)
function Trunc([string]$s) { if ($s.Length -gt 63) { $s.Substring(0, 63) } else { $s } }

$script:tray = New-Object System.Windows.Forms.NotifyIcon
$script:tray.Icon = $script:icons[1]
$script:tray.Text = Trunc "Protected by $(Brand)"
$script:tray.Visible = $true
$script:tray.add_MouseUp({
    if ($script:panel.Visible) { $script:panel.Hide(); return }
    if ($script:hiddenAt -and ((Get-Date) - $script:hiddenAt).TotalMilliseconds -lt 400) { return }
    # payment / trial needs attention: first click shows the payment card; click again (card open) = the panel
    if ($_.Button -eq [System.Windows.Forms.MouseButtons]::Left -and -not ($script:billCard -and -not $script:billCard.IsDisposed)) {
        try { if ((Get-BillingAttention) -gt 0) { Show-BillingNow; return } } catch { }
    }
    Show-Panel
})
$script:tray.add_BalloonTipClicked({ Show-Panel })

$script:lastState = -1
function Refresh-Tray([bool]$notify) {
    $st = Get-State
    $script:stateCache = $st
    $att = 0; try { $att = Get-BillingAttention } catch { }
    $script:attention = $att
    $script:tray.Icon = $script:icons[[math]::Max($st.State, $att)]
    if ($st.State -eq 0 -and $att -gt 0) { $script:tray.Text = Trunc "$(Brand): needs attention - click here" }
    elseif ($st.State -eq 0) { $script:tray.Text = Trunc "Protected by $(Brand)" }
    else { $script:tray.Text = Trunc "$(Brand): protected, we're on it" }
    if ($notify -and $st.State -eq 2 -and $script:lastState -ne 2) {
        Show-Toast "Your antivirus protection is turned off. Please contact $(Company) at $(Phone)." 'warn' 15 { Show-Panel }
    }
    $script:lastState = $st.State
}

$script:timer = New-Object System.Windows.Forms.Timer
$script:timer.Interval = 5 * 60 * 1000
$script:timer.add_Tick({ Load-Config; Refresh-Tray $true })
$script:timer.Start()

$script:cmdTimer = New-Object System.Windows.Forms.Timer
$script:cmdTimer.Interval = 20 * 1000
$script:cmdTimer.add_Tick({ Reset-StuckPoll; Poll-Commands })
if ($script:cmdTopic -and (C 'CommandKey')) { $script:cmdTimer.Start() }

# ------------------------------------------------------------ restart to finish Windows updates
$script:rebootNeeded = $false
function Start-UpdateRestart {
    $r = Show-Dialog 'Restart to finish updates?' "Windows has installed updates and needs to restart to finish.`n`nPlease save your work and close your programs first. The restart may take a few extra minutes while updates finish, so don't turn off your computer." @('Restart now', 'Later')
    if ($r -ne 'Restart now') { return }
    $ok = $true
    try { $p = Start-Process shutdown.exe -ArgumentList '/r /t 20 /c "Restarting to finish Windows updates. Save your work now."' -WindowStyle Hidden -Wait -PassThru; $ok = ($p.ExitCode -eq 0) } catch { $ok = $false }
    if (-not $ok) { [void](Show-Dialog "Couldn't restart" "Please restart from the Start menu: click Start, then Power, then Update and restart." @('OK') 'warn'); return }
    Show-Toast 'Restarting in 20 seconds to finish updates. Click here to cancel.' 'warn' 18 {
        try { Start-Process shutdown.exe -ArgumentList '/a' -WindowStyle Hidden -Wait } catch { }
        Show-Toast 'Restart canceled. You can restart later from the SWAT PC icon.' 'info' 6
    }
}

# ------------------------------------------------------------ remote tool review
# Bliss asks ONCE about remote-access tools that were already installed when it arrived.
# The answer goes to a file; the SYSTEM side decides (a recently installed tool stays blocked).
$script:reviewFile = Join-Path $env:ProgramData 'SWATPC\app-review.json'
$script:reviewAns  = Join-Path $env:ProgramData 'SWATPC\events\app-review-answers.json'
$script:reviewBusy = $false
$script:reviewSnooze = @{}
function Save-ReviewAnswer([string]$name, [string]$answer) {
    $h = @{}
    try { $j = Get-Content $script:reviewAns -Raw -ErrorAction Stop | ConvertFrom-Json; foreach ($p in $j.PSObject.Properties) { $h[$p.Name] = $p.Value } } catch { }
    $h[$name] = @{ Answer = $answer; At = (Get-Date).ToString('s'); User = $env:USERNAME }
    try { $h | ConvertTo-Json -Depth 3 | Set-Content $script:reviewAns -Encoding UTF8 } catch { }
    try { Start-Process schtasks.exe -ArgumentList '/run /tn "SWAT PC Bliss Net Check"' -WindowStyle Hidden } catch { }
}
function Check-Review {
    if ($script:reviewBusy) { return }
    $rv = $null
    try { $rv = Get-Content $script:reviewFile -Raw -ErrorAction Stop | ConvertFrom-Json } catch { return }
    $answered = @{}
    try { $j = Get-Content $script:reviewAns -Raw -ErrorAction Stop | ConvertFrom-Json; foreach ($p in $j.PSObject.Properties) { $answered[$p.Name] = 1 } } catch { }
    foreach ($p in $rv.PSObject.Properties) {
        $n = $p.Name
        if ($p.Value.Status -ne 'pending' -or $answered.ContainsKey($n)) { continue }
        $script:reviewBusy = $true
        try {
            # Asked ONCE (3.9.28). Closing the window counts as an answer ("noanswer") - never asked again.
            $r = Show-Dialog "$n was found on your computer" ("We noticed $n is installed on your computer. $n is a remote-access program - it lets someone control your computer from somewhere else, and scammers use it too.`n`nDid you install it, and do you use it? Or would you like us to remove it?`n`nIf someone on the phone is telling you to click a button right now, click Remove it and hang up.") @('Remove it', 'I use it') 'warn'
            if ($r -eq 'I use it') {
                Save-ReviewAnswer $n 'keep'
                if ($p.Value.Recent) {
                    [void](Show-Dialog 'Thanks for letting us know' "For your safety, $n stays blocked until $(Company) checks with you. We'll be in touch shortly.`n`nIf someone called you and asked you to install it, hang up. It's a scam. Call $(Company) at $(Phone)." @('OK') 'warn')
                } else {
                    [void](Show-Dialog 'Got it' "$n will keep working. If you ever stop using it, call $(Company) and we'll block it for you.")
                }
            } elseif ($r -eq 'Remove it') {
                Save-ReviewAnswer $n 'remove'
                [void](Show-Dialog 'Done' "$n is being removed from your computer now. Nothing else for you to do.")
            } else { Save-ReviewAnswer $n 'noanswer' }
        } finally { $script:reviewBusy = $false }
        return
    }
}
$script:reviewTimer = New-Object System.Windows.Forms.Timer
$script:reviewTimer.Interval = 60 * 1000
$script:reviewTimer.add_Tick({ Check-Review })
$script:reviewTimer.Start()

# ------------------------------------------------------------ billing / trial notice (3.10.0)
# The SYSTEM side writes billing-notice.json when this PC needs one (Level tag BLISS-BILLING, or a walk-in
# trial near/after its end). Rules: at most once every IntervalDays for the whole PC (all users share one
# record), never over full-screen apps / presentations / Focus, never in the first 10 minutes after sign-in,
# never on top of another SWAT PC window, and never once config.ini no longer has the flag.
# It's a small card in the corner - it never blocks the computer, and closing it is always fine.
$script:billFile    = Join-Path $env:ProgramData 'SWATPC\billing-notice.json'
$script:billShown   = Join-Path $env:ProgramData 'SWATPC\events\billing-notice-state.json'
$script:billLog     = Join-Path $env:ProgramData 'SWATPC\events\billing.log'
$script:billBusy    = $false
$script:billCard    = $null
$script:trayStarted = Get-Date

function Write-BillingEvent([int]$id, [string]$msg) {
    try { Write-EventLog -LogName Application -Source 'SWATPC Bliss' -EventId $id -EntryType Information -Message "$msg ($env:USERNAME on $env:COMPUTERNAME)" -ErrorAction Stop } catch { }
    try { Add-Content -Path $script:billLog -Value ("{0}|{1}|{2}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $env:USERNAME, $msg) } catch { }
}

# Windows' own "is now a good time?" answer. 5 = QUNS_ACCEPTS_NOTIFICATIONS. Anything else (full-screen
# game or video, presentation mode, busy, quiet time, locked) = not now. If Windows can't answer, not now.
$script:QunsCode = 'if (-not $script:SwatQuns) {
    $asm = [AppDomain]::CurrentDomain.DefineDynamicAssembly((New-Object Reflection.AssemblyName ''SwatPcQuns''), ''Run'')
    $tb = $asm.DefineDynamicModule(''SwatPcQuns'').DefineType(''SwatPcQuns.Shell'', ''Public, Class'')
    $m = $tb.DefinePInvokeMethod(''SHQueryUserNotificationState'', ''shell32.dll'', [Reflection.MethodAttributes]''Public, Static, PinvokeImpl'',
        [Reflection.CallingConventions]::Standard, [int], [Type[]]@([int].MakeByRefType()),
        [Runtime.InteropServices.CallingConvention]::Winapi, [Runtime.InteropServices.CharSet]::Auto)
    $m.SetImplementationFlags(''PreserveSig'')
    $script:SwatQuns = $tb.CreateType()
}
$st = 0
$hr = $script:SwatQuns::SHQueryUserNotificationState([ref]$st)
if ($hr -ne 0) { -1 } else { $st }'
function Test-GoodTimeForNotice {
    try { return ((& ([scriptblock]::Create($script:QunsCode))) -eq 5) } catch { return $false }
}

function Get-BillingNotice {
    $n = $null
    try { $n = Get-Content $script:billFile -Raw -ErrorAction Stop | ConvertFrom-Json } catch { return $null }
    $mode = [string]$n.Mode
    if ($mode -eq 'billing' -and (C 'Billing' '0') -ne '1') { return $null }   # tag removed: stop at once
    if ($mode -like 'trial-*' -and -not (Is-Trial)) { return $null }          # converted / not a trial
    if ($mode -eq 'plan-ended' -and (Is-Trial)) { return $null }
    if ($mode -notin 'billing', 'trial-ending', 'trial-expired', 'plan-ended') { return $null }
    $n
}

# Claims the "shown" slot for the whole PC. $true = this tray may show it now.
function Request-BillingSlot($n) {
    $every = 7; [void][int]::TryParse([string]$n.IntervalDays, [ref]$every); $every = [math]::Max(1, $every)
    $mx = $null; $ok = $false
    try {
        $mx = New-Object System.Threading.Mutex($false, 'Global\SWATPC-Bliss-Billing')
        try { [void]$mx.WaitOne(5000) } catch [System.Threading.AbandonedMutexException] { }
        $st = $null
        try { $st = Get-Content $script:billShown -Raw -ErrorAction Stop | ConvertFrom-Json } catch { }
        $last = [datetime]::MinValue
        if ($st -and [datetime]::TryParse([string]$st.LastShownAt, [ref]$last) -and ((Get-Date) - $last).TotalDays -lt $every) { return $false }
        $cnt = 0; if ($st) { [void][int]::TryParse([string]$st.Count, [ref]$cnt) }
        $rec = [ordered]@{ LastShownAt = (Get-Date).ToString('s'); Mode = [string]$n.Mode; Id = [string]$n.Id; User = $env:USERNAME; Count = $cnt + 1 }
        ([pscustomobject]$rec) | ConvertTo-Json | Set-Content $script:billShown -Encoding UTF8 -ErrorAction Stop
        $ok = $true
    } catch { $ok = $false }
    finally { if ($mx) { try { $mx.ReleaseMutex() } catch { }; $mx.Dispose() } }
    $ok
}

function Get-BillingText($n) {
    $co = Company; $ph = Phone
    $call = if ($ph) { "call $co at $ph" } else { "call $co" }
    $planName = "$(C 'PlanName' 'Bliss') $([string]$n.Plan)".Trim()
    $hasUrl = Test-PublicLink ([string]$n.Url)
    switch ([string]$n.Mode) {
        'billing' {
            @{
                Title  = "A quick note about your $co protection"
                Body   = "Your computer is still protected. The payment method we have on file for your $co plan needs to be updated - it only takes a minute.`n`n" + $(if ($hasUrl) { "Click the button below to update it securely, or $call and we'll be glad to help." } else { "Please $call and we'll be glad to help." })
                Button = 'Update payment method'
            }
        }
        'trial-ending' {
            $d = 0; [void][int]::TryParse([string]$n.DaysLeft, [ref]$d)
            $when = if ($d -le 1) { 'tomorrow' } else { "in $d days" }
            @{
                Title  = "Your free $co trial ends $when"
                Body   = "We hope $(C 'PlanName' 'Bliss') has been keeping your computer safe and running smoothly. To keep your protection, sign up for $planName - monthly, no contract.`n`n" + $(if ($hasUrl) { "Click Sign up below, or $call." } else { "Just $call and we'll set it up." })
                Button = 'Sign up'
            }
        }
        'plan-ended' {
            $rd = ''; try { if ($n.RemoveDate) { $rd = ([datetime][string]$n.RemoveDate).ToString('MMMM d') } } catch { }
            @{
                Title  = "Your $co plan has ended"
                Body   = "Your $co protection plan has ended, so $(C 'PlanName' 'Bliss') will be removed from this computer$(if ($rd) { " on $rd" }). Windows' built-in antivirus stays on.`n`nWant to keep your protection? Please $call - it only takes a few minutes."
                Button = 'OK'
            }
        }
        'trial-expired' {
            $rd = ''; try { if ($n.RemoveDate) { $rd = ([datetime][string]$n.RemoveDate).ToString('MMMM d') } } catch { }
            @{
                Title  = "Your free $co trial has ended"
                Body   = "Thanks for trying $(C 'PlanName' 'Bliss')! To keep your protection, sign up for $planName - monthly, no contract." + $(if ($rd) { " If we don't hear from you, the trial removes itself on $rd. Windows' built-in antivirus stays on." } else { '' }) + "`n`n" + $(if ($hasUrl) { "Click Sign up below, or $call." } else { "Just $call and we'll set it up." })
                Button = 'Sign up'
            }
        }
    }
}

function Close-BillingCard {
    try { if ($script:billCard -and -not $script:billCard.IsDisposed) { $script:billCard.Close() } } catch { }
    $script:billCard = $null
    $script:billBusy = $false
}

function Show-BillingCard($n) {
    $t = Get-BillingText $n
    if (-not $t) { return }
    $url = [string]$n.Url
    $hasUrl = Test-PublicLink $url
    $W = 400; $pad = 18
    $f = New-Object System.Windows.Forms.Form
    $f.FormBorderStyle = 'None'; $f.ShowInTaskbar = $false; $f.TopMost = $true; $f.StartPosition = 'Manual'
    $f.BackColor = $script:Tile; $f.Text = (Brand)
    Set-DoubleBuffer $f
    $bar = New-Object System.Windows.Forms.Panel
    $bar.SetBounds(0, 0, 4, 400); $bar.BackColor = $script:Blue
    $f.Controls.Add($bar)
    $icon = New-Object System.Windows.Forms.PictureBox
    $icon.SetBounds(($pad + 2), 16, 28, 28); $icon.SizeMode = 'Zoom'; $icon.BackColor = [System.Drawing.Color]::Transparent
    $icon.Image = New-ShieldBitmap 28 ([System.Drawing.Color]::FromArgb(52, 211, 153)) $true
    $f.Controls.Add($icon)
    [void](New-Label $f ((Brand).ToUpper()) (Font 'Segoe UI Semibold' 7.5) $script:Muted ($pad + 40) 14)
    $tf = Font 'Segoe UI Semibold' 11
    $tw = $W - $pad - 40 - 30
    $tsz = [System.Windows.Forms.TextRenderer]::MeasureText($t.Title, $tf, (New-Object System.Drawing.Size($tw, 0)), [System.Windows.Forms.TextFormatFlags]::WordBreak)
    [void](New-Label $f $t.Title $tf $script:Ink ($pad + 38) 30 $tw ($tsz.Height + 2))
    $by0 = 30 + $tsz.Height + 8
    $mf = Font 'Segoe UI' 9.5
    $mw = $W - $pad - 40 - $pad
    $sz = [System.Windows.Forms.TextRenderer]::MeasureText($t.Body, $mf, (New-Object System.Drawing.Size($mw, 0)), [System.Windows.Forms.TextFormatFlags]::WordBreak)
    [void](New-Label $f $t.Body $mf (Hex '#C5CCD8') ($pad + 40) $by0 $mw ($sz.Height + 6))
    $x = New-Label $f ([string][char]0xE711) (Font 'Segoe MDL2 Assets' 8) $script:Muted ($W - 24) 12
    $x.Cursor = [System.Windows.Forms.Cursors]::Hand
    $x.add_Click({ Write-BillingEvent 2723 "Closed the $([string]$script:billNotice.Mode) notice"; Close-BillingCard })
    $by = $by0 + $sz.Height + 16
    $bx = $W - $pad
    $labels = if ($hasUrl) { @($t.Button, 'Remind me later') } else { @('OK') }
    for ($i = $labels.Count - 1; $i -ge 0; $i--) {
        $b = New-Object System.Windows.Forms.Button
        $b.Text = $labels[$i]
        $b.Font = Font 'Segoe UI Semibold' 9
        $b.FlatStyle = 'Flat'
        $b.Cursor = [System.Windows.Forms.Cursors]::Hand
        $bw = [math]::Max(90, [System.Windows.Forms.TextRenderer]::MeasureText($b.Text, $b.Font).Width + 30)
        $bx -= $bw
        $b.SetBounds($bx, $by, $bw, 34)
        $bx -= 8
        if ($i -eq 0) { $b.BackColor = $script:Blue; $b.ForeColor = $script:White; $b.FlatAppearance.BorderSize = 0 }
        else { $b.BackColor = Hex '#1F2939'; $b.ForeColor = $script:Ink; $b.FlatAppearance.BorderColor = Hex '#2C374A'; $b.FlatAppearance.BorderSize = 1 }
        $b.Region = New-Object System.Drawing.Region((Get-RoundPath $bw 34 9))
        if ($i -eq 0 -and $hasUrl) {
            $b.add_Click({ $nn = $script:billNotice; Close-BillingCard; Open-BillingLink $nn 'notice' })
        } else {
            $b.add_Click({ Write-BillingEvent 2723 "Chose '$($this.Text)' on the $([string]$script:billNotice.Mode) notice"; Close-BillingCard })
        }
        $f.Controls.Add($b)
    }
    # The card may take focus when it appears. Park that focus on an invisible do-nothing button, so a
    # client who is typing (Enter / Space) can never press "Update payment method" or "Sign up" by accident.
    $sink = New-Object System.Windows.Forms.Button
    $sink.SetBounds(-100, -100, 1, 1); $sink.TabStop = $false
    $f.Controls.Add($sink)
    foreach ($c in $f.Controls) { if ($c -is [System.Windows.Forms.Button] -and $c -ne $sink) { $c.TabStop = $false } }
    $f.add_Shown({ try { $sk = $this.Controls | Where-Object { $_ -is [System.Windows.Forms.Button] -and $_.Left -lt 0 } | Select-Object -First 1; if ($sk) { $this.ActiveControl = $sk } } catch { } })
    $H = $by + 34 + $pad
    $f.ClientSize = New-Object System.Drawing.Size($W, $H)
    $bar.Height = $H
    $wa = [System.Windows.Forms.Screen]::PrimaryScreen.WorkingArea
    $f.Left = $wa.Right - $W - 12; $f.Top = $wa.Bottom - $H - 12
    Set-Rounded $f 12
    # closes by itself after 10 minutes if nobody is at the computer
    $tm = New-Object System.Windows.Forms.Timer
    $tm.Interval = 10 * 60 * 1000
    $tm.add_Tick({ $this.Stop(); $this.Dispose(); if ($script:billCard) { Close-BillingCard } })
    $f.add_FormClosed({ $script:billCard = $null; $script:billBusy = $false })
    $script:billCard = $f
    $f.Show()
    $tm.Start()
}

function Open-BillingLink($nn, [string]$from) {
    if (-not $nn -or -not (Test-PublicLink ([string]$nn.Url))) {
        [void](Show-Dialog "Call $(Company)" "Please call $(Company) at $(Phone) and we'll be glad to help.")
        return
    }
    Open-Target ([string]$nn.Url)
    $what = if ([string]$nn.Mode -eq 'billing') { 'opened the update-payment link' } else { "opened the sign-up link ($([string]$nn.Plan))" }
    Write-BillingEvent 2721 "Client $what from the $from ($([string]$nn.Mode))"
    [void](Send-Ntfy "Bliss billing: $(Who) ($env:COMPUTERNAME)" "Client $what from the $from.`nNotice: $([string]$nn.Mode)`nComputer: $env:COMPUTERNAME" 2 @('credit_card'))
    Show-Toast "Thank you! Your browser is opening. Questions? Call $(Company) at $(Phone)." 'good' 8
}

# Attention color while a payment / trial notice is active: 0 = none, 1 = yellow, 2 = red.
#   billing: yellow for the first IntervalDays (default 7) after BLISS-BILLING first appeared, then red
#   trial:   yellow in the final days before it ends, red once it has ended
function Get-BillingAttention {
    $n = Get-BillingNotice
    if (-not $n) { return 0 }
    switch ([string]$n.Mode) {
        'trial-expired' { return 2 }
        'plan-ended'    { return 2 }
        'trial-ending'  { return 1 }
        'billing' {
            $every = 7; [void][int]::TryParse([string]$n.IntervalDays, [ref]$every)
            $since = [datetime]::MinValue
            if ([datetime]::TryParse([string]$n.Since, [ref]$since) -and ((Get-Date) - $since).TotalDays -ge [math]::Max(1, $every)) { return 2 }
            if ([string]$n.Level -eq 'red') { return 2 }
            return 1
        }
    }
    0
}

# The client asked for it (clicked the shield / "Needs attention"): show the card now.
# User-initiated, so it does NOT count against the once-every-few-days limit and sends no "shown" alert.
function Show-BillingNow {
    if ($script:billCard -and -not $script:billCard.IsDisposed) { try { $script:billCard.Activate() } catch { }; return }
    $n = Get-BillingNotice
    if (-not $n) { return }
    $script:billBusy = $true
    $script:billNotice = $n
    try { Show-BillingCard $n; Write-BillingEvent 2724 "Client opened the $([string]$n.Mode) notice from the tray" } catch { Close-BillingCard }
}

function Check-BillingNotice {
    if ($script:billBusy -or $script:busy -or $script:reviewBusy -or $script:webBusy) { return }
    if (((Get-Date) - $script:trayStarted).TotalMinutes -lt 10) { return }
    if ($script:panel -and $script:panel.Visible) { return }
    Load-Config
    $n = Get-BillingNotice
    if (-not $n) { return }
    if (-not (Test-GoodTimeForNotice)) { return }
    if (-not (Request-BillingSlot $n)) { return }
    $script:billBusy = $true
    $script:billNotice = $n
    try {
        Show-BillingCard $n
        Write-BillingEvent 2720 "Showed the $([string]$n.Mode) notice$(if (-not (Test-PublicLink ([string]$n.Url))) { ' (no link set - phone number only)' })"
        [void](Send-Ntfy "Bliss billing notice shown: $(Who) ($env:COMPUTERNAME)" "Notice: $([string]$n.Mode)$(if ($n.Plan) { " ($([string]$n.Plan))" })`nNext one no sooner than $([string]$n.IntervalDays) day(s).$(if (-not (Test-PublicLink ([string]$n.Url))) { "`nNo link set - client only sees your phone number." })" 2 @('credit_card'))
    } catch { Close-BillingCard }
}
$script:billTimer = New-Object System.Windows.Forms.Timer
$script:billTimer.Interval = 10 * 60 * 1000
$script:billTimer.add_Tick({ Check-BillingNotice })
$script:billTimer.Start()

# ------------------------------------------------------------ blocked-website notices
# Bliss points blocked scam sites at 127.84.80.1. We listen there, see which site the browser
# asked for, and explain it instead of leaving a blank "can't reach this page".
$script:webListeners = @()
function Start-WebListeners {
    foreach ($port in 443, 80) {
        if ($script:webListeners | Where-Object { $_.Port -eq $port }) { continue }
        try {
            $wl = New-Object System.Net.Sockets.TcpListener([System.Net.IPAddress]::Parse('127.84.80.1'), $port)
            $wl.Start()
            $script:webListeners += @{ L = $wl; Port = $port }
        } catch { }
    }
}
Start-WebListeners
$script:webShown = @{}
$script:webQueue = New-Object System.Collections.Generic.List[string]
$script:actQueue = New-Object System.Collections.Generic.List[string]
$script:webBusy = $false

function Get-Sni([byte[]]$b, [int]$n) {
    try {
        if ($n -lt 44 -or $b[0] -ne 0x16 -or $b[5] -ne 1) { return $null }
        $p = 43
        $p += 1 + $b[$p]
        $p += 2 + ([int]$b[$p] * 256 + $b[$p + 1])
        $p += 1 + $b[$p]
        $end = [math]::Min($n, $p + 2 + ([int]$b[$p] * 256 + $b[$p + 1])); $p += 2
        while ($p + 4 -le $end) {
            $type = [int]$b[$p] * 256 + $b[$p + 1]; $len = [int]$b[$p + 2] * 256 + $b[$p + 3]; $p += 4
            if ($type -eq 0) { $nl = [int]$b[$p + 3] * 256 + $b[$p + 4]; return [Text.Encoding]::ASCII.GetString($b, $p + 5, $nl).ToLower() }
            $p += $len
        }
    } catch { }
    $null
}
function Get-HttpHost([byte[]]$b, [int]$n) {
    if ($n -le 0) { return $null }
    $t = [Text.Encoding]::ASCII.GetString($b, 0, $n)
    if ($t -match '(?im)^Host:\s*([^\s:]+)') { return $Matches[1].ToLower() }
    $null
}
function Get-BlockedPage([string]$site) {
    $h = [Net.WebUtility]::HtmlEncode($site); $co = [Net.WebUtility]::HtmlEncode((Company)); $ph = [Net.WebUtility]::HtmlEncode((Phone))
    $plan = [Net.WebUtility]::HtmlEncode((C 'PlanName' 'Bliss'))
    "<!DOCTYPE html><html><head><meta charset='utf-8'><meta name='viewport' content='width=device-width,initial-scale=1'><title>Site blocked &middot; $co</title><style>" +
    "body{margin:0;min-height:100vh;display:grid;place-items:center;background:#0a0d14;color:#e8ecf3;font-family:'Segoe UI Variable Text','Segoe UI',sans-serif}" +
    ".b{max-width:500px;margin:20px;background:#121823;border:1px solid #1e2633;border-radius:20px;padding:30px 32px;box-shadow:0 30px 80px rgba(0,0,0,.45)}" +
    ".top{display:flex;align-items:center;gap:12px;margin-bottom:18px}.top b{font-size:16px}.top span{color:#8a94a6;font-size:12.5px;display:block;margin-top:1px}" +
    "svg{width:40px;height:40px;flex:none}h1{font-size:21px;margin:0 0 10px;font-weight:650}p{color:#c5ccd8;line-height:1.55;font-size:14.5px;margin:0 0 12px}" +
    ".site{display:inline-block;background:#1a2230;border:1px solid #2a3547;border-radius:8px;padding:2px 8px;font-family:Consolas,monospace;font-size:13.5px;color:#e8ecf3}" +
    ".foot{margin-top:18px;padding-top:14px;border-top:1px solid #1e2633;font-size:13px;color:#8a94a6}.foot a{color:#60a5fa;text-decoration:none;font-weight:600}</style></head><body><div class='b'>" +
    "<div class='top'><svg viewBox='0 0 24 24' fill='none' stroke='#3b82f6' stroke-width='2' stroke-linecap='round' stroke-linejoin='round'><path d='M12 2l8 3v6c0 5-3.4 9.4-8 11-4.6-1.6-8-6-8-11V5l8-3z' fill='rgba(59,130,246,.12)'/><path d='M8.5 12l2.5 2.5 4.5-5'/></svg><div><b>$co</b><span>$plan MSP &middot; Maintain &middot; Support &middot; Protect</span></div></div>" +
    "<h1>Warning: this site has been blocked</h1><p>Your security support from $co blocked <span class='site'>$h</span></p>" +
    "<p>It's a known dangerous site that has been flagged for your protection, so we don't allow it. Nothing was downloaded and your computer is safe.</p>" +
    "<div class='foot'>Think this is a mistake? Contact $co at <a href='tel:$($ph -replace '[^0-9]', '')'>$ph</a></div></div></body></html>"
}
function Poll-Web {
    foreach ($x in $script:webListeners) {
        $count = 0
        while ($count -lt 10 -and $x.L.Pending()) {
            $count++
            $c = $x.L.AcceptTcpClient()
            $site = $null
            try {
                $c.ReceiveTimeout = 400; $c.SendTimeout = 400
                $s = $c.GetStream(); $buf = New-Object byte[] 4096; $len = 0
                try { $len = $s.Read($buf, 0, $buf.Length) } catch { }
                if ($x.Port -eq 443) { $site = Get-Sni $buf $len }
                else {
                    $site = Get-HttpHost $buf $len
                    # dashboard buttons: GET /bliss/<token>/<action> on 127.84.80.1
                    $req = if ($len -gt 0) { [Text.Encoding]::ASCII.GetString($buf, 0, $len) } else { '' }
                    if ($site -eq '127.84.80.1' -and $req -match '^GET /bliss/([a-f0-9]{32})/(scan|netfix|chat|remote|restart|assist|billing|cloudnow|cloudopen|cloudtoggle-Music|cloudtoggle-Videos|cloudtoggle-Downloads|cloudfind|clouddeleted|clouddrive) ') {
                        $tk = ''; try { $tk = (Get-Content (Join-Path $env:ProgramData 'SWATPC\ui-token.txt') -Raw -ErrorAction Stop).Trim() } catch { }
                        if ($tk -and $Matches[1] -eq $tk -and -not $script:actQueue.Contains($Matches[2])) { $script:actQueue.Add($Matches[2]) }
                        $body = [Text.Encoding]::UTF8.GetBytes('<!DOCTYPE html><html><body></body></html>')
                        $head = [Text.Encoding]::ASCII.GetBytes("HTTP/1.1 200 OK`r`nContent-Type: text/html; charset=utf-8`r`nCache-Control: no-store`r`nConnection: close`r`nContent-Length: $($body.Length)`r`n`r`n")
                        try { $s.Write($head, 0, $head.Length); $s.Write($body, 0, $body.Length); $s.Flush() } catch { }
                        $site = $null
                    }
                    elseif ($site) {
                        $body = [Text.Encoding]::UTF8.GetBytes((Get-BlockedPage ($site -replace '^www\.', '')))
                        $head = [Text.Encoding]::ASCII.GetBytes("HTTP/1.1 200 OK`r`nContent-Type: text/html; charset=utf-8`r`nCache-Control: no-store`r`nConnection: close`r`nContent-Length: $($body.Length)`r`n`r`n")
                        try { $s.Write($head, 0, $head.Length); $s.Write($body, 0, $body.Length); $s.Flush() } catch { }
                    }
                }
            } catch { } finally { $c.Close() }
            if ($site) {
                $site = $site -replace '^www\.', ''
                $last = $script:webShown[$site]
                if (-not $last -or ((Get-Date) - $last).TotalMinutes -ge 60) {
                    $script:webShown[$site] = Get-Date
                    if (-not $script:webQueue.Contains($site)) { $script:webQueue.Add($site) }
                    try {
                        Add-Content -Path (Join-Path $env:ProgramData 'SWATPC\events\websites.log') -Value ("{0}|{1}|{2}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $site, $env:USERNAME)
                        Write-EventLog -LogName Application -Source 'SWATPC Bliss' -EventId 2300 -EntryType Information -Message "Scam Defender blocked website $site for $env:USERNAME" -ErrorAction Stop
                    } catch { }
                }
            }
        }
    }
    if ($script:actQueue.Count -and -not $script:webBusy -and -not $script:busy) {
        $a = $script:actQueue[0]; $script:actQueue.RemoveAt(0)
        $script:webBusy = $true
        try { Invoke-Key $a } catch { } finally { $script:webBusy = $false }
    }
    if ($script:webQueue.Count -and -not $script:webBusy -and -not $script:busy) {
        $site = $script:webQueue[0]; $script:webQueue.RemoveAt(0)
        $script:webBusy = $true
        try {
            [void](Show-Dialog 'Warning: this site has been blocked' "Your security support from $(Company) blocked $site.`n`nIt's a known dangerous site that has been flagged for your protection, so we don't allow it. Nothing was downloaded and your computer is safe.`n`nThink this is a mistake? Contact $(Company) at $(Phone)." @('OK') 'info')
        } finally { $script:webBusy = $false }
    }
}
$script:webTimer = New-Object System.Windows.Forms.Timer
$script:webTimer.Interval = 300
$script:webTimer.add_Tick({ Poll-Web })
$script:webTimer.Start()
# another Windows user's tray may hold the listener; take over when it's free
$script:webRetry = New-Object System.Windows.Forms.Timer
$script:webRetry.Interval = 60 * 1000
$script:webRetry.add_Tick({ if ($script:webListeners.Count -lt 2) { Start-WebListeners } })
$script:webRetry.Start()

Refresh-Tray $false
Refresh-CloudTray
$script:cloudTrayTimer = New-Object System.Windows.Forms.Timer
$script:cloudTrayTimer.Interval = 60 * 1000
$script:cloudTrayTimer.add_Tick({ Refresh-CloudTray })
$script:cloudTrayTimer.Start()
[System.Windows.Forms.Application]::Run()
if ($script:cloudTray) { $script:cloudTray.Visible = $false }
$script:tray.Visible = $false
'@

$BlockedCode = @'
<#
  SWATPC-Blocked.ps1 - runs in place of a blocked program (scam remote tools, junk browsers).
  Windows starts this instead of the program and passes the program's path as the first argument.
#>
$ErrorActionPreference = 'SilentlyContinue'
$app = 'This program'
if ($args.Count -gt 0) { $app = [IO.Path]::GetFileName(([string]$args[0]).Trim('"')) }

# Log it for the monthly report
Add-Content -Path (Join-Path $env:ProgramData 'SWATPC\events\blocked.log') -Value ("{0}|{1}|{2}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $app, $env:USERNAME)

# Started by a background service: nobody to show a message to
if ([System.Diagnostics.Process]::GetCurrentProcess().SessionId -eq 0) { exit }

# Show the message at most once per program per day (updaters retry constantly)
$k = 'HKCU:\Software\SWATPC\Blocked'
if (-not (Test-Path $k)) { New-Item -Path $k -Force | Out-Null }
$today = Get-Date -Format 'yyyy-MM-dd'
if ((Get-ItemProperty $k -Name $app).$app -eq $today) { exit }
New-ItemProperty -Path $k -Name $app -Value $today -PropertyType String -Force | Out-Null

. (Join-Path $PSScriptRoot 'SWATPC-UI.ps1')
$msg = "Programs like this are used by scammers to take over computers, or they cause pop-ups and slowdowns.`n`n" +
       "If someone called you, emailed you, or a pop-up told you to install it, it's a scam. Hang up and don't pay anything.`n`n" +
       "Need this program for a real reason? Call $(Company) at $(Phone)."
[void](Show-Dialog "$app was blocked" $msg @('OK') 'danger')
'@

$UiCode = @'
<#
  SWATPC-UI.ps1 - shared look and feel for the SWAT PC Bliss tray panel and pop-ups.
  Dot-sourced by SWATPC-Tray.ps1 and SWATPC-Blocked.ps1.
#>
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()

# ------------------------------------------------------------ config
$script:cfg = @{}
function Load-Config {
    $n = @{}
    foreach ($l in Get-Content (Join-Path $PSScriptRoot 'config.ini')) {
        if ($l -match '^\s*([A-Za-z0-9_]+)\s*=\s*(.*)$') { $n[$Matches[1]] = $Matches[2].Trim() }
    }
    if ($n.Count) { $script:cfg = $n }
}
function C([string]$k, [string]$d = '') { if ($script:cfg.ContainsKey($k) -and $script:cfg[$k]) { $script:cfg[$k] } else { $d } }
function Company { C 'CompanyName' 'SWAT PC' }
function Brand { ((Company) + ' ' + (C 'PlanName' 'Bliss')).Trim() }
function Phone { C 'Phone' '' }
function Get-Tier { $t = 1; [void][int]::TryParse((C 'Tier' '1'), [ref]$t); [math]::Max(1, [math]::Min(3, $t)) }
function Tier-Name([int]$t) {
    $p = C 'PlanName' 'Bliss'
    if ($t -ge 3) { "$p Complete" } elseif ($t -eq 2) { "$p Plus" } else { "$p Protect" }
}
Load-Config

# ------------------------------------------------------------ colors + fonts
function Hex([string]$h) { [System.Drawing.ColorTranslator]::FromHtml($h) }
$script:BrandColor = Hex (C 'BrandColor' '#14213D')
$script:White = [System.Drawing.Color]::White
# dark theme (matches the My Protection dashboard)
$script:Bg        = Hex '#0A0D14'
$script:Tile      = Hex '#121823'
$script:TileHover = Hex '#1A2230'
$script:Border    = Hex '#1E2633'
$script:Ink       = Hex '#E8ECF3'
$script:Muted     = Hex '#8A94A6'
$script:Dim       = Hex '#4B5565'
$script:Line      = Hex '#1E2633'
$script:Hover     = Hex '#1A2230'
$script:Green     = Hex '#34D399'
$script:Amber     = Hex '#FBBF24'
$script:Red       = Hex '#F87171'
$script:Blue      = Hex '#3B82F6'
$script:BlueHover = Hex '#5B96F8'
$script:Violet    = Hex '#A78BFA'
$script:Dot   = " $([char]0x00B7) "
function Font([string]$name, [single]$size, [string]$style = 'Regular') { New-Object System.Drawing.Font($name, $size, [System.Drawing.FontStyle]$style) }

function New-Label($parent, [string]$text, $font, $color, [int]$x, [int]$y, [int]$w = 0, [int]$h = 0) {
    $l = New-Object System.Windows.Forms.Label
    $l.UseMnemonic = $false
    $l.Text = $text
    $l.Font = $font
    $l.ForeColor = $color
    $l.BackColor = [System.Drawing.Color]::Transparent
    if ($w -gt 0) { $l.AutoSize = $false; $l.SetBounds($x, $y, $w, $h) }
    else { $l.AutoSize = $true; $l.Location = New-Object System.Drawing.Point($x, $y) }
    if ($parent) { $parent.Controls.Add($l) }
    $l
}

function Get-RoundPath([int]$w, [int]$h, [int]$r) {
    $d = $r * 2
    $p = New-Object System.Drawing.Drawing2D.GraphicsPath
    $p.AddArc(0, 0, $d, $d, 180, 90)
    $p.AddArc($w - $d - 1, 0, $d, $d, 270, 90)
    $p.AddArc($w - $d - 1, $h - $d - 1, $d, $d, 0, 90)
    $p.AddArc(0, $h - $d - 1, $d, $d, 90, 90)
    $p.CloseFigure()
    $p
}
function Get-RoundRect([System.Drawing.Rectangle]$rc, [int]$r) {
    $d = $r * 2
    $p = New-Object System.Drawing.Drawing2D.GraphicsPath
    $p.AddArc($rc.X, $rc.Y, $d, $d, 180, 90)
    $p.AddArc($rc.Right - $d - 1, $rc.Y, $d, $d, 270, 90)
    $p.AddArc($rc.Right - $d - 1, $rc.Bottom - $d - 1, $d, $d, 0, 90)
    $p.AddArc($rc.X, $rc.Bottom - $d - 1, $d, $d, 90, 90)
    $p.CloseFigure()
    $p
}
function Set-DoubleBuffer($ctl) { try { $ctl.GetType().GetProperty('DoubleBuffered', [Reflection.BindingFlags]'NonPublic,Instance').SetValue($ctl, $true, $null) } catch { } }
# Windows 11: let Windows draw smooth rounded corners (anti-aliased, like its own menus).
# Run as a separate script block so that, if anything blocks it, we quietly fall back.
$script:DwmCode = 'param($h)
if (-not $script:SwatDwm) {
    $asm = [AppDomain]::CurrentDomain.DefineDynamicAssembly((New-Object Reflection.AssemblyName ''SwatPcUi''), ''Run'')
    $tb = $asm.DefineDynamicModule(''SwatPcUi'').DefineType(''SwatPcUi.Win'', ''Public, Class'')
    $m = $tb.DefinePInvokeMethod(''DwmSetWindowAttribute'', ''dwmapi.dll'', [Reflection.MethodAttributes]''Public, Static, PinvokeImpl'',
        [Reflection.CallingConventions]::Standard, [int], [Type[]]@([IntPtr], [int], [int].MakeByRefType(), [int]),
        [Runtime.InteropServices.CallingConvention]::Winapi, [Runtime.InteropServices.CharSet]::Auto)
    $m.SetImplementationFlags(''PreserveSig'')
    $script:SwatDwm = $tb.CreateType()
}
$round = 2; $border = 0x0047352A
$a = $script:SwatDwm::DwmSetWindowAttribute($h, 33, [ref]$round, 4)
[void]$script:SwatDwm::DwmSetWindowAttribute($h, 34, [ref]$border, 4)
$a -eq 0'
function Set-WinCorners($form) {
    if ([Environment]::OSVersion.Version.Build -lt 22000) { return $false }
    try { return [bool](& ([scriptblock]::Create($script:DwmCode)) $form.Handle) } catch { return $false }
}
function Set-Rounded($form, [int]$r = 14) {
    if (Set-WinCorners $form) { return }
    # Windows 10 fallback: clip to a rounded shape and draw the border just inside the edge
    $form.Region = New-Object System.Drawing.Region((Get-RoundPath ($form.Width + 1) ($form.Height + 1) $r))
    $form.add_Paint({
        $_.Graphics.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
        $pen = New-Object System.Drawing.Pen((Hex '#2A3547'), 1)
        $rc = New-Object System.Drawing.Rectangle(0, 0, ($this.Width - 1), ($this.Height - 1))
        $p = Get-RoundRect $rc 13
        $_.Graphics.DrawPath($pen, $p)
        $p.Dispose(); $pen.Dispose()
    })
}

# ------------------------------------------------------------ shield artwork
function New-ShieldBitmap([int]$size, [System.Drawing.Color]$fill, [bool]$check) {
    $bmp = New-Object System.Drawing.Bitmap $size, $size
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $g.Clear([System.Drawing.Color]::Transparent)
    $k = [single]($size / 32.0)
    $p = New-Object System.Drawing.Drawing2D.GraphicsPath
    $p.AddLine([single](16 * $k), [single](2 * $k), [single](29 * $k), [single](7 * $k))
    $p.AddBezier([single](29 * $k), [single](7 * $k), [single](29 * $k), [single](19 * $k), [single](24 * $k), [single](26 * $k), [single](16 * $k), [single](30 * $k))
    $p.AddBezier([single](16 * $k), [single](30 * $k), [single](8 * $k), [single](26 * $k), [single](3 * $k), [single](19 * $k), [single](3 * $k), [single](7 * $k))
    $p.CloseFigure()
    $b = New-Object System.Drawing.SolidBrush $fill
    $g.FillPath($b, $p)
    $pen = New-Object System.Drawing.Pen ([System.Drawing.Color]::White), ([single](3.5 * $k))
    $pen.StartCap = [System.Drawing.Drawing2D.LineCap]::Round
    $pen.EndCap = [System.Drawing.Drawing2D.LineCap]::Round
    $pen.LineJoin = [System.Drawing.Drawing2D.LineJoin]::Round
    if ($check) {
        $pts = [System.Drawing.PointF[]]@(
            (New-Object System.Drawing.PointF ([single](10 * $k)), ([single](16 * $k))),
            (New-Object System.Drawing.PointF ([single](14.5 * $k)), ([single](21 * $k))),
            (New-Object System.Drawing.PointF ([single](22 * $k)), ([single](11 * $k))))
        $g.DrawLines($pen, $pts)
    } else {
        $g.DrawLine($pen, [single](16 * $k), [single](9 * $k), [single](16 * $k), [single](18 * $k))
        $g.FillEllipse([System.Drawing.Brushes]::White, [single](14 * $k), [single](21 * $k), [single](4 * $k), [single](4 * $k))
    }
    $g.Dispose()
    $bmp
}

# ------------------------------------------------------------ branded dialog
# Returns the text of the button clicked (or $null if closed with Esc)
function Show-Dialog([string]$title, [string]$message, [string[]]$buttons = @('OK'), [string]$tone = 'info') {
    $W = 420; $pad = 24
    # widen for long / many buttons so they never run off the left edge
    $bf = Font 'Segoe UI Semibold' 9.5
    $need = 2 * $pad + 10 * [math]::Max(0, $buttons.Count - 1)
    foreach ($bt in $buttons) { $need += [math]::Max(96, [System.Windows.Forms.TextRenderer]::MeasureText($bt, $bf).Width + 36) }
    $W = [math]::Max($W, $need)
    $accent = $script:Blue
    if ($tone -eq 'danger') { $accent = Hex '#EF4444' } elseif ($tone -eq 'warn') { $accent = Hex '#F59E0B' }

    $f = New-Object System.Windows.Forms.Form
    $f.FormBorderStyle = 'None'
    $f.StartPosition = 'CenterScreen'
    $f.TopMost = $true
    $f.ShowInTaskbar = $true
    $f.BackColor = $script:Tile
    $f.Text = (Brand)
    $f.KeyPreview = $true
    Set-DoubleBuffer $f

    $bar = New-Object System.Windows.Forms.Panel
    $bar.SetBounds(0, 0, $W, 4)
    $bar.BackColor = $accent
    $f.Controls.Add($bar)
    [void](New-Label $f ((Brand).ToUpper()) (Font 'Segoe UI Semibold' 7.5) $script:Muted $pad 22)
    $tf = Font 'Segoe UI Semibold' 13.5
    $tsz = [System.Windows.Forms.TextRenderer]::MeasureText($title, $tf, (New-Object System.Drawing.Size(($W - 2 * $pad), 0)), [System.Windows.Forms.TextFormatFlags]::WordBreak)
    [void](New-Label $f $title $tf $script:Ink ($pad - 2) 40 ($W - 2 * $pad) ($tsz.Height + 4))
    $my = 40 + $tsz.Height + 12

    $mf = Font 'Segoe UI' 10
    $sz = [System.Windows.Forms.TextRenderer]::MeasureText($message, $mf, (New-Object System.Drawing.Size(($W - 2 * $pad), 0)), [System.Windows.Forms.TextFormatFlags]::WordBreak)
    [void](New-Label $f $message $mf (Hex '#C5CCD8') $pad $my ($W - 2 * $pad) ($sz.Height + 6))

    $by = $my + $sz.Height + 6 + $pad
    $x = $W - $pad
    for ($i = $buttons.Count - 1; $i -ge 0; $i--) {
        $b = New-Object System.Windows.Forms.Button
        $b.Text = $buttons[$i]
        $b.Font = Font 'Segoe UI Semibold' 9.5
        $b.FlatStyle = 'Flat'
        $b.Cursor = [System.Windows.Forms.Cursors]::Hand
        $bw = [math]::Max(96, [System.Windows.Forms.TextRenderer]::MeasureText($b.Text, $b.Font).Width + 36)
        $x -= $bw
        $b.SetBounds($x, $by, $bw, 38)
        $x -= 10
        if ($i -eq 0) {
            $b.BackColor = $accent; $b.ForeColor = $script:White
            $b.FlatAppearance.BorderSize = 0
        } else {
            $b.BackColor = Hex '#1F2939'; $b.ForeColor = $script:Ink
            $b.FlatAppearance.BorderColor = Hex '#2C374A'; $b.FlatAppearance.BorderSize = 1
        }
        $b.Region = New-Object System.Drawing.Region((Get-RoundPath $bw 38 10))
        $b.add_Click({ $fm = $this.FindForm(); $fm.Tag = $this.Text; $fm.Close() })
        $f.Controls.Add($b)
        if ($i -eq 0) { $f.AcceptButton = $b }
    }
    $f.ClientSize = New-Object System.Drawing.Size($W, ($by + 38 + $pad))
    $f.add_KeyDown({ if ($_.KeyCode -eq 'Escape') { $this.Close() } })
    $f.add_Shown({ $this.Activate() })
    Set-Rounded $f 14
    $f.Tag = $null
    [void]$f.ShowDialog()
    $res = $f.Tag
    $f.Dispose()
    $res
}


# Branded notification (replaces Windows balloons, which show "Windows PowerShell" as the sender)
$script:toast = $null
function Show-Toast([string]$message, [string]$tone = 'info', [int]$seconds = 7, [scriptblock]$onClick = $null) {
    try { if ($script:toast -and -not $script:toast.IsDisposed) { $script:toast.Close() } } catch { }
    $W = 360; $pad = 16
    $accent = $script:Blue
    if ($tone -eq 'warn') { $accent = Hex '#F59E0B' } elseif ($tone -eq 'danger') { $accent = Hex '#EF4444' } elseif ($tone -eq 'good') { $accent = $script:Green }
    $f = New-Object System.Windows.Forms.Form
    $f.FormBorderStyle = 'None'; $f.ShowInTaskbar = $false; $f.TopMost = $true; $f.StartPosition = 'Manual'
    $f.BackColor = $script:Tile
    Set-DoubleBuffer $f
    $bar = New-Object System.Windows.Forms.Panel
    $bar.SetBounds(0, 0, 4, 200); $bar.BackColor = $accent
    $f.Controls.Add($bar)
    $icon = New-Object System.Windows.Forms.PictureBox
    $icon.SetBounds(($pad + 2), 16, 28, 28); $icon.SizeMode = 'Zoom'; $icon.BackColor = [System.Drawing.Color]::Transparent
    $icon.Image = New-ShieldBitmap 28 $(if ($tone -eq 'info' -or $tone -eq 'good') { [System.Drawing.Color]::FromArgb(52, 211, 153) } else { [System.Drawing.Color]::FromArgb(251, 191, 36) }) ($tone -ne 'warn' -and $tone -ne 'danger')
    $f.Controls.Add($icon)
    [void](New-Label $f (Brand) (Font 'Segoe UI Semibold' 9.5) $script:Ink ($pad + 40) 12)
    $mf = Font 'Segoe UI' 9.5
    $sz = [System.Windows.Forms.TextRenderer]::MeasureText($message, $mf, (New-Object System.Drawing.Size(($W - $pad - 56 - 10), 0)), [System.Windows.Forms.TextFormatFlags]::WordBreak)
    $ml = New-Label $f $message $mf (Hex '#C5CCD8') ($pad + 40) 32 ($W - $pad - 56) ($sz.Height + 4)
    $x = New-Label $f ([string][char]0xE711) (Font 'Segoe MDL2 Assets' 8) $script:Muted ($W - 24) 12
    $x.Cursor = [System.Windows.Forms.Cursors]::Hand
    $x.add_Click({ $this.FindForm().Close() })
    $H = [math]::Max(64, 32 + $sz.Height + 18)
    $f.ClientSize = New-Object System.Drawing.Size($W, $H)
    $bar.Height = $H
    $wa = [System.Windows.Forms.Screen]::PrimaryScreen.WorkingArea
    $f.Left = $wa.Right - $W - 12; $f.Top = $wa.Bottom - $H - 12
    $f.Tag = $onClick
    $click = { $fm = $this.FindForm(); if (-not $fm) { $fm = $this }; $cb = $fm.Tag; $fm.Close(); if ($cb) { & $cb } }
    foreach ($c in @($f, $ml, $icon)) { $c.Cursor = [System.Windows.Forms.Cursors]::Hand; $c.add_Click($click) }
    Set-Rounded $f 12
    $t = New-Object System.Windows.Forms.Timer
    $t.Interval = [math]::Max(2, $seconds) * 1000
    $t.Tag = $f
    $t.add_Tick({ $this.Stop(); try { $fm = $this.Tag; if ($fm -and -not $fm.IsDisposed) { $fm.Close() } } catch { }; $this.Dispose() })
    $script:toast = $f
    $f.Show()
    $t.Start()
}
'@

$CfgLines = @(
    "# SWAT PC Bliss settings - written by Bliss-Install.ps1 (re-run it to change these)"
    "Version=$BlissVersion"
    "Tier=$Tier"
    "CompanyName=$CompanyName"
    "PlanName=$PlanName"
    "Phone=$Phone"
    "Email=$Email"
    "Website=$Website"
    "Hours=$Hours"
    "BusinessDays=$BusinessDays"
    "OpenTime=$OpenTime"
    "CloseTime=$CloseTime"
    "ChatUrl=$ChatUrl"
    "CallingCardPath=$CallingCardPath"
    "RemoteHelpUrl=$RemoteHelpUrl"
    "AllowedApps=$AllowedApps"
    "ExtraBlocked=$ExtraBlocked"
    "RemoveQuickAssist=$RemoveQuickAssist"
    "ReviewRecentDays=$ReviewRecentDays"
    "NotificationAllowList=$NotificationAllowList"
    "BrandColor=$BrandColor"
    "PushUrl=$PushUrl"
    "PushToken=$PushToken"
    "ClientName=$ClientName"
    "TechName=$TechName"
    "CommandKey=$CommandKey"
    "WebFilterService=$WebFilterService"
    "BlockListUrl=$BlockListUrl"
    "WebProtection=$WebProtection"
    "WebListUrl=$WebListUrl"
    "QuietWindows=$QuietWindows"
    "HideSecurityIcon=$HideSecurityIcon"
    "RemoveDefenderApp=$RemoveDefenderApp"
    "DnsFilter=$DnsFilter"
    "ListSource=$ListSource"
    "ContactsUrl=$ContactsUrl"
    "HelpUrl=$HelpUrl"
    "ControlUrl=$ControlUrl"
    "ReachLightMin=$ReachLightMin"
    "ReachHeavyMin=$ReachHeavyMin"
    "ClientPauseHours=$ClientPauseHours"
    "FullOnboarding=$(if ($FullOnboarding) { 1 } else { 0 })"
    "PayLinkProtect=$PayLinkProtect"
    "PayLinkPlus=$PayLinkPlus"
    "BillingPortalUrl=$BillingPortalUrl"
    "Billing=$Billing"
    "BillingNoticeDays=$BillingNoticeDays"
    "Trial=$(if ($Trial) { 1 } else { 0 })"
    "TrialPlan=$TrialPlan"
    "TrialDays=$TrialDays"
    "TrialNoticeDays=$TrialNoticeDays"
    "TrialNoticeEveryDays=$TrialNoticeEveryDays"
    "TrialGraceDays=$TrialGraceDays"
    "EndedGraceDays=$EndedGraceDays"
)

# Fingerprint = version + code + settings. Same fingerprint = already up to date.
$sha = [System.Security.Cryptography.SHA256]::Create()
$Fingerprint = [BitConverter]::ToString($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes(($CfgLines -join "`n") + $EngineCode + $TrayCode + $BlockedCode + $UiCode))).Replace('-','').Substring(0,16)
$RegKey = 'HKLM:\SOFTWARE\SWATPC\Bliss'
$oldFp = (Get-ItemProperty $RegKey -Name InstallFingerprint -ErrorAction SilentlyContinue).InstallFingerprint
$taskOk = [bool](Get-ScheduledTask -TaskName 'SWAT PC Bliss' -ErrorAction SilentlyContinue)
if (-not $Force -and $oldFp -eq $Fingerprint -and $taskOk -and (Test-Path $Engine)) {
    Write-Output "UP TO DATE: SWAT PC Bliss v$BlissVersion is already installed on $env:COMPUTERNAME - nothing to do."
    exit 0
}
$IsUpdate = [bool]$oldFp

# 3.11.3: restore point FIRST, before Bliss changes anything on this PC
try {
    Enable-ComputerRestore -Drive "$env:SystemDrive\" -ErrorAction SilentlyContinue
    New-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore' -Name SystemRestorePointCreationFrequency -Value 0 -PropertyType DWord -Force | Out-Null
    Checkpoint-Computer -Description "SWAT PC Bliss - before installing v$BlissVersion" -RestorePointType MODIFY_SETTINGS -ErrorAction Stop
    Write-Output "Restore point created (before installing Bliss v$BlissVersion)"
} catch { Write-Output "WARNING: restore point could not be created: $($_.Exception.Message) - continuing" }

try {
    Write-Output "Installing SWAT PC Bliss v$BlissVersion to $Dir"
    Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" -ErrorAction SilentlyContinue |
        Where-Object { $_.CommandLine -like '*SWATPC-Tray.ps1*' } |
        ForEach-Object { Invoke-CimMethod -InputObject $_ -MethodName Terminate -ErrorAction SilentlyContinue | Out-Null }
    Get-Process -Name 'SWATPC-Tray' -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
    # stop any earlier Bliss run that is still going (or stuck)
    Stop-ScheduledTask -TaskName 'SWAT PC Bliss' -ErrorAction SilentlyContinue
    Get-CimInstance -OperationTimeoutSec 20 Win32_Process -Filter "Name='powershell.exe'" -ErrorAction SilentlyContinue |
        Where-Object { $_.CommandLine -like '*\Bliss.ps1*' -and $_.ProcessId -ne $PID } |
        ForEach-Object { Invoke-CimMethod -InputObject $_ -MethodName Terminate -ErrorAction SilentlyContinue | Out-Null }
    Start-Sleep -Seconds 2
    New-Item -ItemType Directory -Path $Dir -Force | Out-Null

    $CfgLines | Set-Content -Path (Join-Path $Dir 'config.ini') -Encoding UTF8
    Write-Output "  config.ini written (tier $Tier$(if ($Trial) { ", walk-in trial, offering plan $TrialPlan" })$(if ($Billing) { ', billing notice ON' }))"

    Set-Content -Path $Engine -Value $EngineCode -Encoding UTF8
    Write-Output "  Bliss.ps1 written"

    # Level install key for the Level watchdog / Repair connection. Comes ONLY from Brent's private loader or
    # counter installer (environment), never from this file. Kept where only SYSTEM + Administrators can read it.
    if ($env:BLISS_LEVELKEY -match '^[A-Za-z0-9]{12,64}$') {
        $pk = Join-Path $env:ProgramData 'SWATPC\private'
        New-Item -ItemType Directory -Path $pk -Force | Out-Null
        icacls $pk /inheritance:r /grant:r '*S-1-5-18:(OI)(CI)F' '*S-1-5-32-544:(OI)(CI)F' | Out-Null
        Set-Content -Path (Join-Path $pk 'level.key') -Value $env:BLISS_LEVELKEY -Encoding ASCII
        Write-Output "  Level reconnect key stored (SYSTEM + Administrators only)"
    }

    if (Test-Path $Exe) { Remove-Item $Exe -Force -ErrorAction SilentlyContinue }
    Set-Content -Path (Join-Path $Dir 'SWATPC-Tray.ps1') -Value $TrayCode -Encoding UTF8
    Set-Content -Path (Join-Path $Dir 'SWATPC-Blocked.ps1') -Value $BlockedCode -Encoding UTF8
    Set-Content -Path (Join-Path $Dir 'SWATPC-UI.ps1') -Value $UiCode -Encoding UTF8
    $logoPath = Join-Path $Dir 'logo.png'
    if ($LogoUrl) {
        try {
            [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
            Invoke-WebRequest -Uri $LogoUrl -OutFile $logoPath -UseBasicParsing -TimeoutSec 20
            Write-Output "  Logo downloaded"
        } catch { Write-Output "  Logo download failed (using company name): $($_.Exception.Message)" }
    } elseif (Test-Path $logoPath) { Remove-Item $logoPath -Force }
    Write-Output "  Tray + blocked-program scripts written"

    if (-not [System.Diagnostics.EventLog]::SourceExists('SWATPC Bliss')) {
        New-EventLog -LogName Application -Source 'SWATPC Bliss'
    }
    Write-Output "  Event log source ready"

    $act = New-ScheduledTaskAction -Execute "$env:windir\System32\WindowsPowerShell\v1.0\powershell.exe" `
             -Argument "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$Engine`" -Task Auto"
    $t1 = New-ScheduledTaskTrigger -Daily -At '12:00'
    $t2 = New-ScheduledTaskTrigger -AtStartup
    $t2.Delay = 'PT15M'
    $set = New-ScheduledTaskSettingsSet -StartWhenAvailable -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries `
             -ExecutionTimeLimit (New-TimeSpan -Hours 4) -Priority 7 -MultipleInstances IgnoreNew
    $pri = New-ScheduledTaskPrincipal -UserId 'SYSTEM' -LogonType ServiceAccount -RunLevel Highest
    Register-ScheduledTask -TaskName 'SWAT PC Bliss' -Action $act -Trigger $t1, $t2 -Settings $set -Principal $pri -Force | Out-Null
    Write-Output "  Scheduled task 'SWAT PC Bliss' registered (daily 12:00 + after startup)"

    # Internet filter check: every 5 minutes + whenever the PC joins a network (quiet, a few seconds)
    $nAct = New-ScheduledTaskAction -Execute "$env:windir\System32\WindowsPowerShell\v1.0\powershell.exe" `
              -Argument "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$Engine`" -Task Net"
    $nTrig = @(New-ScheduledTaskTrigger -Once -At (Get-Date).Date -RepetitionInterval (New-TimeSpan -Minutes 5))
    try {
        $ec = Get-CimClass -ClassName MSFT_TaskEventTrigger -Namespace Root/Microsoft/Windows/TaskScheduler
        $et = New-CimInstance -CimClass $ec -ClientOnly
        $et.Enabled = $true
        $et.Delay = 'PT20S'
        $et.Subscription = '<QueryList><Query Id="0" Path="Microsoft-Windows-NetworkProfile/Operational"><Select Path="Microsoft-Windows-NetworkProfile/Operational">*[System[EventID=10000]]</Select></Query></QueryList>'
        $nTrig += $et
    } catch { }
    $nSet = New-ScheduledTaskSettingsSet -StartWhenAvailable -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries `
              -ExecutionTimeLimit (New-TimeSpan -Minutes 3) -MultipleInstances IgnoreNew
    Register-ScheduledTask -TaskName 'SWAT PC Bliss Net Check' -Action $nAct -Trigger $nTrig -Settings $nSet -Principal $pri -Force | Out-Null

    # Internet quick fix: runs as SYSTEM, but signed-in users may START it (from the tray) - nothing else
    $fAct = New-ScheduledTaskAction -Execute "$env:windir\System32\WindowsPowerShell\v1.0\powershell.exe" `
              -Argument "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$Engine`" -Task NetFix"
    $fSet = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries `
              -ExecutionTimeLimit (New-TimeSpan -Minutes 5) -MultipleInstances IgnoreNew
    Register-ScheduledTask -TaskName 'SWAT PC Bliss Net Fix' -Action $fAct -Settings $fSet -Principal $pri -Force | Out-Null
    # Help assistant fixes: same rules - SYSTEM runs them, signed-in users may only start them
    $fixTasks = [ordered]@{ 'SWAT PC Bliss Fix Printer' = 'FixPrinter'; 'SWAT PC Bliss Fix Sound' = 'FixSound'; 'SWAT PC Bliss Fix Updates' = 'FixUpdates'; 'SWAT PC Bliss Checkup' = 'Checkup' }
    foreach ($tn in $fixTasks.Keys) {
        $xAct = New-ScheduledTaskAction -Execute "$env:windir\System32\WindowsPowerShell\v1.0\powershell.exe" `
                  -Argument "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$Engine`" -Task $($fixTasks[$tn])"
        $xSet = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries `
                  -ExecutionTimeLimit (New-TimeSpan -Minutes $(if ($fixTasks[$tn] -eq 'FixPrinter') { 15 } else { 6 })) -MultipleInstances IgnoreNew
        Register-ScheduledTask -TaskName $tn -Action $xAct -Settings $xSet -Principal $pri -Force | Out-Null
    }
    # Tray buttons (3.10.0): Repair connection, Remove Bliss / End trial, Talk to us - SYSTEM runs them, users may only start them
    $clientTasks = [ordered]@{ 'SWAT PC Bliss Repair Connection' = 'RepairLevel'; 'SWAT PC Bliss Remove' = 'RemoveRequest'; 'SWAT PC Bliss Talk To Us' = 'CancelTalk'; 'SWAT PC Bliss Pause' = 'ClientPause'; 'SWAT PC Bliss Play' = 'ClientResume' }
    foreach ($tn in $clientTasks.Keys) {
        $xAct = New-ScheduledTaskAction -Execute "$env:windir\System32\WindowsPowerShell\v1.0\powershell.exe" `
                  -Argument "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$Engine`" -Task $($clientTasks[$tn])"
        $xSet = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries `
                  -ExecutionTimeLimit (New-TimeSpan -Minutes 15) -MultipleInstances IgnoreNew
        Register-ScheduledTask -TaskName $tn -Action $xAct -Settings $xSet -Principal $pri -Force | Out-Null
    }
    # Monthly tune-up, done gently: every 30 minutes + after startup it does at most one heavy step, at low priority,
    # waiting while the PC is busy or on battery (goes ahead after 48 hours). First run a few minutes after install.
    $uAct = New-ScheduledTaskAction -Execute "$env:windir\System32\WindowsPowerShell\v1.0\powershell.exe" `
              -Argument "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$Engine`" -Task Upkeep"
    $uT1 = New-ScheduledTaskTrigger -Once -At (Get-Date).AddMinutes(5) -RepetitionInterval (New-TimeSpan -Minutes 30)
    $uT2 = New-ScheduledTaskTrigger -AtStartup; $uT2.Delay = 'PT10M'
    $uSet = New-ScheduledTaskSettingsSet -StartWhenAvailable -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries `
              -ExecutionTimeLimit (New-TimeSpan -Hours 4) -Priority 7 -MultipleInstances IgnoreNew
    Register-ScheduledTask -TaskName 'SWAT PC Bliss Upkeep' -Action $uAct -Trigger $uT1, $uT2 -Settings $uSet -Principal $pri -Force | Out-Null
    # Level watchdog: every 10 minutes (a second when all is well)
    $wAct = New-ScheduledTaskAction -Execute "$env:windir\System32\WindowsPowerShell\v1.0\powershell.exe" `
              -Argument "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$Engine`" -Task LevelWatch"
    $wT = New-ScheduledTaskTrigger -Once -At (Get-Date).AddMinutes(2) -RepetitionInterval (New-TimeSpan -Minutes 10)
    $wSet = New-ScheduledTaskSettingsSet -StartWhenAvailable -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries `
              -ExecutionTimeLimit (New-TimeSpan -Minutes 10) -MultipleInstances IgnoreNew
    Register-ScheduledTask -TaskName 'SWAT PC Bliss Level Watch' -Action $wAct -Trigger $wT -Settings $wSet -Principal $pri -Force | Out-Null
    Write-Output "  Monthly tune-up (gentle, every 30 min), Level watchdog + control file + Level connection fix (every 10 min) and tray button tasks registered"

    $sch = New-Object -ComObject Schedule.Service
    $sch.Connect()
    foreach ($tn in @('SWAT PC Bliss Net Fix', 'SWAT PC Bliss Net Check') + @($fixTasks.Keys) + @($clientTasks.Keys)) {
        $sch.GetFolder('\').GetTask($tn).SetSecurityDescriptor('D:(A;;FA;;;SY)(A;;FA;;;BA)(A;;GRGX;;;AU)', 0)
    }
    Write-Output "  Internet filter check (every 5 min), Internet quick fix + help assistant fix tasks registered"
    if (-not (Test-Path $RegKey)) { New-Item -Path $RegKey -Force | Out-Null }
    New-ItemProperty -Path $RegKey -Name InstallFingerprint -Value $Fingerprint -PropertyType String -Force | Out-Null
}
catch {
    Write-Output "INSTALL FAILED: $($_.Exception.Message)"
    exit 1002
}

Write-Output ""
Write-Output "Running first-time setup..."
& $PS64 -NoProfile -ExecutionPolicy Bypass -File $Engine -Task Setup
$code = $LASTEXITCODE
Write-Output ""
Start-ScheduledTask -TaskName 'SWAT PC Bliss'
if ($IsUpdate) { Write-Output "Updated. Today's daily check started in the background (weekly tasks too if this PC never had them)." } else { Write-Output "First check-up started now, including the weekly tasks (temp cleanup, startup check, quick scan). The monthly tune-up (restore point, drive health, Windows repair, cleanup, full scan) starts in a few minutes, one gentle step at a time." }
Write-Output "The report and protection page fill in when it finishes. Log: C:\ProgramData\SWATPC\logs"
exit $code
