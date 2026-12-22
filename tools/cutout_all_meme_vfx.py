#!/usr/bin/env python3
"""
批量生成透明底梗图特效贴图（320x320 RGBA），用于选择/发动时的实战特效演出：
- R01 (RTX 4090)          -> assets/art/vfx_r01_gpu_cooler.png
- R03 (电子木鱼 功德+99999) -> assets/art/vfx_r03_cyber_beads.png
- R14 (炎拳阿格尼)          -> assets/art/vfx_r14_night_pill.png
- R15 (铁山靠)             -> assets/art/vfx_r15_iron_shoulder.png
- R16 (纳西妲)             -> assets/art/vfx_r16_wisdom_siphon.png
- R20 (呆鸟凝视)           -> assets/art/vfx_r20_nailong_stare.png
- R22 (哆啦放大灯)          -> assets/art/vfx_r22_big_light.png
- R23 (卡皮巴拉)           -> assets/art/vfx_r23_capybara.png
- S06 (拉群开会员工)        -> assets/art/vfx_s06_meeting_pull.png
- S22 (V我50 老爷爷)        -> assets/art/vfx_s22_crazy_thursday.png
"""
from __future__ import annotations

import math
from pathlib import Path
import cv2
import numpy as np
from PIL import Image, ImageDraw


ROOT = Path(__file__).resolve().parent.parent
CARDS_DIR = ROOT / "assets" / "art" / "cards"
ART_DIR = ROOT / "assets" / "art"
OUT_SIZE = 320


