#!/usr/bin/env python
"""把工装逐帧渲染出来的 PNG 做成 Android Motion Photo（实况图 / Live Photo）。

验证过的格式（小米 HyperOS 相册、小红书「实况图」、酷安 App 选图页均识别）：
    SOI + Exif APP1 + JFIF APP0 + XMP APP1 + 其余 JPEG 段 + 扫描数据 + MP4
XMP 用 GCamera: 属性形式写 MotionPhoto=1，Container:Directory 里 Primary
不带 Length/Padding，MotionPhoto 带 Item:Length=<MP4 字节数>。
文件名必须形如 `*MP.jpg`（MVIMG_..._MP.jpg）。

用法：
    python scripts/make_live_photos.py --raw   # dist/live/raw/MVIMG_..._MP.jpg（840×1800 原屏）
    python scripts/make_live_photos.py --xhs   # dist/xhs/v0150/live/..._MP.jpg（3:4 卡片）
    python scripts/make_live_photos.py --all

素材：
    app/build/promo-gif/frames/gif_*_NNN.png   （flutter test tool/promo/render_promo_gifs_test.dart）
"""
from __future__ import annotations

import argparse
import glob
import io
import shutil
import struct
import subprocess
import sys
import tempfile
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / 'scripts'))

from make_promo_images import ACCENT, ACCENT_D, _font, _gradient  # noqa: E402

FRAMES = ROOT / 'app' / 'build' / 'promo-gif' / 'frames'
OUT_RAW = ROOT / 'dist' / 'live' / 'raw'
OUT_XHS = ROOT / 'dist' / 'xhs' / 'v0150' / 'live'

DATE_TAG = '20261219'
DT = '2026:12:19 22:00:00'

# (前缀, 输出短名, 封面帧号) —— 封面帧挑交互完成后的那一帧，第一眼就能看出效果。
RAW_SCENES = [
    ('gif_color_', 'color', 62),
    ('gif_monthly_', 'monthly', 70),
    ('gif_archive_', 'archive', 72),
    ('gif_font_', 'font', 100),
    ('gif_xmas_', 'xmas', 40),
    ('gif_overlay_', 'overlay', 90),
]

# 小红书 3:4 实况图卡片：(前缀, 输出名, 标题, 封面帧号)
XHS_LIVE = [
    ('gif_overlay_', '10-additional', '附加排班：主业之外再加一套', 90),
    ('gif_xmas_', '11-christmas', '圣诞外观，支持者专属', 40),
    ('gif_font_', '12-font', '字号四档，App 自己管', 100),
]


def _exif_app1(dt: str = DT) -> bytes:
    """IFD0: Make / Model / Orientation / Software / DateTime（小端 TIFF）。"""
    tags = [
        (0x010F, b'Xiaomi\x00', 2),
        (0x0110, b'25102RKBEC\x00', 2),
        (0x0112, None, 3),
        (0x0131, b'HyperOS\x00', 2),
        (0x0132, dt.encode('ascii') + b'\x00', 2),
    ]
    entries = []
    data = b''
    base = 8 + 2 + 12 * len(tags) + 4
    for tag, val, typ in tags:
        if val is None:
            entries.append(struct.pack('<HHII', tag, typ, 1, 1))
        elif len(val) <= 4:
            entries.append(struct.pack('<HHI', tag, typ, len(val)) + val.ljust(4, b'\x00'))
        else:
            entries.append(struct.pack('<HHII', tag, typ, len(val), base + len(data)))
            data += val
    tiff = b'II*\x00' + struct.pack('<I', 8)
    tiff += struct.pack('<H', len(tags)) + b''.join(entries) + struct.pack('<I', 0) + data
    return b'Exif\x00\x00' + tiff


def _xmp_app1(video_len: int) -> bytes:
    xml = (
        '<x:xmpmeta xmlns:x="adobe:ns:meta/" x:xmptk="Adobe XMP Core 6.0.6">'
        '<rdf:RDF xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#">'
        '<rdf:Description rdf:about="" '
        'xmlns:GCamera="http://ns.google.com/photos/1.0/camera/" '
        'xmlns:Container="http://ns.google.com/photos/1.0/container/" '
        'xmlns:Item="http://ns.google.com/photos/1.0/container/item/" '
        'GCamera:MotionPhoto="1" '
        'GCamera:MotionPhotoPresentationTimestampUs="0" '
        'GCamera:MotionPhotoVersion="1">'
        '<Container:Directory><rdf:Seq>'
        '<rdf:li rdf:parseType="Resource">'
        '<Container:Item Item:Mime="image/jpeg" Item:Semantic="Primary"/>'
        '</rdf:li>'
        '<rdf:li rdf:parseType="Resource">'
        f'<Container:Item Item:Length="{video_len}" Item:Mime="video/mp4" '
        'Item:Padding="0" Item:Semantic="MotionPhoto"/>'
        '</rdf:li>'
        '</rdf:Seq></Container:Directory></rdf:Description>'
        '</rdf:RDF></x:xmpmeta>'
    ).encode('utf-8')
    return b'http://ns.adobe.com/xap/1.0/\x00' + xml


