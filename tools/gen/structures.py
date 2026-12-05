"""Hand-designed structures for the First Island, emitted as merged meshes, kit-asset placements,
collision boxes, lights and markers."""
import math
import numpy as np
import terrain as T
from mb import MB, rot_y, rot_x, rot_z, ypr

VK = "village/"   # res://assets/village/glTF/<name>.gltf
NK = "nature/"    # res://assets/nature/glTF/<name>.gltf


class Ctx:
    def __init__(self, t, out, rng):
        self.t = t; self.out = out; self.rng = rng; self.excl = []; self.meshes = {}

    def m(self, name, parent):
        key = (name, parent)
        if key not in self.meshes: self.meshes[key] = MB(name, parent)
        return self.meshes[key]

    def flush(self):
        for mb in self.meshes.values(): self.out.mesh(mb)
        self.meshes = {}

    def asset(self, path, parent, name, pos, R=None, s=1.0):
        R = np.eye(3) if R is None else np.asarray(R)
        S = np.diag(s if isinstance(s, (list, tuple)) else [s, s, s])
        B = R @ S
        self.out.man['assets'].append(dict(path=path, parent=parent, name=name, pos=list(map(float, pos)), cols=[B[:, 0].tolist(), B[:, 1].tolist(), B[:, 2].tolist()]))

    def colbox(self, parent, name, pos, size, R=None):
        R = np.eye(3) if R is None else np.asarray(R)
        self.out.man['collisions'].append(dict(type='box', parent=parent, name=name, pos=list(map(float, pos)), size=list(map(float, size)), cols=[R[:, 0].tolist(), R[:, 1].tolist(), R[:, 2].tolist()]))

    def light(self, parent, name, pos, color=(1.0, 0.62, 0.32), energy=2.0, rng=12.0, shadow=False, kind='omni'):
        self.out.man['lights'].append(dict(type=kind, parent=parent, name=name, pos=list(map(float, pos)), color=list(color), energy=energy, range=rng, shadow=shadow))

    def marker(self, parent, name, pos, yaw=0.0, meta=None):
        self.out.man['markers'].append(dict(parent=parent, name=name, pos=list(map(float, pos)), yaw=float(yaw), meta=meta or {}))

    def decal(self, parent, name, pos, normal, size, kind='soot'):
        self.out.man['decals'].append(dict(parent=parent, name=name, pos=list(map(float, pos)), normal=list(map(float, normal)), size=float(size), kind=kind))

    def ground(self, x, z):
        return float(self.t.h(x, z))


def loc(c, yaw, lx, ly, lz):
    """local (building frame) -> world"""
    R = rot_y(yaw); p = R @ np.array([lx, ly, lz]); return np.array([c[0] + p[0], c[1] + p[1], c[2] + p[2]])


WOOD = (0.62, 0.52, 0.44, 1); WOOD_D = (0.42, 0.33, 0.27, 1); STONE = (1, 1, 1, 1); IRON = (1, 1, 1, 1)

# ====================================================================== VILLAGE
BUILDINGS = [
    # name, kind, cx, cz (relative to village centre), yaw deg, w, d (2 m modules), floors, style, doors, hall
    ("Tavern_The_Last_Lantern", "tavern", 25, -20, 0, 5, 7, 2, "brick", [("front", 2)], True),
    ("Auction_House", "auction", -27, -22, 0, 6, 8, 2, "brick", [("front", 2), ("front", 3)], True),
    ("General_Store", "shop", 20, 19, 180, 4, 5, 1, "plaster", [("front", 1)], False),
    ("Smithy_Workshop", "smithy", -21, 19, 180, 4, 4, 1, "brick", [("front", 2)], False),
    ("House_Alder", "house", -50, -9, 0, 3, 4, 2, "plaster", None, False),
    ("Grain_Warehouse", "warehouse", -69, -11, 0, 4, 6, 1, "brick", [("front", 1), ("front", 2)], False),
    ("House_Briar", "house", -89, -9, 0, 3, 4, 1, "plaster", None, False),
    ("West_Guard_Post", "guard", -112, -9, 0, 3, 3, 1, "brick", None, False),
    ("House_Cinder", "house", -45, 9, 180, 4, 4, 1, "plaster", None, False),
    ("House_Dunmore", "house", -66, 9, 180, 3, 4, 2, "plaster", None, False),
    ("Stable_Barn", "barn", -90, 11, 180, 4, 6, 1, "plaster", [("front", 1), ("front", 2)], False),
    ("House_Elm", "house", -114, 9, 180, 3, 3, 1, "brick", None, False),
    ("House_Fenwick", "house", 50, -9, 0, 3, 4, 2, "plaster", None, False),
    ("House_Garrow", "house", 72, -9, 0, 4, 4, 1, "plaster", None, False),
    ("Carpenter_Workshop", "workshop", 96, -11, 0, 4, 6, 1, "brick", [("front", 1), ("front", 2)], False),
    ("House_Hollin", "house", 118, -9, 0, 3, 3, 1, "plaster", None, False),
    ("House_Ivy", "house", 46, 9, 180, 3, 4, 1, "plaster", None, False),
    ("House_Juniper", "house", 68, 9, 180, 3, 4, 2, "plaster", None, False),
    ("Storehouse_East", "warehouse", 92, 11, 180, 4, 6, 1, "brick", [("front", 1)], False),
    ("House_Kestrel", "house", 114, 9, 180, 3, 3, 1, "plaster", None, False),
    ("Militia_Barracks", "barracks", -9, -62, 90, 6, 4, 2, "brick", [("front", 3)], False),
    ("House_Linden", "house", -9, -90, 90, 4, 4, 1, "plaster", None, False),
    ("House_Moor", "house", 9, -58, -90, 4, 4, 1, "plaster", None, False),
    ("House_Nettle", "house", 9, -84, -90, 3, 4, 2, "plaster", None, False),
    ("North_Watch_Hall", "guard", 9, -110, -90, 4, 4, 1, "brick", None, False),
    ("House_Oakes", "house", -9, 48, 90, 4, 4, 1, "plaster", None, False),
    ("House_Pell", "house", -9, 74, 90, 3, 4, 2, "plaster", None, False),
    ("Healer_House", "house", -9, 100, 90, 4, 4, 1, "plaster", None, False),
    ("House_Rook", "house", 9, 52, -90, 4, 4, 2, "plaster", None, False),
    ("House_Sedge", "house", 9, 80, -90, 3, 4, 1, "plaster", None, False),
    ("House_Thorne", "house", 9, 106, -90, 4, 4, 1, "plaster", None, False),
]
ROOFS = {(4, 4), (4, 6), (4, 8), (6, 4), (6, 6), (6, 8), (6, 10), (6, 12), (6, 14), (8, 8), (8, 10), (8, 12), (8, 14)}
Y0 = T.VILLAGE_H + 0.45


def roof_for(W, D):
    if (W, D) in ROOFS: return f"Roof_RoundTiles_{W}x{D}", (1, 1, 1)
    best = min(ROOFS, key=lambda k: abs(k[0] - W) + abs(k[1] - D))
    return f"Roof_RoundTiles_{best[0]}x{best[1]}", (W / best[0], 1.0 if W <= best[0] else (W / best[0]) ** 0.5, D / best[1])


def infill(cx: Ctx):
    """Second ring of houses, gardens and yard trees between the street fronts and the wall."""
    rng = cx.rng; Vx, Vz = T.V
    taken = []
    for (name, kind, bx, bz, yaw_d, w, d, floors, style, doors, hall) in BUILDINGS:
        taken.append((bx, bz, math.hypot(w, d) + 3.0))
    names = iter(["Ash", "Barley", "Corvin", "Dell", "Ember", "Flint", "Gorse", "Heath", "Isen", "Jory", "Kell", "Lark", "Marsh", "Nye", "Orrin",
                  "Penn", "Quill", "Rowan", "Sorrel", "Tansy", "Umber", "Vale", "Wick", "Yew", "Zeal", "Brack", "Crane", "Dorn", "Ewan", "Fell"])
    cx.gardens = []
    lots = []
    for gx in np.arange(-118, 119, 17.0):
        for gz in np.arange(-118, 119, 17.0):
            x = gx + rng.uniform(-3, 3); z = gz + rng.uniform(-3, 3)
            r = math.hypot(x, z)
            if r > 116 or r < 34: continue
            if abs(x) < 15 or abs(z) < 17: continue
            lots.append((x, z))
    rng.shuffle(lots)
    for (x, z) in lots:
        if any(math.hypot(x - tx, z - tz) < tr + 6.5 for (tx, tz, tr) in taken): continue
        roll = rng.random()
        if roll < 0.62:
            w = int(rng.choice([3, 3, 4])); d = int(rng.choice([3, 4, 4])); floors = 2 if rng.random() < 0.3 else 1
            if abs(x) < abs(z): yaw = -90 if x > 0 else 90
            else: yaw = 180 if z > 0 else 0
            try: nm = next(names)
            except StopIteration: nm = f"Lot{len(taken)}"
            BUILDINGS.append((f"House_{nm}", "house", float(x), float(z), yaw, w, d, floors, "plaster" if rng.random() < 0.7 else "brick", None, False))
            taken.append((x, z, math.hypot(w, d) + 3.0))
        elif roll < 0.9:
            cx.gardens.append((x, z, rng.uniform(0, math.pi)))
            taken.append((x, z, 7.5))
        else:
            taken.append((x, z, 5.0)); cx.gardens.append((x, z, None))


