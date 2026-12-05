"""Vegetation and rock scatter -> MultiMesh instance buffers grouped by district / asset / 300 m chunk."""
import math
import numpy as np
import terrain as T
from mb import ypr, xform, rot_x, rot_y

CHUNK = 480.0
COMMON = [f"CommonTree_{i}" for i in range(1, 6)]
PINE = [f"Pine_{i}" for i in range(1, 6)]
TWIST = [f"TwistedTree_{i}" for i in range(1, 6)]
DEAD = [f"DeadTree_{i}" for i in range(1, 6)]
SCALE = {"Common": (1.6, 2.4), "Pine": (1.7, 2.6), "Twisted": (0.75, 1.15), "Dead": (0.8, 1.3)}


def district_of(x, z, h, t):
    d = np.full(x.shape, "Mixed_Forest", dtype=object)
    d[T.dist(x, z, np.array([20.0, 640.0])) < 330] = "Southern_Meadows"
    d[(T.lake_e(x, z) < 1.9)] = "Lake_Shore"
    d[T.dist(x, z, T.MT) < 560] = "Mountain_Foothills"
    d[T.dist(x, z, T.GOB) < 210] = "Goblin_Crags"
    d[T.dist(x, z, T.OGRE) < 150] = "Ogre_Hollow"
    d[T.dist(x, z, T.COL) < 190] = "Colosseum_Plateau"
    d[T.dist(x, z, T.WOLF) < 330] = "Wolfwood"
    d[T.dist(x, z, T.MARSH) < 190] = "Slime_Marsh"
    return d


SPECIES = {  # district: weights (common, pine, twisted, dead), density multiplier
    "Wolfwood": ((0.2, 0.55, 0.22, 0.03), 1.25), "Mountain_Foothills": ((0.18, 0.7, 0.04, 0.08), 0.8),
    "Goblin_Crags": ((0.1, 0.3, 0.2, 0.4), 0.45), "Ogre_Hollow": ((0.3, 0.4, 0.2, 0.1), 0.9),
    "Colosseum_Plateau": ((0.0, 0.2, 0.2, 0.6), 0.2), "Slime_Marsh": ((0.15, 0.05, 0.35, 0.45), 0.75),
    "Lake_Shore": ((0.6, 0.15, 0.22, 0.03), 0.7), "Southern_Meadows": ((0.6, 0.25, 0.15, 0.0), 0.45),
    "Mixed_Forest": ((0.48, 0.37, 0.13, 0.02), 1.0)}


def excl_mask(x, z, excl, scale=1.0):
    m = np.zeros(x.shape, bool)
    for (ex, ez, er, tag) in excl:
        m |= (x - ex) ** 2 + (z - ez) ** 2 < (er * scale) ** 2
    return m


def jitter_grid(step, rng, t, inset=14.0):
    g = np.arange(-T.HALF + step / 2, T.HALF, step)
    gx, gz = np.meshgrid(g, g); gx = gx.ravel() + rng.uniform(-step * 0.45, step * 0.45, gx.size); gz = gz.ravel() + rng.uniform(-step * 0.45, step * 0.45, gz.size)
    ok = t.inside(gx, gz, inset)
    return gx[ok], gz[ok]


