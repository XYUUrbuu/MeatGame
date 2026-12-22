#!/usr/bin/env python3
"""
高清卡通赛璐璐西瓜精灵抠图与劈开半瓜素材生成脚本：
- 输入：纯白底高清赛璐璐大西瓜原图
- 输出 1：assets/art/vfx_evt_melon_prop.png（256×256 RGBA 透明底整瓜，保留内部高光与墨线）
- 输出 2：assets/art/vfx_evt_melon_half.png（256×256 RGBA 透明底鲜红多汁半瓜切面，供劈瓜飞溅特效）
"""
from __future__ import annotations

from pathlib import Path
import cv2
import numpy as np
from PIL import Image, ImageDraw


ROOT = Path(__file__).resolve().parent.parent
ART_DIR = ROOT / "assets" / "art"
SCRATCH_DIR = Path(r"C:\Users\俞波\.gemini\antigravity\brain\07fa69e5-07eb-4c53-a848-d81c777fc867\scratch")
SRC_WATERMELON = Path(r"C:\Users\俞波\.gemini\antigravity\brain\07fa69e5-07eb-4c53-a848-d81c777fc867\watermelon_sprite_1797932994945.jpg")


def _tight_square(rgba: np.ndarray, out_size: int = 256, pad_ratio: float = 0.05) -> Image.Image:
    alpha = rgba[:, :, 3]
    ys, xs = np.where(alpha > 16)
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


