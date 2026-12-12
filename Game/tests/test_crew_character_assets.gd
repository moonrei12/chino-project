## 승무원 캐릭터 에셋 검증 (CM-002).
## 공통 스켈레톤 본 이름, 삼각형 예산, 공용 애니메이션이 캐릭터에 그대로 붙는지 확인한다.
## 기준: Art/02_Character_Model/MODELING_GUIDE.md
extends TestCase

const CHARACTERS: Array[String] = [
	"res://assets/characters/crew/arthur_bell/crew_arthur_bell.glb",
]
const ANIM_DIR := "res://assets/characters/anim/"
const ANIMS: Array[String] = ["idle", "walk", "run", "pistol_aim", "pistol_shoot", "pistol_reload"]
const LOOPING: Array[String] = ["idle", "walk", "run", "pistol_aim"]
const MAX_TRIS := 5000
const REQUIRED_BONES: Array[String] = [
	"Root", "Hips", "Spine", "Chest", "UpperChest", "Neck", "Head",
	"LeftShoulder", "LeftUpperArm", "LeftLowerArm", "LeftHand", "LeftThumbMetacarpal", "LeftIndexProximal",
	"LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "LeftToes",
	"RightShoulder", "RightUpperArm", "RightLowerArm", "RightHand", "RightThumbMetacarpal", "RightIndexProximal",
	"RightUpperLeg", "RightLowerLeg", "RightFoot", "RightToes",
	"WeaponSocket_R", "WeaponSocket_L", "BackSocket", "HipSocket_R",
	"LeftLowerArmTwist", "RightLowerArmTwist", "LeftUpperLegTwist", "RightUpperLegTwist",
]
## 재킷 밑단 본: 런타임 스프링 본으로만 움직이고 애니메이션 키는 없어야 한다.
const COAT_BONES: Array[String] = [
	"CoatFront_L_1", "CoatFront_L_2", "CoatFront_R_1", "CoatFront_R_2",
	"CoatBack_L_1", "CoatBack_L_2", "CoatBack_R_1", "CoatBack_R_2",
]
const CORRECTIVE_SHAPES: Array[String] = [
	"corr_LeftElbow_90", "corr_RightElbow_90", "corr_LeftKnee_90", "corr_RightKnee_90",
	"corr_LeftShoulder_up", "corr_RightShoulder_up", "corr_LeftHip_flex", "corr_RightHip_flex",
]


func _skeleton(root: Node) -> Skeleton3D:
	var found := root.find_children("*", "Skeleton3D", true, false)
	return found[0] as Skeleton3D if not found.is_empty() else null


func _instance(path: String) -> Node:
	var scene := load(path) as PackedScene
	return scene.instantiate() if scene else null


func test_bones_match_humanoid_profile() -> void:
	var profile := SkeletonProfileHumanoid.new()
	for path in CHARACTERS:
		var root := _instance(path)
		assert_true(root != null, "load " + path)
		if root == null:
			continue
		var skel := _skeleton(root)
		assert_true(skel != null, "Skeleton3D in " + path)
		if skel:
			for bone in REQUIRED_BONES + COAT_BONES:
				assert_true(skel.find_bone(bone) >= 0, "%s missing bone %s" % [path, bone])
				if bone in REQUIRED_BONES and not bone.contains("Socket") and not bone.contains("Twist"):
					assert_true(profile.find_bone(bone) >= 0, "%s not a SkeletonProfileHumanoid name" % bone)
		root.free()


func test_triangle_budget() -> void:
	for path in CHARACTERS:
		var root := _instance(path)
		if root == null:
			failures.append("load " + path)
			continue
		var tris := 0
		for mi in root.find_children("*", "MeshInstance3D", true, false):
			var mesh: Mesh = (mi as MeshInstance3D).mesh
			for s in mesh.get_surface_count():
				var arrays := mesh.surface_get_arrays(s)
				var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
				tris += idx.size() / 3 if idx.size() > 0 else (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
		assert_true(tris > 0 and tris <= MAX_TRIS, "%s tris %d (max %d)" % [path, tris, MAX_TRIS])
		root.free()


func test_shared_anims_drive_character() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for path in CHARACTERS:
		var root := _instance(path)
		if root == null:
			failures.append("load " + path)
			continue
		tree.root.add_child(root)
		var skel := _skeleton(root)
		var player := AnimationPlayer.new()
		root.add_child(player)
		player.root_node = player.get_path_to(root)
		var lib := AnimationLibrary.new()
		for anim_name in ANIMS:
			var src := _instance(ANIM_DIR + "anim_human_%s.glb" % anim_name)
			assert_true(src != null, "load anim " + anim_name)
			if src == null:
				continue
			var src_player := src.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
			var anim := src_player.get_animation(src_player.get_animation_list()[0])
			assert_true(anim.get_track_count() > 0, anim_name + " has tracks")
			var want_loop := Animation.LOOP_LINEAR if anim_name in LOOPING else Animation.LOOP_NONE
			assert_eq(anim.loop_mode, want_loop, anim_name + " loop mode")
			for t in anim.get_track_count():
				var np := anim.track_get_path(t)
				var node := root.get_node_or_null(NodePath(str(np).get_slice(":", 0)))
				assert_true(node != null, "%s track node %s" % [anim_name, np])
				if np.get_subname_count() > 0:
					assert_true(skel.find_bone(np.get_subname(0)) >= 0, "%s bone %s" % [anim_name, np])
					assert_true(not (np.get_subname(0) in COAT_BONES), "%s must not key coat bone %s" % [anim_name, np])
			lib.add_animation(anim_name, anim)
			src.free()
		player.add_animation_library("", lib)
		var leg := skel.find_bone("LeftUpperLeg")
		var rest := skel.get_bone_pose_rotation(leg)
		player.play("walk")
		player.seek(0.1, true)
		player.advance(0.0)
		var posed := skel.get_bone_pose_rotation(leg)
		assert_true(not posed.is_equal_approx(rest), "walk moves LeftUpperLeg")
		root.free()


func test_corrective_shapes_present() -> void:
	for path in CHARACTERS:
		var root := _instance(path)
		if root == null:
			failures.append("load " + path)
			continue
		var names: Array[String] = []
		for mi in root.find_children("*", "MeshInstance3D", true, false):
			var mesh: Mesh = (mi as MeshInstance3D).mesh
			if mesh is ArrayMesh:
				for i in (mesh as ArrayMesh).get_blend_shape_count():
					names.append(str((mesh as ArrayMesh).get_blend_shape_name(i)))
		for shape in CORRECTIVE_SHAPES:
			assert_true(shape in names, "%s missing blend shape %s" % [path, shape])
		root.free()
