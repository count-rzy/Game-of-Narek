"""Capture deterministic workshop props frames on software Vulkan."""
from pathlib import Path
import os
import signal
import struct
import subprocess
import sys
import time

OUT = Path("build/garage-props")
EXPECTED = {name:(2048,921) for name in ("home-wide","rear-wide","front-wide","floor-detail","jack-detail","tool-detail","rack-detail","lift-detail")}
EXPECTED["home-mobile"]=(960,540)

def validate():
    text = (OUT/"capture.log").read_text(errors="replace")
    if "GARAGE_PROPS_OK" not in text.splitlines() or any(x in text for x in
            ("SCRIPT ERROR", "SHADER ERROR", "GARAGE_PROPS_FAIL", "ERROR:")):
        raise RuntimeError("Workshop capture failed")
    if "Vulkan" not in text or "Forward Mobile" not in text:
        raise RuntimeError("Wrong renderer for workshop comparison")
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
            "--resolution","2048x921","--path","project","--script","../qa/garage_props_view.gd"]
    args += ["--"] + [flag for flag in ("--baseline","--motion") if flag in sys.argv]
    with (OUT/"capture.log").open("w") as out:
        proc = subprocess.Popen(args,start_new_session=True,stdout=out,stderr=subprocess.STDOUT)
        deadline = time.monotonic()+600
        try:
            while proc.poll() is None:
                if time.monotonic()>deadline:
                    raise RuntimeError("Workshop capture timed out")
                if "GARAGE_PROPS_OK" in (OUT/"capture.log").read_text(errors="replace").splitlines():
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
