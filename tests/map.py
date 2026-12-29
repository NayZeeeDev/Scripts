"""The map resource, as the game would load it: python tests/map.py  (needs the .NET 8 SDK)
Fails on anything known to crash a client: broken meshes, shader settings that do not exist, flat
portals, tangled collision, missing textures or models, and files too big to stream."""
import pathlib, subprocess, sys
root = pathlib.Path(__file__).resolve().parent.parent
sys.exit(subprocess.run(['dotnet', 'run', '-c', 'Release', '--project', str(root / 'art/cwbuild'), '--', 'audit', str(root / 'nayzeee-salon-map/stream'), 'attached']).returncode)
