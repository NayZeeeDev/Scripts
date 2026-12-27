"""Item icons: python3 icons.py <renders made with --icons> <out folder>. One png per catalogue item."""
import os, sys
from PIL import Image
MODEL = {'nz_mobo_lite': 'nz_mobo_v2', 'nz_mobo_v2': 'nz_mobo_v2', 'nz_cpu_c4': 'nz_cpu_chip', 'nz_cpu_c8': 'nz_cpu_chip', 'nz_cpu_c12': 'nz_cpu_chip', 'nz_cpu_c16': 'nz_cpu_chip', 'nz_gpu_f220': 'nz_gpu_f180', 'nz_ram_16': 'nz_ram_pair', 'nz_ram_32': 'nz_ram_pair',
         'nz_m2_512': 'nz_m2_drive', 'nz_m2_1tb': 'nz_m2_drive', 'nz_psu_dual_3k': 'nz_psu_unit', 'nz_psu_dual_6k': 'nz_psu_unit', 'nz_psu_dual_14k': 'nz_psu_unit',
         'nz_cooling_bank': 'nz_cooling_bank', 'nz_cooling_bank_pro': 'nz_cooling_bank'}
for m in ('nz_rack_10', 'nz_rack_20', 'nz_rack_30', 'nz_generator_3kw', 'nz_generator_7kw', 'nz_generator_12kw', 'nz_gpu_f100', 'nz_gpu_f140', 'nz_gpu_f180', 'nz_storage_crate', 'nz_aircon_portable', 'nz_aircon_industrial',
          'nz_tank_12', 'nz_dry_cooler', 'nz_ups_bank', 'nz_solar_inverter', 'nz_exhaust_fan', 'nz_thermostat', 'nz_co2_canister', 'nz_repair_bench', 'nz_tool_chest', 'nz_cable_ramp',
          'nz_parts_crate', 'nz_paste_syringe', 'nz_air_can', 'nz_riser_cable', 'nz_cable_bundle', 'nz_multimeter', 'nz_thermal_wand', 'nz_diag_tablet', 'nz_breaker_box'):
    MODEL[m] = m
os.makedirs(sys.argv[2], exist_ok=True)
for item, m in MODEL.items():
    im = Image.open(os.path.join(sys.argv[1], m + '__iso.png')).convert('RGBA')
    im = im.crop(im.getchannel('A').getbbox())
    s = int(max(im.size) * 1.08)
    sq = Image.new('RGBA', (s, s)); sq.paste(im, ((s - im.width) // 2, (s - im.height) // 2))
    sq.resize((192, 192), Image.LANCZOS).quantize(200).save(os.path.join(sys.argv[2], item + '.png'), optimize=True)
