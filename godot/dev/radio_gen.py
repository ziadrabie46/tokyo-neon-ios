import numpy as np, wave, sys
sr=44100
def note(m): return 440*2**((m-69)/12)
class Track:
    def __init__(s,T): s.n=int(sr*T); s.o=np.zeros((s.n,2))
    def add(s,t0,sig,pan=0.0,g=1.0):
        i=int(t0*sr)%s.n; L=len(sig)
        idx=(np.arange(L)+i)%s.n   # wraps -> seamless loop
        np.add.at(s.o[:,0],idx,sig*g*(1-pan)); np.add.at(s.o[:,1],idx,sig*g*(1+pan))
def env(L,a=.005,r=.2):
    e=np.ones(L); A=max(1,int(a*sr)); e[:A]=np.linspace(0,1,A); return e*np.exp(-np.arange(L)/sr/r)
def lp(x,a):
    # one-pole lowpass via exponential smoothing in blocks (vectorised with lfilter-like recursion approximation)
    y=np.empty_like(x); acc=0.0
    for i in range(0,len(x),64):
        seg=x[i:i+64]
        for j in range(len(seg)): acc+=a*(seg[j]-acc); y[i+j]=acc
    return y
def saw(f,L,det=.004):
    t=np.arange(L)/sr; return sum(2*((t*f*(1+d))%1)-1 for d in (-det,0,det))/3
def sq(f,L): return np.sign(np.sin(2*np.pi*f*np.arange(L)/sr))
def sine(f,L,vib=0,vr=5): t=np.arange(L)/sr; return np.sin(2*np.pi*f*t+vib*np.sin(2*np.pi*vr*t))
def kick(L=.35,f0=45,sweep=80):
    n=int(L*sr); t=np.arange(n)/sr; return np.sin(2*np.pi*(f0*t+sweep*(1-np.exp(-t*30))/30))*np.exp(-t*9)
rng=np.random.default_rng(7)
def noise(L,dec): n=int(L*sr); x=rng.standard_normal(n); return x*np.exp(-np.arange(n)/sr*dec)
def hp(x): return x-lp(x,.3)
def finish(tr,path,echo_beat):
    o=tr.o; d=int(echo_beat*sr); o=o+np.roll(o,d,axis=0)*.28
    o/=np.abs(o).max()*1.1
    w=wave.open(path,'wb');w.setnchannels(2);w.setsampwidth(2);w.setframerate(sr);w.writeframes((o*32767).astype('<i2').tobytes());w.close()

