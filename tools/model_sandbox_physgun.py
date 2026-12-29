# Blender background authoring. Original Phoria design; Godot-space dimensions.
import bpy, math, pathlib, random
from mathutils import Vector
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
out=pathlib.Path(__file__).resolve().parents[1]/'assets/sandbox'
def mat(name,color,metal,rough):
 m=bpy.data.materials.new(name);m.diffuse_color=(*color,1);m.use_nodes=True;p=m.node_tree.nodes.get('Principled BSDF');p.inputs['Base Color'].default_value=(*color,1);p.inputs['Metallic'].default_value=metal;p.inputs['Roughness'].default_value=rough;return m
ceramic=mat('Ivory polymer · satin',(.81,.84,.86),.22,.38)
black=mat('Graphite anodized',(.025,.032,.039),.54,.29)
steel=mat('Machined steel',(.27,.30,.32),.80,.28)
rubber=mat('Grip elastomer',(.019,.023,.027),0,.84)
# A unique baked UV texture: fine finish, subtle fine-grain wear, charcoal stripe.
im=bpy.data.images.new('Phoria ceramic finish',width=256,height=256,alpha=False)
rng=random.Random(65);pixels=[]
for y in range(256):
 for x in range(256):
  n=rng.uniform(-.022,.022); edge=min(x,255-x,y,255-y);v=max(0,min(1,.94+n-(.06 if edge<3 else 0)))
  if 20<y<26 or 232<y<238:v*=.68
  pixels.extend((v*.98,v*.99,v,1))
im.pixels.foreach_set(pixels);im.pack()
tex=ceramic.node_tree.nodes.new('ShaderNodeTexImage');tex.image=im
ceramic.node_tree.links.new(tex.outputs['Color'],ceramic.node_tree.nodes.get('Principled BSDF').inputs['Base Color'])
def v(p):return (p[0],-p[2],p[1])
def cube(name,at,dim,m,bev=.012,tilt=0):
 bpy.ops.mesh.primitive_cube_add(size=1,location=v(at));o=bpy.context.object;o.name=name;o.dimensions=(dim[0],dim[2],dim[1]);o.rotation_euler[1]=tilt
 bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
 b=o.modifiers.new('Rounded housing edges','BEVEL');b.width=bev;b.segments=3;b.limit_method='ANGLE';b.affect='EDGES'
 w=o.modifiers.new('Weighted normals','WEIGHTED_NORMAL');w.keep_sharp=True
 o.data.materials.append(m);return o
def cyl(name,at,r,depth,m,axis='z'):
 bpy.ops.mesh.primitive_cylinder_add(vertices=24,radius=r,depth=depth,location=v(at))
 o=bpy.context.object;o.name=name
 if axis=='x':o.rotation_euler[1]=math.pi/2
 elif axis=='z':o.rotation_euler[0]=math.pi/2
 b=o.modifiers.new('Machined radius','BEVEL');b.width=min(.004,depth*.18);b.segments=2
 o.modifiers.new('Weighted normals','WEIGHTED_NORMAL');o.data.materials.append(m);return o
for side in [-1,1]:
 cube('Ceramic side fairing', (side*.105,-.009,.007),(.073,.184,.273),ceramic,.028,-side*.15)
 cube('Lower rear fairing',(side*.083,-.056,.135),(.094,.077,.15),ceramic,.025,-side*.19)
 cube('Recessed vent bezel',(side*.143,-.005,.014),(.015,.058,.154),black,.008)
 for i in range(6):cube('Cooling fin',(side*.152,-.004,-.043+i*.023),(.009,.037,.009),steel,.002)
 for z in [-.096,.108]:cyl('Panel fastener',(side*.146,.058,z),.009,.008,steel,'x')
cube('Dorsal reactor bridge',(0,.108,-.033),(.102,.05,.137),black,.017)
cube('Rear grip',(0,-.14,.09),(.081,.197,.09),rubber,.025)
for i in range(5):cube('Grip scallop',(0,-.067-i*.028,.137),(.081,.012,.018),black,.005)
cyl('Barrel ring',(0,0,-.278),.082,.025,steel)
cyl('Muzzle sleeve',(0,0,-.351),.072,.05,black)
bpy.ops.export_scene.gltf(filepath=str(out/'physgun_housing.glb'),export_format='GLB',export_apply=True)
