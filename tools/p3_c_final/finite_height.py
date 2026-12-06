"""Compare real Godot settlements with an independent triangle-clipping oracle.

Run against an imported project. To reproduce the historical control, copy only
tools/p3_c_final/finite_height.gd into the corresponding path of the P3-C tree.
The ordinary speed cases use the real paid-shot entry point in both versions.
"""
import argparse
import hashlib
import json
import math
import os
from pathlib import Path
import re
import struct
import subprocess


def cases():
    def shot(name, x, z, dx=1, dz=0, speed=16, yaw=0, omega=0, vx=0, vz=0):
        return dict(name=name, x=x, z=z, dx=dx, dz=dz, speed=speed, yaw=yaw,
                    omega=omega, vx=vx, vz=vz)
    return [
        shot("reported_side_z_minus_034", -2, -.34),
        shot("tip_inside", -2, -.38115), shot("tip_tangent", -2, -.38125),
        shot("tip_outside", -2, -.38135), shot("whole_silhouette_false_hit", -2, -.50),
        shot("side_joint_exact", -2, -.105), shot("side_black", -2, .35),
        shot("front_then_black", 0, -2, 0, 1), shot("rear_then_white", 0, 2, 0, -1),
        shot("front_true_tangent", .52, -2, 0, 1),
        shot("front_outside", .5202, -2, 0, 1),
        shot("front_micro_lead", .51999, -2, 0, 1),
        shot("front_subgroup_lead", .5199995, -2, 0, 1),
        shot("birth_only_black", 0, .35), shot("birth_only_white_low_contact", 0, -.34),
        shot("birth_both", 0, -.105), shot("initial_edge_black", -.670000, .35),
        shot("birth_outside", 0, -.50), shot("swept_high_speed", -2, -.34, speed=1500),
        shot("turning_low_contact", -2, -.34, omega=.7),
        shot("turning_translating", -2, .32, omega=2.4, vx=.50, vz=1/3),
        shot("moving_target", -2, -.34, vx=.48),
        shot("rotated_90_low_contact", -.34, 2, 0, -1, yaw=math.pi/2),
    ]


def read_meshes(path):
    blob = path.read_bytes()
    size = struct.unpack_from("<I", blob, 12)[0]
    gltf = json.loads(blob[20:20 + size])
    data = blob[28 + size:]
    def values(index, fmt):
        access = gltf["accessors"][index]
        view = gltf["bufferViews"][access["bufferView"]]
        offset = view.get("byteOffset", 0) + access.get("byteOffset", 0)
        step = view.get("byteStride", struct.calcsize(fmt))
        return [struct.unpack_from(fmt, data, offset + i * step) for i in range(access["count"])]
    assert all(set(node).isdisjoint({"matrix","scale","translation","rotation"}) for node in gltf["nodes"])
    parts = {}
    for mesh in gltf["meshes"]:
        p, = mesh["primitives"]
        vertices = values(p["attributes"]["POSITION"], "<fff")
        indices = [v for v, in values(p["indices"], "<H")]
        parts[{"PyramidFront":"white", "BlockBody":"black"}[mesh["name"]]] = [
            [vertices[i] for i in indices[j:j+3]] for j in range(0, len(indices), 3)]
    return parts


def shot_dimensions(scene):
    text = scene.read_text(encoding="utf-8")
    def vector(block, prop):
        field = re.search(prop + r" = Vector3\(([^)]+)\)", block)
        return [float(x) for x in field[1].split(",")]
    prism = text.split('type="BoxMesh" id="Prism"]')[1].split("[", 1)[0]
    w, h, length = vector(prism, "size")
    body = text.split('[node name="Body"')[1].split("[", 1)[0]
    _, _, rotation = vector(body, "rotation")
    assert w == h and abs(rotation - math.pi/4) < 1e-6
    return length/2, w/math.sqrt(2)


