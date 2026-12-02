# -*- coding: utf-8 -*-
"""生成网页版（PWA）图标与 iOS 启动图（开发辅助脚本，不参与 App 打包）。

输出：
- web/icons/Icon-192.png / Icon-512.png                      应用图标（普通）
- web/icons/Icon-maskable-192.png / Icon-maskable-512.png    可被系统裁剪成任意形状
- web/icons/apple-touch-icon-180.png                         iOS 添加到主屏幕图标
- web/favicon.png                                            浏览器标签页图标
- web/splash/*.png                                           iPad 启动图（竖屏 + 横屏）

图片全部由 assets/branding/app_icon.png 缩放而来，改图标只要换这张源图再跑一次：
    python tools/make_web_icons.py
"""
import os

from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "assets", "branding", "app_icon.png")
ICON_DIR = os.path.join(ROOT, "web", "icons")
SPLASH_DIR = os.path.join(ROOT, "web", "splash")

BG = (255, 251, 245, 255)      # AppColors.bg
INK = (43, 42, 61, 255)        # AppColors.ink
ORANGE = (255, 138, 61, 255)   # AppColors.orange

# iPad 常见尺寸（物理像素，竖屏）+ 设备信息，用于生成启动图与 media 查询。
# (宽, 高, CSS 宽, CSS 高, 像素比, 机型说明)
IPAD_SIZES = [
    (1488, 2266, 744, 1133, 2, "iPad mini 8.3"),
    (1620, 2160, 810, 1080, 2, "iPad 10.2"),
    (1640, 2360, 820, 1180, 2, "iPad Air 10.9"),
    (1668, 2388, 834, 1194, 2, "iPad Pro 11"),
    (2048, 2732, 1024, 1366, 2, "iPad Pro 12.9"),
]

CJK_FONTS = [
    r"C:\Windows\Fonts\msyhbd.ttc",   # 微软雅黑 Bold
    r"C:\Windows\Fonts\msyh.ttc",
    r"C:\Windows\Fonts\simhei.ttf",
]


def load_font(size):
    for path in CJK_FONTS:
        if os.path.exists(path):
            try:
                return ImageFont.truetype(path, size)
            except OSError:
                continue
    return None


def rounded_icon(source, size, radius_ratio=0.225):
    """按 iOS 圆角比例裁一张图标，避免启动图上出现生硬的直角方块。"""
    icon = source.resize((size, size), Image.LANCZOS).convert("RGBA")
    mask = Image.new("L", (size, size), 0)
    ImageDraw.Draw(mask).rounded_rectangle(
        [(0, 0), (size - 1, size - 1)], radius=int(size * radius_ratio), fill=255
    )
    icon.putalpha(mask)
    return icon


def write_icons(source):
    os.makedirs(ICON_DIR, exist_ok=True)
    # 图标本身是满幅渐变方图，直接缩放即可：圆角与安全区交给系统裁剪。
    for name, size in [
        ("Icon-192.png", 192),
        ("Icon-512.png", 512),
        ("Icon-maskable-192.png", 192),
        ("Icon-maskable-512.png", 512),
        ("apple-touch-icon-180.png", 180),
    ]:
        source.resize((size, size), Image.LANCZOS).save(os.path.join(ICON_DIR, name))
    # 标签页图标：圆角更好看
    rounded_icon(source, 64).save(os.path.join(ROOT, "web", "favicon.png"))
    print("icons ->", ICON_DIR)


def write_splash(source):
    os.makedirs(SPLASH_DIR, exist_ok=True)
    title_font = load_font(64)
    sub_font = load_font(30)

    for width, height, _, _, _, _ in IPAD_SIZES:
        for orientation, (w, h) in {
            "portrait": (width, height),
            "landscape": (height, width),
        }.items():
            canvas = Image.new("RGBA", (w, h), BG)
            icon_size = int(min(w, h) * 0.28)
            icon = rounded_icon(source, icon_size)
            x = (w - icon_size) // 2
            y = int(h * 0.34) - icon_size // 2
            canvas.alpha_composite(icon, (x, y))

            draw = ImageDraw.Draw(canvas)
            if title_font is not None:
                title = "英语幼儿乐园"
                box = draw.textbbox((0, 0), title, font=title_font)
                draw.text(
                    ((w - (box[2] - box[0])) / 2, y + icon_size + int(h * 0.05)),
                    title,
                    font=title_font,
                    fill=INK,
                )
            if sub_font is not None:
                sub = "English Paradise · 每天 20 分钟"
                box = draw.textbbox((0, 0), sub, font=sub_font)
                draw.text(
                    (
                        (w - (box[2] - box[0])) / 2,
                        y + icon_size + int(h * 0.05) + 86,
                    ),
                    sub,
                    font=sub_font,
                    fill=(138, 135, 156, 255),
                )

            name = f"{w}x{h}.png"
            canvas.convert("RGB").save(os.path.join(SPLASH_DIR, name), optimize=True)
    print("splash ->", SPLASH_DIR)


def main():
    if not os.path.exists(SRC):
        raise SystemExit(f"找不到源图标：{SRC}")
    source = Image.open(SRC).convert("RGB")
    write_icons(source)
    write_splash(source)


if __name__ == "__main__":
    main()
