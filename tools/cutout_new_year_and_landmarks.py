#!/usr/bin/env python3
"""
Zero-white-fringe multi-component cutout tool for Cyber Nian Boss & 8 Landmark/Anchor buildings.
Preserves floating parts (sky lanterns, floating ingots, shoulder rocket pods) while eliminating
all white background & white edge halo against dark arenas.
"""

from __future__ import annotations

from pathlib import Path
import cv2
import numpy as np
from PIL import Image

REPO_ROOT = Path(__file__).resolve().parent.parent
ART_DIR = REPO_ROOT / "assets" / "art"
BRAIN_DIR = Path(r"C:\Users\俞波\.gemini\antigravity\brain\07fa69e5-07eb-4c53-a848-d81c777fc867")

ITEMS: list[tuple[str, str, int]] = [
    ("cyber_nian_boss_sprite_1798008331420.jpg", "spr_enemy_boss_nian.png", 512),
    ("cyber_cny_firecracker_cannon_pagoda_v2_1798008279589.jpg", "bld_ny_firecracker_tower.png", 384),
    ("cyber_fortune_money_tree_pavilion_1798008288478.jpg", "bld_ny_fortune_tree.png", 384),
    ("cyber_hotpot_dumpling_stall_1798008310888.jpg", "bld_ny_hotpot_stall.png", 384),
    ("cyber_lion_drum_stage_1798008243036.jpg", "bld_ny_lion_drum.png", 384),
    ("cyber_dragon_totem_pillar_1798008248819.jpg", "bld_ny_dragon_pillar.png", 384),
    ("cyber_sky_lantern_wishing_shrine_altar_1798008324129.jpg", "bld_ny_wish_altar.png", 384),
    ("cyberpunk_punch_clock_kiosk_1798008237180.jpg", "bld_s1_punch_clock.png", 384),
    ("quantum_overclock_cooling_spire_1798008238123.jpg", "bld_s2_overclock_tower.png", 384),
]


