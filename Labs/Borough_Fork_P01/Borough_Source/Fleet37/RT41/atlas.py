import numpy as np
# All tiles have mip gutters. Channel order is AO, roughness, metallic.
N=1024
rgb=np.full((N,N,3),45,dtype='f')
orm=np.full_like(rgb,[1,.49,.14]);height=np.zeros((N,N),dtype='f')
tiles={}
def tile(name,x,y,wid,hei,c=(22,26,30),rough=.43,metal=.37):
 global u,v,hmap,rgbmap,properties,tw,th
 tw=wid-12;th=hei-12
 tiles[name]=(x+6,y+6,tw,th)
 u,v=np.meshgrid((np.arange(wid,dtype='f')-5.5)/tw,(np.arange(hei,dtype='f')-5.5)/th)
 rgbmap=rgb[y:y+hei,x:x+wid];properties=orm[y:y+hei,x:x+wid];hmap=height[y:y+hei,x:x+wid]
 rgbmap[:]=c;properties[:]=[1,rough,metal]
def sat(x):return np.clip(x,0,1)
def place(k,c,ht=0,ro=.41,mt=.38,ao=1):
 k=sat(k)
 rgbmap[:]+=(np.asarray(c,dtype='f')-rgbmap)*k[...,None]
 hmap[:]+=(ht-hmap)*k
 properties[:]+=(np.array([ao,ro,mt])-properties)*k[...,None]
def bar(x,y,a,b,rad=.012):
 dx=(np.abs(u-x)-a*.5+rad)*tw;dy=(np.abs(v-y)-b*.5+rad)*th
 return sat(.5+rad*min(tw,th)-np.hypot(np.maximum(dx,0),np.maximum(dy,0))-np.minimum(np.maximum(dx,dy),0))
def line2(x,y,x1,y1,radius):
 ddx=(x1-x)*tw;ddy=(y1-y)*th
 t=sat(((u-x)*tw*ddx+(v-y)*th*ddy)/(ddx**2+ddy**2))
 return sat(radius+.5-np.hypot((u-x)*tw-ddx*t,(v-y)*th-ddy*t))
def spot(x,y,a,b=None):
 if b==None:b=a*tw/th
 return sat(.5+(1-np.hypot((u-x)/a,(v-y)/b))*a*tw)
def pattern(count,rows):
 X=(u*count)%1-.5;Y=(v*rows)%1-.5
 def cell(x,y):return np.maximum(abs(x)*1.5+abs(y),abs(y)*2)
 t=np.minimum(cell(X,Y),cell(.5-abs(X),.5-abs(Y)))
 place(sat((t-.383)*23),[21,25,27],1.2,.56,.34,.65)
 place(sat((t-.459)*23),[48,53,57],2.1,.437,.67)
def trim():
 d=np.minimum(np.minimum(u,1-u)*tw,np.minimum(v,1-v)*th)
 place(sat(8-d),[13,15,18],-.6,.52,.08,.61)
 place(sat(4-d),[75,82,88],2,.3,.77)
 place(sat(1.6-d),[22,25,27],1,.36,.51)
