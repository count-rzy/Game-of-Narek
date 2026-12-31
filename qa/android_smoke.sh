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
emulator -avd narek -no-window -no-boot-anim -no-snapshot -noaudio -gpu swiftshader -memory 3072 -cores 2 > build/emulator.log 2>&1 &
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
adb shell wm size 720x1280
adb install -r build/Game-of-Narek.apk
pkg=com.countrzy.gameofnarek
activity=$(adb shell cmd package resolve-activity --brief "$pkg" | tail -1 | tr -d '\r')
adb shell am start -W -n "$activity"
timeout 90 bash -c 'until adb logcat -d | grep -F "NAREK_READY"; do sleep 2; done'
sleep 4
adb exec-out screencap -p > build/android-start.png
adb shell input swipe 1180 605 1180 605 4800
sleep 1
adb exec-out screencap -p > build/android-drive.png
adb shell input swipe 1052 634 1052 634 4200
adb exec-out screencap -p > build/android-brake.png
adb shell pidof "$pkg"
adb logcat -d | grep -iE 'godot|countrzy|AndroidRuntime|NAREK_' > build/android.log
grep -F NAREK_MOVING build/android.log
grep -F NAREK_BRAKING build/android.log
if grep -E 'SCRIPT ERROR|FATAL EXCEPTION|Parse Error' build/android.log; then exit 1; fi
