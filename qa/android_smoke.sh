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
pkg=com.countrzy.gameofnarek
function wait_for_log() {
  timeout "${2:-55}" bash -c 'until adb logcat -d -s godot:V | grep -F "$1"; do sleep 2; done' _ "$1"
}
function read_state() {
  adb logcat -d -s godot:V | awk -v name="$1" 'index($0,name) {print $(NF-1), $NF}' | tail -1
}
# On slow software Vulkan runners the Android launcher itself can ANR and
# cover our already-rendered game. Dismiss only a positively identified
# Quickstep/launcher popup, never an ANR belonging to the game.
function wait_game_focus() {
  local focus
  for attempt in {1..15}; do
    focus=$(timeout 8 adb shell dumpsys window | grep -m1 'mCurrentFocus=' || true)
    if [[ "$focus" == *"$pkg"* && "$focus" != *"Not Responding"* && "$focus" != *"Application Error"* ]]; then
      return 0
    fi
    if [[ "$focus" == *"Not Responding"* && ( "$focus" == *"launcher3"* || "$focus" == *"Quickstep"* ) ]]; then
      echo "Disposing unrelated Android launcher ANR: $focus"
      adb shell am force-stop com.android.launcher3
      sleep 2
      continue
    fi
    if [[ "$focus" == *"Not Responding"* || "$focus" == *"Application Error"* ]]; then
      echo "Unexpected Android ANR/error: $focus" >&2
      return 1
    fi
    sleep 2
  done
  echo "Game did not receive input focus: $focus" >&2
  return 1
}
if [[ -n "${PREVIOUS_APK:-}" ]]; then
  adb install "$PREVIOUS_APK"
  activity=$(adb shell cmd package resolve-activity --brief "$pkg" | tail -1 | tr -d '\r')
  adb shell am start -W -n "$activity"
  wait_for_log NAREK_RENDERED 150
  sleep 3
  if [[ "${PREVIOUS_GARAGE:-0}" == 1 ]]; then
    wait_game_focus
    adb shell input tap 521 492
    wait_for_log "NAREK_ROAD_VISIBLE orange" 150
    sleep 2
  fi
  adb shell input swipe 880 455 880 455 16000
  adb shell input swipe 789 474 789 474 5100
  adb shell input tap 855 42
  wait_for_log NAREK_SUMMARY
  legacy=$(read_state NAREK_SUMMARY)
  test "${legacy%% *}" -gt 0
  echo "Legacy profile: $legacy"
  adb shell am force-stop "$pkg"
  adb logcat -c
fi
adb install -r build/Game-of-Narek.apk
activity=$(adb shell cmd package resolve-activity --brief "$pkg" | tail -1 | tr -d '\r')
adb shell am start -W -n "$activity"
wait_for_log NAREK_RENDERED 150
wait_game_focus
if [[ -n "${PREVIOUS_APK:-}" ]]; then
  test "$(read_state NAREK_PROFILE)" = "$legacy"
  echo "UPGRADE_OK $legacy"
