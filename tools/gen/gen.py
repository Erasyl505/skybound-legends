"""First Island generator: writes island/data/island.bin + island/data/island.json for the Godot builder."""
import math, os, sys, time, json
import numpy as np
import terrain as T
from mb import MB, Out, rot_y
import gen_land, structures as S, veg

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
DATA = os.path.join(ROOT, "island", "data")
os.makedirs(DATA, exist_ok=True)


def obb_hit(cols, x, z, y=None, margin=0.8):
    for c in cols:
        if c['type'] != 'box': continue
        p = np.array(c['pos']); sz = np.array(c['size']); R = np.array(c['cols']).T
        if y is not None and (y + 1.8 < p[1] - sz[1] / 2 or y > p[1] + sz[1] / 2): continue
        loc = R.T @ (np.array([x, p[1], z]) - p)
        if abs(loc[0]) < sz[0] / 2 + margin and abs(loc[2]) < sz[2] / 2 + margin: return True
    return False


def place_spawns(cx, t):
    cols = cx.out.man['collisions']
    zones = [
        ("Spawn_Wolves", "wolf", "Wolfwood", [(-470, 200, 4), (-560, 140, 3), (-420, 285, 4), (-600, 40, 3), (-385, 120, 3), (-520, 262, 5)], 10.0),
        ("Spawn_Goblins", "goblin", "Goblin_Ruins", [(T.GOB[0] - 9, T.GOB[1] - 4, 4), (T.GOB[0] + 9, T.GOB[1] + 3, 3), (T.GOB[0] - 3, T.GOB[1] + 10, 3), (T.GOB[0] + 4, T.GOB[1] - 9, 4)], 6.0),
        ("Spawn_Ogres", "ogre", "Ogre_Hollow", [(T.OGRE[0], T.OGRE[1], 1), (T.OGRE[0] + 14, T.OGRE[1] + 9, 1), (T.OGRE[0] - 13, T.OGRE[1] + 8, 1)], 12.0),
        ("Spawn_Slimes", "slime", "Slime_Marsh", [(560, 520, 5), (630, 560, 4), (545, 600, 5), (640, 625, 4), (610, 500, 3), (700, 590, 4)], 8.0),
    ]
    report = []
    for (group, etype, zone, pts, rad) in zones:
        for k, (x0, z0, cnt) in enumerate(pts):
            found = None
            for ring in range(0, 40):
                for j in range(max(1, ring * 6)):
                    a = j / max(1, ring * 6) * math.tau
                    x = x0 + math.cos(a) * ring * 1.5; z = z0 + math.sin(a) * ring * 1.5
                    if not t.inside(x, z, 20): continue
                    if bool(t.is_water(x, z, 1.5)): continue
                    if float(t.slope_y(x, z)) < 0.85: continue
                    if obb_hit(cols, x, z, float(t.h(x, z)), 1.2): continue
                    if etype == "slime" and float(t.h(x, z)) < T.MARSH_WL + 0.2: continue
                    if float(t.arr(t.ROADD, x, z)) < float(t.arr(t.ROADW, x, z)) + 1.0 and etype != "goblin": continue
                    found = (x, z); break
                if found: break
            if not found: print("SPAWN FAIL", group, k); continue
            x, z = found; y = float(t.h(x, z)) + 0.05
            name = f"{group}_{k + 1:02d}"
            cx.marker(f"Spawn_Markers/{group}", name, (x, y, z), 0.0, dict(enemy_type=etype, zone=zone, recommended_count=cnt, spawn_radius=rad,
                                                                     moved_from=[x0, z0] if (abs(x - x0) + abs(z - z0)) > 0.1 else None))
            cx.excl.append((x, z, rad * 0.9 if etype != "goblin" else 3.0, 'spawn'))
            report.append(dict(name=name, pos=[round(x, 1), round(y, 2), round(z, 1)], moved=round(math.hypot(x - x0, z - z0), 1)))
    return report


def decals_to_mesh(cx):
    mb = MB("Decals_Soot_Claws_Prints", "Village_Defenses/Decals")
    for d in cx.out.man['decals']:
        p = np.array(d['pos']); n = np.array(d['normal'], float); n /= np.linalg.norm(n); s = d['size'] / 2
        up = np.array([0, 1, 0]) if abs(n[1]) < 0.9 else np.array([0, 0, 1])
        u = np.cross(up, n); u /= np.linalg.norm(u); v = np.cross(n, u)
        mat = "Soot" if d['kind'] == 'soot' else "Paw_Print"
        q = [p - u * s - v * s, p + u * s - v * s, p + u * s + v * s, p - u * s + v * s]
        mb.quad(mat, q[::-1], uvs=[(0, 1), (1, 1), (1, 0), (0, 0)][::-1])
    cx.out.man['decals'] = []
    cx.out.mesh(mb)


