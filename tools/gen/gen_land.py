"""Terrain chunks, underside, water, clouds."""
import math
import numpy as np
import terrain as T
from mb import MB, rot_y

CH = 64  # cells per chunk (256 m)


def forest_density(t, x, z):
    x = np.asarray(x, float); z = np.asarray(z, float)
    fd = 0.42 + 0.5 * T.NF(x, z, 1 / 170, 3)
    fd += 0.95 * np.exp(-(T.dist(x, z, T.WOLF) / 300) ** 2)
    fd += 0.45 * np.exp(-(T.dist(x, z, np.array([260.0, -120.0])) / 230) ** 2)
    fd += 0.45 * np.exp(-(T.dist(x, z, np.array([-170.0, -330.0])) / 230) ** 2)
    fd += 0.40 * np.exp(-(T.dist(x, z, np.array([420.0, 760.0])) / 230) ** 2)
    fd += 0.35 * np.exp(-(T.dist(x, z, np.array([760.0, -120.0])) / 220) ** 2)
    fd -= 0.70 * np.exp(-(T.dist(x, z, np.array([20.0, 640.0])) / 250) ** 2)     # southern meadows
    fd -= 1.20 * np.exp(-(T.dist(x, z, T.V) / 230) ** 4)
    fd -= 0.9 * np.exp(-(T.dist(x, z, T.STONES) / 90) ** 2)
    return np.clip(fd, 0, 1)


def colour_grid(t):
    x, z, H = T.X, T.Z, t.H
    n = T.NC(x, z, 1 / 45, 3); n2 = T.ND(x, z, 1 / 90, 3)
    fd = forest_density(t, x, z); t.FD = fd
    grass_d = np.array([0.15, 0.25, 0.075]); grass_l = np.array([0.27, 0.37, 0.11]); floor = np.array([0.13, 0.15, 0.07])
    col = grass_d + (grass_l - grass_d) * np.clip(0.5 + 0.6 * n, 0, 1)[..., None]
    col = col + (floor - col) * (np.clip(fd - 0.35, 0, 1) * 1.1)[..., None]
    # alpine / mountain
    alp = np.clip((H - 120) / 90, 0, 1)[..., None]
    col = col + (np.array([0.32, 0.31, 0.26]) - col) * alp * (0.65 + 0.35 * np.clip(n2 + 0.5, 0, 1)[..., None])
    # rim: rocky ground before the drop
    rim = (T.ss(t.R - 34, t.R - 8, t.r) * (1 - t.rim_open))[..., None]
    col = col + (np.array([0.30, 0.29, 0.25]) - col) * rim * 0.75
    # river banks + lake shore mud/grass
    bank = T.ss(22, 8, t.RIVD)[..., None]
    col = col + (np.array([0.17, 0.15, 0.10]) - col) * bank * 0.7
    e = T.lake_e(x, z)
    shore = (T.ss(1.25, 1.0, e))[..., None]
    col = col + (np.array([0.24, 0.22, 0.15]) - col) * shore * 0.8
    # marsh
    dm = T.dist(x, z, T.MARSH)
    marsh = T.ss(175, 110, dm)[..., None]
    mcol = np.array([0.11, 0.14, 0.06]) + np.array([0.06, 0.03, 0.02]) * np.clip(n[..., None] + 0.5, 0, 1)
    col = col + (mcol - col) * marsh
    # village ground (trampled), cave plaza, colosseum
    dv = T.dist(x, z, T.V)
    vil = T.ss(T.WALL_R + 6, T.WALL_R - 4, dv)[..., None]
    col = col + (np.array([0.20, 0.20, 0.12]) - col) * vil * 0.6
    dc = T.dist(x, z, T.CAVE)
    col = col + (np.array([0.33, 0.31, 0.28]) - col) * T.ss(44, 30, dc)[..., None] * 0.85
    dk = T.dist(x, z, T.COL)
    col = col + (np.array([0.34, 0.32, 0.22]) - col) * T.ss(150, 95, dk)[..., None] * 0.6
    col = col + (np.array([0.47, 0.41, 0.30]) - col) * T.ss(48, 46, dk)[..., None]
    dg = T.dist(x, z, T.GOB)
    col = col + (np.array([0.21, 0.19, 0.14]) - col) * T.ss(60, 30, dg)[..., None] * 0.8
    do = T.dist(x, z, T.OGRE)
    col = col + (np.array([0.27, 0.25, 0.19]) - col) * T.ss(75, 40, do)[..., None] * 0.7
    # roads
    kind = t.ROADK; rd = t.ROADD; rw = t.ROADW
    road_t = T.ss(rw + 1.6, rw - 0.4, rd)[..., None]
    dirt = np.where((kind == 3)[..., None], np.array([0.19, 0.15, 0.10]), np.array([0.31, 0.25, 0.17]))
    dirt = np.where((kind == 4)[..., None], np.array([0.29, 0.28, 0.26]), dirt)
    dirt = dirt * (0.85 + 0.3 * np.clip(n[..., None] + 0.5, 0, 1))
    col = col + (dirt - col) * road_t
    col *= (0.88 + 0.24 * np.clip(n2 + 0.5, 0, 1))[..., None]
    return np.clip(col, 0, 1)


