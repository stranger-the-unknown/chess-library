"""Blender 4.3: blender -b -t 6 -P tools/render_armies.py -- citadel
Run again with 'ivory'. Convert the PNGs to WebP with ffmpeg -i citadel.png -c:v libwebp -quality 85 citadel.webp.
Columns follow PieceType. Each team gets 3 views x 3 walk poses and a strike.
"""
import bpy
from math import pi, cos, sin
from mathutils import Vector as V, Matrix
import sys

name = sys.argv[-1]
east = name == 'ivory'
scene = bpy.context.scene
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
mats = []


def mat(hexcode, metallic=0):
    m = bpy.data.materials.new(hexcode)
    m.use_nodes = True
    p = m.node_tree.nodes['Principled BSDF'].inputs
    p['Base Color'].default_value = [((int(hexcode[i:i+2], 16)/255)**2.2) for i in (0, 2, 4)]+[1]
    p['Metallic'].default_value = metallic
    p['Roughness'].default_value = .29 if metallic else .63
    mats.append(m)
    return len(mats)-1


gold, steel, iron = mat('f9b637', .6), mat('d7e6ff', .66), mat('465068', .55)
black, skin, white, leather = map(mat, ['181520', 'df9665', 'fff2d3', '663525'])
slate, stone, wood, grey = map(mat, ['55546b', 'd4c5a3', 'a85e32', '8392a5'])
colors = [mat(h) for h in (['008e7e', 'a12178'] if east else ['165bdb', 'cd1931'])]
N = 12


def form(m, rows, sides=N, phase=0):
    last = None
    for x, y, z, a, b in rows:
        ring = []
        for i in range(sides):
            t = 2*pi*i/sides+phase
            ring.append(len(verts))
            verts.append((x+a*cos(t), y+b*sin(t), z))
        if last is None:
            face(m, ring[::-1])
        else:
            for i in range(sides):
                face(m, (last[i-1], last[i], ring[i], ring[i-1]))
        last = ring
    face(m, last)


def face(m, ids):
    faces.append(ids)
    ids_mat.append(m)


def ball(m, x, y, z, a, b=None, h=None):
    form(m, [(x,y,z+(h or a)*sin(t),a*cos(t),(b or a)*cos(t))
             for t in (-1.48,-.94,-.48,0,.48,.94,1.48)])


def rod(m, p, q, r, end=None, sides=9):
    start = len(verts)
    v = V(q)-V(p)
    rot = v.to_track_quat('Z','Y')
    form(m, [(0,0,0,r,r),(0,0,v.length,end if end is not None else r,end if end is not None else r)], sides)
    for i in range(start, len(verts)):
        verts[i] = V(p)+rot@V(verts[i])


def block(m,x,y,z,a,b,h):
    form(m,[(x,y,z-h,a*1.414,b*1.414),(x,y,z+h,a*1.414,b*1.414)],4,pi/4)


def fort():
    rock = stone if team == 0 else slate
    for layer in range(7):
        r = [32,30,27,26,25,26,30][layer]
        for i in range(12):
            t = (i+layer*.5)*pi/6
            start = len(verts)
            block(rock,0,r-4,5+layer*10,r*.252,4,4.7)
            for j in range(start,len(verts)):
                verts[j] = Matrix.Rotation(t,3,'Z')@V(verts[j])
    for z,r,m in [(8,33,gold),(13,31,cloth),(55,29,gold),(60,32,cloth),(68,32,rock)]:
        rod(m,(0,0,z-3),(0,0,z+3),r,sides=16)
    for i in range(10):
        t = i*pi/5
        rod(rock,(26*cos(t),26*sin(t),69),(26*cos(t),26*sin(t),81),6,sides=6)
    for s in [-1,1]:
        block(black,0,s*26,22,7,1,9)
        ball(black,0,s*25,31,7,2,7)
        for x in [-4,0,4]:
            rod(wood,(x,s*27,14),(x,s*27,34),1)
    rod(gold,(0,0,70),(0,0,109),1.5)
    ball(gold,0,0,109,3)
    block(cloth,-13,-3,98,14,1.8,8)
    block(gold,-13,-5,98,2,1,6)


