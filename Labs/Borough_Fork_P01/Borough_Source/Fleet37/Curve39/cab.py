def path3(m,f,a,b,R=.004,n=30):pipe(m,[f(t) for t in seq(a,b,n)],R)
def ribbon(m,f,nu=32,nv=12,flip=False,trim=None):
 surf(m,f,seq(0,1,nu),seq(0,1,nv),flip)
 if trim:
  ma,R=trim
  for a in (0,1):
   path3(ma,lambda t:f(t,a),0,1,R,nu);path3(ma,lambda t:f(a,t),0,1,R,nv)
def clipped(v,a,b):
 return a*((max(0,1-v/b))**3+(max(0,1-(1-v)/b))**3)
def screen(e,lo,hi):
 group('Windscreen' if e<0 else 'Rear screen')
 def glass(t,v,d=.009):
  u=(t*2-1)*(.89-.029*v-clipped(v,.069,.121))
  return panel(e,u,mix(lo,hi,v)-.017*u*u*(.45+v),d)
 ribbon('Visor',lambda t,v:glass(t,v,.004),54,28,e==1,('Seal',.006))
 ribbon('Glass',lambda t,v:glass(.021+.958*t,.054+.908*v),54,28,e==1)
 for end in [0,1]:
  ribbon('Seal',lambda t,v:glass(t,abs(end-v*(.067 if end==0 else .061)),.015),62,7)
  ribbon('Seal',lambda t,v:glass(abs(end-.036*t),v,.015),6,32)
 if e<0:
  for c in [.268,.737]:
   p=glass(c,.055,.024)
   rod('Piano',p,glass(c+.078,.137,.029),.009)
   path3('Seal',lambda t:glass(t,.126+.13*(t-c),.031),c-.19,c+.236,.009,18)
   oval('Seal',p,(.021,.023,.012))
  ribbon('Seal',lambda t,v:glass(.5+(.10+.08*v)*(t-.5),.9+.091*v,.011),18,6)
 else:
  for v in seq(.16,.855,9):path3('Steel',lambda t:glass(t,v,.010),.083,.917,.0008)
  rod('Piano',glass(.46,.11,.021),glass(.53,.194,.024),.014)
  path3('Piano',lambda t:glass(t,.192,.025),.4,.789,.009)
