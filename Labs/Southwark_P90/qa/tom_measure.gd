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
 for key in ["pistol_idle","pistol_aim","pistol_kneel_idle","rifle_idle_1","low/ready","low/aim","low/forward","low/back","low/right","low/left","run","pistol_walk","rifle_walk","rifle_aiming_idle","pistol_shoot","pistol_walk_backward","strafe"]:
  a.play(key)
  a.advance(0.)
  var lo=99.
  var hi=-99.
  var palm=99.
  var h=0.
  var ang=0.
  var lowk=99.
  var left=Vector3.ZERO
  var axis=Vector3.ZERO
  var cnt=0
  for j in 31:
   a.seek(a.current_animation_length*j/30.,true)
   var pos={}
   for k in idx:pos[k]=r.get_bone_global_pose(idx[k]).origin
   var d=99.
   for side in ["Left","Right"]:
    for part in ["Foot","Toes"]:
     var bone=side+part
     d=minf(d,pos[bone].y-rest[bone].y)
    var k=side+"LowerLeg"
    lowk=minf(lowk,pos[k].y)
    ang=maxf(ang,rad_to_deg((pos[k]-r.get_bone_global_pose(r.find_bone(side+"UpperLeg")).origin).angle_to(pos[side+"Foot"]-pos[k])))
   h+=pos.Hips.y/31.
   lo=minf(lo,d)
   hi=maxf(hi,d)
   var l=pos.LeftHand.lerp(pos.LeftMiddleProximal,.75)
   var rr=pos.RightHand.lerp(pos.RightMiddleProximal,.75)
   if j==0:left=pos.LeftFoot
   if j>0 and pos.LeftFoot.y-rest.LeftFoot.y<.035:
    axis+=(pos.LeftFoot-left)*30./a.current_animation_length
    cnt+=1
   left=pos.LeftFoot
   palm=minf(palm,l.distance_to(rr))
  print(key, " hips %.2f feet %.3f..%.3f knee %.3f/%.1f palm %.3f "%[h,lo,hi,lowk,ang,palm],(axis/maxi(1,cnt)).snapped(Vector3.ONE*.01))
 quit()
