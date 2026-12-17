extends RefCounted
# Original game silhouettes. Bake all static detail to one indexed surface per look.
static var cache={}
const DARK="242930"
const BLACK="131820"
const STEEL="53606c"
const LIP="889399"
const WALNUT="854d32"
const HONEY="b87842"
const GRAPHITE="393e42"
var st=SurfaceTool.new()

# World-space silhouette targets for the game props. The avatar has its own
# visual multiplier, shared by both held and stowed meshes.
static func visual_scale(key:String,bounds:Vector3,avatar_scale:float)->Vector3:
	if key=="pistol":
		return Vector3(.035/bounds.x,.197/bounds.y,.127/bounds.z)/avatar_scale
	if key=="rifle":
		return Vector3(.073/bounds.x,.858/bounds.y,.275/bounds.z)/avatar_scale
	return Vector3(.89,.95,.88)

static func light_size(key:String)->float:
	return .47 if key=="pistol" else .80 if key=="rifle" else 1.

static func appearance(key:String)->ArrayMesh:
	if not cache.has(key):
		var artist=new()
		cache[key]=artist.bake(key)
	return cache[key]

static func lamp(key:String)->Vector3:
	match key:
		"pistol":return Vector3(0,.166,.002)
		"shotgun":return Vector3(0,.486,.003)
		"bolt_action":return Vector3(0,.414,.011)
		_:return Vector3(0,.426,.012)

static func tip(key:String)->Vector3:
	match key:
		"pistol":return Vector3(0,.219,.056)
		"shotgun":return Vector3(0,.694,.082)
		"bolt_action":return Vector3(0,.801,.07)
		_:return Vector3(0,.572,.074)

func bake(key:String)->ArrayMesh:
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	match key:
		"pistol":compact()
		"shotgun":amber()
		"bolt_action":walnut()
		"rifle":graphite()
	var p=lamp(key)
	var size=light_size(key)
	rod(p.y-.105*size,p.y,p.z,.029*size,DARK)
	rod(p.y-.028*size,p.y,p.z,.032*size,STEEL)
	rod(p.y-.012*size,p.y+.002,p.z,.031*size,BLACK)
	var x=.039*size
	panel(p.y-.04*size,p.z+.006,.035*size,.085*size,.032*size,DARK,x)
	rod(p.y-.018*size,p.y+.002,p.z+.006,.019*size,STEEL,x)
	st.generate_normals()
	st.index()
	var mesh=st.commit()
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://scripts/field_finish.gdshader")
	mesh.surface_set_material(0,mat)
	mesh.resource_name="Field_"+key
	return mesh

# Rings follow the hand attachment's local Y axis. Each row defines one cross section.
func form(rows:Array,tint:String,x=0.,round_edge=false):
	var rim=[Vector2(-.7,-1),Vector2(.7,-1),Vector2(1,-.70),Vector2(1,.70),Vector2(.70,1),Vector2(-.70,1),Vector2(-1,.7),Vector2(-1,-.7)]
	if round_edge:
		rim.clear()
		for k in 12:rim.append(Vector2.from_angle((k+.5)*TAU/12.))
	var color=Color(tint).srgb_to_linear()
	var wood=tint in [WALNUT,HONEY,"69391e","713923","8b552f"]
	var metallic=.63 if tint in [STEEL,LIP,"a8afb0"] else .4 if tint==DARK else .075
	st.set_uv(Vector2(1. if wood else 0.,metallic))
	var prev=[]
	for row in rows:
		var ring=[]
		for pt in rim:ring.append(Vector3(x+pt.x*row[2]*.5,row[0],row[1]+pt.y*row[3]*.5))
		if not prev.is_empty():
			for i in rim.size():
				var j=(i+1)%rim.size()
				# A small baked rim keeps bevels readable in the unlit station.
				var gain=1.09 if not round_edge and i%2 else 1.
				st.set_color(Color(color.r*gain,color.g*gain,color.b*gain))
				for v in [prev[i],prev[j],ring[i],ring[i],prev[j],ring[j]]:st.add_vertex(v)
		if prev.is_empty() or row==rows.back():
			st.set_color(color)
			for i in range(1,rim.size()-1):
				for idx in ([0,i+1,i] if prev.is_empty() else [0,i,i+1]):st.add_vertex(ring[idx])
		prev=ring

func panel(y,z,w,d,h,tint,x=0.):
	form([[y-d*.5,z,w,h],[y+d*.5,z,w,h]],tint,x)

func rod(a,b,z,r,tint,x=0.):
	form([[a,z,r*2,r*2],[b,z,r*2,r*2]],tint,x,true)

func palm():
	form([[-.082,-.093,.045,.027],[-.035,-.034,.046,.138],[.008,-.016,.045,.096],[.026,.009,.035,.025]],DARK)
	panel(-.052,-.099,.051,.069,.021,BLACK)
	panel(.057,-.012,.022,.026,.068,STEEL)
	panel(.022,-.041,.022,.083,.012,DARK)

func compact():
	palm()
	form([[-.061,.031,.045,.029],[-.019,.025,.062,.044],[.156,.026,.055,.033],[.179,.043,.044,.014]],DARK)
	form([[-.059,.063,.041,.029],[-.049,.062,.058,.052],[.080,.062,.058,.052],[.113,.065,.052,.046],[.181,.065,.052,.046],[.19,.065,.044,.037]],"35404a")
	panel(.064,.088,.032,.158,.006,STEEL)
	panel(-.028,.097,.054,.026,.016,BLACK)
	panel(.158,.096,.013,.021,.014,DARK)
	rod(.185,.195,.057,.018,BLACK)
	for side in [-1,1]:
		for j in 5:panel(-.034+j*.011,.063,.004,.005,.038,DARK,side*.031)
		panel(.062,.055,.003,.074,.005,STEEL,side*.029)
		form([[-.072,-.082,.006,.022],[-.044,-.044,.009,.100],[-.013,-.042,.009,.093],[.003,-.017,.005,.04]],WALNUT,side*.023)
		for z in [-.013,-.073]:panel(-.032,z,.003,.008,.009,LIP,side*.028)
	panel(.158,.104,.011,.013,.004,"ffc65d")

