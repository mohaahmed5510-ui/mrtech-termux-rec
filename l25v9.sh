#!/usr/bin/env bash
# L25 v9 — B6 (F-Droid page + add-on screen) and B7/B8 (real Style menu, single-dump tapping)
set -u
mkdir -p clips shots ref
: > diag.txt
log(){ echo "$*" >> diag.txt; }
ADB="adb"
cat > /tmp/pickf.py <<'PY'
import re,sys,xml.etree.ElementTree as ET
arg=sys.argv[1]
try: t=ET.parse('/tmp/ui.xml')
except Exception: print(''); raise SystemExit
rx=re.compile(arg,re.I)
for n in t.iter('node'):
    txt=((n.get('text') or '')+' | '+(n.get('content-desc') or '')).strip(' |')
    m=re.findall(r'-?\d+', n.get('bounds') or '')
    if len(m)!=4 or not txt: continue
    if rx.search(txt):
        print((int(m[0])+int(m[2]))//2, (int(m[1])+int(m[3]))//2, txt.replace(' ','_')); break
PY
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
  log "-- ui[$1]: $(tr '\n' ' ' < ref/$1.txt | cut -c1-350)"
}
shot(){ $ADB exec-out screencap -p > "shots/$1.png" 2>/dev/null || true; }
pickf(){ python3 /tmp/pickf.py "$1"; }
tapf(){ local pat="$1" xy; xy=$(pickf "$pat")
  if [ -z "$xy" ]; then log "tapf_miss=$pat"; return 1; fi
  log "tapf=$pat -> $xy"; set -- $xy; $ADB shell input tap "$1" "$2"; sleep 2; return 0; }
typ(){ local s="$1"; local -a parts; local i
  IFS=' ' read -r -a parts <<< "$s"
  for i in "${!parts[@]}"; do
    if [ "$i" -gt 0 ]; then $ADB shell input text "%s" >/dev/null 2>&1; sleep 0.10; fi
    $ADB shell input text "${parts[$i]}" >/dev/null 2>&1; sleep 0.15
  done
  sleep 0.4; $ADB shell input keyevent 66; sleep 0.9; }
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
$ADB install -r termux.apk >> diag.txt 2>&1 || true
$ADB install -r styling.apk >> diag.txt 2>&1 || true
H=/data/data/com.termux/files/home
UID_T=$($ADB shell stat -c %u /data/data/com.termux 2>/dev/null | tr -d '\r')
$ADB shell "mkdir -p $H/.termux" >/dev/null 2>&1 || true
$ADB shell "printf 'font-size = 26\n' > $H/.termux/termux.properties" >/dev/null 2>&1 || true
$ADB shell "chown -R $UID_T:$UID_T $H/.termux" >/dev/null 2>&1 || true

log "== Chrome first-run =="
$ADB shell am start -a android.intent.action.VIEW -d 'https://f-droid.org/packages/com.termux.styling/' >> diag.txt 2>&1 || true
sleep 10
dump_ui "c0"; tapf "accept" || true; sleep 5
dump_ui "c1"; tapf "no thanks|not now|skip|next" || true; sleep 4
dump_ui "c2"

log "== clip FDPAGE =="
recstart l25v9-fdroid-page
$ADB shell am start -a android.intent.action.VIEW -d 'https://f-droid.org/packages/com.termux.styling/' >> diag.txt 2>&1 || true
sleep 16
shot "f1"; dump_ui "f1"
$ADB shell input swipe 540 1500 540 800 400 >/dev/null 2>&1; sleep 3
shot "f2"; dump_ui "f2"
sleep 4
recstop l25v9-fdroid-page

log "== clip ADDON app screen =="
recstart l25v9-addon
$ADB shell monkey -p com.termux.styling -c android.intent.category.LAUNCHER 1 >> diag.txt 2>&1 || true
sleep 7
shot "a1"; dump_ui "a1"
sleep 4
recstop l25v9-addon

log "== Termux menu =="
$ADB shell am start -n com.termux/com.termux.app.TermuxActivity >> diag.txt 2>&1 || true
sleep 12
$ADB shell settings put secure show_ime_with_hard_keyboard 0 >/dev/null 2>&1 || true
for ime in $($ADB shell ime list -s 2>/dev/null | tr -d '\r'); do $ADB shell ime disable "$ime" >> diag.txt 2>&1 || true; done
$ADB shell input tap 540 700; sleep 3
typ "echo ready"; sleep 8

log "== clip BEFORE =="
recstart l25v9-before
sleep 2
typ "ls -l .termux"; sleep 5
typ "ls ../usr"; sleep 6
recstop l25v9-before

log "== clip MENU-COLOR =="
recstart l25v9-menu-color
sleep 2
$ADB shell input keyevent 82 >/dev/null 2>&1; sleep 2
dump_ui "m0"
tapf "style" || true
sleep 3
dump_ui "m1"
tapf "choose color" || true
sleep 4
dump_ui "m2"
CP=$(pickf "base16-default-light"); [ -z "$CP" ] && CP=$(pickf "light")
log "colorpick=$CP"
if [ -n "$CP" ]; then set -- $CP; $ADB shell input tap "$1" "$2"; log "tapped color"; fi
sleep 7
shot "m3"; dump_ui "m3"
typ "ls ../usr"; sleep 6
recstop l25v9-menu-color

log "== clip MENU-FONT =="
recstart l25v9-menu-font
sleep 2
$ADB shell input keyevent 82 >/dev/null 2>&1; sleep 2
dump_ui "n0"
tapf "style" || true; sleep 2
dump_ui "n1"
tapf "choose font" || true; sleep 4
dump_ui "n2"
FP=$(pickf "jetbrains"); [ -z "$FP" ] && FP=$(pickf "fira"); [ -z "$FP" ] && FP=$(pickf "hack")
log "fontpick=$FP"
if [ -n "$FP" ]; then set -- $FP; $ADB shell input tap "$1" "$2"; log "tapped font"; fi
sleep 8
shot "n3"; dump_ui "n3"
typ "echo l1IO0"; sleep 5
recstop l25v9-menu-font

log "== clip MENU-RESTORE =="
recstart l25v9-menu-restore
sleep 2
$ADB shell input keyevent 82 >/dev/null 2>&1; sleep 2
dump_ui "r0"
tapf "style" || true; sleep 2
dump_ui "r1"
tapf "choose color" || true; sleep 4
dump_ui "r2"
DC=$(pickf "default")
log "defcolor=$DC"
if [ -n "$DC" ]; then set -- $DC; $ADB shell input tap "$1" "$2"; fi
sleep 6
$ADB shell input keyevent 82 >/dev/null 2>&1; sleep 2
dump_ui "r3"
tapf "style" || true; sleep 2
dump_ui "r4"
tapf "choose font" || true; sleep 4
dump_ui "r5"
DF=$(pickf "default")
log "deffont=$DF"
if [ -n "$DF" ]; then set -- $DF; $ADB shell input tap "$1" "$2"; fi
sleep 7
shot "r6"; dump_ui "r6"
recstop l25v9-menu-restore

for f in clips/*.mp4; do echo "$f $(ffprobe -v error -select_streams v:0 -show_entries stream=width,height -show_entries format=duration,size -of csv=p=0 "$f" 2>/dev/null)"; done > clips/summary.txt 2>&1 || true
log "== done =="
exit 0