def _jpeg_meta(img: Image.Image, video_len: int) -> bytes:
    """Pillow 只负责编码 + 量化表；Exif/JFIF/XMP 段按验证过的顺序重排。"""
    buf = io.BytesIO()
    img.convert('RGB').save(buf, format='JPEG', quality=93, subsampling=0)
    raw = buf.getvalue()
    assert raw[:2] == b'\xff\xd8'
    # 拆出 JFIF APP0 与其余（从 DQT 起到图像数据结束）。
    i = 2
    jfif = b''
    rest_start = None
    while i < len(raw):
        if raw[i] != 0xFF:
            break
        m = raw[i + 1]
        if m == 0xDA:
            rest_start = i
            break
        l = struct.unpack('>H', raw[i + 2:i + 4])[0]
        seg = raw[i:i + 2 + l]
        if m == 0xE0 and seg[4:9] == b'JFIF\x00':
            jfif = seg[4:]  # 只留 payload（JFIF\0…），重建时统一补 marker + 长度
        else:
            rest_start = i
            break
        i += 2 + l
    if rest_start is None:
        rest_start = i
    out = bytearray(b'\xff\xd8')
    for marker, seg in ((b'\xff\xe1', _exif_app1()), (b'\xff\xe0', jfif),
                        (b'\xff\xe1', _xmp_app1(video_len))):
        if not seg:
            continue
        out += marker + struct.pack('>H', len(seg) + 2) + seg
    out += raw[rest_start:]
    return bytes(out)


def encode_mp4(frames: list[Path], out: Path, fps: int = 25, crf: int = 18) -> bytes:
    with tempfile.TemporaryDirectory() as td:
        for i, p in enumerate(frames):
            shutil.copyfile(p, Path(td) / f'{i:05d}{p.suffix}')
        cmd = [
            'ffmpeg', '-y', '-hide_banner', '-loglevel', 'error',
            '-framerate', str(fps),
            '-i', str(Path(td) / f'%05d{frames[0].suffix}'),
            '-c:v', 'libx264', '-preset', 'slow', '-crf', str(crf),
            '-pix_fmt', 'yuv420p', '-movflags', '+faststart',
            '-an', str(out),
        ]
        subprocess.run(cmd, check=True)
    return out.read_bytes()


def _frames(prefix: str) -> list[Path]:
    files = sorted(Path(p) for p in glob.glob(str(FRAMES / f'{prefix}*.png')))
    if not files:
        raise SystemExit(f'没有帧：{FRAMES}/{prefix}*.png（先跑 flutter test tool/promo/render_promo_gifs_test.dart）')
    return files


def build_raw(prefix: str, name: str, cover_index: int) -> Path:
    files = _frames(prefix)
    OUT_RAW.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as td:
        video = encode_mp4(files, Path(td) / 'm.mp4')
    cover = Image.open(files[min(cover_index, len(files) - 1)])
    jpeg = _jpeg_meta(cover, len(video))
    out = OUT_RAW / f'MVIMG_{DATE_TAG}_{name}_MP.jpg'
    out.write_bytes(jpeg + video)
    print(f'{out.relative_to(ROOT)}  cover={len(jpeg)}B video={len(video)}B total={out.stat().st_size}B')
    return out


# ---------------------------------------------------------------------------
# 小红书 3:4 卡片实况图
# ---------------------------------------------------------------------------

XW, XH = 1080, 1440
SOFT = (216, 221, 255)
BODY = (22, 23, 28)


def _fit(d, text, max_w, start):
    size = start
    while size > 40:
        f = _font('msyhbd.ttc', size)
        if d.textlength(text, font=f) <= max_w:
            return f
        size -= 2
    return _font('msyhbd.ttc', 40)


