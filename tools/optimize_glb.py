"""Shrink the Godot-exported GLB: deduplicate identical images, cap texture size, re-encode
opaque textures as JPEG, and repack the binary chunk.  Geometry is left untouched.

usage: python optimize_glb.py in.glb out.glb [max_px] [instances.json]
"""
import hashlib, io, json, struct, sys
from PIL import Image

src, dst = sys.argv[1], sys.argv[2]
MAXPX = int(sys.argv[3]) if len(sys.argv) > 3 else 1024

with open(src, "rb") as f:
    magic, ver, _ = struct.unpack("<III", f.read(12))
    jl, jt = struct.unpack("<II", f.read(8)); j = json.loads(f.read(jl))
    bl, bt = struct.unpack("<II", f.read(8)); bin_ = f.read(bl)

# restore MultiMesh instance transforms (see build_island.gd _export_glb)
if len(sys.argv) > 4:
    side = json.load(open(sys.argv[4], encoding="utf-8")); fixed = 0
    for n in j["nodes"]:
        nm = n.get("name", "")
        if nm.startswith("MMX") and nm[:9] in side and nm == nm[:9] + side[nm[:9]]["name"]:
            e = side[nm[:9]]; ch = n.get("children", [])
            assert len(ch) == e["n"], (nm, len(ch), e["n"])
            for i, c in enumerate(ch):
                cn = j["nodes"][c]
                for key in ("translation", "rotation", "scale"): cn.pop(key, None)
                cn["matrix"] = [round(v, 5) for v in e["xf"][i * 16:(i + 1) * 16]]
                cn["name"] = f"{e['name']}_{i:04d}"
            n["name"] = e["name"]; fixed += len(ch)
    print("instance transforms restored:", fixed)

bv = j["bufferViews"]
def view(i):
    v = bv[i]; o = v.get("byteOffset", 0); return bin_[o:o + v["byteLength"]]

img_views = {im["bufferView"] for im in j.get("images", []) if "bufferView" in im}
new_bytes = {}          # bufferView index -> new payload
canon = {}              # pixel hash -> image index
img_remap = {}
before = sum(bv[i]["byteLength"] for i in img_views)
for k, im in enumerate(j.get("images", [])):
    if "bufferView" not in im: continue
    data = view(im["bufferView"])
    pic = Image.open(io.BytesIO(data)); pic.load()
    h = hashlib.sha1(pic.tobytes() + str(pic.size).encode() + pic.mode.encode()).hexdigest()
    if h in canon:
        img_remap[k] = canon[h]; continue
    canon[h] = k; img_remap[k] = k
    if max(pic.size) > MAXPX:
        s = MAXPX / max(pic.size); pic = pic.resize((max(1, round(pic.width * s)), max(1, round(pic.height * s))), Image.LANCZOS)
    alpha = pic.mode in ("RGBA", "LA") and pic.getchannel("A").getextrema()[0] < 250
    out = io.BytesIO()
    if alpha:
        pic.save(out, "PNG", optimize=True); im["mimeType"] = "image/png"
    else:
        pic.convert("RGB").save(out, "JPEG", quality=88, optimize=True); im["mimeType"] = "image/jpeg"
    new_bytes[im["bufferView"]] = out.getvalue()

for t in j.get("textures", []):
    if "source" in t: t["source"] = img_remap.get(t["source"], t["source"])
# images that became duplicates: point them at their canonical bufferView, drop their own payload
dead = set()
for k, c in img_remap.items():
    if k != c:
        dead.add(j["images"][k]["bufferView"]); j["images"][k]["bufferView"] = j["images"][c]["bufferView"]
        j["images"][k]["mimeType"] = j["images"][c]["mimeType"]

# repack the buffer: every live view, 4-byte aligned; dead views shrink to a 4-byte stub
out = bytearray();
for i, v in enumerate(bv):
    payload = b"\0\0\0\0" if i in dead else new_bytes.get(i, view(i))
    while len(out) % 4: out.append(0)
    v["byteOffset"] = len(out); v["byteLength"] = len(payload); out += payload
    v["buffer"] = 0
while len(out) % 4: out.append(0)
j["buffers"] = [{"byteLength": len(out)}]

js = json.dumps(j, separators=(",", ":")).encode()
while len(js) % 4: js += b" "
with open(dst, "wb") as f:
    f.write(struct.pack("<III", 0x46546C67, 2, 12 + 8 + len(js) + 8 + len(out)))
    f.write(struct.pack("<II", len(js), 0x4E4F534A)); f.write(js)
    f.write(struct.pack("<II", len(out), 0x004E4942)); f.write(out)
after = sum(len(b) for b in new_bytes.values())
print(f"images {len(j['images'])} unique {len(canon)}; image bytes {before/1e6:.1f} MB -> {after/1e6:.1f} MB; file {len(out)/1e6:.1f} MB")
