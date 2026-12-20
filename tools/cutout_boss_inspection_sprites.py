#!/usr/bin/env python3
"""
高精度人物抠图工具：为「老板查岗（123木头人）」事件生成透明底前景图：
- 新素材1.png（绿幕皱眉凝视）-> assets/art/vfx_evt_boss_inspect_watch.png
- 新素材2.png（指镜狂吼抓包）-> assets/art/vfx_evt_boss_inspect_angry.png
"""
from pathlib import Path
import cv2
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
CARDS_DIR = ROOT / "assets" / "art" / "cards"
OUT_DIR = ROOT / "assets" / "art"


def _tight_square_rgba(rgba: np.ndarray, out_size: int = 384, pad_ratio: float = 0.04) -> Image.Image:
    alpha = rgba[:, :, 3]
    ys, xs = np.where(alpha > 16)
    if len(xs) == 0 or len(ys) == 0:
        return Image.fromarray(rgba, mode="RGBA").resize((out_size, out_size), Image.Resampling.LANCZOS)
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
    # 底部微对齐，让半身像自然坐落/悬浮
    ox = (out_size - nw) // 2
    oy = (out_size - nh) // 2
    canvas.paste(resized, (ox, oy), resized)
    return canvas


def cutout_watch_green_screen(src_path: Path, dst_path: Path) -> None:
    """绿幕人物高精度抠图 + 去绿边溢出抑制（Despill）。"""
    im = Image.open(src_path).convert("RGBA")
    arr = np.array(im, dtype=np.float32)
    r, g, b = arr[:, :, 0], arr[:, :, 1], arr[:, :, 2]

    # 1. 绿幕主色差检测：g 明显高于 max(r, b)
    rb_max = np.maximum(r, b)
    green_excess = g - rb_max

    # 同时结合 HSV 色相判断纯绿背景区
    bgr = cv2.cvtColor(arr[:, :, :3].astype(np.uint8), cv2.COLOR_RGB2BGR)
    hsv = cv2.cvtColor(bgr, cv2.COLOR_BGR2HSV)
    h, s, v = hsv[:, :, 0], hsv[:, :, 1], hsv[:, :, 2]
    is_green_hue = (h >= 38) & (h <= 92) & (s >= 65) & (v >= 55)

    # 边缘连通域：仅清除与图像左右/上边界连通的绿幕（绝不误伤人物内部）
    hard_bg = (is_green_hue & (green_excess > 24.0)) | (green_excess > 52.0)
    num_labels, labels = cv2.connectedComponents(hard_bg.astype(np.uint8))
    border_labels = set()
    border_labels.update(np.unique(labels[0, :]).tolist())
    border_labels.update(np.unique(labels[:, 0]).tolist())
    border_labels.update(np.unique(labels[:, -1]).tolist())
    border_labels.discard(0)

    bg_mask = np.isin(labels, list(border_labels))

    # 在连通绿幕边界外扩 5px 做软过渡，消除绿色锯齿
    dilated_bg = cv2.dilate(bg_mask.astype(np.uint8), np.ones((7, 7), np.uint8), iterations=1).astype(bool)
    soft_alpha = np.where(bg_mask, 0.0, 1.0).astype(np.float32)
    edge_band = dilated_bg & (~bg_mask)
    # 边缘带按 green_excess 平滑衰减透明度
    edge_t = np.clip((green_excess - 6.0) / 38.0, 0.0, 1.0)
    soft_alpha = np.where(edge_band, np.clip(1.0 - edge_t, 0.0, 1.0), soft_alpha)

    # 轻度羽化 0.8px 让轮廓柔顺
    soft_alpha = cv2.GaussianBlur(soft_alpha, (3, 3), 0.75)
    soft_alpha = np.where(bg_mask, 0.0, soft_alpha)

    # Despill：抑制残余绿光反射（把边缘带过高的 G 通道钳制到 max(R, B)）
    spill_zone = cv2.dilate(bg_mask.astype(np.uint8), np.ones((11, 11), np.uint8), iterations=1).astype(bool)
    g_despilled = np.where(spill_zone & (g > rb_max), rb_max * 0.96 + g * 0.04, g)

    # 去除极左侧肩膀外缘残留的小块黄褐贴纸角
    yellow_corner = (r > 95.0) & (g > 75.0) & (b < 85.0) & ((r + g) > b * 2.4)
    yellow_corner_zone = np.zeros(r.shape, dtype=bool)
    yellow_corner_zone[int(r.shape[0] * 0.54):int(r.shape[0] * 0.72), 0:int(r.shape[1] * 0.14)] = True
    soft_alpha = np.where(yellow_corner & yellow_corner_zone, 0.0, soft_alpha)

    # 底部 20px 柔和羽化过渡，让半身悬浮在角色上方时不生硬
    h_img = arr.shape[0]
    fade_h = 20
    fade_y = np.linspace(1.0, 0.0, fade_h, dtype=np.float32)
    soft_alpha[h_img - fade_h:h_img, :] *= fade_y[:, None]

    out = np.zeros_like(arr, dtype=np.uint8)
    out[:, :, 0] = np.clip(r, 0, 255).astype(np.uint8)
    out[:, :, 1] = np.clip(g_despilled, 0, 255).astype(np.uint8)
    out[:, :, 2] = np.clip(b, 0, 255).astype(np.uint8)
    out[:, :, 3] = np.clip(soft_alpha * 255.0, 0, 255).astype(np.uint8)

    # 仅保留最大人物前景连通域，清理零星噪点
    fg_bin = (out[:, :, 3] > 20).astype(np.uint8)
    n_fg, fg_labels, stats, _ = cv2.connectedComponentsWithStats(fg_bin)
    if n_fg > 1:
        largest = 1 + int(np.argmax(stats[1:, cv2.CC_STAT_AREA]))
        keep = fg_labels == largest
        out[:, :, 3] = np.where(keep, out[:, :, 3], 0)

    final_img = _tight_square_rgba(out, out_size=384, pad_ratio=0.04)
    final_img.save(dst_path)
    print(f"Saved {dst_path} ({final_img.size})")


