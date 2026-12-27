set -x
mkdir -p clips shots ref
ent() { adb shell input keyevent 66 ; sleep ${1:-1} ; }
sp() { adb shell input keyevent 62 ; sleep 0.4 ; }
typew() { w="$1" ; i=0 ; n=${#w} ; while [ $i -lt $n ] ; do c=$(printf '%s' "$w" | cut -c$((i+1))) ; if [ "$c" = " " ] ; then sp ; else adb shell input text "$c" ; sleep 0.20 ; fi ; i=$((i+1)) ; done ; }
shot() { adb exec-out screencap -p > shots/$1.png 2>/dev/null ; }
ocr() { tesseract shots/$1.png stdout 2>/dev/null | tr -d '\r' ; }
refdump() { adb shell "run-as com.termux /data/data/com.termux/files/usr/bin/bash -lc '$1'" > ref/$2.txt 2>&1 || true ; }

rec() {
 name=$1 ; limit=$2 ; action=$3
 ( sleep 2 ; $action ) &
 TYPER=$!
 adb shell screenrecord --bit-rate 16000000 --time-limit $limit /sdcard/$name.mp4 2>clips/$name.err || true
 wait $TYPER || true
 adb shell "ls -l /sdcard/$name.mp4" 2>&1 | tee -a diag.txt
 adb pull /sdcard/$name.mp4 clips/$name.mp4 2>>diag.txt || true
 if [ -s clips/$name.mp4 ] ; then echo "OK_MP4_$name $(stat -c%s clips/$name.mp4)" | tee -a diag.txt ; else echo "NO_MP4_$name" | tee -a diag.txt ; fi
}

act1() { sleep 1 ; typew "clear" ; ent 0.8 ; sleep 1 ; typew "pkg search nano" ; sleep 1.4 ; ent 0.4 ; sleep 9 ; shot 11-search ; ocr 11-search | tee -a diag.txt ; }
act2() { sleep 1 ; typew "clear" ; ent 0.8 ; sleep 1 ; typew "pkg show nano" ; sleep 1.4 ; ent 0.4 ; sleep 8 ; shot 12-show ; ocr 12-show | tee -a diag.txt ; }
act3() { sleep 1 ; typew "clear" ; ent 0.8 ; sleep 1 ; typew "pkg list-installed" ; sleep 1.4 ; ent 0.4 ; sleep 9 ; shot 13-list ; ocr 13-list | tee -a diag.txt ; }
act4() { sleep 1 ; typew "clear" ; ent 0.8 ; sleep 1 ; typew "pkg install figlet" ; sleep 1.4 ; ent 0.4 ; sleep 5 ; shot 14-install-prompt ; typew "y" ; ent 0.4 ; sleep 14 ; shot 15-installed ; ocr 15-installed | tee -a diag.txt ; }
act5() { sleep 1 ; typew "clear" ; ent 0.8 ; sleep 1 ; typew "pkg uninstall figlet" ; sleep 1.4 ; ent 0.4 ; sleep 5 ; shot 16-remove-prompt ; typew "y" ; ent 0.4 ; sleep 7 ; shot 17-removed ; ocr 17-removed | tee -a diag.txt ; }

adb root ; sleep 5
adb shell wm size 1080x1920
adb shell wm density 480
for a in window_animation_scale transition_animation_scale animator_duration_scale ; do adb shell settings put global $a 0 ; done
adb shell settings put secure show_ime_with_hard_keyboard 0
adb shell settings put global policy_control immersive.full=*
adb shell setprop persist.sys.timezone Africa/Cairo
adb install -r termux.apk
adb shell dumpsys package com.termux | grep -E "versionName|versionCode" | tee diag.txt

adb shell am force-stop com.termux
adb shell monkey -p com.termux -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
sleep 45
shot 00-first-open
if adb shell dumpsys input_method | grep -q "mInputShown=true" ; then adb shell input keyevent 4 ; sleep 2 ; fi
typew "clear" ; ent 0.8 ; sleep 1
typew "pkg update -y" ; ent 0.5 ; sleep 70 ; typew "y" ; ent 0.5 ; sleep 20
shot 01-after-warmup
typew "clear" ; ent 0.8 ; sleep 1
adb shell "run-as com.termux /data/data/com.termux/files/usr/bin/bash -lc 'which figlet || echo FIGLET_ABSENT'" > ref/figlet-absent.txt 2>&1 || true
cat ref/figlet-absent.txt | tee -a diag.txt

rec clip1 20 act1
rec clip2 18 act2
rec clip3 20 act3
rec clip4 32 act4
rec clip5 22 act5

refdump "pkg search nano" search
refdump "pkg show nano" show
refdump "pkg list-installed" list-installed
refdump "figlet -v" figlet-after-removal
refdump "pkg show figlet" show-figlet

for f in clips/*.mp4 ; do echo "$f $(ffprobe -v error -select_streams v:0 -show_entries stream=width,height -show_entries format=duration -of csv=p=0 "$f" | tr '\n' ' ')" | tee -a diag.txt ; done
ls -l clips shots ref >> diag.txt
exit 0
