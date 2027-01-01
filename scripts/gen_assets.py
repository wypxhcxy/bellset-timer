import math, struct, wave, os
from PIL import Image, ImageDraw

base = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "BellSet")
SR = 44100

def write_wav(name, samples):
    path = os.path.join(base, name)
    with wave.open(path, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        frames = b"".join(struct.pack("<h", max(-32767, min(32767, int(s*32767)))) for s in samples)
        w.writeframes(frames)
    print(name, os.path.getsize(path))

def tone(freq, dur, vol=0.7, harmonics=((1,1.0),(2,0.5),(3,0.25),(4.2,0.12)), decay=3.0):
    n = int(SR*dur); out=[]
    for i in range(n):
        t=i/SR; env=math.exp(-decay*t)*(1-math.exp(-80*t))
        v=sum(a*math.sin(2*math.pi*freq*m*t) for m,a in harmonics)
        out.append(vol*env*v/1.87)
    return out

def mix(*tracks):
    n=max(len(t) for t in tracks); out=[0.0]*n
    for tr in tracks:
        for i,v in enumerate(tr): out[i]+=v
    peak=max(abs(v) for v in out) or 1
    if peak>0.92: out=[v*0.92/peak for v in out]
    return out

def delay(track, sec):
    return [0.0]*int(SR*sec)+track

# chime: two bell strikes E6 -> A6
write_wav("chime.wav", mix(tone(1318.5,1.6), delay(tone(1760,1.8),0.35)))
# ding: classic ding-dong
write_wav("ding.wav", mix(tone(1046.5,1.2,decay=4), delay(tone(784,1.6,decay=3.5),0.4)))
# soft: wooden marimba low
write_wav("soft.wav", mix(tone(659.3,1.4,vol=0.8,harmonics=((1,1),(3,0.3)),decay=5),
                          delay(tone(880,1.4,vol=0.8,harmonics=((1,1),(3,0.3)),decay=5),0.3),
                          delay(tone(1318.5,1.6,vol=0.7,harmonics=((1,1),(3,0.3)),decay=4),0.6)))
# urgent: three fast beeps
write_wav("urgent.wav", mix(*[delay(tone(1568,0.35,vol=0.85,harmonics=((1,1),(2,0.3)),decay=6),d) for d in (0,0.28,0.56)]))

# Icon 1024: indigo-purple gradient, white bell
S=1024
img=Image.new("RGB",(S,S))
px=img.load()
top=(79,70,229); bot=(147,51,234)
for y in range(S):
    t=y/S
    c=tuple(int(top[i]+(bot[i]-top[i])*t) for i in range(3))
    for x in range(0,S,4):
        for dx in range(4): px[x+dx,y]=c
d=ImageDraw.Draw(img,"RGBA")
# glow circle
d.ellipse([S*0.14,S*0.14,S*0.86,S*0.86], fill=(255,255,255,36))
# bell body
cx=S/2
d.ellipse([cx-52,S*0.205,cx+52,S*0.305], fill=(255,255,255,255))  # knob
# dome
d.pieslice([cx-250,S*0.27,cx+250,S*0.77],180,360,fill=(255,255,255,255))
d.rectangle([cx-250,S*0.52,cx+250,S*0.68],fill=(255,255,255,255))
# flare
d.polygon([(cx-250,S*0.62),(cx+250,S*0.62),(cx+310,S*0.74),(cx-310,S*0.74)],fill=(255,255,255,255))
d.rounded_rectangle([cx-320,S*0.72,cx+320,S*0.775],radius=28,fill=(255,255,255,255))
# clapper
d.ellipse([cx-62,S*0.79,cx+62,S*0.905],fill=(255,214,90,255))
# clock hands cutout on bell (indigo)
d.line([cx,S*0.52,cx,S*0.40],fill=(99,72,220,255),width=30)
d.line([cx,S*0.52,cx+95,S*0.575],fill=(99,72,220,255),width=30)
d.ellipse([cx-24,S*0.52-24,cx+24,S*0.52+24],fill=(99,72,220,255))
icon_path=os.path.join(base,"Assets.xcassets/AppIcon.appiconset/icon-1024.png")
img.save(icon_path)
print("icon", os.path.getsize(icon_path))
