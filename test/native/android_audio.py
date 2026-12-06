"""Exercise the Android sound flow against a disposable emulator and a debug APK."""

from io import BytesIO
from pathlib import Path
import json
import re
import subprocess
import tempfile
import time
import wave
from xml.etree import ElementTree

PACKAGE = "io.github.qnctx.suisui_youyue"
AUTHORITY = PACKAGE + ".tones"
RECORD = "DemoBirthday"
ADB = ["adb", "-e"]


def run(*args, binary=False):
    return subprocess.check_output(ADB + list(args), timeout=40, text=not binary)


def window():
    run("shell", "uiautomator", "dump", "/data/local/tmp/suisui-ui.xml")
    xml = run("exec-out", "cat", "/data/local/tmp/suisui-ui.xml")
    return [node.attrib for node in ElementTree.fromstring(xml).iter("node")]


def labels(node):
    return (node["text"] + "\n" + node["content-desc"]).strip().splitlines()


def locate(label=None, predicate=None, scroll=False):
    for attempt in range(7):
        nodes = window()
        for node in nodes:
            if (label in labels(node) if label else predicate(node)):
                return node
        if scroll and attempt % 2 == 1:
            width, height = display_size()
            run("shell", "input", "swipe", str(width // 2), str(height * 3 // 4),
                str(width // 2), str(height // 3), "300")
        time.sleep(0.25)
    raise AssertionError(f"Missing {label or predicate}. Visible labels: {[v for n in nodes for v in labels(n)]}")


def display_size():
    width, height = re.findall(r"(\d+)x(\d+)", run("shell", "wm", "size"))[-1]
    return int(width), int(height)


def tap(label=None, predicate=None, scroll=False):
    node = locate(label, predicate, scroll)
    left, top, right, bottom = map(int, re.findall(r"\d+", node["bounds"]))
    run("shell", "input", "tap", str((left + right) // 2), str((top + bottom) // 2))
    time.sleep(0.4)


def sound_files():
    out = run("shell", "run-as", PACKAGE, "ls", "files/notification_tones")
    return set(out.splitlines())


def require_channel(filename):
    state = run("shell", "dumpsys", "notification", "--noredact")
    channel = "annual_sound_" + Path(filename).stem
    uri = f"content://{AUTHORITY}/sounds/{filename}"
    assert any(channel in row and uri in row for row in state.splitlines()), (channel, uri)
    return channel, uri


def wave_info(filename):
    data = run("exec-out", "run-as", PACKAGE, "cat",
               "files/notification_tones/" + filename, binary=True)
    with wave.open(BytesIO(data)) as audio:
        assert audio.getnchannels() == 1 and audio.getsampwidth() == 2
        return audio.getnframes() / audio.getframerate()


def long_fixture(path):
    with wave.open("assets/tones/berry_bell.wav") as source:
        settings = source.getparams()
        samples = source.readframes(source.getnframes())
    with wave.open(str(path), "wb") as destination:
        destination.setparams(settings)
        destination.writeframes(samples * 23)


def latest_added(previous):
    added = sound_files() - previous
    assert len(added) == 1, added
    return added.pop()


def document_from_downloads(name):
    nodes = window()
    if any(name in labels(node) for node in nodes):
        tap(name)
        return
    tap(predicate=lambda node: node["content-desc"] in ("Show roots", "Open navigation drawer")
        or node["content-desc"].startswith("Show roots"))
    tap("Downloads")
    tap(name)


def main():
    run("emu", "avd", "name")
    run("install", "-r", "build/app/outputs/flutter-apk/app-debug.apk")
    for permission in ("POST_NOTIFICATIONS", "RECORD_AUDIO"):
        run("shell", "pm", "grant", PACKAGE, "android.permission." + permission)
    run("shell", "am", "start", "-W", "-n", PACKAGE + "/.MainActivity")

    tap("新增日子")
    tap(predicate=lambda node: node["class"].endswith("EditText"))
    run("shell", "input", "text", RECORD)
    run("shell", "input", "keyevent", "66")
    tap("日期")
    tap("确定日期", scroll=True)
    tap("铃声")
    tap("草莓叮咚")
    tap("保存", scroll=True)
    locate(RECORD)
    assert abs(wave_info("berry_bell.wav") - 1.55) < 0.01
    print("Built-in WAV installed and channel created", require_channel("berry_bell.wav"), flush=True)

    tap(RECORD)
    tap("编辑")
    tap("铃声")
    tap("录一段声音")
    tap("开始录音")
    time.sleep(2)
    tap("结束录音")
    locate("剪辑铃声")
    previous = sound_files()
    tap("保存并选用", scroll=True)
    locate("我的录音")
    recorded = latest_added(previous)
    assert 0.2 <= wave_info(recorded) <= 29.001
    tap("保存", scroll=True)
    locate("日子详情")
    print("Microphone recording converted and assigned", require_channel(recorded), flush=True)

    with tempfile.TemporaryDirectory() as temporary:
        name = "suisui-cut-source.wav"
        fixture = Path(temporary) / name
        long_fixture(fixture)
        destination = "/sdcard/Download/" + name
        run("push", str(fixture), destination)
        run("shell", "am", "broadcast", "-a", "android.intent.action.MEDIA_SCANNER_SCAN_FILE",
            "-d", "file://" + destination)
        tap("编辑")
        tap("铃声")
        tap("从文件导入")
        document_from_downloads(name)
        locate("剪辑铃声")
        locate("已选 0:29.0 · 最长 29 秒")
        previous = sound_files()
        tap("保存并选用", scroll=True)
        locate("suisui-cut-source")
        imported = latest_added(previous)
        length = wave_info(imported)
        assert abs(length - 29.0) < 0.05, length
        tap("保存", scroll=True)
        locate("日子详情")
        channel, uri = require_channel(imported)
        print("Imported 35-second file converted to 29-second WAV", channel, uri, flush=True)

    run("shell", "am", "force-stop", PACKAGE)
    run("shell", "am", "start", "-W", "-n", PACKAGE + "/.MainActivity")
    tap(RECORD)
    locate("suisui-cut-source")
    assert imported in sound_files()
    require_channel(imported)
    print(json.dumps({"builtin": True, "recorded": True, "importedSeconds": length,
                      "survivedProcessRestart": True}), flush=True)


if __name__ == "__main__":
    main()
