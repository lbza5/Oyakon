#!/usr/bin/env python3
"""Generate crisp, opaque iOS AppIcon + splash mark from a repeatable vector-like source.

Colors: midnight #071020, arctic aqua #54e8dc and subtle iris.
No anime characters, copyrighted logos, remote downloads or external images.
"""
from pathlib import Path
import json
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[1]
N = 1024
Y, X = np.mgrid[0:N, 0:N].astype(np.float32)
background = np.zeros((N, N, 3), dtype=np.float32)
background[:, :, :] = (7, 14, 30)

for cx, cy, radius, color, strength in [
    (830, 180, 660, (46, 68, 127), .63),
    (220, 840, 570, (5, 80, 96), .37),
    (525, 490, 530, (30, 33, 71), .25)
]:
    dist = ((X - cx) ** 2 + (Y - cy) ** 2) / (radius * radius)
    weight = np.maximum(0, 1 - dist) ** 1.7 * strength
    background = background * (1 - weight[:, :, None]) + np.array(color)[None, None, :] * weight[:, :, None]

image = Image.fromarray(np.uint8(np.clip(background, 0, 255)), "RGB").convert("RGBA")

orbit = Image.new("RGBA", (N, N))
od = ImageDraw.Draw(orbit)
od.arc((143, 215, 890, 835), start=206, end=470, fill=(79, 211, 218, 102), width=17)
image = Image.alpha_composite(image, orbit.filter(ImageFilter.GaussianBlur(21)))
image = Image.alpha_composite(image, orbit)

letter = Image.new("L", (N, N), 0)
ld = ImageDraw.Draw(letter)
ld.polygon([(455, 191), (555, 191), (862, 811), (718, 811), (507, 378), (305, 811), (160, 811)], fill=255)
ld.polygon([(334, 620), (687, 620), (736, 722), (289, 722)], fill=255)
ld.polygon([(505, 473), (579, 606), (438, 606)], fill=0)
letter = letter.filter(ImageFilter.GaussianBlur(.8))

glow = Image.new("RGBA", (N, N), (66, 240, 221, 0))
glow.putalpha(letter.filter(ImageFilter.GaussianBlur(31)).point(lambda a: int(a * .52)))
image = Image.alpha_composite(image, glow)

w = ((X - 240) / 620).clip(0, 1)
v = ((Y - 150) / 720).clip(0, 1)
alabaster = np.array([241, 252, 255])[None, None, :]
teal = np.array([123, 228, 239])[None, None, :]
iris = np.array([155, 166, 253])[None, None, :]
colors = alabaster * (1 - v[:, :, None] * .52) + teal * (v[:, :, None] * .52)
colors = colors * (1 - w[:, :, None] * .38) + iris * (w[:, :, None] * .38)
gradient = Image.fromarray(np.uint8(np.clip(colors, 0, 255)), "RGB").convert("RGBA")
gradient.putalpha(letter)
image = Image.alpha_composite(image, gradient)

play = Image.new("RGBA", (N, N), (0, 0, 0, 0))
pd = ImageDraw.Draw(play)
pd.rounded_rectangle((438, 513, 563, 632), radius=34, fill=(9, 29, 45, 230))
pd.polygon([(477, 534), (477, 608), (538, 572)], fill=(66, 234, 214, 255))
image = Image.alpha_composite(image, play)

aura = Image.new("RGBA", (N, N), (0, 0, 0, 0))
ad = ImageDraw.Draw(aura)
ad.arc((175, 195, 844, 858), start=210, end=300, fill=(163, 159, 255, 160), width=10)
image = Image.alpha_composite(image, aura)
image = image.convert("RGB")

icons = ROOT / "AniArabic/Assets.xcassets/AppIcon.appiconset"
icons.mkdir(parents=True, exist_ok=True)
image.save(icons / "AppIcon.png", optimize=True)
(icons / "Contents.json").write_text(json.dumps({
    "images": [{"filename": "AppIcon.png", "idiom": "universal", "platform": "ios", "size": "1024x1024"}],
    "info": {"author": "xcode", "version": 1}
}, indent=2))

splash = ROOT / "AniArabic/Assets.xcassets/BrandMark.imageset"
splash.mkdir(parents=True, exist_ok=True)
image.resize((512, 512), Image.Resampling.LANCZOS).save(splash / "BrandMark.png", optimize=True)
(splash / "Contents.json").write_text(json.dumps({
    "images": [{"filename": "BrandMark.png", "idiom": "universal"}],
    "info": {"author": "xcode", "version": 1}
}, indent=2))
print("Generated Anilandar AppIcon (1024px) and BrandMark (512px)")
