for a,b in [(-4.898,-4.105),(-.511,.761),(4.105,4.908)]:
 group('Platform '+str(a))
 mid=(a+b)/2
 box('Steel',(w-.152,mid,.199),(.37,b-a,.066),.012)
 box('Grip',(w+.035,mid,.221),(.011,b-a,.011),.002)
 for low,hi in [(a,mid),(mid,b)]:
  cy=(low+hi)*.5
  for dy in [low,hi]:box('Piano',(w+.009,dy,1.219),(.048,.055,2.046),.008)
  for z in [.295,2.151]:box('Piano',(w+.008,cy,z),(.054,hi-low,.174),.006)
  window(1,low+.024,hi-.024,.374,2.069)
  box('Seal',(w+.009,cy,1.12),(.038,hi-low,.068),.008)
  box('Notice',(w+.032,cy,1.124),(.006,.084,.061),.004)
  rod('Grip',(w-.165,cy,.786),(w-.165,cy,1.308),.015)
  for z in [.786,1.308]:rod('Grip',(w-.165,cy,z),(w-.008,cy,z),.014)
group('Route side')
box('Enamel',(w+.013,-3.267,2.057),(.053,1.201,.319),.024)
label('15   Trafalgar Square','Display',w+.042,-3.267,2.059,.135,2)
label('Southbank','Ivory',w+.007,-4.024,2.599,.207,2)
label('SE  401','Ivory',w+.007,-4.246,2.373,.091,2)
for z in [.529,.765]:disk('Notice',w+.01,-.684,z,.088,.015)
for s in [-1,1]:
 group('Mirror '+str(s))
 for z in [2.357,2.495]:
  line('Piano',[(s*1.23,-4.679,z),(s*1.469,-4.724,z),(s*1.499,-5.205,z)],.019)
 rod('Piano',(s*1.498,-5.205,2.24),(s*1.498,-5.205,2.503),.021)
 box('Piano',(s*1.498,-5.209,2.182),(.163,.116,.505),.048)
 box('Optic',(s*1.498,-5.146,2.181),(.126,.014,.435),.006)
group('Cabin')
box('Fascia',(-.484,-4.789,.971),(1.152,.571,.167),.064)
box('Seat',(-.58,-4.082,1.255),(.548,.161,.935),.071)
for deck,z0 in enumerate([.35,2.387]):
 group('Saloon '+str(deck))
 box('Fascia',(0,-.221,z0),(2.44,9.34,.079),.019)
 for s in [-1,1]:
  rod('Grip',(s*.409,-3.979,z0+1.416),(s*.409,3.617,z0+1.416),.016)
  for j in range(12):
   y0=-3.846+j*.704
   if deck==0 and ((s>0 and abs(y0-.13)<.883) or (s<0 and y0 < -1.344)):continue
   if deck==1 and s<0 and y0<-1.57:continue
   for x0 in [.546,.991]:
    box('Moquette',(s*x0,y0,z0+.797),(.409,.087,.684),.043)
    box('Seat',(s*x0,y0-.201,z0+.477),(.412,.445,.11),.043)
    box('Grip',(s*x0,y0,z0+1.118),(.329,.091,.043),.019)
   if j%3==1:rod('Grip',(s*.403,y0,z0),(s*.403,y0,z0+1.417),.019)
group('Stairs')
for j in range(11):
 z0=.361+j*.185
 box('Fascia',(.936-j*.191,4.522,z0),(.193,.641,.081),.009)
 box('Fascia',(-.759,-3.479+j*.176,z0),(.691,.181,.081),.009)
rod('Grip',(.946,4.825,1.27),(-1.02,4.825,3.147),.023)
rod('Grip',(-1.157,-3.56,1.269),(-1.157,-1.71,3.124),.022)
bpy.context.view_layer.update()
bpy.ops.object.select_all(action='DESELECT')
for ob in list(sc.objects):
 if ob.type!='FONT' or ob.data.body not in ['Trafalgar Square','15']:continue
 ob.select_set(True);bpy.context.view_layer.objects.active=ob
 bpy.ops.object.convert(target='MESH')
 for vert in ob.data.vertices:
  p=ob.matrix_world@vert.co
  vert.co.z+= -l-front(p.x/Wd(p.z),p.z,.024).y
 ob.data.update();ob.select_set(False)
