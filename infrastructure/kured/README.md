# kured

Deploys [kured][] to drain and reboot nodes one at a time between 22:00 and 23:59 (America/Chicago)
when `/var/run/reboot-required` exists. On the Ubuntu nodes, unattended-upgrades creates it when
upgrading a package that requests a reboot.

[kured]: https://kured.dev/
