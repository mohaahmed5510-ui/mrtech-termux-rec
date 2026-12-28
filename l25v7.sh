#!/usr/bin/env bash
# L25 v7 — B6 footage: official F-Droid page + real package install + opening the add-on
set -u
mkdir -p clips shots ref
: > diag.txt
log(){ echo "$*" >> diag.txt; }
ADB="adb"
dump_ui(){ $ADB shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1 || true
  $ADB pull /sdcard/ui.xml /tmp/ui.xml >/dev/null 2>&1 || true
  python3 - /tmp/ui.xml > "ref/$1.txt" 2>/dev/null <<'PY' || true
import sys,xml.etree.ElementTree as ET
try: t=ET.parse(sys.argv[1])
except Exception: sys.exit()
for n in t.iter('node'):
    s=((n.get('text') or '')+' | '+(n.get('content-desc') or '')).strip(' |')
    if s: print(s)
PY
  log "-- ui[$1]: $(tr '\n' ' ' < ref/$1.txt | cut -c1-400)"
}
shot(){ $ADB exec-out screencap -p > "shots/$1.png" 2>/dev/null || true; }
recstart(){ $ADB shell screenrecord --bit-rate 6000000 --time-limit 180 "/sdcard/$1.mp4" > "rec-$1.log" 2>&1 & RECPID=$!; sleep 3; }
recstop(){ $ADB shell pkill -INT screenrecord >/dev/null 2>&1 || true; sleep 4
  wait $RECPID 2>/dev/null || true
  $ADB pull "/sdcard/$1.mp4" "clips/$1.mp4" >> diag.txt 2>&1 || true
  $ADB shell rm -f "/sdcard/$1.mp4" >/dev/null 2>&1 || true; }

$ADB start-server >/dev/null 2>&1 || true
$ADB wait-for-device; $ADB root >/dev/null 2>&1 || true; sleep 6; $ADB wait-for-device
for i in $(seq 1 60); do b="$($ADB shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')"; [ "$b" = "1" ] && break; sleep 3; done
log "boot=$b"
$ADB shell settings put global window_animation_scale 0 >/dev/null 2>&1 || true
$ADB shell settings put global transition_animation_scale 0 >/dev/null 2>&1 || true
$ADB shell settings put global animator_duration_scale 0 >/dev/null 2>&1 || true
$ADB shell settings put system screen_off_timeout 1800000 >/dev/null 2>&1 || true
$ADB shell svc power stayon true >/dev/null 2>&1 || true

log "== browsers =="
$ADB shell pm list packages 2>/dev/null | grep -iE 'chrome|browser|webview' >> diag.txt 2>&1 || true

log "== install termux only =="
$ADB install -r termux.apk >> diag.txt 2>&1 || true
H=/data/data/com.termux/files/home
UID_T=$($ADB shell stat -c %u /data/data/com.termux 2>/dev/null | tr -d '\r')
$ADB shell "mkdir -p $H/.termux" >/dev/null 2>&1 || true
$ADB shell "printf 'font-size = 26\n' > $H/.termux/termux.properties" >/dev/null 2>&1 || true
$ADB shell "chown -R $UID_T:$UID_T $H/.termux" >/dev/null 2>&1 || true
$ADB push styling.apk /sdcard/Download/Termux-Styling.apk >> diag.txt 2>&1 || true
$ADB shell pm list packages | grep -i termux >> diag.txt 2>&1 || true

log "== clip A: official F-Droid page in a browser =="
recstart l25v7-fdroid-page
$ADB shell am start -a android.intent.action.VIEW -d 'https://f-droid.org/packages/com.termux.styling/' >> diag.txt 2>&1 || true
sleep 14
shot "a1-page"; dump_ui "a1-page"
$ADB shell input swipe 540 1400 540 700 400 >/dev/null 2>&1; sleep 3
shot "a2-scroll"; dump_ui "a2-scroll"
sleep 3
recstop l25v7-fdroid-page

log "== clip B: real package installer =="
$ADB shell am force-stop com.android.chrome >/dev/null 2>&1 || true
sleep 2
recstart l25v7-install
$ADB shell am start -a android.intent.action.VIEW -t application/vnd.android.package-archive -d file:///sdcard/Download/Termux-Styling.apk >> diag.txt 2>&1 || true
sleep 8
shot "b1-installer"; dump_ui "b1-installer"
$ADB shell input tap 540 1740 >/dev/null 2>&1; sleep 3
shot "b2-tap"; dump_ui "b2-tap"
$ADB shell input tap 900 1740 >/dev/null 2>&1; sleep 8
shot "b3-done"; dump_ui "b3-done"
$ADB shell input tap 540 1740 >/dev/null 2>&1; sleep 3
shot "b4-after"; dump_ui "b4-after"
recstop l25v7-install
log "after_install=$($ADB shell pm list packages | grep -i styling | tr -d '\r')"

log "== clip C: open the add-on once =="
recstart l25v7-open
$ADB shell monkey -p com.termux.styling -c android.intent.category.LAUNCHER 1 >> diag.txt 2>&1 || true
sleep 6
shot "c1-open"; dump_ui "c1-open"
sleep 4
$ADB shell input keyevent 4 >/dev/null 2>&1; sleep 2
recstop l25v7-open

for f in clips/*.mp4; do echo "$f $(ffprobe -v error -select_streams v:0 -show_entries stream=width,height -show_entries format=duration,size -of csv=p=0 "$f" 2>/dev/null)"; done > clips/summary.txt 2>&1 || true
log "== done =="
exit 0
