#!/usr/bin/env bash
# L24 — real Termux run: storage permission, termux-setup-storage, paths, folders, 4 copy/move experiments
set -u
mkdir -p clips shots ref
: > diag.txt
log(){ echo "$*" >> diag.txt; }

ADB="adb"
log "== adb start =="
$ADB start-server >/dev/null 2>&1 || true
$ADB wait-for-device
$ADB root >/dev/null 2>&1 || true
sleep 6
$ADB wait-for-device
log "id=$($ADB shell id 2>&1 | tr -d '\r')"
for i in $(seq 1 60); do
  b="$($ADB shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')"
  [ "$b" = "1" ] && break
  sleep 3
done
log "boot_completed=$($ADB shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')"
$ADB shell settings put global window_animation_scale 0 >/dev/null 2>&1 || true
$ADB shell settings put global transition_animation_scale 0 >/dev/null 2>&1 || true
$ADB shell settings put global animator_duration_scale 0 >/dev/null 2>&1 || true
$ADB shell settings put system screen_off_timeout 1800000 >/dev/null 2>&1 || true
$ADB shell svc power stayon true >/dev/null 2>&1 || true

cat > /tmp/tap.py <<'PY'
import re,sys,xml.etree.ElementTree as ET
pat=sys.argv[1].strip().lower()
try:
    t=ET.parse('/tmp/ui.xml')
except Exception:
    print(''); raise SystemExit
best=None
for n in t.iter('node'):
    txt=((n.get('text') or '')+' '+(n.get('content-desc') or '')).strip()
    if not txt: continue
    low=txt.lower()
    if low==pat: score=0
    elif pat in low: score=1
    else: continue
    m=re.findall(r'-?\d+', n.get('bounds') or '')
    if len(m)!=4: continue
    x=(int(m[0])+int(m[2]))//2; y=(int(m[1])+int(m[3]))//2
    if best is None or score<best[0]: best=(score,x,y,txt)
print(f"{best[1]} {best[2]}" if best else '')
PY

tap_text(){
  local pat="$1"
  $ADB shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1 || true
  $ADB pull /sdcard/ui.xml /tmp/ui.xml >/dev/null 2>&1 || return 1
  local xy
  xy=$(python3 /tmp/tap.py "$pat")
  if [ -z "$xy" ]; then log "tap_miss=$pat"; return 1; fi
  log "tap=$pat at $xy"
  $ADB shell input tap $xy
  sleep 2
  return 0
}
shot(){ $ADB exec-out screencap -p > "shots/$1.png" 2>/dev/null || true; }
dump_ui(){ $ADB shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1 || true; $ADB pull /sdcard/ui.xml "/tmp/$1.xml" >/dev/null 2>&1 || true; python3 - "/tmp/$1.xml" > "ref/$1.txt" 2>/dev/null <<'PY' || true
import sys,xml.etree.ElementTree as ET
try: t=ET.parse(sys.argv[1])
except Exception: sys.exit()
for n in t.iter('node'):
    s=((n.get('text') or '')+' | '+(n.get('content-desc') or '')).strip(' |')
    if s: print(s)
PY
}
typ(){
  $ADB shell "input text '$1'" >/dev/null 2>&1
  sleep 0.9
  $ADB shell input keyevent 66
}
recstart(){ $ADB shell screenrecord --bit-rate 6000000 --time-limit 180 "/sdcard/$1.mp4" > "rec-$1.log" 2>&1 & RECPID=$!; sleep 3; }
recstop(){
  $ADB shell pkill -INT screenrecord >/dev/null 2>&1 || true
  sleep 4
  wait $RECPID 2>/dev/null || true
  $ADB pull "/sdcard/$1.mp4" "clips/$1.mp4" >> diag.txt 2>&1 || true
  $ADB shell rm -f "/sdcard/$1.mp4" >/dev/null 2>&1 || true
}

log "== install termux (no auto-grant) =="
$ADB install -r termux.apk >> diag.txt 2>&1 || true
$ADB shell pm list packages | grep -i termux >> diag.txt 2>&1 || true
H=/data/data/com.termux/files/home
UID_T=$($ADB shell stat -c %u /data/data/com.termux 2>/dev/null | tr -d '\r')
log "uid=$UID_T"
$ADB shell "mkdir -p $H/.termux" >/dev/null 2>&1 || true
$ADB shell "printf 'font-size = 26\n' > $H/.termux/termux.properties" >/dev/null 2>&1 || true
$ADB shell "chown -R $UID_T:$UID_T $H/.termux" >/dev/null 2>&1 || true

