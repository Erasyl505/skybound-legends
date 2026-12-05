"""Minimal merged-mesh builder + Godot binary-variant writer."""
import math, struct, json
import numpy as np


def rot_y(yaw):
    c, s = math.cos(yaw), math.sin(yaw)
    return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]], dtype=np.float64)


def rot_x(a):
    c, s = math.cos(a), math.sin(a)
    return np.array([[1, 0, 0], [0, c, -s], [0, s, c]], dtype=np.float64)


def rot_z(a):
    c, s = math.cos(a), math.sin(a)
    return np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]], dtype=np.float64)


def ypr(yaw=0.0, pitch=0.0, roll=0.0):
    return rot_y(yaw) @ rot_x(pitch) @ rot_z(roll)


class Surf:
    def __init__(self):
        self.p = []; self.n = []; self.uv = []; self.c = []; self.i = []; self.nv = 0

    def add(self, p, n, uv, c, idx):
        p = np.asarray(p, np.float32); self.p.append(p); self.n.append(np.asarray(n, np.float32))
        self.uv.append(np.asarray(uv, np.float32)); self.c.append(np.asarray(c, np.float32))
        self.i.append(np.asarray(idx, np.int64) + self.nv); self.nv += len(p)

    def arrays(self):
        if not self.p: return None
        return (np.concatenate(self.p), np.concatenate(self.n), np.concatenate(self.uv), np.concatenate(self.c), np.concatenate(self.i).astype(np.int32))


class MB:
    """Collects geometry per material."""
    def __init__(self, name, parent):
        self.name = name; self.parent = parent; self.s = {}

    def surf(self, mat):
        if mat not in self.s: self.s[mat] = Surf()
        return self.s[mat]

    def empty(self):
        return all(len(s.p) == 0 for s in self.s.values())

    # ---- primitives -------------------------------------------------
    def box(self, mat, center, size, R=None, color=(1, 1, 1, 1), tile=2.0):
        sx, sy, sz = [s * 0.5 for s in size]
        R = np.eye(3) if R is None else R
        c = np.asarray(center, np.float64)
        faces = [  # normal, u axis, v axis, extents
            ((1, 0, 0), (0, 0, -1), (0, 1, 0), sx, sz, sy), ((-1, 0, 0), (0, 0, 1), (0, 1, 0), sx, sz, sy),
            ((0, 1, 0), (1, 0, 0), (0, 0, -1), sy, sx, sz), ((0, -1, 0), (1, 0, 0), (0, 0, 1), sy, sx, sz),
            ((0, 0, 1), (1, 0, 0), (0, 1, 0), sz, sx, sy), ((0, 0, -1), (-1, 0, 0), (0, 1, 0), sz, sx, sy)]
        P = []; N = []; UV = []; I = []
        for k, (n, u, v, dn, du, dv) in enumerate(faces):
            n = np.array(n, float); u = np.array(u, float); v = np.array(v, float)
            base = n * dn
            corners = [base - u * du - v * dv, base + u * du - v * dv, base + u * du + v * dv, base - u * du + v * dv]
            for q in corners: P.append(c + R @ q)
            N += [R @ n] * 4
            UV += [(0, 2 * dv / tile), (2 * du / tile, 2 * dv / tile), (2 * du / tile, 0), (0, 0)]
            o = 4 * k; I += [o, o + 2, o + 1, o, o + 3, o + 2]
        self.surf(mat).add(P, N, UV, [color] * 24, I)

    def cyl(self, mat, base, r0, r1, h, segs=16, R=None, color=(1, 1, 1, 1), tile=2.0, caps=True, a0=0.0, a1=math.tau):
        R = np.eye(3) if R is None else R
        b = np.asarray(base, np.float64); P = []; N = []; UV = []; I = []
        full = abs(a1 - a0 - math.tau) < 1e-6
        n_ring = segs + 1
        slope = (r0 - r1) / max(h, 1e-6)
        for k in range(n_ring):
            a = a0 + (a1 - a0) * k / segs
            d = np.array([math.cos(a), 0, math.sin(a)])
            nn = np.array([d[0], slope, d[2]]); nn /= np.linalg.norm(nn)
            for y, r in ((0.0, r0), (h, r1)):
                P.append(b + R @ (d * r + np.array([0, y, 0]))); N.append(R @ nn)
                UV.append(((a - a0) * max(r0, r1) / tile, (h - y) / tile))
        for k in range(segs):
            o = 2 * k; I += [o, o + 3, o + 1, o, o + 2, o + 3]
        if caps:
            for y, r, sgn in ((h, r1, 1), (0.0, r0, -1)):
                if r <= 1e-4: continue
                o = len(P); P.append(b + R @ np.array([0, y, 0])); N.append(R @ np.array([0, sgn, 0])); UV.append((0.5, 0.5))
                for k in range(n_ring):
                    a = a0 + (a1 - a0) * k / segs
                    P.append(b + R @ np.array([math.cos(a) * r, y, math.sin(a) * r])); N.append(R @ np.array([0, sgn, 0]))
                    UV.append((math.cos(a) * r / tile, math.sin(a) * r / tile))
                for k in range(segs):
                    if sgn > 0: I += [o, o + 1 + k, o + 2 + k]
                    else: I += [o, o + 2 + k, o + 1 + k]
        self.surf(mat).add(P, N, UV, [color] * len(P), I)

    def quad(self, mat, corners, color=(1, 1, 1, 1), uvs=None, double=False):
        p = np.asarray(corners, np.float64)
        n = np.cross(p[1] - p[0], p[3] - p[0]); n /= max(np.linalg.norm(n), 1e-9)
        uvs = uvs if uvs is not None else [(0, 1), (1, 1), (1, 0), (0, 0)]
        self.surf(mat).add(p, [n] * 4, uvs, [color] * 4, [0, 2, 1, 0, 3, 2])
        if double:
            self.surf(mat).add(p, [-n] * 4, uvs, [color] * 4, [0, 1, 2, 0, 2, 3])

    def prism(self, mat, center, w, h, d, R=None, color=(1, 1, 1, 1), tile=2.0):
        """Triangular gable prism: base width w (x), height h (y), depth d (z); base at center.y."""
        R = np.eye(3) if R is None else R; c = np.asarray(center, float)
        A = np.array([-w / 2, 0, 0]); B = np.array([w / 2, 0, 0]); C = np.array([0, h, 0]); dz = np.array([0, 0, d / 2])
        tri_f = [A + dz, B + dz, C + dz]; tri_b = [B - dz, A - dz, C - dz]
        P = []; N = []; UV = []; I = []
        def add_poly(pts, uvs):
            o = len(P); pts = [c + R @ q for q in pts]
            n = np.cross(pts[1] - pts[0], pts[2] - pts[0]); n /= max(np.linalg.norm(n), 1e-9)
            P.extend(pts); N.extend([n] * len(pts)); UV.extend(uvs)
            for k in range(1, len(pts) - 1): I.extend([o, o + k + 1, o + k])
        add_poly(tri_f, [(0, h / tile), (w / tile, h / tile), (w / 2 / tile, 0)])
        add_poly(tri_b, [(0, h / tile), (w / tile, h / tile), (w / 2 / tile, 0)])
        sl = math.hypot(w / 2, h) / tile
        add_poly([A - dz, A + dz, C + dz, C - dz], [(0, sl), (d / tile, sl), (d / tile, 0), (0, 0)])
        add_poly([B + dz, B - dz, C - dz, C + dz], [(0, sl), (d / tile, sl), (d / tile, 0), (0, 0)])
        add_poly([A + dz, A - dz, B - dz, B + dz], [(0, 0), (d / tile, 0), (d / tile, w / tile), (0, w / tile)])
        self.surf(mat).add(P, N, UV, [color] * len(P), I)

    def grid(self, mat, P, N, UV, C, tris):
        self.surf(mat).add(P, N, UV, C, tris)