def cameras(cx, t):
    g = lambda x, z: float(t.h(x, z))
    V = T.V; cams = []
    def cam(name, pos, target, fov=55, ortho=0.0):
        cams.append(dict(name=name, pos=[float(v) for v in pos], target=[float(v) for v in target], fov=fov, ortho=ortho))
    cam("CAM_00_Island_Overview", (-1350, 950, 1650), (60, 0, -120), 44)
    cam("CAM_01_Island_Height_Side", (2350, 120, 260), (0, -170, 0), 44)
    cam("CAM_02_Village_Aerial", (170, 120, 400), (0, 24, 140), 50)
    cam("CAM_03_Village_Main_Street", (2.2, 25.75, 258), (0, 27.0, 150), 62)
    cam("CAM_04_Tavern_Interior", (25.0, 26.2, 136.0), (23.6, 25.4, 125.5), 70)
    cam("CAM_05_Auction_House_Interior", (-27.0, 27.3, 135.4), (-27.0, 25.7, 122.0), 72)
    cam("CAM_06_Shop_Interior", (20.6, 26.15, 166.4), (19.3, 25.4, 170.5), 72)
    cam("CAM_07_West_Forest_Gate", (-196, g(-196, 152) + 2.2, 150), (-140, 30, 150), 58)
    w = [m for m in cx.out.man["markers"] if m["name"] == "Spawn_Wolves_01"][0]["pos"]
    cam("CAM_08_Wolfwood_Forest", (w[0] + 8, g(w[0] + 8, w[2] + 5) + 1.75, w[2] + 5), (w[0] - 20, g(w[0] - 20, w[2] - 6) + 2.5, w[2] - 6), 68)
    cam("CAM_09_Goblin_Ruins", (T.GOB[0] - 2, g(T.GOB[0] - 2, T.GOB[1] + 52) + 5.5, T.GOB[1] + 52), (T.GOB[0] - 2, g(*T.GOB) + 1, T.GOB[1]), 62)
    oa = math.atan2(150 - T.OGRE[1], 0 - T.OGRE[0]); oc = T.OGRE + np.array([math.cos(oa), math.sin(oa)]) * 104
    cam("CAM_10_Ogre_Hollow", (oc[0], g(*oc) + 16, oc[1]), (T.OGRE[0], t.ogre_floor + 2, T.OGRE[1]), 60)
    cam("CAM_11_Slime_Marsh", (590, T.MARSH_WL + 2.4, 470), (600, T.MARSH_WL + 0.5, 560), 64)
    cam("CAM_12_Lake_And_Village", (420, g(420, 500) + 38, 500), (250, 20, 280), 58)
    cam("CAM_13_Mountain_Gate", (52, T.CAVE_H + 2.2, -348), (40, T.CAVE_H + 10, -402), 64)
    cam("CAM_14_Mountain_Approach", (-30, g(-30, -170) + 4, -170), (40, 120, -470), 58)
    cam("CAM_15_Colosseum_Aerial", (T.COL[0] + 170, T.COL_H + 120, T.COL[1] + 170), (T.COL[0], T.COL_H, T.COL[1]), 50)
    cam("CAM_16_Colosseum_Arena", (T.COL[0] + 38, T.COL_H + 1.8, T.COL[1] + 14), (T.COL[0] - 40, T.COL_H + 9, T.COL[1] - 12), 74)
    vp = t.viewpoints[1]; a = math.atan2(vp[1], vp[0]); on = np.array([math.cos(a), math.sin(a)]); tg = np.array([-math.sin(a), math.cos(a)]); pc = vp + on * 21.0 - tg * 30.0
    wt = t.waterfall_top; wd = t.waterfall_dir; fy = g(*(vp + on * 8)) + 0.1
    cam("CAM_17_Edge_Waterfall", (wt[0] + wd[0] * 170 - wd[1] * 120, wt[1] - 10, wt[2] + wd[1] * 170 + wd[0] * 120), (wt[0], wt[1] - 90, wt[2]), 62)
    cam("CAM_18_Top_Down_Map", (0, 1600, 0.01), (0, 0, 0), 50, ortho=2250.0)
    cam("CAM_19_Player_Start", (0, 25.75, 268), (0, 28, 120), 66)
    cam("CAM_20_South_Viewpoint", (t.viewpoints[0][0] - 10, g(*t.viewpoints[0]) + 2.0, t.viewpoints[0][1] - 30), (t.viewpoints[0][0] + 40, -150, t.viewpoints[0][1] + 500), 66)
    cx.out.man['cameras'] = cams


