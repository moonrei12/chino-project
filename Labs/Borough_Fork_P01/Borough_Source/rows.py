"""Street modules in metre units. X across, Y up, Z towards pavement. One batch per finish per module."""
import bpy, math, random
from math import cos,sin,pi,atan2
from mathutils import Vector
from pathlib import Path
from collections import defaultdict
bpy.ops.wm.read_factory_settings(use_empty=True)
root=Path(__file__).resolve().parent
asset=root.parent/'assets'/'borough'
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

finish=0
# UV bands preserve the single Hall trim draw, including edge wear.
hall_green='274b42'
hall_brass='95866c'
def face(c,p,m='Trim',uv=None,edge=False):
    if group=='Hall' and m=='Trim' and c in (hall_green,hall_brass):
        code=(80 if c==hall_green else 100)+(5 if edge else 0)
        uv=[(code+.25,0)]*len(p)
    if uv is None:
        a,b,d=map(Vector,[p[0],p[1],p[-1]])
        u=(b-a).length/2.93;v=(d-a).length/2.56
        uv=[(0,0),(u,0),(u,v),(0,v)][:len(p)]
    if finish and m=="Trim":uv=[(u+finish,v) for u,v in uv]
    rgb=tuple((int(c[i:i+2],16)/255.)**2.2 for i in [0,2,4]) if type(c)==str else c
    data[group+'_'+m].append(([(x,-z,y) for x,y,z in p],uv,rgb))
def box(c,x,y,z,w,h,t,m='Trim',rz=0,rx=0):
    if group=='Hall' and m=='Trim' and c in (hall_green,hall_brass) and max(w,h,t)>.19:
        # Chamfer long extrusions; edge faces use a separate finish.
        dims=[w*.5,h*.5,t*.5]
        axis=dims.index(max(dims))
        i,j=(axis+1)%3,(axis+2)%3
        u,v=dims[i],dims[j]
        r=min(.012,min(u,v)*.29)
        rings=[]
        for end in [-1,1]:
            ring=[]
            for q,l in [(-u+r,-v),(u-r,-v),(u,-v+r),(u,v-r),(u-r,v),(-u+r,v),(-u,v-r),(-u,-v+r)]:
                point=[0.]*3
                point[axis],point[i],point[j]=dims[axis]*end,q,l
                a,b,d=point
                b,d=b*cos(rx)-d*sin(rx),d*cos(rx)+b*sin(rx)
                ring.append((x+a*cos(rz)-b*sin(rz),y+a*sin(rz)+b*cos(rz),z+d))
            rings.append(ring)
        lo,hi=rings
        for k in range(8):
            n=(k+1)%8
            face(c,[lo[k],lo[n],hi[n],hi[k]],edge=(k%2==1))
        face(c,lo[::-1])
        face(c,hi)
        return
    pts=[]
    for k in [-1,1]:
        for i,j in [(-1,-1),(1,-1),(1,1),(-1,1)]:
            a,b,d=i*w/2,j*h/2,k*t/2
            b,d=b*cos(rx)-d*sin(rx),d*cos(rx)+b*sin(rx)
            pts.append((x+a*cos(rz)-b*sin(rz),y+a*sin(rz)+b*cos(rz),z+d))
    for ids in [(4,5,6,7),(1,0,3,2),(0,4,7,3),(5,1,2,6),(7,6,2,3),(0,1,5,4)]:
        face(c,[pts[i] for i in ids],m)
def turn(c,x,z,rings,n=10,pot=False):
    smooth=group=='Hall' and c in (hall_green,hall_brass)
    if smooth:n=max(n,16)
    prev=None
    for el in rings:
        y,r=el[:2]
        row=[(x+r*cos(i*2*pi/n),y,z-r*sin(i*2*pi/n)) for i in range(n)]
        if prev:
            for i in range(n):
                quad_points=[prev[i-1],prev[i],row[i],row[i-1]]
                uv=None
                if pot or smooth:
                    revolved_band(group+'_Trim',old_y,old_r,y,r,i,n)
                if pot:
                    # Offset about this pot's centre for the non-uniform module scale.
                    uv=[(-1.+u-x,1.+v-z) for u,_,v in quad_points]
                face(el[2] if len(el)>2 else c,quad_points,uv=uv)
        old_y,old_r=y,r
        prev=row
    for i in range(n):
        cap=[prev[i-1],prev[i],(x,y,z)]
        face('211e1b' if rings[-1][0]<rings[-2][0] else c,cap,uv=[(-1.+u-x,1.+v-z) for u,_,v in cap] if pot else None)
def quad(c,x,y,z,w,h,mode,v=0.,scale=1.):
    face(c,[(x-w/2,y-h/2,z),(x+w/2,y-h/2,z),(x+w/2,y+h/2,z),(x-w/2,y+h/2,z)],'Detail',[(mode+.001,v),(mode+.999,v),(mode+.999,v+scale),(mode+.001,v+scale)])
