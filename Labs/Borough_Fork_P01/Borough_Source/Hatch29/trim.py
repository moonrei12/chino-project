# canopy ring; upper and lower stations share exact boundaries
def roof(s,u):
 a=abs(u);k=(s+.075)/1.635
 return (u*(.716+.016*sin(k*pi)-.029*k*k),s,1.481+.066*sin(k*pi)-.05*k*k-.052*a*a-.017*((1-k)*a**10+k*a*a))
R=[-.075,.005,.21,.46,.72,.99,1.25,1.48,1.56]
grid('Crown','body',lambda u,s:roof(s,u),U,R,(0,0,1),(640,896,640,640))
def screen(u,t,rear=False):
 bot=top(2.26 if rear else -.922,u);hi=roof(1.56 if rear else -.075,u)
 a=sin(t*pi)
 return (lerp(bot[0],hi[0],t)+u*.022*a,lerp(bot[1],hi[1],t)+(.029 if rear else -.041)*a*(1-u*u),lerp(bot[2],hi[2],t)+.025*a)
# Flush glazing. The visible aperture, ceramic border, rubber and pillar
# share points, including the short radii at the corners.
def glaze(name,form,norm,dims,cols,rows,ends,wind=False):
 l,r,b,t=dims
 def subdiv(n):return [0,.036]+[.113+.774*j/(n-4) for j in range(n-3)]+[.964,1]
 X=subdiv(cols);Y=subdiv(rows)
 def bounds(u,v,layer):
  if layer==3:return V(form(u,v if wind else .962*v))
  du=min(u,1-u);dv=min(v,1-v)
  corner=max(0,1-du/.091-dv/.11)**2
  edge=.012 if wind else .010
  x=lerp(l+(2-layer)*edge,r-(2-layer)*edge,u)+math.copysign((.015 if wind else .031)*corner,.5-u)
  ey=(2-layer)*(.017 if wind else .020)
  y=lerp(b+ey,t-ey,v)+math.copysign((.031 if wind else .036)*corner,.5-v)
  return V(form(x,y))+V(norm)*[-.004,-.002,.001][layer]
 # Only the perimeter carries the corner and border offsets.
 def inner(u,v):
  x=lerp(l+( .024 if wind else .020),r-(.024 if wind else .020),u)
  y=lerp(b+(.034 if wind else .040),t-(.034 if wind else .040),v)
  amount=max(0,1-min(u,1-u)/.091-min(v,1-v)/.11)**2
  x+=math.copysign((.015 if wind else .031)*amount,.5-u)
  y+=math.copysign((.031 if wind else .036)*amount,.5-v)
  return V(form(x,y))-V(norm)*.004
 grid(name,'glass',inner,X,Y,norm)
 for edge in range(4):
  def at(h,k):
   u,v=[(h,0),(1,h),(h,1),(0,h)][edge]
   return inner(u,v) if k==0 else bounds(u,v,k)
  for idx,mat in [(0,"trim"),(2,ends[edge])]:
   grid(name,mat,lambda h,i:at(h,idx).lerp(at(h,2 if idx==0 else 3),i),X if edge%2==0 else Y,1,norm)
