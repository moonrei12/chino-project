"""Borough, angular terrace. All dimensions in metres. Run with Blender --background."""
import bpy, sys, random, math, os
from math import sin,cos,pi,sqrt,ceil,hypot
from pathlib import Path
from collections import defaultdict
from functools import lru_cache
from mathutils import Vector
bpy.ops.wm.read_factory_settings(use_empty=True)
root=Path(__file__).resolve().parent
asset=root.parent/'assets'/'borough'
random.seed(123)
R=2.12
A=R*pi/3
L=A+21.60
Z=R*.5-21.6*sin(pi/3)
def P(s,y,d):
    if d< -6.:return (s,-d,y)
    b=max(-A,min(A,s));t=b/R
    return ((R+d)*sin(t)+(s-b)*cos(t),-(R+d)*cos(t)+(s-b)*sin(t),y)
@lru_cache(None)
def col(c):
    if type(c)!=str:return c
    return tuple((int(c[i:i+2],16)/255.)**2.2 for i in (0,2,4))
def tint(c,f):return tuple(min(1.,v*f) for v in col(c))
data=defaultdict(list)
group='Facade'
def face(m,p,c='ffffff',uv=None):
    if not uv:
        a,b,z=map(Vector,(p[0],p[1],p[-1]))
        uv=[(0,.22),((b-a).length*.49,.22),((b-a).length*.49,.22+(z-a).length*.12)]
        if len(p)==4:uv.append((0,.22+(z-a).length*.12))
    data[group+'_'+m].append((p,uv,col(c)))
def div(a,b):
    return [a]+[i*A/15 for i in range(-15,16) if a+.0001<i*A/15<b-.0001]+[b]
def panel(m,c,a,b,h,k,d,e=None,profile=False):
    # Unwrap continuously from the west shop row around the bullnose to the east.
    knots=div(a,b)
    for start,end in zip(knots,knots[1:]):
        if m=='Stock':
            v0,v1=h/2.56,k/2.56;scale=2.93
        elif profile:
            v0,v1=.002,.123;scale=3.24
        else:
            v0=.23+(h*.331)%0.25;v1=v0+min(.5,(k-h)*.31);scale=2.95
        face(m,[P(start,h,d),P(end,h,d),P(end,k,d),P(start,k,d)],c,[(start/scale,v0),(end/scale,v0),(end/scale,v1),(start/scale,v1)])
        if e is None:continue
        if e>d:raise ValueError((a,b,h,k,d,e))
        face(m,[P(start,k,d),P(end,k,d),P(end,k,e),P(start,k,e)],c)
        face(m,[P(start,h,e),P(end,h,e),P(end,h,d),P(start,h,d)],tint(c,.64))
    if e!=None:
        for s in [a,b]:
            q=[P(s,h,e),P(s,h,d),P(s,k,d),P(s,k,e)]
            face(m,q if s==a else q[::-1],tint(c,.9))
def bar(m,c,x,y,d,w,h,t,prof=False):
    panel(m,c,x-w/2,x+w/2,y-h/2,y+h/2,d,d-t,prof)
def mould(a,b,y,h,d,c='faf4e8',t=.18):
    panel('Portland',c,a,b,y,y+h,d,d-t,True)
def path(m,c,pts,h,d,e):
    for (a,y),(b,k) in zip(pts,pts[1:]):
        face(m,[P(a,y,d),P(b,k,d),P(b,k+h,d),P(a,y+h,d)],c)
        face(m,[P(a,y+h,d),P(b,k+h,d),P(b,k+h,e),P(a,y+h,e)],c)
        face(m,[P(a,y,e),P(b,k,e),P(b,k,d),P(a,y,d)],tint(c,.58))
def lathe(m,c,s,d,rings,n=8):
    x,z,_=P(s,0,d)
    last=None
    for y,r in rings:
        row=[(x+r*cos(i*2*pi/n),z+r*sin(i*2*pi/n),y) for i in range(n)]
        if last:
            for i in range(n):face(m,[last[i-1],last[i],row[i],row[i-1]],c)
        else:face(m,row[::-1],c,[(i[0],i[1]) for i in row[::-1]])
        last=row
    face(m,row,c,[(i[0],i[1]) for i in row])