class _PhoneSlot:
    """把「带机身外框 + 投影」的固定几何算一次，之后每帧只换屏幕内容。"""

    def __init__(self, width: int, screen_size: tuple[int, int]):
        w, h = screen_size
        scale = width / w
        self.sw = width
        self.sh = round(h * scale)
        self.bezel = max(8, round(width * 0.035))
        self.radius = round(width * 0.115)
        W = self.sw + self.bezel * 2
        H = self.sh + self.bezel * 2
        self.pad = round(W * 0.10)
        cw, ch = W + self.pad * 2, H + self.pad * 2
        body = Image.new('RGBA', (W, H), BODY + (255,))
        body.putalpha(self._mask(W, H, self.radius + self.bezel))
        # 固定底：投影 + 机身
        self.base = Image.new('RGBA', (cw, ch), (0, 0, 0, 0))
        sh = Image.new('L', (cw, ch), 0)
        sh.paste(body.getchannel('A'), (self.pad, self.pad + round(H * 0.02)))
        from PIL import ImageFilter
        sh = sh.filter(ImageFilter.GaussianBlur(round(W * 0.045)))
        layer = Image.new('RGBA', (cw, ch), (0, 0, 0, 0))
        layer.putalpha(sh.point(lambda v: int(v * 0.34)))
        self.base.alpha_composite(layer)
        self.base.alpha_composite(body, (self.pad, self.pad))
        # 屏幕遮罩（按缩放后的尺寸）
        self.screen_mask = self._mask(self.sw, self.sh, self.radius)
        self.cw, self.ch = cw, ch
        self.body_x, self.body_y = self.pad + self.bezel, self.pad + self.bezel

    @staticmethod
    def _mask(w, h, r):
        m = Image.new('L', (w, h), 0)
        ImageDraw.Draw(m).rounded_rectangle((0, 0, w - 1, h - 1), radius=r, fill=255)
        return m

    def compose(self, frame: Image.Image) -> Image.Image:
        canvas = self.base.copy()
        shot = frame.convert('RGB').resize((self.sw, self.sh), Image.LANCZOS).convert('RGBA')
        shot.putalpha(self.screen_mask)
        canvas.alpha_composite(shot, (self.body_x, self.body_y))
        return canvas


def _layout_bg(headline: str) -> Image.Image:
    img = _gradient(XW, XH, ACCENT, ACCENT_D)
    d = ImageDraw.Draw(img)
    f = _fit(d, headline, XW - 140, 68)
    d.text(((XW - d.textlength(headline, font=f)) / 2, 92), headline, font=f, fill=(255, 255, 255))
    return img


def build_xhs_live(prefix: str, name: str, headline: str, cover_index: int) -> Path:
    files = _frames(prefix)
    first = Image.open(files[0])
    slot = _PhoneSlot(470, first.size)
    max_h = XH - 290
    k = 1.0
    if slot.ch > max_h:
        k = max_h / slot.ch
    pw, ph = round(slot.cw * k), round(slot.ch * k)
    y = max(XH - 60 - ph, 230)
    x = (XW - pw) // 2
    bg = _layout_bg(headline)

    def render(frame_path: Path) -> Image.Image:
        img = bg.copy()
        phone = slot.compose(Image.open(frame_path))
        if k != 1.0:
            phone = phone.resize((pw, ph), Image.LANCZOS)
        img.alpha_composite(phone, (x, y))
        return img

    OUT_XHS.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as td:
        tdp = Path(td)
        for i, fp in enumerate(files):
            render(fp).convert('RGB').save(tdp / f'{i:05d}.png')
        video = encode_mp4(sorted(tdp.glob('*.png')), tdp / 'm.mp4', fps=25, crf=19)
    cover = render(files[min(cover_index, len(files) - 1)]).convert('RGB')
    jpeg = _jpeg_meta(cover, len(video))
    out = OUT_XHS / f'MVIMG_{DATE_TAG}_xhs_{name}_MP.jpg'
    out.write_bytes(jpeg + video)
    print(f'{out.relative_to(ROOT)}  cover={len(jpeg)}B video={len(video)}B total={out.stat().st_size}B')
    return out


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument('--raw', action='store_true')
    ap.add_argument('--xhs', action='store_true')
    ap.add_argument('--all', action='store_true')
    a = ap.parse_args()
    if not (a.raw or a.xhs or a.all):
        ap.print_help()
        return 1
    if a.raw or a.all:
        for prefix, name, cover in RAW_SCENES:
            build_raw(prefix, name, cover)
    if a.xhs or a.all:
        for prefix, name, headline, cover in XHS_LIVE:
            build_xhs_live(prefix, name, headline, cover)
    return 0


if __name__ == '__main__':
    os_exit = main()
    sys.exit(os_exit)
