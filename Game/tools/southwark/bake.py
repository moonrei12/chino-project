"""Blender 5.2: blender -b -t 6 --factory-startup --python-exit-code 1 -P bake.py -- path/to/output
Uses a new factory scene. Only the tangent normal + packed ORM bakes go into the game.
"""
from pathlib import Path
import sys, json
import bpy
import numpy as np

src = Path(__file__).resolve().parents[2] / "assets" / "southwark"
out = Path(sys.argv[sys.argv.index("--") + 1]).resolve()
out.mkdir(parents=True, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.render.engine = "CYCLES"
scene.cycles.samples = 1
scene.render.bake.margin = 3
scene.render.bake.use_selected_to_active = True
scene.render.bake.cage_extrusion = .155
scene.render.bake.max_ray_distance = .31
scene.render.bake.normal_space = "TANGENT"
report = {}

def sample(name, n):
    # Use source reflectance to register geometric relief to architectural detail.
    im = bpy.data.images.load(str(src / (name + ".png")))
    w,h = im.size
    px = np.empty(w*h*4, np.float32)
    im.pixels.foreach_get(px)
    ix = np.linspace(0, w-1, n+1).round().astype(int)
    iy = np.linspace(0, h-1, n+1).round().astype(int)
    rgb = px.reshape(h,w,4)[iy[:,None],ix[None,:],:3]
    return np.clip(rgb @ np.array([.24,.65,.11]), 0, 1)**.4545

def soften(f, radius):
    a = sum(np.roll(f,k,0) for k in range(-radius,radius+1)) / (2*radius+1)
    return sum(np.roll(a,k,1) for k in range(-radius,radius+1)) / (2*radius+1)

def relief(key, n):
    t = np.linspace(-.5,.5,n+1)
    u,v = np.meshgrid(t,t)
    metal = 0*u
    if key == "iron":
        # Raised cast rings, recessed key slots and diamond tread.
        r = np.hypot(u,v)
        ring = lambda a,b: np.clip((b-np.abs(r-a))/.005,0,1)
        h = .009*ring(.456,.014)+.006*ring(.398,.012)+.006*ring(.214,.013)
        h += .004*np.clip((np.cos((u+v)*153)*np.cos((u-v)*153)-.44)*2.3,0,1)*(r<.385)
        h -= .014*((abs(abs(u)-.302)<.022)&(abs(v)<.052))
        h += .00045*np.cos(u*722)*np.sin(v*678)
        rough = .66-13*h
        metal = np.clip(.65+h*29,.24,.96)
    else:
        c = sample(key,n)
        diff = c-soften(c,5)
        if key == "asphalt":
            h = .016*diff + .004*(c-.4) - .006*np.maximum(0,.21-c)
            rough = .74+diff*.8+.48*(c-.4)
        elif key == "surfaces":
            # Paving / felt / lime mortar between bricks / weathered concrete.
            h = .023*diff+.011*(c-.5)
            h = np.where((u<0)&(v<0),-.028*diff+.004*c,h)
            h += np.where((u<0)&(v>0),-.009*np.clip((.34-c)*6,0,1),0)
            rough = .79+.47*diff + .27*(c-.4)
        else:
            pane = np.clip((.31-soften(c,3))*5,0,1)
            h = -.058*pane + .046*soften(c,1)+.013*diff
            rough = .81-.48*pane+.34*diff
    # Heightfield horizon occlusion at three radii, transferred with the high mesh.
    ao = 1.-np.clip(sum(np.maximum(0,soften(h,k)-h) for k in [1,4,11])*(13 if key=="frontages" else 46),0,.61)
    orm = np.stack([ao,np.clip(rough,.23,.98),metal,np.ones_like(ao)],-1).astype('f')
    return h, orm

def bake(key,n,scale,dim,offset):
    h,orm = relief(key,n)
    bpy.ops.mesh.primitive_grid_add(x_subdivisions=n,y_subdivisions=n,size=scale,location=(offset,0,0))
    hi = bpy.context.object
    hi.name = "SOURCE • " + key
    m = hi.data
    print(key, len(m.vertices),len(m.polygons),flush=True)
    xyz = np.empty((len(m.vertices),3),'f')
    m.vertices.foreach_get("co",xyz.ravel())
    xy = np.rint((xyz[:,:2]/scale+.5)*n).astype(int)
    xyz[:,2] = h[xy[:,1],xy[:,0]]
    m.vertices.foreach_set("co",xyz.ravel())
    m.polygons.foreach_set("use_smooth",np.ones(len(m.polygons),dtype=bool))
    attr = m.color_attributes.new(name="SurfaceORM",type="FLOAT_COLOR",domain="POINT")
    attr.data.foreach_set("color",orm[xy[:,1],xy[:,0]].ravel())
    m.update()
    mat = bpy.data.materials.new("Transfer • "+key)
    mat.use_nodes=True
    nodes,links = mat.node_tree.nodes,mat.node_tree.links
    col=nodes.new('ShaderNodeVertexColor')
    col.layer_name="SurfaceORM"
    e=nodes.new("ShaderNodeEmission")
    links.new(col.outputs[0],e.inputs[0])
    links.new(e.outputs[0],nodes['Material Output'].inputs[0])
    m.materials.append(mat)
    bpy.ops.mesh.primitive_plane_add(size=scale,location=(offset,0,0))
    lo=bpy.context.object
    lo.name = "GAME • "+key
    mat=bpy.data.materials.new("Baked • "+key)
    mat.use_nodes=True
    lo.data.materials.append(mat)
    hi.select_set(True)
    row = dict(source_tris=len(m.polygons)*2,receiver_tris=2,texels=dim)
    nodes,links = mat.node_tree.nodes,mat.node_tree.links
    for suffix,bake_type in [("normal","NORMAL"),("orm","EMIT")]:
        target=nodes.new("ShaderNodeTexImage")
        target.location=(-690,300 if suffix=="normal" else -30)
        image=bpy.data.images.new(key+"_"+suffix,dim,dim,alpha=False,is_data=True)
        image.colorspace_settings.name="Non-Color"
        target.image=image
        nodes.active=target
        bpy.ops.object.bake(type=bake_type)
        image.filepath_raw=str(out/(key+"_"+suffix+".png"))
        image.file_format='PNG'
        image.save()
        data=np.empty(dim*dim*4,'f')
        image.pixels.foreach_get(data)
        data=data.reshape(-1,4)
        row[suffix+"_mean"] = data[:,:3].mean(axis=0).tolist()
        if suffix=="normal":
            assert data[:,2].mean()>.76 and data[:,0].std()>.006
            norm=nodes.new('ShaderNodeNormalMap')
            norm.location=(-300,100)
            links.new(target.outputs[0],norm.inputs['Color'])
            links.new(norm.outputs[0],nodes['Principled BSDF'].inputs['Normal'])
        else:
            assert data[:,0].mean()>.4 and data[:,1].std()>.006
            split=nodes.new("ShaderNodeSeparateColor")
            split.location=(-310,-180)
            links.new(target.outputs[0],split.inputs[0])
            for i,k in [(1,"Roughness"),(2,"Metallic")]:
                links.new(split.outputs[i],nodes['Principled BSDF'].inputs[k])
    hi.hide_render=True
    hi.hide_set(True)
    report[key]=row
    print(key,row,flush=True)
    (out/"bake.json").write_text(json.dumps(report,indent=2),encoding="utf8")

for args in [("iron",384,.74,512,0),("asphalt",768,5.1546,1536,4),("surfaces",768,8.0,1536,12),("frontages",768,18.,1536,26)]:
    bake(*args)
bpy.ops.wm.save_as_mainfile(filepath=str(out/"Southwark_Source.blend"),compress=True)