metal='332f29'
bone='f9f3e9'
gold='ac773b'
# Permanent backing is independent of the front shop panels and glazing.
group='Core'
panel('Interior','312520',-L,L,.04,4.47,-1.23)
panel('Interior','29272b',-L,L,4.35,11.57,-.33)
for h,c in [(.14,'554331'),(4.15,'2b211c')]:
    for a,b in zip(div(-L,L),div(-L,L)[1:]):
        face('Interior',[P(a,h,0),P(b,h,0),P(b,h,-1.24),P(a,h,-1.24)],c)
X=P(L,0,0)[0]
face('Stock',[(-X,-Z,0),(-X,-Z,11.6),(X,-Z,11.6),(X,-Z,0)],'aca39c',[(0,0),(0,4.54),(2*X/2.93,4.54),(2*X/2.93,0)])
# Stone section profiles and projected string courses
group='Cornice'
for y,h,d,c in [(.065,.18,.155,'9f948b'),(3.91,.12,.115,'ddd3ca'),(4.03,.31,.16,'e0d8c9'),(4.34,.13,.265,bone),(4.47,.075,.31,bone),(7.99,.105,.157,bone),(10.92,.125,.125,'c4b39c'),(11.19,.16,.235,bone),(11.35,.12,.34,bone),(11.47,.12,.255,bone),(12.06,.122,.27,bone),(12.18,.045,.294,'bbaea4')]:
    mould(-L,L,y,h,d,c,d+.12)
for j in range(148):
    s=-L+(j+.5)*2*L/148
    bar('Portland','e3d4c1',s,11.108,.207,.135,.163,.193)
# Volumetric balustrade, one turned spindle per interval.
for j in range(166):
    s=-L+(j+.5)*2*L/166
    if j%10==2 or j==165:
        bar('Portland',bone,s,11.83,.27,.28,.56,.35)
        bar('Portland',bone,s,12.189,.33,.365,.128,.423,True)
    else:
        lathe('Portland','efe5d8',s,.114,[(11.56,.095),(11.65,.079),(11.76,.103),(11.91,.052),(12.05,.081),(12.09,.085)],6)
# Windows: reveal, twin sash, recessed glass, apron, carved hood and jambs.
def window(s,y,w,h,kind,broken=False,base=0):
    global group
    a,b=s-w/2,s+w/2
    group='Fenestration'
    for side in (-1,1):
        x=s+side*(w/2+.057)
        bar('Portland',bone,x,y+h/2,base+.088,.123,h+.082,.26)
        bar('Portland','cec5bc',x-side*.048,y+h/2,base+.113,.036,h,.042)
    mould(a-.19,b+.19,y-.103,.108,base+.22,bone,.35)
    mould(a-.128,b+.128,y+h,.135,base+.137,bone,.26)
    if kind==1:
        span=w*.64
        shape=[(s+span*(j/6-1),y+h+.13+(.31 if w>1 else .205)*(1.-(j/6-1)**2)) for j in range(13)]
        path('Portland',bone,shape,.089,base+.234,base-.005)
        path('Portland','c7b5a4',[(u,v-.05) for u,v in shape],.042,base+.18,base-.005)
        for (u,v),(q,z) in zip(shape,shape[1:]):
            face('Portland',[P(u,y+h+.122,base+.061),P(q,y+h+.122,base+.061),P(q,z,base+.061),P(u,v,base+.061)],'ede2d2')
        for dx in [-1,1]:
            bar('Portland','e9ded0',s+dx*(w/2-.01),y-.19,base+.105,.147,.195,.15)
    for x in (a+.031,b-.031):bar('Wood','cec5b3',x,y+h*.5,base+.004,.063,h,.114)
    for yy in (y+.033,y+h-.033,y+h*.506):bar('Wood','d6c9af',s,yy,base+.01,w,.065,.12)
    count=3 if w>=1.05 else 2
    for j in range(1,count):
        if broken:
            bar('Wood','b4a991',a+j*w/count,y+h*.77,base-.014,.027,h*.46,.034)
        else:bar('Wood','beaf96',a+j*w/count,y+h*.5,base-.014,.028,h,.04)
    for f in ([.75] if broken else [.25,.75]):
        bar('Wood','cabcab',s,y+h*f,base-.018,w,.026,.05)
    group='Upper'
    if broken:
        panel('Glass','454344',a,b,y+h*.5,y+h,base-.061)
        for dx in [-1,1]:
            x=s+dx*w*.412
            face('Wood',[P(x-dx*.09,y,base-.087),P(x+dx*.058,y,base-.087),P(x+dx*.1,y+h*.513,base-.087),P(x-dx*.22,y+h*.513,base-.087)],'a8a194')
        for x in [a+.102,b-.21,b-.14,s-.22]:
            face('Glass',[P(x-.08,y+h*.5,base-.043),P(x,y+h*.5-random.uniform(.12,.41),base-.012),P(x+.125,y+h*.5,base-.043)],'948b7d')
    else:
        panel('Glass',random.choice(['43464a','524f48','363941','474549','494548','393737']),a,b,y,y+h,base-.062)
        if random.random()<.52:
            panel('Glass','807768',a,b,y+h*random.uniform(.65,.93),y+h,base-.047)