def mount(elephant, stride, strike):
    h = 54 if elephant else 43
    w = 23 if elephant else 15
    hide = grey if elephant else (wood if team == 0 else leather)
    r = 7 if elephant else 4
    for s in [-1,1]:
        for d in [-1,1]:
            shift = stride*s*d
            foot = (s*w*.65,d*23+shift*14,4+max(0,shift)*7+max(0,-d*strike)*11)
            knee = (s*w*.65,d*20+shift*8,22+max(0,shift)*9)
            rod(hide,foot,knee,r)
            rod(hide,knee,(s*w*.6,d*21,h),r+1,r+5)
            ball(slate if elephant else black,*foot,r+1,r+2,4)
    ball(hide,0,4,h,w,39,w+2)
    rod(black,(0,35,h+4),(stride*5,49,h-30),2 if elephant else 6,2)
    for s in [-1,1]:
        block(cloth,w*s,6,h+4,2,16,14)
        block(gold,(w+1)*s,6,h-9,2,16,1.5)
        ball(gold,(w+2)*s,6,h+4,2,6,6)
    ball(leather,0,6,h+w-1,w,21,6)
    z = h+(10 if elephant else 24)+stride*2-strike*6
    if elephant:
        ball(hide,0,-31,z,22,22,24)
        for s in [-1,1]:
            ball(hide,s*21,-24,z,14,8,20)
            ball(leather,s*21,-30,z,10,3,14)
            rod(white,(s*10,-43,z-10),(s*14,-60,z-18),4,2)
            rod(white,(s*14,-60,z-18),(s*15,-69,z-10),2,.2)
        p = (0,-48,z-3)
        for i in range(1,9):
            t = i/8
            q = (stride*6*t,-48-17*t-strike*6*t,z-3-53*t+19*t**4+strike*45*t*t)
            rod(hide,p,q,9-4*t,8.5-4*t)
            p=q
        ball(cloth,0,-38,z+16,17,15,8)
        ball(gold,0,-49,z+11,7,4,8)
    else:
        rod(hide,(0,-18,h),(0,-36,z),16,10)
        rod(black,(0,-9,h+10),(0,-28,z+7),6,4)
        ball(hide,0,-37,z,11,14,13)
        rod(hide,(0,-40,z),(0,-54,z-14),11,8)
        ball(black,0,-54,z-14,8,8,7)
        rod(gold,(0,-50,z-10),(0,-52,z-12),9)
        for s in [-1,1]:
            rod(hide,(s*6,-32,z+8),(s*9,-33,z+19),4,.25)
            rod(gold,(s*9,-36,z+5),(s*7,-54,z-14),1)
    for s in [-1,1]:
        ball(black,s*(15 if elephant else 9),-46,z+1,2.3)
    return h+w+3


