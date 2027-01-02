"""Original workshop equipment, generated as editable Blender geometry in metres.
Run: blender -b -t 2 --python qa/workshop_props.py
Exports a static, material-batched GLB. No borrowed game models."""
import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from math import sin, cos, pi, tau, sqrt
from pathlib import Path
import random
ROOT=Path(__file__).resolve().parent.parent
OUT=ROOT/'project/art/garage'
bpy.ops.wm.read_factory_settings(use_empty=True)
scene=bpy.context.scene
scene.unit_settings.system='METRIC'
rng=random.Random(8104)
groups={}
def point(p): return Vector((p[0],-p[2],p[1]))
def color(hex):
    return tuple(((x/255+.055)/1.055)**2.4 if x>10 else x/3294.6 for x in bytes.fromhex(hex))+(1,)
def mat(name, hex, metallic, rough):
    m=bpy.data.materials.new(name);m.diffuse_color=color(hex);m.use_nodes=True
    bs=m.node_tree.nodes.get('Principled BSDF');bs.inputs['Base Color'].default_value=color(hex);bs.inputs['Metallic'].default_value=metallic;bs.inputs['Roughness'].default_value=rough
    groups[m]=[];return m
steel=mat('Weathered steel','475357',.68,.61)
machined=mat('Machined steel','8d9698',.8,.31)
black=mat('Blackened metal','232827',.65,.67)
blue=mat('Lift powder coat','344c58',.24,.53)
red=mat('Service red enamel','904437',.27,.54)
yellow=mat('Safety ochre','b79946',.12,.62)
rubber=mat('Rubber and grip','252a2b',.0,.86)
tyres=mat('Tyre casing','282929',0,.92)
plastic=mat('Moulded HDPE','58635a',0,.69)
ivory=mat('Paper and paint','c0baa4',0,.84)
wood=mat('Worn phenolic top','655a48',0,.87)
cardboard=mat('Kraft carton','8a7659',0,.92)
tape=mat('Packing tape','a59468',.0,.68)
green=mat('Fluid can teal','44646b',.25,.68)
def own(obj,m,name):
    obj.name=name;obj.data.materials.append(m);groups[m].append(obj);return obj
def activate(o):
    bpy.ops.object.select_all(action='DESELECT');o.select_set(True);bpy.context.view_layer.objects.active=o
def bevel(o,w=.008,seg=2):
    if not w:return
    activate(o)
    mod=o.modifiers.new('Rolled manufactured edges','BEVEL');mod.width=w;mod.segments=seg;mod.limit_method='ANGLE'
    bpy.ops.object.modifier_apply(modifier=mod.name)
    norm=o.modifiers.new('Weighted corner normals','WEIGHTED_NORMAL');norm.keep_sharp=True
    bpy.ops.object.modifier_apply(modifier=norm.name)
def box(name,p,size,m,b=.008,rz=0):
    bpy.ops.mesh.primitive_cube_add(size=1,location=point(p))
    o=own(bpy.context.object,m,name);o.dimensions=(size[0],size[2],size[1]);activate(o);bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    bevel(o,b,2 if b>.018 else 1);o.rotation_euler.z=rz;return o
def cyl(name,p,axis,rad,depth,m,n=20,rad2=None,b=.002):
    bpy.ops.mesh.primitive_cone_add(vertices=n,radius1=rad,radius2=rad if rad2 is None else rad2,depth=depth,location=point(p))
    o=own(bpy.context.object,m,name);o.rotation_mode='QUATERNION';o.rotation_quaternion=Vector((0,0,1)).rotation_difference(point(axis).normalized())
    for f in o.data.polygons:f.use_smooth=len(f.vertices)==4
    bevel(o,b if rad>=.045 and depth>=.04 else 0,1);return o
def rod(name,a,b,r,m,n=12):
    a,b=Vector(a),Vector(b);return cyl(name,(a+b)/2,b-a,r,(b-a).length,m,n,b=0)
def beam(name,a,b,w,d,m,bv=.006):
    a,b=Vector(a),Vector(b);o=box(name,(a+b)/2,(w,(b-a).length,d),m,bv)
    o.rotation_mode='QUATERNION';o.rotation_quaternion=Vector((0,0,1)).rotation_difference(point(b-a).normalized());return o
