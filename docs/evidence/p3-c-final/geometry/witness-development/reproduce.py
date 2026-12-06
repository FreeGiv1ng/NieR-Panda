"""Re-run the first witness smoke probe and its corrected equivalent on the same project."""
import argparse
from pathlib import Path
import subprocess
from uuid import uuid4

OLD_CLIP = """static func _clip_edge(a: Vector3, b: Vector3, planes: Array[Plane]) -> Variant:
	var enter := 0.0
	var leave := 1.0
	for plane in planes:
		var da := plane.distance_to(a)
		var db := plane.distance_to(b)
		# Include the bounded rotating-query and single precision contact skin.
		if minf(da,db) > SKIN*6:
			return null
		if da*db < 0:
			var t := da/(da-db)
			if da > db:
				enter = maxf(enter,t)
			else:
				leave = minf(leave,t)
	if enter > leave + SKIN*6:
		return null
	var p := a.lerp(b,clampf(enter,0,1))
	for plane in planes:
		if plane.distance_to(p) > SKIN*6:
			return null
	return p

"""

PROBE = """extends SceneTree
const P=preload("__PARTS__")
const M=preload("res://assets/models/p2_c/block_shield.tscn")
func _initialize():
	var model=M.instantiate()
	var parts=P.read_parts(model,.58)
	for off in [-.34,-.53,-.625,-.105,.35]:
		print(off,": ",P.contacts(parts,Transform3D.IDENTITY,Transform3D.IDENTITY,Vector2(-2,off),Vector2(4,0),Vector2.RIGHT))
	for x in [.52,.5202,.519]:
		print(x,": ",P.contacts(parts,Transform3D.IDENTITY,Transform3D.IDENTITY,Vector2(x,-2),Vector2(0,4),Vector2.DOWN))
	model.free()
	quit()
"""


def main():
    cli = argparse.ArgumentParser()
    cli.add_argument("--godot", required=True)
    cli.add_argument("--out", required=True, type=Path)
    args = cli.parse_args()
    root = Path(__file__).resolve().parents[5]
    args.out.mkdir(parents=True, exist_ok=True)
    version = (root / "scripts/combat/parts.gd").read_text(encoding="utf-8-sig")
    before = (version[:version.index("static func _clip_edge")] + OLD_CLIP
              + version[version.index("# An intersection vertex"):])
    directory = root / ".godot" / ("witness-" + uuid4().hex)
    directory.mkdir()
    try:

        legacy = directory / "before.gd"
        legacy.write_text(before, encoding="utf-8")
        for stage, parts in [("before", legacy.as_posix()), ("after", "res://scripts/combat/parts.gd")]:
            script = directory / "probe.gd"
            script.write_text(PROBE.replace("__PARTS__", parts), encoding="utf-8")
            run = subprocess.run([args.godot, "--headless", "--path", root,
                                  "--log-file", directory / "engine.log", "--script", script],
                                 stdout=subprocess.PIPE, stderr=subprocess.STDOUT, encoding="utf-8")
            output = run.stdout.replace(str(directory), "<temp>").replace(directory.as_posix(), "<temp>")
            # Godot formats the first Windows drive separator natively in some backtraces.
            output = output.replace(directory.as_posix().replace(":/", ":\\", 1), "<temp>")
            (args.out / f"{stage}.log").write_text(output, encoding="utf-8")
            assert run.returncode == 0 and "-0.34: [" in output
            assert ("N04-S contact witness outside both convex bodies" in output) == (stage == "before")
            assert ("nan" in output) == (stage == "before")

    finally:
        for name in ["before.gd", "probe.gd", "engine.log"]:
            (directory / name).unlink(missing_ok=True)
        directory.rmdir()


if __name__ == "__main__":
    main()
