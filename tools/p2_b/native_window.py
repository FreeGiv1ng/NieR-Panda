"""用独立 Godot 窗口测试 Win32 鼠标、调整尺寸、焦点恢复及画面。

在交互式 Windows 桌面运行，完成前请让游戏保持前台。例：
    py tools/p2_b/native_window.py --godot <Godot-GUI.exe> --out <证据目录>
使用 GUI 版引擎。只向本次子进程的前台客户区发送输入。F8 保存根视口，
图片只包含 Godot 画面。日志原件在临时目录，报告仅摘录场景的诊断事件。
"""
import argparse
import ctypes as ct
from ctypes import wintypes as wt
import json
import math
from pathlib import Path
import shutil
import struct
import subprocess
import tempfile
import time


ROOT = Path(__file__).resolve().parents[2]
SCENE = "res://scenes/visual_tests/p2_b/inspection.tscn"
user = ct.WinDLL("user32", use_last_error=True)
user.SetProcessDpiAwarenessContext(ct.c_void_p(-4))  # 每显示器 V2，使用物理客户区像素
user.GetForegroundWindow.restype = wt.HWND
user.WindowFromPoint.argtypes = [wt.POINT]
user.WindowFromPoint.restype = wt.HWND
user.GetWindowThreadProcessId.argtypes = [wt.HWND, ct.POINTER(wt.DWORD)]
user.GetDpiForWindow.argtypes = [wt.HWND]
user.GetDpiForWindow.restype = wt.UINT
user.GetClientRect.argtypes = [wt.HWND, ct.POINTER(wt.RECT)]
user.GetWindowRect.argtypes = [wt.HWND, ct.POINTER(wt.RECT)]
user.ClientToScreen.argtypes = [wt.HWND, ct.POINTER(wt.POINT)]
user.ScreenToClient.argtypes = [wt.HWND, ct.POINTER(wt.POINT)]
user.SetForegroundWindow.argtypes = [wt.HWND]
user.SetWindowPos.argtypes = [wt.HWND, wt.HWND, ct.c_int, ct.c_int, ct.c_int, ct.c_int, wt.UINT]
user.ShowWindow.argtypes = [wt.HWND, ct.c_int]
user.PostMessageW.argtypes = [wt.HWND, wt.UINT, wt.WPARAM, wt.LPARAM]
user.IsWindowVisible.argtypes = [wt.HWND]
user.GetWindowTextW.argtypes = [wt.HWND, wt.LPWSTR, ct.c_int]
user.CreateWindowExW.argtypes = [wt.DWORD, wt.LPCWSTR, wt.LPCWSTR, wt.DWORD,
                                  ct.c_int, ct.c_int, ct.c_int, ct.c_int,
                                  wt.HWND, wt.HMENU, wt.HINSTANCE, wt.LPVOID]
user.CreateWindowExW.restype = wt.HWND
user.DestroyWindow.argtypes = [wt.HWND]
user.SetFocus.argtypes = [wt.HWND]
user.SetFocus.restype = wt.HWND
user.GetFocus.restype = wt.HWND

class MouseInput(ct.Structure):
    _fields_ = [("dx", wt.LONG), ("dy", wt.LONG), ("data", wt.DWORD),
                ("flags", wt.DWORD), ("time", wt.DWORD), ("extra", ct.c_size_t)]


class KeyInput(ct.Structure):
    _fields_ = [("key", wt.WORD), ("scan", wt.WORD), ("flags", wt.DWORD),
                ("time", wt.DWORD), ("extra", ct.c_size_t)]


class InputData(ct.Union):
    _fields_ = [("mouse", MouseInput), ("key", KeyInput)]


class NativeInput(ct.Structure):
    _fields_ = [("type", wt.DWORD), ("data", InputData)]


def mouse_packet(flags, dx=0, dy=0):
    return NativeInput(0, InputData(mouse=MouseInput(dx, dy, 0, flags, 0, 0)))


def key_pair(key):
    return [NativeInput(1, InputData(key=KeyInput(key, 0, flags, 0, 0))) for flags in (0, 2)]


def send_batch(events):
    packets = (NativeInput * len(events))(*events)
    require(user.SendInput(len(events), packets, ct.sizeof(NativeInput)) == len(events), "SendInput 失败")


def require(condition, message):
    if not condition:
        raise RuntimeError(message)