def poly(name,xy,z,th,m,b=.003):
    # XY silhouette extruded along Godot Z; shape edges have bevels, not paper-thin sprites.
    N=len(xy);verts=[point((x,y,z+sign*th/2)) for sign in [-1,1] for x,y in xy]
    faces=[tuple(reversed(range(N))),tuple(range(N,2*N))]+[(i,(i+1)%N,(i+1)%N+N,i+N) for i in range(N)]
    mesh=bpy.data.meshes.new(name);mesh.from_pydata(verts,[],faces);mesh.update()
    o=bpy.data.objects.new(name,mesh);scene.collection.objects.link(o);own(o,m,name)
    activate(o);bpy.ops.object.mode_set(mode='EDIT');bpy.ops.mesh.select_all(action='SELECT');bpy.ops.mesh.normals_make_consistent(inside=False);bpy.ops.object.mode_set(mode='OBJECT')
    bevel(o,b,2);return o
def ring(name,p,axis,r,inner,depth,m,n=32):
    return lathe(name,p,axis,[(-.5,inner,0),(-.5,r,0),(.5,r,0),(.5,inner,0)],depth,m,n,False)
def lathe(name,p,axis,profile,width,m,n=40,uv=False):
    axis=Vector(axis).normalized();a=axis.cross(Vector((0,1,0)) if abs(axis.y)<.98 else Vector((0,0,1))).normalized();b=axis.cross(a)
    verts=[];faces=[];tex=[]
    for x,r,v in profile:
        for i in range(n+1):
            q=tau*i/n;verts.append(point(Vector(p)+axis*x*width+(a*cos(q)+b*sin(q))*r));tex.append((1-2*i/n,v))
    for j in range(len(profile)):
        k=(j+1)%len(profile)
        for i in range(n):faces.append((j*(n+1)+i,k*(n+1)+i,k*(n+1)+i+1,j*(n+1)+i+1))
    mesh=bpy.data.meshes.new(name);mesh.from_pydata(verts,[],faces);mesh.update()
    if uv:
        layer=mesh.uv_layers.new(name='Casing')
        for loop in mesh.loops:layer.data[loop.index].uv=tex[loop.vertex_index]
    o=bpy.data.objects.new(name,mesh);scene.collection.objects.link(o);own(o,m,name)
    for f in mesh.polygons:f.use_smooth=True
    activate(o);bpy.ops.object.mode_set(mode='EDIT');bpy.ops.mesh.select_all(action='SELECT');bpy.ops.mesh.normals_make_consistent(inside=False);bpy.ops.object.mode_set(mode='OBJECT')
    return o
def bolt(p,axis=(0,1,0),r=.025):
    cyl('Hex bolt',p,axis,r,.023,machined,6,b=.001)
def wrench(x,y,l,angle=0):
    # Forged I-profile shaft with shaped open jaw and offset boxed ring.
    z=-4.645
    def tr(dx,dy):
        return (x+dx*cos(angle)-dy*sin(angle),y+dx*sin(angle)+dy*cos(angle))
    def p(dx,dy):return (*tr(dx,dy),z)
    a=tr(0,0)
    ring('Forged ring wrench',(*a,z),(0,0,1),l*.125,l*.070,.025,machined,24)
    coords=[(-.044*l,-.06*l),(-.065*l,-.31*l),(-.043*l,-.72*l),(-.12*l,-.82*l),(-.127*l,-.95*l),(-.065*l,-l),(-.044*l,-.92*l),(-.043*l,-.85*l),(.043*l,-.85*l),(.044*l,-.92*l),(.065*l,-l),(.127*l,-.95*l),(.12*l,-.82*l),(.043*l,-.72*l),(.065*l,-.31*l),(.044*l,-.06*l)]
    poly('Forged shaft and open end',[tr(a,b) for a,b in coords],z,.026,machined,.003)
    beam('Recess in wrench grip',(*tr(0,-.24*l),z+.013),(*tr(0,-.66*l),z+.013),.041*l,.003,steel,.001)
    rod('Peg hook',(x,y+.055,z-.055),(x,y,z+.033),.009,black,8)
def screwdriver(x,y,z,length,handle):
    cyl('Screwdriver shaft',(x,y-length*.34,z),(0,1,0),.01,length*.68,machined,12,b=.0005)
    lathe('Moulded screwdriver handle',(x,y-length*.84,z),(0,1,0),[(-.5,.026,0),(-.39,.038,0),(-.15,.042,0),(.2,.039,0),(.41,.031,0),(.5,.017,0),(.47,.013,0),(-.47,.013,0)],length*.43,handle,16)
    for d in [-.01,.025,.06]:cyl('Grip ring',(x,y-length*.84+d,z),(0,1,0),.039,.013,rubber,16,b=.002)
