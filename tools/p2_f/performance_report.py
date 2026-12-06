"""Summarize frame intervals without rounding observations before threshold tests."""
import csv
import json
import math
from collections import defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "docs/evidence/p2-f"
RAW = OUT / "performance/formal"
LEVELS = ["空房", "单项白弹", "E.1 混合", "参考高负载", "超额合成", "单项特效"]

def read(path):
    return json.loads(path.read_text(encoding="utf-8"))

def quantile(values, p):
    return values[max(0, math.ceil(len(values)*p)-1)]

def stats(intervals):
    ordered = sorted(intervals)
    thresholds = (16670,25000,33330)
    return {"frames":len(ordered), "wall_s":sum(ordered)/1e6,
        "fps":len(ordered)*1e6/sum(ordered), **{
            name:quantile(ordered,p)/1000 for name,p in (("p50_ms",.5),("p95_ms",.95),("p99_ms",.99))},
        "max_ms":ordered[-1]/1000,
        "over":{str(v/1000):{"count":sum(i>v for i in ordered),"percent":100*sum(i>v for i in ordered)/len(ordered)} for v in thresholds},
        "time_targets_met":quantile(ordered,.95)<=16670 and quantile(ordered,.99)<=25000}

def summarize():
    trials = {}
    grouped = defaultdict(list)
    sync_trials = {}
    sync_groups = defaultdict(list)
    sync_dir = OUT/"performance/vsync"
    paths = sorted(RAW.glob("r*-cap*-load*.csv")) + sorted(sync_dir.glob("r*-cap*-load*.csv"))
    for original in paths:
        sync = original.parent == sync_dir
        anchor = OUT/"performance/anchors"/original.name
        file = anchor if not sync and anchor.is_file() else original
        info = read(file.with_suffix(".json"))
        with file.open(newline="") as stream:
            rows = [tuple(map(int,r.values())) for r in csv.DictReader(stream)]
        intervals = [r[2] for r in rows]
        assert all(b[1]-a[1]==b[2] and b[0]==a[0]+1 for a,b in zip(rows,rows[1:]))
        summary = stats(intervals)
        assert summary["wall_s"] >= 60 and info["window_and_view_guard_frames"] == len(intervals)
        group = f"cap{info['cap']}-load{info['level']}"
        (sync_groups if sync else grouped)[group].extend(intervals)
        metrics = info["metrics"]
        summary["monitor_range"] = {k:[min(m[k] for m in metrics),max(m[k] for m in metrics)] for k in metrics[0]
            if k not in ("at_us","visible_shots")}
        summary["visible_shots_range_at_1Hz"] = [min(sum(m["visible_shots"].values()) for m in metrics),
            max(sum(m["visible_shots"].values()) for m in metrics)]
        summary["source_csv"] = file.relative_to(OUT).as_posix()
        summary["switch_ms"] = info["switch_to_first_draw_ms"]
        summary["largest_intervals"] = []
        for frame,stamp,us in sorted(rows,key=lambda r:-r[2])[:5]:
            sample = min(metrics,key=lambda m:abs(m["at_us"]-stamp))
            summary["largest_intervals"].append({"frame":frame,"s":(stamp-info["start_us"])/1e6,"interval_ms":us/1000,
                "nearest_monitor_offset_ms":(sample["at_us"]-stamp)/1000, "nearest_monitor":sample})
        (sync_trials if sync else trials)[file.stem] = summary
    assert len(trials)==32 and len(grouped)==12
    groups = {k:stats(v) for k,v in sorted(grouped.items())}
    record = {"method":"Time.get_ticks_usec at successive process_frame signals, microseconds; nearest-rank P50/P95/P99; strict greater-than thresholds. Pool by frame count. Five primary levels x two caps x three repeats; additional single-FX pair.", "levels":LEVELS,
        "trials":trials,"pooled_by_level_and_cap":groups}
    assert len(sync_trials)==7 and len(sync_groups)==5
    record["60fps_vsync_enabled"] = {"trials":sync_trials,"pooled":{k:stats(v) for k,v in sorted(sync_groups.items())}}
    for k,v in sync_groups.items():
        grouped["vsync-"+k]=v
    recovery = OUT/"recovery/concurrent-intervals.csv"
    if recovery.exists():
        with recovery.open(newline="") as stream:
            record["R6_sustained_separate"] = stats([int(r["interval_us"]) for r in csv.DictReader(stream)])
    (OUT/"performance.json").write_text(json.dumps(record,ensure_ascii=False,indent=2)+"\n", encoding="utf-8")
    return grouped

def draw(grouped):
    from reportlab.graphics import renderSVG
    from reportlab.graphics.shapes import Drawing, Line, PolyLine, String, Rect
    from reportlab.lib.colors import HexColor
    drawing = Drawing(1300,520)
    drawing.add(Rect(0,0,1300,520,fillColor=HexColor("#ffffff"),strokeColor=None))
    def label(x,y,s,size=11):
        drawing.add(String(x,y,s,fontName="Helvetica",fontSize=size,fillColor=HexColor("#232a37")))
    label(48,480,"Measured engine frame intervals",22)
    label(48,455,"Empirical cumulative distribution by load (60-second trials; VSync control repeats the representative case three times)",12)
    palette = ["#236690","#cb6513","#46965c","#9d3788","#333749"]
    for prefix,origin,title in [("cap0",56,"Uncapped"),("cap60",476,"60 FPS cap, VSync off"),("vsync-cap60",896,"60 FPS cap, VSync on")]:
        label(origin,412,title,16)
        width,height=330,235
        bottom=140
        left=origin+30
        for ms in [0,5,10,15,20,25,30]:
            x=left+width*ms/30
            drawing.add(Line(x,bottom,x,bottom+height,strokeColor=HexColor("#e5e7e9")))
            label(x-5,bottom-20,str(ms))
        for percent in [0,25,50,75,100]:
            y=bottom+height*percent/100
            drawing.add(Line(left,y,left+width,y,strokeColor=HexColor("#e5e7e9")))
            label(left-30,y-4,str(percent))
        for level in range(5):
            ordered=sorted(grouped[f"{prefix}-load{level}"])
            points=[]
            for i in range(201):
                value=min(30,quantile(ordered,i/200)/1000)
                points.extend((left+width*value/30,bottom+height*i/200))
            drawing.add(PolyLine(points,strokeColor=HexColor(palette[level]),strokeWidth=1.8))
        for ms in (16.67,25):
            x=left+width*ms/30
            drawing.add(Line(x,bottom,x,bottom+height,strokeColor=HexColor("#706d69"),strokeDashArray=[3,3]))
        label(left+100,bottom-43,"Interval (ms)")
    for i,s in enumerate(["Empty","Single shot","E.1 mixed","Representative","Synthetic excess"]):
        x=55+166*i
        drawing.add(Line(x,56,x+22,56,strokeWidth=3,strokeColor=HexColor(palette[i])))
        label(x+30,52,s)
    label(48,15,"Vertical axis: percentage of frames. Values >30 ms clipped here. Raw intervals and maxima are retained in performance.json and CSV.")
    renderSVG.drawToFile(drawing,str(OUT/"distribution.svg"))

if __name__ == "__main__":
    draw(summarize())

