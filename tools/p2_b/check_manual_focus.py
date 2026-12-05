"""摘录独立 Godot 房间的 P2B_INPUT 日志，核对人工 Alt+Tab 补测的各次切换。"""

import argparse
import hashlib
import json
import math
from pathlib import Path


EVENTS = {"ready", "resize", "sample", "click", "focus_out", "focus_in"}
FLAGS = ("focus", "valid", "gates_open", "diagnostics", "alt_down", "tab_down", "left_down")
COUNTERS = ("engine_ms", "accepted_clicks", "hud_sample")
PAIRS = ("window_size", "window_xy", "content_xy", "xz", "last_valid_xz")
DISPLAY = ("gates_open", "diagnostics", "hud_sample")
# 2026-12-05 人工专项所用的首轮 60° 镜位，仅作历史日志的缺省值。
HISTORICAL_CAMERA = {"position": [0.0, 31.176915, 19.9], "pitch_deg": -60.0, "fov_vertical_deg": 32.0}


def read_events(raw):
    events = []
    for line_number, line in enumerate(raw.decode("utf-8-sig").splitlines(), 1):
        if not line.startswith("P2B_INPUT "):
            continue
        try:
            row = json.loads(line.removeprefix("P2B_INPUT "))
            if row["event"] not in EVENTS:
                raise ValueError
            event = {"event": row["event"]}
            for key in FLAGS:
                if type(row[key]) is not bool:
                    raise ValueError
                event[key] = row[key]
            for key in COUNTERS:
                if type(row[key]) is not int or row[key] < 0:
                    raise ValueError
                event[key] = row[key]
            for key in (*PAIRS, "content_rect"):
                value = row[key]
                if value is None and key in ("content_xy", "xz", "last_valid_xz"):
                    event[key] = None
                    continue
                if not isinstance(value, list) or len(value) != (4 if key == "content_rect" else 2):
                    raise ValueError
                if not all(type(n) in (float, int) and math.isfinite(n) for n in value):
                    raise ValueError
                event[key] = value
        except (KeyError, TypeError, ValueError) as exc:
            raise ValueError(f"第 {line_number} 行的诊断字段无效") from exc
        events.append(event)
    if not events or events[0]["event"] != "ready" or sum(e["event"] == "ready" for e in events) != 1:
        raise ValueError("需要同一个独立房间从 ready 开始的日志")
    if any(b["engine_ms"] < a["engine_ms"] for a, b in zip(events, events[1:])):
        raise ValueError("引擎时钟发生逆序")
    return events


def read_camera(report):
    camera = json.loads(report.read_text(encoding="utf-8-sig"))["camera"]
    position = camera["position"]
    if len(position) != 3 or not all(type(n) in (float, int) and math.isfinite(n) for n in position):
        raise ValueError("相机坐标无效")
    if "fov_vertical_deg" in camera:
        fov = camera["fov_vertical_deg"]
        pitch = camera["pitch_deg"]  # Godot 绕 X 旋转，下俯为负角。
    elif camera.get("fov") == 32 and math.dist(position, HISTORICAL_CAMERA["position"]) < 0.001:
        fov, pitch = 32.0, -60.0  # 首版报告只有 fov 与 position，未输出 pitch_deg。
    else:
        raise ValueError("需要实际垂直 FOV 与俯角，或首轮 60° 的房间检查报告")
    if not (0 < fov < 180 and -90 <= pitch < 0):
        raise ValueError("相机俯角或垂直 FOV 超出有效范围")
    return {"position": position, "pitch_deg": pitch, "fov_vertical_deg": fov}


def aim_matches(event, camera):
    """按日志对应镜位独立投回设计画布，容差为半个内容像素。"""
    if not event["focus"] or not event["valid"] or event["xz"] is None or event["content_xy"] is None:
        return False
    if event["last_valid_xz"] != event["xz"]:
        return False
    x, y = event["window_xy"]
    left, top, width, height = event["content_rect"]
    if not (left <= x < left + width and top <= y < top + height):
        return False
    mapped = ((x - left) * 1920 / width, (y - top) * 1080 / height)
    world_x, world_z = event["xz"]
    camera_x, camera_y, camera_z = camera["position"]
    dx, dy, dz = world_x - camera_x, -camera_y, world_z - camera_z
    angle = math.radians(-camera["pitch_deg"])
    depth = -dy * math.sin(angle) - dz * math.cos(angle)
    if depth <= 0:
        return False
    scale = 540 / (math.tan(math.radians(camera["fov_vertical_deg"] / 2)) * depth)
    projected = (960 + dx * scale, 540 - (dy * math.cos(angle) - dz * math.sin(angle)) * scale)
    return max(math.dist(mapped, event["content_xy"]), math.dist(projected, event["content_xy"])) < 0.5


