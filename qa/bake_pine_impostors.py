"""Render two authentic silhouettes of CC0 Poly Haven Pine Sapling Small.
Run: blender -b -t 4 -P qa/bake_pine_impostors.py -- SOURCE.gltf OUTPUT_DIR
CPU Cycles; transparent background, fixed orthographic scale, diffuse lighting.
"""
import bpy, sys, pathlib
from mathutils import Vector
source,out=sys.argv[sys.argv.index('--')+1:]
out=pathlib.Path(out);out.mkdir(parents=True,exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=source)
objs=[o for o in bpy.context.scene.objects if o.type=='MESH']
print('PINES',[(o.name,tuple(o.dimensions)) for o in objs],flush=True)
scene=bpy.context.scene
scene.render.engine='CYCLES'
scene.cycles.device='CPU';scene.cycles.samples=32;scene.cycles.use_denoising=False
scene.render.resolution_x=512;scene.render.resolution_y=1024;scene.render.resolution_percentage=100
scene.render.film_transparent=True;scene.render.image_settings.file_format='PNG';scene.render.image_settings.color_mode='RGBA'
scene.world=bpy.data.worlds.new('Diffuse daylight');scene.world.use_nodes=True
scene.world.node_tree.nodes['Background'].inputs['Color'].default_value=(0.65,0.68,0.74,1)
scene.world.node_tree.nodes['Background'].inputs['Strength'].default_value=0.85
scene.view_settings.view_transform='Standard'
cam=bpy.data.objects.new('Camera',bpy.data.cameras.new('Camera'))
scene.collection.objects.link(cam);scene.camera=cam;cam.data.type='ORTHO';cam.data.clip_end=100
for i,obj in enumerate(objs[:2]):
 for o in objs:o.hide_render=o!=obj
 points=[obj.matrix_world@Vector(v) for v in obj.bound_box]
 mins=Vector([min(v[j] for v in points) for j in range(3)])
 maxs=Vector([max(v[j] for v in points) for j in range(3)])
 center=(mins+maxs)/2
 h=maxs.z-mins.z
 width=max(maxs.x-mins.x,maxs.y-mins.y)
 cam.data.ortho_scale=max(h*1.055,width*2.08)
 cam.location=center+Vector((0.52 if i else -0.62,-3.0,0.13))*max(h,1)
 cam.rotation_euler=(center-cam.location).to_track_quat('-Z','Y').to_euler()
 scene.render.filepath=str(out/f'pine_{i}.png');bpy.ops.render.render(write_still=True)
# The PNGs are combined by qa/pack_real_foliage.py into a padded mobile atlas.
