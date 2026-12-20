#!/bin/bash
# Bateria: instala, atualiza ou remove o app da barra do menu.
#
#   curl -fsSL https://raw.githubusercontent.com/Eric-Formiga/bateria-mac/main/instalar.sh | bash
#   curl -fsSL https://raw.githubusercontent.com/Eric-Formiga/bateria-mac/main/instalar.sh | bash -s remover
#
# Compila o app no próprio Mac (por isso o macOS não pede para liberar um app baixado), roda os testes,
# instala em ~/Applications e configura para abrir junto com o Mac. Não precisa de senha de administrador.
set -euo pipefail

REPO="Eric-Formiga/bateria-mac"
APP="$HOME/Applications/Bateria.app"
ID="io.github.eric-formiga.bateria"
OLD_IDS=("local.bateria-mac")
WORK=""

say() { printf '%s\n' "$*"; }
fail() { printf 'Bateria: %s\n' "$*" >&2; exit 1; }
cleanup() { [ -n "$WORK" ] && rm -rf "$WORK"; return 0; }
trap cleanup EXIT

stop_app() { pkill -x Bateria 2>/dev/null || true; }

remove_agents() {
  for id in "$ID" "${OLD_IDS[@]}"; do
    launchctl bootout "gui/$(id -u)/$id" 2>/dev/null || true
    rm -f "$HOME/Library/LaunchAgents/$id.plist"
  done
}

uninstall() {
  stop_app; remove_agents; rm -rf "$APP"
  say "Bateria removido."
}

check_mac() {
  [ "$(uname -s)" = Darwin ] || fail "funciona só no macOS."
  [ "$(sw_vers -productVersion | cut -d. -f1)" -ge 13 ] || fail "precisa do macOS 13 (Ventura) ou mais novo."
  pmset -g batt | grep -q InternalBattery || fail "este Mac não tem bateria."
  if ! xcrun --find swiftc >/dev/null 2>&1; then
    xcode-select --install 2>/dev/null || true
    fail "faltam as ferramentas de desenvolvedor da Apple. Instale pela janela que abriu e rode o comando de novo."
  fi
}

# Pasta com o código: a deste script, se ele veio com o projeto; senão, baixa do GitHub.
find_source() {
  local script="${BASH_SOURCE[0]:-}"
  if [ -n "$script" ] && [ -f "$script" ] && [ -f "$(dirname "$script")/src/main.swift" ]; then
    SOURCE=$(cd "$(dirname "$script")" && pwd)
    return
  fi
  WORK=$(mktemp -d)
  say "Baixando o código..."
  curl -fsSL "${BATERIA_TARBALL:-https://github.com/$REPO/archive/refs/heads/main.tar.gz}" \
    | tar xz -C "$WORK" --strip-components 1 || fail "não consegui baixar o código."
  SOURCE="$WORK"
}

write_bundle() {
  local version; version=$(cat "$SOURCE/VERSION" 2>/dev/null || echo 1.0.0)
  mkdir -p "$APP/Contents/MacOS"
  cp "$1" "$APP/Contents/MacOS/Bateria"
  cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>$ID</string>
<key>CFBundleName</key><string>Bateria</string>
<key>CFBundleExecutable</key><string>Bateria</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>$version</string>
<key>LSMinimumSystemVersion</key><string>13.0</string>
<key>LSUIElement</key><true/>
</dict></plist>
PLIST
  codesign --force --sign - "$APP" 2>/dev/null
}

write_agent() {
  local agent="$HOME/Library/LaunchAgents/$ID.plist"
  mkdir -p "$(dirname "$agent")"
  cat > "$agent" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>Label</key><string>$ID</string>
<key>ProgramArguments</key><array><string>/usr/bin/open</string><string>-g</string><string>$APP</string></array>
<key>RunAtLoad</key><true/>
</dict></plist>
PLIST
  plutil -lint "$agent" "$APP/Contents/Info.plist" >/dev/null
}

install() {
  check_mac
  find_source
  local build; build=$(mktemp -d); WORK="${WORK:-$build}"
  say "Compilando e testando..."
  swiftc -swift-version 5 "$SOURCE/src/Logic.swift" "$SOURCE/tests/main.swift" -o "$build/tests" 2>/dev/null \
    || fail "os testes não compilaram."
  "$build/tests" >/dev/null || fail "algum teste falhou; nada foi instalado."
  swiftc -swift-version 5 -O "$SOURCE/src/Logic.swift" "$SOURCE/src/System.swift" "$SOURCE/src/main.swift" \
    -o "$build/Bateria" 2>/dev/null || fail "o app não compilou."
  stop_app
  remove_agents
  write_bundle "$build/Bateria"
  write_agent
  [ "$build" = "$WORK" ] || rm -rf "$build"
  open -g "$APP"
  say ""
  say "🔋 Bateria instalado. Ele aparece na barra do menu, perto do relógio, e abre junto com o Mac."
  say "   Permita as notificações quando o macOS perguntar, para receber os avisos."
  say "   Para remover: curl -fsSL https://raw.githubusercontent.com/$REPO/main/instalar.sh | bash -s remover"
}

case "${1:-}" in
  remover|uninstall) uninstall ;;
  "") install ;;
  *) fail "uso: instalar.sh [remover]" ;;
esac