func amber():
	form([[-.307,.018,.068,.129],[-.28,.021,.079,.133],[-.167,.034,.068,.103],[-.103,.021,.057,.064],[-.054,.007,.046,.049],[.042,.032,.062,.078]],WALNUT)
	panel(-.313,.017,.078,.024,.137,BLACK)
	panel(-.285,.021,.081,.009,.135,HONEY)
	panel(.056,.054,.083,.21,.097,STEEL)
	panel(.074,.103,.06,.17,.012,DARK)
	panel(.02,-.033,.019,.104,.014,DARK)
	panel(.068,-.016,.019,.018,.042,DARK)
	rod(.119,.653,.083,.036,DARK)
	rod(.13,.517,.033,.026,STEEL)
	rod(.505,.527,.033,.029,BLACK)
	panel(.391,.119,.022,.52,.012,STEEL)
	rod(.632,.657,.083,.038,STEEL)
	rod(.656,.658,.083,.028,BLACK)
	form([[.129,.029,.074,.063],[.157,.032,.106,.096],[.334,.032,.106,.096],[.369,.041,.073,.064]],HONEY,0.,true)
	for i in 8:
		var y=.167+i*.022
		form([[y,.032,.107,.097],[y+.005,.032,.107,.097]],"8b552f",0.,true)
	for side in [-1,1]:
		panel(.064,.062,.005,.112,.035,BLACK,.042*side)
		panel(.039,.061,.006,.054,.024,LIP,.044*side)
	panel(.615,.131,.013,.022,.014,HONEY)

func graphite():
	palm()
	form([[-.28,.041,.069,.126],[-.251,.035,.073,.132],[-.166,.064,.069,.073],[-.134,.07,.061,.054]],GRAPHITE)
	rod(-.187,-.036,.069,.024,DARK)
	panel(-.29,.04,.076,.029,.14,BLACK)
	panel(-.104,.066,.062,.109,.053,DARK)
	panel(-.028,.058,.079,.097,.092,DARK)
	form([[-.055,.054,.078,.101],[.082,.054,.087,.11],[.149,.06,.086,.095],[.186,.074,.081,.068]],"46505a")
	form([[.042,-.013,.061,.056],[.077,-.065,.068,.189],[.136,-.061,.068,.17],[.174,-.122,.064,.049],[.18,-.134,.06,.024]],DARK)
	panel(.131,-.139,.071,.102,.024,BLACK)
	rod(.316,.539,.074,.024,STEEL)
	rod(.484,.541,.074,.032,BLACK)
	rod(.54,.543,.074,.022,DARK)
	form([[.141,.063,.071,.077],[.167,.059,.089,.094],[.358,.059,.089,.094],[.378,.063,.074,.074]],GRAPHITE,0.,true)
	panel(.163,.112,.062,.465,.023,BLACK)
	for j in 11:panel(.131+j*.025,.125,.064,.012,.008,DARK)
	panel(.004,.139,.071,.104,.034,STEEL)
	panel(.01,.17,.065,.061,.059,DARK)
	panel(.042,.171,.051,.007,.04,"476e76")
	panel(.382,.138,.032,.023,.034,BLACK)
	for side in [-1,1]:
		panel(.049,.064,.006,.128,.023,BLACK,.043*side)
		for j in 9:panel(.183+j*.021,.06,.007,.009,.048,BLACK,.042*side)
		panel(.253,.034,.006,.165,.008,STEEL,.039*side)

func walnut():
	form([[-.32,.017,.067,.13],[-.255,.023,.076,.13],[-.155,.038,.064,.093],[-.105,.017,.051,.063],[-.044,-.002,.054,.056],[.026,.014,.065,.066],[.134,.016,.077,.077],[.326,.028,.068,.061],[.412,.037,.046,.043]],WALNUT)
	panel(-.323,.017,.076,.024,.14,BLACK)
	panel(-.298,.018,.073,.01,.133,"bf8e5b")
	panel(.05,-.035,.03,.123,.015,DARK)
	panel(.103,-.016,.03,.024,.048,DARK)
	rod(-.074,.233,.069,.037,STEEL)
	rod(.16,.775,.07,.019,DARK)
	rod(.743,.779,.07,.022,STEEL)
	rod(.777,.78,.07,.015,BLACK)
	rod(-.008,.056,.053,.017,LIP,.042)
	rod(.001,.037,.044,.022,DARK,.061)
	for y in [-.038,.127]:
		panel(y,.117,.042,.033,.069,BLACK)
		rod(y-.018,y+.018,.151,.038,STEEL)
	rod(-.131,.199,.151,.031,DARK)
	form([[-.153,.151,.074,.074],[-.102,.151,.074,.074],[-.073,.151,.055,.055]],BLACK,0.,true)
	form([[.153,.151,.054,.054],[.216,.151,.094,.094],[.27,.151,.094,.094]],DARK,0.,true)
	rod(.251,.266,.151,.049,STEEL)
	rod(.269,.272,.151,.037,"39626d")
	for side in [-1,1]:
		panel(.203,.027,.004,.209,.012,"69391e",.035*side)
		panel(-.229,.037,.005,.08,.021,"713923",.036*side)
