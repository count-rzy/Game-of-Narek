#!/usr/bin/env bash
# Run only on the disposable Actions runner. The Android emulator does not benchmark a phone.
set -euo pipefail
export PATH="$ANDROID_HOME/emulator:$ANDROID_HOME/platform-tools:$ANDROID_HOME/cmdline-tools/latest/bin:$PATH"
export ANDROID_USER_HOME="$HOME/.android"
export ANDROID_EMULATOR_HOME="$ANDROID_USER_HOME"
export ANDROID_AVD_HOME="$ANDROID_USER_HOME/avd"
mkdir -p "$ANDROID_AVD_HOME"
image="system-images;android-35;default;x86_64"
sdkmanager --install 'emulator' "$image" > build/sdk.log
avdmanager create avd -n narek -p "$ANDROID_AVD_HOME/narek.avd" -k "$image" -d pixel_5 --force <<< no
test -s "$ANDROID_AVD_HOME/narek.avd/config.ini"
if [[ ! -s "$ANDROID_AVD_HOME/narek.ini" ]]; then
  printf 'avd.ini.encoding=UTF-8\npath=%s\ntarget=android-35\n' "$ANDROID_AVD_HOME/narek.avd" > "$ANDROID_AVD_HOME/narek.ini"
fi
emulator -list-avds | grep -Fx narek
sudo setfacl -m "u:$(id -un):rw" /dev/kvm
emulator -avd narek -no-window -no-boot-anim -no-snapshot -noaudio -gpu lavapipe -memory 3072 -cores 2 > build/emulator.log 2>&1 &
emulator_pid=$!
function cleanup() {
  tail -20 build/emulator.log
  timeout 8 adb logcat -d | grep -iE 'godot|countrzy|AndroidRuntime|NAREK_' > build/android.log || true
  tail -80 build/android.log
  kill "$emulator_pid" || true
}
trap cleanup EXIT
for attempt in {1..40}; do
  kill -0 "$emulator_pid" || exit 1
  if timeout 3 adb wait-for-device; then break; fi
done
timeout 160 bash -c 'until adb shell getprop sys.boot_completed | grep -q 1; do sleep 2; done'
adb shell input keyevent 82
adb shell wm dismiss-keyguard
# Suppress Android's first-run immersive tutorial, which intercepts the pedals.
adb shell settings put secure immersive_mode_confirmations confirmed
adb shell wm density 200
adb shell wm size 540x960
adb install -r build/Game-of-Narek.apk
pkg=com.countrzy.gameofnarek
activity=$(adb shell cmd package resolve-activity --brief "$pkg" | tail -1 | tr -d '\r')
adb shell am start -W -n "$activity"
timeout 150 bash -c 'until adb logcat -d -s godot:V | grep -F "NAREK_RENDERED"; do sleep 2; done'
sleep 3
adb exec-out screencap -p > build/android-start.png
adb shell input swipe 880 455 880 455 8500 &
gas_pid=$!
sleep 6
adb exec-out screencap -p > build/android-drive.png
wait "$gas_pid"
adb shell input swipe 212 474 212 474 560
adb exec-out screencap -p > build/android-steer.png
adb shell input swipe 789 474 789 474 6200 &
brake_pid=$!
sleep 3
adb exec-out screencap -p > build/android-brake.png
wait "$brake_pid"
adb shell pidof "$pkg"
adb shell input tap 855 42
timeout 40 bash -c 'until adb logcat -d -s godot:V | grep -F "NAREK_SUMMARY"; do sleep 1; done'
sleep 2
adb exec-out screencap -p > build/android-summary.png
saved=$(adb logcat -d -s godot:V | awk '/NAREK_SUMMARY / {print $(NF-1), $NF}' | tail -1)
test "${saved%% *}" -gt 0
adb shell am force-stop "$pkg"
adb shell am start -W -n "$activity"
timeout 150 bash -c 'until [[ $(adb logcat -d -s godot:V | grep -c NAREK_RENDERED) -ge 2 ]]; do sleep 2; done'
restored=$(adb logcat -d -s godot:V | awk '/NAREK_PROFILE / {print $(NF-1), $NF}' | tail -1)
test "$saved" = "$restored"
sleep 6
adb exec-out screencap -p > build/android-reopened.png
adb logcat -d | grep -iE 'godot|countrzy|AndroidRuntime|NAREK_' > build/android.log
grep -F NAREK_MOVING build/android.log
grep -F NAREK_STEERING build/android.log
grep -F NAREK_BRAKING build/android.log
if grep -E 'SCRIPT ERROR|FATAL EXCEPTION|Parse Error' build/android.log; then exit 1; fi
