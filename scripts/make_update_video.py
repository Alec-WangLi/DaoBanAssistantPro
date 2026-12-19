#!/usr/bin/env python
"""拼一支**版本更新视频**（抖音 / 小红书）—— 只讲这一版新增了什么。

与 make_promo_video.py 的分工：那个是「App 能干什么」的完整演示（52 秒）；
这支是「vX.Y.Z 更新了什么」的短版（约 21 秒），片头写版本号，片尾列出
其余更新点。同样**无音轨**（BGM 用户上传时自己配），1080×1920 30fps。

用法：
    python scripts/make_update_video.py
输出：
    dist/video/daoban-shiftassistantpro-v<版本>-update-1080x1920.mp4
"""
from __future__ import annotations

import re
import shutil
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / 'scripts'))

import make_promo_video as mpv  # noqa: E402


def _gradient(w, h, c1, c2):
    ys, xs = np.mgrid[0:h, 0:w]
    t = np.clip(xs / max(1, w - 1) * 0.6 + ys / max(1, h - 1) * 0.4, 0, 1)
    arr = np.zeros((h, w, 3), np.float64)
    for i in range(3):
        arr[:, :, i] = c1[i] + (c2[i] - c1[i]) * t
    return Image.fromarray(arr.astype(np.uint8), 'RGB')


def _center(d, text, font, y, fill):
    d.text(((mpv.W - d.textlength(text, font=font)) / 2, y), text, font=font, fill=fill)


def intro_card(version: str) -> Image.Image:
    img = _gradient(mpv.W, mpv.H, mpv.ACCENT, mpv.ACCENT_D)
    d = ImageDraw.Draw(img)
    _center(d, '倒班助手 Pro', mpv._font('msyhbd.ttc', 76), 360, mpv.SOFT)
    _center(d, f'v{version}', mpv._font('msyhbd.ttc', 190), 470, mpv.WHITE)
    _center(d, '正式版 · 更新了什么', mpv._font('msyhbd.ttc', 92), 740, mpv.WHITE)
    _center(d, '31 个测试版的更新，一次归纳', mpv._font('msyh.ttc', 54), 890, mpv.SOFT)
    _center(d, '4 个亮点，往下看', mpv._font('msyh.ttc', 46), 990, (186, 194, 255))
    return img


def outro_card() -> Image.Image:
    img = _gradient(mpv.W, mpv.H, mpv.ACCENT_D, mpv.ACCENT)
    d = ImageDraw.Draw(img)
    _center(d, 'v0.15.0 还更新了', mpv._font('msyhbd.ttc', 88), 230, mpv.WHITE)
    lines = [
        '附加排班与临时班次',
        '班次闹钟自定义标题 / 锚点 / 渐响',
        '圣诞外观：雪檐、挂件、夜景贺卡',
        '外观设置收成一页，字号四档',
        '法定节假日补到 2027 年',
        '六行月份整屏 · 特大字号不裁',
        '备注蓝点 · 月历小组件相邻月淡出',
    ]
    f = mpv._font('msyh.ttc', 50)
    y = 420
    for line in lines:
        _center(d, line, f, y, mpv.SOFT)
        y += 96
    _center(d, 'GitHub / 酷安 搜索：倒班助手Pro', mpv._font('msyh.ttc', 50), 1270, mpv.WHITE)
    _center(d, '仅支持 Android 8.0 及以上', mpv._font('msyh.ttc', 42), 1370, (186, 194, 255))
    return img


SCENES = [
    ('s10_additional', '① 附加排班'),
    ('s11_christmas', '② 圣诞外观'),
    ('s9_font', '③ 外观设置与字号'),
    ('s4_alarm', '④ 班次闹钟'),
]

CAPTIONS = dict(mpv.SCENE_CAPTIONS)
CAPTIONS['s4_alarm'] = [
    (0.2, 1.9, '自定义标题，按班次区分'),
    (2.1, 3.8, '固定 / 上班前 / 下班后三种锚点'),
]


def _version() -> str:
    text = (ROOT / 'app' / 'pubspec.yaml').read_text(encoding='utf-8')
    m = re.search(r'^version:\s*([0-9]+\.[0-9]+\.[0-9]+)', text, re.M)
    return m.group(1) if m else 'dev'


def main() -> int:
    if not shutil.which('ffmpeg'):
        sys.exit('找不到 ffmpeg')
    version = _version()
    work = mpv.WORK
    segs = work / 'update-segments'
    cards = work / 'update-cards'
    segs.mkdir(parents=True, exist_ok=True)
    cards.mkdir(parents=True, exist_ok=True)
    mpv.OUT_DIR.mkdir(parents=True, exist_ok=True)

    mpv.SCENE_TITLES = {k: v for k, v in SCENES}
    mpv.SCENE_CAPTIONS = CAPTIONS

    parts: list[Path] = []
    intro = intro_card(version)
    intro.save(cards / 'intro.png')
    mpv._encode_image(cards / 'intro.png', 2.4, segs / '00_intro.mp4')
    parts.append(segs / '00_intro.mp4')
    total = 2.4
    for idx, (scene, title) in enumerate(SCENES, start=1):
        out = segs / f'{idx:02d}_{scene}.mp4'
        mpv._encode_frames(scene, out, captions=True)
        parts.append(out)
        secs = mpv._frame_count(scene) / mpv.FPS
        total += secs
        print(f'  {scene:14s} {mpv._frame_count(scene):5d} 帧  {secs:5.2f}s  {title}')
    outro = outro_card()
    outro.save(cards / 'outro.png')
    mpv._encode_image(cards / 'outro.png', 3.4, segs / '99_outro.mp4')
    parts.append(segs / '99_outro.mp4')
    total += 3.4

    lst = segs / 'concat.txt'
    lst.write_text(''.join(f"file '{p.as_posix()}'\n" for p in parts), encoding='utf-8')
    out = mpv.OUT_DIR / f'daoban-shiftassistantpro-v{version}-update-1080x1920.mp4'
    mpv._ffmpeg('-f', 'concat', '-safe', '0', '-i', str(lst),
                '-c', 'copy', '-movflags', '+faststart', str(out))
    print(f'\n{out.relative_to(ROOT)}  {total:.1f}s  '
          f'{out.stat().st_size / 1024 / 1024:.1f} MB  无音轨')
    return 0


if __name__ == '__main__':
    sys.exit(main())
