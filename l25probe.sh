#!/usr/bin/env bash
# L25 probe — does the Termux context menu open at all? real metrics + 3 heights + ladder
set -u
mkdir -p shots ref clips
: > diag.txt
log(){ echo "$*" >> diag.txt; }
ADB="adb"
$ADB start-server >/dev/null 2>&1 || true
$ADB wait-for-device; $ADB root >/dev/null 2>&1 || true; sleep 6; $ADB wait-for-device
for i in $(seq 1 60); do b="$($ADB shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')"; [ "$b" = "1" ] && break; sleep 3; done
log "boot=$b"
log "wm_size=$($ADB shell wm size | tr -d '\r')"
log "wm_density=$($ADB shell wm density | tr -d '\r')"
log "wm_size_override=$($ADB shell wm size -h 2>&1 | tr -d '\r' | head -3)"
$ADB shell settings put global window_animation_scale 0 >/dev/null 2>&1 || true
$ADB shell settings put global transition_animation_scale 0 >/dev/null 2>&1 || true
$ADB shell settings put global animator_duration_scale 0 >/dev/null 2>&1 || true
$ADB shell settings put system screen_off_timeout 1800000 >/dev/null 2>&1 || true
$ADB shell svc power stayon true >/dev/null 2>&1 || true
$ADB install -r termux.apk >> diag.txt 2>&1 || true
H=/data/data/com.termux/files/home
UID_T=$($ADB shell stat -c %u /data/data/com.termux 2>/dev/null | tr -d '\r')
$ADB shell "mkdir -p $H/.termux" >/dev/null 2>&1 || true
$ADB shell "printf 'font-size = 26\n' > $H/.termux/termux.properties" >/dev/null 2>&1 || true
$ADB shell "chown -R $UID_T:$UID_T $H/.termux" >/dev/null 2>&1 || true
$ADB shell am start -n com.termux/com.termux.app.TermuxActivity >> diag.txt 2>&1 || true
sleep 14
for ime in $($ADB shell ime list -s 2>/dev/null | tr -d '\r'); do $ADB shell ime disable "$ime" >> diag.txt 2>&1 || true; done
$ADB shell settings put secure show_ime_with_hard_keyboard 0 >/dev/null 2>&1 || true
$ADB shell input tap 540 700; sleep 3
$ADB shell input text "echo%sprobe" >/dev/null 2>&1; sleep 0.5; $ADB shell input keyevent 66; sleep 6
shot(){ $ADB exec-out screencap -p > "shots/$1.png" 2>/dev/null || true; }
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
  log "-- ui[$1]: $(tr '\n' ' ' < ref/$1.txt | cut -c1-300)"
}
shot "p0-ready"; dump_ui "p0-ready"
try_y(){ local y="$1" tag="$2"
  log "== swipe1500 at 540,$y ($tag) =="
  $ADB shell input touchscreen swipe 540 $y 540 $y 1500 >/dev/null 2>&1; sleep 3
  shot "p-$tag"; dump_ui "p-$tag"
  log "grep_more_$tag=$(grep -ic 'more' ref/$tag.txt)"
  if grep -qi 'more' ref/$tag.txt; then log "MENU_OPEN_AT_$tag=1"; return 0; fi
  $ADB shell input keyevent 4 >/dev/null 2>&1; sleep 1; return 1
}
try_y 480 y25 && exit 0
try_y 768 y40 && exit 0
try_y 1152 y60 && exit 0
log "== keyevent 82 =="
$ADB shell input keyevent 82 >/dev/null 2>&1; sleep 3
shot "p-key82"; dump_ui "p-key82"; log "grep_more_key82=$(grep -ic 'more' ref/p-key82.txt)"
if ! grep -qi 'more' ref/p-key82.txt; then
  $ADB shell input keyevent 4 >/dev/null 2>&1; sleep 1
  log "== motionevent 1152 =="
  $ADB shell input motionevent DOWN 540 1152 >/dev/null 2>&1; sleep 1.6
  $ADB shell input motionevent UP 540 1152 >/dev/null 2>&1; sleep 3
  shot "p-motion"; dump_ui "p-motion"; log "grep_more_motion=$(grep -ic 'more' ref/p-motion.txt)"
fi
log "== probe done =="
exit 0
