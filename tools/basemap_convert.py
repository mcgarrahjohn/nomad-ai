#!/usr/bin/env python3
"""Pack Natural Earth GeoJSON into a compact binary the app can mmap and draw.

GeoJSON stores every coordinate as decimal text with ~15 significant figures.
At the zoom levels a phone screen shows, float32 is far more precision than
anyone can see, so this drops to 4 bytes per ordinate and simplifies the
geometry — which is where the size actually goes.
"""
import json, struct, sys, math

LAYERS = [
    ("coastline", "10_ne_10m_coastline.json", 0.003),
    ("borders",   "10_ne_10m_admin_1_states_provinces_lines.json", 0.003),
    ("lakes",     "10_ne_10m_lakes.json", 0.003),
    ("rivers",    "10_ne_10m_rivers_lake_centerlines.json", 0.003),
    ("roads",     "10_ne_10m_roads.json", 0.003),
    ("urban",     "10_ne_10m_urban_areas.json", 0.003),
    # Added: cheap layers that fill the gaps the first six leave.
    ("countries", "10_ne_10m_admin_0_boundary_lines_land.json", 0.003),
    ("rail",      "10_ne_10m_railroads.json", 0.003),
    ("glacier",   "10_ne_10m_glaciated_areas.json", 0.003),
    ("parks",     "10_ne_10m_parks_and_protected_lands_area.json", 0.003),
    # North America supplements: far denser than the global river/lake files.
    ("rivers_na", "10_ne_10m_rivers_north_america.json", 0.003),
    ("lakes_na",  "10_ne_10m_lakes_north_america.json", 0.003),
    # Land polygons, so the sea can be a colour instead of "whatever the
    # page happens to be". Simplified hard (2 km) — it is a fill, not a
    # coastline; the crisp coastline is drawn separately on top.
    ("land",      "10_ne_10m_land.json", 0.003),   # must match the coastline epsilon, or the fill cuts inside the drawn shore
]
# Every populated place, not just cities over 50k. Small towns are exactly what
# matters when the question is "which way to the nearest anything".
PLACES = ("10_ne_10m_populated_places_simple.json", 0)

# Point kinds, written as a byte per place. Must match Basemap.Place.Kind.
KIND_TOWN, KIND_SPRING, KIND_WELL, KIND_WATERFALL, KIND_RESERVOIR = 0, 1, 2, 3, 4
KIND_PEAK, KIND_PASS, KIND_RANGE, KIND_CAVE, KIND_PARK, KIND_OASIS = 5, 6, 7, 8, 9, 10

FEATURES_PATH = "/tmp/geonames-dump/allCountries.txt"
FEATURE_KINDS = {
    "SPNG": KIND_SPRING, "SPNGS": KIND_SPRING,
    "WLL": KIND_WELL, "WLLS": KIND_WELL,
    "FLLS": KIND_WATERFALL,
    "RSV": KIND_RESERVOIR,
    "OAS": KIND_OASIS,
    "PK": KIND_PEAK, "PKS": KIND_PEAK,
    "PASS": KIND_PASS,
    # NOTE: PRK (parks) deliberately NOT included. GeoNames' park code sweeps up
    # monuments, playgrounds and historical markers — 471 of them within 20 km
    # of San Francisco, things like "Pioneer Monument" and "Seals Stadium
    # (historical)". They are points, not outlines, and they are noise. Real
    # protected land is drawn as a polygon from the Natural Earth parks layer.
    "MTS": KIND_RANGE,
    "CAVE": KIND_CAVE,

}
# Water first — when the label cap bites, these are what should survive.
KIND_PRIORITY = [KIND_SPRING, KIND_WELL, KIND_OASIS, KIND_WATERFALL, KIND_RESERVOIR,
                 KIND_CAVE, KIND_PASS, KIND_PEAK, KIND_RANGE, KIND_PARK, KIND_TOWN]


def perpendicular_distance(pt, start, end):
    if start == end:
        return math.hypot(pt[0] - start[0], pt[1] - start[1])
    x0, y0 = pt; x1, y1 = start; x2, y2 = end
    num = abs((y2 - y1) * x0 - (x2 - x1) * y0 + x2 * y1 - y2 * x1)
    den = math.hypot(y2 - y1, x2 - x1)
    return num / den if den else 0


def simplify(points, epsilon):
    """Douglas-Peucker: drop points that don't change the drawn shape."""
    if len(points) < 3:
        return points
    dmax, index = 0.0, 0
    for i in range(1, len(points) - 1):
        d = perpendicular_distance(points[i], points[0], points[-1])
        if d > dmax:
            dmax, index = d, i
    if dmax > epsilon:
        left = simplify(points[: index + 1], epsilon)
        right = simplify(points[index:], epsilon)
        return left[:-1] + right
    return [points[0], points[-1]]