fi
sleep 3
wait_game_focus
adb exec-out screencap -p > build/android-garage.png
adb shell input tap 521 492
wait_for_log "NAREK_ROAD_VISIBLE orange" 150
sleep 2
adb exec-out screencap -p > build/android-start.png
# Software Vulkan advances the game more slowly than wall-clock time.
# Keep the real input held long enough to earn the same >=3 coins assertion;
# do not alter economy, seed a profile, or bypass the purchase path.
adb shell input swipe 880 455 880 455 16000 &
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
saved=$(read_state NAREK_SUMMARY)
test "${saved%% *}" -ge 3
adb shell input tap 204 453
wait_for_log "NAREK_GARAGE ${saved%% *} orange"
sleep 2
adb shell input tap 784 50
sleep 2
adb shell input tap 784 229
sleep 2
adb exec-out screencap -p > build/android-preview.png
adb shell input tap 784 485
wait_for_log 'NAREK_SHOP buy paint blue'
sleep 2
adb shell input tap 784 485
wait_for_log 'NAREK_SHOP install paint blue'
sleep 2
adb exec-out screencap -p > build/android-installed.png
expected=$(( ${saved%% *} - 3 ))
adb shell am force-stop "$pkg"
adb shell am start -W -n "$activity"
timeout 150 bash -c 'until [[ $(adb logcat -d -s godot:V | grep -c NAREK_RENDERED) -ge 2 ]]; do sleep 2; done'
restored=$(read_state NAREK_PROFILE)
test "$expected ${saved##* }" = "$restored"
wait_for_log "NAREK_GARAGE $expected blue"
wait_game_focus
sleep 6
adb exec-out screencap -p > build/android-reopened.png
# Open the two new roads on the same restored profile. Wait for actual
# frames of each selected road before capturing it, including on slow GPUs.
adb shell input tap 316 104
sleep 2
adb shell input tap 521 492
wait_for_log "NAREK_ROUTE_VISIBLE 1 blue" 150
sleep 2
adb exec-out screencap -p > build/android-painted.png
adb shell input tap 855 42
wait_for_log "NAREK_SUMMARY $expected "
sleep 3
adb shell input tap 204 453
timeout 90 bash -c 'until [[ $(adb logcat -d -s godot:V | grep -c "NAREK_GARAGE .* blue") -ge 2 ]]; do sleep 2; done'
sleep 3
adb shell input tap 514 104
sleep 2
adb shell input tap 521 492
wait_for_log "NAREK_ROUTE_VISIBLE 2 blue" 150
adb exec-out screencap -p > build/android-japan.png
echo "ANDROID_ROUTES_OK"
# The actual game's input, rendering and persistence passed above.
# A separate QA-only APK starts the same scene at a deterministic collision;
# unlike a long uncontrolled drive it does not depend on emulator FPS or pacing.
adb shell am force-stop "$pkg"
qa_pkg=com.countrzy.gameofnarek.qa
adb install build/Game-of-Narek-qa.apk
qa_activity=$(adb shell cmd package resolve-activity --brief "$qa_pkg" | tail -1 | tr -d '\r')
adb shell am start -W -n "$qa_activity"
wait_for_log NAREK_QA_CRASH_IMPACT 150
adb exec-out screencap -p > build/android-crash-impact.png
wait_for_log NAREK_QA_CRASH_SLIDE 90
adb exec-out screencap -p > build/android-crash-slide.png
wait_for_log NAREK_QA_CRASH_RESULT 90
adb exec-out screencap -p > build/android-crash-result.png
wait_for_log NAREK_QA_CRASH_OK 90
echo "ANDROID_CRASH_OK"
# A/B captures use identical game camera, garage lighting and the user's
# equipped finish; the QA-only script switches the released kit mesh/material
# to the new one, not the production save. Capture each held rendered pose.
for pose in BEFORE_REAR BEFORE_QUARTER BEFORE_SIDE AFTER_REAR AFTER_QUARTER AFTER_SIDE AFTER_FRONT BEFORE_ROAD AFTER_ROAD STREET STOCK COIL; do
  wait_for_log "NAREK_QA_AERO_${pose}" 150
  wait_game_focus
  adb exec-out screencap -p > "build/android-aero-${pose,,}.png"
done
wait_for_log NAREK_QA_AERO_OK 90
echo "ANDROID_AERO_OK"
adb logcat -d | grep -iE 'godot|countrzy|AndroidRuntime|NAREK_' > build/android.log
if adb logcat -d -b events | grep -E "am_anr.*com\.countrzy\.gameofnarek"; then exit 1; fi
grep -F NAREK_MOVING build/android.log
grep -F NAREK_STEERING build/android.log
grep -F NAREK_BRAKING build/android.log
if grep -E 'SCRIPT ERROR|SHADER ERROR|FATAL EXCEPTION|Parse Error|NAREK_QA_CRASH_FAIL|NAREK_QA_AERO_FAIL' build/android.log; then exit 1; fi
