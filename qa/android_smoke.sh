#!/usr/bin/env bash
# Run only on the disposable Actions runner. The Android emulator does not benchmark a phone.
set -euo pipefail
export PATH="$ANDROID_HOME/emulator:$ANDROID_HOME/platform-tools:$ANDROID_HOME/cmdline-tools/latest/bin:$PATH"
image="system-images;android-35;default;x86_64"
sdkmanager --install 'emulator' "$image" > build/sdk.log
echo no | avdmanager create avd -n narek -k "$image" -d pixel_5 --force
sudo setfacl -m "u:$(id -un):rw" /dev/kvm
emulator -avd narek -no-window -no-boot-anim -no-snapshot -noaudio -gpu swiftshader_indirect -memory 3072 -cores 2 > build/emulator.log 2>&1 &
emulator_pid=$!
function cleanup() {
  timeout 8 adb logcat -d -s godot:V AndroidRuntime:E > build/android.log || true
  tail -80 build/android.log
  kill "$emulator_pid" || true
}
trap cleanup EXIT
timeout 150 adb wait-for-device
timeout 160 bash -c 'until adb shell getprop sys.boot_completed | grep -q 1; do sleep 2; done'
adb shell input keyevent 82
adb shell wm size 720x1280
adb install -r build/Game-of-Narek.apk
pkg=com.countrzy.gameofnarek
activity=$(adb shell cmd package resolve-activity --brief "$pkg" | tail -1 | tr -d '\r')
adb shell am start -W -n "$activity"
timeout 100 bash -c 'until adb logcat -d -s godot:V | grep -F "NAREK_READY"; do sleep 2; done'
sleep 4
adb exec-out screencap -p > build/android-start.png
adb shell input swipe 1180 605 1180 605 3800
sleep 1
adb exec-out screencap -p > build/android-drive.png
adb shell input swipe 1052 634 1052 634 4200
adb exec-out screencap -p > build/android-brake.png
adb shell pidof "$pkg"
adb logcat -d -s godot:V AndroidRuntime:E > build/android.log
grep -F NAREK_MOVING build/android.log
grep -F NAREK_BRAKING build/android.log
if grep -E 'SCRIPT ERROR|FATAL EXCEPTION|Parse Error' build/android.log; then exit 1; fi