def _tight_square(rgba: np.ndarray, out_size: int = OUT_SIZE, pad_ratio: float = 0.05) -> Image.Image:
    alpha = rgba[:, :, 3]
    ys, xs = np.where(alpha > 18)
    if len(xs) == 0 or len(ys) == 0:
        raise RuntimeError("Empty alpha mask during cutout!")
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
    canvas.paste(resized, ((out_size - nw) // 2, (out_size - nh) // 2), resized)
    return canvas


def _soften_alpha(fg_bin: np.ndarray, erode_px: int = 1, blur_sigma: float = 0.85) -> np.ndarray:
    mask = fg_bin.astype(np.uint8)
    if erode_px > 0:
        k = np.ones((erode_px * 2 + 1, erode_px * 2 + 1), np.uint8)
        mask = cv2.erode(mask, k, iterations=1)
    a = cv2.GaussianBlur(mask.astype(np.float32) / 255.0, (0, 0), sigmaX=blur_sigma, sigmaY=blur_sigma)
    a = np.clip((a - 0.10) / 0.80, 0.0, 1.0)
    return (a * 255.0).astype(np.uint8)


def cutout_white_bg_floodfill(src: Path, thresh: int = 236, keep_all_components: bool = False, sat_thresh: int = 26) -> Image.Image:
    """从纯白/近白底图像按边界连通泛洪去除外部白底（保留主体内部白色，如眼白、衬衫、文字内芯）。"""
    rgb = np.array(Image.open(src).convert("RGB"), dtype=np.uint8)
    h, w = rgb.shape[:2]
    hsv = cv2.cvtColor(cv2.cvtColor(rgb, cv2.COLOR_RGB2BGR), cv2.COLOR_BGR2HSV)
    lum = rgb.astype(np.float32).mean(axis=2)
    sat = hsv[:, :, 1].astype(np.float32)

    is_white = ((lum >= thresh) & (sat <= sat_thresh)).astype(np.uint8)
    bg = np.zeros((h, w), dtype=np.uint8)
    ff_mask = np.zeros((h + 2, w + 2), dtype=np.uint8)

    seeds: list[tuple[int, int]] = []
    for x in range(0, w, 4):
        seeds.append((x, 0))
        seeds.append((x, h - 1))
    for y in range(0, h, 4):
        seeds.append((0, y))
        seeds.append((w - 1, y))

    work = is_white.copy()
    for sx, sy in seeds:
        if work[sy, sx] == 1 and bg[sy, sx] == 0:
            tmp = work.copy()
            ff_mask[:] = 0
            cv2.floodFill(tmp, ff_mask, (sx, sy), 2)
            bg[tmp == 2] = 1

    fg_bin = np.where(bg == 0, 255, 0).astype(np.uint8)
    if not keep_all_components:
        num_lbl, lbls, stats, _ = cv2.connectedComponentsWithStats(fg_bin, connectivity=8)
        if num_lbl > 1:
            largest = 1 + int(np.argmax(stats[1:, cv2.CC_STAT_AREA]))
            fg_bin = np.where(lbls == largest, 255, 0).astype(np.uint8)

    alpha = _soften_alpha(fg_bin, erode_px=1, blur_sigma=0.8)
    rgba = np.dstack([rgb, alpha])
    return _tight_square(rgba)


def cutout_r03_black_bg(src: Path) -> Image.Image:
    """R03 纯黑底电子木鱼 + 功德+99999：按亮度平滑映射透明通道，零毛边高发光质感。"""
    rgb = np.array(Image.open(src).convert("RGB"), dtype=np.float32)
    lum = rgb.max(axis=2)
    alpha = np.clip((lum - 14.0) / 140.0, 0.0, 1.0)
    # 轻微提亮文字与木鱼边缘，防止半透明发灰
    bright_rgb = np.clip(rgb * 1.08 + 18.0, 0.0, 255.0).astype(np.uint8)
    rgba = np.dstack([bright_rgb, (alpha * 255.0).astype(np.uint8)])
    return _tight_square(rgba)


def cutout_r01_gpu(src: Path) -> Image.Image:
    """R01 RTX 4090：利用显着红暗背景与低饱和银黑显卡主体 GrabCut 精准抠出显卡本体。"""
    rgb = np.array(Image.open(src).convert("RGB"), dtype=np.uint8)
    bgr = cv2.cvtColor(rgb, cv2.COLOR_RGB2BGR)
    h, w = rgb.shape[:2]

    r_f, g_f, b_f = rgb[:, :, 0].astype(np.float32), rgb[:, :, 1].astype(np.float32), rgb[:, :, 2].astype(np.float32)
    is_red_bg = (r_f - np.maximum(g_f, b_f) > 22.0)

    mask = np.full((h, w), cv2.GC_PR_BGD, dtype=np.uint8)
    # 顶部、底部暗红背景与外沿确定背景
    mask[0:int(h * 0.08), :] = cv2.GC_BGD
    mask[int(h * 0.94):h, :] = cv2.GC_BGD
    mask[is_red_bg] = cv2.GC_BGD
    # 显卡主体居中横矩形为可能前景，内芯为确定前景
    mask[int(h * 0.14):int(h * 0.86), int(w * 0.08):int(w * 0.88)] = cv2.GC_PR_FGD
    mask[int(h * 0.24):int(h * 0.78), int(w * 0.16):int(w * 0.80)] = cv2.GC_FGD
    mask[is_red_bg] = cv2.GC_BGD

    bgd_m = np.zeros((1, 65), np.float64)
    fgd_m = np.zeros((1, 65), np.float64)
    cv2.grabCut(bgr, mask, None, bgd_m, fgd_m, 7, cv2.GC_INIT_WITH_MASK)

    fg_bin = np.where((mask == cv2.GC_FGD) | (mask == cv2.GC_PR_FGD), 255, 0).astype(np.uint8)
    fg_bin = cv2.morphologyEx(fg_bin, cv2.MORPH_CLOSE, np.ones((7, 7), np.uint8))
    num_lbl, lbls, stats, _ = cv2.connectedComponentsWithStats(fg_bin, connectivity=8)
    if num_lbl > 1:
        largest = 1 + int(np.argmax(stats[1:, cv2.CC_STAT_AREA]))
        fg_bin = np.where(lbls == largest, 255, 0).astype(np.uint8)

    # 填补显卡风扇内部暗洞
    inv = cv2.bitwise_not(fg_bin)
    inv_ff = inv.copy()
    hm = np.zeros((h + 2, w + 2), dtype=np.uint8)
    for sx, sy in [(0, 0), (w - 1, 0), (0, h - 1), (w - 1, h - 1)]:
        if inv_ff[sy, sx] == 255:
            cv2.floodFill(inv_ff, hm, (sx, sy), 128)
    fg_bin[inv_ff == 255] = 255

    alpha = _soften_alpha(fg_bin, erode_px=1, blur_sigma=0.9)
    rgba = np.dstack([rgb, alpha])
    return _tight_square(rgba)


def cutout_r14_agni(src: Path) -> Image.Image:
    """R14 炎拳阿格尼：黑白漫画人像，保留整张脸与衣领高光内部白区，仅去除左右外部纯白留白。"""
    rgb = np.array(Image.open(src).convert("RGB"), dtype=np.uint8)
    h, w = rgb.shape[:2]
    gray = cv2.cvtColor(rgb, cv2.COLOR_RGB2GRAY)

    # 先用外轮廓墨线（gray < 210）做大闭运算形成完整人物外包络，彻底避免白底从右侧高光缝渗入脸颊
    ink = (gray < 210).astype(np.uint8) * 255
    closed = cv2.morphologyEx(ink, cv2.MORPH_CLOSE, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (29, 29)))
    num_lbl, lbls, stats, _ = cv2.connectedComponentsWithStats(closed, connectivity=8)
    if num_lbl > 1:
        largest = 1 + int(np.argmax(stats[1:, cv2.CC_STAT_AREA]))
        closed = np.where(lbls == largest, 255, 0).astype(np.uint8)

    # 填满人物内部所有封闭孔洞（白脸颊、牙齿、眼白）
    inv = cv2.bitwise_not(closed)
    inv_ff = inv.copy()
    hm = np.zeros((h + 2, w + 2), dtype=np.uint8)
    for sx, sy in [(0, 0), (w - 1, 0), (0, h - 1), (w - 1, h - 1)]:
        if inv_ff[sy, sx] == 255:
            cv2.floodFill(inv_ff, hm, (sx, sy), 128)
    fg_bin = np.where(inv_ff == 128, 0, 255).astype(np.uint8)
    # 稍微回收闭运算外扩的多余白边：仅对靠近边缘且极白的像素腐蚀 3px
    edge_white = (gray > 242) & (cv2.erode(fg_bin, np.ones((11, 11), np.uint8)) == 0)
    fg_bin[edge_white] = 0
    # 再次填内部洞确保脸部高光完好
    inv2 = cv2.bitwise_not(fg_bin)
    inv2_ff = inv2.copy()
    hm2 = np.zeros((h + 2, w + 2), dtype=np.uint8)
    for sx, sy in [(0, 0), (w - 1, 0), (0, h - 1), (w - 1, h - 1)]:
        if inv2_ff[sy, sx] == 255:
            cv2.floodFill(inv2_ff, hm2, (sx, sy), 128)
    fg_bin = np.where(inv2_ff == 128, 0, 255).astype(np.uint8)

    alpha = _soften_alpha(fg_bin, erode_px=1, blur_sigma=0.85)
    fade_b = 14
    alpha[h - fade_b:h, :] = (alpha[h - fade_b:h, :].astype(np.float32) * np.linspace(1.0, 0.0, fade_b)[:, None]).astype(np.uint8)
    rgba = np.dstack([rgb, alpha])
    return _tight_square(rgba)


def cutout_s06_meeting_outlined(src: Path) -> Image.Image:
    """S06 拉群开会：去除外部白底并添加 3px 亮白贴纸描边，让顶部黑字在暗色地图上同样清晰炸裂！"""
    base = cutout_white_bg_floodfill(src, thresh=236, keep_all_components=True)
    arr = np.array(base, dtype=np.uint8)
    a = arr[:, :, 3]
    # 外扩 3px 形成柔和白色贴纸外描边，把顶部黑色梗字衬托出来
    dil = cv2.dilate((a > 40).astype(np.uint8) * 255, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (7, 7)), iterations=1)
    dil_soft = cv2.GaussianBlur(dil.astype(np.float32), (3, 3), 0.7)
    outline = np.zeros_like(arr)
    outline[:, :, 0] = 248
    outline[:, :, 1] = 248
    outline[:, :, 2] = 255
    outline[:, :, 3] = np.clip(dil_soft * 0.92, 0, 255).astype(np.uint8)
    comp = Image.alpha_composite(Image.fromarray(outline, mode="RGBA"), base)
    return comp