def strut(c,x1,y1,x2,y2,z,w,t):
    box(c,(x1+x2)/2,(y1+y2)/2,z,math.hypot(x2-x1,y2-y1)+.012,w,t,rz=atan2(y2-y1,x2-x1))
iron='252824'; stone='b9ab95';gold='b59458'
def stack(x,y,z):
    box('c1ab98',x,y+.66,z,1.19,1.56,.74,'Stock')
    for i in [1.18,1.34]:box('938174',x,y+i,z,1.27,.088,.84,'Stock')
    box('7b7060',x,y+1.47,z,1.34,.12,.92)
    for a in [-1,1]:
        box('464442',x,y+.68,z+a*.387,1.36,.159,.062)
        box('75695c',x,y+.755,z+a*.415,1.38,.037,.084)
        box('56483b',x,y+1.403,z+a*.405,1.33,.032,.09)
    for j in [-1,0,1]:
        u=y+1.525;v=u+.46+rng.uniform(-.05,.08)
        turn('704032',x+j*.376,z,[(u,.16),(u+.077,.154),(u+.105,.119),(v,.11),(v+.034,.136,'502e21'),(v+.09,.131,'402d23'),(v+.09,.086,'271e1c'),(u+.18,.073,'161515')],24,pot=True)
def lamp(x,y,z):
    turn(iron,x,z,[(y-.21,.05),(y-.17,.115),(y+.095,.148,'ffca73'),(y+.14,.177),(y+.247,.05)],8)
    quad('ffdb8e',x,y-.021,z+.145, .16,.218,3)
def hanging(x,y,z,seed):
    gen=random.Random(seed+543)
    box(iron,x,y+.64,z*.5,.058,.075,z+.105)
    turn(iron,x,z,[(y-.22,.114),(y-.18,.185),(y+.018,.275),(y+.07,.284),(y+.068,.235)],10)
    for sign in [-1,1]:
        strut(iron,x,y+.64,x+sign*.23,y+.018,z,.014,.022)
    for j in range(118):
        t=gen.random()*pi*2
        r=.36*math.sqrt(gen.random())
        u=x+r*cos(t);v=z+r*sin(t)
        h=y+gen.uniform(.075,.29)-1.75*r*r-(gen.uniform(.0,.34) if r>.304 else 0.)
        col=gen.choice(['475026','29371c','58642a','7a792b','363f20','2b4226'])
        if j%5==0:col=gen.choice(['e4cf99','aa3934','c16047','e0a64e'])
        a=gen.uniform(.038,.081)
        face(col,[(u-a,h,v),(u,h+a*.9,v-a*.46),(u+a,h+.018,v+.02),(u,h-a*.87,v+a*.43)])
def capital(x,y):
    for offset,r,t,c in [(-.18,.175,.05,'9b8d72'),(-.13,.221,.065,'c0b9a1'),(-.076,.198,.047,'756a58'),(.0,.272,.109,'ddd0b1'),(.086,.30,.055,'ad9979')]:
        turn(c,x,.52,[(y+offset,r*.9),(y+offset+t,r)],14)
    for j in range(10):
        a=j*pi/5
        u=x+.186*cos(a);z=.52+.186*sin(a)
        face('d9c8a5',[(u-.041,y-.147,z),(u+.039,y-.147,z),(x+.249*cos(a),y+.067,.52+.249*sin(a))])
def wall_shell(wall,h):
    # Front brick skin has true openings, backed by a continuous party wall.
    box(wall,0,(h+3.2)/2,-5.137,10.37,h-3.2,9.726,'Stock')
    def strip(lo,hi,a,b):
        if b<=a:return
        face(wall,[(lo,a,0),(hi,a,0),(hi,b,0),(lo,b,0)],'Stock',
             [((u+5.185)/2.93,(v-3.2)/2.56) for u,v in [(lo,a),(hi,a),(hi,b),(lo,b)]])
    last=3.2
    for level in range(3 if h>14 else 2):
        y=5.57+level*3.19
        strip(-5.185,5.185,last,y-1.061)
        prev=-5.185
        for k in range(4):
            x=(k-1.5)*2.57
            strip(prev,x-.761,y-1.061,y+1.061)
            prev=x+.761
        strip(prev,5.185,y-1.061,y+1.061)
        last=y+1.061
    strip(-5.185,5.185,last,h)
    for s in [-1,1]:
        box(wall,s*5.149,(h+3.2)/2,-.139,.072,h-3.2,.276,'Stock')