for rear in [False,True]:
 name='Tailgate' if rear else 'Windscreen';sg=1 if rear else -1
 if rear:
  # Compound curvature, rounded lower corners and black ceramic frit.
  a,b=.153,.925
  def extent(t):
   d=max(0.,1-(t-a)/.212);h=max(0.,1-(b-t)/.116)
   return .914-.205*(1-sqrt(max(0,1-d*d)))-.091*(1-sqrt(max(0,1-h*h)))
  rows=[a+.212*(1-cos(i*pi/8)) for i in range(5)]+[.49,.68]+[b-.116*(1-cos(i*pi/6)) for i in reversed(range(4))]
  rear_cols=[i/6 for i in range(-6,7)]
  def plate(u,t,depth=0):
   return V(screen(u,t,True))+V((0,.51,.86))*depth
  grid(name,'glass',lambda u,t:plate(u*extent(t),t),rear_cols,rows,(0,1,1))
  for y,end in [(a,0),(b,1)]:
   w=extent(y)
   grid(name,'body',lambda u,v:plate(u,lerp(y,end,v)),[-1,-.965,-.93,-w]+[u*w for u in rear_cols[1:-1]]+[w,.93,.965,1],2,(0,1,1))
  for side0 in [-1,1]:
   grid(name,'body',lambda u,t:plate(side0*lerp(extent(t),1,u),t),[0,.47,1],rows,(0,1,1))
  def perimeter(inset):
   def pt(u,t):
    v=lerp(a+.038*inset,b-.05*inset,(t-a)/(b-a))
    return plate(u*(extent(t)-inset*.04),v,.003)
   return [pt(u,a) for u in rear_cols[:-1]]+[pt(1,t) for t in rows[:-1]]+[pt(u,b) for u in rear_cols[:0:-1]]+[pt(-1,t) for t in rows[:0:-1]]
  outer=perimeter(0);inner=perimeter(1);L=len(outer)
  geo(name,'black',outer+inner,[(i,(i+1)%L,L+(i+1)%L,L+i) for i in range(L)],True)

  # Pivot, arm, one-sided resting blade
  disk(name,'trim',plate(0,.221,.023),(0,.51,.86),.038,12)
  tube(name,'trim',[plate(u,v,h) for u,v,h in [(0,.221,.03),(.094,.231,.035),(.256,.263,.028),(.384,.267,.022)]],[.024,.017,.012,.009],6)
  line(name,'black',lambda t:plate(.117+.588*t,.263-.018*t*t,.011),.009,6)
  test=np.array([[screen(u,t,True) for u in np.linspace(-.87,.87,41)] for t in rows])
  assert np.max(abs(test-test[:,::-1]*[-1,1,1]))<1e-6
  assert np.max(np.diff(test[:,:,2],2,axis=1))<0
  print('Rear curvature: symmetric, no inflections, verified',test.shape,flush=True)
  continue
 glaze(name,lambda u,v:screen(2*u-1,v), (0,-.51,.86),(.027,.973,.032,.973),12,7,['trim','body','body','body'],True)
 # Twin blades parked on separate arcs below the sight line.
 def fw(u,t,depth):
  return V(screen(u,t,False))+V((0,-.51,.86))*depth
 for side0 in [-1,1]:
  pivot=-.345 if side0<0 else .512
  start=-.837 if side0<0 else -.039
  reach=.722 if side0<0 else .853
  def blade(t):
   return fw(start+reach*t,.129+.023*t+.006*sin(pi*t),.009)
  disk(name,'trim',fw(pivot,.048,.016),(0,-.51,.86),.023,10)
  tube(name,'trim',[fw(pivot,.048,.02),fw(pivot-.045,.084,.022),fw(start+.5*reach,.128,.019),blade(.5)],[.013,.010,.009,.007],5)
  line(name,'black',blade,.008,6)

for j,sg in enumerate([-1,1]):
 for k,(u0,u1,s0,s1) in enumerate([(-.922,.21,-.075,.21),(.21,1.42-.391*cos(5*pi/16),.21,1.062),(1.42-.391*cos(5*pi/16),2.26,1.062,1.56)]):
  name=['FrontDoor','RearDoor','Sail'][k]+str(sg)
  def sail(u,t):
   s=lerp(u0,u1,u);bot=top(s,sg);hi=roof(lerp(s0,s1,u),sg);a=sin(pi*t)
   return (lerp(bot[0],hi[0],t)+sg*.022*a,lerp(bot[1],hi[1],t),lerp(bot[2],hi[2],t)+.025*a)
  end=.612 if k==2 else 1.
  glaze(name,lambda u,t:sail(u*end,t),(sg,0,.35),
    ([.064,.957,.039,.945],[.052,.954,.039,.945],[.079,.953,.039,.945])[k],
    [7,7,6][k],6,['trim','body' if k==2 else 'black','body','body' if k==0 else 'black'])
  grid(name,'body',lambda u,t:sail(u*end,.962+.038*t),[0,.036,.113,.371,.629,.887,.964,1] if k<2 else [0,.036,.113,.5,.887,.964,1],1,(sg,0,.4))
  if k==2:
   grid(name,'body',lambda u,t:sail(lerp(end,1,u),t),5,[0,.036,.113,.5,.887,.964,1],(sg,0,.4))
   line('Tailgate','trim',lambda t:sail(1,t),.005,7)
  if k:line(name,'trim',lambda t:V(sail(0,t*.962))+V((sg*.002,0,0)),.004,6)
 line('Crown','black',lambda t:roof(lerp(-.075,1.56,t),sg*.934),.009,9)
 n='Mirror'+str(sg)
 rod(n,'trim',(sg*.863,-.688,.98),(sg*1.01,-.681,1.018),.035,8)
 orb(n,'body',(sg*1.018,-.695,1.041),(.119,.082,.07),10,5)
 orb(n,'mirror',(sg*1.021,-.652,1.04),(.102,.042,.056),8,4)
 rod(n,'pearl',(sg*1.045,-.772,1.032),(sg*1.125,-.717,1.033),.007,6)
