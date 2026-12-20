# 给功能演示视频配 AI 口播（Microsoft Edge 的在线 TTS，中文音色，不要 key）。
#
#   python scripts/make_promo_voice.py                 # 默认云希（v0.14.0 定的）
#   python scripts/make_promo_voice.py --all           # 三个音色都出，够对比
#   python scripts/make_promo_voice.py --voice zh-CN-YunjianNeural
#   python scripts/make_promo_voice.py --list          # 看有哪些中文音色
#
# 依赖：pip install edge-tts（本机已装）；网络要能连 Microsoft 的 TTS 接口。
# 成片：dist/video/daoban-shiftassistantpro-v<版本>-demo-1080x1920-<音色>.mp4
#   —— 画面直接 copy，只多一条音轨；无 BGM（见文件末尾）。
#
# 为什么用 edge-tts：免费、不要 API key、中文音色接近商用（云希 / 云健 / 晓晓），
# 而 Azure 要订阅、火山/阿里云要实名和计费、GPT-SoVITS 一类本地模型要 GPU 和几十 GB。
# 代价是它走 Edge「大声朗读」的公开接口，不保证长期可用 —— 换引擎只改 `_synth`。
import asyncio
import json
import re
import subprocess
import sys
from pathlib import Path

import edge_tts

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / 'scripts'))

from make_promo_video import FPS, SCENES, _frame_count  # noqa: E402

VIDEO_DIR = ROOT / 'dist' / 'video'
WORK = ROOT / 'app' / 'build' / 'promo-video' / 'voice'

INTRO = 2.0
OUTRO = 3.0  # make_promo_video.py 的 --outro 默认值；改它要两处一起改

# 口播稿：键是场次名，值是 [(相对本场开头的秒数, 文本)]。
#
# 写的时候按「每秒约 4.2 个汉字」估，每条再留 0.7 秒尾音。**故意比字幕短**：
# 字幕回答「现在看的是哪一项」，口播回答「为什么这件事值得看」，
# 两边一模一样的话，听着像在朗读页面。
VOICEOVER = {
    's1_calendar': [(0.35, '这个月怎么倒，一眼看完。')],
    's8_templates': [(0.25, '二十种倒班方式，挑一个最像的。')],
    's2_stats': [(0.35, '上了多少小时，它自己算。')],
    's3_stats_year': [(0.25, '出勤表还能导成 CSV。')],
    's4_alarm': [(0.25, '闹钟跟着排班自己走。')],
    's5_ringing': [(0.25, '锁屏、后台都会顶上来。')],
    # 「锁屏、后台都会顶上来」比它那一场（3.0s）长，尾音会压进待办那场，
    # 所以这一条推到 0.95s 再说，别和上一句叠在一起。
    's6_todos': [(0.95, '交班开会，按班次自动出现。')],
    's7_override': [(0.35, '长按拖一段，就换好班了。')],
    's9_font': [(0.35, '字号四档，日历当场重排。')],
    's10_additional': [(0.25, '主业之外，还能再排一套班。')],
    's11_christmas': [(0.25, '圣诞外观，支持者专属。')],
}
OUTRO_LINE = '无账号，无广告，纯本地。'

VOICES = {
    'yunxi': ('zh-CN-YunxiNeural', '云希 · 男声，阳光'),
    'yunjian': ('zh-CN-YunjianNeural', '云健 · 男声，有力'),
    'xiaoxiao': ('zh-CN-XiaoxiaoNeural', '晓晓 · 女声，温和'),
}


def _probe(path):
    out = subprocess.run(
        ['ffprobe', '-v', 'error', '-show_entries', 'format=duration',
         '-of', 'default=nw=1:nk=1', str(path)],
        capture_output=True, text=True, check=True)
    return float(out.stdout.strip())


def _version():
    text = (ROOT / 'app' / 'pubspec.yaml').read_text(encoding='utf-8')
    m = re.search(r'^version:\s*([0-9]+\.[0-9]+\.[0-9]+)', text, re.M)
    return m.group(1) if m else 'dev'


def _speech_end(path):
    """音频里人声结束的秒数（edge-tts 每条末尾会带 0.5~0.9s 静音，不算进时长）。"""
    out = subprocess.run(
        ['ffmpeg', '-hide_banner', '-i', str(path), '-af',
         'silencedetect=noise=-45dB:d=0.15', '-f', 'null', '-'],
        capture_output=True, text=True, errors='replace')
    dur = _probe(path)
    starts, ends = [], []
    for line in out.stderr.splitlines():
        if 'silence_start:' in line:
            starts.append(float(line.split('silence_start:')[1].split()[0]))
        elif 'silence_end:' in line:
            ends.append(float(line.split('silence_end:')[1].split()[0]))
    # 末尾那段静音才是尾巴：它要么没有 silence_end，要么在文件结尾才结束
    if len(starts) > len(ends):
        return max(0.0, starts[-1])
    if starts and ends and abs(ends[-1] - dur) < 0.06 and ends[-1] - starts[-1] >= 0.15:
        return max(0.0, starts[-1])
    return dur


def _synth(text, voice, out):
    async def run():
        await edge_tts.Communicate(text, voice).save(str(out))
    asyncio.run(run())


def timeline():
    """每场戏在成片里的起点（秒）。必须与 make_promo_video.py 的拼片顺序一致。"""
    t = INTRO
    starts = {}
    for scene, _ in SCENES:
        starts[scene] = t
        t += _frame_count(scene) / FPS
    return starts, t + OUTRO