def sash(x,y,i):
    global finish
    # Recess, box frame, two sliding timber sashes and fine glazing beads.
    box('1b1816',x,y,-.241,1.53,2.15,.048)
    quad('38424a',x,y,-.146,1.312,1.952,1)
    finish=20
    for a in [-1,1]:
        box('5c5144',x+a*.725,y,-.105,.093,2.135,.235)
        box('a1967e',x+a*.694,y,-.056,.087,2.134,.207)
        box('c2b69e',x+a*.65,y,-.059,.034,2.02,.111)
        box('6c6154',x+a*.666,y,-.001,.015,2.005,.029)
        box('b9af97',x,y+a*1.012,-.079,1.389,.084,.164)
        box('a69984',x,y+a*.968,-.05,1.27,.024,.073)
        for b in [-1,1]:
            z=-.093+.018*b
            box('b2a58f',x+a*.215,y+.49*b,z,.033,.965,.064)
            box('d5c6aa',x+a*.215-.006,y+.49*b,z+.034,.014,.965,.008)
        box('b6a990',x,y+a*.496,-.085+.018*a,1.29,.031,.064)
    box('67584d',x,y-.034,-.057,1.338,.047,.132)
    box('c1b39a',x,y+.015,-.039,1.34,.067,.138)
    box('dbcdb1',x,y+.05,-.012,1.33,.017,.104)
    finish=0
    box('886a39',x,y+.03,.048,.106,.043,.047)
    finish=40
    for a in [-1,1]:
        box('978977',x+a*.77,y,.005,.067,2.169,.179)
        box('bfb19a',x+a*.749,y,.097,.048,2.125,.046)
        box('847765',x+a*.794,y,.077,.018,2.132,.039)
    # Splayed sill, drip groove, weathered lower course.
    for v,d,w,t,c in [(-1.237,.053,1.619,.087,'8a7c68'),(-1.179,.135,1.727,.051,'675d50'),(-1.128,.172,1.781,.102,'a29783'),(-1.067,.177,1.817,.027,'b8aa90')]:
        box(c,x,y+v,(d-.18)*.5,w,t,d+.18)
    box('bcad94',x,y-1.045,.011,1.813,.04,.352,rx=.068)
    box('655a4d',x,y+1.074,.012,1.658,.035,.218)
    if i%2:
        finish=60
        for j in range(-6,7):
            box(['986853','8b5845','a26b55'][(j+int(y))%3],x+j*.133,y+1.224-.0037*j*j,.026,.126,.248,.129,rz=-j*.057)
        finish=40
        box('bdaf95',x,y+1.237,.069,.149,.323,.178)
        box('cfc1aa',x,y+1.401,.087,.184,.035,.207)
    else:
        for v,d,w,t,c in [(1.153,.065,1.691,.127,'a09481'),(1.222,.104,1.743,.03,'756b5b'),(1.258,.13,1.789,.043,'ab9e86'),(1.294,.156,1.856,.033,'c1b296'),(1.331,.143,1.845,.038,'928572')]:
            box(c,x,y+v,d-.057,w,t,.12+d)
        for j in [-1,1]:
            box('877763',x+j*.735,y+1.064,.074,.132,.173,.197)
            box('bdaf96',x+j*.735,y+1.116,.122,.164,.069,.16)
    finish=0
def display(x,i,j,z=.25,base=.59):
    # Recessed shop, wall shelving, a staggered foreground and dropped stock.
    r=random.Random(i*101+j*277+22)
    wood=['68432b','775239','64483a','69402b','72543a','574237'][i]
    colours=['825039','785847','b69565','766a51','77362d','415751','566348','c1b597','424951']
    box('312923',x,1.74,z-1.99,1.985,3.37,.06)
    box('705942',x,base-.06,z-.917,1.99,.105,2.01)
    box('393230',x+.979,1.8,z-.96,.04,3.19,2.01)
    box('393230',x-.979,1.8,z-.96,.04,3.19,2.01)
    box('302927',x,3.16,z-.96,1.99,.071,2.01)
    broken=(i+j)%3==0
    for tier in range(4):
        y=base+.08+tier*.458
        if broken and tier==1: continue
        box(wood,x,y,z-1.56,1.78,.068,.47)
        box('a38454',x,y+.022,z-1.32,1.78,.022,.021)
        for k in range(8):
            if r.random()<(.52 if broken else .23): continue
            w=r.uniform(.121,.195); h=r.uniform(.148,.384)
            u=x+(k-3.5)*.214
            box(r.choice(colours),u,y+.04+h*.5,z-1.505,w,h,.252)
            box('aa9775',u,y+.053+h*.58,z-1.374,w*.69,.062,.014)
    for a in (-1,1):box(wood,x+a*.899,base+1.,z-1.526,.072,2.,.44)
    bx=x+(.36 if j%2==0 else -.36)
    if broken:
        for k in range(3):
            box(wood,x,base+.37+k*.129,z-.66,1.66,.065,.19,rz=.36 if k!=2 else -.48)
        for k in range(9):
            u=x+r.uniform(-.76,.76)
            box(r.choice(colours),u,base+.136,z-r.uniform(.16,.87),.136,.24,.195,rz=r.uniform(-1.5,1.5))
    else:
        box(wood,bx,base+.218,z-.637,.867,.443,.63)
        for t in range(3):box('986b44',bx,base+.115+t*.145,z-.312,.81,.114,.021)
        box('b19870',bx,base+.464,z-.636,.903,.05,.663)
        for k in range(4):
            u=bx+(k-1.5)*.193
            h=r.uniform(.24,.41)+base+.5
            turn(r.choice(['53452e','354333','72533d','836335']),u,z-.54,[(base+.49,.077),(h-.094,.077),(h-.036,.034),(h,.036)],6)
            box('c4b391',u,base+.622,z-.468,.095,.104,.012)
        for t in range(4):
            box(r.choice(colours),2*x-bx,base+.088+t*.149,z-.437,.43-t*.041,.134,.371,rz=.024*t)
    # Pendant with a rolled lip and dark brass collar.
    u=x+(.31 if j%2 else -.22)
    turn('302a24',u,z-.642,[(2.394,.014),(3.12,.014)],6)
    turn('8d7754',u,z-.642,[(2.21,.229),(2.24,.23),(2.38,.089),(2.448,.047)],10)
    quad('f7cc91',u,2.186,z-.60,.258,.086,3)
