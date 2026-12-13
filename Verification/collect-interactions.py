"""Combine XCTest's UUID-named attachments and check every selected test ran once."""
from collections import Counter
import json
from pathlib import Path
import re
import shutil
import sys

temp, output = map(Path, sys.argv[1:])
output.mkdir(exist_ok=True)
manifest = []
for batch in sorted(temp.glob("weekplan-tests-*-attachments")):
    index = batch / "manifest.json"
    if not index.is_file():
        continue
    manifest.extend(json.loads(index.read_text()))
    for source in batch.iterdir():
        if source == index:
            continue
        target = output / source.name
        if target.exists():
            sys.exit(f"Duplicate exported attachment: {source.name}")
        shutil.move(source, target)
(output / "manifest.json").write_text(json.dumps(manifest, indent=2))

expected = Counter((temp / "weekplan-selected-tests.txt").read_text().splitlines())
log = (temp / "weekplan-tests.log").read_text(errors="replace")
started = Counter(re.findall(r"Test Case '-\[[^\]]*WeekplanFlowTests (test\w+)\]' started\.", log))
if started != expected:
    sys.exit(f"Missing tests: {expected - started}, unexpected tests: {started - expected}")
print(f"Verified execution of all {len(expected)} selected tests.")