def _save_preview(src_png: Path, preview_name: str) -> None:
    fg = Image.open(src_png).convert("RGBA")
    w, h = fg.size
    bg = Image.new("RGBA", (w, h), (26, 30, 44, 255))
    arr = np.array(bg)
    yy, xx = np.indices((h, w))
    checker = ((xx // 16) + (yy // 16)) % 2 == 0
    arr[checker] = [56, 62, 84, 255]
    comp = Image.alpha_composite(Image.fromarray(arr, mode="RGBA"), fg)
    SCRATCH_DIR.mkdir(parents=True, exist_ok=True)
    comp.save(SCRATCH_DIR / preview_name)


def build_whole_watermelon(src: Path, dst: Path) -> Image.Image:
    im = Image.open(src).convert("RGB")
    rgb = np.array(im, dtype=np.uint8)
    h, w = rgb.shape[:2]

    # 识别外部纯白背景并通过四角连通洪泛，确保西瓜内部的白色高光 100% 保留！
    r_f = rgb[:, :, 0].astype(np.float32)
    g_f = rgb[:, :, 1].astype(np.float32)
    b_f = rgb[:, :, 2].astype(np.float32)
    is_white = (r_f > 236.0) & (g_f > 236.0) & (b_f > 236.0) & (np.abs(r_f - g_f) < 16.0) & (np.abs(g_f - b_f) < 16.0)

    ff = (is_white.astype(np.uint8) * 255)
    ff_mask = np.zeros((h + 2, w + 2), dtype=np.uint8)
    for sx, sy in [(0, 0), (w - 1, 0), (0, h - 1), (w - 1, h - 1)]:
        if ff[sy, sx] == 255:
            cv2.floodFill(ff, ff_mask, (sx, sy), 128)
    outer_bg = ff == 128
    # 清除右上角卷曲瓜藤小圆环内部封闭的纯白背景孔洞（绝不触及左下瓜身白高光）
    yy_g, xx_g = np.indices((h, w))
    stem_loop_hole = is_white & (yy_g < int(h * 0.26)) & (xx_g > int(w * 0.58))
    outer_bg = outer_bg | stem_loop_hole

    # 稍微膨胀外背景 1px 并柔和抗锯齿，同时对贴边白色抗锯齿像素执行去白边加深（与深墨线自然融合）
    fg_u8 = (~outer_bg).astype(np.uint8) * 255
    fg_u8 = cv2.erode(fg_u8, np.ones((3, 3), np.uint8), iterations=1)
    alpha = cv2.GaussianBlur(fg_u8.astype(np.float32) / 255.0, (5, 5), 1.0)
    alpha = np.clip((alpha - 0.12) / 0.78, 0.0, 1.0)

    # 边缘去白雾（把外缘半透明亮灰拉回墨线深绿色）
    edge = (alpha > 0.02) & (alpha < 0.96)
    luma = 0.299 * r_f + 0.587 * g_f + 0.114 * b_f
    white_halo = edge & (luma > 130.0)
    r_clean = np.where(white_halo, 24.0, r_f)
    g_clean = np.where(white_halo, 44.0, g_f)
    b_clean = np.where(white_halo, 26.0, b_f)

    rgba = np.zeros((h, w, 4), dtype=np.uint8)
    rgba[:, :, 0] = np.clip(r_clean, 0, 255).astype(np.uint8)
    rgba[:, :, 1] = np.clip(g_clean, 0, 255).astype(np.uint8)
    rgba[:, :, 2] = np.clip(b_clean, 0, 255).astype(np.uint8)
    rgba[:, :, 3] = np.clip(alpha * 255.0, 0, 255).astype(np.uint8)

    final_whole = _tight_square(rgba, out_size=256, pad_ratio=0.045)
    dst.parent.mkdir(parents=True, exist_ok=True)
    final_whole.save(dst, format="PNG", optimize=True)

    arr = np.array(final_whole)
    tr = float(np.count_nonzero(arr[:, :, 3] < 20)) / float(256 * 256)
    op = float(np.count_nonzero(arr[:, :, 3] > 200)) / float(256 * 256)
    print(f"[WHOLE] -> {dst.relative_to(ROOT)} (256x256) | trans={tr*100:.1f}% opaque={op*100:.1f}%")
    _save_preview(dst, "preview_watermelon_whole.png")
    return final_whole


def build_sliced_half_watermelon(whole_256: Image.Image, dst: Path) -> None:
    """用 2× 超采样绘制与整瓜赛璐璐画风一致的晶莹多汁月牙半瓜切面（翠绿外皮 + 淡青内皮 + 鲜红多汁瓜瓤 + 水滴黑籽 + 高光）。"""
    S = 512
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img, "RGBA")

    cx, cy = S // 2, int(S * 0.36)
    rx, ry = 216, 212

    # 1. 粗深墨绿外轮廓 + 翠绿外瓜皮
    draw.pieslice([cx - rx - 12, cy - ry - 12, cx + rx + 12, cy + ry + 12], start=0, end=180, fill=(16, 40, 20, 255))
    draw.pieslice([cx - rx, cy - ry, cx + rx, cy + ry], start=0, end=180, fill=(46, 162, 68, 255))

    # 外皮锯齿深绿条纹
    for ang_deg in [18, 52, 90, 128, 162]:
        rad = np.deg2rad(ang_deg)
        px = cx + int(np.cos(rad) * (rx - 10))
        py = cy + int(np.sin(rad) * (ry - 10))
        draw.ellipse([px - 16, py - 12, px + 16, py + 12], fill=(20, 86, 34, 255))

    # 2. 乳白淡青内皮层
    rx_w, ry_w = rx - 22, ry - 22
    draw.pieslice([cx - rx_w, cy - ry_w, cx + rx_w, cy + ry_w], start=0, end=180, fill=(224, 248, 200, 255))

    # 3. 层次分明的鲜红多汁瓜瓤（全不透明叠色，绝不打穿 alpha）
    rx_r, ry_r = rx - 38, ry - 38
    draw.pieslice([cx - rx_r, cy - ry_r, cx + rx_r, cy + ry_r], start=0, end=180, fill=(224, 36, 54, 255))
    draw.pieslice([cx - rx_r + 14, cy - ry_r + 8, cx + rx_r - 14, cy + ry_r - 22], start=0, end=180, fill=(252, 64, 78, 255))
    draw.pieslice([cx - 118, cy - 82, cx + 76, cy + 98], start=10, end=168, fill=(255, 106, 116, 255))

    # 顶部整齐的切口边缘描线 + 清新水光反光条
    draw.line([cx - rx - 10, cy, cx + rx + 10, cy], fill=(16, 40, 20, 255), width=11)
    draw.line([cx - rx_r + 12, cy + 10, cx + rx_r - 12, cy + 10], fill=(255, 204, 208, 255), width=6)

    # 4. 扇形自然排列的晶莹水滴黑西瓜籽（带白色高光）
    seed_specs = [
        (cx - 110, cy + 44),
        (cx - 70, cy + 92),
        (cx - 16, cy + 120),
        (cx + 42, cy + 114),
        (cx + 96, cy + 78),
        (cx + 120, cy + 36),
        (cx - 42, cy + 48),
        (cx + 18, cy + 56),
        (cx + 68, cy + 42),
    ]
    for sx, sy in seed_specs:
        draw.ellipse([sx - 8, sy - 12, sx + 8, sy + 12], fill=(28, 16, 20, 255))
        draw.ellipse([sx - 4, sy - 8, sx + 1, sy - 2], fill=(255, 245, 245, 225))

    final_half = img.resize((256, 256), Image.Resampling.LANCZOS)
    dst.parent.mkdir(parents=True, exist_ok=True)
    final_half.save(dst, format="PNG", optimize=True)
    print(f"[HALF]  -> {dst.relative_to(ROOT)} (256x256)")
    _save_preview(dst, "preview_watermelon_half.png")


def main() -> int:
    if not SRC_WATERMELON.exists():
        print(f"ERROR: Missing {SRC_WATERMELON}")
        return 1
    whole = build_whole_watermelon(SRC_WATERMELON, ART_DIR / "vfx_evt_melon_prop.png")
    build_sliced_half_watermelon(whole, ART_DIR / "vfx_evt_melon_half.png")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