def pane(x,y,z,w,h):
    face('ffffff',[(x-w/2,y-h/2,z),(x+w/2,y-h/2,z),(x+w/2,y+h/2,z),(x-w/2,y+h/2,z)],'Glaze',[(0,0),(1,0),(1,1),(0,1)])
def spill(x,i):
    r=random.Random(27+i)
    z=1.17
    # Tipped slatted delivery crate. Papers lead away from the doorway.
    for s in [-1,1]:box('7b5432',x+.308*s,.281,z,.046,.36,.592)
    for a in range(4):
        box('99724a',x,.128+a*.101,z-.271,.62,.079,.025)
        box('92683f',x,.455,z-.214+.14*a,.63,.035,.12)
    for a in range(11):
        u=x+r.uniform(-.67,.67);v=r.uniform(1.54,2.25)
        if a%3==0:
            turn(r.choice(['964421','bc7f2a','6f7437']),u,v,[(.1,.047),(.17,.077),(.226,.039)],6)
        else:
            ang=r.uniform(0,6)
            face(r.choice(['cdbfa8','92816a','e0d6c2']),[(u+l*cos(ang)-q*sin(ang),.117+r.random()*.024,v+l*sin(ang)+q*cos(ang)) for l,q in [(-.084,-.12),(.086,-.12),(.082,.13),(-.09,.13)]])
