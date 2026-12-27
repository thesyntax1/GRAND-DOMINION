#!/usr/bin/env bash
# Install Godot 4.8 for this project without committing the engine binary.
set -euo pipefail

root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
bin_dir="$root/.local/bin"
binary="$bin_dir/godot"
version="4.8-stable"
release_zip="Godot_v4.8-stable_linux.x86_64.zip"
release_sha256="df6cc1aa1dab73ae61bfe9607a4cbcd8e9d8312f1c2792bc7234c2c3bb3b8893"
source_sha256="74132e9628bb6ca0875109f10db5ac919b7e458b35d532f09e26a3194146021d"

if [[ "$(uname -s)" != Linux || "$(uname -m)" != x86_64 ]]; then
  echo "Bu kurulum betiği yalnızca Linux x86_64 içindir. Diğer sistemler için README.md dosyasına bakın." >&2
  exit 1
fi
if ! command -v curl >/dev/null || ! command -v sha256sum >/dev/null; then
  echo "Kurulum için curl ve sha256sum gerekir." >&2
  exit 1
fi

mkdir -p -- "$bin_dir"
if [[ "${GODOT_FORCE_SOURCE:-0}" != 1 && -x "$binary" ]] && "$binary" --version 2>/dev/null | grep -q '^4\.8\.'; then
  echo "Godot zaten kurulu: $binary"
  "$binary" --version
  exit 0
fi

tmp="$(mktemp -d)"
trap 'rm -rf -- "$tmp"' EXIT

if [[ "${GODOT_FORCE_SOURCE:-0}" != 1 ]]; then
  echo "Resmî Godot $version paketini indiriyorum..."
  if curl -fLsS --connect-timeout 10 --max-time 240 \
      "https://github.com/godotengine/godot/releases/download/$version/$release_zip" \
      -o "$tmp/godot.zip"; then
    # A successful download with the wrong digest must not be executed or silently replaced.
    echo "$release_sha256  $tmp/godot.zip" | sha256sum -c -
    command -v unzip >/dev/null || { echo "ZIP paketini açmak için unzip gerekir." >&2; exit 1; }
    unzip -p "$tmp/godot.zip" "Godot_v4.8-stable_linux.x86_64" > "$bin_dir/.godot.new"
    chmod 755 "$bin_dir/.godot.new"
    mv -f -- "$bin_dir/.godot.new" "$binary"
    "$binary" --version
    exit 0
  fi
  echo "Resmî paket bu ağdan indirilemedi; resmî kaynak kodundan derlenecek." >&2
fi

for tool in python3 g++ tar; do
  command -v "$tool" >/dev/null || { echo "Kaynak derlemesi için $tool gerekir." >&2; exit 1; }
done

jobs="${GODOT_JOBS:-2}"
if [[ ! "$jobs" =~ ^[1-9][0-9]*$ ]]; then
  echo "GODOT_JOBS pozitif bir tam sayı olmalıdır." >&2
  exit 1
fi

echo "Godot $version kaynak kodunu indiriyorum (derleme biraz sürebilir)..."
curl -fLsS --connect-timeout 15 --max-time 240 \
  "https://codeload.github.com/godotengine/godot/tar.gz/refs/tags/$version" \
  -o "$tmp/source.tar.gz"
echo "$source_sha256  $tmp/source.tar.gz" | sha256sum -c -
mkdir -p "$tmp/source"
tar -xzf "$tmp/source.tar.gz" -C "$tmp/source" --strip-components=1
python3 -m venv "$tmp/venv"
"$tmp/venv/bin/python" -m pip --disable-pip-version-check install 'scons==4.11.1' 'zstandard==0.26.0'

# Huge generated documentation-translation arrays exceed modest CI RAM limits.
# This does not remove the English class reference or editor UI translations.
find "$tmp/source/doc/translations" -maxdepth 1 -type f -name '*.po' -delete

# The bundled libraries and linuxbsd_headers allow building without system -dev packages.
# On minimal containers, SCons still requires a pkg-config version probe.
if ! command -v pkg-config >/dev/null; then
  mkdir -p "$tmp/build-tools"
  cat > "$tmp/build-tools/pkg-config" <<'PKGCONFIG'
#!/bin/sh
case "$1" in
  --version) printf '0.0\n'; exit 0 ;;
  --exists) exit 1 ;;
  *) echo 'Unsupported pkg-config request in bundled-dependency build' >&2; exit 1 ;;
esac
PKGCONFIG
  chmod 755 "$tmp/build-tools/pkg-config"
  export PATH="$tmp/build-tools:$PATH"
fi

"$tmp/venv/bin/scons" -C "$tmp/source" -j "$jobs" \
  platform=linuxbsd target=editor \
  x11=yes wayland=no sdl=no accesskit=no \
  vulkan=no rendering_device=no opengl3=yes use_sowrap=yes progress=no

install -m 755 "$tmp/source/bin/godot.linuxbsd.editor.x86_64" "$bin_dir/.godot.new"
mv -f -- "$bin_dir/.godot.new" "$binary"
"$binary" --version
printf 'Godot konumu: %s\n' "$binary"
