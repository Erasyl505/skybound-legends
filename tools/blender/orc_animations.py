# Blender (5.x), фоновый режим:
#   blender -b --python tools/blender/orc_animations.py -- <Imp.glb> <out orc.glb>
# Импортирует модель орка (UE-скелет без анимаций), создаёт базовый набор клипов
# Idle, Walk, Run, Attack, Hit, Death, раскладывает их по NLA-дорожкам и экспортирует GLB.
# Оси арматуры после импорта: Z — вверх, персонаж смотрит в −Y, левая сторона — +X.
import math
import sys

import bpy
from mathutils import Quaternion, Vector

FPS = 30
argv = sys.argv[sys.argv.index("--") + 1:]
SRC, DST = argv[0], argv[1]

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=SRC)
scene = bpy.context.scene
scene.render.fps = FPS

# лишняя служебная сфера из исходника
for o in list(bpy.data.objects):
    if o.type == "MESH" and o.parent is None and o.name.startswith("Icosphere"):
        bpy.data.objects.remove(o, do_unlink=True)

arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
arm.animation_data_create()
bpy.context.view_layer.objects.active = arm
for pb in arm.pose.bones:
    pb.rotation_mode = "QUATERNION"

X = Vector((1, 0, 0))
Y = Vector((0, 1, 0))
Z = Vector((0, 0, 1))


def rx(a):
    return Quaternion(X, a)


def ry(a):
    return Quaternion(Y, a)


def rz(a):
    return Quaternion(Z, a)


def rest_q(name):
    return arm.data.bones[name].matrix_local.to_quaternion()


def local_rot(name, q):
    """Поворот в осях арматуры (вокруг головы кости) → поворот позы в локальных осях кости."""
    r = rest_q(name)
    return r.inverted() @ q @ r


def local_loc(name, v):
    return rest_q(name).inverted() @ v


class Pose:
    """Поза: углы суставов в осях арматуры. Знаки: вперёд для ног и рук — отрицательный поворот вокруг X."""

    def __init__(self):
        self.rot = {}
        self.loc = {}

    def set(self, bone, q):
        self.rot[bone] = q

    def move(self, bone, v):
        self.loc[bone] = v

    def arm(self, side, lower=1.22, swing=0.0, elbow=0.25, out=0.0):
        s = 1.0 if side == "l" else -1.0
        # опустить руку из T-позы (вокруг Y), затем мах вперёд/назад (вокруг X)
        self.set("upperarm_" + side, rx(swing) @ ry(s * (lower - out)))
        self.set("lowerarm_" + side, rz(-s * elbow))

    def leg(self, side, fwd=0.0, knee=0.0, foot=None, spread=0.06):
        s = 1.0 if side == "l" else -1.0
        self.set("thigh_" + side, rx(-fwd) @ ry(-s * spread))
        self.set("calf_" + side, rx(knee))
        f = (fwd - knee) * 0.8 if foot is None else foot
        self.set("foot_" + side, rx(f))

    def spine(self, lean=0.0, twist=0.0, head=0.0, look=0.0):
        self.set("spine_01", rx(lean * 0.4) @ rz(twist * 0.4))
        self.set("spine_02", rx(lean * 0.35) @ rz(twist * 0.35))
        self.set("spine_03", rx(lean * 0.25) @ rz(twist * 0.25))
        self.set("Head", rx(head) @ rz(look))

    def bob(self, dz):
        self.move("pelvis", Vector((0, 0, dz)))


def apply(p, frame):
    for name, q in p.rot.items():
        pb = arm.pose.bones.get(name)
        if pb is None:
            continue
        pb.rotation_quaternion = local_rot(name, q)
        pb.keyframe_insert("rotation_quaternion", frame=frame)
    for name, v in p.loc.items():
        pb = arm.pose.bones.get(name)
        if pb is None:
            continue
        pb.location = local_loc(name, v)
        pb.keyframe_insert("location", frame=frame)


ANIMATED = ["root", "pelvis", "spine_01", "spine_02", "spine_03", "Head", "upperarm_l", "lowerarm_l",
            "upperarm_r", "lowerarm_r", "thigh_l", "calf_l", "foot_l", "thigh_r", "calf_r", "foot_r"]