def model(k,step,hit):
    if k==3:
        fort()
        return
    elephant = k==2 and east
    mounted = k==1 or elephant
    royal = k>=4
    mage = k==2 and not east
    staff = mage or royal
    y = 7 if mounted else 0
    hip = mount(elephant,step,hit) if mounted else 43+abs(step)*2
    z = hip+25
    armor = gold if east else (steel if team==0 else iron)
    for s in [-1,1]:
        foot = (s*(25 if elephant else 18),1,hip-28) if mounted else (s*(6 if staff else 9),s*(4 if staff else 5+step*16),4+max(0,step*s)*9)
        knee = (foot[0],-8,hip-11) if mounted else (s*(6 if staff else 10),foot[1]*.6-(3 if staff else 6),24+max(0,step*s)*7)
        rod(black,(s*6,y,hip),knee,6,5)
        rod(armor,foot,knee,3 if staff else 4,4 if staff else 5)
        ball(armor,*knee,3 if staff else 5.6)
        ball(black,foot[0],foot[1]-3,foot[2],5,9,4)
        if mounted:
            rod(gold,(foot[0]-5,0,foot[2]-3),(foot[0]+5,0,foot[2]-3),1.4)
    hem = 3 if staff else hip-10
    radius = (24 if k==4 else 22) if staff else 15
    form(cloth,[(0,y,hem,radius,radius*.85),(0,y,hip,12,10),(0,y,z,16,11)],18)
    form(gold,[(0,y,hem,radius+.6,radius*.85+.6),(0,y,hem+2,radius,radius*.85)],18)
    form(cloth if staff or east else armor,[(0,y,hip,12,10),(0,y,hip+7,11,10),(0,y,z-4,17,12),(0,y,z,16,10),(0,y,z+4,7,7)])
    ball(gold,0,y,hip+3,14,12,3)
    ball(white if k==5 else gold,0,y,z,17,12,5)
    bottom = 5 if staff else hip-7
    b = y+18+step*3+hit*5
    form(cloth,[(0,b,bottom,19,4),(0,y+12,z-13,17,5),(0,y+7,z,15,4)])
    form(gold,[(0,b,bottom,19.6,4.5),(0,b,bottom+2,19.6,4.5)])
    for s in [-1,1]:
        rod(gold,(s*8,y+15,z-8),(0,y+20,z-19),1.6)
    if k==5:
        rod(gold,(0,y+16,z-6),(0,y+20,z-32),1.7)
    h = z+13
    if staff:
        ball(skin,0,y-1,h,8.3,9,10)
        ball(wood if k==4 else white,0,y+4,h,9,6,10)
        if k==4:
            rod(wood,(0,y+6,h+3),(0,y+19,h-26),8,4)
        if k!=4:
            rod(white,(0,y-6,h-4),(0,y-9,h-16),7,1)
        for s in [-1,1]:
            ball(black,s*3.5,y-9,h+1,1.2)
            if k==4:
                rod(wood,(s*7,y+2,h+3),(s*9,y+10,h-24),4,2)
        if mage:
            rod(white,(0,y,h+5),(0,y,h+26),11,.1)
            rod(gold,(0,y-11,h+5),(0,y,h+26),1.2)
        else:
            rod(gold,(0,y,h+5),(0,y,h+12),9,11)
            for i in range(7):
                x,a=9*cos(i*2*pi/7),y+9*sin(i*2*pi/7)
                rod(gold,(x,a,h+10),(x,a,h+(20 if k==4 else 16)),3,.4)
                ball(cloth,x,a,h+10,2)
            if k==5:
                rod(gold,(0,y,h+10),(0,y,h+28),2.6)
                rod(gold,(-6,y,h+21),(6,y,h+21),2)
    else:
        ball(armor,0,y,h,10,11,12)
        ball(black,0,y-4,h,9.7,9,4)
        rod(iron,(0,y-5,h-10),(0,y-4,h-3),6,10)
        ball(gold,0,y,h+4,11,13,2)
        if east:
            ball(cloth,0,y,h+7,13,13,6)
            rod(gold,(0,y,h+9),(0,y,h+20),6,0.1)
        else:
            rod(cloth,(0,y,h+9),(0,y+5,h+18),3,5)
            rod(cloth,(0,y+5,h+18),(0,y+19,h+6),5,.5)
    for s in [-1,1]:
        arm = s>0
        hand=(s*21,y-(16 if mounted else 10)-step*8*s-hit*(18 if arm else 6),z-(12 if mounted else 19)+hit*15)
        elbow=(s*20,y+1,z-13)
        rod(cloth,(s*14,y,z),elbow,6,5)
        rod(armor,elbow,hand,5,3)
        ball(armor,s*15,y,z,7,8,7)
        ball(black,*hand,4.4)
        if arm:
            axis=V((.1,-sin(.23+hit*1.22),cos(.23+hit*1.22)))
            p=V(hand)
            if mounted or staff:
                tip=p+axis*(34 if mounted else 36)
                rod(gold if staff else wood,p-axis*29,tip,1.7)
                if mounted:
                    rod(steel,tip-axis*3,tip+axis*10,3.7,.1)
                    rod(cloth,tip-axis*6,tip+V((0,14,-9)),3,.3)
                else:
                    ball(gold,*tip,5.3,5.3,7)
                    ball(cloth,*(tip+axis*4),4)
            else:
                g=p+axis*6
                rod(gold,p-axis*7,g,1.8)
                rod(gold,g-V((6,0,0)),g+V((6,0,0)),2)
                rod(steel,g,p+axis*42,3.3,2,4)
                rod(steel,p+axis*42,p+axis*49,2,.1,4)
        elif not mounted and not staff:
            p=V(hand)
            d=V((-.38,-1,.1))
            for i,(r,m) in enumerate([(17,gold),(15,cloth),(11,armor),(7,cloth),(4,gold)]):
                rod(m,p+d*i,p+d*(i+1),r,sides=18)
        elif mounted:
            rod(leather,hand,(-9,-39,hip),1)


