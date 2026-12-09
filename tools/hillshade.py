import math, os, shutil, sys
import numpy as np
from PIL import Image

Z = 10
W, S, E, N = -123.2, 36.9, -121.2, 38.9
OUT = "/tmp/dem/pack"
m = np.load("/tmp/dem/mosaic.npy")

def lon2x(lon, z): return int((lon + 180) / 360 * 2**z)
def lat2y(lat, z):
    r = math.radians(lat)
    return int((1 - math.log(math.tan(r) + 1/math.cos(r)) / math.pi) / 2 * 2**z)
def x2lon(x, z): return x / 2**z * 360 - 180
def y2lat(y, z):
    n = math.pi - 2 * math.pi * y / 2**z
    return math.degrees(math.atan(0.5*(math.exp(n)-math.exp(-n))))

x0, y0 = lon2x(W, Z), lat2y(N, Z)
x1, y1 = lon2x(E, Z), lat2y(S, Z)
westLon, northLat = x2lon(x0, Z), y2lat(y0, Z)
eastLon, southLat = x2lon(x1+1, Z), y2lat(y1+1, Z)

# Ground resolution at the mosaic's middle latitude.
midLat = (northLat + southLat) / 2
cell = 156543.03392 / 2**Z * math.cos(math.radians(midLat))

sea = m < -5
dy, dx = np.gradient(m, cell)
slope = np.arctan(np.hypot(dx, dy))
aspect = np.arctan2(dy, -dx)
az, alt = math.radians(360 - 315 + 90), math.radians(45)
hs = (np.cos(math.pi/2 - alt) * np.cos(slope)
      + np.sin(math.pi/2 - alt) * np.sin(slope) * np.cos(az - aspect))
hs = np.clip(hs, 0, 1)
# Lift the midtones so it reads as a soft relief wash rather than a photo.
img = (255 * (0.35 + 0.65 * hs)).astype(np.uint8)
img[sea] = 255          # flat sea; the vector map draws its own water

shutil.rmtree(OUT, ignore_errors=True); os.makedirs(OUT)
H, Wpx = img.shape
total = 0; count = 0
for tileLon in range(math.floor(westLon), math.ceil(eastLon)):
    for tileLat in range(math.floor(southLat), math.ceil(northLat)):
        # Pixel window for this 1-degree square (Mercator in y).
        px0 = int((tileLon - westLon) / (eastLon - westLon) * Wpx)
        px1 = int((tileLon + 1 - westLon) / (eastLon - westLon) * Wpx)
        def yOf(lat):
            r = math.radians(lat)
            yy = (1 - math.log(math.tan(r)+1/math.cos(r))/math.pi) / 2 * 2**Z
            return int((yy - y0) * 256)
        py0, py1 = yOf(tileLat + 1), yOf(tileLat)
        if px1 <= 0 or px0 >= Wpx or py1 <= 0 or py0 >= H: continue
        a, b = max(0, px0), min(Wpx, px1)
        c, d = max(0, py0), min(H, py1)
        if b - a < 8 or d - c < 8: continue
        crop = Image.fromarray(img[c:d, a:b]).resize((1024, 1024), Image.LANCZOS)
        p = f"{OUT}/t{tileLon}_{tileLat}.jpg"
        crop.save(p, quality=74, optimize=True)
        total += os.path.getsize(p); count += 1
print(f"{count} one-degree tiles, {total/1048576:.2f} MB  ({cell:.0f} m/px source)")
