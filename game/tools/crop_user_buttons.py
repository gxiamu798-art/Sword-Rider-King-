from PIL import Image, ImageDraw, ImageFilter, ImageEnhance, ImageChops
import os
src=Image.open(os.path.expanduser('~/workspace/user/files/1000012190_1_qucl.jpg')).convert('RGB')
out=os.path.expanduser('~/workspace/srk-combat-merge/game/assets/ui')
centers={'btn_throttle':(985,250),'btn_blade':(1425,250),'btn_brake':(985,645),'btn_reverse':(1425,645)}
W,H=390,400
for name,(cx,cy) in centers.items():
    box=(cx-W//2,cy-185,cx+W//2,cy-185+H)
    crop=src.crop(box).convert('RGBA')
    px=crop.load()
    for y in range(H):
        for x in range(W):
            r,g,b,a=px[x,y]; m=max(r,g,b)
            px[x,y]=(r,g,b,max(0,min(255,int((m-26)*6))))
    mask=Image.new('L',(W,H),0); d=ImageDraw.Draw(mask)
    d.ellipse([W/2-168,185-168,W/2+168,185+168],fill=255)
    d.rounded_rectangle([W/2-165,318,W/2+175,392],radius=18,fill=255)
    mask=mask.filter(ImageFilter.GaussianBlur(2))
    dilated=mask.filter(ImageFilter.MaxFilter(31)).filter(ImageFilter.GaussianBlur(8))
    crop.putalpha(ImageChops.darker(ImageChops.lighter(crop.split()[3],mask),dilated))
    crop.save(os.path.join(out,name+'.png'))
    pressed=ImageEnhance.Color(ImageEnhance.Brightness(crop).enhance(1.4)).enhance(1.2)
    pressed.putalpha(crop.split()[3])
    pressed.save(os.path.join(out,name+'_pressed.png'))
    print(name,box)