def upper(a,b,corner=False,service=False):
    global group
    s=(a+b)/2
    for k,(y,h,w) in enumerate([(4.91,2.28,1.29),(8.28,2.15,1.14)]):
        if corner:w=.88 if abs(s)>.1 else 1.03
        if service:w=.96
        group='Masonry'
        lo,hi=(4.43,8.04) if k==0 else (8.04,11.33)
        c=tint('ffffff',random.uniform(.84,1.)) if not service else 'b9b5af'
        for u,v,r,t in [(a,s-w/2,lo,hi),(s+w/2,b,lo,hi),(s-w/2,s+w/2,lo,y),(s-w/2,s+w/2,y+h,hi)]:
            panel('Stock',c,u,v,r,t,0.,-.16)
        window(s,y,w,h,1 if k==0 and not service else 2,corner and abs(s)<.05 and k==0)
    if corner or service or abs(abs(a)-A)<.01 or abs(abs(b)-A)<.01:
        if corner and s>0:return
        x=a if abs(a)<abs(b) else b
        group='Quoins'
        for j in range(18):
            bar('Portland','f0e6da',x,4.67+j*.359,.103,.19+.083*(j%2),.348,.116)
def shop(a,b,idx,side=0):
    global group
    group='Arcade'
    s=(a+b)/2
    w=b-a
    pillar=.43 if side else .235
    for x in (a,b):
        for y,k,d,width in [(.08,.48,.231,1.21),(.48,.63,.245,1.23),(.63,3.58,.182,1.),(3.58,3.75,.228,1.14),(3.75,3.97,.282,1.31)]:
            # Posts are generated once at shared bay boundaries.
            if x==b and b<L-.001:continue
            bar('Portland',bone,x,(y+k)*.5,d,pillar*width,k-y,.46,y in (.48,3.58,3.75))
        if x==a:
            for dx in [-.31,.31]:bar('Portland','dfcdb6',x+dx*pillar,2.08,.201,.023,2.84,.03)
    bar('Iron',metal,s,.42,.064,w,.55,.32)
    bar('Iron','191b1e',s,3.637,.075,w,.54,.195)
    bar('Iron',gold,s,.692,.098,w,.044,.118)
    bar('Iron','896f4e',s,3.365,.106,w,.06,.113)
    bar('Iron',metal,s,2.919,.053,w,.074,.124)
    n=3 if side else 2
    for i in range(1,n):
        x=a+i*w/n
        bar('Iron',metal,x,2.03,.061,.055,2.78,.12)
        bar('Iron','816345',x,2.03,.07,.016,2.76,.012)
    group='Showcase'
    if side!=0 and idx in (1,4,6):
        # Recessed double entrance, narrow side lights and an independent fanlight.
        panel('Wood','271e18',s-1.04,s+1.04,.11,3.43,-.795)
        for dx in [-.97,-.84,.84,.97]:
            bar('Iron','413630',s+dx,1.62,.109,.084,2.989,.799)
        for dx in [-.413,.413]:
            x=s+dx
            bar('Wood','443325',x,1.42,.119,.822,2.594,.261)
            bar('Glass','4e483a',x,1.667,.124,.689,1.813,.035)
            for y in (.749,1.972,2.59):bar('Iron','9b7953',x,y,.165,.745,.041,.06)
            for edge in [-.33,.33]:bar('Iron','906940',x+edge,1.67,.157,.028,1.885,.065)
            bar('Wood','2e231a',x,.44,.148,.65,.418,.053)
            bar('Iron','d99e47',x-math.copysign(.24,dx),1.303,.25,.037,.463,.115)
        bar('Portland','ac9784',s,.151,.29,1.938,.116,.51)
        bar('Iron','1f221f',s,2.747,.372,2.221,.134,.48,True)
        for dx in [-1.036,1.036]:
            lathe('Iron',metal,s+dx,.232,[(2.182,.115),(2.662,.113),(2.808,.018)],5)
            lathe('Light','ffae48',s+dx,.274,[(2.216,.107),(2.555,.141)],5)
        return
    # Depth behind real glass. Travertine plinths, stacked boxes and hanging shades.
    for i in range(3):
        x=s+(i-1)*w*.272
        for j in range(3):
            bar('Wood',random.choice(['845134','604632','a77448','473927']),x,.885+j*.281,-.36,.26+.16*random.random(),.268,.33)
    for i in [1.49,2.16]:
        bar('Wood','956339',s,i,-.65,w-.1,.07,.49)
        for j in range(6):
            h=.085+random.random()*.19
            if (j+idx)%3!=0:
                u=s+(j-2.5)*w*.133
                lathe('Goods',random.choice(['856132','8e693d','633522','795126']),u,-.743,[(i+.05,.055),(i+h+.064,.059),(i+h+.106,.025),(i+h+.201,.026)],6)
                bar('Wood','d3bd81',u,i+h*.47+.078,-.675,.065,.086,.027)
                continue
            bar('Goods',random.choice(['a55b25','d79542','5f7337','983d1c','dfbe77']),s+(j-2.5)*w*.133,i+.044+h*.5,-.712,w*.098,h,.19)
    for shift in ([-.44,.44] if side else [0]):
        x=s+shift
        h=2.38+random.uniform(-.18,.22)
        lathe('Iron',metal,x,-.53,[(h+.15,.015),(4.,.015)],5)
        lathe('Iron','6b4830',x,-.53,[(h+.08,.173),(h+.254,.052)],8)
        lathe('Light','ffd27f',x,-.53,[(h-.128,.049),(h-.03,.109),(h+.109,.081)],8)
    if idx%2==1:
        for j in range(49):
            x=s+(.1+.167*(1.-j/49))*sin(j*2.4)
            y=1.006+j*.026
            d=-.322+.122*cos(j*2.4)
            face('Goods', [P(x-.079,y-.01,d),P(x+.04,y+.133,d+.065),P(x+.083,y+.05,d),P(x,y-.081,d-.085)],random.choice(['5f683a','2a391d','454826','836744']))
    # Isolated states on the centre pane, selectable in Godot.
    group='Shop'
    if side or idx!=1:
        panel('Clear','ccd0cb',a,b,.70,3.42,-.025)
    else:
        for state in ['Intact','Cracked']:
            group=state
            panel('Clear','ccd0cb',a,b,.70,3.42,-.025)
        group='Cracked'
        for i in range(11):
            x,z=s+.15,1.96
            for j in range(4):
                t=2*pi*i/11+random.uniform(-.36,.36)
                u,v=x+cos(t)*.112,z+sin(t)*.173
                face('Wood',[P(x-.0045,z-.004,-.02),P(u-.003,v-.002,-.02),P(u+.003,v+.002,-.02),P(x+.0045,z+.004,-.02)],'e4ddd3')
                x,z=u,v
        group='Shattered'
        panel('Clear','ccd0cb',a,b,2.94,3.42,-.025)
        for j in range(10):
            u=a+j*w/10
            face('Clear',[P(u,.7,-.025),P(u+w/10,.7,-.025),P(u+.064,.72+random.random()*.44,-.013)],'c4d8df')
