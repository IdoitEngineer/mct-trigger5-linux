#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-only
# Copyright (C) 2026 Jeringa
#
# Build the Fedora/RPM DKMS source RPM from the current checkout.
#
#   scripts/build-rpm.sh
#
# Requires rpm-build. The version comes from VERSION and must match the
# Version: field in linux-trigger5/rpm/trigger5-dkms.spec.

set -euo pipefail

root=$(cd "$(dirname "$0")/.." && pwd)
src="$root/linux-trigger5"
spec="$src/rpm/trigger5-dkms.spec"
version=$(tr -d '[:space:]' < "$root/VERSION")
spec_version=$(sed -n 's/^Version:[[:space:]]*//p' "$spec" | head -n1)

if [ "$version" != "$spec_version" ]; then
	echo "error: VERSION is $version but the spec says $spec_version" >&2
	exit 1
fi

top=${RPM_TOPDIR:-$src/rpmbuild}
mkdir -p "$top"/{BUILD,BUILDROOT,RPMS,SOURCES,SPECS,SRPMS}

work=$(mktemp -d "${TMPDIR:-/tmp}/trigger5-rpm.XXXXXX")
trap 'rm -rf "$work"' EXIT

pkg="trigger5-dkms-$version"
mkdir -p "$work/$pkg"
cp "$src/trigger5.c" "$src/Makefile" "$src/dkms.conf" "$src/README.md" \
	"$work/$pkg/"
tar -C "$work" -czf "$top/SOURCES/$pkg.tar.gz" "$pkg"

rpmbuild -bb --define "_topdir $top" "$spec"

rpm=$(ls -1t "$top"/RPMS/noarch/trigger5-dkms-"$version"-*.rpm | head -n1)
echo "built: $rpm"
