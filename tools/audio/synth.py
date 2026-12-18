# 절차적 무협 BGM/효과음 합성 (numpy → wav)
import numpy as np, wave, sys, os
SR=22050; out=sys.argv[1]; rng=np.random.default_rng(7)
def save(n,x):
    x=np.clip(x/ (np.abs(x).max()+1e-9)*0.85,-1,1)
    with wave.open(os.path.join(out,n+'.wav'),'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((x*32767).astype('<i2').tobytes())
t=lambda d: np.arange(int(SR*d))/SR
def env(d,a=.005,r=.3): x=t(d); return np.minimum(x/a,1)*np.exp(-x/r)
def pluck(f,d,r=.35):  # 고쟁/비파풍
    x=t(d); s=sum(np.sin(2*np.pi*f*k*x)/k**1.3 for k in range(1,6)); return s*env(d,.002,r)
def erhu(f,d):
    x=t(d); vib=np.sin(2*np.pi*5.5*x)*0.006*np.minimum(x/0.3,1); ph=2*np.cumsum(np.pi*f*(1+vib))/SR
    s=sum(np.sin(k*ph)/k for k in range(1,7)); e=np.minimum(x/.15,1)*np.minimum((d-x)/.2,1); return s*e*0.5
def drum(d=.5,f=60):
    x=t(d); return np.sin(2*np.pi*f*x*(1+2*np.exp(-x*30)))*np.exp(-x*7)+rng.normal(0,1,len(x))*np.exp(-x*40)*0.3
def noise(d,lp=0.5): n=rng.normal(0,1,int(SR*d)); return np.convolve(n,np.ones(max(1,int(1/lp)))/int(1/lp),'same')
D=[293.66,329.63,392.0,440.0,493.88]  # D 오음계
def note(i): o=i//5; return D[i%5]*2**o
def song(bpm,mel,bass,drums,bars,lead):
    beat=60/bpm; L=int(SR*beat*len(mel)*bars/ (len(mel)/ (4*bars)) ) if False else int(SR*beat*4*bars)
    y=np.zeros(L+SR)
    step=4*bars/len(mel)
    for j,m in enumerate(mel):
        if m is None: continue
        p=int(SR*j*step*beat); s=(erhu if lead=='erhu' else pluck)(note(m),step*beat*(1.0 if lead=='erhu' else 1.6))
        y[p:p+len(s)]+=s*0.5
    step=4*bars/len(bass)
    for j,m in enumerate(bass):
        p=int(SR*j*step*beat); s=pluck(note(m)/4,step*beat*1.2,.6); y[p:p+len(s)]+=s*0.45
    for j in range(int(4*bars*drums)):
        p=int(SR*j*beat/drums); s=drum(.4, 55 if j%(2*drums)==0 else 90)*(1 if j%(2*drums)==0 else .35); y[p:p+len(s)]+=s*0.5
    y=y[:L]; y+=np.concatenate([np.zeros(int(SR*.18)),y[:-int(SR*.18)]])*0.25  # 잔향
    return y
mel=[5,None,7,8,7,5,4,None, 2,3,5,None,4,3,2,None, 0,2,3,5,4,3,2,0, 1,None,2,3,2,1,0,None]
save('bgm_world',song(76,mel,[0,0,3,3,1,1,4,0],0.5,8,'erhu'))
bm=[5,7,8,7,10,8,7,5, 3,5,7,5,8,7,5,3, 5,7,8,10,12,10,8,7, 8,7,5,3,5,3,2,0]
save('bgm_battle',song(132,bm,[0,0,0,3,1,1,1,4,0,0,0,3,4,4,3,1],2,8,'pluck'))
save('bgm_title',song(60,[None,5,7,None,8,7,5,None,4,None,3,2,None,0,None,None],[0,3,1,0],0.25,4,'erhu'))
x=t(.35); save('slash',noise(.35,.9)*np.exp(-x*12)*np.sin(np.pi*np.minimum(x/.06,1))+np.sin(2*np.pi*2400*x)*np.exp(-x*15)*0.3)
save('hit',drum(.3,80)+noise(.3,.3)*np.exp(-t(.3)*25))
x=t(2.2); save('ult',drum(2.2,45)*0.8+sum(np.sin(2*np.pi*f*x)*np.exp(-x*1.2) for f in [180,271,333,511])*0.5+noise(2.2,.5)*np.exp(-x*3)*0.3)
save('click',pluck(880,.12,.04))
h=pluck(note(5),.5,.3); h[2200:]+=pluck(note(7),.5,.3)[:len(h)-2200]; save('heal',h)
x=t(2.5); w=np.zeros(len(x))
for k,i in enumerate([5,7,8,10]): s=pluck(note(i),1.6,.5); p=int(SR*.18*k); w[p:p+len(s)]+=s[:len(w)-p]
save('win',w+drum(2.5,50)*0.6)
