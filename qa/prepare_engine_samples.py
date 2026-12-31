"""Prepare CC0 cabin recordings from locally downloaded, credited recordings.
Usage: python qa/prepare_engine_samples.py cabin_idle.wav cabin_accel.wav cabin_moving.wav cabin_start.wav
Inputs: see ASSETS.md; decode to mono 24 kHz PCM with ffmpeg.
"""
from pathlib import Path
import sys
import numpy as np
from scipy.io import wavfile
from scipy.signal import butter, sosfiltfilt

out=Path(__file__).resolve().parents[1]/"project/audio"
def prepare(src, dst, start, duration, cutoff, fade, low=35):
    rate, raw=wavfile.read(src)
    assert rate==24000 and raw.ndim==1 and raw.dtype==np.int16
    y=raw.astype(np.float64)/32768
    # Remove DC and microphone rumble; roll off harsh upper harmonics before pitch scaling.
    y=sosfiltfilt(butter(3,[low,cutoff],btype="bandpass",fs=rate,output="sos"),y)
    k=int(start*rate); length=int(duration*rate); n=int(fade*rate)
    # Find a similarly phased end window for a smooth circular crossfade.
    a=y[k:k+n]
    candidates=range(k+length-1100,min(len(y)-n,k+length+1100),4)
    end=max(candidates,key=lambda z:np.dot(a,y[z:z+n])/(np.linalg.norm(y[z:z+n])*np.linalg.norm(a)+1e-9))
    b=y[end:end+n]
    w=np.sin(np.linspace(0,np.pi/2,n))**2
    blend=b*(1-w)+a*w
    loop=np.concatenate([y[k+n:end],blend])
    # Level-match by RMS with peak headroom; both textures remain independent.
    loop*=min(.70/np.max(np.abs(loop)),.23/np.sqrt(np.mean(loop**2)))
    wavfile.write(out/dst,rate,np.int16(np.clip(loop,-.98,.98)*32767))
prepare(sys.argv[1],"engine_idle.wav",3.0,2.7,1100,.18)
prepare(sys.argv[2],"engine.wav",9.0,3.0,1650,.18)
prepare(sys.argv[3],"road.wav",20.2,3.2,2400,.18,100)
rate, raw=wavfile.read(sys.argv[4])
y=raw[int(1.0*rate):int(2.8*rate)].astype(float)/32768
y=sosfiltfilt(butter(3,[40,3000],btype="bandpass",fs=rate,output="sos"),y)
fade=int(.08*rate); y[:fade]*=np.linspace(0,1,fade);y[-fade:]*=np.linspace(1,0,fade)
y*=.72/max(np.max(np.abs(y)),1e-9)
wavfile.write(out/"start.wav",rate,np.int16(y*32767))
