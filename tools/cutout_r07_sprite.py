#!/usr/bin/env python3
"""
R07（热血红围巾）新素材1 自动化处理与高精度人物抠图工具：
1. 生成干净无水印的选卡封面图：assets/art/cards/R07.png（512×320 RGB）
2. 精准抠出斗笠人物主体（去除左侧绿植、树干、树缝高光及左下角水印）：
   输出纯净透明底特效图：assets/art/vfx_r07_red_scarf.png（384×384 RGBA）
"""
from __future__ import annotations

from pathlib import Path
import cv2
import numpy as np
from PIL import Image


ROOT = Path(__file__).resolve().parent.parent
CARDS_DIR = ROOT / "assets" / "art" / "cards"
ART_DIR = ROOT / "assets" / "art"


def _tight_square_rgba(rgba: np.ndarray, out_size: int = 384, pad_ratio: float = 0.04) -> Image.Image:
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


def build_r07_card_art(src_path: Path, dst_path: Path) -> None:
    """裁去左下角文字水印区域，以人物斗笠与震惊表情为核心生成 512×320 选卡封面图。"""
    img = Image.open(src_path).convert("RGB")
    rgb = np.array(img, dtype=np.uint8)
    h, w = rgb.shape[:2]

    # 对左下角水印像素进行一次保守修复，即使边缘有像素落入画幅也绝无文字残留
    wm_mask = np.zeros((h, w), dtype=np.uint8)
    r_f = rgb[:, :, 0].astype(np.float32)
    g_f = rgb[:, :, 1].astype(np.float32)
    b_f = rgb[:, :, 2].astype(np.float32)
    bright_text = (r_f > 185.0) & (g_f > 185.0) & (b_f > 175.0)
    wm_zone = np.zeros((h, w), dtype=bool)
    wm_zone[int(h * 0.74):h, 0:int(w * 0.28)] = True
    wm_mask[bright_text & wm_zone] = 255
    wm_mask = cv2.dilate(wm_mask, np.ones((5, 5), np.uint8), iterations=1)
    bgr = cv2.cvtColor(rgb, cv2.COLOR_RGB2BGR)
    bgr_clean = cv2.inpaint(bgr, wm_mask, 4, cv2.INPAINT_TELEA)
    rgb_clean = cv2.cvtColor(bgr_clean, cv2.COLOR_BGR2RGB)

    # 取完整头部、斗笠与下巴（避开底部水印行 y>242，并向右略微聚焦人物主体）
    crop_x0 = int(round(w * 0.04))
    crop_y0 = int(round(h * 0.00))
    crop_x1 = w
    crop_y1 = int(round(h * 0.875))
    cropped = Image.fromarray(rgb_clean[crop_y0:crop_y1, crop_x0:crop_x1], mode="RGB")

    # Aspect-fill 到标准卡面尺寸 512×268（对齐 TicketCard、Codex 与 Stage8 卡面验收标准）
    tw, th = 512, 268
    cw, ch = cropped.size
    scale = max(tw / float(cw), th / float(ch))
    nw = max(tw, int(round(cw * scale)))
    nh = max(th, int(round(ch * scale)))
    resized = cropped.resize((nw, nh), Image.Resampling.LANCZOS)
    left = (nw - tw) // 2
    top = int(round((nh - th) * 0.48))
    final_card = resized.crop((left, top, left + tw, top + th))

    dst_path.parent.mkdir(parents=True, exist_ok=True)
    final_card.save(dst_path, format="PNG", optimize=True)
    print(f"[CARD] {src_path.name} ({w}x{h}) -> {dst_path.relative_to(ROOT)} ({final_card.size[0]}x{final_card.size[1]})")


