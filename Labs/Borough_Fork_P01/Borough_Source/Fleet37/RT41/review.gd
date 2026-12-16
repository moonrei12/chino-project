extends Node3D
var names=["suv","van","truck","bus"]
var cars=[]
var hoods=[]
var cam=Camera3D.new()
var index=0
var az=0.76
var tilt=0.36
var zoom=1.0
var raised=false
var testing=false
var label=Label.new()
var ext=[4.9,5.54,7.38,10.6]
var heights=[1.88,2.53,3.13,4.32]
func _ready():
 testing="--check" in OS.get_cmdline_user_args()
 var env=WorldEnvironment.new()
 var sky=Sky.new()
 sky.sky_material=ProceduralSkyMaterial.new()
 var e=Environment.new()
 e.background_mode=Environment.BG_SKY
 e.sky=sky
 e.tonemap_mode=Environment.TONE_MAPPER_ACES
 e.ambient_light_source=Environment.AMBIENT_SOURCE_SKY
 e.ambient_light_energy=0.77
 env.environment=e
 add_child(env)
 var ground=MeshInstance3D.new()
 var plane=PlaneMesh.new()
 plane.size=Vector2(400,400)
 ground.mesh=plane
 var asphalt=StandardMaterial3D.new()
 asphalt.albedo_color=Color("535961")
 asphalt.roughness=.85
 ground.material_override=asphalt
 add_child(ground)
 var sun=DirectionalLight3D.new()
 sun.rotation_degrees=Vector3(-50,-32,0)
 sun.light_energy=1.47
 sun.shadow_enabled=true
 sun.directional_shadow_max_distance=42
 add_child(sun)
 var fill=DirectionalLight3D.new()
 fill.rotation_degrees=Vector3(-34,136,0)
 fill.light_energy=.77
 add_child(fill)
 add_child(cam)
 cam.fov=32
 for i in range(4):
  var doc=GLTFDocument.new()
  var state=GLTFState.new()
  var err=doc.append_from_file("res://"+names[i]+".glb",state)
  if err!=OK:
   push_error(names[i]+" GLB error "+str(err))
   get_tree().quit(1)
   return
  var car=doc.generate_scene(state)
  add_child(car)
  var count=0
  var nrm=0
  for ob in car.find_children("*","MeshInstance3D",true,false):
   for j in range(ob.mesh.get_surface_count()):
    var mat=ob.mesh.surface_get_material(j)
    if mat is BaseMaterial3D and mat.normal_enabled and mat.normal_texture!=null:
     nrm+=1
    count+=1
  var hood=car.find_child("Bonnet",true,false)
  if nrm<5 or (i<2 and (hood==null or car.find_child("EngineBay",true,false)==null)):
   push_error("Missing maps or hinge on "+names[i])
   get_tree().quit(2)
   return
  hoods.append(hood)
  cars.append(car)
  print(names[i]," surfaces=",count," PBR=",nrm," hood=",hood!=null)
 label.position=Vector2(24,24)
 label.add_theme_font_size_override("font_size",18)
 label.add_theme_constant_override("outline_size",5)
 label.add_theme_color_override("font_outline_color",Color.BLACK)
 add_child(label)
 label.visible=not testing
 switch_car(0)
 if testing:call_deferred("audit")
 else:Engine.max_fps=90
func switch_car(i):
 index=i
 for j in range(4):cars[j].visible=j==i
 raised=false
 label.text="SE1   /   "+names[i].to_upper()+"     1–4  VEHICLE     DRAG  ORBIT     SCROLL  ZOOM"+("     H  BONNET" if index<2 else "")
func _input(ev):
 if testing:return
 if ev is InputEventKey and ev.pressed and not ev.echo:
  if ev.keycode>=KEY_1 and ev.keycode<=KEY_4:switch_car(ev.keycode-KEY_1)
  if ev.keycode==KEY_H:raised=not raised
 if ev is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
  az-=ev.relative.x*.008
  tilt=clamp(tilt+ev.relative.y*.006,.05,1.51)
 if ev is InputEventMouseButton and ev.pressed:
  if ev.button_index==MOUSE_BUTTON_WHEEL_UP:zoom=max(.42,zoom*.9)
  if ev.button_index==MOUSE_BUTTON_WHEEL_DOWN:zoom=min(1.45,zoom/.9)
func _process(dt):
 if cars.size()!=4:return
 var o=hoods[index]
 if o:
  o.rotation.x=move_toward(o.rotation.x,-1.067 if raised else 0.,dt*2.0)
 var target=Vector3(0,heights[index]*.48,0)
 var ref=cars[index].find_child("Wheel_FL",true,false)
 var sign_z=signf(ref.global_position.z)
 var direction=Vector3(sign_z*sin(az)*cos(tilt),sin(tilt),sign_z*cos(az)*cos(tilt))
 if raised and o!=null:
  target=target.lerp(Vector3(0,1.12,sign_z*ext[index]*.379),abs(o.rotation.x)*.93)
 cam.position=target+direction*ext[index]*1.70*zoom
 cam.look_at(target)
func capture(tag):
 for f in range(5):await RenderingServer.frame_post_draw
 var im=get_viewport().get_texture().get_image()
 print(tag," ",im.get_size())
 var err=im.save_png(ProjectSettings.globalize_path("res://view_"+tag+".png"))
 if err!=OK:push_error("save failed")
func audit():
 for i in range(4):
  switch_car(i)
  tilt=.57
  az=.79
  zoom=1.0
  await capture(names[i])
  if i<2:
   raised=true
   hoods[i].rotation.x=-1.067
   tilt=.715
   az=.359
   zoom=.45
   await capture(names[i]+"_open")
   raised=false
   hoods[i].rotation.x=0.0
 az=1.24
 tilt=.18
 await capture("advert")
 az=-1.29
 await capture("opposite")
 for j in range(50):await RenderingServer.frame_post_draw
 var times=[]
 var prev=Time.get_ticks_usec()
 for i in range(240):
  az+=.007
  await RenderingServer.frame_post_draw
  var now=Time.get_ticks_usec()
  times.append(now-prev)
  prev=now
 times.sort()
 print("BUS VIEWER fps=",240000000./times.reduce(func(a,b):return a+b)," slowest 3 mean fps=",3000000./(times[-1]+times[-2]+times[-3]))
 get_tree().quit()
