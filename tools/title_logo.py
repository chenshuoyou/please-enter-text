"""封面标题字，换名字只要一条命令：python logo.py 新名字 → 直接写进游戏 title/art。
5 个字以内排一行；带 / 就分两行（例：大闹/画中世界）。粗黑体斜切，被一球棒砸裂，碎片错开。输出透明 PNG（主体 / 碎屑分两层，封面里能各自动）"""
import sys, numpy as np, cv2, math, random
from PIL import Image, ImageDraw, ImageFont, ImageFilter
random.seed(9); rs=np.random.RandomState(9)
OUT='D:/ai/claude_work/story/out/'
F=ImageFont.truetype('D:/ai/game_make/fonts/NotoSansSC-VF.ttf',620); F.set_variation_by_axes([900])
TXT=sys.argv[1] if len(sys.argv)>1 else '请输入文本'; TWO='/' in TXT
W,H=(1720,1260) if TWO else (220+470*len(TXT),760)
def glyph(ch,cx,cy,rot,sc):
    m=Image.new('L',(W,H),0); d=ImageDraw.Draw(m); b=d.textbbox((0,0),ch,font=F); 
    g=Image.new('L',(900,900),0); ImageDraw.Draw(g).text((450-(b[0]+b[2])/2,450-(b[1]+b[3])/2),ch,font=F,fill=255)
    g=g.transform((900,900),Image.AFFINE,(1,.16,-72,-.04,1,18),Image.BICUBIC)
    g=g.rotate(rot,Image.BICUBIC).resize((int(900*sc),int(900*sc)),Image.LANCZOS)
    m.paste(g,(int(cx-g.width/2),int(cy-g.height/2))); return np.array(m)
rows=TXT.split('/'); parts=[]
if TWO:
    n=len(rows[0]); sc=min(1.02,2.1/n)
    parts+=[(c,W/2+(q-(n-1)/2)*680*sc-50,400,(4,-3)[q%2],sc) for q,c in enumerate(rows[0])]
    n=len(rows[1]); sc=min(.5,2.05/n)
    parts+=[(c,W/2+(q-(n-1)/2)*625*sc-60,945-q*8,(2,-2)[q%2],sc) for q,c in enumerate(rows[1])]
else:
    n=len(TXT); parts+=[(c,W/2+(q-(n-1)/2)*470,410+(14,-12)[q%2],(3,-3)[q%2],.72) for q,c in enumerate(TXT)]
mask=np.zeros((H,W),np.uint8)
for p in parts: mask=np.maximum(mask,glyph(*p))
hit=(1470,150) if TWO else (W-190,150)  # 球棒砸中的点
# 放射裂纹 + 同心裂纹把字切成碎块
lab=np.zeros((H,W),np.uint8); yy,xx=np.mgrid[0:H,0:W]
ang=sorted([rs.uniform(-10,10)+k*360/11 for k in range(11)])
lines=np.zeros((H,W),np.uint8); pts=[]
rad=[0,120,290,520,1000]
for a in ang:
    p=[hit]
    for r in rad[1:]:
        t=math.radians(a+rs.uniform(-7,7)); p.append((int(hit[0]+math.cos(t)*r),int(hit[1]+math.sin(t)*r)))
    pts.append(p)
for p in pts: cv2.polylines(lines,[np.array(p,np.int32)],False,255,3,cv2.LINE_AA)
for k in range(len(pts)):
    q=pts[(k+1)%len(pts)]
    for r in (1,2,3):
        if rs.rand()<(.8,.5,.2)[r-1]: cv2.line(lines,pts[k][r],q[r],255,3,cv2.LINE_AA)
