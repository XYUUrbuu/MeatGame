#!/usr/bin/env python3
"""
《你跑不过你信吗》（S23_CANT_OUTRUN_ME）与《40秒切5西瓜》（买瓜突发事件）素材处理脚本：
1. 新素材1.png -> assets/art/cards/S23_CANT_OUTRUN_ME.png（512×268 RGB，完整保留人脸、指镜动作、玉米与底部“你跑不过我你信吗”字幕，裁去右侧带货贴纸）
2. 新素材2.png -> assets/art/vfx_s23_race_rival.png（384×384 RGBA，精准去除浅蓝背景与角落水印文字，保留完整墨镜极速跑手）
3. 新素材3.png -> assets/art/vfx_evt_melon_start.png（384×384 RGBA，精准抠出刘华强严肃买瓜人物）
4. 新素材4.png -> assets/art/vfx_evt_melon_win.png（384×384 RGBA，精准抠出刘华强开心大笑人物）
5. 新素材5.png -> assets/art/vfx_evt_melon_attack.png（384×384 RGBA，精准抠出刘华强挥手怒劈人物）
"""
from __future__ import annotations

from pathlib import Path
import cv2
import numpy as np
from PIL import Image


ROOT = Path(__file__).resolve().parent.parent
CARDS_DIR = ROOT / "assets" / "art" / "cards"
ART_DIR = ROOT / "assets" / "art"
SCRATCH_DIR = Path(r"C:\Users\俞波\.gemini\antigravity\brain\07fa69e5-07eb-4c53-a848-d81c777fc867\scratch")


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