def inspect_interval(events, start, end, camera):
    lost = events[start]
    interval = events[start + 1:end]  # 到下一个 focus_out 为止，不跨轮配对。
    pre = next((e for e in reversed(events[:start]) if e["event"] in ("sample", "focus_in", "focus_out")), None)
    pre = pre if pre and pre["event"] == "sample" else None
    result = {"out_index": start, "pre_sample_ms": pre["engine_ms"] if pre else None}
    entered = [i for i, event in enumerate(interval) if event["event"] == "focus_in"]
    background = [lost, *interval[:entered[0] if entered else len(interval)]]
    checks = {
        "unfocused": all(not e["focus"] and not e["valid"] and e["xz"] is None for e in background),
        "retained_unfocused_aim": all(e["last_valid_xz"] == lost["last_valid_xz"] for e in background),
        "no_unfocused_count_change": all(e["accepted_clicks"] == lost["accepted_clicks"] for e in background),
    }
    result["checks"] = checks
    if len(entered) != 1:
        result["status"] = "unpaired_focus_out"
        return result
    i = entered[0]
    regained = interval[i]
    result["in_index"] = start + 1 + i
    checks["no_count_change_on_return"] = regained["accepted_clicks"] == lost["accepted_clicks"]
    checks["display_preserved_on_return"] = all(e[k] == lost[k] for e in [*background, regained] for k in DISPLAY)
    first = next((j for j in range(i + 1, len(interval)) if interval[j]["event"] == "click"), None)
    if first is None:
        result["status"] = "no_restored_click"
        return result
    click = interval[first]
    result["click_index"] = start + 1 + first
    post = next((j for j in range(first + 1, len(interval)) if interval[j]["event"] == "sample"), None)
    result["post_sample_ms"] = interval[post]["engine_ms"] if post is not None else None
    checks.update({
        "chronology": lost["engine_ms"] < regained["engine_ms"] < click["engine_ms"],
        "restored_focus": regained["focus"] and click["focus"],
        "count_stable_before_click": all(e["accepted_clicks"] == lost["accepted_clicks"] for e in interval[:first]),
        "one_click_increment": click["accepted_clicks"] == lost["accepted_clicks"] + 1,
        "state_stable": all(all(e[k] == lost[k] for k in DISPLAY) for e in interval[:first + 1]),
        "click_aim": aim_matches(click, camera),
        "modifiers_released_at_click": not click["alt_down"] and not click["tab_down"],
    })
    result["status"] = "verified_first_click" if all(checks.values()) else "needs_review"
    result["pointer_changed_since_focus_in"] = regained["window_xy"] != click["window_xy"]
    if pre:
        result["pre_sample_aim"] = aim_matches(pre, camera)
        result["pointer_changed_since_pre_sample"] = pre["window_xy"] != click["window_xy"]
    if post is not None:
        after = interval[post]
        result["extra_clicks_before_sample"] = sum(e["event"] == "click" for e in interval[first + 1:post])
        result["verified_single_click_and_release"] = (
            result["status"] == "verified_first_click"
            and result["extra_clicks_before_sample"] == 0
            and after["accepted_clicks"] == click["accepted_clicks"]
            and not (after["alt_down"] or after["tab_down"] or after["left_down"])
            and aim_matches(after, camera)
        )
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("log", type=Path)
    parser.add_argument("--out", required=True, type=Path, help="新的脱敏 JSON 文件")
    parser.add_argument("--camera-report", type=Path, help="对应镜位的 room-check.json；缺省复验首轮 60° 人工日志")
    args = parser.parse_args()
    camera = read_camera(args.camera_report) if args.camera_report else HISTORICAL_CAMERA
    raw = args.log.read_bytes()
    events = read_events(raw)
    losses = [i for i, event in enumerate(events) if event["event"] == "focus_out"]
    rounds = [inspect_interval(events, start, end, camera) for start, end in zip(losses, losses[1:] + [len(events)])]
    verified = sum(r["status"] == "verified_first_click" for r in rounds)
    report = {
        "source_snapshot_sha256": hashlib.sha256(raw).hexdigest(),
        "scope": "引擎记录的切换区间。人工操作来源、计划轮数及退出时的尾段由操作者确认。",
        "verified_first_clicks": verified,
        "single_clicks_with_release_sample": sum(r.get("verified_single_click_and_release", False) for r in rounds),
        "intervals": rounds, "events": events,
    }
    if args.camera_report:
        report["camera"] = camera
    with args.out.open("x", encoding="utf-8") as output:
        json.dump(report, output, indent=2, ensure_ascii=False, allow_nan=False)
        output.write("\n")
    print(f"配对并通过的首击 {verified} 次，观察到切出 {len(rounds)} 次。请逐段核对。")


if __name__ == "__main__":
    main()
