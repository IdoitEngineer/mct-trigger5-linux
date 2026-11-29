#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-only
# Copyright (C) 2026 Jeringa
#
# Build the Arch Linux DKMS package from the current checkout.
#
#   scripts/build-arch-pkg.sh
#
# Requires base-devel (makepkg, fakeroot). Must run as a normal user, not root.
# The version comes from VERSION and must match pkgver in
# linux-trigger5/arch/PKGBUILD.

set -euo pipefail

root=$(cd "$(dirname "$0")/.." && pwd)
src="$root/linux-trigger5"
pkgbuild="$src/arch/PKGBUILD"
version=$(tr -d '[:space:]' < "$root/VERSION")
pkgver=$(sed -n 's/^pkgver=//p' "$pkgbuild" | head -n1)

if [ "$version" != "$pkgver" ]; then
	echo "error: VERSION is $version but PKGBUILD says $pkgver" >&2
	exit 1
fi

if [ "$(id -u)" -eq 0 ]; then
	echo "error: makepkg must not run as root" >&2
	exit 1
fi

work=$(mktemp -d "${TMPDIR:-/tmp}/trigger5-arch.XXXXXX")
trap 'rm -rf "$work"' EXIT

pkg="trigger5-dkms-$version"
mkdir -p "$work/$pkg"
cp "$src/trigger5.c" "$src/Makefile" "$src/dkms.conf" "$src/README.md" \
	"$work/$pkg/"
tar -C "$work" -czf "$work/$pkg.tar.gz" "$pkg"

# The committed PKGBUILD carries a SKIP checksum because the tarball is
# generated locally. Verify the staged tarball in the throwaway copy.
sha=$(sha256sum "$work/$pkg.tar.gz" | cut -d' ' -f1)
sed "s/^sha256sums=.*/sha256sums=('$sha')/" "$pkgbuild" > "$work/PKGBUILD"

(cd "$work" && makepkg --noconfirm --force)

artifact=$(ls -1t "$work"/trigger5-dkms-"$version"-*.pkg.tar.zst | head -n1)
out="$src/arch/$(basename "$artifact")"
cp "$artifact" "$out"
echo "built: $out"