def _save_preview(src_png: Path, preview_name: str) -> None:
    fg = Image.open(src_png).convert("RGBA")
    w, h = fg.size
    bg = Image.new("RGBA", (w, h), (30, 34, 48, 255))
    arr = np.array(bg)
    yy, xx = np.indices((h, w))
    checker = ((xx // 16) + (yy // 16)) % 2 == 0
    arr[checker] = [62, 68, 92, 255]
    bg = Image.fromarray(arr, mode="RGBA")
    comp = Image.alpha_composite(bg, fg)
    SCRATCH_DIR.mkdir(parents=True, exist_ok=True)
    comp.save(SCRATCH_DIR / preview_name)


def _print_cutout_stats(tag: str, src_name: str, dst_path: Path, img: Image.Image) -> None:
    arr = np.array(img)
    total = arr.shape[0] * arr.shape[1]
    tr = float(np.count_nonzero(arr[:, :, 3] < 20)) / float(total)
    op = float(np.count_nonzero(arr[:, :, 3] > 200)) / float(total)
    print(f"[{tag}] {src_name} -> {dst_path.relative_to(ROOT)} ({img.size[0]}x{img.size[1]}) | trans={tr*100:.1f}% opaque={op*100:.1f}%")


def build_s23_card_art(src_path: Path, dst_path: Path) -> None:
    """裁去右侧书店带货贴纸，保留张雪峰整张表情、手拿玉米、指镜手势与底部“你跑不过我你信吗”字幕，无缝铺满 512×268。"""
    img = Image.open(src_path).convert("RGB")
    rgb = np.array(img, dtype=np.uint8)
    h, w = rgb.shape[:2]

    # 裁掉右侧 x > 480 的白色带货文案卡片，保留完整主体与底部字幕
    clean_w = int(round(w * 0.808))  # ~478px
    cropped = rgb[:, :clean_w, :]
    ch, cw = cropped.shape[:2]

    tw, th = 512, 268
    # 背景层：使用模糊加深后的原图铺满 512×268（营造自然暗色书架景深虚化）
    bg_scale = max(tw / float(cw), th / float(ch))
    bg_nw = max(tw, int(round(cw * bg_scale)))
    bg_nh = max(th, int(round(ch * bg_scale)))
    bg_full = np.array(
        Image.fromarray(cropped, mode="RGB").resize((bg_nw, bg_nh), Image.Resampling.LANCZOS),
        dtype=np.uint8,
    )
    bx0 = (bg_nw - tw) // 2
    by0 = (bg_nh - th) // 2
    bg_crop = bg_full[by0:by0 + th, bx0:bx0 + tw, :]
    bg_blur = cv2.GaussianBlur(bg_crop, (31, 31), 14.0).astype(np.float32) * 0.56

    # 前景层：按高度 268 等比完整保留整张画面（无裁头、无裁玉米、无裁底部字幕）
    fg_scale = th / float(ch)
    fg_nw = int(round(cw * fg_scale))  # ~307px
    fg_img = np.array(
        Image.fromarray(cropped, mode="RGB").resize((fg_nw, th), Image.Resampling.LANCZOS),
        dtype=np.float32,
    )

    x_off = (tw - fg_nw) // 2
    blend_w = 24
    mask_x = np.ones((fg_nw,), dtype=np.float32)
    ramp = 0.5 - 0.5 * np.cos(np.pi * np.linspace(0.0, 1.0, blend_w, dtype=np.float32))
    mask_x[:blend_w] = ramp
    mask_x[fg_nw - blend_w:] = ramp[::-1]

    canvas = bg_blur.copy()
    roi = canvas[:, x_off:x_off + fg_nw, :]
    canvas[:, x_off:x_off + fg_nw, :] = roi * (1.0 - mask_x[None, :, None]) + fg_img * mask_x[None, :, None]

    out_card = Image.fromarray(np.clip(canvas, 0, 255).astype(np.uint8), mode="RGB")
    dst_path.parent.mkdir(parents=True, exist_ok=True)
    out_card.save(dst_path, format="PNG", optimize=True)
    print(f"[CARD] {src_path.name} ({w}x{h}) -> {dst_path.relative_to(ROOT)} ({out_card.size[0]}x{out_card.size[1]})")


def cutout_race_rival(src_path: Path, dst_path: Path) -> None:
    """新素材2：纯浅蓝天色底的火车头墨镜人物高精度抠图（去除浅蓝背景 + 左上搜索框 + 左下 #男神 水印）。"""
    im = Image.open(src_path).convert("RGB")
    # 先缩放到 640×629 加速 GrabCut 并保留极高锐度
    orig_w, orig_h = im.size
    im_s = im.resize((640, int(round(640 * orig_h / float(orig_w)))), Image.Resampling.LANCZOS)
    rgb = np.array(im_s, dtype=np.uint8)
    bgr = cv2.cvtColor(rgb, cv2.COLOR_RGB2BGR)
    hsv = cv2.cvtColor(bgr, cv2.COLOR_BGR2HSV)
    h, w = rgb.shape[:2]

    r_f = rgb[:, :, 0].astype(np.float32)
    g_f = rgb[:, :, 1].astype(np.float32)
    b_f = rgb[:, :, 2].astype(np.float32)

    # 背景是极其均匀的亮天蓝 RGB ≈ [105, 178, 212]
    # 距离背景色欧氏距离很近的区域为候选背景
    bg_ref = np.array([104.0, 178.0, 212.0], dtype=np.float32)
    dist_bg = np.sqrt((r_f - bg_ref[0]) ** 2 + (g_f - bg_ref[1]) ** 2 + (b_f - bg_ref[2]) ** 2)
    # 同时覆盖左上角浅蓝半透明“搜索”框
    is_sky = (dist_bg < 48.0) | ((hsv[:, :, 0] >= 92) & (hsv[:, :, 0] <= 106) & (hsv[:, :, 1] >= 75) & (hsv[:, :, 2] >= 165))
    # 左上角搜索水印区（x < 42, y < 60）强制视为背景
    is_sky[:62, :42] = True

    # 从图像上/左/右边界做连通洪泛，确保只去除外部天蓝背景，绝不伤战衣上的蓝色花纹！
    sky_u8 = (is_sky.astype(np.uint8) * 255)
    ff = sky_u8.copy()
    ff_mask = np.zeros((h + 2, w + 2), dtype=np.uint8)
    seeds = [(2, 2), (w - 3, 2), (2, h // 3), (w - 3, h // 3), (w // 4, 2), (3 * w // 4, 2)]
    for sx, sy in seeds:
        if ff[sy, sx] == 255:
            cv2.floodFill(ff, ff_mask, (sx, sy), 128)
    outer_bg = ff == 128

    # 用 GrabCut 在边界过渡带做二次精细发丝/耳廓/肩线贴边
    gc_mask = np.full((h, w), cv2.GC_PR_FGD, dtype=np.uint8)
    bg_eroded = cv2.erode(outer_bg.astype(np.uint8) * 255, np.ones((11, 11), np.uint8), iterations=1) > 0
    fg_eroded = cv2.erode((~outer_bg).astype(np.uint8) * 255, np.ones((15, 15), np.uint8), iterations=1) > 0
    gc_mask[outer_bg] = cv2.GC_PR_BGD
    gc_mask[bg_eroded] = cv2.GC_BGD
    gc_mask[fg_eroded] = cv2.GC_FGD

    bgd_m = np.zeros((1, 65), np.float64)
    fgd_m = np.zeros((1, 65), np.float64)
    cv2.grabCut(bgr, gc_mask, None, bgd_m, fgd_m, 7, cv2.GC_INIT_WITH_MASK)

    fg_bin = np.where((gc_mask == cv2.GC_FGD) | (gc_mask == cv2.GC_PR_FGD), 255, 0).astype(np.uint8)
    # 清除左下角黄色文字 "#男神"（用周围深蓝服装修复）
    wm_zone = np.zeros((h, w), dtype=np.uint8)
    is_yellow_wm = (r_f > 180.0) & (g_f > 150.0) & (b_f < 90.0)
    wm_roi = np.zeros((h, w), dtype=bool)
    wm_roi[int(h * 0.94):h, 0:int(w * 0.14)] = True
    wm_zone[is_yellow_wm & wm_roi] = 255
    if np.any(wm_zone > 0):
        wm_zone = cv2.dilate(wm_zone, np.ones((5, 5), np.uint8), iterations=1)
        bgr_clean = cv2.inpaint(bgr, wm_zone, 4, cv2.INPAINT_TELEA)
        rgb = cv2.cvtColor(bgr_clean, cv2.COLOR_BGR2RGB)
        r_f = rgb[:, :, 0].astype(np.float32)
        g_f = rgb[:, :, 1].astype(np.float32)
        b_f = rgb[:, :, 2].astype(np.float32)

    # 保留最大连通域 + 填补内部空洞
    fg_bin = cv2.morphologyEx(fg_bin, cv2.MORPH_OPEN, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (3, 3)))
    fg_bin = cv2.morphologyEx(fg_bin, cv2.MORPH_CLOSE, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (7, 7)))
    num_l, lbls, stats, _ = cv2.connectedComponentsWithStats(fg_bin, 8)
    if num_l > 1:
        largest = 1 + int(np.argmax(stats[1:, cv2.CC_STAT_AREA]))
        fg_bin = np.where(lbls == largest, 255, 0).astype(np.uint8)

    inv = cv2.bitwise_not(fg_bin)
    inv_ff = inv.copy()
    hm = np.zeros((h + 2, w + 2), dtype=np.uint8)
    cv2.floodFill(inv_ff, hm, (0, 0), 128)
    fg_bin[inv_ff == 255] = 255

    # 收缩 1px 去浅蓝溢边 + 柔顺抗锯齿
    fg_er = cv2.erode(fg_bin, np.ones((3, 3), np.uint8), iterations=1)
    alpha = cv2.GaussianBlur(fg_er.astype(np.float32) / 255.0, (5, 5), 1.0)
    alpha = np.clip((alpha - 0.12) / 0.78, 0.0, 1.0)

    # 对下边缘和极左右肩裁切边缘做轻柔平滑渐变，使悬浮移动立绘无生硬一刀切直线
    fade_b = 34
    alpha[h - fade_b:h, :] *= np.linspace(1.0, 0.0, fade_b, dtype=np.float32)[:, None]
    fade_s = 14
    alpha[:, :fade_s] *= np.linspace(0.0, 1.0, fade_s, dtype=np.float32)[None, :]
    alpha[:, w - fade_s:w] *= np.linspace(1.0, 0.0, fade_s, dtype=np.float32)[None, :]

    # 去青蓝边缘色溢（仅在半透明边缘带压制天蓝偏色）
    edge = (alpha > 0.02) & (alpha < 0.95)
    b_clean = np.where(edge & (b_f > r_f + 30.0) & (g_f > r_f + 15.0), r_f * 0.45 + b_f * 0.55, b_f)
    g_clean = np.where(edge & (b_f > r_f + 30.0) & (g_f > r_f + 15.0), r_f * 0.35 + g_f * 0.65, g_f)

    out = np.zeros((h, w, 4), dtype=np.uint8)
    out[:, :, 0] = np.clip(r_f, 0, 255).astype(np.uint8)
    out[:, :, 1] = np.clip(g_clean, 0, 255).astype(np.uint8)
    out[:, :, 2] = np.clip(b_clean, 0, 255).astype(np.uint8)
    out[:, :, 3] = np.clip(alpha * 255.0, 0, 255).astype(np.uint8)

    final_img = _tight_square_rgba(out, out_size=384, pad_ratio=0.04)
    dst_path.parent.mkdir(parents=True, exist_ok=True)
    final_img.save(dst_path, format="PNG", optimize=True)
    _print_cutout_stats("CUTOUT", src_path.name, dst_path, final_img)
    _save_preview(dst_path, "preview_s23_rival.png")


def _cutout_liu_huaqiang_scene(
    src_path: Path,
    dst_path: Path,
    preview_name: str,
    head_ellipse: tuple[tuple[float, float], tuple[float, float], float],
    body_poly_norm: list[tuple[float, float]],
    bg_polys_norm: list[list[tuple[float, float]]],
    pr_fg_polys_norm: list[list[tuple[float, float]]] | None = None,
    bright_sky_bg: bool = False,
) -> None:
    """通用高精度 GrabCut 人物抠图（专用于刘华强《买瓜》三连名场面：严肃问瓜 / 开心大笑 / 挥手怒劈）。"""
    im = Image.open(src_path).convert("RGB")
    rgb = np.array(im, dtype=np.uint8)
    bgr = cv2.cvtColor(rgb, cv2.COLOR_RGB2BGR)
    hsv = cv2.cvtColor(bgr, cv2.COLOR_BGR2HSV)
    h, w = rgb.shape[:2]

    mask = np.full((h, w), cv2.GC_PR_BGD, dtype=np.uint8)

    # 先填充可能前景扩展区
    if pr_fg_polys_norm:
        for poly in pr_fg_polys_norm:
            pts = np.array([[int(round(px * w)), int(round(py * h))] for px, py in poly], dtype=np.int32)
            cv2.fillPoly(mask, [pts], int(cv2.GC_PR_FGD))

    # 确定背景多边形（天空、树枝、楼房）
    for poly in bg_polys_norm:
        pts = np.array([[int(round(px * w)), int(round(py * h))] for px, py in poly], dtype=np.int32)
        cv2.fillPoly(mask, [pts], int(cv2.GC_BGD))

    # 头部核心椭圆 + 躯干/手臂多边形设为确定前景
    (cx, cy), (rx, ry), angle = head_ellipse
    cv2.ellipse(
        mask,
        (int(round(cx * w)), int(round(cy * h))),
        (int(round(rx * w)), int(round(ry * h))),
        angle,
        0,
        360,
        int(cv2.GC_FGD),
        -1,
    )
    body_pts = np.array([[int(round(px * w)), int(round(py * h))] for px, py in body_poly_norm], dtype=np.int32)
    cv2.fillPoly(mask, [body_pts], int(cv2.GC_FGD))

    # 颜色先验：上方与左右两翼强绿树叶与亮白天光强制标为背景（不侵入确定前景核）
    r_f = rgb[:, :, 0].astype(np.float32)
    g_f = rgb[:, :, 1].astype(np.float32)
    b_f = rgb[:, :, 2].astype(np.float32)
    h_ch, s_ch, v_ch = hsv[:, :, 0], hsv[:, :, 1], hsv[:, :, 2]

    not_sure_fg = mask != cv2.GC_FGD
    is_green_leaf = (g_f > r_f + 4.0) & (g_f > b_f + 10.0) & (h_ch >= 26) & (h_ch <= 86)
    mask[is_green_leaf & not_sure_fg] = cv2.GC_BGD
    if bright_sky_bg:
        is_bright_sky = (v_ch > 218) & (s_ch < 38)
        mask[is_bright_sky & not_sure_fg] = cv2.GC_BGD

    # 执行 GrabCut 精细贴边
    bgd_m = np.zeros((1, 65), np.float64)
    fgd_m = np.zeros((1, 65), np.float64)
    cv2.grabCut(bgr, mask, None, bgd_m, fgd_m, 9, cv2.GC_INIT_WITH_MASK)

    fg_bin = np.where((mask == cv2.GC_FGD) | (mask == cv2.GC_PR_FGD), 255, 0).astype(np.uint8)
    fg_bin[is_green_leaf & not_sure_fg] = 0
    if bright_sky_bg:
        fg_bin[(v_ch > 228) & (s_ch < 32) & not_sure_fg] = 0

    # 形态学清理 + 保留最大前景主体 + 填充内部空洞
    fg_bin = cv2.morphologyEx(fg_bin, cv2.MORPH_OPEN, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (5, 5)))
    fg_bin = cv2.morphologyEx(fg_bin, cv2.MORPH_CLOSE, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (9, 9)))
    num_l, lbls, stats, _ = cv2.connectedComponentsWithStats(fg_bin, 8)
    if num_l > 1:
        largest = 1 + int(np.argmax(stats[1:, cv2.CC_STAT_AREA]))
        fg_bin = np.where(lbls == largest, 255, 0).astype(np.uint8)

    inv = cv2.bitwise_not(fg_bin)
    inv_ff = inv.copy()
    hm = np.zeros((h + 2, w + 2), dtype=np.uint8)
    for sx, sy in [(0, 0), (w - 1, 0), (0, h // 4), (w - 1, h // 4)]:
        if inv_ff[sy, sx] == 255:
            cv2.floodFill(inv_ff, hm, (sx, sy), 128)
    fg_bin[inv_ff == 255] = 255

    # 收缩 1px + 抗锯齿羽化
    fg_er = cv2.erode(fg_bin, np.ones((3, 3), np.uint8), iterations=1)
    alpha = cv2.GaussianBlur(fg_er.astype(np.float32) / 255.0, (5, 5), 1.15)
    alpha = np.clip((alpha - 0.12) / 0.78, 0.0, 1.0)

    # 边缘去绿溢
    edge = (alpha > 0.02) & (alpha < 0.96)
    rb_max = np.maximum(r_f, b_f)
    g_clean = np.where(edge & (g_f > rb_max), rb_max * 0.90 + g_f * 0.10, g_f)

    # 下边缘、极左右裁切缘与顶边接触点平滑羽化，消除生硬直边/视频黑边
    fade_b = 28
    alpha[h - fade_b:h, :] *= np.linspace(1.0, 0.0, fade_b, dtype=np.float32)[:, None]
    fade_lr = 20
    alpha[:, :fade_lr] *= np.linspace(0.0, 1.0, fade_lr, dtype=np.float32)[None, :]
    alpha[:, w - fade_lr:w] *= np.linspace(1.0, 0.0, fade_lr, dtype=np.float32)[None, :]
    # 去掉原视频顶部 4px 黑边并平滑顶缘
    alpha[:4, :] = 0.0
    fade_t = 10
    alpha[4:4 + fade_t, :] *= np.linspace(0.0, 1.0, fade_t, dtype=np.float32)[:, None]

    out = np.zeros((h, w, 4), dtype=np.uint8)
    out[:, :, 0] = np.clip(r_f, 0, 255).astype(np.uint8)
    out[:, :, 1] = np.clip(g_clean, 0, 255).astype(np.uint8)
    out[:, :, 2] = np.clip(b_f, 0, 255).astype(np.uint8)
    out[:, :, 3] = np.clip(alpha * 255.0, 0, 255).astype(np.uint8)

    final_img = _tight_square_rgba(out, out_size=384, pad_ratio=0.04)
    dst_path.parent.mkdir(parents=True, exist_ok=True)
    final_img.save(dst_path, format="PNG", optimize=True)
    _print_cutout_stats("CUTOUT", src_path.name, dst_path, final_img)
    _save_preview(dst_path, preview_name)


def main() -> int:
    for idx in range(1, 6):
        p = CARDS_DIR / f"新素材{idx}.png"
        if not p.exists():
            print(f"ERROR: Missing {p}")
            return 1

    # 1. 新素材1 -> S23 选卡图 (512×268)
    build_s23_card_art(CARDS_DIR / "新素材1.png", CARDS_DIR / "S23_CANT_OUTRUN_ME.png")

    # 2. 新素材2 -> 竞速对手透明抠图 (384×384)
    cutout_race_rival(CARDS_DIR / "新素材2.png", ART_DIR / "vfx_s23_race_rival.png")

    # 3. 新素材3 -> 买瓜突发开场人物抠图 (刘华强严肃问瓜)
    _cutout_liu_huaqiang_scene(
        src_path=CARDS_DIR / "新素材3.png",
        dst_path=ART_DIR / "vfx_evt_melon_start.png",
        preview_name="preview_melon_start.png",
        head_ellipse=((0.57, 0.38), (0.125, 0.30), -6.0),
        body_poly_norm=[
            (0.06, 0.80), (0.45, 0.72), (0.76, 0.65),
            (0.95, 0.70), (0.98, 0.99), (0.02, 0.99),
        ],
        pr_fg_polys_norm=[
            [(0.41, 0.02), (0.75, 0.02), (0.77, 0.58), (0.99, 0.60), (0.99, 0.99), (0.01, 0.99), (0.01, 0.68), (0.41, 0.66)],
        ],
        bg_polys_norm=[
            [(0.0, 0.0), (0.415, 0.0), (0.415, 0.66), (0.0, 0.66)],
            [(0.76, 0.0), (1.0, 0.0), (1.0, 0.57), (0.76, 0.57)],
        ],
        bright_sky_bg=False,
    )

    # 4. 新素材4 -> 切完5瓜胜利庆祝抠图 (刘华强爽朗大笑)
    _cutout_liu_huaqiang_scene(
        src_path=CARDS_DIR / "新素材4.png",
        dst_path=ART_DIR / "vfx_evt_melon_win.png",
        preview_name="preview_melon_win.png",
        head_ellipse=((0.56, 0.32), (0.145, 0.28), -8.0),
        body_poly_norm=[
            (0.05, 0.68), (0.40, 0.62), (0.74, 0.56),
            (0.96, 0.58), (0.98, 0.96), (0.02, 0.96),
        ],
        pr_fg_polys_norm=[
            [(0.38, 0.01), (0.76, 0.01), (0.78, 0.48), (0.99, 0.50), (0.99, 0.97), (0.01, 0.97), (0.01, 0.58), (0.38, 0.54)],
        ],
        bg_polys_norm=[
            [(0.0, 0.0), (0.385, 0.0), (0.385, 0.56), (0.0, 0.56)],
            [(0.77, 0.0), (1.0, 0.0), (1.0, 0.49), (0.77, 0.49)],
            # 去掉左下红字招牌 7885910 区域（位于肩上方左侧）
            [(0.20, 0.46), (0.42, 0.51), (0.42, 0.61), (0.20, 0.61)],
        ],
        bright_sky_bg=False,
    )

    # 5. 新素材5 -> 超时怒劈攻击角色抠图 (刘华强挥臂劈瓜)
    _cutout_liu_huaqiang_scene(
        src_path=CARDS_DIR / "新素材5.png",
        dst_path=ART_DIR / "vfx_evt_melon_attack.png",
        preview_name="preview_melon_attack.png",
        head_ellipse=((0.575, 0.355), (0.148, 0.265), -3.0),
        body_poly_norm=[
            (0.14, 0.38), (0.30, 0.42), (0.48, 0.62),
            (0.75, 0.66), (0.93, 0.78), (0.96, 0.99),
            (0.37, 0.99), (0.12, 0.62),
        ],
        pr_fg_polys_norm=[
            [(0.07, 0.27), (0.36, 0.30), (0.41, 0.08), (0.77, 0.08), (0.79, 0.60), (0.99, 0.70), (0.99, 0.99), (0.33, 0.99), (0.05, 0.60)],
        ],
        bg_polys_norm=[
            [(0.0, 0.0), (0.40, 0.0), (0.40, 0.27), (0.0, 0.27)],
            [(0.77, 0.0), (1.0, 0.0), (1.0, 0.66), (0.77, 0.66)],
            [(0.0, 0.64), (0.18, 0.68), (0.34, 0.80), (0.34, 1.0), (0.0, 1.0)],
        ],
        bright_sky_bg=True,
    )

    print("All 5 assets processed! Inspect previews in scratch/.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
