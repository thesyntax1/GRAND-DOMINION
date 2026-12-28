#!/usr/bin/env bash
# Smoke-test the installed Godot editor and the project's main scene without a display.
set -euo pipefail

root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
godot="${GODOT_BIN:-$root/.local/bin/godot}"

if [[ ! -x "$godot" ]]; then
  if [[ -z "${GODOT_BIN:-}" ]] && command -v godot4 >/dev/null; then
    godot="$(command -v godot4)"
  elif [[ -z "${GODOT_BIN:-}" ]] && command -v godot >/dev/null; then
    godot="$(command -v godot)"
  else
    echo "Godot bulunamadı. Önce ./scripts/install-godot.sh çalıştırın." >&2
    exit 1
  fi
fi

version="$("$godot" --headless --version)"
if [[ ! "$version" == 4.8.* ]]; then
  echo "Bu proje Godot 4.8 ile sınanır; bulunan sürüm: $version" >&2
  exit 1
fi
printf 'Godot: %s\n' "$version"

run_check() {
  local output
  if ! output="$("$godot" --headless --path "$root" "$@" 2>&1)"; then
    printf '%s\n' "$output" >&2
    return 1
  fi
  printf '%s\n' "$output"
  if grep -Eq 'ERROR:|SCRIPT ERROR:|Parse Error:' <<< "$output"; then
    echo "Godot hata kaydı üretti." >&2
    return 1
  fi
}

# Godot indexes ignored build/ scripts even though the export preset excludes them.
# Exclude temporary diagnostics from the global class registry before import.
mkdir -p -- "$root/build"
touch -- "$root/build/.gdignore"
printf '\nProje içe aktarılıyor...\n'
run_check --import
printf '\nAna sahne çalıştırılıyor...\n'
run_check --quit-after 3
printf '\nSimülasyon, harita ve kayıt testleri çalıştırılıyor...\n'
run_check --script res://tests/test_campaign.gd
printf '\nAskeri hareket, savaş, ikmal ve kayıt testleri çalıştırılıyor...\n'
run_check --script res://tests/test_military.gd
printf '\nSavaş ilanı, haftalık rakip hamleleri, barış ve kayıt testleri çalıştırılıyor...\n'
run_check --script res://tests/test_war_ai.gd
printf '\nEkonomi, araştırma, ticaret, siyaset, AI ve uzun sefer testleri çalıştırılıyor...\n'
run_check --script res://tests/test_strategy.gd
printf '\nStrateji arayüzü ve 23 devletin panel yerleşimi sınanıyor...\n'
run_check --script res://tests/test_strategy_ui.gd
printf '\nKaynaklı Boğazlar atlası, olay, seçim, kayıt ve eski sefer uyumu sınanıyor...\n'
run_check --script res://tests/test_historical.gd
printf '\n1444 Britanya siyasi pilotunda kaynak, sınır, AI, ordu, deniz ve kayıt sınanıyor...\n'
run_check --script res://tests/test_britain.gd
printf '\nBirlik türleri, filolar, abluka, kuşatma, eski kayıt göçü ve 750 günlük seferler sınanıyor...\n'
run_check --script res://tests/test_expansion.gd
printf '\nOrdu/filo/kuşatma düğmeleri ve iki hedef çözünürlük sınanıyor...\n'
run_check --script res://tests/test_expansion_ui.gd
printf '\nİki senaryoda on yıllık denge, AI toparlanması, kuşatma, filo ve kayıt testi çalıştırılıyor...\n'
run_check --script res://tests/test_balance.gd
printf '\nYaşayan antlaşmalar, AI uyarlaması, sivil idare, v6/v7 kayıt ve diplomasi paneli sınanıyor...\n'
run_check --script res://tests/test_living_world.gd
printf '\nSavaş karar kapıları, ülke bazlı aylık muhasebe ve kayıp hazine yazımı sınanıyor...\n'
run_check --script res://tests/test_simulation_diagnostics.gd
printf '\nGodot 4.8 ve proje doğrulandı.\n'
