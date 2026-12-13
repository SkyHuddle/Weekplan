"""Verify and name the original XCTest recordings without recording the screen twice."""
import json
from pathlib import Path
import shutil
import sys


def complete_movie(source):
    """Look for finalized, nonempty QuickTime/MP4 atoms without reading the video payload."""
    size = source.stat().st_size
    found = set()
    with source.open("rb") as stream:
        while stream.tell() + 8 <= size:
            start = stream.tell()
            length = int.from_bytes(stream.read(4), "big")
            kind = stream.read(4)
            if length == 1:
                length = int.from_bytes(stream.read(8), "big")
            elif length == 0:
                length = size - start
            if start + length > size or start + length < stream.tell():
                return False
            if start + length > stream.tell():
                found.add(kind)
            stream.seek(start + length)
    return {b"ftyp", b"moov", b"mdat"}.issubset(found)


selected, attachments, output = map(Path, sys.argv[1:])
expected = set(selected.read_text().splitlines())
if not expected:
    sys.exit(0)

output.mkdir(exist_ok=True)
manifest = json.loads((attachments / "manifest.json").read_text())
recorded = set()
for test in manifest:
    name = test["testIdentifier"].split("/")[-1].removesuffix("()")
    if name not in expected:
        continue
    for item in test["attachments"]:
        source = attachments / item["exportedFileName"]
        if source.suffix.lower() not in (".mp4", ".mov"):
            continue
        if not complete_movie(source):
            continue
        # Keep all recordings in the attachment archive. Only duplicate the
        # named motion journeys in the smaller standalone movie artifact.
        if name.startswith("testM01"):
            shutil.copyfile(source, output / (name + source.suffix))
        recorded.add(name)
        print(f'{name}: {item["deviceName"]}, {source.name} ({source.stat().st_size} bytes)')
        break

if expected - recorded:
    sys.exit("Missing XCTest recordings: " + ", ".join(sorted(expected - recorded)))