def base(t=0.0):
    """Боевая стойка: руки опущены, колени чуть согнуты, дыхание."""
    p = Pose()
    br = math.sin(t * math.tau)
    p.set("root", Quaternion())
    p.move("root", Vector((0, 0, 0)))
    p.spine(lean=0.12 + br * 0.03, head=-0.05 - br * 0.02)
    p.arm("l", lower=1.15, swing=-0.1 + br * 0.03, elbow=0.35)
    p.arm("r", lower=1.15, swing=-0.25 + br * 0.03, elbow=0.45)
    p.leg("l", fwd=0.18, knee=0.3, spread=0.1)
    p.leg("r", fwd=-0.05, knee=0.22, spread=0.1)
    p.bob(-0.035 + br * 0.008)
    return p


def make(name, length, fn, step=2, loop=True):
    act = bpy.data.actions.new(name)
    act.use_fake_user = True
    arm.animation_data.action = act
    frames = list(range(0, length + 1, step))
    if frames[-1] != length:
        frames.append(length)
    for f in frames:
        t = f / length
        if loop and f == length:
            t = 0.0
        apply(fn(t, f), f)
    arm.animation_data.action = None
    for pb in arm.pose.bones:
        pb.rotation_quaternion = Quaternion()
        pb.location = Vector()
    tr = arm.animation_data.nla_tracks.new()
    tr.name = name
    st = tr.strips.new(name, 0, act)
    st.name = name
    tr.mute = True
    return act


def idle(t, f):
    p = base(t)
    p.spine(lean=0.12 + math.sin(t * math.tau) * 0.03, head=-0.05, look=math.sin(t * math.tau) * 0.25)
    return p


def gait(t, amp, knee_amp, arm_amp, elbow, lean, bob):
    ph = t * math.tau
    p = Pose()
    p.set("root", Quaternion())
    p.move("root", Vector((0, 0, 0)))
    sl = math.sin(ph)
    p.leg("l", fwd=amp * sl, knee=0.12 + knee_amp * max(0.0, math.cos(ph)))
    p.leg("r", fwd=-amp * sl, knee=0.12 + knee_amp * max(0.0, -math.cos(ph)))
    p.arm("l", lower=1.2, swing=arm_amp * sl, elbow=elbow)
    p.arm("r", lower=1.2, swing=-arm_amp * sl - 0.15, elbow=elbow + 0.1)
    p.spine(lean=lean, twist=0.1 * sl, head=-lean * 0.6)
    p.bob(-0.02 - bob * abs(math.cos(ph)))
    return p


def walk(t, f):
    return gait(t, 0.42, 0.6, 0.35, 0.35, 0.12, 0.035)


def run(t, f):
    return gait(t, 0.8, 1.15, 0.65, 1.25, 0.32, 0.07)


def ease(a, b, k):
    k = max(0.0, min(1.0, k))
    k = k * k * (3.0 - 2.0 * k)
    return a + (b - a) * k


def attack(t, f):
    # 0–0.45 замах над головой, 0.45–0.6 удар булавой вниз-вперёд, 0.6–1 возврат в стойку
    p = base(0.0)
    if t < 0.45:
        k = t / 0.45
        sw, el, lean, tw, lf = ease(-0.25, -2.75, k), ease(0.45, 0.7, k), ease(0.12, -0.18, k), ease(0, 0.3, k), ease(0.18, 0.05, k)
    elif t < 0.6:
        k = (t - 0.45) / 0.15
        sw, el, lean, tw, lf = ease(-2.75, -0.55, k), ease(0.7, 0.1, k), ease(-0.18, 0.45, k), ease(0.3, -0.25, k), ease(0.05, 0.45, k)
    else:
        k = (t - 0.6) / 0.4
        sw, el, lean, tw, lf = ease(-0.55, -0.25, k), ease(0.1, 0.45, k), ease(0.45, 0.12, k), ease(-0.25, 0, k), ease(0.45, 0.18, k)
    p.arm("r", lower=1.15, swing=sw, elbow=el)
    p.arm("l", lower=1.0, swing=-0.4 * (lean > 0.2), elbow=0.6)
    p.spine(lean=lean, twist=tw, head=-lean * 0.5)
    p.leg("l", fwd=lf, knee=0.3 + max(0.0, lean) * 0.4, spread=0.12)
    p.leg("r", fwd=-0.15, knee=0.25, spread=0.12)
    p.bob(-0.035 - max(0.0, lean) * 0.08)
    return p