# Lay out each action on the camera plane so adjacent sprites cannot overlap.
pitch=.30
tile=166
for row in range(20):
    team,pose=divmod(row,10)
    cloth=colors[team]
    for k in range(6):
        verts,faces,ids_mat=[],[],[]
        model(k,[0,1,-1][pose%3],int(pose==9))
        angle=.86 if k==1 or (east and k==2) else .22
        yaw=[-angle,pi-angle,1.34,1.34][pose//3]
        scale=[1.05,.94,.89 if east else 1.19,1.17,1.19,1.17][k]
        rot=Matrix.Rotation(yaw,3,'Z')
        offset=(9.5-row)*tile-66
        origin=V(((k-2.5)*tile-(19 if pose==9 else 0),offset*sin(pitch),offset*cos(pitch)))
        mesh=bpy.data.meshes.new('unit')
        mesh.from_pydata([origin+rot@V(p)*scale for p in verts],[],faces)
        for m in mats:
            mesh.materials.append(m)
        mesh.polygons.foreach_set('material_index',ids_mat)
        obj=bpy.data.objects.new(f'{name}_{row}_{k}',mesh)
        scene.collection.objects.link(obj)
camera=bpy.data.cameras.new('Field')
camera.type='ORTHO'
camera.clip_end=9000
camera.ortho_scale=tile*20
scene.camera=bpy.data.objects.new('Camera',camera)
scene.collection.objects.link(scene.camera)
scene.camera.location=(0,-5000*cos(pitch),5000*sin(pitch))
scene.camera.rotation_euler=(pi/2-pitch,0,0)
for direction,strength in [((-.7,-.6,1),3.2),((1,.5,.6),2.4),((.3,-1,.3),.9)]:
    sun=bpy.data.lights.new('Sun','SUN')
    sun.energy=strength
    sun.angle=.15
    obj=bpy.data.objects.new('Key',sun)
    scene.collection.objects.link(obj)
    obj.rotation_euler=V(direction).to_track_quat('Z','Y').to_euler()
scene.world=bpy.data.worlds.new('Sky')
scene.world.color=(.52,.58,.68)
scene.render.engine='CYCLES'
scene.cycles.samples=36
scene.cycles.max_bounces=1
scene.cycles.use_denoising=False
scene.render.film_transparent=True
scene.render.resolution_x=6*192
scene.render.resolution_y=20*192
scene.render.resolution_percentage=100
scene.view_settings.view_transform='Khronos PBR Neutral'
scene.render.filepath=bpy.path.abspath(f'//{name}.png')
bpy.ops.render.render(write_still=True)
