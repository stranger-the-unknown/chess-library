"""Blender 4.3: blender -b -t 6 -P tools/render_armies.py -- citadel
Other sets: ivory, fantasy, modern. Convert the PNGs to WebP with ffmpeg -i citadel.png -c:v libwebp -quality 85 citadel.webp.
Columns follow PieceType. Each team gets 3 views x 3 walk poses and a strike.
"""
import bpy
from math import pi, cos, sin
from mathutils import Vector as V, Matrix
import sys
from pathlib import Path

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
if name == 'fantasy':
    colors = [mat('008fd5'), mat('ce2452')]
if name == 'modern':
    colors = [mat('0aba69'), mat('f53241')]
    glass, amber = mat('184569', .52), mat('ffbd46')
# Light and dark uniforms stay readable from either end of the board.
ceramic, graphite = mat('fffdf6'), mat('242738')
porcelain = mat('ffead5')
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
    armor = uniform if not east or team == 0 else iron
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
    ball(uniform if k==5 else gold,0,y,z,17,12,5)
    bottom = 5 if staff else hip-7
    b = y+18+step*3+hit*5
    form(uniform,[(0,b,bottom,19,4),(0,y+12,z-13,17,5),(0,y+7,z,15,4)])
    form(gold,[(0,b,bottom,19.6,4.5),(0,b,bottom+2,19.6,4.5)])
    for s in [-1,1]:
        rod(gold,(s*8,y+15,z-8),(0,y+20,z-19),1.6)
    if k==5:
        rod(gold,(0,y+16,z-6),(0,y+20,z-32),1.7)
    h = z+13
    if staff:
        ball(face_tone,0,y-1,h,8.3,9,10)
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
            rod(uniform,(0,y,h+5),(0,y,h+26),11,.1)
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


def flying_beast(dragon, step, strike):
    # Flight phases change the wings, feet, tail and the line of the neck.
    body = uniform if dragon else wood
    crest = gold if dragon else uniform
    h = 52 + 4*step + 6*strike
    ball(body, 0, 2, h, 21, 32, 21)
    ball(crest, 0, -14, h-5, 14, 17, 16)
    for side in (-1, 1):
        for d in (-1, 1):
            y = 16*d+step*side*d*7
            foot = (15*side, y-6, 9+max(0, step*side*d)*10+strike*6)
            knee = (17*side, y+7*d, h-22)
            rod(body, (13*side, 16*d, h), knee, 9, 7)
            rod(body, knee, foot, 6, 4)
            ball(gold, *foot, 6, 8, 4)
            for u in (-2, 2):
                rod(white, (15*side+u, y-10, foot[2]), (15*side+u, y-18, foot[2]-3), 2, .2)
        root = (side*13, 0, h+5)
        elbow = (side*34, 4, h+38+step*9)
        far = (side*(59+strike*6), 13, h+51+step*14)
        rod(cloth, root, elbow, 7, 4)
        rod(gold, elbow, far, 3, 1)
        for i in range(6):
            x = side*(30+6*i)
            y = 34-3*i
            tip = (x, y, h-9+4*i+step*10+strike*12)
            if dragon:
                p = (x, 9, h+34+i*3+step*10)
                # Scalloped membranes and gold ribs.
                start = len(verts)
                verts.extend([root, elbow, far, tip, (x-side*8, y+4, tip[2]+6)])
                face(cloth, [start+j for j in (0,1,2,3,4)])
                if i % 2:
                    rod(gold, p, tip, 1.6, .4)
            else:
                p = (side*(24+5*i), 6, h+20+5*i+step*10)
                rod(uniform if i%2 else cloth, p, tip, 6, .6)
                rod(gold, p, (tip[0], y-10, tip[2]+12), 2.8, .5)
    tail = (0, 25, h)
    for i in range(1, 8):
        t = i/7
        q = (34*sin(t*pi*.82)+step*5, 23+33*t, h-30*sin(pi*t)+t*14)
        rod(body, tail, q, 9-8*t, 8.5-8*t)
        tail = q
    rod(crest, tail, V(tail)+V((-9, 0, 14)), 5, .2)
    z = h+(35 if dragon else 28)-strike*15
    y = -28-strike*16
    rod(crest, (0,-14,h), (0,y,z), 16, 12)
    ball(body if dragon else uniform, 0,y,z, 16,17,16)
    if dragon:
        ball(cloth, 0,y-15,z-4, 13,17,8)
        ball(gold, 0,y-17,z-10-strike*5, 11,14,3)
        for i in range(5):
            rod(gold, (0,y+12+i*4,z-i*6), (0,y+23+i*4,z+12-i*6), 4, .3)
    else:
        rod(gold, (0,y-12,z), (0,y-28,z-7), 9, .4)
    for s in (-1,1):
        rod(crest, (s*9,y+2,z+7), (s*17,y+15,z+26), 5, .3)
        ball(black, s*10,y-11,z+3,4)
        ball(gold, s*10,y-14,z+3,2.2)


