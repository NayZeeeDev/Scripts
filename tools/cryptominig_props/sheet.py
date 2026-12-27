"""Contact sheet: python3 sheet.py <renders> <out.jpg> [columns] [cell]"""
import glob, os, sys
from PIL import Image, ImageDraw, ImageFont
fs = sorted(glob.glob(sys.argv[1] + '/*.png')); c = int(sys.argv[3]) if len(sys.argv) > 3 else 5; s = int(sys.argv[4]) if len(sys.argv) > 4 else 400
im = Image.new('RGB', (c * s, -(-len(fs) // c) * s), (34, 37, 43)); d = ImageDraw.Draw(im)
f = ImageFont.truetype(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'fonts', 'DejaVuSans.ttf'), 14)
for i, p in enumerate(fs):
    im.paste(Image.open(p).convert('RGB').resize((s, s), Image.LANCZOS), (i % c * s, i // c * s)); d.text((i % c * s + 8, i // c * s + 6), os.path.basename(p)[:-4], font=f, fill=(230, 232, 235))
im.save(sys.argv[2], quality=88)
