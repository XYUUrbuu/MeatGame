#!/usr/bin/env python3
"""MeatGame · Gemini API 多模态创意工坊 CLI（官方 google-genai >= 3.5.0 Interactions API）。

依赖安装：
    pip install -U google-genai pydantic

环境变量：
    set GEMINI_API_KEY=your_api_key_here   (Windows CMD)
    $env:GEMINI_API_KEY="your_api_key_here" (PowerShell)

常用命令示例：
  1. 用 Nano Banana 2.1 一键生成升级梗图卡面并直接落盘到 assets/art/cards/：
     python tools/gemini_meme_studio.py card --id S11_BUG_STORM --prompt "赛博打工人召唤代码暴雨与蓝色死机闪电"

  2. 用 Gemini 3.8 Flash TTS 一键生成 24kHz 中文 Boss 嘲讽语音到 assets/audio/：
     python tools/gemini_meme_studio.py voice --name sfx_boss_taunt_ddl --text "都凌晨三点了，需求改完没有？" --voice Puck --style "sarcastic cyber boss"

  3. 用 Gemini 4 Hydrogen 结构化头脑风暴 3 个新肉鸽梗遗物/绝技蓝图：
     python tools/gemini_meme_studio.py brainstorm --theme "双十一抢购与摸鱼"
"""

from __future__ import annotations

import argparse
import base64
import json
import os
import sys
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent
CARDS_DIR = REPO_ROOT / "assets" / "art" / "cards"
AUDIO_DIR = REPO_ROOT / "assets" / "audio"


def _require_genai_client():
    if not os.environ.get("GEMINI_API_KEY", "").strip():
        print("[ERROR] 未检测到环境变量 GEMINI_API_KEY，请先设置后再运行。", file=sys.stderr)
        sys.exit(2)
    try:
        from google import genai
    except ImportError:
        print("[ERROR] 缺少官方 SDK，请先执行: pip install -U google-genai", file=sys.stderr)
        sys.exit(2)
    return genai.Client()


def cmd_card(args: argparse.Namespace) -> None:
    """使用 gemini-nano-banana-2.1 生成高饱和日漫赛博梗图卡面并落盘。"""
    client = _require_genai_client()
    full_prompt = (
        "Vibrant Japanese cyber-anime arcade roguelike skill card illustration, "
        "bold dark ink outlines, high-contrast neon cyan and magenta rim lighting, "
        "clean readable central focal subject, no text or watermarks: "
        f"{args.prompt}"
    )
    interaction = client.interactions.create(
        model="gemini-nano-banana-2.1",
        input=full_prompt,
        store=False,
        response_format={
            "type": "image",
            "aspect_ratio": args.aspect_ratio,
            "image_size": "1K",
        },
    )
    img = interaction.output_image
    if img is None or not getattr(img, "data", None):
        print("[ERROR] Gemini 未返回图像数据，请检查提示词或配额。", file=sys.stderr)
        sys.exit(1)

    CARDS_DIR.mkdir(parents=True, exist_ok=True)
    ext = ".jpg" if "jpeg" in (img.mime_type or "").lower() else ".png"
    out_path = CARDS_DIR / f"{args.id}{ext}"
    out_path.write_bytes(base64.b64decode(img.data))
    print(f"[OK] 梗图卡面已生成并热接入游戏：{out_path}")


def cmd_voice(args: argparse.Namespace) -> None:
    """使用 gemini-3.8-flash-tts 生成带表演情绪的 24kHz WAV 语音。"""
    client = _require_genai_client()
    interaction = client.interactions.create(
        model="gemini-3.8-flash-tts",
        input=[
            {
                "type": "user_input",
                "content": [
                    {
                        "type": "text",
                        "text": args.text,
                        "annotations": [
                            {
                                "type": "speech_metadata",
                                "style": args.style,
                            }
                        ],
                    }
                ],
            }
        ],
        response_format={"type": "audio"},
        generation_config={"speech_config": [{"voice": args.voice}]},
        store=False,
    )
    audio = interaction.output_audio
    if audio is None or not getattr(audio, "data", None):
        print("[ERROR] Gemini TTS 未返回音频数据。", file=sys.stderr)
        sys.exit(1)

    AUDIO_DIR.mkdir(parents=True, exist_ok=True)
    out_path = AUDIO_DIR / f"{args.name}.wav"
    out_path.write_bytes(base64.b64decode(audio.data))
    print(f"[OK] 24kHz WAV 语音已生成：{out_path}")


