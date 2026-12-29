import sys; from PIL import Image
out, cols, w, *f = sys.argv[1:]; cols, w = int(cols), int(w)
s = Image.new('RGB', (cols * w, -(-len(f) // cols) * w))
for i, x in enumerate(f):
    try: s.paste(Image.open(f'r/{x}.png').convert('RGB').resize((w, w), Image.LANCZOS), (i % cols * w, i // cols * w))
    except Exception as e: print('no', x)
s.save(out, quality=90)