for side in [-1,1]:
    for j in range(8):
        a,b=sorted([side*(A+2.7*j),side*(A+2.7*(j+1))])
        service=side==-1 and j>=5
        upper(a,b,False,service)
        if service:
            group='Rear'
            panel('Stock','b0a192',a,b,.04,4.1,.01,-.21)
            window((a+b)/2,1.12,.98,1.98,2,False,.11)
        else:shop(a,b,j,side)
for j in range(3):
    a,b=-A+j*2*A/3,-A+(j+1)*2*A/3
    upper(a,b,True)
    shop(a,b,j)
# Hipped slate roof with curved swept apron. Front and rear arrises meet at a level crown.
group='Roof'
def eaves(s,t):
    d=.043-1.993*t
    return P(s*(1.-3.4641*t/21.6)+math.copysign(A*3.4641*t/21.6,s) if abs(s)>A else s,11.56+2.94*t,d)
knots=div(-L,L)
for a,b in zip(knots,knots[1:]):
    for j in range(5):
        t,u=j/5,(j+1)/5
        face('Slate',[eaves(a,t),eaves(b,t),eaves(b,u),eaves(a,u)],'ffffff',[(a/2.75,t*1.27),(b/2.75,t*1.27),(b/2.75,u*1.27),(a/2.75,u*1.27)])
