#!/bin/sh
# Installs or updates Nexora for the current user, without root:
#   curl -fsSL https://downloads.tclinformatix.com/install.sh | sh
# NEXORA_CHANNEL=beta installs the beta.
set -eu

main() {
  origin=${NEXORA_DOWNLOADS:-https://downloads.tclinformatix.com}
  channel=${NEXORA_CHANNEL:-stable}
  [ "$(uname -s)-$(uname -m)" = Linux-x86_64 ] || { echo "Nexora needs 64-bit (x86) Linux." >&2; exit 1; }
  for c in curl tar sha256sum sed; do
    command -v $c >/dev/null || { echo "Please install $c first." >&2; exit 1; }
  done

  work=$(mktemp -d); trap 'rm -rf "$work"' EXIT
  curl -fsSL "$origin/$channel.json" -o "$work/manifest.json"
  # The "linux" block of the manifest (tool/release_manifest.py).
  field() { sed -n '/"linux": {/,/}/s/.*"'"$1"'": "\([^"]*\)".*/\1/p' "$work/manifest.json"; }
  url=$(field url); sum=$(field sha256)
  case $url in "$origin"/*) ;; *) echo "Unexpected download address: $url" >&2; exit 1 ;; esac

  echo "Downloading $url"
  curl -fL --progress-bar "$url" -o "$work/nexora.tar.gz"
  echo "$sum  $work/nexora.tar.gz" | sha256sum -c - >/dev/null || { echo "The download is damaged." >&2; exit 1; }
  tar -C "$work" -xzf "$work/nexora.tar.gz"

  share=${XDG_DATA_HOME:-$HOME/.local/share}
  mkdir -p "$share/applications" "$HOME/.local/bin"
  rm -rf "$share/nexora.old"
  [ ! -d "$share/nexora" ] || mv "$share/nexora" "$share/nexora.old"
  mv "$work/nexora" "$share/nexora"
  rm -rf "$share/nexora.old"
  ln -sf "$share/nexora/nexora" "$HOME/.local/bin/nexora"
  sed -e "s#^Exec=.*#Exec=\"$share/nexora/nexora\"#" -e "s#^Icon=.*#Icon=$share/nexora/nexora.png#" \
    "$share/nexora/nexora.desktop" > "$share/applications/com.tclinformatix.nexora.desktop"
  echo "Nexora is installed: find it in your applications, or run ~/.local/bin/nexora"
}

# Called last, so a download cut short runs nothing.
main