# 3 m roller toolbox, asymmetric drawers, manufactured stamping and casters.
bx=-4.73;bz=-4.37
box('Tool cabinet carcass',(bx,.54,bz),(2.84,.89,.83),black,.025)
box('Recessed toe plate',(bx,.13,bz),(2.54,.17,.69),steel,.009)
for xx in [-1.20,1.20]:
  for zz in [-.30,.30]:
    cyl('Cabinet caster',(bx+xx,.09,bz+zz),(1,0,0),.083,.068,rubber,20)
    cyl('Caster axle',(bx+xx,.09,bz+zz),(1,0,0),.035,.084,machined,12)
for side in [-1,1]:
  x=bx+side*.725
  levels=[.28,.44,.59,.73,.85] if side<0 else [.31,.53,.69,.84]
  heights=[.13,.13,.13,.11,.10] if side<0 else [.18,.20,.11,.11]
  for j,(yy,h) in enumerate(zip(levels,heights)):
    opened = side<0 and j==4
    face = bz+(.31 if opened else 0)
    if opened:
        # A dark liner, two low sides and the ends of a socket set inside.
        box('Drawer liner',(x,yy-.042,bz+.565),(1.36,.015,.335),black,.003)
        for dx in [-.67,.67]:
            box('Slide rail',(x+dx,yy,bz+.565),(.018,.09,.33),steel,.003)
        for i in range(6):
            cyl('Bit socket',(x-.47+i*.102,yy,bz+.619),(0,1,0),.031,.075,machined,10)
    box('Recessed folded drawer',(x,yy,face+.425),(1.39,h,.080),red,.013)
    box('Brushed handle extrusion',(x,yy+h*.27,face+.485),(1.16,.035,.045),machined,.008)
    for dx in [-.52,.52]:box('Handle end cap',(x+dx,yy+h*.27,face+.489),(.055,.039,.055),black,.005)
    if j==0:box('Drawer ID tag',(x+.45,yy-.025,face+.469),(.12,.026,.008),ivory,.002)
box('Rolled bench lip',(bx,.995,bz),(3.01,.083,.97),steel,.015)
box('Phenolic bench counter',(bx,1.047,bz), (3.04,.047,.99),wood,.008)
# Pegboard folded edges and actual inset perforation dark riveted grids.
box('Perforated panel',(bx,1.67,-4.793),(2.91,1.10,.065),steel,.012)
for y in [1.12,2.22]:box('Panel rolled channel',(bx,y,-4.75),(2.98,.04,.072),black,.006)
for x in [bx-1.47,bx+1.47]:box('Panel rolled edge',(x,1.67,-4.75),(.045,1.13,.072),black,.006)
# Omit costly individual circles: shallow hexagonal dark holes cut visibly into face.
# Populate only visible area with original geometry; each hole is a flat hexagon.
verts=[];faces=[]
for i in range(32):
 for j in range(11):
    x=bx-1.34+i*.086;y=1.22+j*.086;k=len(verts)
    verts.extend(point((x+.009*cos(tau*n/6),y+.009*sin(tau*n/6),-4.756)) for n in range(6));faces.append(tuple(range(k,k+6)))
mesh=bpy.data.meshes.new('Peg perforations');mesh.from_pydata(verts,[],faces);mesh.update();obj=bpy.data.objects.new('Peg perforations',mesh);scene.collection.objects.link(obj);own(obj,black,'Peg perforations')
for x,y,l,a in [(bx-1.12,2.04,.45,-.28),(bx-.87,1.99,.35,.28),(bx-.64,2.04,.52,.06),(bx-.38,1.92,.31,-.26),(bx-.13,2.02,.49,.32)]:wrench(x,y,l,a)
# Ratchet, extensions, combination pliers, striking tools instead of repeated identical wrenches.
rod('Ratchet knurled body',(bx+.24,1.53,-4.638),(bx+.29,1.96,-4.638),.019,machined,16)
cyl('Ratchet pear head',(bx+.29,1.99,-4.635),(0,0,1),.055,.045,machined,24)
cyl('Reversing lever',(bx+.29,1.99,-4.605),(0,0,1),.024,.015,black,12)
for s in [-1,1]:
 beam('Pliers curved handle',(bx+.54+s*.018,1.73,-4.64),(bx+.54+s*.092,1.43,-4.63),.035,.035,red,.012)
 beam('Pliers jaw',(bx+.54+s*.012,1.76,-4.64),(bx+.54+s*.041,1.94,-4.64),.035,.025,machined,.006)
