# Studio review pass. Translucent laminated panes, cabin liners and trim.
nt=mats['Glass'].node_tree
mix=nt.nodes.new('ShaderNodeMixShader')
tr=nt.nodes.new('ShaderNodeBsdfTransparent')
tr.inputs[0].default_value=(.68,.76,.81,1)
tr.location=(0,-290);mix.location=(360,70)
mix.inputs[0].default_value=.54 if bus else .34
nt.links.new(nt.nodes.get('Principled BSDF').outputs[0],mix.inputs[1]);nt.links.new(tr.outputs[0],mix.inputs[2]);nt.links.new(mix.outputs[0],nt.nodes.get('Material Output').inputs[0])
mats['Glass'].node_tree.nodes.get('Principled BSDF').inputs['Base Color'].default_value=col('1d282f')
group('Interior liner')
if bus:
 for z in [1.112,2.749]:
  box('Fascia',(0,0,z),(2.389,10.328,.089),.039)
  for s in [-1,1]:
   rod('Steel',(s*.984,-4.76,z+.884),(s*.984,4.76,z+.884),.025)
   for i in range(8):
    y=-4.38+i*1.226
    box('Slate',(s*.875,y,z+.331),(.519,.238,.577),.092)
    rod('Steel',(s*.661,y-.097,z+.548),(s*1.046,y-.097,z+.548),.019)
    if z>2.:rod('Gold',(s*.542,y-.095,z+.091),(s*.542,y-.095,z+.611),.015)
 box('Piano',(0,-4.967,1.176),(2.105,.405,.165),.062)
 box('Fascia',(0,4.496,1.573),(2.32,1.232,1.239),.082)
 box('Fascia',(0,4.978,3.24),(2.26,.241,.904),.086)
 for s in [-1,1]:
  box('Seal',(s*1.256,0,2.716),(.028,9.91,.041),.01)
  for y in [-3.68,-.083,3.611]:box('Seal',(s*1.265,y,.975),(.021,.083,.081),.01)
  for y in [2.71,-2.79]:
   rod('Steel',(s*1.263,y,.909),(s*1.28,y,.909),.052,20)
  for i in range(11):
   rod('Steel',(s*1.246,-4.67+i*.923,.989),(s*1.266,-4.67+i*.923,.989),.009,8)
  for j in range(2):
   x=s*(.72+.083*j)
   rod('Yellow',(x,-4.839,1.258),(x,-4.839,2.182),.024)
 label('63   WATERLOO','Gold',1.277,-3.086,1.997,.134,2)
 box('Well',(1.261,-3.086,1.997),(.021,1.152,.293),.01)
 for y in [-3.93,1.197]:
  box('Seal',(1.27,y,1.326),(.068,.104,.175),.017)
  disk('Yellow',1.31,y,1.326,.032,.017)
 for y in [-4.95,-4.14,-.047,.992]:box('Seal',(1.331,y,1.129),(.011,.026,1.724),.004)
 for s in [-1,1]:
  for k in [1.1,2.765]:
   box('Seal',(0,s*(l-.004),k),(1.886,.024,.038),.009)
  line('Piano',[(s*.84,-l-.038,1.138),(s*.741,-l-.04,1.392),(s*.698,-l-.041,1.832)],.012)