class Scatter:
    def __init__(self, t, out, rng, excl):
        self.t = t; self.out = out; self.rng = rng; self.excl = excl; self.groups = {}; self.counts = {}
        self.tree_pts = []

    def add(self, district, asset, x, z, y, yaw, scale, tilt=0.0, roll=0.0, cat="Trees"):
        cx_ = int((x + T.HALF) // CHUNK); cz_ = int((z + T.HALF) // CHUNK)
        key = (cat, district, asset, cx_, cz_)
        R = ypr(yaw, tilt, roll)
        self.groups.setdefault(key, []).append(xform(R, (x, y, z), scale))
        self.counts[cat] = self.counts.get(cat, 0) + 1

    def flush(self):
        vis = {"Trees": 0.0, "Rocks": 0.0, "Undergrowth": 170.0, "Grass": 120.0, "Underside": 0.0}
        for (cat, district, asset, cx_, cz_), xf in self.groups.items():
            parent = f"Forest/{district}/{cat}" if cat != "Underside" else "Island_Terrain/Underside_Vegetation"
            self.out.multimesh(asset, parent, f"{asset.split('/')[-1]}_c{cx_}_{cz_}", np.array(xf), vis_end=vis.get(cat, 0.0), shadow=cat in ("Trees", "Rocks", "Underside"))

    # --------------------------------------------------------------- trees
    def trees(self):
        t = self.t; rng = self.rng
        x, z = jitter_grid(6.2, rng, t, 16.0)
        h = t.h(x, z); ny = t.slope_y(x, z)
        fd = t.arr(t.FD, x, z)
        dist_ = district_of(x, z, h, t)
        dens = np.array([SPECIES[d][1] for d in dist_])
        p = np.clip(fd * 0.62 * dens, 0, 0.92)
        p[dist_ == "Colosseum_Plateau"] *= 0.35
        ok = rng.random(x.size) < p
        ok &= ny > 0.80
        ok &= h < 152
        ok &= T.lake_e(x, z) > 1.12
        ok &= t.arr(t.RIVD, x, z) > 13.0
        ok &= ~((T.dist(x, z, T.MARSH) < 150) & (h < T.MARSH_WL + 0.25))
        ok &= t.arr(t.ROADD, x, z) > t.arr(t.ROADW, x, z) + 3.5
        ok &= ~excl_mask(x, z, self.excl)
        x, z, h, dist_ = x[ok], z[ok], h[ok], dist_[ok]
        for i in range(len(x)):
            w = np.array(SPECIES[dist_[i]][0], float)
            if h[i] > 110: w = np.array([0.0, 0.85, 0.0, 0.15])
            k = rng.choice(4, p=w / w.sum())
            fam, lst = [("Common", COMMON), ("Pine", PINE), ("Twisted", TWIST), ("Dead", DEAD)][k]
            asset = "nature/" + lst[rng.integers(0, 5)]
            lo, hi = SCALE[fam]
            s = rng.uniform(lo, hi)
            if h[i] > 100: s *= 0.8
            self.add(dist_[i], asset, x[i], z[i], h[i] - 0.25 * s, rng.uniform(0, math.tau), s, rng.uniform(-0.04, 0.04), rng.uniform(-0.04, 0.04))
            self.tree_pts.append((x[i], z[i]))
        return len(x)

    # --------------------------------------------------------------- undergrowth & grass
    def undergrowth(self):
        t = self.t; rng = self.rng
        x, z = jitter_grid(3.4, rng, t, 14.0)
        h = t.h(x, z); ny = t.slope_y(x, z); fd = t.arr(t.FD, x, z); dist_ = district_of(x, z, h, t)
        e = T.lake_e(x, z); rvd = t.arr(t.RIVD, x, z); rd = t.arr(t.ROADD, x, z); rw = t.arr(t.ROADW, x, z)
        base_ok = (ny > 0.72) & (h < 150) & (e > 1.02) & (rvd > 9.8) & (rd > rw + 0.6) & ~excl_mask(x, z, self.excl, 0.92)
        base_ok &= ~((T.dist(x, z, T.MARSH) < 150) & (h < T.MARSH_WL + 0.1))
        u = rng.random(x.size)
        wet = ((e < 1.3) | (rvd < 16) | (dist_ == "Slime_Marsh"))
        meadow = (dist_ == "Southern_Meadows") | ((fd < 0.3) & (h < 90))
        rules = [  # asset list, probability array, category, scale range
            (["Fern_1"], np.where(fd > 0.45, 0.20 * fd, 0.0), "Undergrowth", (0.9, 1.5)),
            (["Bush_Common", "Bush_Common_Flowers"], 0.035 + 0.06 * (fd > 0.3), "Undergrowth", (0.9, 1.6)),
            (["Plant_1_Big", "Plant_7_Big"], np.where(wet | (fd > 0.6), 0.09, 0.015), "Undergrowth", (0.9, 1.4)),
            (["Grass_Wispy_Tall", "Grass_Common_Tall"], np.where(wet, 0.35, np.where(meadow, 0.30, 0.10)), "Grass", (0.9, 1.5)),
            (["Grass_Common_Short", "Grass_Wispy_Short", "Clover_1", "Clover_2"], np.where(meadow, 0.32, 0.12 * (1 - fd)), "Grass", (1.0, 1.6)),
            (["Flower_3_Group", "Flower_4_Group", "Flower_3_Single", "Flower_4_Single"], np.where(meadow, 0.12, np.where(e < 1.8, 0.06, 0.01)), "Grass", (0.8, 1.2)),
            (["Mushroom_Common", "Mushroom_Laetiporus"], np.where(dist_ == "Slime_Marsh", 0.10, np.where(dist_ == "Wolfwood", 0.035, 0.008)), "Undergrowth", (0.9, 1.8)),
        ]
        acc = np.zeros(x.size)
        for (assets, prob, cat, (lo, hi)) in rules:
            prob = np.broadcast_to(prob, x.shape)
            sel = base_ok & (u >= acc) & (u < acc + prob)
            acc = acc + prob
            for i in np.nonzero(sel)[0]:
                a = "nature/" + assets[rng.integers(0, len(assets))]
                s = rng.uniform(lo, hi)
                self.add(dist_[i], a, x[i] + rng.uniform(-0.8, 0.8), z[i] + rng.uniform(-0.8, 0.8), h[i] - 0.05, rng.uniform(0, math.tau), s, cat=cat)
        # reeds hugging the waterline (allowed right at the edge)
        x, z = jitter_grid(2.6, rng, t, 14.0)
        e = T.lake_e(x, z); rvd = t.arr(t.RIVD, x, z); h = t.h(x, z)
        shore = ((e > 0.99) & (e < 1.12)) | ((rvd > 8.5) & (rvd < 12.5)) | ((T.dist(x, z, T.MARSH) < 140) & (np.abs(h - T.MARSH_WL) < 0.25))
        shore &= rng.random(x.size) < 0.55
        shore &= ~excl_mask(x, z, self.excl, 0.9) & (t.arr(t.ROADD, x, z) > t.arr(t.ROADW, x, z) + 0.5)
        for i in np.nonzero(shore)[0]:
            self.add("Lake_Shore" if e[i] < 1.2 else "River_Banks", "nature/" + ["Grass_Wispy_Tall", "Plant_1_Big", "Grass_Common_Tall"][rng.integers(0, 3)],
                     x[i], z[i], h[i] - 0.1, rng.uniform(0, math.tau), rng.uniform(1.1, 1.8), cat="Grass")

    # --------------------------------------------------------------- rocks
    def rocks(self):
        t = self.t; rng = self.rng
        x, z = jitter_grid(9.0, rng, t, 4.0)
        h = t.h(x, z); ny = t.slope_y(x, z); dist_ = district_of(x, z, h, t)
        r = np.hypot(x, z); R = T.edge_r(np.arctan2(z, x))
        rim = (r > R - 30) & (r < R - 6)
        p = 0.025 + 0.25 * np.clip(0.9 - ny, 0, 1) + 0.12 * (dist_ == "Goblin_Crags") + 0.08 * (dist_ == "Mountain_Foothills") + 0.10 * (dist_ == "Ogre_Hollow")
        p = p + 0.55 * rim * (1 - t.arr(t.rim_open, x, z))
        rvd = t.arr(t.RIVD, x, z); p = p + 0.18 * ((rvd > 9) & (rvd < 18))
        ok = rng.random(x.size) < p
        ok &= T.lake_e(x, z) > 1.05
        ok &= t.arr(t.ROADD, x, z) > t.arr(t.ROADW, x, z) + 2.5
        ok &= ~excl_mask(x, z, self.excl)
        ok &= rvd > 9.5
        for i in np.nonzero(ok)[0]:
            big = rim[i] or (ny[i] < 0.75 and rng.random() < 0.5) or dist_[i] in ("Goblin_Crags", "Ogre_Hollow")
            s = rng.uniform(2.0, 4.8) if big else rng.uniform(0.5, 1.6)
            if rim[i]: s = rng.uniform(1.6, 3.4)
            a = "nature/Rock_Medium_%d" % rng.integers(1, 4)
            self.add(dist_[i], a, x[i], z[i], h[i] - 0.35 * s, rng.uniform(0, math.tau), s, rng.uniform(-0.25, 0.25), rng.uniform(-0.25, 0.25), cat="Rocks")
        # pebbles along trails
        for r_ in t.roads:
            if r_['kind'] == 4: continue
            smp = r_['samples']
            for i in range(0, len(smp), 5):
                if rng.random() > 0.5: continue
                d = smp[min(i + 1, len(smp) - 1)] - smp[max(i - 1, 0)]; n = np.linalg.norm(d)
                if n < 1e-6: continue
                side = np.array([-d[1], d[0]]) / n * (r_['hw'] + rng.uniform(0.3, 1.4)) * (1 if rng.random() < 0.5 else -1)
                q = smp[i] + side
                if T.dist(np.array(q[0]), np.array(q[1]), T.V) < T.WALL_R + 4: continue
                self.add("Path_Edges", "nature/Pebble_Round_%d" % rng.integers(1, 6), q[0], q[1], float(t.h(*q)) - 0.02, rng.uniform(0, 6.28), rng.uniform(1.5, 3.5), cat="Undergrowth")

    # --------------------------------------------------------------- underside
    def underside(self, ledges):
        rng = self.rng
        for (p, a, kind) in ledges:
            if kind == 'ledge' and rng.random() < 0.45:
                asset = "nature/" + (PINE + COMMON + ["Bush_Common", "Fern_1"])[rng.integers(0, 12)]
                s = rng.uniform(1.2, 2.0) if "Tree" in asset or "Pine" in asset else rng.uniform(1.2, 2.2)
                inward = np.array([math.cos(a), 0, math.sin(a)]) * -3.0
                self.add("Underside", asset, p[0] + inward[0], p[2] + inward[2], p[1] - 0.8, rng.uniform(0, 6.28), s, rng.uniform(-0.25, 0.25), 0, cat="Underside")
            elif kind == 'lip' and rng.random() < 0.22:
                # hanging roots: dead/twisted trunks upside down, leaning out of the cliff
                asset = "nature/" + DEAD[rng.integers(0, 5)]
                s = rng.uniform(0.45, 0.85)
                R = rot_y(-a + math.pi / 2) @ rot_x(math.pi - rng.uniform(0.15, 0.4))
                self.groups.setdefault(("Underside", "Underside", asset, 0, 0), []).append(xform(R, (p[0], p[1] + 2.0, p[2]), s))
            elif kind == 'lip' and rng.random() < 0.25:
                asset = "village/Prop_Vine%d" % [1, 2, 5, 6][rng.integers(0, 4)]
                R = rot_y(-a + math.pi / 2)
                self.groups.setdefault(("Underside", "Underside", asset, 0, 0), []).append(xform(R, (p[0], p[1] + 1.0, p[2]), rng.uniform(2.5, 4.5)))

    def islets(self, islets):
        rng = self.rng
        for (x, y, z, r) in islets:
            for k in range(int(r / 9)):
                a = rng.uniform(0, 6.28); d = rng.uniform(0, r * 0.7)
                self.groups.setdefault(("Underside", "Underside", "nature/" + PINE[rng.integers(0, 5)], 1, 1), []).append(
                    xform(rot_y(rng.uniform(0, 6.28)), (x + math.cos(a) * d, y - 0.5, z + math.sin(a) * d), rng.uniform(1.5, 2.4)))