def row(i):
    h=10.6+2.15*(i%3)
    c=['375344','42312b','762f30','29363d','4f2328','284844'][i]
    wall=['cabea4','ba8f75','c4b08f','958775','cc9a76','a9a393'][i]
    wall_shell(wall,h)
    box('b1aba3',0,h+.046,-5.,10.38,.11,10.,'Slate')
    for y,w,t,k in [(h-.25,.23,.29,'8c8170'),(h-.07,.12,.44,stone),(h+.37,.81,.29,wall),(h+.81,.1,.41,'71685a'),(h+.9,.103,.5,stone)]:
        box(k,0,y,.015,10.37,w,t,'Stock' if k==wall else 'Trim')
    for sign in (-1,1):
        box(wall,sign*5.03,h+.31,-5,.28,.81,10.,'Stock')
        box('887e6d',sign*5.03,h+.75,-5,.325,.083,10.)
        if sign==1 or i%2:stack(sign*4.51,h,-3.42)
    # Shallow double-pitch slate roof set behind parapet, lead ridge, roof lights.
    for sign in [-1,1]:
        box('c3c2c6',0,h+.594,-5.05+sign*2.34,9.82,.098,4.79,'Slate',rx=.201*sign)
        for j in range(-2,3):
            x=j*1.82
            if sign==1 and (j+i)%3==0:
                # Raised lead kerb, drainage channels, wired glass, ridge clamps.
                box('353735',x,h+.666,-2.71,1.252,.097,1.837,rx=.201)
                box('66635e',x,h+.703,-2.71,1.161,.142,1.72,rx=.201)
                for a in [-1,0,1]:
                    u=x+a*.364
                    for b in [-1,1]:
                        v=b*.395
                        box('53605f',u,h+.778-v*.201,-2.71+v,.334,.049,.762,rx=.201)
                        quad_pts=[]
                        for l,t in [(-.164,.377),(.164,.377),(.164,-.377),(-.164,-.377)]:
                            quad_pts.append((u+l,h+.809-(v+t)*.204,-2.71+v+t))
                        face('818d91',quad_pts,'Detail',[(5.001,0),(5.999,0),(5.999,1),(5.001,1)])
                for a in [-1.5,-.5,.5,1.5]:
                    box('968b76',x+a*.364,h+.824,-2.71,.031,.054,1.643,rx=.201)
                for q in [-.809,0.,.809]:
                    box('635f52',x,h+.821-.204*q,-2.71+q,1.152,.056,.041,rx=.201)
        for k in range(-3,4):
            if k==0 or (k+i)%3==1:
                for a in [-1,1]:
                    box('786e60',k*1.283+a*.024,h+1.13,-5.05,.031,.038,.256,rx=.13*a)
    for k in range(-6,7):
        box('6a5f50',k*.804,h+.955,.018,.014,.01,.499)
    box('343832',0,h+.303,-.486,9.877,.069,.29)
    box('666559',0,h+.365,-.62,9.872,.097,.034)
    for k in range(-6,7):box('918975',k*.772,h+.418,-.493,.026,.027,.28)
    for a in [-1,1]:
        for k in range(11):
            box('524f45',a*5.03,h+.795,-.41-k*.91,.306,.01,.016)
    # One chalkboard, its folding legs and brass border near the shop entrance.
    if i in [0,3,4]:
        xx=1.41 if i==3 else -1.26
        for a in [-1,1]:
            box('543824',xx,.625,.96+a*.134,.548,.87,.048,rx=-a*.267)
            for t in [-1,1]:box('876744',xx+t*.266,.577,.979+a*.146,.048,1.017,.06,rx=-a*.267)
        box('1f2a28',xx,.651,1.118,.477,.758,.037,rx=-.267)
        for t in range(6):
            box('c7b89a',xx,.865-.079*t,1.082+.022*t,[.319,.253,.346,.201,.283,.18][t],.02 if t==0 else .009,.009)
    waste=random.Random(210+i)
    for k in range(4+i%3):
        u=waste.uniform(-4.74,4.74)
        z=waste.uniform(1.58,2.53)
        a=waste.uniform(0,pi)
        def sheet(c,ox,oz,w,d,el):
            face(c,[(u+q*cos(a)-r*sin(a),el,z+q*sin(a)+r*cos(a)) for q,r in [(ox-w,oz-d),(ox+w,oz-d),(ox+w,oz+d),(ox-w,oz+d)]])
        sheet('cfc4aa',0,0,.093,.137,.105)
        sheet('675e50',0,-.09,.079,.019,.108)
        sheet('94866f',-.037,.024,.03,.069,.108)
        sheet('9d927e',.038,.024,.031,.069,.108)
    for k in range(27):
        u=waste.uniform(-4.93,4.93)
        z=waste.uniform(2.27,2.84) if k%2 else waste.uniform(.345,.64)
        a=waste.uniform(0,pi)
        w=waste.uniform(.018,.048)
        face(waste.choice(['86562d','6c4b2a','a47435','b08844']),[(u+q*w*cos(a)-r*w*sin(a),.106+abs(r)*.009,z+q*w*sin(a)+r*w*cos(a)) for q,r in [(0,-1.51),(.76,0),(.06,1.16),(-.79,.22)]])
    box('736c62',0,h+1.107,-5.05,9.83,.101,.168)
    for level in range(3 if h>14 else 2):
        for j in range(4):sash((j-1.5)*2.57,5.57+level*3.19,i+level)
    box(wall,0,1.6,-5.986,10.37,3.2,8.028,'Stock')
    for side in [-1,1]:box(wall,side*5.094,1.6,-.92,.181,3.2,2.18,'Stock')
    box(c,0,3.54,.096,10.36,.67,.21)
    if i in [1,2,3,5]:spill(-1.39 if i%2 else 1.276,i)
    box('2e2925',0,.27,.204,10.35,.54,.16)
    for y,w,t,k in [(3.92,.16,.66,'a99b83'),(3.786,.1,.58,c),(3.22,.098,.55,c),(3.68,.03,.50,gold),(3.29,.019,.5,gold),(.51,.089,.54,c)]:
        box(k,0,y,.144,10.37,w,t)
    quad(c,0,3.487,.281,9.53,.41,4,1-(i+1)/8,.125)
    for j in range(5):
        x=(j-2)*1.996
        if j==2:
            box('27241f',x,1.6,-1.752,1.95,3.2,.123)
            box('6d604d',x,.107,-.718,1.89,.062,2.13)
            box(c,x,1.54,.327,.078,2.8,.128)
            for side in [-1,1]:box(c,x+side*.817,1.631,.31,.138,2.82,.142)
            for k in [-1,1]:
                u=x+k*.426
                pane(u,1.79,.301,.721,1.74)
                box(c,u,.56,.327,.69,.57,.105)
                box(gold,x+k*.104,1.36,.393,.038,.38,.108)
                box(c,u,2.71,.31,.8,.102,.12)
            quad('bb885b',x,2.949,.326,1.57,.31,1)
        else:
            display(x,i,j)
            pane(x,1.827,.259,1.926,2.514)
            for k in [-1,1]:box(iron,x+k*.344,1.83,.288,.043,2.6,.094)
            box(c,x,2.64,.304,1.98,.101,.112)
            box(gold,x,2.589,.339,1.96,.018,.071)
            if (i+j)%2==0:lamp(x,2.31,.29)
            if i in [0,2,5]:
                for a in range(9):
                    k=c if a%2==0 or i==5 else 'b3a587'
                    u=x+(a-4)*.204
                    box(k,u,2.853,.81,.205,.042,1.16,rx=.326)
                    box(k,u,2.579,1.35,.206,.18,.037)
    for j in range(6):
        x=(j-2.5)*1.998
        box(c,x,1.73,.27,.129,3.16,.244)
        box('97835a',x,2.953,.31,.235,.115,.26)
        box('71604a',x,.35,.31,.246,.70,.29)
        if j in [1,4]:lamp(x,2.46,.474)
    turn(iron,4.79,.247,[(.12,.082),(3.9,.077),(h,.061),(h+.18,.141)],8)
    for y in [1.,4.3,7.2,10.]:box('4b4437',4.79,y,.158,.19,.079,.336)
    # Deep plinth panels and raised moulding under the shop cornice.
    for k in range(5):
        u=(k-2)*1.996
        if k!=2:
            box('1e1d1c',u,.307,.301,1.872,.32,.083)
            box(c,u,.319,.352,1.776,.23,.037)
            box('695c43',u,.563,.327,1.897,.042,.163)
        box('b1a18e',u,4.075,.116,1.982,.102,.423)
        for a in (-1,1):
            box('5e5343',u+a*.95,3.793,.34,.116,.269,.219)
    for sign in (-1,1):
        x=sign*4.958
        for y,t,w in [(.32,.51,.33),(1.89,2.65,.204),(3.121,.112,.293),(3.24,.121,.367),(3.749,.145,.35),(3.9,.143,.42)]:
            box('c6b599' if i in [1,3,5] else c,x,y,.289,w,t,w)
        box('4a4034',sign*.815,1.72,.337,.082,2.944,.132)
        box('8a7550',sign*.095,1.34,.389,.114,.505,.04)
        for y in [1.17,1.51]:box(gold,sign*.095,y,.421,.081,.062,.128)
        box('291f19',sign*.426,.539,.386,.548,.456,.023)
        box(c,sign*.426,.539,.409,.48,.389,.032)
    if i in (0,2,4,5):
        for a in [-1,1]:hanging(3.79*a,3.6,.935,67*i+a)
    if i in (0,1,3,4):
        # Iron bracket and projecting, two-sided gilded sign.
        u=-2.82 if i%2 else 2.74
        box(iron,u,4.517,.784,.062,.074,1.56)
        for z in [.731,1.352]:turn(iron,u,z,[(4.186,.015),(4.51,.016)],6)
        box('272725',u,3.819,1.042,.098,.806,.945)
        for a in [-1,1]:
            box('9e7c45',u+.054*a,3.819,1.042,.019,.751,.897)
            box(c,u+.069*a,3.819,1.042,.024,.701,.844)
            for k in range(3):
                box('c7ae70',u+.088*a,3.78+.074*k,1.042,.016,.023,.36+k*.065)
    for j in range(19):
        box('978b74',(j-9)*.546,h-.413,.109,.132,.166,.209)
    for j in range(4):
        x=(j-1.5)*2.57
        if i in (0,4):
            box('37342c',x,4.552,.243,1.604,.106,.396)
            for k in range(-5,6):box(iron,x+k*.133,4.754,.411,.021,.452,.027)
            box(iron,x,4.991,.417,1.526,.042,.048)
            box('62533d',x,5.019,.417,1.536,.017,.066)
            box('232220',x,4.896,.417,1.52,.019,.04)
            for k in [-5,0,5]:
                box('534632',x+k*.133,4.866,.417,.049,.05,.048)