def tree_keep(step, hit):
    rod(stone, (0,0,0), (0,0,10), 30, 27)
    for i in range(7):
        a = i*2*pi/7
        x, y = 22*cos(a), 22*sin(a)
        rod(wood, (x*1.4,y*1.4,7), (0,0,38), 6, 12)
        rod(wood, (0,0,28), (x,y,68), 10, 5)
        ball(cloth, x,y,71+step*3, 17,16,14)
        rod(gold, (x,y,72), (x,y,92+hit*8), 6, .2)
        ball(gold, x*1.3,y*1.3,65,3)
    rod(wood,(0,0,14),(0,0,74),16,11)
    rod(gold,(0,0,42),(0,0,47),21)
    rod(uniform,(0,0,47),(0,0,66),20,18)
    ball(uniform,0,0,85,25,25,15)
    rod(gold,(0,0,86),(0,0,116),11,.2)


def woodland(k, step, hit):
    if k in (1,4):
        flying_beast(k == 4, step, hit)
        return
    if k == 3:
        tree_keep(step, hit)
        return
    if k == 5:
        model(k, step, hit)
        for s in (-1,1):
            for i in range(3):
                p = (s*(9+5*i), 5, 86+6*i)
                rod(gold, p, (s*(14+i*5), 5, 92+6*i), 2.6, 1.8)
                rod(gold, p, (s*(8+5*i), 5, 97+6*i), 2, .2)
        return
    elf = k == 2
    z = 70+abs(step)*2
    for s in (-1,1):
        y = s*(6+step*13)
        boot = (s*9,y,5+max(0,s*step)*10)
        rod(leather, boot,(s*7,0,46),6)
        ball(black,*boot,6,10,5)
        rod(gold,(s*9,y,14),(s*9,y,18),6.5)
    form(cloth, [(0,4,24,18,16),(0,0,45,11,10),(0,0,z,17,12)])
    ball(leather,0,0,44,15,12,4)
    ball(gold,0,-12,44,4)
    form(uniform,[(0,19+step*5,12,21,4),(0,8,z,15,5)])
    ball(gold,0,15,56,4,3,10)
    ball(face_tone,0,0,z+13,10,11,13)
    if elf:
        ball(white,0,5,z+17,11,10,11)
        rod(white,(0,10,z+18),(0,17,z-10),8,3)
        rod(leather,(-10,16,34),(12,16,78),6)
        for i in range(3):
            rod(gold,(8+i*4,16,73),(16+i*4,16,97),1)
            rod(cloth,(13+i*4,16,89),(16+i*4,16,99),2)
    else:
        ball(uniform,0,0,z+20,12,13,8)
        ball(face_tone,0,-8,z+13,10,6,6)
    for s in (-1,1):
        ball(black,s*4,-11 if elf else -14,z+13,1.6)
        rod(face_tone if elf else gold,(s*8,0,z+13),(s*22,5,z+(21 if elf else 31)),4,.15)
        hand = (s*20,-15-hit*12-step*s*5,z-15+hit*13)
        rod(cloth,(s*13,0,z-1),hand,6,4)
        ball(gold,s*15,0,z,6,8,6)
        ball(leather,*hand,4)
        p = V(hand)
        if elf and s==1:
            tips = [p+V((0,10,d*36)) for d in (-1,1)]
            for d,tip in zip((-1,1),tips):
                bend=p+V((0,-5,d*19))
                rod(gold,p,bend,2.1)
                rod(gold,bend,tip,2,.6)
            rod(white,*tips,.65)
        if not elf and s==-1:
            rod(gold,p,p+V((0,-3,0)),17)
            ball(uniform,*(p+V((0,-4,0))),15,5,15)
            ball(accent,*(p+V((0,-9,0))),8,2,8)
        if not elf and s==1:
            rod(steel,p,p+V((0,-10-hit*25,40-hit*30)),4,.2,4)



def wheel(x, y, z, r):
    s = 1 if x > 0 else -1
    rod(black, (x-5*s,y,z), (x+5*s,y,z), r, sides=16)
    rod(iron, (x+5*s,y,z), (x+6*s,y,z), .68*r, sides=12)
    rod(gold, (x+6*s,y,z), (x+7*s,y,z), .26*r)


