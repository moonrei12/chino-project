# Atlas relief in texel units. These tiles are generated in the bake, not in the fragment shader.
glyph={'W':'101101101111101','R':'110101110101101','N':'101111111111101','2':'111001111100111','8':'111101111101111','E':'111100110100111','C':'111100100100111'}
for tile,(x,y,w,h) in tiles.items():
 sl=np.s_[y:y+h,x:x+w]
 J,I=np.mgrid[:h,:w]
 u=np.clip((I+.5-9)/(w-18),0,1);v=np.clip((J+.5-9)/(h-18),0,1)
 def step(z,t=.006):return np.clip(z/t+.5,0,1)
 def band(z,width,feather=.009):return step(width-abs(z),feather)
 def coat(mask,col,r=.3,m=.25,ao=1.,height=None):
  a=np.asarray(mask)[...,None]
  C[sl]+=(np.array([int(col[i:i+2],16) for i in (0,2,4)])/255.-C[sl])*a
  O[sl]+=(np.asarray([ao,r,m])-O[sl])*a
  if height is not None:H[:]+=(height-H)*mask
 H=np.zeros_like(u)
 coat(1.,'0a0e14',.32,.17,.74)
 if tile in ['main','fog','tailLED','reflect']:
  aux=tile in ['fog','reflect']
  rear=tile in ['tailLED','reflect']
  a=np.minimum(u,1-u)*(1.7 if aux else 4.1)
  edge=np.minimum(a,np.minimum(v,1-v))
  mask=step(edge-.061,.023)
  coat(step(edge-.028),'262834',.24,.64,.85,.45)
  coat(mask,'65091b' if rear else '131e2a',.12,.42,.95,.85)
  if rear:
   coat(mask,'b30f22',.165,.32,.95,1.3)
   coat(mask*band(v-.418-.117*u,.128),'640717',.17,.44,.95,.6)
   ribs=mask*band(v-.46,.22)*band((u*48)%1-.5,.13,.12)
   coat(ribs,'95101b',.2,.4,.94,1.)
   if aux:
    coat(mask,'bd111c',.22,.35,.95,1.1)
    coat(mask*band(v-.65,.067),'fd4832',.15,.43,1.,1.6)
    H+=.17*np.sin(2*pi*u*29)*np.cos(2*pi*v*14)*mask
   else:
    for curve in [.72+.097*np.sin(u*pi),.17+.20*u]:
     coat(mask*band(v-curve,.066),'e41d2c',.145,.28,1.,1.66)
     coat(mask*band(v-curve,.024),'ff6051',.13,.3,1.,1.85)
    coat(mask*band(v-.33-.066*u,.052)*band(u-.23,.175),'e1e6e2',.13,.54,1.,1.49)
    coat(mask*band(v-.48-.086*u,.038)*band(u-.81,.126),'ff8120',.16,.36,1.,1.56)
  else:
   if aux:
    coat(mask*band((v*5.)%1-.5,.15,.075),'4d5860',.36,.57,.9,1.38)
   else:
    coat(mask*band(v-.842+.27*u**5,.046),'dceaf4',.136,.50,1.,1.4)
    coat(mask*band(v-.115-.125*u*u,.024),'a5adb4',.20,.69,1.,1.32)
    coat(mask*band(v-.34-.12*u,.045)*band(u-.782,.133),'ff9120',.18,.37,1.,1.44)
    coat(mask*band(u-.572,.061)*band(v-.45,.21)*band((u*33)%1-.5,.085,.09),'586677',.28,.5,.98,1.2)
   for at,rx,ry in ([(.487,.158,.220)] if aux else [(.175,.063,.266),(.371,.065,.277)]):
    dx=(u-at)/rx;dy=(v-.46)/ry
    r=np.hypot(dx,dy)
    coat(step(1.12-r,.06),'080c11',.31,.32,.72,.17)
    coat(step(1-r,.036),'a7b8c7',.192,.72,1.,2.)
    coat(step(.858-r,.036),'465563',.21,.7,.92,1.55)
    coat(step(.717-r,.036),'192532',.145,.51,.95,1.1)
    coat(step(.615-r,.04),'607c90',.108,.5,1.,1.28+2.6*np.sqrt(np.maximum(0,1.-(r/.622)**2)))
    coat(step(.32-r,.12),'3d566e',.12,.38)
    coat(band(r-.55,.034,.03)*step(dy-.1),'c4dbe4',.14,.54)
    coat(step(.14-np.hypot(dx+.172,dy-.21),.06),'f4faff',.119,.45)
  O[sl][:,:,1]*=.87
  H+=mask*.34*np.sin(u*pi)*np.sin(v*pi)
 elif tile in ['lower','upper']:
  z=v*(6 if tile=='lower' else 2)
  mesh=band(((u*49+v*12)%1)-.5,.056,.08)+band(((u*49-v*12)%1)-.5,.056,.08)
  coat(np.clip(mesh,0,1),'283037',.49,.32,.86,.34)
  rib=z%1-.5
  coat(band(rib,.15,.05),'2c333a',.29,.46,.96,1.35)
  coat(band(rib-.072,.05,.026),'57636c',.26,.61,.99,1.7)
  coat(band(rib+.143,.035,.03),'11161b',.46,.32,.82,.56)
 elif tile.startswith('plate'):
  coat(1.,'e3b546' if tile=='plateR' else 'e2e4de',.29,.09)
  for i,k in enumerate('WR28 NEC'):
   if k==' ':continue
   for ix,value in enumerate(glyph[k]):
    if value=='0':continue
    mark=band(u-.5-((i-3.5)*.057+(ix%3-1)*.013)/.524,.01275,.002)*band(v-.5-(.028-ix//3*.014)/.108,.066)
    coat(mark,'16181b',.32,.09,1.,.38)
  for pos in [.042,.958]:coat(step(.033-np.hypot((u-pos)*4.86,v-.5)),'74747a',.42,.71,.91,.67)
 else:
  a=(u-.5)*2;b=(v-.5)*2;r=np.hypot(a,b);angle=np.arctan2(b,a)
  if tile=='rotor':
   coat(1.,'1c2024',.46,.42,.8)
   coat(step(.89-r),'65676a',.38,.74,.92,1.)
   coat(step(.465-r),'2d3336',.45,.6,.9,.33)
   coat(band(r-.735,.107)*band((angle/pi*14)%1-.5,.085,.08),'333537',.44,.48,.72,.38)
   coat(band(a+.694,.169)*band(b,.376)*step(.941-r),'9b3927',.36,.45,1.,2.7)
   coat(band(a+.689,.1)*band(b,.307),'bf5138',.31,.39,1.,3.5)
   H+=np.sin(r*224)*.048
  else:
   coat(1.,'909ba1',.26,.72)
   coat(step(.64-r),'282e34',.25,.26,.92,.67)
   coat(band(r-.53,.028),'697380',.31,.66,1.,1.)
   for d in range(5):
    radius=np.hypot(a-.773*cos(d*2*pi/5),b-.773*sin(d*2*pi/5))
    coat(step(.146-radius),'15171a',.4,.5,.75,-.44)
    coat(step(.098-radius),'737d86',.22,.7,1.,.3)
 for j in range(2):H=(4*H+sum(np.roll(H,d,i) for d in [-1,1] for i in [0,1]))*.125
 N[sl]=norm(np.stack((-np.gradient(H,axis=1),-np.gradient(H,axis=0),np.ones_like(H)),axis=-1))*.5+.5
 print('PBR',tile,round(float(N[sl][:,:,:2].std()),4),flush=True)
