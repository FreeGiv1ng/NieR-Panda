"""Summarize R1 host telemetry inside the selected engine measurement windows."""
import argparse
from collections import Counter, defaultdict
import csv
from datetime import datetime, timedelta, timezone
from itertools import pairwise
import json
from pathlib import Path


EVIDENCE = Path(__file__).resolve().parents[2] / "docs/evidence/p2-f/r1"
D02_ZONE = timezone(timedelta(hours=8))
GODOT_NAME = "godot_v4.7.2-stable_win64"
GPU_FIELDS = {
    "temperature_c": "temperature.gpu", "clock_mhz": "clocks.current.graphics [MHz]",
    "utilization_pct": "utilization.gpu [%]", "memory_mib": "memory.used [MiB]", "power_w": "power.draw [W]",
}


def read_json(path):
    return json.loads(path.read_text(encoding="utf-8"))


def load_host_files(host):
    background = []
    for line in (host / "background.jsonl").read_text(encoding="utf-8-sig").splitlines():
        row = json.loads(line)
        row["epoch_s"] = datetime.fromisoformat(row["utc"]).timestamp()
        background.append(row)
    gpu = []
    with (host / "gpu.csv").open(encoding="utf-8-sig", newline="") as source:
        for row in csv.DictReader(source, skipinitialspace=True):
            stamp = datetime.strptime(row["timestamp"], "%Y/%m/%d %H:%M:%S.%f")
            item = {"epoch_s": stamp.replace(tzinfo=D02_ZONE).timestamp(), "pstate": row["pstate"]}
            for field, column in GPU_FIELDS.items():
                try:
                    item[field] = float(row[column].split()[0])
                except ValueError:  # Some adapters return [N/A] for a field.
                    item[field] = None
            gpu.append(item)
    return background, gpu


def extent(values):
    return [min(values), max(values)] if values else None


def thread_pairs(records):
    pairs = []
    reasons = Counter()
    for a, b in pairwise(records):
        if not a.get("window_tid") or a["window_tid"] != b.get("window_tid"):
            reasons["missing_or_changed_tid"] += 1
            continue
        counters = ("window_kernel_user_100ns", "process_kernel_user_100ns")
        if any(not item.get(key) for key in counters for item in (a, b)):
            reasons["missing_counter"] += 1
            continue
        ticks = [y - x for key in counters for x, y in zip(a[key], b[key], strict=True)]
        ns = b["qpc_ns"] - a["qpc_ns"]
        if ns <= 0 or min(ticks) < 0:
            reasons["nonmonotonic_counter"] += 1
            continue
        pairs.append((ns, *ticks))
    return pairs, dict(reasons)


def select_trial(folder, name, background, gpu):
    raw = read_json(folder / "raw" / (name + ".json"))
    host = read_json(folder / "host" / (name + ".json"))
    if raw["status"] != "complete" or host["exit"] != 0 or host["pid"] != raw["identity"]["pid"]:
        raise ValueError(f"{name}: sampler status or process identity mismatch")
    # Godot stamps UTC in ms here; leave a 1 ms margin and bound by the tick duration too.
    start = raw["start_epoch_s"] + 0.001
    end = min(raw["end_epoch_s"], raw["start_epoch_s"] + (raw["end_us"] - raw["start_us"]) / 1e6) - 0.001
    all_host = host["samples"]
    stamps = [datetime.fromisoformat(s["utc"]).timestamp() for s in all_host]
    if any(b <= a for a, b in pairwise(stamps)):
        raise ValueError(f"{name}: host UTC moved backwards or repeated")
    h = [s for s, t in zip(all_host, stamps, strict=True) if start <= t <= end]
    pairs, rejected = thread_pairs(h)
    b = [s for s in background if start <= s["epoch_s"] <= end]
    g = [s for s in gpu if start <= s["epoch_s"] <= end]
    return {
        "id": name, "key": [raw["level"], raw["cap"], raw["vsync"], raw["repeat"]],
        "pid": host["pid"], "window_tids": sorted({v["window_tid"] for v in h if v.get("window_tid")}),
        "eligible_utc_epoch_s": [start, end], "host_samples_in_window": len(h),
        "rejected_in_window_pairs": rejected,
    }, {
        "pairs": pairs, "background": b, "gpu": g, "background_deltas": b[1:],
        "background_spacing_s": [y["epoch_s"] - x["epoch_s"] for x, y in pairwise(b)],
        "gpu_spacing_s": [y["epoch_s"] - x["epoch_s"] for x, y in pairwise(g)],
    }