cyl('Pliers hinge',(bx+.54,1.76,-4.618),(0,0,1),.029,.016,machined,18)
screwdriver(bx+.83,2.03,-4.64,.32,red)
screwdriver(bx+1.02,2.05,-4.63,.43,yellow)
screwdriver(bx+1.20,1.97,-4.65,.27,green)
# Socket rail with open hex bores and stepped walls, staggered resting tools.
box('Socket holder',(bx-.57,1.102,-4.57),(1.20,.033,.14),black,.005)
for i in range(9):
 r=.029+i*.0033;h=.067+i*.008
 ring('Hollow deep socket',(bx-1.12+i*.131,1.12+h/2,-4.56),(0,1,0),r,r*.65,h,machined,12)
# Bench vise, genuine screw and movable jaw, plus impact wrench off to the right.
v=(bx-1.03,1.07,-4.1)
cyl('Swivel vise base',(v[0],1.1,v[2]),(0,1,0),.16,.065,machined,24)
box('Cast fixed vise',(v[0]-.06,1.23,v[2]),(.18,.27,.29),blue,.035)
box('Cast moving jaw',(v[0]+.13,1.25,v[2]),(.15,.23,.28),blue,.025)
for dx in [.017,.061]:box('Steel jaw insert',(v[0]+dx,1.36,v[2]),(.028,.09,.27),machined,.007)
rod('Lead screw',(v[0]+.17,1.19,v[2]),(v[0]+.30,1.19,v[2]),.03,machined)
rod('Tommy bar',(v[0]+.29,1.19,v[2]-.13),(v[0]+.29,1.19,v[2]+.13),.018,machined)
# Battery impact gun silhouette, side profile with metal drive/vent details
x=bx+.14;z=-4.10
poly('Impact wrench housing',[(x-.13,1.17),(x+.02,1.16),(x+.12,1.25),(x+.08,1.31),(x-.21,1.31),(x-.24,1.24),(x-.22,1.20)],z,.13,red,.017)
beam('Impact rubber grip',(x-.01,1.19,z),(x+.075,1.08,z),.082,.095,rubber,.015)
box('Impact battery',(x+.075,1.084,z),(.17,.065,.17),black,.014)
cyl('Impact square drive',(x-.26,1.25,z),(1,0,0),.04,.09,machined,12)
for i in range(4):box('Impact cooling slot',(x-.10+i*.03,1.26,z+.071),(.012,.059,.009),black,.001)
# Irregular collection of cans, jug shoulders, caps and labels.
def jug(x,z,w,h,m):
    y=1.07
    box('Rounded fluid bottle',(x,y+h*.42,z),(w,h*.78,w*.58),m,min(w*.18,.024))
    cyl('Moulded shoulder',(x,y+h*.79,z),(0,1,0),w*.40,h*.16,m,20,rad2=w*.24,b=.006)
    cyl('Screw cap',(x,y+h*.94,z),(0,1,0),w*.27,h*.13,rubber,20,b=.003)
    box('Oil label',(x,y+h*.42,z+w*.304),(w*.77,h*.34,.004),ivory,.002)
    box('Oil label stripe',(x,y+h*.35,z+w*.315),(w*.62,h*.055,.004),yellow,.001)
for x,z,w,h,m in [(bx+.55,-4.57,.19,.34,plastic),(bx+.84,-4.45,.15,.28,green),(bx+1.12,-4.58,.18,.38,blue)]:jug(x,z,w,h,m)
for x,z,h,m in [(bx-.27,-4.10,.31,green),(bx+.42,-4.17,.22,red)]:
 cyl('Aerosol can',(x,1.07+h*.44,z),(0,1,0),.052,h*.88,m,24)
 cyl('Aerosol neck',(x,1.07+h*.91,z),(0,1,0),.038,h*.08,machined,20,rad2=.025)
 cyl('Aerosol button',(x,1.07+h*.99,z),(0,1,0),.024,.038,rubber,16)
