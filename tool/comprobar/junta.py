import sys
from PIL import Image
o,h,*f=sys.argv[1:]; h=int(h); xs=[Image.open(x).convert('RGB') for x in f]; xs=[x.resize((x.width*h//x.height,h)) if x.height>h else x for x in xs]
w=Image.new('RGB',(sum(x.width+10 for x in xs),h),'#888'); a=0
for x in xs: w.paste(x,(a,0)); a+=x.width+10
w.save(o)