def cutout_s22_kfc_red_bg(src: Path) -> Image.Image:
    """S22 疯狂星期四：去除 KFC 标志性大红底色，完整保留白胡子老爷爷与「V我50」白色气泡贴纸！"""
    rgb = np.array(Image.open(src).convert("RGB"), dtype=np.uint8)
    h, w = rgb.shape[:2]
    r_f, g_f, b_f = rgb[:, :, 0].astype(np.float32), rgb[:, :, 1].astype(np.float32), rgb[:, :, 2].astype(np.float32)
    is_kfc_red = (r_f > 145.0) & (r_f - np.maximum(g_f, b_f) > 55.0)

    # 从图像四边向内泛洪移除相连的红底（不误伤气泡内部红字「V我50」！）
    bg = np.zeros((h, w), dtype=np.uint8)
    ff_mask = np.zeros((h + 2, w + 2), dtype=np.uint8)
    work = is_kfc_red.astype(np.uint8)
    seeds: list[tuple[int, int]] = []
    for x in range(0, w, 4):
        seeds.append((x, 0))
        seeds.append((x, h - 1))
    for y in range(0, h, 4):
        seeds.append((0, y))
        seeds.append((w - 1, y))
    for sx, sy in seeds:
        if work[sy, sx] == 1 and bg[sy, sx] == 0:
            tmp = work.copy()
            ff_mask[:] = 0
            cv2.floodFill(tmp, ff_mask, (sx, sy), 2)
            bg[tmp == 2] = 1

    fg_bin = np.where(bg == 0, 255, 0).astype(np.uint8)
    # 清除四周残留极小黄色装饰线条碎点（面积 < 600px）
    num_lbl, lbls, stats, _ = cv2.connectedComponentsWithStats(fg_bin, connectivity=8)
    clean = np.zeros_like(fg_bin)
    for lbl in range(1, num_lbl):
        if stats[lbl, cv2.CC_STAT_AREA] >= 600:
            clean[lbls == lbl] = 255
    alpha = _soften_alpha(clean, erode_px=1, blur_sigma=0.8)
    rgba = np.dstack([rgb, alpha])
    return _tight_square(rgba)


