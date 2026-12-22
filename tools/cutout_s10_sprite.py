#!/usr/bin/env python3
"""
S10_DRAGON_DANMAKU_CARP 新素材1（粤西特供·野生狗奶）自动化卡面归一化与高精度抠图工具：
1. 生成标准 512×268 RGB 选卡封面图：assets/art/cards/S10_DRAGON_DANMAKU_CARP.png
   （完整保留整盒奶盒主体与原图星云，无缝融接深空星尘两翼，零接缝、零镜像对称痕迹）
2. 精准抠出 3D 奶盒主体（彻底去除暗夜星空、散落星点及左右星云，保留完整直线盒边与棕色草地）：
   输出纯净透明底特效图：assets/art/vfx_s10_cyber_dragon.png（384×384 RGBA）
"""
from __future__ import annotations

from pathlib import Path
import cv2
import numpy as np
from PIL import Image


ROOT = Path(__file__).resolve().parent.parent
CARDS_DIR = ROOT / "assets" / "art" / "cards"
ART_DIR = ROOT / "assets" / "art"


def _tight_square_rgba(rgba: np.ndarray, out_size: int = 384, pad_ratio: float = 0.045) -> Image.Image:
    alpha = rgba[:, :, 3]
    ys, xs = np.where(alpha > 16)
    if len(xs) == 0 or len(ys) == 0:
        raise RuntimeError("Cutout alpha mask is empty!")
    x0, x1 = int(xs.min()), int(xs.max()) + 1
    y0, y1 = int(ys.min()), int(ys.max()) + 1
    crop = Image.fromarray(rgba[y0:y1, x0:x1], mode="RGBA")
    cw, ch = crop.size
    inner = int(round(out_size * (1.0 - pad_ratio * 2.0)))
    scale = min(inner / max(cw, 1), inner / max(ch, 1))
    nw = max(1, int(round(cw * scale)))
    nh = max(1, int(round(ch * scale)))
    resized = crop.resize((nw, nh), Image.Resampling.LANCZOS)
    canvas = Image.new("RGBA", (out_size, out_size), (0, 0, 0, 0))
    ox = (out_size - nw) // 2
    oy = (out_size - nh) // 2
    canvas.paste(resized, (ox, oy), resized)
    return canvas


