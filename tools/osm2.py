import json, urllib.request, urllib.parse, time, gzip, io

ALL   = '["highway"]'
TRAIL = '["highway"~"^(path|track|footway|bridleway|steps)$"]'

def box(lat, lon, km):
    dlat = km / 111.32 / 2
    dlon = km / (111.32 * abs(__import__("math").cos(__import__("math").radians(lat)))) / 2
    return f"{lat-dlat:.4f},{lon-dlon:.4f},{lat+dlat:.4f},{lon+dlon:.4f}"

def ask(label, bbox, filt):
    q = f'[out:json][timeout:180];(way{filt}({bbox}););out geom;'
    data = urllib.parse.urlencode({"data": q}).encode()
    req = urllib.request.Request("https://overpass-api.de/api/interpreter", data=data,
        headers={"User-Agent": "nomad-offline-map-sizing/1.0", "Accept-Encoding": "gzip"})
    t0 = time.time()
    try:
        r = urllib.request.urlopen(req, timeout=300)
        raw = r.read()
    except Exception as e:
        print(f"{label:<36} FAILED: {type(e).__name__} {e}")
        return
    secs = time.time() - t0
    wire = len(raw)
    if r.headers.get("Content-Encoding") == "gzip":
        raw = gzip.decompress(raw)
    j = json.loads(raw)
    ways = j.get("elements", [])
    pts = sum(len(w.get("geometry") or []) for w in ways)
    ours = len(ways) * 4 + pts * 8
    print(f"{label:<36} {len(ways):>7} ways {pts:>9} pts | wire {wire/1048576:>6.1f} MB"
          f" | stored {ours/1048576:>5.1f} MB | {secs:>4.0f}s", flush=True)

SF   = (37.7749, -122.4194)
SIER = (37.8651, -119.5383)

for label, (lat, lon), km, filt in [
    ("SF 25km · all roads+paths",      SF,   25, ALL),
    ("SF 25km · trails only",          SF,   25, TRAIL),
    ("SF 50km · all roads+paths",      SF,   50, ALL),
    ("Yosemite 25km · all roads+paths",SIER, 25, ALL),
    ("Yosemite 50km · all roads+paths",SIER, 50, ALL),
]:
    ask(label, box(lat, lon, km), filt)
    time.sleep(25)   # be a good citizen on a free shared service
