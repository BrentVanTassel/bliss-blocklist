#!/bin/bash
# =====================================================================================
#  SWAT PC Bliss Protection for Mac - installer v0.1.0
#
#  Runs as root from Level (Bash script). Safe to re-run: re-running updates in place.
#  Written for the bash 3.2 that ships with macOS (no bash 4 features).
#
#  What it installs
#    /Library/Application Support/SWATPC/        Bliss for Mac home (scripts, config, state, lists)
#    /Library/LaunchDaemons/com.swatpc.bliss.plist   runs the check every 4 hours + at startup
#    /Applications/SWAT PC Bliss.app              Dock icon that opens the client's dashboard
#
#  What the check does (every 4 hours, as root, in the background)
#    - Reads Apple's own malware protection (XProtect + XProtect Remediator): version, last scans,
#      anything it found or removed. Apple runs the scans itself; nobody can start them by hand.
#    - Keeps Gatekeeper (blocks unidentified apps) and the firewall ON; reports System Integrity
#      Protection. FileVault (disk encryption) is only REPORTED, never changed.
#    - Turns on Apple's automatic security data + critical security fixes (no restarts).
#      macOS updates themselves are REPORTED only - nothing here restarts the Mac.
#    - Scam Defender: blocks the Bliss website list (websites.txt) on this Mac.
#    - Internet filter: Cloudflare malware DNS (1.1.1.2, Quad9 backup) on connections that use
#      automatic DNS. Custom DNS is left alone. Falls back to automatic if the filter stops answering.
#    - Disk space, Time Machine, SentinelOne leftovers.
#    - Phone alert (ntfy) when malware is found, protection is off and can't be fixed, or the disk is full.
#    - Writes the client's "My Bliss Protection" dashboard page.
#
#  Settings come from the Level script (environment variables), never from this public file:
#    BLISS_PUSHURL   ntfy alert address (secret - lives only in the Level script)
#    BLISS_TIER      1 Protect, 2 Plus, 3 Complete   (Level tag BLISS-PROTECT / -PLUS / -COMPLETE)
#    BLISS_FAMILY    1 = family DNS filter (also blocks adult sites)
#    BLISS_DNS       malware | family | off          (optional override)
#    BLISS_CLIENT    client's name for the dashboard greeting (optional)
# =====================================================================================

BlissVersion="0.1.0"
Company="SWAT PC"
Phone="(661) 327-9282"
Website="https://www.swatpc.com"
BillingPortalUrl="https://billing.stripe.com/p/login/00w5kwg5p3PAb2S9gkasg00"
WebListUrl="https://raw.githubusercontent.com/BrentVanTassel/bliss-blocklist/refs/heads/main/websites.txt"
ContactsUrl="https://raw.githubusercontent.com/BrentVanTassel/bliss-blocklist/refs/heads/main/contacts.txt"

Home="/Library/Application Support/SWATPC"
Daemon="/Library/LaunchDaemons/com.swatpc.bliss.plist"
App="/Applications/SWAT PC Bliss.app"

if [ "$(id -u)" != "0" ]; then echo "FAILED - run as root (Level runs scripts as root)"; exit 1; fi
if [ "$(uname)" != "Darwin" ]; then echo "FAILED - this is the Mac version of Bliss"; exit 1; fi

say() { echo "  - $*"; }
echo "SWAT PC Bliss for Mac $BlissVersion - installing"

mkdir -p "$Home/state" "$Home/lists" "$Home/logs"
chmod 755 "$Home"; chmod 700 "$Home/state" "$Home/logs"