def vehicle(tank, step, hit):
    z = 31 + abs(step)*2
    for s in [-1,1]:
        if tank:
            block(black, s*29,0,15, 8,43,14)
            block(iron, s*29,0,14, 8.2,46,10)
            for j in range(-2,3):
                wheel(33*s,j*17,12,9)
            for i in range(6):
                block(slate,s*29,-42,5+4*i+step,8,2,1)
            block(cloth, s*29,0,z, 10,44,3)
        else:
            for y in [-27,27]:
                wheel(26*s,y,15,14)
    block(iron,0,0,z-7,26,41,8)
    block(uniform,0,0,z,25,42,8)
    for side in (-1, 1):
        block(accent, side*19, 0, z+3, 6.5, 43, 6)
    for s in [-1,1]:
        block(white, s*18,-42,z,5,2,3)
        block(amber, s*18,42,z,5,2,3)
    if tank:
        rod(black,(0,1,z+8),(0,1,z+13),24,sides=16)
        form(cloth,[(0,1,z+13,30,30),(0,1,z+27,23,23)],8,pi/8)
        rod(iron,(0,4,z+27),(0,4,z+32),12)
        rod(uniform,(0,4,z+32),(0,4,z+35),10)
        rod(iron,(0,-19,z+20),(0,-62+9*hit,z+24),5)
        rod(black,(0,-59+9*hit,z+24),(0,-66+9*hit,z+24),6)
        for s in [-1,1]:
            block(gold,s*13,-30,z+8,4,9,1)
    else:
        block(glass,0,5,z+19,21,22,13)
        block(accent,0,5,z+33,24,24,3)
        block(uniform,0,5,z+36,8,24,1)
        for s in [-1,1]:
            for y in [-17,27]:
                block(iron,21*s,y,z+19,1.5,1.5,13)
            block(gold,s*12,-30,z+9,3,12,1)
        rod(iron,(0,21,z+34),(0,21,z+52),2)
        ball(amber,0,21,z+53,7,7,5)
        for i in range(-2,3):
            block(black,i*4,-42,z,1.3,1,5)


def helicopter(step, hit):
    z = 55 + 6*step + 7*hit
    ball(uniform,0,-8,z,25,38,22)
    ball(accent,0,-7,z+2,26,39,14)
    ball(accent,0,-12,z+16,19,29,8)
    ball(glass,0,-28,z+4,23,22,17)
    rod(iron,(0,-50,z),(0,-29,z+21),2)
    rod(cloth,(0,15,z),(0,60,z+9),12,4)
    rod(cloth,(0,59,z+6),(0,64,z+29),6,4)
    block(gold,0,55,z+12,18,5,1.6)
    for s in [-1,1]:
        for y in [-22,8]:
            rod(iron,(s*10,y,z-10),(s*20,y,z-30),2)
        rod(black,(s*20,-37,z-30),(s*20,19,z-30),3)
        rod(black,(s*20,-37,z-30),(s*20,-43,z-25),3)
        ball(amber,s*22,-11,z+8,4)
    rod(iron,(0,0,z+17),(0,0,z+32),4)
    for i in range(4):
        angle=i*pi/2+.36+.7*step+hit
        v = V((cos(angle),sin(angle),0))
        p = V((0,0,z+32))
        rod(black,p,p+v*41,3.5,4)
        rod(accent,p+v*41,p+v*60,4)
        rod(gold,p+v*58,p+v*64,4)
    ball(cloth,0,0,z+34,6)


def scout_drone(step, hit):
    z = 65 + 5*step + 7*hit
    for sx in (-1, 1):
        for sy in (-1, 1):
            hub = V((sx*35, sy*31, z+8+sy*(6*hit+2*step)))
            rod(accent, (sx*9, sy*7, z), hub, 6, 4)
            rod(cloth, hub-V((0,0,5)), hub+V((0,0,5)), 8, 7)
            tip = hub+V((0,0,7))
            angle = sx*sy*(.45 + step*1.05 + hit*1.65)
            axis = V((cos(angle), sin(angle), 0))
            for direction in (-1, 1):
                end = tip+axis*(direction*20)
                rod(black, tip, end, 2.5, 3.5)
                ball(amber, *end, 3.5)
            ball(steel, *tip, 4)
        rod(iron,(sx*11,1,z-6),(sx*20,1,z-22),3)
        rod(black,(sx*20,-12,z-22),(sx*20,12,z-22),3)
    ball(accent,0,0,z-3,25,25,12)
    ball(uniform,0,0,z+4,25,26,13)
    block(accent,0,1,z+15,8,17,2)
    for sy in (-1,1):
        ball(amber,0,sy*23,z+4,10,3,3)
    ball(iron,0,-12,z-12,15,16,14)
    ball(steel,0,-23,z-12,13,8,13)
    ball(glass,0,-28,z-12,11,7,11)
    ball(white,-3,-34,z-9,3)


