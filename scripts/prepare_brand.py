"""Reconstruct the user's dragon O logo and a blurred cinematic anime splash.

The uploaded O logo was converted losslessly to a high-resolution silhouette mask.
The low-resolution splash is intentionally blurred before upscaling, reducing memory
pressure and making text overlays readable on different iPhone screen sizes.
"""
from pathlib import Path
import base64
import json
import math
import zlib

from PIL import Image, ImageDraw, ImageFilter

root = Path(__file__).resolve().parents[1]
branding = root / "Branding"
assets = root / "AniArabic/Assets.xcassets"
icon = assets / "AppIcon.appiconset"
mark = assets / "BrandMark.imageset"
intro = assets / "LaunchArtwork.imageset"
for directory in (icon, mark, intro):
    directory.mkdir(parents=True, exist_ok=True)

# The silhouette is derived from the EXACT dragon artwork provided by the user.
packed = zlib.decompress(base64.b64decode((branding / "dragon-mask-512.b64").read_text().strip()))
if len(packed) != 512 * 512 // 8:
    raise ValueError("Dragon mask corrupted")
dragon_mask = Image.frombytes("1", (512, 512), packed).convert("L")
dragon_mask = dragon_mask.resize((1024, 1024), Image.Resampling.LANCZOS)
# Cream-white dragon over a deep burgundy atmosphere, matching the reference icon.
background = Image.new("RGB", (1024, 1024), (31, 0, 12))
glow = Image.new("RGBA", (1024, 1024), (0, 0, 0, 0))
d = ImageDraw.Draw(glow)
d.ellipse((85, 70, 960, 1000), fill=(120, 0, 30, 120))
glow = glow.filter(ImageFilter.GaussianBlur(210))
background = Image.alpha_composite(background.convert("RGBA"), glow)
cream = Image.new("RGBA", (1024, 1024), (255, 248, 231, 0))
cream.putalpha(dragon_mask)
background = Image.alpha_composite(background, cream).convert("RGB")
background.save(icon / "AppIcon.png", optimize=True)
background.resize((512, 512), Image.Resampling.LANCZOS).save(
    mark / "BrandMark.png", optimize=True
)

# Original anime-style character and moonlit city generated for this splash.
raw_art = base64.b64decode((branding / "splash-anime-blur.b64").read_text().strip())
import io
art = Image.open(io.BytesIO(raw_art)).convert("RGB")
art = art.resize((768, 1152), Image.Resampling.LANCZOS)
art = art.filter(ImageFilter.GaussianBlur(9))
art.save(intro / "LaunchArtwork.jpg", quality=85, optimize=True)

def catalog(directory, filename):
    (directory / "Contents.json").write_text(json.dumps({
        "images": [{"filename": filename, "idiom": "universal"}],
        "info": {"author": "xcode", "version": 1}
    }, indent=2))

(icon / "Contents.json").write_text(json.dumps({
    "images": [{"filename": "AppIcon.png", "idiom": "universal",
                "platform": "ios", "size": "1024x1024"}],
    "info": {"author": "xcode", "version": 1}
}, indent=2))
catalog(mark, "BrandMark.png")
catalog(intro, "LaunchArtwork.jpg")
print("OYAKON: user dragon icon (1024), brand mark (512), blurred anime intro generated")