def build_s10_card_art(src_path: Path, dst_path: Path) -> None:
    """保留完整奶盒与中心星云，以深空星海无缝拓展至标准 512×268 RGB 选卡封面图。"""
    img = Image.open(src_path).convert("RGB")
    rgb = np.array(img, dtype=np.uint8)
    h, w = rgb.shape[:2]

    # 裁剪上下极边缘空白星空，使整盒奶盒占据约 90% 卡面高度，顶底文字完整清晰
    crop_y0 = int(round(h * 0.035))
    crop_y1 = int(round(h * 0.935))
    cropped = rgb[crop_y0:crop_y1, :, :]
    ch, cw = cropped.shape[:2]

    tw, th = 512, 268
    scale = th / float(ch)
    nw = int(round(cw * scale))
    center_img = np.array(
        Image.fromarray(cropped, mode="RGB").resize((nw, th), Image.Resampling.LANCZOS),
        dtype=np.float32,
    )

    # 1. 构建深邃自然的暗夜星空底布（与原图底色 [12, 10, 15] 完全一致，绝无垂直接缝）
    yy, xx = np.indices((th, tw), dtype=np.float32)
    canvas = np.zeros((th, tw, 3), dtype=np.float32)
    canvas[:, :, 0] = 12.0
    canvas[:, :, 1] = 10.0
    canvas[:, :, 2] = 15.0

    # 延续原图由左下向右上倾斜的暖金宇宙星云带，使整张宽幅卡面宛如一整片星河
    # 直线方程穿过 (115, 220) 与 (405, 130)
    dx_n = xx - 260.0
    dy_n = yy - 172.0
    # 沿斜角 -17.5° 旋转后的法向距离
    ang = np.deg2rad(-17.5)
    along = dx_n * np.cos(ang) + dy_n * np.sin(ang)
    perp = -dx_n * np.sin(ang) + dy_n * np.cos(ang)
    nebula_band = np.exp(-(perp * perp) / (2.0 * 32.0 * 32.0)) * np.exp(-(along * along) / (2.0 * 220.0 * 220.0))
    nebula_core = np.exp(-(perp * perp) / (2.0 * 11.0 * 11.0)) * np.exp(-(along * along) / (2.0 * 180.0 * 180.0))
    canvas[:, :, 0] += nebula_band * 36.0 + nebula_core * 42.0
    canvas[:, :, 1] += nebula_band * 24.0 + nebula_core * 30.0
    canvas[:, :, 2] += nebula_band * 16.0 + nebula_core * 18.0

    # 在左右翼区域自然散布多尺度柔光星点（风格与原图一致，确定性种子可复现）
    rng = np.random.default_rng(20260420)
    for _ in range(130):
        sx = float(rng.uniform(4.0, tw - 4.0))
        sy = float(rng.uniform(4.0, th - 4.0))
        rad = float(rng.choice([0.9, 1.2, 1.6, 2.2, 3.0], p=[0.42, 0.28, 0.16, 0.10, 0.04]))
        bright = float(rng.uniform(140.0, 255.0))
        tint_r = float(rng.uniform(0.92, 1.05))
        tint_g = float(rng.uniform(0.92, 1.02))
        tint_b = float(rng.uniform(0.95, 1.12))
        # 局部高斯光晕绘制，避免全图遍历慢
        r_box = int(np.ceil(rad * 3.5))
        x0 = max(0, int(sx) - r_box)
        x1 = min(tw, int(sx) + r_box + 1)
        y0 = max(0, int(sy) - r_box)
        y1 = min(th, int(sy) + r_box + 1)
        sub_y, sub_x = np.mgrid[y0:y1, x0:x1]
        d2 = (sub_x - sx) ** 2 + (sub_y - sy) ** 2
        glow = np.exp(-d2 / (2.0 * rad * rad))
        core = np.exp(-d2 / (2.0 * (rad * 0.42) ** 2))
        val = bright * (0.42 * glow + 0.68 * core)
        canvas[y0:y1, x0:x1, 0] += val * tint_r
        canvas[y0:y1, x0:x1, 1] += val * tint_g
        canvas[y0:y1, x0:x1, 2] += val * tint_b

    # 2. 将缩放后的原图贴入中央，左右各 46px 宽阔余弦渐变羽化，彻底消除任何边界线
    x_offset = (tw - nw) // 2
    blend_w = 46
    mask_x = np.ones((nw,), dtype=np.float32)
    t_ramp = np.linspace(0.0, 1.0, blend_w, dtype=np.float32)
    smooth_ramp = 0.5 - 0.5 * np.cos(np.pi * t_ramp)
    mask_x[:blend_w] = smooth_ramp
    mask_x[nw - blend_w:] = smooth_ramp[::-1]

    roi = canvas[:, x_offset:x_offset + nw, :]
    canvas[:, x_offset:x_offset + nw, :] = roi * (1.0 - mask_x[None, :, None]) + center_img * mask_x[None, :, None]

    final_rgb = np.clip(canvas, 0, 255).astype(np.uint8)
    final_card = Image.fromarray(final_rgb, mode="RGB")
    dst_path.parent.mkdir(parents=True, exist_ok=True)
    final_card.save(dst_path, format="PNG", optimize=True)
    print(f"[CARD] {src_path.name} ({w}x{h}) -> {dst_path.relative_to(ROOT)} ({final_card.size[0]}x{final_card.size[1]})")


