"""Exercise the Android sound flow against a disposable emulator and a debug APK."""

from io import BytesIO
from pathlib import Path
from datetime import datetime, timezone
import json
import re
import shlex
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
    return {entry for entry in out.splitlines() if entry.endswith(".wav")}


def require_alarm(filename):
    state = run("exec-out", "run-as", PACKAGE, "cat", "shared_prefs/scheduled_notifications.xml")
    saved = ElementTree.fromstring(state).find("./string[@name='scheduled_notifications']")
    assert saved is not None and saved.text, state
    alarms = json.loads(saved.text)
    prepared = 'long29_v1_' + filename
    uri = f"content://{AUTHORITY}/sounds/{prepared}"
    matches = [alarm for alarm in alarms if alarm.get("sound") == uri]
    assert matches, uri
    channel = matches[0]['channelId']
    assert channel.startswith('annual_long29_v1_'), channel
    assert abs(wave_info(prepared) - 29.0) < 0.002, prepared
    return channel, uri, matches[0]


def move_clock(hour, minute, second):
    now = datetime(2027, 1, 15, hour, minute, second, tzinfo=timezone.utc)
    stamp = int(now.timestamp())
    run("shell", "cmd", "alarm", "set-time", str(stamp * 1000))
    actual = int(run("shell", "date", "+%s").strip())
    assert abs(stamp - actual) <= 12, (stamp, actual)


def require_background_delivery(channel, uri, scheduled):
    # Deliver the same cached payload through the real alarm receiver. Android
    # can defer inexact alarms, so their delivery time is verified separately.
    run("root")
    run("wait-for-device")
    assert run("shell", "id", "-u").strip() == "0", "Emulator root is required for the private receiver"
    run("shell", "input", "keyevent", "3")
    run("shell", "input", "keyevent", "223")
    component = PACKAGE + "/com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver"
    payload = shlex.quote(json.dumps(scheduled, separators=(",", ":")))
    print(run("shell", f"am broadcast -n {component} --es notificationDetails {payload}"), flush=True)
    for _ in range(12):
        state = run("shell", "dumpsys", "notification", "--noredact")
        delivered = any(PACKAGE in row and f"channel={channel}" in row for row in state.splitlines())
        if delivered:
            matching_channels = [row for row in state.splitlines() if channel in row and "mSound=" in row]
            assert any(uri in row.replace("content://0@", "content://") for row in matching_channels), matching_channels
            print("Scheduled receiver posted the chosen sound channel while the screen was off", uri, flush=True)
            run("shell", "input", "keyevent", "224")
            return
        time.sleep(2)
    logs = run("logcat", "-d", "-s", "ScheduledNotifReceiver", "NotificationService", "AndroidRuntime")
    print("\n".join(logs.splitlines()[-40:]), flush=True)
    raise AssertionError("The expected notification was not posted on the emulator")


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


def choose_system_tone():
    tap("手机系统铃声")

    def choice(node):
        return node["package"] != PACKAGE and node["checkable"] == "true" and bool(node["text"])

    first = locate(predicate=choice)
    choices = [node["text"] for node in window() if choice(node)]
    assert len(set(choices)) >= 3, choices
    tap(predicate=lambda node: choice(node) and node["text"] == first["text"])
    tap(predicate=lambda node: node["resource-id"] == "android:id/button1")
    print("Android system picker showed multiple sounds:", choices, flush=True)


def main():
    run("emu", "avd", "name")
    run("shell", "settings", "put", "global", "auto_time", "0")
    run("shell", "settings", "put", "global", "auto_time_zone", "0")
    run("shell", "cmd", "alarm", "set-timezone", "Etc/UTC")
    move_clock(8, 45, 0)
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
    tap("提醒时间")
    tap(predicate=lambda node: node['class'].endswith('EditText') and node['text'] == '00')
    run('shell', 'input', 'keyevent', '123')
    run('shell', 'input', 'keyevent', '67')
    run('shell', 'input', 'keyevent', '67')
    run('shell', 'input', 'text', '17')
    tap('确定')
    locate('09:17')
    tap("铃声")
    tap("草莓叮咚")
    tap("保存", scroll=True)
    locate(RECORD)
    assert abs(wave_info("berry_bell.wav") - 1.55) < 0.01
    first_alarm = require_alarm('berry_bell.wav')
    scheduled_time = datetime.fromisoformat(first_alarm[2]['scheduledDateTime'])
    assert (scheduled_time.hour, scheduled_time.minute) == (9, 17), scheduled_time
    print("Custom 09:17 and 29-second built-in WAV scheduled", first_alarm[:2], flush=True)

    tap(RECORD)
    tap("编辑")
    tap("铃声")
    tap("小兔敲门", scroll=True)
    tap("保存", scroll=True)
    locate("日子详情")
    assert abs(wave_info("preset_rabbit_knock.wav") - 1.21) < 0.01
    print("New preset WAV installed and scheduled", require_alarm("preset_rabbit_knock.wav")[:2], flush=True)

    tap('编辑')
    tap('铃声')
    tap('系统默认')
    tap('保存', scroll=True)
    locate('日子详情')
    defaults = [name for name in sound_files() if name.startswith('long29_v1_system_')]
    assert len(defaults) == 1, defaults
    default_wave = defaults[0]
    assert abs(wave_info(default_wave) - 29) < 0.002
    require_alarm(default_wave.removeprefix('long29_v1_'))
    print('Default system notification sound extended to 29 seconds', default_wave, flush=True)

    tap("编辑")
    tap("铃声")
    previous = sound_files()
    choose_system_tone()
    locate("编辑日子")
    system_tone = latest_added(previous)
    assert 0.2 <= wave_info(system_tone) <= 29.001
    tap("保存", scroll=True)
    locate("日子详情")
    print("Android system picker sound converted and scheduled", require_alarm(system_tone)[:2], flush=True)

    tap("编辑")
    tap("铃声")
    tap("录一段声音")
    tap("开始录音")
    # The animated timer prevents UI Automator from declaring the app idle.
    # Exercise automatic stop at the native duration limit.
    time.sleep(30)
    locate("剪辑铃声")
    previous = sound_files()
    tap("保存并选用", scroll=True)
    locate("编辑日子")
    locate("我的录音")
    recorded = latest_added(previous)
    assert 0.2 <= wave_info(recorded) <= 29.001
    tap("保存", scroll=True)
    locate("日子详情")
    print("Microphone recording converted and scheduled", require_alarm(recorded)[:2], flush=True)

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
        locate("编辑日子")
        locate("suisui-cut-source")
        imported = latest_added(previous)
        length = wave_info(imported)
        assert abs(length - 29.0) < 0.05, length
        tap("保存", scroll=True)
        locate("日子详情")
        channel, uri, scheduled = require_alarm(imported)
        print("Imported 35-second file converted to 29-second WAV", channel, uri, flush=True)

    require_background_delivery(channel, uri, scheduled)
    run("shell", "am", "force-stop", PACKAGE)
    run("shell", "am", "start", "-W", "-n", PACKAGE + "/.MainActivity")
    tap(RECORD)
    locate("suisui-cut-source")
    assert imported in sound_files()
    require_alarm(imported)
    print(json.dumps({"customTime": "09:17", "ringSeconds": 29, "systemDefaultLong": True,
                      "builtin": True, "newPreset": True, "deviceTone": True, "recorded": True,
                      "importedSeconds": length, "survivedProcessRestart": True}), flush=True)


if __name__ == "__main__":
    main()