elif suv or van:
 h=1.081 if suv else 1.186
 box('Fascia',(0,-1.014 if suv else -1.94,h+.018),(1.688,.35,.073),.03)
 if suv:
  for x in [-.49,0,.49]:
   box('Seat',(x,1.11,1.146),(.456,.172,.452),.061)
   box('Seat',(x,1.128,1.395),(.255,.171,.193),.05)
  box('Fascia',(0,1.757,1.073),(1.683,.943,.079),.021)
  for s in [-1,1]:
   line('Seal',[(s*.978,-.886,1.091),(s*.815,-.324,1.754)],.013)
   line('Steel',[(s*.96,-1.031,1.091),(s*.957,2.153,1.091)],.011)
   line('Piano',[(s*1.017,-2.163,.331),(s*1.015,-1.971,.331)],.032)
   line('Piano',[(s*1.017,1.971,.331),(s*1.015,2.149,.331)],.032)
   box('Piano',(s*1.017,-1.017,.874),(.025,.168,.071),.011)
   for z in [.861,.889]:box('Steel',(s*1.032,-1.018,z),(.009,.12,.009),.003)
  disk('Fascia',-1.011,1.905,.859,.101,.015,32)
  disk('Paint',-1.022,1.905,.859,.093,.011,32)
  for i in range(8):
   z=1.185+.064*i;y=2.356-(z-1.09)*.616
   rod('Steel',(-.671,y+.003,z),(.671,y+.003,z),.0017,6)
 else:
  box('Fascia',(0,-.217,1.625),(1.865,.066,.947),.016)
  for s in [-1,1]:
   box('Seal',(s*(w+.005),-.991,1.204),(.013,1.36,.037),.006)
   box('Fascia',(s*.538,-.523,1.788),(.299,.174,.192),.059)
   line('Seal',[(s*1.033,-1.934,1.186),(s*.963,-1.441,2.08)],.011)
   box('Fascia',(s*1.046,-2.292,.512),(.045,.412,.165),.018)
   box('Orange',(s*1.084,-2.225,.543),(.027,.138,.041),.011)
  for z in [.568,.67]:
   for x in [-.56,.57]:box('Steel',(x,2.791,z),(.078,.026,.032),.006)
 # Continuous curved bumper cheeks and lamp returns.
 for e in [-1,1]:
  group(('Front' if e<0 else 'Rear')+' bumper returns')
  for s in [-1,1]:
   def curve(z,R,y):
    return [(s*(w-R+(R+.018)*sin(i*pi/28)),e*(l-R+(R+.018)*cos(i*pi/28)),z) for i in range(15)]+[(s*(w+.016),e*y,z)]
   top=.54 if e<0 else .445
   grid('Fascia',[curve(z,.177 if suv else .165,l-(.361 if suv else .31)) for z in [.248,top]])
   line('Piano',curve(top,.177 if suv else .165,l-.328),.012)
   if e<0 or suv:
    z=(.89 if suv else .935) if e<0 else .938
    grid('Piano' if e<0 else 'Red',[curve(z+dz,.177 if suv else .165,l-.298) for dz in [-.054,.047]])
    line('Lens' if e<0 else 'Tail',curve(z+.031,.177 if suv else .165,l-.291),.009)
    line('Orange' if e<0 else 'Tail',curve(z-.018,.177 if suv else .165,l-.281)[7:],.011)
else:
 box('Fascia',(0,-1.769,1.963),(2.118,.163,.965),.062)
 group('Cargo weather strips')
 for s in [-1,1]:
  for i in range(18):
   y=-1.389+i*.287
   for z in [.887,3.07]:disk('Steel',s*1.202,y,z,.012,.008,8)
  for y in [-1.466,3.537]:
   box('Orange',(s*1.194,y,2.979),(.028,.12,.046),.012)
  for j in range(3):box('Fascia',(s*1.19,-2.186,1.086-j*.056),(.032,.318,.035),.01)
  for i in range(5):
   x=s*(.209+.171*i)
   box('Orange',(x,-3.395,2.551),(.095,.065,.036),.013)
  for z in [1.092,2.66]:box('Steel',(s*1.042,l+.061,z),(.17,.046,.125),.018)
  box('Seal',(s*.817,l+.054,3.039),(.423,.036,.079),.012)
  box('Tail',(s*.817,l+.083,3.039),(.336,.018,.059),.009)
  rod('Steel',(s*.917,l+.051,1.053),(s*.917,l+.051,2.883),.017)
# Steering wheel on the UK driver's side.
group('Cockpit')
x=-.468 if not heavy else -.613
y=-.903 if suv else -1.572 if van else -4.694 if bus else -3.029
z=1.171 if suv else 1.339 if van else 1.329 if bus else 1.602
line('Seal',[(x+.185*cos(i*pi/16),y+.059*sin(i*pi/16),z+.154*sin(i*pi/16)) for i in range(33)],.017)
box('Fascia',(x,y,z),(.167,.071,.139),.025)
rod('Seal',(x-.168,y,z),(x+.168,y,z),.017)