def cutout_r15_iron_shoulder(src: Path) -> Image.Image:
    """R15 铁山靠：灰白棚拍背景中精准抠出中央黑衣人物，同时清除领口/腋下纯白背景孔洞。"""
    rgb = np.array(Image.open(src).convert("RGB"), dtype=np.uint8)
    bgr = cv2.cvtColor(rgb, cv2.COLOR_RGB2BGR)
    hsv = cv2.cvtColor(bgr, cv2.COLOR_BGR2HSV)
    h, w = rgb.shape[:2]

    mask = np.full((h, w), cv2.GC_PR_BGD, dtype=np.uint8)
    mask[:, 0:int(w * 0.28)] = cv2.GC_BGD
    mask[:, int(w * 0.72):w] = cv2.GC_BGD
    mask[0:int(h * 0.04), :] = cv2.GC_BGD
    cv2.ellipse(mask, (int(w * 0.50), int(h * 0.55)), (int(w * 0.18), int(h * 0.48)), 0, 0, 360, int(cv2.GC_PR_FGD), -1)
    cv2.ellipse(mask, (int(w * 0.49), int(h * 0.22)), (int(w * 0.06), int(h * 0.14)), 0, 0, 360, int(cv2.GC_FGD), -1)
    cv2.ellipse(mask, (int(w * 0.50), int(h * 0.65)), (int(w * 0.10), int(h * 0.28)), 0, 0, 360, int(cv2.GC_FGD), -1)

    bgd_m = np.zeros((1, 65), np.float64)
    fgd_m = np.zeros((1, 65), np.float64)
    cv2.grabCut(bgr, mask, None, bgd_m, fgd_m, 7, cv2.GC_INIT_WITH_MASK)

    fg_bin = np.where((mask == cv2.GC_FGD) | (mask == cv2.GC_PR_FGD), 255, 0).astype(np.uint8)
    # 清除人物头颈两侧与右腋下内侧漏入的纯白棚拍背景（避开胸前竖直白色背带 x: 51%..55%）
    lum = rgb.astype(np.float32).mean(axis=2)
    sat = hsv[:, :, 1].astype(np.float32)
    yy, xx = np.indices((h, w))
    pure_studio_white = (lum > 224.0) & (sat < 18.0)
    suspender_protect = (xx >= int(w * 0.505)) & (xx <= int(w * 0.555)) & (yy >= int(h * 0.34)) & (yy <= int(h * 0.76))
    fg_bin[pure_studio_white & (~suspender_protect)] = 0

    fg_bin = cv2.morphologyEx(fg_bin, cv2.MORPH_OPEN, np.ones((3, 3), np.uint8))
    num_lbl, lbls, stats, _ = cv2.connectedComponentsWithStats(fg_bin, connectivity=8)
    if num_lbl > 1:
        largest = 1 + int(np.argmax(stats[1:, cv2.CC_STAT_AREA]))
        fg_bin = np.where(lbls == largest, 255, 0).astype(np.uint8)

    alpha = _soften_alpha(fg_bin, erode_px=1, blur_sigma=0.9)
    fade_b = 14
    alpha[h - fade_b:h, :] = (alpha[h - fade_b:h, :].astype(np.float32) * np.linspace(1.0, 0.0, fade_b)[:, None]).astype(np.uint8)
    rgba = np.dstack([rgb, alpha])
    return _tight_square(rgba)


