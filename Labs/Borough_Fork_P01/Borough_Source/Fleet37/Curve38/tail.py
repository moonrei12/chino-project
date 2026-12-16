group('Cargo doors' if van else 'Liftgate')
def tailp(u,z,d=.01):return panel(1,u,z,d)
if suv:
 for s in [-1,1]:
  path3('Seal',lambda t:tailp(s*(.665+.176*t+.039*sm(0,.34,t)),.596+.641*t,.003),0,1,.005)
  def lampback(t,v,d=.014):
   return tailp(s*(.414+.116*(1-v)+t*(.458-.10*(1-v))),.916+.17*v+.083*t-.069*t*v,d)
  ribbon('Ruby',lampback,38,14,s>0,('Piano',.006))
  for v in [.23,.82]:
   path3('Tail',lambda t:lampback(t,v,.022),.073,.993,.011)
  path3('Lens',lambda t:lampback(t,.52,.022),.062,.58,.009)
  ribbon('Red',lambda t,v:tailp(s*mix(.647,.876,t),.38+.052*v+.014*t,.008),22,6,s>0,('Seal',.005))
  box('Fascia',(s*.637,l-.171,.26),(.242,.199,.107),.038)
  oval('Seal',(s*.637,l-.099,.247),(.098,.075,.048))
  oval('Steel',(s*.637,l-.082,.247),(.088,.049,.038))
  oval('Well',(s*.637,l-.066,.247),(.078,.043,.03))
 path3('Seal',lambda t:tailp(t,.597,.003),-.671,.671,.006,48)
 path3('Steel',lambda t:tailp(t,.936+.039*t*t,.019),-.521,.521,.013,44)
 ribbon('Fascia',lambda t,v:tailp((t*2-1)*(.32+.068*v),.697+.191*v,.008),36,10,True,('Paint',.009))
 ribbon('Steel',lambda t,v:tailp((t*2-1)*.491,.251+.055*v,.017),36,8,True)
 def wing(t,v):
  p=tailp(.884*(2*t-1),1.688+.063*v)
  return p+V((0,.144+.027*sin(pi*v),.046))
 ribbon('Paint',wing,42,8,True)
 for a in [0,1]:
  ribbon('Paint',lambda t,v:tailp(.884*(2*t-1),1.688+.063*a).lerp(wing(t,a),v),42,6,a==0)
  ribbon('Paint',lambda t,v:tailp(.884*(2*a-1),1.688+.063*t).lerp(wing(a,t),v),9,6,a==1)
 path3('Tail',lambda t:wing(t,.117)+V((0,.005,0)),.303,.697,.012)
 plate38(1,.793,.023)
else:
 for s in [-1,1]:
  path3('Seal',lambda z:tailp(s*(.806-.021*sm(2.26,2.349,z)),z,.004),.456,2.35,.006,108)
  for a,b in [(.499,1.12),(1.284,2.166)]:
   ribbon('Paint',lambda t,v:tailp(s*mix(.049,.731,t)+s*(1-2*t)*clipped(v,.049,.084),mix(a,b,v),.003+.012*g((min(t,v,1-t,1-v)-.045)/.022)),45,46,s>0)
  for z in [.67,1.919]:
   box('Fascia',tailp(s*.808,z,.021),(.113,.051,.054),.014)
  def tower(t,v,d=.01):
   return tailp(s*(.833+.122*t+clipped(v,.018,.092)*(1-2*t)),.822+.876*v,d)
  ribbon('Ruby',tower,15,44,s>0,('Seal',.007))
  for ma,a,b in [('Red',.03,.363),('Lens',.39,.532),('Orange',.552,.669),('Tail',.699,.968)]:
   ribbon(ma,lambda t,v:tower(.088+.822*t,mix(a,b,v),.017),12,10,s>0)
  ribbon('Red',lambda t,v:tailp(s*(.701+t*.163),.287+.062*v,.01),18,7,s>0)
 path3('Seal',lambda z:tailp(0,z,.004),.455,2.35,.006,94)
 for z in [.457,2.35]:path3('Seal',lambda u:tailp(u,z,.004),-.789,.789,.006,62)
 path3('Tail',lambda u:tailp(u,2.383,.014),-.135,.135,.018)
 box('Fascia',tailp(.14,1.172,.024),(.178,.06,.065),.022)
 plate38(1,.909,.03)