# Upper storage cabinets with realistic panel bevels, hinge cuts, inconsistent doors.
box('Wall cabinet case',(bx,2.46,-4.63),(2.95,.41,.46),black,.018)
for i,w in enumerate([.83,.94,1.03]):
 x=bx-1.00+i*.97
 box('Formed steel door',(x,2.46,-4.381),(w,.36,.05),blue,.014)
 box('Brushed cabinet grip',(x,2.34,-4.34),(.32,.025,.035),machined,.006)
 for yy in [2.32,2.60]:box('Cabinet hinge',(x-w*.47,yy,-4.35),(.033,.06,.027),steel,.004)
# Lift towers: gussets / U channels / carriage rollers / cylinders / locks / stowed arms.
for side in [-1,1]:
 x=side*3.15;z=-3.24
 box('Chamfered hoist footplate',(x,.045,z),(.73,.09,.83),black,.024)
 for xx in [-.26,.26]:
  for zz in [-.30,.30]:
   cyl('Anchor washer',(x+xx,.098,z+zz),(0,1,0),.052,.018,machined,18)
   bolt((x+xx,.122,z+zz),r=.033)
 # Open C-section rather than a solid rectangular pillar. Recessed shiny rod.
 box('Lift C-channel web',(x,1.62,z-.14),(.34,3.11,.12),blue,.018)
 for xx in [-.15,.15]:
  box('Lift C-channel flange',(x+xx,1.62,z+.02),(.068,3.11,.32),blue,.012)
  box('Wear rail',(x+xx*.70,1.61,z+.16),(.043,2.88,.062),machined,.008)
  poly('Welded base gusset',[(x+xx*.87,.09),(x+xx*.87,.45),(x+xx*2.07,.09)],z-.10,.11,blue,.008)
 box('Lift cast head',(x,3.16,z),(.43,.17,.43),blue,.025)
 box('Carriage slide',(x,.65,z+.14),(.25,.68,.19),black,.014)
 for xx in [-.09,.09]:
  cyl('Carriage roller',(x+xx,.88,z+.24),(0,0,1),.065,.041,machined,20)
  cyl('Carriage roller',(x+xx,.39,z+.24),(0,0,1),.052,.041,machined,20)
 cyl('Hoist hydraulic barrel',(x,1.32,z-.027),(0,1,0),.054,1.28,steel,20)
 cyl('Hydraulic polished rod',(x,2.41,z-.027),(0,1,0),.029,.91,machined,20)
 for j in range(13):box('Indexed mechanical lock teeth',(x+side*.062,1.06+j*.115,z+.07),(.045,.045,.062),steel,.003)
 box('Lift caution label',(x+side*.15,.28,z+.185),(.053,.31,.009),yellow,.002)
 # Hinged telescoping arms stowed behind column; visible rubber saddle.
 for offset in [-.12,.12]:
  a=(x+offset,.18,z+.06);b=(x+side*.30+offset,.18,z-.67);c=(x+side*.36+offset,.19,z-1.02)
  beam('Hoist outer telescoping arm',a,b,.13,.095,blue,.012)
  beam('Hoist inner arm',b,c,.086,.065,steel,.008)
  cyl('Swivel rubber saddle',(c[0],.25,c[2]),(0,1,0),.085,.052,rubber,24)
  bolt((a[0],.25,a[2]),r=.034)
 for y in [1.03,1.19,2.92]:bolt((x,.0+y,z+.19),(0,0,1),.015)
 # Hose follows outer column and goes to pump.
 pts=[(x+side*.21,2.93,z-.08),(x+side*.29,2.65,z-.13),(x+side*.29,1.75,z-.10),(x+side*.27,.88,z-.03),(x+side*.18,.65,z+.11)]
 for a,b in zip(pts,pts[1:]):rod('Hydraulic hose',a,b,.018,rubber,12)
