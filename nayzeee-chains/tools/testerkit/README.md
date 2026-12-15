# testerkit

Makes the diamond tester prop that ships in `nayzeee-chains/stream` (you don't need to run it on a server):
the tester (`nzc_tester`), its lit LEDs (`nzc_tester_led_*`, `nzc_tester_dot_*`), the velvet pad
(`nzc_tester_pad`), `nzc_tester.ytyp` and `client/tester_parts.lua` (where the LEDs and the probe tip are).

```bash
cd tools/testerkit
dotnet run -c Release -- ../../stream ./out
```

Everything is generated: the shapes (lathe, superellipse sweeps), the textures (print, grip bumps, LED glass) and
the GTA files (CodeWalker.Core). `./out` gets an OBJ + PNG copy for checking it in Blender.
