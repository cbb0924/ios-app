"""生成「小笼包」App 图标（1024x1024，RGB 不透明）。

用法：python scripts/make_icon.py
输入：scripts/icon_source.png（小笼包原图）
输出：Aurora/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png
"""

from __future__ import annotations

import os

from PIL import Image

SIZE = 1024
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SOURCE = os.path.join(ROOT, "scripts", "icon_source.png")
OUT_DIR = os.path.join(
    ROOT, "Aurora", "Resources", "Assets.xcassets", "AppIcon.appiconset"
)
OUT_FILE = os.path.join(OUT_DIR, "AppIcon-1024.png")


def main() -> None:
    os.makedirs(OUT_DIR, exist_ok=True)
    image = Image.open(SOURCE).convert("RGB")
    if image.size != (SIZE, SIZE):
        image = image.resize((SIZE, SIZE), Image.LANCZOS)
    image.save(OUT_FILE, "PNG")
    print("saved:", OUT_FILE, image.size)


if __name__ == "__main__":
    main()
