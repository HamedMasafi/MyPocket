"""Regenerate MyPocket launcher icons. Requires Pillow."""
from pathlib import Path
import json
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
SIZE = 1024


def artwork():
    image = Image.new("RGB", (SIZE, SIZE))
    pixels = image.load()
    for y in range(SIZE):
        for x in range(SIZE):
            t = (x + y) / (2 * SIZE)
            pixels[x, y] = (int(48 + 48 * t), int(38 + 72 * t), int(109 + 45 * t))
    draw = ImageDraw.Draw(image)
    draw.rounded_rectangle((234, 300, 790, 710), radius=75, fill="#ffffff")
    draw.rounded_rectangle((270, 260, 730, 390), radius=52, fill="#e2ddff")
    draw.rounded_rectangle((234, 330, 790, 710), radius=65, fill="#ffffff")
    draw.rounded_rectangle((610, 445, 830, 584), radius=48, fill="#55d6ba")
    draw.ellipse((657, 488, 697, 528), fill="#30266d")
    return image


def main():
    source = artwork()
    android = ROOT / "android/app/src/main/res"
    for folder in android.glob("mipmap-*"):
        target = folder / "ic_launcher.png"
        if target.exists():
            size = Image.open(target).size
            mask = Image.new("L", (SIZE, SIZE))
            ImageDraw.Draw(mask).rounded_rectangle((0, 0, SIZE - 1, SIZE - 1),
                                                   radius=220, fill=255)
            icon = source.copy()
            icon.putalpha(mask)
            icon.resize(size, Image.Resampling.LANCZOS).save(target)
    ios = ROOT / "ios/Runner/Assets.xcassets/AppIcon.appiconset"
    for item in json.loads((ios / "Contents.json").read_text())["images"]:
        filename = item.get("filename")
        if filename:
            width = float(item["size"].split("x")[0])
            scale = float(item["scale"].removesuffix("x"))
            size = round(width * scale)
            source.resize((size, size), Image.Resampling.LANCZOS).save(ios / filename)


if __name__ == "__main__":
    main()
