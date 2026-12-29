# Props of nayzeee-moneywash

Every model, texture and collision in `nayzeee-moneywash/stream` comes from these scripts. `wash.py` holds the machines, `washshells.py` the two interiors, `washtex.py` the labels, banknotes, brick and grate. The rest is shared with the cryptomining props.

```bash
pip install numpy pillow trimesh embreex
python3 build.py --out out --tex & python3 build.py --out out --no-tex & wait
git clone --depth 1 https://github.com/dexyfex/CodeWalker && (cd cwtool && dotnet build -c Release)
dotnet cwtool/bin/Release/net8.0/cwtool.dll batch out/xml bin     # has to end with ALL OK
NODE_ROOT=<folder with three and playwright> node render.mjs out renders washer_mk1
```

Seats of drum, cover, motor and counter are in `SEATS` (`wash.py`) and again in `shared/catalog.lua`. Change both.