# Clip each real target triangle in projectile coordinates by the four lateral
# half-spaces of the diamond prism. The surviving vertices give the complete
# longitudinal span of the target inside that tube. Entry/exit need only a
# 1D interval test. This also detects a prism entirely inside the closed solid.
def section(triangles, c, t, radius):
    yaw = c["yaw"] + c["omega"] * t
    co, si = math.cos(yaw), math.sin(yaw)
    dx, dz = c["dx"], c["dz"]
    x0, z0 = c["x"] - c["vx"]*t, c["z"] - c["vz"]*t
    low, high = math.inf, -math.inf
    for face in triangles:
        poly = []
        for x, y, z in face:
            px, pz = co*x + si*z - x0, -si*x + co*z - z0
            poly.append((px*dx + pz*dz, px*dz - pz*dx, y-.58))
        for u, v in ((1,1), (1,-1), (-1,1), (-1,-1)):
            if not poly:
                break
            output = []
            a = poly[-1]
            da = a[1]*u + a[2]*v - radius
            # GLB and Godot Vector3 use single precision. Preserve exact
            # analytic tangencies whose mesh coordinates rounded on export.
            if abs(da) <= 4e-8:
                da = 0.
            for b in poly:
                db = b[1]*u + b[2]*v - radius
                if abs(db) <= 4e-8:
                    db = 0.
                if (da > 0) != (db > 0):
                    f = da/(da-db)
                    output.append(tuple(aa+(bb-aa)*f for aa,bb in zip(a,b)))
                if db <= 0:
                    output.append(b)
                a, da = b, db
            poly = output
        for longitudinal, _, _ in poly:
            low = min(low, longitudinal)
            high = max(high, longitudinal)
    return low, high


def expected(triangles, c, half, radius):
    if not (c["omega"] or c["vx"] or c["vz"]):
        low, high = section(triangles, c, 0, radius)
        at = max(0, (low-half)/c["speed"])
        return at if high >= -half-4e-8 and at <= .3 else None
    def overlaps(t):
        low, high = section(triangles, c, t, radius)
        center = c["speed"]*t
        return low <= center+half and high >= center-half
    for i in range(3001):
        hi = i/10000
        if overlaps(hi):
            lo = max(0, hi-.0001)
            for _ in range(32):
                mid = (lo+hi)/2
                if overlaps(mid):
                    hi = mid
                else:
                    lo = mid
            return hi
    return None


def witness_error(encoded, faces, c, t, half, radius):
    # The world emits Vector3 as a decimal tuple; allow its roundoff as well
    # as the documented CCD skin. Verify the point inside BOTH closed solids.
    x, y, z = (float(s) for s in encoded.strip("()").split(","))
    dx, dz = c["dx"], c["dz"]
    sx, sz = x-c["x"]-dx*t*c["speed"], z-c["z"]-dz*t*c["speed"]
    shot_error = max(abs(sx*dx+sz*dz)-half,
                     (abs(sx*dz-sz*dx)+abs(y-.58)-radius)/math.sqrt(2))
    yaw = c["yaw"]+c["omega"]*t
    co, si = math.cos(yaw), math.sin(yaw)
    tx, tz = x-c["vx"]*t, z-c["vz"]*t
    point = (co*tx-si*tz, y, si*tx+co*tz)
    vertices = set(v for face in faces for v in face)
    center = tuple(sum(v[i] for v in vertices)/len(vertices) for i in range(3))
    target_error = -math.inf
    def sub(a, b):
        return tuple(v-w for v,w in zip(a,b))
    def dot(a, b):
        return sum(v*w for v,w in zip(a,b))
    for a,b,d in faces:
        e,f = sub(b,a),sub(d,a)
        n = tuple(e[(i+1)%3]*f[(i+2)%3]-f[(i+1)%3]*e[(i+2)%3] for i in range(3))
        sign = 1 if dot(n,sub(center,a)) <= 0 else -1
        target_error = max(target_error, sign*dot(n,sub(point,a))/math.sqrt(dot(n,n)))
    return max(0, shot_error,target_error)


