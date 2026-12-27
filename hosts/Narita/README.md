# Narita

NixOS on an Oracle Cloud "Always Free" micro instance (the one that was
called `helheim` under Ubuntu)
(VM.Standard.E2.1.Micro, x86_64-linux: 1 GB of memory, two threads of a
shared CPU core). It runs Uptime Kuma, reachable over Tailscale at
`https://kuma-narita.<tailnet>.ts.net`.

The machine itself (disk, boot loader, memory settings, admin account) is
described in `modules/nixos/oracle-micro.nix`; `default.nix` here only has
the name and what this host runs.

## How it's updated

It can't build or even evaluate its own system: that needs more memory than
it has. Instead CI builds the system and uploads all of it to the cache
(`cache_all` in `.github/workflows/ci.yml`), and the host downloads and
activates the result, which needs the cache's read token on the host (see
"Binary cache" in the top-level README).

That happens by itself after every merge (`custom.self-deploy`,
`modules/nixos/self-deploy.nix`): CI's run on `master` publishes the store
path of the new system once the flake check has passed and every host's
build has ended, and a timer on the host looks for it every 15 minutes. So
a merged change is live within about half an hour, and a failed update
shows up in the health reports below.

```bash
ssh narita 'systemctl list-timers self-deploy.timer --no-pager; journalctl -u self-deploy -n 5 --no-pager -o cat'   # when it last looked
ssh narita sudo systemctl start self-deploy       # look now
ssh narita sudo systemctl stop self-deploy.timer  # hold the current system
```

Whether it runs what `master` last built: compare the system it runs with
the one CI built, computed from an up-to-date checkout (nothing is built).
Wait for CI's run on `master` and the next look first; until then they
differ.

```bash
git -C ~/.config/nixos-configs pull
nix eval --raw ~/.config/nixos-configs#nixosConfigurations.Narita.config.system.build.toplevel.outPath   # what CI built
ssh narita readlink /run/current-system                                                                  # what it runs
```

A failed update doesn't always mean the old system is still running.
`self-deploy` is marked failed whenever the switch reports an error, even
when the new system was activated and only one step went wrong.
`journalctl -u self-deploy -n 40 --no-pager -o cat` shows which step it
was, and `readlink /run/current-system` whether the new system is in place.
If it is, and `systemctl --failed` lists nothing but `self-deploy`, the next
look finds nothing to do and clears the mark within 15 minutes. Seen so far:

- A unit that started while `tailscaled` was restarting for its own update.
  `tailscale-services` now waits for it.
- "user activation for haoji failed": an SSH session as haoji ended in the
  middle of the switch. Don't keep logging in while it runs; read the log
  afterwards.

A switch that restarts Uptime Kuma also fails the other host's check of
its web page for a few seconds: a Telegram "502" followed by "200 - OK".
That's expected.

A kernel update only takes effect after a reboot. Each host does that by
itself, early in the morning and only when a newer kernel is installed
(`custom.reboot-for-kernel`, `modules/nixos/reboot-for-kernel.nix`):
Narita at 04:40, Nikko at 05:10 and Ginza at 05:40, so Narita and Nikko are
never down together. It sends a Telegram message before rebooting and
another once the host is back (`custom.notify`,
`modules/nixos/notify.nix`).

```bash
ssh narita 'journalctl -u reboot-for-kernel -n 3 --no-pager -o cat'   # what the last check decided
ssh narita sudo notify "test"                                         # send a Telegram message
```

A reboot takes the host offline for about a minute. Uptime Kuma may report
that too; there are no maintenance windows hiding it, since the noise has
been minimal.

To deploy by hand instead, for instance a branch CI has built but that
isn't merged (stop the timer first, or it brings back `master`'s system),
from a checkout of that commit on any machine, including the Mac:

```bash
system=$(nix eval --raw ~/.config/nixos-configs#nixosConfigurations.Narita.config.system.build.toplevel.outPath)
ssh narita "sudo nix-store --realise $system > /dev/null && sudo nix-env -p /nix/var/nix/profiles/system --set $system && sudo $system/bin/switch-to-configuration switch"
```

