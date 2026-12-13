#!/usr/bin/env python3
"""
Zero-white-fringe cutout tool for BOSS1.png (idle) & BOSS2.png (attack).

Pipeline:
1. Border-seeded flood-fill removing pure white background AND soft neutral-grey
   floor shadow while preserving enclosed bright features (e.g. teeth, eyes, belly).
2. Largest connected component selection + interior hole fill.
3. Inward alpha erosion (2px) + Voronoi nearest-interior RGB color decontamination
   so semi-transparent edge pixels NEVER carry white halo bleed on dark backgrounds.
4. Consistent bottom-baseline 256x256 RGBA output so idle <-> attack swap stays
   firmly planted without vertical jitter:
   - assets/art/spr_boss_nailong_idle.png
   - assets/art/spr_boss_nailong_attack.png
"""

from __future__ import annotations

import sys
from pathlib import Path

import cv2
import numpy as np
from PIL import Image


REPO_ROOT = Path(__file__).resolve().parent.parent
CARDS_DIR = REPO_ROOT / "assets" / "art" / "cards"
ART_DIR = REPO_ROOT / "assets" / "art"


def cutout_white_bg_zero_fringe(src_path: Path, out_size: int = 256) -> tuple[Image.Image, float, float]:
    pil_img = Image.open(src_path).convert("RGB")
    rgb = np.array(pil_img, dtype=np.uint8)
    h, w = rgb.shape[:2]

    r = rgb[:, :, 0].astype(np.int16)
    g = rgb[:, :, 1].astype(np.int16)
    b = rgb[:, :, 2].astype(np.int16)
    cmax = np.maximum(np.maximum(r, g), b)
    cmin = np.minimum(np.minimum(r, g), b)
    chroma = cmax - cmin
    luma = (0.299 * r + 0.587 * g + 0.114 * b)

    # Background candidates:
    # - White / near-white neutral pixels anywhere connected to perimeter
    # - Subtle light-grey ground shadow under feet (bottom 22% of image)
    yy = np.arange(h)[:, None]
    is_bottom_zone = yy >= int(h * 0.78)
    is_floor_zone = yy >= int(h * 0.88)
    bg_cand = (
        ((luma > 218.0) & (chroma < 30))
        | ((luma > 195.0) & (chroma < 18))
        | (is_bottom_zone & (luma > 155.0) & (chroma < 34))
        | (is_floor_zone & (luma > 165.0))
    ).astype(np.uint8)

    # Border-seeded flood fill so interior white teeth / sclera are NEVER removed.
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

    # Also remove any neutral white/grey enclosed pockets in the lower 45% of the image
    # (between the legs and under the feet, where no white teeth/eyes exist).
    lower_neutral = (yy >= int(h * 0.58)) & (bg_cand == 1)
    bg_connected[lower_neutral] = 1

    fg = np.where(bg_connected == 0, 255, 0).astype(np.uint8)

    # Keep only largest connected foreground component (removes isolated dust).
    num_labels, labels, stats, _ = cv2.connectedComponentsWithStats(fg, connectivity=8)
    if num_labels > 1:
        largest = 1 + int(np.argmax(stats[1:, cv2.CC_STAT_AREA]))
        fg = np.where(labels == largest, 255, 0).astype(np.uint8)

    # Fill ONLY small enclosed holes in the upper 58% (e.g. teeth/eyes), never re-filling leg gap.
    inv = cv2.bitwise_not(fg)
    inv_ff = inv.copy()
    hole_mask = np.zeros((h + 2, w + 2), dtype=np.uint8)
    for sx, sy in [(0, 0), (w - 1, 0), (0, h - 1), (w - 1, h - 1)]:
        if inv_ff[sy, sx] == 255:
            cv2.floodFill(inv_ff, hole_mask, (sx, sy), 128)
    upper_holes = (inv_ff == 255) & (yy < int(h * 0.58))
    fg[upper_holes] = 255

    # Erode 2px inward to completely remove anti-aliased white border halo pixels.
    erode_px = max(1, int(round(min(h, w) / 240.0)))
    k_erode = cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (erode_px * 2 + 1, erode_px * 2 + 1))
    fg_trimmed = cv2.erode(fg, k_erode, iterations=1)

    # Color decontamination (defringe): build deep interior mask (4px inside) and replace
    # white-contaminated boundary pixels with nearest deep interior pixel RGB.
    k_deep = cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (7, 7))
    fg_deep = cv2.erode(fg_trimmed, k_deep, iterations=1)
    # Mark deep foreground as 0 for distanceTransformWithLabels (it finds nearest 0 pixel).
    inv_deep = np.where(fg_deep > 0, 0, 255).astype(np.uint8)
    _, nearest_idx = cv2.distanceTransformWithLabels(inv_deep, cv2.DIST_L2, 5, labelType=cv2.DIST_LABEL_PIXEL)

    deep_ys, deep_xs = np.where(fg_deep > 0)
    clean_rgb = rgb.copy()
    if len(deep_ys) > 0:
        # distanceTransformWithLabels assigns 1-based label indices in row-major order of zero pixels.
        edge_ring = (fg_trimmed > 0) & (fg_deep == 0)
        white_bleed = edge_ring & ((luma > 180.0) & (chroma < 55))
        ey, ex = np.where(white_bleed)
        if len(ey) > 0:
            lbls = nearest_idx[ey, ex] - 1
            lbls = np.clip(lbls, 0, len(deep_ys) - 1)
            clean_rgb[ey, ex] = rgb[deep_ys[lbls], deep_xs[lbls]]

    # Smooth anti-aliased alpha without outer bright bleed.
    alpha_f = cv2.GaussianBlur(fg_trimmed.astype(np.float32), (0, 0), sigmaX=0.8, sigmaY=0.8) / 255.0
    alpha_tight = np.clip((alpha_f - 0.30) / 0.60, 0.0, 1.0)
    alpha_u8 = (alpha_tight * 255.0).astype(np.uint8)

    # Premultiply check: ensure fully transparent pixels have RGB=0 so linear filtering never samples white!
    clean_rgb[alpha_u8 == 0] = 0
    rgba = np.dstack([clean_rgb, alpha_u8])

    # Auto-crop tight bounding box & bottom-baseline fit onto 256x256 canvas.
    ys, xs = np.where(alpha_u8 > 24)
    if len(xs) == 0:
        raise RuntimeError(f"Empty cutout for {src_path}")
    x0, x1 = int(xs.min()), int(xs.max()) + 1
    y0, y1 = int(ys.min()), int(ys.max()) + 1
    cropped = Image.fromarray(rgba[y0:y1, x0:x1], mode="RGBA")

    pad_top = 8
    pad_bottom = 8
    pad_side = 10
    avail_w = out_size - pad_side * 2
    avail_h = out_size - pad_top - pad_bottom
    cw, ch = cropped.size
    scale = min(avail_w / float(cw), avail_h / float(ch))
    nw = max(1, int(round(cw * scale)))
    nh = max(1, int(round(ch * scale)))
    resized = cropped.resize((nw, nh), Image.Resampling.LANCZOS)

    # Zero out RGB on transparent pixels again after LANCZOS resize to kill any halo during GPU filtering.
    res_arr = np.array(resized, dtype=np.uint8)
    res_arr[res_arr[:, :, 3] < 12] = 0
    resized = Image.fromarray(res_arr, mode="RGBA")

    canvas = Image.new("RGBA", (out_size, out_size), (0, 0, 0, 0))
    ox = (out_size - nw) // 2
    oy = out_size - pad_bottom - nh
    canvas.paste(resized, (ox, oy), resized)

    arr = np.array(canvas)
    total = arr.shape[0] * arr.shape[1]
    trans_ratio = float(np.count_nonzero(arr[:, :, 3] < 20)) / float(total)
    opaque_ratio = float(np.count_nonzero(arr[:, :, 3] > 200)) / float(total)
    return canvas, trans_ratio, opaque_ratio


def main() -> int:
    pairs = [
        (CARDS_DIR / "BOSS1.png", ART_DIR / "spr_boss_nailong_idle.png"),
        (CARDS_DIR / "BOSS2.png", ART_DIR / "spr_boss_nailong_attack.png"),
    ]
    for src, dst in pairs:
        if not src.exists():
            print(f"ERROR: missing {src}", file=sys.stderr)
            return 1
        img, tr, op = cutout_white_bg_zero_fringe(src, out_size=256)
        dst.parent.mkdir(parents=True, exist_ok=True)
        img.save(dst, format="PNG", optimize=True)
        print(f"[BOSS CUTOUT] {src.name} -> {dst.relative_to(REPO_ROOT)} (256x256) | transparent={tr*100:.2f}% | opaque={op*100:.2f}%")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