def study(project, out):
    mesh = project / "assets/models/p2_c/block.glb"
    scene = project / "assets/projectiles/p2_c/player.tscn"
    parts = read_meshes(mesh)
    half, radius = shot_dimensions(scene)
    rows = []
    raw = json.loads((out/"settlements.json").read_bytes())
    for c, obs in zip(cases(), raw, strict=True):
        assert c["name"] == obs["case"]
        enters = {part:expected(faces,c,half,radius) for part,faces in parts.items()}
        first = min((t for t in enters.values() if t is not None), default=None)
        group = sorted(part for part,t in enters.items() if t is not None and t <= first+1e-7)
        chosen = "white" if "white" in group else ("black" if group else None)
        hp = 4 if chosen == "black" else 5
        exits = [e for e in obs["events"] if e["type"]=="exit"]
        hits = [e for e in obs["events"] if e["type"] in ("target_hit","part_pending")]
        ids = [e["id"] for e in obs["events"] if "id" in e]
        checks = {
            "one_payment_per_ordinary_shot":obs["paid_count"] == (1 if c["speed"]==16 else 0),
            "one_identity":set(ids) == {obs["id"]} and obs["id"] != 0,
            "exit_count":len(exits) == int(bool(group)), "hp":obs["hp"] == hp,
            "still_flying":obs["still_flying"] == (not group),
            "exit_reason":(exits[0]["reason"] if exits else None) == chosen,
            "group":(sorted(hits[0]["parts"]) if hits else []) == group,
            "hit_count":len(hits)==int(bool(group)),
            "first_time":(abs(exits[0]["time"]-first) <= (4e-7 if c["omega"] else 7e-8))
                if exits and group else not exits and not group,
        }
        errors = {}
        if hits and "witness_xyz_by_part" in hits[0]:
            for part, value in hits[0]["witness_xyz_by_part"].items():
                errors[part] = witness_error(value,parts[part],c,hits[0]["time"],half,radius)
            checks["xyz_witness_inside_both_solids"] = set(errors)==set(group) and max(errors.values()) < 7e-6
        rows.append(dict(case=c["name"],oracle_part_entries=enters,expected_group=group,
                         expected_hp=hp,expected_exit=chosen,
                         actual_exit=exits[0]["reason"] if exits else None,
                         actual_time=exits[0]["time"] if exits else None,
                         actual_hp=obs["hp"],witness_gap_world_units=errors,checks=checks))
    failures = [r["case"] for r in rows if not all(r["checks"].values())]
    return {"half_length":half, "cross_section_diamond_radius":radius,
            "mesh_sha256":hashlib.sha256(mesh.read_bytes()).hexdigest(),
            "projectile_scene_sha256":hashlib.sha256(scene.read_bytes()).hexdigest(),
            "combat_sources_sha256":{p.name:hashlib.sha256(p.read_bytes()).hexdigest()
                for p in sorted((project/"scripts/combat").glob("*.gd"))},
            "assertions":sum(len(r["checks"]) for r in rows),"failed_cases":failures,"cases":rows}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--project", required=True,type=Path)
    parser.add_argument("--godot", required=True)
    parser.add_argument("--out", required=True,type=Path)
    args = parser.parse_args()
    project, out = args.project.resolve(), args.out.resolve()
    out.mkdir(parents=True,exist_ok=False)
    (out/"cases.json").write_text(json.dumps(cases(),indent=2)+"\n",encoding="utf-8")
    env = os.environ.copy()
    for var in ("APPDATA","LOCALAPPDATA","XDG_DATA_HOME","XDG_CACHE_HOME","XDG_CONFIG_HOME"):
        path = project/".godot"/"p3cf-user"/var.lower()
        path.mkdir(parents=True,exist_ok=True)
        env[var] = str(path)
    process = subprocess.run([args.godot,"--headless","--path",str(project),"--fixed-fps","60",
        "--log-file",str(out/"engine.log"),"--script","res://tools/p3_c_final/finite_height.gd",
        "--",out.as_posix()],env=env,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,timeout=90)
    print(process.stdout.decode("utf-8",errors="replace"))
    if process.returncode or not (out/"settlements.json").exists():
        return 1
    report = study(project,out)
    (out/"comparison.json").write_text(json.dumps(report,indent=2)+"\n",encoding="utf-8")
    print(report["assertions"],"checks; failed scenarios:",report["failed_cases"])
    return int(bool(report["failed_cases"]))


if __name__ == "__main__":
    raise SystemExit(main())
