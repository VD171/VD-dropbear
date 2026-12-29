<!--
  ======================================================================
   VD Dropbear  ::  standalone, configurable rooted SSH daemon
   A private SSH server for KernelSU/APatch/Magisk. No invasive ADB exposure.
   File structure.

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

> **Languages:** English · [العربية](ar/FILE-STRUCTURE.md) · [Čeština](cs/FILE-STRUCTURE.md) · [Deutsch](de/FILE-STRUCTURE.md) · [Español](es/FILE-STRUCTURE.md) · [فارسی](fa/FILE-STRUCTURE.md) · [Français](fr/FILE-STRUCTURE.md) · [हिन्दी](hi/FILE-STRUCTURE.md) · [Bahasa Indonesia](id/FILE-STRUCTURE.md) · [Italiano](it/FILE-STRUCTURE.md) · [日本語](ja/FILE-STRUCTURE.md) · [한국어](ko/FILE-STRUCTURE.md) · [Nederlands](nl/FILE-STRUCTURE.md) · [Polski](pl/FILE-STRUCTURE.md) · [Português](pt/FILE-STRUCTURE.md) · [Русский](ru/FILE-STRUCTURE.md) · [Svenska](sv/FILE-STRUCTURE.md) · [ไทย](th/FILE-STRUCTURE.md) · [Türkçe](tr/FILE-STRUCTURE.md) · [Українська](uk/FILE-STRUCTURE.md) · [Tiếng Việt](vi/FILE-STRUCTURE.md) · [中文](zh/FILE-STRUCTURE.md)

---

# File structure

## In the repository

```
VD-dropbear/
├── module/                # the installable module
│   ├── module.prop        # id, name, version
│   ├── service.sh         # boot entry (BFU/AFU start policy)
│   ├── action.sh          # manager Action: start the daemon or report its status
│   ├── customize.sh       # install-time setup
│   ├── uninstall.sh       # stop the daemon on removal
│   ├── sepolicy.rule      # SELinux rules (none needed, documented)
│   ├── update.json        # version information for the manager's update check
│   ├── common/
│   │   ├── vddropbear.sh  # core library (config, secret store, daemon, argv)
│   │   ├── vddb-webui.sh  # WebUI backend (the verbs the page drives)
│   │   └── config.default # shipped default configuration (documented)
│   ├── webroot/
│   │   ├── index.html     # the WebUI
│   │   ├── scripts.js     # page logic
│   │   ├── styles.css     # page styles
│   │   ├── lang/          # interface strings, one file per language
│   │   ├── vdlu-i18n/     # strings of the Updates panel, one file per language
│   │   └── assets/        # logos
│   ├── bin/<abi>/         # committed SSH binaries (CI rebuilds to prove reproducible)
│   ├── vdlu/              # the updater engine, its verifier and trusted key
│   ├── licenses/          # licenses of the bundled binaries
│   ├── .vd/               # integrity check run when the zip is flashed
│   └── META-INF/          # Magisk/KSU installer stub
├── patches/               # auditable patches vs upstream Dropbear + localoptions.h
├── scripts/
│   ├── build.sh           # build the daemon for all ABIs
│   ├── build-bundles.sh   # build sftp-server, scp, rsync for all ABIs
│   ├── preflight.sh       # checks to pass before a release
│   └── repack-baseline.sh # pack and sign the updater manifest
├── tools/
│   ├── webui-test.py      # browser tests of the WebUI
│   ├── rollback-test.sh   # tests of the settings rollback and the retry at boot
│   └── screenshots/       # WebUI screenshot generator
├── docs/                  # documentation (this folder) + per-language subdirs
├── .github/scripts/       # checks and generators used by CI
├── .github/workflows/     # ci.yml (lint+preflight), release.yml (dispatch -> publish), reproducible-binaries.yml, refresh-release-notes.yml, wiki-sync.yml
└── UPSTREAM_VERSION       # the pinned upstream Dropbear tag
```

## At runtime (on the device, not in the repo)

```
/data/adb/vddropbear/
├── config              # the live configuration you (or the WebUI) edit
├── config.good         # the last configuration that started
├── config.failed       # the last one that was refused, set aside
├── bin/                # links to the bundled tools for this ABI
├── state/daemon.log    # the daemon log
├── vdlu/               # updater settings and state
└── secret/             # secrets, ONLY when START_IN_BFU=1 (device-encrypted)

/data/misc_ce/0/vddropbear/
└── secret/             # secrets by default (credential-encrypted, AFU only)
    ├── hostkey_<type>  # the host key
    ├── authorized_keys # public keys
    └── passwd          # password hashes (PBKDF2)
```

The runtime config and secrets are intentionally kept when you uninstall, so a reinstall keeps your
settings and keys. To wipe them, remove those directories by hand. The daemon log and the updater's working files (downloads, rollback copies) are removed. The updater's own settings stay.

<!-- doc-footer -->

---

> _This documentation was generated with Claude (Anthropic) and is maintained by VD171. Corrections and improvements are welcome, see [CONTRIBUTING.md](../CONTRIBUTING.md)._
