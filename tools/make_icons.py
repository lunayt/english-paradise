# -*- coding: utf-8 -*-
"""生成 App 图标（开发辅助脚本，不参与 App 打包）。

输出：
- assets/branding/app_icon.png                1024×1024 预览 / 启动页
- android/.../mipmap-*/ic_launcher.png        传统图标
- android/.../mipmap-*/ic_launcher_foreground.png + mipmap-anydpi-v26 XML
- ios/Runner/Assets.xcassets/AppIcon.appiconset/*.png + Contents.json

用法：python tools/make_icons.py
"""
import json
import math
import os

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SIZE = 1024
FONT_PATH = r"C:\Windows\Fonts\ARLRDBD.TTF"  # Arial Rounded MT Bold
NAVY = (43, 42, 61, 255)
ORANGE = (255, 138, 61)
YELLOW = (255, 197, 61)
BLUE = (74, 158, 255)
GREEN = (47, 191, 113)


def vertical_gradient(size, top, bottom):
    img = Image.new("RGB", (size, size), top)
    draw = ImageDraw.Draw(img)
    for y in range(size):
        t = y / (size - 1)
        color = tuple(int(top[i] + (bottom[i] - top[i]) * t) for i in range(3))
        draw.line([(0, y), (size, y)], fill=color)
    return img


def radial_glow(size, center, radius, color, alpha):
    layer = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    draw = ImageDraw.Draw(layer)
    steps = 24
    for i in range(steps, 0, -1):
        r = max(1, int(radius * i / steps))
        a = int(alpha * (1 - i / steps) ** 1.5)
        draw.ellipse(
            [center[0] - r, center[1] - r, center[0] + r, center[1] + r],
            fill=(color[0], color[1], color[2], a),
        )
    return layer


def sparkle(draw, center, radius, color):
    """四角星，儿童贴纸感。"""
    cx, cy = center
    points = []
    for i in range(8):
        angle = math.pi / 4 * i - math.pi / 2
        r = radius if i % 2 == 0 else radius * 0.28
        points.append((cx + math.cos(angle) * r, cy + math.sin(angle) * r))
    draw.polygon(points, fill=color)


