set -x
mkdir -p clips shots ref
ent() { adb shell input keyevent 66 ; sleep ${1:-1} ; }
typ() { adb shell input text "$(printf '%s' "$1" | sed 's/ /%s/g')" ; sleep 0.5 ; }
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

act1() { sleep 1 ; typ "clear" ; ent 0.6 ; sleep 1 ; typ "pkg search nano" ; ent 0.3 ; sleep 16 ; shot 51-search ; ocr 51-search | tee -a diag.txt ; }
act2() { sleep 1 ; typ "clear" ; ent 0.6 ; sleep 1 ; typ "pkg show nano" ; ent 0.3 ; sleep 14 ; shot 52-show ; ocr 52-show | tee -a diag.txt ; }
act3() { sleep 1 ; typ "clear" ; ent 0.6 ; sleep 1 ; typ "pkg list-installed" ; ent 0.3 ; sleep 16 ; shot 53-list ; ocr 53-list | tee -a diag.txt ; }
act4() { sleep 1 ; typ "clear" ; ent 0.6 ; sleep 1 ; typ "pkg install figlet" ; ent 0.3 ; sleep 22 ; shot 54-installed ; ocr 54-installed | tee -a diag.txt ; }
act5() { sleep 1 ; typ "clear" ; ent 0.6 ; sleep 1 ; typ "pkg uninstall figlet" ; ent 0.3 ; sleep 5 ; typ "y" ; ent 0.3 ; sleep 12 ; shot 55-removed ; ocr 55-removed | tee -a diag.txt ; }
act6() { sleep 1 ; typ "clear" ; ent 0.6 ; sleep 1 ; typ "pkg search editor" ; ent 0.3 ; sleep 16 ; shot 56-search-editor ; ocr 56-search-editor | tee -a diag.txt ; }
act7() { sleep 1 ; typ "clear" ; ent 0.6 ; sleep 1 ; typ "pkg install figlet" ; ent 0.3 ; sleep 12 ; shot 57-already ; ocr 57-already | tee -a diag.txt ; }
act8() { sleep 1 ; typ "clear" ; ent 0.6 ; sleep 1 ; typ "pkg uninstall figlet" ; ent 0.3 ; sleep 10 ; shot 58-not-installed ; ocr 58-not-installed | tee -a diag.txt ; }
act9() { sleep 1 ; typ "clear" ; ent 0.6 ; sleep 1 ; typ "pkg install figlett" ; ent 0.3 ; sleep 12 ; shot 59-not-found ; ocr 59-not-found | tee -a diag.txt ; }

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
typ "clear" ; ent 0.8 ; sleep 1
typ "pkg update -y" ; ent 0.5 ; sleep 75 ; sleep 5
typ "clear" ; ent 0.8 ; sleep 1

rec clip1 30 act1
rec clip2 28 act2
rec clip3 30 act3
rec clip4 42 act4
rec clip5 30 act5
rec clip6 30 act6
typ "pkg install -y figlet" ; ent 0.5 ; sleep 25
rec clip7 24 act7
typ "pkg uninstall -y figlet" ; ent 0.5 ; sleep 15
rec clip8 24 act8
rec clip9 26 act9

for f in clips/*.mp4 ; do echo "$f $(ffprobe -v error -select_streams v:0 -show_entries format=duration -of csv=p=0 "$f")" | tee -a diag.txt ; done
exit 0