def cutout_r16_nahida(src: Path) -> Image.Image:
    """R16 纳西妲：柔和淡绿/浅灰背景中抠出 Q 版纳西妲人物。"""
    rgb = np.array(Image.open(src).convert("RGB"), dtype=np.uint8)
    bgr = cv2.cvtColor(rgb, cv2.COLOR_RGB2BGR)
    h, w = rgb.shape[:2]

    mask = np.full((h, w), cv2.GC_PR_BGD, dtype=np.uint8)
    mask[:, 0:int(w * 0.18)] = cv2.GC_BGD
    mask[:, int(w * 0.82):w] = cv2.GC_BGD
    mask[0:int(h * 0.06), 0:int(w * 0.30)] = cv2.GC_BGD
    mask[0:int(h * 0.06), int(w * 0.72):w] = cv2.GC_BGD
    cv2.ellipse(mask, (int(w * 0.49), int(h * 0.56)), (int(w * 0.25), int(h * 0.46)), 0, 0, 360, int(cv2.GC_PR_FGD), -1)
    cv2.ellipse(mask, (int(w * 0.49), int(h * 0.56)), (int(w * 0.16), int(h * 0.34)), 0, 0, 360, int(cv2.GC_FGD), -1)

    bgd_m = np.zeros((1, 65), np.float64)
    fgd_m = np.zeros((1, 65), np.float64)
    cv2.grabCut(bgr, mask, None, bgd_m, fgd_m, 7, cv2.GC_INIT_WITH_MASK)

    fg_bin = np.where((mask == cv2.GC_FGD) | (mask == cv2.GC_PR_FGD), 255, 0).astype(np.uint8)
    fg_bin = cv2.morphologyEx(fg_bin, cv2.MORPH_CLOSE, np.ones((5, 5), np.uint8))
    num_lbl, lbls, stats, _ = cv2.connectedComponentsWithStats(fg_bin, connectivity=8)
    if num_lbl > 1:
        largest = 1 + int(np.argmax(stats[1:, cv2.CC_STAT_AREA]))
        fg_bin = np.where(lbls == largest, 255, 0).astype(np.uint8)

    alpha = _soften_alpha(fg_bin, erode_px=1, blur_sigma=0.9)
    fade_b = 14
    alpha[h - fade_b:h, :] = (alpha[h - fade_b:h, :].astype(np.float32) * np.linspace(1.0, 0.0, fade_b)[:, None]).astype(np.uint8)
    rgba = np.dstack([rgb, alpha])
    return _tight_square(rgba)