# Rear and top surfaces
def top(p):return (p[0]*.36,p[1]*.36)
quad=[eaves(L,0),eaves(-L,0),eaves(-L,1),eaves(L,1)]
face('Slate',quad,'c4bdb6',[top(p) for p in quad])
for a,b in zip(knots,knots[1:]):
    tri=[eaves(a,1),eaves(b,1),(0,10.,14.5)]
    face('Slate',tri,'a5a3a3',[top(p) for p in tri])
tri=[eaves(L,1),eaves(-L,1),(0,10.,14.5)]
face('Slate',tri,'a5a3a3',[top(p) for p in tri])
bar('Iron','88827a',0,14.527,-1.895,2*L-7.,.099,.128)
# Stone pediments, lead cheeks and slate caps over the dormers
for side in [-1,1]:
    for j in range(7 if side==1 else 5):
        x=side*(A+1.37+j*2.68)
        group='Dormer'
        bar('Portland','afa299',x,13.036,-.362,1.18,1.78,1.26)
        window(x,12.38,.85,1.346,2,False,-.175)
        group='Dormer'
        mould(x-.713,x+.713,13.82,.103,-.03,bone,.45)
        ped=[(x-.72,13.91),(x,14.30),(x+.72,13.91)]
        face('Portland',[P(u,h,-.146) for u,h in ped[::-1]],'eee7d9')
        path('Portland',bone,ped,.077,-.009,-.205)
        path('Slate','feffff',[(u,h+.08) for u,h in ped],.059,-.062,-1.94)
        for sign in [-1,1]:
            face('Iron',[P(x+sign*.592,12.21,-.193),P(x+sign*.592,13.91,-.193),P(x+sign*.592,13.91,-1.61)],'656363')
        lathe('Portland',bone,x,-.107,[(14.32,.057),(14.433,.088),(14.528,.053)],7)
    for i,loc in enumerate([4.04,11.9,18.25] if side>0 else [3.98,10.62,15.46]):
        x=side*(A+loc)
        group='Stacks'
        h=15.68+random.uniform(-.19,.28)
        bar('Stock','e1d5c9',x,(h+13.19)*.5,-1.61,1.24,h-13.19,.7)
        panel('Stock','dad5c9',x-.62,x+.62,13.19,h,-2.31)
        bar('Portland','967e6f',x,h-.15,-1.542,1.37,.11,.86)
        bar('Portland','bdaca1',x,h+.022,-1.503,1.46,.105,.92)
        for j in [-1,0,1]:
            u=x+j*.368
            lathe('Pot','a25534',u,-1.953,[(h+.07,.151),(h+.16,.148),(h+.185,.119),(h+.608,.122),(h+.639,.14),(h+.693,.14)],10)
            lathe('Iron','242121',u,-1.953,[(h+.694,.098),(h+.701,.099)],10)
group='Roof'
for j in range(6):
    x=(j-2.5)*2.32
    bar('Iron','585653',x,14.57,-10.28,1.887,.137,2.78)
    for k in range(4):
        bar('Glass','62676a',x+(k-1.5)*.43,14.646,-10.34,.4,.025,2.57)