def describe(data):
    pairs = data["pairs"]
    ns, wk, wu, pk, pu = (sum(p[i] for p in pairs) for i in range(5))
    background = data["background"]
    bg_deltas = data["background_deltas"]
    ranked = Counter()
    for row in bg_deltas:
        for process in row["top_cpu_seconds"]:
            if process["name"].casefold() != GODOT_NAME:
                ranked[process["name"]] += process["cpu_s"]
    gpu = data["gpu"]
    return {
        "cpu": {
            "accepted_pairs": len(pairs), "covered_qpc_ns": ns,
            "period_s_range": extent([p[0] / 1e9 for p in pairs]),
            "window_kernel_100ns": wk, "window_user_100ns": wu,
            "process_kernel_100ns": pk, "process_user_100ns": pu,
            "window_thread_cpu_pct": (wk + wu) * 10000 / ns if ns else None,
            "process_core_equivalents": (pk + pu) * 100 / ns if ns else None,
        },
        "gpu": {"points": len(gpu), "period_s_range": extent(data["gpu_spacing_s"]),
                "pstates": sorted({g["pstate"] for g in gpu}),
                **{key: extent([g[key] for g in gpu if g[key] is not None]) for key in GPU_FIELDS}},
        "background": {
            "points": len(background), "cpu_delta_periods": len(bg_deltas),
            "period_s_range": extent(data["background_spacing_s"]),
            "readable_counts": extent([b["readable_cpu_count"] for b in background]),
            "process_counts": extent([b["process_count"] for b in background]),
            "helldivers2_present_points": sum(b["helldivers2_present"] for b in background),
            "top10_background_cpu_s": dict(ranked.most_common(10)),
        },
    }


def span(values, digits=0):
    if values is None:
        return "未获读数"
    return "～".join(f"{v:.{digits}f}" for v in values)


def number(value, digits):
    return "未获读数" if value is None else f"{value:.{digits}f}"