# ---------------------------------------------------------------- config (keeps old values on re-run)
oldcfg() { [ -f "$Home/config" ] && sed -n "s/^$1=//p" "$Home/config" | head -1; }
Tier="${BLISS_TIER:-$(oldcfg Tier)}";         Tier="${Tier:-1}"
case "$Tier" in 1|2|3) ;; *) Tier=1 ;; esac
PushUrl="${BLISS_PUSHURL:-$(oldcfg PushUrl)}"
Dns="${BLISS_DNS:-$(oldcfg DnsFilter)}";      Dns="${Dns:-malware}"
[ "${BLISS_FAMILY:-}" = "1" ] && Dns="family"
Client="${BLISS_CLIENT:-$(oldcfg Client)}"
{
  echo "Version=$BlissVersion"
  echo "Tier=$Tier"
  echo "PushUrl=$PushUrl"
  echo "DnsFilter=$Dns"
  echo "Client=$Client"
  echo "Company=$Company"
  echo "Phone=$Phone"
  echo "Website=$Website"
  echo "BillingPortalUrl=$BillingPortalUrl"
  echo "WebListUrl=$WebListUrl"
  echo "ContactsUrl=$ContactsUrl"
  [ -f "$Home/config" ] || echo "InstalledAt=$(date '+%Y-%m-%d %H:%M')"
  [ -f "$Home/config" ] && echo "InstalledAt=$(oldcfg InstalledAt)"
} > "$Home/config.new"
mv "$Home/config.new" "$Home/config"; chmod 600 "$Home/config"
say "Settings saved (plan $Tier, internet filter: $Dns, alerts: $([ -n "$PushUrl" ] && echo on || echo off))"

# ---------------------------------------------------------------- the check script
cat > "$Home/bliss-check.sh" <<'CHECK'
#!/bin/bash
# SWAT PC Bliss for Mac - check (run by launchd every 4 hours as root; also by the installer)
Home="/Library/Application Support/SWATPC"
cfg() { sed -n "s/^$1=//p" "$Home/config" | head -1; }
st()  { [ -f "$Home/state/$1" ] && cat "$Home/state/$1"; }
setst() { printf '%s' "$2" > "$Home/state/$1"; }
now=$(date +%s)
log() { echo "$(date '+%Y-%m-%d %H:%M:%S') $*" >> "$Home/logs/bliss.log"; }
# keep the log small
[ -f "$Home/logs/bliss.log" ] && [ "$(wc -l < "$Home/logs/bliss.log")" -gt 2000 ] && tail -n 1000 "$Home/logs/bliss.log" > "$Home/logs/b.tmp" && mv "$Home/logs/b.tmp" "$Home/logs/bliss.log"

Version=$(cfg Version); Tier=$(cfg Tier); PushUrl=$(cfg PushUrl); Dns=$(cfg DnsFilter)
Company=$(cfg Company); Phone=$(cfg Phone); Website=$(cfg Website); Portal=$(cfg BillingPortalUrl)
Client=$(cfg Client)
Host=$(scutil --get ComputerName 2>/dev/null || hostname)
case "$Tier" in 2) Plan="Bliss Plus";; 3) Plan="Bliss Complete";; *) Plan="Bliss Protect";; esac

# ---- phone alert (once per subject per day)
alert() {  # alert key title message priority
  [ -z "$PushUrl" ] && return
  last=$(st "alert_$1"); [ -n "$last" ] && [ $((now - last)) -lt 86400 ] && return
  curl -s -m 15 -H "Title: $2" -H "Priority: ${4:-4}" -H "Tags: apple,warning" -d "$3" "$PushUrl" >/dev/null 2>&1 && setst "alert_$1" "$now"
}

problems=""; fixed=""
addp() { problems="$problems$1|"; }
addf() { fixed="$fixed$1|"; }

# ---- macOS
OS="$(sw_vers -productName) $(sw_vers -productVersion)"
Major=$(sw_vers -productVersion | cut -d. -f1)

# ---- XProtect (blocks known malware) + XProtect Remediator (scans and removes it)
xpv=""
for p in "/private/var/protected/xprotect/XProtect.bundle" "/Library/Apple/System/Library/CoreServices/XProtect.bundle"; do
  [ -z "$xpv" ] && [ -f "$p/Contents/Info.plist" ] && xpv=$(defaults read "$p/Contents/Info.plist" CFBundleShortVersionString 2>/dev/null)
done
xprv=""
[ -f "/Library/Apple/System/Library/CoreServices/XProtect.app/Contents/Info.plist" ] && \
  xprv=$(defaults read "/Library/Apple/System/Library/CoreServices/XProtect.app/Contents/Info.plist" CFBundleShortVersionString 2>/dev/null)