# Compact actual pump, reservoir, electric motor cooling fins and controls.
x=3.49;z=-3.35
box('Pump reservoir',(x,1.23,z),(.25,.48,.29),black,.027)
cyl('Pump induction motor',(x,1.66,z),(0,1,0),.102,.29,steel,24)
for j in range(6):cyl('Motor cooling fin',(x,1.54+j*.045,z),(0,1,0),.116,.017,steel,20,b=.001)
box('Lift control panel',(x,1.50,z+.18),(.14,.17,.07),blue,.011)
cyl('Emergency stop',(x,1.54,z+.23),(0,0,1),.036,.035,red,16)
cyl('Raise control',(x,1.46,z+.23),(0,0,1),.018,.018,yellow,12)
# Trolley jack, radiator-like stamped side rails, articulating lift arm and cup saddle.
jx=-4.04;jz=-2.83
for side in [-1,1]:
 poly('Jack formed side rail',[(jx+side*.13-.035,.075),(jx+side*.13+.035,.075),(jx+side*.13+.035,.155),(jx+side*.13-.035,.155)],jz,.71,red,.012)
 # Wheel brackets, accessible shafts.
 for dz,r in [(-.27,.066),(.25,.051)]:
  cyl('Jack wheel',(jx+side*.16,r,jz+dz),(1,0,0),r,.073,rubber,24)
  cyl('Jack wheel hub',(jx+side*.201,r,jz+dz),(1,0,0),r*.53,.016,machined,14)
box('Jack chassis crossmember',(jx,.13,jz+.24),(.30,.08,.13),black,.012)
box('Jack front crossmember',(jx,.105,jz-.29),(.28,.06,.10),steel,.009)
beam('Jack articulated steel arm',(jx,.135,jz+.24),(jx,.29,jz-.23),.14,.085,black,.018)
cyl('Jack saddle',(jx,.31,jz-.24),(0,1,0),.105,.044,machined,28)
cyl('Jack saddle rubber pad',(jx,.345,jz-.24),(0,1,0),.092,.032,rubber,28)
for xx in [-.048,0,.048]:box('Rubber saddle rib',(jx+xx,.365,jz-.24),(.017,.009,.12),rubber,.002)
rod('Jack hydraulic ram',(jx,.13,jz+.22),(jx,.23,jz-.05),.038,steel,18)
rod('Jack hydraulic piston',(jx,.23,jz-.05),(jx,.25,jz-.18),.021,machined,16)
rod('Jack operating handle',(jx,.16,jz+.25),(jx-.09,1.00,jz+.55),.024,machined,18)
rod('Jack handle grip',(jx-.09,1.0,jz+.55),(jx-.12,1.23,jz+.63),.033,rubber,18)
# Real shelves, perforated rolled uprights and shelf braces, varied boxes.
rx=4.83;rz=-4.30
for xx in [-1.33,1.33]:
 for zz in [-.43,.43]:
  box('Rack roll-formed upright',(rx+xx,1.52,rz+zz),(.092,3.04,.09),steel,.009)
  box('Rack anchor plate',(rx+xx,.039,rz+zz),(.19,.064,.18),black,.009)
  bolt((rx+xx,.084,rz+zz),r=.025)
  for yy in [.43,.74,1.05,1.36,1.67,1.98,2.29,2.60,2.91]:box('Rack mounting keyhole',(rx+xx,yy,rz+zz+.050),(.025,.049,.006),black,.003)
 beam('Rack diagonal brace',(rx+xx,.20,rz-.40),(rx+xx,2.87,rz+.40),.05,.05,black,.004)
for y in [.20,1.24,2.32,2.94]:
 box('Rack steel shelf',(rx,y,rz),(2.76,.065,.88),steel,.009)
 box('Rack channel flange',(rx,y-.018,rz+.46),(2.75,.11,.048),steel,.012)
 for xx in [-1.21,1.21]:bolt((rx+xx,y,rz+.491),(0,0,1),.021)
# True pneumatic casing: real curved bead, shoulder profile, seamless smooth shading.
# UV corresponds to the repository-authored KX81 touring casing textures.
def tyre(p,axis,r,w,segments=36):
 prof=[(-.48,.64*r,.02),(-.50,.71*r,.05),(-.49,.82*r,.10),(-.43,.92*r,.17),(-.31,.986*r,.25),(-.17,r,.37),(0,r,.50),(.17,r,.63),(.31,.986*r,.75),(.43,.92*r,.83),(.49,.82*r,.90),(.50,.71*r,.95),(.48,.64*r,.98),(.37,.62*r,.98),(-.37,.62*r,.02)]
 return lathe('Smooth hollow radial tyre',p,axis,prof,w,tyres,segments,True)
