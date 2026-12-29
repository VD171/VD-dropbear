<!--
  ======================================================================
   VD Dropbear  ::  standalone, configurable rooted SSH daemon
   A private SSH server for KernelSU/APatch/Magisk. No invasive ADB exposure.
   User guide.

   Copyright (C) 2026  VD171
   SPDX-License-Identifier: Apache-2.0

   Licensed under the Apache License, Version 2.0; you may obtain a copy at
   http://www.apache.org/licenses/LICENSE-2.0

   Site           : https://vd171.ru
   Site           : https://vd.priv8.ru
   Site           : https://vd171.github.io/VD-Modules/
   Source         : https://github.com/VD171/VD-dropbear
   GitHub         : @VD171 https://github.com/VD171
   XDA-Developers : @VD171 https://xdaforums.com/m/vd171.4699873/
   XDA thread     : https://xdaforums.com/t/VD-Dropbear.4808524/
   Telegram       : @VD_Priv8 https://t.me/VD_Priv8
   Channel        : @Priv8_VD https://t.me/Priv8_VD
   Discord        : @VD.Priv8 https://discord.com/users/1296831918989639721
   E-mail         : vd.priv8@pm.me
  ======================================================================
-->

> **Languages:** English · [العربية](ar/USER-GUIDE.md) · [Čeština](cs/USER-GUIDE.md) · [Deutsch](de/USER-GUIDE.md) · [Español](es/USER-GUIDE.md) · [فارسی](fa/USER-GUIDE.md) · [Français](fr/USER-GUIDE.md) · [हिन्दी](hi/USER-GUIDE.md) · [Bahasa Indonesia](id/USER-GUIDE.md) · [Italiano](it/USER-GUIDE.md) · [日本語](ja/USER-GUIDE.md) · [한국어](ko/USER-GUIDE.md) · [Nederlands](nl/USER-GUIDE.md) · [Polski](pl/USER-GUIDE.md) · [Português](pt/USER-GUIDE.md) · [Русский](ru/USER-GUIDE.md) · [Svenska](sv/USER-GUIDE.md) · [ไทย](th/USER-GUIDE.md) · [Türkçe](tr/USER-GUIDE.md) · [Українська](uk/USER-GUIDE.md) · [Tiếng Việt](vi/USER-GUIDE.md) · [中文](zh/USER-GUIDE.md)

---

# User guide

VD Dropbear gives your rooted device a private SSH server. This guide takes you from install to a
working connection, including file transfer and the before-first-unlock (BFU) mode.

> **A login defaults to a full root shell.** Prefer keys over passwords, bind only to
> networks you trust, and never expose the port to the open Internet without a reason.

## 1. Install

Flash the module zip in the **KernelSU**, **APatch** or **Magisk** manager (or from a shell with
`ksud module install` / `apd module install`) and reboot, which is when the manager activates it. Then
open the module's **WebUI**. Magisk has no WebUI of its own: open the page with an app that hosts module
WebUIs, such as KsuWebUIStandalone or WebUI X.

## 2. Add a key (recommended)

In the WebUI, under **Authorized keys**, paste your public key (`ssh-ed25519 AAAA... you@host`) and
press **Add key**. Keys are the default and the safest way in.

To generate a key on your computer, if you do not have one:

```sh
ssh-keygen -t ed25519 -C "you@host"
cat ~/.ssh/id_ed25519.pub     # paste this into the WebUI
```

## 3. Or set a password

Password login is off by default (a login defaults to root, so keys are preferred). To enable it, turn on
**Password login** in the settings, then under **Password accounts** set a password for the login
user. The hash is computed in your browser with PBKDF2, and the password itself never leaves the page.

## 4. Pick a port and where to listen

Under **Settings**, set the **Port** and choose the binds. By default VD Dropbear listens only on
**loopback**, which no other machine can reach. For your LAN or a VPN, add the device's address there to **Extra binds**. Avoid
**Listen on all interfaces** unless you understand the exposure.

