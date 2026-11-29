# Fedora test-VM helpers

These files are **only** for the disposable Fedora VM used to smoke-test the
RPM package. They are not installed by `trigger5-dkms` and are not used by CI.

`trigger5-rpm-install` installs the RPM staged at `/var/tmp/trigger5-dkms.rpm`.
`vboxagent-trigger5-rpm.sudoers` grants the `vboxagent` test account passwordless
access to that one wrapper, so a scripted session can install the freshly built
package without an interactive password.

Install both as root from this directory:

```sh
sudo ./setup-vboxagent.sh
```

The wrapper installs an RPM as root, so anyone able to replace
`/var/tmp/trigger5-dkms.rpm` can execute arbitrary package scriptlets as root.
Only use this on a throwaway VM with a single trusted account.
