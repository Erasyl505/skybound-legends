"""Heightfield + masks for the First Island (Godot axes: +X east, -Z north, +Y up, metres)."""
import math
import numpy as np

CELL = 4.0
HALF = 1240.0
NG = int(HALF * 2 / CELL) + 1
XS = -HALF + np.arange(NG) * CELL
X, Z = np.meshgrid(XS, XS)          # X[iz, ix], Z[iz, ix]

V = np.array([0.0, 150.0]); WALL_R = 140.0; VILLAGE_H = 24.0
L = np.array([330.0, 330.0]); LRX, LRZ, LROT = 180.0, 125.0, 0.26; WL = 16.0
MT = np.array([120.0, -700.0]); MT2 = np.array([-90.0, -780.0])
CAVE = np.array([40.0, -372.0]); CAVE_H = 76.0
COL = np.array([-620.0, -280.0]); COL_H = 50.0
OGRE = np.array([-300.0, -560.0]); GOB = np.array([470.0, -235.0]); WOLF = np.array([-430.0, 160.0])
MARSH = np.array([590.0, 560.0]); MARSH_WL = 13.2
STONES = np.array([-330.0, 590.0]); TOWER = np.array([-345.0, -150.0])


# ---------------------------------------------------------------- noise
class ValueNoise:
    def __init__(self, seed, period=256):
        rng = np.random.default_rng(seed)
        self.g = rng.random((period, period)).astype(np.float64) * 2 - 1
        self.p = period

    def __call__(self, x, z, freq, octaves=4, lac=2.0, gain=0.5):
        x = np.asarray(x, dtype=np.float64); z = np.asarray(z, dtype=np.float64)
        out = np.zeros(np.broadcast(x, z).shape); amp = 1.0; norm = 0.0; f = freq
        for o in range(octaves):
            out += amp * self._one(x * f + o * 17.3, z * f + o * 31.7)
            norm += amp; amp *= gain; f *= lac
        return out / norm

    def _one(self, x, z):
        x0 = np.floor(x); z0 = np.floor(z); tx = x - x0; tz = z - z0
        tx = tx * tx * tx * (tx * (tx * 6 - 15) + 10); tz = tz * tz * tz * (tz * (tz * 6 - 15) + 10)
        i0 = x0.astype(np.int64) % self.p; j0 = z0.astype(np.int64) % self.p
        i1 = (i0 + 1) % self.p; j1 = (j0 + 1) % self.p
        g = self.g
        a = g[j0, i0]; b = g[j0, i1]; c = g[j1, i0]; d = g[j1, i1]
        return (a + (b - a) * tx) * (1 - tz) + (c + (d - c) * tx) * tz


NB = ValueNoise(101); ND = ValueNoise(102); NC = ValueNoise(103); NR = ValueNoise(104)
NF = ValueNoise(105); NM = ValueNoise(106); NW = ValueNoise(107)


def ss(a, b, x):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def edge_r(a):
    return 1060.0 + 55.0 * np.sin(3.0 * a + 0.4) + 38.0 * np.sin(5.0 * a + 1.9) + 18.0 * np.sin(11.0 * a + 0.7)


def edge_point(a, inset):
    return np.array([math.cos(a), math.sin(a)]) * (float(edge_r(a)) - inset)


def dist(px, pz, c):
    return np.hypot(px - c[0], pz - c[1])


def lake_e(x, z):
    px = np.asarray(x) - L[0]; pz = np.asarray(z) - L[1]
    u = px * math.cos(LROT) + pz * math.sin(LROT); v = -px * math.sin(LROT) + pz * math.cos(LROT)
    ang = np.arctan2(v, u)
    wob = 1.0 + 0.07 * np.sin(3 * ang + 1.0) + 0.05 * np.sin(7 * ang + 2.0)
    return np.hypot(u / LRX, v / LRZ) / wob


# ---------------------------------------------------------------- polyline helpers
def resample(pts, step):
    pts = np.asarray(pts, dtype=np.float64); out = []
    for a, b in zip(pts[:-1], pts[1:]):
        n = max(1, int(np.linalg.norm(b - a) / step))
        for k in range(n):
            out.append(a + (b - a) * k / n)
    out.append(pts[-1]); return np.array(out)


