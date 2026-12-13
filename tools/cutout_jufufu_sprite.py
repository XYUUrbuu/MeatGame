#!/usr/bin/env python3
"""
Zero-white-fringe cutout & 512x512 HD sprite normalization tool for Ju Fufu (橘福福).

Reads:
  - assets/art/cards/jufufu.png (preferred), or assets/art/spr_char_ju_fufu.png as fallback

Pipeline:
  1. Auto-detects whether the source already has an alpha background (>10% transparent):
     - Transparent RGBA source: cleans stray low-alpha corner dust, keeps largest foreground
       component, decontaminates semi-transparent rim RGB with nearest interior pixel color
       (kills white/grey halo bleed during GPU linear filtering), and tight-crops.
     - Opaque white-bg source: border-seeded flood-fill + inward alpha trim + Voronoi RGB
       decontamination (matching tools/cutout_boss_sprites.py).
  2. Tight-crops and centers the character with clean margins onto a 512x512 RGBA canvas
     with RGB zeroed on all transparent pixels (a < 12).

Outputs:
  - assets/art/spr_char_ju_fufu.png (512x512 RGBA PNG, optimized)
"""

from __future__ import annotations

import sys
from pathlib import Path

import cv2
import numpy as np
from PIL import Image


REPO_ROOT = Path(__file__).resolve().parent.parent
CARDS_SRC = REPO_ROOT / "assets" / "art" / "cards" / "jufufu.png"
OUT_PATH = REPO_ROOT / "assets" / "art" / "spr_char_ju_fufu.png"


def _decontaminate_edges(rgb: np.ndarray, alpha_u8: np.ndarray) -> np.ndarray:
    """Replace bright/contaminated RGB on semi-transparent border pixels with nearest opaque interior RGB."""
    clean_rgb = rgb.copy()
    opaque = (alpha_u8 >= 240).astype(np.uint8)
    k_inner = cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (5, 5))
    deep = cv2.erode(opaque, k_inner, iterations=1)
    deep_ys, deep_xs = np.where(deep > 0)
    if len(deep_ys) == 0:
        deep_ys, deep_xs = np.where(opaque > 0)
        deep = opaque
    if len(deep_ys) > 0:
        inv_deep = np.where(deep > 0, 0, 255).astype(np.uint8)
        _, nearest_idx = cv2.distanceTransformWithLabels(
            inv_deep, cv2.DIST_L2, 5, labelType=cv2.DIST_LABEL_PIXEL
        )
        # Replace RGB on semi-transparent fringe AND outermost 1-2px bright-neutral rim
        r = rgb[:, :, 0].astype(np.int16)
        g = rgb[:, :, 1].astype(np.int16)
        b = rgb[:, :, 2].astype(np.int16)
        luma = 0.299 * r + 0.587 * g + 0.114 * b
        chroma = np.maximum(np.maximum(r, g), b) - np.minimum(np.minimum(r, g), b)
        semi = (alpha_u8 > 0) & (alpha_u8 < 245)
        outer_bright = (opaque > 0) & (deep == 0) & (luma > 205.0) & (chroma < 32)
        ey, ex = np.where(semi | outer_bright)
        if len(ey) > 0:
            lbls = np.clip(nearest_idx[ey, ex] - 1, 0, len(deep_ys) - 1)
            clean_rgb[ey, ex] = rgb[deep_ys[lbls], deep_xs[lbls]]
    clean_rgb[alpha_u8 == 0] = 0
    return clean_rgb


def _extract_rgba_from_opaque_white(rgb: np.ndarray) -> np.ndarray:
    h, w = rgb.shape[:2]
    r = rgb[:, :, 0].astype(np.int16)
    g = rgb[:, :, 1].astype(np.int16)
    b = rgb[:, :, 2].astype(np.int16)
    chroma = np.maximum(np.maximum(r, g), b) - np.minimum(np.minimum(r, g), b)
    luma = 0.299 * r + 0.587 * g + 0.114 * b

    bg_cand = (((luma > 224.0) & (chroma < 28)) | ((luma > 205.0) & (chroma < 16))).astype(np.uint8)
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

    fg = np.where(bg_connected == 0, 255, 0).astype(np.uint8)
    num_labels, labels, stats, _ = cv2.connectedComponentsWithStats(fg, connectivity=8)
    if num_labels > 1:
        largest = 1 + int(np.argmax(stats[1:, cv2.CC_STAT_AREA]))
        fg = np.where(labels == largest, 255, 0).astype(np.uint8)

    erode_px = max(1, int(round(min(h, w) / 420.0)))
    k_erode = cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (erode_px * 2 + 1, erode_px * 2 + 1))
    fg_trimmed = cv2.erode(fg, k_erode, iterations=1)

    alpha_f = cv2.GaussianBlur(fg_trimmed.astype(np.float32), (0, 0), sigmaX=0.8, sigmaY=0.8) / 255.0
    alpha_u8 = (np.clip((alpha_f - 0.30) / 0.60, 0.0, 1.0) * 255.0).astype(np.uint8)
    clean_rgb = _decontaminate_edges(rgb, alpha_u8)
    return np.dstack([clean_rgb, alpha_u8])


