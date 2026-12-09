from PIL import Image
import numpy as np, os, shutil
Image.MAX_IMAGE_PIXELS = None
SRC, OUT, STEP = "/tmp/dem/SR_LR.tif", "/tmp/dem/relief2", 10
shutil.rmtree(OUT, ignore_errors=True); os.makedirs(OUT)
src = Image.open(SRC); W, H = src.size
pxPerDeg = W / 360.0
total = kept = 0
for tx in range(360 // STEP):
    for ty in range(180 // STEP):
        box = (int(tx*STEP*pxPerDeg), int(ty*STEP*pxPerDeg),
               int((tx+1)*STEP*pxPerDeg), int((ty+1)*STEP*pxPerDeg))
        tile = src.crop(box).resize((512, 512), Image.LANCZOS)
        a = np.asarray(tile, dtype=np.float32)
        if a.max() - a.min() < 6:        # flat ocean: nothing to shade
            continue
        # Natural Earth relief is white where flat and darker on shaded slopes.
        # Map "flat" to mid-grey so an overlay blend leaves it untouched, and
        # let shading darken from there. Inverted at load time for dark mode.
        out = np.clip(128.0 - (255.0 - a) * 0.85, 0, 128).astype(np.uint8)
        p = f"{OUT}/r{tx}_{ty}.jpg"
        Image.fromarray(out).save(p, quality=76, optimize=True)
        total += os.path.getsize(p); kept += 1
print(f"{kept} tiles, {total/1048576:.2f} MB")
a = np.asarray(Image.open(f"{OUT}/r5_5.jpg"), dtype=np.float32)
print(f"California tile now: min {a.min():.0f} max {a.max():.0f} mean {a.mean():.0f} (128 = neutral)")
