"""Stage 13 Visual Overhaul Asset Pipeline.

Handles:
1. Zero-white-fringe RGBA cutout + tight centering + strict <350KB PNG optimization
   for all AI-generated hero/boss/enemy masters (1024x1024 -> 512x512 / 256x256).
2. Articulated dynamic pose & cel-VFX compositing for hero _run/_dash/_ult forms
   and AI Core Boss overclocked _attack form + Nailong Boss crisp 512x512 _attack upgrade.
3. Card asset compression & standardization:
   - assets/art/cards/jufufu.png: 2048x2048 (7.1MB) -> 512x512 (<280KB)
   - assets/art/cards/S03_death_defy.png -> 512x268 (<350KB)
   - assets/art/cards/S04_hupowang.png -> 512x268 (<350KB)
4. Multi-layer cel-shaded cyber-anime SVG generation for the 8 remaining enemy sprites,
   rasterized at 1024x1024 via Godot 4.7.2 ThorVG and finished to crisp 256x256 / 320x320 PNGs.
"""

from __future__ import annotations

import math
import os
import subprocess
import sys
import tempfile
from collections import deque
from pathlib import Path
from typing import Tuple

import cv2
import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageEnhance, ImageFilter

REPO_ROOT = Path(r"D:\MeatGame")
ART_DIR = REPO_ROOT / "assets" / "art"
CARDS_DIR = ART_DIR / "cards"
BRAIN_DIR = Path(r"C:\Users\俞波\.gemini\antigravity\brain\07fa69e5-07eb-4c53-a848-d81c777fc867")
GODOT_EXE = Path(r"D:\平时\Godot_v4.7.2-stable_win64.exe")

MAX_SPRITE_BYTES = 340 * 1024
MAX_JUFUFU_CARD_BYTES = 265 * 1024


def save_png_under_limit(img: Image.Image, dst: Path, max_bytes: int = MAX_SPRITE_BYTES) -> int:
    """Save RGBA PNG optimized; if > max_bytes, quantize with FASTOCTREE preserving smooth alpha."""
    dst.parent.mkdir(parents=True, exist_ok=True)
    rgba = img.convert("RGBA")
    rgba.save(dst, format="PNG", optimize=True, compress_level=9)
    size = dst.stat().st_size
    if size <= max_bytes:
        return size

    # Quantize with Pillow FASTOCTREE (supports RGBA tRNS transparency, ideal for cel-shaded anime art)
    for colors in (256, 192, 160, 128):
        q = rgba.quantize(colors=colors, method=Image.Quantize.FASTOCTREE, dither=Image.Dither.NONE)
        q.save(dst, format="PNG", optimize=True, compress_level=9)
        size = dst.stat().st_size
        if size <= max_bytes:
            return size

    return size


def cutout_zero_fringe_rgba(
    src_path: Path,
    flip_h: bool = False,
    remove_enclosed_white: bool = True,
    white_min_v: int = 236,
    white_max_sat: int = 26,
    enclosed_min_v: int = 246,
    enclosed_max_sat: int = 16,
    min_component_area: int = 160,
) -> Image.Image:
    """Border-seeded flood-fill + edge color decontamination cutout with zero white halo."""
    rgb = np.array(Image.open(src_path).convert("RGB"), dtype=np.uint8)
    if flip_h:
        rgb = np.ascontiguousarray(rgb[:, ::-1, :])
    h, w, _ = rgb.shape

    r = rgb[:, :, 0].astype(np.int16)
    g = rgb[:, :, 1].astype(np.int16)
    b = rgb[:, :, 2].astype(np.int16)
    maxc = np.maximum(np.maximum(r, g), b)
    minc = np.minimum(np.minimum(r, g), b)
    sat = maxc - minc

    bg_candidate = (maxc >= white_min_v) & (sat <= white_max_sat)
    bg_mask = np.zeros((h, w), dtype=np.uint8)

    q: deque[Tuple[int, int]] = deque()
    for x in range(w):
        if bg_candidate[0, x]:
            bg_mask[0, x] = 1
            q.append((0, x))
        if bg_candidate[h - 1, x]:
            bg_mask[h - 1, x] = 1
            q.append((h - 1, x))
    for y in range(h):
        if bg_candidate[y, 0] and bg_mask[y, 0] == 0:
            bg_mask[y, 0] = 1
            q.append((y, 0))
        if bg_candidate[y, w - 1] and bg_mask[y, w - 1] == 0:
            bg_mask[y, w - 1] = 1
            q.append((y, w - 1))

    while q:
        cy, cx = q.popleft()
        for ny, nx in ((cy - 1, cx), (cy + 1, cx), (cy, cx - 1), (cy, cx + 1)):
            if 0 <= ny < h and 0 <= nx < w and bg_mask[ny, nx] == 0 and bg_candidate[ny, nx]:
                bg_mask[ny, nx] = 1
                q.append((ny, nx))

    fg = (1 - bg_mask).astype(np.uint8)

    if remove_enclosed_white:
        pure_white = ((minc >= enclosed_min_v) & (sat <= enclosed_max_sat) & (fg == 1)).astype(np.uint8)
        n_w, labels_w, stats_w, _ = cv2.connectedComponentsWithStats(pure_white, connectivity=4)
        for lbl in range(1, n_w):
            area = int(stats_w[lbl, cv2.CC_STAT_AREA])
            if area >= 650:
                # Only remove large pure-white background pockets (e.g. between legs/arms),
                # never small white eye highlights or teeth!
                fg[labels_w == lbl] = 0

    # Keep significant foreground components, discard stray specks
    n_fg, labels_fg, stats_fg, _ = cv2.connectedComponentsWithStats(fg, connectivity=8)
    clean_fg = np.zeros_like(fg)
    for lbl in range(1, n_fg):
        if int(stats_fg[lbl, cv2.CC_STAT_AREA]) >= min_component_area:
            clean_fg[labels_fg == lbl] = 1

    # 1px erosion to strip white anti-aliased fringe, then smooth edge alpha
    kernel3 = np.ones((3, 3), np.uint8)
    eroded = cv2.erode(clean_fg, kernel3, iterations=1)
    edge_band = (clean_fg == 1) & (eroded == 0)

    # Decontaminate edge pixels using nearest interior pixel color
    interior = cv2.erode(eroded, kernel3, iterations=1)
    if np.any(interior):
        _, nearest_idx = cv2.distanceTransformWithLabels(
            (1 - interior).astype(np.uint8), cv2.DIST_L2, 3, labelType=cv2.DIST_LABEL_PIXEL
        )
        # Map interior pixel coordinates for fast lookup
        ys_in, xs_in = np.where(interior == 1)
        # OpenCV distanceTransformWithLabels gives 1-based index of zero-pixels in row-major order
        valid_zone = (clean_fg == 1) & (interior == 0)
        vy, vx = np.where(valid_zone)
        if len(vy) > 0 and len(ys_in) > 0:
            lbls = nearest_idx[vy, vx] - 1
            lbls = np.clip(lbls, 0, len(ys_in) - 1)
            # Only replace noticeably bright/washed fringe pixels near boundary
            near_white_fringe = (maxc[vy, vx] >= 185) & (sat[vy, vx] <= 45)
            rgb = rgb.copy()
            rgb[vy[near_white_fringe], vx[near_white_fringe]] = rgb[
                ys_in[lbls[near_white_fringe]], xs_in[lbls[near_white_fringe]]
            ]

    alpha = (clean_fg * 255).astype(np.uint8)
    # Softly fade outer 1px edge band if it was bright, keep dark ink lines crisp
    edge_bright = edge_band & (maxc >= 200) & (sat <= 40)
    alpha[edge_bright] = 0
    alpha = cv2.GaussianBlur(alpha, (3, 3), 0.55)
    alpha[clean_fg == 0] = 0
    alpha = np.clip((alpha.astype(np.float32) * 1.12), 0, 255).astype(np.uint8)

    rgba = np.dstack([rgb, alpha])
    return Image.fromarray(rgba, mode="RGBA")


def fit_centered_canvas(
    img: Image.Image,
    out_size: int = 512,
    fill_ratio: float = 0.88,
    y_bias: float = 0.0,
) -> Image.Image:
    """Tightly crop non-transparent content and fit cleanly inside an out_size x out_size canvas."""
    rgba = img.convert("RGBA")
    arr = np.array(rgba)
    alpha = arr[:, :, 3]
    ys, xs = np.where(alpha > 12)
    if len(ys) == 0:
        return Image.new("RGBA", (out_size, out_size), (0, 0, 0, 0))
    y0, y1 = int(ys.min()), int(ys.max()) + 1
    x0, x1 = int(xs.min()), int(xs.max()) + 1
    cropped = rgba.crop((x0, y0, x1, y1))

    cw, ch = cropped.size
    target_max = int(round(out_size * fill_ratio))
    scale = min(target_max / max(cw, 1), target_max / max(ch, 1))
    nw = max(1, int(round(cw * scale)))
    nh = max(1, int(round(ch * scale)))
    resized = cropped.resize((nw, nh), Image.Resampling.LANCZOS)

    canvas = Image.new("RGBA", (out_size, out_size), (0, 0, 0, 0))
    ox = (out_size - nw) // 2
    oy = int(round((out_size - nh) * (0.5 + y_bias)))
    oy = max(4, min(out_size - nh - 4, oy))
    canvas.alpha_composite(resized, (ox, oy))
    return canvas


def shear_and_tilt_rgba(
    img: Image.Image,
    shear_x: float = 0.14,
    angle_deg: float = -7.0,
    scale_x: float = 1.0,
    scale_y: float = 1.0,
) -> Image.Image:
    """Dynamic forward sprint / lunge warp on high-res transparent character canvas."""
    w, h = img.size
    pad = max(w, h) // 3
    padded = Image.new("RGBA", (w + pad * 2, h + pad * 2), (0, 0, 0, 0))
    padded.alpha_composite(img, (pad, pad))
    pw, ph = padded.size

    if abs(scale_x - 1.0) > 0.005 or abs(scale_y - 1.0) > 0.005:
        sw = max(1, int(round(pw * scale_x)))
        sh = max(1, int(round(ph * scale_y)))
        padded = padded.resize((sw, sh), Image.Resampling.LANCZOS)
        pw, ph = padded.size

    # Shear top forward (positive x when moving right): x_src = x_dst + shear_x * (y - cy)
    cy = ph * 0.55
    coeffs = (1.0, shear_x, -shear_x * cy, 0.0, 1.0, 0.0)
    sheared = padded.transform((pw, ph), Image.Transform.AFFINE, coeffs, resample=Image.Resampling.BICUBIC)
    if abs(angle_deg) > 0.1:
        sheared = sheared.rotate(angle_deg, resample=Image.Resampling.BICUBIC, expand=True)
    return sheared


def tint_silhouette(img: Image.Image, color: Tuple[int, int, int], alpha_mult: float = 0.55) -> Image.Image:
    """Create a glowing neon holographic afterimage silhouette from an RGBA sprite."""
    arr = np.array(img.convert("RGBA"), dtype=np.float32)
    out = np.zeros_like(arr)
    out[:, :, 0] = color[0]
    out[:, :, 1] = color[1]
    out[:, :, 2] = color[2]
    out[:, :, 3] = np.clip(arr[:, :, 3] * alpha_mult, 0, 255)
    return Image.fromarray(out.astype(np.uint8), mode="RGBA")


def add_glow_layer(base: Image.Image, fx_layer: Image.Image, blur_radius: float = 10.0) -> Image.Image:
    """Composite fx_layer with an added soft outer neon bloom."""
    bloom = fx_layer.filter(ImageFilter.GaussianBlur(radius=blur_radius))
    out = base.copy()
    out.alpha_composite(bloom)
    out.alpha_composite(fx_layer)
    return out


def draw_star_flare(
    draw: ImageDraw.ImageDraw,
    cx: float,
    cy: float,
    rx: float,
    ry: float,
    color: Tuple[int, int, int, int],
) -> None:
    pts = [
        (cx, cy - ry),
        (cx + rx * 0.16, cy - ry * 0.16),
        (cx + rx, cy),
        (cx + rx * 0.16, cy + ry * 0.16),
        (cx, cy + ry),
        (cx - rx * 0.16, cy + ry * 0.16),
        (cx - rx, cy),
        (cx - rx * 0.16, cy - ry * 0.16),
    ]
    draw.polygon(pts, fill=color)


