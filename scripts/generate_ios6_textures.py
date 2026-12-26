#!/usr/bin/env python3
"""Pre-generate @1x and @2x iOS 6 skeuomorphic textures, bars, buttons, cards, and tab icons."""
import math
import os
import random
from PIL import Image, ImageDraw, ImageFilter

OUT_DIR = os.path.join("RetroBoxApp", "Resources")
os.makedirs(OUT_DIR, exist_ok=True)


def save_scaled(name, img_2x):
    """Save @2x and downsampled @1x PNG."""
    p2 = os.path.join(OUT_DIR, f"{name}@2x.png")
    img_2x.save(p2, "PNG", optimize=True)
    w1 = max(1, img_2x.width // 2)
    h1 = max(1, img_2x.height // 2)
    img_1x = img_2x.resize((w1, h1), Image.LANCZOS)
    p1 = os.path.join(OUT_DIR, f"{name}.png")
    img_1x.save(p1, "PNG", optimize=True)


def make_linen():
    """Dark woven iOS 6 linen texture."""
    sz = 96
    rng = random.Random(42)
    img = Image.new("RGB", (sz, sz), (56, 59, 64))
    px = img.load()
    for y in range(sz):
        for x in range(sz):
            n = rng.randint(-10, 10)
            weave_h = 8 if (y % 4 == 0) else (-6 if (y % 4 == 2) else 0)
            weave_v = 7 if (x % 4 == 0) else (-5 if (x % 4 == 2) else 0)
            d = n + (weave_h if ((x // 4 + y // 4) % 2 == 0) else weave_v)
            px[x, y] = (
                max(0, min(255, 56 + d)),
                max(0, min(255, 59 + d)),
                max(0, min(255, 65 + d)),
            )
    save_scaled("tex_linen", img)


def make_pinstripes():
    """Classic iOS 6 Settings pinstripes."""
    w, h = 28, 28
    img = Image.new("RGB", (w, h), (205, 212, 222))
    draw = ImageDraw.Draw(img)
    draw.rectangle([0, 0, 13, h], fill=(220, 225, 233))
    draw.line([(14, 0), (14, h)], fill=(196, 204, 216), width=1)
    save_scaled("tex_pinstripes", img)


def make_wood():
    """iBooks-style warm wooden shelf tile."""
    w, h = 128, 156
    img = Image.new("RGB", (w, h), (112, 71, 38))
    draw = ImageDraw.Draw(img)
    for y in range(h):
        t = y / float(h - 1)
        r = int(124 - 28 * math.sin(t * math.pi))
        g = int(78 - 18 * math.sin(t * math.pi))
        b = int(42 - 12 * math.sin(t * math.pi))
        draw.line([(0, y), (w, y)], fill=(r, g, b))
    rng = random.Random(7)
    for y in range(6, h - 18, 9):
        amp = rng.uniform(1.0, 2.8)
        pts = [(x, y + amp * math.sin(x * 0.09 + y)) for x in range(0, w + 4, 4)]
        draw.line(pts, fill=(68, 40, 18), width=1)
    # Shelf lip highlight & shadow
    draw.rectangle([0, h - 14, w, h - 11], fill=(162, 114, 68))
    draw.rectangle([0, h - 10, w, h - 6], fill=(92, 56, 28))
    draw.rectangle([0, h - 5, w, h], fill=(42, 24, 10))
    save_scaled("tex_wood", img)


def make_canvas():
    """Classic light grainy App Store iOS 6 canvas background."""
    sz = 64
    rng = random.Random(99)
    img = Image.new("RGB", (sz, sz), (235, 237, 241))
    px = img.load()
    for y in range(sz):
        for x in range(sz):
            n = rng.randint(-6, 6)
            px[x, y] = (
                max(0, min(255, 235 + n)),
                max(0, min(255, 237 + n)),
                max(0, min(255, 241 + n)),
            )
    save_scaled("tex_canvas", img)


def make_bar(name, top_rgb, mid_top_rgb, mid_bot_rgb, bot_rgb, h_2x, highlight_alpha=75, bevel_alpha=110):
    """Double iOS 6 gradient bar with top 1px highlight and bottom bevel."""
    w = 16
    img = Image.new("RGBA", (w, h_2x), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    half = h_2x // 2
    for y in range(h_2x):
        if y < half:
            t = y / float(max(1, half - 1))
            c = tuple(int(top_rgb[i] + (mid_top_rgb[i] - top_rgb[i]) * t) for i in range(3)) + (255,)
        else:
            t = (y - half) / float(max(1, h_2x - half - 1))
            c = tuple(int(mid_bot_rgb[i] + (bot_rgb[i] - mid_bot_rgb[i]) * t) for i in range(3)) + (255,)
        draw.line([(0, y), (w, y)], fill=c)
    # Top 1px (2px @2x) highlight
    draw.rectangle([0, 0, w, 1], fill=(255, 255, 255, highlight_alpha))
    # Bottom bevel shadow
    draw.rectangle([0, h_2x - 2, w, h_2x - 1], fill=(0, 0, 0, bevel_alpha))
    save_scaled(name, img)


def make_glossy_button(name, top_rgb, bot_rgb, border_rgb, w_2x=64, h_2x=54, radius=10):
    img = Image.new("RGBA", (w_2x, h_2x), (0, 0, 0, 0))
    mask = Image.new("L", (w_2x, h_2x), 0)
    mdraw = ImageDraw.Draw(mask)
    mdraw.rounded_rectangle([1, 1, w_2x - 2, h_2x - 2], radius=radius, fill=255)

    grad = Image.new("RGBA", (w_2x, h_2x), (0, 0, 0, 0))
    gdraw = ImageDraw.Draw(grad)
    half = h_2x // 2
    for y in range(h_2x):
        t = y / float(max(1, h_2x - 1))
        c = tuple(int(top_rgb[i] + (bot_rgb[i] - top_rgb[i]) * t) for i in range(3)) + (255,)
        gdraw.line([(0, y), (w_2x, y)], fill=c)
    gloss = Image.new("RGBA", (w_2x, h_2x), (0, 0, 0, 0))
    gld = ImageDraw.Draw(gloss)
    gld.rectangle([0, 0, w_2x, half], fill=(255, 255, 255, 58))
    grad = Image.alpha_composite(grad, gloss)

    img.paste(grad, (0, 0), mask)
    draw = ImageDraw.Draw(img)
    draw.rounded_rectangle([1, 1, w_2x - 2, h_2x - 2], radius=radius, outline=border_rgb + (255,), width=2)
    draw.line([(radius, 3), (w_2x - radius, 3)], fill=(255, 255, 255, 110), width=1)
    save_scaled(name, img)


def make_icon_gloss():
    """Curved iOS 6 glossy icon sheen overlay."""
    sz = 128
    img = Image.new("RGBA", (sz, sz), (0, 0, 0, 0))
    overlay = Image.new("RGBA", (sz, sz), (0, 0, 0, 0))
    draw = ImageDraw.Draw(overlay)
    for y in range(int(sz * 0.52)):
        t = y / float(sz * 0.52)
        alpha = int(125 * (1.0 - t * 0.72))
        draw.line([(0, y), (sz, y)], fill=(255, 255, 255, alpha))
    mask = Image.new("L", (sz, sz), 0)
    mdraw = ImageDraw.Draw(mask)
    mdraw.rounded_rectangle([0, 0, sz - 1, sz - 1], radius=24, fill=255)
    cut = Image.new("L", (sz, sz), 0)
    cdraw = ImageDraw.Draw(cut)
    cdraw.ellipse([-sz * 0.25, -sz * 0.90, sz * 1.25, sz * 0.52], fill=255)
    final_mask = Image.new("L", (sz, sz), 0)
    mp, cp, fp = mask.load(), cut.load(), final_mask.load()
    for y in range(sz):
        for x in range(sz):
            fp[x, y] = min(mp[x, y], cp[x, y])
    img.paste(overlay, (0, 0), final_mask)
    save_scaled("icon_gloss_ios6", img)


def make_card(name, fill_rgb, border_rgb, shadow_alpha):
    """9-slice card background with pre-rendered soft drop shadow."""
    w, h = 64, 64
    pad = 8
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    sh = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    sdraw = ImageDraw.Draw(sh)
    sdraw.rounded_rectangle([pad, pad + 2, w - pad - 1, h - pad], radius=14, fill=(0, 0, 0, shadow_alpha))
    sh = sh.filter(ImageFilter.GaussianBlur(radius=3))
    img = Image.alpha_composite(img, sh)

    draw = ImageDraw.Draw(img)
    draw.rounded_rectangle(
        [pad, pad, w - pad - 1, h - pad - 2],
        radius=14,
        fill=fill_rgb + (255,),
        outline=border_rgb + (255,),
        width=2,
    )
    save_scaled(name, img)


def make_gear_icon():
    sz = 52
    img = Image.new("RGBA", (sz, sz), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    cx = cy = sz / 2.0
    pts = []
    teeth = 8
    r_out, r_in = 21.0, 15.2
    for i in range(teeth * 2):
        a0 = math.pi * i / teeth
        a1 = math.pi * (i + 0.35) / teeth
        a2 = math.pi * (i + 0.65) / teeth
        if i % 2 == 0:
            pts.append((cx + r_in * math.cos(a0), cy + r_in * math.sin(a0)))
            pts.append((cx + r_out * math.cos(a1), cy + r_out * math.sin(a1)))
            pts.append((cx + r_out * math.cos(a2), cy + r_out * math.sin(a2)))
        else:
            pts.append((cx + r_in * math.cos(a0), cy + r_in * math.sin(a0)))
    draw.polygon(pts, fill=(0, 0, 0, 255))
    draw.ellipse([cx - 7, cy - 7, cx + 7, cy + 7], fill=(0, 0, 0, 0))
    save_scaled("tab_settings", img)


def make_tweaks_icon():
    """Sliders icon for Твики tab."""
    sz = 52
    img = Image.new("RGBA", (sz, sz), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    for y, kx in [(14, 18), (26, 34), (38, 22)]:
        draw.rounded_rectangle([8, y - 2, 44, y + 2], radius=2, fill=(0, 0, 0, 255))
        draw.ellipse([kx - 5, y - 5, kx + 5, y + 5], fill=(0, 0, 0, 255))
        draw.ellipse([kx - 2, y - 2, kx + 2, y + 2], fill=(0, 0, 0, 0))
    save_scaled("tab_tweaks", img)


def main():
    make_linen()
    make_pinstripes()
    make_wood()
    make_canvas()

    make_bar("navbar_ios6", (166, 184, 206), (118, 142, 171), (95, 121, 152), (76, 102, 134), 88)
    make_bar("navbar_dark", (72, 75, 82), (48, 50, 56), (34, 36, 41), (22, 24, 28), 88)
    make_bar("tabbar_ios6", (64, 66, 70), (38, 40, 44), (24, 25, 28), (14, 15, 17), 98)
    make_bar("tabbar_dark", (58, 60, 66), (34, 36, 41), (22, 23, 27), (12, 13, 16), 98)

    make_glossy_button("btn_install", (76, 198, 94), (34, 146, 52), (24, 108, 38))
    make_glossy_button("btn_open", (86, 152, 232), (34, 102, 192), (22, 74, 142))
    make_glossy_button("btn_versions", (130, 156, 186), (82, 108, 140), (58, 78, 104))

    make_icon_gloss()
    make_card("card_bg_light", (255, 255, 255), (206, 212, 220), 55)
    make_card("card_bg_dark", (44, 46, 52), (72, 76, 84), 120)
    make_gear_icon()
    make_tweaks_icon()
    print("Generated all iOS 6 textures and assets into", OUT_DIR)


if __name__ == "__main__":
    main()
