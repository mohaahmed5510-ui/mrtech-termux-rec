set -x
mkdir -p clips shots ref
ent() { adb shell input keyevent 66 ; sleep ${1:-1} ; }
sp() { adb shell input keyevent 62 ; sleep 0.15 ; }
typew() { w="$1" ; i=0 ; n=${#w} ; while [ $i -lt $n ] ; do c=$(printf '%s' "$w" | cut -c$((i+1))) ; if [ "$c" = " " ] ; then sp ; else adb shell input text "$c" ; sleep 0.05 ; fi ; i=$((i+1)) ; done ; }
shot() { adb exec-out screencap -p > shots/$1.png 2>/dev/null ; }
ocr() { tesseract shots/$1.png stdout 2>/dev/null | tr -d '\r' ; }

rec() {
 name=$1 ; limit=$2 ; action=$3
 ( sleep 2 ; $action ) &
 TYPER=$!
 adb shell screenrecord --bit-rate 16000000 --time-limit $limit /sdcard/$name.mp4 2>clips/$name.err || true
 wait $TYPER || true
 adb pull /sdcard/$name.mp4 clips/$name.mp4 2>>diag.txt || true
 if [ -s clips/$name.mp4 ] ; then echo "OK_MP4_$name $(stat -c%s clips/$name.mp4)" | tee -a diag.txt ; else echo "NO_MP4_$name" | tee -a diag.txt ; fi
}

# 1 search nano : clear, type, enter, wait for results
act1() { sleep 1 ; typew "clear" ; ent 0.6 ; sleep 1 ; typew "pkg search nano" ; ent 0.4 ; sleep 14 ; shot 31-search ; ocr 31-search | tee -a diag.txt ; }
act2() { sleep 1 ; typew "clear" ; ent 0.6 ; sleep 1 ; typew "pkg show nano" ; ent 0.4 ; sleep 12 ; shot 32-show ; ocr 32-show | tee -a diag.txt ; }
act3() { sleep 1 ; typew "clear" ; ent 0.6 ; sleep 1 ; typew "pkg list-installed" ; ent 0.4 ; sleep 12 ; shot 33-list ; ocr 33-list | tee -a diag.txt ; }
act4() { sleep 1 ; typew "clear" ; ent 0.6 ; sleep 1 ; typew "pkg install figlet" ; ent 0.4 ; sleep 6 ; shot 34-prompt ; typew "y" ; ent 0.4 ; sleep 18 ; shot 35-installed ; ocr 35-installed | tee -a diag.txt ; }
act5() { sleep 1 ; typew "clear" ; ent 0.6 ; sleep 1 ; typew "pkg uninstall figlet" ; ent 0.4 ; sleep 6 ; shot 36-prompt ; typew "y" ; ent 0.4 ; sleep 10 ; shot 37-removed ; ocr 37-removed | tee -a diag.txt ; }
act6() { sleep 1 ; typew "clear" ; ent 0.6 ; sleep 1 ; typew "pkg search editor" ; ent 0.4 ; sleep 14 ; shot 38-search-editor ; ocr 38-search-editor | tee -a diag.txt ; }
act7() { sleep 1 ; typew "clear" ; ent 0.6 ; sleep 1 ; typew "pkg install figlet" ; ent 0.4 ; sleep 12 ; shot 39-already ; ocr 39-already | tee -a diag.txt ; }
act8() { sleep 1 ; typew "clear" ; ent 0.6 ; sleep 1 ; typew "pkg uninstall figlet" ; ent 0.4 ; sleep 10 ; shot 40-not-installed ; ocr 40-not-installed | tee -a diag.txt ; }
act9() { sleep 1 ; typew "clear" ; ent 0.6 ; sleep 1 ; typew "pkg install figlett" ; ent 0.4 ; sleep 12 ; shot 41-not-found ; ocr 41-not-found | tee -a diag.txt ; }

adb root ; sleep 5
adb shell wm size 1080x1920
adb shell wm density 480
for a in window_animation_scale transition_animation_scale animator_duration_scale ; do adb shell settings put global $a 0 ; done
adb shell settings put secure show_ime_with_hard_keyboard 0
adb shell settings put global policy_control immersive.full=*
adb shell setprop persist.sys.timezone Africa/Cairo
adb install -r termux.apk
adb shell dumpsys package com.termux | grep -E "versionName" | tee diag.txt

adb shell am force-stop com.termux
adb shell monkey -p com.termux -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
sleep 45
if adb shell dumpsys input_method | grep -q "mInputShown=true" ; then adb shell input keyevent 4 ; sleep 2 ; fi
typew "clear" ; ent 0.8 ; sleep 1
typew "pkg update -y" ; ent 0.5 ; sleep 70 ; typew "y" ; ent 0.5 ; sleep 20
typew "clear" ; ent 0.8 ; sleep 1

rec clip1 34 act1
rec clip2 30 act2
rec clip3 30 act3
rec clip4 46 act4
typew "pkg uninstall -y figlet" ; ent 0.5 ; sleep 10
rec clip5 26 act5
rec clip6 34 act6
typew "pkg install -y figlet" ; ent 0.5 ; sleep 18
rec clip7 30 act7
typew "pkg uninstall -y figlet" ; ent 0.5 ; sleep 10
rec clip8 26 act8
rec clip9 30 act9

for f in clips/*.mp4 ; do echo "$f $(ffprobe -v error -select_streams v:0 -show_entries format=duration -of csv=p=0 "$f")" | tee -a diag.txt ; done
exit 0
