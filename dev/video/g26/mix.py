#!/usr/bin/env python3
"""Final cut of the street-update promo: gameplay recorded by Godot (raw.avi) + voice-over + the game's own music + subtitle cards.
usage: python3 dev/video/g26/mix.py [vertical|wide|both]     (env WORK, default /tmp/tn_video/g26)
needs in $WORK: raw.avi, record.log (the 'SEG n start frame N' lines; optional segN.avi + segN.log replace one re-recorded shot), durs.json, vo1..N.mp3, caps/cap1..N.png top.png foot.png
Outputs $WORK/TokyoNeon-street-vertical.mp4 (1080x1920, TikTok / Shorts) and $WORK/TokyoNeon-street-wide.mp4 (1920x1080, YouTube / itch)."""
import json, os, re, subprocess, sys
W = os.environ.get('WORK', '/tmp/tn_video/g26'); HERE = os.path.dirname(os.path.abspath(__file__))
MUSIC = os.path.abspath(os.path.join(HERE, '../../../godot/music/neon.ogg'))
FPS = 30.0
mode = sys.argv[1] if len(sys.argv) > 1 else 'both'
durs = json.load(open(W + '/durs.json')); n = len(durs); total = sum(durs)
def run(*a):
    print('$', ' '.join(a)[:200]); subprocess.run(a, check=True)

def seg_frames(logfile):
    return {int(a): int(b) for a, b in re.findall(r'SEG (\d+) start frame (\d+)', open(logfile, encoding='utf-8', errors='ignore').read())}
base = seg_frames(W + '/record.log')
over = {}                                   # shots re-recorded on their own: $WORK/segN.avi + segN.log
for f in sorted(os.listdir(W)):
    m = re.fullmatch(r'seg(\d+)\.avi', f)
    if m and os.path.exists(f'{W}/seg{m.group(1)}.log'): over[int(m.group(1))] = (f'{W}/{f}', seg_frames(f'{W}/seg{m.group(1)}.log')[int(m.group(1))])
SRC = W + '/raw.avi'; start = base[1] / FPS
if True:   # always splice by the logged frame numbers (a shot can run longer than its voice line): raw.avi + the re-recorded shots
    ins = ['-i', SRC] + sum([['-i', v[0]] for v in over.values()], []); idx = {k: j + 1 for j, k in enumerate(over)}
    fl = []
    for i in range(1, n + 1):
        nf = int(round(durs[i - 1] * FPS)); src, f0 = (idx[i], over[i][1]) if i in over else (0, base[i])
        fl.append(f'[{src}:v]trim=start_frame={f0}:end_frame={f0 + nf},setpts=PTS-STARTPTS[p{i}]')
    fl.append(''.join(f'[p{i}]' for i in range(1, n + 1)) + f'concat=n={n}:v=1:a=0[j]')
    run('ffmpeg', '-v', 'error', '-y', *ins, '-filter_complex', ';'.join(fl), '-map', '[j]', '-c:v', 'mjpeg', '-q:v', '2', W + '/joined.avi')
    SRC = W + '/joined.avi'; start = 0.0
starts = [sum(durs[:i]) for i in range(n)]

# ---- audio: music bed ducked under the voice
ins = ['-stream_loop', '-1', '-i', MUSIC]; fl = []
for i in range(n):
    ins += ['-i', f'{W}/vo{i+1}.mp3']; ms = int((starts[i] + .35) * 1000)
    fl.append(f'[{i+1}]aresample=44100,adelay={ms}|{ms},apad[v{i}]')
fl.append(''.join(f'[v{i}]' for i in range(n)) + f'amix=inputs={n}:normalize=0:duration=longest,volume=1.5,atrim=0:{total:.2f},asplit[vo][sc]')
fl.append(f'[0]aresample=44100,atrim=0:{total:.2f},volume=0.42[m];[m][sc]sidechaincompress=threshold=0.03:ratio=8:attack=20:release=400[md]')
fl.append(f'[md][vo]amix=inputs=2:normalize=0:duration=first,afade=t=in:st=0:d=0.6,afade=t=out:st={total-1.6:.2f}:d=1.6,alimiter=limit=0.95[out]')
run('ffmpeg', '-v', 'error', '-y', *ins, '-filter_complex', ';'.join(fl), '-map', '[out]', '-c:a', 'aac', '-b:a', '192k', W + '/mix.m4a')

def build(kind):
    out = f'{W}/TokyoNeon-street-{kind}.mp4'
    caps = [f'{W}/caps/cap{i+1}.png' for i in range(n)]
    ins = ['-ss', f'{start:.3f}', '-t', f'{total:.3f}', '-i', SRC]
    for c in caps: ins += ['-i', c]
    ins += ['-i', W + '/caps/top.png', '-i', W + '/caps/foot.png', '-i', W + '/mix.m4a']
    ia = 1 + n + 2  # audio input index
    if kind == 'vertical':
        # gameplay: the whole 16:9 frame; menus / results: zoom in on the panel so the text stays readable on a phone
        win = f'between(t,{starts[1]+0.45:.2f},{starts[2]:.2f})+between(t,{starts[5]+4.9:.2f},{starts[6]:.2f})'
        f = ['[0:v]fps=30,split=3[a][b][c]',
             '[a]scale=1080:1920:force_original_aspect_ratio=increase,crop=1080:1920,boxblur=28:6,eq=brightness=0.03:saturation=1.4:contrast=1.1[bg]',
             '[b]scale=1080:608:flags=lanczos[fg]',
             '[c]crop=780:700:250:0,scale=960:862:flags=lanczos[pz]',
             f"[bg][fg]overlay=0:520:enable='not(gt({win},0))'[v0a]",
             f"[v0a][pz]overlay=60:340:enable='gt({win},0)'[v0]"]
        pos = '(W-w)/2:1235'; top = f'[{1+n}:v]scale=640:-1[tp];[vc][tp]overlay=(W-w)/2:170[vt]'; foot = f'[{2+n}:v]scale=720:-1[ft];[vt][ft]overlay=(W-w)/2:1745[vf]'
        scale_cap = ''
    else:
        f = ['[0:v]fps=30,scale=1920:1080:flags=lanczos[v0]']
        pos = '(W-w)/2:H-h-34'; top = ''; foot = ''
        scale_cap = ',scale=iw*0.92:-1'
    last = 'v0'
    for i in range(n):
        f.append(f'[{1+i}:v]format=rgba{scale_cap}[c{i}]')
        a, b = starts[i] + .15, starts[i] + durs[i] - .1
        f.append(f"[{last}][c{i}]overlay={pos}:enable='between(t,{a:.2f},{b:.2f})'[o{i}]"); last = f'o{i}'
    if kind == 'vertical':
        f.append(f'[{last}]null[vc]'); f.append(top); f.append(foot); last = 'vf'
    f.append(f'[{last}]fade=t=in:st=0:d=0.4,fade=t=out:st={total-0.8:.2f}:d=0.8,format=yuv420p[vout]')
    run('ffmpeg', '-v', 'error', '-y', *ins, '-filter_complex', ';'.join(f), '-map', '[vout]', '-map', f'{ia}:a',
        '-c:v', 'libx264', '-preset', 'slow', '-crf', '21', '-maxrate', '8M', '-bufsize', '16M', '-c:a', 'copy', '-shortest', '-movflags', '+faststart', out)
    print('video', out, round(os.path.getsize(out) / 1e6, 1), 'MB', round(total, 1), 's')

if mode in ('vertical', 'both'): build('vertical')
if mode in ('wide', 'both'): build('wide')
