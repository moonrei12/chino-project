from pathlib import Path
D=Path(__file__).resolve().parent
baseDir=D.parent
def src(f):return (baseDir/(f+'.py')).read_text(encoding='utf8')
def exe(body,tag):exec(compile(body,tag,'exec'),globals())
def here(key):exe(src('RT41/'+key),key)
def splice(st,a,b,new):
 i=st.index(a);j=st.index(b,i);return st[:i]+new+st[j:]
exe(src('common').replace('W-.49,L-.39,.186','W-.56,L-.87,.116').replace('lab=D.parent.parent','lab=D.parent.parent.parent').replace('\nwheels()','\n# wheels assembled in export'),'common')
import numpy as np
def lin(a,b,n):return [a+(b-a)*i/n for i in range(n+1)]
def splitset(n):return lin(0,1,n)
pre=src('Curve39/hull')
exe(pre[:pre.index('base=.216')],'interpolation')
exe(src('Curve39/cab').split('def screen')[0],'clipped')
exe(src('Curve39/commercial').split("def fp")[0],'matdefs')
mat('Gunmetal','47525b',.76,.24,.28);mat('Ruby','660714',.43,.15,.55)
mat('Sump','13171a',.28,.68)
# Keep a small number of mesh nodes, one for each dynamic role.
rawmesh=mesh;rawbox=box;rawrod=rod;rawgrid=grid;rawoval=oval;rawpipe=pipe
uvbank=defaultdict(list)
def group(name):
 global G
 G=name
def mesh(m,v,f,sm=False,bev=0):
 rawmesh(m,v,f,sm,0)
def box(m,c,size,b=.0,rot=None):
 if not (G.startswith('Mirror') and b>=.012 and rot==None):
  rawbox(m,c,size,0,rot);return
 X,Y,Z=[a*.5 for a in size];R=min(X*.61,Z*.37,b)
 rows=[]
 for k,factor in [(-1,.81),(-.62,.97),(.42,1),(.97,.87)]:
  row=[]
  for j,(sx,sz) in enumerate([(1,1),(-1,1),(-1,-1),(1,-1)]):
   for a in lin(j*pi*.5,(j+1)*pi*.5,3):
    row.append(V(c)+V(((sx*(X-R)+cos(a)*R)*factor,k*Y,(sz*(Z-R)+sin(a)*R)*factor)))
  rows.append(row[::-1])
 grid(m,rows,True)
 inset(m,rows[0][::-1]);inset(m,rows[-1])
def oval(m,p,size,*a):rawoval(m,p,size,10 if max(size)>.115 else 7,5 if max(size)>.115 else 3)
def rod(m,a,b,R,N=10):
 if R>=.005 and (V(a)-V(b)).length>.0001:rawrod(m,a,b,R,6 if R>.02 else 4)
def pipe(m,ps,rad,n=8):
 if rad<.0023:return
 pts=[V(p) for p in ps]
 if len(pts)>2:
  keep={0,len(pts)-1}
  def rec(i,j):
   if j<=i+1:return
   d=pts[j]-pts[i];err,k=max(((pts[a]-pts[i]).cross(d).length/max(d.length,1.e-7) if d.length>1e-6 else (pts[a]-pts[i]).length,a) for a in range(i+1,j))
   if err>max(.0018,rad*.28) or (j-i>10 and d.length>.91):
    keep.add(k);rec(i,k);rec(k,j)
  rec(0,len(pts)-1);pts=[pts[i] for i in sorted(keep)]
 rawpipe(m,pts,rad,4 if rad<.011 else 5)
def surf(m,f,us,vs,flip=False):
 def thin(a,cap):
  n=len(a)-1
  return a if n<=cap else [a[round(i*n/cap)] for i in range(cap+1)]
 U=thin(us,20 if bus else 12);T=thin(vs,8 if bus else 5)
 grid(m,[[f(u,v) for u in (U[::-1] if flip else U)] for v in T])
def ribbon(m,f,nu=32,nv=12,flip=False,trim=None):
 surf(m,f,splitset(min(10,max(1,nu//5))),splitset(min(6,max(1,nv//5))),flip)
 if trim:
  for k in (0,1):
   path3(trim[0],lambda v:f(k,v),0,1,trim[1],16);path3(trim[0],lambda t:f(t,k),0,1,trim[1],16)
def patch(tag,f,nu,nv,flip=False,uv=lambda t,v:(t,v)):
 tag='@'+tag
 coords=[(t,v) for v in splitset(nv) for t in splitset(nu)[::(-1 if flip else 1)]]
 uvbank[G,tag,True,0].extend(uv(t,v) for t,v in coords)
 grid(tag,[[f(t,v) for t in splitset(nu)[::(-1 if flip else 1)]] for v in splitset(nv)])
def light(tag,f,flip,nu=9,nv=5):
 patch(tag,lambda t,v:f(t,v,.016),nu,nv,flip)
 grid('Cover',[[f(t,v,.025+.011*sin(pi*t)*sin(pi*v)) for t in splitset(nu)[::(-1 if flip else 1)]] for v in splitset(nv)])
 if tag=='LampFace':
  bulbs=[(.5,.5,.151,.151)] if bus else [(.317,.306,.093,.067),(.735,.311,.062,.044)] if truck else [(.229,.468,.071,.133),(.579,.483,.059,.121)]
  for cx,cy,rx,ry in bulbs:
   coords=[(cx+rx*cos(a),cy+ry*sin(a)) for a in lin(0,2*pi,12)[:-1]]
   grid('Cover',[[f(mix(cx,x,scale),mix(cy,y,scale),.017+height0) for x,y in coords[::(-1 if flip else 1)]] for scale,height0 in [(1,0),(.795,.006),(.135,.009)]],True,False)
 for edge in [0,1]:
  for fn in [lambda t,d:f(edge,t,d),lambda t,d:f(t,edge,d)]:
   grid('Piano',[[fn(t,d) for t in splitset(nv if fn(0,.01)==f(edge,0,.01) and fn(1,.01)==f(edge,1,.01) else nu)] for d in [-.007,.022]])
def grille41(tag,f,nu,nv):
 patch(tag,lambda t,v:f(t,v,.015),nu,nv)
 for e in (0,1):
  for fn,n in [(lambda a,d:f(a,e,d),nu),(lambda a,d:f(e,a,d),nv)]:
   grid('Fascia',[[fn(t,d) for t in splitset(n)] for d in (.0,.029)])
   pipe('Gunmetal',[fn(t,.029) for t in splitset(n)],.007)
def label(txt,m,x,y,z,size,face=-1):
 tag,span,H0={plate:('plateF' if face==-1 else 'plateB',.5,.106),'15   Trafalgar Square':('side',1.1,.18),'Southbank':('operator',1.04,.215),'SE  401':('code',.36,.073),'BOROUGH   /   FREIGHT':('freight',2.83,.25)}.get(txt,('',0,0))
 if tag=='':return
 def coord(t,v):
  off=(t-.5)*span;dz=z+(v-.5)*H0
  return (x-face*off,y+.002*face,dz) if abs(face)==1 else (x+.002*face,y+face*.5*off,dz)
 patch(tag,coord,1,1)
def plate38(e,z,d):
 group('Registration '+str(e));y=panel(e,0,z,d).y
 box('Seal',(0,y,z),(.546,.034,.134))
 box('Ivory' if e<0 else 'Yellow',(0,y+e*.02,z),(.52,.01,.114))
 label(plate,'Ink',0,y+e*.026,z,.093,e)
if not heavy:here('car')
else:here('coach')
here('atlas')
here('finish')