def rings(geom):
    """Every coordinate ring in a geometry, whatever its type."""
    t, c = geom.get("type"), geom.get("coordinates")
    if t == "LineString":
        return [c]
    if t in ("MultiLineString", "Polygon"):
        return c
    if t == "MultiPolygon":
        return [ring for poly in c for ring in poly]
    if t == "Point":
        return [[c]]
    return []


def main():
    sys.setrecursionlimit(100000)
    out = bytearray()
    out += b"NMAP" + struct.pack("<BB", 3, len(LAYERS) + 1)

    for layer_id, (name, path, eps) in enumerate(LAYERS):
        with open(path) as f:
            data = json.load(f)
        shapes = []
        for feature in data.get("features", []):
            for ring in rings(feature.get("geometry") or {}):
                pts = [(float(p[0]), float(p[1])) for p in ring if len(p) >= 2]
                if len(pts) < 2:
                    continue
                pts = simplify(pts, eps) if eps else pts
                if len(pts) >= 2:
                    shapes.append(pts)
        out += struct.pack("<BI", layer_id, len(shapes))
        for pts in shapes:
            out += struct.pack("<I", len(pts))
            for lon, lat in pts:
                out += struct.pack("<ff", lon, lat)
        print(f"{name:10s} {len(shapes):6d} shapes  {sum(len(s) for s in shapes):8d} points")

    # Places come from GeoNames, not Natural Earth. NE's populated-places file
    # holds only ~7,300 notable cities worldwide — it knew of exactly TWO
    # places within 25 km of San Francisco. GeoNames cities1000 has every
    # settlement over ~1,000 people: 172,000 worldwide, 47 around SF.
    # "Which way to the nearest anything" is the question this map exists to
    # answer, so this is the single most valuable layer in the file.
    # Licence: GeoNames is CC-BY 4.0 — attribution required in the app.
    places = []
    with open("cities1000.txt", encoding="utf8") as f:
        for line in f:
            col = line.split("\t")
            if len(col) < 15:
                continue
            try:
                lat, lon = float(col[4]), float(col[5])
                pop = max(0, int(col[14] or 0))
            except ValueError:
                continue
            # Region so search can disambiguate: there are three Boulders,
            # and people type "Boulder co". For US places GeoNames' admin1 IS
            # the state code; elsewhere it's usually a meaningless number, so
            # fall back to the country.
            a1, cc = col[10].strip(), col[8].strip()
            region = f"{a1}, {cc}" if (a1 and not a1.isdigit() and len(a1) <= 3) else cc
            places.append((col[1][:40], lon, lat, pop, KIND_TOWN, region[:12]))
    places.sort(key=lambda p: -p[3])

    # Natural features from the full GeoNames gazetteer. Water first: a spring
    # on the map is worth more than any amount of cartography. Streams (992k)
    # and generic "mountain" (424k) are deliberately excluded — they'd triple
    # the file for features you either can't use or can already see.
    features = []
    for line in open(FEATURES_PATH, encoding="utf8", errors="replace"):
        col = line.split("\t")
        if len(col) < 9:
            continue
        kind = FEATURE_KINDS.get(col[7])
        if kind is None:
            continue
        try:
            lat, lon = float(col[4]), float(col[5])
        except ValueError:
            continue
        features.append((col[1][:40], lon, lat, 0, kind, ""))
    # Water before landmarks, so the visible-cap favours what keeps you alive.
    features.sort(key=lambda p: KIND_PRIORITY.index(p[4]))
    places += features
    out += struct.pack("<BI", len(LAYERS), len(places))
    for nm, lon, lat, pop, kind, region in places:
        raw = nm.encode("utf-8")[:40]
        reg = region.encode("utf-8")[:12]
        out += (struct.pack("<B", len(raw)) + raw
                + struct.pack("<B", kind)
                + struct.pack("<B", len(reg)) + reg
                + struct.pack("<ffI", lon, lat, pop))
    by_kind = {}
    for _, _, _, _, k, _ in places:
        by_kind[k] = by_kind.get(k, 0) + 1
    print(f"{'places':10s} {len(places):6d} points  " +
          " ".join(f"k{k}={v}" for k, v in sorted(by_kind.items())))

    with open("basemap.bin", "wb") as f:
        f.write(out)
    print(f"\nbasemap.bin  {len(out)/1048576:.1f} MB")


if __name__ == "__main__":
    main()
