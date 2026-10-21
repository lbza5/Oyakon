"""Package the original Sakura O artwork into Apple's asset catalog."""
import json
from pathlib import Path
from PIL import Image

root = Path(__file__).resolve().parents[1]
source = Image.open(root / "Branding/oyakon-sakura.jpg").convert("RGB")
assets = root / "AniArabic/Assets.xcassets"
icon = assets / "AppIcon.appiconset"
mark = assets / "BrandMark.imageset"
icon.mkdir(parents=True, exist_ok=True)
mark.mkdir(parents=True, exist_ok=True)
source.resize((1024, 1024), Image.Resampling.LANCZOS).save(icon / "AppIcon.png")
source.resize((512, 512), Image.Resampling.LANCZOS).save(mark / "BrandMark.png")
(icon / "Contents.json").write_text(json.dumps({
    "images": [{"filename": "AppIcon.png", "idiom": "universal",
                "platform": "ios", "size": "1024x1024"}],
    "info": {"author": "xcode", "version": 1}
}, indent=2))
(mark / "Contents.json").write_text(json.dumps({
    "images": [{"filename": "BrandMark.png", "idiom": "universal"}],
    "info": {"author": "xcode", "version": 1}
}, indent=2))
print("Prepared original OYAKON Sakura icon (1024px RGB) and brand mark")
