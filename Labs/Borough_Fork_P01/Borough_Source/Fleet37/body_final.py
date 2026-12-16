# Horizontal belt sections. Dense samples kept for primary reflection and wheel cuts.
def ringpts(X,F,B,R,n=8,steps=0):
 pts=[]
 for i,(u,v) in enumerate([(X-R,F+R),(X-R,B-R),(-X+R,B-R),(-X+R,F+R)]):
  for k in range(n+1):
   a=(i-1)*pi/2+pi*k/(2*n)
   pts.append((u+R*cos(a),v+R*sin(a)))
  if steps and i in [0,2]:
   for k in range(1,steps):pts.append((X if i==0 else -X,F+R+(B-F-2*R)*(k/steps if i==0 else 1-k/steps)))
 return pts
def loft(m,levels,R=.17,b=0,cap=True):
 grid(m,[[(x,y,z) for x,y in ringpts(X,F,B,min(R,X*.48,(B-F)*.43))] for z,X,F,B in levels],True,cap,True,b)
def panel(m,e,z1,z2,x0,x1,y,rad=.04,inset=.0):
 # radiused lens surround, laid into the end cap
 R=min(rad,(z2-z1)*.445,(x1-x0)*.41)
 pts=ringpts((x1-x0)*.5,z1,z2,R,5)
 rows=[[(x+(x0+x1)/2,y+e*d,z) for x,z in pts] for d in [-.015,.0]]
 grid(m,rows,True,True,False,.003)
def fascia(m,e,x,z,a,h,y,b=.018):
 panel(m,e,z-h/2,z+h/2,x-a/2,x+a/2,y,b)
def plate_at(e,y,z):
 fascia('Seal',e,0,z,.563,.142,y,.021)
 fascia('Ivory' if e<0 else 'Yellow',e,0,z,.521,.112,y+e*.01,.009)
 label(plate,'Ink',0,y+e*.014,z,.105,e)
def glassbar(s,a,b,rad=.012,m='Seal'):
 line(m,[(s*x,y,z) for x,y,z in (a,b)],rad)
def sidepane(s,m,poly):
 pts=[(s*x,y,z) for x,y,z in poly]
 inset(m,pts);line('Seal',pts+[pts[0]],.012)
def mirrors(y,z,span):
 for s in [-1,1]:
  group('Mirror '+str(s))
  line('Piano',[(s*(w-.065),y,z),(s*(w+.077),y,z+.048),(s*(w+span),y+.041,z+.082)],.028)
  h=.39 if heavy else .227 if van else .148;X=s*(w+span)
  box('Fascia' if not suv else 'Paint',(X,y+.035,z+.118),(.163 if heavy else .216,.148,h),.052)
  box('Seal',(X,y+.095,z+.118),(.153 if heavy else .209,.061,h*.94),.024)
  box('Steel',(X,y+.128,z+.118),(.13 if heavy else .182,.014,h*.83),.006)
  if heavy:line('Seal',[(X,y,z+.205),(X,y,z+.45),(s*(w-.05),y+.09,z+.45)],.018)
  else:box('Lens',(X,y-.041,z+.102),(.145,.008,.014),.003)
def wipe(F,Z,rake,X):
 group('Screen hardware')
 for s in [-1,1]:
  a=s*X*.44
  rod('Fascia',(a,F-.025,Z+.014),(a+.18,F+.088*rake-.029,Z+.088),.014)
  line('Seal',[(a-X*.31,F+.117*rake-.027,Z+.117),(a+.14,F+.086*rake-.035,Z+.086),(a+X*.46,F+.064*rake-.027,Z+.064)],.015)
