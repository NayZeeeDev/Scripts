# Props of nayzeee-moneywash

Every model, texture and collision in `nayzeee-moneywash/stream` comes from these scripts. `wash.py` holds the machines, `washshells.py` the two interiors, `washtex.py` the labels, metals, paints, wood, grime, brick and concrete. The rest is shared with the cryptomining props.

```bash
pip install numpy pillow trimesh embreex
python3 build.py --out out --tex & python3 build.py --out out --no-tex & wait
git clone --depth 1 https://github.com/dexyfex/CodeWalker && (cd cwtool && dotnet build -c Release)
dotnet cwtool/bin/Release/net8.0/cwtool.dll batch out/xml bin     # has to end with ALL OK
NODE_ROOT=<folder with three and playwright> node render.mjs out renders washer_mk1
```

`python3 geo.py <regex>` rebuilds single models, `python3 texone.py <name,...>` single textures, `python3 scene.py` puts the parts together where the scripts put them (`zz_*` previews, plain blocks stand in for the cash). Keep each texture dictionary below 16 MB, `LIMIT` in `textures.py` is there for that. Fonts used for the labels: Inter and JetBrains Mono (SIL Open Font License), DejaVu.

Seats of drum, cover, motor and counter are in `SEATS` (`wash.py`) and again in `shared/catalog.lua`. Change both.
