"""Write the evidence tables from formal F.3 runs only."""
import csv
import json
import math
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT/"docs/evidence/p2-f"
RAW = OUT/"performance/formal"
LEVELS = ["XL 基本环境","单项白弹","E.1 有限混合","Phase III 参考高负载","超额合成","单项传输特效"]

def read(path):
    return json.loads(path.read_bytes())

def numbers(file, index, suffix=""):
    with file.open(encoding="utf-8-sig",newline="") as stream:
        table=csv.reader(stream)
        next(table,None)
        vals=[]
        for row in table:
            if len(row)>index:
                try:
                    val=float(row[index].strip().removesuffix(suffix))
                except ValueError:
                    continue
                if val>=0:
                    vals.append(val)
        return sorted(vals)

def main():
    report=read(OUT/"performance.json")
    config=read(RAW/"config.json")
    run=read(RAW/"run.json")
    rec=read(OUT/"recovery/recovery.json")
    rr=read(OUT/"recovery/run.json")
    groups=report["pooled_by_level_and_cap"]
    trials=report["trials"]
    gpu=RAW/"gpu.csv"
    temp=numbers(gpu,2)
    mem=numbers(gpu,6," MiB")
    peer=numbers(RAW/"background-3d.csv",1) if (RAW/"background-3d.csv").exists() else []
    text=["# F.3 目标机墙钟性能与资源回收","",
        "## 实测条件","",
        f"Godot 4.7.2，Windows 11、i7-14650HX、物理内存 {run['hardware']['ram_bytes']/2**30:.2f} GiB，RTX 5060 Laptop、驱动 591.91、显存 8,151 MiB。交流供电，Turbo 计划，桌面 2560×1440、143 Hz。客户区与实际三维视口均为 1920×1080，Vulkan Forward+、4× MSAA。两组均禁用 VSync，Godot 的 max_fps 分别为 0 和 60。正式时段 {run['started_local']} 至 {run['ended_local']}；GPU 温度 {temp[0]:.0f}～{temp[-1]:.0f} °C，整卡显存 {mem[0]:.0f}～{mem[-1]:.0f} MiB。CPU 温度、显示器逐帧实际呈现时刻及系统全进程工作集未测。[引擎配置](performance/formal/config.json) · [设备与脚本散列](performance/formal/run.json) · [整卡遥测](performance/formal/gpu.csv)",""]
    if peer:
        text+= [f"正式复跑内 Windows 同期外部 3D 引擎共有 {len(peer)} 个有效读数，范围 {peer[0]:.1f}～{peer[-1]:.1f}%，中位数 {peer[len(peer)//2]:.1f}%。原表保留无效计数器读数（例如 −1），范围统计仅使用非负值。结果描述该桌面与实测竞争条件。 [外部 3D 采样](performance/formal/background-3d.csv)",""]
    else:
        text+= ["正式段未取得此前外部游戏进程的有效 Windows GPU 计数器读数。系统中其余桌面程序的负载未逐帧隔离。",""]
    text += ["此前共载实例最后一次非零读数在 11:22:28，11:22:33 为 0，此后该实例计数器失效。11:27 按进程名核实时已退出。表内首轮不限帧空房及单弹改用后续同参补测。原正式段对应两项仍保留，可通过每试次 source_csv 追溯。其余正式样本位于此前实例停止报告占用之后。持续回收试验另记在先前的共载时段。[两档补测环境](performance/anchors/run.json) · [后续进程存在性记录](performance/peer-presence.csv)", ""]
    text+= ["各档切换后预热 5 秒，从相同起点重播。五档 × 两种帧率配置 × 三次，每次至少 60 秒；另加单项特效两种配置各一次，共 32 次。负载档在每轮轮换次序。墙钟来自相邻 process_frame 信号的 Time.get_ticks_usec() 之差，每帧核对查看器实例、档位、播放状态和窗口。原始 CSV 在每次采样后写盘。视觉媒体另行取证。","",
        "P50、P95、P99 用最近秩。汇总按同档的全部帧合并，各次独立结果见 JSON。平均 FPS 为帧数除以实测总秒数。严格以原始微秒判定 16.67、25、33.33 ms。每秒取一次子视口渲染 CPU／GPU 时间、引擎 process、全帧 draw calls、图元、渲染对象、节点、孤儿、资源、共享特效 MultiMesh 的可见碎片实例、引擎静态内存和渲染器显存。子视口时间与引擎帧间隔使用不同口径；片段着色获得的像素数及最终屏幕可见粒子数未测。","",
        "## 各档实测","",
        "| 负载 | 限帧 | 总帧 | 平均 FPS | P50 / P95 / P99 ms | 最大 ms | >16.67 / >25 / >33.33 的比例 | P95/P99 门槛 |",
        "| --- | ---: | ---: | ---: | --- | ---: | --- | --- |"]
    for cap in (0,60):
        for level,name in enumerate(LEVELS):
            g=groups[f"cap{cap}-load{level}"]
            rates=" / ".join(f"{v['percent']:.2f}%" for v in g["over"].values())
            passed="达到" if g["time_targets_met"] else "未达到"
            text.append(f"| {name} | {cap or '不限'} | {g['frames']:,} | {g['fps']:.2f} | {g['p50_ms']:.3f} / {g['p95_ms']:.3f} / {g['p99_ms']:.3f} | {g['max_ms']:.3f} | {rates} | {passed} |")
    text+= ["","[完整分布图](distribution.svg) · [逐项次数、占比、分位数及异常帧定位](performance.json) · [首次切换和每秒监测示例](performance/formal/r1-cap60-load3.json) · [对应墙钟原序列](performance/formal/r1-cap60-load3.csv)","",
        "## 帧率稳定性与异常定位",""]
    sync = report["60fps_vsync_enabled"]
    text+= ["","### 正式工程默认垂直同步的 60 FPS 对照","",
        "独立进程启用 VSync，窗口、143 Hz 桌面、4× MSAA、轨迹、预热、采样时长与阈值相同。五档各 60 秒，代表档另重复两次。Godot 返回 VSync 枚举 1。仍按引擎墙钟间隔计，显示器实际送显时刻未测。[配置](performance/vsync/config.json) · [运行记录](performance/vsync/run.json)","",
        "| 负载 | 帧数 | FPS | P50 / P95 / P99 ms | 最大 ms | P95/P99 |",
        "| --- | ---: | ---: | --- | ---: | --- |"]
    for i,name in enumerate(LEVELS[:5]):
        v=sync["pooled"][f"cap60-load{i}"]
        ok="达到" if v["time_targets_met"] else "未达到"
        text.append(f"| {name} | {v['frames']:,} | {v['fps']:.2f} | {v['p50_ms']:.3f} / {v['p95_ms']:.3f} / {v['p99_ms']:.3f} | {v['max_ms']:.3f} | {ok} |")
    text+= ["", "### 参考档的异常帧", ""]
    for cap in (0,60):
        s=[(key,val) for key,val in trials.items() if f"cap{cap}-load3" in key]
        peak=max(s,key=lambda t:t[1]["max_ms"])
        spike=peak[1]["largest_intervals"][0]
        text.append(f"- 参考档{'不限帧' if cap==0 else '限 60'}三次 P95 为 "+ "、".join(f"{v['p95_ms']:.3f}" for _,v in s) + " ms。"
            +f"最长 {spike['interval_ms']:.3f} ms 出现在 {peak[0]} 的第 {spike['frame']} 帧，距该次采样起点 {spike['s']:.3f} 秒。"
            +f"最接近的渲染监测与该帧相差 {abs(spike['nearest_monitor_offset_ms']):.1f} ms。[原逐帧记录](performance/formal/{peak[0]}.csv)")
    empty = groups["cap60-load0"]; capped = groups["cap60-load3"]; uncapped = groups["cap0-load3"]
    text += ["",f"锁 60 的空房和代表档 P95 分别为 {empty['p95_ms']:.3f} 和 {capped['p95_ms']:.3f} ms，代表档不限帧 P95 为 {uncapped['p95_ms']:.3f} ms。对同一画质的限帧开关和空载基准交叉比较，考察抖动是否集中在 16.67 ms 附近。引擎限帧、系统唤醒与显示呈现的各自贡献未分解，正式阈值保持原值。"]
    text+= ["","每次前五个最长帧、其时标与最接近的监测值均已保存。1 Hz 的监测和整卡利用率可区分明显的负载变化；单个异常帧的 CPU 调度、驱动排队及桌面呈现开销仍不能独立归因。超额合成档单列。","",
        f"正式复跑从全新工程缓存导入耗时 {run['clean_import_s']:.2f} 秒；引擎内首次 load、实例化到首次绘制 {config['initial_load_to_draw_ms']:.2f} ms；全部换档至首次绘制 {min(v['switch_ms'] for v in trials.values()):.2f}～{max(v['switch_ms'] for v in trials.values()):.2f} ms。切换开销单列于稳定段之外，属于视觉试件，不涉及正式跨区加载。","",
        "首次测量的空房在 23.809 秒由 155 节点变为 478 节点并出现危险弹。第 7,673 帧为 299.177 ms。查看器接受交互切档，缺少触发事件来源记录。该次进程主动停止，整次初测均排除在正式统计之外；其原始数据和异常退出码保留于 performance 根目录。正式复跑禁用测量查看器输入并逐帧检查实例和档位。[已排除的试次](performance/r1-cap0-load0.json) · [原始帧](performance/r1-cap0-load0.csv)","",
        "## 持续运行与资源回收","",
        f"另起 Vulkan 进程。单次 CLEANER 闪避自然结束并释放流，随后检查 R6 多事件自然结束、暂停与恢复、R6→R5 中途取消／切换、同房复位、重播及退出。R6 在 {rec['sustained_wall_seconds']:.2f} 秒墙钟时间完成 {rec['cycles']} 轮自然播放。释放后再做三次加载与释放，核对缓存平台。断言 {sum(rec['checks'].values())}/{len(rec['checks'])} 项通过。退出码 {rr['exit']}。","",
        "| 观察点 | 节点 / 孤儿 / 资源 | 对象 | 引擎静态内存 MiB | 渲染器显存 MiB |","| --- | --- | ---: | ---: | ---: |"]
    obs=rec["observations"]; rests=[m for m in obs if m["event"]=="natural concurrent completion"]
    peak=max(obs,key=lambda m:m["engine_static_bytes"]); last=[m for m in obs if m["event"]=="final release"][0]
    for label,m in [("初始",obs[0]),("静态内存采样峰值时刻",peak),("首轮自然结束",rests[0]),("循环中段",rests[len(rests)//2]),("末轮自然结束",rests[-1]),("首次释放后",last),("三次重开释放后",obs[-1])]:
        text.append(f"| {label} | {m['nodes']} / {m['orphans']:.0f} / {m['resources']:.0f} | {m['objects']:.0f} | {m['engine_static_bytes']/2**20:.2f} | {m['video_bytes']/2**20:.2f} |")
    text+= ["","引擎静态内存包含采样器保留的时间戳及观测字典。节点、孤儿、资源和重复释放后的对象数分别核对；设备与渲染器报告的显存包含缓存及高水位。完整游戏长流程与长期资源回收仍由 P6-C 负责。[逐次观测及断言](recovery/recovery.json) · [持续组合帧间隔](recovery/concurrent-intervals.csv) · [进程退出及冻结文件核验](recovery/run.json)",""]
    (OUT/"PERFORMANCE.md").write_text("\n".join(text),encoding="utf8")

if __name__=="__main__":
    main()

