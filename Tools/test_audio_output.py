#!/usr/bin/env python3
"""Build/run silent CoreAudio integration tests on the current output device."""
import pathlib
import platform
import subprocess
import sys

root = pathlib.Path(__file__).resolve().parents[1]
binary = root / "build/AudioOutputTests"
binary.parent.mkdir(exist_ok=True)
compiler = subprocess.check_output(["xcrun", "--find", "swiftc"], text=True).strip()
sdk = subprocess.check_output(["xcrun", "--show-sdk-path"], text=True).strip()
subprocess.run([
    compiler, "-swift-version", "5", "-parse-as-library",
    "-target", f"{platform.machine()}-apple-macosx13.0", "-sdk", sdk,
    "-import-objc-header", str(root / "QuietKeys/Support/QuietKeys-Bridging-Header.h"),
    str(root / "QuietKeys/Profiles/ProfileManager.swift"),
    str(root / "QuietKeys/Audio/SampleBuffer.swift"),
    str(root / "QuietKeys/Audio/AudioEngine.swift"),
    str(root / "Tests/AudioOutputTests.swift"), "-o", str(binary),
], check=True)
if "--build-only" not in sys.argv:
    subprocess.run([str(binary)], check=True)