def measure(t):
    x, z = T.X, T.Z
    ny = t.normals[..., 1]
    water = t.is_water(x, z)
    walk = (~water) & (t.r < t.R - 10) & (ny > math.cos(math.radians(38)))
    xs = x[walk]; zs = z[walk]
    # widths along 36 directions through the centre: longest continuous walkable run
    dirs = []
    for k in range(18):
        a = k * math.pi / 18; d = np.array([math.cos(a), math.sin(a)])
        s = np.arange(-1300, 1300, 4.0); px = d[0] * s; pz = d[1] * s
        ins = t.inside(px, pz, 10)
        dirs.append(float(ins.sum() * 4.0))
    return dict(walkable_x_min=float(xs.min()), walkable_x_max=float(xs.max()), walkable_width_x=float(xs.max() - xs.min()),
                walkable_z_min=float(zs.min()), walkable_z_max=float(zs.max()), walkable_depth_z=float(zs.max() - zs.min()),
                walkable_area_km2=float(walk.sum() * T.CELL ** 2 / 1e6), rim_diameter_min=min(dirs), rim_diameter_max=max(dirs),
                terrain_height_min=float(t.H[walk].min()), terrain_height_max=float(t.H[walk].max()), peak=float(t.H.max()))


def main():
    t0 = time.time(); rng = np.random.default_rng(20261204)
    t = T.Terrain(); print("terrain", round(time.time() - t0, 1))
    out = Out()
    st = gen_land.terrain_meshes(t, out); print("terrain meshes tris", st['tris'], round(time.time() - t0, 1))
    ledges = gen_land.underside(t, out, rng)
    gen_land.water(t, out); gen_land.clouds(out); islets = gen_land.floating_islets(out, rng)
    print("land done", round(time.time() - t0, 1))
    cx = S.Ctx(t, out, rng)
    S.infill(cx); S.village(cx); S.village_props(cx); S.defenses(cx); S.bridges(cx); S.cave_gate(cx); S.colosseum(cx)
    S.goblin_ruins(cx); S.ogre_hollow(cx); dens = S.wolf_dens(cx); S.landmarks(cx)
    print("structures", round(time.time() - t0, 1))
    # player spawn: inside the south gate, facing the square (north)
    cx.marker("Spawn_Markers/Player", "PlayerSpawn", (0.0, T.VILLAGE_H + 0.05, T.V[1] + 112), 0.0, dict(note="Start of the game: inside the South Gate, looking up the main street"))
    spawns = place_spawns(cx, t)
    decals_to_mesh(cx)
    cx.flush()
    cameras(cx, t)
    for c in cx.out.man['cameras']:
        if c['pos'][1] - float(t.h(c['pos'][0], c['pos'][2])) < 12: cx.excl.append((c['pos'][0], c['pos'][2], 7.0, 'camera'))
    sc = veg.Scatter(t, out, rng, cx.excl)
    ntrees = sc.trees(); sc.undergrowth(); sc.rocks(); sc.underside(ledges); sc.islets(islets); sc.flush()
    print("vegetation", sc.counts, round(time.time() - t0, 1))
    m = measure(t)
    out.man['stats'].update(dict(measure=m, terrain_tris=st['tris'], vegetation=sc.counts, spawns=spawns,
                                 roads=[dict(name=r['name'], length_m=round(len(r['prof']) * 4.0), max_grade_pct=round(float(np.abs(np.diff(r['prof'])).max() / 4 * 100), 1)) for r in t.roads],
                                 rivers=[dict(name=r['name'], length_m=round(len(r['prof']) * 4.0), from_y=round(float(r['prof'][0]), 1), to_y=round(float(r['prof'][-1]), 1)) for r in t.rivers],
                                 waterfall_top=t.waterfall_top.tolist(), village_center=[float(T.V[0]), T.VILLAGE_H, float(T.V[1])]))
    # heights for the Godot side (placement checks)
    out.man['heightfield'] = dict(ng=T.NG, cell=T.CELL, half=T.HALF, buf=out._var(32, t.H.astype(np.float32).ravel(), 0))
    out.write(os.path.join(DATA, "island.bin"), os.path.join(DATA, "island.json"))
    print("WROTE", os.path.getsize(os.path.join(DATA, "island.bin")) / 1e6, "MB", round(time.time() - t0, 1), "s")
    print(json.dumps(m, indent=1))


if __name__ == "__main__":
    main()
