#!/usr/bin/env python3
"""
Automatic meme asset processor & character cutout tool for MeatGame.

Responsibilities:
1. Normalize `assets/art/cards/素材1.*` -> `assets/art/cards/S03_death_defy.png`
2. Normalize `assets/art/cards/素材2.*` -> `assets/art/cards/S04_hupowang.png`
3. Cut out the foreground character from `assets/art/cards/素材3.*`:
   - Uses `rembg` when installed;
   - Otherwise uses border background sampling + FloodFill + OpenCV GrabCut
     + largest-component hole-filling + edge feathering;
   - Auto-crops transparent margins and centers into a crisp 256x256 RGBA PNG
     at `assets/art/vfx_meme_throw_actor.png`.
"""

from __future__ import annotations

import os
import sys
from pathlib import Path
from typing import Optional

import cv2
import numpy as np
from PIL import Image


REPO_ROOT = Path(__file__).resolve().parent.parent
CARDS_DIR = REPO_ROOT / "assets" / "art" / "cards"
ART_DIR = REPO_ROOT / "assets" / "art"

SUPPORTED_EXTS = (".png", ".jpg", ".jpeg", ".webp")


def find_source_file(stem: str) -> Optional[Path]:
    for ext in SUPPORTED_EXTS:
        candidate = CARDS_DIR / f"{stem}{ext}"
        if candidate.exists():
            return candidate
    for p in CARDS_DIR.iterdir():
        if p.is_file() and p.stem == stem and p.suffix.lower() in SUPPORTED_EXTS:
            return p
    return None


def load_rgb_image(path: Path) -> Image.Image:
    # PIL handles Unicode paths cleanly on Windows.
    return Image.open(path).convert("RGBA")


def normalize_card_art(
    src: Path,
    dst: Path,
    crop_box_frac: tuple[float, float, float, float],
    target_size: tuple[int, int],
    v_align: float = 0.5,
) -> None:
    img = load_rgb_image(src).convert("RGB")
    w, h = img.size
    x0 = int(round(w * crop_box_frac[0]))
    y0 = int(round(h * crop_box_frac[1]))
    x1 = int(round(w * crop_box_frac[2]))
    y1 = int(round(h * crop_box_frac[3]))
    cropped = img.crop((x0, y0, x1, y1))

    # Aspect-fill cover crop into target_size with configurable vertical alignment.
    tw, th = target_size
    cw, ch = cropped.size
    scale = max(tw / cw, th / ch)
    nw = max(tw, int(round(cw * scale)))
    nh = max(th, int(round(ch * scale)))
    resized = cropped.resize((nw, nh), Image.Resampling.LANCZOS)
    left = (nw - tw) // 2
    top = int(round((nh - th) * max(0.0, min(1.0, v_align))))
    final_img = resized.crop((left, top, left + tw, top + th))

    dst.parent.mkdir(parents=True, exist_ok=True)
    final_img.save(dst, format="PNG", optimize=True)
    print(f"[CARD] {src.name} ({w}x{h}) -> {dst.relative_to(REPO_ROOT)} ({final_img.size[0]}x{final_img.size[1]})")


def cutout_with_rembg(rgba_img: Image.Image) -> Optional[np.ndarray]:
    try:
        from rembg import remove  # type: ignore
    except Exception:
        return None
    out = remove(rgba_img)
    return np.array(out.convert("RGBA"))


