exe(pre[pre.index('base=.216'):pre.index('def surf(')],'body functions')
arch=r+.061;cut=r+arch+.035
# Screen reveals run on common rails with the A pillars.
U=lin(-1,1,24)
def facegrid(e,ma,Z):
 grid(ma,[[panel(e,u,z) for u in U[::-e]] for z in Z])
group('Bumper front')
joinZ=.337 if suv else .646
facegrid(-1,'Fascia',lin(base,joinZ,4))
group('Apron front')
facegrid(-1,'Paint',sorted(set([joinZ,brow]+[z for z,y,k in nose if joinZ<z<brow]+[.823,.93])))
group('Bumper rear')
rz=.352 if suv else .441
facegrid(1,'Fascia',lin(base,rz,3))
group('Tailgate rear')
facegrid(1,'Paint',sorted(set([rz,1.19 if suv else edge]+[z for z,y,k in tail if rz<z<(1.19 if suv else edge)]+([.54,.581,.72,.96] if suv else []))))
# Bonnet seam constant in panel coordinates. The raised surface rotates as one unit.
start=brow+.013
endZ=belt-.022 if suv else 1.242
def edgeU(z):return .765+.065*sm(start,endZ,z)
def hood(t,z,extra=0):return panel(-1,(2*t-1)*edgeU(z),z,extra)
group('Apron front')
facegrid(-1,'Paint',[brow,start])
group('Cowl front')
facegrid(-1,'Paint',lin(endZ,belt,4))
Z=sorted(set(lin(start,endZ,9)+[z for z,y,k in nose if start<z<endZ]))
for s in [-1,1]:
 grid('Paint',[[panel(-1,s*mix(edgeU(z),1,t),z) for t in splitset(5)[::s]] for z in Z])
 pipe('Seal',[panel(-1,s*edgeU(z),z,.001) for z in Z],.004)
group('Bonnet')
outer=[[hood(t,z) for t in splitset(20)] for z in Z]
inner=[[p+V((0,.006,-.017)) for p in row] for row in outer]
grid('Paint',outer);grid('Sump',[row[::-1] for row in inner])
for i in [0,-1]:
 grid('Paint',[outer[i],inner[i]])
 grid('Paint',[[row[i] for row in rows] for rows in [outer,inner]])
for t in [.14,.86]:
 pipe('Fascia',[hood(t,z)+V((0,.007,-.022)) for z in Z],.013)
pipe('Seal',outer[0],.004)
hinge=V((0,max(p.y for p in outer[-1]),endZ-.012))
group('EngineBay')
yfront=max(p.y for p in outer[0] if abs(p.x)<.65)+.019
yback=hood(.5,endZ).y-.023
assert yback-yfront>.28
def enginept(t,v,dh=0):return V(((t-.5)*1.318,mix(yfront,yback,v),start-.154+(endZ-start)*v*.69+dh))
patch('Motor',lambda t,v:enginept(t,v),10,6)
for a in [0,1]:
 grid('Sump',[[enginept(t,a,d) for t in splitset(10)] for d in [-.19,.036]])
 grid('Sump',[[enginept(a,v,d) for v in splitset(6)] for d in [-.19,.014]])
 grid('Fascia',[[enginept(a,v) for v in splitset(6)],[hood(a,z)+V((0,0,-.066)) for z in lin(start,endZ,6)]])
# A shallow engine cover, battery and fuse box with projected detail and manifold.
for x,y,dx,dy0,h0 in [(.486,.556,.409,.616,.068),(.844,.532,.206,.354,.036),(.157,.362,.177,.276,.039)]:
 def unit(t,v):return x+(t-.5)*dx,y+(v-.5)*dy0
 patch('Motor',lambda t,v:enginept(*unit(t,v),h0),4,3,False,unit)
 for a in [0,1]:
  for f in [lambda t:unit(a,t),lambda t:unit(t,a)]:
   grid('Sump',[[enginept(*f(t),d) for t in [0,1]] for d in [-.008,h0]])
for x,y,m in [(.151,.717,'Slate'),(.843,.81,'Yellow')]:rod(m,enginept(x,y),enginept(x,y,.027),.031,8)
for shift in [0,.055]:pipe('Seal',[enginept(x,y+shift,.031) for x,y in [(.629,.314),(.681,.26),(.78,.186),(.918,.19),(.936,.36)]],.013)
for s in [-1,1]:
 rod('Steel',V((s*.601,hinge.y-.07,endZ-.104)),V((s*.601,hinge.y,endZ-.065)),.012)