def markdown(result):
    cp = result["overall"]["cpu"]
    gpu = result["overall"]["gpu"]
    bg = result["overall"]["background"]
    lines = ["# R1 宿主工作时间与桌面背景", "",
             "Windows 以 Godot 主窗口句柄查询窗口所属 TID，核对进程 PID 后读取线程及进程累计核态、用户态时间。Godot 的 main_tid 是引擎标识。"
             "每次用引擎 UTC 起止点定位宿主观测，结束点另以起点加墙钟采样时长取较早值，两端各内缩 1 ms。只有相邻两条宿主记录都在窗内、窗口 TID 相同、两组计数均有效时才取差。"
             "配置合并先分试次取差，再求和。线程占用以 CPU 秒除以 QPC 墙钟秒乘 100，全进程核当量以所有线程累计 CPU 秒除以同一墙钟秒。", "",
             f"共取得 {cp['accepted_pairs']} 个有效宿主间隔，覆盖 {cp['covered_qpc_ns']/1e9:.3f} 秒。"
             f"宿主间隔 {span(cp['period_s_range'], 3)} 秒，整卡采样间隔 {span(gpu['period_s_range'], 3)} 秒，"
             f"进程枚举间隔 {span(bg['period_s_range'], 3)} 秒。"
             "首尾未覆盖的时间保留在引擎帧时间统计中。线程计时粒度与采样周期仅支持时段平均分析，单帧睡眠、就绪队列等待、唤醒延迟及驱动阻塞各自的时长仍未测得。", "",
             "## 按配置汇总", "",
             "| 负载 | 限帧 / VSync | CPU 覆盖秒 | 窗口线程 CPU | 进程核当量 | 整卡利用率 % | 整卡图形时钟 MHz | 整卡功耗 W |",
             "| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |"]
    for row in result["groups"]:
        cpu, g = row["cpu"], row["gpu"]
        level, cap, sync = row["key"]
        load = "XL 基本环境" if level == 0 else "25～40 枚参考档"
        options = ("不限" if cap == 0 else "60") + (" / 开" if sync else " / 关")
        lines.append(f"| {load} | {options} | {cpu['covered_qpc_ns']/1e9:.3f} | "
                     f"{number(cpu['window_thread_cpu_pct'], 2)}% | {number(cpu['process_core_equivalents'], 3)} | "
                     f"{span(g['utilization_pct'])} | {span(g['clock_mhz'])} | {span(g['power_w'], 2)} |")
    lines += ["", "## 每次观测覆盖", "",
              "| 试次 | 有效间隔 | 覆盖秒 | 窗口线程 CPU | 进程核当量 | 整卡 / 进程快照数 |",
              "| --- | ---: | ---: | ---: | ---: | ---: |"]
    for row in result["trials"]:
        cpu = row["cpu"]
        lines.append(f"| {row['id']} | {cpu['accepted_pairs']} | {cpu['covered_qpc_ns']/1e9:.3f} | "
                     f"{number(cpu['window_thread_cpu_pct'], 2)}% | {number(cpu['process_core_equivalents'], 3)} | "
                     f"{row['gpu']['points']} / {row['background']['points']} |")
    top = "、".join(f"{name}（{seconds:.2f} 秒）" for name, seconds in bg["top10_background_cpu_s"].items())
    lines += ["", "## 整卡与后台", "",
              f"整卡有 {gpu['points']} 个有效窗内读数，温度 {span(gpu['temperature_c'])} °C，"
              f"显存 {span(gpu['memory_mib'])} MiB。GPU 数据包括同一桌面的其他工作。"
              "nvidia-smi 本地时间使用 D02 的 UTC+08:00 与引擎记录对齐。", "",
              f"有效窗内有 {bg['points']} 次进程快照，每次枚举 {span(bg['process_counts'])} 个进程，"
              f"其中 {span(bg['readable_counts'])} 个可读 CPU 时间。Helldivers 2 在 "
              f"{bg['helldivers2_present_points']} 次快照中出现。", "",
              f"每次枚举按名称合计可读进程的 CPU 增量并保留前十。这里选取起止均在同一试次内的 "
              f"{bg['cpu_delta_periods']} 个枚举间隔，剔除试件的 Godot 进程名。下列累计值只覆盖相应名称上榜的间隔。"
              f"累计 CPU 时间居前的后台进程为{top}。", "",
              "[逐次及分组数值](host-summary.json) · [窗口线程与进程计时原件](host/) · "
              "[整卡读数](host/gpu.csv) · [后台快照](host/background.jsonl)", ""]
    return "\n".join(lines)


def summarize(folder, output):
    run = read_json(folder / "run.json")
    specs = run["schedule"]
    if len(specs) != 18 or run["completed"] != [s[0] for s in specs] or not run.get("ended_utc"):
        raise ValueError("The 18-trial formal matrix must finish before generating the host report")
    background, gpu = load_host_files(folder / "host")
    for series in (background, gpu):
        if any(b["epoch_s"] <= a["epoch_s"] for a, b in pairwise(series)):
            raise ValueError("Host telemetry is not in chronological order")
    grouped = defaultdict(lambda: defaultdict(list))
    all_data = defaultdict(list)
    trials = []
    for name, level, cap, sync, _, repeat in specs:
        trial, data = select_trial(folder, name, background, gpu)
        if trial["key"] != [level, cap, sync, repeat]:
            raise ValueError(f"{name}: schedule mismatch")
        trials.append(trial | describe(data))
        for field, values in data.items():
            grouped[(level, cap, sync)][field].extend(values)
            all_data[field].extend(values)
    groups = [{"key": key, **describe(values)} for key, values in sorted(grouped.items())]
    result = {"key_order": ["level", "cap", "vsync", "repeat (trial only)"],
              "trials": trials, "groups": groups, "overall": describe(all_data)}
    output.mkdir(parents=True, exist_ok=True)
    (output / "host-summary.json").write_text(json.dumps(result, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    (output / "HOST.md").write_text(markdown(result), encoding="utf-8")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--evidence", type=Path, default=EVIDENCE)
    parser.add_argument("--out", type=Path, default=EVIDENCE)
    args = parser.parse_args()
    summarize(args.evidence, args.out)
