"""Encode native viewport readbacks at their actual display time (FFmpeg with libx264)."""
import argparse
import csv
import json
from pathlib import Path
import subprocess
import tempfile

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--frames", required=True, type=Path)
    parser.add_argument("--ffmpeg", required=True)
    parser.add_argument("--out", required=True, type=Path)
    args = parser.parse_args()
    with (args.frames/"frames.csv").open(encoding="utf8", newline="") as handle:
        rows = list(csv.DictReader(handle))
    times = [int(row["draw_us"]) for row in rows]
    if not times or any(b <= a for a,b in zip(times,times[1:])):
        raise ValueError("Invalid rendering timestamps")
    with tempfile.TemporaryDirectory(dir=args.frames) as work:
        listing = Path(work)/"frames.ffconcat"
        lines = ["ffconcat version 1.0"]
        for i,t in enumerate(times):
            duration = (times[i+1] - t) / 1e6 if i+1 < len(times) else 1/30
            lines.extend([f"file '../{i:05d}.jpg'","option framerate 1000",f"duration {duration:.6f}"])
        listing.write_text("\n".join(lines)+"\n",encoding="ascii")
        subprocess.run([args.ffmpeg,"-hide_banner","-loglevel","error","-f","concat","-safe","0",
                        "-i",str(listing),"-fps_mode","vfr","-c:v","libx264","-preset","medium","-crf","18",
                        "-pix_fmt","yuv420p","-movflags","+faststart","-map_metadata","-1","-y",str(args.out)],
                       check=True)
    print(json.dumps({"frames":len(times),"span_seconds":(times[-1]-times[0])/1e6}))

if __name__ == "__main__":
    main()