def cutout_angry_grabcut(src_path: Path, dst_path: Path) -> None:
    """复杂粉灰百叶窗背景人物（头部 + 前伸指人手指 + 肩部白衣）高精度 GrabCut 抠图。"""
    im = Image.open(src_path).convert("RGB")
    rgb = np.array(im, dtype=np.uint8)
    bgr = cv2.cvtColor(rgb, cv2.COLOR_RGB2BGR)
    h, w = bgr.shape[:2]

    # 初始化 trimap（先全标可能背景，再平滑标记确定背景与前景，不切伤头顶与手部圆弧）
    mask = np.full((h, w), cv2.GC_PR_BGD, dtype=np.uint8)

    # 确定背景仅放在明显远离头部/手指的外角与品红百叶窗条纹
    mask[0:int(h * 0.28), 0:int(w * 0.14)] = cv2.GC_BGD
    mask[0:int(h * 0.12), 0:int(w * 0.20)] = cv2.GC_BGD
    mask[0:int(h * 0.62), int(w * 0.91):w] = cv2.GC_BGD
    mask[0:int(h * 0.16), int(w * 0.85):w] = cv2.GC_BGD
    r_f = rgb[:, :, 0].astype(np.float32)
    g_f = rgb[:, :, 1].astype(np.float32)
    b_f = rgb[:, :, 2].astype(np.float32)
    pink_blinds = (r_f - g_f > 26.0) & (b_f - g_f > 16.0) & (b_f > 120.0)
    face_protect = np.zeros((h, w), dtype=bool)
    cv2.ellipse(face_protect.view(np.uint8), (int(w * 0.55), int(h * 0.42)), (int(w * 0.34), int(h * 0.39)), 0, 0, 360, 1, -1)
    mask[pink_blinds & (~face_protect)] = cv2.GC_BGD

    # 可能前景：完整包容头发/头顶、脸部、伸出的指人手与双肩白衣
    cv2.ellipse(mask, (int(w * 0.55), int(h * 0.42)), (int(w * 0.36), int(h * 0.43)), 0, 0, 360, int(cv2.GC_PR_FGD), -1)
    mask[int(h * 0.68):h, 0:w] = cv2.GC_PR_FGD
    cv2.ellipse(mask, (int(w * 0.14), int(h * 0.72)), (int(w * 0.24), int(h * 0.30)), -12, 0, 360, int(cv2.GC_PR_FGD), -1)
    # 恢复明显百叶窗区域为确定背景（不覆盖脸部保护区）
    mask[0:int(h * 0.28), 0:int(w * 0.14)] = cv2.GC_BGD
    mask[0:int(h * 0.62), int(w * 0.91):w] = cv2.GC_BGD
    mask[pink_blinds & (~face_protect)] = cv2.GC_BGD

    # 确定前景核心种子：人脸中心 + 头顶发际内芯 + 指人手心 + 脖颈 + 右下白衣
    cv2.ellipse(mask, (int(w * 0.55), int(h * 0.42)), (int(w * 0.24), int(h * 0.31)), 0, 0, 360, int(cv2.GC_FGD), -1)
    cv2.ellipse(mask, (int(w * 0.56), int(h * 0.86)), (int(w * 0.20), int(h * 0.13)), 0, 0, 360, int(cv2.GC_FGD), -1)
    cv2.ellipse(mask, (int(w * 0.16), int(h * 0.78)), (int(w * 0.14), int(h * 0.18)), -12, 0, 360, int(cv2.GC_FGD), -1)
    cv2.ellipse(mask, (int(w * 0.24), int(h * 0.60)), (int(w * 0.10), int(h * 0.08)), -18, 0, 360, int(cv2.GC_FGD), -1)
    mask[int(h * 0.82):h, int(w * 0.84):w] = cv2.GC_FGD

    bgd_model = np.zeros((1, 65), np.float64)
    fgd_model = np.zeros((1, 65), np.float64)
    cv2.grabCut(bgr, mask, None, bgd_model, fgd_model, 7, cv2.GC_INIT_WITH_MASK)

    fg_mask = np.where((mask == cv2.GC_FGD) | (mask == cv2.GC_PR_FGD), 1, 0).astype(np.uint8)

    # 清理外围孤立噪点，只保留最大主体连通块并填补主体内部微小孔洞
    n_lbl, lbls, stats, _ = cv2.connectedComponentsWithStats(fg_mask)
    if n_lbl > 1:
        largest = 1 + int(np.argmax(stats[1:, cv2.CC_STAT_AREA]))
        fg_mask = (lbls == largest).astype(np.uint8)

    # 形态学闭运算填补手指/脸内小缺口，再轻微腐蚀1px去掉边缘粉灰边
    fg_mask = cv2.morphologyEx(fg_mask, cv2.MORPH_CLOSE, np.ones((5, 5), np.uint8))
    # 柔和抗锯齿边缘 + 轻微缩边去掉边缘粉灰边
    fg_mask = cv2.erode(fg_mask, np.ones((3, 3), np.uint8), iterations=1)
    alpha = cv2.GaussianBlur(fg_mask.astype(np.float32), (5, 5), 1.1)
    alpha = np.clip((alpha - 0.10) / 0.80, 0.0, 1.0)
    # 底部 18px 柔和羽化过渡，让抓包暴怒特写自然融合画面
    fade_h = 18
    fade_y = np.linspace(1.0, 0.0, fade_h, dtype=np.float32)
    alpha[h - fade_h:h, :] *= fade_y[:, None]

    out = np.zeros((h, w, 4), dtype=np.uint8)
    out[:, :, :3] = rgb
    out[:, :, 3] = np.clip(alpha * 255.0, 0, 255).astype(np.uint8)

    final_img = _tight_square_rgba(out, out_size=384, pad_ratio=0.04)
    final_img.save(dst_path)
    print(f"Saved {dst_path} ({final_img.size})")


