#!/usr/bin/env python
"""把 README 用的动图素材从 GIF 换成高画质 WebP + MP4。

GIF 只有 256 色，界面渐变与半透明玻璃糊成色带；动图 WebP 是 24 位色 + alpha，
同一段画面体积只有 GIF 的十分之一，GitHub README 里 `![](...webp)` 直接能播。
同时每个场景另出一份 H.264 MP4（无音轨），给 GitHub / 酷安 / 小红书当视频素材。

素材：app/build/promo-gif/frames/gif_*_NNN.png
输出：
    docs/images/v0150-<name>.webp     README 内嵌动图（480 宽）
    dist/video/clips/v0150-<name>.mp4 同场景 MP4（840×1800，原始帧尺寸）
"""
from __future__ import annotations

import glob
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
FRAMES = ROOT / 'app' / 'build' / 'promo-gif' / 'frames'
OUT_WEB = ROOT / 'docs' / 'images'
OUT_MP4 = ROOT / 'dist' / 'video' / 'clips'

# (前缀, 输出短名)
SCENES = [
    ('gif_color_', 'color'),
    ('gif_monthly_', 'monthly'),
    ('gif_archive_', 'archive'),
    ('gif_font_', 'font'),
    ('gif_xmas_', 'xmas'),
    ('gif_overlay_', 'overlay'),
]

FPS = 25


def run(cmd: list[str]) -> None:
    subprocess.run(cmd, check=True)


def main() -> int:
    OUT_MP4.mkdir(parents=True, exist_ok=True)
    for prefix, name in SCENES:
        files = sorted(glob.glob(str(FRAMES / f'{prefix}*.png')))
        if not files:
            sys.exit(f'没有帧：{FRAMES}/{prefix}*.png')
        src = str(FRAMES / f'{prefix}%03d.png')
        webp = OUT_WEB / f'v0150-{name}.webp'
        run(['ffmpeg', '-y', '-hide_banner', '-loglevel', 'error',
             '-framerate', str(FPS), '-i', src,
             '-vf', 'scale=480:-2:flags=lanczos',
             '-c:v', 'libwebp_anim', '-lossless', '0', '-q:v', '72',
             '-loop', '0', '-an', str(webp)])
        mp4 = OUT_MP4 / f'v0150-{name}.mp4'
        run(['ffmpeg', '-y', '-hide_banner', '-loglevel', 'error',
             '-framerate', str(FPS), '-i', src,
             '-vf', 'format=yuv420p',
             '-c:v', 'libx264', '-preset', 'slow', '-crf', '20',
             '-movflags', '+faststart', '-an', str(mp4)])
        print(f'{webp.relative_to(ROOT)}  {webp.stat().st_size // 1024} KB'
              f'   |   {mp4.relative_to(ROOT)}  {mp4.stat().st_size // 1024} KB')
    return 0


if __name__ == '__main__':
    sys.exit(main())
