#!/usr/bin/env bash
# L25 — real Termux: Termux:Styling install + CHOOSE COLOR + CHOOSE FONT + ~/.termux files + restore
set -u
mkdir -p clips shots ref
: > diag.txt
log(){ echo "$*" >> diag.txt; }
ADB="adb"

cat > /tmp/pick.py <<'PY'
import re,sys,xml.etree.ElementTree as ET
arg=sys.argv[1]
try: t=ET.parse('/tmp/ui.xml')
except Exception: print(''); raise SystemExit
items=[]
for n in t.iter('node'):
    txt=((n.get('text') or '')+' | '+(n.get('content-desc') or '')).strip(' |')
    m=re.findall(r'-?\d+', n.get('bounds') or '')
    if len(m)!=4 or not txt: continue
    x=(int(m[0])+int(m[2]))//2; y=(int(m[1])+int(m[3]))//2
    items.append((txt,x,y))
if arg.isdigit():
    i=int(arg)
    if i < len(items):
        txt,x,y=items[i]; print(f"{x} {y} {txt}")
    raise SystemExit
rx=re.compile(arg,re.I)
for txt,x,y in items:
    if rx.search(txt):
        print(f"{x} {y} {txt}"); break
PY

dump_ui(){ $ADB shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1 || true
  $ADB pull /sdcard/ui.xml /tmp/ui.xml >/dev/null 2>&1 || true
  python3 - "/tmp/ui.xml" >> "ref/$1.txt" 2>/dev/null <<'PY' || true
import sys,xml.etree.ElementTree as ET
try: t=ET.parse(sys.argv[1])
except Exception: sys.exit()
for n in t.iter('node'):
    s=((n.get('text') or '')+' | '+(n.get('content-desc') or '')).strip(' |')
    if s: print(s)
PY
}
shot(){ $ADB exec-out screencap -p > "shots/$1.png" 2>/dev/null || true; }
pick(){ $ADB shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1 || true
  $ADB pull /sdcard/ui.xml /tmp/ui.xml >/dev/null 2>&1 || return 1
  python3 /tmp/pick.py "$1"; }
tap_re(){ local r="$1" xy
  xy=$(pick "$r")
  if [ -z "$xy" ]; then log "tap_miss=$r"; return 1; fi
  log "tap=$r -> $xy"
  set -- $xy; $ADB shell input tap "$1" "$2"; sleep 2; return 0; }
tap_any(){ local pat; local IFS='|'
  for pat in $1; do tap_re "$pat" && return 0; done
  log "tap_any_failed=$1"; return 1; }
wait_re(){ local r="$1" t="${2:-30}" i=0 xy
  while [ $i -lt $t ]; do xy=$(pick "$r"); if [ -n "$xy" ]; then log "wait_ok=$r after ${i}s"; return 0; fi
    sleep 2; i=$((i+2)); done; log "wait_timeout=$r"; return 1; }
typ(){ local e; e=$(printf '%s' "$1" | sed 's/ /%s/g'); $ADB shell input text "$e" >/dev/null 2>&1; sleep 0.9; $ADB shell input keyevent 66; }
longpress(){ $ADB shell input swipe "$1" "$2" "$1" "$2" 900 >/dev/null 2>&1; sleep 2; }
recstart(){ $ADB shell screenrecord --bit-rate 6000000 --time-limit 180 "/sdcard/$1.mp4" > "rec-$1.log" 2>&1 & RECPID=$!; sleep 3; }
recstop(){ $ADB shell pkill -INT screenrecord >/dev/null 2>&1 || true; sleep 4
  wait $RECPID 2>/dev/null || true
  $ADB pull "/sdcard/$1.mp4" "clips/$1.mp4" >> diag.txt 2>&1 || true
  $ADB shell rm -f "/sdcard/$1.mp4" >/dev/null 2>&1 || true; }
launch_termux(){ $ADB shell am start -n com.termux/com.termux.app.TermuxActivity >> diag.txt 2>&1 || true; sleep 8; }

log "== adb =="
$ADB start-server >/dev/null 2>&1 || true
$ADB wait-for-device
$ADB root >/dev/null 2>&1 || true
sleep 6
$ADB wait-for-device
log "id=$($ADB shell id 2>&1 | tr -d '\r')"
for i in $(seq 1 60); do b="$($ADB shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')"; [ "$b" = "1" ] && break; sleep 3; done
log "boot=$b  model=$($ADB shell getprop ro.product.model | tr -d '\r')  api=$($ADB shell getprop ro.build.version.sdk | tr -d '\r')  res=$($ADB shell wm size | tr -d '\r')"
$ADB shell settings put global window_animation_scale 0 >/dev/null 2>&1 || true
$ADB shell settings put global transition_animation_scale 0 >/dev/null 2>&1 || true
$ADB shell settings put global animator_duration_scale 0 >/dev/null 2>&1 || true
$ADB shell settings put system screen_off_timeout 1800000 >/dev/null 2>&1 || true
$ADB shell svc power stayon true >/dev/null 2>&1 || true