# Scan reports in the system log (Apple keeps them a day or two). Every report is counted once.
scans=0; found=0; foundtxt=""
xlog=$(log show --last 25h --style compact --predicate 'subsystem == "com.apple.XProtectFramework.PluginAPI" AND category == "XPEvent.structured"' 2>/dev/null)
if [ -n "$xlog" ]; then
  scans=$(printf '%s\n' "$xlog" | grep -c 'status_message')
  hits=$(printf '%s\n' "$xlog" | grep 'status_message' | grep -iv 'no threat' | grep -iE 'threat|remediat|detected|removed')
  if [ -n "$hits" ]; then
    found=$(printf '%s\n' "$hits" | wc -l | tr -d ' ')
    foundtxt=$(printf '%s\n' "$hits" | sed -n 's/.*"caller"[^"]*"\([^"]*\)".*/\1/p' | sort -u | tr '\n' ' ')
  fi
fi
[ "$scans" -gt 0 ] && setst xpr_lastscan "$now"
lastscan=$(st xpr_lastscan)
if [ "$found" -gt 0 ]; then
  sig=$(printf '%s' "$hits" | cksum | cut -d' ' -f1)
  if [ "$sig" != "$(st xpr_lastsig)" ]; then
    setst xpr_lastsig "$sig"; setst xpr_lastfound "$now"
    setst xpr_foundtotal $(( $(st xpr_foundtotal || echo 0) + found ))
    alert "threat$sig" "Mac threat: $Host" "Apple's malware scanner reported $found item(s) on $Host ($Plan). ${foundtxt:+Modules: $foundtxt}Check the Mac in Level." 5
    log "XProtect Remediator reported: $foundtxt"
  fi
fi
# no scan seen for 3 days on a Mac that's been up that long = worth a look
if [ -n "$lastscan" ] && [ $((now - lastscan)) -gt 259200 ]; then addp "No malware scan seen in 3+ days"; fi

# ---- Gatekeeper (blocks unidentified / unsafe apps): keep it ON
if spctl --status 2>/dev/null | grep -q 'enabled'; then gk="On"
else
  spctl --master-enable >/dev/null 2>&1 || spctl --global-enable >/dev/null 2>&1
  if spctl --status 2>/dev/null | grep -q 'enabled'; then gk="On"; addf "Turned app protection (Gatekeeper) back on"; log "Gatekeeper re-enabled"
  else gk="Off"; addp "App protection (Gatekeeper) is off"; alert gk "Mac protection off: $Host" "Gatekeeper is off on $Host and Bliss couldn't turn it back on." 4; fi
fi

# ---- System Integrity Protection (can only be changed in Recovery - report only)
if csrutil status 2>/dev/null | grep -q 'enabled'; then sip="On"; else sip="Off"; addp "System Integrity Protection is off"; alert sip "Mac SIP off: $Host" "System Integrity Protection is off on $Host. It can only be turned on from Recovery." 4; fi

# ---- Firewall: keep it ON
fw=/usr/libexec/ApplicationFirewall/socketfilterfw
if $fw --getglobalstate 2>/dev/null | grep -qE 'is enabled|State = [12]'; then fwst="On"
else
  $fw --setglobalstate on >/dev/null 2>&1
  if $fw --getglobalstate 2>/dev/null | grep -qE 'is enabled|State = [12]'; then fwst="On"; addf "Turned the firewall on"; log "Firewall turned on"
  else fwst="Off"; addp "Firewall is off"; fi
fi

# ---- FileVault: report only (never changed)
fv=$(fdesetup status 2>/dev/null | head -1 | grep -q 'On' && echo On || echo Off)

# ---- Apple security data + critical fixes on automatically (these don't restart the Mac)
SU=/Library/Preferences/com.apple.SoftwareUpdate
for k in AutomaticCheckEnabled AutomaticDownload ConfigDataInstall CriticalUpdateInstall; do
  [ "$(defaults read $SU $k 2>/dev/null)" = "1" ] || { defaults write $SU $k -bool true; addf "Turned on automatic security data ($k)"; }
done

# ---- macOS updates waiting (report only; checked twice a day)
lastsu=$(st su_checked)
if [ -z "$lastsu" ] || [ $((now - lastsu)) -gt 43200 ]; then
  softwareupdate -l > "$Home/state/su_list" 2>&1; setst su_checked "$now"