def rock_colour(t, x, z, h, ny):
    n = T.NC(x, z, 1 / 30, 3)
    base = np.array([0.36, 0.34, 0.31]) * (0.8 + 0.35 * np.clip(n + 0.5, 0, 1))[..., None]
    moss = np.clip((ny - 0.45) * 2.5, 0, 1)[..., None] * np.clip(1.0 - (h - 150) / 120, 0, 1)[..., None]
    base = base + (np.array([0.19, 0.24, 0.11]) - base) * moss * 0.6
    return base


def terrain_meshes(t, out):
    H = t.H; col = colour_grid(t)
    gy, gx = np.gradient(H, T.CELL)
    N = np.stack([-gx, np.ones_like(H), -gy], -1); N /= np.linalg.norm(N, axis=-1, keepdims=True)
    inside = t.r < t.R + 16
    t.normals = N
    nchunks = int(math.ceil((T.NG - 1) / CH))
    stats = dict(tris=0)
    for cj in range(nchunks):
        for ci in range(nchunks):
            i0, i1 = ci * CH, min((ci + 1) * CH, T.NG - 1); j0, j1 = cj * CH, min((cj + 1) * CH, T.NG - 1)
            sl = (slice(j0, j1 + 1), slice(i0, i1 + 1))
            ins = inside[sl]
            cell_ok = ins[:-1, :-1] & ins[1:, :-1] & ins[:-1, 1:] & ins[1:, 1:]
            if not cell_ok.any(): continue
            px = T.X[sl]; pz = T.Z[sl]; ph = H[sl]; nn = N[sl]; cc = col[sl]
            nx_ = px.shape[1]
            vid = np.arange(px.size).reshape(px.shape)
            a = vid[:-1, :-1]; b = vid[:-1, 1:]; c = vid[1:, :-1]; d = vid[1:, 1:]
            tri = np.concatenate([np.stack([a, b, d], -1)[cell_ok], np.stack([a, d, c], -1)[cell_ok]])
            P = np.stack([px, ph, pz], -1).reshape(-1, 3); NN = nn.reshape(-1, 3); C = cc.reshape(-1, 3)
            fn = np.cross(P[tri[:, 1]] - P[tri[:, 0]], P[tri[:, 2]] - P[tri[:, 0]])
            fny = -fn[:, 1] / np.maximum(np.linalg.norm(fn, axis=1), 1e-9)  # CW winding -> flip
            steep = fny < 0.68
            mb = MB(f"Terrain_Chunk_{ci:02d}_{cj:02d}", "Island_Terrain")
            for mat, sel in (("Terrain_Ground", ~steep), ("Terrain_Rock", steep)):
                tt = tri[sel]
                if len(tt) == 0: continue
                used = np.unique(tt); remap = -np.ones(len(P), np.int64); remap[used] = np.arange(len(used))
                p = P[used]; n_ = NN[used]
                if mat == "Terrain_Rock":
                    c_ = np.clip(rock_colour(t, p[:, 0], p[:, 2], p[:, 1], n_[:, 1]) / 0.36, 0, 1)
                    uv = np.stack([p[:, 0] / 9.0 + p[:, 2] / 13.0, -p[:, 1] / 9.0], -1)
                else:
                    c_ = C[used]; uv = np.stack([p[:, 0] / 5.0, p[:, 2] / 5.0], -1)
                c4 = np.concatenate([c_, np.ones((len(used), 1))], 1)
                mb.grid(mat, p, n_, uv, c4, remap[tt].ravel())
                stats['tris'] += len(tt)
            # coarse collision mesh (8 m)
            cs = (slice(j0, j1 + 1, 2), slice(i0, i1 + 1, 2))
            ins2 = inside[cs]; ok2 = ins2[:-1, :-1] & ins2[1:, :-1] & ins2[:-1, 1:] & ins2[1:, 1:]
            if ok2.any():
                P2 = np.stack([T.X[cs], H[cs], T.Z[cs]], -1).reshape(-1, 3); vid2 = np.arange(len(P2)).reshape(ins2.shape)
                a2 = vid2[:-1, :-1]; b2 = vid2[:-1, 1:]; c2 = vid2[1:, :-1]; d2 = vid2[1:, 1:]
                tri2 = np.concatenate([np.stack([a2, b2, d2], -1)[ok2], np.stack([a2, d2, c2], -1)[ok2]])
                cm = MB(f"COL_Terrain_{ci:02d}_{cj:02d}", "Collisions/Terrain")
                cm.grid("Collision", P2, np.tile([0, 1, 0], (len(P2), 1)), np.zeros((len(P2), 2)), np.ones((len(P2), 4)), tri2.ravel())
                out.mesh(cm, dict(collision=True))
            out.mesh(mb, dict(chunk=[ci, cj]))
    return stats