def cutout_s10_carton(src_path: Path, dst_path: Path) -> None:
    """高精度抠出 3D 奶盒主体（精准保住完整盒边与棕色草地，彻底去除暗黑星空与星云）。"""
    im = Image.open(src_path).convert("RGB")
    rgb = np.array(im, dtype=np.uint8)
    bgr = cv2.cvtColor(rgb, cv2.COLOR_RGB2BGR)
    h, w = rgb.shape[:2]

    # 1. 构造紧贴奶盒 3D 直线轮廓的精确 GrabCut trimap
    mask = np.full((h, w), cv2.GC_BGD, dtype=np.uint8)

    # 外包过渡带（距奶盒实边外扩约 10px）
    outer_poly = np.array([
        [124, 34],   # 顶盖左上折角
        [356, 28],   # 顶盖右上折角
        [371, 42],   # 右上角
        [374, 338],  # 右下侧底角
        [330, 384],  # 正面右下底角
        [98, 372],   # 正面左下底角
        [81, 82],    # 正面左上肩角
    ], dtype=np.int32)
    cv2.fillPoly(mask, [outer_poly], int(cv2.GC_PR_BGD))

    # 盒边窄过渡带（距实边外扩约 4px）
    mid_poly = np.array([
        [129, 42],
        [351, 35],
        [363, 47],
        [367, 333],
        [325, 377],
        [104, 366],
        [89, 86],
    ], dtype=np.int32)
    cv2.fillPoly(mask, [mid_poly], int(cv2.GC_PR_FGD))

    # 确定前景核（紧贴内侧约 5px，完整覆盖左侧棕黄草地与右下角蓝边，杜绝任何缺口）
    inner_poly = np.array([
        [135, 49],
        [345, 43],
        [355, 55],
        [357, 326],
        [321, 368],
        [111, 358],
        [95, 91],
    ], dtype=np.int32)
    cv2.fillPoly(mask, [inner_poly], int(cv2.GC_FGD))

    # 仅在确定前景核之外清理暗黑星空与星云（且绝不进入奶盒实边内）
    r_f = rgb[:, :, 0].astype(np.float32)
    g_f = rgb[:, :, 1].astype(np.float32)
    b_f = rgb[:, :, 2].astype(np.float32)
    luma = 0.299 * r_f + 0.587 * g_f + 0.114 * b_f

    in_inner = np.zeros((h, w), dtype=np.uint8)
    cv2.fillPoly(in_inner, [inner_poly], 1)
    outside_inner = in_inner == 0

    xx_grid = np.arange(w)[None, :]
    # 仅在奶盒左右极外侧边带屏蔽暖色星云（奶盒右侧全为冷蓝/灰白面，绝无暖棕色）
    in_left_margin = xx_grid < 92
    in_right_margin = xx_grid > 348
    is_dark_space = (luma < 44.0) & outside_inner
    is_warm_nebula = (
        ((r_f > b_f + 12.0) & (luma < 170.0) & in_left_margin)
        | ((r_f > b_f + 4.0) & (luma < 185.0) & in_right_margin)
    ) & outside_inner
    mask[is_dark_space | is_warm_nebula] = cv2.GC_BGD

    # 2. 执行 GrabCut 精细贴边分割
    bgd_model = np.zeros((1, 65), np.float64)
    fgd_model = np.zeros((1, 65), np.float64)
    cv2.grabCut(bgr, mask, None, bgd_model, fgd_model, 10, cv2.GC_INIT_WITH_MASK)

    fg_bin = np.where((mask == cv2.GC_FGD) | (mask == cv2.GC_PR_FGD), 255, 0).astype(np.uint8)
    # 再次清理左右外缘任何残留的暖色星云像素
    fg_bin[is_warm_nebula] = 0

    # 仅保留最大连通域 + 填满所有内部空洞
    fg_bin = cv2.morphologyEx(fg_bin, cv2.MORPH_CLOSE, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (5, 5)))
    fg_bin = cv2.morphologyEx(fg_bin, cv2.MORPH_OPEN, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (3, 3)))
    num_lbl, lbls, stats, _ = cv2.connectedComponentsWithStats(fg_bin, connectivity=8)
    if num_lbl > 1:
        largest = 1 + int(np.argmax(stats[1:, cv2.CC_STAT_AREA]))
        fg_bin = np.where(lbls == largest, 255, 0).astype(np.uint8)

    # 3D 奶盒本质为凸多面体：用紧致凸包闭合任何局部 1-2px 边缘锯齿，同时排除右侧暖色星云
    cnts, _ = cv2.findContours(fg_bin, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_SIMPLE)
    if cnts:
        hull = cv2.convexHull(max(cnts, key=cv2.contourArea))
        hull_mask = np.zeros((h, w), dtype=np.uint8)
        cv2.drawContours(hull_mask, [hull], -1, 255, -1)
        fg_bin = np.where(
            (hull_mask == 255) & (~is_warm_nebula) & ((fg_bin == 255) | (luma >= 40.0)),
            255,
            0,
        ).astype(np.uint8)

    # 再次填补内部空洞
    inv = cv2.bitwise_not(fg_bin)
    inv_ff = inv.copy()
    hole_mask = np.zeros((h + 2, w + 2), dtype=np.uint8)
    cv2.floodFill(inv_ff, hole_mask, (0, 0), 128)
    fg_bin[inv_ff == 255] = 255

    # 轻微收缩 1px 清除最外缘暗空混色 + 细腻抗锯齿羽化
    fg_eroded = cv2.erode(fg_bin, np.ones((3, 3), np.uint8), iterations=1)
    alpha = cv2.GaussianBlur(fg_eroded.astype(np.float32) / 255.0, (3, 3), 0.85)
    alpha = np.clip((alpha - 0.14) / 0.76, 0.0, 1.0)

    # 边缘提亮去暗空溢色
    edge_band = (alpha > 0.02) & (alpha < 0.96)
    boost = np.where(edge_band, 1.0 / np.maximum(alpha, 0.38), 1.0)
    boost = np.minimum(boost, 1.25)
    r_out = np.clip(r_f * boost, 0, 255).astype(np.uint8)
    g_out = np.clip(g_f * boost, 0, 255).astype(np.uint8)
    b_out = np.clip(b_f * boost, 0, 255).astype(np.uint8)

    out = np.zeros((h, w, 4), dtype=np.uint8)
    out[:, :, 0] = r_out
    out[:, :, 1] = g_out
    out[:, :, 2] = b_out
    out[:, :, 3] = np.clip(alpha * 255.0, 0, 255).astype(np.uint8)

    final_img = _tight_square_rgba(out, out_size=384, pad_ratio=0.045)
    dst_path.parent.mkdir(parents=True, exist_ok=True)
    final_img.save(dst_path, format="PNG", optimize=True)

    arr = np.array(final_img)
    total_px = arr.shape[0] * arr.shape[1]
    trans_ratio = float(np.count_nonzero(arr[:, :, 3] < 20)) / float(total_px)
    opaque_ratio = float(np.count_nonzero(arr[:, :, 3] > 200)) / float(total_px)
    print(
        f"[CUTOUT] {src_path.name} ({w}x{h}) -> {dst_path.relative_to(ROOT)} (384x384) | "
        f"transparent={trans_ratio * 100.0:.2f}% | opaque={opaque_ratio * 100.0:.2f}%"
    )


