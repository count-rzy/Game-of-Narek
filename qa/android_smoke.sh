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
  timeout 8 adb logcat -d -b crash > build/android-crash.log || true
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
  timeout "${2:-55}" bash -c 'until adb logcat -d -s godot:V | grep -F "$1"; do sleep "$2"; done' _ "$1" "${3:-2}"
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
# On a freshly booted emulator Android can recreate the activity while
# applying package and display updates. Let them settle before opening the
# game. A renderer failure on any launch still fails the smoke test.
function install_and_settle() {
  adb install --no-incremental --no-streaming "$@"
  sleep 6
}
if [[ -n "${PREVIOUS_APK:-}" ]]; then
  install_and_settle "$PREVIOUS_APK"
  activity=$(adb shell cmd package resolve-activity --brief "$pkg" | tail -1 | tr -d '\r')
  adb shell am start -W -n "$activity"
  wait_for_log NAREK_RENDERED 150
  sleep 3
  if [[ "${PREVIOUS_GARAGE:-0}" == 1 ]]; then
    wait_game_focus
    if [[ "${PREVIOUS_MOTORWORKS:-0}" == 1 ]]; then
      adb shell input tap 875 500
      sleep 2
      adb shell input tap 150 140
      sleep 2
      adb shell input tap 150 490
    else
      adb shell input tap 521 492
    fi
    wait_for_log "NAREK_ROAD_VISIBLE orange" 150
    sleep 2
  fi
  adb shell input swipe 880 455 880 455 16000
  adb shell input swipe 789 474 789 474 5100
  adb shell input tap 855 42
  wait_for_log NAREK_SUMMARY
  legacy=$(read_state NAREK_SUMMARY)
  test "${legacy%% *}" -gt 0
  echo "Legacy profile: $legacy" | tee build/upgrade.log
  sleep 2
  adb exec-out screencap -p > build/android-legacy-summary.png
  adb logcat -d -s godot:V > build/legacy-game.log
  adb shell am force-stop "$pkg"
  adb logcat -c
fi
install_and_settle -r build/Game-of-Narek.apk
activity=$(adb shell cmd package resolve-activity --brief "$pkg" | tail -1 | tr -d '\r')
adb shell am start -W -n "$activity"
wait_for_log NAREK_RENDERED 150
wait_game_focus
if [[ -n "${PREVIOUS_APK:-}" ]]; then
  test "$(read_state NAREK_PROFILE)" = "$legacy"
  echo "UPGRADE_OK $legacy" | tee -a build/upgrade.log
fi
sleep 3
wait_game_focus
adb exec-out screencap -p > build/android-garage.png
# Compact left menu opens a route picker; starting a road requires confirmation.
function choose_route() {
  adb shell input tap 875 500
  sleep 2
  adb shell input tap 150 "$1"
  sleep 2
  adb shell input tap 150 490
}
function choose_paint() {
  adb shell input tap 150 176 # Style
  sleep 2
  adb shell input tap 150 140 # Paint
  sleep 2
  adb shell input tap 150 "$1" # Item
  sleep 2
}
choose_route 140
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
# On the wheels preview, steer from the newly visible upper-right area.
# At 960x540 the old right hit area stopped before x=223.
if [[ -n "${PREVIEW_1_APK:-}" ]]; then
  adb shell input swipe 246 429 246 429 560
else
  adb shell input swipe 212 474 212 474 560
fi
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
choose_paint 176
adb exec-out screencap -p > build/android-preview.png
adb shell input tap 150 503
wait_for_log 'NAREK_SHOP buy paint blue'
sleep 2
adb shell input tap 150 503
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
choose_route 176
wait_for_log "NAREK_ROUTE_VISIBLE 1 blue" 150
sleep 2
adb exec-out screencap -p > build/android-painted.png
adb shell input tap 855 42
wait_for_log "NAREK_SUMMARY $expected "
sleep 3
adb shell input tap 204 453
timeout 90 bash -c 'until [[ $(adb logcat -d -s godot:V | grep -c "NAREK_GARAGE .* blue") -ge 2 ]]; do sleep 2; done'
sleep 3
choose_route 212
wait_for_log "NAREK_ROUTE_VISIBLE 2 blue" 150
adb exec-out screencap -p > build/android-japan.png
echo "ANDROID_ROUTES_OK"
# Use the distributed APK's pause menu to cycle low -> full -> off -> low.
wait_game_focus
adb shell input tap 910 42
sleep 2
for quality in 2 0 1; do
  adb shell input tap 845 40
  wait_for_log "NAREK_WEATHER_QUALITY $quality"
  sleep 1
  adb exec-out screencap -p > "build/android-quality-$quality.png"
