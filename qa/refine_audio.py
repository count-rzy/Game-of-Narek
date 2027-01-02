"""Build the audio realism bank from credited CC0 field recordings + original foley.
Inputs are mono 24 kHz PCM WAVs decoded from the explicitly documented previews.
See ASSETS.md, including URLs, source hashes and the baseline road sample.
Usage: python3 qa/refine_audio.py build/audio-source
"""
from pathlib import Path
import hashlib
import sys
import numpy as np
from scipy.io import wavfile
from scipy.signal import butter, sosfiltfilt

RATE = 24000
src = Path(sys.argv[1])
out = Path(__file__).resolve().parents[1] / "project/audio"
rng = np.random.default_rng(902604)

def read(name):
    rate, raw = wavfile.read(src / name)
    assert rate == RATE and raw.ndim == 1 and raw.dtype == np.int16, (name, raw.shape, rate)
    return raw.astype(np.float64) / 32768.0

def band(x, lo, hi):
    return sosfiltfilt(butter(3, [lo, hi], btype="bandpass", fs=RATE, output="sos"), x)

def loop(x, start, duration, cross):
    a, n, length = (int(v*RATE) for v in (start,cross,duration))
    reference = x[a:a+n]
    # Select the tail near the intended duration by phase AND energy
    # match. Raised-cosine overlap joins two original recorded windows.
    norm = np.linalg.norm(reference)
    candidates = range(a+length-1800, min(len(x)-n,a+length+1800), 8)
    def match(i):
        section = x[i:i+n]
        magnitude = np.linalg.norm(section)
        return np.dot(reference,section)/(norm*magnitude+1e-12) - .25*abs(np.log((magnitude+1e-9)/(norm+1e-9)))
    end = max(candidates,key=match)
    w = np.sin(np.linspace(0,np.pi/2,n))**2
    return np.concatenate([x[a+n:end],x[end:end+n]*(1-w)+reference*w])

def soften(x, rms, peak):
    # Compression removes rare mechanical spikes without normalising every
    # cycle. No hard clamp, no tonal oscillator.
    limit = max(1e-9, np.percentile(abs(x),99.8)*1.8)
    x = limit*np.tanh(x/limit)
    return x*min(rms/(np.std(x)+1e-12),peak/(np.max(abs(x))+1e-12))

def save(name,x):
    wavfile.write(out/(name+".wav"),RATE,np.rint(x*32767).astype(np.int16))

def texture(seconds,lo,hi):
    n = int(seconds*RATE)
    h = np.fft.rfftfreq(n,1/RATE)
    curve = ((h/max(lo,1))**2/(1+(h/max(lo,1))**2))/np.sqrt(1+(h/hi)**8)
    curve[0] = 0
    x = np.fft.irfft(np.fft.rfft(rng.standard_normal(n))*curve,n)
    return x/np.std(x)

# The body layer is a longer steady interval of the existing real cabin
# recording (around 82–88 Hz); the high layer comes from a separate
# contact mic recording with a stable engine note around 123 Hz. The game
# crossfades by measured revs; no synthetic engine oscillators.
save("engine",soften(loop(band(read("490849.wav"),38,1450),8.0,5.7,.30),.19,.67))
save("engine_high",soften(loop(band(read("669618.wav"),46,720),55.0,5.4,.34),.16,.65))
# An old real rolling sample carried the engine's 90–210 Hz pitch into the
# tyres. Keep only the textured rolling band, not a second engine hum.
road = band(read("road-baseline.wav"),280,2100)
# Re-filtering a circular loop produces edge transients; crossfade again.
save("road",soften(loop(np.tile(road,3),.4,3.2,.24),.13,.54))
# True field recordings: irregular gravel and tyre rub, stripped of engine
# fundamentals, wind rumble and the harshest upper harmonics.
save("gravel",soften(loop(band(read("685231.wav"),300,2600),30.5,5.4,.26),.12,.6))
save("skid",soften(loop(band(read("71736.wav"),350,2000),6.24,1.28,.17),.095,.56))
# A subdued, aperiodic cabin air wash and almost silent workshop bed.
save("wind",soften(texture(4.7,170,850)+.15*texture(4.7,800,1800),.105,.43))
save("garage",soften(texture(4.1,145,490),.07,.32))

def time(d):
    return np.arange(round(RATE*d))/RATE

def filtered_noise(t,lo,hi):
    # Short foley: filtered random excitation instead of electronic beeps.
    return texture(len(t)/RATE,lo,hi)

def transient(name,d,components,peak):
    t = time(d)
    y = np.zeros(len(t))
    for amp,lo,hi,delay,decay in components:
        e = np.maximum(t-delay,0)
        env = (1-np.exp(-e*320))*np.exp(-e*decay)*(t>=delay)
        y += amp*filtered_noise(t,lo,hi)*env
    fade = min(len(y)//2,int(.012*RATE))
    y[:fade] *= np.linspace(0,1,fade)
    y[-fade:] *= np.linspace(1,0,fade)
    save(name,y*(peak/max(np.max(abs(y)),1e-12)))

transient("shift",.13,[(.9,100,510,0,32),(.20,650,2100,.009,40)],.46)
transient("click",.085,[(.9,260,1500,0,72),(.32,140,340,.012,52)],.35)
transient("confirm",.16,[(.7,180,760,0,49),(.38,260,1450,.045,42)],.43)
transient("deny",.12,[(.85,115,460,0,33),(.18,260,800,.050,48)],.39)
transient("impact",.62,[(1,55,320,0,11),(.52,280,1700,0,35),(.31,170,930,.065,13),(.15,900,2450,.15,16)],.82)
t = time(.32)
y = filtered_noise(t,190,1700)*np.sin(np.pi*t/t[-1])**2
save("pass",soften(y,.115,.46))
for p in sorted(out.glob("*.wav")):
    print(p.name, hashlib.sha256(p.read_bytes()).hexdigest())
