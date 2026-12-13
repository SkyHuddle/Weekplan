"""Wait for both CoreSimulator and Xcode to advertise the selected test phone."""
import json
import subprocess
import sys
import time


def ready(device, timeout=180):
    deadline = time.monotonic() + timeout

    def read(*command):
        return subprocess.check_output(
            command, text=True, stderr=subprocess.STDOUT,
            timeout=max(1, deadline - time.monotonic())
        )

    while time.monotonic() < deadline:
        try:
            listing = json.loads(read("xcrun", "simctl", "list", "devices", "available", "-j"))
            phone = next((d for group in listing["devices"].values()
                          for d in group if d["udid"] == device), {})
            state = phone.get("state", "Unavailable")
            print(time.strftime("%H:%M:%S"), device, state, flush=True)
            if state == "Booted":
                destinations = read("xcodebuild", "-project", "Weekplan.xcodeproj",
                                    "-scheme", "Weekplan-CI", "-showdestinations")
                available = destinations.split("Ineligible destinations", 1)[0]
                for line in available.splitlines():
                    if device in line and "iOS Simulator" in line:
                        print(line, flush=True)
                        return True
                print(destinations, flush=True)
        except (subprocess.CalledProcessError, subprocess.TimeoutExpired, json.JSONDecodeError) as error:
            print(error, flush=True)
        time.sleep(min(8, max(0, deadline - time.monotonic())))
    return False


if __name__ == "__main__":
    if not ready(sys.argv[1]):
        sys.exit(f"Xcode did not expose the booted phone {sys.argv[1]} within 180 seconds.")
