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
# Smooth only along the circumference. Keep section changes sharp.
pot_normals=defaultdict(dict)
def revolved_band(key, y0, r0, y1, r1, i, count):
    dh,dr=y1-y0,r1-r0
    def normal(j):
        a=2*pi*j/count
        return tuple(Vector((dh*cos(a),dh*sin(a),-dr)).normalized())
    left,right=normal(i-1),normal(i)
    pot_normals[key][len(data[key])]=(left,right,right,left)
def finish_pots(me,key):
    if key not in pot_normals:return
    normals=[(0.,0.,0.)]*len(me.loops)
    for index,band in pot_normals[key].items():
        poly=me.polygons[index]
        assert len(poly.vertices)==4
        poly.use_smooth=True
        for k,n in zip(poly.loop_indices,band):
            assert poly.normal.dot(Vector(n))>.91
            normals[k]=n
    me.normals_split_custom_set(normals)
    me.update()

group='Facade'
# Lamp sockets use exactly the same curved coordinates as the lamp meshes.
sockets=[]
def socket(kind,slot,s,h,d):
    x,z,y=P(s,h,d)
    sockets.append([kind,slot,round(x,5),round(y,5),round(-z,5),round(max(-A,min(A,s))/R,6)])
def face(m,p,c='ffffff',uv=None):
    if not uv:
        a,b,z=map(Vector,(p[0],p[1],p[-1]))
        uv=[(0,.22),((b-a).length*.49,.22),((b-a).length*.49,.22+(z-a).length*.12)]
        if len(p)==4:uv.append((0,.22+(z-a).length*.12))
    data[group+'_'+m].append((p,uv,col(c)))
def div(a,b):
    return [a]+[i*A/24 for i in range(-24,25) if a+.0001<i*A/24<b-.0001]+[b]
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
panel('Interior','29272b',-L,L,4.35,8.29,-.33)
for h,c in [(.14,'554331'),(4.15,'2b211c')]:
    for a,b in zip(div(-L,L),div(-L,L)[1:]):
        face('Interior',[P(a,h,0),P(b,h,0),P(b,h,-1.24),P(a,h,-1.24)],c)
X=P(L,0,0)[0]
face('Stock',[(-X,-Z,0),(-X,-Z,8.23),(X,-Z,8.23),(X,-Z,0)],'aca39c',[(0,0),(0,3.215),(2*X/2.93,3.215),(2*X/2.93,0)])
# Lower cornice, drip course and corbel-supported lead coping.
group='Cornice'
for y,h,d,c in [(.06,.145,.18,'887f74'),(3.86,.115,.17,'d6cdbe'),(3.975,.307,.19,'f7f2ea'),(4.282,.133,.265,bone),(4.415,.105,.31,'efece8'),(4.52,.028,.35,'898786'),(7.66,.074,.1,'e5dccc'),(7.734,.342,.075,'c2b4a2'),(8.076,.097,.23,bone),(8.173,.071,.302,'f5ebdf')]:
    mould(-L,L,y,h,d,c,d+.12)
for i in range(65):
    x=-L+(i+.5)*2*L/65
    bar('Portland','d8cbb8',x,7.95,.191,.147,.245,.153,True)
    bar('Portland','faf4e9',x,8.048,.25,.207,.104,.204)
    bar('Portland','e4dacf',x,7.851,.17,.11,.12,.124)
for i in range(35):
    u=-L+i*2*L/35
    panel('Iron',('696760','746f69','575553')[i%3],u,u+2*L/35,8.235,8.285,.335,-.14)
    bar('Iron','a29a91',u,8.268,.346,.023,.084,.37)
for x in (-A,A):
    for i in range(9):
        bar('Portland','fff5e6',x,4.711+.346*i,.156,.352,.34,.24)
    mould(x-.211,x+.211,7.635,.094,.215)
    mould(x-.24,x+.24,4.558,.175,.226)
