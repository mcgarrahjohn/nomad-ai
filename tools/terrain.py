"""Build a high-resolution terrain pack from AWS Terrain Tiles.

Source: s3://elevation-tiles-prod (SRTM / NED / others), open data, no auth.
Elevation is encoded in the PNG as "terrarium": (R*256 + G + B/256) - 32768 m.

We decode that to real metres, compute a hillshade, and slice it into 1-degree
JPEG tiles — the same drawing path as the bundled 10-degree relief, just finer.
"""
import io, math, os, sys, urllib.request, concurrent.futures as cf
import numpy as np
from PIL import Image

Z = int(sys.argv[1]) if len(sys.argv) > 1 else 10
W, S, E, N = (float(v) for v in sys.argv[2:6]) if len(sys.argv) > 6 else (-123.2, 36.9, -121.2, 38.9)
OUT = sys.argv[6] if len(sys.argv) > 6 else "/tmp/dem/pack"
BASE = "https://s3.amazonaws.com/elevation-tiles-prod/terrarium"

def lon2x(lon, z): return int((lon + 180) / 360 * 2**z)
def lat2y(lat, z):
    r = math.radians(lat)
    return int((1 - math.log(math.tan(r) + 1/math.cos(r)) / math.pi) / 2 * 2**z)
def x2lon(x, z): return x / 2**z * 360 - 180
def y2lat(y, z):
    n = math.pi - 2 * math.pi * y / 2**z
    return math.degrees(math.atan(0.5 * (math.exp(n) - math.exp(-n))))

x0, x1 = lon2x(W, Z), lon2x(E, Z)
y0, y1 = lat2y(N, Z), lat2y(S, Z)
cols, rows = x1 - x0 + 1, y1 - y0 + 1
print(f"zoom {Z}: {cols} x {rows} = {cols*rows} tiles")

def fetch(args):
    x, y = args
    url = f"{BASE}/{Z}/{x}/{y}.png"
    try:
        with urllib.request.urlopen(url, timeout=30) as r:
            return (x, y, r.read())
    except Exception:
        return (x, y, None)

jobs = [(x, y) for x in range(x0, x1+1) for y in range(y0, y1+1)]
mosaic = np.zeros((rows*256, cols*256), dtype=np.float32)
got = 0
with cf.ThreadPoolExecutor(max_workers=16) as ex:
    for x, y, raw in ex.map(fetch, jobs):
        if raw is None: continue
        a = np.asarray(Image.open(io.BytesIO(raw)).convert("RGB"), dtype=np.float32)
        elev = a[:,:,0]*256 + a[:,:,1] + a[:,:,2]/256 - 32768
        mosaic[(y-y0)*256:(y-y0+1)*256, (x-x0)*256:(x-x0+1)*256] = elev
        got += 1
print(f"fetched {got}/{len(jobs)} tiles, mosaic {mosaic.shape}")
np.save("/tmp/dem/mosaic.npy", mosaic)
print(f"elevation range: {mosaic.min():.0f} to {mosaic.max():.0f} m")
