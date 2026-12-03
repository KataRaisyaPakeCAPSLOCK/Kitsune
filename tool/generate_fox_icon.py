from pathlib import Path
from PIL import Image, ImageDraw

root = Path(__file__).resolve().parents[1]
size = 512
scale = 4
image = Image.new('RGBA', (size * scale, size * scale), (13, 11, 19, 255))
draw = ImageDraw.Draw(image)
def poly(points, fill):
    draw.polygon([(int(x * scale), int(y * scale)) for x, y in points], fill=fill)
def ellipse(box, fill):
    draw.ellipse(tuple(int(x * scale) for x in box), fill=fill)

# Soft circular badge and bold, readable fox mask silhouette.
ellipse((38, 38, 474, 474), (35, 25, 48, 255))
ellipse((52, 52, 460, 460), (242, 111, 151, 255))
poly([(101, 211), (115, 91), (220, 167), (256, 150), (292, 167), (397, 91), (411, 211), (394, 307), (351, 371), (256, 430), (161, 371), (118, 307)], (255, 229, 215, 255))
poly([(101, 211), (115, 91), (220, 167), (256, 150), (256, 430), (161, 371), (118, 307)], (255, 139, 91, 255))
poly([(411, 211), (397, 91), (292, 167), (256, 150), (256, 430), (351, 371), (394, 307)], (255, 139, 91, 255))
# Inner ears, cream cheeks, and muzzle.
poly([(145, 145), (194, 180), (153, 221)], (255, 222, 210, 255))
poly([(367, 145), (318, 180), (359, 221)], (255, 222, 210, 255))
poly([(139, 238), (220, 221), (244, 266), (193, 289)], (255, 247, 238, 255))
poly([(373, 238), (292, 221), (268, 266), (319, 289)], (255, 247, 238, 255))
ellipse((229, 263, 283, 312), (255, 247, 238, 255))
# Eyes and nose.
ellipse((185, 245, 218, 277), (42, 29, 50, 255))
ellipse((294, 245, 327, 277), (42, 29, 50, 255))
ellipse((241, 288, 271, 309), (42, 29, 50, 255))
# highlight glints
ellipse((194, 250, 202, 258), (255, 255, 255, 255))
ellipse((303, 250, 311, 258), (255, 255, 255, 255))
image = image.resize((size, size), Image.Resampling.LANCZOS)
asset = root / 'assets' / 'images' / 'kitsune_fox.png'
asset.parent.mkdir(parents=True, exist_ok=True)
image.save(asset)
for density, pixels in [('mdpi', 48), ('hdpi', 72), ('xhdpi', 96), ('xxhdpi', 144), ('xxxhdpi', 192)]:
    target = root / 'android' / 'app' / 'src' / 'main' / 'res' / f'mipmap-{density}' / 'ic_launcher.png'
    target.parent.mkdir(parents=True, exist_ok=True)
    image.resize((pixels, pixels), Image.Resampling.LANCZOS).save(target)
print(f'Wrote {asset} and launcher PNGs in five Android densities')