def body(m,F,B,belt,sill,R):
 rows=[]
 for k,t in enumerate([0,.035,.11,.32,.67,.82,.855,.89,.97,1.]):
  strip=[]
  for x,y in ringpts(w,F,B,R,10,230):
   d=min(abs(y-ax),abs(y+ax));rr=r+.062
   base=sill
   if d<rr:
    arch=r+sqrt(max(0,rr*rr-d*d))
    base=max(sill,arch)
   elif d<rr+.04:base=max(sill,r-(r-sill)*(d-rr)/.04)
   z=base+(belt-base)*t
   f=(.041,.014,.002,.0,.009,.006,.001,.002,.012,.033)[k] if suv else (.026,.011,.002,0.,.003,.003,.001,.001,.004,.012)[k]
   # Long side panels have a continuous shoulder independent of wheel opening.
   if d<rr+.065 and abs(x)>w-.025:f*=.25
   strip.append((x*(1-f/w),y,z))
  rows.append(strip)
 grid(m,rows,True,False,True)
 inset(m,rows[-1])
 for s in [-1,1]:
  for cy in [-ax,ax]:
   if cy<F or cy>B:continue
   rr=r+.062
   def path(R,X):
    return [(s*X,cy+R,sill)]+[(s*X,cy+R*cos(i*pi/38),r+R*sin(i*pi/38)) for i in range(39)]+[(s*X,cy-R,sill)]
   grid('Fascia',[path(rr+.043,w-.011),path(rr+.039,w+.006),path(rr+.028,w+.014),path(rr-.006,w+.011),path(rr-.01,w-.012),path(rr-.01,w-.27)],False,False,True)
   inset('Well',path(rr-.01,w-.26))
   if heavy or van:box('Fascia',(s*(w-.123),cy+rr+.03,.24),(.258,.031,.34),.01)
def seam(s,y,a,b,width=.006):
 line('Seal',[(s*(w-.013),y,a),(s*(w+.003),y,a+.078),(s*(w+.002),y,b-.048),(s*(w-.009),y,b)],width)
def handle(s,y,z):
 box('Seal',(s*(w+.001),y,z),(.024,.248,.067),.012)
 box('Alloy' if suv else 'Fascia',(s*(w+.027),y,z+.009),(.038,.187,.033),.013)
def lamps(e,Y,z):
 for s in [-1,1]:
  x=s*(w-.381);h=.148 if suv else .213
  fascia('Seal',e,x,z,.509,h+.04,Y,.057)
  fascia('Piano' if e<0 else 'Red',e,x,z,.49,h+.018,Y+e*.009,.049)
  for k in [-1,1]:
   u=x+k*.092
   if e<0:
    for j,(m,a) in enumerate([('Steel',.056),('Piano',.043),('Lens',.032)]):
     rod(m,(u,Y-.016-j*.004,z-.01),(u,Y-.023-j*.004,z-.01),a,24)
   else:fascia('Tail',e,u,z-.023,.167,.021,Y+.017,.006)
  fascia('Lamp' if e<0 else 'Tail',e,x,z+h*.31,.432,.019,Y+e*.029,.006)
  fascia('Orange' if e<0 else 'Lens',e,x+s*.185,z-.038,.072,.023,Y+e*.028,.008)
def face(y,base):
 group('Bumper front')
 fascia('Fascia',-1,0,.403,2*w-.178,.302,y-.01,.10)
 fascia('Well',-1,0,.46,w*1.02,.26,y-.028,.073)
 for i in range(4):fascia('Fascia',-1,0,.379+i*.046,w*.95,.014,y-.037,.005)
 for s in [-1,1]:
  x=s*(w-.253)
  fascia('Piano',-1,x,.43,.231,.165,y-.023,.057)
  fascia('Steel',-1,x,.43,.145,.068,y-.03,.027)
  fascia('Lens',-1,x,.432,.12,.039,y-.036,.017)
 fascia('Steel',-1,0,.272,w*1.32,.055,y-.023,.024)
 if not heavy:
  group('Optics front')
  lamps(-1,y-.013,base-.15)
  a=2*w-1.28
  fascia('Steel',-1,0,base-.155,a+.035,.252,y-.012,.055)
  fascia('Well',-1,0,base-.155,a,.227,y-.019,.044)
  for j in range(12):
   fascia('Fascia',-1,(j/11-.5)*(a-.058),base-.154,.018,.17,y-.03,.006)
  fascia('Alloy',-1,0,base-.092,a-.02,.02,y-.038,.007)
 plate_at(-1,y-.057,.497 if not truck else .429)