def buildgrille():
 tile('Mesh',0,0,512,256,[5,8,10],.83,.015)
 pattern(23 if suv else 26,5 if suv else 8)
 if not suv:
  for j in range(6 if truck else 4):
   y=(j+.58)/(6 if truck else 4)
   k=v+.027*(2*u-1)**2-y
   place(sat((.053-np.abs(k))*th),[15,18,21],-1,.55,.21)
   place(sat((.038-abs(k))*th),[43,50,56],3+32*k,.36,.53)
   place(sat((.008-abs(k-.027))*th),[123,132,138] if j in [2,4] else [72,80,87],4,.255,.78)
 else:
  place(bar(.5,.95,.97,.016),[156,167,169],2,.28,.81)
 trim()
 tile('Duct',512,0,512,128,[8,11,15]);pattern(23,3)
 for t in [.27,.52,.76]:place(bar(.5,t,.958,.036),[63,68,74],2,.35,.57)
 trim()
 tile('Fog',512,128,256,128)
 for t in [.2,.34,.48]:place(bar(.5,t,.85,.059),[63,68,74],2,.35,.57)
 place(bar(.5,.726,.751,.159),[157,174,188],2,.18,.77)
 place(bar(.5,.771,.704,.034),[222,229,228],2,.21,.61);trim()
 tile('Rear',768,128,256,128,[62,9,12])
 for j in range(24):
  place(bar((j+.5)/24,.5,.015,.84),[108,14,19],1.2,.26,.43)
 for j in [.205,.767]:
  place(bar(.5,j,.91,.145),[177,18,21],2,.17,.46)
  place(bar(.5,j+.034,.87,.026),[238,52,41],2,.18,.47)
 place(bar(.412,.486,.662,.143),[195,193,186],2,.22,.61);trim()
 tile('LampFace',0,256,384,256,[6,10,13],.32,.88)
 def bulb(x,y,a,b):
  q=np.hypot((u-x)/a,(v-y)/b);phi=np.arctan2((v-y)/b,(u-x)/a)
  for rad,c,z in [(1.15,[5,9,12],-1),(1.04,[105,115,123],3),(.974,[47,56,66],1),(.863,[73,86,96],-1),(.708,[14,19,23],2),(.58,[76,91,108],3),(.47,[31,44,60],3)]:
   place(sat((rad-q)*66),c,z,.21,.77)
  k=sat((.93-q)*85)*sat((q-.74)*85)
  place(k*(.21+.19*np.cos(phi*18)),[189,196,196],2,.24,.89)
  place(sat((.45-q)*32),[24,37,48],5-8*q*q,.11,.66)
  place(sat((.45-q)*32)*sat(.54+np.sin(phi)*.54),[81,111,129],5-8*q*q,.17,.72)
  place(sat((.215-q)*31),[12,19,24],5,.13,.71)
  place(spot(x-.13*a,y+.19*b,.18*a,.073*b),[221,231,239],4,.1,.63)
  place(sat((.037-abs(q-.619))*41)*sat((np.sin(phi)-.31)*15),[227,227,213],2,.14,.72)
 if bus:
  bulb(.5,.5,.417,.417)
 elif truck:
  bulb(.317,.306,.216,.149);bulb(.735,.311,.143,.099)
  place(bar(.485,.845,.739,.081),[228,116,31],2,.24,.48)
  place(bar(.503,.672,.781,.046),[211,222,220],2,.21,.61)
  place(line2(.882,.669,.853,.214,6),[179,194,198],2,.22,.73)
 else:
  bulb(.229,.468,.159,.286);bulb(.579,.483,.134,.268)
  place(line2(.061,.848,.871,.802,5),[206,219,222],2,.18,.74)
  place(line2(.871,.802,.94,.548,5),[174,190,196],2,.19,.69)
  for j in range(4):place(bar(.789+.039*j,.385,.022,.196),[207,104,29],1,.27,.48)
 trim()
buildgrille()
def motor():
 tile('Motor',0,512,640,384,[24,27,29],.68,.1)
 def pad(x,y,a,b,c,z,ro=.5,mt=.22):
  for delta,color,h0 in [(.016,[11,14,16],-.6),(.007,[95,98,98],1),(0,c,z)]:
   place(bar(x,y,a+delta,b+delta,.029),color,h0,ro,mt)
 def bolt(x,y,R):
  place(spot(x,y,R),[25,27,28],-.6);place(spot(x,y,R*.68),[150,153,149],2,.34,.68)
 for x in [.028,.971]:
  for y in [.11,.89]:
   place(spot(x,y,.075),[63,69,73],2);bolt(x,y,.03)
 pad(.486,.556,.409,.616,[50,55,60],3)
 pad(.476,.588,.329,.425,[37,42,47],5)
 for i in range(9):
  place(bar(.469,.404+i*.044,.287,.021,.006),[72,78,81],7,.44,.23)
 for x in [.308,.662]:
  for y in [.292,.803]:bolt(x,y,.012)
 pad(.844,.532,.206,.354,[27,30,34],3)
 for i in range(9):place(bar(.761+i*.02,.508,.008,.242,0),[61,66,68],6)
 pad(.157,.362,.177,.276,[42,44,47],2)
 pad(.15,.358,.098,.122,[185,182,166],2)
 pad(.155,.388,.081,.037,[166,65,42],2)
 for x,c in [(.089,[176,44,26]),(.22,[17,21,26])]:
  place(bar(x,.475,.041,.052),c,4);bolt(x,.475,.009)
 for y in [.118,.877]:
  for j in range(3):
   k=y+j*.028
   place(line2(.058,k,.941,k+.01,4),[9,11,13],-.5)
   place(line2(.063,k,.938,k+.01,2),[77,80,82],2,.32,.65)
 for i in range(4):
  y=.28+.048*i
  place(line2(.638,y,.835,.21+i*.022,6),[10,12,14],-.1)
  place(line2(.64,y,.835,.21+i*.022,3),[100,104,106],2,.32,.58)
 for x,y,c in [(.151,.717,[52,87,133]),(.843,.81,[205,167,51]),(.586,.676,[197,159,47])]:
  for R,col0 in [(.063,[34,39,44]),(.048,[147,147,138]),(.031,c),(.021,[38,41,43])]:
   place(spot(x,y,R),col0,4-R*20,.39,.29)
 for i in range(22):place(bar(.132+i*.034,.053,.014,.045,.002),[78,81,86],2,.37,.64)
 trim()
