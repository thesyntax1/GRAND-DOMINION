#!/usr/bin/env bash
# Build a small Windows one-click launcher ZIP using the local Godot editor.
# The launcher downloads the verified official Windows runtime on first use.
set -euo pipefail

root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
godot="${GODOT_BIN:-$root/.local/bin/godot}"
if [[ ! -x "$godot" || "$("$godot" --headless --version)" != 4.8.* ]]; then
  echo 'Godot 4.8 bulunamadı. Önce ./scripts/install-godot.sh çalıştırın.' >&2
  exit 1
fi

stage="$root/build/windows-launcher"
mkdir -p -- "$stage/Licenses" "$root/downloads"
# Ignored build/ can hold scratch .gd files with duplicate class_name values;
# do not let them enter the global script registry for the exported PCK.
touch -- "$root/build/.gdignore"
"$godot" --headless --path "$root" --import >"$stage/import.log" 2>&1
"$godot" --headless --path "$root" --export-pack 'Windows Desktop' "$stage/GRAND-DOMINION.pck" >"$stage/export.log" 2>&1
(cd "$stage" && "$godot" --headless --verbose --main-pack GRAND-DOMINION.pck --quit-after 8 >pack-smoke.log 2>&1)
if grep -E 'ERROR:|SCRIPT ERROR:|Parse Error:' "$stage"/{import,export,pack-smoke}.log; then
  echo 'Paket oluşturulurken Godot hata kaydı üretti.' >&2
  exit 1
fi
if ! grep -q 'res://scripts/ui/main.gdc' "$stage/pack-smoke.log"; then
  echo 'Dışa aktarılan paket ana sahneyi yüklemedi.' >&2
  exit 1
fi
# Menu smoke opens only the default scenario. Verify the actual PCK contents
# for both campaigns, atlases, city markets and sea graphs against this checkout.
python3 - "$stage/GRAND-DOMINION.pck" "$root" <<'PY'
import json
from pathlib import Path
import struct
import sys

packed = Path(sys.argv[1]).read_bytes()
root = Path(sys.argv[2])
assert packed[:4] == b'GDPC', 'Expected Godot 4 PCK'
file_base = struct.unpack_from('<Q', packed, 24)[0]
for resource in ('data/naval/western_eurasia_1444.json',
                 'data/naval/marmara_source_1444.json',
                 'data/scenarios/1444.json',
                 'data/scenarios/1444_cities.json',
                 'data/scenarios/marmara_1444.json',
                 'data/scenarios/marmara_1444_cities.json',
                 'data/maps/atlas_1444.json',
                 'data/maps/atlas_marmara_1444.json'):
    name = resource.encode('utf-8')
    name += b'\0' * (-len(name) % 4)  # Godot pads pack-index paths to 4 bytes.
    entry = struct.pack('<I', len(name)) + name
    index = packed.rfind(entry)
    assert index >= 0, f'PCK index is missing {resource}'
    offset, length = struct.unpack_from('<QQ', packed, index + len(entry))
    start = file_base + offset
    assert 0 < length < 2_000_000 and start + length <= len(packed), resource
    archived = json.loads(packed[start:start + length])
    assert archived == json.loads((root / resource).read_text()), f'Stale PCK resource: {resource}'
    print('Packed JSON matches source:', resource)
PY

cp -- "$root/scripts/windows-bootstrap.ps1" "$stage/windows-bootstrap.ps1"
cp -- "$root/docs/WINDOWS-LAUNCHER.txt" "$stage/READ-ME.txt"
cp -- "$root/assets/licenses/godot/LICENSE.txt" "$stage/Licenses/Godot-LICENSE.txt"
cp -- "$root/assets/licenses/godot/COPYRIGHT.txt" "$stage/Licenses/Godot-COPYRIGHT.txt"
cp -- "$root/assets/fonts/Cinzel-OFL.txt" "$stage/Licenses/Cinzel-OFL.txt"
cp -- "$root/assets/fonts/Manrope-OFL.txt" "$stage/Licenses/Manrope-OFL.txt"
cp -- "$root/tools/source/README.md" "$stage/Licenses/Map-sources.md"
cp -- "$root/tools/historical/README.md" "$stage/Licenses/Historical-map-sources.md"
python3 - "$root" "$stage" <<'PY'
from pathlib import Path
import sys

root, stage = map(Path, sys.argv[1:])
for name in ('KUR-VE-OYNA.cmd', 'OYNA.cmd'):
    text = (root / 'scripts' / name).read_text()
    (stage / name).write_bytes(text.replace('\r\n', '\n').replace('\n', '\r\n').encode('ascii'))
PY
(
  cd "$stage"
  sha256sum GRAND-DOMINION.pck > GRAND-DOMINION.pck.sha256
  rm -f -- "$root/downloads/GRAND-DOMINION-win64-launcher.zip"
  zip -X -q -9 -r "$root/downloads/GRAND-DOMINION-win64-launcher.zip" \
    GRAND-DOMINION.pck GRAND-DOMINION.pck.sha256 KUR-VE-OYNA.cmd OYNA.cmd \
    windows-bootstrap.ps1 READ-ME.txt Licenses
)
(
  cd "$root/downloads"
  sha256sum GRAND-DOMINION-win64-launcher.zip > GRAND-DOMINION-win64-launcher.zip.sha256
)
ls -lh "$root/downloads/GRAND-DOMINION-win64-launcher.zip"
cat "$root/downloads/GRAND-DOMINION-win64-launcher.zip.sha256"
