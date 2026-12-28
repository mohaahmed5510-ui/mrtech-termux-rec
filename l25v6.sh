#!/usr/bin/env bash
# L25 v3 — menu ladder (KEYCODE_MENU / swipe / motionevent) + guaranteed real file-based demo
set -u
mkdir -p clips shots ref assets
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
if arg.startswith('#'):
    i=int(arg[1:])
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
  python3 - "/tmp/ui.xml" > "ref/$1.txt" 2>/dev/null <<'PY' || true
import sys,xml.etree.ElementTree as ET
try: t=ET.parse(sys.argv[1])
except Exception: sys.exit()
for n in t.iter('node'):
    s=((n.get('text') or '')+' | '+(n.get('content-desc') or '')).strip(' |')
    if s: print(s)
PY
  log "-- ui[$1]: $(tr '\n' ' ' < ref/$1.txt 2>/dev/null | cut -c1-400)"
}
shot(){ $ADB exec-out screencap -p > "shots/$1.png" 2>/dev/null || true; }
pick(){ $ADB shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1 || true
  $ADB pull /sdcard/ui.xml /tmp/ui.xml >/dev/null 2>&1 || return 1
  python3 /tmp/pick.py "$1"; }
tap_re(){ local r="$1" xy; xy=$(pick "$r")
  if [ -z "$xy" ]; then log "tap_miss=$r"; return 1; fi
  log "tap=$r -> $xy"; set -- $xy; $ADB shell input tap "$1" "$2"; sleep 2; return 0; }
tap_any(){ local pat; local IFS='|'; for pat in $1; do tap_re "$pat" && return 0; done
  log "tap_any_failed=$1"; return 1; }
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
log "boot=$b api=$($ADB shell getprop ro.build.version.sdk | tr -d '\r')"
$ADB shell settings put global window_animation_scale 0 >/dev/null 2>&1 || true
$ADB shell settings put global transition_animation_scale 0 >/dev/null 2>&1 || true
$ADB shell settings put global animator_duration_scale 0 >/dev/null 2>&1 || true
$ADB shell settings put system screen_off_timeout 1800000 >/dev/null 2>&1 || true
$ADB shell svc power stayon true >/dev/null 2>&1 || true

$ADB install -r termux.apk >> diag.txt 2>&1 || true
$ADB install -r styling.apk >> diag.txt 2>&1 || true
$ADB shell pm list packages | grep -iE 'termux|styling' >> diag.txt 2>&1 || true
H=/data/data/com.termux/files/home
UID_T=$($ADB shell stat -c %u /data/data/com.termux 2>/dev/null | tr -d '\r')
log "uid=$UID_T"

