#!/usr/bin/env bash
# Packs the Linux release build into dist/: a tarball and a .deb.
#   packaging/linux/package.sh <channel> <build number>
set -euo pipefail
cd "$(dirname "$0")/../.."
channel=$1 build=$2
version=$(sed -nE 's/^version: *([0-9.]+).*/\1/p' pubspec.yaml)
# "prod" is pubspec.yaml's default-flavor, which names the folder on desktop
# whatever the environment file.
bundle=build/linux/x64/prod/release/bundle
icon=assets/logos/nexora_logo_no_text.png
mkdir -p dist
work=$(mktemp -d); trap 'rm -rf "$work"' EXIT

mkdir "$work/nexora"
cp -r "$bundle/." "$work/nexora/"
cp packaging/linux/nexora.desktop "$work/nexora/"
cp "$icon" "$work/nexora/nexora.png"
tar -C "$work" -czf "dist/nexora-$version-$build-linux-x64.tar.gz" nexora

deb=$work/deb
mkdir -p "$deb"/{DEBIAN,opt/nexora,usr/bin,usr/share/applications,usr/share/pixmaps}
cp -r "$bundle/." "$deb/opt/nexora/"
ln -s /opt/nexora/nexora "$deb/usr/bin/nexora"
cp packaging/linux/nexora.desktop "$deb/usr/share/applications/com.tclinformatix.nexora.desktop"
cp "$icon" "$deb/usr/share/pixmaps/nexora.png"
cat > "$deb/DEBIAN/control" <<C
Package: nexora
Version: $version-$build
Architecture: amd64
Maintainer: TCL Informatix
Section: office
Priority: optional
Depends: libc6, libgtk-3-0 | libgtk-3-0t64, libsecret-1-0, xdg-utils
Description: Nexora HR and ERP ($channel)
C
find "$deb" -type d -exec chmod 755 {} +
dpkg-deb --root-owner-group --build "$deb" "dist/nexora_$version-${build}_amd64.deb"
ls -l dist