# Windows: reveal, twin sash, recessed glass, apron, carved hood and jambs.
def window(s,y,w,h,kind,broken=False,base=0):
    global group
    a,b=s-w/2,s+w/2
    group='Dormer' if y>10 else 'Fenestration'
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
    if y<8.:
        for dx in (-1,1):
            x=s+dx*(w*.5-.015)
            bar('Wood','fff3de',x,y+h*.5,base+.045,.036,h,.06)
            bar('Wood','7f7262',x+dx*.024,y+h*.5,base+.048,.013,h,.04)
        bar('Wood','efe7d7',s,y+.043,base+.067,w,.049,.12)
        bar('Portland','cfbdac',s,y-.146,base+.141,w+.207,.055,.18,True)
    count=3 if w>=1.05 else 2
    for j in range(1,count):
        if broken:
            bar('Wood','b4a991',a+j*w/count,y+h*.77,base-.014,.027,h*.46,.034)
        else:bar('Wood','beaf96',a+j*w/count,y+h*.5,base-.014,.028,h,.04)
    for f in ([.75] if broken else [.25,.75]):
        bar('Wood','cabcab',s,y+h*f,base-.018,w,.026,.05)
    group='Dormer' if y>10 else 'Upper'
    if broken:
        panel('Glass','454344',a,b,y+h*.5,y+h,base-.061)
        # Frayed curtain folds, pulled towards the broken sill.
        for sign in [-1,1]:
            def fold(i,j):
                v=j/8
                u=i/12
                width=(.184 if sign==1 else .347)
                xx=s+sign*(w*.46-u*width+.052*sin(v*6+i*.23)-.11*(1-v)**3)
                height=y+v*h*.536+(1-v)*((.07 if sign<0 else .34)+.054*sin(1.92*i)+.13*u)
                return P(xx,height,-.136+.049*cos(u*19.2+v*.75)+.197*(1-v)**3)
            for i in range(12):
                for j in range(8):
                    uv=[((2 if sign>0 else 0)+k/12,v/8) for k,v in [(i,j),(i+1,j),(i+1,j+1),(i,j+1)]]
                    face('Drape',[fold(i,j),fold(i+1,j),fold(i+1,j+1),fold(i,j+1)],tint('d5cbb8',.73+.22*cos(i*1.61)),uv)
        for j in range(14):
            x=a+.02+j*(w-.04)/14
            face('Glass',[P(x,y+.014,-.044),P(x+.043,y+.024+abs(.141*sin(j*1.347)),-.019),P(x+.069,y+.014,-.041)],'889195')
        for x in [a+.102,b-.21,b-.14,s-.22]:
            face('Glass',[P(x-.08,y+h*.5,base-.043),P(x,y+h*.5-random.uniform(.12,.41),base-.012),P(x+.125,y+h*.5,base-.043)],'948b7d')
    else:
        # Keep the seeded storefront props stable. Encode a full window UV
        # including the curved returns; a separate seed controls interior dressing.
        colour=random.choice(['43464a','524f48','363941','474549','494548','393737'])
        shade=random.uniform(.65,.93) if random.random()<.52 else 0.
        seed=int(abs(s*3701)+y*413)+(79 if s<0 else 0)
        variation=random.Random(seed)
        tag=2+(seed%83)
        knots=div(a,b)
        for l,r in zip(knots,knots[1:]):
            lo,hi=(l-a)/w,(r-a)/w
            face('Glass',[P(l,y,base-.096),P(r,y,base-.096),P(r,y+h,base-.096),P(l,y+h,base-.096)],colour,[(tag+lo,0),(tag+hi,0),(tag+hi,1),(tag+lo,1)])
        # Dark stepped reveals, caulking, projecting drip ledges and sash meeting rails.
        for side in [-1,1]:
            bar('Wood','685c4c',s+side*(w*.5-.068),y+h*.5,base-.026,.022,h-.07,.105)
        bar('Wood','ab9a82',s,y+h*.509,base+.035,w-.045,.032,.056)
        bar('Iron','60564b',s,y-.104,base+.198,w+.294,.018,.128)
        if shade:
            blind=tint(variation.choice(['ae9e81','766651','bcafa0','8e8876']),.84)
            bottom=y+shade*h
            panel('Wood',blind,a+.073,b-.073,bottom,y+h-.036,base-.077)
            bar('Wood','4e4236',s,bottom,base-.072,w-.142,.023,.02)
        if variation.random()<.69:
            for side in [-1,1]:
                width=w*variation.uniform(.105,.32)
                cloth=variation.choice(['9d9486','71695d','876d59','b2a898','594d42'])
                for i in range(7):
                    def fold_pt(k,t):
                        u=k/7
                        return P(s+side*(w*.44-u*width*(1.-.32*sin(t*pi))),(y+.05+.042*cos(k*1.1)) if t==0 else y+h*t-.04,base-.067+.012*cos(k*2.63))
                    for q in range(2):
                        t=q*.5
                        face('Wood',[fold_pt(i,t),fold_pt(i+1,t),fold_pt(i+1,t+.5),fold_pt(i,t+.5)],tint(cloth,.48+.37*cos(i*2.54)))
def upper(a,b,corner=False,service=False):
    global group
    s=(a+b)/2
    y=4.828 if corner else 4.92
    h=2.57 if corner else (2.191 if s<0 else 2.405)
    w=1.187 if s<0 else 1.067
    if corner:w=.845 if abs(s)>.1 else 1.207
    if service:w=.935
    group='Masonry'
    lo,hi=4.43,8.213
    c=tint('ffffff',random.uniform(.78,.93)) if not service else 'ada5a0'
    for u,v,r,t in [(a,s-w/2,lo,hi),(s+w/2,b,lo,hi),(s-w/2,s+w/2,lo,y),(s-w/2,s+w/2,y+h,hi)]:
        panel('Portland' if corner else 'Stock','f5ece1' if corner else c,u,v,r,t,0.,-.16)
    window(s,y,w,h,1 if s<0 and not service and not corner else 2,corner and abs(s)<.05)
    if corner:
        group='Quoins'
        for x in [a,b] if abs(s)<.1 else []:
            lathe('Portland','eddfcb',x,.109,[(4.57,.125),(4.804,.128),(4.89,.088),(7.226,.078),(7.26,.096),(7.31,.083),(7.421,.144),(7.53,.15)],12)
            for m in [-1,1]:
                bar('Portland',bone,x+m*.083,7.386,.228,.057,.095,.08)
        mould(a,b,7.512,.096,.181)
    else:
        for dx in [-1,1]:
            x=s+dx*(w*.5+.126)
            bar('Stock',tint('7c6d61',.92),x,y+h*.5,.001,.042,h,.013)