def draw_crescent_slash(
    size: int,
    cx: float,
    cy: float,
    r_outer: float,
    r_inner: float,
    start_deg: float,
    end_deg: float,
    outer_col: Tuple[int, int, int, int],
    core_col: Tuple[int, int, int, int],
    ink_col: Tuple[int, int, int, int] = (14, 18, 28, 230),
) -> Image.Image:
    """Draw a razor-sharp anime cel-shaded crescent energy slash arc."""
    layer = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    steps = 44
    outer_pts = []
    inner_pts = []
    core_outer_pts = []
    core_inner_pts = []

    for i in range(steps + 1):
        u = i / steps
        ang = math.radians(start_deg + (end_deg - start_deg) * u)
        taper = math.sin(u * math.pi) ** 0.72
        ro = r_outer
        ri = r_outer - (r_outer - r_inner) * taper
        rco = r_outer - (r_outer - r_inner) * 0.18 * taper
        rci = r_outer - (r_outer - r_inner) * 0.62 * taper
        outer_pts.append((cx + math.cos(ang) * ro, cy + math.sin(ang) * ro))
        inner_pts.append((cx + math.cos(ang) * ri, cy + math.sin(ang) * ri))
        core_outer_pts.append((cx + math.cos(ang) * rco, cy + math.sin(ang) * rco))
        core_inner_pts.append((cx + math.cos(ang) * rci, cy + math.sin(ang) * rci))

    poly = outer_pts + list(reversed(inner_pts))
    core_poly = core_outer_pts + list(reversed(core_inner_pts))
    d.polygon(poly, fill=outer_col)
    d.line(poly + [poly[0]], fill=ink_col, width=max(2, size // 180))
    d.polygon(core_poly, fill=core_col)
    return layer


def build_hero_poses_lin(idle_master: Image.Image) -> None:
    """Generate all 4 crisp 512x512 RGBA poses for Lin Jiaban."""
    # 1. Idle
    idle_512 = fit_centered_canvas(idle_master, 512, 0.89)
    s_idle = save_png_under_limit(idle_512, ART_DIR / "spr_char_lin_jiaban.png")

    # 2. Run (energetic right-leaning sprint + cyan wind/cyber speed streaks + foot sparks)
    warped_run = shear_and_tilt_rgba(idle_master, shear_x=0.14, angle_deg=-5.0, scale_x=1.03, scale_y=0.98)
    run_base = fit_centered_canvas(warped_run, 512, 0.85, y_bias=-0.02)
    bg_fx = Image.new("RGBA", (512, 512), (0, 0, 0, 0))
    d_bg = ImageDraw.Draw(bg_fx)
    for y_pos, x0, x1, w in [
        (140, 26, 170, 7),
        (210, 14, 145, 5),
        (295, 22, 165, 8),
        (375, 38, 178, 6),
        (430, 52, 210, 10),
    ]:
        d_bg.polygon([(x0, y_pos), (x1, y_pos - w * 0.6), (x1, y_pos + w * 0.6)], fill=(64, 240, 255, 215))
    ghost = tint_silhouette(run_base, (42, 225, 255), 0.34)
    run_out = Image.new("RGBA", (512, 512), (0, 0, 0, 0))
    run_out = add_glow_layer(run_out, bg_fx, blur_radius=7.0)
    run_out.alpha_composite(ghost, (-24, 2))
    run_out.alpha_composite(run_base)
    fg_fx = Image.new("RGBA", (512, 512), (0, 0, 0, 0))
    d_fg = ImageDraw.Draw(fg_fx)
    draw_star_flare(d_fg, 175, 430, 26, 10, (220, 255, 255, 235))
    draw_star_flare(d_fg, 128, 412, 18, 8, (75, 242, 255, 210))
    run_out = add_glow_layer(run_out, fg_fx, blur_radius=5.0)
    s_run = save_png_under_limit(run_out, ART_DIR / "spr_char_lin_jiaban_run.png")

    # 3. Dash (aggressive forward lunge + holographic double afterimage + blazing cyan crescent katana arc)
    warped_dash = shear_and_tilt_rgba(idle_master, shear_x=0.26, angle_deg=-11.0, scale_x=1.08, scale_y=0.93)
    dash_char = fit_centered_canvas(warped_dash, 512, 0.78, y_bias=0.02)
    dash_out = Image.new("RGBA", (512, 512), (0, 0, 0, 0))
    g2 = tint_silhouette(dash_char, (255, 65, 165), 0.28)
    g1 = tint_silhouette(dash_char, (45, 235, 255), 0.48)
    dash_out.alpha_composite(g2, (-54, 4))
    dash_out.alpha_composite(g1, (-28, 2))
    dash_out.alpha_composite(dash_char, (8, 0))
    slash1 = draw_crescent_slash(
        512, 248, 268, 224, 152, -52, 68, (48, 238, 255, 235), (235, 255, 255, 250)
    )
    slash2 = draw_crescent_slash(
        512, 238, 268, 190, 148, -32, 48, (255, 84, 168, 195), (255, 235, 248, 220)
    )
    dash_out = add_glow_layer(dash_out, slash2, blur_radius=8.0)
    dash_out = add_glow_layer(dash_out, slash1, blur_radius=10.0)
    sparks = Image.new("RGBA", (512, 512), (0, 0, 0, 0))
    d_sp = ImageDraw.Draw(sparks)
    for sx, sy, sr in [(425, 185, 26), (455, 268, 34), (412, 355, 22), (88, 245, 18)]:
        draw_star_flare(d_sp, sx, sy, sr, sr * 0.42, (230, 255, 255, 245))
    dash_out = add_glow_layer(dash_out, sparks, blur_radius=6.0)
    s_dash = save_png_under_limit(dash_out, ART_DIR / "spr_char_lin_jiaban_dash.png")

    # 4. Ult (dramatic heroic burst cut-in: speed starburst + crossed plasma blade slashes + glowing cyan aura)
    ult_char = fit_centered_canvas(idle_master.rotate(4, resample=Image.Resampling.BICUBIC, expand=True), 512, 0.86, y_bias=0.04)
    ult_out = Image.new("RGBA", (512, 512), (0, 0, 0, 0))
    aura = Image.new("RGBA", (512, 512), (0, 0, 0, 0))
    d_a = ImageDraw.Draw(aura)
    # Cyber hexagonal halo & radial anime burst rays behind character
    cx, cy = 256, 256
    for i in range(16):
        ang = i * (2 * math.pi / 16.0) + 0.12
        r0 = 96 if i % 2 == 0 else 118
        r1 = 240 if i % 2 == 0 else 208
        col = (44, 236, 255, 215) if i % 2 == 0 else (255, 218, 64, 195)
        w_ang = 0.045 if i % 2 == 0 else 0.032
        p1 = (cx + math.cos(ang - w_ang) * r0, cy + math.sin(ang - w_ang) * r0)
        p2 = (cx + math.cos(ang) * r1, cy + math.sin(ang) * r1)
        p3 = (cx + math.cos(ang + w_ang) * r0, cy + math.sin(ang + w_ang) * r0)
        d_a.polygon([p1, p2, p3], fill=col)
    d_a.ellipse((86, 86, 426, 426), outline=(56, 242, 255, 230), width=7)
    d_a.ellipse((104, 104, 408, 408), outline=(255, 224, 72, 185), width=3)
    ult_out = add_glow_layer(ult_out, aura, blur_radius=9.0)
    ult_out.alpha_composite(ult_char)

    # Foreground crossed sword energy arcs + bright flares
    fg_s1 = draw_crescent_slash(512, 256, 260, 234, 168, -145, -20, (48, 240, 255, 230), (240, 255, 255, 250))
    fg_s2 = draw_crescent_slash(512, 256, 260, 232, 174, 30, 155, (255, 214, 58, 215), (255, 252, 225, 245))
    ult_out = add_glow_layer(ult_out, fg_s1, blur_radius=8.0)
    ult_out = add_glow_layer(ult_out, fg_s2, blur_radius=8.0)
    flares = Image.new("RGBA", (512, 512), (0, 0, 0, 0))
    d_fl = ImageDraw.Draw(flares)
    for fx, fy, fr in [(112, 128, 36), (402, 134, 32), (420, 366, 38), (94, 354, 28)]:
        draw_star_flare(d_fl, fx, fy, fr, fr * 0.45, (240, 255, 255, 245))
    ult_out = add_glow_layer(ult_out, flares, blur_radius=6.0)
    s_ult = save_png_under_limit(ult_out, ART_DIR / "spr_char_lin_jiaban_ult.png")
    print(f"[LIN] idle={s_idle//1024}KB run={s_run//1024}KB dash={s_dash//1024}KB ult={s_ult//1024}KB")


def build_hero_poses_juan(idle_master: Image.Image, v2_master: Image.Image) -> None:
    """Generate all 4 crisp 512x512 RGBA poses for Juan Aqiang using 2 distinct base drawings."""
    # 1. Idle (red-eyed hyped twin SMG stance)
    idle_512 = fit_centered_canvas(idle_master, 512, 0.89)
    s_idle = save_png_under_limit(idle_512, ART_DIR / "spr_char_juan_aqiang.png")

    # 2. Run (using v2_master flipped/tilted forward so raised SMG leads the sprint + crimson-cyan sparks)
    v2_right = v2_master.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
    warped_run = shear_and_tilt_rgba(v2_right, shear_x=0.14, angle_deg=-5.0, scale_x=1.03, scale_y=0.98)
    run_base = fit_centered_canvas(warped_run, 512, 0.85, y_bias=-0.01)
    bg_fx = Image.new("RGBA", (512, 512), (0, 0, 0, 0))
    d_bg = ImageDraw.Draw(bg_fx)
    for y_pos, x0, x1, w, col in [
        (150, 18, 165, 7, (255, 58, 118, 220)),
        (230, 12, 148, 6, (44, 238, 255, 210)),
        (320, 24, 170, 8, (255, 58, 118, 220)),
        (422, 42, 200, 9, (255, 198, 52, 220)),
    ]:
        d_bg.polygon([(x0, y_pos), (x1, y_pos - w * 0.6), (x1, y_pos + w * 0.6)], fill=col)
    ghost = tint_silhouette(run_base, (255, 48, 108), 0.36)
    run_out = Image.new("RGBA", (512, 512), (0, 0, 0, 0))
    run_out = add_glow_layer(run_out, bg_fx, blur_radius=7.0)
    run_out.alpha_composite(ghost, (-24, 2))
    run_out.alpha_composite(run_base)
    # Muzzle sparks at raised right gun barrel
    mz = Image.new("RGBA", (512, 512), (0, 0, 0, 0))
    d_mz = ImageDraw.Draw(mz)
    draw_star_flare(d_mz, 438, 222, 34, 14, (255, 240, 185, 245))
    draw_star_flare(d_mz, 438, 222, 18, 32, (255, 64, 128, 225))
    run_out = add_glow_layer(run_out, mz, blur_radius=6.0)
    s_run = save_png_under_limit(run_out, ART_DIR / "spr_char_juan_aqiang_run.png")

    # 3. Dash (high-speed bullet-time slide-dash with twin RGB gunfire streaks & crimson-cyan afterimages)
    warped_dash = shear_and_tilt_rgba(v2_right, shear_x=0.25, angle_deg=-10.0, scale_x=1.08, scale_y=0.94)
    dash_char = fit_centered_canvas(warped_dash, 512, 0.78, y_bias=0.02)
    dash_out = Image.new("RGBA", (512, 512), (0, 0, 0, 0))
    g2 = tint_silhouette(dash_char, (42, 232, 255), 0.34)
    g1 = tint_silhouette(dash_char, (255, 45, 112), 0.50)
    dash_out.alpha_composite(g2, (-52, 4))
    dash_out.alpha_composite(g1, (-26, 2))
    dash_out.alpha_composite(dash_char, (6, 0))
    fx = Image.new("RGBA", (512, 512), (0, 0, 0, 0))
    d_fx = ImageDraw.Draw(fx)
    # Neon RGB keycap bullet bursts blasting forward
    for bx, by, col in [
        (430, 198, (255, 68, 128, 240)),
        (456, 234, (48, 242, 255, 240)),
        (418, 276, (255, 218, 56, 240)),
        (462, 316, (192, 92, 255, 240)),
    ]:
        d_fx.line([(bx - 95, by + 12), (bx, by)], fill=col, width=7)
        d_fx.line([(bx - 65, by + 8), (bx, by)], fill=(255, 255, 255, 245), width=3)
        draw_star_flare(d_fx, bx, by, 22, 12, (255, 252, 235, 245))
    dash_out = add_glow_layer(dash_out, fx, blur_radius=7.0)
    s_dash = save_png_under_limit(dash_out, ART_DIR / "spr_char_juan_aqiang_dash.png")

    # 4. Ult (Overclocked Lightning Frenzy Cut-in: electric blue-magenta jagged lightning bolts + voltage rings)
    ult_char = fit_centered_canvas(idle_master.rotate(-3, resample=Image.Resampling.BICUBIC, expand=True), 512, 0.85, y_bias=0.04)
    ult_out = Image.new("RGBA", (512, 512), (0, 0, 0, 0))
    bg = Image.new("RGBA", (512, 512), (0, 0, 0, 0))
    d_bg = ImageDraw.Draw(bg)
    d_bg.ellipse((74, 74, 438, 438), outline=(42, 236, 255, 230), width=7)
    d_bg.ellipse((94, 94, 418, 418), outline=(255, 52, 128, 210), width=4)
    bolts = [
        [(62, 74), (118, 138), (94, 152), (168, 226), (138, 236), (196, 294)],
        [(448, 72), (392, 136), (418, 150), (344, 222), (374, 236), (318, 296)],
        [(52, 344), (124, 312), (108, 346), (186, 336)],
        [(460, 352), (390, 316), (406, 350), (328, 336)],
        [(256, 22), (232, 76), (266, 86), (242, 132)],
    ]
    for b_pts in bolts:
        d_bg.line(b_pts, fill=(44, 232, 255, 240), width=11, joint="curve")
        d_bg.line(b_pts, fill=(240, 255, 255, 255), width=4, joint="curve")
    ult_out = add_glow_layer(ult_out, bg, blur_radius=9.0)
    ult_out.alpha_composite(ult_char)

    fg_bolts = Image.new("RGBA", (512, 512), (0, 0, 0, 0))
    d_fb = ImageDraw.Draw(fg_bolts)
    for f_pts in [
        [(78, 398), (132, 372), (124, 404), (182, 384)],
        [(434, 398), (380, 372), (390, 404), (332, 384)],
    ]:
        d_fb.line(f_pts, fill=(255, 58, 138, 235), width=9)
        d_fb.line(f_pts, fill=(255, 248, 255, 255), width=3)
    for fx, fy, fr in [(96, 384, 34), (416, 384, 34), (256, 62, 28)]:
        draw_star_flare(d_fb, fx, fy, fr, fr * 0.48, (240, 255, 255, 250))
    ult_out = add_glow_layer(ult_out, fg_bolts, blur_radius=6.0)
    s_ult = save_png_under_limit(ult_out, ART_DIR / "spr_char_juan_aqiang_ult.png")
    print(f"[JUAN] idle={s_idle//1024}KB run={s_run//1024}KB dash={s_dash//1024}KB ult={s_ult//1024}KB")


def build_hero_poses_monk(idle_master: Image.Image, v3_master: Image.Image) -> None:
    """Generate all 4 crisp 512x512 RGBA poses for Cyber Monk using 2 distinct base drawings."""
    # 1. Idle (front serene balanced stance)
    idle_512 = fit_centered_canvas(idle_master, 512, 0.89)
    s_idle = save_png_under_limit(idle_512, ART_DIR / "spr_char_cyber_monk.png")

    # 2. Run (using v3_master striding forward + jade/gold cyber wind ripples)
    warped_run = shear_and_tilt_rgba(v3_master, shear_x=0.11, angle_deg=-4.0, scale_x=1.02, scale_y=0.99)
    run_base = fit_centered_canvas(warped_run, 512, 0.86, y_bias=-0.01)
    bg_fx = Image.new("RGBA", (512, 512), (0, 0, 0, 0))
    d_bg = ImageDraw.Draw(bg_fx)
    for y_pos, x0, x1, w, col in [
        (165, 20, 155, 7, (58, 245, 205, 215)),
        (268, 16, 152, 8, (255, 212, 62, 215)),
        (378, 30, 175, 7, (58, 245, 205, 210)),
    ]:
        d_bg.polygon([(x0, y_pos), (x1, y_pos - w * 0.55), (x1, y_pos + w * 0.55)], fill=col)
    ghost = tint_silhouette(run_base, (255, 214, 68), 0.30)
    run_out = Image.new("RGBA", (512, 512), (0, 0, 0, 0))
    run_out = add_glow_layer(run_out, bg_fx, blur_radius=7.0)
    run_out.alpha_composite(ghost, (-22, 2))
    run_out.alpha_composite(run_base)
    s_run = save_png_under_limit(run_out, ART_DIR / "spr_char_cyber_monk_run.png")

    # 3. Dash (gliding cyber-zen palm/muyu shockwave dash with golden-emerald aura rings)
    warped_dash = shear_and_tilt_rgba(v3_master, shear_x=0.22, angle_deg=-9.0, scale_x=1.06, scale_y=0.95)
    dash_char = fit_centered_canvas(warped_dash, 512, 0.80, y_bias=0.01)
    dash_out = Image.new("RGBA", (512, 512), (0, 0, 0, 0))
    g2 = tint_silhouette(dash_char, (52, 242, 204), 0.34)
    g1 = tint_silhouette(dash_char, (255, 212, 58), 0.48)
    dash_out.alpha_composite(g2, (-48, 3))
    dash_out.alpha_composite(g1, (-24, 1))
    dash_out.alpha_composite(dash_char, (6, 0))
    wave1 = draw_crescent_slash(512, 250, 260, 224, 162, -55, 58, (255, 212, 56, 232), (255, 252, 215, 248))
    wave2 = draw_crescent_slash(512, 244, 260, 194, 152, -40, 46, (52, 245, 206, 210), (228, 255, 248, 235))
    dash_out = add_glow_layer(dash_out, wave2, blur_radius=8.0)
    dash_out = add_glow_layer(dash_out, wave1, blur_radius=10.0)
    s_dash = save_png_under_limit(dash_out, ART_DIR / "spr_char_cyber_monk_dash.png")

    # 4. Ult (Majestic Golden Cyber Lotus Mandala Cut-in!)
    ult_char = fit_centered_canvas(idle_master, 512, 0.83, y_bias=0.05)
    ult_out = Image.new("RGBA", (512, 512), (0, 0, 0, 0))
    mandala = Image.new("RGBA", (512, 512), (0, 0, 0, 0))
    d_m = ImageDraw.Draw(mandala)
    cx, cy = 256, 246
    # Outer geometric cyber halo + 12 lotus petals
    d_m.ellipse((52, 42, 460, 450), outline=(255, 214, 62, 235), width=8)
    d_m.ellipse((72, 62, 440, 430), outline=(56, 246, 212, 220), width=5)
    for i in range(12):
        ang = i * (2 * math.pi / 12.0)
        px = cx + math.cos(ang) * 204
        py = cy + math.sin(ang) * 204
        p_l = (cx + math.cos(ang - 0.14) * 150, cy + math.sin(ang - 0.14) * 150)
        p_r = (cx + math.cos(ang + 0.14) * 150, cy + math.sin(ang + 0.14) * 150)
        col = (255, 206, 52, 215) if i % 2 == 0 else (48, 236, 204, 195)
        d_m.polygon([p_l, (px, py), p_r], fill=col)
        # Orbiting golden/jade beads
        bx = cx + math.cos(ang + math.pi / 12.0) * 184
        by = cy + math.sin(ang + math.pi / 12.0) * 184
        d_m.ellipse((bx - 12, by - 12, bx + 12, by + 12), fill=(52, 245, 208, 245), outline=(14, 20, 26, 240), width=3)
    ult_out = add_glow_layer(ult_out, mandala, blur_radius=9.0)
    ult_out.alpha_composite(ult_char)

    fg_gl = Image.new("RGBA", (512, 512), (0, 0, 0, 0))
    d_fg = ImageDraw.Draw(fg_gl)
    for fx, fy, fr in [(106, 114, 34), (408, 118, 34), (256, 46, 38), (94, 382, 28), (418, 382, 28)]:
        draw_star_flare(d_fg, fx, fy, fr, fr * 0.45, (255, 248, 205, 245))
    ult_out = add_glow_layer(ult_out, fg_gl, blur_radius=6.0)
    s_ult = save_png_under_limit(ult_out, ART_DIR / "spr_char_cyber_monk_ult.png")
    print(f"[MONK] idle={s_idle//1024}KB run={s_run//1024}KB dash={s_dash//1024}KB ult={s_ult//1024}KB")


def build_boss_ai_core_dual(idle_master: Image.Image) -> None:
    """Output 512x512 Idle & superheated crimson-magenta Overclocked Attack forms for AI Core Boss."""
    idle_512 = fit_centered_canvas(idle_master, 512, 0.90)
    s_idle = save_png_under_limit(idle_512, ART_DIR / "spr_enemy_boss_ai_core.png")

    # Overclocked Attack Form: shift cool cyan plasma to fiery crimson-magenta overload + laser star + arcing energy!
    arr = np.array(idle_512.convert("RGBA"), dtype=np.uint8)
    alpha = arr[:, :, 3]
    bgr = cv2.cvtColor(arr[:, :, :3], cv2.COLOR_RGB2BGR)
    hsv = cv2.cvtColor(bgr, cv2.COLOR_BGR2HSV).astype(np.float32)

    # Identify bright cyan energy regions (H in [78..112], S > 50, V > 110) and shift to hot magenta-crimson!
    h_ch, s_ch, v_ch = hsv[:, :, 0], hsv[:, :, 1], hsv[:, :, 2]
    cyan_energy = (alpha > 30) & (h_ch >= 75) & (h_ch <= 118) & (s_ch >= 42) & (v_ch >= 95)
    # Shift cyan -> blazing crimson/magenta (H ~ 166..176 in OpenCV 0..179) + crank saturation & brightness!
    hsv[cyan_energy, 0] = np.clip(164.0 + (h_ch[cyan_energy] - 75.0) * 0.32, 160.0, 179.0)
    hsv[cyan_energy, 1] = np.clip(s_ch[cyan_energy] * 1.28 + 30.0, 0.0, 255.0)
    hsv[cyan_energy, 2] = np.clip(v_ch[cyan_energy] * 1.15 + 15.0, 0.0, 255.0)

    # Deepen dark indigo armor slightly toward menacing violet-black with higher contrast
    armor = (alpha > 30) & (~cyan_energy) & (v_ch < 175)
    hsv[armor, 1] = np.clip(s_ch[armor] * 1.18, 0.0, 255.0)

    # Supercharge the existing central crimson eye
    red_eye = (alpha > 30) & ((h_ch <= 12) | (h_ch >= 158)) & (s_ch >= 70)
    hsv[red_eye, 1] = np.clip(s_ch[red_eye] * 1.25 + 20.0, 0.0, 255.0)
    hsv[red_eye, 2] = np.clip(v_ch[red_eye] * 1.20 + 20.0, 0.0, 255.0)

    re_bgr = cv2.cvtColor(np.clip(hsv, 0, 255).astype(np.uint8), cv2.COLOR_HSV2BGR)
    re_rgb = cv2.cvtColor(re_bgr, cv2.COLOR_BGR2RGB)
    attack_base = Image.fromarray(np.dstack([re_rgb, alpha]), mode="RGBA")

    # Add blazing overclock targeting star, warning prism rings & crimson-cyan crackling arcs
    fx = Image.new("RGBA", (512, 512), (0, 0, 0, 0))
    d = ImageDraw.Draw(fx)
    cx, cy = 256, 254
    d.ellipse((150, 148, 362, 360), outline=(255, 38, 128, 225), width=6)
    d.ellipse((128, 126, 384, 382), outline=(48, 242, 255, 175), width=3)
    # 4-point targeting laser flare from central eye
    draw_star_flare(d, cx, cy, 172, 22, (255, 42, 118, 235))
    draw_star_flare(d, cx, cy, 22, 172, (255, 42, 118, 235))
    draw_star_flare(d, cx, cy, 118, 12, (255, 242, 248, 255))
    draw_star_flare(d, cx, cy, 12, 118, (255, 242, 248, 255))
    # Overclock plasma arcs connecting core to 4 satellite drones
    for pts in [
        [(162, 168), (124, 134), (138, 116), (82, 92)],
        [(350, 168), (390, 132), (376, 112), (432, 92)],
        [(162, 342), (122, 378), (136, 396), (82, 422)],
        [(350, 342), (390, 382), (374, 398), (432, 422)],
    ]:
        d.line(pts, fill=(255, 48, 146, 240), width=8)
        d.line(pts, fill=(255, 238, 250, 255), width=3)

    attack_out = add_glow_layer(attack_base, fx, blur_radius=8.5)
    s_atk = save_png_under_limit(attack_out, ART_DIR / "spr_enemy_boss_ai_core_attack.png")
    print(f"[BOSS AI_CORE] idle={s_idle//1024}KB attack={s_atk//1024}KB")


def build_boss_nailong_dual(idle_master: Image.Image) -> None:
    """Output 512x512 crisp Nailong Idle (from new 1024x1024) + upgraded 512x512 cel-shaded Attack form."""
    idle_512 = fit_centered_canvas(idle_master, 512, 0.90)
    s_idle = save_png_under_limit(idle_512, ART_DIR / "spr_boss_nailong_idle.png")

    # Upgrade existing 256x256 laughing Nailong attack sprite to super-crisp 512x512 anime cel-shaded style
    # matching the new idle sprite: edge-preserving upscale + clean charcoal outline + cyber crown + cyber tie + rage aura!
    old_atk = Image.open(ART_DIR / "spr_boss_nailong_attack.png").convert("RGBA")
    # Upscale 2x with LANCZOS then clean bilateral cel-smoothing + crisp dark ink outline
    up = old_atk.resize((512, 512), Image.Resampling.LANCZOS)
    up_arr = np.array(up, dtype=np.uint8)
    a = up_arr[:, :, 3]
    rgb = up_arr[:, :, :3]

    # Strip any faint jagged boundary pixels on alpha
    a_clean = cv2.GaussianBlur(a, (5, 5), 1.0)
    _, a_bin = cv2.threshold(a_clean, 118, 255, cv2.THRESH_BINARY)
    a_smooth = cv2.GaussianBlur(a_bin, (3, 3), 0.7)

    # Bilateral filter gives crisp anime cel-shading gradients with zero JPEG/upscale noise
    bgr = cv2.cvtColor(rgb, cv2.COLOR_RGB2BGR)
    cel_bgr = cv2.bilateralFilter(bgr, d=9, sigmaColor=55, sigmaSpace=55)
    cel_bgr = cv2.bilateralFilter(cel_bgr, d=7, sigmaColor=40, sigmaSpace=40)
    cel_rgb = cv2.cvtColor(cel_bgr, cv2.COLOR_BGR2RGB)
    # Boost warm vibrant golden yellow to match new idle Nailong palette
    cel_img = Image.fromarray(np.dstack([cel_rgb, a_smooth]), mode="RGBA")
    rgb_only = ImageEnhance.Color(cel_img.convert("RGB")).enhance(1.18)
    rgb_only = ImageEnhance.Contrast(rgb_only).enhance(1.08)
    cel_img = Image.merge("RGBA", (*rgb_only.split(), cel_img.split()[3]))

    # Add crisp thick dark charcoal ink outer contour (matching idle sprite!)
    dilated = cv2.dilate(a_bin, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (9, 9)), iterations=1)
    outline_mask = cv2.GaussianBlur(dilated, (3, 3), 0.5)
    ink_layer = np.zeros((512, 512, 4), dtype=np.uint8)
    ink_layer[:, :, 0] = 28
    ink_layer[:, :, 1] = 22
    ink_layer[:, :, 2] = 26
    ink_layer[:, :, 3] = outline_mask
    outlined = Image.fromarray(ink_layer, mode="RGBA")
    outlined.alpha_composite(cel_img)

    # Fit slightly smaller inside 512x512 so we have room for cyber crown, neon tie & manic shockwave sparks!
    body = fit_centered_canvas(outlined, 512, 0.80, y_bias=0.06)

    # Draw matching crooked glowing cyber crown, flying neon cyber tie & golden-cyan maniacal laugh sparks
    props = Image.new("RGBA", (512, 512), (0, 0, 0, 0))
    d = ImageDraw.Draw(props)
    ink = (26, 20, 26, 255)
    # Cyber Crown perched tilting off the laughing head (around x=318, y=72)
    crown_pts = [
        (280, 68), (294, 34), (314, 52), (336, 28), (344, 56), (368, 44), (356, 86), (284, 82)
    ]
    d.polygon(crown_pts, fill=(255, 208, 66, 255), outline=ink)
    d.line(crown_pts + [crown_pts[0]], fill=ink, width=4)
    # Cyan gem diamond in crown
    d.polygon([(318, 54), (326, 64), (318, 74), (310, 64)], fill=(58, 240, 255, 255), outline=ink)

    # Flying neon cyan cyber tie fluttering out from neck (around x=212, y=132 -> x=136, y=162)
    tie_pts = [(232, 134), (168, 146), (144, 168), (174, 178), (238, 150)]
    d.polygon(tie_pts, fill=(46, 224, 248, 255), outline=ink)
    d.line(tie_pts + [tie_pts[0]], fill=ink, width=4)
    d.line([(222, 144), (166, 162)], fill=(255, 62, 128, 255), width=4)

    # Maniacal laugh sound-wave bursts & golden-cyan overload lightning!
    fx = Image.new("RGBA", (512, 512), (0, 0, 0, 0))
    df = ImageDraw.Draw(fx)
    for r_arc, col in [(62, (255, 198, 42, 235)), (92, (255, 76, 92, 215)), (122, (58, 240, 255, 195))]:
        df.arc((215 - r_arc, 24 - r_arc // 2, 215 + r_arc, 24 + r_arc), start=195, end=295, fill=col, width=7)
    for pts, col in [
        ([(88, 196), (124, 216), (108, 232), (148, 252)], (62, 242, 255, 240)),
        ([(428, 188), (392, 214), (410, 228), (370, 252)], (255, 210, 48, 240)),
        ([(96, 336), (138, 326), (126, 352), (164, 344)], (255, 78, 108, 235)),
        ([(424, 332), (382, 322), (394, 350), (356, 344)], (62, 242, 255, 235)),
    ]:
        df.line(pts, fill=col, width=8)
        df.line(pts, fill=(255, 255, 255, 245), width=3)
    for sx, sy, sr in [(104, 152, 26), (412, 142, 28), (74, 274, 24), (442, 274, 26)]:
        draw_star_flare(df, sx, sy, sr, sr * 0.45, (255, 244, 185, 245))

    final_atk = add_glow_layer(body, fx, blur_radius=7.5)
    final_atk.alpha_composite(props)
    s_atk = save_png_under_limit(final_atk, ART_DIR / "spr_boss_nailong_attack.png")
    print(f"[BOSS NAILONG] idle={s_idle//1024}KB attack={s_atk//1024}KB")


def normalize_cards() -> None:
    """Compress jufufu.png (7.1MB -> <280KB 512x512) and standardize S03/S04 to 512x268."""
    # 1. jufufu.png: 2048x2048 -> 512x512 RGBA < 280KB
    jff_path = CARDS_DIR / "jufufu.png"
    jff_img = Image.open(jff_path).convert("RGBA")
    jff_512 = jff_img.resize((512, 512), Image.Resampling.LANCZOS)
    s_jff = save_png_under_limit(jff_512, jff_path, max_bytes=MAX_JUFUFU_CARD_BYTES)
    print(f"[CARD] jufufu.png -> 512x512 ({s_jff/1024:.1f} KB)")

    # 2. S03_death_defy.png & S04_hupowang.png -> smart center/upper-biased crop to 512x268
    for name, y_focus in [("S03_death_defy.png", 0.36), ("S04_hupowang.png", 0.34)]:
        p = CARDS_DIR / name
        im = Image.open(p).convert("RGBA")
        w, h = im.size
        target_w, target_h = 512, 268
        target_aspect = target_w / target_h
        cur_aspect = w / max(h, 1)
        if cur_aspect < target_aspect:
            # Taller than 512:268 -> crop height cleanly around y_focus
            new_h = int(round(w / target_aspect))
            y0 = int(round((h - new_h) * y_focus))
            y0 = max(0, min(h - new_h, y0))
            cropped = im.crop((0, y0, w, y0 + new_h))
        else:
            new_w = int(round(h * target_aspect))
            x0 = (w - new_w) // 2
            cropped = im.crop((x0, 0, x0 + new_w, h))
        out = cropped.resize((target_w, target_h), Image.Resampling.LANCZOS)
        sz = save_png_under_limit(out, p, max_bytes=MAX_SPRITE_BYTES)
        print(f"[CARD] {name} -> {target_w}x{target_h} ({sz/1024:.1f} KB)")


def build_enemy_svgs(svg_dir: Path) -> dict[str, int]:
    """Write 8 high-craft multi-layer cel-shaded cyber-anime SVG illustrations (1024x1024 viewBox)."""
    svg_dir.mkdir(parents=True, exist_ok=True)
    svgs: dict[str, Tuple[int, str]] = {}

    # 1. Slack-off Slime (摸鱼史莱姆) — 256x256
    svgs["spr_enemy_slime"] = (256, """<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024">
  <defs>
    <radialGradient id="slimeBody" cx="42%" cy="30%" r="68%">
      <stop offset="0%" stop-color="#B8FFF4"/>
      <stop offset="45%" stop-color="#38F2D8"/>
      <stop offset="82%" stop-color="#0EB4C8"/>
      <stop offset="100%" stop-color="#0B6D94"/>
    </radialGradient>
    <linearGradient id="slimeBottom" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0%" stop-color="#1496B8" stop-opacity="0"/>
      <stop offset="100%" stop-color="#083C64" stop-opacity="0.72"/>
    </linearGradient>
    <linearGradient id="fishGrad" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0%" stop-color="#FFE052"/>
      <stop offset="100%" stop-color="#FF7828"/>
    </linearGradient>
    <linearGradient id="phoneScreen" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0%" stop-color="#7AF6FF"/>
      <stop offset="100%" stop-color="#2888FF"/>
    </linearGradient>
  </defs>
  <!-- Cute office headset band arching over dome -->
  <path d="M 225 470 C 210 210, 814 210, 799 470" fill="none" stroke="#141824" stroke-width="52" stroke-linecap="round"/>
  <path d="M 225 470 C 210 210, 814 210, 799 470" fill="none" stroke="#2D354C" stroke-width="28" stroke-linecap="round"/>
  <path d="M 285 320 C 375 235, 650 235, 738 320" fill="none" stroke="#36EEFF" stroke-width="10" stroke-linecap="round"/>
  <!-- Left/Right headset earcups -->
  <rect x="148" y="428" width="94" height="156" rx="38" fill="#283044" stroke="#141824" stroke-width="20"/>
  <rect x="166" y="460" width="24" height="92" rx="12" fill="#32F4FF"/>
  <rect x="782" y="428" width="94" height="156" rx="38" fill="#283044" stroke="#141824" stroke-width="20"/>
  <rect x="834" y="460" width="24" height="92" rx="12" fill="#FF4494"/>
  <!-- Squishy jelly slime dome body -->
  <path d="M 150 695 C 142 465, 274 266, 512 266 C 750 266, 882 465, 874 695 C 868 830, 734 868, 512 868 C 290 868, 156 830, 150 695 Z"
        fill="url(#slimeBody)" stroke="#121622" stroke-width="26" stroke-linejoin="round"/>
  <!-- Lower cel shade -->
  <path d="M 164 692 C 166 815, 304 854, 512 854 C 720 854, 858 815, 860 692 C 742 752, 282 752, 164 692 Z" fill="url(#slimeBottom)"/>
  <!-- Floating cyber fish inside translucent jelly -->
  <g transform="translate(650 405) rotate(-18)">
    <path d="M -56 0 C -36 -38, 28 -38, 54 0 C 28 38, -36 38, -56 0 Z" fill="url(#fishGrad)" stroke="#141824" stroke-width="14"/>
    <polygon points="44,0 84,-28 84,28" fill="#FF9234" stroke="#141824" stroke-width="14" stroke-linejoin="round"/>
    <circle cx="-24" cy="-6" r="8" fill="#141824"/>
    <circle cx="-27" cy="-9" r="3" fill="#FFFFFF"/>
  </g>
  <!-- Floating bubbles inside jelly -->
  <circle cx="310" cy="432" r="24" fill="#D4FFFF" fill-opacity="0.58" stroke="#141824" stroke-width="8"/>
  <circle cx="272" cy="492" r="14" fill="#D4FFFF" fill-opacity="0.52"/>
  <circle cx="748" cy="526" r="18" fill="#D4FFFF" fill-opacity="0.52"/>
  <!-- Glossy anime specular highlights -->
  <ellipse cx="364" cy="368" rx="88" ry="38" transform="rotate(-24 364 368)" fill="#FFFFFF" fill-opacity="0.72"/>
  <ellipse cx="268" cy="436" rx="22" ry="12" transform="rotate(-30 268 436)" fill="#FFFFFF" fill-opacity="0.65"/>
  <!-- Goofy half-lidded sleepy meme eyes -->
  <ellipse cx="388" cy="590" rx="56" ry="52" fill="#FFFFFF" stroke="#121622" stroke-width="18"/>
  <ellipse cx="628" cy="590" rx="56" ry="52" fill="#FFFFFF" stroke="#121622" stroke-width="18"/>
  <circle cx="404" cy="602" r="22" fill="#141824"/>
  <circle cx="644" cy="602" r="22" fill="#141824"/>
  <circle cx="412" cy="592" r="7" fill="#FFFFFF"/>
  <circle cx="652" cy="592" r="7" fill="#FFFFFF"/>
  <!-- Lazy droopy eyelids -->
  <path d="M 326 574 Q 388 594 450 572 L 450 532 L 326 532 Z" fill="#2CEAD2" stroke="#121622" stroke-width="16" stroke-linejoin="round"/>
  <path d="M 566 574 Q 628 594 690 572 L 690 532 L 566 532 Z" fill="#2CEAD2" stroke="#121622" stroke-width="16" stroke-linejoin="round"/>
  <!-- Blush & cheeky wavy smirk -->
  <ellipse cx="308" cy="656" rx="34" ry="18" fill="#FF7CA8" fill-opacity="0.70"/>
  <ellipse cx="708" cy="656" rx="34" ry="18" fill="#FF7CA8" fill-opacity="0.70"/>
  <path d="M 454 676 Q 486 704 514 678 Q 542 704 574 674" fill="none" stroke="#121622" stroke-width="18" stroke-linecap="round"/>
  <!-- Mini glowing smartphone held in jelly paw -->
  <g transform="translate(730 692) rotate(14)">
    <rect x="-52" y="-76" width="104" height="152" rx="20" fill="#1A2032" stroke="#121622" stroke-width="18"/>
    <rect x="-36" y="-58" width="72" height="114" rx="10" fill="url(#phoneScreen)"/>
    <line x1="-22" y1="-26" x2="24" y2="-26" stroke="#FFFFFF" stroke-width="9" stroke-linecap="round"/>
    <line x1="-22" y1="2" x2="14" y2="2" stroke="#FFFFFF" stroke-width="9" stroke-linecap="round"/>
    <circle cx="0" cy="32" r="14" fill="#FFE852"/>
  </g>
  <!-- Cute jelly nub hand holding phone -->
  <ellipse cx="672" cy="738" rx="44" ry="30" transform="rotate(-18 672 738)" fill="#4AF8E0" stroke="#121622" stroke-width="18"/>
  <!-- Headset boom mic -->
  <path d="M 212 562 Q 254 696 416 702" fill="none" stroke="#121622" stroke-width="24" stroke-linecap="round"/>
  <path d="M 212 562 Q 254 696 416 702" fill="none" stroke="#424D6B" stroke-width="10" stroke-linecap="round"/>
  <ellipse cx="426" cy="702" rx="24" ry="16" fill="#283044" stroke="#121622" stroke-width="12"/>
</svg>""")

    # 2. 404 Popup Bomber (弹窗自爆怪) — 256x256
    svgs["spr_enemy_popup_bomber"] = (256, """<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024">
  <defs>
    <linearGradient id="winBar" x1="0" y1="0" x2="1" y2="0">
      <stop offset="0%" stop-color="#FF1E4C"/>
      <stop offset="65%" stop-color="#FF3A52"/>
      <stop offset="100%" stop-color="#D90F3B"/>
    </linearGradient>
    <linearGradient id="winScreen" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0%" stop-color="#1E1833"/>
      <stop offset="100%" stop-color="#0E0B1D"/>
    </linearGradient>
    <radialGradient id="sparkCore" cx="50%" cy="50%" r="50%">
      <stop offset="0%" stop-color="#FFFFFF"/>
      <stop offset="42%" stop-color="#FFE642"/>
      <stop offset="100%" stop-color="#FF3B1F" stop-opacity="0"/>
    </radialGradient>
  </defs>
  <!-- Bomb fuse & crackling neon spark on top right -->
  <path d="M 736 254 C 756 150, 824 128, 868 158" fill="none" stroke="#12141E" stroke-width="38" stroke-linecap="round"/>
  <path d="M 736 254 C 756 150, 824 128, 868 158" fill="none" stroke="#E8B872" stroke-width="16" stroke-linecap="round"/>
  <circle cx="878" cy="166" r="106" fill="url(#sparkCore)"/>
  <polygon points="878,66 898,138 968,128 914,174 956,238 892,198 854,256 854,186 792,166 856,142"
           fill="#FFE84A" stroke="#FF2A3C" stroke-width="14" stroke-linejoin="round"/>
  <circle cx="878" cy="166" r="26" fill="#FFFFFF"/>
  <!-- Stubby mechanical claw arms -->
  <path d="M 164 566 L 82 524 L 96 468" fill="none" stroke="#12141E" stroke-width="46" stroke-linecap="round" stroke-linejoin="round"/>
  <path d="M 164 566 L 82 524 L 96 468" fill="none" stroke="#4A5470" stroke-width="22" stroke-linecap="round" stroke-linejoin="round"/>
  <circle cx="96" cy="462" r="28" fill="#FF2C55" stroke="#12141E" stroke-width="16"/>
  <path d="M 860 566 L 942 524 L 928 468" fill="none" stroke="#12141E" stroke-width="46" stroke-linecap="round" stroke-linejoin="round"/>
  <path d="M 860 566 L 942 524 L 928 468" fill="none" stroke="#4A5470" stroke-width="22" stroke-linecap="round" stroke-linejoin="round"/>
  <circle cx="928" cy="462" r="28" fill="#FF2C55" stroke="#12141E" stroke-width="16"/>
  <!-- Main OS Error Window Chassis -->
  <rect x="136" y="236" width="752" height="638" rx="46" fill="#FF2A52" stroke="#12141E" stroke-width="28"/>
  <rect x="164" y="264" width="696" height="582" rx="30" fill="url(#winScreen)" stroke="#12141E" stroke-width="16"/>
  <!-- Top crimson window title bar -->
  <path d="M 164 294 Q 164 264 194 264 L 830 264 Q 860 264 860 294 L 860 392 L 164 392 Z" fill="url(#winBar)" stroke="#12141E" stroke-width="16"/>
  <!-- Traffic light dots -->
  <circle cx="232" cy="328" r="20" fill="#FFE64A" stroke="#12141E" stroke-width="10"/>
  <circle cx="294" cy="328" r="20" fill="#46F2FF" stroke="#12141E" stroke-width="10"/>
  <!-- Close X box -->
  <rect x="752" y="290" width="76" height="76" rx="14" fill="#FFF0F4" stroke="#12141E" stroke-width="14"/>
  <line x1="772" y1="310" x2="808" y2="346" stroke="#E6163C" stroke-width="16" stroke-linecap="round"/>
  <line x1="808" y1="310" x2="772" y2="346" stroke="#E6163C" stroke-width="16" stroke-linecap="round"/>
  <!-- Glowing yellow warning-triangle angry eyes -->
  <polygon points="366,448 456,608 276,608" fill="#FFE438" stroke="#FF2A4A" stroke-width="18" stroke-linejoin="round"/>
  <rect x="354" y="502" width="24" height="54" rx="10" fill="#141222"/>
  <circle cx="366" cy="580" r="14" fill="#141222"/>
  <polygon points="658,448 748,608 568,608" fill="#FFE438" stroke="#FF2A4A" stroke-width="18" stroke-linejoin="round"/>
  <rect x="646" y="502" width="24" height="54" rx="10" fill="#141222"/>
  <circle cx="658" cy="580" r="14" fill="#141222"/>
  <!-- Fierce furrowed cyber brows -->
  <line x1="274" y1="436" x2="466" y2="494" stroke="#FF345E" stroke-width="26" stroke-linecap="round"/>
  <line x1="750" y1="436" x2="558" y2="494" stroke="#FF345E" stroke-width="26" stroke-linecap="round"/>
  <!-- Maniacal jagged pixel-tooth grin -->
  <path d="M 278 686 L 346 762 L 414 698 L 482 770 L 542 698 L 610 770 L 678 698 L 746 762 L 774 686 L 732 802 L 292 802 Z"
        fill="#FF2858" stroke="#12141E" stroke-width="16" stroke-linejoin="round"/>
  <path d="M 294 694 L 346 752 L 414 690 L 482 760 L 542 690 L 610 760 L 678 690 L 734 752"
        fill="none" stroke="#FFFFFF" stroke-width="18" stroke-linejoin="round" stroke-linecap="round"/>
</svg>""")

    # 3. Danmaku Turret (弹幕炮台怪) — 256x256
    svgs["spr_enemy_danmaku_turret"] = (256, """<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024">
  <defs>
    <linearGradient id="turretHull" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0%" stop-color="#6B4CA8"/>
      <stop offset="52%" stop-color="#3C2A6A"/>
      <stop offset="100%" stop-color="#1E163B"/>
    </linearGradient>
    <linearGradient id="gunMetal" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0%" stop-color="#6A789C"/>
      <stop offset="50%" stop-color="#38425E"/>
      <stop offset="100%" stop-color="#1C2234"/>
    </linearGradient>
    <radialGradient id="cyclopsEye" cx="42%" cy="38%" r="58%">
      <stop offset="0%" stop-color="#FFF0F8"/>
      <stop offset="32%" stop-color="#FF2872"/>
      <stop offset="78%" stop-color="#C80A42"/>
      <stop offset="100%" stop-color="#4A041E"/>
    </radialGradient>
  </defs>
  <!-- Heavy spider tripod legs -->
  <path d="M 358 636 L 194 748 L 132 882" fill="none" stroke="#10121C" stroke-width="64" stroke-linecap="round" stroke-linejoin="round"/>
  <path d="M 358 636 L 194 748 L 132 882" fill="none" stroke="#485474" stroke-width="30" stroke-linecap="round" stroke-linejoin="round"/>
  <path d="M 608 636 L 774 748 L 834 882" fill="none" stroke="#10121C" stroke-width="64" stroke-linecap="round" stroke-linejoin="round"/>
  <path d="M 608 636 L 774 748 L 834 882" fill="none" stroke="#485474" stroke-width="30" stroke-linecap="round" stroke-linejoin="round"/>
  <path d="M 484 676 L 484 894" fill="none" stroke="#10121C" stroke-width="68" stroke-linecap="round"/>
  <path d="M 484 676 L 484 894" fill="none" stroke="#36405C" stroke-width="32" stroke-linecap="round"/>
  <!-- Neon foot pads -->
  <ellipse cx="132" cy="886" rx="52" ry="26" fill="#2A3248" stroke="#10121C" stroke-width="18"/>
  <ellipse cx="834" cy="886" rx="52" ry="26" fill="#2A3248" stroke="#10121C" stroke-width="18"/>
  <ellipse cx="484" cy="902" rx="64" ry="28" fill="#2A3248" stroke="#10121C" stroke-width="18"/>
  <!-- Side neon cyan/magenta ammo drum -->
  <rect x="132" y="388" width="150" height="226" rx="44" fill="#222A40" stroke="#10121C" stroke-width="22"/>
  <rect x="158" y="424" width="98" height="44" rx="16" fill="#32F2FF" stroke="#10121C" stroke-width="10"/>
  <rect x="158" y="486" width="98" height="44" rx="16" fill="#FF3888" stroke="#10121C" stroke-width="10"/>
  <rect x="158" y="548" width="98" height="40" rx="14" fill="#32F2FF" stroke="#10121C" stroke-width="10"/>
  <!-- Rotary triple gatling barrels facing RIGHT -->
  <rect x="614" y="356" width="298" height="62" rx="20" fill="url(#gunMetal)" stroke="#10121C" stroke-width="20"/>
  <rect x="614" y="438" width="322" height="72" rx="22" fill="url(#gunMetal)" stroke="#10121C" stroke-width="20"/>
  <rect x="614" y="530" width="298" height="62" rx="20" fill="url(#gunMetal)" stroke="#10121C" stroke-width="20"/>
  <!-- Barrel clamp & glowing magenta muzzles -->
  <rect x="762" y="344" width="44" height="260" rx="14" fill="#FF2C72" stroke="#10121C" stroke-width="18"/>
  <rect x="886" y="448" width="42" height="52" rx="12" fill="#FF4C94"/>
  <ellipse cx="928" cy="474" rx="14" ry="26" fill="#FFF2FA"/>
  <!-- Armored violet turret head dome -->
  <ellipse cx="474" cy="474" rx="262" ry="232" fill="url(#turretHull)" stroke="#10121C" stroke-width="28"/>
  <!-- Top armor ridge & warning antenna -->
  <path d="M 332 288 C 402 228, 548 228, 618 288 L 584 352 L 366 352 Z" fill="#8C66D8" stroke="#10121C" stroke-width="20" stroke-linejoin="round"/>
  <line x1="474" y1="242" x2="474" y2="146" stroke="#10121C" stroke-width="26" stroke-linecap="round"/>
  <circle cx="474" cy="136" r="32" fill="#32F4FF" stroke="#10121C" stroke-width="16"/>
  <!-- Huge glaring crimson cyclops camera lens -->
  <circle cx="516" cy="482" r="128" fill="#181C2E" stroke="#10121C" stroke-width="22"/>
  <circle cx="516" cy="482" r="102" fill="#384464" stroke="#10121C" stroke-width="14"/>
  <circle cx="516" cy="482" r="82" fill="url(#cyclopsEye)" stroke="#10121C" stroke-width="14"/>
  <!-- Angry metallic lens shutter brow -->
  <path d="M 412 426 L 622 456 L 604 388 L 430 388 Z" fill="#2A204A" stroke="#10121C" stroke-width="16" stroke-linejoin="round"/>
  <circle cx="492" cy="468" r="22" fill="#FFFFFF" fill-opacity="0.90"/>
  <circle cx="546" cy="516" r="10" fill="#FFE0F0" fill-opacity="0.78"/>
</svg>""")

    # 4. Laser Drone (激光无人机) — 256x256
    svgs["spr_enemy_laser_drone"] = (256, """<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024">
  <defs>
    <linearGradient id="droneHull" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0%" stop-color="#4A5B8C"/>
      <stop offset="48%" stop-color="#222C4A"/>
      <stop offset="100%" stop-color="#111629"/>
    </linearGradient>
    <radialGradient id="prismEye" cx="42%" cy="38%" r="58%">
      <stop offset="0%" stop-color="#FFFFFF"/>
      <stop offset="28%" stop-color="#FF3688"/>
      <stop offset="72%" stop-color="#C80A62"/>
      <stop offset="100%" stop-color="#3C0626"/>
    </radialGradient>
    <linearGradient id="thrusterCyan" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0%" stop-color="#B8FFFF"/>
      <stop offset="50%" stop-color="#28ECFF"/>
      <stop offset="100%" stop-color="#0E6CE0" stop-opacity="0.1"/>
    </linearGradient>
  </defs>
  <!-- Swept cyber wing struts -->
  <polygon points="108,434 338,382 338,572 138,548" fill="#1C2540" stroke="#0E1220" stroke-width="24" stroke-linejoin="round"/>
  <polygon points="916,434 686,382 686,572 886,548" fill="#1C2540" stroke="#0E1220" stroke-width="24" stroke-linejoin="round"/>
  <!-- Left & Right hover thruster pods + cyan plasma plumes -->
  <ellipse cx="144" cy="654" rx="46" ry="120" fill="url(#thrusterCyan)"/>
  <ellipse cx="880" cy="654" rx="46" ry="120" fill="url(#thrusterCyan)"/>
  <rect x="86" y="346" width="116" height="252" rx="44" fill="url(#droneHull)" stroke="#0E1220" stroke-width="24"/>
  <rect x="116" y="388" width="56" height="168" rx="22" fill="#2EF2FF" stroke="#0E1220" stroke-width="14"/>
  <rect x="822" y="346" width="116" height="252" rx="44" fill="url(#droneHull)" stroke="#0E1220" stroke-width="24"/>
  <rect x="852" y="388" width="56" height="168" rx="22" fill="#2EF2FF" stroke="#0E1220" stroke-width="14"/>
  <!-- Top dual sensor antennae -->
  <line x1="432" y1="264" x2="378" y2="136" stroke="#0E1220" stroke-width="26" stroke-linecap="round"/>
  <line x1="432" y1="264" x2="378" y2="136" stroke="#32F0FF" stroke-width="10" stroke-linecap="round"/>
  <circle cx="378" cy="130" r="24" fill="#FF2E82" stroke="#0E1220" stroke-width="14"/>
  <line x1="592" y1="264" x2="646" y2="136" stroke="#0E1220" stroke-width="26" stroke-linecap="round"/>
  <line x1="592" y1="264" x2="646" y2="136" stroke="#32F0FF" stroke-width="10" stroke-linecap="round"/>
  <circle cx="646" cy="130" r="24" fill="#FF2E82" stroke="#0E1220" stroke-width="14"/>
  <!-- Bottom laser emitter chin -->
  <polygon points="418,742 606,742 562,866 462,866" fill="#1E2744" stroke="#0E1220" stroke-width="24" stroke-linejoin="round"/>
  <rect x="466" y="796" width="92" height="36" rx="14" fill="#FF3488"/>
  <!-- Angular octagonal drone body -->
  <polygon points="364,234 660,234 776,368 776,632 652,764 372,764 248,632 248,368"
           fill="url(#droneHull)" stroke="#0E1220" stroke-width="28" stroke-linejoin="round"/>
  <!-- Upper metallic highlight bevel -->
  <polygon points="384,268 640,268 728,368 296,368" fill="#687EB8" fill-opacity="0.58"/>
  <!-- Cyan neon edge strips -->
  <line x1="292" y1="418" x2="344" y2="418" stroke="#32F6FF" stroke-width="18" stroke-linecap="round"/>
  <line x1="680" y1="418" x2="732" y2="418" stroke="#32F6FF" stroke-width="18" stroke-linecap="round"/>
  <line x1="292" y1="592" x2="344" y2="592" stroke="#32F6FF" stroke-width="18" stroke-linecap="round"/>
  <line x1="680" y1="592" x2="732" y2="592" stroke="#32F6FF" stroke-width="18" stroke-linecap="round"/>
  <!-- Blazing optical magenta prism eye -->
  <circle cx="512" cy="508" r="158" fill="#0F1426" stroke="#0E1220" stroke-width="22"/>
  <circle cx="512" cy="508" r="134" fill="#2EEFFF" stroke="#0E1220" stroke-width="14"/>
  <circle cx="512" cy="508" r="110" fill="#101528" stroke="#0E1220" stroke-width="12"/>
  <circle cx="512" cy="508" r="88" fill="url(#prismEye)"/>
  <!-- Vertical targeting slit & glare -->
  <ellipse cx="512" cy="508" rx="18" ry="62" fill="#FFF2FA"/>
  <circle cx="484" cy="476" r="20" fill="#FFFFFF"/>
</svg>""")

    # 5. PPT Spinner (PPT 陀螺怪 / 画饼师) — 256x256
    svgs["spr_enemy_ppt_spinner"] = (256, """<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024">
  <defs>
    <linearGradient id="suitGrad" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0%" stop-color="#3C4A74"/>
      <stop offset="55%" stop-color="#1E2540"/>
      <stop offset="100%" stop-color="#101426"/>
    </linearGradient>
    <linearGradient id="greenGlass" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0%" stop-color="#A8FF68"/>
      <stop offset="50%" stop-color="#22F864"/>
      <stop offset="100%" stop-color="#08A642"/>
    </linearGradient>
  </defs>
  <!-- Overhead floating holographic pie-chart halo -->
  <ellipse cx="446" cy="146" rx="206" ry="68" fill="#121626" stroke="#10121C" stroke-width="22"/>
  <ellipse cx="446" cy="146" rx="176" ry="48" fill="#FFD230"/>
  <path d="M 446 146 L 622 146 A 176 48 0 0 1 446 194 Z" fill="#2CF2FF"/>
  <path d="M 446 146 L 446 194 A 176 48 0 0 1 278 158 Z" fill="#FF348C"/>
  <ellipse cx="446" cy="146" rx="76" ry="20" fill="#182038" stroke="#10121C" stroke-width="10"/>
  <!-- Floating ghostly suit coat tail -->
  <path d="M 224 568 C 220 740, 260 886, 446 908 C 632 886, 668 740, 664 568 L 620 518 L 268 518 Z"
        fill="url(#suitGrad)" stroke="#10121C" stroke-width="26" stroke-linejoin="round"/>
  <!-- Sharp suit lapels, white shirt & golden necktie -->
  <polygon points="356,520 536,520 446,724" fill="#F2F7FF" stroke="#10121C" stroke-width="16" stroke-linejoin="round"/>
  <polygon points="418,546 474,546 466,742 446,784 426,742" fill="#FFCC28" stroke="#10121C" stroke-width="16" stroke-linejoin="round"/>
  <polygon points="330,520 398,520 412,676 312,638" fill="#2A3456" stroke="#10121C" stroke-width="16" stroke-linejoin="round"/>
  <polygon points="562,520 494,520 480,676 580,638" fill="#2A3456" stroke="#10121C" stroke-width="16" stroke-linejoin="round"/>
  <!-- Smug head + slick slicked-back cyber pompadour -->
  <circle cx="446" cy="378" r="168" fill="#FFE2C8" stroke="#10121C" stroke-width="26"/>
  <path d="M 274 352 C 266 218, 368 182, 472 192 C 562 200, 622 254, 616 352 C 556 300, 356 284, 274 352 Z"
        fill="#1E2438" stroke="#10121C" stroke-width="24" stroke-linejoin="round"/>
  <path d="M 332 248 Q 438 214 544 252" fill="none" stroke="#4C5D88" stroke-width="22" stroke-linecap="round"/>
  <!-- Neon-green laser pointer sunglasses -->
  <rect x="284" y="324" width="154" height="96" rx="22" fill="url(#greenGlass)" stroke="#10121C" stroke-width="22"/>
  <rect x="462" y="324" width="154" height="96" rx="22" fill="url(#greenGlass)" stroke="#10121C" stroke-width="22"/>
  <line x1="438" y1="356" x2="462" y2="356" stroke="#10121C" stroke-width="22"/>
  <line x1="308" y1="398" x2="364" y2="342" stroke="#FFFFFF" stroke-width="18" stroke-linecap="round"/>
  <line x1="486" y1="398" x2="542" y2="342" stroke="#FFFFFF" stroke-width="18" stroke-linecap="round"/>
  <!-- Cocky pitch smirk -->
  <path d="M 384 468 Q 464 504 532 454" fill="none" stroke="#10121C" stroke-width="18" stroke-linecap="round"/>
  <polygon points="484,474 516,464 502,494" fill="#FFFFFF" stroke="#10121C" stroke-width="8"/>
  <!-- Outstretched arm holding massive spinning 3D holographic pie-chart blade! -->
  <path d="M 612 626 L 748 524" stroke="#10121C" stroke-width="64" stroke-linecap="round"/>
  <path d="M 612 626 L 748 524" stroke="#2D385C" stroke-width="34" stroke-linecap="round"/>
  <!-- Spinning Neon Pie-Chart Blade -->
  <g transform="translate(788 476)">
    <circle cx="0" cy="0" r="176" fill="#FFD028" stroke="#10121C" stroke-width="24"/>
    <path d="M 0 0 L 0 -176 A 176 176 0 0 1 168 54 Z" fill="#2CF2FF" stroke="#10121C" stroke-width="18"/>
    <path d="M 0 0 L 168 54 A 176 176 0 0 1 -118 130 Z" fill="#FF3488" stroke="#10121C" stroke-width="18"/>
    <path d="M 0 0 L -118 130 A 176 176 0 0 1 0 -176 Z" fill="#FFD230" stroke="#10121C" stroke-width="18"/>
    <circle cx="0" cy="0" r="34" fill="#FFFFFF" stroke="#10121C" stroke-width="14"/>
    <!-- Motion spin arcs -->
    <path d="M -186 -92 A 206 206 0 0 1 -68 -196" fill="none" stroke="#36F6FF" stroke-width="14" stroke-linecap="round"/>
    <path d="M 186 92 A 206 206 0 0 1 68 196" fill="none" stroke="#FF4494" stroke-width="14" stroke-linecap="round"/>
  </g>
</svg>""")

    # 6. Vortex Leech (漩涡吸血怪 / 内卷漩涡怪) — 256x256
    svgs["spr_enemy_vortex_leech"] = (256, """<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024">
  <defs>
    <radialGradient id="vortexCore" cx="50%" cy="50%" r="50%">
      <stop offset="0%" stop-color="#341258"/>
      <stop offset="55%" stop-color="#17092E"/>
      <stop offset="100%" stop-color="#090414"/>
    </radialGradient>
    <linearGradient id="tentacleMag" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0%" stop-color="#A842FF"/>
      <stop offset="100%" stop-color="#FF288C"/>
    </linearGradient>
    <linearGradient id="tentacleCyan" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0%" stop-color="#8A3CFF"/>
      <stop offset="100%" stop-color="#2CF4FF"/>
    </linearGradient>
  </defs>
  <!-- 6 spiraling cyber data tentacles -->
  <g stroke="#0D0818" stroke-width="26" stroke-linejoin="round" stroke-linecap="round">
    <path d="M 512 316 C 538 176, 682 114, 796 164 C 718 198, 636 254, 620 356 Z" fill="url(#tentacleMag)"/>
    <path d="M 684 416 C 822 394, 922 508, 898 634 C 846 572, 774 514, 672 528 Z" fill="url(#tentacleCyan)"/>
    <path d="M 632 652 C 734 756, 706 894, 594 934 C 610 854, 608 764, 540 704 Z" fill="url(#tentacleMag)"/>
    <path d="M 442 694 C 388 832, 242 872, 146 802 C 228 776, 314 726, 354 628 Z" fill="url(#tentacleCyan)"/>
    <path d="M 332 562 C 194 584, 98 468, 124 344 C 178 408, 250 462, 352 448 Z" fill="url(#tentacleMag)"/>
    <path d="M 378 368 C 282 258, 314 122, 428 84 C 412 164, 412 254, 480 318 Z" fill="url(#tentacleCyan)"/>
  </g>
  <!-- Neon energy tip orbs on tentacles -->
  <circle cx="796" cy="164" r="28" fill="#FF48A4" stroke="#0D0818" stroke-width="14"/>
  <circle cx="898" cy="634" r="28" fill="#32F4FF" stroke="#0D0818" stroke-width="14"/>
  <circle cx="594" cy="934" r="28" fill="#FF48A4" stroke="#0D0818" stroke-width="14"/>
  <circle cx="146" cy="802" r="28" fill="#32F4FF" stroke="#0D0818" stroke-width="14"/>
  <circle cx="124" cy="344" r="28" fill="#FF48A4" stroke="#0D0818" stroke-width="14"/>
  <circle cx="428" cy="84" r="28" fill="#32F4FF" stroke="#0D0818" stroke-width="14"/>
  <!-- Outer armored violet vortex turbine ring -->
  <circle cx="512" cy="512" r="274" fill="#7C34EC" stroke="#0D0818" stroke-width="28"/>
  <circle cx="512" cy="512" r="228" fill="#FF2C8E" stroke="#0D0818" stroke-width="20"/>
  <circle cx="512" cy="512" r="196" fill="url(#vortexCore)" stroke="#0D0818" stroke-width="18"/>
  <!-- Swirling inner vortex spirals -->
  <path d="M 376 512 A 136 136 0 0 1 564 384" fill="none" stroke="#36F6FF" stroke-width="18" stroke-linecap="round"/>
  <path d="M 648 512 A 136 136 0 0 1 460 640" fill="none" stroke="#FF42A8" stroke-width="18" stroke-linecap="round"/>
  <!-- Fierce glowing cyber eyes -->
  <polygon points="366,436 482,482 384,524" fill="#FF2E88" stroke="#0D0818" stroke-width="14" stroke-linejoin="round"/>
  <polygon points="658,436 542,482 640,524" fill="#FF2E88" stroke="#0D0818" stroke-width="14" stroke-linejoin="round"/>
  <circle cx="422" cy="482" r="18" fill="#FFFFFF"/>
  <circle cx="602" cy="482" r="18" fill="#FFFFFF"/>
  <!-- Glowing jagged cyber vortex maw -->
  <path d="M 402 586 L 438 634 L 474 592 L 512 642 L 550 592 L 586 634 L 622 586 L 592 666 L 432 666 Z"
        fill="#32F6FF" stroke="#0D0818" stroke-width="14" stroke-linejoin="round"/>
</svg>""")

    # 7. Elite KPI Enforcer (KPI 监工精英) — 320x320
    svgs["spr_enemy_elite_kpi"] = (320, """<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024">
  <defs>
    <linearGradient id="kpiArmor" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0%" stop-color="#583C86"/>
      <stop offset="52%" stop-color="#2D1D4C"/>
      <stop offset="100%" stop-color="#160E28"/>
    </linearGradient>
    <linearGradient id="kpiRed" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0%" stop-color="#FF3A5C"/>
      <stop offset="100%" stop-color="#B80C2E"/>
    </linearGradient>
    <linearGradient id="kpiGold" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0%" stop-color="#FFF078"/>
      <stop offset="52%" stop-color="#FFBC26"/>
      <stop offset="100%" stop-color="#C8760C"/>
    </linearGradient>
  </defs>
  <!-- Bulky heavy armored mecha legs -->
  <rect x="302" y="742" width="152" height="196" rx="34" fill="#22173B" stroke="#0E0B18" stroke-width="26"/>
  <rect x="570" y="742" width="152" height="196" rx="34" fill="#22173B" stroke="#0E0B18" stroke-width="26"/>
  <rect x="282" y="868" width="192" height="72" rx="22" fill="url(#kpiRed)" stroke="#0E0B18" stroke-width="24"/>
  <rect x="550" y="868" width="192" height="72" rx="22" fill="url(#kpiRed)" stroke="#0E0B18" stroke-width="24"/>
  <!-- Massive crimson-gold spiked shoulder pauldrons -->
  <path d="M 88 378 C 88 278, 224 252, 342 296 L 342 524 L 122 508 Z" fill="url(#kpiRed)" stroke="#0E0B18" stroke-width="26" stroke-linejoin="round"/>
  <rect x="132" y="346" width="162" height="44" rx="14" fill="url(#kpiGold)" stroke="#0E0B18" stroke-width="14"/>
  <path d="M 936 378 C 936 278, 800 252, 682 296 L 682 524 L 902 508 Z" fill="url(#kpiRed)" stroke="#0E0B18" stroke-width="26" stroke-linejoin="round"/>
  <rect x="730" y="346" width="162" height="44" rx="14" fill="url(#kpiGold)" stroke="#0E0B18" stroke-width="14"/>
  <!-- Heavy armored gauntlets (left holding glowing KPI clipboard/baton, right power fist) -->
  <rect x="114" y="520" width="146" height="202" rx="38" fill="#2A1C46" stroke="#0E0B18" stroke-width="24"/>
  <rect x="128" y="654" width="118" height="48" rx="14" fill="url(#kpiGold)" stroke="#0E0B18" stroke-width="14"/>
  <rect x="764" y="520" width="146" height="202" rx="38" fill="#2A1C46" stroke="#0E0B18" stroke-width="24"/>
  <rect x="778" y="654" width="118" height="48" rx="14" fill="url(#kpiGold)" stroke="#0E0B18" stroke-width="14"/>
  <!-- Wide armored corporate suit torso -->
  <path d="M 248 332 L 776 332 L 732 782 L 292 782 Z" fill="url(#kpiArmor)" stroke="#0E0B18" stroke-width="28" stroke-linejoin="round"/>
  <!-- White shirt collar + glowing crimson power necktie + gold belt -->
  <polygon points="392,332 632,332 512,592" fill="#F4F7FF" stroke="#0E0B18" stroke-width="18" stroke-linejoin="round"/>
  <polygon points="468,358 556,358 544,668 512,728 480,668" fill="url(#kpiRed)" stroke="#0E0B18" stroke-width="18" stroke-linejoin="round"/>
  <rect x="492" y="458" width="40" height="26" rx="8" fill="url(#kpiGold)" stroke="#0E0B18" stroke-width="10"/>
  <rect x="284" y="712" width="456" height="62" rx="18" fill="#181228" stroke="#0E0B18" stroke-width="20"/>
  <rect x="444" y="704" width="136" height="78" rx="18" fill="url(#kpiGold)" stroke="#0E0B18" stroke-width="18"/>
  <!-- Armored helm + golden crown crest + blazing red visor -->
  <rect x="336" y="136" width="352" height="224" rx="76" fill="#3B2960" stroke="#0E0B18" stroke-width="26"/>
  <!-- Golden crown crest -->
  <polygon points="384,154 422,68 474,122 512,56 550,122 602,68 640,154"
           fill="url(#kpiGold)" stroke="#0E0B18" stroke-width="22" stroke-linejoin="round"/>
  <!-- Glowing crimson cyber visor sunglasses -->
  <rect x="318" y="216" width="388" height="92" rx="28" fill="#120E20" stroke="#0E0B18" stroke-width="20"/>
  <rect x="342" y="236" width="340" height="52" rx="18" fill="#FF1E48"/>
  <rect x="366" y="246" width="174" height="18" rx="9" fill="#FFE6EE"/>
  <circle cx="628" cy="262" r="14" fill="#FFFFFF"/>
</svg>""")

    # 8. Elite Penguin Gentleman (高雅企鹅精英 — 礼帽 + 墨镜 + 领带 + 黑伞细剑) — 320x320
    svgs["spr_enemy_elite_penguin"] = (320, """<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024">
  <defs>
    <linearGradient id="tuxGrad" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0%" stop-color="#363E56"/>
      <stop offset="48%" stop-color="#191D2C"/>
      <stop offset="100%" stop-color="#0C0E18"/>
    </linearGradient>
    <linearGradient id="bellyGrad" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0%" stop-color="#FFFFFF"/>
      <stop offset="78%" stop-color="#E4ECFA"/>
      <stop offset="100%" stop-color="#C2D0E8"/>
    </linearGradient>
    <linearGradient id="goldBand" x1="0" y1="0" x2="1" y2="0">
      <stop offset="0%" stop-color="#FFDF66"/>
      <stop offset="100%" stop-color="#F29E1C"/>
    </linearGradient>
  </defs>
  <!-- Cute orange webbed feet -->
  <ellipse cx="348" cy="912" rx="92" ry="42" fill="#FF9824" stroke="#0B0D14" stroke-width="24"/>
  <ellipse cx="556" cy="912" rx="92" ry="42" fill="#FF9824" stroke="#0B0D14" stroke-width="24"/>
  <!-- Left flipper wing on hip -->
  <path d="M 228 536 C 118 594, 108 726, 178 784 C 228 732, 248 666, 264 606 Z"
        fill="url(#tuxGrad)" stroke="#0B0D14" stroke-width="24" stroke-linejoin="round"/>
  <!-- Dapper tall tuxedo penguin body -->
  <ellipse cx="448" cy="634" rx="236" ry="274" fill="url(#tuxGrad)" stroke="#0B0D14" stroke-width="28"/>
  <!-- Crisp white gentleman shirt belly -->
  <ellipse cx="472" cy="662" rx="146" ry="214" fill="url(#bellyGrad)" stroke="#0B0D14" stroke-width="18"/>
  <!-- Tuxedo coat lapels -->
  <polygon points="318,468 418,488 378,742 292,658" fill="#1F2438" stroke="#0B0D14" stroke-width="16" stroke-linejoin="round"/>
  <polygon points="622,468 526,488 566,742 638,658" fill="#1F2438" stroke="#0B0D14" stroke-width="16" stroke-linejoin="round"/>
  <!-- Crimson silk necktie + gold tie clip -->
  <polygon points="444,484 504,484 494,742 474,790 454,742" fill="#F01E44" stroke="#0B0D14" stroke-width="18" stroke-linejoin="round"/>
  <circle cx="474" cy="494" r="26" fill="#FF3258" stroke="#0B0D14" stroke-width="14"/>
  <rect x="444" y="614" width="60" height="22" rx="8" fill="url(#goldBand)" stroke="#0B0D14" stroke-width="10"/>
  <!-- Round sleek penguin head -->
  <circle cx="454" cy="364" r="168" fill="url(#tuxGrad)" stroke="#0B0D14" stroke-width="28"/>
  <ellipse cx="496" cy="412" rx="102" ry="74" fill="#F6FAFF"/>
  <!-- Sharp confident orange beak -->
  <polygon points="532,374 686,408 532,448" fill="#FFA424" stroke="#0B0D14" stroke-width="22" stroke-linejoin="round"/>
  <line x1="546" y1="414" x2="646" y2="412" stroke="#0B0D14" stroke-width="12" stroke-linecap="round"/>
  <!-- Sleek neon-reflective black gentleman sunglasses -->
  <rect x="336" y="302" width="118" height="74" rx="18" fill="#101420" stroke="#0B0D14" stroke-width="18"/>
  <rect x="474" y="302" width="118" height="74" rx="18" fill="#101420" stroke="#0B0D14" stroke-width="18"/>
  <line x1="454" y1="328" x2="474" y2="328" stroke="#0B0D14" stroke-width="18"/>
  <line x1="358" y1="358" x2="410" y2="318" stroke="#4CF8FF" stroke-width="16" stroke-linecap="round"/>
  <line x1="496" y1="358" x2="548" y2="318" stroke="#4CF8FF" stroke-width="16" stroke-linecap="round"/>
  <!-- Tall aristocratic black top hat with crimson & gold ribbon -->
  <rect x="276" y="210" width="356" height="44" rx="22" fill="#262D42" stroke="#0B0D14" stroke-width="22"/>
  <rect x="328" y="54" width="252" height="172" rx="22" fill="url(#tuxGrad)" stroke="#0B0D14" stroke-width="24"/>
  <rect x="332" y="168" width="244" height="44" fill="#E81E44" stroke="#0B0D14" stroke-width="14"/>
  <rect x="332" y="162" width="244" height="16" fill="url(#goldBand)"/>
  <!-- Gleaming black cyber umbrella rapier wielded forward -->
  <g transform="translate(652 608) rotate(-22)">
    <!-- Golden curved J-handle -->
    <path d="M -92 4 C -132 4, -142 54, -104 62" fill="none" stroke="#0B0D14" stroke-width="34" stroke-linecap="round"/>
    <path d="M -92 4 C -132 4, -142 54, -104 62" fill="none" stroke="#FFD038" stroke-width="16" stroke-linecap="round"/>
    <!-- Folded sleek black umbrella canopy blade -->
    <polygon points="-84,-24 228,-12 228,20 -84,32" fill="#1E2336" stroke="#0B0D14" stroke-width="20" stroke-linejoin="round"/>
    <line x1="-58" y1="4" x2="210" y2="4" stroke="#46F4FF" stroke-width="10" stroke-linecap="round"/>
    <!-- Razor silver cyber rapier tip -->
    <polygon points="222,-14 328,4 222,22" fill="#EAF6FF" stroke="#0B0D14" stroke-width="16" stroke-linejoin="round"/>
    <polygon points="230,-4 304,4 230,12" fill="#52F6FF"/>
  </g>
  <!-- Right wing gripping umbrella handle -->
  <ellipse cx="604" cy="634" rx="54" ry="38" transform="rotate(-18 604 634)" fill="#1E2336" stroke="#0B0D14" stroke-width="22"/>
</svg>""")

    out_sizes: dict[str, int] = {}
    for name, (target_px, content) in svgs.items():
        (svg_dir / f"{name}.svg").write_text(content, encoding="utf-8")
        out_sizes[name] = target_px
    return out_sizes


def rasterize_svgs_with_godot(svg_dir: Path, raw_png_dir: Path) -> None:
    """Invoke Godot 4.7.2 headless ThorVG engine to rasterize SVGs cleanly at 1024x1024 RGBA."""
    raw_png_dir.mkdir(parents=True, exist_ok=True)
    gd_script = REPO_ROOT / "tools" / "_tmp_rasterize_svgs.gd"
    gd_code = f'''extends SceneTree

func _init() -> void:
\tvar src_dir: String = "{svg_dir.as_posix()}"
\tvar dst_dir: String = "{raw_png_dir.as_posix()}"
\tvar files: PackedStringArray = DirAccess.get_files_at(src_dir)
\tvar count: int = 0
\tfor f: String in files:
\t\tif not f.ends_with(".svg"):
\t\t\tcontinue
\t\tvar svg_text: String = FileAccess.get_file_as_string(src_dir + "/" + f)
\t\tvar img: Image = Image.new()
\t\tvar err: Error = img.load_svg_from_string(svg_text, 1.0)
\t\tif err != OK:
\t\t\tpush_error("Failed to rasterize SVG: " + f + " err=" + str(err))
\t\t\tcontinue
\t\tvar out_name: String = f.get_basename() + ".png"
\t\tvar save_err: Error = img.save_png(dst_dir + "/" + out_name)
\t\tif save_err == OK:
\t\t\tcount += 1
\tquit(0 if count > 0 else 1)
'''
    gd_script.write_text(gd_code, encoding="utf-8")
    try:
        with tempfile.TemporaryDirectory() as tmp_appdata:
            env = os.environ.copy()
            env["APPDATA"] = tmp_appdata
            cmd = [str(GODOT_EXE), "--headless", "--path", str(REPO_ROOT), "--script", str(gd_script)]
            res = subprocess.run(cmd, env=env, capture_output=True, text=True, timeout=60)
            if res.returncode != 0:
                print("GODOT SVG RASTER STDERR:", res.stderr)
                raise RuntimeError(f"Godot SVG rasterizer exited with code {res.returncode}")
    finally:
        if gd_script.exists():
            gd_script.unlink()


def finish_svg_enemies(raw_png_dir: Path, target_sizes: dict[str, int]) -> None:
    """Apply subtle neon rim sheen & crisp LANCZOS downsampling to target 256x256 / 320x320 PNGs."""
    for name, out_px in target_sizes.items():
        raw_p = raw_png_dir / f"{name}.png"
        if not raw_p.exists():
            raise FileNotFoundError(f"Missing rasterized enemy PNG: {raw_p}")
        im = Image.open(raw_p).convert("RGBA")
        fitted = fit_centered_canvas(im, out_px, fill_ratio=0.90)
        sz = save_png_under_limit(fitted, ART_DIR / f"{name}.png")
        print(f"[ENEMY SVG] {name}.png -> {out_px}x{out_px} ({sz/1024:.1f} KB)")


def main() -> None:
    print("=== Stage 13 Visual Overhaul Asset Pipeline ===")

    # 1. Compress & standardize oversized/non-standard cards
    normalize_cards()

    # 2. Cutout AI-generated high-res base masters (1024x1024)
    lin_master = cutout_zero_fringe_rgba(BRAIN_DIR / "spr_char_lin_jiaban_1798082152163.jpg")
    juan_master = cutout_zero_fringe_rgba(BRAIN_DIR / "spr_char_juan_aqiang_1798082154194.jpg")
    juan_v2 = cutout_zero_fringe_rgba(BRAIN_DIR / "spr_char_juan_aqiang_v2_1798082237107.jpg")
    monk_master = cutout_zero_fringe_rgba(BRAIN_DIR / "spr_char_cyber_monk_1798082151879.jpg")
    monk_v3 = cutout_zero_fringe_rgba(BRAIN_DIR / "spr_char_cyber_monk_v3_1798082292209.jpg")
    nailong_idle_master = cutout_zero_fringe_rgba(BRAIN_DIR / "spr_boss_nailong_idle_v2_1798082189552.jpg")
    ai_core_master = cutout_zero_fringe_rgba(BRAIN_DIR / "spr_enemy_boss_ai_core_1798082147031.jpg")
    nian_atk_master = cutout_zero_fringe_rgba(BRAIN_DIR / "spr_enemy_boss_nian_attack_1798082198646.jpg")
    # Flip Keyboard Warrior horizontally so it faces RIGHT by default (matching EnemyBase convention)
    kb_master = cutout_zero_fringe_rgba(BRAIN_DIR / "spr_enemy_keyboard_warrior_1798082321336.jpg", flip_h=True)

    # 3. Build 3 heroes x 4 poses (12 PNGs, 512x512)
    build_hero_poses_lin(lin_master)
    build_hero_poses_juan(juan_master, juan_v2)
    build_hero_poses_monk(monk_master, monk_v3)

    # 4. Build Boss dual-form sprites (512x512)
    build_boss_nailong_dual(nailong_idle_master)
    build_boss_ai_core_dual(ai_core_master)
    nian_atk_512 = fit_centered_canvas(nian_atk_master, 512, 0.90)
    s_nian_atk = save_png_under_limit(nian_atk_512, ART_DIR / "spr_enemy_boss_nian_attack.png")
    print(f"[BOSS NIAN] attack={s_nian_atk//1024}KB")

    # 5. Keyboard Warrior enemy (256x256)
    kb_256 = fit_centered_canvas(kb_master, 256, 0.90)
    s_kb = save_png_under_limit(kb_256, ART_DIR / "spr_enemy_keyboard_warrior.png")
    print(f"[ENEMY AI] spr_enemy_keyboard_warrior.png -> 256x256 ({s_kb/1024:.1f} KB)")

    # 6. Build & rasterize remaining 8 enemies via Godot ThorVG 1024x1024 -> 256x256 / 320x320
    with tempfile.TemporaryDirectory() as tmp_dir:
        tmp_path = Path(tmp_dir)
        svg_dir = tmp_path / "svgs"
        raw_dir = tmp_path / "raw_pngs"
        target_sizes = build_enemy_svgs(svg_dir)
        rasterize_svgs_with_godot(svg_dir, raw_dir)
        finish_svg_enemies(raw_dir, target_sizes)

    print("=== ALL 29 ASSETS BUILT SUCCESSFULLY ===")


if __name__ == "__main__":
    main()
