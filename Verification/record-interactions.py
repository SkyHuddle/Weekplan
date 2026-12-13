"""Pass xcodebuild output through and record each motion test on the simulator.

XCTest can discard recordings of successful tests. Keep independent H.264
movies tied to XCTest start/end lines. XCTest attachments remain available
even if a runner uses a different log format or cannot start simctl recording.
"""
import os
from pathlib import Path
import re
import signal
import subprocess
import sys


def stop(process):
    if process is None:
        return
    if process.poll() is None:
        process.send_signal(signal.SIGINT)
    try:
        process.wait(timeout=12)
    except subprocess.TimeoutExpired:
        process.kill()
        process.wait()
    if process.returncode:
        print("::warning::Simulator recording stopped unexpectedly. Check XCTest attachments.", flush=True)


def main():
    device = os.environ["WEEKPLAN_SIMULATOR"]
    output = Path("motion-recordings")
    output.mkdir(exist_ok=True)
    current = None
    try:
        for line in sys.stdin:
            print(line, end="", flush=True)
            match = re.search(r"Test Case .*?\b(testM01\w+).*? (started|passed|failed|skipped)\b", line)
            if not match:
                continue
            stop(current)
            current = None
            name, status = match.groups()
            if status == "started":
                path = output / (name + ".mov")
                current = subprocess.Popen([
                    "xcrun", "simctl", "io", device, "recordVideo",
                    "--codec=h264", "--force", str(path)
                ], stdin=subprocess.DEVNULL)
    finally:
        stop(current)


if __name__ == "__main__":
    main()
