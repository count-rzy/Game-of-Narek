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

# 4-cylinder, 1500 rpm reference (50 combustion events/sec).
# Integer cycles keep the wave and its derivative continuous over the seam.
t=time(1.2)
p=2*np.pi*50*t + .035*np.sin(2*np.pi*5*t)
y=sum(a*np.sin(p*k+ph) for k,a,ph in [(1,.81,0),(2,.60,.8),(3,.33,-.5),(4,.23,1.2),(5,.17,2),(7,.10,-.7),(9,.06,1.3),(13,.025,-.2)])
y*=1+.12*np.sin(2*np.pi*25*t)+.035*np.sin(2*np.pi*(5/6)*t)
y+=.10*noise(t,180,1900,True)*(.6+.4*np.cos(p))
save("engine", np.tanh(y*1.2),loop=True)

t=time(1.5)
save("road", .72*noise(t,70,620,True)+.19*noise(t,700,2900,True),loop=True)
save("wind", .7*noise(t,135,1250,True)+.17*noise(t,1500,4700,True),loop=True)
g=.55*noise(t,110,1750,True)+.48*noise(t,1400,5000,True)
g*=.64+.36*np.sin(2*np.pi*28*t)**2
save("gravel", np.tanh(g*.8),loop=True)
s=2*np.pi*720*t+.5*np.sin(2*np.pi*6*t)
save("skid", (.62*np.sin(s)+.27*np.sin(2*s)+.32*noise(t,700,3900,True))*(.85+.15*np.sin(2*np.pi*12*t)),loop=True)
save("garage",.26*np.sin(2*np.pi*60*t)+.17*np.sin(2*np.pi*120*t)+.27*noise(t,100,780,True),loop=True)

t=time(.68)
p=2*np.pi*(39*t+36*t*t)
save("start", (np.sin(p)+.37*np.sin(2*p)+.22*noise(t,120,2100))*(1-np.exp(-t*22))*np.exp(-t*3),.76)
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