fi
updates=$(grep -c '^\* Label:' "$Home/state/su_list" 2>/dev/null); updates=${updates:-0}
upnames=$(sed -n 's/^\* Label: //p' "$Home/state/su_list" 2>/dev/null | head -5 | tr '\n' ';')

# ---- Disk space
read -r dsize dfree <<EOF
$(df -k / | awk 'NR==2{print $2, $4}')
EOF
# APFS: free space on the data volume is what matters
dfree2=$(df -k /System/Volumes/Data 2>/dev/null | awk 'NR==2{print $4}'); [ -n "$dfree2" ] && dfree=$dfree2
freegb=$(( dfree / 1048576 )); totgb=$(( dsize / 1048576 )); [ "$totgb" -lt 1 ] && totgb=1
freepct=$(( dfree * 100 / dsize ))
if [ "$freegb" -lt 10 ] || [ "$freepct" -lt 8 ]; then addp "Low disk space (${freegb} GB free)"; alert disk "Mac disk low: $Host" "$Host has ${freegb} GB free." 3; fi

# ---- Time Machine
tm=$(tmutil latestbackup 2>/dev/null | tail -1)
tmdate=""
if [ -n "$tm" ] && ! printf '%s' "$tm" | grep -qi 'no machine\|failed\|error\|permission'; then
  tmdate=$(basename "$tm" | sed -E 's/^([0-9]{4})-([0-9]{2})-([0-9]{2})-([0-9]{2})([0-9]{2}).*/\1-\2-\3 \4:\5/')
fi
tmdest=$(tmutil destinationinfo 2>/dev/null | grep -c '^Name')

# ---- SentinelOne leftovers (being replaced)
s1="No"; { [ -d "/Library/Sentinel" ] || [ -x "/usr/local/bin/sentinelctl" ] || pgrep -qf SentinelAgent; } && s1="Yes"

# ---- Scam Defender: block the Bliss website list (refreshed once a day)
WL="$Home/lists/websites.txt"; Hosts=/etc/hosts
lastwl=$(st wl_checked)
if [ -z "$lastwl" ] || [ $((now - lastwl)) -gt 72000 ] || [ ! -s "$WL" ]; then
  if curl -fsS -m 60 -o "$WL.new" "$(cfg WebListUrl)" && grep -q '^\[block\]' "$WL.new"; then mv "$WL.new" "$WL"; setst wl_checked "$now"; else rm -f "$WL.new"; fi
  curl -fsS -m 30 -o "$Home/lists/contacts.new" "$(cfg ContactsUrl)" && grep -q '|' "$Home/lists/contacts.new" && mv "$Home/lists/contacts.new" "$Home/lists/contacts.txt" || rm -f "$Home/lists/contacts.new"
fi
blocked=0; wlver=""
if [ -s "$WL" ]; then
  wlver=$(sed -n 's/^Version: //p' "$WL" | head -1)
  awk '
    /^\[allow\]/{s="a";next} /^\[block\]/||/^\[hagezi-fake\]/{s="b";next} /^\[/{s="";next}
    /^#/||/^[[:space:]]*$/||/^Version:/{next}
    { d=tolower($1); gsub(/\r/,"",d); if (d !~ /^[a-z0-9.-]+\.[a-z]+$/) next
      if (s=="a") allow[d]=1; else if (s=="b") blk[d]=1 }
    END { for (d in blk) if (!(d in allow)) { print "0.0.0.0 " d; if (d !~ /^www\./) print "0.0.0.0 www." d } }
  ' "$WL" | sort -u > "$Home/lists/hosts-block"
  blocked=$(awk '$2 !~ /^www\./' "$Home/lists/hosts-block" | wc -l | tr -d ' ')
  newsum=$(cksum < "$Home/lists/hosts-block" | cut -d' ' -f1)
  if [ "$newsum" != "$(st hosts_sum)" ] || ! grep -q '# SWAT PC Bliss BEGIN' $Hosts; then
    [ -f "$Home/state/hosts.original" ] || sed '/# SWAT PC Bliss BEGIN/,/# SWAT PC Bliss END/d' $Hosts > "$Home/state/hosts.original"
    { sed '/# SWAT PC Bliss BEGIN/,/# SWAT PC Bliss END/d' $Hosts
      echo "# SWAT PC Bliss BEGIN - Scam Defender list $wlver (managed by SWAT PC, do not edit)"
      cat "$Home/lists/hosts-block"
      echo "# SWAT PC Bliss END"; } > "$Hosts.bliss" && cat "$Hosts.bliss" > $Hosts && rm -f "$Hosts.bliss"
    dscacheutil -flushcache 2>/dev/null; killall -HUP mDNSResponder 2>/dev/null
    setst hosts_sum "$newsum"; log "Scam Defender list $wlver applied ($blocked sites)"
  fi
fi

# ---- Internet filter (DNS) on connections that use automatic DNS
case "$Dns" in
  family) d1="1.1.1.3"; d2="185.228.168.168"; dnsname="Family filter";;
  off)    d1=""; dnsname="Off";;
  *)      d1="1.1.1.2"; d2="9.9.9.9"; dnsname="Malware & scam filter";;