def hit(t, f):
    p = base(0.0)
    k = math.sin(min(1.0, t / 0.35) * math.pi * 0.5) if t < 0.35 else ease(1.0, 0.0, (t - 0.35) / 0.65)
    p.spine(lean=0.12 - 0.45 * k, twist=0.2 * k, head=-0.05 - 0.35 * k)
    p.arm("l", lower=1.15 - 0.5 * k, swing=-0.1 - 0.4 * k, elbow=0.35 + 0.6 * k)
    p.arm("r", lower=1.15 - 0.4 * k, swing=-0.25 - 0.3 * k, elbow=0.45 + 0.4 * k)
    p.leg("l", fwd=0.18 - 0.2 * k, knee=0.3 + 0.15 * k, spread=0.1)
    p.leg("r", fwd=-0.05 - 0.15 * k, knee=0.22 + 0.25 * k, spread=0.1)
    p.bob(-0.035 - 0.05 * k)
    return p


def death(t, f):
    # шатается вперёд, колени подгибаются, затем валится на спину
    p = base(0.0)
    if t < 0.25:
        k = t / 0.25
        p.spine(lean=ease(0.12, 0.45, k), head=ease(-0.05, 0.3, k))
        p.leg("l", fwd=0.18, knee=ease(0.3, 0.8, k), spread=0.1)
        p.leg("r", fwd=-0.05, knee=ease(0.22, 0.7, k), spread=0.1)
        p.arm("l", lower=ease(1.15, 1.3, k), swing=ease(-0.1, -0.3, k), elbow=0.2)
        p.arm("r", lower=ease(1.15, 1.3, k), swing=ease(-0.25, -0.3, k), elbow=0.2)
        p.bob(ease(-0.035, -0.12, k))
        return p
    k = (t - 0.25) / 0.6
    fall = ease(0.0, -1.52, k) if t < 0.85 else -1.52 + math.sin((t - 0.85) / 0.15 * math.pi) * 0.04
    p.set("root", rx(fall))
    # приподнять, чтобы спина легла на землю, а не ушла в неё
    p.move("root", Vector((0, 0, ease(0.0, 0.16, k))))
    p.spine(lean=ease(0.45, -0.15, k), head=ease(0.3, -0.35, k), look=ease(0, 0.5, k))
    p.leg("l", fwd=ease(0.18, 0.55, k), knee=ease(0.8, 0.9, k), spread=0.2)
    p.leg("r", fwd=ease(-0.05, 0.25, k), knee=ease(0.7, 0.3, k), spread=0.25)
    p.arm("l", lower=ease(1.3, 0.2, k), swing=ease(-0.3, 0.6, k), elbow=ease(0.2, 0.4, k))
    p.arm("r", lower=ease(1.3, 0.35, k), swing=ease(-0.3, 0.4, k), elbow=ease(0.2, 0.2, k))
    p.bob(ease(-0.12, 0.0, k))
    return p


make("Idle", 60, idle, step=3)
make("Walk", 30, walk, step=2)
make("Run", 18, run, step=1)
make("Attack", 30, attack, step=1, loop=False)
make("Hit", 12, hit, step=1, loop=False)
make("Death", 36, death, step=1, loop=False)
scene.frame_start, scene.frame_end = 0, 60

bpy.ops.export_scene.gltf(
    filepath=DST,
    export_format="GLB",
    export_animations=True,
    export_animation_mode="NLA_TRACKS",
    export_force_sampling=True,
    export_frame_step=1,
    export_yup=True,
    export_apply=False,
)
print("ORC EXPORT OK", DST, [a.name for a in bpy.data.actions])