def cutout_with_opencv(rgba_img: Image.Image) -> np.ndarray:
    rgb = np.array(rgba_img.convert("RGB"))
    h, w = rgb.shape[:2]

    # Downscale working image slightly for fast, smooth GrabCut if very large.
    max_dim = 640
    scale = min(1.0, max_dim / float(max(h, w)))
    work_w = max(64, int(round(w * scale)))
    work_h = max(64, int(round(h * scale)))
    work_rgb = cv2.resize(rgb, (work_w, work_h), interpolation=cv2.INTER_AREA)
    work_bgr = cv2.cvtColor(work_rgb, cv2.COLOR_RGB2BGR)
    work_lab = cv2.cvtColor(work_bgr, cv2.COLOR_BGR2LAB).astype(np.float32)
    work_hsv = cv2.cvtColor(work_bgr, cv2.COLOR_BGR2HSV)

    # 1. Sample dark low-saturation background colors along the left/top-left/bottom-left border
    #    plus corners, and run border-seeded flood-fill for reliable background seeds.
    l_chan = work_lab[:, :, 0]
    sat_chan = work_hsv[:, :, 1].astype(np.float32)

    border_mask = np.zeros((work_h, work_w), dtype=bool)
    b = max(4, min(work_h, work_w) // 40)
    border_mask[:b, :] = True
    border_mask[-b:, :] = True
    border_mask[:, :b] = True
    border_mask[:, -b:] = True

    # Background pixels on borders tend to be darker and less saturated than bright anime hair/skin.
    dark_border = border_mask & (l_chan < 120.0) & (sat_chan < 85.0)
    if np.count_nonzero(dark_border) < 20:
        # Fallback: sample the four image corners.
        corner = max(6, min(work_h, work_w) // 20)
        bg_samples = np.concatenate([
            work_lab[:corner, :corner].reshape(-1, 3),
            work_lab[:corner, -corner:].reshape(-1, 3),
            work_lab[-corner:, :corner].reshape(-1, 3),
            work_lab[-corner:, -corner:].reshape(-1, 3),
        ], axis=0)
    else:
        bg_samples = work_lab[dark_border]

    bg_median = np.median(bg_samples, axis=0)
    dist_to_bg = np.linalg.norm(work_lab - bg_median[None, None, :], axis=2)

    # Connected dark/bg-like region touching the image perimeter (flood-fill from border seeds).
    # Also catch blurry low-saturation grey corner patches (e.g. bottom-right shadow below hair).
    bg_candidate = (
        (dist_to_bg < 42.0)
        | ((l_chan < 92.0) & (sat_chan < 75.0))
        | ((l_chan < 155.0) & (sat_chan < 28.0))
    ).astype(np.uint8)
    ff_mask = np.zeros((work_h + 2, work_w + 2), dtype=np.uint8)
    bg_connected = np.zeros((work_h, work_w), dtype=np.uint8)

    seed_points: list[tuple[int, int]] = []
    for x in range(0, work_w, max(1, work_w // 48)):
        seed_points.append((x, 0))
        seed_points.append((x, work_h - 1))
    for y in range(0, work_h, max(1, work_h // 48)):
        seed_points.append((0, y))
        seed_points.append((work_w - 1, y))

    work_cand = bg_candidate.copy()
    for sx, sy in seed_points:
        if work_cand[sy, sx] == 1 and bg_connected[sy, sx] == 0:
            tmp = work_cand.copy()
            ff_mask[:] = 0
            cv2.floodFill(tmp, ff_mask, (sx, sy), 2)
            bg_connected[tmp == 2] = 1

    # 2. Construct GrabCut tri-map mask:
    #    - Definite BG: eroded border-connected dark background
    #    - Probable BG: full border-connected background
    #    - Definite FG: interior bright/saturated subject core away from border BG
    gc_mask = np.full((work_h, work_w), cv2.GC_PR_FGD, dtype=np.uint8)
    kernel_erode = cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (9, 9))
    bg_sure = cv2.erode(bg_connected, kernel_erode, iterations=1)
    gc_mask[bg_connected == 1] = cv2.GC_PR_BGD
    gc_mask[bg_sure == 1] = cv2.GC_BGD

    # Central region not in bg_connected and with clear luminance or vivid hair/skin color -> sure FG.
    yy, xx = np.ogrid[:work_h, :work_w]
    cx, cy = work_w * 0.54, work_h * 0.50
    rx, ry = work_w * 0.30, work_h * 0.34
    central_ell = (((xx - cx) / rx) ** 2 + ((yy - cy) / ry) ** 2) <= 1.0
    sure_fg = central_ell & (bg_connected == 0) & ((l_chan > 110.0) | (sat_chan > 95.0))
    gc_mask[sure_fg] = cv2.GC_FGD

    # Guarantee GrabCut has both BG and FG seeds.
    if np.count_nonzero(gc_mask == cv2.GC_BGD) < 10:
        gc_mask[:6, :6] = cv2.GC_BGD
    if np.count_nonzero(gc_mask == cv2.GC_FGD) < 10:
        gc_mask[work_h // 3 : 2 * work_h // 3, work_w // 3 : 2 * work_w // 3] = cv2.GC_FGD

    bgd_model = np.zeros((1, 65), np.float64)
    fgd_model = np.zeros((1, 65), np.float64)
    cv2.grabCut(work_bgr, gc_mask, None, bgd_model, fgd_model, 8, cv2.GC_INIT_WITH_MASK)

    fg_bin = np.where((gc_mask == cv2.GC_FGD) | (gc_mask == cv2.GC_PR_FGD), 255, 0).astype(np.uint8)

    # 3. Morphological denoise + keep largest connected foreground component + fill internal holes.
    k_small = cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (5, 5))
    fg_bin = cv2.morphologyEx(fg_bin, cv2.MORPH_OPEN, k_small)
    fg_bin = cv2.morphologyEx(fg_bin, cv2.MORPH_CLOSE, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (9, 9)))

    num_labels, labels, stats, _ = cv2.connectedComponentsWithStats(fg_bin, connectivity=8)
    if num_labels > 1:
        largest_label = 1 + int(np.argmax(stats[1:, cv2.CC_STAT_AREA]))
        fg_bin = np.where(labels == largest_label, 255, 0).astype(np.uint8)

    # Fill any interior holes (e.g. dark pupils, mouth, kanji strokes) so character stays solid.
    inv = cv2.bitwise_not(fg_bin)
    inv_ff = inv.copy()
    hole_mask = np.zeros((work_h + 2, work_w + 2), dtype=np.uint8)
    for sx, sy in [(0, 0), (work_w - 1, 0), (0, work_h - 1), (work_w - 1, work_h - 1)]:
        if inv_ff[sy, sx] == 255:
            cv2.floodFill(inv_ff, hole_mask, (sx, sy), 128)
    # Pixels still 255 in inv_ff are enclosed interior holes -> fill them into foreground.
    fg_bin[inv_ff == 255] = 255

    # 4. Upscale mask back to original resolution and apply soft anti-aliased edge feathering.
    alpha_full = cv2.resize(fg_bin, (w, h), interpolation=cv2.INTER_CUBIC)
    alpha_blur = cv2.GaussianBlur(alpha_full.astype(np.float32), (0, 0), sigmaX=1.6, sigmaY=1.6)
    # Tighten soft transition around 0.5 to avoid dark fringe halo while preserving smooth AA.
    alpha_norm = np.clip((alpha_blur / 255.0 - 0.18) / 0.68, 0.0, 1.0)
    alpha_u8 = (alpha_norm * 255.0).astype(np.uint8)

    rgba = np.dstack([rgb, alpha_u8])
    return rgba


def crop_and_fit_square(rgba: np.ndarray, out_size: int = 256, pad_px: int = 8) -> Image.Image:
    alpha = rgba[:, :, 3]
    ys, xs = np.where(alpha > 16)
    if len(xs) == 0 or len(ys) == 0:
        raise RuntimeError("Cutout produced an empty alpha mask!")

    x0, x1 = int(xs.min()), int(xs.max()) + 1
    y0, y1 = int(ys.min()), int(ys.max()) + 1
    cropped = Image.fromarray(rgba[y0:y1, x0:x1], mode="RGBA")

    inner = max(16, out_size - pad_px * 2)
    cw, ch = cropped.size
    scale = min(inner / float(cw), inner / float(ch))
    nw = max(1, int(round(cw * scale)))
    nh = max(1, int(round(ch * scale)))
    resized = cropped.resize((nw, nh), Image.Resampling.LANCZOS)

    canvas = Image.new("RGBA", (out_size, out_size), (0, 0, 0, 0))
    ox = (out_size - nw) // 2
    oy = (out_size - nh) // 2
    canvas.paste(resized, (ox, oy), resized)
    return canvas


def main() -> int:
    src1 = find_source_file("素材1")
    src2 = find_source_file("素材2")
    src3 = find_source_file("素材3")

    if src1 is None or src2 is None or src3 is None:
        print(f"ERROR: Missing source files in {CARDS_DIR}: src1={src1}, src2={src2}, src3={src3}", file=sys.stderr)
        return 1

    # 1. Normalize 素材1 -> S03_death_defy.png (preserve full face + full bottom caption "他出了一个名刀司命").
    normalize_card_art(src1, CARDS_DIR / "S03_death_defy.png", (0.06, 0.02, 0.99, 0.99), (512, 384), v_align=0.88)

    # 2. Normalize 素材2 -> S04_hupowang.png (trim 2% edges for crisp clean frame).
    normalize_card_art(src2, CARDS_DIR / "S04_hupowang.png", (0.015, 0.015, 0.99, 0.975), (512, 360), v_align=0.45)

    # 3. Cut out 素材3 -> assets/art/vfx_meme_throw_actor.png (256x256 transparent RGBA).
    img3 = load_rgb_image(src3)
    rgba = cutout_with_rembg(img3)
    method = "rembg"
    if rgba is None:
        rgba = cutout_with_opencv(img3)
        method = "opencv-grabcut+floodfill"

    final_actor = crop_and_fit_square(rgba, out_size=256, pad_px=8)
    out_actor_path = ART_DIR / "vfx_meme_throw_actor.png"
    out_actor_path.parent.mkdir(parents=True, exist_ok=True)
    final_actor.save(out_actor_path, format="PNG", optimize=True)

    # Verify transparent pixel ratio on final 256x256 cutout.
    arr = np.array(final_actor)
    total_px = arr.shape[0] * arr.shape[1]
    transparent_px = int(np.count_nonzero(arr[:, :, 3] < 20))
    opaque_px = int(np.count_nonzero(arr[:, :, 3] > 200))
    trans_ratio = transparent_px / float(total_px)
    opaque_ratio = opaque_px / float(total_px)
    print(
        f"[CUTOUT] method={method} | src={src3.name} ({img3.size[0]}x{img3.size[1]}) "
        f"-> {out_actor_path.relative_to(REPO_ROOT)} (256x256) | "
        f"transparent={trans_ratio * 100.0:.2f}% | opaque={opaque_ratio * 100.0:.2f}%"
    )
    if trans_ratio < 0.08 or trans_ratio > 0.92:
        print("ERROR: Cutout transparent ratio out of healthy range (8%..92%)!", file=sys.stderr)
        return 2
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
