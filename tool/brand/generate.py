#!/usr/bin/env python3
"""產生 App 圖示、啟動畫面圖形與 Google Play 素材（docs/02 §12）。

用法（在 repo 根目錄）：python3 tool/brand/generate.py
需要 Pillow：pip3 install pillow

設計與網站圖示 web/assets/icon.svg 相同：64×64 格線上的月曆加打勾。
所有圖形先以 4 倍大小繪製再縮小，讓邊緣平滑。
"""

from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
ANDROID = ROOT / "app/android/app/src"
IOS_ICONS = ROOT / "app/ios/Runner/Assets.xcassets/AppIcon.appiconset"
STORE = ROOT / "store/google-play"

BRAND = (0x2F, 0x6F, 0x73)  # 主色（App 主題的種子色），網站與商店素材使用
ANDROID_BRAND = (0x00, 0x69, 0x6E)  # Flutter 由種子色算出的主色，Android 圖示使用（docs/02 §12）
DEV = (0xC2, 0x67, 0x1F)  # dev flavor 圖示背景
WHITE = (255, 255, 255)
SS = 4  # 超取樣倍數

# Android 各密度相對 mdpi 的倍數
DENSITIES = {"mdpi": 1, "hdpi": 1.5, "xhdpi": 2, "xxhdpi": 3, "xxxhdpi": 4}

# 圖形在 64 格線上的外框（含線寬），用來置中與縮放
GLYPH_BOX = (12, 10, 52, 51)


def draw_glyph(draw, cx, cy, height, color):
    """在 (cx, cy) 置中畫月曆打勾圖形，整體高度為 height（像素）。"""
    x0, y0, x1, y1 = GLYPH_BOX
    k = height / (y1 - y0)
    ox = cx - (x0 + x1) / 2 * k
    oy = cy - (y0 + y1) / 2 * k

    def p(x, y):
        return (ox + x * k, oy + y * k)

    w = 4 * k  # 線寬
    r = w / 2
    # 月曆外框
    draw.rounded_rectangle([p(14, 17), p(50, 49)], radius=5 * k, outline=color, width=round(w))
    # 月曆上緣橫線
    draw.line([p(14, 27), p(50, 27)], fill=color, width=round(w))
    # 兩個掛環（圓頭）
    for x in (24, 40):
        draw.line([p(x, 12), p(x, 21)], fill=color, width=round(w))
        for y in (12, 21):
            cxp, cyp = p(x, y)
            draw.ellipse([cxp - r, cyp - r, cxp + r, cyp + r], fill=color)
    # 打勾（圓角接點）
    pts = [p(24, 38), p(29, 43), p(40, 32)]
    draw.line(pts, fill=color, width=round(w), joint="curve")
    for cxp, cyp in (pts[0], pts[-1]):
        draw.ellipse([cxp - r, cyp - r, cxp + r, cyp + r], fill=color)


def render(size, background, glyph_ratio, *, rounded=0.0, glyph_color=WHITE, margin=0.0):
    """產生 size×size 圖片。

    background：None 為透明；rounded：圓角比例（0 為直角）；
    glyph_ratio：圖形高度佔整張圖的比例；margin：外圍透明邊（比例）。
    """
    big = size * SS
    img = Image.new("RGBA", (big, big), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    if background is not None:
        m = big * margin
        box = [m, m, big - m, big - m]
        if rounded:
            d.rounded_rectangle(box, radius=(big - 2 * m) * rounded, fill=background)
        else:
            d.rectangle(box, fill=background)
    draw_glyph(d, big / 2, big / 2, big * glyph_ratio, glyph_color)
    return img.resize((size, size), Image.LANCZOS)


def save(img, path, *, rgb=False):
    path.parent.mkdir(parents=True, exist_ok=True)
    (img.convert("RGB") if rgb else img).save(path, optimize=True)
    print("  ", path.relative_to(ROOT))


def android_icons():
    print("Android 圖示")
    for name, scale in DENSITIES.items():
        # 自適應圖示前景：108dp，圖形高 44dp（在 66dp 安全圓內）
        fg = render(round(108 * scale), None, 44 / 108)
        save(fg, ANDROID / f"main/res/mipmap-{name}/ic_launcher_foreground.png")
        save(fg, ANDROID / f"main/res/mipmap-{name}/ic_launcher_monochrome.png")
        # Android 7 以下的圖示：48dp 圓角方形
        for flavor_dir, color in (("main", ANDROID_BRAND), ("dev", DEV)):
            legacy = render(round(48 * scale), color, 0.5, rounded=0.22, margin=1 / 24)
            save(legacy, ANDROID / f"{flavor_dir}/res/mipmap-{name}/ic_launcher.png")
        # Android 11 以下啟動畫面中間的圖形：96dp
        splash = render(round(96 * scale), None, 0.8)
        save(splash, ANDROID / f"main/res/drawable-{name}/splash_icon.png")


def ios_icons():
    print("iOS 圖示")
    for path in sorted(IOS_ICONS.glob("Icon-App-*.png")):
        size = Image.open(path).size[0]
        # App Store 不允許透明度：滿版方形，iOS 會自己裁圓角
        save(render(size, BRAND, 0.56), path, rgb=True)


def store_assets():
    print("Google Play 素材")
    # 512×512 圖示：滿版方形，Google Play 會自己套用圓角
    save(render(512, BRAND, 0.56), STORE / "icon-512.png", rgb=True)
    save(feature_graphic(), STORE / "feature-graphic.png", rgb=True)


def feature_graphic():
    """1024×500 主題圖片：左邊圖示，右邊幾個時段卡片示意（不放文字）。"""
    w, h = 1024 * SS, 500 * SS
    img = Image.new("RGB", (w, h), BRAND)
    d = ImageDraw.Draw(img)
    # 左側圖示：白色圓角方形 + 主色圖形
    s = 240 * SS
    x0, y0 = 150 * SS, (h - s) // 2
    d.rounded_rectangle([x0, y0, x0 + s, y0 + s], radius=s * 0.22, fill=WHITE)
    draw_glyph(d, x0 + s / 2, y0 + s / 2, s * 0.56, BRAND)
    # 右側時段卡片：三列，每列三個，其中一個被選取
    light = (0x5A, 0x92, 0x95)
    cw, ch, gap = 130 * SS, 64 * SS, 22 * SS
    gx = 500 * SS
    gy = (h - (3 * ch + 2 * gap)) // 2
    for row in range(3):
        for col in range(3):
            cx = gx + col * (cw + gap)
            cy = gy + row * (ch + gap)
            selected = (row, col) == (1, 1)
            d.rounded_rectangle(
                [cx, cy, cx + cw, cy + ch],
                radius=ch / 2,
                fill=WHITE if selected else None,
                outline=WHITE if selected else light,
                width=4 * SS,
            )
            if selected:
                draw_glyph(d, cx + cw / 2, cy + ch / 2, ch * 0.62, BRAND)
            else:
                # 代表時間文字的短橫線
                lw = cw * 0.42
                d.rounded_rectangle(
                    [cx + (cw - lw) / 2, cy + ch / 2 - 5 * SS, cx + (cw + lw) / 2, cy + ch / 2 + 5 * SS],
                    radius=5 * SS,
                    fill=light,
                )
    return img.resize((1024, 500), Image.LANCZOS)


if __name__ == "__main__":
    android_icons()
    ios_icons()
    store_assets()
