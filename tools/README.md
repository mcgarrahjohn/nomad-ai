# Data generation tools

These build the bundled data. None of it is generated at runtime — the app
only ever reads finished files.

| Script | Produces | Source data |
|---|---|---|
| `basemap_convert.py` | `App/basemap.bin` (35 MB) | Natural Earth GeoJSON in `/tmp/nedata/` + GeoNames `cities1000.txt` and `allCountries.txt` |
| `tiles2.py` | `App/relief/*.jpg` (439 tiles, 4.3 MB) | Natural Earth `SR_LR.tif` shaded relief |
| `govdocs.py` | `App/govdocs.json` (50 docs) | Live fetch: Ready.gov, weather.gov, medlineplus.gov, nps.gov, epa.gov, uscgboating.org |
| `firstaid.py` | `App/tc4-02-1.json` + `App/figures/fa*.png` | TC 4-02.1 PDF at `/tmp/firstaid/` |
| `pack.py` / `terrain.py` / `hillshade.py` | Reference terrain packs (not shipped) | AWS Terrain Tiles |
| `osm2.py` | Sizing measurements only | Overpass API |

Needs `pypdf`, `pymupdf`, `numpy`, `Pillow` (pip).

## Hard-won rules

- **Check the DISTRIBUTION statement, not just copyright.** A US Government work
  is uncopyrighted but may still be distribution-restricted. TC 3-25.26 (Map
  Reading) is restricted and must not be bundled; FM 21-76 and TC 4-02.1 both
  say "Approved for public release; distribution is unlimited".
- **A 404 served with HTTP 200 looks fine to a scraper.** `govdocs.py` rejects
  any page whose opening text looks like an error. Three error pages shipped as
  "official guidance" before this existed.
- **Verify a URL returns 200 before adding it.** 8 of 13 guessed NPS/USCG/EPA
  paths were dead.
- **PDF text has a newline at every rendered line and no blank lines between
  paragraphs.** Detect paragraph ends by width: a line under ~80% of the median
  length that ends in `.!?:`.
- **Symbol/Wingdings bullets survive as private-use codepoints** (U+F06C etc.)
  and render as tofu. Map to `•`, strip anything left in U+E000–U+F8FF.
- **Figures: use `page.get_image_rects()`, never a union of `get_drawings()`** —
  the latter spans the page and bakes body text into the image.
- **Line art belongs in PNG, not JPEG.** 16-colour greyscale: 2.6 MB vs 12 MB,
  and no ringing around the strokes.
- **Army page footers are `chapter-page` ("8-1"), not plain integers.**
- A regeneration script that rewrites its whole output file will silently drop
  anything added to that file by hand.
