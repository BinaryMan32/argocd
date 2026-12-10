# kured

Deploys [kured][] to drain and reboot nodes one at a time between 22:00 and 23:59 (America/Chicago)
when `/var/run/reboot-required` exists. On the Ubuntu nodes, unattended-upgrades creates it when
upgrading a package that requests a reboot.

kured posts to Discord when it drains a node, reboots it and uncordons it afterwards.

## Initial Setup

Run [create-sealed-secret-notify-url.sh](./create-sealed-secret-notify-url.sh) to create the
`kured-notify-url` sealed secret from a Discord webhook URL.

[kured]: https://kured.dev/
