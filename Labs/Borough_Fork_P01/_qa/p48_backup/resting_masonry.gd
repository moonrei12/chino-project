extends Node3D
# Each impact owns a small, local render batch. The original Jolt bodies,
# contact reporting and material choices remain authoritative.
var pieces:Array
var batches={}
var todo={}
var delay=0.

func setup(pool:Array):
	pieces=pool
	physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	set_process(false)
	for piece in pieces:
		piece.sleeping_state_changed.connect(changed.bind(piece))

func changed(piece):
	if not piece.sleeping:
		release(piece)
	elif piece.visible and piece.batch>0:
		schedule(piece.batch)

func schedule(id:int):
	todo[id]=true
	if not is_processing():
		delay=.24
		set_process(true)

# Called on wake and BEFORE direct pool reuse (which may emit no sleep signal).
func release(piece):
	var id:int=piece.batch
	if not batches.has(id):return
	var batch=batches[id]
	batch.node.hide()
	batch.node.queue_free()
	for old in batch.items:old.get_child(0).show()
	batches.erase(id)
	schedule(id)

func _process(dt):
	delay-=dt
	if delay>0.:return
	# Coalesce sleep events and build at most one group per frame.
	var id:int=todo.keys()[0]
	todo.erase(id)
	if todo.is_empty():set_process(false)
	var resting=[]
	for piece in pieces:
		if piece.batch==id and piece.sleeping and piece.visible and not piece.freeze:
			resting.append(piece)
	if resting.size()<3:return
	if batches.has(id):
		if batches[id].items.size()==resting.size():return
		var prior=batches[id].node
		prior.hide()
		prior.queue_free()
	combine(id,resting)

func combine(id:int,items:Array):
	var origin:Vector3=items[0].position
	var surfaces={}
	for piece in items:
		var visual=piece.get_child(0)
		var mat=visual.material_override
		if not surfaces.has(mat):
			var st=SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			st.set_material(mat)
			surfaces[mat]=st
		var st:SurfaceTool=surfaces[mat]
		var local:Transform3D=piece.transform
		local.origin-=origin
		var src:Array=piece.rest_source
		var verts:PackedVector3Array=src[Mesh.ARRAY_VERTEX]
		var normals:PackedVector3Array=src[Mesh.ARRAY_NORMAL]
		var colors:PackedColorArray=src[Mesh.ARRAY_COLOR]
		for i in verts.size():
			st.set_color(colors[i])
			st.set_normal(local.basis*normals[i])
			st.add_vertex(local*verts[i])
	var merged=ArrayMesh.new()
	for st in surfaces.values():st.commit(merged)
	var node=MeshInstance3D.new()
	node.mesh=merged
	node.position=origin
	add_child(node)
	for piece in items:piece.get_child(0).hide()
	batches[id]={"items":items,"node":node}