motor()
# Trim, cast-in ribs, and cab livery.
tile('CabMark',384,256,640,256,[183,72,34],.29,.23)
place(bar(.5,.672,.962,.18,.007),[28,48,63],0,.34,.35)
for i in range(3):
 place(sat((.013-abs(u-.098-.058*i-.108*(v-.672)))*tw)*sat((.089-abs(v-.672))*th),[218,152,67],0)
for i in range(4):
 place(bar(.785,.149+i*.1,.225+.094*(i==3),.058),[34,37,40],-3)
tile('Ribs',640,512,384,256,[201,206,204],.36,.29)
for x in np.linspace(.03,.97,16):
 place(sat((.009-abs(u-x))*tw),[179,184,185],1.65)
tile('Pressure',640,768,384,128,[37,41,44],.56,.14)
for i in range(6):place(bar(.5,.14+i*.145,.943,.058),[13,16,19],-2)
if bus:
 for i in range(2):
  ad=bpy.data.images.load(str(D/('Tideway'+str(i)+'.png')))
  iw,ih=ad.size
  arr=np.empty(4*iw*ih,'f');ad.pixels.foreach_get(arr);arr=arr.reshape(ih,iw,4)
  tile('adLeft' if i==0 else 'adRight',0,512+148*i,1024,128)
  rgbmap[:]=255*arr[np.clip((v*ih).astype(int),0,ih-1),np.clip((u*iw).astype(int),0,iw-1),:3]
  hmap[:]=0;properties[:]=[1,.46,.04]
  bpy.data.images.remove(ad)
def textmaps():
 source=bpy.data.images.load(str(D/'labels.png'));arr=np.empty(1024*320*4,'f')
 source.pixels.foreach_get(arr);arr=arr.reshape(320,1024,4)[::-1,:,0];bpy.data.images.remove(source)
 for j,id in enumerate([['suv','van','truck','bus'].index(kind)]*2+[4,5,6,7,8,9]):
  name=['plateF','plateB','side','operator','freight','code','route','place'][j]
  tile(name,j*128,896,128,64,[(218,220,211),(225,170,48),(13,18,22),(206,25,38),(38,63,80),(206,25,38),(13,18,22),(13,18,22)][j])
  block=arr[id*32:id*32+32];yy,xx=np.where(block>.14)
  if len(xx):
   sx=np.clip((xx.min()+np.rint((u-.048)*np.ptp(xx)/.904)).astype(int),0,1023)
   sy=np.clip((yy.max()-np.rint((v-.149)*np.ptp(yy)/.702)).astype(int),0,31)
   place(block[sy,sx],[21,25,29] if j<2 else [221,225,211])
textmaps()
for i,(key,m) in enumerate(mats.items()):
 p=m.node_tree.nodes['Principled BSDF'].inputs
 color=255*np.clip(np.array(p['Base Color'].default_value[:3])**(1/2.2),0,1)
 tile('c'+key,i%32*32,960+i//32*32,32,32,color,p['Roughness'].default_value,p['Metallic'].default_value)
dy,dx=np.gradient(height)
norm=np.stack((-dx*.83,-dy*.83,np.ones_like(dx)),axis=-1);norm/=np.linalg.norm(norm,axis=-1,keepdims=True)
rgb*=1+np.random.default_rng(411).normal(0,.018,(N,N,1))
def image41(tag,data,srgb=False):
 key=kind+'_'+tag
 im=bpy.data.images.new(key,N,N,alpha=False,is_data=True)
 im.pixels.foreach_set(np.ascontiguousarray(np.dstack((data,np.ones_like(dx))),dtype='f').ravel())
 im.update();im.filepath_raw=str(D/(key+'.png'));im.file_format='PNG';im.save()
 if srgb:
  bpy.data.images.remove(im);im=bpy.data.images.load(str(D/(key+'.png')));im.colorspace_settings.name='sRGB'
 im.pack();return im
bodyMat=bpy.data.materials.new(kind+' body atlas');bodyMat.use_nodes=True
tree=bodyMat.node_tree;ns=tree.nodes;link=tree.links.new
def tex41(name,img,y):
 n=ns.new('ShaderNodeTexImage');n.image=img;n.location=(-832,y);return n.outputs[0]
bs=ns['Principled BSDF'].inputs
link(tex41('albedo',image41('Color',rgb/255,True),490),bs['Base Color'])
split=ns.new('ShaderNodeSeparateColor');split.location=(-439,105)
link(tex41('orm',image41('ORM',orm),116),split.inputs[0])
link(split.outputs[1],bs['Roughness']);link(split.outputs[2],bs['Metallic'])
normalnode=ns.new('ShaderNodeNormalMap');normalnode.location=(-390,-240)
link(tex41('normal',image41('Normal',norm*.5+.5),-251),normalnode.inputs[1]);link(normalnode.outputs[0],bs['Normal'])