def village(cx: Ctx):
    rng = cx.rng
    P = "Village/Buildings"
    vmesh = cx.m("Village_Stonework_And_Furniture", "Village")
    for (name, kind, bx, bz, yaw_d, w, d, floors, style, doors, hall) in BUILDINGS:
        yaw = math.radians(yaw_d); W, D = 2 * w, 2 * d
        c = np.array([T.V[0] + bx, Y0, T.V[1] + bz])
        Rb = rot_y(yaw)
        node = f"{P}/{name}"
        if doors is None: doors = [("front", w // 2)]
        cx.excl.append((c[0], c[2], math.hypot(W, D) / 2 + 3, 'building'))
        # plinth + steps
        vmesh.box("Stone_Foundation", loc(c, yaw, 0, -0.42, 0), (W + 0.9, 0.9, D + 0.9), Rb, tile=2.0)
        cx.colbox("Collisions/Village", f"{name}_floor", loc(c, yaw, 0, -0.42, 0), (W + 0.9, 0.9, D + 0.9), Rb)
        sides = {"front": (w, 0.0, lambda i: (-W / 2 + 1 + 2 * i, D / 2)), "back": (w, math.pi, lambda i: (W / 2 - 1 - 2 * i, -D / 2)),
                 "right": (d, math.pi / 2, lambda i: (W / 2, D / 2 - 1 - 2 * i)), "left": (d, -math.pi / 2, lambda i: (-W / 2, -D / 2 + 1 + 2 * i))}
        for f in range(floors):
            y = f * 3.0
            for side, (n_mod, syaw, posf) in sides.items():
                for i in range(n_mod):
                    lx, lz = posf(i)
                    is_door = f == 0 and (side, i) in doors
                    brick = style == "brick" and (f == 0 or hall)
                    fam = "Wall_UnevenBrick" if brick else "Wall_Plaster"
                    if is_door:
                        piece = f"{fam}_Door_Flat"
                    else:
                        r = rng.random()
                        if r < 0.38 and not (kind in ("warehouse", "barn") and f == 0):
                            piece = f"{fam}_Window_Wide_Flat" if r < 0.25 else f"{fam}_Window_Thin_Round"
                        elif fam == "Wall_Plaster" and f > 0 and r < 0.62:
                            piece = "Wall_Plaster_WoodGrid"
                        else:
                            piece = f"{fam}_Straight"
                    Rw = rot_y(yaw + syaw)
                    cx.asset(VK + piece, node, f"{side}_{f}_{i}", loc(c, yaw, lx, y, lz), Rw)
                    if "Window_Wide" in piece:
                        cx.asset(VK + "Window_Wide_Flat1", node, f"win_{side}_{f}_{i}", loc(c, yaw, lx, y, lz), Rw)
                        if rng.random() < 0.5: cx.asset(VK + "WindowShutters_Wide_Flat_Open", node, f"shut_{side}_{f}_{i}", loc(c, yaw, lx, y, lz), Rw)
                    elif "Window_Thin" in piece:
                        cx.asset(VK + "Window_Thin_Round1", node, f"win_{side}_{f}_{i}", loc(c, yaw, lx, y, lz), Rw)
                    if is_door:
                        # door leaf swung open inside, hinge on the left edge of the opening
                        hx, hz = lx - 0.6 * math.cos(syaw), lz + 0.6 * math.sin(syaw)
                        inward = -0.22
                        nx_, nz_ = math.sin(syaw), math.cos(syaw)
                        cx.asset(VK + "Door_1_Flat", node, f"door_{side}", loc(c, yaw, hx + nx_ * inward, 0.0, hz + nz_ * inward), rot_y(yaw + syaw + math.radians(100)))
                        # step
                        vmesh.box("Stone_Foundation", loc(c, yaw, lx + nx_ * (0.95 + 0.45), -0.12, lz + nz_ * (0.95 + 0.45)), (1.8, 0.3, 0.9), rot_y(yaw + syaw))
                # corner at the +x end of this side
                ex, ez = posf(n_mod - 1); ex2 = ex + math.cos(syaw) * 1.0; ez2 = ez - math.sin(syaw) * 1.0
                cx.asset(VK + ("Corner_Exterior_Brick" if (style == "brick" and (f == 0 or hall)) else "Corner_Exterior_Wood"), node, f"corner_{side}_{f}", loc(c, yaw, ex2, y, ez2), rot_y(yaw + syaw))
        # floors
        for i in range(w):
            for j in range(d):
                lx = -W / 2 + 1 + 2 * i; lz = -D / 2 + 1 + 2 * j
                cx.asset(VK + "Floor_WoodDark", node, f"floor_{i}_{j}", loc(c, yaw, lx, 0.02, lz), Rb)
                if floors > 1 and not hall:
                    cx.asset(VK + "Floor_WoodDark", node, f"floor2_{i}_{j}", loc(c, yaw, lx, 3.0, lz), Rb)
        # roof + gables
        top = floors * 3.0
        rname, rs = roof_for(W, D)
        cx.asset(VK + rname, node, "roof", loc(c, yaw, 0, top, 0), Rb, list(rs))
        gname = f"Roof_Front_Brick{min(8, W)}" if W in (2, 4, 6, 8) else "Roof_Front_Brick8"
        gs = 1.0 if W <= 8 else W / 8.0
        cx.asset(VK + gname, node, "gable_front", loc(c, yaw, 0, top, D / 2), Rb, [gs, gs ** 0.6, 1])
        cx.asset(VK + gname, node, "gable_back", loc(c, yaw, 0, top, -D / 2), rot_y(yaw + math.pi), [gs, gs ** 0.6, 1])
        if kind in ("tavern", "smithy", "house") and rng.random() < (1.0 if kind != "house" else 0.6):
            chx = W / 2 - 1.2 if kind != "tavern" else 3.9
            cx.asset(VK + "Prop_Chimney", node, "chimney", loc(c, yaw, chx, top + 0.6, -1.5), Rb)
        # wall collisions with door gaps
        hgt = floors * 3.0
        for side, (n_mod, syaw, posf) in sides.items():
            L_ = 2 * n_mod
            gaps = sorted([posf(i) for (s2, i) in doors if s2 == side])
            # express along-side coordinate u in [-L/2, L/2]
            us = []
            for (gx_, gz_) in gaps:
                u = gx_ if side == "front" else (-gx_ if side == "back" else (-gz_ if side == "right" else gz_))
                us.append(u)
            segs = []; start = -L_ / 2
            for u in sorted(us):
                segs.append((start, u - 0.7)); start = u + 0.7
            segs.append((start, L_ / 2))
            for (u0, u1) in segs:
                if u1 - u0 < 0.05: continue
                um = (u0 + u1) / 2
                if side == "front": lx, lz = um, D / 2 - 0.1
                elif side == "back": lx, lz = -um, -D / 2 + 0.1
                elif side == "right": lx, lz = W / 2 - 0.1, -um
                else: lx, lz = -W / 2 + 0.1, um
                cx.colbox("Collisions/Village", f"{name}_{side}", loc(c, yaw, lx, hgt / 2, lz), (u1 - u0, hgt, 0.4), rot_y(yaw + syaw))
            for (u, (gx_, gz_)) in zip(us, gaps):
                if side == "front": lx, lz = u, D / 2 - 0.1
                elif side == "back": lx, lz = -u, -D / 2 + 0.1
                elif side == "right": lx, lz = W / 2 - 0.1, -u
                else: lx, lz = -W / 2 + 0.1, u
                cx.colbox("Collisions/Village", f"{name}_{side}_lintel", loc(c, yaw, lx, (2.3 + hgt) / 2, lz), (1.4, hgt - 2.3, 0.4), rot_y(yaw + syaw))
        interior(cx, vmesh, name, kind, c, yaw, W, D, floors, hall, node)


def interior(cx, vm, name, kind, c, yaw, W, D, floors, hall, node):
    R = rot_y(yaw); rng = cx.rng
    def B(mat, lx, ly, lz, sx, sy, sz, col=(1, 1, 1, 1), extra_yaw=0.0, cb=True):
        vm.box(mat, loc(c, yaw, lx, ly, lz), (sx, sy, sz), rot_y(yaw + extra_yaw), col, tile=1.0)
        if cb and sy > 0.35: cx.colbox("Collisions/Village", f"{name}_furn", loc(c, yaw, lx, ly, lz), (sx, sy, sz), rot_y(yaw + extra_yaw))
    def CYL(mat, lx, ly, lz, r, h, col=(1, 1, 1, 1), segs=12, R2=None):
        Rr = R if R2 is None else R @ R2
        vm.cyl(mat, loc(c, yaw, lx, ly, lz), r, r, h, segs, Rr, col, tile=1.0)
    def table(lx, lz, round_=True):
        CYL("Wood_Dark", lx, 0.0, lz, 0.12, 0.72); CYL("Wood_Dark", lx, 0.72, lz, 0.72 if round_ else 0.6, 0.06)
        cx.colbox("Collisions/Village", f"{name}_table", loc(c, yaw, lx, 0.4, lz), (1.2, 0.8, 1.2), R)
        for k in range(4):
            a = k * math.pi / 2 + 0.4; sx_, sz_ = lx + math.cos(a) * 1.05, lz + math.sin(a) * 1.05
            CYL("Wood_Dark", sx_, 0.0, sz_, 0.2, 0.46, WOOD)
    def lamp(lx, ly, lz, energy=1.6, rng_=9.0):
        vm.box("Lantern_Glow", loc(c, yaw, lx, ly, lz), (0.22, 0.3, 0.22), R)
        vm.box("Iron", loc(c, yaw, lx, ly + 0.2, lz), (0.3, 0.06, 0.3), R)
        cx.light(node, f"{name}_lamp", loc(c, yaw, lx, ly - 0.1, lz), energy=energy, rng=rng_)
    if kind == "tavern":
        # bar counter, shelves, kegs, hearth, tables
        B("Wood_Dark", -1.4, 0.53, -3.7, 5.6, 1.06, 0.75); B("Wood_Dark", -1.4, 1.1, -3.65, 6.0, 0.08, 1.0, WOOD, cb=False)
        B("Wood_Dark", -1.4, 1.35, -6.45, 5.6, 2.7, 0.4, WOOD_D)
        for sy in (0.9, 1.6, 2.3):
            B("Wood_Dark", -1.4, sy, -6.2, 5.6, 0.05, 0.42, WOOD, cb=False)
            for k in range(11):
                if rng.random() < 0.75:
                    CYL("Glass_Bottle", -4.0 + k * 0.5 + rng.uniform(-0.1, 0.1), sy + 0.03, -6.2, 0.06, 0.28 + rng.uniform(0, 0.08), (rng.uniform(0.6, 1), rng.uniform(0.6, 1), rng.uniform(0.5, 0.8), 1), segs=8)
        for k in range(3):
            CYL("Wood_Dark", 2.0 + k * 0.95, 0.55, -6.1, 0.45, 0.95, WOOD, R2=rot_x(math.pi / 2))
        B("Wood_Dark", 2.95, 0.3, -6.1, 3.0, 0.1, 0.9, WOOD_D, cb=False)
        # hearth on the right wall
        B("Stone_Wall", 4.35, 1.35, -1.2, 0.9, 2.7, 3.0); B("Void", 3.89, 0.6, -1.2, 0.05, 0.9, 1.6, cb=False)
        B("Stone_Wall", 3.95, 1.55, -1.2, 0.5, 0.18, 3.2, cb=False)
        vm.box("Ember_Glow", loc(c, yaw, 4.0, 0.2, -1.2), (0.4, 0.25, 1.1), R)
        cx.light(node, "Tavern_hearth_fire", loc(c, yaw, 3.4, 0.7, -1.2), color=(1.0, 0.45, 0.18), energy=4.0, rng=10.0, shadow=True)
        for (tx, tz) in ((-3.0, 0.6), (2.5, 0.2), (-3.0, 4.0), (2.5, 3.6)): table(tx, tz)
        B("Cloth_Red", 0.0, 0.01, 2.0, 2.6, 0.02, 5.0, (0.8, 0.8, 0.8, 1), cb=False)
        lamp(-1.4, 2.6, -2.5, 2.2, 11.0); lamp(0.0, 4.6, 2.0, 2.4, 13.0)
        cx.marker("Spawn_Markers/NPC", "NPC_Tavern", loc(c, yaw, -1.4, 0.0, -5.05), yaw + math.pi, dict(role="tavern_keeper", note="Behind the bar counter; faces the door"))
        cx.out.man['stats'].setdefault('npc_space', {})['NPC_Tavern'] = "1.55 m between counter (z=-3.33) and shelves (z=-6.25)"
    elif kind == "auction":
        B("Wood_Dark", 0.0, 0.35, -5.7, 7.0, 0.7, 3.2)
        for k, z in enumerate((-3.85, -3.35)):
            B("Stone_Foundation", 0.0, 0.12 + 0.23 * (1 - k), z, 2.6, 0.24 + 0.46 * (1 - k) if False else 0.24, 0.5)
        B("Wood_Dark", 0.0, 0.7 + 0.57, -4.7, 0.8, 1.15, 0.55, WOOD)
        B("Cloth_Red", 0.0, 0.71, -5.7, 6.6, 0.02, 2.8, (1, 1, 1, 1), cb=False)
        for sx in (-2.7, 2.7):
            B("Stone_Wall", sx, 0.7 + 0.5, -6.1, 0.8, 1.0, 0.8)
            B("Gold", sx, 1.72, -6.1, 0.35, 0.35, 0.25, cb=False)
        for sx in (-4.9, 4.9):
            B("Wood_Dark", sx, 0.45, -1.5, 0.9, 0.9, 2.2); B("Glass_Bottle", sx, 0.95, -1.5, 0.8, 0.12, 2.0, (0.7, 0.85, 0.9, 1), cb=False)
            B("Iron", sx, 1.07, -1.9, 0.3, 0.12, 0.6, cb=False); B("Gold", sx, 1.07, -1.0, 0.25, 0.1, 0.25, cb=False)
        for row in range(4):
            z = 0.4 + row * 1.7
            for sx in (-3.0, 3.0):
                B("Wood_Dark", sx, 0.45, z, 3.2, 0.12, 0.5, WOOD); B("Wood_Dark", sx, 0.2, z, 3.0, 0.4, 0.3, WOOD_D, cb=False)
                B("Wood_Dark", sx, 0.8, z + 0.25, 3.2, 0.6, 0.08, WOOD)
        for sx in (-3.5, 0.0, 3.5):
            vm.quad("Banner", [loc(c, yaw, sx - 0.8, 4.8, -7.55), loc(c, yaw, sx + 0.8, 4.8, -7.55), loc(c, yaw, sx + 0.8, 1.6, -7.55), loc(c, yaw, sx - 0.8, 1.6, -7.55)][::-1], uvs=[(1, 0), (0, 0), (0, 1), (1, 1)][::-1])
        lamp(0.0, 4.8, -4.5, 3.0, 14.0); lamp(0.0, 4.8, 3.0, 2.6, 14.0)
        cx.marker("Spawn_Markers/NPC", "NPC_Auctioneer", loc(c, yaw, 0.0, 0.7, -5.75), yaw + math.pi, dict(role="auctioneer", note="On the podium behind the lectern"))
    elif kind == "shop":
        B("Wood_Dark", 0.9, 0.5, -1.2, 4.4, 1.0, 0.75); B("Wood_Dark", 0.9, 1.04, -1.2, 4.7, 0.07, 0.95, WOOD, cb=False)
        B("Wood_Dark", 0.0, 1.2, -4.45, 7.2, 2.4, 0.45, WOOD_D)
        for sy in (0.7, 1.35, 2.0):
            B("Wood_Dark", 0.0, sy, -4.2, 7.0, 0.05, 0.45, WOOD, cb=False)
            for k in range(9):
                r = rng.random(); xx = -3.2 + k * 0.8
                if r < 0.35: B("Cloth_Canvas", xx, sy + 0.2, -4.2, 0.45, 0.4, 0.35, cb=False)
                elif r < 0.7: CYL("Glass_Bottle", xx, sy + 0.03, -4.2, 0.12, 0.3, (0.75, 0.6, 0.45, 1), segs=8)
                else: B("Wood_Dark", xx, sy + 0.12, -4.2, 0.5, 0.24, 0.35, WOOD, cb=False)
        B("Wood_Dark", 3.45, 1.1, 1.5, 0.5, 2.2, 3.0, WOOD_D)
        B("Wood_Dark", -3.55, 1.0, 1.0, 0.3, 2.0, 1.6, WOOD_D)
        for k in range(3): B("Iron", -3.4, 1.2, 0.5 + k * 0.5, 0.05, 1.5, 0.12, cb=False)
        B("Iron", 1.6, 1.15, -1.2, 0.5, 0.15, 0.3, cb=False); B("Gold", 0.2, 1.1, -1.3, 0.25, 0.06, 0.25, cb=False)
        lamp(0.5, 2.6, -1.5, 2.0, 10.0)
        cx.marker("Spawn_Markers/NPC", "NPC_Shopkeeper", loc(c, yaw, 0.9, 0.0, -2.75), yaw + math.pi, dict(role="shopkeeper", note="Behind the counter, 1.4 m clear to the shelves"))
    elif kind == "smithy":
        # forge canopy on the -x side outside the building
        ox = -W / 2 - 3.2
        for (px, pz) in ((ox - 2.6, -3.0), (ox + 2.6, -3.0), (ox - 2.6, 3.0), (ox + 2.6, 3.0)):
            CYL("Wood_Dark", px, -0.45, pz, 0.16, 3.5, WOOD_D)
        B("Wood_Dark", ox, 3.15, 0.0, 6.0, 0.18, 7.0, WOOD, extra_yaw=0.0, cb=False)
        B("Stone_Wall", ox - 1.4, 0.1, -1.0, 1.8, 1.1, 1.8); vm.box("Ember_Glow", loc(c, yaw, ox - 1.4, 0.67, -1.0), (1.2, 0.08, 1.2), R)
        B("Iron", ox + 0.8, 0.05, 0.6, 0.5, 0.8, 0.5); B("Iron", ox + 0.8, 0.5, 0.6, 1.0, 0.25, 0.4)
        CYL("Wood_Dark", ox + 1.8, -0.45, -1.8, 0.45, 0.85, WOOD)
        cx.light(node, "Forge_fire", loc(c, yaw, ox - 1.4, 1.2, -1.0), color=(1.0, 0.42, 0.15), energy=4.0, rng=11.0, shadow=True)
        cx.colbox("Collisions/Village", f"{name}_forge", loc(c, yaw, ox - 1.4, 0.1, -1.0), (1.8, 1.1, 1.8), R)
        B("Wood_Dark", 0, 0.45, -3.4, 3.0, 0.9, 0.8); lamp(0, 2.5, 0)
    elif kind in ("warehouse", "barn", "workshop"):
        for k in range(8):
            px = rng.uniform(-W / 2 + 1, W / 2 - 1); pz = rng.uniform(-D / 2 + 1, -0.5)
            cx.asset(VK + "Prop_Crate", node, "crate", loc(c, yaw, px, 0.02, pz), rot_y(yaw + rng.uniform(-0.3, 0.3)), rng.uniform(0.8, 1.05))
        if kind == "barn":
            for k in range(4): B("Straw", -W / 2 + 1.5, 0.45, -D / 2 + 1.5 + k * 1.6, 1.4, 0.9, 1.2)
        lamp(0, 2.5, 0, 1.2, 9)
    elif kind in ("barracks", "guard"):
        for k in range(min(4, int(D // 2))):
            B("Wood_Dark", -W / 2 + 1.2, 0.35, -D / 2 + 1.3 + k * 2.0, 2.0, 0.5, 0.9, WOOD)
            B("Cloth_Canvas", -W / 2 + 1.2, 0.62, -D / 2 + 1.3 + k * 2.0, 1.9, 0.08, 0.85, cb=False)
        B("Wood_Dark", W / 2 - 0.4, 1.0, -1.0, 0.4, 2.0, 2.4, WOOD_D)
        for k in range(4): B("Iron", W / 2 - 0.55, 1.2, -2.0 + k * 0.6, 0.05, 1.6, 0.1, cb=False)
        lamp(0, 2.5, 0, 1.4, 9)
    else:  # house
        B("Wood_Dark", -W / 2 + 1.2, 0.3, -D / 2 + 1.3, 2.0, 0.55, 1.3, WOOD)
        B("Cloth_Green", -W / 2 + 1.2, 0.6, -D / 2 + 1.3, 1.9, 0.1, 1.25, cb=False)
        table(W / 2 - 1.5, 0.0, False)
        B("Wood_Dark", W / 2 - 0.6, 0.35, -D / 2 + 0.7, 1.0, 0.6, 0.6, WOOD_D)
        if rng.random() < 0.5: lamp(0, 2.4, 0, 1.0, 7)


def village_props(cx: Ctx):
    rng = cx.rng; vm = cx.m("Village_Props", "Village/Props")
    Vx, Vz = T.V; y = T.VILLAGE_H
    # well in the square
    vm.cyl("Stone_Wall", (Vx, y, Vz), 1.6, 1.6, 0.95, 20, tile=1.5); vm.cyl("Void", (Vx, y + 0.9, Vz), 1.25, 1.25, 0.06, 20)
    for sx in (-1.3, 1.3): vm.box("Wood_Dark", (Vx + sx, y + 1.9, Vz), (0.2, 2.0, 0.2), color=WOOD_D)
    vm.box("Wood_Dark", (Vx, y + 2.95, Vz), (3.0, 0.18, 0.2), color=WOOD_D); vm.prism("Roof_Tiles", (Vx, y + 3.0, Vz), 3.4, 1.0, 2.2)
    cx.colbox("Collisions/Village", "Well", (Vx, y + 0.5, Vz), (3.2, 1.0, 3.2))
    # notice board
    nb = (Vx + 9, y, Vz - 9)
    for sx in (-1.0, 1.0): vm.box("Wood_Dark", (nb[0] + sx, y + 1.2, nb[2]), (0.16, 2.4, 0.16), color=WOOD_D)
    vm.box("Wood_Dark", (nb[0], y + 1.7, nb[2]), (2.4, 1.2, 0.1), color=WOOD); vm.prism("Roof_Tiles", (nb[0], y + 2.4, nb[2]), 2.8, 0.6, 0.8)
    for k in range(5):
        vm.box("Cloth_Canvas", (nb[0] - 0.8 + k * 0.4 + rng.uniform(-0.05, 0.05), y + 1.6 + rng.uniform(-0.3, 0.3), nb[2] + 0.06), (0.3, 0.38, 0.01))
    # market stalls around the square (outside the 6 m main lanes)
    for k, a in enumerate((35, 145, 215, 325)):
        ar = math.radians(a); px, pz = Vx + math.cos(ar) * 15.5, Vz + math.sin(ar) * 15.5; yaw = -ar + math.pi / 2
        R = rot_y(yaw)
        for (lx, lz) in ((-1.6, -0.9), (1.6, -0.9), (-1.6, 0.9), (1.6, 0.9)):
            p = np.array([px, y, pz]) + R @ np.array([lx, 0, lz]); vm.box("Wood_Dark", p + [0, 1.25, 0], (0.12, 2.5, 0.12), color=WOOD_D)
        vm.box("Wood_Dark", (px, y + 0.85, pz), (3.2, 0.1, 1.4), R, WOOD)
        vm.box(["Cloth_Red", "Cloth_Canvas", "Cloth_Green", "Cloth_Canvas"][k], (px, y + 2.55, pz), (3.6, 0.06, 2.2), R @ rot_x(0.12))
        for j in range(5):
            p = np.array([px, y, pz]) + R @ np.array([-1.2 + j * 0.6, 0, 0]); vm.box(["Cloth_Canvas", "Straw", "Wood_Dark"][j % 3], p + [0, 1.0, 0], (0.4, 0.25, 0.4), R)
        cx.colbox("Collisions/Village", f"Stall_{k}", (px, y + 0.45, pz), (3.2, 0.9, 1.4), R)
    # lantern posts along streets
    k = 0
    for s in np.arange(-128, 129, 16):
        if abs(s) < 24: continue
        for (px, pz, side) in ((Vx + 4.6 * (1 if k % 2 else -1), Vz + s, 0), (Vx + s, Vz + 4.4 * (1 if k % 2 else -1), 1)):
            lantern_post(cx, vm, "Village/Props", px, y, pz, light=(k % 2 == 0), name=f"Street_Lantern_{k}")
            k += 1
    for a in range(0, 360, 45):
        ar = math.radians(a + 22.5); lantern_post(cx, vm, "Village/Props", Vx + math.cos(ar) * 23.5, y, Vz + math.sin(ar) * 23.5, light=True, name=f"Square_Lantern_{a}")
    # crates / barrels / carts beside buildings, off the lanes
    spots = [(-12, -30), (12, -32), (-36, 12), (36, -12), (-60, 24), (60, 24), (-100, -24), (100, 24), (24, 60), (-24, 70), (24, -80), (-24, -100)]
    for (sx, sz) in spots:
        px, pz = Vx + sx, Vz + sz
        for j in range(rng.integers(2, 5)):
            if rng.random() < 0.5:
                cx.asset(VK + "Prop_Crate", "Village/Props", "crate", (px + rng.uniform(-1.5, 1.5), y, pz + rng.uniform(-1.5, 1.5)), rot_y(rng.uniform(0, 6.28)), rng.uniform(0.75, 1.0))
            else:
                vm.cyl("Wood_Dark", (px + rng.uniform(-1.5, 1.5), y, pz + rng.uniform(-1.5, 1.5)), 0.42, 0.42, 0.95, 12, color=WOOD, tile=1.0)
    for (sx, sz, a) in ((-30, 30, 0.4), (40, -30, 1.8), (-70, -24, 3.0), (80, 26, 0.0)):
        cx.asset(VK + "Prop_Wagon", "Village/Props", "Cart", (Vx + sx, y, Vz + sz), rot_y(a))
    # vegetable gardens with fences, and yard trees
    for (gx, gz, a) in getattr(cx, "gardens", []):
        px, pz = Vx + gx, Vz + gz
        if a is None:
            cx.asset(NK + ["CommonTree_2", "CommonTree_4", "TwistedTree_3"][rng.integers(0, 3)], "Village/Gardens", "Yard_Tree", (px, y, pz), rot_y(rng.uniform(0, 6.28)), 1.0 if rng.random() < 0.6 else 0.55)
            continue
        R = rot_y(a); W2, D2 = 4.0, 3.0
        for side in range(4):
            for j in range(4 if side % 2 == 0 else 3):
                if side == 0 and j == 1: continue  # gate gap
                if side % 2 == 0: lx, lz, yaw = -W2 + 1 + 2 * j, (D2 if side == 0 else -D2), 0.0
                else: lx, lz, yaw = (W2 if side == 1 else -W2), -D2 + 1 + 2 * j, math.pi / 2
                p = np.array([px, y, pz]) + R @ np.array([lx, 0, lz])
                cx.asset(VK + "Prop_WoodenFence_Single", "Village/Gardens", "Fence", p, rot_y(a + yaw))
        for row in range(4):
            for j in range(5):
                p = np.array([px, y, pz]) + R @ np.array([-3.0 + j * 1.5, 0, -2.1 + row * 1.4])
                cx.asset(NK + ["Plant_7_Big", "Clover_1", "Clover_2", "Plant_1_Big"][(row + j) % 4], "Village/Gardens", "Crop", p, rot_y(rng.uniform(0, 6.28)), rng.uniform(0.7, 1.0))
        vm.box("Soil", (px, y + 0.01, pz), (7.6, 0.04, 5.6), R)
    # benches around the square
    for a in range(0, 360, 90):
        ar = math.radians(a + 45 + 8); px, pz = Vx + math.cos(ar) * 9, Vz + math.sin(ar) * 9
        vm.box("Wood_Dark", (px, y + 0.42, pz), (1.8, 0.1, 0.45), rot_y(-ar), WOOD); vm.box("Wood_Dark", (px, y + 0.2, pz), (1.6, 0.4, 0.3), rot_y(-ar), WOOD_D)


def lantern_post(cx, vm, parent, x, y, z, light=True, name="Lantern", h=3.2, energy=2.2):
    vm.box("Wood_Dark", (x, y + h / 2, z), (0.18, h, 0.18), color=WOOD_D)
    vm.box("Wood_Dark", (x + 0.35, y + h - 0.1, z), (0.8, 0.1, 0.1), color=WOOD_D)
    vm.box("Iron", (x + 0.65, y + h - 0.28, z), (0.32, 0.06, 0.32)); vm.box("Lantern_Glow", (x + 0.65, y + h - 0.5, z), (0.24, 0.36, 0.24))
    vm.box("Iron", (x + 0.65, y + h - 0.72, z), (0.3, 0.05, 0.3))
    if light: cx.light(parent, name, (x + 0.65, y + h - 0.6, z), energy=energy, rng=14.0)


# ====================================================================== DEFENSES
GATES = {"North_Forest_Gate": -90.0, "West_Forest_Gate": 180.0, "East_Lake_Gate": 0.0, "South_Gate": 90.0}


def defenses(cx: Ctx):
    rng = cx.rng; t = cx.t
    P = "Village_Defenses"
    wm = cx.m("Village_Wall_Stone", P); rep = cx.m("Village_Wall_Repairs", P); tw = cx.m("Village_Towers_And_Gates", P)
    Vx, Vz = T.V; y = T.VILLAGE_H; R0 = T.WALL_R
    H_W = 7.0; TH = 2.6
    gate_half = 7.2 / R0  # radians half-gap at the gates (incl. flanking towers)
    gate_ang = {k: math.radians(v) for k, v in GATES.items()}
    def in_gate(a):
        for g in gate_ang.values():
            if abs((a - g + math.pi) % math.tau - math.pi) < gate_half: return True
        return False
    nseg = 72
    angs = np.linspace(-math.pi, math.pi, nseg, endpoint=False)
    forest_side = lambda a: math.cos(a) < 0.3 and math.sin(a) < 0.5   # west & north arcs face the forest
    breaches = {7, 15, 22, 46, 52}
    for k, a0 in enumerate(angs):
        a1 = a0 + math.tau / nseg
        sub = 4
        for s in range(sub):
            aa = a0 + (a1 - a0) * s / sub; ab = a0 + (a1 - a0) * (s + 1) / sub
            am = (aa + ab) / 2
            if in_gate(am): continue
            p0 = np.array([Vx + math.cos(aa) * R0, Vz + math.sin(aa) * R0]); p1 = np.array([Vx + math.cos(ab) * R0, Vz + math.sin(ab) * R0])
            mid = (p0 + p1) / 2; L_ = np.linalg.norm(p1 - p0) + 0.15
            yaw = -am + math.pi / 2  # local +z points outward (radial)
            Rw = rot_y(yaw)
            out_n = np.array([math.cos(am), 0, math.sin(am)])
            breach = k in breaches and forest_side(am) and s in (1, 2)
            if breach:
                # broken stone base + log palisade repair
                hb = 2.2 + rng.uniform(-0.4, 0.6)
                wm.box("Stone_Wall", (mid[0], y + hb / 2 - 0.3, mid[1]), (L_, hb + 0.6, TH), Rw, tile=3.0)
                for j in range(int(L_ / 0.55)):
                    off = -L_ / 2 + 0.3 + j * 0.55; p = np.array([mid[0], 0, mid[1]]) + Rw @ np.array([off, 0, 0.3])
                    hh = 7.4 + rng.uniform(-0.4, 0.5)
                    rep.cyl("Wood_Palisade", (p[0], y + hb - 0.6, p[2]), 0.27, 0.25, hh - hb + 0.6, 7, tile=1.2)
                    rep.cyl("Wood_Palisade", (p[0], y + hh, p[2]), 0.25, 0.02, 0.6, 7, tile=1.2)
                for yy in (y + 3.6, y + 6.0):
                    rep.box("Wood_Dark", (mid[0], yy, mid[1]) + Rw @ np.array([0, 0, -0.15]), (L_, 0.22, 0.22), Rw, WOOD_D)
                # inner shoring beams
                for off in (-L_ / 3, L_ / 3):
                    p = np.array([mid[0], y, mid[1]]) + Rw @ np.array([off, 0, -2.6])
                    rep.box("Wood_Dark", p + [0, 2.2, 0], (0.28, 5.0, 0.28), Rw @ rot_x(-0.45), WOOD_D)
                cx.colbox("Collisions/Defenses", f"Wall_breach_{k}_{s}", (mid[0], y + 4.0, mid[1]), (L_, 8.0, TH), Rw)
                for j in range(6):
                    p = np.array([mid[0], 0, mid[1]]) + Rw @ np.array([rng.uniform(-L_ / 2, L_ / 2), 0, rng.uniform(2.0, 4.5)])
                    cx.asset(VK + f"Prop_Brick{rng.integers(1, 5)}", "Village_Defenses/Rubble", "rubble", (p[0], cx.ground(p[0], p[2]) + 0.05, p[2]), rot_y(rng.uniform(0, 6.28)), rng.uniform(1.6, 3.0))
                cx.decal(P, "Scorch", np.array([mid[0], y + 3.0, mid[1]]) + out_n * (TH / 2 + 0.05), out_n, 4.5)
                continue
            patched = (k * 7 + s) % 11 == 0
            wm.box("Stone_Wall" if not patched else "Stone_Repair", (mid[0], y + H_W / 2 - 0.4, mid[1]), (L_, H_W + 0.8, TH), Rw, tile=3.0)
            cx.colbox("Collisions/Defenses", f"Wall_{k}_{s}", (mid[0], y + H_W / 2, mid[1]), (L_, H_W, TH), Rw)
            # walkway lip + merlons on the outer edge
            nm = max(1, int(L_ / 2.3))
            for j in range(nm):
                if rng.random() < (0.16 if forest_side(am) else 0.06): continue
                off = -L_ / 2 + (j + 0.5) * L_ / nm
                p = np.array([mid[0], 0, mid[1]]) + Rw @ np.array([off, 0, TH / 2 - 0.4])
                mh = 1.3 if rng.random() > 0.12 else rng.uniform(0.5, 0.9)
                wm.box("Stone_Wall", (p[0], y + H_W + mh / 2, p[2]), (1.25, mh, 0.8), Rw, tile=3.0)
            # claw marks + soot on the forest side
            if forest_side(am) and rng.random() < 0.45:
                base = np.array([mid[0], y, mid[1]]) + out_n * (TH / 2 + 0.02)
                tang = np.array([-math.sin(am), 0, math.cos(am)])
                ox = rng.uniform(-L_ / 3, L_ / 3); oy = rng.uniform(1.0, 3.0); tilt = rng.uniform(-0.35, 0.35)
                for j in range(4):
                    p = base + tang * (ox + j * 0.16) + np.array([0, oy, 0])
                    rep.box("Void", p, (0.05, 1.7, 0.06), Rw @ rot_z(tilt))
            if forest_side(am) and rng.random() < 0.22:
                cx.decal(P, "Scorch", np.array([mid[0], y + rng.uniform(1.5, 4.0), mid[1]]) + out_n * (TH / 2 + 0.05), out_n, rng.uniform(2.5, 4.5))
        # towers every 6 segments (not inside gates)
        if k % 6 == 0 and not in_gate(a0 + 0.02):
            tower(cx, tw, Vx + math.cos(a0) * R0, y, Vz + math.sin(a0) * R0, 4.2, 12.0, f"Wall_Tower_{k}", light=(k % 12 == 0))
    # gatehouses
    for gname, gdeg in GATES.items():
        ga = math.radians(gdeg); forest = gname in ("North_Forest_Gate", "West_Forest_Gate")
        gatehouse(cx, tw, rep, gname, ga, forest)
    # lookout platforms inside near the forest gates
    for gdeg in (-90 + 14, 180 - 14, 180 + 14, -90 - 14):
        ga = math.radians(gdeg); px, pz = Vx + math.cos(ga) * (R0 - 9), Vz + math.sin(ga) * (R0 - 9)
        for (dx, dz) in ((-1.5, -1.5), (1.5, -1.5), (-1.5, 1.5), (1.5, 1.5)):
            tw.box("Wood_Dark", (px + dx, y + 2.6, pz + dz), (0.25, 5.2, 0.25), color=WOOD_D)
        tw.box("Wood_Dark", (px, y + 5.2, pz), (3.6, 0.2, 3.6), color=WOOD)
        for (dx, dz, sx, sz) in ((0, -1.75, 3.6, 0.1), (0, 1.75, 3.6, 0.1), (-1.75, 0, 0.1, 3.6), (1.75, 0, 0.1, 3.6)):
            tw.box("Wood_Dark", (px + dx, y + 6.0, pz + dz), (sx, 0.12, sz), color=WOOD_D)
        tw.box("Wood_Dark", (px - 1.5, y + 2.6, pz + 2.2), (0.6, 5.4, 0.08), rot_x(0.25), WOOD)  # ladder
        cx.colbox("Collisions/Defenses", "Lookout", (px, y + 2.6, pz), (3.6, 5.3, 3.6))
        lantern_post(cx, tw, P, px + 1.2, y + 5.3, pz + 1.2, light=True, name="Lookout_Lantern", h=1.4, energy=1.6)
    cx.excl.append((Vx, Vz, R0 + 16, 'village'))


def tower(cx, tw, x, y, z, r, h, name, light=False, roof=True):
    tw.cyl("Stone_Wall", (x, y - 0.6, z), r + 0.3, r, h + 0.6, 18, tile=3.0)
    for k in range(10):
        a = k * math.tau / 10
        tw.box("Stone_Wall", (x + math.cos(a) * (r - 0.4), y + h + 0.6, z + math.sin(a) * (r - 0.4)), (1.4, 1.2, 0.8), rot_y(-a + math.pi / 2), tile=3.0)
    if roof:
        tw.cyl("Roof_Tiles", (x, y + h + 1.6, z), r + 0.9, 0.15, 5.2, 18, tile=2.0)
        tw.cyl("Wood_Dark", (x, y + h + 0.2, z), 0.18, 0.18, 1.5, 6, color=WOOD_D)
    tw.box("Void", (x, y + 1.15, z), (1.2, 2.3, 2 * r + 0.06))
    cx.colbox("Collisions/Defenses", name, (x, y + h / 2, z), (2 * r, h, 2 * r))
    if light:
        cx.light("Village_Defenses", name + "_beacon", (x, y + h + 2.4, z), color=(1.0, 0.55, 0.25), energy=3.0, rng=24.0)


def gatehouse(cx, tw, rep, name, ga, forest):
    Vx, Vz = T.V; y = T.VILLAGE_H; R0 = T.WALL_R; rng = cx.rng
    out_n = np.array([math.cos(ga), 0, math.sin(ga)]); tang = np.array([-math.sin(ga), 0, math.cos(ga)])
    c = np.array([Vx, y, Vz]) + out_n * R0
    yaw = -ga + math.pi / 2; Rg = rot_y(yaw)
    half_open = 5.0
    for s in (-1, 1):
        p = c + tang * s * (half_open + 2.6)
        tower(cx, tw, p[0], y, p[2], 3.4, 13.5, f"{name}_Tower_{'L' if s < 0 else 'R'}", light=True)
        cx.light("Village_Defenses", f"{name}_torch_{s}", c + tang * s * (half_open + 0.4) + out_n * 1.8 + np.array([0, 4.2, 0]), color=(1.0, 0.5, 0.2), energy=2.8, rng=15.0)
        tw.box("Iron", c + tang * s * (half_open + 0.35) + out_n * 1.5 + np.array([0, 4.0, 0]), (0.12, 0.6, 0.12))
        tw.box("Ember_Glow", c + tang * s * (half_open + 0.35) + out_n * 1.5 + np.array([0, 4.4, 0]), (0.22, 0.3, 0.22))
    # lintel block over the 10 m opening (clear height 8.2 m)
    tw.box("Stone_Wall", c + np.array([0, 10.0, 0]), (2 * half_open + 2.0, 3.6, 3.4), Rg, tile=3.0)
    cx.colbox("Collisions/Defenses", f"{name}_lintel", c + np.array([0, 10.0, 0]), (2 * half_open + 2.0, 3.6, 3.4), Rg)
    for j in range(5):
        tw.box("Stone_Wall", c + tang * (-4 + j * 2) + out_n * 1.3 + np.array([0, 12.5, 0]), (1.2, 1.3, 0.8), Rg, tile=3.0)
    # raised portcullis (spike tips visible under the lintel at 8.3 m)
    for j in range(11):
        tw.box("Iron", c + tang * (-4.5 + j * 0.9) + out_n * 0.2 + np.array([0, 9.6, 0]), (0.12, 2.8, 0.12), Rg)
        tw.cyl("Iron", c + tang * (-4.5 + j * 0.9) + out_n * 0.2 + np.array([0, 8.05, 0]), 0.02, 0.09, 0.2, 6, Rg @ rot_x(math.pi))
    # heavy doors swung open against the inner face of the flanking walls
    for s in (-1, 1):
        hinge = c + tang * s * half_open - out_n * 1.4
        leaf_dir = -out_n
        center = hinge + leaf_dir * 2.3 + tang * s * (-0.25)
        Rl = rot_y(yaw + math.pi / 2)
        rep.box("Wood_Door", center + np.array([0, 3.7, 0]), (4.6, 7.4, 0.32), Rl, WOOD)
        for yy in (1.2, 3.7, 6.2):
            rep.box("Iron", center + np.array([0, yy, 0]) + tang * s * (-0.18), (4.5, 0.22, 0.05), Rl)
        if forest:
            for yy in (2.4, 5.0):
                rep.box("Iron", center + np.array([0, yy, 0]) + tang * s * (-0.2), (4.2, 0.9, 0.06), Rl)
            for j in range(3):
                rep.box("Void", center + np.array([rng.uniform(-1.5, 1.5), rng.uniform(1.0, 3.0), 0]) + tang * s * (0.18), (0.05, 1.3, 0.05), Rl @ rot_x(rng.uniform(-0.4, 0.4)))
        cx.colbox("Collisions/Defenses", f"{name}_door_{s}", center + np.array([0, 3.7, 0]), (4.6, 7.4, 0.32), Rl)
    # cheval-de-frise barricades outside forest gates, flanking (not blocking) the road
    if forest:
        for s in (-1, 1):
            for j in range(3):
                base = c + out_n * (9 + j * 4.2) + tang * s * (9.5 + j * 1.2)
                base[1] = cx.ground(base[0], base[2])
                Rb = rot_y(yaw + s * 0.25)
                rep.cyl("Wood_Palisade", base + np.array([0, 0.9, 0]) + Rb @ np.array([-1.8, 0, 0]), 0.18, 0.18, 3.6, 7, Rb @ rot_z(-math.pi / 2), tile=1.2)
                for q in range(5):
                    p = base + Rb @ np.array([-1.5 + q * 0.75, 0.9, 0])
                    rep.cyl("Wood_Palisade", p, 0.1, 0.02, 2.0, 6, Rb @ rot_x(0.7 if q % 2 else -0.7), tile=1.0)
                cx.colbox("Collisions/Defenses", f"{name}_barricade", base + np.array([0, 0.9, 0]), (3.8, 1.8, 1.8), Rb)
        cx.decal("Village_Defenses", "Scorch_gate", c + out_n * 1.75 + tang * 3.5 + np.array([0, 3.0, 0]), out_n, 4.0)
        cx.decal("Village_Defenses", "Scorch_gate", c + out_n * 1.75 - tang * 2.0 + np.array([0, 6.5, 0]), out_n, 3.2)


# ====================================================================== BRIDGES
def _cross(road, river):
    rs = road['samples']; vs = river['samples']
    d = np.linalg.norm(rs[:, None, :] - vs[None, :, :], axis=2)
    i, j = np.unravel_index(np.argmin(d), d.shape)
    return i, j, d[i, j]


def bridges(cx: Ctx):
    t = cx.t
    roads = {r['name']: r for r in t.roads}; rivers = {r['name']: r for r in t.rivers}
    specs = [("Old_Stone_Bridge", "Road_East_Lake_Marsh", "River_Mountain_Stream", "stone", 6.4),
             ("Outflow_Timber_Bridge", "Road_East_Lake_Marsh", "River_Lake_Outflow", "wood", 5.4),
             ("Highland_Footbridge", "Trail_Stream_Crossing", "River_Mountain_Stream", "wood", 3.4)]
    for (name, rname, vname, kind, width) in specs:
        if rname not in roads: continue
        road = roads[rname]; river = rivers[vname]
        i, j, d = _cross(road, river)
        if d > 20: print("bridge skip", name, d); continue
        rs = road['samples']; a = rs[max(0, i - 3)]; b = rs[min(len(rs) - 1, i + 3)]
        dirv = (b - a) / np.linalg.norm(b - a)
        s = river['prof'][j]; wr = river['hw0'] + (river['hw1'] - river['hw0']) * j / len(river['samples'])
        half = wr + 9.0
        mid = river['samples'][j]
        e0 = mid - dirv * half; e1 = mid + dirv * half
        h0 = cx.ground(*e0); h1 = cx.ground(*e1)
        arch = max(s + 3.2, (h0 + h1) / 2 + 1.0) - (h0 + h1) / 2
        yaw = math.atan2(dirv[0], dirv[1])  # local +z along the bridge
        Rb = rot_y(yaw)
        P = f"River_And_Lake/Bridges/{name}"
        bm = cx.m(name, P)
        nseg = 14
        for k in range(nseg):
            f0 = k / nseg; f1 = (k + 1) / nseg; fm = (f0 + f1) / 2
            def yat(f): return h0 + (h1 - h0) * f + arch * (1 - (2 * f - 1) ** 2) + 0.15
            p = e0 + (e1 - e0) * fm; y = yat(fm)
            seg_len = np.linalg.norm(e1 - e0) / nseg + 0.12
            pitch = math.atan2(yat(f1) - yat(f0), seg_len)
            Rs = Rb @ rot_x(-pitch)
            if kind == "stone":
                bm.box("Stone_Bridge", (p[0], y - 0.35, p[1]), (width, 0.7, seg_len), Rs, tile=2.5)
                for sx in (-1, 1):
                    pp = np.array([p[0], y, p[1]]) + Rb @ np.array([sx * (width / 2 - 0.25), 0.55, 0])
                    bm.box("Stone_Bridge", pp, (0.5, 1.1, seg_len), Rs, tile=2.5)
            else:
                for q in range(int(seg_len / 0.55) + 1):
                    pp = np.array([p[0], y - 0.08, p[1]]) + Rs @ np.array([0, 0, -seg_len / 2 + q * 0.55])
                    bm.box("Wood_Dark", pp, (width, 0.12, 0.5), Rs, WOOD)
                for sx in (-1, 1):
                    pp = np.array([p[0], y, p[1]]) + Rb @ np.array([sx * (width / 2 + 0.05), 0, 0])
                    bm.box("Wood_Dark", pp + np.array([0, -0.3, 0]), (0.25, 0.35, seg_len), Rs, WOOD_D)
                    bm.box("Wood_Dark", pp + np.array([0, 1.05, 0]), (0.14, 0.14, seg_len), Rs, WOOD_D)
                    bm.box("Wood_Dark", pp + np.array([0, 0.5, 0]), (0.14, 1.1, 0.14), Rb, WOOD_D)
            cx.colbox("Collisions/Bridges", f"{name}_deck_{k}", (p[0], y - 0.2, p[1]), (width, 0.4, seg_len), Rs)
            for sx in (-1, 1):
                pp = np.array([p[0], y, p[1]]) + Rb @ np.array([sx * (width / 2), 0.6, 0])
                cx.colbox("Collisions/Bridges", f"{name}_rail_{k}", pp, (0.4, 1.2, seg_len), Rs)
        # supports
        if kind == "stone":
            for sx in (-1, 1):
                p = mid + dirv * sx * (wr + 1.5)
                bm.box("Stone_Bridge", (p[0], s - 1.5 + (h0 + h1) / 4, p[1]), (width + 0.6, (h0 + h1) / 2 - s + 3.0, 2.4), Rb, tile=2.5)
            for k in range(9):
                f = k / 8; ang = math.pi * f
                p = mid + dirv * (-math.cos(ang) * (wr + 0.4))
                yy = s + 0.3 + math.sin(ang) * (arch + (h0 + h1) / 2 - s - 1.4)
                bm.box("Stone_Bridge", (p[0], yy, p[1]), (width - 0.4, 0.9, 1.6), Rb @ rot_x(-(ang - math.pi / 2) * 0.9), tile=2.5)
        else:
            for sx in (-1, 0, 1):
                p = mid + dirv * sx * (wr * 0.6)
                for side in (-1, 1):
                    pp = np.array([p[0], 0, p[1]]) + Rb @ np.array([side * width / 2, 0, 0])
                    top_y = h0 + (h1 - h0) * (0.5 + sx * 0.3) + arch * (1 - (sx * 0.6) ** 2)
                    bm.cyl("Wood_Dark", (pp[0], s - 2.2, pp[2]), 0.22, 0.2, top_y - s + 2.0, 8, color=WOOD_D, tile=1.0)
        cx.excl.append((mid[0], mid[1], half + 6, 'bridge'))
        cx.out.man['stats'].setdefault('bridges', []).append(dict(name=name, width=width, span=round(2 * half, 1), clearance=round(arch + (h0 + h1) / 2 - s, 1)))
    # marsh boardwalk (dry route through the slime marsh)
    pts = np.array([[588, 468], [598, 515], [575, 560], [610, 610], [655, 585], [690, 540]], float)
    from terrain import resample
    smp = resample(pts, 2.0)
    bm = cx.m("Marsh_Boardwalk", "River_And_Lake/Bridges/Marsh_Boardwalk")
    yb = T.MARSH_WL + 0.75
    for k in range(len(smp) - 1):
        a, b = smp[k], smp[k + 1]; m = (a + b) / 2; dv = b - a; yaw = math.atan2(dv[0], dv[1]); R = rot_y(yaw)
        g = cx.ground(*m); yy = max(yb, g + 0.35)
        bm.box("Wood_Weathered", (m[0], yy, m[1]), (2.4, 0.1, np.linalg.norm(dv) + 0.05), R, WOOD)
        if k % 2 == 0:
            for sx in (-1, 1):
                pp = np.array([m[0], 0, m[1]]) + R @ np.array([sx * 1.1, 0, 0])
                bm.cyl("Wood_Dark", (pp[0], g - 0.6, pp[2]), 0.11, 0.1, yy - g + 0.6, 6, color=WOOD_D, tile=1.0)
        cx.colbox("Collisions/Bridges", "Boardwalk", (m[0], yy - 0.1, m[1]), (2.4, 0.3, np.linalg.norm(dv) + 0.05), R)
        cx.excl.append((m[0], m[1], 2.5, 'boardwalk'))


# ====================================================================== DUNGEON ENTRANCE
def cave_gate(cx: Ctx):
    P = "Dungeon_Entrance"; t = cx.t; rng = cx.rng
    gm = cx.m("Ancient_Gate_Stonework", P); dm = cx.m("Ancient_Gate_Doors", P)
    cxp, cz = T.CAVE; y = T.CAVE_H
    fz = cz - 30.0  # facade plane
    S = "Stone_Ancient"
    # massive facade block set into the cliff, with a recessed portal 12 x 15 m
    gm.box(S, (cxp - 13.5, y + 13, fz - 7), (15, 30, 14), tile=4.0)
    gm.box(S, (cxp + 13.5, y + 13, fz - 7), (15, 30, 14), tile=4.0)
    gm.box(S, (cxp, y + 23.5, fz - 7), (12.2, 13, 14), tile=4.0)
    gm.box("Void", (cxp, y + 7.5, fz - 12), (12.2, 15.2, 6))
    # recess walls (jambs)
    for s in (-1, 1):
        gm.box(S, (cxp + s * 6.4, y + 7.5, fz - 3), (0.8, 15, 6), tile=3.0)
    # pillars, capitals, lintel, pointed pediment
    for s in (-1, 1):
        gm.box(S, (cxp + s * 8.6, y + 9.0, fz + 1.5), (3.2, 18, 3.2), tile=3.0)
        gm.box(S, (cxp + s * 8.6, y + 0.6, fz + 1.5), (4.2, 1.2, 4.2), tile=3.0)
        gm.box(S, (cxp + s * 8.6, y + 18.6, fz + 1.5), (4.0, 1.2, 4.0), tile=3.0)
        gm.box("Moss", (cxp + s * 8.6, y + 19.25, fz + 1.5), (3.6, 0.12, 3.6))
        # heavy buttress wedges
        gm.box(S, (cxp + s * 13.0, y + 5.5, fz + 3.5), (2.6, 11, 4.5), rot_x(0.32), tile=3.0)
        cx.colbox("Collisions/Dungeon_Entrance", "Pillar", (cxp + s * 8.6, y + 9.0, fz + 1.5), (3.4, 18, 3.4))
        cx.colbox("Collisions/Dungeon_Entrance", "Buttress", (cxp + s * 13.0, y + 5.5, fz + 3.5), (2.6, 11, 4.5), rot_x(0.32))
    gm.box(S, (cxp, y + 20.0, fz + 1.5), (21, 2.6, 3.6), tile=3.0)
    gm.box("Moss", (cxp - 3, y + 21.35, fz + 1.5), (9, 0.12, 3.0))
    gm.prism(S, (cxp, y + 21.3, fz + 1.5), 18, 7.5, 3.0, tile=3.0)
    # rune band on the lintel + ring seal on the pediment
    for k in range(17):
        gm.box("Rune_Glow", (cxp - 8 + k, y + 20.0 + (0.25 if k % 2 else -0.25), fz + 3.32), (0.35 if k % 3 else 0.12, 0.9, 0.05))
    for k in range(20):
        a = k * math.tau / 20
        gm.box("Rune_Glow", (cxp + math.cos(a) * 1.8, y + 24.2 + math.sin(a) * 1.8, fz + 1.5 + 1.52), (0.5, 0.18, 0.05), rot_z(a + math.pi / 2))
    gm.cyl("Gold", (cxp, y + 24.2, fz + 2.9), 0.9, 0.9, 0.25, 20, rot_x(math.pi / 2))
    # the doors: two stone leaves, right one ajar
    for s in (-1, 1):
        ajar = 0.0 if s < 0 else math.radians(13)
        hinge = np.array([cxp + s * 6.0, y + 1.2, fz - 4.8])
        Rl = rot_y(-s * ajar)
        cen = hinge + Rl @ np.array([-s * 3.0, 7.3, 0])
        dm.box(S, cen, (5.9, 14.6, 1.3), Rl, tile=3.0)
        for k in range(6):
            dm.box("Rune_Glow", cen + Rl @ np.array([-s * 2.2, -5.5 + k * 2.2, 0.68]), (0.18, 1.2, 0.04), Rl)
        for k in range(10):
            a = -math.pi / 2 + k * math.pi / 9
            dm.box("Rune_Glow", cen + Rl @ np.array([-s * 2.95 + s * math.cos(a) * 2.1, 2.0 + math.sin(a) * 2.1, 0.68]), (0.4, 0.14, 0.04), Rl @ rot_z(a + math.pi / 2))
        # cracks
        for k in range(3):
            dm.box("Void", cen + Rl @ np.array([rng.uniform(-2, 2), rng.uniform(-5, 5), 0.66]), (0.06, rng.uniform(1.5, 3.5), 0.03), Rl @ rot_z(rng.uniform(-0.6, 0.6)))
        cx.colbox("Collisions/Dungeon_Entrance", f"Door_{s}", cen, (5.9, 14.6, 1.3), Rl)
    # steps up to the threshold
    for k in range(3):
        hk = 0.4 * (k + 1)
        gm.box(S, (cxp, y - 0.3 + hk / 2 + 0.15, fz + 7.5 - k * 1.4), (16 - k * 1.2, hk + 0.3, 1.5), tile=3.0)
        cx.colbox("Collisions/Dungeon_Entrance", "Step", (cxp, y - 0.3 + hk / 2 + 0.15, fz + 7.5 - k * 1.4), (16 - k * 1.2, hk + 0.3, 1.5))
    gm.box(S, (cxp, y + 0.45, fz + 2.3), (13.0, 1.5, 5.0), tile=3.0)  # threshold landing (top +1.2 m)
    gm.box(S, (cxp, y + 0.45, fz - 3.0), (12.2, 1.5, 6.4), tile=3.0)  # recess floor
    cx.colbox("Collisions/Dungeon_Entrance", "Landing", (cxp, y + 0.45, fz - 0.3), (13.0, 1.5, 10.2))
    # facade cracks and moss streaks
    for k in range(14):
        gm.box("Void", (cxp + rng.uniform(-20, 20), y + rng.uniform(3, 27), fz + 0.03 + (0 if True else 0)), (0.07, rng.uniform(1.0, 4.5), 0.04), rot_z(rng.uniform(-0.7, 0.7)))
    for k in range(10):
        gm.box("Moss", (cxp + rng.uniform(-20, 20), y + rng.uniform(1, 26), fz + 0.06), (rng.uniform(0.6, 2.2), rng.uniform(1.5, 5), 0.05))
    cx.colbox("Collisions/Dungeon_Entrance", "Facade_L", (cxp - 13.5, y + 13, fz - 7), (15, 30, 14))
    cx.colbox("Collisions/Dungeon_Entrance", "Facade_R", (cxp + 13.5, y + 13, fz - 7), (15, 30, 14))
    cx.colbox("Collisions/Dungeon_Entrance", "Facade_Top", (cxp, y + 23.5, fz - 7), (12.2, 13, 14))
    # braziers
    for s in (-1, 1):
        p = (cxp + s * 11.5, y, fz + 11)
        gm.box(S, (p[0], y + 0.6, p[2]), (1.4, 1.2, 1.4), tile=2.0); gm.cyl("Iron", (p[0], y + 1.2, p[2]), 0.45, 0.85, 0.6, 12)
        gm.box("Ember_Glow", (p[0], y + 1.75, p[2]), (0.9, 0.2, 0.9))
        cx.light(P, f"Gate_Brazier_{s}", (p[0], y + 2.6, p[2]), color=(1.0, 0.5, 0.22), energy=5.0, rng=22.0, shadow=True)
        cx.colbox("Collisions/Dungeon_Entrance", "Brazier", (p[0], y + 0.9, p[2]), (1.6, 1.8, 1.6))
    cx.light(P, "Gate_Rune_Glow", (cxp, y + 10, fz + 4), color=(0.35, 0.95, 0.9), energy=1.6, rng=18.0)
    # boulders framing the facade into the mountain (assets)
    for k in range(16):
        s = -1 if k % 2 else 1
        px = cxp + s * rng.uniform(19, 34); pz = fz + rng.uniform(-14, 4); py = cx.ground(px, pz) - 1.5
        cx.asset(NK + f"Rock_Medium_{rng.integers(1, 4)}", P, "Cliff_Boulder", (px, py, pz), ypr(rng.uniform(0, 6.28), rng.uniform(-0.3, 0.3), rng.uniform(-0.3, 0.3)), rng.uniform(4.0, 7.5))
    for k in range(8):
        px = cxp + rng.uniform(-16, 16); pz = fz - rng.uniform(10, 16); py = y + 27 + rng.uniform(-2, 3)
        cx.asset(NK + f"Rock_Medium_{rng.integers(1, 4)}", P, "Crest_Boulder", (px, py, pz), ypr(rng.uniform(0, 6.28), rng.uniform(-0.2, 0.2), 0), rng.uniform(3.0, 6.0))
    # a cold adventurers' camp at the plaza edge
    camp = (cxp + 24, y, cz + 10)
    gm.box("Cloth_Canvas", (camp[0], y + 0.05, camp[2]), (1.0, 0.1, 2.0)); gm.prism("Cloth_Hide", (camp[0] + 2.2, y, camp[2]), 2.2, 1.6, 2.6)
    cx.asset(VK + "Prop_Crate", P, "camp_crate", (camp[0] - 1.6, y, camp[2] - 1.0), rot_y(0.3), 0.8)
    cx.marker(P, "Dungeon_Entrance_Link", (cxp, y + 0.02, fz + 9.5), 0.0, dict(
        target_scene="res://dungeons/The_Abyssal_Sanctum.tscn",
        target_source_blend="C:/Users/DM/Documents/Codex/2026-12-03/files-pasted-by-the-user-aaa/outputs/The_Abyssal_Sanctum_FINAL.blend",
        target_spawn="DungeonEntry_From_Island", trigger_radius=4.0, note="Transition point only: loading the dungeon scene must be implemented in Godot"))
    cx.marker("Spawn_Markers/Player", "PlayerSpawn_Dungeon_Return", (cxp, y + 0.02, fz + 16), math.pi, dict(note="Where the player appears when leaving the dungeon"))
    cx.excl.append((cxp, cz, 58, 'cave_plaza'))
    cx.out.man['stats']['dungeon_gate'] = dict(opening_w=12.0, opening_h=15.0, door_leaf=[5.9, 14.6, 1.3], plaza_radius=40)


# ====================================================================== COLOSSEUM
def colosseum(cx: Ctx):
    P = "Colosseum"; rng = cx.rng
    cm = cx.m("Colosseum_Structure", P); dm = cx.m("Colosseum_Ruin_Details", P)
    X0, Z0 = T.COL; y = T.COL_H
    ent = [0.0, math.pi / 2, math.pi, -math.pi / 2]
    def gap(a, r, half_w=6.5):
        for e in ent:
            if abs((a - e + math.pi) % math.tau - math.pi) * r < half_w: return True
        return False
    collapse = lambda a: math.radians(198) <= (a % math.tau) <= math.radians(248)
    S = "Colosseum_Stone"
    def P3(a, r, yy): return np.array([X0 + math.cos(a) * r, yy, Z0 + math.sin(a) * r])
    # central combat circle inlay (flush) + golem marker
    for k in range(48):
        a = k * math.tau / 48
        dm.box("Stone_Ancient", P3(a, 15.0, y + 0.015), (2.1, 0.03, 0.6), rot_y(-a + math.pi / 2))
    for k in range(4):
        a = k * math.pi / 2 + math.pi / 4
        dm.box("Stone_Ancient", P3(a, 7.5, y + 0.012), (0.5, 0.024, 14.4), rot_y(-a + math.pi / 2 + math.pi / 2))
    cx.marker(P, "GOLEM_PLACEMENT_CENTER", (X0, y + 0.02, Z0), 0.0, dict(note="Boss placement only. Central combat circle r=15 m kept empty; free belt to r=47 m"))
    # podium wall
    n = 96
    for k in range(n):
        a = (k + 0.5) * math.tau / n
        if gap(a, 48.5, 6.8): continue
        p = P3(a, 48.6, y + 2.1); L_ = math.tau * 48.6 / n + 0.1
        cm.box(S, p, (L_, 4.2, 1.8), rot_y(-a + math.pi / 2), tile=3.0)
        cm.box(S, P3(a, 48.6, y + 4.35), (L_, 0.3, 2.2), rot_y(-a + math.pi / 2), tile=3.0)
        cx.colbox("Collisions/Colosseum", "Podium", p, (L_, 4.2, 1.8), rot_y(-a + math.pi / 2))
    # seating tiers
    nt = 14; ntseg = 96
    for k in range(ntseg):
        a = (k + 0.5) * math.tau / ntseg
        if gap(a, 60, 6.2): continue
        broken = collapse(a)
        cut = rng.integers(3, 8) if broken else nt
        for j in range(nt):
            if j >= cut: break
            r = 50.5 + j * 2.0 + 1.0; top = y + 4.2 + (j + 1) * 1.25
            L_ = math.tau * r / ntseg + 0.06
            cm.box(S, P3(a, r, (y + top) / 2), (L_, top - y, 2.02), rot_y(-a + math.pi / 2), tile=3.0)
            if rng.random() < 0.06: dm.box("Moss", P3(a, r, top + 0.02), (L_ * 0.8, 0.05, 1.6), rot_y(-a + math.pi / 2))
        rr = 50.5 + cut * 1.0
        cx.colbox("Collisions/Colosseum", "Stands", P3(a, 50.5 + cut, y + (4.2 + cut * 1.25) / 2), (math.tau * 64 / ntseg, 4.2 + cut * 1.25, cut * 2.0 + 0.1), rot_y(-a + math.pi / 2))
        if broken and rng.random() < 0.5:
            # tumbled block on the broken tier
            dm.box(S, P3(a + rng.uniform(-0.02, 0.02), 50.5 + cut * 2 + 1, y + 4.2 + cut * 1.25 + 0.5), (rng.uniform(1.0, 2.0), 1.0, rng.uniform(1.0, 1.8)), ypr(rng.uniform(0, 3), 0.2, 0.1), tile=3.0)
    # outer arcade wall: piers + bands, three storeys
    nb = 64
    for k in range(nb):
        a = k * math.tau / nb
        if gap(a, 81, 7.5): continue
        broken = collapse(a)
        hmax = 27.0 if not broken else rng.uniform(7, 19)
        L_bay = math.tau * 81 / nb
        Rw = rot_y(-a + math.pi / 2)
        cm.box(S, P3(a, 81, y + hmax / 2), (2.6, hmax, 3.2), Rw, tile=3.0)
        cx.colbox("Collisions/Colosseum", "Pier", P3(a, 81, y + hmax / 2), (2.6, hmax, 3.2), Rw)
        am = a + math.tau / nb / 2
        if gap(am, 81, 7.5): continue
        Rm = rot_y(-am + math.pi / 2)
        for (yy, hh) in ((9.0, 2.0), (18.0, 2.0), (25.5, 3.0)):
            if yy + hh / 2 > hmax and broken: continue
            cm.box(S, P3(am, 81, y + yy), (L_bay - 2.5, hh, 3.0), Rm, tile=3.0)
            # arch shoulders
            for s in (-1, 1):
                p = P3(am, 81, y + yy - 1.4) + Rm @ np.array([s * (L_bay / 2 - 1.85), 0, 0])
                cm.box(S, p, (1.2, 1.0, 2.9), Rm @ rot_z(-s * 0.6), tile=3.0)
        if not broken and k % 4 == 1:
            dm.quad("Banner", [P3(am, 82.75, y + 16.6) + Rm @ np.array([-1.5, 0, 0]), P3(am, 82.75, y + 16.6) + Rm @ np.array([1.5, 0, 0]),
                               P3(am, 82.75, y + 10.2) + Rm @ np.array([1.5, 0, 0]), P3(am, 82.75, y + 10.2) + Rm @ np.array([-1.5, 0, 0])][::-1], uvs=[(1, 0), (0, 0), (0, 1), (1, 1)][::-1], double=True)
    # entrance passages and gateways
    for e in ent:
        Rr = rot_y(-e + math.pi / 2)
        for s in (-1, 1):
            for (r0, r1, hh) in ((49.5, 80, 22.0),):
                mid = P3(e, (r0 + r1) / 2, y + hh / 2) + Rr @ np.array([s * 6.8, 0, 0])
                cm.box(S, mid, (1.4, hh, r1 - r0), Rr, tile=3.0)
                cx.colbox("Collisions/Colosseum", "Passage_Wall", mid, (1.4, hh, r1 - r0), Rr)
            g = P3(e, 82.5, y) + Rr @ np.array([s * 7.6, 0, 0])
            cm.box(S, g + np.array([0, 15, 0]), (3.0, 30, 3.6), Rr, tile=3.0)
        cm.box(S, P3(e, 82.5, y + 28.5), (18.0, 3.0, 3.8), Rr, tile=3.0)
        cm.prism(S, P3(e, 82.5, y + 30.0), 16.0, 4.5, 3.0, Rr, tile=3.0)
        dm.quad("Banner", [P3(e, 84.45, y + 27.0) + Rr @ np.array([-2.4, 0, 0]), P3(e, 84.45, y + 27.0) + Rr @ np.array([2.4, 0, 0]),
                           P3(e, 84.45, y + 17.0) + Rr @ np.array([2.4, 0, 0]), P3(e, 84.45, y + 17.0) + Rr @ np.array([-2.4, 0, 0])][::-1], uvs=[(1, 0), (0, 0), (0, 1), (1, 1)][::-1], double=True)
    # faded heraldry on the podium wall
    for k in range(10):
        a = (k + 0.5) * math.tau / 10 + 0.1
        if gap(a, 47.5, 9): continue
        Rr = rot_y(-a + math.pi / 2); c = P3(a, 47.62, y)
        hgt = rng.uniform(3.0, 3.9)
        dm.quad("Banner", [c + Rr @ np.array([1.0, 4.2, 0]), c + Rr @ np.array([-1.0, 4.2, 0]), c + Rr @ np.array([-1.0, 4.2 - hgt, 0]), c + Rr @ np.array([1.0, 4.2 - hgt, 0])][::-1], uvs=[(1, 0), (0, 0), (0, 1), (1, 1)][::-1], double=True)
    # battle traces near the wall (outside r=40)
    for k in range(9):
        a = rng.uniform(0, math.tau); r = rng.uniform(42.5, 46.0)
        if gap(a, r, 10): continue
        p = P3(a, r, y)
        dm.box("Iron", p + np.array([0, 0.5, 0]), (0.07, 1.2, 0.2), ypr(rng.uniform(0, 3), rng.uniform(-0.5, 0.5), rng.uniform(-0.5, 0.5)))
        dm.cyl("Wood_Dark", P3(a + 0.03, r, y + 0.04), 0.5, 0.5, 0.06, 12, color=WOOD_D)
    for k in range(6):
        a = rng.uniform(0, math.tau)
        if gap(a, 47, 9): continue
        out_n = -np.array([math.cos(a), 0, math.sin(a)])
        cx.decal(P, "Old_Scorch", P3(a, 47.55, y + rng.uniform(1.4, 3.0)), out_n, rng.uniform(2.5, 4.0))
    # rubble outside the collapsed sector (not in the entrance approaches)
    for k in range(70):
        a = math.radians(rng.uniform(203, 243)); r = rng.uniform(84, 104)
        p = P3(a, r, 0); p[1] = cx.ground(p[0], p[2])
        sz = rng.uniform(0.8, 2.6)
        dm.box(S, p + np.array([0, sz * 0.3, 0]), (sz * rng.uniform(1.0, 1.8), sz, sz * rng.uniform(0.9, 1.4)), ypr(rng.uniform(0, 6.28), rng.uniform(-0.4, 0.4), rng.uniform(-0.4, 0.4)), tile=3.0)
        if sz > 1.8: cx.colbox("Collisions/Colosseum", "Rubble", p + np.array([0, sz * 0.3, 0]), (sz * 1.3, sz, sz))
    for k in range(6):
        a = math.radians(rng.uniform(205, 240)); r = rng.uniform(86, 100); p = P3(a, r, 0); p[1] = cx.ground(p[0], p[2]) + 0.9
        dm.cyl(S, p, 1.0, 1.0, rng.uniform(3, 6), 14, ypr(rng.uniform(0, 6.28), 0, math.pi / 2), tile=3.0)
    # courtyard: broken statue plinths and toppled columns along the approach ring
    for k in range(12):
        a = k * math.tau / 12 + 0.26
        if gap(a, 112, 12): continue
        p = P3(a, 112, 0); p[1] = cx.ground(p[0], p[2])
        dm.box(S, p + np.array([0, 1.0, 0]), (2.6, 2.0, 2.6), rot_y(-a), tile=3.0)
        dm.box(S, p + np.array([0, 2.0 + rng.uniform(0.4, 1.6), 0]), (1.0, rng.uniform(0.8, 3.2), 1.0), ypr(rng.uniform(0, 3), rng.uniform(-0.2, 0.2), 0), tile=3.0)
        cx.colbox("Collisions/Colosseum", "Plinth", p + np.array([0, 1.0, 0]), (2.6, 2.0, 2.6), rot_y(-a))
    cx.marker("Spawn_Markers/Player", "PlayerSpawn_Colosseum_Entry", P3(0.0, 58, y + 0.02), math.pi / 2, dict(note="Inside the east passage, facing the arena"))
    cx.marker("Spawn_Markers/Player", "PlayerSpawn_Colosseum_Exit", P3(math.pi, 58, y + 0.02), math.pi / 2, dict(note="West passage, exit after the golem fight"))
    cx.excl.append((X0, Z0, 98, 'colosseum'))
    cx.out.man['stats']['colosseum'] = dict(combat_circle_diameter=30.0, free_belt_radius=47.0, entrances=4, entrance_width=13.6, outer_radius=82.5)


# ====================================================================== GOBLIN / OGRE / WOLVES / SLIMES
def goblin_ruins(cx: Ctx):
    P = "Forest/Goblin_Ruins"; rng = cx.rng; gm = cx.m("Goblin_Ruins_Stonework", P); cm = cx.m("Goblin_Camp", P)
    gx, gz = T.GOB
    def gy(x, z): return cx.ground(x, z)
    # old fort outline 44 x 32 with broken walls and gaps
    corners = [(-22, -16), (22, -16), (22, 16), (-22, 16)]
    for k in range(4):
        a = np.array(corners[k], float); b = np.array(corners[(k + 1) % 4], float)
        L_ = np.linalg.norm(b - a); dv = (b - a) / L_; yaw = math.atan2(dv[0], dv[1]) + math.pi / 2
        n = int(L_ / 2.0)
        for j in range(n):
            if (k == 2 and 8 < j < 14) or (k == 0 and 9 < j < 13) or rng.random() < 0.12: continue  # openings
            p = a + dv * (j + 0.5) * L_ / n; wx, wz = gx + p[0], gz + p[1]
            hh = rng.uniform(0.8, 3.8) if rng.random() < 0.8 else rng.uniform(0.3, 0.8)
            g = gy(wx, wz)
            gm.box("Stone_Ancient", (wx, g + hh / 2 - 0.5, wz), (L_ / n + 0.05, hh + 1.0, 1.4), rot_y(yaw), tile=3.0)
            if hh > 1.2: cx.colbox("Collisions/Forest", "Goblin_Ruin_Wall", (wx, g + hh / 2, wz), (L_ / n, hh, 1.4), rot_y(yaw))
    # broken tower stump
    tx, tz = gx + 22, gz - 16; g = gy(tx, tz)
    gm.cyl("Stone_Ancient", (tx, g - 1, tz), 5.0, 4.7, 7.0, 16, tile=3.0)
    for k in range(10):
        a = k * math.tau / 10; hh = rng.uniform(0.5, 4.5)
        gm.box("Stone_Ancient", (tx + math.cos(a) * 4.3, g + 6 + hh / 2, tz + math.sin(a) * 4.3), (2.6, hh, 0.9), rot_y(-a + math.pi / 2), tile=3.0)
    cx.colbox("Collisions/Forest", "Goblin_Tower", (tx, g + 3, tz), (10, 8, 10))
    # campfire
    fx, fz = gx - 4, gz + 3; g = gy(fx, fz)
    for k in range(9):
        a = k * math.tau / 9; cx.asset(NK + "Pebble_Round_3", P, "fire_stone", (fx + math.cos(a) * 1.1, g, fz + math.sin(a) * 1.1), rot_y(a), 2.0)
    for k in range(4):
        cm.cyl("Wood_Dark", (fx, g + 0.15, fz), 0.12, 0.08, 1.4, 6, ypr(k * 0.8, 1.2, 0), WOOD_D)
    cm.box("Ember_Glow", (fx, g + 0.12, fz), (0.8, 0.12, 0.8))
    cx.light(P, "Goblin_Campfire", (fx, g + 1.2, fz), color=(1.0, 0.45, 0.15), energy=4.5, rng=16.0, shadow=True)
    for k in range(4):
        a = k * math.tau / 4 + 0.4; cm.cyl("Wood_Dark", (fx + math.cos(a) * 3.0, g + 0.3, fz + math.sin(a) * 3.0), 0.3, 0.3, 1.8, 8, ypr(-a, 0, math.pi / 2), WOOD_D)
    # lean-to shelters of hide
    for k, (sx, sz, a) in enumerate(((-15, -9, 0.3), (-14, 9, 2.6), (10, 10, 3.6))):
        px, pz = gx + sx, gz + sz; g = gy(px, pz); R = rot_y(a)
        cm.prism("Cloth_Hide", (px, g, pz), 3.6, 2.4, 4.2, R)
        cm.box("Wood_Dark", (px, g + 2.45, pz), (0.16, 0.16, 4.6), R, WOOD_D)
        cx.colbox("Collisions/Forest", "Goblin_Shelter", (px, g + 1.1, pz), (3.6, 2.2, 4.2), R)
    # spiked barricades leaving the trail openings free
    for (sx, sz, a) in ((-10, -22, 0.0), (10, -22, 0.0), (-28, -6, math.pi / 2), (-28, 8, math.pi / 2)):
        px, pz = gx + sx, gz + sz; g = gy(px, pz); R = rot_y(a)
        for q in range(7):
            p = np.array([px, g, pz]) + R @ np.array([-3 + q, 0, 0])
            cm.cyl("Wood_Palisade", p + np.array([0, -0.3, 0]), 0.12, 0.03, 2.2, 6, R @ rot_x(0.55), tile=1.0)
        cx.colbox("Collisions/Forest", "Goblin_Barricade", (px, g + 0.8, pz), (7.0, 1.6, 1.2), R)
    # trophies: skulls on stakes, hide banner
    for k in range(7):
        a = rng.uniform(0, math.tau); r = rng.uniform(16, 24)
        px, pz = gx + math.cos(a) * r * 1.1, gz + math.sin(a) * r * 0.8; g = gy(px, pz)
        cm.cyl("Wood_Dark", (px, g - 0.3, pz), 0.07, 0.05, 2.4, 6, color=WOOD_D)
        cm.box("Bone", (px, g + 2.2, pz), (0.32, 0.36, 0.38)); cm.box("Void", (px + 0.1, g + 2.25, pz + 0.17), (0.08, 0.08, 0.05))
    cm.quad("Cloth_Hide", [(gx - 2, gy(gx - 2, gz - 14) + 4.5, gz - 14), (gx + 0.5, gy(gx, gz - 14) + 4.5, gz - 14), (gx + 0.5, gy(gx, gz - 14) + 2.0, gz - 14), (gx - 2, gy(gx - 2, gz - 14) + 2.0, gz - 14)], double=True)
    cm.cyl("Wood_Dark", (gx - 2.1, gy(gx - 2, gz - 14) - 0.3, gz - 14), 0.08, 0.06, 5.0, 6, color=WOOD_D)
    for k in range(5):
        cx.asset(VK + "Prop_Crate", P, "loot_crate", (gx + rng.uniform(-12, 12), 0, gz + rng.uniform(-6, 12)), rot_y(rng.uniform(0, 6)), rng.uniform(0.6, 0.9))
    cx.excl.append((gx, gz, 36, 'goblin_camp'))


def ogre_hollow(cx: Ctx):
    P = "Forest/Ogre_Hollow"; rng = cx.rng; om = cx.m("Ogre_Hollow_Remains", P)
    ox, oz = T.OGRE
    for k in range(22):
        a = rng.uniform(0, math.tau); r = rng.uniform(52, 82) if k > 5 else rng.uniform(36, 48)
        px, pz = ox + math.cos(a) * r, oz + math.sin(a) * r; py = cx.ground(px, pz) - 1.2
        s = rng.uniform(5.0, 9.0) if r > 50 else rng.uniform(3.0, 4.5)
        cx.asset(NK + f"Rock_Medium_{rng.integers(1, 4)}", P, "Giant_Boulder", (px, py, pz), ypr(rng.uniform(0, 6.28), rng.uniform(-0.25, 0.25), rng.uniform(-0.25, 0.25)), s)
        cx.colbox("Collisions/Forest", "Boulder", (px, py + s * 0.9, pz), (s * 3.0, s * 2.0, s * 2.6), rot_y(0))
    # bones of something huge (ribcage arc) at r ~ 32
    bx, bz = ox + 30, oz - 12; g = cx.ground(bx, bz)
    for k in range(7):
        zz = -6 + k * 2.0
        for s in (-1, 1):
            for q in range(5):
                a0 = q / 5 * math.pi / 2; a1 = (q + 1) / 5 * math.pi / 2
                p0 = np.array([s * (4.5 * math.cos(a0)), 4.5 * math.sin(a0), zz]); p1 = np.array([s * (4.5 * math.cos(a1)), 4.5 * math.sin(a1), zz])
                m = (p0 + p1) / 2; L_ = np.linalg.norm(p1 - p0) + 0.1; ang = math.atan2(p1[1] - p0[1], p1[0] - p0[0])
                om.box("Bone", (bx + m[0], g + m[1] - 0.3, bz + m[2]), (L_, 0.35, 0.35), rot_z(ang), tile=1.0)
    om.cyl("Bone", (bx, g + 0.4, bz - 8), 0.45, 0.35, 16, 10, rot_x(math.pi / 2), tile=1.0)
    om.box("Bone", (bx, g + 1.2, bz - 10.5), (3.4, 2.4, 3.2), tile=1.0); om.box("Void", (bx - 0.8, g + 1.6, bz - 12.1), (0.6, 0.5, 0.05)); om.box("Void", (bx + 0.8, g + 1.6, bz - 12.1), (0.6, 0.5, 0.05))
    cx.colbox("Collisions/Forest", "Giant_Ribcage", (bx, g + 2, bz), (10, 4, 16))
    # crude seat and smashed cart, all outside the central 28 m
    cx.asset(VK + "Prop_Wagon", P, "Smashed_Cart", (ox - 34, cx.ground(ox - 34, oz + 14) - 0.2, oz + 14), ypr(0.8, 0.15, 0.4))
    om.cyl("Wood_Dark", (ox - 30, cx.ground(ox - 30, oz - 20) + 0.6, oz - 20), 0.7, 0.7, 5.0, 10, ypr(0.4, 0, math.pi / 2), WOOD_D)
    for k in range(14):
        a = rng.uniform(0, math.tau); r = rng.uniform(18, 34); px, pz = ox + math.cos(a) * r, oz + math.sin(a) * r
        om.box("Bone", (px, cx.ground(px, pz) + 0.1, pz), (rng.uniform(0.6, 1.6), 0.18, 0.2), rot_y(rng.uniform(0, 6)), tile=1.0)
    cx.excl.append((ox, oz, 34, 'ogre_floor'))


def wolf_dens(cx: Ctx):
    P = "Forest/Wolfwood"; rng = cx.rng; wm = cx.m("Wolf_Dens", P)
    dens = [(-520, 230), (-610, 120), (-455, 300)]
    for k, (dx, dz) in enumerate(dens):
        g = cx.ground(dx, dz)
        for q in range(5):
            a = q * 0.9 + k
            cx.asset(NK + f"Rock_Medium_{rng.integers(1, 4)}", P, "Den_Rock", (dx + math.cos(a) * 5, g - 0.8, dz + math.sin(a) * 4), ypr(a, rng.uniform(-0.2, 0.2), 0), rng.uniform(2.5, 4.0))
        cx.asset(NK + "Rock_Medium_2", P, "Den_Overhang", (dx, g + 3.2, dz - 1.5), ypr(k, 0.15, 0.0), 4.2)
        for q in range(10):
            px, pz = dx + rng.uniform(-6, 6), dz + rng.uniform(-1, 8)
            wm.box("Bone", (px, cx.ground(px, pz) + 0.06, pz), (rng.uniform(0.3, 0.9), 0.1, 0.1), rot_y(rng.uniform(0, 6)), tile=1.0)
        cx.colbox("Collisions/Forest", "Den_Rocks", (dx, g + 2, dz - 1.5), (9, 4, 7))
        cx.excl.append((dx, dz, 9, 'den'))
    # paw prints along the wolf trail
    road = [r for r in cx.t.roads if r['name'] == 'Trail_Wolfwood'][0]
    smp = road['samples']
    for i in range(0, len(smp) - 1, 3):
        p = smp[i]; d = smp[i + 1] - p; d /= np.linalg.norm(d)
        side = np.array([-d[1], d[0]])
        for s in (-1, 1):
            q = p + side * (0.9 + 0.25 * s) + d * (0.4 * s)
            cx.decal(P, "Paw_Print", (q[0], cx.ground(q[0], q[1]) + 0.03, q[1]), (0, 1, 0), 0.32, kind='paw')
    return dens


# ====================================================================== LANDMARKS
def landmarks(cx: Ctx):
    rng = cx.rng; t = cx.t
    P = "Landmarks"; lm = cx.m("Landmarks_Stonework", P)
    # standing stones
    sx, sz = T.STONES; g0 = cx.ground(sx, sz)
    for k in range(9):
        a = k * math.tau / 9; px, pz = sx + math.cos(a) * 14, sz + math.sin(a) * 14; g = cx.ground(px, pz)
        hh = rng.uniform(4.5, 7.5)
        if k == 4:
            lm.box("Stone_Ancient", (px, g + 0.6, pz), (1.6, 1.0, hh), rot_y(-a), tile=3.0)
        else:
            lm.box("Stone_Ancient", (px, g + hh / 2 - 0.6, pz), (1.7, hh + 1.2, 1.0), ypr(-a + math.pi / 2, rng.uniform(-0.08, 0.08), rng.uniform(-0.08, 0.08)), tile=3.0)
            cx.colbox("Collisions/Landmarks", "Menhir", (px, g + hh / 2, pz), (1.7, hh, 1.0), rot_y(-a + math.pi / 2))
        lm.box("Moss", (px, g + 0.25, pz), (2.1, 0.5, 1.4), rot_y(-a + math.pi / 2))
    lm.box("Stone_Ancient", (sx, g0 + 0.5, sz), (3.6, 1.0, 2.0), tile=2.0)
    lm.box("Rune_Glow", (sx, g0 + 1.01, sz), (2.2, 0.02, 0.25))
    cx.excl.append((sx, sz, 22, 'stones'))
    # ruined watchtower on the western hill
    tx, tz = -300, -180; g = cx.ground(tx, tz)
    lm.cyl("Stone_Wall", (tx, g - 1, tz), 6.0, 5.4, 17.0, 20, tile=3.0)
    for k in range(14):
        a = k * math.tau / 14; hh = rng.uniform(0.5, 6.0)
        lm.box("Stone_Wall", (tx + math.cos(a) * 5.0, g + 16 + hh / 2, tz + math.sin(a) * 5.0), (2.4, hh, 1.0), rot_y(-a + math.pi / 2), tile=3.0)
    lm.box("Void", (tx, g + 1.2, tz + 5.7), (1.4, 2.6, 0.2))
    cx.colbox("Collisions/Landmarks", "Watchtower", (tx, g + 9, tz), (11, 18, 11))
    cx.excl.append((tx, tz, 14, 'tower'))
    # summit gate: a trilithon on the peak, visible from everywhere
    mx, mz = T.MT; gpk = float(t.H.max())
    ix = np.unravel_index(np.argmax(t.H), t.H.shape); mx, mz = float(T.X[ix]), float(T.Z[ix])
    for s in (-1, 1):
        lm.box("Stone_Ancient", (mx + s * 10, gpk + 13, mz), (4.5, 30, 4.5), tile=4.0)
    lm.box("Stone_Ancient", (mx, gpk + 29.5, mz), (26, 4.5, 5.5), tile=4.0)
    for k in range(10):
        lm.box("Rune_Glow", (mx - 9 + k * 2, gpk + 29.5, mz + 2.78), (0.6, 2.2, 0.04))
    cx.light(P, "Summit_Gate_Glow", (mx, gpk + 25, mz + 4), color=(0.35, 0.9, 0.95), energy=3.0, rng=40.0)
    # spring grotto at the head of the mountain stream
    rv = [r for r in t.rivers if r['name'] == 'River_Mountain_Stream'][0]; sp = rv['samples'][0]; sy = rv['prof'][0]
    for k in range(6):
        a = math.pi * k / 5 + math.pi
        cx.asset(NK + "Rock_Medium_3", P, "Grotto_Rock", (sp[0] + math.cos(a) * 9, sy - 1, sp[1] + math.sin(a) * 7 - 4), ypr(a, 0.2, 0), rng.uniform(3, 5))
    # viewpoints on the rim
    for k, vp in enumerate(t.viewpoints):
        a = math.atan2(vp[1], vp[0]); out_n = np.array([math.cos(a), 0, math.sin(a)]); tang = np.array([-math.sin(a), 0, math.cos(a)])
        c = np.array([vp[0], cx.ground(*vp), vp[1]]) + out_n * 8
        c[1] = cx.ground(c[0], c[2])
        yaw = -a + math.pi / 2; R = rot_y(yaw)
        lm.box("Stone_Ancient", c + np.array([0, -0.6, 0]), (16, 1.4, 9), R, tile=3.0)
        for j in range(9):
            p = c + out_n * 4.3 + tang * (-7.5 + j * 1.875)
            lm.box("Stone_Ancient", p + np.array([0, 0.65, 0]), (0.45, 1.3, 0.45), R, tile=2.0)
        lm.box("Stone_Ancient", c + out_n * 4.3 + np.array([0, 1.35, 0]), (16.2, 0.25, 0.6), R, tile=2.0)
        for s in (-1, 1):
            lm.box("Stone_Ancient", c + tang * s * 7.8 + np.array([0, 0.65, 0]), (0.6, 1.3, 9), R, tile=2.0)
            cx.colbox("Collisions/Landmarks", "Viewpoint_Side", c + tang * s * 7.8 + np.array([0, 0.65, 0]), (0.6, 1.3, 9), R)
        cx.colbox("Collisions/Landmarks", "Viewpoint_Rail", c + out_n * 4.3 + np.array([0, 0.75, 0]), (16.2, 1.5, 0.6), R)
        cx.colbox("Collisions/Landmarks", "Viewpoint_Floor", c + np.array([0, -0.6, 0]), (16, 1.4, 9), R)
        lantern_post(cx, lm, P, *(c - out_n * 3.5 + tang * 6.5), light=True, name=f"Viewpoint_Lantern_{k}")
        if k == 1:  # ruined arch at the waterfall overlook
            for s in (-1, 1): lm.box("Stone_Ancient", c - out_n * 2 + tang * s * 4 + np.array([0, 4, 0]), (1.4, 8, 1.4), R, tile=3.0)
            lm.box("Stone_Ancient", c - out_n * 2 + tang * -1.5 + np.array([0, 8.4, 0]), (6.5, 1.0, 1.5), R @ rot_z(0.12), tile=3.0)
        cx.excl.append((c[0], c[2], 14, 'viewpoint'))
    # wayside shrines at junctions
    for k, (px, pz) in enumerate(((-405, -40), (400, 200), (18, 440), (58, -242), (-318, 586), (466, -195))):
        rd = t.arr(t.ROADD, px, pz)
        q = np.array([px, pz]) + np.array([4.5, 3.0])
        g = cx.ground(*q)
        lm.box("Stone_Ancient", (q[0], g + 0.9, q[1]), (0.9, 2.2, 0.9), tile=2.0)
        lm.prism("Roof_Tiles", (q[0], g + 2.0, q[1]), 1.6, 0.8, 1.4)
        lm.box("Lantern_Glow", (q[0], g + 1.6, q[1] + 0.46), (0.3, 0.4, 0.05))
        cx.light(P, f"Wayside_Shrine_{k}", (q[0], g + 1.7, q[1] + 1.0), energy=1.4, rng=9.0)
        cx.colbox("Collisions/Landmarks", "Shrine", (q[0], g + 0.9, q[1]), (0.9, 2.2, 0.9))
        cx.excl.append((q[0], q[1], 3, 'shrine'))
    # lantern posts along the main roads just outside the walls (approach lighting)
    for r in t.roads:
        if r['kind'] != 1: continue
        smp = r['samples']
        for i in range(8, min(len(smp), 70), 11):
            p = smp[i]; d = smp[min(i + 1, len(smp) - 1)] - smp[max(i - 1, 0)]; d /= np.linalg.norm(d)
            side = np.array([-d[1], d[0]]) * (r['hw'] + 1.2)
            q = p + side; lantern_post(cx, lm, "Landmarks/Road_Lanterns", q[0], cx.ground(*q), q[1], light=(i % 22 == 8), name=f"{r['name']}_lantern_{i}")
