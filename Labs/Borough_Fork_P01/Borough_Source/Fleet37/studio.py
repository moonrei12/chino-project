# Material-wise batches preserve editable semantic groups.
for (grp,m,sm,bev),(vs,fs) in geo.items():
 data=bpy.data.meshes.new(grp+' | '+m)
 data.from_pydata(vs,[],fs);data.update();data.materials.append(mats[m])
 ob=bpy.data.objects.new(data.name,data);sc.collection.objects.link(ob);ob.parent=parts[grp]
 if sm:data.polygons.foreach_set('use_smooth',[True]*len(fs))
 if bev>0:
  be=ob.modifiers.new('Edge radius','BEVEL');be.width=bev;be.segments=3;be.limit_method='ANGLE';be.angle_limit=.41;be.harden_normals=True
  ob.modifiers.new('Face weighting','WEIGHTED_NORMAL')
# Match the existing mesh import convention, Blender -Y is Godot +Z.
if sp['front_sign']<0:root.rotation_euler.z=pi
bpy.context.view_layer.update()
stage=bpy.data.collections.new('STUDIO - exclude on export');sc.collection.children.link(stage)
def stage_obj(n,data):
 o=bpy.data.objects.new(n,data);stage.objects.link(o);return o
floor=bpy.data.meshes.new('Floor');floor.from_pydata([(-200,-200,-.003),(200,-200,-.003),(200,200,-.003),(-200,200,-.003)],[],[(0,1,2,3)])
floor.materials.append(mats['Ground']);stage_obj('Floor',floor)
world=bpy.data.worlds.new('Softbox');sc.world=world;world.use_nodes=True
bg=world.node_tree.nodes['Background'];bg.inputs[0].default_value=(.52,.62,.78,1);bg.inputs[1].default_value=.47
target=V((0,0,H*.48))
def aim(ob,pos):
 ob.location=V(pos);ob.rotation_euler=(target-ob.location).to_track_quat('-Z','Y').to_euler()
scl=L/5
for i,(pos,power,A,B,c) in enumerate([((4,-4,6),650,5,3,(1,.91,.79)),((-4,1,5),890,5,2,(.82,.91,1)),((0,6,4),480,5,1,(1,.96,.88)),((4,2,2.8),320,4,1,(.8,.9,1)),((-1,-5,2),170,4,1,(1,.98,.96))]):
 light=bpy.data.lights.new('Strip '+str(i),'AREA');light.energy=power*scl**2;light.shape='RECTANGLE';light.size=A*scl;light.size_y=B*scl;light.color=c
 ob=stage_obj(light.name,light);aim(ob,root.matrix_world@(V(pos)*scl))
cam=stage_obj('Model review',bpy.data.cameras.new('Review 65mm'));cam.data.lens=64;sc.camera=cam
def view(rear):
 direction=V((-.805 if rear else (.72 if bus else .83),.69 if rear else (-.84 if bus else -.68),.396 if suv else .324)).normalized()
 aim(cam,root.matrix_world@(target+direction*L*(2.32 if not bus else 2.16)))
sc.cycles.samples=15
view(False)
bpy.context.view_layer.update()
for a in bpy.context.screen.areas:
 if a.type=='VIEW_3D':
  a.spaces.active.region_3d.view_perspective='CAMERA';a.spaces.active.overlay.show_overlays=False;a.spaces.active.shading.color_type='MATERIAL'
sc.render.filepath=str(D/('SE1_'+kind+'_front.png'))
bpy.context.preferences.filepaths.save_version=0
bpy.ops.file.pack_all()
bpy.ops.wm.save_as_mainfile(filepath=str(D/('SE1_'+kind+'.blend')),compress=True)
dp=bpy.context.evaluated_depsgraph_get()
tri=0
for obj in root.children_recursive:
 if obj.type=='MESH':
  m=obj.evaluated_get(dp).data
  tri+=sum(len(p.vertices)-2 for p in m.polygons)
(D/('SE1_'+kind+'.json')).write_text(json.dumps(dict(type=kind,dimensions=[W,L,H],groups=list(parts.keys()),evaluated_mesh_triangles=tri,profile=sp),indent=2))
for rear in [False,True]:
 view(rear);sc.render.filepath=str(D/('SE1_'+kind+('_rear' if rear else '_front')+'.png'))
 bpy.ops.render.render(write_still=True)
