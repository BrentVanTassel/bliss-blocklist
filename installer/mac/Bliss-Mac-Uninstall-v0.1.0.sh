#!/bin/bash
# =====================================================================================
#  SWAT PC Bliss Protection for Mac - uninstaller v0.1.0
#  Runs as root from Level. Puts back everything Bliss for Mac changed:
#    - stops and removes the 4-hour check (LaunchDaemon)
#    - removes the Scam Defender block from /etc/hosts (the rest of the file is kept)
#    - sets DNS back to automatic ONLY on the connections Bliss switched to the filter
#    - removes the SWAT PC Bliss app and its Dock icon
#    - removes /Library/Application Support/SWATPC
#  Left as they are (they're Apple's normal safe defaults): Gatekeeper on, firewall on,
#  automatic security data on. FileVault was never touched.
# =====================================================================================
Home="/Library/Application Support/SWATPC"
Daemon="/Library/LaunchDaemons/com.swatpc.bliss.plist"
App="/Applications/SWAT PC Bliss.app"

if [ "$(id -u)" != "0" ]; then echo "FAILED - run as root"; exit 1; fi
echo "SWAT PC Bliss for Mac - uninstalling"

launchctl bootout system "$Daemon" >/dev/null 2>&1 || launchctl unload -w "$Daemon" >/dev/null 2>&1
rm -f "$Daemon"; echo "  - Background check removed"

if grep -q '# SWAT PC Bliss BEGIN' /etc/hosts; then
  sed '/# SWAT PC Bliss BEGIN/,/# SWAT PC Bliss END/d' /etc/hosts > /tmp/hosts.bliss && cat /tmp/hosts.bliss > /etc/hosts && rm -f /tmp/hosts.bliss
  dscacheutil -flushcache 2>/dev/null; killall -HUP mDNSResponder 2>/dev/null
  echo "  - Scam Defender sites unblocked"
fi

if [ -s "$Home/state/dns_services" ]; then
  while IFS= read -r svc; do networksetup -setdnsservers "$svc" empty 2>/dev/null && echo "  - DNS back to automatic on $svc"; done < "$Home/state/dns_services"
fi

# Dock icon: remove for every local user who has it
for h in /Users/*; do
  u=$(basename "$h"); [ "$u" = "Shared" ] && continue
  id "$u" >/dev/null 2>&1 || continue
  pl="$h/Library/Preferences/com.apple.dock.plist"; [ -f "$pl" ] || continue
  n=$(/usr/libexec/PlistBuddy -c "Print :persistent-apps" "$pl" 2>/dev/null | grep -c 'tile-data')
  i=$((n - 1)); changed=0
  while [ $i -ge 0 ]; do
    if /usr/libexec/PlistBuddy -c "Print :persistent-apps:$i:tile-data:file-data:_CFURLString" "$pl" 2>/dev/null | grep -q 'SWAT%20PC%20Bliss.app'; then
      /usr/libexec/PlistBuddy -c "Delete :persistent-apps:$i" "$pl" && changed=1
    fi
    i=$((i - 1))
  done
  if [ $changed = 1 ]; then
    uid=$(id -u "$u"); launchctl asuser "$uid" sudo -u "$u" defaults read com.apple.dock >/dev/null 2>&1
    pgrep -u "$uid" Dock >/dev/null && launchctl asuser "$uid" killall Dock >/dev/null 2>&1
    echo "  - Dock icon removed for $u"
  fi
done

rm -rf "$App"; echo "  - SWAT PC Bliss app removed"
rm -rf "$Home"; echo "  - Bliss files removed"
echo "OK - SWAT PC Bliss for Mac uninstalled"
