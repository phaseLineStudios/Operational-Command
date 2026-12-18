"""Build piper.exe (the game's Piper, see piper_stream.py) for this platform.

    python -m venv .venv && .venv/Scripts/pip install -r requirements.txt
    .venv/Scripts/python build.py

Writes src/third_party/piper/<platform>/piper(.exe).
"""

import shutil
import sys
from pathlib import Path

import PyInstaller.__main__

HERE = Path(__file__).parent
PLATFORM = {"win32": "win64", "linux": "linux", "darwin": "macos"}[sys.platform]
OUT = HERE.parent.parent / "src" / "third_party" / "piper" / PLATFORM
WORK = HERE / "build"

PyInstaller.__main__.run([
    str(HERE / "piper_stream.py"),
    "--onefile",
    "--name", "piper",
    "--collect-data", "piper_tts",
    "--collect-binaries", "onnxruntime",
    "--distpath", str(OUT),
    "--workpath", str(WORK),
    "--specpath", str(WORK),
    "--noconfirm",
])
shutil.rmtree(WORK, ignore_errors=True)
