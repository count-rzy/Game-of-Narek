"""Capture the real game under Xvfb. Never accept a partial frame set."""
from pathlib import Path
import os
import signal
import struct
import subprocess
import time

OUT = Path("build/wheel-frames")
LOG = OUT / "capture.log"
DONE = "WHEEL_CAPTURE_OK"
PAIRS = ("steel-factory", "bronze-grip", "silver-slick")


def validate():
    log = LOG.read_text(errors="replace")
    if DONE not in log.splitlines() or any(marker in log for marker in
            ("SCRIPT ERROR", "SHADER ERROR", "WHEEL_CAPTURE_FAIL", "ERROR:")):
        raise RuntimeError("Wheel inspection failed")
    names = ["hud-960x540", "hud-2048x921"]
    for pair in PAIRS:
        names += [f"garage-{pair}-rear", f"garage-{pair}-front", f"track-{pair}"]
    images = set()
    for name in names:
        data = (OUT / f"{name}.png").read_bytes()
        size = (960, 540) if name == "hud-960x540" else (2048, 921)
        if not data.startswith(b"\x89PNG\r\n\x1a\n") or struct.unpack(">II", data[16:24]) != size:
            raise RuntimeError(f"Missing or invalid PNG dimensions: {name}")
        if data in images:
            raise RuntimeError(f"Duplicate screenshot: {name}")
        images.add(data)


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    with LOG.open("w") as out:
        proc = subprocess.Popen([
            "xvfb-run", "-a", "-s", "-screen 0 2304x1296x24", "godot",
            "--audio-driver", "Dummy", "--display-driver", "x11",
            "--rendering-driver", "vulkan", "--rendering-method", "mobile",
            "--resolution", "2048x921", "--path", "project",
            "--script", "../qa/wheel_view.gd",
        ], start_new_session=True, stdout=out, stderr=subprocess.STDOUT)
        deadline = time.monotonic() + 330
        try:
            while proc.poll() is None:
                if time.monotonic() > deadline:
                    raise RuntimeError("Wheel capture timed out")
                if DONE in LOG.read_text(errors="replace").splitlines():
                    validate()
                    try:
                        proc.wait(timeout=15)
                    except subprocess.TimeoutExpired:
                        # Software Vulkan can hang during X11 teardown. Stop
                        # only this worker, after verifying all screenshots.
                        print("::warning::Stopping completed X11 capture during shutdown")
                    break
                time.sleep(1)
            if proc.poll() not in (None, 0):
                raise RuntimeError(f"Godot capture failed with {proc.returncode}")
        finally:
            if proc.poll() is None:
                os.killpg(proc.pid, signal.SIGTERM)
                try:
                    proc.wait(timeout=8)
                except subprocess.TimeoutExpired:
                    os.killpg(proc.pid, signal.SIGKILL)
                    proc.wait()
            print(LOG.read_text(errors="replace"))
    validate()


if __name__ == "__main__":
    main()