# ---------------------------------------------------------------- underside
PROFILE = [(1.016, 0), (1.012, 14), (1.004, 34), (0.985, 38), (0.975, 66), (0.962, 100), (0.935, 106), (0.90, 150),
           (0.84, 200), (0.76, 248), (0.67, 292), (0.57, 336), (0.47, 380), (0.37, 422), (0.28, 462), (0.20, 500),
           (0.13, 536), (0.07, 568), (0.03, 596), (0.005, 618)]


def underside(t, out, rng):
    NA = 720
    ang = np.linspace(0, math.tau, NA, endpoint=False)
    R = T.edge_r(ang)
    top_x = np.cos(ang) * (R + 10); top_z = np.sin(ang) * (R + 10)
    ytop = t.h(top_x, top_z) + 3.0
    rows = []
    prof = []
    for k in range(len(PROFILE) - 1):
        a, b = PROFILE[k], PROFILE[k + 1]
        for s in range(3):
            f = s / 3.0; prof.append((a[0] + (b[0] - a[0]) * f, a[1] + (b[1] - a[1]) * f))
    prof.append(PROFILE[-1])
    nr = len(prof)
    P = np.zeros((nr, NA + 1, 3)); C = np.zeros((nr, NA + 1, 3))
    angs = np.append(ang, math.tau)
    for k, (rf, dep) in enumerate(prof):
        aa = angs
        Rk = T.edge_r(aa) + 16
        noise_r = T.NR(np.cos(aa) * 300 + k * 7, np.sin(aa) * 300 + dep, 1 / 60, 3)
        ribs = T.NC(np.cos(aa) * 900, np.sin(aa) * 900, 1 / 25, 3)          # vertical crags (angle only)
        jag = (0.03 + 0.07 * min(dep / 200, 1.0)) * noise_r + (0.012 + 0.05 * min(dep / 150, 1.0)) * ribs
        rad = Rk * rf * (1 + jag) if k > 0 else Rk * rf
        yt = np.append(ytop, ytop[0])
        dn = T.ND(np.cos(aa) * 500, np.sin(aa) * 500 + k * 13, 1 / 40, 3)
        y = yt - dep * (1 + 0.12 * dn) if k > 0 else yt
        P[k, :, 0] = np.cos(aa) * rad; P[k, :, 2] = np.sin(aa) * rad; P[k, :, 1] = y
    # close the seam exactly
    P[:, -1] = P[:, 0]
    # normals by finite differences
    du = np.roll(P, -1, axis=1) - np.roll(P, 1, axis=1)
    dv = np.zeros_like(P); dv[1:-1] = P[2:] - P[:-2]; dv[0] = P[1] - P[0]; dv[-1] = P[-1] - P[-2]
    Nn = np.cross(dv, du); Nn /= np.maximum(np.linalg.norm(Nn, axis=-1, keepdims=True), 1e-9)
    # make sure normals point outward
    outward = np.stack([np.cos(angs), np.zeros_like(angs), np.sin(angs)], -1)[None]
    flip = (Nn * outward).sum(-1) < 0; Nn[flip] *= -1
    n = T.NC(P[..., 0] * 0.5, P[..., 2] * 0.5 + P[..., 1], 1 / 30, 3)
    rock = np.array([0.30, 0.28, 0.26]) * (0.75 + 0.4 * np.clip(n + 0.5, 0, 1))[..., None]
    deep = np.clip(-(P[..., 1] - 20) / 600, 0, 1)[..., None]
    rock = rock + (np.array([0.22, 0.23, 0.26]) - rock) * deep * 0.6
    moss = np.clip((Nn[..., 1] - 0.35) * 2, 0, 1)[..., None] * (1 - deep)
    rock = rock + (np.array([0.18, 0.25, 0.10]) - rock) * moss
    C = np.clip(rock / 0.32, 0, 1)
    vid = np.arange(nr * (NA + 1)).reshape(nr, NA + 1)
    a = vid[:-1, :-1]; b = vid[:-1, 1:]; c = vid[1:, :-1]; d = vid[1:, 1:]
    # orientation: rows go downward, angle increases ccw seen from above -> check winding numerically
    tri = np.concatenate([np.stack([a, d, b], -1).reshape(-1, 3), np.stack([a, c, d], -1).reshape(-1, 3)])
    Pf = P.reshape(-1, 3); Nf = Nn.reshape(-1, 3)
    fn = np.cross(Pf[tri[:, 1]] - Pf[tri[:, 0]], Pf[tri[:, 2]] - Pf[tri[:, 0]])
    if (fn * Nf[tri[:, 0]]).sum(1).mean() > 0:   # Godot front faces are clockwise -> geometric normal opposite
        tri = tri[:, [0, 2, 1]]
    uv = np.stack([np.repeat(np.linspace(0, 1, NA + 1)[None], nr, 0) * 6600 / 14.0, P[..., 1] / 14.0], -1).reshape(-1, 2)
    # split into 8 angular sectors for culling
    mbs = []
    for s in range(8):
        lo, hi = s * NA // 8, (s + 1) * NA // 8
        sel = ((tri[:, 0] % (NA + 1)) >= lo) & ((tri[:, 0] % (NA + 1)) < hi)
        tt = tri[sel]; used = np.unique(tt); remap = -np.ones(len(Pf), np.int64); remap[used] = np.arange(len(used))
        mb = MB(f"Island_Underside_{s}", "Island_Terrain/Underside")
        mb.grid("Underside_Rock", Pf[used], Nf[used], uv[used], np.concatenate([C.reshape(-1, 3)[used], np.ones((len(used), 1))], 1), remap[tt].ravel())
        out.mesh(mb)
    # ledge points for plants/roots: rows 3 and 6 of PROFILE (shelves)
    ledges = []
    for k_prof, kind in ((9, 'ledge'), (18, 'ledge'), (1, 'lip'), (2, 'lip')):
        for i in range(0, NA, 3):
            ledges.append((P[k_prof, i].copy(), angs[i], kind))
    return ledges


