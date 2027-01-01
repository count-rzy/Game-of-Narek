"""Decimate CC0 Poly Haven rock_09/rock_05 glTF geometry for mobile batches.
Run: blender -b -t 2 -P qa/bake_rock_meshes.py -- /path/to/verified/source
Source geometry only; existing rock-face world-space PBR texture is retained.
"""
import bpy, json, struct, pathlib, sys, bmesh
src=pathlib.Path(sys.argv[sys.argv.index('--')+1])
out=pathlib.Path(__file__).resolve().parents[1]/'project/world/rock_scan_data.gd'
def load(k, target):
 g=json.load(open(src/k/(k+'.gltf')))
 raw=(src/k/(k+'.bin')).read_bytes()
 def accessor(i):
  a=g['accessors'][i];v=g['bufferViews'][a['bufferView']]
  n={'SCALAR':1,'VEC3':3,'VEC2':2}[a['type']]
  fmt={5126:'f',5125:'I',5123:'H'}[a['componentType']]*n
  step=v.get('byteStride',struct.calcsize('<'+fmt)); off=v.get('byteOffset',0)+a.get('byteOffset',0)
  return [struct.unpack_from('<'+fmt,raw,off+j*step) for j in range(a['count'])]
 prim=g['meshes'][0]['primitives'][0]
 pos=accessor(prim['attributes']['POSITION'])
 idx=[x[0] for x in accessor(prim['indices'])]
 mesh=bpy.data.meshes.new(k); mesh.from_pydata(pos,[],[idx[i:i+3] for i in range(0,len(idx),3)]);mesh.update()
 bm=bmesh.new();bm.from_mesh(mesh);bmesh.ops.remove_doubles(bm,verts=list(bm.verts),dist=0.0001);bm.to_mesh(mesh);bm.free()
 obj=bpy.data.objects.new(k,mesh);bpy.context.collection.objects.link(obj);bpy.context.view_layer.objects.active=obj
 mod=obj.modifiers.new('mobile', 'DECIMATE');mod.ratio=target/len(mesh.polygons);mod.use_collapse_triangulate=True
 bpy.ops.object.modifier_apply(modifier=mod.name)
 mesh=obj.data;mesh.update()
 vs=[v.co.copy() for v in mesh.vertices]
 bounds=[(min(v[j] for v in vs),max(v[j] for v in vs)) for j in range(3)]
 midx=sum(bounds[0])/2;midz=sum(bounds[2])/2;floor=bounds[1][0]
 r=max(bounds[0][1]-bounds[0][0],bounds[2][1]-bounds[2][0])/2; h=bounds[1][1]-floor
 # Bake normalized coordinate mesh, then recalc normals after scaling.
 for v in mesh.vertices:v.co=((v.co.x-midx)/r,(v.co.y-floor)/h,(v.co.z-midz)/r)
 mesh.update()
 def vec(v):return 'Vector3('+','.join(format(float(f),'.6f') for f in v)+')'
 coords=','.join(vec(v.co) for v in mesh.vertices); normals=','.join(vec(v.normal) for v in mesh.vertices)
 mesh.calc_loop_triangles()
 inds=','.join(str(i) for f in mesh.loop_triangles for i in (f.vertices[0],f.vertices[2],f.vertices[1]))
 print(k,len(mesh.vertices),len(mesh.loop_triangles))
 return '['+'['+coords+'],['+normals+'],['+inds+']]'
out.write_text('extends RefCounted\n## Auto-generated mobile meshes from CC0 Poly Haven rock_09 and rock_05.\nconst MESHES = ['+','.join(load(k,n) for k,n in [('rock_09',350),('rock_05',550)])+']\n')