esac
dnsok="Off"
if [ -n "$d1" ]; then
  if dig +time=3 +tries=1 @"$d1" apple.com A >/dev/null 2>&1 || dig +time=3 +tries=1 @"$d2" apple.com A >/dev/null 2>&1; then
    networksetup -listallnetworkservices 2>/dev/null | tail -n +2 | grep -v '^\*' | while IFS= read -r svc; do
      cur=$(networksetup -getdnsservers "$svc" 2>/dev/null)
      if printf '%s' "$cur" | grep -q "There aren't any DNS Servers"; then
        networksetup -setdnsservers "$svc" "$d1" "$d2" && printf '%s\n' "$svc" >> "$Home/state/dns_services" && log "Internet filter on for $svc"
      fi
    done
    [ -f "$Home/state/dns_services" ] && sort -u "$Home/state/dns_services" -o "$Home/state/dns_services"
    dnsok="On"
  else
    # filter not answering: put the connections Bliss changed back to automatic so the internet keeps working
    if [ -s "$Home/state/dns_services" ]; then
      while IFS= read -r svc; do networksetup -setdnsservers "$svc" empty 2>/dev/null; done < "$Home/state/dns_services"
      rm -f "$Home/state/dns_services"; log "Internet filter not answering - switched back to automatic DNS"
    fi
    dnsok="Paused"
  fi
fi

# ---- overall status
if [ -z "$problems" ]; then Status="Protected"; StatusLine="Your Mac is protected. Nothing needs your attention."
else Status="Attention"; StatusLine="SWAT PC is aware of the items marked below."; fi
setst last_check "$now"

# ---- report for Level (first line is what Level shows)
echo "OK - Mac v$Version $Plan - $Status"
echo "macOS: $OS | XProtect: ${xpv:-?} | Remediator: ${xprv:-?} | scans seen 25h: $scans | found: $found"
echo "Gatekeeper: $gk | SIP: $sip | Firewall: $fwst | FileVault: $fv (report only)"
echo "Updates waiting: $updates ${upnames:+($upnames)}"
echo "Disk: ${freegb} GB free of ${totgb} GB | Time Machine: ${tmdate:-none} | SentinelOne: $s1"
echo "Scam Defender: $blocked sites (list ${wlver:-none}) | Internet filter: $dnsname $dnsok"
[ -n "$fixed" ] && echo "Fixed: ${fixed%|}"
[ -n "$problems" ] && echo "Needs attention: ${problems%|}"