def water(t, out):
    # lake
    mb = MB("Lake_Of_Lanterns_Water", "River_And_Lake")
    seg = 160; ang = np.linspace(0, math.tau, seg, endpoint=False)
    pts = []
    for a in ang:
        lo, hi = 0.0, 400.0
        d = np.array([math.cos(a), math.sin(a)])
        for _ in range(30):
            m = (lo + hi) / 2; p = T.L + d * m
            if T.lake_e(p[0], p[1]) < 1.06: lo = m
            else: hi = m
        pts.append(T.L + d * lo)
    P = [[T.L[0], T.WL, T.L[1]]] + [[p[0], T.WL, p[1]] for p in pts]
    I = []
    for k in range(seg): I += [0, 1 + k, 1 + (k + 1) % seg]
    # winding: centre, k, k+1 with angle increasing (x->z) is clockwise seen from above -> front
    P = np.array(P); uv = np.stack([P[:, 0] / 24.0, P[:, 2] / 24.0], -1)
    mb.grid("Water_Lake", P, np.tile([0, 1, 0], (len(P), 1)), uv, np.ones((len(P), 4)), I)
    out.mesh(mb)
    # rivers as ribbons
    for rv in t.rivers:
        smp, prof = rv['samples'], rv['prof']; n = len(smp)
        mb = MB(rv['name'] + "_Water", "River_And_Lake")
        tang = np.gradient(smp, axis=0); tang /= np.linalg.norm(tang, axis=1, keepdims=True)
        nor = np.stack([-tang[:, 1], tang[:, 0]], 1)
        w = rv['hw0'] + (rv['hw1'] - rv['hw0']) * np.arange(n) / n + 1.6
        L_ = smp + nor * w[:, None]; Rr = smp - nor * w[:, None]
        y = prof + 0.05
        P = np.zeros((n * 2, 3)); P[0::2, 0] = L_[:, 0]; P[0::2, 2] = L_[:, 1]; P[1::2, 0] = Rr[:, 0]; P[1::2, 2] = Rr[:, 1]
        P[0::2, 1] = y; P[1::2, 1] = y
        along = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(smp, axis=0), axis=1))])
        uv = np.zeros((n * 2, 2)); uv[0::2, 0] = 0; uv[1::2, 0] = 2 * w / 10.0; uv[0::2, 1] = -along / 10.0; uv[1::2, 1] = -along / 10.0
        I = []
        for k in range(n - 1):
            a, b, c, d = 2 * k, 2 * k + 1, 2 * k + 2, 2 * k + 3
            I += [a, c, b, b, c, d]
        P_ = P; tri = np.array(I).reshape(-1, 3)
        fn = np.cross(P_[tri[:, 1]] - P_[tri[:, 0]], P_[tri[:, 2]] - P_[tri[:, 0]])
        if fn[:, 1].mean() > 0: tri = tri[:, [0, 2, 1]]
        # slope-dependent foam tint (rapids)
        sl = np.abs(np.gradient(prof)) / 4.0
        foam = np.clip(sl * 6, 0, 0.6)
        C = np.ones((n * 2, 4)); C[0::2, :3] = (1 + foam)[:, None]; C[1::2, :3] = (1 + foam)[:, None]
        mb.grid("Water_River", P, np.tile([0, 1, 0], (len(P), 1)), uv, np.clip(C, 0, 1.6), tri.ravel())
        out.mesh(mb)
    # marsh pools: one sheet that shows only where the ground dips below it
    mb = MB("Slime_Marsh_Pools", "River_And_Lake")
    seg = 96; ang = np.linspace(0, math.tau, seg, endpoint=False)
    P = [[T.MARSH[0], T.MARSH_WL, T.MARSH[1]]] + [[T.MARSH[0] + math.cos(a) * 140, T.MARSH_WL, T.MARSH[1] + math.sin(a) * 140] for a in ang]
    I = []
    for k in range(seg): I += [0, 1 + k, 1 + (k + 1) % seg]
    P = np.array(P)
    mb.grid("Water_Marsh", P, np.tile([0, 1, 0], (len(P), 1)), np.stack([P[:, 0] / 12, P[:, 2] / 12], -1), np.ones((len(P), 4)), I)
    out.mesh(mb)
    waterfall(t, out)


