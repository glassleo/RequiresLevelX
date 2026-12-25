"""Build the installable addon ZIP from the TOC version and only runtime files."""
from pathlib import Path
import re
from zipfile import ZIP_DEFLATED, ZipFile

ROOT = Path(__file__).resolve().parents[1]
ADDON = ROOT / "!RequiresLevelX"
TOC = ADDON / "!RequiresLevelX.toc"
VERSION = re.search(r"^## Version:\s*(\d+\.\d+\.\d+)\s*$", TOC.read_text(), re.M).group(1)
output = ROOT / "dist" / f"RequiresLevelX-{VERSION}.zip"
output.parent.mkdir(exist_ok=True)
with ZipFile(output, "w", ZIP_DEFLATED) as archive:
    for file in sorted(ADDON.iterdir()):
        if file.is_file() and file.suffix in (".lua", ".toc"):
            archive.write(file, file.relative_to(ROOT))
    archive.write(ROOT / "LICENSE", "!RequiresLevelX/LICENSE")
print(output)