def process_jufufu_sprite(src_path: Path, out_size: int = 512) -> tuple[Image.Image, float, float]:
    pil_img = Image.open(src_path).convert("RGBA")
    arr = np.array(pil_img, dtype=np.uint8)
    h, w = arr.shape[:2]
    alpha_raw = arr[:, :, 3]
    transparent_frac = float(np.count_nonzero(alpha_raw < 20)) / float(h * w)

    if transparent_frac > 0.10:
        # Source already has transparent background: strip low-alpha dust & isolate main figure.
        fg_bin = np.where(alpha_raw > 20, 255, 0).astype(np.uint8)
        num_labels, labels, stats, _ = cv2.connectedComponentsWithStats(fg_bin, connectivity=8)
        if num_labels > 1:
            largest = 1 + int(np.argmax(stats[1:, cv2.CC_STAT_AREA]))
            keep_mask = (labels == largest)
            # Dilate keep_mask by 2px to preserve original smooth anti-aliased silhouette of main figure
            k_keep = cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (5, 5))
            keep_dilated = cv2.dilate(keep_mask.astype(np.uint8) * 255, k_keep, iterations=1) > 0
            alpha_u8 = np.where(keep_dilated, alpha_raw, 0).astype(np.uint8)
        else:
            alpha_u8 = alpha_raw.copy()
        alpha_u8[alpha_u8 < 12] = 0
        clean_rgb = _decontaminate_edges(arr[:, :, :3], alpha_u8)
        rgba = np.dstack([clean_rgb, alpha_u8])
    else:
        rgba = _extract_rgba_from_opaque_white(arr[:, :, :3])

    alpha_u8 = rgba[:, :, 3]
    ys, xs = np.where(alpha_u8 > 24)
    if len(xs) == 0:
        raise RuntimeError(f"Empty cutout for {src_path}")
    x0, x1 = int(xs.min()), int(xs.max()) + 1
    y0, y1 = int(ys.min()), int(ys.max()) + 1
    cropped = Image.fromarray(rgba[y0:y1, x0:x1], mode="RGBA")

    pad_top = 14
    pad_bottom = 14
    pad_side = 16
    avail_w = out_size - pad_side * 2
    avail_h = out_size - pad_top - pad_bottom
    cw, ch = cropped.size
    scale = min(avail_w / float(cw), avail_h / float(ch))
    nw = max(1, int(round(cw * scale)))
    nh = max(1, int(round(ch * scale)))

    # Premultiplied-alpha LANCZOS downscale prevents dark/light fringe halos at edges!
    crop_f = np.array(cropped, dtype=np.float32)
    a_norm = crop_f[:, :, 3:4] / 255.0
    premul_rgb = np.clip(crop_f[:, :, :3] * a_norm, 0.0, 255.0).astype(np.uint8)
    premul_a = crop_f[:, :, 3].astype(np.uint8)
    rgb_rs = np.array(Image.fromarray(premul_rgb, mode="RGB").resize((nw, nh), Image.Resampling.LANCZOS), dtype=np.float32)
    a_rs = np.array(Image.fromarray(premul_a, mode="L").resize((nw, nh), Image.Resampling.LANCZOS), dtype=np.float32)

    a_out = np.clip(np.round(a_rs), 0, 255).astype(np.uint8)
    a_out[a_out < 12] = 0
    rgb_out = np.zeros((nh, nw, 3), dtype=np.uint8)
    nz = a_out > 0
    rgb_out[nz] = np.clip(np.round(rgb_rs[nz] * (255.0 / np.maximum(a_rs[nz, None], 1.0))), 0, 255).astype(np.uint8)

    # Final safety defringe pass at target 512x512 resolution
    rgb_out = _decontaminate_edges(rgb_out, a_out)
    resized = Image.fromarray(np.dstack([rgb_out, a_out]), mode="RGBA")

    canvas = Image.new("RGBA", (out_size, out_size), (0, 0, 0, 0))
    ox = (out_size - nw) // 2
    oy = pad_top + (avail_h - nh) // 2
    canvas.paste(resized, (ox, oy), resized)

    final_arr = np.array(canvas)
    total = final_arr.shape[0] * final_arr.shape[1]
    trans_ratio = float(np.count_nonzero(final_arr[:, :, 3] < 20)) / float(total)
    opaque_ratio = float(np.count_nonzero(final_arr[:, :, 3] > 200)) / float(total)
    return canvas, trans_ratio, opaque_ratio


def main() -> int:
    src = CARDS_SRC if CARDS_SRC.exists() else OUT_PATH
    if not src.exists():
        print(f"ERROR: missing Ju Fufu source image at {CARDS_SRC} or {OUT_PATH}", file=sys.stderr)
        return 1
    img, tr, op = process_jufufu_sprite(src, out_size=512)
    OUT_PATH.parent.mkdir(parents=True, exist_ok=True)
    img.save(OUT_PATH, format="PNG", optimize=True)
    print(
        f"[JU_FUFU CUTOUT] {src.name} -> {OUT_PATH.relative_to(REPO_ROOT)} (512x512) "
        f"| transparent={tr*100:.2f}% | opaque={op*100:.2f}%"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
