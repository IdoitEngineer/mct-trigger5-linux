# SPDX-License-Identifier: GPL-2.0-only
# Copyright (C) 2026 Jeringa
#
# Out-of-tree build for the MCT Trigger 5 DRM driver.
#
#   make            build trigger5.ko against the running kernel
#   make KDIR=...   build against another kernel's headers
#   make debpkg     build the Debian binary package (DKMS source form)
#   make debclean   remove Debian build state
#   make rpm        build the Fedora/RPM DKMS source package
#   make rpmclean   remove RPM build state
#   make archpkg    build the Arch Linux DKMS package
#   make archclean  remove Arch package artefacts
#   make clean

obj-m := trigger5.o

KVERSION ?= $(shell uname -r)
KDIR     ?= /lib/modules/$(KVERSION)/build
PWD      := $(shell pwd)

all:
	$(MAKE) -C $(KDIR) M=$(PWD) modules

debpkg:
	dpkg-buildpackage -us -uc -b

debclean:
	fakeroot debian/rules clean
	rm -f ../trigger5_*.changes ../trigger5_*.buildinfo

rpm:
	../scripts/build-rpm.sh

rpmclean:
	rm -rf rpmbuild

archpkg:
	../scripts/build-arch-pkg.sh

archclean:
	rm -f arch/*.pkg.tar.zst
	rm -rf arch/src arch/pkg

clean:
	@if [ -e "$(KDIR)/Makefile" ]; then $(MAKE) -C $(KDIR) M=$(PWD) clean; fi

.PHONY: all clean debpkg debclean rpm rpmclean archpkg archclean