log "== install termux 0.118.3 (f-droid) =="
$ADB install -r termux.apk >> diag.txt 2>&1 || true
$ADB install -r fdroid.apk >> diag.txt 2>&1 || true
$ADB shell pm list packages | grep -iE 'termux|fdroid' >> diag.txt 2>&1 || true
$ADB shell appops set org.fdroid.fdroid REQUEST_INSTALL_PACKAGES allow >/dev/null 2>&1 || true
$ADB shell pm grant com.termux android.permission.READ_EXTERNAL_STORAGE >/dev/null 2>&1 || true

H=/data/data/com.termux/files/home
UID_T=$($ADB shell stat -c %u /data/data/com.termux 2>/dev/null | tr -d '\r')
$ADB shell "mkdir -p $H/.termux" >/dev/null 2>&1 || true
$ADB shell "printf 'font-size = 26\n' > $H/.termux/termux.properties" >/dev/null 2>&1 || true
$ADB shell "chown -R $UID_T:$UID_T $H/.termux" >/dev/null 2>&1 || true
log "uid=$UID_T"

log "== launch termux, wait bootstrap =="
launch_termux
$ADB shell settings put secure show_ime_with_hard_keyboard 0 >/dev/null 2>&1 || true
for ime in $($ADB shell ime list -s 2>/dev/null | tr -d '\r'); do $ADB shell ime disable "$ime" >> diag.txt 2>&1 || true; done
$ADB shell input tap 540 900; sleep 3
typ "echo ready"; sleep 14
shot "00-first-open"; dump_ui "00-first-open"

# ---------- clip 01: the default look, before anything ----------
log "== clip01 default look =="
recstart l25-01-before
sleep 2
typ "ls -l ~/.termux"
sleep 4
shot "c01-termux-dir"
typ "ls /"
sleep 4
shot "c01-ls-root"
typ "echo l1IO0"
sleep 3
shot "c01-glyphs"
recstop l25-01-before

# ---------- F-Droid client: search Termux:Styling ----------
log "== fdroid client =="
$ADB shell am start -n org.fdroid.fdroid/.views.main.MainActivity >> diag.txt 2>&1 || \
 $ADB shell monkey -p org.fdroid.fdroid -c android.intent.category.LAUNCHER 1 >> diag.txt 2>&1
sleep 8
shot "10-fdroid-launch"; dump_ui "10-fdroid-launch"
# dismiss any welcome / next screens
tap_re "next" || true; sleep 2
tap_re "allow|skip|ok|got it|continue" || true; sleep 3
shot "11-fdroid-after-welcome"; dump_ui "11-fdroid-after-welcome"
log "== waiting for fdroid index =="
wait_re "latest|categories|nearby|browse|search" 240 || true
sleep 5
shot "12-fdroid-ready"; dump_ui "12-fdroid-ready"

log "== clip02 fdroid search + app page + install =="
recstart l25-02-fdroid
sleep 2
tap_any "search" || true
sleep 2
shot "c02-search"; dump_ui "c02-search"
$ADB shell input text 'Termux%sStyling'; sleep 3
$ADB shell input keyevent 66; sleep 4
shot "c02-results"; dump_ui "c02-results"
tap_re "Termux:Styling|Termux Styling" || tap_re "styling" || true
sleep 5
shot "c02-apppage"; dump_ui "c02-apppage"
wait_re "install" 40 || true
tap_re "^install$|install" || true
sleep 4
shot "c02-install-prompt"; dump_ui "c02-install-prompt"
tap_any "install|allow|ok|continue" || true
sleep 12
shot "c02-installed"; dump_ui "c02-installed"
tap_any "open|done" || true
sleep 4
recstop l25-02-fdroid
log "fdroid_result=$($ADB shell pm list packages | grep -i styling | tr -d '\r')"
if ! $ADB shell pm list packages | grep -q com.termux.styling; then
  log "fdroid_path_failed -> installing styling.apk from f-droid.org/repo"
  $ADB install -r styling.apk >> diag.txt 2>&1 || true
fi
log "styling_after=$($ADB shell pm list packages | grep -i styling | tr -d '\r')"

# ---------- restart termux so the Style entry appears ----------
$ADB shell am force-stop com.termux >/dev/null 2>&1 || true
sleep 2
launch_termux
$ADB shell input tap 540 900; sleep 3
typ "echo style-ready"; sleep 6
shot "20-style-ready"; dump_ui "20-style-ready"