log "== real test files on the shared storage =="
ffmpeg -y -f lavfi -i color=c=0x14636b:s=720x540 -frames:v 1 /tmp/l24-photo.jpg >/dev/null 2>&1 || true
ffmpeg -y -f lavfi -i sine=frequency=440:duration=2 /tmp/l24-tone.mp3 >/dev/null 2>&1 || true
ffmpeg -y -f lavfi -i color=c=0x223344:s=640x360 -t 2 -pix_fmt yuv420p /tmp/l24-clip.mp4 >/dev/null 2>&1 || true
printf 'L24 - test file in Download\n' > /tmp/l24-download.txt
printf 'L24 - file with a space in its name\n' > "/tmp/my file.txt"
$ADB shell mkdir -p /sdcard/Download /sdcard/DCIM/Camera /sdcard/Pictures /sdcard/Movies /sdcard/Music >/dev/null 2>&1 || true
$ADB push /tmp/l24-download.txt /sdcard/Download/l24-download.txt >> diag.txt 2>&1 || true
$ADB push "/tmp/my file.txt" "/sdcard/Download/my file.txt" >> diag.txt 2>&1 || true
$ADB push /tmp/l24-photo.jpg /sdcard/DCIM/Camera/photo-l24.jpg >> diag.txt 2>&1 || true
$ADB push /tmp/l24-photo.jpg /sdcard/Pictures/picture-l24.jpg >> diag.txt 2>&1 || true
$ADB push /tmp/l24-clip.mp4 /sdcard/Movies/clip-l24.mp4 >> diag.txt 2>&1 || true
$ADB push /tmp/l24-tone.mp3 /sdcard/Music/tone-l24.mp3 >> diag.txt 2>&1 || true
$ADB shell "ls -l /sdcard/Download /sdcard/DCIM/Camera /sdcard/Pictures /sdcard/Movies /sdcard/Music" 2>&1 | tr -d '\r' > ref/sdcard-files.txt || true

# ---------------- clip 1: Android settings -> Termux app info -> permissions ----------------
log "== clip1 settings =="
recstart clip1
$ADB shell am start -a android.settings.APPLICATION_DETAILS_SETTINGS -d package:com.termux >/dev/null 2>&1 || true
sleep 5
shot "c1-appinfo"
dump_ui "c1-appinfo"
tap_text "Permissions"
sleep 3
shot "c1-perms"
dump_ui "c1-perms"
tap_text "Files and media" || tap_text "Storage"
sleep 3
shot "c1-filesmedia"
dump_ui "c1-filesmedia"
sleep 3
recstop clip1
$ADB shell input keyevent 4 >/dev/null 2>&1 || true
sleep 1
$ADB shell input keyevent 4 >/dev/null 2>&1 || true
sleep 1
$ADB shell input keyevent 4 >/dev/null 2>&1 || true
sleep 2

# ---------------- launch Termux and wait for the bootstrap ----------------
log "== launch termux =="
$ADB shell am start -n com.termux/com.termux.app.TermuxActivity >> diag.txt 2>&1 || \
  $ADB shell monkey -p com.termux -c android.intent.category.LAUNCHER 1 >> diag.txt 2>&1
sleep 14
$ADB shell settings put secure show_ime_with_hard_keyboard 0 >/dev/null 2>&1 || true
for ime in $($ADB shell ime list -s 2>/dev/null | tr -d '\r'); do $ADB shell ime disable "$ime" >> diag.txt 2>&1 || true; done
$ADB shell input tap 540 700
sleep 3
typ "echo ready"
sleep 12
shot "00-first-open"
$ADB shell "input keyevent 66" >/dev/null 2>&1 || true
sleep 2

# ---------------- clip 2: termux-setup-storage + permission dialog + ~/storage ----------------
log "== clip2 setup-storage =="
recstart clip2
sleep 2
typ "termux-setup-storage"
sleep 6
shot "c2-dialog"
dump_ui "c2-dialog"
tap_text "Allow" || tap_text "While using the app" || tap_text "ALLOW"
sleep 5
shot "c2-after-allow"
typ "ls ~/storage"
sleep 3
shot "c2-storage"
typ "ls -l ~/storage"
sleep 4
shot "c2-storage-l"
recstop clip2

# ---------------- clip 3: the paths ----------------
log "== clip3 paths =="
recstart clip3
sleep 2
typ "pwd"
sleep 3
shot "c3-pwd"
typ "ls /sdcard"
sleep 3
shot "c3-sdcard"
typ "ls ~/storage/shared"
sleep 3
shot "c3-shared"
recstop clip3