def cutout_multi_component_zero_fringe(src_path: Path, out_size: int) -> Image.Image:
    pil_img = Image.open(src_path).convert("RGB")
    rgb = np.array(pil_img, dtype=np.uint8)
    h, w = rgb.shape[:2]

    r = rgb[:, :, 0].astype(np.int16)
    g = rgb[:, :, 1].astype(np.int16)
    b = rgb[:, :, 2].astype(np.int16)
    cmax = np.maximum(np.maximum(r, g), b)
    cmin = np.minimum(np.minimum(r, g), b)
    chroma = cmax - cmin
    luma = 0.299 * r + 0.587 * g + 0.114 * b

    # Background candidates: pure white / near-white neutral pixels
    bg_cand = (
        ((luma > 230.0) & (chroma < 28))
        | ((luma > 214.0) & (chroma < 16))
        | ((luma > 243.0) & (chroma < 45))
    ).astype(np.uint8)

    # Border-seeded flood fill so interior white teeth/steam/highlights stay intact
    bg_connected = np.zeros((h, w), dtype=np.uint8)
    ff_mask = np.zeros((h + 2, w + 2), dtype=np.uint8)
    work = bg_cand.copy()
    seeds: list[tuple[int, int]] = []
    for x in range(0, w, 2):
        seeds.append((x, 0))
        seeds.append((x, h - 1))
    for y in range(0, h, 2):
        seeds.append((0, y))
        seeds.append((w - 1, y))
    for sx, sy in seeds:
        if work[sy, sx] == 1 and bg_connected[sy, sx] == 0:
            tmp = work.copy()
            ff_mask[:] = 0
            cv2.floodFill(tmp, ff_mask, (sx, sy), 2)
            bg_connected[tmp == 2] = 1

    # Also remove completely enclosed pure-white gaps (e.g. under archways, between pillars/cables)
    enclosed_white = (bg_connected == 0) & (luma > 244.0) & (chroma < 12)
    num_w, w_labels, w_stats, _ = cv2.connectedComponentsWithStats(enclosed_white.astype(np.uint8), connectivity=4)
    for lbl in range(1, num_w):
        if w_stats[lbl, cv2.CC_STAT_AREA] >= 120:
            bg_connected[w_labels == lbl] = 1

    fg = np.where(bg_connected == 0, 255, 0).astype(np.uint8)

    # Keep all substantial foreground components (preserves floating lanterns, ingots, pods; drops tiny dust)
    num_fg, fg_labels, fg_stats, _ = cv2.connectedComponentsWithStats(fg, connectivity=8)
    clean_fg = np.zeros_like(fg)
    for lbl in range(1, num_fg):
        if fg_stats[lbl, cv2.CC_STAT_AREA] >= 90:
            clean_fg[fg_labels == lbl] = 255

    # Gentle 1px inward trim to remove white anti-aliasing fringe
    k1 = cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (3, 3))
    fg_trimmed = cv2.erode(clean_fg, k1, iterations=1)

    # Color decontamination along the outer 3px boundary
    k_deep = cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (7, 7))
    fg_deep = cv2.erode(fg_trimmed, k_deep, iterations=1)
    inv_deep = np.where(fg_deep > 0, 0, 255).astype(np.uint8)
    _, nearest_idx = cv2.distanceTransformWithLabels(inv_deep, cv2.DIST_L2, 5, labelType=cv2.DIST_LABEL_PIXEL)
    deep_ys, deep_xs = np.where(fg_deep > 0)
    clean_rgb = rgb.copy()
    if len(deep_ys) > 0:
        edge_ring = (fg_trimmed > 0) & (fg_deep == 0)
        white_bleed = edge_ring & ((luma > 196.0) & (chroma < 48))
        ey, ex = np.where(white_bleed)
        if len(ey) > 0:
            lbls = nearest_idx[ey, ex] - 1
            valid = (lbls >= 0) & (lbls < len(deep_ys))
            ey, ex, lbls = ey[valid], ex[valid], lbls[valid]
            clean_rgb[ey, ex] = rgb[deep_ys[lbls], deep_xs[lbls]]

    # Subtle 1px feather on alpha for smooth antialiasing
    alpha = cv2.GaussianBlur(fg_trimmed, (3, 3), 0.55)
    alpha = np.where(fg_trimmed > 0, np.maximum(alpha, 180), np.where(clean_fg > 0, alpha // 2, 0)).astype(np.uint8)

    rgba = np.dstack([clean_rgb, alpha])
    ys, xs = np.where(alpha > 20)
    if len(ys) == 0:
        return Image.new("RGBA", (out_size, out_size), (0, 0, 0, 0))

    y0, y1 = int(ys.min()), int(ys.max()) + 1
    x0, x1 = int(xs.min()), int(xs.max()) + 1
    cropped = Image.fromarray(rgba[y0:y1, x0:x1], mode="RGBA")

    pad = int(round(out_size * 0.05))
    avail = out_size - pad * 2
    cw, ch = cropped.size
    scale = min(avail / max(cw, 1), avail / max(ch, 1))
    nw, nh = max(1, int(round(cw * scale))), max(1, int(round(ch * scale)))
    resized = cropped.resize((nw, nh), Image.Resampling.LANCZOS)

    canvas = Image.new("RGBA", (out_size, out_size), (0, 0, 0, 0))
    ox = (out_size - nw) // 2
    oy = (out_size - nh) // 2
    canvas.paste(resized, (ox, oy), resized)
    return canvas


def main() -> None:
    ART_DIR.mkdir(parents=True, exist_ok=True)
    for src_name, dst_name, sz in ITEMS:
        src = BRAIN_DIR / src_name
        dst = ART_DIR / dst_name
        out_img = cutout_multi_component_zero_fringe(src, sz)
        out_img.save(dst, format="PNG")
        print(f"OK {dst_name} ({out_img.size[0]}x{out_img.size[1]})")


if __name__ == "__main__":
    main()