# ---------- clip 03: long press -> More -> Style -> CHOOSE COLOR ----------
log "== clip03 color =="
recstart l25-03-color
sleep 2
longpress 540 950
shot "c03-longpress"; dump_ui "c03-longpress"
tap_any "more" || true
sleep 2
shot "c03-more"; dump_ui "c03-more"
tap_any "style" || true
sleep 2
shot "c03-style"; dump_ui "c03-style"
tap_any "choose color|color" || true
sleep 3
shot "c03-colors"; dump_ui "c03-colors"
COLORPICK=$(pick "base16-default-light|light")
log "colorpick=$COLORPICK"
if [ -z "$COLORPICK" ]; then COLORPICK=$(pick "5"); fi
if [ -n "$COLORPICK" ]; then set -- $COLORPICK; $ADB shell input tap "$1" "$2"; log "tapped color $COLORPICK"; fi
sleep 5
shot "c03-after"; dump_ui "c03-after"
typ "ls /"
sleep 5
shot "c03-after-ls"
recstop l25-03-color

# ---------- clip 04: a second scheme ----------
log "== clip04 color 2 =="
recstart l25-04-color2
sleep 2
longpress 540 950
tap_any "more" || true; sleep 1
tap_any "style" || true; sleep 1
tap_any "choose color|color" || true; sleep 3
shot "c04-colors"; dump_ui "c04-colors"
C2=$(pick "argonaut|gruvbox|eighties")
log "color2=$C2"
if [ -z "$C2" ]; then C2=$(pick "9"); fi
if [ -n "$C2" ]; then set -- $C2; $ADB shell input tap "$1" "$2"; log "tapped color2 $C2"; fi
sleep 5
shot "c04-after"; dump_ui "c04-after"
typ "ls -l /"
sleep 5
shot "c04-after-ls"
recstop l25-04-color2

# ---------- clip 05: CHOOSE FONT ----------
log "== clip05 font =="
recstart l25-05-font
sleep 2
longpress 540 950
tap_any "more" || true; sleep 1
tap_any "style" || true; sleep 1
tap_any "choose font|font" || true; sleep 3
shot "c05-fonts"; dump_ui "c05-fonts"
FP=$(pick "jetbrains|fira|hack|terminus")
log "fontpick=$FP"
if [ -z "$FP" ]; then FP=$(pick "4"); fi
if [ -n "$FP" ]; then set -- $FP; $ADB shell input tap "$1" "$2"; log "tapped font $FP"; fi
sleep 6
shot "c05-after"; dump_ui "c05-after"
typ "echo l1IO0"; sleep 4
shot "c05-glyphs-after"
typ "ls -l ~/.termux"; sleep 4
shot "c05-font-file"
recstop l25-05-font

# ---------- clip 06: back to the default look ----------
log "== clip06 restore =="
recstart l25-06-restore
sleep 2
longpress 540 950
tap_any "more" || true; sleep 1
tap_any "style" || true; sleep 1
tap_any "choose font|font" || true; sleep 3
shot "c06-fonts"; dump_ui "c06-fonts"
DF=$(pick "default")
log "defaultfont=$DF"
if [ -z "$DF" ]; then DF=$(pick "0"); fi
if [ -n "$DF" ]; then set -- $DF; $ADB shell input tap "$1" "$2"; log "tapped default font $DF"; fi
sleep 5
longpress 540 950
tap_any "more" || true; sleep 1
tap_any "style" || true; sleep 1
tap_any "choose color|color" || true; sleep 3
DC=$(pick "default")
log "defaultcolor=$DC"
if [ -z "$DC" ]; then DC=$(pick "0"); fi
if [ -n "$DC" ]; then set -- $DC; $ADB shell input tap "$1" "$2"; log "tapped default color $DC"; fi
sleep 5
shot "c06-after"; dump_ui "c06-after"
recstop l25-06-restore

# ---------- clip 07: the real files ----------
log "== clip07 files =="
recstart l25-07-files
sleep 2
typ "ls -l ~/.termux"; sleep 4
shot "c07-ls"
typ "cat ~/.termux/colors.properties"; sleep 5
shot "c07-cat"
typ "termux-reload-settings"; sleep 4
shot "c07-reload"
recstop l25-07-files

# ---------- reference dumps straight off the device ----------
{
 echo "== ls -l ~/.termux =="; $ADB shell "ls -l $H/.termux" 2>&1 | tr -d '\r'
 echo; echo "== head colors.properties =="; $ADB shell "head -30 $H/.termux/colors.properties" 2>&1 | tr -d '\r'
 echo; echo "== font.ttf =="; $ADB shell "ls -l $H/.termux/font.ttf" 2>&1 | tr -d '\r'
 echo; echo "== packages =="; $ADB shell pm list packages | grep -iE 'termux|fdroid' 2>&1 | tr -d '\r'
 echo; echo "== dumpsys signatures =="; $ADB shell dumpsys package com.termux | grep -A3 "signatures" 2>&1 | tr -d '\r'
 $ADB shell dumpsys package com.termux.styling | grep -A3 "signatures" 2>&1 | tr -d '\r'
} > ref/files.txt 2>&1 || true

for f in clips/*.mp4; do
 echo "$f $(ffprobe -v error -select_streams v:0 -show_entries stream=width,height -show_entries format=duration,size -of csv=p=0 "$f" 2>/dev/null)"
done > clips/summary.txt 2>&1 || true
log "== done =="