def make_checkered_preview(src_png: Path, preview_png: Path) -> None:
    fg = Image.open(src_png).convert("RGBA")
    w, h = fg.size
    bg = Image.new("RGBA", (w, h), (30, 34, 48, 255))
    arr = np.array(bg)
    yy, xx = np.indices((h, w))
    checker = ((xx // 16) + (yy // 16)) % 2 == 0
    arr[checker] = [62, 68, 92, 255]
    bg = Image.fromarray(arr, mode="RGBA")
    comp = Image.alpha_composite(bg, fg)
    preview_png.parent.mkdir(parents=True, exist_ok=True)
    comp.save(preview_png)


def main() -> int:
    src = CARDS_DIR / "新素材1.png"
    if not src.exists():
        print(f"ERROR: Missing source file {src}")
        return 1
    card_out = CARDS_DIR / "S10_DRAGON_DANMAKU_CARP.png"
    vfx_out = ART_DIR / "vfx_s10_cyber_dragon.png"
    build_s10_card_art(src, card_out)
    cutout_s10_carton(src, vfx_out)

    scratch = Path(r"C:\Users\俞波\.gemini\antigravity\brain\07fa69e5-07eb-4c53-a848-d81c777fc867\scratch")
    make_checkered_preview(vfx_out, scratch / "preview_s10_cutout.png")
    print("Preview saved to scratch/preview_s10_cutout.png")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
