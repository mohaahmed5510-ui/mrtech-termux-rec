set -x
mkdir -p clips shots ref
ent() { adb shell input keyevent 66 ; sleep ${1:-1} ; }
sp() { adb shell input keyevent 62 ; sleep 0.4 ; }
typew() { w="$1" ; i=0 ; n=${#w} ; while [ $i -lt $n ] ; do c=$(printf '%s' "$w" | cut -c$((i+1))) ; if [ "$c" = " " ] ; then sp ; else adb shell input text "$c" ; sleep 0.22 ; fi ; i=$((i+1)) ; done ; }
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

# clip1: pkg upgrade الحقيقي — القايمة، سؤال التأكيد، أي أسئلة dpkg، التنزيل والتركيب
act1() {
 sleep 1 ; typew "clear" ; ent 0.6 ; sleep 1
 typew "pkg upgrade" ; sleep 0.8 ; ent 0.4
 sleep 12 ; shot clip1-list
 typew "y" ; ent 0.5
 # اضغط Enter كل 5 ثواني: يقبل الافتراضي في أسئلة dpkg ويخلي الشاشة صاحية
 for i in $(seq 1 50) ; do ent 4.6 ; done
 sleep 2 ; shot clip1-end
}
# clip2: تشغيل تاني للتأكيد إن كل حاجة محدثة
act2() { sleep 1 ; typew "clear" ; ent 0.6 ; sleep 1 ; typew "pkg upgrade" ; sleep 0.8 ; ent 0.4 ; for i in $(seq 1 13) ; do ent 4.6 ; done ; shot clip2-end ; }
# clip3: خطأ اتصال حقيقي (طيران) ثم رجوع الشبكة والتأكد
act3() {
 sleep 1 ; typew "clear" ; ent 0.6 ; sleep 1
 typew "pkg update" ; sleep 0.8 ; ent 0.4 ; sleep 18 ; shot clip3-err
 adb shell cmd connectivity airplane-mode disable 2>/dev/null || { adb shell svc wifi enable ; adb shell svc data enable ; } ; sleep 8
 typew "clear" ; ent 0.6 ; sleep 1
 typew "pkg update" ; sleep 0.8 ; ent 0.4 ; sleep 15 ; shot clip3-ok
}

adb root ; sleep 5
adb shell wm size 1080x1920
adb shell wm density 640
for a in window_animation_scale transition_animation_scale animator_duration_scale ; do adb shell settings put global $a 0 ; done
adb shell settings put secure show_ime_with_hard_keyboard 0
adb shell settings put global policy_control immersive.full=*
adb shell settings put system screen_off_timeout 2147483647
adb shell svc power stayon true ; adb shell input keyevent 224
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

# تسخين: تحديث القوايم بس (من غير ترقية) عشان تفضل حزم قابلة للترقية
typew "pkg update -y" ; ent 0.5 ; sleep 35 ; typew "y" ; ent 0.5 ; sleep 10
adb shell "apt list --upgradable 2>/dev/null | wc -l" > ref/upgradable-count.txt 2>&1 || true
adb shell "apt list --upgradable 2>/dev/null" > ref/upgradable.txt 2>&1 || true
cat ref/upgradable-count.txt | tee -a diag.txt
shot 01-after-warmup
typew "clear" ; ent 0.6 ; sleep 1

rec clip1 175 act1
rec clip2 70 act2

adb shell cmd connectivity airplane-mode enable 2>/dev/null || { adb shell svc wifi disable ; adb shell svc data disable ; } ; sleep 6
rec clip3 50 act3
adb shell cmd connectivity airplane-mode disable 2>/dev/null || { adb shell svc wifi enable ; adb shell svc data enable ; } ; sleep 4

adb shell "ping -c 2 8.8.8.8" > ref/ping.txt 2>&1 || true
typew "clear" ; ent 0.6 ; sleep 1
typew "pkg update -y" ; ent 0.5 ; sleep 25
shot 99-final-ok

for f in clips/*.mp4 ; do echo "$f $(ffprobe -v error -select_streams v:0 -show_entries stream=width,height -show_entries format=duration -of csv=p=0 "$f" | tr '\n' ' ')" | tee -a diag.txt ; done
ls -l clips shots >> diag.txt
exit 0
