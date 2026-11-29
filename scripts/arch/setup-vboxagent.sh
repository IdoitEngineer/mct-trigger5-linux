#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-only
#
# Test-VM only: install the fixed Arch package-install wrapper and its sudoers
# rule. Run as root from the directory containing trigger5-pkg-install and
# vboxagent-trigger5-pkg.sudoers.

set -eu

if [ "$(id -u)" -ne 0 ]; then
	echo "run as root" >&2
	exit 1
fi

here=$(cd "$(dirname "$0")" && pwd)

install -o root -g root -m 0755 "$here/trigger5-pkg-install" \
	/usr/local/sbin/trigger5-pkg-install
install -o root -g root -m 0440 "$here/vboxagent-trigger5-pkg.sudoers" \
	/etc/sudoers.d/vboxagent-trigger5-pkg
visudo -cf /etc/sudoers.d/vboxagent-trigger5-pkg
echo "installed /usr/local/sbin/trigger5-pkg-install and sudoers rule"