# Spoiler and fin
def wingtip(u,t):
 return (u*(.683+.022*t),1.475+.257*t,roof(1.49,u)[2]+.004-.043*t+.017*sin(t*pi))
grid('Spoiler','body',wingtip,U,4,(0,0,1))
for sg in [-1,1]:
 grid('Spoiler','body',lambda t,v:V(wingtip(sg,t)).lerp(V(screen(sg,.995-.218*t,True)),v),4,1,(sg,0,0))
grid('Spoiler','trim',lambda u,t:V(wingtip(u,1)).lerp(V(screen(u,.794,True)),t),U,1,(0,1,-1))
line('Spoiler','black',lambda t:((2*t-1)*.705,1.73,roof(1.49,2*t-1)[2]-.043),.018,12)
line('Spoiler','red',lambda t:((2*t-1)*.32,1.744,roof(1.49,(2*t-1)*.45)[2]-.041),.012,7)
orb('Aerial','black',(0,1.224,1.496),(.039,.124,.053))
def emboss(q,r,d=0):
 return V(frame_surface(q,.448+.137*r,1))+V((0,d,0))
for sg in [-1,1]:
 def edgepoint(t):
  q=lin(t,[(0,.468),(.055,.52),(.13,.545),(.32,.566),(.72,.62),(1,.646)])
  return emboss(sg*q,.28+.72*t,.0025)
 line('Tailgate','trim',edgepoint,.007,8)
 for q in [.283,.782]:
  p=emboss(sg*q,.118,.004)
  ax=(sg*(.48 if q>.5 else .035),1,0)
  ring('Park','trim',p,ax,[(-.004,.017),(.001,.013)],6)
  disk('Park','body',p,ax,.0129,8)
line('Tailgate','black',lambda t:emboss(.936*(t-.5),.28,.004),.008,7)
line('Tailgate','trim',lambda t:emboss(.694*(t-.5),.95,.001),.009,5)
orb('Latch','trim',(0,2.293,.869),(.073,.012,.02),12,4)
disk('Latch','lens',(0,2.301,.866),(0,1,-.25),.008,6)
tube('Aerial','body',[(0,1.221,1.513),(0,1.293,1.592),(0,1.31,1.61)],[.035,.019,.006])
# Grille bands, air intakes and a rolled lower lip
def oval(n,k,cx,y,z,w,h,sg=-1,N=24,lip=0,taper=0):
 def fn(t):
  a=t*2*pi;u=cos(a);v=sin(a);v=math.copysign(abs(v)**.48,v);u=math.copysign(abs(u)**.53,u)
  return (cx+u*w*(1+taper*v),y,z+v*h)
 ps=[fn(i/N) for i in range(N)]
 tile='lower' if h>.1 else 'upper'
 tex=[atlas(tile,.5+(p[0]-cx)/(2*w*(1+abs(taper))),.5+(p[2]-z)/(2*h)) for p in ps]
 geo(n,'body',[(cx,y,z)]+ps,[[0,1+(i+1)%N,1+i] for i in range(N)],False,[atlas(tile,.5,.5)]+tex)
 tube(n,'alloy',ps,lip,3,True)
oval('Grille','mesh',0,-2.296,.394,.504,.144,-1,24,.008,-.083)
oval('Grille','black',0,-2.295,.613,.397,.047,-1,20,.006,.1)
# Lower trim and rim follow the painted bumper instead of floating beyond its corners.
for f in [-1,1]:
 def skirt(u,t):
  p=V(frame_surface(u,.03+t*(.424 if f>0 else .03),f))
  return p+V((.006*u,.008*f,-.013*(1-t)))
 if f<0:grid('Valance','trim',skirt,us,1,(0,f,0))
 if f>0:line('Valance','slate',lambda t:skirt((2*t-1)*1.17,.997),.005,18)
