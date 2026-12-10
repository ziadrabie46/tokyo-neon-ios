# dev: generate voice-over for every dialog line with neural TTS (edge-tts), one voice per character.
# usage: python3 dev/voice_gen.py /tmp/lines.json   (lines.json from dev/dump_lines.tscn)
# writes voice/<md5(vid|text)>.ogg and voice/env.json (loudness envelope at 30 Hz for lip sync)
import sys, json, hashlib, asyncio, os, subprocess, array
try:
    import certifi; certifi.where=lambda: os.environ.get("SSL_CERT_FILE","/root/.ccr/ca-bundle.crt")
except Exception: pass
import edge_tts
OUT=os.path.join(os.path.dirname(__file__),"..","voice")
# character -> (name, voice, rate, pitch)
CH={"zigoon":("زيجون","ar-EG-ShakirNeural","+0%","+0Hz"),
    "lojeh":("لوجيه","ar-EG-SalmaNeural","+0%","+0Hz"),
    "ken":("كين","ar-LB-RamiNeural","+6%","+0Hz"),
    "hassan":("جدو حسن","ar-SA-HamedNeural","-12%","-14Hz"),
    "tanaka":("تاناكا","ar-JO-TaimNeural","+0%","-4Hz"),
    "karim":("كريم","ar-SY-LaithNeural","+0%","+0Hz"),
    "yuki":("يوكي","ar-LB-LaylaNeural","+4%","+12Hz")}
def key(vid,txt): return hashlib.md5((vid+"|"+txt).encode("utf-8")).hexdigest()
lines=json.load(open(sys.argv[1]))
jobs={}
for pc,(pname,_,_,_) in CH.items():
    friend="lojeh" if pc!="lojeh" else "zigoon"
    fname=CH[friend][0]
    for l in lines:
        me=l.startswith("p:")
        t=(l[2:] if me else l).replace("{p}",pname).replace("{f}",fname)
        vid=pc if me else friend
        jobs[key(vid,t)]=(vid,t)
print("unique voice lines:",len(jobs))
envp=os.path.join(OUT,"env.json")
env=json.load(open(envp)) if os.path.exists(envp) else {}
async def one(sem,k,vid,t):
    dst=os.path.join(OUT,k+".ogg")
    if os.path.exists(dst) and k in env: return
    async with sem:
        _,v,rate,pitch=CH[vid];tmp="/tmp/vg_"+k+".mp3"
        for a in range(4):
            try:
                await edge_tts.Communicate(t,v,rate=rate,pitch=pitch).save(tmp);break
            except Exception as e:
                print("retry",k,e);await asyncio.sleep(2+a*3)
        if not os.path.exists(tmp) or os.path.getsize(tmp)<500:
            print("FAILED",vid,t);return
        # trim silence, mono 24k, vorbis q1
        subprocess.run(["ffmpeg","-v","error","-y","-i",tmp,"-af","silenceremove=start_periods=1:start_threshold=-45dB,areverse,silenceremove=start_periods=1:start_threshold=-45dB,areverse,apad=pad_dur=0.12",
                        "-ac","1","-ar","24000","-c:a","libvorbis","-q:a","1",dst],check=True)
        raw=subprocess.run(["ffmpeg","-v","error","-i",dst,"-f","s16le","-ac","1","-ar","24000","-"],capture_output=True,check=True).stdout
        s=array.array("h",raw);n=800;vals=[]
        for i in range(0,len(s),n):
            seg=s[i:i+n];r=(sum(x*x for x in seg)/max(1,len(seg)))**.5;vals.append(r)
        mx=max(vals) if vals else 1
        env[k]="".join("0123456789abcdefghij"[min(19,int(19*min(1,(x/mx)**.7)))] for x in vals)
        os.remove(tmp)
async def main():
    sem=asyncio.Semaphore(6)
    async def safe(k,v,t):
        try: await one(sem,k,v,t)
        except Exception as e: print("FAILED",v,t,e)
    await asyncio.gather(*[safe(k,v,t) for k,(v,t) in jobs.items()])
asyncio.run(main())
json.dump(env,open(envp,"w"),ensure_ascii=False,separators=(",",":"))
# drop files no longer used
keep=set(jobs)
for f in os.listdir(OUT):
    b=f.split(".")[0]
    if f.endswith(".ogg") and b not in keep: os.remove(os.path.join(OUT,f))
print("done",len(jobs),"files, env",len(env))