# Long iron downpipes with collar bands and stone brackets
group='Rainwater'
for sign,j in [(-1,4),(1,5),(1,8)]:
    u=sign*(A+2.7*j-.066)
    lathe('Iron','493f34',u,.33,[(.09,.083),(.38,.078),(.421,.054),(7.74,.054),(7.88,.112),(8.02,.141)],9)
    for y in [.41,2.16,3.827,4.741,6.25,7.692]:
        lathe('Iron','63584a',u,.33,[(y,.075),(y+.048,.075)],9)
        bar('Iron','453c32',u,y+.022,.32,.161,.032,.32)
# Stockroom atlas, bottom-left UV origin for Blender. Border for mip filtering.
def mapped(tile,points,c='ffffff',lo=0.,hi=1.):
    uv=[((tile%4+.016+.968*x)/4,1-(tile//4+.016+.968*y)/4) for x,y in [(lo,1),(hi,1),(hi,0),(lo,0)]]
    face('Display',points,c,uv)
def strip(tile,s,y,d,w,h,c='ffffff'):
    start=s-w*.5
    knots=div(start,start+w)
    for a,b in zip(knots,knots[1:]):
        mapped(tile,[P(a,y-h*.5,d),P(b,y-h*.5,d),P(b,y+h*.5,d),P(a,y+h*.5,d)],c,(a-start)/w,(b-start)/w)
def case(tile,x,b,d,w,h,t,c='ffffff',lid=0):
    a=x-w*.5;z=x+w*.5
    strip(tile,x,b+h/2,d,w,h,c)
    for s in (a,z):
        ds=[d-t,d] if s==a else [d,d-t]
        mapped(tile,[P(s,ds_y,ds_x) for ds_x,ds_y in [(ds[0],b),(ds[1],b),(ds[1],b+h),(ds[0],b+h)]],tint(c,.69))
    knots=div(a,z)
    for p,q in zip(knots,knots[1:]):
        mapped(lid,[P(p,b+h,d),P(q,b+h,d),P(q,b+h,d-t),P(p,b+h,d-t)],c,(p-a)/w,(q-a)/w)
def vessel(x,d,y,h,r,i):
    # Revolved, with a printed front label and a rolled rim.
    pot=i==15
    key='2c4d49' if pot else ['603416','244336','652b17'][i-8]
    rings=[(0.,.69),(.09,.75),(.93,1.),(1.,1.06)] if pot else [(0.,.88),(.08,1.),(.67,1.),(.79,.45),(.96,.43),(1.,.5)]
    cx,cy,_=P(x,0,d);normal=max(-A,min(A,x))/R
    n=12 if pot else 8
    prev=None
    for j,(u,rad) in enumerate(rings):
        row=[(cx+sin(normal+2*pi*k/n)*rad*r,cy-cos(normal+2*pi*k/n)*rad*r,y+h*u) for k in range(-n//2,n//2+1)]
        if prev:
            for k in range(n):
                quad=[prev[k],prev[k+1],row[k+1],row[k]]
                if j==2 and n//4<=k<3*n//4:mapped(i,quad,'ffffff',(k-n//4)*2/n,(k+1-n//4)*2/n)
                else:face('Goods',quad,key if j<len(rings)-1 else 'c2904c')
        prev=row
    face('Goods',row[:-1],'453224' if pot else 'b99457',[(v[0],v[1]) for v in row[:-1]])
def display(s,w,idx,side,plant):
    rnd=random.Random(765+int(100*s))
    wide=bool(side)
    strip(2+idx%2,s,1.94,-1.195,w-.014,2.95,'766452')
    case(0,s,.64,-.09,w-.08,.115,.88,'ba9b84')
    case(1,s,.75,-.56,w-.16,.545,.54,'e8dbc7')
    for row,y in enumerate([1.295,1.896,2.473]):
        case(0,s,y,-.54,w-.13,.066,.54)
        bar('Brass','ab7743',s,y+.049,-.529,w-.14,.013,.02)
        for k in range(8 if wide else 4):
            x=s+(k-(3.5 if wide else 1.5))*(.267 if wide else .284)
            if (k+row+idx)%4==1 or (row==2 and k%3!=1) or (plant and row==0 and abs(x-s)<.28):continue
            if (k+row+idx)%4==0 or row==2:
                case(4+(k+idx+row*3)%4,x,y+.066,-.622,.225,rnd.uniform(.22,.36),.163,lid=11)
            else:
                vessel(x,-.766,y+.066,rnd.uniform(.294,.441),.067,8+(row+k+idx)%3)
    # Offset heights keep the bottles and the printed tins visible from above.
    for k in range(5 if wide else 3):
        if plant and abs(k-(2 if wide else 1))<=(1 if wide else 0):continue
        x=s+(k-(2 if wide else 1))*(.42 if wide else .426)
        h=rnd.choice([.105,.226,.367,.463])
        case(0,x,.755,-.174,.364,h,.365,'c39777')
        if (k+idx)%3==1:vessel(x,-.313,.755+h,.447,.104,9)
        else:
            case(4+(idx+k)%4,x,.755+h,-.191,.287,.283,.247,lid=11)
            if not plant and (idx+k)%2==0:case(4+(idx+k+1)%4,x,.755+h+.283,-.202,.253,.241,.224,lid=11)
    if plant:vessel(s+.037,-.303,.755,.326,.198,15)
def handle(x):
    # Two domed rosettes, a turned grip with projecting returns and a lock.
    for y in [1.046,1.59,.897]:
        r=.073 if y>.95 else .041
        q=None
        for d,scale,c in [(.166,1.,'7c4a25'),(.191,1.,'bf9051'),(.204,.76,'f3d18c'),(.207,.52,'945825'),(.242 if y>.95 else .209,.44,'d7a459')]:
            row=[P(x+r*scale*cos(i*pi/5),y+r*scale*sin(i*pi/5),d) for i in range(10)]
            if q:
                for i in range(10):face('Brass',[q[i-1],q[i],row[i],row[i-1]],c)
            q=row
        face('Brass' if y>.95 else 'Iron',q,'cf9c53' if y>.95 else '1b1915',[(v[0],v[2]) for v in q])
        if y>.95:bar('Brass','c09154',x,y,.315,.055,.048,.12)
        else:bar('Iron','282020',x,y-.017,.212,.013,.032,.01)
    lathe('Brass','dfb369',x,.291,[(.998,.012),(1.027,.043),(1.07,.041),(1.095,.028),(1.113,.045),(1.133,.033),(1.49,.033),(1.514,.046),(1.529,.029),(1.569,.041),(1.609,.041),(1.64,.012)],10)
    for y in [1.14,1.474]:lathe('Brass','774722',x,.291,[(y,.035),(y+.014,.035)],8)
def pier(x,p):
    # Aged limestone bases, stepped imposts and carved brackets.
    for h,y,d,w in [(.045,.641,.262,1.29),(.064,.692,.212,1.10),(.049,3.534,.219,1.14),(.055,3.685,.269,1.28),(.044,3.774,.312,1.39),(.044,3.902,.321,1.41)]:
        bar('Portland','eee4d6',x,y,d,p*w,h,.118,True)
    for dx in [-.31,0,.31]:
        lathe('Portland','e1d3c1',x+dx*p,.211,[(3.54,p*.071),(3.589,p*.114),(3.665,p*.144),(3.695,p*.111)],7)
    for k in range(5):
        bar('Portland','afa391',x,.955+.553*k,.186,p*.96,.011,.012)
def joinery(a,b,idx,side,door):
    s=(a+b)/2; w=b-a
    bar('Iron','24252a',s,.416,.062,w,.548,.32)
    bar('Portland','ece1d1',s,3.674,.094,w,.464,.19,True)
    for y,h,d,c in [(.242,.063,.11,'403d39'),(.631,.047,.096,'48423e'),(.694,.067,.134,'282729'),(.74,.029,.093,'55504b'),(2.927,.095,.085,'282527'),(2.988,.024,.067,'5a5147'),(3.373,.112,.109,'282729')]:
        bar('Iron',c,s,y,d,w,h,.148)
    for y in (.674,2.958,3.344):bar('Brass','af844e',s,y,.139 if y<1 else .113,w,.014,.031)
    for dx in [-1,1]:
        x=s+dx*(w*.5-(.25 if side else .112))
        bar('Iron','1c1b1d',x,2.036,.082,.085,2.659,.141)
        bar('Iron','514b43',x-dx*.038,2.045,.083,.018,2.6,.043)
    if door:
        strip(12+(idx//2)%3,s,3.144,.094,1.761,.336)
        return
    n=3 if side else 2
    for i in range(n):
        x=a+(i+.5)*w/n
        strip(1,x,.438,.068,w/n-.043,.339)
    for i in range(1,n):
        x=a+i*w/n
        bar('Iron','262425',x,1.808,.072,.066,3.096,.12)
        bar('Iron','605b54',x-.022,1.808,.084,.016,3.096,.019)
        bar('Iron','141518',x+.013,1.8,.093,.032,3.072,.026)
        for y in [.776,2.845,3.31]:
            bar('Iron','484039',x,y,.099,.095,.061,.109)
            bar('Brass','c3995e',x,y,.105,.093,.018,.011)

def shop(a,b,idx,side=0):
    global group
    group='Arcade'
    s=(a+b)/2
    w=b-a
    pillar=.47 if side else .193
    slot=((1 if side<0 else 9)+idx) if side else 0
    for x in (a,b):
        for y,k,d,width in [(.08,.48,.231,1.21),(.48,.63,.245,1.23),(.63,3.58,.182,1.),(3.58,3.75,.228,1.14),(3.75,3.97,.282,1.31)]:
            # Posts are generated once at shared bay boundaries.
            if x==b and b<L-.001:continue
            bar('Portland',bone,x,(y+k)*.5,d,pillar*width,k-y,.46,y in (.48,3.58,3.75))
        if x==a or x==L:
            pier(x,pillar)
            for dx in [-.31,.31]:bar('Portland','dfcdb6',x+dx*pillar,2.08,.201,.023,2.84,.03)
    group='Showcase'
    joinery(a,b,idx,side,side!=0 and idx in (1,4,6))
    group='Showcase'
    if side!=0 and idx in (1,4,6):
        # Paired glazed leaves, set inside a dark architrave.
        strip(3,s,1.66,-1.19,2.55,2.935,'675143')
        for i in (-1,1):
            case(0,s+.785*i,.17,-.558,.34,2.495,.551,'6f6155')
            bar('Iron','211d1c',s+.54*i,1.57,-.587,.037,2.529,.12)
        bar('Wood','362821',s,.634,-.772,1.36,.899,.36)
        case(0,s,1.085,-.744,1.38,.077,.425,'af9978')
        for i in range(3):
            case(5+i,s-.423+i*.17,1.162,-.811,.158,.19+.05*(i%2),.15,lid=11)
        lathe('Brass','b79458',s+.296,-.889,[(1.162,.11),(1.196,.066),(1.214,.023),(1.543,.014)],8)
        socket('counter',slot,s+.296,1.55,-.889)
        lathe('Light','ffbf70',s+.296,-.889,[(1.481,.134),(1.684,.084)],10)
        for dx in [-.972,-.855,.855,.972]:
            bar('Iron','2a2626',s+dx,1.62,.109,.076,2.989,.899)
            bar('Iron','65594c',s+dx,1.572,.133,.022,2.74,.044)
        for dx in [-.413,.413]:
            x=s+dx
            sign=1 if dx>0 else -1
            bar('Iron','282426',x,.437,.127,.822,.546,.26)
            strip(1,x,.446,.136,.706,.377)
            bar('Brass','ae7b44',x,.265,.145,.693,.084,.023)
            panel('Clear','bfae94',x-.343,x+.343,.757,2.579,.073)
            for edge in [-1,1]:
                bar('Iron','252224',x+edge*.363,1.634,.158,.099,2.045,.16)
                bar('Brass','c49758',x+edge*.314,1.642,.162,.017,1.901,.031)
                bar('Iron','534940',x+edge*.347,1.644,.169,.021,1.883,.03)
            for y in (.717,1.944,2.591):
                bar('Iron','292528',x,y,.163,.814,.086,.16)
                bar('Brass','d0a261',x,y+.026,.176,.694,.016,.024)
            bar('Iron','201e21',x,2.26,.138,.036,.558,.061)
            bar('Iron','433c33',x-sign*.257,1.291,.139,.079,1.198,.126)
            bar('Brass','9b6838',x-sign*.257,1.271,.17,.094,.893,.055)
            bar('Iron','332922',x-sign*.257,1.271,.172,.068,.855,.009)
            handle(x-sign*.257)
            for y in [.392,.502]:bar('Iron','5b5146',x,y,.152,.411,.022,.05)
            bar('Brass','bc8e52',x,.451,.18,.391,.082,.092)
            bar('Iron','272123',x,.44,.186,.326,.037,.012)
        bar('Portland','ac9784',s,.151,.29,1.938,.116,.51)
        bar('Iron','1f221f',s,2.747,.316,2.221,.134,.48,True)
        bar('Brass','ce9f63',s,2.738,.319,2.208,.023,.037)
        for dx in [-1.036,1.036]:
            x=s+dx
            lathe('Iron',metal,x,.273,[(2.132,.028),(2.192,.123),(2.224,.119)],8)
            socket('lantern',slot,x,2.376,.273)
            lathe('Light','ffbc60',x,.273,[(2.222,.107),(2.531,.134)],8)
            lathe('Iron','39302a',x,.273,[(2.52,.157),(2.562,.165),(2.688,.049),(2.741,.02)],8)
            for y,r in [(2.214,.126),(2.528,.164)]:lathe('Brass','ca9b5b',x,.273,[(y,r),(y+.02,r)],8)
            for z in (-.081,.081):bar('Iron','322826',x+z,2.38,.374,.018,.342,.036)
        return
    plant=(side and idx in (0,3,7)) or (not side and idx==1)
    display(s,w,idx,side,plant)
    # Preserve the original building's seeded curtains, roof and garden.
    for j in range(9):
        random.choice(range(4));random.random()
    for k in range(2):
        for j in range(6):
            random.random();random.choice(range(4 if (j+idx)%3 else 5))

    for shift in ([-.44,.44] if side else [0]):
        x=s+shift
        h=2.38+random.uniform(-.18,.22)
        lathe('Iron',metal,x,-.53,[(h+.15,.015),(4.,.015)],5)
        lathe('Iron','6b4830',x,-.53,[(h+.08,.173),(h+.254,.052)],8)
        socket('pendant',slot,x,h-.045,-.53)
        lathe('Light','ffcd8a',x,-.53,[(h-.115,.157),(h-.099,.17),(h+.083,.102),(h+.092,.092)],12)
        lathe('Brass','c2965c',x,-.53,[(h-.123,.163),(h-.094,.176)],12)
    if plant:
        # Ceramic planter and clusters of leaves with a centre vein.
        d=-.303;X=s+.037
        d=-.303
        lathe('Wood','614029',X,d,[(1.,.031),(2.02,.012)],7)
        for j in range(138):
            angle=j*2.399
            elev=(j/138)**.85
            span=random.uniform(.09,.375)*(1.-elev*.45)
            dx=cos(angle)*span;dz=sin(angle)*span*.46
            x=X+dx
            y=1.078+elev*1.155
            q=d+dz
            norm=Vector((sin(angle)*.048,.023,cos(angle)*.047))
            base=Vector(P(x,y,q))
            tip=Vector(P(x+dx*.55,y+random.uniform(-.038,.117),q+dz*.49))
            mid=base.lerp(tip,.46)
            ridge=mid+Vector((0,0,.016))
            c=random.choice(['506036','34491e','515827','696431','41441f','73773c'])
            face('Goods',[base,mid+norm,tip,ridge],c)
            face('Goods',[tip,mid-norm,base,ridge],tint(c,.67))
            if j%8==0:
                lathe('Goods','ce9a40',x,q,[(y,.014),(y+.031,.036),(y+.061,.014)],5)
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
# Overlapping slate courses. Separate UV seams at the hip and the rounded nose.
group='Roof'
def eaves(s,t,offset=0.):
    d=.043-1.993*t+offset
    return P(s*(1.-3.4641*t/21.6)+math.copysign(A*3.4641*t/21.6,s) if abs(s)>A else s,11.56+2.94*t,d)
knots=div(-L,L)
for j in range(20):
    t=j/20;v=(j+1)/20
    ry=(j%16)/16
    for a,b in zip(knots,knots[1:]):
        def uv_dist(q):
            if abs(q)<=A+.00001:return q*(1.-t*.89)
            return math.copysign((abs(q)-A)*(1.-t*.16),q)
        u,w=uv_dist(a)/2.86,uv_dist(b)/2.86
        color=tint('e7e9eb',.86+.071*cos(j*3.7))
        face('Slate',[eaves(a,t,.018),eaves(b,t,.018),eaves(b,v),eaves(a,v)],color,[(u,ry+.0003),(w,ry+.0003),(w,ry+.0623),(u,ry+.0623)])
        face('Iron',[eaves(a,t),eaves(b,t),eaves(b,t,.018),eaves(a,t,.018)],'343237')
# Lead cap over supporting battens and flashing along the roof apex.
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
age=random.Random(7654)
def chimney_pot(s,h):
    x,z,_=P(s,0,-1.953)
    c=age.choice(['87513d','94523a','855342','995b40','794637'])
    h0=h+.07
    high=age.uniform(.59,.665)
    rings=[(.0,.168,.48),(.045,.156,.7),(.097,.154,.85),(.122,.124,.91),
           (high-.106,.12,1.),(high-.086,.134,.69),(high-.056,.134,.85),
           (high-.045,.146,.62),(high-.008,.147,.45),(high,.137,.34),
           (high-.003,.103,.215),(high-.039,.10,.09),(.075,.097,.028)]
    n=24
    last=None
    for y,r,shade in rings:
        row=[]
        for i in range(n):
            a=2*pi*i/n
            row.append((x+r*cos(a),z+r*sin(a),h0+y+.0035*sin(3*a+2*s)))
        if last:
            for i in range(n):
                revolved_band(group+'_Pot',old_y,old_r,y,r,i,n)
                face('Pot',[last[i-1],last[i],row[i],row[i-1]],tint(c,shade*.91))
        old_y,old_r=y,r
        last=row
    face('Pot',last,'151312',[(u,v) for u,v,_ in last])
def lead(s):
    # Apron lapped over slate and stepped side returns
    bar('Iron','544f49',s,14.207,-1.569,1.338,.267,.802)
    bar('Iron','908a80',s,14.335,-1.546,1.358,.032,.835)
    face('Iron',[P(s+a,h,d) for a,h,d in [(-.743,13.797,-1.417),(.743,13.797,-1.417),(.657,14.148,-1.571),(-.657,14.148,-1.571)]],'635f5b')
    bar('Iron','474647',s,14.562,-1.917,1.42,.118,.51)
    for sign in (-1,1):
        for i in range(4):
            p=-1.534-.108*i
            y=14.091+.157*i
            bar('Iron','79766e',s+sign*.636,y,p,.086,.255,.136)
            face('Iron',[P(s+sign*a,y+b,p+c) for a,b,c in [(.62,-.173,.051),(.78,-.173,.051),(.78,.037,-.088),(.62,.037,-.088)]],'615e59')
# Stone pediments, lead cheeks and slate caps over the dormers
for side in [-1,1]:
    for j in range(7 if side==1 else 5):
        x=side*(A+2.45+j*2.575)
        variant=(j+(1 if side<0 else 0))%5
        group='Dormer'
        bar('Portland','afa299',x,13.036,-.362,1.18,1.78,.11)
        group='Dormer'
        window(x,12.38,.85,1.346,2,False,-.175)
        group='Dormer'
        mould(x-.713,x+.713,13.82,.103,-.03,bone,.45)
        ped=[(x-.72,13.91),(x,14.30),(x+.72,13.91)]
        face('Portland',[P(u,h,-.146) for u,h in ped[::-1]],'eee7d9')
        path('Portland',bone,ped,.077,-.009,-.205)
        # Slate tile coordinates are in metres on each rake, not generic box coordinates.
        for sign in (-1,1):
            def rake(t,u,lip=0.):
                return P(x+sign*.766*t,14.467-.414*t+lip,-.055-u)
            for i in range(5):
                f=i/5;q=(i+1)/5
                u=i%2*.041
                face('Slate',[rake(f,0),rake(f,2.146),rake(q,2.146,.018),rake(q,0,.018)],'dcdfe5',[(u,(5-i)/16),(u+.817,(5-i)/16),(u+.817,(4-i)/16),(u,(4-i)/16)])
                face('Iron',[rake(q,0,.018),rake(q,2.146,.018),rake(q,2.146),rake(q,0)],'4f4c44')
            path('Iron','6d6762',[(x,14.394),(x+sign*.765,13.997)],.059,-.022,-2.206)
            path('Portland','cdbfa9',[(x,14.245),(x+sign*.569,13.94)],.036,-.114,-.211)
            # Courses and step flashing on the dormer cheek.
            def cheek(v,r,bump=0.):
                return P(x+sign*(.618+bump),12.10+1.878*v,-.178-(.344+v*1.562)*r)
            for j in range(10):
                v=j/10;k=(j+1)/10;u=(j%2)*.048
                face('Slate',[cheek(v,0,.015),cheek(v,1,.015),cheek(k,1),cheek(k,0)],'bcbcc0',[(u,j/16),(u+.13+v*.586,j/16),(u+.13+k*.586,k*10/16),(u,k*10/16)])
                face('Iron',[cheek(v,0),cheek(v,0,.015),cheek(v,1,.015),cheek(v,1)],'484642')
            for j in range(7):
                v=j/7;k=(j+1)/7
                face('Iron',[cheek(v,.72,.04),cheek(v,1,.04),cheek(k,1,.04),cheek(k,.72,.04)],'827d76' if j%2 else '716d6a')
            bar('Portland','f4f0e2',x+sign*.564,13.04,-.118,.131,1.584,.186)
            bar('Iron','6b6461',x+sign*.649,13.955,-.126,.182,.102,1.946)
            bar('Portland','feeee6',x+sign*.564,13.791,-.073,.183,.126,.314,True)
        bar('Iron','817f76',x,14.47,-.029,.131,.093,2.187)
        # Lead ridge end, segmented stone returns, recessed tympanum.
        for sign in (-1,1):
            path('Portland','b8ad9c',[(x,14.335),(x+sign*.644,13.977)],.032,.009,-.132)
            bar('Portland','d6cebd',x+sign*.512,12.301,.042,.217,.108,.35)
            for i in range(3):
                u=.32+i*.499
                path('Iron','837d72',[(x,14.471),(x+sign*.763,14.063)],.027,-u,-u-.032)
        mould(x-.739,x+.739,13.86,.044,.05,'e2d9c5',.225)
        if variant in (0,3):
            lathe('Portland',bone,x,-.107,[(14.387,.049),(14.452,.078),(14.503,.099),(14.558,.087),(14.609,.047),(14.619,.017)],12)
        else:
            bar('Iron','7c7569',x,14.465,.013,.148,.128,.109)
        if variant in (1,3,4):
            for j in range(4):
                bar('Iron','423b35',x,13.981+j*.043,-.087,.36-j*.073,.024,.08)
    for i,loc in enumerate([4.04,11.9,18.25] if side>0 else [3.98,10.62,15.46]):
        x=side*(A+loc)
        group='Stacks'
        h=15.68+random.uniform(-.19,.28)
        bar('Stock','e1d5c9',x,(h+13.19)*.5,-1.61,1.24,h-13.19,.7)
        panel('Stock','dad5c9',x-.62,x+.62,13.19,h,-2.31)
        bar('Portland','967e6f',x,h-.15,-1.542,1.37,.11,.86)
        bar('Portland','bdaca1',x,h+.022,-1.503,1.46,.105,.92)
        for ring in [h-.46,h-.32]:
            bar('Stock','a89d92',x,ring,-1.552,1.292,.083,.765)
        for j in [-1,0,1]:
            u=x+j*.368
            chimney_pot(u,h)
        lead(x)
group='Roof'
for j in range(6):
    x=(j-2.5)*2.32
    bar('Iron','585653',x,14.57,-10.28,1.887,.137,2.78)
    for k in range(4):
        bar('Glass','62676a',x+(k-1.5)*.43,14.646,-10.34,.4,.025,2.57)

# Folded dry leaves in the gutter, in shallow pockets of the flat roof and behind the stacks.
def leaf(s,d,h):
    a=age.uniform(0,2*pi)
    r=age.uniform(.042,.094)
    c=age.choice(['6c4b29','916535','a77a36','817044','584634','9d5b28','ac8a4d','605333','724934'])
    def pt(u,v,z):
        return P(s+r*(u*cos(a)-v*sin(a)),h+z*r,d+r*(v*cos(a)+u*sin(a)))
    l=pt(-.96,0,.13);m=pt(-.08,0,0);k=pt(1.,0,.26)
    for end in [-1,1]:
        a1=pt(-.44,.46*end,.12)
        a2=pt(.34,.41*end,age.uniform(.13,.34))
        face('Litter',[l,a1,m],tint(c,.83))
        face('Litter',[m,a1,a2],tint(c,.92+.18*end))
        face('Litter',[m,a2,k],tint(c,1.12))
for side,locs in [(1,[4.04,11.9,18.25]),(-1,[3.98,10.62,15.46])]:
    for loc in locs:
        for k in range(19):
            s=loc+age.gauss(.15,.56)
            d=-2.54-abs(age.gauss(.0,.34))
            p=P(side*(A+s),14.5,d)
            if 10.16<p[1]<13.24 and abs(p[0])<6.94:continue
            leaf(side*(A+s),d,14.507+age.random()*.017)
    for j in range(13):
        s=age.uniform(.4,21.15)
        for k in range(age.randint(3,15)):
            leaf(side*(A+min(21.48,s+age.gauss(0,.225))),age.uniform(.095,.269),11.601+age.random()*.015)
    for j in range(4):
        s=age.uniform(1.42,15.)
        for k in range(age.randint(8,20)):
            v=s+age.gauss(.0,.39)
            d=-2.14-abs(age.gauss(.0,.15))
            if any(abs(v-loc)<.86 for loc in locs):continue
            p=P(side*(A+v),14.5,d)
            if 10.16<p[1]<13.24 and abs(p[0])<6.94:continue
            if p[1]<.16 or abs(p[0])>p[1]*.577+.13:continue
            leaf(side*(A+v),d,14.506+age.random()*.013)
for j in range(6):
    for k in range(age.randint(6,21)):
        leaf((j-2.5)*2.32+age.gauss(.28,.39),-10.21+abs(age.gauss(.0,.19)),14.509+age.random()*.012)
# Two caught corners at the sill. Loose pages use a separate shared batch in Godot.
group='Upper'
for sheet in range(2):
    def sheetpoint(k,j):
        u=k/4-.5;v=j/6-.5
        return P((.283 if not sheet else -.265)+u*.203,4.855+v*.033+.024*sin(u*3+sheet),.186-v*.264)
    for k in range(4):
        for j in range(6):
            corners=[(k,j),(k+1,j),(k+1,j+1),(k,j+1)]
            verts=[sheetpoint(u,v) for u,v in corners]
            face('Paper',verts,['efe7ce','c5c9c9','e4dbc9'][sheet%3],[(sheet*2+u/4,v/6) for u,v in corners])
import json
(asset/'ShopLights.json').write_text(json.dumps(sockets,indent=1))
print("SHOP_SOCKETS",len(sockets))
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
        connect(tex('_cast',-800,-230),normal.inputs['Color'])
        connect(normal.outputs[0],bs.inputs['Normal'])
        sep=tree.nodes.new('ShaderNodeSeparateColor');sep.location=(-424,-578)
        connect(tex('_packed',-800,-606),sep.inputs[0]);connect(sep.outputs[1],bs.inputs['Roughness'])
    else:
        bs.inputs['Roughness'].default_value={'Iron':.46,'Glass':.22,'Clear':.13}.get(k,.67)
        if k=='Brass':
            bs.inputs['Metallic'].default_value=.77
            bs.inputs['Roughness'].default_value=.29
        if k=='Iron':bs.inputs['Metallic'].default_value=.53
        if k=='Clear':
            bs.inputs['Alpha'].default_value=.21
            m.surface_render_method='DITHERED'
        if k=='Display':
            tex=tree.nodes.new('ShaderNodeTexImage')
            tex.image=bpy.data.images.load(str(asset/'Stockroom.png'))
            mix=tree.nodes.new('ShaderNodeMixRGB')
            mix.blend_type='MULTIPLY'
            mix.inputs[0].default_value=1
            connect(source,mix.inputs[1]);connect(tex.outputs[0],mix.inputs[2])
            source=mix.outputs[0]
        if k in ('Light','Goods','Display'):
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
            if section in ('Dormer','Stacks','Roof'):
                v=(v[0],v[1],v[2]-(3.70 if section=='Dormer' else 3.31))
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
    if material_id=='Brass':
        for poly in me.polygons:
            if len(poly.vertices)==4 and all(0.81<vs[v][2]<1.75 for v in poly.vertices):
                poly.use_smooth=True
    me.update()
    assert not me.validate(verbose=True), name
    assert len(uvs)==len(me.loops)==len(cc),(name,len(uvs),len(cc))
    layer=me.uv_layers.new()
    layer.data.foreach_set("uv",[f for u in uvs for f in u])
    vc=me.color_attributes.new('Shade','FLOAT_COLOR','CORNER')
    vc.data.foreach_set('color',[f for c in cc for f in c])
    finish_pots(me,name)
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
        sp.region_3d.view_location=(0,6.,5.)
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