# Longitudinal strips around wheel openings.
group('Flanks')
for s in [-1,1]:
 for lo,hi,n in [(None,-ax-arch,3),(-ax+arch,ax-arch,13),(ax+arch,None,4)]:
  grid('Paint',[[side(s,mix(A(z) if lo==None else lo,B(z) if hi==None else hi,t),z) for t in splitset(n)[::s]] for z in sorted(set([base,.307,.344,.41,r,.498,.624,.733,cut])) if z<=cut])
 for c in [-ax,ax]:
  arc=lin(0,pi,18)
  grid('Paint',[[side(s,c-arch*cos(a),mix(r+arch*sin(a),cut,t)) for a in arc[::s]] for t in splitset(3)])
  def span(R):return [(c-R,base)]+[(c-R*cos(t),r+R*sin(t)) for t in arc]+[(c+R,base)]
  grid('Well',[[side(s,y,z,d) for y,z in span(arch)][::s] for d in [-.26,0]])
  grid('Fascia',[[side(s,y,z,d) for y,z in span(arch+off)][::s] for off,d in [(-.01,-.025),(-.007,.02),(.022,.024),(.047 if suv else .028,.0)]])
  inset('Well',[(s*(w-.26),y,z) for y,z in span(arch)][::-s])
 grid('Fascia',[[side(s,t,z,.009) for t in lin(-ax+arch,ax-arch,10)[::s]] for z in [base,.346]])
 for c in [-1,1]:
  top=joinZ if c<0 else rz
  grid('Fascia',[[side(s,mix((A if c<0 else B)(z),c*(ax+arch),t),z,.012) for t in splitset(5)[::-s*c]] for z in lin(base,top,9)])
# Transparent glazing with fitted steel surrounds.
cab=src('Curve39/cab')
for e in ([-1,1] if suv else [-1]):
 group('Windscreen' if e==-1 else 'Rear screen')
 lo=belt+.032 if e==-1 else 1.242;hi=(1.709 if suv else 2.151) if e==-1 else 1.697
 def glass(t,v,d=.009):
  u=(t*2-1)*(.89-.029*v-clipped(v,.069,.121))
  return panel(e,u,mix(lo,hi,v)-.017*u*u*(.45+v),d)
 grid('Glass',[[glass(t,v) for t in splitset(20)[::-e]] for v in splitset(9)])
 group('Cowl front' if e==-1 else 'Tailgate rear')
 for a in [0,1]:
  pts=[glass(t,a) for t in splitset(20)]
  pipe('Seal',pts,.013)
  rz0=(belt if e<0 else 1.19) if a==0 else edge
  grid('Paint',[[pt.lerp(panel(e,u,rz0),k) for pt,u in zip(pts,U[2:-2])][::e*(1-2*a)] for k in splitset(4)])
  pts=[glass(a,v) for v in splitset(9)]
  pipe('Seal',pts,.014)
  ends=[panel(e,2*a-1,z) for z in lin(belt if e<0 else 1.19,edge,9)]
  grid('Paint',[[p.lerp(q,t) for t in splitset(3)[::e*(1-2*a)]] for p,q in zip(pts,ends)])
  for k in [0,1]:
   z=(belt if e<0 else 1.19) if k==0 else edge
   inset('Paint',[pts[k*9],ends[k*9],panel(e,(2*a-1)*.9167,z),panel(e,(2*a-1)*.83333,z)])
 for c in ([.265,.72] if e<0 else [.5]):
  rod('Piano',glass(c,.03,.019),glass(c+.067,.115,.024),.009)
  path3('Seal',lambda t:glass(t,.111+.113*(t-c),.024),c-.18,c+.221,.009,14)
