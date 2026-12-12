"""Make a high-resolution street kit and rebuild its runtime cages, then ray-bake the exploded kit.
Run in Blender background mode with --factory-startup --python-exit-code 1 -P fleet.py -- OUTPUT_DIR
Metres. Blender +Y points to the front of the car, +Z is up. glTF export converts axes.
"""
import bpy, bmesh, math, sys, json
from math import sin,cos,pi,sqrt
from pathlib import Path
from mathutils import Vector
out=Path(sys.argv[sys.argv.index("--")+1]).resolve()
out.mkdir(exist_ok=True,parents=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
scene=bpy.context.scene
scene.render.engine='CYCLES'
scene.render.bake.use_selected_to_active=True
scene.render.bake.cage_extrusion=.085
scene.render.bake.max_ray_distance=.19
scene.render.bake.margin=6
scene.render.bake.normal_space='TANGENT'
scene.cycles.samples=1
# RGB, micro-occlusion, roughness, metalness. Neutral coach paint is tinted by livery at runtime.
palette={
 'enamel':('dddddb',.99,.28,.46),'window':('263d4d',.89,.15,.13),
 'seal':('1c2023',.71,.47,.04),'tyre':('292a2c',.83,.79,.0),
 'steel':('838482',.87,.43,.83),'chrome':('c5c6c2',.96,.22,.91),
 'black':('292c2b',.91,.41,.11),'lamp':('d8dfdf',.99,.16,.065),
 'brake':('a4160d',.98,.23,.1),'amber':('de851a',.97,.29,.1),
 'plate':('e6ba40',.94,.47,.12),'trim':('585954',.9,.58,.11),
 'red':('962628',.98,.47,.08),'concrete':('9e9484',.93,.88,0),
 'white':('efe6cd',.99,.51,0),'blue':('194575',.93,.36,.12),
 'green':('1d5647',.98,.46,.15),'canvas':('79745e',.92,.86,0)}
mats=[]
for key,(rgb,ao,rough,metal) in palette.items():
    m=bpy.data.materials.new(key)
    m.use_nodes=True
    n=m.node_tree.nodes
    shade=n.new('ShaderNodeEmission')
    shade.name='transfer'
    shade.location=(10,350)
    m.node_tree.links.new(shade.outputs[0],n['Material Output'].inputs[0])
    rgb=tuple((int(rgb[j:j+2],16)/255)**2.2 for j in [0,2,4])+(1,)
    m.diffuse_color=rgb
    p=n['Principled BSDF']
    p.inputs['Base Color'].default_value=rgb
    p.inputs['Metallic'].default_value=metal
    p.inputs['Roughness'].default_value=rough
    mats.append(m)
# Separate bake locations prevent rays from striking neighbouring mirrors or tyres.
class Mesh:
    def __init__(self,fine):
        self.fine=fine
        self.v=[]; self.faces=[]; self.index=[]; self.tag=[]
        self.slot=0
        self.mesh_id=0
    def section(self,num):
        self.slot=num
    def face(self,indices,paint):
        self.faces.append(indices);self.index.append(list(palette).index(paint))
    def loft(self,rings,paint):
        start=len(self.v)
        count=len(rings[0])
        for ring in rings:
            self.v.extend([(x+14*self.slot,y+16*self.mesh_id,z) for x,y,z in ring])
            self.tag.extend([self.mesh_id*100+self.slot]*count)
        self.face(list(range(start,start+count))[::-1],paint)
        for j in range(len(rings)-1):
            for i in range(count):
                a=start+j*count+i
                b=start+j*count+(i+1)%count
                self.face([a,b,b+count,a+count],paint)
        last=start+(len(rings)-1)*count
        self.face(list(range(last,last+count)),paint)
    def box(self,p,dim,paint,angle=0,axis=2):
        x,y,z=p; a,b,c=[i*.5 for i in dim]
        def transform(i,j,k):
            v=[i,j,k];f=(axis+1)%3;g=(axis+2)%3
            v[f],v[g]=v[f]*cos(angle)-v[g]*sin(angle),v[f]*sin(angle)+v[g]*cos(angle)
            return x+v[0],y+v[1],z+v[2]
        self.loft([[transform(i,j,k) for i,j in [(-a,-b),(a,-b),(a,b),(-a,b)]] for k in [-c,c]],paint)
    def disc(self,p,radius,depth,paint,axis=0,n=16):
        N=48 if self.fine else n
        def q(t,h):
            v=[0.,0.,0.];v[axis]=h;v[(axis+1)%3]=radius*cos(t);v[(axis+2)%3]=radius*sin(t)
            return tuple(p[i]+v[i] for i in range(3))
        self.loft([[q(i*2*pi/N,h) for i in range(N)] for h in [-depth*.5,depth*.5]],paint)
    def long_panel(self,profile,paint,rounding=.05):
        # Cross sections at body stations, with a separate shoulder loop and a crowned top.
        rings=[]
        for y,w,z,h in profile:
            d=min(rounding,w*.25,(h-z)*.24)
            if self.fine:
                rim=[(-w+d,z),(w-d,z),(w-.2*d,z+.2*d),(w,z+d),(w,h-d),(w-.16*d,h-.38*d),(w-.48*d,h-.1*d),(w-d,h),(.63*w,h+d*.094),(0,h+d*.14),(-.63*w,h+d*.094),(-w+d,h),(-w+.48*d,h-.1*d),(-w+.16*d,h-.38*d),(-w,h-d),(-w,z+d),(-w+.2*d,z+.2*d)]
            else:
                rim=[(-w+d,z),(w-d,z),(w,z+d),(w,h-d),(w-d,h),(0,h+d*.14),(-w+d,h),(-w,h-d),(-w,z+d)]
            rings.append([(x,y,k) for x,k in rim])
        self.loft(rings,paint)
    def wheel(self,r,w,ty):
        self.section(ty)
        self.disc((0,0,0),r,w,'tyre',n=20)
        for s in [-1,1]:
            self.disc((s*w*.5,0,0),r*.648,.032,'steel')
            if self.fine:
                self.disc((s*(w*.5+.016),0,0),r*.549,.008,'seal')
                for i in range(12):
                    t=i*pi/6
                    self.box((s*(w*.5+.023),r*.36*cos(t),r*.36*sin(t)),(.015,r*.452,r*.079),'chrome',t,0)
                self.disc((s*(w*.5+.025),0,0),r*.212,.028,'steel')
                for i in range(6):
                    t=i*pi/3
                    self.disc((s*(w*.5+.042),r*.139*cos(t),r*.139*sin(t)),.012,.014,'chrome')
                for i in range(45):
                    t=2*pi*i/45
                    self.box((s*w*.23,r*cos(t),r*sin(t)),(w*.47,.009,.024),'black',t,0)
    def car(self,kind):
        van=kind=='van'
        taxi=kind=='cab'
        w=.987 if van else .938
        l=2.77 if van else 2.285
        h=2.53 if van else (1.81 if taxi else 1.54)
        rear=-2.56 if van else (-1.76 if taxi else -1.56)
        front=1.14 if van else (.62 if taxi else .70)
        rake=.67 if van else (.39 if taxi else .69)
        topw=w*(.95 if van else .85)
        # Coach shell. The high sculpt adds belt lines, handles, seams, cowl, grilles and lenses.
        self.section(0)
        prof=[(-l,w*.885,.363,.902),(-l+.16,w*.966,.29,.992),(-l+.46,w,.23,.996),(0,w,.215,.992),(l-.51,w,.24,.963),(l-.16,.969*w,.28,.884),(l,.813*w,.38,.825)]
        self.long_panel(prof,'enamel',.107)
        self.box((0,0,.26),(w*1.84,2*l-.49,.178),'seal')
        self.box((0,l-.007,.611),(.85,.077,.26),'black')
        for s in [-1,1]:
            self.box((0,s*(l-.018),.369),(w*1.76,.117,.124),'black')
            self.box((0,s*(l+.049),.537),(.497,.048,.119),'plate' if s<0 else 'white')
            for j in [-1,1]:
                self.box((j*w*.658,s*(l-.018),.741),(.374,.127,.147 if s>0 else .197),'lamp' if s>0 else 'brake',-s*j*.176)
                if self.fine:
                    for k in range(4):
                        self.box((j*w*.658+(k-1.5)*.073,s*(l+.045),.746),(.021,.018,.102),'chrome')
            self.box((s*(w+.054),front+rake-.19,1.023),(.184,.173,.116),'black')
            if self.fine:
                self.box((s*(w+.002),0,.481),(.017,l*1.67,.052),'trim')
                self.box((s*(w+.005),0,.907),(.017,l*1.55,.023),'chrome')
                for y in [-.95,.16,1.07]:
                    self.box((s*(w+.004),y,.701),(.014,.018,.481),'seal')
                for y in [-.805,.32]:
                    self.box((s*(w+.021),y,.826),(.041,.211,.049),'chrome')
                self.box((s*w*.726,1.31,.989),(.016,1.07,.014),'seal')
                self.box((s*w*.647,1.35,.997),(.041,.91,.012),'chrome')
                for j in range(7):
                    self.box((0,s*(l+.035),.598+j*.026),(.78,.012,.009),'steel')
        self.section(1)
        back_slope=.088 if van else (.247 if taxi else .39)
        # Window band is rebuilt independently from the body to give the glass its own normals.
        rings=[]
        for z,hw,a,b in [(.958,w*.951,rear-back_slope,front+rake),(h-.115,topw,rear,front),(h-.037,topw*.991,rear+.03,front-.044)]:
            d=.089
            rim=[(-hw+d,a),(hw-d,a),(hw,a+d),(hw,b-d),(hw-d,b),(-hw+d,b),(-hw,b-d),(-hw,a+d)]
            rings.append([(x,y,z) for x,y in rim])
        self.loft(rings,'window')
        if van:
            self.box((0,(rear+.23)*.5,1.691),(2*topw+.02,.23-rear,1.465),'enamel')
        for s in [-1,1]:
            for y in [rear+.128,(front+rear)*.5,front-.083]:
                self.box((s*(topw+w*.951)*.5,y,(.96+h-.048)*.5),(.06,.106,h-.96),'black',-s*math.atan((w*.951-topw)/(h-.96)),1)
            for sign,y,dy in [(1,front,rake),(-1,rear,back_slope)]:
                height=h-1.026
                self.box((s*(topw-.061),y+dy*.49*sign,.961+height*.5),(.073,.083,sqrt(height**2+dy**2)),'enamel',math.atan2(dy*sign,height),0)
            if self.fine:
                self.box((s*(topw+.004),.04,.997),(.032,1.64,.036),'steel')
                self.box((s*.321,front+rake-.03,1.016),(.665,.038,.024),'black',s*.135)
        self.section(2)
        self.long_panel([(rear-.061,topw*.97,h-.147,h-.027),(rear+.035,topw+.004,h-.152,h-.003),(front-.053,topw,h-.153,h-.003),(front+.043,topw*.96,h-.132,h-.027)],'enamel',.056)
        if self.fine:
            for s in [-1,1]:
                self.box((s*topw*.89,(rear+front)*.5,h+.005),(.031,front-rear-.074,.011),'seal')
            if van:
                for i in range(9):
                    self.box(((i-4)*.156,(rear+front)*.5,h+.009),(.058,front-rear-.56,.019),'enamel')
            else:
                self.box((0,rear+.101,h+.015),(.094,.136,.039),'black')
        self.wheel(.366 if van else .342,.231,3)
    def bus(self):
        self.section(0)
        self.long_panel([(-5.3,1.12,.38,4.05),(-5.24,1.218,.309,4.153),(-5.13,1.265,.25,4.19),(4.99,1.265,.25,4.19),(5.2,1.198,.313,4.12),(5.3,1.129,.349,4.05)],'enamel',.105)
        self.box((0,0,.31),(2.16,9.95,.27),'black')
        for s in [-1,1]:
            self.box((0,5.289*s,.461),(2.32,.143,.166),'black')
            self.box((0,s*5.341,.65),(.59,.036,.125),'plate' if s<0 else 'white')
            for j in [-1,1]:
                self.box((j*.881,s*5.298,.821),(.432,.084,.212),'lamp' if s>0 else 'brake')
                self.box((j*1.307,s*4.915,2.44),(.152,.192,.352),'seal')
            if self.fine:
                for i in range(10):
                    self.box((s*1.269,i-4.5,2.391),(.018,.018,3.325),'seal')
                for i in range(16):
                    self.box((0,s*5.304,.75+.015*i),(1.12,.02,.007),'steel')
                for i in range(7):
                    self.box((s*.899,5.299,.776+i*.026),(.121,.014,.011),'chrome')
        self.wheel(.48,.322,3)
    def bag(self):
        self.section(0)
        self.long_panel([(-.151,.199,.062,.652),(-.125,.227,.04,.682),(.125,.227,.04,.682),(.151,.199,.062,.652)],'enamel',.063)
        for x in [-.153,.153]:
            self.disc((x,-.121,.049),.05,.059,'black',n=10)
            self.box((x*.74,-.129,.814),(.021,.021,.331),'steel')
        self.box((0,-.129,.969),(.26,.044,.036),'seal')
        if self.fine:
            for side in [-1,1]:
                for x in range(-3,4):
                    self.box((x*.054,.154*side,.346),(.024,.02,.499),'enamel')
                self.box((.224*side,0,.351),(.016,.023,.501),'seal')
                self.box((0,0,.048 if side<0 else .672),(.401,.029,.024),'seal')
                self.box((.228*side,.034,.528),(.019,.062,.072),'steel')
            self.box((0,.164,.566),(.124,.017,.058),'chrome')
    def barrier(self):
        self.section(0)
        self.long_panel([(-.381,1.33,.021,.128),(-.264,1.348,.012,.393),(-.204,1.348,.012,1.061),(.204,1.348,.012,1.061),(.264,1.348,.012,.393),(.381,1.33,.021,.128)],'concrete',.038)
        for side in [-1,1]:
            self.box((0,side*.24,.8),(2.559,.035,.392),'white')
            for j in range(6):
                self.box(((j-2.5)*.418,side*.266,.807),(.21,.013,.382),'red',-.43,1)
            if self.fine:
                for j in range(12):
                    self.disc(((j-5.5)*.217,side*.27,.905),.019,.015,'steel',1)
                for x in [-.751,.751]:
                    self.box((x,side*.387,.094),(.28,.018,.132),'seal')
                    self.box((x,0,1.067),(.224,.208,.019),'steel')
                    self.disc((x,0,1.084),.055,.026,'seal',2)
    def bin(self):
        self.section(0)
        self.long_panel([(-.389,.315,.159,1.021),(-.29,.351,.118,1.047),(.315,.351,.118,1.047),(.391,.315,.147,1.026)],'green',.067)
        self.box((0,0,1.059),(.758,.824,.091),'black')
        for x in [-.33,.33]:
            self.disc((x,-.321,.121),.12,.078,'tyre',0,12)
            if self.fine:
                self.box((x*.736,.0,1.113),(.048,.653,.035),'trim')
                for i in range(8):
                    self.box((x*1.082,.066*i-.22,.55),(.034,.024,.74),'green')
        if self.fine:
            self.box((0,.394,.742),(.34,.022,.194),'white')
            self.box((0,-.412,1.004),(.55,.082,.044),'steel')
    def cabin(self):
        self.section(0)
        self.box((0,0,.085),(1.12,1.12,.17),'seal')
        self.box((0,0,1.307),(.973,.973,2.33),'window')
        for s in [-1,1]:
            for x in [-.497,.497]:
                self.box((x,.498*s,1.331),(.096,.096,2.46),'red')
            for i in range(3):
                self.box((s*.499,(i-1)*.319,1.206),(.057,.041,2.137),'red')
                self.box(((i-1)*.319,s*.499,1.206),(.041,.057,2.137),'red')
            for j in range(8):
                self.box((s*.499,0,.215+.287*j),(.064,.977,.043),'red')
                self.box((0,s*.499,.215+.287*j),(.977,.064,.043),'red')
            if self.fine:
                for i in range(25):
                    self.box((s*.545,(i-12)*.038,2.528),(.017,.017,.119),'black')
                self.box((s*.364,.544,1.096),(.046,.068,.302),'chrome')
        self.box((0,0,2.399),(1.09,1.09,.226),'white')
        self.long_panel([(-.573,.573,2.514,2.592),(-.479,.556,2.514,2.682),(0,.518,2.514,2.757),(.479,.556,2.514,2.682),(.573,.573,2.514,2.592)],'red',.031)
        if self.fine:
            for j in range(6):
                self.box((0,0,2.501+j*.021),(1.17-.015*j,1.17-.015*j,.015),'red')
    def build(self):
        for i,k in enumerate(names):
            self.mesh_id=i
            if i<=2:self.car(k)
            else:getattr(self,k)()
        m=bpy.data.meshes.new("Street")
        m.from_pydata(self.v,[],self.faces)
        for mat in mats:m.materials.append(mat)
        for f,idx in zip(m.polygons,self.index): f.material_index=idx
        groups=m.attributes.new("part","INT","POINT")
        groups.data.foreach_set('value',self.tag)
        bm=bmesh.new()
        bm.from_mesh(m)
        bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
        if self.fine:
            bmesh.ops.bevel(bm,geom=list(bm.edges),offset=.009,segments=4,affect='EDGES',clamp_overlap=True)
        for f in bm.faces:f.smooth=True
        for e in bm.edges:
            if not self.fine and e.calc_face_angle(0)>.64:e.smooth=False
        bmesh.ops.triangulate(bm,faces=list(bm.faces))
        bm.to_mesh(m);bm.free()
        m.update()
        obj=bpy.data.objects.new("01_HIGH" if self.fine else "02_RETOPO",m)
        scene.collection.objects.link(obj)
        if self.fine:
            bpy.context.view_layer.objects.active=obj
            norm=obj.modifiers.new('Surface normals','WEIGHTED_NORMAL')
            norm.keep_sharp=True
            bpy.ops.object.modifier_apply(modifier=norm.name)
        return obj

names=['saloon','cab','van','bus','bag','barrier','bin','cabin']
hi=Mesh(True).build()
lo=Mesh(False).build()
print('Meshes ready',len(hi.data.polygons),len(lo.data.polygons),flush=True)
lo.data.materials.clear()
receiver=bpy.data.materials.new("Shared Atlas")
receiver.use_nodes=True
lo.data.materials.append(receiver)
lo.select_set(True)
bpy.context.view_layer.objects.active=lo
bpy.ops.object.mode_set(mode='EDIT')
bpy.ops.mesh.select_all(action='SELECT')
bpy.ops.uv.smart_project(angle_limit=.99,island_margin=.0025,margin_method='FRACTION',area_weight=.19)
bpy.ops.object.mode_set(mode='OBJECT')
hi.select_set(True)
print('UV layout done',flush=True)
nodes=receiver.node_tree.nodes
links=receiver.node_tree.links
for i,(name,kind) in enumerate([('norm','NORMAL'),('color','EMIT'),('orm','EMIT')]):
    print('Beginning: '+name,flush=True)
    for mat in mats:
        mat.node_tree.nodes['transfer'].inputs[0].default_value=tuple(mat.diffuse_color) if name=='color' else tuple(palette[mat.name][1:])+(1.,)
    t=nodes.new("ShaderNodeTexImage");t.location=(-980,460-i*345)
    img=bpy.data.images.new('fleet_'+name,2048,2048,alpha=False,is_data=name!='color')
    img.colorspace_settings.name='sRGB' if name=='color' else 'Non-Color'
    t.image=img
    nodes.active=t
    bpy.ops.object.bake(type=kind)
    img.filepath_raw=str(out/('fleet_'+name+'.png'))
    img.file_format='PNG'
    img.save()
    if name=='norm':
        no=nodes.new('ShaderNodeNormalMap');no.location=(-430,240)
        links.new(t.outputs[0],no.inputs['Color'])
        links.new(no.outputs[0],nodes['Principled BSDF'].inputs['Normal'])
    if name=='color':links.new(t.outputs[0],nodes["Principled BSDF"].inputs[0])
    if name=='orm':
        sep=nodes.new('ShaderNodeSeparateColor');sep.location=(-515,-187)
        links.new(t.outputs[0],sep.inputs[0])
        for j,k in [(1,'Roughness'),(2,'Metallic')]:links.new(sep.outputs[j],nodes['Principled BSDF'].inputs[k])
for mat in mats:
    nodes=mat.node_tree.nodes
    mat.node_tree.links.new(nodes['Principled BSDF'].outputs[0],nodes['Material Output'].inputs[0])
# Reassemble the UV islands at the authored offsets. The wheel receives four instances in engine.
data={}
for source in (hi,lo):
    stage='HIGH' if source==hi else 'GAME'
    collection=bpy.data.collections.new(stage)
    scene.collection.children.link(collection)
    for num,key in enumerate(names):
        bm=bmesh.new()
        bm.from_mesh(source.data)
        layer=bm.verts.layers.int.get("part")
        remove=[]
        for v in bm.verts:
            mesh,part=divmod(v[layer],100)
            if mesh!=num:
                remove.append(v)
            else:
                v.co.x-=14*part
                v.co.y-=16*mesh
        bmesh.ops.delete(bm,geom=remove,context='VERTS')
        if not bm.verts:raise ValueError("missing "+key)
        if num<=3:
            wheel=[v for v in bm.verts if v[layer]%100==3]
            width=[.897,.897,.964,1.182][num]
            base=[1.42,1.42,1.74,3.54][num]
            z=[.342,.342,.366,.48][num]
            parts=set(wheel)
            for v in wheel:parts.update(v.link_faces);parts.update(v.link_edges)
            for s,j in [(-1,-1),(-1,1),(1,-1)]:
                dup=bmesh.ops.duplicate(bm,geom=list(parts))['geom']
                for v in dup:
                    if isinstance(v,bmesh.types.BMVert):v.co+=Vector((width*s,base*j,z))
            for v in wheel:v.co+=Vector((width,base,z))
        m=bpy.data.meshes.new(key)
        bm.to_mesh(m);bm.free()
        for mat in source.data.materials:m.materials.append(mat)
        m.update()
        o=bpy.data.objects.new(stage+'_'+key,m)
        collection.objects.link(o)
        data.setdefault(key,{})[stage]=len(m.polygons)
        print(stage,key,len(m.polygons),[round(s,2) for s in o.dimensions],flush=True)
        if stage=='GAME':
            bpy.ops.object.select_all(action='DESELECT')
            o.select_set(True)
            bpy.context.view_layer.objects.active=o
            bpy.ops.export_scene.gltf(filepath=str(out/(key+'.glb')),export_format='GLB',use_selection=True,export_materials='NONE',export_texcoords=True,export_normals=True,export_tangents=True,export_attributes=False,export_cameras=False,export_lights=False,export_animations=False)
        o.location=((num%4)*4,(num//4)*10,0)
    collection.hide_viewport=stage=='HIGH'
    collection.hide_render=stage=='HIGH'
    source.hide_set(True)
    source.hide_render=True
(out/'fleet.json').write_text(json.dumps(data,indent=2),encoding='utf8')
print(data,flush=True)
bpy.ops.wm.save_as_mainfile(filepath=str(out/'Southwark_Fleet.blend'),compress=True)