log "== extract real schemes + fonts from the add-on apk =="
unzip -o -j styling.apk 'assets/colors/*' -d assets/colors > /dev/null 2>&1 || true
unzip -o -j styling.apk 'assets/fonts/*' -d assets/fonts > /dev/null 2>&1 || true
ls assets/colors | head -5 >> diag.txt; ls assets/fonts | grep -i ttf | head -5 >> diag.txt
SCHEME=assets/colors/base16-default-light.properties
FONT=assets/fonts/JetBrains-Mono.ttf
[ -f "$SCHEME" ] || SCHEME=$(ls assets/colors/*light*.properties 2>/dev/null | head -1)
[ -f "$FONT" ] || FONT=$(ls assets/fonts/*.ttf 2>/dev/null | head -1)
log "scheme=$SCHEME font=$FONT"

$ADB shell "mkdir -p $H/.termux" >/dev/null 2>&1 || true
$ADB shell "printf 'font-size = 26\n' > $H/.termux/termux.properties" >/dev/null 2>&1 || true
$ADB shell "chown -R $UID_T:$UID_T $H/.termux" >/dev/null 2>&1 || true

$ADB shell am start -n com.termux/com.termux.app.TermuxActivity >> diag.txt 2>&1 || true
sleep 14
$ADB shell settings put secure show_ime_with_hard_keyboard 0 >/dev/null 2>&1 || true
for ime in $($ADB shell ime list -s 2>/dev/null | tr -d '\r'); do $ADB shell ime disable "$ime" >> diag.txt 2>&1 || true; done
$ADB shell input tap 540 700; sleep 3
typ "echo ready"; sleep 8
shot "00-ready"; dump_ui "00-ready"

log "== clip BEFORE (default theme) =="
recstart l25v4-before
sleep 2
typ "ls -l .termux"; sleep 4
shot "b1-ls"
typ "ls ../usr"; sleep 6
shot "b2-lsroot"
recstop l25v4-before

# ---------- real Style menu via KEYCODE_MENU (confirmed working) ----------
log "== menu probe: keyevent 82 =="
$ADB shell input keyevent 82 >/dev/null 2>&1; sleep 3
shot "m0-menu"; dump_ui "m0-menu"
ST=$(pick "style"); log "style_item=$ST"
$ADB shell input keyevent 4 >/dev/null 2>&1; sleep 1

if [ -n "$ST" ]; then
  log "== clip MENU-COLOR =="
  recstart l25v6-menu-color
  sleep 2
  $ADB shell input keyevent 82 >/dev/null 2>&1; sleep 3
  tap_any "style" || true
  sleep 3
  shot "m1-style"; dump_ui "m1-style"
  tap_any "choose color|color" || true
  sleep 4
  shot "m1-list"; dump_ui "m1-list"
  CP=$(pick "base16-default-light")
  [ -z "$CP" ] && CP=$(pick "light")
  log "colorpick=$CP"
  if [ -n "$CP" ]; then set -- $CP; $ADB shell input tap "$1" "$2"; log "tapped color $CP"; fi
  sleep 7
  shot "m1-after"; dump_ui "m1-after"
  typ "ls ../usr"; sleep 6
  shot "m1-ls"
  recstop l25v6-menu-color

  log "== clip MENU-FONT =="
  recstart l25v6-menu-font
  sleep 2
  $ADB shell input keyevent 82 >/dev/null 2>&1; sleep 3
  tap_any "style" || true; sleep 2
  tap_any "choose font|font" || true; sleep 4
  shot "m2-list"; dump_ui "m2-list"
  FP=$(pick "jetbrains"); [ -z "$FP" ] && FP=$(pick "fira"); [ -z "$FP" ] && FP=$(pick "hack")
  log "fontpick=$FP"
  if [ -n "$FP" ]; then set -- $FP; $ADB shell input tap "$1" "$2"; log "tapped font $FP"; fi
  sleep 8
  shot "m2-after"; dump_ui "m2-after"
  typ "echo l1IO0"; sleep 5
  shot "m2-glyphs"
  recstop l25v6-menu-font

  log "== clip MENU-RESTORE =="
  recstart l25v6-menu-restore
  sleep 2
  $ADB shell input keyevent 82 >/dev/null 2>&1; sleep 3
  tap_any "style" || true; sleep 2
  tap_any "choose color|color" || true; sleep 4
  shot "m3-list"; dump_ui "m3-list"
  DC=$(pick "default")
  log "defcolor=$DC"
  if [ -n "$DC" ]; then set -- $DC; $ADB shell input tap "$1" "$2"; fi
  sleep 6
  $ADB shell input keyevent 82 >/dev/null 2>&1; sleep 3
  tap_any "style" || true; sleep 2
  tap_any "choose font|font" || true; sleep 4
  shot "m3-flist"; dump_ui "m3-flist"
  DF=$(pick "default")
  log "deffont=$DF"
  if [ -n "$DF" ]; then set -- $DF; $ADB shell input tap "$1" "$2"; fi
  sleep 7
  shot "m3-after"; dump_ui "m3-after"
  recstop l25v6-menu-restore
fi

# ---------- file-based demo (only if the menu path failed) ----------
if [ -z "$ST" ]; then
log "== file path: scheme =="
$ADB push "$SCHEME" "$H/.termux/colors.properties" >> diag.txt 2>&1 || true
$ADB shell "chown $UID_T:$UID_T $H/.termux/colors.properties" >/dev/null 2>&1 || true
$ADB shell "ls -l $H/.termux" 2>&1 | tr -d '\r' >> diag.txt

recstart l25v3-file-color
sleep 2
typ "cat .termux/colors.properties"; sleep 6
shot "f1-cat"
typ "termux-reload-settings"; sleep 6
shot "f1-after"
typ "ls ../usr"; sleep 6
shot "f1-ls"
recstop l25v3-file-color

log "== file path: font =="
$ADB push "$FONT" "$H/.termux/font.ttf" >> diag.txt 2>&1 || true
$ADB shell "chown $UID_T:$UID_T $H/.termux/font.ttf" >/dev/null 2>&1 || true
recstart l25v3-file-font
sleep 2
typ "ls -l .termux"; sleep 5
shot "f2-ls"
typ "termux-reload-settings"; sleep 8
shot "f2-after"
typ "echo l1IO0"; sleep 5
shot "f2-glyphs"
recstop l25v3-file-font

log "== file path: restore =="
recstart l25v3-file-restore
sleep 2
typ "cp .termux/colors.properties colors.backup"; sleep 5
shot "f3-backup"
typ "rm .termux/colors.properties"; sleep 5
shot "f3-rm"
typ "rm .termux/font.ttf"; sleep 5
typ "termux-reload-settings"; sleep 6
shot "f3-after"
typ "ls -l .termux"; sleep 5
shot "f3-ls"
recstop l25v3-file-restore

{
 echo "== ls ~/.termux =="; $ADB shell "ls -l $H/.termux" 2>&1 | tr -d '\r'
 echo; echo "== colors.properties =="; $ADB shell "cat $H/.termux/colors.properties" 2>&1 | tr -d '\r'
 echo; echo "== packages =="; $ADB shell pm list packages | grep -iE 'termux|styling' 2>&1 | tr -d '\r'
} > ref/files.txt 2>&1 || true

for f in clips/*.mp4; do echo "$f $(ffprobe -v error -select_streams v:0 -show_entries stream=width,height -show_entries format=duration,size -of csv=p=0 "$f" 2>/dev/null)"; done > clips/summary.txt 2>&1 || true
fi
for f in clips/*.mp4; do echo "$f $(ffprobe -v error -select_streams v:0 -show_entries stream=width,height -show_entries format=duration,size -of csv=p=0 "$f" 2>/dev/null)"; done > clips/summary.txt 2>&1 || true
log "== done =="
exit 0