def make_checkered_preview(src_png: Path, preview_png: Path) -> None:
    """在深紫/灰棋盘格底上合成预览图以便肉眼检查透明边缘质量。"""
    fg = Image.open(src_png).convert("RGBA")
    w, h = fg.size
    bg = Image.new("RGBA", (w, h), (30, 34, 48, 255))
    arr = np.array(bg)
    yy, xx = np.indices((h, w))
    checker = ((xx // 16) + (yy // 16)) % 2 == 0
    arr[checker] = [56, 62, 82, 255]
    bg = Image.fromarray(arr, mode="RGBA")
    comp = Image.alpha_composite(bg, fg)
    comp.save(preview_png)


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    watch_out = OUT_DIR / "vfx_evt_boss_inspect_watch.png"
    angry_out = OUT_DIR / "vfx_evt_boss_inspect_angry.png"
    cutout_watch_green_screen(CARDS_DIR / "新素材1.png", watch_out)
    cutout_angry_grabcut(CARDS_DIR / "新素材2.png", angry_out)

    scratch = Path(r"C:\Users\俞波\.gemini\antigravity\brain\07fa69e5-07eb-4c53-a848-d81c777fc867\scratch")
    scratch.mkdir(parents=True, exist_ok=True)
    make_checkered_preview(watch_out, scratch / "preview_boss_watch.png")
    make_checkered_preview(angry_out, scratch / "preview_boss_angry.png")
    print("Previews generated in scratch.")


if __name__ == "__main__":
    main()
