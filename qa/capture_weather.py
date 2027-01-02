"""Run the optional, offline Mobile-renderer capture on a CI X server."""
import os
from pathlib import Path
import signal
import subprocess
import time

OUT = Path("build/weather")
LOG = OUT / "capture.log"
DONE = "NAREK_QA_WEATHER_OK"


def validate():
    log = LOG.read_text(errors="replace")
    if DONE not in log.splitlines() or any(x in log for x in (
        "NAREK_QA_WEATHER_FAIL", "SCRIPT ERROR", "SHADER ERROR", "ERROR:"
    )):
        raise RuntimeError("Godot capture did not finish cleanly")
    for shot in ("dry", "rain", "winter", "fog", "japan"):
        if (OUT / f"{shot}.png").stat().st_size == 0:
            raise RuntimeError(f"Empty {shot} screenshot")
    for scene in ("rain", "winter"):
        for frame in range(1, 61):
            if (OUT / "frames" / f"{scene}-{frame:03}.jpg").stat().st_size == 0:
                raise RuntimeError(f"Empty {scene} frame {frame}")


def main():
    # The two simulation ticks per captured frame are owned by weather_view.
    # A second clock override here can break foliage on software Vulkan.
    with LOG.open("w") as out:
        proc = subprocess.Popen([
            "xvfb-run", "-a", "-s", "-screen 0 1920x1080x24", "godot",
            "--audio-driver", "Dummy", "--display-driver", "x11",
            "--rendering-driver", "vulkan", "--rendering-method", "mobile",
            "--resolution", "1600x900", "--path", "project",
            "--script", "../qa/weather_capture.gd",
        ], start_new_session=True, stdout=out, stderr=subprocess.STDOUT)
        deadline = time.monotonic() + 270
        try:
            while proc.poll() is None:
                if time.monotonic() >= deadline:
                    raise RuntimeError("Incomplete capture after 270 seconds")
                if DONE in LOG.read_text(errors="replace").splitlines():
                    validate()
                    try:
                        proc.wait(timeout=15)
                    except subprocess.TimeoutExpired:
                        # Only the completed, isolated screenshot worker can
                        # stall in X11/Vulkan teardown. Never retry a test or
                        # accept missing frames, script errors or a bad exit.
                        print("::warning::Software Vulkan did not exit after export. "
                              "Stopping the isolated capture worker.")
                    break
                time.sleep(1)
            if proc.poll() not in (None, 0):
                raise RuntimeError(f"Godot exited with {proc.returncode}")
        finally:
            if proc.poll() is None:
                os.killpg(proc.pid, signal.SIGTERM)
                try:
                    proc.wait(timeout=8)
                except subprocess.TimeoutExpired:
                    os.killpg(proc.pid, signal.SIGKILL)
                    proc.wait()
    validate()


if __name__ == "__main__":
    main()
