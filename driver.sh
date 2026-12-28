#!/usr/bin/env bash
# L23 — real Termux run: pkg install git curl wget nano + version checks + one curl example
set -u
mkdir -p clips shots ref
: > diag.txt
log(){ echo "$*" >> diag.txt; }

ADB="adb"
log "== adb start =="
$ADB start-server >/dev/null 2>&1 || true
$ADB wait-for-device
$ADB root >/dev/null 2>&1 || true
sleep 3
$ADB wait-for-device
for i in $(seq 1 60); do
  b="$($ADB shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')"
  [ "$b" = "1" ] && break
  sleep 3
done
log "boot_completed=$($ADB shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')"
$ADB shell settings put global window_animation_scale 0 >/dev/null 2>&1 || true
$ADB shell settings put global transition_animation_scale 0 >/dev/null 2>&1 || true
$ADB shell settings put global animator_duration_scale 0 >/dev/null 2>&1 || true
$ADB shell settings put secure show_ime_with_hard_keyboard 0 >/dev/null 2>&1 || true

log "== install apk =="
$ADB install -r -g termux.apk >> diag.txt 2>&1 || $ADB install -r termux.apk >> diag.txt 2>&1
$ADB shell pm list packages | grep -i termux >> diag.txt 2>&1 || true

log "== launch =="
$ADB shell am start -n com.termux/com.termux.app.TermuxActivity >> diag.txt 2>&1 || \
  $ADB shell monkey -p com.termux -c android.intent.category.LAUNCHER 1 >> diag.txt 2>&1
sleep 10
$ADB shell input tap 540 1200
sleep 2

typ(){ # $1 = text to type (no newline), then press Enter
  t=$(printf '%s' "$1" | sed 's/ /%s/g')
  $ADB shell input text "$t"
  sleep 0.6
  $ADB shell input keyevent 66
}
shot(){ $ADB exec-out screencap -p > "shots/$1.png" 2>/dev/null || true; }
recstart(){ $ADB shell screenrecord --size 1080x1920 --bit-rate 8000000 --time-limit 200 "/sdcard/$1.mp4" & RECPID=$!; sleep 2; }
recstop(){ # $1 = name
  $ADB shell pkill -INT screenrecord >/dev/null 2>&1 || true
  sleep 4
  wait $RECPID 2>/dev/null || true
  $ADB pull "/sdcard/$1.mp4" "clips/$1.mp4" >> diag.txt 2>&1 || true
  $ADB shell rm -f "/sdcard/$1.mp4" >/dev/null 2>&1 || true
}

# --- clip 1: the install command, the list, the confirmation, download+install ---
recstart clip1
sleep 2
typ "pkg install git curl wget nano"
sleep 8
shot "c1-list"
sleep 4
typ "y"
sleep 12
shot "c1-progress"
# wait until the packages really exist on disk, then a moment for the prompt to come back
INSTALLED=0
for i in $(seq 1 60); do
  sleep 5
  if $ADB shell "ls /data/data/com.termux/files/usr/bin/nano /data/data/com.termux/files/usr/bin/git /data/data/com.termux/files/usr/bin/curl /data/data/com.termux/files/usr/bin/wget" >/dev/null 2>&1; then
    INSTALLED=1; log "installed_after=$((i*5))s"; break
  fi
  $ADB exec-out screencap -p > shots/c1-poll.png 2>/dev/null || true
done
log "installed=$INSTALLED"
sleep 6
shot "c1-done"
recstop clip1

# --- clip 2: version checks ---
recstart clip2
sleep 2
typ "git --version"
sleep 3
typ "curl --version"
sleep 3
typ "wget --version"
sleep 3
typ "nano --version"
sleep 4
shot "c2-versions"
recstop clip2

# --- clip 3: one real curl example ---
recstart clip3
sleep 2
typ "curl -I https://termux.dev"
sleep 8
shot "c3-curl"
recstop clip3

# --- reference text (what the terminal actually printed, via a second run of the same commands) ---
{
  echo "== installed binaries =="
  $ADB shell "ls -l /data/data/com.termux/files/usr/bin/git /data/data/com.termux/files/usr/bin/curl /data/data/com.termux/files/usr/bin/wget /data/data/com.termux/files/usr/bin/nano" 2>&1 | tr -d '\r'
  echo "== dpkg status =="
  $ADB shell "grep -A1 -E '^Package: (git|curl|wget|nano)$' /data/data/com.termux/files/usr/var/lib/dpkg/status | grep -E '^(Package|Version)'" 2>&1 | tr -d '\r'
} > ref/installed.txt 2>&1 || true

for f in clips/*.mp4; do
  echo "$f $($ADB version | head -1)"
  ffprobe -v error -show_entries stream=width,height,codec_name -show_entries format=duration,size -of csv=p=0 "$f" 2>/dev/null || true
done > clips/summary.txt 2>&1 || true
log "== done =="