cells=(lines<40).astype(np.uint8); n,lb=cv2.connectedComponents(cells,connectivity=4)
canvas=np.zeros((H,W),np.float32)
for i in range(1,n):
    c=((lb==i).astype(np.uint8)); c=cv2.dilate(c,np.ones((3,3),np.uint8))
    part=mask.astype(np.float32)*c
    if part.sum()<3000: continue
    ys,xs=np.nonzero(c); cx,cy=xs.mean(),ys.mean(); dx,dy=cx-hit[0],cy-hit[1]; d=math.hypot(dx,dy)+1
    push=26*math.exp(-d/210)+1.5; rot=rs.uniform(-1,1)*7*math.exp(-d/240)
    M=cv2.getRotationMatrix2D((cx,cy),rot,1); M[0,2]+=dx/d*push; M[1,2]+=dy/d*push
    canvas=np.maximum(canvas,cv2.warpAffine(part,M,(W,H),flags=cv2.INTER_LINEAR))
m=canvas.clip(0,255).astype(np.uint8)
# 飞出去的小碎片：细长尖角，越远越小
bits=np.zeros((H,W),np.uint8)
for _ in range(30):
    a=rs.uniform(-math.pi*1.05,math.pi*.05); r=rs.uniform(90,520); c=np.array([hit[0]+math.cos(a)*r*1.25,hit[1]+math.sin(a)*r*.55]); s_=rs.uniform(14,40)*(1-r/760)
    u=np.array([math.cos(a),math.sin(a)]); v=np.array([-u[1],u[0]]); w=rs.uniform(.25,.55)
    P=[c+u*s_,c+v*s_*w-u*s_*rs.uniform(.2,.6),c-v*s_*w*rs.uniform(.5,1)-u*s_*rs.uniform(.5,.9)]
    cv2.fillPoly(bits,[np.array(P,np.int32)],255,cv2.LINE_AA)
def dil(x,r): return cv2.dilate(x,cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(2*r+1,2*r+1)))
def comp(m,small=False):
    im=np.zeros((H,W,4),np.float32)
    def lay(a,c):
        a=a.astype(np.float32)/255; 
        for k in range(3): im[...,k]=im[...,k]*(1-a)+c[k]*a
        im[...,3]=np.maximum(im[...,3],a*255)
    K=(20,16,20); R=(208,24,40); C=(250,244,230)
    if small:
        lay(dil(np.roll(np.roll(m,9,0),-7,1),4),R); lay(dil(m,6),K); lay(m,C); return im.clip(0,255).astype(np.uint8)
    o=dil(m,13); sh=np.zeros_like(o)
    for t in range(0,34,2): sh=np.maximum(sh,np.roll(np.roll(o,t,0),-int(t*.8),1))
    lay(dil(sh,4),K); 
    red=np.zeros_like(m)
    for t in range(0,24,2): red=np.maximum(red,np.roll(np.roll(dil(m,3),t+6,0),-int((t+6)*.8),1))
    lay(red,R); lay(dil(m,7),K); lay(m,C)
    # 底部网点压暗，留一点漫画味
    g=((np.sin((xx+yy)*.16)*np.sin((xx-yy)*.16))*.5+.5); th=np.where(yy<740,np.clip((yy-(470 if TWO else 430))/(260 if TWO else 190),0,1)*.55,0)
    dots=((g<th)*255).astype(np.uint8); dots=cv2.GaussianBlur(dots,(3,3),0); lay((dots.astype(np.float32)*(m/255.)).astype(np.uint8),(228,196,176))
    return im.clip(0,255).astype(np.uint8)
a=Image.fromarray(comp(m),'RGBA'); b=Image.fromarray(comp(bits,True),'RGBA')
a.save(OUT+'logo.png'); b.save(OUT+'logo_bits.png')
bg=Image.new('RGBA',(W,H),(90,90,96,255)); bg.alpha_composite(a); bg.alpha_composite(b); bg.convert('RGB').save(OUT+'logo_prev.jpg')

T='D:/ai/game_make/title/art/'
for im,n in ((a,'logo'),(b,'logo_bits')): im.resize((im.width*3//4,im.height*3//4),Image.LANCZOS).save(T+n+'.png',optimize=True)
