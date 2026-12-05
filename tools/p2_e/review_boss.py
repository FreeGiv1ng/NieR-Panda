"""Assemble native Godot crops and verify both real-time movies by decoding them."""
import argparse
import json
import math
import re
import shutil
import subprocess
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFont


def read_json(path):
    return json.loads(path.read_text(encoding="utf-8"))


def difference(a, b, limit=24):
    delta = ImageChops.difference(a, b)
    maximum = ImageChops.lighter(ImageChops.lighter(*delta.split()[:2]), delta.split()[2])
    return sum(maximum.histogram()[limit:])


def encode(ffmpeg, source, output, count, size):
    filenames = [f"{n:03}.png" for n in range(count)]
    if sorted(p.name for p in source.glob("*.png")) != filenames:
        raise ValueError(f"Incomplete source sequence: {source}")
    for filename in filenames:
        with Image.open(source / filename) as frame:
            if frame.size != size:
                raise ValueError(f"Unexpected native frame size: {filename}")
    subprocess.run([ffmpeg, "-v", "error", "-nostdin", "-y", "-framerate", "60",
                    "-i", str(source / "%03d.png"), "-c:v", "libx264", "-preset", "fast",
                    "-crf", "14", "-threads", "4", "-pix_fmt", "yuv420p", "-map_metadata", "-1",
                    "-movflags", "+faststart", str(output)], check=True)
    check = subprocess.run([ffmpeg, "-v", "error", "-progress", "pipe:1", "-i", str(output),
                            "-map", "0:v:0", "-vsync", "0", "-f", "null", "-"],
                           check=True, capture_output=True, text=True)
    decoded = re.findall(r"^frame=(\d+)$", check.stdout, flags=re.MULTILINE)
    if check.stderr or not decoded or int(decoded[-1]) != count:
        raise ValueError(f"Decode failed: {output.name}")
    return {"frames_decoded": count, "fps": 60, "seconds": count / 60, "width_height": list(size)}


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("captures", type=Path)
    ap.add_argument("output", type=Path)
    ap.add_argument("--font", required=True, help="CJK TrueType/OpenType font for the sheet margins")
    ap.add_argument("--ffmpeg", default="ffmpeg")
    ap.add_argument("--first-look-control", type=Path, help="Additional XL controls rendered in the first-look project")
    ap.add_argument("--first-look-record", type=Path, help="Preserved first-look raster.json (for paired projectile sweeps)")
    args = ap.parse_args()
    root, out = args.captures, args.output
    out.mkdir(parents=True, exist_ok=True)
    raster = read_json(root / "raster.json")
    font = ImageFont.truetype(args.font, 18)
    small = ImageFont.truetype(args.font, 15)
    ink, muted, bg = "#e8eced", "#acb7b9", "#202629"

    def shot(label):
        with Image.open(root / (label + ".png")) as img:
            return img.convert("RGB")

    def control_frame(label):
        with Image.open(args.first_look_control / (label + ".png")) as img:
            return img.convert("RGB")

    def sheet(name, cells, columns, size, caption=""):
        w, h = size
        gutter, header = 12, 36
        rows = math.ceil(len(cells) / columns)
        canvas = Image.new("RGB", (columns * (w + gutter) + gutter,
                                   rows * (h + header + gutter) + gutter + (32 if caption else 0)), bg)
        draw = ImageDraw.Draw(canvas)
        for i, (title, img) in enumerate(cells):
            x, y = gutter + i % columns * (w + gutter), gutter + i // columns * (h + header + gutter)
            if draw.textlength(title, font=font) > w:
                raise ValueError(f"Title does not fit {name}: {title}")
            draw.text((x, y), title, font=font, fill=ink)
            img.thumbnail((w, h), Image.Resampling.LANCZOS)
            canvas.paste(img, (x + (w - img.width) // 2, y + header + (h - img.height) // 2))
        if caption:
            if draw.textlength(caption, font=small) > canvas.width - 2 * gutter:
                raise ValueError(f"Caption does not fit {name}: {caption}")
            draw.text((gutter, canvas.height - 29), caption, font=small, fill=muted)
        canvas.save(out / (name + ".png"), optimize=True)

    shutil.copyfile(root / "xl.png", out / "xl.png")
    close = []
    for i, label in enumerate(["正视", "侧视", "斜俯"], start=1):
        x, y, w, h = raster["inspection_view_xywh_px"][i - 1]
        cx, cy = round(x + w / 2), round(y + h / 2)
        # Equal-sized source rectangles preserve relative scale between the camera poses.
        half = 420
        close.append((label, shot(f"model-{i}").crop((cx-half, cy-half, cx+half, cy+half))))
    sheet("views", close, 3, (392, 392), "Godot 资产检查机位。正式 XL 全场及同深度尺度另见 xl.png、scale.png。")

    compare_box = (722, 250, 1236, 476)
    r1 = "r1" in raster
    scale_cells = [("R1 · 3 格" if r1 else "同一 XL 截帧 · 1 图像像素 = 1 渲染像素", shot("scale").crop(compare_box))]
    if r1:
        if args.first_look_control is None or args.first_look_record is None:
            ap.error("R1 needs both --first-look-control and --first-look-record")
        control = read_json(args.first_look_control / "control.json")
        first_raster = read_json(args.first_look_record)
        scale_cells.insert(0, ("首轮 · 4 格", control_frame("scale-100").crop(compare_box)))
    sheet("scale", scale_cells,
          1, (514, 226), "从左至右：普通黑球、CLEANER、PANDA CORE、白弹、Y、N。")
    state_box = (641, 271, 1055, 512)
    names = ["I　核心激活", "II　等待必要核心", "II　保护来源有效", "II　解除保护",
             "III　CRITICAL ERROR", "II　传输与邻近实体"]
    imgs = [shot(f"state-{i}") for i in range(5)] + [shot("traffic-2")]
    sheet("states", [(lbl, im.crop(state_box)) for lbl, im in zip(names, imgs)], 2, (414, 241),
          "同一 XL 镜头的原像素裁片。第三阶段请观察球冠和两肩的裂纹。")

    tangent = next(abs(v["cleaner_xyz"][2] + 2.0) for v in raster["cleaner_positions"] if v["sample"] == 5)
    positions = ["前方 3.30 格", "左侧 3.30 格", "右侧 3.30 格",
                 "后方 3.30 格", f"后方相切 {tangent:.2f} 格", "故意相交 1.05 格"]
    cell_box = (814, 262, 1106, 520)
    cells = [(lbl, shot(f"position-{i}").crop(cell_box)) for i, lbl in enumerate(positions, 1)]
    sheet("positions", cells, 3, (292, 258), "距离取实体根点。各图保留相同像素位置、实际墙体、装饰与深度遮挡。")
    cells = []
    if r1:
        box = (857, 250, 1075, 468)
        for idx, location in [(0,"后方 1.99"), (1,"后方 2.49"), (2,"后方 2.80"), (3,"后方 3.30"), (4,"侧后 (1.70,−2.80)")]:
            for kind, image, record in [("首轮", control_frame, control), ("R1", shot, raster)]:
                row = record["same_world_positions"][idx]
                cells.append((f"{kind} · {location} · {row['boss_clear_px']}/{row['projected_px']}",
                              image(f"fixed-{idx}").crop(box)))
        sheet("rear", cells, 2, (305, 218), "两列同一世界坐标。数量为 CLEANER 可见／投影像素；R1 相切距为 1.99 格。")
        crop = (845, 259, 1073, 469)
        cells = [(title, img.crop(crop)) for title, img in [
            ("首轮 · 4.00 格", control_frame("material-100-0")),
            ("首轮诊断 · 3.60 格", control_frame("material-90-0")), ("R1 · 3.00 格", shot("state-0"))]]
        sheet("size-control", cells, 3, (228, 210), "同一地面根点、同一 XL 机位，所有裁片均为原像素。")
        cells = []
        for index, label in [(0,"I · 正常"), (4,"III · 失稳")]:
            cells.extend([(f"{title}  /  {label}", img.crop(crop)) for title, img in [
                ("首轮 4 格", control_frame(f"material-100-{index}")),
                ("旧材质 3 格", control_frame(f"material-75-{index}")),
                ("R1 3 格", shot(f"state-{index}"))]])
        sheet("critical", cells, 3, (243, 210), "中列在首轮工程等比缩小 Model，用于单独核对新旧裂纹。R1 的两处局部错位为静态。")
        shutil.copyfile(root / "state-4.png", out / "critical-xl.png")
    else:
        for depth in [249, 330, 370, 440]:
            for suffix, label in [("", "实景"), ("-control", "仅隐藏 Boss 的配对取证")]:
                cells.append((f"后方 {depth/100:.2f} 格 · {label}", shot(f"rear-{depth:03}{suffix}").crop(
                    (862, 225, 1058, 467))))
        sheet("rear", cells, 2, (300, 242), "玩家坐标、镜头均固定。右列用于定位被遮住的机体。")
        cells = []
        for depth in (249, 330):
            for percent in (100, 90):
                label = "4.0 格 · 当前试制" if percent == 100 else "3.6 格 · 临时对照"
                cells.append((f"{label} / 后方 {depth/100:.2f}", shot(f"size-{percent}-{depth}").crop(
                    (862, 225, 1058, 467))))
        sheet("size-control", cells, 2, (268, 242), "两列共用 2 格阻挡参考圆。右列仅缩放本次取证中的视觉模型。")
    cells = []
    for tick, label in [(15,"0.25 s　香尖蓄力"), (60,"1.00 s　锁线后玩家已移位"),
                        (103,"1.72 s　两轮已发射"), (132,"2.20 s　三轮弹丸在飞")]:
        cells.append((label, shot(f"b05-{tick:03}").crop((853, 273, 1124, 934))))
    sheet("scan", cells, 4, (271, 661), "主视口原像素。橙路为单虚线，中央紫路为双虚线；0.30 s 锁定，1.82 s 撤线。")
    sheet("angles", [(lbl, shot(f"lock-{i}").crop((406, 36, 1514, 972)))
                     for i, lbl in [(1, "右前边角"), (2, "后场斜向")]], 2, (504, 426),
          "同一 XL 机位；两图等比缩小。目标离开锁定点后，三条路径维持原方向。")
    # At each selected instant, use the same image and actual depth test; keep original pixels.
    cells = []
    for tick, label in [(27,"0.45 s"), (42,"0.70 s · 白弹"), (60,"1.00 s · Y"), (90,"1.50 s · N")]:
        cells.append((label, shot(f"probe/{tick:03}").crop((807, 254, 1127, 466))))
    sheet("passes", cells, 2, (320, 212), "白、Y、N 分别沿三条背侧平行线经过。被球核遮挡的时刻与轨迹详见 raster.json。")
    report = {"source": "Godot SubViewport readback, 1920x1080; calibrated native crops.",
              "colour_difference_metric": "count of pixels with max absolute RGB8 change >= 24 in paired frames",
              "transfer_pixels_t045": difference(shot("state-2"), shot("state-2-no-transfer")),
              "critical_pixels_vs_active": difference(shot("state-4"), shot("state-0")),
              "b05": encode(args.ffmpeg, root / "frames", out / "b05.mp4", raster["movie_frames"], (1920, 1080)),
              "transfer": encode(args.ffmpeg, root / "transfer", out / "transfer.mp4", 96, (440, 224))}
    if r1:
        for key in ("camera_xyz", "pitch_yaw_roll_deg", "vertical_fov_deg", "viewport_wh"):
            if raster["r1"][key] != control["first_look"][key]:
                raise ValueError(f"Capture pose changed: {key}")
        equal_lineup = {k: raster["lineup_xywh_px"][k] == first_raster["lineup_xywh_px"][k]
                        for k in ("CLEANER", "Enemy", "Player", "Y", "N")}
        if not all(equal_lineup.values()) or raster["b05_visible_shot_counts"].count(9) == 0:
            raise ValueError("Check the lineup or the ninth B05 projectile")
        first_paired = difference(control_frame("material-100-4"), control_frame("material-100-0"))
        old_at_three = difference(control_frame("material-75-4"), control_frame("material-75-0"))
        scaled_delta = ImageChops.difference(control_frame("material-75-0"), shot("state-0"))
        enhanced = report["critical_pixels_vs_active"]
        if enhanced <= old_at_three:
            raise ValueError("Designated same-scale III vs I signal did not increase")
        report["r1_comparison"] = {
            "first_look_control": control,
            "new_core_xywh_px": raster["components"]["Core"]["xywh_px"],
            "new_envelope_xywh_px": raster["envelope_xywh_px"],
            "five_other_lineup_xywh_unchanged": equal_lineup,
            "active_3grid_first_and_r1_pixel_identical": scaled_delta.getbbox() is None,
            "critical_pixels_first_4grid": first_paired, "critical_pixels_first_3grid": old_at_three,
            "critical_pixels_r1_3grid": enhanced,
        }
        # Same draw poses and actual triangle rays; ignore beats after a body exits the room.
        passes = []
        for i, name in enumerate(("white", "Y", "N")):
            summary = {"body": name}
            for version, records in [("first_4grid", first_raster), ("r1_3grid", raster)]:
                submitted = [(r["tick"], r["bodies"][i]) for r in records["probe"]
                             if r["bodies"][i].get("submitted", True)]
                summary[version] = {
                    "submitted_samples": len(submitted),
                    "fully_hidden_ticks": [tick for tick, body in submitted if body["boss_clear_px"] == 0],
                    "partial_ticks": [tick for tick, body in submitted if 0 < body["boss_clear_px"] < body["projected_px"]],
                    "min_visible_ratio": min(round(body["boss_clear_px"] / body["projected_px"], 6) for _, body in submitted)}
            passes.append(summary)
        report["r1_comparison"]["projectile_passes_at_60hz_every_third_frame"] = passes
    if min(report["transfer_pixels_t045"], report["critical_pixels_vs_active"]) <= 0:
        raise ValueError("Expected paired frames to differ")
    shutil.copyfile(root / "raster.json", out / "raster.json")
    (out / "media.json").write_text(json.dumps(report, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