line('Tailgate','alloy',lambda t:emboss((2*t-1)*.383,.977,.004),.005,12)
for sg in [-1,1]:
 ring('Diffuser','chrome',(sg*.53,2.247,.222),(0,1,0),[(-.122,.046),(.023,.046),(.024,.038)],9)
 disk('Diffuser','black',(sg*.53,2.25,.222),(0,1,0),.039,8)
# Both projector assemblies and lower lamps close against the perimeter stations.
for f in [-1,1]:
 rear=f>0
 for s in [-1,1]:
  for aux in [False,True]:
   n=('Reflector' if rear else 'Fog') if aux else ('TailLamp' if rear else 'HeadLamp')
   n+=str(s)
   Q0=[q for q in stations if (.554<=q<=.813 if aux else .41<=q<=1.094)]
   T0=T[3:8] if aux else T[9:14]
   def pp(u,t,d=0):
    q=lerp(Q0[0],Q0[-1],u);v=lerp(T0[0],T0[-1],t)
    x,y,z=frame_surface(s*q,v,f)
    ang=lin(q,[(0,0),(.41,.06),(.625,.23),(.781,.49),(.90,.83),(1.055,1.29),(1.2,1.54)])
    return (x-s*sin(ang)*d,y-f*cos(ang)*d,z)
   # Keep stations on every break in the opening. Positive offsets point inward.
   U0=[(q-Q0[0])/(Q0[-1]-Q0[0]) for q in Q0];V1=[(t-T0[0])/(T0[-1]-T0[0]) for t in T0]
   normal=(s*.52,f,0)
   # UV-mapped optics on a single recessed face. Its edge shares the exact mouth,
   # replacing the transparent cover and overlapping projector/louvre geometry.
   tile=('reflect' if aux else 'tailLED') if rear else ('fog' if aux else 'main')
   def optic(u,v):
    return pp(u,v,(.006 if aux else .009)*sin(pi*u)**.55*sin(pi*v)**.45)
   patch(n,tile,optic,U0,V1,normal)
# Fine lower edge, moulded ribs and a slim painted lip over the valance.
line('Valance','rubber',lambda u:V(frame_surface((2*u-1)*1.04,.167,1))+V((0,.003,0)),.007,22)
for q in [-.384,-.206,.206,.384]:
 grid('Valance','rubber',lambda u,v:V(frame_surface(q,.165*v,1))+V((.013*u,.011*(1-v),-.018*(1-v))),[-1,0,1],1,(0,1,0))
# Original plate typography is part of the atlas.
for f in [-1,1]:
 z=.683 if f==1 else .463
 delta=.066 if f>0 else 0
 box('Plinth','trim',(0,f*(2.299-delta),z),(.552,.043,.136))
 patch('Plinth','plateR' if f>0 else 'plateF',lambda u,t:((u-.5)*.524*f,f*(2.324-delta),z+.108*(t-.5)),[0,.5,1],[0,1],(0,f,0))
# UK right-hand cabin
for s in [-1,1]:
 for j,y in enumerate([-.11,.925]):
  n='Seat'+str(s)+'_'+str(j);x=s*.408
  box(n,'seat',(x,y,.529),(.54,.587,.133))
  box(n,'seat',(x,y+.227,.807),(.502,.156,.542),-.164)
  for k in [-1,1]:
   if j==0:box(n,'leather',(x+k*.237,y+.169,.794),(.093,.135,.44),-.164)
   rod(n,'chrome',(x+.086*k,y+.265,1.0),(x+.086*k,y+.28,1.16),.012,5)
  orb(n,'cabin',(x,y+.287,1.145),(.176,.091,.105),10,5)
box('Dash','cabin',(0,-.815,.806),(1.626,.462,.204))
box('Console','slate',(0,-.31,.64),(.257,.85,.282))
box('Console','trim',(0,-.565,.93),(.31,.05,.166))
box('Console','lens',(0,-.535,.93),(.28,.015,.139))
tube('RHD','trim',[(.411+.181*cos(i*pi/7),-.465+.046*sin(i*pi/7),.926+.165*sin(i*pi/7)) for i in range(14)],.019,3,True)
for i in [0,pi,1.5*pi]:rod('RHD','slate',(.411,-.465,.926),(.411+.181*cos(i),-.465+.046*sin(i),.926+.165*sin(i)),.024,6)
orb('RHD','cabin',(.411,-.454,.926),(.087,.041,.064))
box('Shelf','cabin',(0,1.662,.96),(1.53,.634,.077))
