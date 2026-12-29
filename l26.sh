#!/usr/bin/env bash
# L26 — .zshrc + Oh My Zsh, real Termux on emulator. PNG screenshots per step.
set -u
exec > >(tee -a l26.log) 2>&1
mkdir -p caps
: > diag.txt
log(){ echo "$*" >> diag.txt; }
ADB=adb
t(){ $ADB shell input text "$1"; }
k(){ $ADB shell input keyevent "$1"; }
c(){ $ADB exec-out screencap -p > "caps/$1.png" 2>/dev/null || true; log "cap $1 $(stat -c%s caps/$1.png 2>/dev/null)"; }
ctrlo(){ $ADB shell input tap 155 1136; sleep 1; $ADB shell input keyevent 43; sleep 3; }
ctrlx(){ $ADB shell input tap 155 1136; sleep 1; $ADB shell input keyevent 52; sleep 4; }
tq(){ local s="$1"; local e="${s//\'/\'\\\'\'}"; $ADB shell "input text '$e'"; }
ctrlc(){ $ADB shell input tap 155 1136; sleep 1; $ADB shell input keyevent 40; sleep 3; }
ctrlw(){ $ADB shell input tap 155 1136; sleep 1; $ADB shell input keyevent 51; sleep 2; }
ctrlk(){ $ADB shell input tap 155 1136; sleep 1; $ADB shell input keyevent 39; sleep 2; }

set -x
adb install -r termux.apk
adb push setup-termux.sh /data/local/tmp/s.sh && adb shell sh /data/local/tmp/s.sh || true
adb shell wm size 720x1280
adb shell wm density 360
adb shell settings put global window_animation_scale 0
adb shell settings put global transition_animation_scale 0
adb shell settings put global animator_duration_scale 0
adb shell monkey -p com.termux -c android.intent.category.LAUNCHER 1
sleep 25
k 66; sleep 4
t clear; k 66; sleep 3
c 00_start
t "ls%s-a"; sleep 2; c 01_ls_typed; k 66; sleep 3; c 02_ls
t clear; k 66; sleep 3
tq 'echo "deb https://packages.termux.dev/apt/termux-main stable main" > $PREFIX/etc/apt/sources.list'; k 66; sleep 3
t "pkg%supdate%s-y"; k 66; sleep 100; c 03_update
tq "pkg install -y -o Dpkg::Options::=--force-confnew git openssl"; k 66; sleep 140
t clear; k 66; sleep 3
t "pkg%sinstall%szsh%snano%s-y"; k 66; sleep 120; c 04_install
t clear; k 66; sleep 3
t zsh; k 66; sleep 7; c 05_zsh
t "zsh%s--version"; k 66; sleep 3; c 06_zshver
t "git%s--version"; k 66; sleep 4; c 07_gitver
t clear; k 66; sleep 2
t "ls%s-a"; k 66; sleep 3; c 08_lsa
t "nano%s~/.zshrc"; k 66; sleep 6; c 09_nano_empty
tq "alias%sll='ls%s-lh'"; k 66; sleep 2
tq "alias%s..='cd%s..'"; k 66; sleep 2
tq "alias%sgs='git%sstatus'"; k 66; sleep 2
tq "alias%shome='cd%s~'"; k 66; sleep 2
tq "alias%scls='clear'"; k 66; sleep 3
c 10_nano_typed
ctrlo; c 11_nano_save
k 66; sleep 3; c 11b_nano_confirm
ctrlx; c 12_nano_exit
t "echo%sNANO_OK"; k 66; sleep 3; c 12b_check
t clear; k 66; sleep 2
t "cat%s~/.zshrc"; k 66; sleep 3; c 13_cat
t "cp%s~/.zshrc%s~/.zshrc.bak"; k 66; sleep 3; c 14_backup
t "source%s~/.zshrc"; k 66; sleep 3
t ll; k 66; sleep 4; c 15_ll
t "mkdir%sdemo"; k 66; sleep 2
t "cd%sdemo"; k 66; sleep 3
t ..; k 66; sleep 3; c 16_dotdot
t home; k 66; sleep 4; c 17_home
t "nano%s~/.zshrc"; k 66; sleep 6
tq "PS1='%F{green}%~%f%s%F{cyan}%n%f%s%F{red}>%f%s'"; k 66; sleep 3; c 18_ps1_typed
ctrlo; k 66; sleep 3; ctrlx
t "source%s~/.zshrc"; k 66; sleep 4; c 19_ps1_new
t "nano%s~/.zshrc"; k 66; sleep 6
tq "PS1='%F{magenta}%1~%f%s%F{blue}>%f%s'"; k 66; sleep 3
ctrlo; k 66; sleep 3; ctrlx
t "source%s~/.zshrc"; k 66; sleep 4; c 20_ps1_new2
t "nano%s~/.zshrc"; k 66; sleep 6
tq "alias%sbrk='echo%shi"; k 66; sleep 3
ctrlo; k 66; sleep 3; ctrlx
t "source%s~/.zshrc"; k 66; sleep 5; c 21_error
t "nano%s~/.zshrc"; k 66; sleep 6
ctrlc
ctrlo; k 66; sleep 3; ctrlx
t "source%s~/.zshrc"; k 66; sleep 4; c 22_fixed
t clear; k 66; sleep 2
tq 'sh%s-c%s"$(curl%s-fsSL%shttps://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)"'; k 66
sleep 55; c 23_omz_prompt
k 66; sleep 45; c 24_omz_done
k 66; sleep 6; c 24b_shell
t clear; k 66; sleep 3
t "ls%s-a"; k 66; sleep 3; c 25_lsa2
t "head%s-20%s~/.zshrc"; k 66; sleep 3; c 26_zshrc_omz
t "nano%s~/.zshrc"; k 66; sleep 7
ctrlw; tq 'ZSH_THEME="robbyrussell"'; k 66; sleep 2; c 26b_search_theme
ctrlk; sleep 1
tq 'ZSH_THEME="cloud"'; k 66; sleep 2
ctrlo; k 66; sleep 3; ctrlx
t "grep%sZSH_THEME%s~/.zshrc"; k 66; sleep 3; c 27a_theme_set
t "source%s~/.zshrc"; k 66; sleep 5; c 27_theme
t "nano%s~/.zshrc"; k 66; sleep 7
ctrlw; tq "plugins=(git)"; k 66; sleep 2; c 28b_search_plugins
ctrlk; sleep 1
tq "plugins=(git%sz)"; k 66; sleep 2
ctrlo; k 66; sleep 3; ctrlx
t "grep%splugins=%s~/.zshrc"; k 66; sleep 3; c 28a_plugins_set
t "source%s~/.zshrc"; k 66; sleep 5; c 28_plugins
t "mkdir%s-p%s~/projects/app"; k 66; sleep 3
t "cd%s~/projects/app"; k 66; sleep 3
t "git%sinit"; k 66; sleep 4
t gst; k 66; sleep 4; c 29_gst
t "cd%s~"; k 66; sleep 3
t "z%sapp"; k 66; sleep 5; c 30_z_plugin
log "done $(ls caps | wc -l) caps"
echo DONE