The first line only computes the system's store path (the same one CI
built, also shown in the run's summary); nothing is built locally.

## nixkeeper's runs

Every hour at :15 a timer starts nixkeeper's GitHub Actions runs through
GitHub's API (`nixkeeper-start-runs.nix`), because GitHub's own schedule
skips runs when it is busy and this host is always on. Its token, a
fine-grained one that can only start and cancel runs in the nixkeeper
repositories, is the agenix secret `narita/nixkeeper-start-runs-token.age`.

```bash
ssh narita 'journalctl -u nixkeeper-start-runs -n 12 --no-pager -o cat'   # what the last run started
ssh narita sudo systemctl start nixkeeper-start-runs                      # start them now
```

## Health reports

Every minute this host tells an Uptime Kuma "push" monitor whether it is
healthy (`custom.heartbeat`, `modules/nixos/heartbeat.nix`). Uptime Kuma
then sends a Telegram message if a systemd unit has failed here, or if the
reports stop for longer than the monitor's heartbeat interval. Narita
reports to the monitor named "Narita" on Nikko's Uptime Kuma, and Nikko to
the one on Narita's, since a host can't announce its own outage. Their
heartbeat interval is 90 seconds with 3 retries: reports arrive a little
over a minute apart, so each one lands inside the window, and it takes
several missed in a row to raise an alarm.

The monitor's push URL contains the tailnet's name and a token, so it is
not in this repository: it is the agenix secret `narita/heartbeat-url.age`
in the private secrets repository (`secrets.nix` here; see "Secrets" in the
top-level README), decrypted with this machine's SSH host key. To change
it, from the secrets repository's clone:

```bash
agenix -e narita/heartbeat-url.age -i ~/.ssh/agenix
```

Then commit and push there, run `nix flake update secrets` here, and update
the host. A reinstall that doesn't keep the SSH host key needs the new key
in `lib/hosts.nix` and in the secrets repository's `agenix-rules.nix`,
followed by `agenix -r` there.

## Backup

Uptime Kuma's monitors, notification settings and history exist only in
its database. Every night around 03:30 a consistent copy of it is uploaded,
encrypted, by restic to the private R2 bucket `oracle-nixos-backups`, in
the folder `narita/uptime-kuma` (`custom.uptime-kuma-backup`,
`modules/nixos/uptime-kuma-backup.nix`). Seven daily, four weekly and six
monthly copies are kept. A failed backup shows up as a failed unit in the
health reports above.

The bucket's token and the encryption password are the agenix secret
`shared/backup.env.age`, the same for both servers. Without that password
the backup can't be read, so it is also kept in 1Password. It can be
printed from the secrets repository's clone as well, with the editing key
or a YubiKey, even if both servers are gone:

```bash
agenix -d shared/backup.env.age -i ~/.ssh/agenix
```

```bash
ssh narita sudo restic-uptime-kuma snapshots          # list the copies
ssh narita sudo systemctl start restic-backups-uptime-kuma   # back up now
```

Once a week (Sunday around 06:30) the newest copy is restored into a
scratch folder and checked: it must be less than 48 hours old, the database
must pass SQLite's integrity check and contain monitors, and every file in
the repository is read back and verified. The test only reads; it changes
neither the running Uptime Kuma nor the copies in the bucket. If it fails,
the health reports above say so. To run it now:

```bash
ssh narita 'sudo systemctl start uptime-kuma-restore-test && journalctl -u uptime-kuma-restore-test -n 3 --no-pager -o cat'
```

To restore the latest copy on the host:

```bash
sudo systemctl stop uptime-kuma
sudo restic-uptime-kuma restore latest --target /tmp/restore
sudo rm -f /var/lib/uptime-kuma/kuma.db-shm /var/lib/uptime-kuma/kuma.db-wal
sudo cp /tmp/restore/var/backup/uptime-kuma/kuma.db /var/lib/uptime-kuma/kuma.db
sudo chown --reference=/var/lib/private/uptime-kuma /var/lib/uptime-kuma/kuma.db
sudo systemctl start uptime-kuma
sudo rm -rf /tmp/restore
```

