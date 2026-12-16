#!/usr/bin/env python3
"""錄 Richman v2 影片：24 位 Special 網格 + 共同組（Godot movie maker -> mp4）。
用法: record_richman_videos.py [grid|common]  不給參數=兩支都錄
輸出 richman_check/grid_video_v2.mp4 / common_video_v2.mp4，另抽幀 *_frame_*.png 自檢。
"""
import os
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GODOT = os.path.expanduser(
    "~/workspace/proactivity/skill-video-work/Godot_v4.2.2-stable_linux.x86_64")
OUT = os.path.join(ROOT, "richman_check")

JOBS = {
    "grid": ("grid_video", "grid_video_v2", ["1.5", "4.0", "7.0"]),
    "common": ("common_video", "common_video_v2", ["1.0", "3.5", "6.0"]),
}


def record(key):
    mode, name, frames = JOBS[key]
    avi = os.path.join(OUT, name + ".avi")
    mp4 = os.path.join(OUT, name + ".mp4")
    cmd = ["xvfb-run", "-a", GODOT, "--path", ROOT, "--rendering-driver",
           "opengl3", "--resolution", "1600x900", "--write-movie", avi,
           "--fixed-fps", "30", "richman_anim_check.tscn", "--", f"mode={mode}"]
    r = subprocess.run(cmd, capture_output=True, text=True, timeout=600)
    print(key, "movie rc", r.returncode,
          "done" if "RICHMAN_VIDEO_DONE" in r.stdout else r.stdout[-500:])
    subprocess.run(["ffmpeg", "-y", "-i", avi, "-c:v", "libx264", "-pix_fmt",
                    "yuv420p", "-crf", "20", "-movflags", "+faststart", mp4],
                   capture_output=True, timeout=300, check=True)
    os.remove(avi)
    for ts in frames:
        subprocess.run(["ffmpeg", "-y", "-ss", ts, "-i", mp4, "-frames:v", "1",
                        os.path.join(OUT, f"{name}_frame_{ts}.png")],
                       capture_output=True, timeout=120, check=True)
    print("wrote", mp4, os.path.getsize(mp4), "bytes")


if __name__ == "__main__":
    for key in (sys.argv[1:] or list(JOBS)):
        record(key)
