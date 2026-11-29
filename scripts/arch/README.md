# Arch test-VM helpers

These files are **only** for the disposable Arch VM used to smoke-test the
pacman package. They are not installed by `trigger5-dkms` and are not used by
CI.

`trigger5-pkg-install` installs the package staged at
`/var/tmp/trigger5-dkms.pkg.tar.zst`. `vboxagent-trigger5-pkg.sudoers` grants
the `vboxagent` test account passwordless access to that one wrapper, so a
scripted session can install the freshly built package without an interactive
password.

Install both as root from this directory:

```sh
sudo ./setup-vboxagent.sh
```

The wrapper installs a package as root, so anyone able to replace
`/var/tmp/trigger5-dkms.pkg.tar.zst` can execute arbitrary package scriptlets
as root. Only use this on a throwaway VM with a single trusted account.
