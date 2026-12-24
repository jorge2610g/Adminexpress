import sys,re
from PIL import Image
# pares.py <salida> <columnas de pares> <recorte arriba> <ancho par> maqueta=panel ...
o,c,top,left,*ps=sys.argv[1:];c,top,left=int(c),int(top),int(left)
L=[]
for p in ps:
    a,b=[Image.open(x).convert('RGB') for x in p.split('=')]
    L.append([i.crop((left,top,i.width,min(i.height,1300))) for i in(a,b)])
w,h=L[0][0].size;R=-(-len(L)//c)
O=Image.new('RGB',(c*(2*w+30),R*(h+10)),(0,255,0))
for i,(a,b) in enumerate(L):
    x,y=(i%c)*(2*w+30),(i//c)*(h+10);O.paste(a,(x,y));O.paste(b,(x+w+10,y))
if O.width>2600:O=O.resize((2600,O.height*2600//O.width),Image.LANCZOS)
O.save(o)
