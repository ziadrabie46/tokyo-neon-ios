#!/usr/bin/env python3
"""Promo video for an update: Egyptian Arabic voice-over + scenes recorded inside the game + the game's music.
usage: python3 dev/video/make.py dev/video/<name> [vo|music|cap|prev|mix|all] [out.mp4]
<name>/script.json : {"vertical":true, "voice":"ar-EG-ShakirNeural", "lines":["…one line per shot…"], "pad":[…optional seconds after each line…]}
<name>/shots.js    : module.exports={vertical, save, chips, shots:D=>[[D[0],"setup()", "setup2()?"],…]} (one shot per line; see v30/shots.js)
Needs: Game served on :8791 (cd Game && python3 -m http.server 8791) after python3 dev/gen_tests.py, edge-tts (pip install edge-tts),
and the host speech.platform.bing.com allowed in the environment. Work files go to $WORK (default /tmp/tn_video/<name>)."""
import json,os,subprocess,sys,time
D=os.path.abspath(sys.argv[1]);step=sys.argv[2] if len(sys.argv)>2 else 'all';NAME=os.path.basename(D)
W=os.environ.get('WORK','/tmp/tn_video/'+NAME);os.makedirs(W,exist_ok=True);K=os.path.dirname(os.path.abspath(__file__))
S=json.load(open(D+'/script.json'));L=S['lines']
def run(*a,**k):print('$',' '.join(a)[:160]);subprocess.run(a,check=True,**k)
def dur(f):return float(subprocess.run(['ffprobe','-v','error','-show_entries','format=duration','-of','csv=p=0',f],capture_output=True,text=True).stdout)
if step in('vo','all'):
    env=dict(os.environ,SSL_CERT_FILE=os.environ.get('SSL_CERT_FILE','/root/.ccr/ca-bundle.crt'))
    for i,l in enumerate(L):
        for k in range(6):
            if k:time.sleep(5*k)
            a=['edge-tts','--voice',S.get('voice','ar-EG-ShakirNeural'),'--rate',S.get('rate','+4%'),'--text',l,'--write-media',f'{W}/vo{i+1}.mp3']
            if os.environ.get('HTTPS_PROXY'):a[1:1]=['--proxy',os.environ['HTTPS_PROXY']]
            if subprocess.run(a,env=env,stderr=subprocess.DEVNULL).returncode==0 and os.path.getsize(f'{W}/vo{i+1}.mp3')>2000:break
        else:sys.exit('voice failed for line %d'%(i+1))
    pad=S.get('pad') or [.8]*(len(L)-1)+[1.9]
    json.dump([round(dur(f'{W}/vo{i+1}.mp3')+pad[i],2) for i in range(len(L))],open(W+'/durs.json','w'))
    print('durations',open(W+'/durs.json').read())
if step in('music','all'):run('node',K+'/music.js',W)
if step=='prev':run('node',K+'/cap.js',D+'/shots.js',W,env=dict(os.environ,PREV='1'))
if step in('cap','all'):run('node',K+'/cap.js',D+'/shots.js',W)
if step in('mix','all'):
    d=json.load(open(W+'/durs.json'));st=[];t=0
    for x in d:st.append(t);t+=x
    n=len(d);ins=['-i',W+'/music.wav'];fl=[]
    for i in range(n):
        ins+=['-i',f'{W}/vo{i+1}.mp3'];ms=int((st[i]+.35)*1000);fl.append(f'[{i+1}]aresample=44100,adelay={ms}|{ms},apad[v{i}]')
    fl.append(''.join(f'[v{i}]' for i in range(n))+f'amix=inputs={n}:normalize=0:duration=shortest,volume=1.5,asplit[vo][sc]')
    fl.append('[0]volume=0.55[m];[m][sc]sidechaincompress=threshold=0.03:ratio=8:attack=20:release=400[md]')
    fl.append(f'[md][vo]amix=inputs=2:normalize=0:duration=first,atrim=0:{t+.3:.2f},afade=t=out:st={t-1.5:.2f}:d=1.5,alimiter=limit=0.95[out]')
    run('ffmpeg','-v','error','-y',*ins,'-filter_complex',';'.join(fl),'-map','[out]','-c:a','aac','-b:a','192k',W+'/mix.m4a')
    out=sys.argv[3] if len(sys.argv)>3 else W+'/'+NAME+'.mp4';sc='1080:1920' if S.get('vertical') else '1920:1080'
    run('ffmpeg','-v','error','-y','-framerate','24','-i',W+'/frames/f%05d.jpg','-i',W+'/mix.m4a','-vf',f'scale={sc}:flags=lanczos,fade=t=in:st=0:d=0.5,format=yuv420p',
        '-c:v','libx264','-preset','slow','-crf','23','-maxrate','6M','-bufsize','12M','-c:a','copy','-shortest','-movflags','+faststart',out)
    print('video',out,round(os.path.getsize(out)/1e6,1),'MB',round(t,1),'s')
