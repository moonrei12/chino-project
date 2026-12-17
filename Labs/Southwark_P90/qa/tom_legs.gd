extends SceneTree
const Actor=preload("res://scripts/actor.gd")
func _initialize():call_deferred("run")
func run():
 var avatar=Actor.create_avatar(Actor.TOM_ID)
 root.add_child(avatar)
 var r=avatar.find_children("*","Skeleton3D",true,false)[0]
 var a=avatar.find_children("*","AnimationPlayer",true,false)[0]
 a.add_animation_library("low",Actor.low_library(Actor.TOM_ID))
 var rest={}
 var idx={}
 for name in ["Hips","LeftHand","RightHand","LeftMiddleProximal","RightMiddleProximal","LeftLowerLeg","RightLowerLeg","LeftFoot","LeftToes","RightFoot","RightToes"]:
  idx[name]=r.find_bone(name)
  rest[name]=r.get_bone_global_rest(idx[name]).origin
  print(name,rest[name])
 for key in ["pistol_kneel_idle","low/ready","low/aim"]:
  a.play(key)
  a.advance(0.)
  for name in idx:
   if not name.contains("Hand") and not name.contains("Middle"):print(key,name,r.get_bone_global_pose(idx[name]).origin)
 quit()
