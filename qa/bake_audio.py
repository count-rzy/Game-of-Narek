"""Generate original, deterministic sound effects; no samples/music are used.
Requires numpy + scipy (asset generation only). Run from repo root.
"""
from pathlib import Path
import wave
import numpy as np
from scipy.signal import butter, sosfilt

RATE = 24000
OUT = Path(__file__).resolve().parents[1] / "project/audio"
OUT.mkdir(exist_ok=True)
rng = np.random.default_rng(261231)

def time(seconds):
    return np.arange(round(seconds * RATE)) / RATE

def noise(t, low, high, wrap=False):
    n = rng.standard_normal(len(t))
    if wrap:
        f = np.fft.rfftfreq(len(t), 1 / RATE)
        shape = (f / max(low, 1)) ** 2 / (1 + (f / max(low, 1)) ** 2)
        shape *= 1 / np.sqrt(1 + (f / high) ** 6)
        shape[0] = 0
        n = np.fft.irfft(np.fft.rfft(n) * shape, len(t))
    else:
        n = sosfilt(butter(2, [low, high], fs=RATE, btype="bandpass", output="sos"), n)
    return n / max(1e-6, np.std(n))

def save(name, y, peak=.75, loop=False):
    if not loop:
        fade = min(len(y)//2, round(.012*RATE))
        y[:fade] *= np.linspace(0,1,fade)
        y[-fade:] *= np.linspace(1,0,fade)
    y = y / max(1e-6, np.max(np.abs(y))) * peak
    with wave.open(str(OUT / (name+".wav")), "wb") as f:
        f.setnchannels(1); f.setsampwidth(2); f.setframerate(RATE)
        f.writeframes((y*32767).astype("<i2").tobytes())

# Engine loops are prepared from the two CC0 recordings separately.
t=time(1.5)
## Road and ignition are prepared from CC0 recordings separately.
save("wind", .7*noise(t,135,1250,True)+.17*noise(t,1500,4700,True),loop=True)
g=.55*noise(t,110,1750,True)+.48*noise(t,1400,5000,True)
g*=.64+.36*np.sin(2*np.pi*28*t)**2
save("gravel", np.tanh(g*.8),loop=True)
save("skid", (.64*noise(t,440,1600,True)+.17*noise(t,1500,2800,True))*(.85+.15*np.sin(2*np.pi*12*t)),loop=True)
save("garage",noise(t,80,480,True),loop=True)

t=time(.15)
save("shift",(.57*noise(t,300,4800)+.35*np.sin(2*np.pi*160*t))*np.exp(-t*27),.6)
t=time(.68)
save("impact",(.88*np.sin(2*np.pi*(85*t-32*t*t))*np.exp(-t*13)+.78*noise(t,55,570)*np.exp(-t*9)+.35*noise(t,900,5200)*np.exp(-t*14)+.18*np.sin(2*np.pi*640*t)*np.exp(-t*18)),.86)
t=time(.25)
save("pass", noise(t,300,3200)*np.sin(np.pi*t/t[-1])**2,.65)
t=time(.09)
save("click",(.45*np.sin(2*np.pi*590*t)+.3*noise(t,500,3800))*np.exp(-t*54),.6)
t=time(.22)
save("confirm",(.72*np.sin(2*np.pi*(360*t+700*t*t))+.25*np.sin(2*np.pi*720*t))*np.exp(-t*15),.6)
t=time(.18)
save("deny",(.7*np.sin(2*np.pi*(230*t-175*t*t))+.19*np.sin(2*np.pi*390*t))*np.exp(-t*20),.6)
print("Generated", len(list(OUT.glob("*.wav"))), "original effects")