def smooth1d(arr, win, iters):
    a = arr.copy()
    for _ in range(iters):
        p = np.pad(a, win, mode='edge'); k = np.ones(2 * win + 1) / (2 * win + 1)
        a = np.convolve(p, k, mode='valid')
    return a


def strip(samples, reach):
    """Distance from every grid cell (within bbox) to polyline. Returns (slice_z, slice_x, d, fidx)."""
    mn = samples.min(0) - reach; mx = samples.max(0) + reach
    i0 = max(0, int((mn[0] + HALF) / CELL)); i1 = min(NG - 1, int((mx[0] + HALF) / CELL) + 1)
    j0 = max(0, int((mn[1] + HALF) / CELL)); j1 = min(NG - 1, int((mx[1] + HALF) / CELL) + 1)
    sx = slice(i0, i1 + 1); sz = slice(j0, j1 + 1)
    px = X[sz, sx]; pz = Z[sz, sx]
    best = np.full(px.shape, 1e9); bidx = np.zeros(px.shape)
    for i in range(len(samples) - 1):
        a = samples[i]; b = samples[i + 1]; ab = b - a; l2 = max(ab @ ab, 1e-9)
        t = np.clip(((px - a[0]) * ab[0] + (pz - a[1]) * ab[1]) / l2, 0, 1)
        d = np.hypot(px - (a[0] + ab[0] * t), pz - (a[1] + ab[1] * t))
        m = d < best; best[m] = d[m]; bidx[m] = i + t[m]
    return sz, sx, best, bidx


def interp_prof(prof, f):
    i = np.clip(np.floor(f).astype(int), 0, len(prof) - 1); j = np.minimum(i + 1, len(prof) - 1)
    return prof[i] + (prof[j] - prof[i]) * (f - i)