def cutout_r07_character(src_path: Path, dst_path: Path) -> None:
    """高精度抠出斗笠人物主体（保留完整斗笠+头部+脖肩，彻底去除左侧绿植/树干/天光/水印）。"""
    im = Image.open(src_path).convert("RGB")
    rgb = np.array(im, dtype=np.uint8)
    bgr = cv2.cvtColor(rgb, cv2.COLOR_RGB2BGR)
    hsv = cv2.cvtColor(bgr, cv2.COLOR_BGR2HSV)
    h, w = rgb.shape[:2]

    # 初始化 GrabCut trimap
    mask = np.full((h, w), cv2.GC_PR_FGD, dtype=np.uint8)

    # 1. 左侧树叶/树干/天光缝隙/水印的确定背景区（严格位于斗笠外沿左下方与脸颊/颈部左侧）
    bg_poly = np.array([
        [0, int(h * 0.28)],
        [int(w * 0.04), int(h * 0.36)],
        [int(w * 0.12), int(h * 0.49)],
        [int(w * 0.22), int(h * 0.61)],
        [int(w * 0.30), int(h * 0.70)],
        [int(w * 0.34), int(h * 0.78)],
        [int(w * 0.42), int(h * 0.85)],
        [int(w * 0.38), h - 1],
        [0, h - 1],
    ], dtype=np.int32)
    cv2.fillPoly(mask, [bg_poly], int(cv2.GC_BGD))

    # 靠外一圈的过渡带设为可能背景，让 GrabCut 精准贴合斗笠编织边与脸颊/下巴/颈部轮廓
    pr_bg_poly = np.array([
        [0, int(h * 0.14)],
        [int(w * 0.08), int(h * 0.28)],
        [int(w * 0.18), int(h * 0.45)],
        [int(w * 0.32), int(h * 0.63)],
        [int(w * 0.36), int(h * 0.74)],
        [int(w * 0.47), int(h * 0.85)],
        [int(w * 0.46), h - 1],
        [int(w * 0.36), h - 1],
        [0, h - 1],
    ], dtype=np.int32)
    # 仅将原本还是 PR_FGD 的边界带改成 PR_BGD（保留内部 GC_BGD）
    pr_bg_canvas = np.zeros((h, w), dtype=np.uint8)
    cv2.fillPoly(pr_bg_canvas, [pr_bg_poly], 1)
    mask[(pr_bg_canvas == 1) & (mask != cv2.GC_BGD)] = cv2.GC_PR_BGD

    # 左上极小角与右侧帽檐下方阴影缝也设为可能背景
    mask[0:int(h * 0.10), 0:int(w * 0.03)] = cv2.GC_PR_BGD
    right_gap = np.array([
        [int(w * 0.89), int(h * 0.84)],
        [w - 1, int(h * 0.83)],
        [w - 1, int(h * 0.93)],
        [int(w * 0.91), int(h * 0.89)],
    ], dtype=np.int32)
    cv2.fillPoly(mask, [right_gap], int(cv2.GC_PR_BGD))

    # 利用色相强化左侧绿植与明亮树缝为确定背景（仅限左半区，绝不伤脸与斗笠）
    r_f = rgb[:, :, 0].astype(np.float32)
    g_f = rgb[:, :, 1].astype(np.float32)
    b_f = rgb[:, :, 2].astype(np.float32)
    h_ch, s_ch, v_ch = hsv[:, :, 0], hsv[:, :, 1], hsv[:, :, 2]

    left_bg_zone = np.zeros((h, w), dtype=bool)
    left_bg_zone[int(h * 0.15):h, 0:int(w * 0.48)] = True
    is_foliage = (g_f > r_f + 3.0) & (g_f > b_f + 12.0) & (h_ch >= 28) & (h_ch <= 88)
    is_sky_gap = (v_ch > 175) & (s_ch < 85) & (np.arange(h)[:, None] > int(h * 0.65)) & (np.arange(w)[None, :] < int(w * 0.48))
    mask[(is_foliage & left_bg_zone) | is_sky_gap] = cv2.GC_BGD

    # 2. 确定前景核心种子：斗笠主体 + 整张脸 + 黑发 + 下巴帽绳 + 颈部与右肩
    hat_fg_poly = np.array([
        [int(w * 0.04), int(h * 0.02)],
        [int(w * 0.97), int(h * 0.02)],
        [int(w * 0.97), int(h * 0.78)],
        [int(w * 0.82), int(h * 0.76)],
        [int(w * 0.75), int(h * 0.30)],
        [int(w * 0.36), int(h * 0.16)],
        [int(w * 0.25), int(h * 0.44)],
        [int(w * 0.13), int(h * 0.30)],
    ], dtype=np.int32)
    cv2.fillPoly(mask, [hat_fg_poly], int(cv2.GC_FGD))

    # 人脸核心椭圆 + 颈部肩膀
    cv2.ellipse(
        mask,
        (int(w * 0.54), int(h * 0.46)),
        (int(w * 0.16), int(h * 0.27)),
        -6,
        0,
        360,
        int(cv2.GC_FGD),
        -1,
    )
    # 额头左眉/嘴部/下巴内芯保护，确保张开的黑嘴与下巴胡茬完全保留在前景内
    cv2.ellipse(
        mask,
        (int(w * 0.44), int(h * 0.56)),
        (int(w * 0.07), int(h * 0.17)),
        -4,
        0,
        360,
        int(cv2.GC_FGD),
        -1,
    )
    neck_fg_poly = np.array([
        [int(w * 0.50), int(h * 0.78)],
        [int(w * 0.75), int(h * 0.68)],
        [int(w * 0.94), int(h * 0.94)],
        [int(w * 0.94), h - 2],
        [int(w * 0.50), h - 2],
    ], dtype=np.int32)
    cv2.fillPoly(mask, [neck_fg_poly], int(cv2.GC_FGD))

    # 3. 执行 GrabCut 精细分割
    bgd_model = np.zeros((1, 65), np.float64)
    fgd_model = np.zeros((1, 65), np.float64)
    cv2.grabCut(bgr, mask, None, bgd_model, fgd_model, 9, cv2.GC_INIT_WITH_MASK)

    fg_bin = np.where((mask == cv2.GC_FGD) | (mask == cv2.GC_PR_FGD), 255, 0).astype(np.uint8)

    # 再次硬清理左下树缝可能黏连的强绿色或极亮天光像素
    fg_bin[(is_foliage & left_bg_zone) | is_sky_gap] = 0

    # 仅保留最大前景主体连通域，并填补内部空洞（如口腔、黑发阴影）
    fg_bin = cv2.morphologyEx(fg_bin, cv2.MORPH_OPEN, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (5, 5)))
    fg_bin = cv2.morphologyEx(fg_bin, cv2.MORPH_CLOSE, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (7, 7)))
    num_lbl, lbls, stats, _ = cv2.connectedComponentsWithStats(fg_bin, connectivity=8)
    if num_lbl > 1:
        largest = 1 + int(np.argmax(stats[1:, cv2.CC_STAT_AREA]))
        fg_bin = np.where(lbls == largest, 255, 0).astype(np.uint8)

    inv = cv2.bitwise_not(fg_bin)
    inv_ff = inv.copy()
    hole_mask = np.zeros((h + 2, w + 2), dtype=np.uint8)
    for sx, sy in [(0, h - 1), (0, h // 2), (w // 4, h - 1)]:
        if inv_ff[sy, sx] == 255:
            cv2.floodFill(inv_ff, hole_mask, (sx, sy), 128)
    fg_bin[inv_ff == 255] = 255

    # 轻微收缩 1px 去掉边缘微弱绿边 + 柔顺抗锯齿羽化
    fg_eroded = cv2.erode(fg_bin, np.ones((3, 3), np.uint8), iterations=1)
    alpha = cv2.GaussianBlur(fg_eroded.astype(np.float32) / 255.0, (5, 5), 1.15)
    alpha = np.clip((alpha - 0.12) / 0.78, 0.0, 1.0)

    # 边缘去绿溢（抑制左侧绿叶反射在斗笠/下巴边缘的泛绿）
    edge_band = (alpha > 0.02) & (alpha < 0.98) & left_bg_zone
    rb_max = np.maximum(r_f, b_f)
    g_clean = np.where(edge_band & (g_f > rb_max), rb_max * 0.92 + g_f * 0.08, g_f)

    # 对原图裁切边界（顶部/右侧/底部）做连续平滑圆角与羽化，确保零台阶/零直角边
    yy, xx = np.indices((h, w), dtype=np.float32)
    fade_top = 18
    alpha[:fade_top, :] *= np.linspace(0.0, 1.0, fade_top, dtype=np.float32)[:, None]
    fade_right = 20
    alpha[:, w - fade_right:w] *= np.linspace(1.0, 0.0, fade_right, dtype=np.float32)[None, :]
    fade_bottom = 26
    alpha[h - fade_bottom:h, :] *= np.linspace(1.0, 0.0, fade_bottom, dtype=np.float32)[:, None]

    # 连续无缝圆角（在 dx=0 或 dy=0 边界处值严格为 1.0，绝无台阶）
    for cx, cy, rad in [(w - 42.0, 42.0, 42.0), (22.0, 22.0, 22.0)]:
        dx = np.maximum(xx - cx, 0.0) if cx > w * 0.5 else np.maximum(cx - xx, 0.0)
        dy = np.maximum(cy - yy, 0.0)
        dist = np.hypot(dx, dy) / rad
        c_fade = np.clip((1.0 - dist) / 0.35, 0.0, 1.0)
        c_fade = c_fade * c_fade * (3.0 - 2.0 * c_fade)
        in_quad = (xx > cx if cx > w * 0.5 else xx < cx) & (yy < cy)
        alpha = np.where(in_quad, alpha * c_fade, alpha)

    out = np.zeros((h, w, 4), dtype=np.uint8)
    out[:, :, 0] = np.clip(r_f, 0, 255).astype(np.uint8)
    out[:, :, 1] = np.clip(g_clean, 0, 255).astype(np.uint8)
    out[:, :, 2] = np.clip(b_f, 0, 255).astype(np.uint8)
    out[:, :, 3] = np.clip(alpha * 255.0, 0, 255).astype(np.uint8)

    final_img = _tight_square_rgba(out, out_size=384, pad_ratio=0.04)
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
    arr[checker] = [56, 62, 82, 255]
    bg = Image.fromarray(arr, mode="RGBA")
    comp = Image.alpha_composite(bg, fg)
    preview_png.parent.mkdir(parents=True, exist_ok=True)
    comp.save(preview_png)


def main() -> int:
    src = CARDS_DIR / "新素材1.png"
    if not src.exists():
        print(f"ERROR: Missing source file {src}")
        return 1
    card_out = CARDS_DIR / "R07.png"
    vfx_out = ART_DIR / "vfx_r07_red_scarf.png"
    build_r07_card_art(src, card_out)
    cutout_r07_character(src, vfx_out)

    scratch = Path(r"C:\Users\俞波\.gemini\antigravity\brain\07fa69e5-07eb-4c53-a848-d81c777fc867\scratch")
    make_checkered_preview(vfx_out, scratch / "preview_r07_cutout.png")
    print("Preview saved to scratch/preview_r07_cutout.png")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
