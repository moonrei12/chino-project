# The painted band, three slashes and vent relief use one linear RGBA texture
# on the original sheet metal. Both sides share one UV footprint.
import numpy as np
nx,ny=2048,1024
u,v=np.meshgrid((np.arange(nx,dtype='f')+.5)/nx,(np.arange(ny,dtype='f')+.5)/ny)
y=u*2.2-3.75
z=v*1.4+.2
def inside(d):
 return np.clip(.5+750*d,0,1)
def rect(y0,z0,ww,hh,rr):
 dx=np.abs(y-y0)-ww*.5+rr
 dz=np.abs(z-z0)-hh*.5+rr
 return inside(rr-np.hypot(np.maximum(dx,0),np.maximum(dz,0)))
band=rect(-2.531,1.254,1.36,.106,.005)
ink=np.zeros_like(u)
for j in range(3):
 ink=np.maximum(ink,inside(.0195-np.abs(y-(-3.143+.084*j+.0195+.6*(z-1.205))))*inside(.05-np.abs(z-1.255)))
# Three rebated slots with a single continuous upper lip.
vent=rect(-2.074,1.158,.48,.037,.012)
relief=vent*.62
for j in range(3):
 c=1.101-.052*j
 mask=rect(-2.186,c,.318,.035,.009)
 vent=np.maximum(vent,mask)
 relief=np.maximum(relief,mask*(.65+.32*np.tanh((z-c)*176)))
def tex(name,pixels):
 img=bpy.data.images.new(name,nx,ny,alpha=False,float_buffer=False,is_data=True)
 img.colorspace_settings.name='Non-Color'
 img.pixels.foreach_set(np.ascontiguousarray(pixels,dtype='f').ravel())
 img.update();img.filepath_raw=str(D/(name+'.png'));img.file_format='PNG';img.save();img.pack()
 return img
mask=tex('SE1_Cab_Masks',np.stack((band,ink,vent,np.ones_like(u)),axis=-1))
dz,dy=np.gradient(relief,1.4/ny,2.2/nx)
normal=np.stack((dy*.0035,dz*.0035,np.ones_like(u)),axis=-1)
normal/=np.linalg.norm(normal,axis=2,keepdims=True)
normal=tex('SE1_Cab_Normal',np.concatenate((.5+.5*normal,np.ones_like(u[:,:,None])),axis=2))
cabmat=mats['Paint'].copy();cabmat.name='Fleet enamel | UV livery'
tree=cabmat.node_tree
def node(key,x,y):
 nd=tree.nodes.new('ShaderNode'+key);nd.location=(x,y);return nd
def link(a,b):tree.links.new(a,b)
paint=tree.nodes.get('Principled BSDF')
uv=node('UVMap',-1490,-390);uv.uv_map='CabWrap'
def sampler(im,row):
 nd=node('TexImage',-1220,row);nd.image=im;nd.extension='EXTEND';link(uv.outputs[0],nd.inputs[0]);return nd.outputs[0]
maskrgb=node('SeparateColor',-900,-300);link(sampler(mask,-315),maskrgb.inputs[0])
prev=None
for i,hx in enumerate(['182f3e','e8a64e','23272b']):
 nd=node('MixRGB',-700+i*192,-276)
 link(maskrgb.outputs[i],nd.inputs[0])
 if prev is None:nd.inputs[1].default_value=col(colour)
 else:link(prev,nd.inputs[1])
 nd.inputs[2].default_value=col(hx);prev=nd.outputs[0]
link(prev,paint.inputs['Base Color'])
nm=node('NormalMap',-547,-688);nm.uv_map='CabWrap';link(sampler(normal,-700),nm.inputs['Color']);link(nm.outputs[0],paint.inputs['Normal'])
rough=node('MixRGB',-242,-538);link(maskrgb.outputs[2],rough.inputs[0]);link(paint.inputs['Roughness'].links[0].from_socket,rough.inputs[1]);rough.inputs[2].default_value=(.475,.475,.475,1);link(rough.outputs[0],paint.inputs['Roughness'])
count=0
for o in parts['Cab lower'].children:
 if o.type!='MESH' or o.data.materials[0]!=mats['Paint'] or len(o.data.polygons)<100:continue
 m=o.data;m.materials[0]=cabmat;layer=m.uv_layers.new(name='CabWrap')
 for i,lp in enumerate(m.loops):
  x,y,z=m.vertices[lp.vertex_index].co
  layer.data[i].uv=((y+3.75)/2.2,(z-.2)/1.4)
 o['mapped_graphics']='navy strip, ochre slashes, vent slots';count+=1
assert count==1
