"""Verify native boundary input and an actual Alt+Tab round trip on the F5 campaign."""
import argparse
import ctypes as ct
from ctypes import wintypes as wt
import json
import math
import os
from pathlib import Path
import subprocess
import sys

sys.dont_write_bytecode = True
ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/"tools/p3_b"))
import native_run as native

win, api = native.win, native.api

def run(args):
    out = args.out.resolve()
    exchange = out/"exchange"
    exchange.mkdir()
    cursor = wt.POINT()
    api.GetCursorPos(ct.byref(cursor))
    result = {"method":"Windows client pixels, owned HWND mouse messages and ordinary physical Alt+Tab to owned helper",
              "samples":[],"assertions":[]}
    command = [args.godot,"--path",str(args.project),"--rendering-driver","vulkan","--resolution","1920x1080",
               "--max-fps","60","--log-file",str(out/"engine.log"),"--script","res://tools/p4_b_r01/window_focus.gd",
               "--",exchange.as_posix()]
    with subprocess.Popen(command) as proc:
        trial = native.Trial(proc,exchange,out,result)
        helper = None
        try:
            cfg = trial.sample("F5 native startup")
            owner = wt.DWORD()
            hwnd = int(cfg["hwnd"])
            api.GetWindowThreadProcessId(hwnd,ct.byref(owner))
            trial.check("owned game HWND",owner.value == proc.pid)
            w = win.Session(hwnd,None,None,out)
            trial.window = w
            w.focus()
            # A small letterboxed client supplies an actual invalid boundary pixel.
            # The presentation and performance trials use the full 1920x1080.
            w.resize(960,720)
            point = [0,0]
            def button(down):
                w.foreground()
                trial.check("button message delivered to owned HWND",api.PostMessageW(hwnd,0x201 if down else 0x202,
                            int(down),point[0] | (point[1]<<16)))
            def move(x,y):
                w.foreground()
                pt = wt.POINT(x,y)
                api.ClientToScreen(hwnd,ct.byref(pt))
                trial.check("point belongs to game",api.WindowFromPoint(pt)==hwnd)
                point[:] = [x,y]
                api.SetCursorPos(pt.x,pt.y)
                native.wait(.04)
                trial.check("mouse message delivered to owned HWND",api.PostMessageW(hwnd,0x200,0,x | (y<<16)))
                native.wait(.035)
                return trial.sample(f"cursor at {x},{y}")
            margin = move(480,8)
            trial.check("letterbox invalid",not margin["pointer_valid"])
            button(True)
            native.wait(.12)
            trial.check("outside press ignored",trial.sample("outside press")["paid_shots"]==0)
            button(False)
            for x,y in [(3,93),(956,626)]:
                edge = move(x,y)
                # Other native motion can arrive between the move and host reply.
                # Check actual samples from this move interval, including its endpoint.
                witness = any(valid and math.dist(pixel,[x,y])<2 and math.dist(projected,pixel)<.01
                              for pixel,valid,projected in edge["recent_pointer"])
                trial.check("inside at content edge projects to physical pointer",witness)
            helper = api.CreateWindowExW(0,"EDIT","P4-B R01 focus",0x10CF0000,16,16,240,90,None,None,None,None)
            trial.check("created ordinary helper",bool(helper))
            w.focus(helper)
            api.SetFocus(helper)
            native.wait(.18)
            w.focus()
            move(800,390)
            trial.key(native.D,True)
            button(True)
            native.wait(.25)
            held = trial.sample("moving and firing")
            trial.check("held move and fire active",held["velocity"][0]>3 and held["primary_held"] and held["paid_shots"]>0)
            w.foreground()
            win.send_batch([native.physical_key(0x12,True),native.physical_key(0x09,True),
                            native.physical_key(0x09,False),native.physical_key(0x12,False)])
            native.wait(.38)
            trial.check("Alt+Tab switched to owned helper",api.GetForegroundWindow()==helper)
            lost = trial.sample("after Alt+Tab")
            trial.check("focus loss cleared motion and primary hold",not lost["focus"] and not lost["primary_held"]
                        and not lost["pointer_valid"] and lost["velocity"]==[0,0,0])
            api.PostMessageW(hwnd,0x202,0,point[0] | (point[1]<<16))
            trial.release()
            native.wait(.28)
            trial.check("owned helper still foreground before return",api.GetForegroundWindow()==helper)
            w.focus()
            native.wait(.04)
            recovered = trial.sample("game regains focus")
            w.foreground()
            trial.check("no residual shots or motion after return",recovered["focus"] and not recovered["primary_held"]
                        and recovered["paid_shots"]==lost["paid_shots"] and recovered["velocity"]==[0,0,0])
            trial.check("Godot delivered focus pair",[e["focus"] for e in recovered["window_events"]][-2:]==[False,True])
            x,y = map(round,recovered["target_px"])
            move(x,y)
            button(True)
            native.wait(.08)
            button(False)
            native.wait(.45)
            final = trial.sample("first restored click")
            new_white = [e for e in final["combat_events"][len(recovered["combat_events"]):] if e[0]=="shot" and e[3]=="player"]
            trial.check("one new accepted shot agrees with restored pointer",
                        final["paid_shots"]==recovered["paid_shots"]+1 and len(new_white)==1
                        and math.dist(new_white[0][5],new_white[0][7])<.001)
            if final["hp"]>0:
                button(True)
                # Stream native target coordinates while holding fire; never send
                # motion or clicks to any window other than the owned game HWND.
                for _ in range(80):
                    w.foreground()
                    api.PostMessageW(hwnd,0x200,1,point[0] | (point[1]<<16))
                    native.wait(.012)
                button(False)
                native.wait(.35)
            end = trial.sample("restored aim resolves actual T1 target","finish")
            trial.check("real shots killed T1 enemy",end["hp"]==0)
            proc.wait(timeout=5)
        except Exception as err:
            result["failure"]=str(err)
        finally:
            trial.release()
            if helper:
                api.DestroyWindow(helper)
            if proc.poll() is None:
                proc.terminate()
                proc.wait()
            api.SetCursorPos(cursor.x,cursor.y)
            result["exit"]=proc.returncode
    for row in result["samples"]:
        row.pop("hwnd",None)
    (out/"focus.json").write_text(json.dumps(result,indent=2)+"\n",encoding="utf8")
    return int(bool(result.get("failure") or proc.returncode))

if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot",required=True)
    parser.add_argument("--project",required=True,type=Path)
    parser.add_argument("--out",required=True,type=Path)
    sys.exit(run(parser.parse_args()))
