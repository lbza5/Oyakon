#!/usr/bin/env python3
"""OYAKON identity: an original high-resolution, glass-inspired O + Play emblem.

Designed for iPhone's small icon scale: single dominant circular silhouette,
high contrast play symbol and restrained iridescent light. No third-party IP.
Generates opaque 1024x1024 app icon and 512x512 in-app/splash mark.
"""
from pathlib import Path
import json
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[1]
N = 1024
Y, X = np.mgrid[:N, :N].astype(np.float32)

# Nearly-black graphite, warm amethyst aurora only near the top corners.
rgb = np.zeros((N, N, 3), dtype=np.float32)
rgb[:, :, :] = [10, 10, 20]
for cx, cy, radius, color, strength in [
    (800, 95, 815, (95, 63, 151), .67),
    (130, 840, 760, (44, 47, 105), .52),
    (590, 520, 610, (34, 28, 63), .42),
]:
    distance = ((X-cx)**2 + (Y-cy)**2)/(radius**2)
    alpha = np.maximum(0, 1-distance)**1.8 * strength
    rgb = rgb * (1-alpha[:, :, None]) + np.array(color)[None, None, :] * alpha[:, :, None]

icon = Image.fromarray(np.uint8(np.clip(rgb, 0, 255)), "RGB").convert("RGBA")

# Ambient glow underneath the emblem.
glow = Image.new("RGBA", (N, N))
gd = ImageDraw.Draw(glow)
gd.ellipse((165, 164, 855, 856), fill=(156, 111, 250, 100))
icon = Image.alpha_composite(icon, glow.filter(ImageFilter.GaussianBlur(92)))

# Sweeping satellite orbit, partially behind the O.
orbit_mask = Image.new("L", (N, N))
od = ImageDraw.Draw(orbit_mask)
od.ellipse((110, 331, 913, 714), outline=226, width=26)
orbit_mask = orbit_mask.rotate(-25, resample=Image.Resampling.BICUBIC, center=(512,512))
orbit_color = Image.new("RGBA", (N, N), (153, 144, 244, 0))
orbit_color.putalpha(orbit_mask.point(lambda a: int(a*.38)))
icon = Image.alpha_composite(icon, orbit_color)
arc_glow = Image.new("RGBA", (N,N), (159, 125, 255, 0))
arc_glow.putalpha(orbit_mask.filter(ImageFilter.GaussianBlur(22)).point(lambda a: int(a*.48)))
icon = Image.alpha_composite(icon, arc_glow)

# Thick frosted translucent O, rendered from a mask, color gradient and rim.
ring = Image.new("L", (N, N), 0)
rd = ImageDraw.Draw(ring)
rd.ellipse((239, 203, 784, 823), fill=255)
rd.ellipse((360, 326, 663, 700), fill=0)
ring = ring.rotate(-13, resample=Image.Resampling.BICUBIC, center=(512,512))
ring_glow = Image.new("RGBA", (N, N), (176, 125, 255, 0))
ring_glow.putalpha(ring.filter(ImageFilter.GaussianBlur(39)).point(lambda a:int(a*.58)))
icon = Image.alpha_composite(icon, ring_glow)

# Pearl gradient: light silver upper-left, iris/lilac at the lower right.
xnorm = (X/N)
ynorm = (Y/N)
blend = np.clip(.26*xnorm + .76*ynorm, 0, 1)
pearl = np.array([249., 249., 255.])
iris = np.array([155., 130., 249.])
colors = pearl[None,None,:]*(1-blend[:,:,None]) + iris[None,None,:]*blend[:,:,None]
ring_layer = Image.fromarray(np.uint8(colors), "RGB").convert("RGBA")
ring_layer.putalpha(ring)
icon = Image.alpha_composite(icon, ring_layer)

# Metallic rim catches.
rim = Image.new("RGBA",(N,N))
r = ImageDraw.Draw(rim)
r.arc((236,199,786,828),start=196,end=325,fill=(253,246,255,190),width=10)
r.arc((239,202,784,823),start=10,end=103,fill=(224,160,255,115),width=11)
icon = Image.alpha_composite(icon,rim)

# Optical center has one bright play glyph—no tiny intricate details.
play_mask = Image.new("L",(N,N))
d = ImageDraw.Draw(play_mask)
d.rounded_rectangle((414,418,617,631), radius=66, fill=30)
d.polygon([(469,455),(469,598),(580,527)], fill=255)
play_glow = Image.new("RGBA", (N,N), (242, 147, 240, 0))
play_glow.putalpha(play_mask.filter(ImageFilter.GaussianBlur(26)).point(lambda a:int(a*.42)))
icon = Image.alpha_composite(icon,play_glow)
play = Image.new("RGBA",(N,N),(250,239,255,0))
play.putalpha(play_mask)
icon = Image.alpha_composite(icon,play)

# A restrained highlight, legible at 60×60.
spark = Image.new("RGBA",(N,N))
sd = ImageDraw.Draw(spark)
sd.ellipse((793,194,806,207),fill=(242,220,255,230))
sd.ellipse((822,233,829,240),fill=(228,204,255,160))
icon = Image.alpha_composite(icon,spark)

icon = icon.convert("RGB")
folder = ROOT / "AniArabic" / "Assets.xcassets"
app = folder / "AppIcon.appiconset"
app.mkdir(parents=True, exist_ok=True)
icon.save(app / "AppIcon.png", optimize=True)
(app / "Contents.json").write_text(json.dumps({
    "images":[{"filename":"AppIcon.png","idiom":"universal","platform":"ios","size":"1024x1024"}],
    "info":{"author":"xcode","version":1}
},indent=2), encoding="utf-8")

mark = folder / "BrandMark.imageset"
mark.mkdir(parents=True,exist_ok=True)
icon.resize((512,512),Image.Resampling.LANCZOS).save(mark/"BrandMark.png",optimize=True)
(mark/"Contents.json").write_text(json.dumps({
    "images":[{"filename":"BrandMark.png","idiom":"universal"}],
    "info":{"author":"xcode","version":1}
},indent=2),encoding="utf-8")
print("OYAKON: generated 1024px AppIcon and 512px BrandMark.")
