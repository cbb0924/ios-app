"""生成 Aurora App 图标（1024x1024）。

用法：python scripts/make_icon.py
输出：Aurora/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png
"""

from __future__ import annotations

import math
import os

from PIL import Image, ImageDraw, ImageFilter, ImageFont

SIZE = 1024
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT_DIR = os.path.join(
    ROOT, "Aurora", "Resources", "Assets.xcassets", "AppIcon.appiconset"
)
OUT_FILE = os.path.join(OUT_DIR, "AppIcon-1024.png")


def lerp(a: float, b: float, t: float) -> float:
    return a + (b - a) * t


def lerp_color(c1, c2, t):
    return tuple(int(round(lerp(c1[i], c2[i], t))) for i in range(3))


def find_font(size: int) -> ImageFont.FreeTypeFont:
    candidates = [
        "C:/Windows/Fonts/segoeuib.ttf",
        "C:/Windows/Fonts/arialbd.ttf",
        "/System/Library/Fonts/Supplemental/Arial Bold.ttf",
        "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
    ]
    for path in candidates:
        if os.path.exists(path):
            return ImageFont.truetype(path, size)
    return ImageFont.load_default()


def build_background() -> Image.Image:
    """斜向渐变：靛蓝 -> 紫 -> 青绿点缀。"""
    top_left = (79, 70, 229)
    mid = (124, 108, 255)
    bottom_right = (46, 230, 197)

    img = Image.new("RGB", (SIZE, SIZE))
    pixels = img.load()
    for y in range(SIZE):
        for x in range(SIZE):
            t = (x + y) / (2 * SIZE - 2)
            if t < 0.62:
                color = lerp_color(top_left, mid, t / 0.62)
            else:
                color = lerp_color(mid, bottom_right, (t - 0.62) / 0.38)
            pixels[x, y] = color
    return img


def build_icon() -> Image.Image:
    base = build_background().convert("RGBA")

    # 柔和光斑
    glow = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    gd.ellipse((520, -230, 1280, 530), fill=(255, 255, 255, 70))
    gd.ellipse((-220, 560, 460, 1240), fill=(182, 255, 59, 60))
    glow = glow.filter(ImageFilter.GaussianBlur(150))
    base = Image.alpha_composite(base, glow)

    draw = ImageDraw.Draw(base)

    # 三枚同心弧环（象征多模块 / 灵动岛）
    center = SIZE // 2
    ring_specs = [
        (390, 34, (255, 255, 255, 40)),
        (310, 26, (255, 255, 255, 70)),
        (230, 20, (255, 255, 255, 105)),
    ]
    overlay = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    od = ImageDraw.Draw(overlay)
    for radius, width, color in ring_specs:
        box = (center - radius, center - radius, center + radius, center + radius)
        od.arc(box, start=-58, end=238, fill=color, width=width)
    base = Image.alpha_composite(base, overlay)

    # 中央字母 A
    draw = ImageDraw.Draw(base)
    font = find_font(520)
    text = "A"
    bbox = draw.textbbox((0, 0), text, font=font)
    tw, th = bbox[2] - bbox[0], bbox[3] - bbox[1]
    tx = center - tw / 2 - bbox[0]
    ty = center - th / 2 - bbox[1] - 8

    # 字母阴影
    shadow = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    sd = ImageDraw.Draw(shadow)
    sd.text((tx, ty + 18), text, font=font, fill=(23, 20, 80, 120))
    shadow = shadow.filter(ImageFilter.GaussianBlur(18))
    base = Image.alpha_composite(base, shadow)

    draw = ImageDraw.Draw(base)
    draw.text((tx, ty), text, font=font, fill=(255, 255, 255, 255))

    # 字母右下角的小圆点（呼应模块配色）
    dot_r = 28
    dot_cx, dot_cy = center + 170, center + 178
    draw.ellipse(
        (dot_cx - dot_r, dot_cy - dot_r, dot_cx + dot_r, dot_cy + dot_r),
        fill=(182, 255, 59, 255),
    )

    return base.convert("RGB")


def main() -> None:
    os.makedirs(OUT_DIR, exist_ok=True)
    icon = build_icon()
    icon.save(OUT_FILE, "PNG")
    print("saved:", OUT_FILE, icon.size)


if __name__ == "__main__":
    main()