def waterfall(t, out):
    rv = [r for r in t.rivers if r['name'] == 'River_Lake_Outflow'][0]
    top = rv['samples'][-1]; y0 = rv['prof'][-1]
    d = t.waterfall_dir; side = np.array([-d[1], d[0]])
    mb = MB("East_Rim_Waterfall", "River_And_Lake/Waterfalls")
    rows = 40; width0 = rv['hw1'] + 1.0
    for layer, (off, wmul, mat) in enumerate(((0.0, 1.0, "Waterfall"), (1.2, 1.25, "Waterfall_Mist"))):
        P = []; uv = []; C = []
        for k in range(rows + 1):
            f = k / rows; drop = 460 * f ** 1.05
            out_d = 2 + 26 * f ** 0.6 + off
            c = top + d * out_d
            w = width0 * wmul * (1 + 1.6 * f)
            y = y0 + 0.2 - drop
            for s in (-1, 1):
                p = c + side * w * s
                P.append([p[0], y, p[1]]); uv.append([0 if s < 0 else 1.5 * wmul, -drop / 40.0 + layer * 0.37])
                C.append([1, 1, 1, max(0.0, 1.0 - f ** 2 * 0.8) * (0.85 if layer == 0 else 0.45)])
        P = np.array(P); I = []
        for k in range(rows):
            a, b, c2, dd = 2 * k, 2 * k + 1, 2 * k + 2, 2 * k + 3
            I += [a, b, c2, b, dd, c2]
        nrm = np.tile([d[0], 0.2, d[1]], (len(P), 1))
        mb.grid(mat, P, nrm, np.array(uv), np.array(C), I)
    # lip foam strip at the edge
    out.mesh(mb)
    t.waterfall_top = np.array([top[0], y0, top[1]])


