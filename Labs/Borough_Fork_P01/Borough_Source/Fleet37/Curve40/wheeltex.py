import numpy as np
def maps(kind):
 heavy=kind in ('truck','bus')
 N=512
 scale=.436
 u,v=np.meshgrid((np.arange(N,dtype='f')+.5)/N,(np.arange(N,dtype='f')+.5)/N)
 x=(u-.5)/scale;y=(v-.45)/scale
 q=np.hypot(x,y);a=np.arctan2(y,x)
 def sat(d):return np.clip(d,0,1)
 def S(d,b=.005):
  t=sat(.5+.5*d/b);return t*t*(3.-2.*t)
 def band(rad,w,b=.005):return S(w-np.abs(q-rad),b)
 def spots(n,r,phase=0):
  th=(a-phase+np.pi/n)%(np.pi*2/n)-np.pi/n
  return q*np.cos(th)-r,q*np.sin(th)
 def spot(n,r,size,phase=0):
  dx,dy=spots(n,r,phase)
  return S(size-np.hypot(dx,dy))
 rgb=np.zeros((*q.shape,3),dtype='f')
 rough=np.full_like(q,.565);metal=np.zeros_like(q);h=np.zeros_like(q)
 def layer(k,c,rho,m,d):
  rgb[:]=rgb*(1-k[:,:,None])+np.array(c,dtype='f')*k[:,:,None]
  rough[:]=rough*(1-k)+rho*k;metal[:]=metal*(1-k)+m*k;h[:]=h*(1-k)+d*k
 layer(q*0+1,[30,32,34],.61,0,.0)
 for p,t in [(.644,.008),(.663,.006),(.872,.006),(.903,.005),(.924,.008)]:
  layer(band(p,t),[37,39,41],.52,0,.004)
 layer(band(.809,.044)*S(np.cos(118*a+q*12)-.6,.3),[34,35,37],.56,0,.0015)
 layer(band(.706,.009)*S(np.cos(32*a)+.38,.2),[41,43,45],.55,0,.002)
 layer(S(.621-q),[11,13,16],.71,.06,-.004)
 layer(band(.578,.029),[150,158,164],.27,.88,.008)
 layer(band(.589,.011),[207,210,212],.21,.86,.017)
 layer(band(.551,.009),[61,66,69],.38,.78,.002)
 if kind=='suv':
  layer(S(.467-q),[68,71,74],.395,.79,-.008)
  layer(band(.433,.016),[86,89,91],.37,.72,-.008)
  layer(spot(29,.382,.011),[24,26,28],.51,.47,-.014)
  layer(S(.082-np.abs(x-.352))*S(.201-np.abs(y))*S(.452-q),[158,42,26],.39,.42,-.002)
  dx,dy=spots(5,0)
  edge=np.minimum(.083-np.abs(np.abs(dy)-(.055+.071*dx)),.16-np.abs(dy))
  blade=np.minimum(edge,np.abs(dy)-.019-.097*dx)
  layer(S(.571-q)*S(edge),[31,35,38],.32,.75,.001)
  layer(S(.568-q)*S(blade),[139,148,156],.264,.86,.013)
  layer(S(.559-q)*S(blade-.012),[197,204,209],.218,.91,.021)
 else:
  layer(S(.544-q),[147,155,160] if kind!='bus' else [126,135,140],.334,.8,.001)
  layer(band(.504,.018),[168,174,181],.275,.84,.007)
  n=10 if heavy else 14
  R=.070 if heavy else .053
  for offset,color,level in [(.012,[179,182,185],.007),(.001,[61,65,68],-.006),(-.011,[19,21,23],-.017)]:
   layer(spot(n,.418,R+offset,np.pi/n),color,.44 if offset<=.001 else .32,.8 if offset>0 else .22,level)
 hub=.279 if heavy else .195
 layer(S(hub+.013-q),[49,52,58],.438,.57,.002)
 layer(S(hub-q),[108,117,127],.333,.79,.013)
 layer(band(hub-.012,.006),[160,168,171],.3,.81,.017)
 layer(S((.139 if heavy else .101)-q),[63,70,77],.43,.68,.011)
 layer(S((.122 if heavy else .087)-q),[151,158,160] if kind!='suv' else [29,33,38],.283,.78,.028)
 n=8 if heavy else 5
 dx,dy=spots(n,.207 if heavy else .144)
 R=.033 if heavy else .025
 hexagon=np.maximum(np.abs(dx),np.abs(dx)*.5+np.abs(dy)*.866)
 layer(S(R+.012-np.hypot(dx,dy)),[41,46,50],.418,.4,.001)
 layer(S(R-hexagon),[202,206,209],.215,.9,.032)
 layer(S(R*.55-hexagon),[128,136,142],.31,.78,.033)
 # Isolated UV strip for rolling tread. Repeated around circumference.
 tv=(v-.905)/.08
 grooves=S(.045-np.abs((tv*4+.5)%1-.5),.023)
 blocks=S(.087-np.abs((u*8+.22*np.abs(tv-.5)*3.5)%1-.5),.04)
 strip=S(v-.896,.001)
 layer(strip,[31,33,35],.62,0,0)
 layer(strip*np.maximum(grooves,blocks),[14,16,18],.74,0,-.007)
 dy,dx=np.gradient(h,1/(N*scale))
 normal=np.stack((-dx,-dy,np.ones_like(q)),axis=-1)
 normal/=np.linalg.norm(normal,axis=-1,keepdims=True)
 rgb*=1+np.random.default_rng(73).normal(0,.017,q.shape)[:,:,None]
 orm=np.stack((1-sat(-h*18),rough,metal),axis=-1)
 def tex(name,data,srgb=False):
  key=kind+'_'+name
  im=bpy.data.images.new(key,N,N,alpha=False,float_buffer=False,is_data=True)
  im.colorspace_settings.name='Non-Color'
  im.pixels.foreach_set(np.ascontiguousarray(np.dstack((data,np.ones_like(q))),dtype='f').ravel())
  im.update();im.filepath_raw=str(D/(key+'.png'));im.file_format='PNG';im.save()
  if srgb:
   bpy.data.images.remove(im)
   im=bpy.data.images.load(str(D/(key+'.png')));im.colorspace_settings.name='sRGB'
  im.pack()
  return im
 m=bpy.data.materials.new('SE1 | '+kind+' wheel PBR');m.use_nodes=True
 tree=m.node_tree;ns=tree.nodes;link=tree.links.new
 def node(name,px,py):
  n=ns.new('ShaderNode'+name);n.location=(px,py);return n
 b=ns['Principled BSDF']
 def sample(key,src,py,srgb=False):
  n=node('TexImage',-840,py);n.image=tex(key,src,srgb)
  return n.outputs[0]
 link(sample('Wheel_BaseColor',rgb/255,460,True),b.inputs['Base Color'])
 split=node('SeparateColor',-438,60)
 link(sample('Wheel_ORM',orm,100),split.inputs[0])
 link(split.outputs[1],b.inputs['Roughness']);link(split.outputs[2],b.inputs['Metallic'])
 bump=node('NormalMap',-426,-302)
 link(sample('Wheel_Normal',normal*.5+.5,-275),bump.inputs['Color']);link(bump.outputs[0],b.inputs['Normal'])
 return m