class Terrain:
    def __init__(self):
        self.roads = []; self.rivers = []; self.viewpoints = []
        self.build()

    # bilinear sample
    def h(self, x, z):
        fx = (np.asarray(x, dtype=np.float64) + HALF) / CELL; fz = (np.asarray(z, dtype=np.float64) + HALF) / CELL
        ix = np.clip(np.floor(fx).astype(int), 0, NG - 2); iz = np.clip(np.floor(fz).astype(int), 0, NG - 2)
        tx = np.clip(fx - ix, 0, 1); tz = np.clip(fz - iz, 0, 1); H = self.H
        a = H[iz, ix]; b = H[iz, ix + 1]; c = H[iz + 1, ix]; d = H[iz + 1, ix + 1]
        return (a + (b - a) * tx) * (1 - tz) + (c + (d - c) * tx) * tz

    def arr(self, A, x, z):
        ix = np.clip(np.round((np.asarray(x) + HALF) / CELL).astype(int), 0, NG - 1)
        iz = np.clip(np.round((np.asarray(z) + HALF) / CELL).astype(int), 0, NG - 1)
        return A[iz, ix]

    def normal(self, x, z, e=2.0):
        n = np.stack([self.h(x - e, z) - self.h(x + e, z), np.full(np.shape(x), 2 * e), self.h(x, z - e) - self.h(x, z + e)], -1)
        return n / np.linalg.norm(n, axis=-1, keepdims=True)

    def build(self):
        x, z = X, Z
        r = np.hypot(x, z); a = np.arctan2(z, x); R = edge_r(a)
        self.R = R; self.r = r
        h = 22.0 + NB(x, z, 1 / 420, 4) * 16.0 + ND(x, z, 1 / 90, 3) * 3.0
        for c, amp, rad in [((-300, -180), 30, 110), ((700, -150), 55, 200), ((-640, 220), 38, 170), ((300, 790), 26, 180),
                            ((-260, 860), 20, 150), ((-820, -60), 30, 160), ((180, -260), 22, 120), ((820, 640), 24, 140)]:
            h += amp * np.exp(-(dist(x, z, np.array(c, dtype=float)) / rad) ** 2) * (0.75 + 0.5 * (1.0 - np.abs(NR(x, z, 1 / 160, 4))))
        ridge = 1.0 - np.abs(NR(x, z, 1 / 160, 4))
        dm = dist(x, z, MT)
        h += 340.0 * np.exp(-(dm / 250.0) ** 2) * (0.82 + 0.36 * ridge)
        h += 50.0 * ridge ** 2 * np.exp(-(dm / 360.0) ** 2)
        h += 170.0 * np.exp(-(dist(x, z, MT2) / 175.0) ** 2) * (0.85 + 0.3 * ridge)
        h += 24.0 * np.exp(-(dist(x, z, GOB) / 150.0) ** 2) * (0.7 + 0.6 * ridge)
        h += 20.0 * np.exp(-(dist(x, z, np.array([-520.0, -250.0])) / 280.0) ** 2)
        h -= 6.0 * np.exp(-(dist(x, z, np.array([0.0, 640.0])) / 300.0) ** 2)
        self.ridge = ridge
        # colosseum plateau
        d = dist(x, z, COL) * (1 + 0.04 * np.sin(np.arctan2(z - COL[1], x - COL[0]) * 5))
        h = h + (COL_H - h) * ss(190, 150, d)
        # ogre hollow
        oh = float(self._hs(h, *OGRE)) - 11.0
        d = dist(x, z, OGRE); h = h + (oh + ND(x, z, 1 / 90) * 0.6 - h) * ss(120, 55, d)
        self.ogre_floor = oh
        # village terrace
        d = dist(x, z, V); h = h + (VILLAGE_H - h) * ss(225, 168, d)
        # cave plaza and cliff face behind it
        px = x - CAVE[0]; pz = z - CAVE[1]; d = np.hypot(px, pz)
        h = h + (CAVE_H - h) * ss(62, 40, d)
        face = CAVE_H + np.minimum((-30.0 - pz) * 2.6, 36.0) * ss(75, 45, np.abs(px))
        m = (pz < -30) & (pz > -120) & (np.abs(px) < 75); h[m] = np.maximum(h[m], face[m])
        # lake basin
        e = lake_e(x, z)
        inside = e < 1.0
        h[inside] = np.minimum(h[inside], WL - 0.7 - 8.0 * (1 - e[inside] ** 2))
        band = (e >= 1.0) & (e < 1.55)
        t = ss(1.0, 1.55, e[band]); h[band] = np.maximum(WL + 0.6 + (h[band] - (WL + 0.6)) * t, WL + 0.4)
        # slime marsh
        d = dist(x, z, MARSH)
        target = MARSH_WL + 0.12 + NM(x, z, 1 / 26, 2) * 1.6 + ND(x, z, 1 / 90) * 0.4
        h = h + (target - h) * ss(170, 105, d)
        self.H = h
        self.ROADD = np.full(h.shape, 999.0); self.ROADW = np.zeros(h.shape); self.ROADK = np.zeros(h.shape, dtype=np.int8)
        self.RIVD = np.full(h.shape, 999.0); self.RIVS = np.full(h.shape, -999.0)
        self._routes(); self._apply_roads(); self._rim(); self._rivers(); self._apply_rivers(); self._edge_drop()

    def _hs(self, h, x, z):
        ix = int(round((x + HALF) / CELL)); iz = int(round((z + HALF) / CELL)); return h[iz, ix]

    # ------------------------------------------------------------ routes
    def _routes(self):
        vp_s = edge_point(math.radians(84), 26); vp_e = edge_point(math.radians(18), 30); vp_w = edge_point(math.radians(196), 26)
        self.viewpoints = [vp_s, vp_e, vp_w]
        Vv = V
        R = self.roads
        def road(name, pts, hw, blend, kind):
            R.append(dict(name=name, pts=np.array(pts, dtype=np.float64), hw=hw, blend=blend, kind=kind))
        road("Road_North_Cave_Pass", [Vv + [0, -WALL_R - 22], [-50, -60], [-72, -160], [-25, -218], [58, -242], [92, -290], [66, -332], [42, -342]], 3.6, 10, 1)
        road("Road_West_Colosseum", [Vv + [-WALL_R - 22, 0], [-250, 125], [-345, 55], [-405, -40], [-430, -150], [-458, -235], [-525, -276]], 3.6, 10, 1)
        road("Road_East_Lake_Marsh", [Vv + [WALL_R + 22, 0], [205, 172], [270, 184], [330, 186], [400, 200], [468, 248], [535, 318], [572, 400], [588, 468]], 3.2, 9, 1)
        road("Road_South_Viewpoint", [Vv + [0, WALL_R + 22], [14, 420], [40, 600], [70, 780], vp_s], 3.2, 9, 1)
        road("Trail_Goblin_Ruins", [[400, 200], [425, 100], [445, -20], [458, -130], [466, -195]], 2.6, 7, 2)
        road("Trail_Lake_South_Shore", [[16, 430], [120, 470], [250, 505], [410, 490], [520, 470], [586, 470]], 2.4, 6, 2)
        road("Trail_Standing_Stones", [[18, 440], [-110, 505], [-240, 560], [-318, 586]], 2.4, 6, 2)
        road("Trail_West_Overlook", [[-318, 586], [-500, 520], [-700, 420], vp_w], 2.2, 6, 2)
        road("Trail_Ogre_Hollow", [[-428, -130], [-395, -260], [-345, -400], [-310, -505]], 2.6, 7, 2)
        road("Trail_Wolfwood", [[-250, 125], [-330, 205], [-440, 250], [-540, 190], [-575, 60], [-500, -10], [-405, -40]], 1.8, 4, 3)
        road("Trail_Stream_Crossing", [[92, -290], [190, -300], [284, -318], [360, -240], [440, -150], [458, -130]], 2.2, 6, 2)
        road("Trail_East_Falls_Overlook", [[552, 352], [680, 345], [800, 330], vp_e + [-20, -40]], 2.2, 6, 2)
        # village streets (painted only, terrain is already flat)
        road("Village_Main_Street", [Vv + [0, -WALL_R - 4], Vv + [0, WALL_R + 4]], 3.2, 0.5, 4)
        road("Village_Cross_Street", [Vv + [-WALL_R - 4, 0], Vv + [WALL_R + 4, 0]], 3.0, 0.5, 4)

    def _apply_roads(self):
        for r in self.roads:
            smp = resample(r['pts'], 4.0)
            prof = self.h(smp[:, 0], smp[:, 1])
            raw0, raw1 = prof[0], prof[-1]
            prof = smooth1d(prof, 14, 6)
            n = len(prof); ramp = min(18, n // 3)
            w = np.zeros(n); w[:ramp] = np.linspace(1, 0, ramp) ** 2
            prof = prof + (raw0 - prof[0]) * w
            w = np.zeros(n); w[n - ramp:] = np.linspace(0, 1, ramp) ** 2
            prof = prof + (raw1 - prof[-1]) * w
            r['samples'] = smp; r['prof'] = prof
            hw, bl = r['hw'], r['blend']
            sz, sx, d, f = strip(smp, hw + bl)
            hr = interp_prof(prof, f); t = ss(hw, hw + bl, d); m = d <= hw + bl
            Hs = self.H[sz, sx]
            if r['kind'] != 4:
                Hs[m] = hr[m] + (Hs[m] - hr[m]) * t[m]
            RD = self.ROADD[sz, sx]; RW = self.ROADW[sz, sx]; RK = self.ROADK[sz, sx]
            mm = d < RD; RD[mm] = d[mm]; RW[mm] = hw; RK[mm] = r['kind']

    def _rim(self):
        x, z, r, R = X, Z, self.r, self.R
        open_ = np.zeros(x.shape)
        for vp in self.viewpoints:
            open_ = np.maximum(open_, ss(55, 25, dist(x, z, vp)))
        rim = (4.0 + 2.5 * (ND(x * 2, z * 2, 1 / 90) * 0.5 + 0.5)) * ss(R - 38, R - 12, r)
        m = (r > R - 40) & (r < R + 60)
        self.H[m] += (rim * (1 - open_))[m]
        self.rim_open = open_

    def _rivers(self):
        spring = np.array([226.0, -482.0])
        self._river("River_Mountain_Stream", [spring, [240, -420], [282, -320], [300, -175], [330, -45], [322, 105], [318, 222]], 4.0, 8.5, None, WL)
        a = math.radians(20.5); endp = edge_point(a, -22.0)
        lake_out = L + np.array([math.cos(LROT), math.sin(LROT)]) * (LRX * 0.86)
        self._river("River_Lake_Outflow", [lake_out, [600, 398], [700, 382], [820, 392], [930, 380], endp], 7.0, 9.0, WL, None)
        self.waterfall_end = endp; self.waterfall_dir = (endp - np.array([930.0, 380.0])) / np.linalg.norm(endp - np.array([930.0, 380.0]))

    def _river(self, name, pts, hw0, hw1, start_level, end_level):
        smp = resample(np.array(pts, dtype=np.float64), 4.0)
        prof = self.h(smp[:, 0], smp[:, 1]) - 2.4
        if start_level is not None: prof[0] = start_level
        prof = np.minimum.accumulate(prof - np.arange(len(prof)) * 0.015) + np.arange(len(prof)) * 0.015
        for i in range(1, len(prof)): prof[i] = min(prof[i], prof[i - 1] - 0.015)
        prof = smooth1d(prof, 4, 2)
        for i in range(1, len(prof)): prof[i] = min(prof[i], prof[i - 1] - 0.01)
        if end_level is not None:
            n = len(prof)
            for i in range(max(0, n - 30), n):
                t = (i - (n - 30)) / 29.0; prof[i] = max(prof[i] + (end_level - prof[i]) * t, end_level)
        self.rivers.append(dict(name=name, pts=np.array(pts, dtype=np.float64), samples=smp, prof=prof, hw0=hw0, hw1=hw1))

    def _apply_rivers(self):
        for rv in self.rivers:
            smp, prof = rv['samples'], rv['prof']; n = len(smp)
            sz, sx, d, f = strip(smp, rv['hw1'] + 26.0)
            s = interp_prof(prof, f); w = rv['hw0'] + (rv['hw1'] - rv['hw0']) * f / n
            Hs = self.H[sz, sx]; h = Hs.copy()
            inn = d < w
            h[inn] = np.minimum(h[inn], s[inn] - 0.4 - 1.8 * (1 - (d[inn] / w[inn]) ** 2))
            out = (~inn) & (d <= rv['hw1'] + 26.0)
            t = ss(w, w + 24.0, d); bank = s + 0.7 + (d - w) * 0.25
            ho = np.minimum(h, bank + (h - bank) * t); ho = np.maximum(ho, s + 0.35)
            h[out] = ho[out]
            Hs[...] = h
            RD = self.RIVD[sz, sx]; RS = self.RIVS[sz, sx]
            mm = d < RD; RD[mm] = d[mm]; RS[mm] = s[mm]
            rv['width'] = (rv['hw0'], rv['hw1'])

    def _edge_drop(self):
        r, R = self.r, self.R
        m = r > R
        self.H[m] -= (r[m] - R[m]) * 1.6 + ((r[m] - R[m]) / 7.0) ** 2

    # ------------------------------------------------------------ queries (vectorised)
    def is_water(self, x, z, margin=0.0):
        e = lake_e(x, z)
        rd = self.arr(self.RIVD, x, z)
        hh = self.h(x, z)
        marsh = (dist(np.asarray(x), np.asarray(z), MARSH) < 150) & (hh < MARSH_WL + 0.12 + margin * 0.05)
        return (e < 1.0 + margin * 0.01) | (rd < 9.5 + margin) | marsh

    def inside(self, x, z, inset=10.0):
        x = np.asarray(x); z = np.asarray(z)
        return np.hypot(x, z) < edge_r(np.arctan2(z, x)) - inset

    def slope_y(self, x, z):
        return self.normal(np.asarray(x, dtype=float), np.asarray(z, dtype=float))[..., 1]