def clouds(out):
    for layer, (y, r0, r1, uvs) in enumerate(((-300.0, 0.0, 9000.0, 900.0), (-215.0, 1250.0, 7000.0, 600.0))):
        mb = MB(f"Cloud_Sea_{layer}", "Sky_And_Clouds")
        seg = 96; rings = [r0, 1500, 2600, 4200, r1] if r0 == 0 else [r0, 1700, 2600, 4200, r1]
        P = []; uv = []; C = []
        for ri, r in enumerate(rings):
            for k in range(seg + 1):
                a = math.tau * k / seg
                P.append([math.cos(a) * r, y + (ri % 2) * 6, math.sin(a) * r]); uv.append([math.cos(a) * r / uvs + layer * 0.3, math.sin(a) * r / uvs])
                fade = 0.0 if ri == len(rings) - 1 or (ri == 0 and r0 > 0) else 1.0
                C.append([1, 1, 1, fade])
        I = []
        for ri in range(len(rings) - 1):
            for k in range(seg):
                a = ri * (seg + 1) + k; b = a + 1; c = a + seg + 1; d = c + 1
                I += [a, b, c, b, d, c]
        P = np.array(P); tri = np.array(I).reshape(-1, 3)
        fn = np.cross(P[tri[:, 1]] - P[tri[:, 0]], P[tri[:, 2]] - P[tri[:, 0]])
        if fn[:, 1].mean() > 0: tri = tri[:, [0, 2, 1]]
        mb.grid("Cloud_Sea", P, np.tile([0, 1, 0], (len(P), 1)), np.array(uv), np.array(C), tri.ravel())
        out.mesh(mb)


def floating_islets(out, rng):
    """Small rock islets drifting around the island: depth cues for every view."""
    res = []
    spots = [(1450, -350, 40, 70), (-1500, -500, -60, 90), (1250, 1050, -120, 55), (-1150, 1150, 20, 80), (300, -1600, 90, 110),
             (-1700, 400, -150, 60), (1750, 300, -220, 75), (-600, -1500, -40, 65)]
    for k, (x, z, y, r) in enumerate(spots):
        mb = MB(f"Floating_Islet_{k}", "Island_Terrain/Floating_Islets")
        seg = 28; rows = [(1.0, 0.0), (0.98, -4), (0.85, -r * 0.25), (0.6, -r * 0.6), (0.3, -r * 1.0), (0.05, -r * 1.35)]
        P = []; C = []
        n = T.ValueNoise(500 + k)
        for ri, (rf, dy) in enumerate(rows):
            for s in range(seg + 1):
                a = math.tau * s / seg
                jit = 1 + 0.18 * n(math.cos(a) * 3, math.sin(a) * 3 + ri, 1.0, 2)
                P.append([x + math.cos(a) * r * rf * jit, y + dy + (n(s, ri * 5, 0.7, 2) * r * 0.08 if ri > 1 else 0), z + math.sin(a) * r * rf * jit])
                C.append([0.55, 0.85, 0.35] if ri == 0 else [0.95, 0.9, 0.85])
        top = len(P); P.append([x, y + 2.5, z]); C.append([0.55, 0.85, 0.35])
        I = []
        for ri in range(len(rows) - 1):
            for s in range(seg):
                a = ri * (seg + 1) + s; b = a + 1; c = a + seg + 1; d = c + 1
                I += [a, c, b, b, c, d]
        for s in range(seg): I += [top, s + 1, s]
        P = np.array(P, float)
        tri = np.array(I).reshape(-1, 3)
        # per-vertex normal: outward from islet axis
        nrm = P - np.array([x, y - r * 0.4, z]); nrm /= np.linalg.norm(nrm, axis=1, keepdims=True)
        fn = np.cross(P[tri[:, 1]] - P[tri[:, 0]], P[tri[:, 2]] - P[tri[:, 0]])
        if (fn * nrm[tri[:, 0]]).sum(1).mean() > 0: tri = tri[:, [0, 2, 1]]
        uv = np.stack([P[:, 0] / 9 + P[:, 2] / 13, P[:, 1] / 9], -1)
        mb.grid("Underside_Rock", P, nrm, uv, np.concatenate([np.array(C), np.ones((len(C), 1))], 1), tri.ravel())
        out.mesh(mb)
        res.append((x, y + 2.0, z, r))
    return res