def modern(k, step, hit):
    if k == 2:
        scout_drone(step, hit)
        return
    if k in (1,3):
        vehicle(k == 3, step, hit)
        return
    if k == 4:
        helicopter(step, hit)
        return
    chief = k==5
    z = 69+abs(step)*2
    for s in [-1,1]:
        leg = (s*9, s*(4+step*14), 5+max(0,step*s)*11)
        thigh = V(leg).lerp(V((s*7,0,44)), .48)
        rod(iron,leg,thigh,6,6.5)
        rod(accent,thigh,(s*7,0,44),6.5,7)
        ball(black,leg[0],leg[1]-3,leg[2],6,10,5)
        rod(black,leg,V(leg)+V((0,0,10)),6.5)
    # Mirrored team colours on the jacket, keeping a light/dark hem and cap.
    form(uniform,[(0,0,36,15,11),(0,0,49,14,11)],10)
    form(accent,[(0,0,49,14,11),(0,0,z,18,11)],10)
    ball(black,0,0,44,15,12,4)
    block(gold,0,-12,44,3,1.5,2)
    if chief:
        for s in [-1,1]:
            rod(gold,(s*11,-9,z),(0,-12,z-14),1.5)
            block(gold,s*15,0,z,7,8,2)
        for h in (51,55,59):
            ball(gold,0,-11,h,1.5)
        for y in [-10,11]:
            block(uniform,0,y,z-7,7,1.2,1.4)
    else:
        block(iron,0,10,z-12,13,7,15)
        block(uniform,0,16,z-11,12,4,13)
        block(accent,0,20,z-7,12,1,7)
        block(uniform,0,-10,z-9,11,3,9)
        block(accent,0,-13,z-6,11,1,6)
        for y in [-14,21]:
            for i in range(2):
                for s in (-1,1):
                    rod(gold,(s*6,y,z-5-i*5),(0,y,z-9-i*5),1.25)
    h=z+13
    ball(face_tone,0,0,h,10,10,11)
    if chief:
        ball(accent,0,0,h+6,14,14,4)
        ball(uniform,0,0,h+10,15,14,5)
        ball(black,0,-9,h+4,12,8,2)
        ball(gold,0,-13,h+10,3)
        for s in (-1,1):
            ball(black,s*4,-9,h,2)
    else:
        ball(uniform,0,0,h+5,13,13,10)
        ball(accent,0,0,h+4,14,14,3)
        ball(glass,0,-9,h+1,11,7,3)
        for s in (-1,1):
            ball(accent,s*11,0,h,3,6,7)
    if hit and not chief:
        # Profile-only attack pose. The two hands and prop share the same
        # silhouette, even on a small phone. See Encounter's pose anchors.
        for side, hand in [(-1, (0,-38,63)), (1, (5,-20,62))]:
            elbow = (side*16, -12, 53)
            rod(cloth, (side*15,0,67), elbow, 6, 5)
            rod(accent, elbow, hand, 5, 4)
            ball(black, *hand, 4.5)
        block(black, 3,-23,68, 4,18,4)
        block(iron, 3,-34,69, 4.2,8,2.5)
        block(black, 3,-21,73, 2,6,2)
        rod(black,(3,-41,68),(3,-58,68),2.3)
        rod(iron,(3,-54,68),(3,-58,68),3.2)
        return
    for s in (-1,1):
        p=(s*21,-7-s*step*10-14*hit,z-20+hit*19)
        rod(cloth,(s*15,0,z-3),p,6,4)
        ball(black,*p,4)
        if chief:
            block(gold,s*17,-1,z,6,7,2)
        if s==1:
            rod(black,p,V(p)+V((0,-5,19)),3.8)
            rod(iron,V(p)+V((0,-5,18)),V(p)+V((0,-6,28)),.9)



# Lay out each action on the camera plane so adjacent sprites cannot overlap.
pitch=.30
tile=166
for row in range(20):
    team,pose=divmod(row,10)
    accent = colors[team]
    uniform = ceramic if team == 0 else graphite
    face_tone = porcelain if team == 0 else skin
    cloth = accent
    for k in range(6):
        verts,faces,ids_mat=[],[],[]
        builder = {'fantasy': woodland, 'modern': modern}.get(name, model)
        builder(k,[0,1,-1][pose%3],int(pose==9))
        # Board poses face along the files. Only duels use the side camera.
        yaw=[0,pi,1.34,1.34][pose//3]
        scale=[1.05,.94,.89 if east else 1.19,1.17,1.19,1.17][k]
        if name == 'fantasy':
            scale = [1.05, 1.0, 1.22, 1.15, 1.09, 1.17][k]
        elif name == 'modern':
            scale = [1.12, 1.20, 1.2, 1.2, 1.19, 1.32][k]
        rot=Matrix.Rotation(yaw,3,'Z')
        offset=(9.5-row)*tile-66
        origin=V(((k-2.5)*tile-(19 if pose==9 and name != 'modern' else 0),offset*sin(pitch),offset*cos(pitch)))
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
scene.render.filepath=str(Path.cwd() / f'{name}.png')
bpy.ops.render.render(write_still=True)
