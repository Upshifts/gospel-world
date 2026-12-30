"""Installs the release build on an emulator and uses it the way a person would. Screens go to shots/."""
import glob, os, re, subprocess, sys, time

PKG = "org.upshifts.gospelworld"
os.makedirs("shots", exist_ok=True)
bad = []


def sh(*a, check=False):
    r = subprocess.run(a, capture_output=True, text=True)
    if check and r.returncode:
        print(r.stdout, r.stderr); sys.exit(1)
    return r.stdout + r.stderr


def adb(cmd):
    return sh("adb", "shell", cmd)


def alive():
    if "device" not in sh("adb", "get-state").split():
        print("STOPPED: the emulator itself went away", flush=True); sys.exit(2)


def shot(name):
    alive()
    with open(f"shots/{name}.png", "wb") as f:
        f.write(subprocess.run(["adb", "exec-out", "screencap", "-p"], capture_output=True).stdout)


def screen():
    adb("uiautomator dump /sdcard/ui.xml")
    return adb("cat /sdcard/ui.xml")


def clear_messages():
    """The emulator's own home screen sometimes freezes and puts a message over everything."""
    at = spot(adb("cat /sdcard/ui.xml"), "^ ?Wait ?$")
    if at:
        adb(f"input tap {at[0]} {at[1]}"); time.sleep(1)


def spot(xml, words):
    for node in re.findall(r"<node [^>]*>", xml):
        label = " ".join(re.findall(r'(?:text|content-desc)="([^"]*)"', node)).strip()
        if re.search(words, label):
            x1, y1, x2, y2 = map(int, re.search(r'bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', node).groups())
            if x2 > x1 and y2 > y1:
                return (x1 + x2) // 2, (y1 + y2) // 2


def wait(words, seconds=40):
    end = time.time() + seconds
    while time.time() < end:
        at = spot(screen(), words)
        if at:
            return at
        clear_messages()
        time.sleep(1)


def tap(words, seconds=40):
    at = wait(words, seconds)
    if at:
        adb(f"input tap {at[0]} {at[1]}")
        time.sleep(1.5)
    return at


def hold(words):
    at = wait(words)
    if at:
        adb(f"input swipe {at[0]} {at[1]} {at[0]} {at[1]} 900"); time.sleep(1)


def check(name, ok, more=""):
    print(("PASS " if ok else "FAIL ") + name, more, flush=True)
    if not ok:
        bad.append(name); shot("fail-" + re.sub(r"\W+", "-", name)); open("shots/fail.xml", "w").write(screen())


def playing():
    d = adb("dumpsys media_session")
    i = d.find(PKG)
    m = re.search(r"state=PlaybackState \{state=(\w+)(?:\((\d+)\))?.*?position=(\d+)", d[i:], re.S)
    t = re.search(r"description=(.*)", d[i:])
    return (m and (m[1] == "PLAYING" or m[1] == "3" or m[2] == "3"), t and t[1].strip())


def scan():
    adb("content call --uri content://media --method scan_volume --arg external_primary"); time.sleep(3)


home = os.path.expanduser("~")
tools = sorted(glob.glob(os.environ["ANDROID_HOME"] + "/build-tools/*/"))[-1]
key = home + "/test.jks"
sh("keytool", "-genkeypair", "-keystore", key, "-storepass", "testtest", "-alias", "t", "-keyalg", "RSA", "-dname", "CN=test", check=True)
sh(tools + "zipalign", "-f", "-p", "4", "android/app/build/outputs/apk/release/app-release-unsigned.apk", "test.apk", check=True)
sh(tools + "apksigner", "sign", "--ks", key, "--ks-pass", "pass:testtest", "test.apk", check=True)
adb("settings put global hide_error_dialogs 1"); time.sleep(45)  # let the emulator settle after starting
adb("mkdir -p /sdcard/Music /sdcard/Download")
for f in ("one.mp3", "two.mp3", "too-short.mp3"):
    sh("adb", "push", "songs/" + f, "/sdcard/Music/", check=True)
sh("adb", "push", "songs/TEST HYMN FOUR - MIN. FILE NAME.mp3", "/sdcard/Download/", check=True)
scan()
sh("adb", "install", "-r", "test.apk", check=True)
adb("logcat -c")
live = subprocess.Popen(["adb", "logcat"], stdout=open("shots/live.txt", "w"))
adb(f"monkey -p {PKG} -c android.intent.category.LAUNCHER 1")

if os.environ.get("OLD_PHONE"):  # this image's WebView has never been updated
    check("explains the update an old phone needs", bool(wait("(?i)update now", 40))); shot("1-old-phone"); sys.exit(bool(bad))
