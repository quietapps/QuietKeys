#!/usr/bin/env python3
"""Compile and run mouse profile regression tests without XcodeGen."""
import pathlib
import platform
import subprocess

root = pathlib.Path(__file__).resolve().parents[1]
binary = root / "build/MouseProfilesTests"
binary.parent.mkdir(exist_ok=True)
compiler = subprocess.check_output(["xcrun", "--find", "swiftc"], text=True).strip()
sdk = subprocess.check_output(["xcrun", "--show-sdk-path"], text=True).strip()
subprocess.run([
    compiler, "-swift-version", "5", "-parse-as-library",
    "-target", f"{platform.machine()}-apple-macosx13.0", "-sdk", sdk,
    str(root / "QuietKeys/Profiles/ProfileManager.swift"),
    str(root / "QuietKeys/Audio/SampleBuffer.swift"),
    str(root / "Tests/MouseProfilesTests.swift"), "-o", str(binary),
], check=True)
subprocess.run([str(binary), str(root)], check=True)
