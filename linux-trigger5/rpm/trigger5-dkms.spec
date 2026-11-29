%global debug_package %{nil}

Name:           trigger5-dkms
Version:        1.0.14
Release:        1%{?dist}
Summary:        DKMS driver for MCT Trigger 5 USB display adapters
License:        GPL-2.0-only
URL:            https://github.com/IdoitEngineer/mct-trigger5-linux
Source0:        %{name}-%{version}.tar.gz
BuildArch:      noarch
Requires:       dkms
Requires:       kmod
Requires(post): dkms
Requires(preun): dkms

%description
DKMS source package for the MCT Trigger 5 USB 3.0 display adapter
(0711:5805). It provides the trigger5 DRM/KMS driver; DKMS builds it
against the headers for the running kernel.

The driver supports Linux 6.12 and newer.

%prep
%setup -q

%build

%install
mkdir -p %{buildroot}%{_usrsrc}/trigger5-%{version}
install -m 0644 trigger5.c Makefile dkms.conf \
    %{buildroot}%{_usrsrc}/trigger5-%{version}/

%post
kver=$(uname -r)
if [ -d "/lib/modules/$kver/build" ]; then
    dkms add -m trigger5 -v %{version} || true
    if dkms build -m trigger5 -v %{version} -k "$kver"; then
        dkms install -m trigger5 -v %{version} -k "$kver" || \
            echo "trigger5: dkms install failed for $kver" >&2
    else
        echo "trigger5: dkms build failed for $kver; install matching kernel-devel" >&2
        echo "trigger5: see /var/lib/dkms/trigger5/%{version}/build/make.log" >&2
    fi
else
    echo "trigger5: no kernel headers for $kver; install kernel-devel" >&2
fi

if command -v udevadm >/dev/null 2>&1; then
    udevadm trigger --action=add --subsystem-match=usb \
        --attr-match=idVendor=0711 || true
    udevadm settle --timeout=5 || true
fi

%preun
if [ "$1" -eq 0 ]; then
    dkms remove -m trigger5 -v %{version} --all || true
fi

%files
%{_usrsrc}/trigger5-%{version}
%doc README.md

%changelog
* Sun Nov 29 2026 Jan Eringa <j_eringa@yahoo.co.nz> - 1.0.14-1
- Add Fedora/RPM DKMS packaging.

* Sat Nov 28 2026 Jan Eringa <j_eringa@yahoo.co.nz> - 1.0.13-1
- Initial Fedora/RPM DKMS package.
