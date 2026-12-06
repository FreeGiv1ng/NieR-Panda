"""Drive all six G rooms and native checkpoint recovery in the single G entry."""
from pathlib import Path
import argparse
import shutil
import sys

ROOT = Path(__file__).resolve().parents[2]
sys.dont_write_bytecode = True
sys.path.insert(0,str(ROOT/"tools/p3_f"))
from native_recovery import RecoveryTrial, run, native


class IntegratedTrial(RecoveryTrial):
    def stage(self, index, card):
        self.tap(ord(str(index)))
        native.wait(.24)
        row = self.sample("selected G%d" % index)
        self.check("expected integrated room",row["mode"] == index and row["room"] == card)
        return row

    def picture(self, index):
        name = "G%s" % index
        row = self.sample("draw "+name,"shot",name=name)
        self.check("drawn scene "+name,row["png_error"] == 0)
        shutil.copyfile(self.exchange/(name+".png"),self.out/(name+".png"))

    def launch(self):
        cfg = super().launch()
        if not self.report.get("screens_done"):
            self.window.resize(1280,720)
            self.window.focus()
            self.check("16:9 verified",self.sample("16:9 client")["client"] == [1280,720])
            self.window.mouse(820,345)
            self.key(ord("D"),True)
            self.key(0x20,True)
            self.right(True)
            self.left(True)
            native.wait(.38)
            row = self.sample("native battle inputs in G1")
            self.check("real dash, pulse, shot on G1",all(row["actions"][k] > 0 for k in ("dash","pulse","shot")) and row["targets"] == 2)
            self.release()
            self.picture(1)
            self.stage(2,"R1")
            self.picture(2)
            self.stage(3,"R5")
            self.tap(ord("Q"))
            self.check("D05 blocking counterpart",self.sample("G3 B")["blocking"])
            self.tap(ord("K"))
            self.picture(3)
            row = self.stage(5,"B")
            self.check("actual boss body and low energy",row["core"] and row["energy"] < 60)
            self.picture(5)
            row = self.stage(6,"R3")
            self.check("real rotating targets and bullets",row["targets"] >= 4 and row["live"] >= 45)
            self.picture(6)
            self.tap(ord("Q"))
            state = self.sample("G6 R5 functional mix")
            self.check("same load in guardian/floor fixture",state["room"]=="R5" and state["targets"]==4 and state["live"]>=40)
            self.picture("6-R5")
            screen = self.sample("fullscreen via Godot window mode", "fullscreen", on=True)
            self.check("fullscreen adopts an actual monitor",screen["window_mode"] == 3 and any(
                screen["client"] == [m["rect"][2]-m["rect"][0],m["rect"][3]-m["rect"][1]] for m in self.report["monitors"]))
            self.window.focus()
            width,height=screen["client"]
            self.window.mouse(int(width*.7),int(height*.6))
            native.wait(.14)
            self.check("actual mouse ray valid in fullscreen",self.sample("fullscreen native mouse")["pointer_valid"])
            windowed = self.sample("restore window via Godot mode","fullscreen",on=False)
            self.check("returned to windowed mode",windowed["window_mode"]==0)
            self.window.focus()
            self.window.resize(960,720)
            self.window.focus()
            self.report["screens_done"] = True
            self.stage(4,"STORY")
            self.picture(4)
        else:
            self.stage(4,"STORY")
        return cfg


if __name__ == "__main__":
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--godot",type=Path,required=True)
    p.add_argument("--out",type=Path,required=True)
    args=p.parse_args()
    directory=ROOT/"tools/p3_g"
    inputs=[directory/name for name in ("lab.gd","lab.tscn","native_probe.gd","bench_load.gd")]
    sys.exit(run(args.godot.resolve(),args.out.resolve(),IntegratedTrial,"res://tools/p3_g/native_probe.gd",inputs))