def market():
    green=hall_green;brass=hall_brass
    box('746352',0,4.08,-7.1,10.31,8.15,7.98,'Stock')
    box('201e17',0,4.59,-1.027,10.25,2.25,.14)
    for a in [-1,1]:box(green,a*5.04,2.,-2.1,.19,4.,2.44)
    for k in range(5):display((k-2)*1.996,5,k,-.95,.18)
    for j in range(-3,4):
        x=j*1.395
        pane(x,1.835,-.94,1.34,3.25)
        box(green,x,2.38,-.82,.068,4.55,.105)
        if j%2==0:
            turn(iron,x,.01,[(3.39,.025),(5.41,.025)],6)
            lamp(x,3.32,.01)
            turn(green,x,.01,[(3.33,.327),(3.432,.25),(3.57,.088)],12)
    # Entrance bays and cast columns.
    for side in [-1,1]:
        for i in [3.38,4.86]:
            x=side*i
            turn(green,x,.52,[(.07,.306),(.32,.31),(.386,.242),(.51,.209),(.985,.184),(1.02,.227,brass),(1.11,.175),(4.48,.129),(4.55,.177,brass),(4.68,.17),(4.84,.282),(5.14,.31)],12)
            for y in [.54,1.14,4.41,4.71]:turn(brass,x,.52,[(y,.208),(y+.046,.21)],12)
        box('665d4e',side*4.56,2.34,-.85,.61,4.59,.7,'Stock')
    for x0,r in [(0,3.38),(-4.12,.735),(4.12,.735)]:
        for z in [.39,.693]:
            for j in range(18):
                def xy(i):
                    t=pi*i/18
                    return x0+r*cos(t),3.22+1.832*sin(t)
                a,b=xy(j);c,d=xy(j+1)
                strut(green,a,b,c,d,z,.134,.094)
                if j%2==1:
                    strut(green,a,b,a,5.21,z,.061,.069)
                    box(brass,a,b+.12,z+.062,.09,.09,.064,rz=.785)
                if z>.6:strut(brass,a,b-.08,c,d-.08,z,.023,.102)
            for j in [-1,1]:
                for k in range(12):
                    aa=k*pi/6;bb=(k+1)*pi/6
                    u=x0+j*r*.79
                    strut(green,u+.19*cos(aa),4.828+.199*sin(aa),u+.19*cos(bb),4.828+.199*sin(bb),z,.042,.054)
    for y,h,d,k in [(5.22,.18,.86,green),(5.36,.07,.927,brass),(5.776,.81,.61,green),(6.188,.09,.82,brass),(6.295,.144,.9,green),(7.996,.181,.81,green),(8.12,.085,.92,brass)]:
        box(k,0,y,.36,10.45,h,d)
    quad(green,0,5.756,.683,8.18,.651,4,.125,.125)
    for j in range(-8,9):
        x=j*.596
        quad('879383',x,7.105,.19,.573,1.56,5)
        box(green,x-.293,7.116,.42,.08,1.65,.361)
        for sign in [-1,1]:
            strut(green,x,7.277,x+.284*sign,7.782,.478,.044,.079)
            strut(green,x,7.277,x+.276*sign,6.71,.478,.045,.079)
        box(brass,x,7.277,.55,.096,.096,.041,rz=.78)
    # Rolled lead capping and segmental glazed vault.
    def vault(t):return 5.24*t,8.2+1.742*(1-t*t)
    for j in range(-8,8):
        x,y=vault(j/8);u,v=vault((j+1)/8)
        angle=atan2(v-y,u-x);run=math.hypot(v-y,u-x)
        face('5f6b66',[(x,8.01,.455),(u,8.01,.455),(u,v,.455),(x,y,.455)],'Detail',[(5.001,0),(5.999,0),(5.999,1),(5.001,1)])
        box(green,x,(y+8.02)/2,.57,.082,y-7.98,.19)
        for k in range(7):
            z=.81-1.72*k
            face('83968c',[(x,y,z),(u,v,z),(u,v,z-1.72),(x,y,z-1.72)],'Detail',[(5.001,0),(5.999,0),(5.999,1),(5.001,1)])
            box(green,(x+u)/2,(y+v)/2+.029,z,run+.015,.083,.079,rz=angle)
        box(green,x,y+.039,-5.194,.079,.092,12.14)
        box(brass,(x+u)/2,(y+v)/2+.092,.788,run,.039,.11,rz=angle)
    box(green,5.24,8.22,-5.194,.14,.19,12.14)
    # Timber crates, tilted display and mixed produce. Visuals stay in side bays.
    for side in [-1,1]:
        for i in range(2):
            for j in range(2):
                x=side*(3.52+i*.652)
                z=.855-j*.77
                y=.64+j*.36+rng.uniform(-.12,.08)
                box('4b3522',x,y/2,z,.67,y,.77)
                for k in range(4):
                    box('936538' if i%2 else '5c6247',x,.22+y*k/4,z+.385,.65,.125,.043)
                for dx in [-.307,.307]:
                    box('846140',x+dx,y*.5+.115,z+.39,.046,y+.04,.06)
                    box('87603b',x+dx,y+.071,z,.044,.18,.769)
                for k in range(20):
                    u=x+(.125*(k%5-2))+rng.uniform(-.021,.021)
                    v=z+(.157*(k//5-1.5))+rng.uniform(-.033,.033)
                    h=y+.083+rng.uniform(-.02,.05)
                    col=rng.choice([['764434','a44824','ad4b24'],['a5a139','768338','52632d'],['bb721d','dc9526','dcaa59']][(i+j)%3])
                    turn(col,u,v,[(h-.062,.027),(h,.081),(h+.057,.042)],5)
    # Monitored vault, raised ridge glazing and a bronze-capped ventilator.
    for sign in [-1,1]:
        capital(sign*3.38,4.673)
        capital(sign*4.86,4.673)
        u=sign*1.13
        box(green,u,9.952,-5.183,.17,.168,12.31)
        box(brass,u,10.035,-5.183,.186,.043,12.32)
        for j in range(7):
            z=.837-1.72*j
            face('69777a',[(u,9.946,z),(u,9.946,z-1.72),(u,10.542,z-1.72),(u,10.542,z)],'Detail',[(5.001,0),(5.999,0),(5.999,1),(5.001,1)])
            face('91a09c',[(u,10.54,z),(u,10.54,z-1.72),(0,10.96,z-1.72),(0,10.96,z)],'Detail',[(5.001,0),(5.999,0),(5.999,1),(5.001,1)])
            for k in [0,1]:
                z0=z-k*.86
                box(green,u,10.271,z0,.082,.61,.071)
                strut(green,u,10.55,0,10.977,z0,.073,.068)
        box(green,u,10.531,-5.184,.136,.101,12.29)
        face('4d625e',[(0,10.927,.81),(u,10.54,.81),(u,9.956,.81),(0,9.956,.81)])
        for j in range(5):
            x=sign*j*.223
            box(green,x,10.312-.038*j,.858,.041,.973-.076*j,.065)
        # Vertical rainwater pipes and flanged collars.
        turn(green,sign*5.021,.971,[(.14,.096),(7.93,.095),(8.08,.193),(8.2,.21)],10)
        for h in [.45,2.69,4.52,6.34,7.89]:
            turn(brass,sign*5.021,.971,[(h,.127),(h+.07,.124)],10)
    box(green,0,10.974,-5.18,.138,.127,12.29)
    for j in range(-15,16):
        x=j*.328
        box(green,x,5.032,.832,.059,.288,.083)
        box(brass,x,4.91,.839,.073,.078,.089,rz=pi*.25)
    # Foreground tables standing behind the gate. Several overturned baskets at the sides.
    for sign in [-1,1]:
        for j in range(3):
            x=sign*(1.33+j*.613)
            z=-.721+rng.random()*.19
            y=.56+.037*j
            box('423120',x,y*.5,z,.598,y,.54)
            for k in range(3):box('875933',x,y-.4+k*.195,z+.285,.56,.151,.028)
            for k in [-1,1]:box('715036',x+k*.277,y*.5,z+.285,.04,y+.13,.061)
            for k in range(16):
                u=x+(k%4-1.5)*.131;v=z+(k//4-1.5)*.119
                h=y+.058+rng.random()*.061
                turn(rng.choice(['a34626','c9832f','787734','b15f28']),u,v,[(h-.052,.033),(h,.074),(h+.052,.039)],5)
        for j in range(25):
            x=sign*rng.uniform(2.96,4.914)
            z=1.48+min(.84,abs(rng.gauss(0.,.48)))
            turn(rng.choice(['a34626','c9832f','787734','b15f28']),x,z,[(.09,.039),(.154,.076),(.208,.039)],6)
def annex():
    box('977961',0,4,-6,24,8.,12,'Stock')
    box('887e76',0,8.06,-6,23.97,.135,12.,'Slate')
    for side in [-1,1]:
        box('8a7d67',side*11.89,8.33,-6,.226,.61,12.)
        box(stone,side*11.89,8.685,-6,.32,.071,12.)
        stack(side*10.,8.,-5.4)
        for j in range(7):
            x=j*1.55*side
            if x==0 and side==-1:continue
            box('4e504f',x,8.25,-6.,1.46,.26,6.4)
            for k in range(4):box('686c69',x,8.417,-3.74-1.5*k,1.33,.13,1.41)
        for k in range(5):
            for y in [2.5,5.45]:
                box('353537',12.02*side,y,-1.25-2.35*k,.086,1.84,1.16)
                box('aa937a',12.04*side,y-1.,-1.25-2.35*k,.19,.114,1.44)
                box('8d8576',12.075*side,y,-1.25-2.35*k,.083,.074,1.17)
for i in range(6):
    rng=random.Random(771+i)
    group='Row'+str(i)
    row(i)
group='Hall'
market()
group='Annex'
annex()
for name,faces in data.items():
    vs=[];fs=[];uv=[];cc=[]
    for points,coords,rgb in faces:
        fs.append(tuple(range(len(vs),len(vs)+len(points))))
        vs.extend(points)
        uv.extend(coords)
        cc.extend([(*rgb,1.)]*len(points))
    me=bpy.data.meshes.new(name)
    me.from_pydata(vs,[],fs)
    me.update()
    assert not me.validate(verbose=True),name
    me.uv_layers.new().data.foreach_set('uv',[f for u in uv for f in u])
    me.color_attributes.new('Shade','FLOAT_COLOR','CORNER').data.foreach_set('color',[f for c in cc for f in c])
    finish_pots(me,name)
    ob=bpy.data.objects.new(name,me)
    bpy.context.scene.collection.objects.link(ob)
    ob.location.x=13*(['Row'+str(i) for i in range(6)]+['Hall','Annex']).index(name.split('_')[0])
    m=bpy.data.materials.new(name)
    m.use_nodes=True
    node=m.node_tree.nodes.new('ShaderNodeVertexColor')
    node.layer_name='Shade'
    m.node_tree.links.new(node.outputs['Color'],m.node_tree.nodes.get('Principled BSDF').inputs['Base Color'])
    me.materials.append(m)
    print(name,sum(len(p.vertices)-2 for p in me.polygons))
bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(filepath=str(root/'Borough_Rows.blend'))
bpy.ops.export_scene.gltf(filepath=str(asset/'Borough_Rows.glb'),export_format='GLB',
    export_materials='NONE',export_vertex_color='ACTIVE',export_active_vertex_color_when_no_material=True,
    export_yup=True,export_normals=True,export_texcoords=True,export_animations=False,export_cameras=False,export_lights=False)