for s in [-1,1]:
 group('Flanks')
 # Continuous inner returns at the boundary between the quarter and fascia
 for e,fn in [(-1,A),(1,B)]:
  ZZ=sorted(set(lin(base,edge,30)+Z+[start,endZ,belt,cut,1.19]+[a[0] for a in nose+tail if base<a[0]<edge]))
  grid('Fascia',[[side(s,fn(z)+e*.018,z,-.006),side(s,fn(z)-e*.093,z,.013)][::-e*s] for z in ZZ if z<=(joinZ if e<0 else rz)])
  grid('Paint',[[side(s,fn(z)+e*.018,z,-.012),side(s,fn(z)-e*.048,z,-.009)][::-e*s] for z in ZZ])
 exe('if True:\n'+cab[cab.index(' def flank'):cab.index(" ribbon('Piano',lambda t,v:flank")],'side glass')
 T=splitset(20);Zs=splitset(10)
 for a in [0,1]:
  low=cut if a==0 else edge
  row=[flank(t,a) for t in T]
  grid('Paint',[[side(s,mix(mix(A(low),B(low),t),p.y,k),mix(low,p.z,k)) for p,t in zip(row,T)][::s*(1-2*a)] for k in splitset(7 if a==0 else 3)])
  pipe('Seal',row,.016)
  def pillar(v):return flank(a,v)
  for v0,v1 in [(0,1)]:
   grid('Paint',[[side(s,mix(pillar(v).y,(A if a==0 else B)(pillar(v).z),t),pillar(v).z) for t in splitset(6)[::s*(2*a-1)]] for v in Zs])
  pipe('Seal',[pillar(v) for v in Zs],.014)
  for top in [0,1]:
   p=flank(a,top);low=cut if top==0 else edge;fn=A if a==0 else B
   # Triangulate a ruled return rather than a non-planar ngon.
   rows=[]
   for k in splitset(7 if top==0 else 3):
    z=mix(low,p.z,k)
    rows.append([side(s,fn(z),z),side(s,mix(fn(low),p.y,k),z)])
   grid('Paint',[row[::s*(1-2*a)*(1-2*top)] for row in rows])
 group('Side glazing '+str(s))
 def rowpts(v):
  p,q=flank(0,v),flank(1,v)
  ys=[p.y,.269-.046*v,.37-.046*v,1.235-.105*v,1.349-.105*v,q.y] if suv else [p.y,q.y]
  return [flank((y-p.y)/(q.y-p.y),v) for y in ys]
 for j in range(5 if suv else 1):
  grid('Glass' if j%2==0 else 'Piano',[[rowpts(v)[j].lerp(rowpts(v)[j+1],t) for t in splitset(4 if j%2==0 else 1)[::s]] for v in Zs])
 if van:
  group('Cargo pressing '+str(s))
  for a,b in [(-.20,1.154),(1.233,2.435)]:
   for z in [1.30,2.105]:pipe('Seal',[side(s,t,z,.008) for t in lin(a,b,8)],.004)
   for t in [a,b]:pipe('Seal',[side(s,t,z,.008) for z in lin(1.3,2.105,9)],.004)
  for z in [2.214,1.181]:path3('Fascia',lambda y:side(s,y,z,.017),.826,2.444,.022)
 exe('if True:\n'+cab[cab.index(' for j,(bottom'):],'door trim')
group('Roof')
exe('def roof('+pre.split('def roof(')[1].split("surf('Paint',roof")[0],'roof')
grid('Paint',[[roof(u,t) for u in U] for t in splitset(13)])
if suv:
 grid('Visor',[[roof(u,t)+V((0,0,.009)) for u in lin(-.68,.68,10)] for t in lin(.112,.724,7)])
 for s in [-1,1]:pipe('Alloy',[roof(s*.836,t)+V((0,0,.01+.039*sm(.035,.105,t)*sm(.964,.88,t))) for t in lin(.04,.96,30)],.018)
else:patch('Ribs',lambda t,v:roof(.78*(2*t-1),.11+.788*v)+V((0,0,.007)),16,12)
frontsrc=src('Curve39/nose')
exe(frontsrc[frontsrc.index("def duct"):frontsrc.index("ribbon('Well',grille")],'nose')
grille41('Mesh',grille,14,8)
exe(frontsrc[frontsrc.index('def scoop'):frontsrc.index("ribbon('Well',scoop")],'inlet')
grille41('Duct',scoop,12,4)
for s in [-1,1]:
 group('Headlight '+str(s))
 exe('if True:\n'+frontsrc[frontsrc.index(' def lamp('):frontsrc.index(" ribbon('Piano',lamp")],'lights')
 light('LampFace',lamp,s<0,10,5)
 exe('if True:\n'+frontsrc[frontsrc.index(' def fog('):frontsrc.index(" ribbon('Fascia',fog")],'fog')
 patch('Fog',lambda t,v:fog(t,v,.018),6,4,s<0)
plate38(-1,.593 if suv else .483,.027)
tailtext=src('Curve39/tail')
tailtext=splice(tailtext,"  ribbon('Ruby',lampback","  ribbon('Red',lambda t,v:tailp","  light('Rear',lampback,s>0,9,4)\n")
tailtext=splice(tailtext,"  ribbon('Ruby',tower","  ribbon('Red',lambda t,v:tailp","  light('Rear',tower,s>0,5,9)\n")
tailtext=splice(tailtext,'from bisect','y0=-.175','')
tailtext=tailtext.split("if suv:\n for s in [-1,1]:\n  group('Pillars")[0]
exe(tailtext,'rear')
