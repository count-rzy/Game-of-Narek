#!/usr/bin/env python3
"""Bake compact, real Dolomites elevation backdrops and PBR textures.
Source: Mapzen Terrain Tiles Skadi N46E011.hgt.gz, accessed 2027-01-02.
Europe terrain data produced using Copernicus data/information funded by
the European Union (EU-DEM layers); SRTM courtesy of USGS. See ASSETS.md.
This offline authoring tool is never called by the game.
"""
from pathlib import Path
import argparse, base64, gzip, hashlib
import numpy as np
from PIL import Image
from scipy.ndimage import map_coordinates, gaussian_filter, zoom

W,H=137,91
XMIN,XMAX=-850.,850.
DMIN,DMAX=-120.,1100.
N=1024

def smooth(lo,hi,x):
    a=np.clip((x-lo)/(hi-lo),0,1)
    return a*a*(3-2*a)

def sample(a,lat,lon,bearing,base,scale,nx,ny):
    xs=np.linspace(XMIN,XMAX,nx);ds=np.linspace(DMIN,DMAX,ny)
    x,d=np.meshgrid(xs,ds);r=np.deg2rad(bearing)
    east=(d*np.sin(r)+x*np.cos(r))*12.5
    north=(d*np.cos(r)-x*np.sin(r))*12.5
    lats=lat+north/111132
    lons=lon+east/(111320*np.cos(np.deg2rad(lat)))
    assert lats.min()>=46 and lats.max()<=47 and lons.min()>=11 and lons.max()<=12
    raw=map_coordinates(a,[(47-lats)*3600,(lons-11)*3600],order=1,mode="nearest")
    elev=(raw-base)*scale
    # Reserve the actual streamed spline, bridge and terrain shoulder.
    # Farther than 600m the DEM closes the valley naturally.
    corridor=smooth(116,310,np.abs(x))
    mask=1-(1-corridor)*(1-smooth(600,1020,d))
    y=-17+(elev+17)*mask
    return x,d,y,raw

def tile(img,x,d,period):
    # Repeat the original CC0 material but blend periods in the albedo bake.
    h,w=img.shape[:2]; u=(x/period*w)%w;v=(d/period*h)%h
    return np.stack([map_coordinates(img[...,i],[v,u],order=1,mode="wrap") for i in range(3)],axis=-1)
def luminance(a):
    return np.sum(a*np.array([0.2126,0.7152,0.0722]),axis=-1)