# ---------------- clip 4: the important folders ----------------
log "== clip4 folders =="
recstart clip4
sleep 2
typ "ls ~/storage/downloads"
sleep 3
shot "c4-downloads"
typ "ls ~/storage/dcim/Camera"
sleep 3
shot "c4-dcim"
typ "ls ~/storage/pictures"
sleep 3
shot "c4-pictures"
typ "ls ~/storage/movies"
sleep 3
shot "c4-movies"
typ "ls ~/storage/music"
sleep 3
shot "c4-music"
recstop clip4

# ---------------- clip 5: experiment 1, copy phone -> termux ----------------
log "== clip5 copy phone->termux =="
recstart clip5
sleep 2
typ "cp ~/storage/downloads/l24-download.txt ."
sleep 3
shot "c5-cp"
typ "ls"
sleep 3
shot "c5-ls-home"
typ "ls ~/storage/downloads"
sleep 3
shot "c5-ls-downloads"
recstop clip5

# ---------------- clip 6: experiment 2, move phone -> termux ----------------
log "== clip6 move phone->termux =="
recstart clip6
sleep 2
typ "echo L24 move test > ~/storage/downloads/l24-move.txt"
sleep 3
shot "c6-created"
typ "ls ~/storage/downloads"
sleep 3
shot "c6-before"
typ "mv ~/storage/downloads/l24-move.txt ."
sleep 3
shot "c6-mv"
typ "ls"
sleep 3
shot "c6-home"
typ "ls ~/storage/downloads"
sleep 3
shot "c6-after"
recstop clip6

# ---------------- clip 7: experiment 3, copy termux -> phone ----------------
log "== clip7 copy termux->phone =="
recstart clip7
sleep 2
typ "echo L24 home file > l24-home.txt"
sleep 2
typ "cp l24-home.txt ~/storage/downloads/"
sleep 3
shot "c7-cp"
typ "ls ~/storage/downloads"
sleep 3
shot "c7-downloads"
typ "ls"
sleep 3
shot "c7-home"
recstop clip7

# ---------------- clip 8: experiment 4, move termux -> phone ----------------
log "== clip8 move termux->phone =="
recstart clip8
sleep 2
typ "echo L24 second home file > l24-home2.txt"
sleep 2
typ "mv l24-home2.txt ~/storage/downloads/"
sleep 3
shot "c8-mv"
typ "ls ~/storage/downloads"
sleep 3
shot "c8-downloads"
typ "ls"
sleep 3
shot "c8-home"
recstop clip8

# ---------------- clip 9: a name with a space ----------------
log "== clip9 spaces =="
recstart clip9
sleep 2
typ "cp ~/storage/downloads/my file.txt ."
sleep 3
shot "c9-unquoted"
typ "cp \"~/storage/downloads/my file.txt\" ."
sleep 3
shot "c9-quoted"
typ "ls"
sleep 3
shot "c9-ls"
recstop clip9

# ---------------- reference text straight off the device ----------------
{
  echo "== ls -l ~/storage =="
  $ADB shell "ls -l $H/storage" 2>&1 | tr -d '\r'
  echo
  echo "== ls /sdcard =="
  $ADB shell "ls /sdcard" 2>&1 | tr -d '\r'
  echo
  echo "== ls ~/storage/shared =="
  $ADB shell "ls $H/storage/shared" 2>&1 | tr -d '\r'
  echo
  echo "== ls ~/storage/downloads =="
  $ADB shell "ls $H/storage/downloads" 2>&1 | tr -d '\r'
  echo
  echo "== ls ~ (home) =="
  $ADB shell "ls $H" 2>&1 | tr -d '\r'
  echo
  echo "== ls ~/storage/dcim/Camera =="
  $ADB shell "ls $H/storage/dcim/Camera" 2>&1 | tr -d '\r'
  echo
  echo "== readlink of each symlink =="
  for s in shared downloads dcim pictures movies music external-1; do
    printf '%s -> ' "$s"
    $ADB shell "readlink $H/storage/$s" 2>&1 | tr -d '\r'
  done
  echo
  echo "== df =="
  $ADB shell "df -h /storage/emulated/0 /data" 2>&1 | tr -d '\r'
} > ref/storage.txt 2>&1 || true

for f in clips/*.mp4; do
  echo "$f $(ffprobe -v error -select_streams v:0 -show_entries stream=width,height -show_entries format=duration,size -of csv=p=0 "$f" 2>/dev/null)"
done > clips/summary.txt 2>&1 || true
log "== done =="