def cabin(F,B,Z,top,topF,topB,X,T,pillars,R=.14):
 group('Glasshouse')
 loft('Glass',[(Z,X,F,B),(top,T,topF,topB)],R)
 group('Upper frame')
 loft('Paint',[(top-.008,T+.014,topF-.016,topB+.016),(top+.039,T+.006,topF-.004,topB+.009),(top+.064,T-.034,topF+.037,topB-.028),(top+.078,T-.145,topF+.145,topB-.114)],R,.004)
 for s in [-1,1]:
  for j,(a,b,d) in enumerate(pillars):
   mat='Paint' if j in [0,len(pillars)-1] else 'Piano'
   p0=[(s*(X+.009),a-d*.5,Z-.008),(s*(X+.009),a+d*.5,Z-.008),(s*(T+.012),b+d*.5,top+.008),(s*(T+.012),b-d*.5,top+.008)]
   inset(mat,p0)
   for k in [0,1]:line('Seal',[p0[k],p0[3-k]],.008)
  for f,tf,sign in [(F,topF,1),(B,topB,-1)]:
   for k in range(8):
    pts=[]
    for z,x,y in [(Z,X,f),(top,T,tf)]:
     pts.append([(s*(x-R+(R+.012)*sin(i*pi/16)),y+sign*(R-(R+.012)*cos(i*pi/16)),z) for i in (k,k+1)])
    grid('Paint',pts)
  line('Alloy' if suv else 'Seal',[(s*X,F+R,Z),(s*X,B-R,Z)],.019)
  line('Seal',[(s*T,topF+R,top),(s*T,topB-R,top)],.011)
 box('Fascia',(0,F+.22,Z+.008),(X*1.77,.36,.069),.03)
 for s in [-1,1]:
  box('Seat',(s*.428,topF+.38,Z+.08),(.45,.15,.54),.067)
  box('Seat',(s*.428,topF+.406,Z+.42),(.29,.141,.205),.052)
 wipe(F,Z,(topF-F)/(top-Z),X)
if suv:
 group('Lower panels')
 body('Paint',-l,l,1.081,.234,.177)
 face(-l,1.04)
 group('Bonnet')
 loft('Paint',[(1.079,.973,-l+.005,-1.02),(1.106,.931,-l+.055,-1.021),(1.142,.754,-l+.22,-1.06)],.16,.012)
 for s in [-1,1]:
  line('Seal',[(s*.698,-2.377,1.111),(s*.736,-2.214,1.143),(s*.769,-1.118,1.14)],.006)
 cabin(-1.205,2.356,1.09,1.752,-.489,1.948,.957,.796,[(-.989,-.295,.107),(.233,.255,.125),(1.263,1.217,.132),(1.995,1.645,.417)],.163)
 group('Roof')
 for s in [-1,1]:
  line('Steel',[(s*.707,-.331,1.804),(s*.707,-.22,1.861),(s*.707,1.65,1.861),(s*.707,1.791,1.808)],.022,12)
 box('Piano',(0,.42,1.832),(1.19,1.316,.014),.006)
 group('Tailgate')
 box('Paint',(0,1.989,1.759),(1.596,.259,.085),.041)
 box('Tail',(0,2.12,1.75),(.744,.018,.019),.007)
 loft('Paint',[(1.077,.97,2.006,2.444),(1.137,.934,2.053,2.398)],.113,.016)
 lamps(1,l+.012,.938)
 fascia('Piano',1,0,.93,.83,.105,l+.02,.03)
 fascia('Red',1,0,.966,.83,.023,l+.029,.01)
 line('Seal',[(.025,2.353,1.155),(.135,2.317,1.191),(.61,2.304,1.212)],.018)
 mirrors(-.875,1.11,.098)