# Named objects remain editable in the .blend. Split by architectural role and material.
materials={}
def material(k):
    if k in materials:return materials[k]
    m=bpy.data.materials.new(k)
    if not m.use_nodes:m.use_nodes=True
    tree=m.node_tree
    bs=tree.nodes.get('Principled BSDF')
    def connect(a,b): tree.links.new(a,b)
    color=tree.nodes.new('ShaderNodeVertexColor')
    color.layer_name='Shade'
    color.location=(-760,320)
    source=color.outputs['Color']
    if k in ('Stock','Portland','Slate'):
        def tex(suffix,x,y):
            n=tree.nodes.new('ShaderNodeTexImage')
            n.image=bpy.data.images.load(str(asset/(k+suffix+'.png')))
            n.location=x,y
            if suffix:n.image.colorspace_settings.name='Non-Color'
            return n.outputs[0]
        mix=tree.nodes.new('ShaderNodeMixRGB')
        mix.blend_type='MULTIPLY'
        mix.inputs[0].default_value=1
        mix.location=(-380,350)
        connect(source,mix.inputs[1]);connect(tex('',-800,100),mix.inputs[2])
        source=mix.outputs[0]
        normal=tree.nodes.new('ShaderNodeNormalMap');normal.location=(-392,-240)
        connect(tex('_n',-800,-230),normal.inputs['Color'])
        connect(normal.outputs[0],bs.inputs['Normal'])
        sep=tree.nodes.new('ShaderNodeSeparateColor');sep.location=(-424,-578)
        connect(tex('_orm',-800,-606),sep.inputs[0]);connect(sep.outputs[1],bs.inputs['Roughness'])
    else:
        bs.inputs['Roughness'].default_value={'Iron':.46,'Glass':.22,'Clear':.13}.get(k,.67)
        if k=='Iron':bs.inputs['Metallic'].default_value=.53
        if k=='Clear':
            bs.inputs['Alpha'].default_value=.21
            m.surface_render_method='DITHERED'
        if k in ('Light','Goods'):
            connect(source,bs.inputs['Emission Color'])
            bs.inputs['Emission Strength'].default_value=5. if k=='Light' else .38
    connect(source,bs.inputs['Base Color'])
    materials[k]=m
    return m
cols={}
for name,faces in data.items():
    section,material_id=name.split('_')
    if section not in cols:
        cols[section]=bpy.data.collections.new(section)
        bpy.context.scene.collection.children.link(cols[section])
    vs=[];fs=[];uvs=[];cc=[];ids={}
    for points,uv,color in faces:
        ids_face=[]
        for v in points:
            key=tuple(round(x,6) for x in v)
            if key not in ids:ids[key]=len(vs);vs.append(v)
            ids_face.append(ids[key])
        if len(set(ids_face))!=len(ids_face):continue
        fs.append(ids_face)
        uvs.extend(uv)
        cc.extend([(*color,1.)]*len(points))
    # Remove duplicate/internal caps at common jambs before glTF validation.
    cleaned={}
    cursor=0
    for f in fs:
        key=tuple(sorted(f))
        if key not in cleaned:cleaned[key]=(f,uvs[cursor:cursor+len(f)],cc[cursor:cursor+len(f)])
        elif len(f)==4:
            other=cleaned[key][0]
            if (other.index(f[0])+1)%len(f)!=other.index(f[1]):del cleaned[key]
        cursor+=len(f)
    fs=[];uvs=[];cc=[]
    for f,uv,colors in cleaned.values():
        fs.append(f);uvs.extend(uv);cc.extend(colors)
    me=bpy.data.meshes.new(name)
    me.from_pydata(vs,[],fs)
    me.update()
    assert not me.validate(verbose=True), name
    assert len(uvs)==len(me.loops)==len(cc),(name,len(uvs),len(cc))
    layer=me.uv_layers.new()
    layer.data.foreach_set("uv",[f for u in uvs for f in u])
    vc=me.color_attributes.new('Shade','FLOAT_COLOR','CORNER')
    vc.data.foreach_set('color',[f for c in cc for f in c])
    ob=bpy.data.objects.new(name,me)
    cols[section].objects.link(ob)
    me.materials.append(material(material_id))
    ob.hide_render=section in ('Cracked','Shattered')
    ob.hide_set(ob.hide_render)
    ob['part']=section
    ob['surface']=material_id
tot=sum(len(p.vertices)-2 for o in bpy.context.scene.objects for p in o.data.polygons)
print("APEX_GEOMETRY",len(data),"objects",tot,"triangles")
for area in bpy.context.screen.areas:
    if area.type=='VIEW_3D':
        sp=area.spaces.active;sp.clip_start=.04
        sp.overlay.show_overlays=False
        sp.region_3d.view_distance=37.
        sp.region_3d.view_location=(0,6.,7.)
        sp.region_3d.view_rotation=Vector((-.35,-1.,.54)).to_track_quat('Z','Y')
        sp.shading.type='MATERIAL'
bpy.ops.file.pack_all()
bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(filepath=str(root/'Borough_Apex.blend'))
# Godot assigns repeatable external surfaces and retains colour attributes.
bpy.ops.export_scene.gltf(filepath=str(asset/'Borough_Apex.glb'),export_format='GLB',
    export_materials='NONE',export_vertex_color='ACTIVE',export_active_vertex_color_when_no_material=True,
    export_extras=True,export_yup=True,export_normals=True,export_texcoords=True,
    export_animations=False,export_cameras=False,export_lights=False,use_visible=False)
