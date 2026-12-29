#!/usr/bin/env python3
"""Package the launcher and illustrated guide as one customer download."""

from pathlib import Path
from stat import S_IFREG
from zipfile import ZIP_DEFLATED, ZipFile, ZipInfo


ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / "output" / "Autodarts-NUC-met-handleiding.zip"
FILES = [
    (ROOT / "output" / "pdf" / "1-Handleiding-Autodarts-NUC.pdf", 0o644),
    (ROOT / "Start-Autodarts-NUC.desktop", 0o755),
]


def main():
    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    with ZipFile(OUTPUT, "w") as archive:
        for path, permissions in FILES:
            data = path.read_bytes()
            info = ZipInfo(path.name)
            info.create_system = 3
            info.external_attr = (S_IFREG | permissions) << 16
            info.compress_type = ZIP_DEFLATED
            archive.writestr(info, data)
    with ZipFile(OUTPUT) as archive:
        assert archive.testzip() is None
        assert archive.namelist() == [path.name for path, _ in FILES]
    print(OUTPUT)


if __name__ == "__main__":
    main()
