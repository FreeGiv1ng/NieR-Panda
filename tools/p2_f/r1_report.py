"""Recompute R1 trial and pooled statistics directly from the selected engine samples."""
import argparse
import csv
import hashlib
import json
from itertools import product
from pathlib import Path


EVIDENCE = Path(__file__).resolve().parents[2] / "docs/evidence/p2-f/r1"
CONFIGS = ((0, 0), (60, 0), (60, 1))
LIMITS = (16670, 25000, 33330)
PHASES = ("process_to_pre_draw", "pre_to_post_draw", "post_draw_to_next_process")


def require(condition, message):
    if not condition:
        raise ValueError(message)


def sha256(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def distribution(values):
    ordered = sorted(values)
    n = len(ordered)
    if not n:
        return {"n": 0}
    return {
        "n": n,
        "min": ordered[0],
        **{f"p{p}": ordered[(n * p + 99) // 100 - 1] for p in (50, 95, 99)},
        "max": ordered[-1],
    }


def add_frame(data, interval, phases):
    data["intervals"].append(interval)
    if phases is not None:
        data["matched_intervals"].append(interval)
        for key, duration in zip(PHASES, phases, strict=True):
            data[key].append(duration)


def empty_data():
    return {key: [] for key in ("intervals", "matched_intervals", *PHASES)}


def next_interval_samples(intervals):
    after = {"after_over_16670": [], "after_at_most_16670": []}
    for previous, current in zip(intervals, intervals[1:]):
        after["after_over_16670" if previous > 16670 else "after_at_most_16670"].append(current)
    return after


def pacing_counts(after):
    return {label: {"next_interval_us": distribution(values),
                    "next_shorter_than_one_sixtieth_s": sum(v * 60 < 1_000_000 for v in values)}
            for label, values in after.items()}


def conditional_means(data):
    matched = data["matched_intervals"]
    fields = ("matched_intervals", *PHASES)
    totals = {label: {key: 0 for key in fields} for label in ("over", "at_most")}
    counts = dict.fromkeys(totals, 0)
    for index, interval in enumerate(matched):
        label = "over" if interval > 16670 else "at_most"
        counts[label] += 1
        for key in fields:
            totals[label][key] += data[key][index]
    means = {label: {key: total / counts[label] if counts[label] else None
                     for key, total in values.items()} for label, values in totals.items()}
    for label, values in totals.items():
        require(values["matched_intervals"] == sum(values[k] for k in PHASES),
                f"conditional phase sums disagree in group {label}")
    return {"counts": counts, "sum_us": totals, "mean_us": means,
            "delta_us_over_minus_at_most": {
                key: means["over"][key] - means["at_most"][key] if all(counts.values()) else None
                for key in fields}}


def frame_results(data):
    intervals = data["intervals"]
    wall_us = sum(intervals)
    d = distribution(intervals)
    result = {
        "interval_us": d,
        "wall_us": wall_us,
        "average_fps": d["n"] * 1_000_000 / wall_us,
        "strictly_over_us_counts": {str(limit): sum(i > limit for i in intervals) for limit in LIMITS},
        "p95_le_16670_and_p99_le_25000": d["p95"] <= 16670 and d["p99"] <= 25000,
        "matched_hook_pairs": len(data["matched_intervals"]),
        "unmatched_hook_intervals": len(intervals) - len(data["matched_intervals"]),
        "phase_us": {key: distribution(data[key]) for key in PHASES},
    }
    # Disjoint populations so an association with longer intervals can be checked.
    matched = data["matched_intervals"]
    for over, name in [(False, "at_most_16670"), (True, "over_16670")]:
        result[f"phase_us_{name}"] = {
            key: distribution(t for i, t in zip(matched, data[key], strict=True) if (i > 16670) == over)
            for key in PHASES
        }
    return result


def read_trial(path):
    meta_path = path.with_suffix(".json")
    info = json.loads(meta_path.read_text(encoding="utf-8"))
    require(info["status"] == "complete", f"{path}: incomplete trial")
    key = (info["level"], info["cap"], info["vsync"], info["repeat"])
    data = empty_data()
    previous = info["start_us"]
    with path.open(encoding="utf-8", newline="") as stream:
        for index, row in enumerate(csv.DictReader(stream), 1):
            frame = int(row["frame"])
            stamp = int(row["timestamp_us"])
            interval = int(row["interval_us"])
            require(frame == index and interval > 0 and interval == stamp - previous,
                    f"{path}:{index + 1}: timestamp or index discontinuity")
            pre, post = int(row["pre_draw_us"]), int(row["post_draw_us"])
            phases = None
            if (int(row["pre_draw_count"]) == int(row["post_draw_count"]) == 1
                    and previous <= pre <= post <= stamp):
                phases = (pre - previous, post - pre, stamp - post)
            add_frame(data, interval, phases)
            previous = stamp
    count = len(data["intervals"])
    require(info["frames"] == info["guard_frames"] == count and previous == info["end_us"],
            f"{path}: terminal frame or runtime guard mismatch")
    require(previous - info["start_us"] >= 60_000_000, f"{path}: run shorter than 60 seconds")
    require(info["id"] == path.stem and info["seconds_requested"] >= 60
            and info["warmup_actual_us"] >= 5_000_000, f"{path}: unexpected trial request or warmup")
    config = info["config"]
    require(config["client"] == config["stage"] == [1920, 1080] and config["msaa_enum"] == 2
            and config["renderer"] == "forward_plus" and config["driver"] == "vulkan"
            and "5060" in config["adapter"] and config["vsync_enum"] == info["vsync"]
            and config["max_fps"] == info["cap"],
            f"{path}: unexpected runtime configuration")
    points = info["metrics"]
    times = [m["at_us"] for m in points]
    require(times and all(b > a for a, b in zip(times, times[1:]))
            and times[0] >= info["start_us"], f"{path}: invalid monitor chronology")
    monitors = {k: [m[k] for m in points] for k in (
        "stage_render_cpu_ms", "stage_render_gpu_ms", "process_previous_ms", "nodes", "draw_calls")}
    monitors["visible_shots"] = [sum(m["visible_shots"].values()) for m in points]
    return key, data, monitors


def dir_label(level, cap, sync):
    return ("XL 基本环境" if level == 0 else "25～40 枚参考档",
            ("不限帧" if cap == 0 else "限 60") + ("、VSync 开" if sync else "、VSync 关"))


def table_row(label, stats):
    d = stats["interval_us"]
    over = stats["strictly_over_us_counts"]
    count_text = " / ".join(f"{over[str(t)]:,}" for t in LIMITS)
    outcome = "达到" if stats["p95_le_16670_and_p99_le_25000"] else "未达到"
    return (f"| {label} | {d['n']:,} | {stats['wall_us'] / 1_000_000:.6f} | "
            f"{stats['average_fps']:.6f} | {d['p50']} / {d['p95']} / {d['p99']} | "
            f"{d['max']} | {count_text} | {outcome} |")


def tables(trials, groups):
    header = [
        "| 负载 · 配置 | 帧间隔数 | 墙钟秒 | 平均 FPS | P50 / P95 / P99（µs） | 最大（µs） | 超过 16670 / 25000 / 33330 µs 帧数 | P95/P99 双门槛 |",
        "| --- | ---: | ---: | ---: | ---: | ---: | ---: | --- |",
    ]
    lines = [
        "# R1 帧间隔复算表", "",
        "每行直接使用对应 CSV 的整数微秒。最近秩取排序后的第 ⌈N × p / 100⌉ 项。"
        "按 P95 ≤ 16670 µs 且 P99 ≤ 25000 µs 判定双门槛。"
        "平均 FPS 为帧间隔数 × 1000000 ÷ 帧间隔总微秒。", "",
        "## 同档三轮合并", "", *header,
    ]
    for entry in groups:
        lines.append(table_row(" · ".join(dir_label(*entry["key"])), entry))
    lines.extend(["", "## 各轮原始结果", "", *header])
    for entry in trials:
        level, cap, sync, rep = entry["key"]
        label = " · ".join(dir_label(level, cap, sync)) + f" · 第 {rep} 轮"
        lines.append(table_row(f"[{label}](raw/{entry['source_csv']})", entry))
    lines.extend(["", "## 同帧绘制信号分段", "",
                  "只统计一对有序且落在同一帧间隔内的 pre_draw、post_draw 信号。"
                  "三段使用同一墙钟，包含引擎执行、排队和等待可能占用的时间。"
                  "各段分位数分别计算。每帧先后顺序与段长可由原始 CSV 重建。", "",
                  "| 负载 · 配置 | 可拆分帧 / 全部帧 | process_frame 至 pre_draw（P50 / P95 µs） | pre_draw 至 post_draw（P50 / P95 µs） | post_draw 至下次 process_frame（P50 / P95 µs） |",
                  "| --- | ---: | ---: | ---: | ---: |"])
    for entry in groups:
        cells = []
        for k in PHASES:
            segment = entry["phase_us"][k]
            cells.append(f"{segment['p50']} / {segment['p95']}" if segment["n"] else "无")
        lines.append("| " + " | ".join([" · ".join(dir_label(*entry["key"])),
                     f"{entry['matched_hook_pairs']:,} / {entry['interval_us']['n']:,}", *cells]) + " |")
    lines.extend(["", "## 限 60 的长帧差异落在哪一段", "",
                  "用同一批有序配对帧，按完整间隔是否 >16670 µs 分组。"
                  "每列为超阈值组均值减去其余帧均值，单位 µs。"
                  "三段用同一分母，未舍入的三段差之和等于总差。"
                  "按结果分组只描述关联；各段的引擎工作与操作系统等待可同时存在。", "",
                  "| 负载 · 配置 | 超阈值 / 其余配对帧数 | 总间隔差 | process 至 pre_draw | pre_draw 至 post_draw | post_draw 至下次 process |",
                  "| --- | ---: | ---: | ---: | ---: | ---: |"])
    for entry in groups:
        if "conditional_means" in entry:
            comparison = entry["conditional_means"]
            counts = comparison["counts"]
            delta = comparison["delta_us_over_minus_at_most"]
            cells = [f"{delta[k]:+.3f}" if delta[k] is not None else "无"
                     for k in ("matched_intervals", *PHASES)]
            lines.append("| " + " | ".join([" · ".join(dir_label(*entry["key"])),
                         f"{counts['over']:,} / {counts['at_most']:,}", *cells]) + " |")
    lines.extend(["", "## 限 60 的相邻帧间隔", "",
                  "将每轮内相邻两个间隔配对，按前一个是否超过 16670 µs 分组。"
                  "下表列出后一间隔短于 1/60 秒的次数及其分母，用于检查长短间隔交替的现象。"
                  "计数直接比较间隔微秒 × 60 与 1000000。", "",
                  "| 负载 · 配置 | 前一间隔 >16670 µs | 前一间隔 ≤16670 µs |",
                  "| --- | ---: | ---: |"])
    for entry in groups:
        if "next_after_threshold" in entry:
            cells = []
            for category in ("after_over_16670", "after_at_most_16670"):
                group = entry["next_after_threshold"][category]
                hits, total = group["next_shorter_than_one_sixtieth_s"], group["next_interval_us"]["n"]
                cells.append(f"{hits:,} / {total:,}（{100 * hits / total:.2f}%）" if total else "无")
            lines.append("| " + " | ".join([" · ".join(dir_label(*entry["key"])), *cells]) + " |")
    return "\n".join(lines) + "\n"


def summarize(raw, out):
    expected = {(level, cap, sync, rep) for level, (cap, sync), rep in product((0, 3), CONFIGS, (1, 2, 3))}
    pooled = {}
    monitor_pool = {}
    pacing_pool = {}
    trials = {}
    for csv_path in sorted(raw.glob("*.csv")):
        key, data, monitors = read_trial(csv_path)
        require(key in expected and key not in trials, f"{csv_path}: duplicate or unexpected trial {key}")
        group = key[:3]
        if group not in pooled:
            pooled[group] = empty_data()
            monitor_pool[group] = {k: [] for k in monitors}
        for k, values in data.items():
            pooled[group][k].extend(values)
        for k, values in monitors.items():
            monitor_pool[group][k].extend(values)
        trials[key] = {
            "key": key, "source_csv": csv_path.name, "csv_sha256": sha256(csv_path),
            "metadata_sha256": sha256(csv_path.with_suffix(".json")),
            **frame_results(data), "monitor_samples": {k: distribution(v) for k, v in monitors.items()},
        }
        if key[1] == 60:
            # Build consecutive pairs inside each trial, including its last valid pair.
            after = next_interval_samples(data["intervals"])
            if group not in pacing_pool:
                pacing_pool[group] = {label: [] for label in after}
            for label, values in after.items():
                pacing_pool[group][label].extend(values)
            trials[key]["next_after_threshold"] = pacing_counts(after)
            trials[key]["conditional_means"] = conditional_means(data)
    require(trials.keys() == expected, f"missing trial keys: {sorted(expected-trials.keys())}")
    groups = []
    for group in sorted(pooled):
        entry = {"key": group, **frame_results(pooled[group]),
                 "monitor_samples": {k: distribution(v) for k, v in monitor_pool[group].items()}}
        if group in pacing_pool:
            entry["next_after_threshold"] = pacing_counts(pacing_pool[group])
            entry["conditional_means"] = conditional_means(pooled[group])
        groups.append(entry)
    ordered_trials = [trials[key] for key in sorted(trials)]
    record = {
        "key_order": ["level", "cap", "vsync", "repeat (trial only)"],
        "thresholds_us": {"p95_upper_inclusive": 16670, "p99_upper_inclusive": 25000},
        "trials": ordered_trials, "groups": groups,
    }
    out.mkdir(parents=True, exist_ok=True)
    (out / "summary.json").write_text(json.dumps(record, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    (out / "RESULTS.md").write_text(tables(ordered_trials, groups), encoding="utf-8")
    print(f"{len(trials)} trials, {sum(g['interval_us']['n'] for g in groups):,} intervals")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--raw", type=Path, default=EVIDENCE / "raw")
    parser.add_argument("--out", type=Path, default=EVIDENCE)
    args = parser.parse_args()
    summarize(args.raw, args.out)