def wait_for(probe, message, timeout=8):
    end = time.monotonic() + timeout
    while time.monotonic() < end:
        result = probe()
        if result:
            return result
        time.sleep(0.05)
    raise RuntimeError(message)


def find_game(pid):
    found = []

    @ct.WINFUNCTYPE(wt.BOOL, wt.HWND, wt.LPARAM)
    def visit(handle, _):
        owner = wt.DWORD()
        user.GetWindowThreadProcessId(handle, ct.byref(owner))
        if owner.value == pid and user.IsWindowVisible(handle):
            title = ct.create_unicode_buffer(200)
            user.GetWindowTextW(handle, title, len(title))
            if "P2-B" in title.value:
                found.append(handle)
        return True

    user.EnumWindows(visit, 0)
    return found[0] if found else None


class Session:
    def __init__(self, window, log, captures, out):
        self.window = window
        self.log = log
        self.captures = captures
        self.out = out
        self.shots = []
        self.probes = []
        self.clicks = 0

    def client(self):
        rect = wt.RECT()
        require(user.GetClientRect(self.window, ct.byref(rect)), "GetClientRect 失败")
        return rect.right, rect.bottom

    def focus(self, target=None):
        target = target or self.window
        if user.GetForegroundWindow() != target:
            user.SetForegroundWindow(target)
        if user.GetForegroundWindow() != target:
            # 后台启动器可能被 Windows 前台锁阻止。临时连接前台与游戏线程的
            # 输入队列，针对本次子进程激活窗口，随即断开；不点击其他窗口。
            current = ct.windll.kernel32.GetCurrentThreadId()
            others = [user.GetWindowThreadProcessId(handle, None)
                      for handle in [user.GetForegroundWindow(), target]]
            attached = [tid for tid in dict.fromkeys(others) if tid and tid != current
                        and user.AttachThreadInput(current, tid, True)]
            try:
                user.BringWindowToTop(target)
                user.SetForegroundWindow(target)
            finally:
                for tid in reversed(attached):
                    user.AttachThreadInput(current, tid, False)
        wait_for(lambda: user.GetForegroundWindow() == target, "测试窗口未取得前台焦点")

    def foreground(self):
        require(user.GetForegroundWindow() == self.window, "游戏失去前台焦点，已停止发送输入")

    def resize(self, w, h):
        self.foreground()
        rect = wt.RECT()
        user.GetWindowRect(self.window, ct.byref(rect))
        old_w, old_h = self.client()
        width = rect.right - rect.left + w - old_w
        height = rect.bottom - rect.top + h - old_h
        x = max(0, (user.GetSystemMetrics(0) - width) // 2)
        y = max(0, (user.GetSystemMetrics(1) - height) // 2)
        require(user.SetWindowPos(self.window, None, x, y, width, height, 4), "SetWindowPos 失败")
        wait_for(lambda: self.client() == (w, h), f"客户区未达到 {w}×{h}")
        time.sleep(0.45)

    def key(self, virtual_key):
        self.foreground()
        user.keybd_event(virtual_key, 0, 0, 0)
        time.sleep(0.06)
        user.keybd_event(virtual_key, 0, 2, 0)

    def mouse(self, x, y, click=False):
        self.foreground()
        point = wt.POINT(x, y)
        user.ClientToScreen(self.window, ct.byref(point))
        require(user.WindowFromPoint(point) == self.window, "鼠标采样点未被本次游戏窗口覆盖")
        # 在一次 Windows 输入事务中移动到目标物理像素中心，再点击或 P 采样。
        # 避免移动后等待期间真实鼠标事件穿插。绝不限制或锁住系统光标。
        vx, vy = user.GetSystemMetrics(76), user.GetSystemMetrics(77)
        vw, vh = user.GetSystemMetrics(78), user.GetSystemMetrics(79)
        nx = int((point.x - vx + 0.5) * 65536 / vw)
        ny = int((point.y - vy + 0.5) * 65536 / vh)
        events = [mouse_packet(0xC001, nx, ny)]  # ABSOLUTE | VIRTUALDESK | MOVE
        if click:
            require(not user.GetAsyncKeyState(1) & 0x8000, "检测到左键已按住，停止测试")
            events.append(mouse_packet(2))
        else:
            events.extend(key_pair(ord("P")))
        send_batch(events)
        observed = wt.POINT()
        user.GetCursorPos(ct.byref(observed))
        user.ScreenToClient(self.window, ct.byref(observed))
        if click:
            time.sleep(0.06)
            send_batch([mouse_packet(4)])
        return [observed.x, observed.y]

    def events(self):
        if not self.log.exists():
            return []
        rows = []
        for line in self.log.read_text(encoding="utf-8", errors="replace").splitlines():
            if line.startswith("P2B_INPUT "):
                try:
                    rows.append(json.loads(line[10:]))
                except json.JSONDecodeError:
                    pass  # 下一次读取时该行将写完
        return rows

    def event(self, start, kind):
        def first_matching():
            return next((e for e in self.events()[start:] if e["event"] == kind), None)
        return wait_for(first_matching, f"未收到 {kind} 场景采样")

    def probe(self, x, y, valid, *, click=False):
        start = len(self.events())
        observed = self.mouse(x, y, click)
        row = self.event(start, "click" if click else "sample")
        w, h = self.client()
        scale = min(w / 1920, h / 1080)
        left, top = (w - 1920 * scale) / 2, (h - 1080 * scale) / 2
        expected_rect = [left, top, 1920 * scale, 1080 * scale]
        self.clicks += int(click and valid)
        require(row["window_size"] == [w, h], f"客户区大小异常 {row}")
        require(observed == [x, y] and row["window_xy"] == observed,
                f"预设、Win32 与 Godot 的客户区坐标不一致：{[x, y]}, {observed}, {row['window_xy']}")
        require(max(abs(a-b) for a, b in zip(expected_rect, row["content_rect"])) <= 1, f"内容矩形异常 {row}")
        require(row["valid"] == valid and row["accepted_clicks"] == self.clicks, f"有效性或点击计数异常 {row}")
        if valid:
            expected = [(row["window_xy"][0]-left) / scale, (row["window_xy"][1]-top) / scale]
            require(max(abs(a-b) for a, b in zip(expected, row["content_xy"])) <= 2, f"内容坐标异常 {row}")
            require(len(row["xz"]) == 2 and all(map(math.isfinite, row["xz"])), f"无效投影 {row}")
        elif self.probes and not self.probes[-1]["engine"]["valid"]:
            require(row["last_valid_xz"] == self.probes[-1]["engine"]["last_valid_xz"], f"黑边改变瞄准 {row}")
        self.probes.append({"intended_xy": [x, y], "win32_after_send_xy": observed, "native_client_size": [w, h], "engine": row})
        return row

    def shot(self, name):
        self.key(0x77)  # F8：仅启用采集参数时保存帧
        source = self.captures / f"{len(self.shots)+1:02d}.png"
        def complete():
            return source.exists() and source.read_bytes().endswith(b"IEND\xaeB`\x82")
        wait_for(complete, f"未收到完整截图 {name}")
        w, h = struct.unpack(">II", source.read_bytes()[16:24])
        require((w, h) == self.client(), f"根视口尺寸 {w}×{h} 与实际客户区不符")
        shutil.copyfile(source, self.out / name)
        self.shots.append(name)
        print(f"{name} {w}x{h}", flush=True)

    def run(self, layout_only):
        self.focus()
        self.resize(1920, 1080)
        # 先同步首次调整窗口/取得焦点后的事件，再开始独立计数。
        start = len(self.events())
        self.mouse(960, 540)
        armed = self.event(start, "sample")
        self.clicks = armed["accepted_clicks"]
        print("startup sample", armed, flush=True)
        self.probe(1270, 458, True)
        self.shot("room-closed.png")
        self.probe(1139, 877, True)
        self.shot("reticle-wall.png")
        self.probe(235, 310, True)
        self.shot("reticle-surround.png")
        self.probe(1270, 458, True)
        self.key(ord("G"))
        self.shot("room-open.png")
        self.key(ord("G"))
        self.key(ord("D"))
        self.shot("occlusion.png")
        self.key(ord("D"))
        self.key(ord("H"))
        self.shot("hud-sample.png")
        self.key(ord("H"))
        self.key(ord("H"))
        self.probe(960, 540, True, click=True)

        for w, h, name in ((1280, 720, "small"), (1200, 900, "narrow"), (1680, 720, "wide")):
            self.resize(w, h)
            self.probe(w//2, h//2, True, click=True)
            if name == "narrow":
                points = [(8, 120), (1191, 779)]
                bar = (600, 40)
            elif name == "wide":
                points = [(208, 8), (1471, 711)]
                bar = (80, 360)
            else:
                points = [(8, 8), (1271, 711)]
                bar = None
            for x, y in points:
                self.probe(x, y, True)
            if bar:
                self.probe(*bar, False)
                self.probe(*bar, False, click=True)
            self.probe(w//2, h//2, True)
            self.shot(f"{name}.png")

        focus_sequence = [] if layout_only else self.focus_roundtrip()
        require(all(s["intended_xy"] == s["win32_after_send_xy"] == s["engine"]["window_xy"]
                    for s in self.probes), "采样时有其他鼠标位移，请查看逐项坐标")
        return {
            "layout_status": "passed",
            "focus_status": "not_run" if layout_only else "passed",
            "method": "Win32 SendInput (absolute mouse, left click and sample key), keybd_event, GetClientRect/GetDpiForWindow; Godot root viewport PNG",
            "dpi": user.GetDpiForWindow(self.window),
            "primary_display_px": [user.GetSystemMetrics(0), user.GetSystemMetrics(1)],
            "screenshots": self.shots,
            "before_test": armed,
            "samples": self.probes,
            "focus_sequence": focus_sequence,
        }

    def focus_roundtrip(self):
        start = len(self.events())
        helper = user.CreateWindowExW(0x80, "EDIT", "P2-B focus test",
                                      0x90000001, 32, 32, 160, 40, None, None, None, None)
        require(helper, "未能建立焦点测试辅助窗口")
        try:
            self.focus(helper)
            user.SetFocus(helper)
            require(user.GetFocus() == helper, "辅助窗口没有取得原生键盘焦点")
            # 驱动辅助窗口自己的消息泵，保证跨线程 WM_ACTIVATE 得到处理。
            message = wt.MSG()
            deadline = time.monotonic() + 0.8
            while time.monotonic() < deadline:
                while user.PeekMessageW(ct.byref(message), None, 0, 0, 1):
                    user.TranslateMessage(ct.byref(message))
                    user.DispatchMessageW(ct.byref(message))
                time.sleep(0.01)
        finally:
            user.DestroyWindow(helper)
        self.focus()
        restored_click = self.probe(700, 360, True, click=True)
        lost = self.event(start, "focus_out")
        restored = self.event(start, "focus_in")
        require(lost["engine_ms"] < restored["engine_ms"] < restored_click["engine_ms"],
                "焦点退出、恢复、恢复首击的引擎时间顺序不符")
        return [lost, restored]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", required=True, type=Path)
    parser.add_argument("--out", required=True, type=Path)
    parser.add_argument("--layout-only", action="store_true",
                        help="只测客户区、鼠标投影、黑边及截图，跳过焦点切换")
    args = parser.parse_args()
    out = args.out.resolve()
    out.mkdir(parents=True, exist_ok=True)
    before = user.GetForegroundWindow()
    pointer = wt.POINT()
    user.GetCursorPos(ct.byref(pointer))
    with tempfile.TemporaryDirectory(prefix="p2b-window-") as temp:
        capture_dir = Path(temp)
        log = capture_dir / "game.log"
        process = subprocess.Popen([str(args.godot.resolve()), "--path", str(ROOT),
                                    "--resolution", "1920x1080", "--log-file", str(log),
                                    SCENE, "--", "--p2b-input-log", f"--p2b-capture-dir={temp}"],
                                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        game = None
        try:
            game = wait_for(lambda: find_game(process.pid), "未找到带 P2-B 标题的游戏窗口", 35)
            session = Session(game, log, capture_dir, out)
            try:
                report = session.run(args.layout_only)
            except Exception as exc:
                partial = {"status": "incomplete", "dpi": user.GetDpiForWindow(game),
                           "reason": str(exc), "screenshots": session.shots,
                           "samples": session.probes, "events": session.events()}
                (out / "windows-input.json").write_text(json.dumps(partial, indent=2)+"\n", encoding="utf-8")
                print("Last game events:", session.events()[-5:], flush=True)
                print("Window still foreground:", user.GetForegroundWindow() == game, flush=True)
                raise
            (out / "windows-input.json").write_text(json.dumps(report, ensure_ascii=False, indent=2)+"\n", encoding="utf-8")
        finally:
            if game:
                user.PostMessageW(game, 0x0010, 0, 0)  # WM_CLOSE
            try:
                process.wait(timeout=4)
            except subprocess.TimeoutExpired:
                process.terminate()
                process.wait()
            if before:
                user.SetForegroundWindow(before)
            user.SetCursorPos(pointer.x, pointer.y)


if __name__ == "__main__":
    main()