screen(-1,belt+.032,1.709 if suv else 2.151)
if suv:screen(1,1.242,1.697)
for s in [-1,1]:
 group('Side glazing '+str(s))
 def flank(t,v,d=.008):
  z=mix(1.109 if suv else 1.236,1.686 if suv else 2.095,v)
  if suv:
   a=A(max(z,belt+.014))+.075+.068*sm(belt+.033,1.104,z)
   b=1.99-.19*v-.249*v**3
   y=mix(a,b,t)+clipped(v,.074,.141)*(1-2*t)
   z+=.096*t*t*(1-v)+.024*sin(pi*t)*v-.06*t**5*v
  else:
   a=A(max(z,belt+.014))+.025+.014*v
   y=mix(a,-.357,t)+clipped(v,.104,.133)*(1-2*t)
   z+=.049*t*(1-v)+.015*sin(pi*t)*v
  return side(s,y,z,d)
 ribbon('Piano',lambda t,v:flank(t,v,.005),62,42,s<0,('Seal',.009))
 if suv:
  spans=[(.019,.451,-.012),(.491,.789,-.032),(.814,.977,-.029)]
 else:spans=[(.031,.936,0)]
 for i,(a,b,delta) in enumerate(spans):
  def lite(t,v):
   v=.041+.91*v
   # Trim central pillars to constant physical position.
   start=flank(0,v);end=flank(1,v)
   def unit(u):
    if u<.1 or u>.90:return u
    Y=(.32-.049*v if u<.6 else 1.299-.138*v)+(.052 if u in [.491,.814] else -.052)
    return (Y-start.y)/(end.y-start.y)
   return flank(mix(unit(a),unit(b),t)+clipped(v,.013,.095)*(1-2*t),v,.011)
  ribbon('Glass',lite,36,35,s<0,('Seal',.004))
  for a1 in [0,1]:
   ribbon('Seal',lambda t,v:lite(abs(a1-.019*t),v)+V((.003*s,0,0)),4,38)
   ribbon('Seal',lambda t,v:lite(t,abs(a1-.018*v))+V((.003*s,0,0)),38,4)
 if suv:
  for v in [0,1]:path3('Alloy',lambda t:flank(t,v,.013),.004,.995,.008,50)
  path3('Alloy',lambda v:flank(1,v,.012),0,1,.008)
  path3('Seal',lambda v:side(s,.32-.049*v,mix(1.12,1.683,v),.015),0,1,.003)
 else:
  group('Cargo pressing '+str(s))
  for a,b in [(-.20,1.154),(1.233,2.435)]:
   def recess(t,v):
    z=mix(1.30,2.105,v);y=mix(a,b,t)+(1-2*t)*clipped(v,.086,.134)
    d=.003+.015*sm(.012,.047,min(t,v,1-t,1-v))-.016*sm(.046,.082,min(t,v,1-t,1-v))
    return side(s,y,z,d)
   ribbon('Paint',recess,56,42,s<0)
  for z,a,b,R,m in [(2.214,-.66,2.452,.014,'Seal'),(2.236,-.663,2.452,.012,'Paint'),(1.181,.826,2.468,.032,'Fascia'),(1.191,.825,2.468,.009,'Steel')]:
   path3(m,lambda y:side(s,y,z,.011),a,b,R,52)
  ribbon('Fascia',lambda t,v:side(s,mix(-1.294,1.291,t)+clipped(v,.038,.163)*(1-2*t),.399+.219*v,.012+.012*sin(v*pi)),64,12,s<0)
  for y in [-1.161,1.188,2.331]:
   box('Orange',(s*(width(y,.49)+.03),y,.49),(.025,.087,.034),.009)
 for j,(bottom,top,z0,z1) in enumerate([(-1.018,-.918,.33,1.113),(.302,.32,.33,1.129),(1.062,1.30,.347,1.18)] if suv else [(-1.269,-1.324,.302,1.233),(-.285,-.293,.296,2.16),(1.182,1.188,.309,2.16)]):
  group(('Front door ' if j==0 else 'Rear door ' if suv else 'Side slider ')+str(s))
  path3('Seal',lambda t:side(s,mix(bottom,top,t*t if j==2 else t),mix(z0,z1,t),.0025),0,1,.004,76)
  if j:
   y=top-(.183 if suv else .154) if j==1 or suv else -.037;z=(.961 if j==1 else 1.009) if suv else 1.088
   q=side(s,y,z,.006)
   oval('Seal',q,(.012,.105,.036))
   oval('Paint' if suv else 'Fascia',q+V((s*.019,0,.006)),(.027,.109,.021 if suv else .028))
   if suv:oval('Alloy',q+V((s*.04,0,.011)),(.007,.082,.006))
   else:disk('Steel',q.x+s*.048,y+.067,z,.011)
 group('Mirror '+str(s))
 y=-.76 if suv else -1.421;z=1.182 if suv else 1.43
 p=side(s,y,z)
 q=V((s*(w+.103),y-.026,z+.059))
 oval('Piano',p,(.054,.105,.052))
 rod('Fascia',p,q-V((0,0,.054)),.033)
 if suv:
  oval('Seal',q,(.146,.091,.071));oval('Paint',q+V((0,-.007,.021)),(.147,.09,.063))
  oval('Lens',q+V((0,-.086,.003)),(.103,.009,.009))
  oval('Steel',q+V((0,.073,.007)),(.116,.017,.048))
 else:
  box('Fascia',q,(.226,.171,.339),.067)
  box('Steel',q+V((0,.079,0)),(.166,.043,.269),.019)
  box('Seal',q+V((0,.101,-.067)),(.155,.004,.009),.002)
  rod('Fascia',p+V((0,0,-.066)),q-V((0,0,.114)),.035)
  oval('Lens',q+V((s*.089,-.059,-.042)),(.031,.018,.058))