# Interior fitted to glazing. Keep the visual trim, open the metal behind each window.
group('Trim and interior')
from bisect import bisect_left
def cut_aperture(grp,axis):
 vs,fs=geo[grp,'Glass',True,0]
 if not vs:return
 scale=500
 spans={}
 for fac in fs:
  verts=[vs[i] for i in fac]
  a,b=min(p[axis] for p in verts),max(p[axis] for p in verts)
  for i in range(int(min(p[2] for p in verts)*scale),int(max(p[2] for p in verts)*scale)+1):
   lo,hi=spans.get(i,(99,-99));spans[i]=(min(lo,a),max(hi,b))
 for (name,material,smooth,bevel),(verts,faces) in list(geo.items()):
  if not ((name==grp and material in ['Visor','Piano']) or (material=='Paint' and name==('Flanks' if axis else 'Cowl front' if grp=='Windscreen' else 'Tailgate rear'))):continue
  if material=='Paint':
   spans0=dict(spans)
   for i,(a,b) in spans0.items():
    for j in range(i-4,i+5):
     lo,hi=spans.get(j,(99,-99));spans[j]=(min(lo,a-.009),max(hi,b+.009))
  def keep(face):
   v=[verts[i] for i in face]
   if axis and v[0][0]*int(grp.split()[-1])<0:return True
   z=sum(p[2] for p in v)/len(v)
   lo,hi=spans.get(int(z*scale),(99,-99))
   return not lo<sum(p[axis] for p in v)/len(v)<hi
  faces[:]=[f for f in faces if keep(f)]
  if material=='Paint':spans=spans0
cut_aperture('Windscreen',0)
if suv:cut_aperture('Rear screen',0)
for s in [-1,1]:cut_aperture('Side glazing '+str(s),1)
# Solar tint and warm graphite inner surface
tree=mats['Glass'].node_tree
mixglass=tree.nodes.new('ShaderNodeMixShader');mixglass.inputs[0].default_value=.60
clear=tree.nodes.new('ShaderNodeBsdfTransparent');clear.inputs[0].default_value=(.76,.82,.85,1)
tree.links.new(tree.nodes.get('Principled BSDF').outputs[0],mixglass.inputs[1]);tree.links.new(clear.outputs[0],mixglass.inputs[2]);tree.links.new(mixglass.outputs[0],tree.nodes.get('Material Output').inputs[0])
tree=mats['Paint'].node_tree
lining=tree.nodes.new('ShaderNodeMixShader');inner=tree.nodes.new('ShaderNodeBsdfDiffuse');inner.inputs[0].default_value=(.036,.039,.044,1)
tree.links.new(tree.nodes.new('ShaderNodeNewGeometry').outputs['Backfacing'],lining.inputs[0]);tree.links.new(tree.nodes.get('Principled BSDF').outputs[0],lining.inputs[1]);tree.links.new(inner.outputs[0],lining.inputs[2]);tree.links.new(lining.outputs[0],tree.nodes.get('Material Output').inputs[0])
y0=-.175 if suv else -.762
h=1.033 if suv else 1.181
for y in ([y0,y0+.975] if suv else [y0]):
 for s in [-1,1]:
  x=s*.437
  box('Seat',(x,y,h+.044),(.52,.207,.64),.092,Matrix.Rotation(-.146,3,'X'))
  box('Fascia',(x,y+.061,h+.445),(.304,.155,.219),.061)
  for dx in [-.069,.069]:rod('Steel',(x+dx,y+.051,h+.31),(x+dx,y+.061,h+.38),.009)
box('Fascia',(0,y0-.818,h+.029),(1.736,.506,.179),.074)
box('Well',(0,y0-.8,h-.135),(1.759,.508,.24),.061)
box('Piano',(-.434,y0-.726,h+.114),(.397,.209,.128),.054)
C0=V((-.432,y0-.487,h+.088))
def wheel(a):return C0+V((.179*cos(a),-.079*sin(a),.164*sin(a)))
path3('Seal',wheel,0,2*pi,.018,46)
for a in [0,pi,pi*1.5]:rod('Piano',C0,wheel(a),.024)
oval('Seal',C0,(.075,.047,.064))
box('Seal',(0,A(1.592 if suv else 1.986)-.024,1.592 if suv else 1.986),(.246,.057,.071),.021)
if van:box('Seat',(0,-.239,1.286),(1.75,.079,1.95),.061)

if suv:
 for s in [-1,1]:
  group('Pillars '+str(s))
  glasspts=geo['Side glazing '+str(s),'Glass',True,0][0]
  step=37*36
  for idx in [0,1]:
   row_a=[V(glasspts[idx*step+j*37+36]) for j in range(36)]
   row_b=[V(glasspts[(idx+1)*step+j*37]) for j in range(36)]
   grid('Piano',[[a.lerp(b,t)+V((s*(-.002+.004*sin(pi*t)),0,0)) for t in seq(0,1,7)[::s]] for a,b in zip(row_a,row_b)])
   grid('Seal',[[a.lerp(b,t)+V((s*(-.016),0,0)) for t in [-.08,1.08][::s]] for a,b in zip(row_a,row_b)])