def build_card_layer(size=SIZE):
    """白色贴纸卡片（含文字、圆点、星星），透明背景。"""
    card = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    card_draw = ImageDraw.Draw(card)
    margin = int(size * 0.165)
    card_draw.rounded_rectangle(
        [margin, int(size * 0.185), size - margin, size - int(size * 0.165)],
        radius=int(size * 0.185),
        fill=(255, 255, 255, 255),
    )

    font_size = int(size * 0.30)
    font = ImageFont.truetype(FONT_PATH, font_size)
    text = "ABC"
    bbox = card_draw.textbbox((0, 0), text, font=font)
    text_w = bbox[2] - bbox[0]
    text_h = bbox[3] - bbox[1]
    text_x = (size - text_w) / 2 - bbox[0]
    text_y = int(size * 0.44) - text_h / 2 - bbox[1]
    card_draw.text((text_x, text_y), text, font=font, fill=NAVY)

    # 三个彩色圆点，暗示「五颜六色的频道」。
    dot_y = int(size * 0.645)
    dot_r = int(size * 0.026)
    gap = int(size * 0.105)
    for i, color in enumerate((ORANGE, BLUE, GREEN)):
        cx = size // 2 + (i - 1) * gap
        card_draw.ellipse(
            [cx - dot_r, dot_y - dot_r, cx + dot_r, dot_y + dot_r], fill=color
        )

    # 右上角小星星，贴在卡片外侧。
    sparkle(
        card_draw,
        (int(size * 0.81), int(size * 0.15)),
        int(size * 0.055),
        (255, 228, 138, 255),
    )

    return card.rotate(-4, resample=Image.BICUBIC, center=(size // 2, size // 2))


def build_icon(size=SIZE):
    base = vertical_gradient(size, (255, 176, 103), (255, 112, 78)).convert("RGBA")

    # 左上、右下柔光，避免纯色平板。
    base = Image.alpha_composite(
        base,
        radial_glow(
            size,
            (int(size * 0.18), int(size * 0.12)),
            int(size * 0.65),
            (255, 235, 200),
            120,
        ),
    )
    base = Image.alpha_composite(
        base,
        radial_glow(
            size,
            (int(size * 0.9), int(size * 0.92)),
            int(size * 0.7),
            (255, 120, 60),
            90,
        ),
    )

    rotated = build_card_layer(size)
    shadow = rotated.filter(ImageFilter.GaussianBlur(int(size * 0.035)))
    shadow_alpha = shadow.split()[3].point(lambda a: int(a * 0.35))
    shadow.putalpha(shadow_alpha)
    shadow_layer = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    shadow_layer.paste((120, 40, 10, 255), (0, 0), shadow)

    result = Image.alpha_composite(base, shadow_layer)
    result = Image.alpha_composite(result, rotated)
    return result


def build_foreground(size=SIZE):
    """Android 自适应图标前景：透明底，卡片缩到安全区内。"""
    card = build_card_layer(size)
    scaled = card.resize((int(size * 0.86), int(size * 0.86)), Image.LANCZOS)
    fg = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    fg.paste(scaled, ((size - scaled.width) // 2, (size - scaled.height) // 2), scaled)
    return fg


def save_android(icon, foreground):
    res_root = os.path.join(ROOT, "android", "app", "src", "main", "res")
    if not os.path.isdir(res_root):
        print("[skip] Android res 目录不存在")
        return
    sizes = {
        "mipmap-mdpi": 48,
        "mipmap-hdpi": 72,
        "mipmap-xhdpi": 96,
        "mipmap-xxhdpi": 144,
        "mipmap-xxxhdpi": 192,
    }
    for folder, px in sizes.items():
        out_dir = os.path.join(res_root, folder)
        if not os.path.isdir(out_dir):
            continue
        icon.resize((px, px), Image.LANCZOS).convert("RGB").save(
            os.path.join(out_dir, "ic_launcher.png")
        )
        # 自适应图标前景标准尺寸 108dp，按 2.25 倍像素生成。
        fg_px = int(px * 2.25)
        foreground.resize((fg_px, fg_px), Image.LANCZOS).save(
            os.path.join(out_dir, "ic_launcher_foreground.png")
        )

    anydpi = os.path.join(res_root, "mipmap-anydpi-v26")
    os.makedirs(anydpi, exist_ok=True)
    with open(os.path.join(anydpi, "ic_launcher.xml"), "w", encoding="utf-8") as fh:
        fh.write(
            '<?xml version="1.0" encoding="utf-8"?>\n'
            '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
            '    <background android:drawable="@drawable/ic_launcher_background" />\n'
            '    <foreground android:drawable="@mipmap/ic_launcher_foreground" />\n'
            "</adaptive-icon>\n"
        )

    drawable = os.path.join(res_root, "drawable")
    os.makedirs(drawable, exist_ok=True)
    with open(
        os.path.join(drawable, "ic_launcher_background.xml"), "w", encoding="utf-8"
    ) as fh:
        fh.write(
            '<?xml version="1.0" encoding="utf-8"?>\n'
            '<shape xmlns:android="http://schemas.android.com/apk/res/android"\n'
            '    android:shape="rectangle">\n'
            "    <gradient\n"
            '        android:startColor="#FFB067"\n'
            '        android:endColor="#FF704E"\n'
            '        android:angle="315" />\n'
            "</shape>\n"
        )
    print("[ok] Android icons")


def save_ios(icon):
    icon_dir = os.path.join(
        ROOT, "ios", "Runner", "Assets.xcassets", "AppIcon.appiconset"
    )
    if not os.path.isdir(icon_dir):
        print("[skip] iOS AppIcon 目录不存在")
        return
    specs = [
        ("Icon-App-20x20@1x.png", 20, "20x20", "1x"),
        ("Icon-App-20x20@2x.png", 40, "20x20", "2x"),
        ("Icon-App-20x20@3x.png", 60, "20x20", "3x"),
        ("Icon-App-29x29@1x.png", 29, "29x29", "1x"),
        ("Icon-App-29x29@2x.png", 58, "29x29", "2x"),
        ("Icon-App-29x29@3x.png", 87, "29x29", "3x"),
        ("Icon-App-40x40@1x.png", 40, "40x40", "1x"),
        ("Icon-App-40x40@2x.png", 80, "40x40", "2x"),
        ("Icon-App-40x40@3x.png", 120, "40x40", "3x"),
        ("Icon-App-60x60@2x.png", 120, "60x60", "2x"),
        ("Icon-App-60x60@3x.png", 180, "60x60", "3x"),
        ("Icon-App-76x76@1x.png", 76, "76x76", "1x"),
        ("Icon-App-76x76@2x.png", 152, "76x76", "2x"),
        ("Icon-App-83.5x83.5@2x.png", 167, "83.5x83.5", "2x"),
        ("Icon-App-1024x1024@1x.png", 1024, "1024x1024", "1x"),
    ]
    images = []
    for name, px, size_text, scale in specs:
        icon.resize((px, px), Image.LANCZOS).convert("RGB").save(
            os.path.join(icon_dir, name)
        )
        images.append(
            {"size": size_text, "idiom": "universal", "filename": name, "scale": scale}
        )
    contents = {"images": images, "info": {"version": 1, "author": "xcode"}}
    with open(os.path.join(icon_dir, "Contents.json"), "w", encoding="utf-8") as fh:
        json.dump(contents, fh, ensure_ascii=False, indent=2)
    print("[ok] iOS icons")


def main():
    os.makedirs(os.path.join(ROOT, "assets", "branding"), exist_ok=True)
    icon = build_icon()
    foreground = build_foreground()
    icon.convert("RGB").save(os.path.join(ROOT, "assets", "branding", "app_icon.png"))
    save_android(icon, foreground)
    save_ios(icon)
    print("done")


if __name__ == "__main__":
    main()
