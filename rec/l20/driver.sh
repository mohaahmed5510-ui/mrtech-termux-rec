set -x
mkdir -p clips shots ref
ent() { adb shell input keyevent 66 ; sleep ${1:-1} ; }
sp() { adb shell input keyevent 62 ; sleep 0.4 ; }
typew() { w="$1" ; i=0 ; n=${#w} ; while [ $i -lt $n ] ; do c=$(printf '%s' "$w" | cut -c$((i+1))) ; if [ "$c" = " " ] ; then sp ; else adb shell input text "$c" ; sleep 0.22 ; fi ; i=$((i+1)) ; done ; }
down() { adb shell input keyevent 20 ; sleep 0.9 ; }
scr() { adb exec-out screencap -p > /tmp/scr.png 2>/dev/null ; }
shot() { scr ; cp /tmp/scr.png shots/$1.png ; }
ocr() { tesseract /tmp/scr.png stdout 2>/dev/null | tr -d '\r' ; }

rec() {
  name=$1 ; limit=$2 ; action=$3
  ( sleep 2 ; $action ) &
  TYPER=$!
  adb shell screenrecord --bit-rate 12000000 --time-limit $limit /sdcard/$name.mp4 2>clips/$name.err || true
  wait $TYPER || true
  adb shell "ls -l /sdcard/$name.mp4" 2>&1 | tee -a diag.txt
  adb pull /sdcard/$name.mp4 clips/$name.mp4 2>>diag.txt || true
  if [ -s clips/$name.mp4 ] ; then echo "OK_MP4_$name $(stat -c%s clips/$name.mp4)" | tee -a diag.txt ; else echo "NO_MP4_$name" | tee -a diag.txt ; fi
}

act1() { sleep 1 ; typew "clear" ; ent 0.6 ; sleep 1 ; typew "pkg update" ; sleep 0.8 ; ent 0.4 ; sleep 17 ; }
act2() {
  sleep 1 ; typew "clear" ; ent 0.6 ; sleep 1
  typew "termux-change-repo" ; sleep 0.8 ; ent 0.4
  sleep 5 ; shot clip2-a
  T="$(ocr)" ; echo "OCR_A: $T" | tee -a diag.txt
  case "$T" in
    *"single mirror"*|*"Single mirror"*|*"mirror group or a single"*)
      echo "MODE_MENU_PRESENT" | tee -a diag.txt
      ent 0.4 ; sleep 4 ; shot clip2-b
      down ; down ; down ; sp ; sleep 0.6 ; shot clip2-c ;;
    *)
      echo "NO_MODE_MENU" | tee -a diag.txt
      down ; down ; down ; sp ; sleep 0.6 ; shot clip2-b ;;
  esac
  ent 0.4 ; sleep 26 ; shot clip2-end
}
act3() { sleep 1 ; typew "clear" ; ent 0.6 ; sleep 1 ; typew "pkg update" ; sleep 0.8 ; ent 0.4 ; sleep 15 ; }
act4() { sleep 1 ; typew "clear" ; ent 0.6 ; sleep 1 ; typew "pkg install x11-repo" ; sleep 0.8 ; ent 0.4 ; sleep 30 ; }

adb root ; sleep 5
adb shell wm size 1080x1920
adb shell wm density 640
for a in window_animation_scale transition_animation_scale animator_duration_scale ; do adb shell settings put global $a 0 ; done
adb shell settings put secure show_ime_with_hard_keyboard 0
adb shell settings put global policy_control immersive.full=*
adb shell setprop persist.sys.timezone Africa/Cairo
adb install -r termux.apk
adb shell pm list packages | grep termux
adb shell dumpsys package com.termux | grep -E "versionName|versionCode" | tee diag.txt

adb shell am force-stop com.termux
adb shell monkey -p com.termux -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
sleep 45
shot 00-first-open
if adb shell dumpsys input_method | grep -q "mInputShown=true" ; then adb shell input keyevent 4 ; sleep 2 ; fi
typew "clear" ; ent 0.6 ; sleep 1

typew "pkg update -y" ; ent 0.5 ; sleep 45 ; typew "y" ; ent 0.5 ; sleep 15
shot 01-after-warmup
typew "clear" ; ent 0.6 ; sleep 1

rec clip1 26 act1
rec clip2 48 act2
echo "CHOSEN: $(adb shell readlink -f /data/data/com.termux/files/usr/etc/termux/chosen_mirrors | tr -d '\r')" | tee -a diag.txt
rec clip3 24 act3
rec clip4 40 act4

adb shell "cat /data/data/com.termux/files/usr/bin/termux-change-repo" > ref/termux-change-repo.txt 2>&1 || true
adb shell "cat /data/data/com.termux/files/usr/etc/apt/sources.list" > ref/sources.list.txt 2>&1 || true
adb shell "ls -l /data/data/com.termux/files/usr/etc/termux/" > ref/etc-termux.txt 2>&1 || true
adb shell "ls /data/data/com.termux/files/usr/etc/termux/mirrors/" > ref/mirror-groups.txt 2>&1 || true
adb shell "ls /data/data/com.termux/files/usr/etc/termux/mirrors/europe/" > ref/europe-mirrors.txt 2>&1 || true
adb shell "readlink -f /data/data/com.termux/files/usr/etc/termux/chosen_mirrors" > ref/chosen.txt 2>&1 || true
adb shell "cat /data/data/com.termux/files/usr/etc/apt/sources.list.d/x11.list" > ref/x11.list.txt 2>&1 || true
for f in clips/*.mp4 ; do echo "$f $(ffprobe -v error -select_streams v:0 -show_entries stream=width,height -show_entries format=duration -of csv=p=0 "$f" | tr '\n' ' ')" | tee -a diag.txt ; done
ls -l clips shots >> diag.txt
exit 0
