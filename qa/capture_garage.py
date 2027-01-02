"""Capture deterministic before/after real game frames on software Vulkan."""
from pathlib import Path
import os
import signal
import struct
import subprocess
import sys
import time

OUT = Path("build/garage-frames")
EXPECTED = {"front-wide": (2048,921), "rear-wide": (2048,921),
            "zoom-wide": (2048,921), "small": (960,540)}

def validate():
    text = (OUT/"capture.log").read_text(errors="replace")
    if "GARAGE_REALISM_OK" not in text.splitlines() or any(x in text for x in
            ("SCRIPT ERROR", "SHADER ERROR", "GARAGE_REALISM_FAIL", "ERROR:")):
        raise RuntimeError("Workshop capture failed")
    images = set()
    for name, size in EXPECTED.items():
        data = (OUT/(name+".png")).read_bytes()
        if not data.startswith(b"\x89PNG\r\n\x1a\n") or struct.unpack(">II",data[16:24])!=size:
            raise RuntimeError("Invalid captured frame: "+name)
        if data in images:
            raise RuntimeError("Identical frames at distinct camera angles")
        images.add(data)

def main():
    OUT.mkdir(parents=True,exist_ok=True)
    args = ["xvfb-run","-a","-s","-screen 0 2304x1296x24","godot",
            "--audio-driver","Dummy","--display-driver","x11",
            "--rendering-driver","vulkan","--rendering-method","mobile",
            "--resolution","2048x921","--path","project","--script","../qa/garage_realism_view.gd"]
    if "--baseline" in sys.argv: args += ["--","--baseline"]
    with (OUT/"capture.log").open("w") as out:
        proc = subprocess.Popen(args,start_new_session=True,stdout=out,stderr=subprocess.STDOUT)
        deadline = time.monotonic()+240
        try:
            while proc.poll() is None:
                if time.monotonic()>deadline:
                    raise RuntimeError("Workshop capture timed out")
                if "GARAGE_REALISM_OK" in (OUT/"capture.log").read_text(errors="replace").splitlines():
                    validate()
                    try: proc.wait(timeout=12)
                    except subprocess.TimeoutExpired: pass
                    break
                time.sleep(1)
            if proc.poll() not in (None,0):
                raise RuntimeError(f"Godot capture failed with {proc.returncode}")
        finally:
            if proc.poll() is None:
                os.killpg(proc.pid,signal.SIGTERM)
                try: proc.wait(timeout=8)
                except subprocess.TimeoutExpired:
                    os.killpg(proc.pid,signal.SIGKILL)
                    proc.wait()
            print((OUT/"capture.log").read_text(errors="replace"))
    validate()

if __name__ == "__main__":
    main()