def neon(path):
    bpm=112;beat=60/bpm;bar=4*beat;nb=48;tr=Track(nb*bar)
    prog=[(57,[57,60,64]),(53,[53,57,60]),(48,[48,52,55]),(55,[55,59,62])]
    mel=[76,74,72,71, 72,69,67,69, 72,74,76,79, 77,76,74,72]
    for b in range(nb):
        root,ch=prog[b%4];t0=b*bar;sec=(b//8)%6
        L=int(bar*sr);pad=sum(saw(note(m),L,.006) for m in ch)/3
        pad=lp(pad,.04)*np.minimum(1,np.arange(L)/(sr*.25))*np.minimum(1,(L-np.arange(L))/(sr*.25));tr.add(t0,pad,g=.2)
        for k in range(8):
            L=int(beat/2*sr);tr.add(t0+k*beat/2,lp(saw(note(root-12),L,0),.08)*env(L,.003,.18),g=.36)
        if sec>=1:
            arp=[ch[0]+12,ch[1]+12,ch[2]+12,ch[1]+24]
            for k in range(16):
                L=int(beat/4*sr*.9);tr.add(t0+k*beat/4,lp(sq(note(arp[k%4]),L),.25)*env(L,.002,.09),pan=(.4 if k%2 else -.4),g=.08)
        if sec in (2,3,5):
            for k in range(4):
                m=mel[(b%4)*4+k];L=int(beat*sr*.95);s=lp(saw(note(m),L,.003),.15)*env(L,.02,.6)*(1+.05*np.sin(np.arange(L)/sr*2*np.pi*5.5))
                tr.add(t0+k*beat,s,g=.16)
        if sec>=1:
            for k in range(4):
                tr.add(t0+k*beat,kick(),g=.8)
                if k%2: tr.add(t0+k*beat,hp(noise(.25,16)),g=.35)
                for h in (0,1): tr.add(t0+k*beat+h*beat/2,hp(noise(.05,60)),pan=.3,g=.12)
    finish(tr,path,beat*.75)

def lofi(path):
    bpm=78;beat=60/bpm;bar=4*beat;nb=32;tr=Track(nb*bar)
    prog=[(50,[62,65,69,72,76]),(43,[59,62,65,69]),(48,[60,64,67,71,74]),(45,[61,64,67,70])]
    for b in range(nb):
        root,ch=prog[b%4];t0=b*bar
        for hit in (0,2.5):
            L=int((beat*2.4)*sr);t=np.arange(L)/sr
            s=sum(np.sin(2*np.pi*note(m)*t)*(1+.3*np.sin(2*np.pi*note(m)*2*t)) for m in ch)/len(ch)
            s*=env(L,.01,1.3)*(1+.15*np.sin(2*np.pi*4.5*t));tr.add(t0+hit*beat,s,g=.22)
        for k,(pos,dn) in enumerate([(0,1.5),(1.5,.5),(2,1.5),(3.5,.5)]):
            L=int(dn*beat*sr);tr.add(t0+pos*beat,np.sin(2*np.pi*note(root-12)*np.arange(L)/sr)*env(L,.01,.5),g=.4)
        sw=beat*.16
        for k in range(4):
            if k in (0,2): tr.add(t0+k*beat,kick(.3,50,40),g=.55)
            if k in (1,3): tr.add(t0+k*beat,lp(noise(.22,14),.35),g=.35)
            tr.add(t0+k*beat,hp(noise(.04,70)),pan=-.2,g=.08);tr.add(t0+k*beat+beat/2+sw,hp(noise(.04,70)),pan=-.2,g=.06)
        if b%2==1:
            mel=[74,72,69,67] if (b//2)%2==0 else [76,74,72,69]
            for k,m in enumerate(mel):
                L=int(beat*.9*sr);tr.add(t0+k*beat+sw*(k%2),sine(note(m),L,.15,4)*env(L,.01,.35),pan=.25,g=.1)
    # vinyl crackle
    n=tr.n;cr=np.zeros(n);idx=rng.integers(0,n,int(n/sr*14));cr[idx]=rng.uniform(-1,1,len(idx));tr.o[:,0]+=cr*.05;tr.o[:,1]+=cr*.05
    tr.o+=rng.standard_normal((n,2))*.004
    finish(tr,path,beat*.5)

def cairo(path):
    bpm=100;beat=60/bpm;bar=4*beat;nb=40;tr=Track(nb*bar)
    hij=[62,63,66,67,69,70,72,74,75,78,79]   # D hijaz
    def dum(): n=int(.3*sr);t=np.arange(n)/sr;return np.sin(2*np.pi*(70*t+60*(1-np.exp(-t*40))/40))*np.exp(-t*12)
    def tak(): return hp(noise(.09,45))+np.sin(2*np.pi*900*np.arange(int(.09*sr))/sr)*np.exp(-np.arange(int(.09*sr))/sr*60)*.4
    maq=[(0,'D'),(1,'T'),(1.5,'T'),(2.5,'D'),(3,'T')]   # maqsum
    phr=[[69,70,69,67,66,67,69,0],[70,72,70,69,67,69,67,66],[74,75,74,72,70,72,70,69],[67,66,63,62,63,66,67,0]]
    for b in range(nb):
        t0=b*bar;sec=(b//8)%5
        for pos,k in maq:
            tr.add(t0+pos*beat,dum() if k=='D' else tak(),pan=(0 if k=='D' else .25),g=(.9 if k=='D' else .45))
        if sec>=1:
            for k in range(8): tr.add(t0+k*beat/2+beat/4,hp(noise(.04,80)),pan=-.3,g=.07)
        for pos in (0,2.5):
            L=int(beat*1.2*sr);tr.add(t0+pos*beat,lp(saw(note(38),L,0),.06)*env(L,.005,.35),g=.5)
        L=int(bar*sr);dr=lp(saw(note(50),L,.003)+saw(note(57),L,.003),.03)*np.minimum(1,np.arange(L)/(sr*.2))*np.minimum(1,(L-np.arange(L))/(sr*.2));tr.add(t0,dr,g=.12)
        if sec in (1,2,4):
            ph=phr[b%4]
            for k,m in enumerate(ph):
                if m==0: continue
                L=int(beat/2*sr*.95);t=np.arange(L)/sr
                s=lp(sq(note(m),L)*.6+saw(note(m),L,.002)*.4,.2)*np.minimum(1,t/.015)*np.exp(-t*2)*(1+.08*np.sin(2*np.pi*6*t))
                tr.add(t0+k*beat/2,s,pan=.15,g=.15)
        if sec==3:
            for k in range(8):
                m=hij[(b*3+k*2)%len(hij)]+12;L=int(beat/2*sr*.8)
                tr.add(t0+k*beat/2,sine(note(m),L,.3,6)*env(L,.005,.15),pan=-.35,g=.1)
    finish(tr,path,beat*.5)

{'neon':neon,'lofi':lofi,'cairo':cairo}[sys.argv[1]](sys.argv[2])