check("asks for the music by itself", bool(wait(r"^Allow$|Allow", 60))); shot("1-first-open")
tap(r"^Allow ?$")
check("songs appear by themselves", bool(wait("Demo Singer", 40))); time.sleep(3); shot("2-home")
for name in ("Morning", "Sinai", "New Jerusalem"):
    tap("^Themes"); ok = tap("^" + name); time.sleep(1)
    if name == "Sinai": shot("2-themes")
    tap("^Done"); time.sleep(1); shot("2-" + name.replace(" ", "-")); check("theme: " + name, bool(ok))
tap("^Search"); tap("^Songs, artists or albums$|artists or albums"); adb("input text balm"); time.sleep(3); adb("input keyevent 111"); time.sleep(1); shot("3-search")
tap("There Is a Balm in Gilead"); time.sleep(7)
ok, what = playing(); check("plays a published song", ok and "Balm" in (what or ""), what); shot("3-published")
adb("cmd media_session dispatch pause")
tap("^Library")
ui = screen(); shot("3-library")
check("all songs, long enough to be music", all(re.search(x, ui) for x in ("Test Song With Photo", "Test Song Two", "Test Hymn Four")) and "too-short" not in ui.lower())
check("artist worked out from the file name", "Min. File Name" in ui)
tap("Test Song Two"); time.sleep(3)  # first of three, so there is always a next one
ok, what = playing(); check("plays", ok, what); shot("4-playing")
# The screen can only be read while nothing on it moves, so pause to find the button.
adb("cmd media_session dispatch pause"); tap("^Open player"); adb("cmd media_session dispatch play"); time.sleep(2); shot("5-player")
adb("cmd statusbar expand-notifications"); time.sleep(2); shot("6-controls"); adb("cmd statusbar collapse"); time.sleep(1)
adb("input keyevent KEYCODE_HOME"); time.sleep(2)
ok, what = playing(); check("keeps playing outside the app", ok, what)
adb("input keyevent KEYCODE_SLEEP"); time.sleep(38)
ok2, next_ = playing(); check("moves to the next song with the screen off", ok2 and next_ != what, next_)
adb("input keyevent KEYCODE_WAKEUP"); time.sleep(1); shot("7-lock-screen"); adb("wm dismiss-keyguard"); time.sleep(1)
adb("cmd media_session dispatch pause"); time.sleep(1); check("pauses from outside", not playing()[0])
adb("cmd media_session dispatch play"); time.sleep(1); check("resumes from outside", playing()[0])
adb("cmd media_session dispatch pause"); adb(f"monkey -p {PKG} -c android.intent.category.LAUNCHER 1"); time.sleep(4)
tap("^Close player", 5); tap("^Library", 5); tap("^Newest", 5)
sh("adb", "push", "songs/later.mp3", "/sdcard/Download/", check=True); scan()
if not wait("On this phone|By artist", 3): adb("input keyevent KEYCODE_BACK"); time.sleep(1)
check("a new download shows up by itself", bool(wait("(?i)later", 25))); shot("8-new-song")
hold("^later"); shot("8-hold"); tap("^Edit$"); tap("^Title|^later$"); adb("input keyevent 123 67 67 67 67 67 67 67 67"); adb("input text Renamed"); shot("8-edit"); adb("input keyevent 66"); time.sleep(2)
check("a song can be renamed", bool(wait("^Renamed", 15)))
hold("^Renamed"); tap("^Test Hymn Four"); shot("8-pick"); tap("^Delete$"); time.sleep(2); shot("8-ask"); tap("^Allow$|^Delete$"); time.sleep(4); shot("8-deleted")
ui = screen(); check("deleted songs leave the list", "Renamed" not in ui and "Test Hymn Four" not in ui and "Test Song Two" in ui)
check("deleted songs leave the phone", "later" not in adb("ls /sdcard/Download") and "HYMN" not in adb("ls /sdcard/Download") and "two.mp3" in adb("ls /sdcard/Music"))
adb(f"am force-stop {PKG}"); adb("svc wifi disable"); adb("svc data disable"); time.sleep(3)
adb(f"monkey -p {PKG} -c android.intent.category.LAUNCHER 1")
check("opens without internet", bool(wait("Demo Singer", 40))); shot("9-offline")
adb(f"pm clear {PKG}"); adb(f"pm grant {PKG} android.permission.READ_MEDIA_AUDIO"); adb(f"pm grant {PKG} android.permission.READ_EXTERNAL_STORAGE"); adb(f"monkey -p {PKG} -c android.intent.category.LAUNCHER 1")
check("first start without internet", bool(wait("Demo Singer", 40))); shot("10-first-offline")
log = adb("logcat -d -t 4000")
open("shots/log.txt", "w").write(log)
check("no crashes", not re.search("Process: " + PKG, log))
print("FAILED: " + ", ".join(bad) if bad else "ALL PASSED")
sys.exit(bool(bad))