for row,items in enumerate([[( -1.07,.37,.25,0.08),(-.66,.37,.24,-.06),(-.29,.40,.28,.07),(.14,.35,.24,-.09),(.55,.39,.28,.04),(.99,.36,.24,.17)],
[( -1.11,.34,.24,.07),(-.70,.39,.26,.13),(-.27,.40,.27,-.03),(.21,.36,.24,.08),(.69,.37,.28,-.12), (1.05,.34,.23,.22)]]):
 for i,(dx,r,w,a) in enumerate(items):tyre((rx+dx,.238+row*1.04+r,rz+(.035*sin(i*2))), (cos(a),.04*sin(i),sin(a)),r,w,24)
# Loose spares lean at contrasting angles, one mounted wheel with shallow steel centre.
tyre((3.77,.125,-2.24),(0,1,0),.415,.245)
tyre((7.15,.37,-4.55),(-.28,.11,.95),.365,.218)
ring('Spare steel wheel rim',(7.15,.37,-4.55),(-.28,.11,.95),.244,.105,.15,steel,36)
cyl('Spare centre',(7.15,.37,-4.55),(-.28,.11,.95),.115,.09,steel,24)
for i in range(5):
 a=tau*i/5; cyl('Wheel lug',(7.15+.065*cos(a),.37+.065*sin(a),-4.462),(0,0,1),.016,.022,machined,10)
# Asymmetric cardboard folds / tape seams / front label; no toy uniform cube repetition.
for dx,w,h,d in [(-.86,.59,.34,.65),(-.18,.64,.47,.66),(.62,.72,.28,.59),(1.07,.32,.19,.45)]:
 x=rx+dx;y=2.36+h/2;z=rz-.02
 box('Kraft shipping carton',(x,y,z),(w,h,d),cardboard,.009)
 box('Top carton seam',(x,y+h*.5+.004,z),(.014,.007,d*.97),black,.001)
 box('Packing tape over seam',(x,y+h*.5+.01,z),(.055,.008,d*.97),tape,.002)
 box('Tape folded over front',(x,y+h*.36,z+d*.5+.003),(.055,h*.25,.009),tape,.002)
 box('Shipping label',(x+w*.22,y-.02,z+d*.5+.009),(w*.30,.105,.006),ivory,.001)
 for k in range(4):box('Printed barcode line',(x+w*.22-.046+k*.028,y-.018,z+d*.5+.013),(.008,.060,.004),black,.0004)
# A curled cloth with the free end hanging off the front of the counter,
# enamel mug with a rolled rim, and a small tea stain below the lip.
mx=-3.68
lathe('Enamel mug',(mx,1.143,-4.12),(0,1,0),
      [(-.5,.001,0),(-.5,.054,0),(-.44,.065,0),(.48,.067,0),
       (.5,.062,0),(-.40,.059,0),(-.43,.001,0)],.144,ivory,24)
ring('Enamel rim',(mx,1.215,-4.12),(0,1,0),.069,.062,.009,green,24)
cyl('Tea',(mx,1.19,-4.12),(0,1,0),.061,.002,wood,20,b=0)
def hose(label,points,r,m,sides):
    # Sweep connected rings along the polyline, using a parallel-transport frame.
    path=list(map(Vector,points))
    verts=[];faces=[]
    a=Vector((0,1,0))
    for j,p in enumerate(path):
        tangent=(path[min(j+1,len(path)-1)]-path[max(j-1,0)]).normalized()
        if abs(tangent.dot(a))>.999: a=Vector((1,0,0))
        b=tangent.cross(a).normalized();a=b.cross(tangent)
        for i in range(sides):
            angle=tau*i/sides
            verts.append(point(p+r*(a*cos(angle)+b*sin(angle))))
            if j:
                k=(j-1)*sides+i;h=(j-1)*sides+(i+1)%sides
                faces.append((k,h,h+sides,k+sides))
    mesh=bpy.data.meshes.new(label);mesh.from_pydata(verts,[],faces);mesh.update()
    o=bpy.data.objects.new(label,mesh);scene.collection.objects.link(o);own(o,m,label)
    for f in mesh.polygons:f.use_smooth=True