def build_checker_sheet(outputs: list[tuple[str, Path]], out_preview: Path) -> None:
    cols = 5
    cell = 200
    rows = math.ceil(len(outputs) / cols)
    sheet = Image.new("RGBA", (cols * cell, rows * cell), (28, 32, 44, 255))
    arr = np.array(sheet)
    yy, xx = np.indices((rows * cell, cols * cell))
    checker = ((xx // 14) + (yy // 14)) % 2 == 0
    arr[checker] = [52, 58, 76, 255]
    sheet = Image.fromarray(arr, mode="RGBA")
    draw = ImageDraw.Draw(sheet)

    for idx, (label, path) in enumerate(outputs):
        r, c = divmod(idx, cols)
        fg = Image.open(path).convert("RGBA").resize((cell - 20, cell - 34), Image.Resampling.LANCZOS)
        sheet.alpha_composite(fg, (c * cell + 10, r * cell + 26))
        draw.rectangle([c * cell, r * cell, (c + 1) * cell - 1, (r + 1) * cell - 1], outline=(110, 125, 160, 255))
        draw.text((c * cell + 8, r * cell + 6), label, fill=(255, 240, 120, 255))

    out_preview.parent.mkdir(parents=True, exist_ok=True)
    sheet.convert("RGB").save(out_preview)


def main() -> int:
    jobs: list[tuple[str, Path, Image.Image]] = [
        ("R01_gpu", ART_DIR / "vfx_r01_gpu_cooler.png", cutout_r01_gpu(CARDS_DIR / "R01.png")),
        ("R03_beads", ART_DIR / "vfx_r03_cyber_beads.png", cutout_r03_black_bg(CARDS_DIR / "R03.png")),
        ("R14_agni", ART_DIR / "vfx_r14_night_pill.png", cutout_r14_agni(CARDS_DIR / "R14.png")),
        ("R15_shoulder", ART_DIR / "vfx_r15_iron_shoulder.png", cutout_r15_iron_shoulder(CARDS_DIR / "R15.png")),
        ("R16_nahida", ART_DIR / "vfx_r16_wisdom_siphon.png", cutout_r16_nahida(CARDS_DIR / "R16.png")),
        ("R20_bird", ART_DIR / "vfx_r20_nailong_stare.png", cutout_white_bg_floodfill(CARDS_DIR / "R20.png", thresh=234, keep_all_components=False)),
        ("R22_light", ART_DIR / "vfx_r22_big_light.png", cutout_white_bg_floodfill(CARDS_DIR / "R22.png", thresh=236, keep_all_components=False)),
        ("R23_capy", ART_DIR / "vfx_r23_capybara.png", cutout_white_bg_floodfill(CARDS_DIR / "R23.png", thresh=240, keep_all_components=True)),
        ("S06_meeting", ART_DIR / "vfx_s06_meeting_pull.png", cutout_s06_meeting_outlined(CARDS_DIR / "S06_MEETING_PULL.png")),
        ("S22_kfc", ART_DIR / "vfx_s22_crazy_thursday.png", cutout_s22_kfc_red_bg(CARDS_DIR / "S22_CRAZY_THURSDAY.png")),
    ]

    saved: list[tuple[str, Path]] = []
    for label, dst, im in jobs:
        im.save(dst, format="PNG", optimize=True)
        arr = np.array(im)
        tr = float(np.count_nonzero(arr[:, :, 3] < 20)) / float(arr.shape[0] * arr.shape[1])
        op = float(np.count_nonzero(arr[:, :, 3] > 200)) / float(arr.shape[0] * arr.shape[1])
        print(f"[OK] {label:14s} -> {dst.name:30s} trans={tr*100:5.1f}%  opaque={op*100:5.1f}%")
        saved.append((label, dst))

    preview = Path(r"C:\Users\俞波\.gemini\antigravity\brain\07fa69e5-07eb-4c53-a848-d81c777fc867\scratch\preview_all_10_cutouts.png")
    build_checker_sheet(saved, preview)
    print("Saved checkerboard preview:", preview)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