# ---- dashboard page for the client
esc() { printf '%s' "$1" | sed -e 's/&/\&amp;/g' -e 's/</\&lt;/g' -e 's/>/\&gt;/g' -e 's/"/\&quot;/g'; }
ago() { [ -z "$1" ] && { echo "not yet"; return; }; s=$((now - $1)); if [ $s -lt 3600 ]; then echo "$((s/60)) min ago"; elif [ $s -lt 172800 ]; then echo "$((s/3600)) hours ago"; else echo "$((s/86400)) days ago"; fi; }
tile() { # cls title value detail
  printf '<div class="t %s"><div class="h">%s</div><div class="v">%s</div><div class="d">%s</div></div>\n' "$1" "$(esc "$2")" "$(esc "$3")" "$(esc "$4")"
}
greet="Hi$( [ -n "$Client" ] && printf ' %s' "$(esc "${Client%% *}")" ),"
lastfound=$(st xpr_lastfound)
{
cat <<HTML
<!DOCTYPE html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>My Bliss Protection</title><style>
:root{--bg:#0f1420;--panel:#182033;--line:#2a3550;--ink:#f1f4fa;--mute:#a3aec4;--brand:#14213d;--acc:#fca311;--ok:#3ccf7a;--bad:#ff6b5e}
*{box-sizing:border-box}body{margin:0;background:var(--bg);color:var(--ink);font:16px/1.5 -apple-system,BlinkMacSystemFont,"Helvetica Neue",sans-serif}
header{background:var(--brand);border-bottom:4px solid var(--acc);padding:22px 20px}
.w{max-width:980px;margin:auto}h1{margin:0;font-size:30px;line-height:1.1}header p{margin:6px 0 0;color:#d7deeb}
.hero{display:flex;gap:18px;align-items:center;flex-wrap:wrap;margin:22px auto;padding:0 20px}
.badge{width:84px;height:84px;border-radius:50%;display:grid;place-items:center;font-size:40px;font-weight:700;background:var(--ok);color:#06240f}
.badge.bad{background:var(--acc);color:#2a1a00}.hero h2{margin:0;font-size:26px}.hero p{margin:4px 0 0;color:var(--mute)}
.g{display:grid;grid-template-columns:repeat(auto-fill,minmax(220px,1fr));gap:12px;padding:0 20px}
.t{background:var(--panel);border:1px solid var(--line);border-radius:12px;padding:14px}.t .h{font-size:13px;color:var(--mute)}
.t .v{font-size:20px;font-weight:600;margin:2px 0}.t .d{font-size:13px;color:var(--mute)}
.t.ok .v{color:var(--ok)}.t.bad .v{color:var(--bad)}.t.big{grid-column:1/-1;border-color:var(--acc)}
h3{padding:0 20px;margin:28px 0 10px;font-size:18px}
.help{display:flex;flex-wrap:wrap;gap:12px;padding:0 20px}.help a,.help div{background:var(--panel);border:1px solid var(--line);border-radius:12px;padding:14px 16px;color:var(--ink);text-decoration:none;flex:1 1 220px}
.help b{display:block;font-size:18px}.c{padding:0 20px}.c details{background:var(--panel);border:1px solid var(--line);border-radius:12px;margin-bottom:8px;padding:10px 14px}
.c summary{cursor:pointer;font-weight:600}.c li{margin:6px 0;font-size:14px}.c li span{color:var(--mute)}
footer{color:var(--mute);font-size:13px;padding:30px 20px}
</style></head><body>
<header><div class="w"><h1>My Bliss Protection</h1><p>$(esc "$Company") Bliss Protection for Mac &middot; $(esc "$Plan") &middot; $(esc "$Host")</p></div></header>
<div class="w">
<div class="hero"><div class="badge $( [ "$Status" = Protected ] || echo bad )">$( [ "$Status" = Protected ] && echo '&#10003;' || echo '!' )</div>
<div><h2>$greet $( [ "$Status" = Protected ] && echo "you're protected." || echo "we're on it." )</h2><p>$(esc "$StatusLine") Last checked $(date '+%b %e at %l:%M %p' | tr -s ' ').</p></div></div>
<div class="g">
HTML
if [ -n "$tmdate" ]; then tile "ok big" "Backups" "Time Machine: last backup $tmdate" "Bliss Cloud backup for Mac is coming soon. Ask $Company about it."
elif [ "$tmdest" -gt 0 ]; then tile "bad big" "Backups" "Time Machine is set up, no backup yet" "Plug in your backup drive so it can run. Questions? Call $Phone."
else tile "bad big" "Backups" "Not backed up" "Your photos and files have no backup. Call $Company at $Phone to set one up."; fi
tile "ok" "Malware protection" "On (Apple XProtect)" "Version ${xpv:-unknown}. Apple scans this Mac on its own every day."
if [ -n "$lastfound" ] && [ $((now - lastfound)) -lt 2592000 ]; then tile "bad" "Threats" "Found $(ago "$lastfound")" "$Company has been alerted."
else tile "ok" "Threats" "None found" "Last scan seen: $(ago "$lastscan")"; fi
tile "$( [ "$gk" = On ] && echo ok || echo bad )" "App protection" "$gk" "Blocks apps from unknown developers (Gatekeeper)."
tile "$( [ "$fwst" = On ] && echo ok || echo bad )" "Firewall" "$fwst" "Blocks unwanted connections."
tile "$( [ "$blocked" -gt 0 ] && echo ok || echo bad )" "Scam Defender" "$( [ "$blocked" -gt 0 ] && echo "$blocked scam sites blocked" || echo "List not loaded yet" )" "Fake stores, fake PDF tools and scam pages won't open."
tile "$( [ "$dnsok" = On ] && echo ok || echo '' )" "Internet filter" "$( [ "$dnsok" = On ] && echo "$dnsname" || echo "$dnsok" )" "Known malware and scam sites are blocked before they load."
tile "$( [ "$updates" -eq 0 ] && echo ok || echo '' )" "Updates" "$( [ "$updates" -eq 0 ] && echo "Up to date" || echo "$updates waiting" )" "$( [ "$updates" -eq 0 ] && echo "$OS" || echo "$Company will schedule these for you." )"
tile "$( [ "$freegb" -lt 10 ] && echo bad || echo ok )" "Storage" "${freegb} GB free" "of ${totgb} GB"
tile "$( [ "$sip" = On ] && echo ok || echo bad )" "System protection" "$sip" "Keeps macOS system files safe (SIP)."
cat <<HTML
</div>
<h3>Need help?</h3>
<div class="help"><div><span>Call $(esc "$Company")</span><b>$(esc "$Phone")</b></div>
<a href="$(esc "$Website")"><span>Website</span><b>$(esc "${Website#https://}")</b></a>
<a href="$(esc "$Portal")"><span>My account</span><b>Update my payment method</b></a></div>
<p class="c" style="color:var(--mute);font-size:14px">A real $(esc "$Company") technician will never ask you for gift cards, and a pop-up warning with a phone number on it is a scam. When in doubt, close it and call us.</p>
HTML
if [ -s "$Home/lists/contacts.txt" ]; then
  echo '<h3>Real support numbers</h3><div class="c">'
  awk -F'|' '
    function e(s){gsub(/&/,"\\&amp;",s);gsub(/</,"\\&lt;",s);gsub(/>/,"\\&gt;",s);gsub(/"/,"\\&quot;",s);gsub(/^ +| +$/,"",s);return s}
    /^\[/{ if(open) print "</ul></details>"; gsub(/^\[|\]$/,""); print "<details><summary>" e($0) "</summary><ul>"; open=1; next }
    /^#/||/^Version:/||/^Verified:/||NF<3{next}
    { u=e($3); link=(u ~ /^https:\/\//)?" &middot; <a href=\"" u "\" style=\"color:#9cc3ff\">website</a>":""; print "<li><b>" e($1) "</b> &mdash; " e($2) link "<br><span>" e($4) "</span></li>" }
    END{ if(open) print "</ul></details>" }' "$Home/lists/contacts.txt"
  echo '</div>'
fi
cat <<HTML
<footer>$(esc "$Company") Bliss Protection for Mac $(esc "$Version") &middot; checks run every 4 hours in the background.</footer>
</div></body></html>
HTML
} > "$Home/dashboard.html.new" && mv "$Home/dashboard.html.new" "$Home/dashboard.html" && chmod 644 "$Home/dashboard.html"
exit 0
CHECK
chmod 755 "$Home/bliss-check.sh"
say "Check script installed"

# ---------------------------------------------------------------- run every 4 hours + at startup
cat > "$Daemon" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>Label</key><string>com.swatpc.bliss</string>
  <key>ProgramArguments</key><array><string>/bin/bash</string><string>$Home/bliss-check.sh</string></array>
  <key>StartInterval</key><integer>14400</integer>
  <key>RunAtLoad</key><true/>
  <key>LowPriorityIO</key><true/>
  <key>Nice</key><integer>10</integer>
  <key>StandardOutPath</key><string>$Home/logs/last-check.txt</string>
  <key>StandardErrorPath</key><string>$Home/logs/last-check-errors.txt</string>
</dict></plist>
PLIST
chown root:wheel "$Daemon"; chmod 644 "$Daemon"
launchctl bootout system "$Daemon" >/dev/null 2>&1
launchctl bootstrap system "$Daemon" 2>/dev/null || launchctl load -w "$Daemon" 2>/dev/null
say "Scheduled every 4 hours"

# ---------------------------------------------------------------- Dock app (opens the dashboard)
rm -rf "$App"
mkdir -p "$App/Contents/MacOS" "$App/Contents/Resources"
cat > "$App/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleName</key><string>SWAT PC Bliss</string>
  <key>CFBundleDisplayName</key><string>SWAT PC Bliss</string>
  <key>CFBundleIdentifier</key><string>com.swatpc.bliss.dashboard</string>
  <key>CFBundleVersion</key><string>$BlissVersion</string>
  <key>CFBundleShortVersionString</key><string>$BlissVersion</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleExecutable</key><string>open-dashboard</string>
  <key>CFBundleIconFile</key><string>bliss</string>
  <key>LSUIElement</key><true/>
</dict></plist>
PLIST
cat > "$App/Contents/MacOS/open-dashboard" <<'OPEN'
#!/bin/bash
D="/Library/Application Support/SWATPC/dashboard.html"
if [ -f "$D" ]; then open "$D"; else osascript -e 'display dialog "SWAT PC Bliss is getting set up. Try again in a minute, or call SWAT PC at (661) 327-9282." buttons {"OK"} with title "SWAT PC Bliss"'; fi
OPEN
chmod 755 "$App/Contents/MacOS/open-dashboard"
# Simple shield icon drawn on the Mac (no download). If the tools aren't there, the app keeps the generic icon.
iconsrc="$Home/state/icon.png"
cat > "$Home/state/icon.svg" <<'SVG'
<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024"><rect width="1024" height="1024" rx="220" fill="#14213d"/><path d="M512 150 790 255v240c0 185-120 325-278 380-158-55-278-195-278-380V255z" fill="#fca311"/><path d="M400 520l85 85 165-185" fill="none" stroke="#14213d" stroke-width="70" stroke-linecap="round" stroke-linejoin="round"/></svg>
SVG
if qlmanage -t -s 1024 -o "$Home/state" "$Home/state/icon.svg" >/dev/null 2>&1 && [ -f "$Home/state/icon.svg.png" ]; then
  mv "$Home/state/icon.svg.png" "$iconsrc"
  set_dir="$Home/state/bliss.iconset"; rm -rf "$set_dir"; mkdir -p "$set_dir"
  for s in 16 32 128 256 512; do
    sips -z $s $s "$iconsrc" --out "$set_dir/icon_${s}x${s}.png" >/dev/null 2>&1
    sips -z $((s*2)) $((s*2)) "$iconsrc" --out "$set_dir/icon_${s}x${s}@2x.png" >/dev/null 2>&1
  done
  iconutil -c icns "$set_dir" -o "$App/Contents/Resources/bliss.icns" >/dev/null 2>&1 && say "Dock icon drawn"
  rm -rf "$set_dir"
fi
touch "$App"
say "SWAT PC Bliss app placed in Applications"

# Add it to the signed-in person's Dock once (not again if they remove it)
cu=$(stat -f%Su /dev/console 2>/dev/null)
if [ -n "$cu" ] && [ "$cu" != "root" ] && [ "$cu" != "loginwindow" ] && [ ! -f "$Home/state/dock_$cu" ]; then
  uid=$(id -u "$cu")
  if ! sudo -u "$cu" defaults read com.apple.dock persistent-apps 2>/dev/null | grep -q 'SWAT PC Bliss.app'; then
    launchctl asuser "$uid" sudo -u "$cu" defaults write com.apple.dock persistent-apps -array-add \
      "<dict><key>tile-data</key><dict><key>file-data</key><dict><key>_CFURLString</key><string>file:///Applications/SWAT%20PC%20Bliss.app/</string><key>_CFURLStringType</key><integer>15</integer></dict></dict></dict>"
    launchctl asuser "$uid" killall Dock >/dev/null 2>&1
    say "Added to $cu's Dock"
  fi
  touch "$Home/state/dock_$cu"
fi

# ---------------------------------------------------------------- first check now
echo "First check:"
/bin/bash "$Home/bliss-check.sh" | sed 's/^/    /'
echo "SWAT PC Bliss for Mac $BlissVersion installed"
