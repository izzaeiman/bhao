"""Run the project with one command.

    python start.py           the price server, and the app as a website if Flutter is installed
    python start.py phone     the price server, and the app on a connected phone or emulator

Needs Python 3.12 or newer, and Flutter (https://docs.flutter.dev/get-started/install) for the app.
"""

import hashlib
import os
import shutil
import socket
import subprocess
import sys
import threading
import time
import urllib.error
import urllib.request
import webbrowser
from pathlib import Path

ROOT = Path(__file__).resolve().parent
API, APP = ROOT / "api", ROOT / "app"
VENV = API / ".venv"
PYTHON = VENV / ("Scripts/python.exe" if os.name == "nt" else "bin/python")
PORT = os.getenv("PORT", "8000")


def run(*command, cwd: Path) -> None:
    if subprocess.run([str(c) for c in command], cwd=cwd).returncode:
        sys.exit("\nThat step failed. The message above says why.")


def when_changed(name: str, files: list[Path], action, force: bool = False) -> None:
    """Run the action only if one of the files is different from the last successful run."""
    digest = hashlib.sha256(b"".join(f.read_bytes() for f in sorted(files))).hexdigest()
    stamp = VENV / f"{name}.stamp"
    if force or not stamp.exists() or stamp.read_text() != digest:
        action()
        stamp.write_text(digest)


def install_python_packages() -> None:
    print("Installing Python packages...")
    pip = [PYTHON, "-m", "pip", "install", "--quiet", "--disable-pip-version-check"]
    run(*pip, "-r", "requirements.txt", cwd=API)


def build_website(flutter: str) -> None:
    print("Building the app as a website...")
    run(flutter, "pub", "get", cwd=APP)
    run(flutter, "build", "web", "--release", cwd=APP)


def add_phone_folders(flutter: str) -> None:
    """Flutter generates the Android and iOS folders, so they are not kept in the repository."""
    if (APP / "android").is_dir():
        return
    print("Creating the Android and iOS projects...")
    run(flutter, "create", "--platforms=android,ios", "--org=pk.bhao", ".", cwd=APP)
    # Flutter adds a sample test for its sample app, which does not fit this one.
    (APP / "test" / "widget_test.dart").unlink(missing_ok=True)
    # Without this, a released Android app cannot reach the price server.
    manifest = APP / "android" / "app" / "src" / "main" / "AndroidManifest.xml"
    text = manifest.read_text(encoding="utf-8")
    permission = '<uses-permission android:name="android.permission.INTERNET"/>'
    if permission not in text:
        text = text.replace("<application", f"{permission}\n    <application", 1)
        manifest.write_text(text, encoding="utf-8")


def network_address() -> str:
    """This computer's address on the local network, which is how a phone finds it."""
    with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as s:
        try:
            s.connect(("192.0.2.1", 9))  # nothing is sent; this only picks the right network card
            return s.getsockname()[0]
        except OSError:
            return "127.0.0.1"


def wait_for_server() -> bool:
    for _ in range(120):
        try:
            urllib.request.urlopen(f"http://127.0.0.1:{PORT}/api/health", timeout=2)
            return True
        except (urllib.error.URLError, OSError):
            time.sleep(0.5)
    return False


def main() -> None:
    if sys.version_info < (3, 12):  # noqa: UP036
        sys.exit("This needs Python 3.12 or newer: https://www.python.org/downloads/")
    phone = sys.argv[1:] == ["phone"]
    if sys.argv[1:] and not phone:
        sys.exit(__doc__)
    flutter = shutil.which("flutter")
    if phone and not flutter:
        sys.exit("The phone app needs Flutter: https://docs.flutter.dev/get-started/install")

    if not PYTHON.exists():
        print("Creating a Python environment...")
        run(sys.executable, "-m", "venv", VENV, cwd=API)
    when_changed("python", [API / "requirements.txt"], install_python_packages)

    website = APP / "build" / "web"
    if flutter and not phone:
        files = [f for d in ("lib", "web", "assets") for f in (APP / d).rglob("*") if f.is_file()]
        files.append(APP / "pubspec.yaml")
        missing = not website.is_dir()
        when_changed("website", files, lambda: build_website(flutter), force=missing)

    # A phone reaches the server over Wi-Fi. Otherwise only this computer can.
    host = "0.0.0.0" if phone else "127.0.0.1"
    server = [str(PYTHON), "-m", "uvicorn", "app.main:app", "--host", host, "--port", PORT]
    try:
        if phone:
            add_phone_folders(flutter)
            running = subprocess.Popen(server, cwd=API)
            try:
                if wait_for_server():
                    address = f"http://{network_address()}:{PORT}"
                    run(flutter, "run", f"--dart-define=API_URL={address}", cwd=APP)
            finally:
                running.terminate()
            return
        page = f"http://localhost:{PORT}" + ("" if website.is_dir() else "/docs")
        if not website.is_dir():
            print("\nFlutter was not found, so only the price server will run.")
        print(f"\nOpen {page}   (press Ctrl+C to stop)\n")
        opener = threading.Thread(
            target=lambda: wait_for_server() and webbrowser.open(page), daemon=True
        )
        opener.start()
        sys.exit(subprocess.run(server, cwd=API).returncode)
    except KeyboardInterrupt:
        print("\nStopped.")


if __name__ == "__main__":
    main()