The `chown` gives the restored file the same owner as the data folder,
which is the ID the service runs under. On a newly installed host, let
Uptime Kuma start once first so that folder exists.

## Installing

This is how it was converted (about 15 minutes, 70 seconds of downtime). A
free Oracle account can't import custom images, so NixOS is installed over
the stock Ubuntu 24.04 image, following the NixOS manual's
"Installing from another Linux distribution" with one difference: the
system isn't built on the instance but downloaded from the cache. It keeps
Ubuntu's partitions. Everything else on the instance is lost.

Two settings are needed in the host's `default.nix` for the conversion only,
and are removed afterwards (with the second, the host also goes into
`sshToInternet` in `checks/invariants.nix`, or the flake check fails):

```nix
# NixOS moves the old system aside on first boot (/etc/NIXOS_LUSTRATE),
# which only the scripted initrd does; it is deprecated in nixpkgs
boot.initrd.systemd.enable = false;
# A way in if Tailscale doesn't come back
custom.ssh-server.openToInternet = true;
```

On the Ubuntu instance, with `system` set to the store path from above:

1. Make room in memory and install Nix:

   ```bash
   sudo systemctl stop docker.socket docker 2>/dev/null
   sudo fallocate -l 2G /swapfile && sudo chmod 600 /swapfile && sudo mkswap /swapfile && sudo swapon /swapfile
   sh <(curl -L https://nixos.org/nix/install) --daemon --yes
   ```

2. Place the cache's read token in `/root/.aws/credentials` (see "Binary
   cache" in the top-level README), then download the system and make it
   the system profile. `cache` is the `s3://` address in
   `modules/nixos/nix-core.nix`:

   ```bash
   nix=/nix/var/nix/profiles/default/bin
   sudo -H $nix/nix-store --realise "$system" \
     --option extra-substituters "$cache" \
     --option extra-trusted-public-keys "nixos-configs-cache-1:CW5tDg3uwOBmz8C2a29loFeNcqo4sjInPjTgd0zIhOc="
   sudo $nix/nix-env -p /nix/var/nix/profiles/system --set "$system"
   ```

3. Mark the Ubuntu files to be moved to `/old-root` on the next boot,
   keeping the SSH host key and the Tailscale identity (so the host comes
   back at the same Tailscale address):

   ```bash
   sudo touch /etc/NIXOS
   printf '%s\n' etc/ssh/ssh_host_ed25519_key etc/ssh/ssh_host_ed25519_key.pub var/lib/tailscale | sudo tee /etc/NIXOS_LUSTRATE
   ```

4. Install NixOS's boot loader, check it, then remove Ubuntu's loader and
   its firmware entry, so the firmware boots the disk's fallback loader
   (the entry numbers come from `efibootmgr`; the disk is "UEFI ORACLE
   BlockVolume"):

   ```bash
   sudo NIXOS_INSTALL_BOOTLOADER=1 /nix/var/nix/profiles/system/bin/switch-to-configuration boot
   sudo ls -l /boot/efi/EFI/BOOT/BOOTX64.EFI && sudo grep -c NixOS /boot/grub/grub.cfg
   sudo rm -rf /boot/efi/EFI/ubuntu
   sudo efibootmgr -b 0004 -B && sudo efibootmgr -o 0001,0002,0003,0000
   ```

5. Reboot, and watch on the serial console (instance page → Console
   connection). Log in with `ssh narita`; if Tailscale didn't come
   back, use the public address, which `openToInternet` in `default.nix`
   keeps open for this.
6. Afterwards: delete `/old-root` and Ubuntu's kernels in `/boot`, remove
   the two conversion settings, update as described above, and put the
   push URL back (see Health reports).

Oracle may reclaim Always Free instances that stay idle for a week; one
that runs something continuously, or an account upgraded to pay-as-you-go,
is not affected.
