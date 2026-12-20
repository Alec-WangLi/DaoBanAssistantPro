# 给「版本更新视频」配 AI 口播（edge-tts，默认云希；BGM 用户后期自己加）。
#
#   python scripts/make_update_voice.py
#   python scripts/make_update_voice.py --voice zh-CN-XiaoxiaoNeural
#
# 输入：dist/video/daoban-shiftassistantpro-v<版本>-update-1080x1920.mp4
# 输出：dist/video/daoban-shiftassistantpro-v<版本>-update-1080x1920-yunxi.mp4
#
# 时间轴必须与 make_update_video.py 一致（INTRO=3.0 / OUTRO=4.2，场次顺序）。
# 改场次时长或顺序时，两处一起改。
import asyncio
import json
import re
import subprocess
import sys
from pathlib import Path

import edge_tts

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / 'scripts'))

from make_promo_video import FPS, _frame_count  # noqa: E402
from make_promo_voice import VOICES, _probe, _speech_end  # noqa: E402

VIDEO_DIR = ROOT / 'dist' / 'video'
WORK = ROOT / 'app' / 'build' / 'promo-video' / 'voice-update'

INTRO = 3.0
OUTRO = 4.2
SCENES = ['s10_additional', 's11_christmas', 's9_font', 's4_alarm']

# 与 make_update_video.py 的字幕错开：字幕报「是什么」，口播补「什么时候用得上」。
VOICEOVER = {
    's10_additional': [(0.62, '附加排班：主业之外再排一套。')],
    's11_christmas': [(0.30, '圣诞外观，支持者专属。')],
    's9_font': [(0.30, '外观设置收成一页，字号四档随意切。')],
    's4_alarm': [(0.30, '班次闹钟能起名，提醒时间也能挑。')],
}
INTRO_LINE = (0.25, 'v0.15.0 更新了什么？')
OUTRO_LINE = (0.35, '无账号，无广告，纯本地。')


def _version():
    text = (ROOT / 'app' / 'pubspec.yaml').read_text(encoding='utf-8')
    m = re.search(r'^version:\s*([0-9]+\.[0-9]+\.[0-9]+)', text, re.M)
    return m.group(1) if m else 'dev'


def timeline():
    t = INTRO
    starts = {}
    for scene in SCENES:
        starts[scene] = t
        t += _frame_count(scene) / FPS
    return starts, t + OUTRO


def _synth(text, voice_id, out):
    async def run():
        await edge_tts.Communicate(text, voice_id).save(str(out))
    asyncio.run(run())


def _clips(voice_key, voice_id, total):
    clips = []
    intro = WORK / voice_key / 'intro.mp3'
    intro.parent.mkdir(parents=True, exist_ok=True)
    if not intro.exists():
        _synth(INTRO_LINE[1], voice_id, intro)
    clips.append((INTRO_LINE[0], intro, INTRO_LINE[1]))

    starts, _ = timeline()
    for scene, lines in VOICEOVER.items():
        for i, (off, text) in enumerate(lines):
            path = WORK / voice_key / f'{scene}_{i}.mp3'
            if not path.exists():
                _synth(text, voice_id, path)
            clips.append((starts[scene] + off, path, text))

    outro = WORK / voice_key / 'outro.mp3'
    if not outro.exists():
        _synth(OUTRO_LINE[1], voice_id, outro)
    clips.append((total - OUTRO + OUTRO_LINE[0], outro, OUTRO_LINE[1]))
    clips.sort(key=lambda c: c[0])
    return clips


def report(clips, total):
    prev_end = 0.0
    for start, path, text in clips:
        end = start + _speech_end(path)
        flag = ' ⚠️ 压到下一句' if start < prev_end - 0.05 else ''
        if end > total + 0.3:
            flag += f' ⚠️ 超出成片结尾 {end - total:.2f}s'
        print(f'  {start:6.2f}s → {end:6.2f}s  {text}{flag}')
        prev_end = end


def mix(clips, video, out):
    inputs = ['-i', str(video)]
    for _, p, _ in clips:
        inputs += ['-i', str(p)]
    parts, labels = [], []
    for idx, (start, _, _) in enumerate(clips, start=1):
        ms = int(round(start * 1000))
        parts.append(f'[{idx}:a]adelay={ms}|{ms},volume=1.0[a{idx}]')
        labels.append(f'[a{idx}]')
    chain = ';'.join(parts) + ';' + ''.join(labels) + \
        f'amix=inputs={len(labels)}:normalize=0[a]'
    # 响度归一：先混成 wav 拿 loudnorm 实测值，再单遍线性增益到 -14 LUFS（见 make_promo_voice.mix）
    raw = out.parent / '_update_mix.wav'
    subprocess.run(['ffmpeg', '-y', '-v', 'error', *inputs,
                    '-filter_complex', chain, '-map', '[a]',
                    '-ac', '2', '-ar', '48000', '-c:a', 'pcm_s16le', str(raw)], check=True)
    m = subprocess.run(['ffmpeg', '-hide_banner', '-nostdin', '-i', str(raw),
                        '-af', 'loudnorm=I=-14:TP=-1:LRA=11:print_format=json',
                        '-f', 'null', '-'],
                       capture_output=True, text=True, errors='replace', check=True)
    info = json.loads(re.search(r'\{[^{}]*"input_i"[^{}]*\}', m.stderr, re.S).group(0))
    af = ('loudnorm=I=-14:TP=-1:LRA=11'
          f":measured_I={info['input_i']}:measured_TP={info['input_tp']}"
          f":measured_LRA={info['input_lra']}:measured_thresh={info['input_thresh']}"
          f":offset={info['target_offset']}:linear=true,aresample=48000")
    vdur = _probe(video)
    subprocess.run(['ffmpeg', '-y', '-v', 'error', '-i', str(video), '-i', str(raw),
                    '-af', af,
                    '-map', '0:v', '-map', '1:a',
                    '-c:v', 'copy', '-c:a', 'aac', '-b:a', '192k', '-ac', '2', '-ar', '48000',
                    '-t', f'{vdur:.3f}',
                    '-movflags', '+faststart', str(out)], check=True)
    raw.unlink(missing_ok=True)


def main():
    if '--list' in sys.argv:
        for k, (vid, desc) in VOICES.items():
            print(f'{k:10s} {vid:26s} {desc}')
        return
    version = _version()
    video = VIDEO_DIR / f'daoban-shiftassistantpro-v{version}-update-1080x1920.mp4'
    if not video.exists():
        sys.exit(f'找不到成片：{video}，先跑 python scripts/make_update_video.py')

    key = 'yunxi'
    if '--voice' in sys.argv:
        key = sys.argv[sys.argv.index('--voice') + 1]
    if key not in VOICES:
        sys.exit(f'没有这个音色：{key}')
    voice_id, desc = VOICES[key]

    _, total = timeline()
    clips = _clips(key, voice_id, total)
    print(f'成片 {video.name}  {total:.1f}s  口播 {desc}（{voice_id}）')
    report(clips, total)
    out = VIDEO_DIR / f'{video.stem}-{key}.mp4'
    mix(clips, video, out)
    print(f'→ {out.relative_to(ROOT)}  {out.stat().st_size / 1024 / 1024:.1f} MB')


if __name__ == '__main__':
    main()