def _clips(voice_key, voice_id):
    """[(开始秒, 音频路径, 文本)]；op 时按文本合成并缓存。"""
    clips = []
    starts, total = timeline()
    for scene, lines in VOICEOVER.items():
        if scene not in starts:
            raise SystemExit(f'口播稿有、时间线没有的场次：{scene}')
        for i, (off, text) in enumerate(lines):
            path = WORK / voice_key / f'{scene}_{i}.mp3'
            path.parent.mkdir(parents=True, exist_ok=True)
            if not path.exists():
                _synth(text, voice_id, path)
            clips.append((starts[scene] + off, path, text))
    outro = WORK / voice_key / 'outro.mp3'
    if not outro.exists():
        _synth(OUTRO_LINE, voice_id, outro)
    # 片尾句贴着片尾卡开头说（旧版写死 40.9s，加场次后会错位）
    clips.append((total - OUTRO + 0.1, outro, OUTRO_LINE))
    clips.sort(key=lambda c: c[0])
    return clips, total


def build(voice_key, voice_id, total):
    # 重新合成前先让 _clips 把缺的音频补齐；这里只报时间轴冲突
    clips, _ = _clips(voice_key, voice_id)
    prev_end = 0.0
    for start, path, text in clips:
        end = start + _speech_end(path)
        flag = ' ⚠️ 压到下一句' if start < prev_end - 0.05 else ''
        if end > total + 0.3:
            flag += f' ⚠️ 超出成片结尾 {end - total:.2f}s'
        print(f'  {start:6.2f}s → {end:6.2f}s  {text}{flag}')
        prev_end = end


def mix(voice_key, voice_id, video, total):
    clips, _ = _clips(voice_key, voice_id)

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

    # 响度归一（-14 LUFS / 峰值 ≤ -1 dBTP，平台通用目标）分两步：
    # 先把人声混成临时 wav，再用 loudnorm 的「实测值 + 单遍」模式只做一次线性增益。
    # 不能把 loudnorm 直接挂在 amix 后面 —— 它拿不到完整时长，会退化成动态压缩，
    # 实测只到 -17 LUFS。
    raw = WORK / voice_key / '_mix.wav'
    subprocess.run(['ffmpeg', '-y', '-v', 'error', *inputs,
                    '-filter_complex', chain, '-map', '[a]',
                    '-ac', '2', '-ar', '48000', '-c:a', 'pcm_s16le', str(raw)],
                   check=True)
    m = subprocess.run(['ffmpeg', '-hide_banner', '-nostdin', '-i', str(raw),
                        '-af', 'loudnorm=I=-14:TP=-1:LRA=11:print_format=json',
                        '-f', 'null', '-'],
                       capture_output=True, text=True, errors='replace', check=True)
    info = json.loads(re.search(r'\{[^{}]*"input_i"[^{}]*\}', m.stderr, re.S).group(0))
    af = ('loudnorm=I=-14:TP=-1:LRA=11'
          f":measured_I={info['input_i']}:measured_TP={info['input_tp']}"
          f":measured_LRA={info['input_lra']}:measured_thresh={info['input_thresh']}"
          f":offset={info['target_offset']}:linear=true,aresample=48000")

    out = VIDEO_DIR / f'{video.stem}-{voice_key}.mp4'
    # 用 -t 把成片锁在画面长度：-shortest 会把片尾卡按最后一句截断，
    # 不用它又会在人声尾巴比画面长时多出一截定格。画面长度说了算。
    vdur = _probe(video)
    subprocess.run(['ffmpeg', '-y', '-v', 'error', '-i', str(video), '-i', str(raw),
                    '-af', af,
                    '-map', '0:v', '-map', '1:a',
                    '-c:v', 'copy', '-c:a', 'aac', '-b:a', '192k', '-ac', '2', '-ar', '48000',
                    '-t', f'{vdur:.3f}',
                    '-movflags', '+faststart', str(out)],
                   check=True)
    raw.unlink(missing_ok=True)
    return out


def main():
    if '--list' in sys.argv:
        for k, (vid, desc) in VOICES.items():
            print(f'{k:10s} {vid:26s} {desc}')
        return

    version = _version()
    video = VIDEO_DIR / f'daoban-shiftassistantpro-v{version}-demo-1080x1920.mp4'
    if not video.exists():
        sys.exit(f'找不到成片：{video}，先跑 python scripts/make_promo_video.py')

    _, total = timeline()

    # 默认只出**定稿那一个音色**（v0.14.0 用户选了云希）。早先默认出全部三条，
    # 结果每次重跑都顺手把已经删掉的两条又生成回来。要看全部加 --all。
    picks = {'yunxi': VOICES['yunxi']}
    if '--all' in sys.argv:
        picks = VOICES
    if '--voice' in sys.argv:
        key = sys.argv[sys.argv.index('--voice') + 1]
        if key not in VOICES:
            sys.exit(f'没有这个音色：{key}（--list 看全部）')
        picks = {key: VOICES[key]}

    print(f'成片 {video.name}  {total:.1f}s')
    for key, (vid, desc) in picks.items():
        print(f'\n== {desc}（{vid}）')
        build(key, vid, total)
        out = mix(key, vid, video, total)
        print(f'→ {out.relative_to(ROOT)}  '
              f'{out.stat().st_size / 1024 / 1024:.1f} MB')


if __name__ == '__main__':
    main()