Press **Save & restart** to apply. Open SSH sessions survive a restart. If the daemon cannot start with
the new port or addresses, it goes back to listening on the last ones that worked, with the stricter of the
old and new password and forwarding options, and the WebUI says so.

## 5. Connect

```sh
ssh -p 2222 root@<device-ip>
sftp -P 2222 root@<device-ip>
scp -P 2222 file root@<device-ip>:/sdcard/
rsync -e 'ssh -p 2222' -av ./dir/ root@<device-ip>:/sdcard/dir/
```

`sftp-server`, `scp` and `rsync` are bundled, so SFTP, `sshfs`, GUI clients and backups all work over
the same connection.

### Connect over USB (no wifi, no ADB)

For faster, steadier transfers with no network in the path, reach the daemon over the USB cable using
**USB tethering**, no ADB or USB debugging involved:

1. Plug in the cable, then on the phone turn on **USB tethering** (Settings -> Network -> Hotspot and
   tethering).
2. The phone joins a small USB-only network. Find its address with `ip addr`: older Android versions always use
   `192.168.42.129`, newer ones pick another each time.
3. With tethering still on, back in step 4 above, add that address to the **Extra binds** field (`LISTEN_ADDRESSES`) and leave **all
   interfaces** off, so the daemon answers only through the cable.

Then connect to the USB address instead of the wireless one:

```sh
ssh -p 2222 root@192.168.42.129
scp -P 2222 file root@192.168.42.129:/sdcard/
```

Replace `192.168.42.129` with the address your device shows.

## 6. Before first unlock (BFU)

By default the daemon starts only **after** you unlock the device once (AFU), because its secrets live
on credential-encrypted storage. That protection needs a PIN, pattern or password on the lock screen. If you need SSH **before** first unlock (for example to unlock a
device remotely after a reboot), turn on **Start before first unlock (BFU)**. The WebUI then moves the keys,
passwords and host key to device-encrypted storage, which is readable before unlock: a deliberate,
documented trade-off. Turning it off moves them back. See
[Security model](../README.md#security-model) in the README.

## 7. Controlling the daemon

- **WebUI:** **Start**, **Restart** (open sessions survive), **Stop** (closes them too), and live status (running, PID, port, mode, host-key fingerprint).
- **Manager Action button:** starts the daemon, or reports its status if it is already running.
- It also starts automatically at boot (unless you disable it).

## 8. Personalize the interface

The **Interface** section, at the top of **Settings**, tailors the WebUI to you without touching the daemon:

- **Language.** Pick from 22 languages. The layout follows right-to-left scripts (Arabic, Persian)
  automatically.
- **Theme.** Switch between **System** (follows the device), **Dark** and **Light**.
- **Scale.** Make the whole interface larger or smaller to suit your screen.

Every choice is stored on the device and applied the next time you open the WebUI. None of it changes
how the SSH daemon runs.

## 9. Updates

The module updates itself from a signed feed, and this is **on by default**: it checks and installs at
boot and when you open the WebUI. The **Updates** tab has both switches, a manual check, a network
policy (any, Wi-Fi only, mobile only) and a silent mode. See
[Configuration](CONFIGURATION.md) for every key.

## Troubleshooting

- **It will not start.** Check `/data/adb/vddropbear/state/daemon.log`. Make sure **Enabled** is on
  and a host key could be generated. If the addresses it listens on do not exist yet at boot, it starts by itself once one appears.
- **Key rejected.** Confirm the public key line is exactly as your client offers it, and that the
  username is `root`: key login works for root only.
- **Can't connect from another machine.** You are probably still bound to loopback only, add the
  device's address to **Extra binds** and press **Save & restart**.
- **SFTP/scp fails but shell works.** The file-transfer tools are built for Android 9 and newer, and are
  available to `root` only. The WebUI status shows the detected ABI.

<!-- doc-footer -->

---

> _This documentation was generated with Claude (Anthropic) and is maintained by VD171. Corrections and improvements are welcome, see [CONTRIBUTING.md](../CONTRIBUTING.md)._