def bake(a,project,name,lat,lon,bearing,base,scale,winter):
    folder=project/"art/terrain"
    x,d,y,raw=sample(a,lat,lon,bearing,base,scale,N,N)
    _,_,coarse,_=sample(a,lat,lon,bearing,base,scale,W,H)
    coarse_f=map_coordinates(coarse,[np.broadcast_to(np.linspace(0,H-1,N)[:,None],(N,N)),np.broadcast_to(np.linspace(0,W-1,N)[None,:],(N,N))],order=1)
    dy,dx=np.gradient(y,(DMAX-DMIN)/(N-1),(XMAX-XMIN)/(N-1))
    steep=np.sqrt(dx*dx+dy*dy)
    # Derive surface cover from uncompressed source relief, not the
    # artificially flattened road corridor or game-space vertical scale.
    raw_dy,raw_dx=np.gradient(raw,(DMAX-DMIN)/(N-1)*12.5,(XMAX-XMIN)/(N-1)*12.5)
    natural_slope=np.sqrt(raw_dx*raw_dx+raw_dy*raw_dy)
    raw_valley=np.clip((gaussian_filter(raw,6)-raw)/38,0,1)
    raw_ridge=np.clip((raw-gaussian_filter(raw,8))/52,0,1)
    concave=np.clip((gaussian_filter(y,5)-y)/9,0,1)
    convex=np.clip((y-gaussian_filter(y,8))/15,0,1)
    rng=np.random.default_rng(1319+int(winter))
    macro=gaussian_filter(rng.random((N,N)),12)
    macro=(macro-macro.min())/(macro.max()-macro.min())
    detail=gaussian_filter(rng.random((N,N)),2)
    detail=(detail-detail.min())/(detail.max()-detail.min())
    rock=np.asarray(Image.open(folder/"rock_face_diff_1k.jpg").convert("RGB"),dtype=np.float32)/255.
    leaves=np.asarray(Image.open(folder/"forest_floor_diff_1k.jpg").convert("RGB"),dtype=np.float32)/255.
    normal=np.asarray(Image.open(folder/"rock_face_nor_gl_1k.jpg").convert("RGB"),dtype=np.float32)/255.
    rock_l=0.58*luminance(tile(rock,x,d,42))+0.42*luminance(tile(rock,x,d,105))
    foliage_l=0.66*luminance(tile(leaves,x,d,21))+0.34*luminance(tile(leaves,x,d,68))
    rock_gain=np.clip((rock_l/0.31)**1.35,0.48,1.55)
    leaf_gain=np.clip(foliage_l/0.53,0.62,1.40)
    slope_mask=smooth(.25,.85,natural_slope+(macro-.5)*0.24)
    altitude=smooth(1720.,2420.,raw+(macro-.5)*220.)
    barren=np.maximum(slope_mask*.90,altitude*.82)
    rock_col=np.array([132.,130.,122.])[None,None,:]*rock_gain[...,None]
    # Forest, high meadows and scree naturally meet along real contours.
    forest=smooth(0.23,.70,macro+(1-altitude)*.18)*smooth(0.0,.26,1-slope_mask)
    meadow=np.array([107.,124.,76.])[None,None,:]*leaf_gain[...,None]
    canopy=np.array([57.,82.,53.])[None,None,:]*leaf_gain[...,None]
    vegetation=meadow*(1-forest[...,None])+canopy*forest[...,None]
    if winter:
        pocket=smooth(.22,.80,natural_slope+(detail-.5)*.22)
        snow=(1-pocket*.94)*smooth(980.,1620.,raw+(macro-.5)*360)
        snow=np.clip(snow+0.22*raw_valley-0.18*raw_ridge,0,1)
        slate=rock_col*np.array([.64,.72,.83])
        ice=np.array([221.,228.,236.])[None,None,:]*(.94+.06*detail[...,None])
        albedo=slate*(1-snow[...,None])+ice*snow[...,None]
    else:
        snow=np.zeros_like(y)
        albedo=vegetation*(1-barren[...,None])+rock_col*barren[...,None]
    # Stable local cavity contrast visible from the road at mobile resolution;
    # no baked directional sunlight or repeated mountain models.
    albedo*=np.clip(1-.32*raw_valley+.16*raw_ridge-.13*concave+.06*convex,.58,1.22)[...,None]
    albedo*= (.91+.16*macro)[...,None]
    # High-frequency real relief not represented at the coarse mesh
    # resolution, plus normal detail from the existing rock material.
    dz=(y-coarse_f)
    dy0,dx0=np.gradient(dz,(DMAX-DMIN)/(N-1),(XMAX-XMIN)/(N-1))
    fine_n=tile(normal,x,d,32)*2-1
    nx=-dx0*.80+fine_n[...,0]*.34*barren*(1-.75*snow)
    ny=-dy0*.80+fine_n[...,1]*.34*barren*(1-.75*snow)
    nn=np.stack([nx,ny,np.ones_like(nx)],axis=-1)
    nn/=np.linalg.norm(nn,axis=-1,keepdims=True)
    normal_rgb=np.uint8(np.clip((nn*.5+.5)*255,0,255))
    rough=np.uint8(np.clip((.92+.05*macro-.035*barren+.02*snow)*255,0,255))
    Image.fromarray(np.uint8(np.clip(albedo,0,255))).save(folder/(name+"_albedo.jpg"),quality=87,subsampling=0,optimize=True)
    Image.fromarray(normal_rgb).save(folder/(name+"_normal.jpg"),quality=88,subsampling=0,optimize=True)
    Image.fromarray(rough).save(folder/(name+"_rough.jpg"),quality=85,optimize=True)
    quant=np.round(coarse*100).astype("<i2")
    print(name,"range",float(coarse.min()),float(coarse.max()),"data SHA",hashlib.sha256(quant.tobytes()).hexdigest())
    return base64.b64encode(quant.tobytes()).decode("ascii")

def main():
    ap=argparse.ArgumentParser();ap.add_argument("hgt_gz",type=Path);ap.add_argument("project",type=Path);args=ap.parse_args()
    packed=args.hgt_gz.read_bytes()
    print("DEM source sha256",hashlib.sha256(packed).hexdigest())
    a=np.frombuffer(gzip.decompress(packed),dtype=">i2").reshape(3601,3601).astype(np.float32)
    assert a.min()>-100
    alp=bake(a,args.project,"dolomite_alpine",46.572,11.671,98,1290.,.103,False)
    snow=bake(a,args.project,"dolomite_winter",46.822,11.54,80,1045.,.105,True)
    dst=args.project/"world/dem_heights.gd"
    dst.write_text("# Generated by qa/bake_alpine_dem.py; signed little-endian centimetres.\nextends RefCounted\nconst WIDTH := 137\nconst HEIGHT := 91\nconst ALPINE := \""+alp+"\"\nconst WINTER := \""+snow+"\"\n")
if __name__=="__main__": main()

