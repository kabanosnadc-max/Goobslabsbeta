import numpy as np
from PIL import Image,ImageDraw
rng=np.random.default_rng(4);N=512
def noise(s):
    a=rng.random((s,s));return np.array(Image.fromarray((a*255).astype(np.uint8)).resize((N,N),Image.BICUBIC),float)/255-.5
def save(name,base,v):
    Image.fromarray(np.clip(np.array(base)*(1+v[...,None]),0,255).astype(np.uint8)).save(f'assets/{name}.png')
save('grass',(86,128,58),noise(8)*.3+noise(64)*.3+noise(256)*.35)
y,x=np.mgrid[0:N,0:N]
seam=((y%128)<5)|(((x+(y//128)*170)%512)<5)
save('planks',(150,108,70),noise(8)*.18+noise(96)*.15+.12*np.sin(y/5+noise(16)*9)-.45*seam)
save('bark',(98,68,46),.35*np.sin(x/9+noise(12)*12)+noise(96)*.35)
r=np.hypot(x-256,y-256)+noise(12)*26
save('rings',(188,146,98),.14*np.sin(r/6)+noise(128)*.12-.35*(r>236))
im=Image.new('RGB',(192,192),(24,26,30));d=ImageDraw.Draw(im)
d.ellipse([46,46,146,146],fill=(150,150,155));d.ellipse([68,76,90,98],fill=(20,20,20));d.ellipse([102,76,124,98],fill=(20,20,20));d.ellipse([72,100,120,134],fill=(96,96,102))
im.save('assets/icon.png')