def cmd_brainstorm(args: argparse.Namespace) -> None:
    """使用 gemini-4-hydrogen 结构化输出 3 个新梗遗物/绝技企划蓝图。"""
    client = _require_genai_client()
    schema = {
        "type": "object",
        "properties": {
            "ideas": {
                "type": "array",
                "items": {
                    "type": "object",
                    "properties": {
                        "id": {"type": "string", "description": "例如 S11_XXX 或 R23_XXX"},
                        "display_name": {"type": "string"},
                        "rarity": {"type": "integer", "description": "1=稀有, 2=史诗, 3=传说"},
                        "mechanic": {"type": "string"},
                        "vfx_pitch": {"type": "string"},
                        "description_bbcode": {"type": "string"},
                        "evolution_preview": {"type": "string"},
                    },
                    "required": [
                        "id",
                        "display_name",
                        "rarity",
                        "mechanic",
                        "vfx_pitch",
                        "description_bbcode",
                        "evolution_preview",
                    ],
                },
            }
        },
        "required": ["ideas"],
    }
    interaction = client.interactions.create(
        model="gemini-4-hydrogen",
        system_instruction=(
            "你是《次元暴走：梗王肉鸽》（Godot 4 2D 日漫赛博幸存者肉鸽）主策划。"
            "请围绕给定主题设计 3 个机制新颖、HDR 特效华丽的中文梗遗物或绝技。"
        ),
        input=f"主题：「{args.theme}」。输出严格符合 JSON Schema。",
        store=False,
        response_format={
            "type": "text",
            "mime_type": "application/json",
            "schema": schema,
        },
    )
    data = json.loads(interaction.output_text or "{}")
    print(json.dumps(data, ensure_ascii=False, indent=2))


def main() -> None:
    parser = argparse.ArgumentParser(description="MeatGame Gemini API 多模态创意工坊 CLI")
    sub = parser.add_subparsers(dest="command", required=True)

    p_card = sub.add_parser("card", help="用 Nano Banana 2.1 生成升级卡面并保存至 assets/art/cards/")
    p_card.add_argument("--id", required=True, help="卡牌 ID，如 S07_BLACK_HOLE_EXCEL 或 S11_BUG_STORM")
    p_card.add_argument("--prompt", required=True, help="中文或英文画面创意描述")
    p_card.add_argument("--aspect-ratio", default="4:3", help="画面比例（默认 4:3）")
    p_card.set_defaults(func=cmd_card)

    p_voice = sub.add_parser("voice", help="用 Gemini 3.8 Flash TTS 生成 Boss 嘲讽/技能语音 WAV")
    p_voice.add_argument("--name", required=True, help="输出文件名（不含 .wav）")
    p_voice.add_argument("--text", required=True, help="台词文本")
    p_voice.add_argument("--voice", default="Puck", help="音色名（如 Kore / Puck / Fenrir / Aoede）")
    p_voice.add_argument("--style", default="energetic anime boss, dramatic and humorous", help="演绎风格提示")
    p_voice.set_defaults(func=cmd_voice)

    p_brain = sub.add_parser("brainstorm", help="用 Gemini 4 Hydrogen 结构化头脑风暴新技能/遗物蓝图")
    p_brain.add_argument("--theme", required=True, help="脑洞主题")
    p_brain.set_defaults(func=cmd_brainstorm)

    args = parser.parse_args()
    args.func(args)


if __name__ == "__main__":
    main()