# ----------------------------------------------------------------- writer
class Out:
    def __init__(self):
        self.chunks = []; self.off = 0; self.man = dict(meshes=[], multimesh=[], assets=[], lights=[], markers=[], cameras=[], collisions=[], buildings=[], decals=[], stats={})

    def _var(self, tid, arr, comps):
        arr = np.ascontiguousarray(arr, dtype=np.int32 if tid == 30 else np.float32)
        n = len(arr) if comps > 0 else arr.size
        b = struct.pack('<II', tid, n) + arr.tobytes()
        o = self.off; self.chunks.append(b); self.off += len(b); return [o, len(b)]

    def mesh(self, mb: MB, extra=None):
        if mb.empty(): return
        surfs = []
        for mat, s in mb.s.items():
            a = s.arrays()
            if a is None: continue
            p, n, uv, c, i = a
            surfs.append(dict(mat=mat, p=self._var(36, p, 3), n=self._var(36, n, 3), uv=self._var(35, uv, 2), c=self._var(37, c, 4), i=self._var(30, i, 0), nv=int(len(p))))
        e = dict(name=mb.name, parent=mb.parent, surfaces=surfs)
        if extra: e.update(extra)
        self.man['meshes'].append(e)

    def multimesh(self, asset, parent, name, xforms, vis_end=0.0, shadow=True):
        """xforms: (n, 3, 4) row-major basis|origin -> Godot MultiMesh buffer layout."""
        if len(xforms) == 0: return
        buf = np.asarray(xforms, np.float32).reshape(len(xforms), 12)
        self.man['multimesh'].append(dict(asset=asset, parent=parent, name=name, count=int(len(xforms)), buf=self._var(32, buf.ravel(), 0), vis_end=vis_end, shadow=shadow))

    def write(self, path_bin, path_json):
        with open(path_bin, 'wb') as f:
            for b in self.chunks: f.write(b)
        with open(path_json, 'w', encoding='utf-8') as f:
            json.dump(self.man, f, ensure_ascii=False, indent=1, default=lambda o: o.tolist() if hasattr(o, 'tolist') else float(o))


def xform(R, origin, scale=1.0):
    """Row-major 3x4: basis rows with scale applied column-wise (Godot Basis columns = axes)."""
    B = np.asarray(R, float) * scale
    return np.concatenate([B, np.asarray(origin, float).reshape(3, 1)], axis=1)
