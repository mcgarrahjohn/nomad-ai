"""Generate a high-resolution terrain pack, one degree-square at a time.

Per-tile processing keeps memory bounded: a whole-region mosaic at this zoom
would be over a gigabyte of float32.
"""
import io, math, os, sys, urllib.request, concurrent.futures as cf
import numpy as np
from PIL import Image

Z = 11
W, S, E, N = -124.5, 32.5, -114.0, 42.0
OUT = "/tmp/dem/ca"
PX = 2048
BASE = "https://s3.amazonaws.com/elevation-tiles-prod/terrarium"

def lon2x(lon): return (lon + 180) / 360 * 2**Z
def lat2y(lat):
    r = math.radians(lat)
    return (1 - math.log(math.tan(r) + 1/math.cos(r)) / math.pi) / 2 * 2**Z

def fetch(args):
    x, y = args
    try:
        with urllib.request.urlopen(f"{BASE}/{Z}/{x}/{y}.png", timeout=30) as r:
            return (x, y, r.read())
    except Exception:
        return (x, y, None)

os.makedirs(OUT, exist_ok=True)
total = 0; made = 0; skipped = 0
for tLon in range(math.floor(W), math.ceil(E)):
    for tLat in range(math.floor(S), math.ceil(N)):
        out = f"{OUT}/t{tLon}_{tLat}.jpg"
        if os.path.exists(out):
            total += os.path.getsize(out); made += 1; continue
        # Source tiles covering this degree, with a 1-tile margin for gradients.
        x0, x1 = int(lon2x(tLon)) - 1, int(lon2x(tLon + 1)) + 1
        y0, y1 = int(lat2y(tLat + 1)) - 1, int(lat2y(tLat)) + 1
        jobs = [(x, y) for x in range(x0, x1+1) for y in range(y0, y1+1)]
        cols, rows = x1-x0+1, y1-y0+1
        m = np.full((rows*256, cols*256), np.nan, dtype=np.float32)
        got = 0
        with cf.ThreadPoolExecutor(max_workers=16) as ex:
            for x, y, raw in ex.map(fetch, jobs):
                if raw is None: continue
                a = np.asarray(Image.open(io.BytesIO(raw)).convert("RGB"), dtype=np.float32)
                m[(y-y0)*256:(y-y0+1)*256, (x-x0)*256:(x-x0+1)*256] = (
                    a[:,:,0]*256 + a[:,:,1] + a[:,:,2]/256 - 32768)
                got += 1
        if got == 0:
            skipped += 1; continue
        m = np.nan_to_num(m, nan=0.0)
        # Open ocean only: nothing to shade, and the vector map draws the sea.
        if np.nanmax(m) < 1:
            skipped += 1; continue

        midLat = tLat + 0.5
        cell = 156543.03392 / 2**Z * math.cos(math.radians(midLat))
        sea = m < -5
        dy, dx = np.gradient(m, cell)
        slope = np.arctan(np.hypot(dx, dy))
        aspect = np.arctan2(dy, -dx)
        az, alt = math.radians(360 - 315 + 90), math.radians(45)
        hs = np.clip(np.cos(math.pi/2-alt)*np.cos(slope)
                     + np.sin(math.pi/2-alt)*np.sin(slope)*np.cos(az-aspect), 0, 1)
        img = (255 * (0.35 + 0.65 * hs)).astype(np.uint8)
        img[sea] = 255

        # Crop the margin back off, in pixel space.
        px0 = int((lon2x(tLon) - x0) * 256); px1 = int((lon2x(tLon+1) - x0) * 256)
        py0 = int((lat2y(tLat+1) - y0) * 256); py1 = int((lat2y(tLat) - y0) * 256)
        crop = img[max(0,py0):py1, max(0,px0):px1]
        if crop.shape[0] < 16 or crop.shape[1] < 16:
            skipped += 1; continue
        Image.fromarray(crop).resize((PX, PX), Image.LANCZOS).save(out, quality=74, optimize=True)
        total += os.path.getsize(out); made += 1
        print(f"  {tLon},{tLat}  {os.path.getsize(out)/1024:.0f} KB", flush=True)
print(f"\n{made} tiles, {skipped} skipped (sea), {total/1048576:.2f} MB total")