hose('Mug handle',[(mx+.055+.055*sin(pi*i/12),1.141+.045*cos(pi*i/12),-4.12) for i in range(13)],.010,ivory,8)
verts=[];faces=[]
for j in range(19):
    for i in range(13):
        u=i/12;v=j/18
        ripple=.008*sin(17*u+3*v)+.004*sin(37*u-4*v)+.014
        x=-5.36+.421*u+.102*v+.007*sin(v*10)
        z=-4.26+.56*v+.026*sin(u*6)
        fold=max(0,z+3.91)
        y=1.071+ripple-fold
        if fold>0:y-=.012*sin(8*u)
        verts.append(point((x,y,min(z,-3.884)+ripple*min(fold*24,1))))
        if i and j:
            k=len(verts)-1;faces.append((k-14,k-1,k,k-13))
mesh=bpy.data.meshes.new('Shop rag');mesh.from_pydata(verts,[],faces);mesh.update()
o=bpy.data.objects.new('Shop rag',mesh);scene.collection.objects.link(o);own(o,green,'Shop rag')
for f in mesh.polygons:f.use_smooth=True
# From under the bench, around the jack to a floor socket outside the car sweep.
guide=[(-5.3,-3.87),(-5.21,-3.14),(-4.71,-2.88),(-4.42,-2.20),(-3.6,-1.84),
       (-2.91,-1.99),(-2.68,-1.59),(-3.03,-1.37),(-3.35,-1.64),(-2.97,-1.95),
       (-2.43,-1.95),(-2.13,-2.32),(-2.01,-2.59)]
path=[]
for k in range(len(guide)-1):
    a,b,c,d=[Vector(guide[max(0,min(len(guide)-1,j))]) for j in (k-1,k,k+1,k+2)]
    for i in range(6):
        t=i/6
        x,z=.5*(2*b+(c-a)*t+(2*a-5*b+4*c-d)*t*t+(3*(b-c)+d-a)*t**3)
        height=.016+max(0,min(1,(-3.10-z)*10))*.027+.031*max(0,1-abs(k+t-9.2)*1.7)
        path.append((x,height,z))
hose('Trailing extension cable',path,.014,yellow,7)
box('Extension socket',(-2.01,.04,-2.65),(.115,.079,.267),black,.014,-.24)
for dz in [-.061,.061]:
    cyl('Socket recess',(-2.01+dz*.24,.081,-2.65+dz),(0,1,0),.037,.005,steel,12,b=0)
# Batch by material to keep draw calls bounded regardless of object count.
triangles=0
for material,objects in groups.items():
 if not objects:continue
 bpy.ops.object.select_all(action='DESELECT')
 for obj in objects:obj.select_set(True)
 bpy.context.view_layer.objects.active=objects[0]
 bpy.ops.object.join()
 obj=bpy.context.object;obj.name=material.name
 activate(obj);bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
 obj.data.calc_loop_triangles();triangles+=len(obj.data.loop_triangles)
 print('PROP_BATCH',obj.name,len(obj.data.loop_triangles))
print('PROP_BUDGET',len(groups),triangles)
# Short-range hemispherical ambient visibility, stored per vertex. Joined meshes
# now share world coordinates, so each ray also sees neighbouring objects.
verts=[];faces=[]
for o in scene.objects:
    offset=len(verts)
    verts.extend(v.co.copy() for v in o.data.vertices)
    faces.extend(tuple(offset+i for i in tri.vertices) for tri in o.data.loop_triangles)
tree=BVHTree.FromPolygons(verts,faces,all_triangles=True)
samples=20
for o in scene.objects:
    if o.data.materials[0]==tyres:continue  # Uses the existing textured tyre shader.
    colors=o.data.color_attributes.new(name='Visibility',type='BYTE_COLOR',domain='POINT')
    for v in o.data.vertices:
        n=v.normal
        u=n.orthogonal().normalized();w=n.cross(u)
        origin=v.co+n*.003
        dim=0
        phase=rng.random()*tau
        for i in range(samples):
            a=phase+i*2.399963
            t=(i+.5)/samples
            direction=n*sqrt(t)+(u*cos(a)+w*sin(a))*sqrt(1-t)
            dist=tree.ray_cast(origin,direction,.42)[3]
            if dist is not None:dim+=(1-dist/.42)
        light=1-.62*dim/samples
        colors.data[v.index].color=(light,light,light,1)
    o.data.color_attributes.active_color=colors

OUT.mkdir(exist_ok=True)
bpy.ops.export_scene.gltf(filepath=str(OUT/'Narek-Workshop-Props.glb'),export_format='GLB',export_animations=False,export_yup=True,export_normals=True,export_vertex_color='ACTIVE',export_texcoords=True)
