"""Collect E.5 Godot renders into full frames and unscaled entity comparisons."""
import argparse
import json
import shutil
from pathlib import Path

from PIL import Image, ImageFont
from review_functions import crop, sheet, write_json

ROOMS = ["T1", "T2", "R1", "R2", "R3", "R4", "R5", "R6", "B"]
TITLES = ["初次查杀", "外围感染", "损坏文件", "感染空间", "感染网络",
          "异常进程", "守护节点", "核心防线", "PANDA CORE"]
SAFE = {"H": "5 格修复连接廊", "CP03": "4 格检查点连接廊", "REST": "15×13 休整区",
        "CORE": "13×11 CORE ACCESS", "STORY": "11×9 系统异常区"}

def compose(raw, out, font_path):
    out.mkdir(parents=True, exist_ok=True)
    font = ImageFont.truetype(font_path, 17)
    data = json.loads((raw / "stills.json").read_text(encoding="utf-8"))
    assert not data["errors"]
    frames = data["frames"]

    def source(name):
        with Image.open(raw / (name + ".png")) as original:
            assert original.size == (1920, 1080)
            return original.convert("RGB")

    def tile(name, width=440):
        return source(name).resize((width, round(width * 9 / 16)), Image.Resampling.LANCZOS)

    def entity(name, id, size=(210, 145), offset=-12):
        sample = frames[name]
        record = sample["actors"].get(id, sample["zones"].get(id))
        return crop(source(name), record["px"], size, offset)

    def pair_mid(name, first, second, size):
        poses = frames[name]["actors"]
        xy = [(a + b) / 2 for a, b in zip(poses[first]["px"], poses[second]["px"])]
        return crop(source(name), xy, size, -18)

    for key in ROOMS + list(SAFE) + ["controls"]:
        shutil.copyfile(raw / (key + ".png"), out / (key + ".png"))
    cards = [(f"{k}　{title}", tile(k, 440)) for k, title in zip(ROOMS, TITLES)]
    sheet(out / "nine-rooms.png", [cards[:3], cards[3:6], cards[6:]], font)

    route = [("P-01 离场 · 剧情区示意安装", "STORY", "P-01", "P-01 抵达 · R1 入口起点", "R1-start", "CLEANER"),
             ("P-02 离场 · 检查点激活后", "REST-cue05", "P-02", "P-02 抵达 · R4 入口起点", "R4-start", "CLEANER"),
             ("P-03 离场 · R6 锁定示意位置", "R6", "P-03", "P-03 抵达 · CORE ACCESS", "CORE", "CLEANER")]
    sheet(out / "one-way.png", [[(a, entity(b, c, (295, 180))), (d, entity(e, f, (295, 180)))]
                                for a, b, c, d, e, f in route], font)
    rows = [
        [("R2 · 黑色本体与白锥", entity("R2", "N04-S")), ("R3 · 活动感染源 S", entity("R3-start", "S")),
         ("R3 · 停源后", entity("R3-extra03", "S"))],
        [("R4 · 可攻击复制源", entity("R4", "S-V01")), ("R4 · 受保护的 N01", entity("R4", "N01")),
         ("R4 · 解保恢复黑色", entity("R4-extra02", "N01"))],
        [("R6 · 真实保护来源", entity("R6","S-V02")), ("R6 · 受保护的复制源", entity("R6","S-V01")),
         ("R6 · 解保后的复制源", entity("R6-extra02","S-V01"))],
        [("R6 · 安全生成预告", entity("R6","G1-N04")), ("R6 · 独立、可攻击的子代",entity("R6-extra01","G1-N04")),
         ("R6 · 未受保护的 N03-R",entity("R6-extra01","N03-R"))],
    ]
    sheet(out / "relations.png",rows,font)
    source_note = data.get("source_overlap")
    if source_note is None:
        source_note = json.loads((raw/"source.json").read_text(encoding="utf-8"))["source_overlap"]
    xy = source_note["px"]
    sheet(out/"source-overlap.png", [[("活动 S", entity("R3-start","S",(225,155))),
        ("4.08 s · 玩家位于已净化的 S", crop(source("R3-source-stood"),xy,(225,155))),
        ("同一帧 · 单独隐藏玩家",crop(source("R3-source-alone"),xy,(225,155)))]],font)
    sheet(out / "transfer-height.png", [[("R6 · 核心到复制源，空中数据包（原像素）",
        pair_mid("R6","S-V02","S-V01",(710,155)))],
        [("R3 · A→C，贴地递归（原像素）", crop(source("R3"),
        [(a+b)/2 for a,b in zip(frames["R3"]["zones"]["A"]["px"],frames["R3"]["zones"]["C"]["px"])],(340,265),0))]],font)
    phases = [("B-extra00","I · 黑色本体及混合环弹"),("B-extra02","II · 真实保护与外围敌人"),("B","III · 三线锁定与残弹")]
    sheet(out/"boss-compositions.png",[[(title,tile(n,460)) for n,title in phases],
        [(title,entity(n,"Boss",(460,184))) for n,title in phases]],font)
    sheet(out/"boss-states.png",[
        [(label,entity("B-extra%02d"%i,"Boss",(200,145),-18)) for i,label in
         [(0,"I · 正常"),(1,"II · 等部署"),(2,"II · 保护"),(3,"II · 解保"),(4,"III · 三香蓄力")]],
        [("III · 锁线后与惯性区交界",entity("B","CLEANER",(350,170))),
         ("III · 首两轮发射与中央路径",entity("B-extra06","Boss",(350,170)))],
    ],font)
    for dst, src in [("B-active","B-extra00"),("B-protected","B-extra02")]:
        shutil.copyfile(raw/(src+".png"),out/(dst+".png"))
    sheet(out/"guardian.png",[
        [(label,entity(n,"Guardian",(231,155))) for n,label in
         [("R5-start","首批 · 完整"),("R5-extra02","1/6 · 实际命中"),("R5-extra03","节点毁坏"),("R5-extra04","独立成功样例")]],
        [("末批 · 黑色 N02",entity("R5","N02",(231,155))),("区内 · 玩家局部标记",entity("R5","CLEANER",(231,155))),
         ("毁坏 · CLEANER 仍可见",entity("R5-extra03","CLEANER",(231,155)))],
    ],font)
    write_json(out/"raster.json",{**{k:data[k] for k in ["engine","renderer","device","msaa_3d","frames","errors"]},
                                  "source_overlap":source_note})

if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("raw",type=Path)
    parser.add_argument("out",type=Path)
    parser.add_argument("--font",required=True)
    args=parser.parse_args()
    compose(args.raw,args.out,args.font)

