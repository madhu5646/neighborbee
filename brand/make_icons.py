"""Builds every NeighborBee icon from the logo image in brand/ (the newest .png/.jpg/.jpeg there).
Writes to the repo root: icon-192.png, icon-512.png, maskable-512.png, apple-touch-icon.png,
logo-mark.png (header), logo.png (full logo with name), favicon.ico, favicon-48.png
and og-image.png (1200x630 link preview). Run: python brand/make_icons.py"""
import glob, os
import numpy as np
from PIL import Image, ImageDraw

here = os.path.dirname(os.path.abspath(__file__))
root = os.path.dirname(here)
srcs = [f for f in glob.glob(os.path.join(here, "*")) if f.lower().endswith((".png", ".jpg", ".jpeg"))]
if not srcs:
    raise SystemExit("No logo image in brand/")
src_path = os.environ.get("LOGO") and os.path.join(root, os.environ["LOGO"])
if not src_path or not os.path.exists(src_path):
    src_path = max(srcs, key=os.path.getmtime)
src = Image.open(src_path).convert("RGB")
print("logo:", os.path.basename(src_path), src.size)

a = np.asarray(src).astype(int)
bg = tuple(int(v) for v in np.median(np.concatenate([a[:8, :8].reshape(-1, 3), a[:8, -8:].reshape(-1, 3)]), axis=0))
diff = np.abs(a - np.array(bg)).sum(axis=2) > 60
rows = diff.sum(axis=1)
ys, xs = np.where(diff)
top, bottom = ys.min(), ys.max()
# the emblem ends at the first empty row band in the lower half (the company name sits below it)
cut = bottom + 1
for y in range(top + (bottom - top) // 2, bottom):
    if rows[y:y + 6].sum() == 0:
        cut = y
        break
ey, ex = np.where(diff[:cut])
emblem = src.crop((ex.min(), ey.min(), ex.max() + 1, ey.max() + 1))
full = src.crop((max(xs.min() - 40, 0), max(top - 40, 0), min(xs.max() + 41, src.width), min(bottom + 41, src.height)))

def square(img, size, fill):
    c = Image.new("RGB", (size, size), bg)
    s = fill * size / max(img.size)
    im = img.resize((round(img.width * s), round(img.height * s)), Image.LANCZOS)
    c.paste(im, ((size - im.width) // 2, (size - im.height) // 2))
    return c

def save(img, name, colors=128):
    img.quantize(colors=colors, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.FLOYDSTEINBERG).save(os.path.join(root, name), optimize=True)

big = square(emblem, 1024, 0.78)
save(big.resize((512, 512), Image.LANCZOS), "icon-512.png")
save(big.resize((192, 192), Image.LANCZOS), "icon-192.png")
save(big.resize((180, 180), Image.LANCZOS), "apple-touch-icon.png")
save(square(emblem, 512, 0.60), "maskable-512.png")
mark = square(emblem, 96, 0.82).convert("RGBA")
mask = Image.new("L", (96, 96), 0)
ImageDraw.Draw(mask).rounded_rectangle((0, 0, 95, 95), radius=22, fill=255)
mark.putalpha(mask)
mark.save(os.path.join(root, "logo-mark.png"), optimize=True)
full.thumbnail((800, 800), Image.LANCZOS)
save(full, "logo.png", 96)
# favicons for browsers and Google Search (multiples of 48px), and a share-preview image
fav = square(emblem, 256, 0.86)
fav.save(os.path.join(root, "favicon.ico"), sizes=[(16, 16), (32, 32), (48, 48)])
save(fav.resize((48, 48), Image.LANCZOS), "favicon-48.png")
og = Image.new("RGB", (1200, 630), bg)
art = full.copy()
art.thumbnail((560, 560), Image.LANCZOS)
og.paste(art, ((1200 - art.width) // 2, (630 - art.height) // 2))
save(og, "og-image.png", 96)
with open(os.path.join(here, "background.txt"), "w") as f:
    f.write("#%02X%02X%02X\n" % bg)
print("icons written; background", "#%02X%02X%02X" % bg)