done
echo "ANDROID_WEATHER_QUALITY_OK"
# Preserve the input evidence before the longer visual checks can rotate logcat.
adb logcat -d | grep -iE 'godot|countrzy|AndroidRuntime|NAREK_' > build/game.log
grep -F NAREK_MOVING build/game.log
grep -F NAREK_STEERING build/game.log
grep -F NAREK_BRAKING build/game.log
# The actual game's input, rendering and persistence passed above.
# A separate QA-only APK starts the same scene at a deterministic collision;
# unlike a long uncontrolled drive it does not depend on emulator FPS or pacing.
adb shell am force-stop "$pkg"
qa_pkg=com.countrzy.gameofnarek.qa
install_and_settle build/Game-of-Narek-qa.apk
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

# The same isolated QA package now drives the real game through repeatable
# weather states. Require screenshots even when the emulator lacks an encoder.
function weather_frame() {
  wait_for_log "NAREK_QA_WEATHER_${1^^}" 120
  adb exec-out screencap -p > "build/android-weather-$1.png"
  test -s "build/android-weather-$1.png"
}
function record_weather() {
  local remote="/sdcard/narek-$1.mp4" clip="build/android-weather-$1"
  if timeout 20 adb shell screenrecord --time-limit 10 --size 960x540 --bit-rate 4000000 "$remote" &&
     timeout 15 adb pull "$remote" "$clip.part" &&
     grep -aq moov "$clip.part" && grep -aq mdat "$clip.part"; then
    mv "$clip.part" "$clip.mp4"
  else
    echo "::warning::Android screen recording unavailable for $1"
  fi
}
weather_frame dry
weather_frame rain
wait_for_log NAREK_QA_WEATHER_RAIN_VIDEO 120 0.5
record_weather rain &
rain_pid=$!
weather_frame winter
wait_for_log NAREK_QA_WEATHER_WINTER_VIDEO 120 0.5
record_weather winter &
winter_pid=$!
wait_for_log NAREK_QA_WEATHER_OK 120
wait "$rain_pid"
wait "$winter_pid"
echo "ANDROID_WEATHER_OK"
adb logcat -d | grep -iE 'godot|countrzy|AndroidRuntime|NAREK_' > build/android.log
if adb logcat -d -b events | grep -E "am_anr.*com\.countrzy\.gameofnarek"; then exit 1; fi
adb logcat -d -b crash > build/android-crash.log
if grep -E '>>> com\.countrzy\.gameofnarek(\.qa)? <<<|Process: com\.countrzy\.gameofnarek' build/android-crash.log; then exit 1; fi
if grep -E 'SCRIPT ERROR|SHADER ERROR|FATAL EXCEPTION|Parse Error|NAREK_QA_CRASH_FAIL|NAREK_QA_WEATHER_FAIL' build/{game,android}.log; then exit 1; fi

# The direct 0.8.1 upgrade and the entire smoke run above are independent
# of this equal-versionCode check. Do not uninstall or clear the saved game.
function reopen_upgrade() {
  local apk="$1" color="$2"
  adb shell am force-stop "$pkg"
  adb logcat -b main -c
  install_and_settle -r "$apk"
  adb shell am start -W -n "$activity"
  wait_for_log NAREK_RENDERED 150
  wait_game_focus
  test "$(read_state NAREK_PROFILE)" = "$restored"
  wait_for_log "NAREK_GARAGE $expected $color"
  sleep 3
}
if [[ -n "${PREVIEW_1_APK:-}" ]]; then
  # Keep the crash/weather log before clearing main for each fresh launch.
  cp build/android.log build/android-qa.log
  adb shell am force-stop "$qa_pkg"
  reopen_upgrade "$PREVIEW_1_APK" blue
  # Write a fresh save with the published preview via its real style tab.
  adb shell input tap 784 50
  sleep 2
  adb shell input tap 784 184
  sleep 2
  adb shell input tap 784 485
  wait_for_log "NAREK_SHOP install paint orange $expected"
  adb logcat -d -s godot:V > build/preview-1-game.log
  reopen_upgrade build/Game-of-Narek.apk orange
  # The purchased blue paint must still be owned (no new charge).
  choose_paint 176
  adb shell input tap 150 503
  wait_for_log "NAREK_SHOP install paint blue $expected"
  adb exec-out screencap -p > build/android-preview-upgrade.png
  adb logcat -d -s godot:V > build/preview-upgrade.log
  if adb logcat -d -b events | grep -E "am_anr.*com\.countrzy\.gameofnarek"; then exit 1; fi
adb logcat -d -b crash > build/android-crash.log
if grep -E '>>> com\.countrzy\.gameofnarek(\.qa)? <<<|Process: com\.countrzy\.gameofnarek' build/android-crash.log; then exit 1; fi
  if grep -E 'SCRIPT ERROR|SHADER ERROR|FATAL EXCEPTION|Parse Error' build/{preview-1-game,preview-upgrade}.log; then exit 1; fi
  echo "PREVIEW_1_UPGRADE_OK $restored orange -> owned blue" | tee -a build/upgrade.log
fi
