<!--
  ======================================================================
   VD Dropbear  ::  standalone, configurable rooted SSH daemon
   A private SSH server for KernelSU/APatch/Magisk. No invasive ADB exposure.
   Changelog.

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

# Changelog

All notable, real and significant changes to **VD Dropbear** are recorded here.
The format follows [Keep a Changelog](https://keepachangelog.com/), versions are tagged in the
module (`module.prop`) and on GitHub Releases.

## [v1.22] (2026-12-28)

### Added
- **The secrets follow the BFU setting.** Changing it in the WebUI moves the keys, passwords and host key
  to the other store. Before, the keys seemed to vanish, the host key changed, and turning BFU off left a
  readable copy behind.
- **The daemon keeps trying at boot.** When an address does not exist yet (Wi-Fi still connecting, tethering
  off), it retries in the background until every address is bound, also when it is already running on the
  others. Before, it stayed down, or stayed without that address, until you restarted it by hand.
- **The status names an address the daemon could not listen on**, and a start says so.
- **A warning before you lock yourself out.** Removing the last key or account, or turning off the last
  login method, asks for a second tap.

### Changed
- **Restart keeps open SSH sessions, Stop closes all of them.** Before, either one could end one session at
  random and leave the rest.
- **Files created over SSH are no longer writable by everyone.** Sessions now start with the usual umask 022,
  before they could inherit 0 from the root manager. The module's own files are closed the same way.
- **An update that waits for a reboot is always finished at the next boot**, also with the check at boot turned
  off. Before, it stayed prepared and was never applied.
- **Uninstalling cleans up after itself.** The daemon log and the updater's downloads and rollback copies are
  removed. Your settings, keys and the updater's own settings stay.
- **Switches mirror in right-to-left languages**, and several interface translations were corrected.
- **The WebUI carries its content security policy in the page itself**, for root managers that do not read it
  from `config.json`.
- **`rsync`, `scp` and `sftp-server` are up to date**: rsync 3.5.2 (was 3.4.1) and OpenSSH 10.7p1 (was 9.9p2),
  with zlib 1.4. They bring the security fixes of those releases. Update if you use rsync.
- **Password login is two to nine times faster**, most of all on older phones, where it could take many
  seconds. The stored hashes and their strength do not change.
- **The WebUI on/off switches are visible on older WebViews** (before Chrome 87), where they had no size.
- **Lists fit the screen when the phone is held sideways.** The last languages could not be reached.
- **Dragging a list past its end no longer closes it** nor scrolls the page behind it.
- **Updates panel:** changing the source or channel during a check no longer shows the answer of the old
  one, a check that gets no reply gives up in reasonable time, and the reason an update waits is shown in
  your language.
- **The daemon log no longer grows without limit.** Past 1 MiB only its newest part is kept.
- **Errors stay on screen long enough to be read**, and the longer the message, the longer it stays.
- **`MAX_AUTH_TRIES=0` means the default of 3**, not Dropbear's built-in 10.

### Fixed
- **An open session is no longer mistaken for the daemon.** With the listener down, the status said Running
  and Action refused to start it.
- **Turning Enabled off now stops the running daemon**, not only the next boot.
- **Secrets left readable by an earlier BFU switch are moved to encrypted storage** at the next start.
- **Updater settings that an older version lost or never had are put back at boot**: the feed address, the
  channel and the wait for the network. Values you set are not touched.
- **The updater is more robust** (engine 13): stricter manifest checks, no lost settings, and every run ends with
  a clear result. The updater itself is only
  replaced by installing the zip, so install this version that way once.
- **A malformed entry in Extra environment no longer keeps the daemon down** after a restart.
- **The daemon starts however late you unlock.** It used to give up 15 minutes after boot.
- **A failed read of the settings can no longer be saved back** over the real configuration as all-off.
- **Two quick taps on Remove can no longer delete the wrong key**, and a double tap on Save restarts once.
- **A port or address the daemon cannot start with is rolled back** to the last one that worked, at boot and
  with Action too, instead of keeping it down. Of the old and new login options, the stricter ones apply.
- **An incomplete public key is refused**, and pasting several keys adds all of them.
- **An invalid port is refused** instead of being saved and silently replaced by 2222.
- **Start and Restart report a failure** instead of showing Stopped with no reason, and Restart says so when
  the daemon is disabled.
- **Extra environment can no longer change the daemon itself.** A name such as `PORT` or `PASSWORD_AUTH` in
  `EXTRA_ENV` reached the settings the daemon was launched with. It now only reaches the sessions, and names
  starting with `DROPBEAR_` are ignored.
- **Two starts can no longer run into each other.** The boot retry, the Action button and the WebUI wait
  for one another, so a daemon switched off while a start was under way stays off.
- **A config with a syntax error no longer takes the module down.** Nothing is started from it and the
  daemon that is running keeps serving.
- **A status that answers late no longer repaints a newer one**, a failed restart is no longer hidden by
  the reload that follows a save, and repeated taps on Stop make one stop.
- **A custom identity that was switched off no longer survives** a restart issued from an SSH session.
- **The page no longer freezes while it opens** in managers that block it during each command.
- **Changing the language keeps unsaved settings**, and the Updates panel returns to English.
- **A full disk can no longer truncate the key or password file** while an entry is being changed.

## [v1.21] (2026-12-22)

### Added
- **The Updates panel speaks all 22 languages.** Its own strings stayed English before. They now
  follow the interface language like the rest of the WebUI.

### Changed
- **The About tab was rebuilt** into clear sections (privacy note, project, related modules,
  contacts) in the fleet card layout.
- **The interface scale is now a live slider** with a running percentage, in the Interface tab.
- **The manager Action button starts the daemon only when it is stopped** and reports when it is
  already running, instead of restarting it and dropping open SSH sessions.

### Fixed
- **Opening the WebUI no longer freezes it** while the updater checks for updates. The check now
  runs in the background.
- **The Action button no longer reports a false failure** while the daemon is still coming up.
- **The Settings host-key type dropdown uses the themed popup** like the other dropdowns.
- **The About privacy note mirrors correctly in right-to-left layouts** (Arabic, Persian).
- **A corrupted numeric setting falls back to its documented default** instead of silently dropping
  the option, and the port is bounded to a valid range.

## [v1.20] (2026-12-18)

### Changed
- **The language and account dropdowns now use a themed popup** that matches the interface, in place
  of the native OS dropdown that ignored the theme.

### Fixed
- **Embedded panels re-localize the moment you switch language.** The Updates panel no longer keeps the
  previous language until the WebUI is reopened.

## [v1.19] (2026-12-15)

### Fixed
- **Right-to-left layouts (Arabic, Persian) now mirror correctly.** The status grid and the mode pill
  follow the reading direction.
- **The navigation and password-strength accessibility labels, and the loading placeholder, now follow
  the chosen language** (they were fixed English before).

### Changed
- **The reproducible build verifies every downloaded source against a pinned SHA-256** (zlib, rsync,
  OpenSSH), so a tampered or swapped archive aborts the build.

## [v1.18] (2026-12-11)

### Added
- **The WebUI is now available in 21 languages besides English,** with a language selector in Settings.
- **An interface-scale control in Settings,** to size the UI up or down.

### Changed
- **The WebUI adopts the shared fleet shell** (theme, scale, the i18n engine and self-hosted fonts), so it
  reads and behaves consistently with the other VD modules. The daemon, the root bridge and every existing
  control are unchanged.

### Fixed
- **The status readout refreshes correctly after Start, Stop and Restart.**

## [v1.17] (2026-12-10)

### Added
- **A new About tab in the WebUI, with a See also list of the sibling VD modules.** Each entry links to
  its repository with a short description.

### Changed
- **The Dropbear SSH daemon is rebuilt from upstream 2026.95** (was 2026.94), with the VD patch set
  reconciled to the new tree. The binaries stay reproducible and CI-verified byte-for-byte.
- **VDLU update engine 10: the stale-plan self-heal now also runs before a pre-reboot `run`/`resume`.** A
  module reflashed to a higher versionCode can no longer resume a stale downgrade plan left from before
  the reflash.

## [v1.16] (2026-12-09)

### Changed
- **The session home defaults to `/data/adb` when the config does not set it.** A live configuration
  missing `HOME_DIR` now lands the session on `/data/adb` (the same value fresh installs ship), instead
  of falling back to `/`.

### Fixed
- **Adding a public key no longer silently drops one that is a substring of an existing entry.** The
  duplicate check is now a whole-line match, so a distinct `authorized_keys` key is never mistaken for a
  duplicate and skipped.
- **`EXTRA_ENV` values are kept literal.** A glob metacharacter in an extra environment value (for
  example `MSG=*`) is no longer pathname-expanded against the daemon's working directory.

## [v1.15.2] (2026-12-01)

### Changed
- **The shipped SSH binaries are now reproducibly built from source in CI.** The daemon and the
  file-transfer tools (`sftp-server`, `scp`, `rsync`) compile deterministically (fixed build epoch,
  build-path remapping, no build-id) with a pinned NDK, and a CI job rebuilds them from this source
  and asserts they are byte-for-byte identical to the shipped binaries. No functional or behaviour
  change, and this makes the root binaries fully auditable (no opaque prebuilt blob).

## [v1.15.1] (2026-11-29)

### Changed
- **The flashless update engine reports check errors gracefully.** The WebUI's update check now always
  gets a parseable status (busy, offline or check-failed) within a bounded time instead of an empty
  response, so a transient or concurrent check never leaves the Updates panel stuck. The SSH daemon is
  unchanged.

## [v1.15] (2026-11-26)

### Added
- **The `HOME_DIR` and `LOGIN_SHELL` settings now take effect.** A new auditable Dropbear patch lets an
  absolute `HOME_DIR` set the session's `HOME` and starting directory, and an absolute `LOGIN_SHELL` set
  the login shell (both the `SHELL` variable and the shell actually run). Android's bionic ships no
  `/etc/passwd`, so Dropbear forced root's home to `/` and a fixed shell, which silently ignored both
  settings. `HOME_DIR` now defaults to `/data/adb`, and blank keeps the account default (`/` for root).

### Changed
- **Dropped RSA from the host-key types, for security.** Only `ed25519` and `ECDSA` are offered now:
  RSA's legacy `ssh-rsa` (SHA-1) signatures are insecure, and these two are modern, much stronger and
  faster. (RSA is not swept from the codebase: client keys using the secure `rsa-sha2` signatures still
  authenticate, only the host-key option was removed.)

### Fixed
- **Turning public-key login off now fully disables it.** It no longer falls back to Dropbear's built-in
  `~/.ssh/authorized_keys`, so off means off.

## [v1.14] (2026-11-26)

### Changed
- **Updated the flashless updater engine to ENGINE_VERSION 8.** Incremental updates now trim the
  download plan per ABI (a pruned, single-ABI install drops the other ABIs' additions instead of
  re-fetching the full universal tree), and the engine never reverts a module that is already ahead
  of its feed, with a boot-time self-heal of a stale downgrade plan. The SSH daemon is unchanged.

### Documentation
- Canonicalized the READMEs across all 22 languages, added WebUI screenshots, and translated the
  app-freezer-cgroup architecture note into every language.

## [v1.13] (2026-11-25)

### Fixed
- **The daemon no longer inherits the manager app's freezer cgroup.** Starting or restarting it
  from the manager's Action button or the WebUI forked dropbear inside the manager app's cgroup
  (`/sys/fs/cgroup/apps/uid_<n>/pid_<m>`). When Android cached the manager it froze that whole
  group, and the frozen daemon kept its listening socket open while never accepting a connection:
  clients finished the TCP handshake, printed `Connection established ... Local version string`,
  and then hung indefinitely because the banner never arrived. The spawn path now moves itself to
  the root cgroup (which the freezer never touches) before forking, so the daemon survives the
  manager being put to sleep. `setsid` was never enough: it detaches the session, not the cgroup.
  Diagnosed and fixed by Konstantin Nikiforov (@helllamer, GitHub PR #3).

## [v1.12] (2026-11-24)

### Changed
- **Updated the flashless updater engine to ENGINE_VERSION 5.** A stricter trust-anchor rule when
  verifying the update manifest, clearer and smaller TLS diagnostics, the apply step now defers while
  the module is busy instead of failing, and tighter download size ceilings (128 MiB / 2 MiB). The SSH
  daemon itself is unchanged.

## [v1.11] (2026-11-22)

### Fixed
- **Stopping or restarting the daemon no longer deletes the `/dev/null` device node.** The daemon ran with
  `-P /dev/null`, and Dropbear unlinks its pid file when it exits, so every stop/restart removed the
  `/dev/null` character device. The next root-side `> /dev/null` redirect then recreated it as a regular
  `0644` file, and from then on every process that opened `/dev/null` failed with `EACCES`, the zygote
  aborted and apps died at launch with no crash record until a reboot. The pid file now lives in the module
  state dir. Reported and fixed by Konstantin Nikiforov (@helllamer, GitHub PR #2).

## [v1.10] (2026-11-19)

### Added
- **Flash-time integrity gate.** Every shipped file now carries a per-file `.sha256` companion, and the
  installer verifies them and aborts the flash on any mismatch (a corrupted or truncated download). It skips
  cleanly when the flash environment has no `sha256sum -c`, so a legitimate install is never blocked.
- **Light and dark theme for the WebUI.** It follows the device theme by default and a header toggle cycles
  System / Dark / Light, remembered across visits.
- **Accessibility pass on the WebUI:** the tabs are a proper ARIA tablist with arrow-key navigation, the
  setting switches have names, status toasts are announced, and there is a visible keyboard focus ring.

### Fixed
- **Saving settings from the WebUI no longer silently drops the last field.** Choosing a non-default host-key
  type (or any setting that happens to be last in the form) is now written to the config instead of reverting
  on the next load.
- The WebUI now reports a real error if writing a key or password fails (it no longer shows success on a failed
  save), and the ksu.exec command boundary is hardened with explicit argument quoting.

### Changed
- Updated the flashless updater engine. It now builds a CA bundle from the device trust store, so update
  checks verify over HTTPS even on devices without a system CA store, plus hardened manifest handling.

## [v1.09] (2026-11-17)

### Security
- **Hardened the flashless updater's manifest verification.** The signature-profile check now fails closed on
  any unexpected value (a corrupted or malformed `profile` no longer degrades to best-effort verification), and
  every manifest is now bound to its own module id, so a manifest signed for a different module cannot be applied
  to this one. The normal update path was already signature-checked, these close edge cases around a corrupted
  config value and cross-module or MITM feed scenarios.

### Added
- **`PASS_ENV` setting (on by default), the SSH session inherits the daemon's environment.** With it on
  (dropbear `-e`), a login session sees the platform environment the module service was started with, so tools
  run over SSH that shell out to the Android framework (`am`, `content`, `pm`) work instead of failing silently
  with empty output. Turn it off for a leaner, bare login environment. Settable from the WebUI Settings tab.

### Fixed
- The WebUI no longer interrupts an in-progress update to prompt for a reboot.
- Network-type classification now handles IPv6-only Wi-Fi (464XLAT) correctly, so such a link is no longer
  misread as mobile data.

## [v1.08] (2026-11-17)

### Fixed
- **Number inputs are legible again in the WebUI.** The boot-retry fields in the Updates tab used unstyled
  number inputs that rendered with poor contrast on some devices, they now match the other form controls.

### Changed
- Added an Apache-2.0 SPDX and copyright header to the flashless updater engine and the WebUI widget, in
  line with the rest of the project. No behaviour change.

## [v1.07] (2026-11-16)

### Added
- **Choose which networks the flashless updater may download on.** A new `net_policy` setting (and a selector
  in the WebUI Updates tab) decides when the updater is allowed to fetch: `any` (Wi-Fi or mobile, the default
  and the previous behaviour), `wifi` (only on Wi-Fi), or `mobile` (only on mobile data). It classifies the
  active route with a kernel routing-table lookup, so it costs no packet and wakes no radio, and it gates only
  the download (and the boot retry probe), checking for a new version still works on any network, and a fetch
  on a disallowed network is simply deferred and resumed later.

### Changed
- **`net_policy` replaces `allow_metered`.** The old `allow_metered` flag was never actually consulted by the
  updater, `net_policy` is the real, three-way control that supersedes it.

## [v1.06] (2026-11-16)

### Changed
- **The boot update retry is now patient and battery-friendly.** When the device boots offline, the flashless
  updater waits for the network without holding anything: no lock (a manual check or update stays unblocked)
  and no wakelock, so it costs essentially no battery while it waits. It only spends a fetch once a cheap
  routing-table probe shows the network is actually up (no blind radio wake-ups), and a connect timeout keeps
  it from hanging on a captive portal. Because nothing is pinned, the cap is now generous: **`boot_retry_minutes`
  defaults to 1440** (24 hours of awake-time, so it simply catches you the next time you connect, `0` still
  turns it off). `boot_retry_interval` stays 30s.

## [v1.05] (2026-11-16)

### Fixed
- **Public-key login now works in the default (AFU) mode.** Dropbear checks the ownership and permissions of
  every parent directory of `authorized_keys` and rejects any that is group-writable or not owned by root;
  Android's `/data` tree is system-owned and group-writable (`0771`), so a keys file stored there (where the
  module keeps its secrets, on credential- or device-encrypted storage) was rejected and every key was
  refused with `Permission denied (publickey)`, while password login still worked. The daemon now reaches the
  keys through a root-owned, `0700` shim on `/dev` (tmpfs), so the directory chain Dropbear walks is clean
  while the real key file's own ownership and permissions are still enforced. Reported in #1, thanks for the
  precise diagnosis and the minimal reproducer.

### Added
- **Boot update retry-until-online.** If the device boots offline, the flashless updater keeps retrying the
  update check instead of giving up until the next boot. It only retries a genuine network failure (never a
  bad manifest, signature or downgrade), sleeps between tries so it never busies the CPU, and runs in the
  background so boot is never delayed. Two new options on the Updates tab set the pace: **Boot retry every**
  (seconds between tries, default 30) and **Boot retry up to** (minutes, default 15, `0` turns it off).

## [v1.04] (2026-11-16)

### Added
- **The WebUI is organised into tabs.** Status, Settings, Keys, Passwords and Updates each live on their
  own tab instead of one long scroll, so the page is easier to read on a phone. The root-shell warning
  stays pinned above the tabs.

### Fixed
- **The Updates panel no longer gets stuck on "preparing updater".** A finished update run that left no
  terminal journal entry kept the progress toast spinning, the updater widget now detects a stalled run and
  clears it or offers to resume.
- **A check no longer reports "check failed" when the device is newer than the feed.** Being ahead of the
  published update is a benign state, the updater now shows "newer than the feed" instead of an error (more
  visible now that the open-the-WebUI check is on by default).

### Changed
- **Checking for updates when the WebUI opens is now on by default.** New installs enable
  `auto_on_webui_open`, so the module looks for a flashless update each time you open its WebUI, existing
  installs keep whatever they had. Turn it off in the config if you prefer manual checks.

## [v1.03] (2026-11-15)

### Added
- **Flashless incremental updates (VD Live Update).** Between releases the module can update itself by
  fetching only the files that changed, each verified against a signed manifest, without reflashing the
  full zip. The signature check uses a tiny vendored `ed25519-mini` verifier (TweetNaCl), blobs are
  decompressed with the device's toybox `gzip`, the one network tool, a static `curl`, is fetched on
  demand from a signed tools-feed rather than shipped. The flashable zip stays the install and fallback
  path, so the updater is always optional.

### Changed
- **The README set is paired across all 22 languages.** The Documentation section now links the wiki
  (translations point at their language-prefixed pages) instead of the in-repo markdown, with a top
  navigation bar and a bold language switcher, matching the layout of the other modules.

## [v1.02] (2026-11-13)

### Added
- The bundled components' license texts now ship inside the flashable module (`module/licenses/`), along
  with the module's `LICENSE`, `NOTICE` and `THIRD-PARTY-NOTICES.md`, so the GPL-3.0 `rsync` binary travels
  with its license as the GPL requires.

### Fixed
- **SFTP no longer crashes the session (the bundled `sftp-server` SIGSEGV'd at startup).** On Android,
  bionic's `getpwuid()` returns a `NULL` `pw_gecos`, and OpenSSH's `pwcopy()` guards `pw_passwd` but
  not `pw_gecos`, so `sftp-server` hit `xstrdup(NULL)` the moment a session opened. (`scp` over the
  legacy protocol was unaffected: its path never calls `pwcopy`.) The bundle build now patches
  `pwcopy()` to null-coalesce `pw_gecos`.
- **The public-key login toggle now takes effect.** With `PUBKEY_AUTH` off, no `authorized_keys` file is
  exported, so no key authenticates, before, the toggle did nothing.
- **Config values are validated before they reach the daemon.** `HOSTKEY_TYPE` and `RECEIVE_WINDOW` are
  checked (type against the allowed set, window numeric), so a value with a space can no longer split
  into extra daemon flags.
- The manager Action and the daemon log now print a real listen summary, and `add-key` keeps only the
  first line of a pasted key.

### Changed
- **Login privilege is a choice.** A session runs as the account you authenticate as: **root** by default,
  or a lower-privilege Android account (`shell`, `system`). The README set (22 languages), the docs, the
  WebUI and the release notes now say so, instead of claiming that every login is root.
- **WebUI: simpler, safer credential forms.** The PBKDF2 iteration count is no longer a user field. It
  is fixed at a safe 600000 (OWASP 2023 floor for PBKDF2-HMAC-SHA256), computed in the page as before;
  older hashes keep verifying because the server reads the iteration count stored in each hash. The
  password-account **User** is now a dropdown of the accounts Android resolves (`root`, `shell`, `system`,
  default `root`) instead of free text.

### Removed
- **`LOGIN_USER` setting.** It never reached the daemon (the session account follows the SSH login name
  the client presents, resolved via `getpwnam`), so it was a no-op knob. Removed from the config, the
  WebUI and the docs, the account is set by the password/key entry and the username on connection.

## [v1.01] (2026-11-13)

### Fixed
- **SFTP, sftp-based scp and rsync now work over the connection.** The server pointed its SFTP
  subsystem at `/usr/libexec/sftp-server` (which does not exist on Android), and the bundled tools were
  not on the session `PATH`, so `scp`/`sftp` failed. The build now compiles `SFTPSERVER_PATH` and the
  module's own `bin` dir into both `DEFAULT_PATH` **and `DEFAULT_ROOT_PATH`** (every login here is root,
  so the root path is the one that applies), and the launcher symlinks the ABI's
  `sftp-server`/`scp`/`rsync` there at start.

## [v1.00] (2026-11-13)

First public release.

### Added
- Initial module scaffold: a config-driven, single-daemon launcher, independent of any other module.
- Core library (`common/vddropbear.sh`): configuration load with safe built-in defaults, secret-store
  resolution (credential-encrypted `/data/misc_ce` by default, device-encrypted `/data/adb` only in the
  opt-in BFU mode), single-instance daemon lifecycle (start / stop / status / restart), and a Dropbear
  argument vector built entirely from the configuration.
- `service.sh`: boot entry that honours the BFU/AFU start policy and, in AFU mode, waits for the user's
  credential-encrypted storage to unlock without stalling boot.
- `action.sh`: manager "Action" (re)launch that never blocks on stdin and spawns the daemon in its own
  session so the manager returns.
- Installer (`customize.sh` + `META-INF`), `uninstall.sh`, and a fully documented default config.
- Public-repository scaffolding: family-format `README`, Apache-2.0 `LICENSE`, this changelog,
  `SECURITY.md`, `CONTRIBUTING.md`, and an SPDX header on every file.
- **Four-ABI support**: `arm64-v8a`, `armeabi-v7a`, `x86`, `x86_64`, covering every device and
  emulator.
- Build pipeline: `scripts/build.sh` and `scripts/build-bundles.sh` cross-compile **dynamic** binaries
  (linked against bionic) for all ABIs, a CI workflow rebuilds, packages the module zip, names the
  artifact with the version, publishes a GitHub Release on a `v*` tag (with a per-file sha256 list),
  and tracks upstream. The auditable patch set is documented in `patches/`.
- **Composable listen/bind model**: loopback, all interfaces, IPv4/IPv6 family filters and specific
  addresses (each with an optional per-bind port) can be mixed freely, a safety net binds loopback
  rather than every interface if the user clears all options.
- **Bundled file-transfer tools**: `sftp-server`, `scp` and `rsync`, so SFTP, sshfs, GUI clients and
  backups work over the same connection.
- `THIRD-PARTY-NOTICES.md` documenting every bundled component's license and the GPL-3.0 compliance
  for rsync (mere aggregation: the Apache-2.0 module is unaffected).
- **Auditable patch set** against upstream Dropbear:
  - `0001`: neutral, configurable SSH identity (`DROPBEAR_IDENT`), so scanners cannot fingerprint the
    exact server or version.
  - `0002`: read `authorized_keys` from `DROPBEAR_AUTHKEYS`, decoupling keys from Android's account
    model and letting them live on CE or DE storage.
  - `0003`: password auth against a hash file (`DROPBEAR_PASSWD_FILE`) using **PBKDF2-HMAC-SHA256**
    (Dropbear's own libtomcrypt), replacing the system `crypt()`/shadow that bionic lacks, a public,
    documented format with no obfuscation.
- **WebUI** (`module/webroot/index.html` + `common/vddb-webui.sh` backend): live status and daemon
  **start / stop / restart**, the **BFU/AFU start toggle**, every setting, authorized-key management,
  and password accounts whose PBKDF2 hashes are computed in the page with WebCrypto, the clear-text
  password never leaves the browser. Data crosses the `ksu.exec` bridge base64-encoded.
- **AI-agents use case** documented: a standing SSH root endpoint lets an autonomous agent operate the
  device over the network, with none of ADB's tether or self-exposing debug flags.
- Project logos (`webroot/assets/logo-{icon,wordmark}.svg`).
- **Documentation**: a `docs/` set (User guide, Configuration, Architecture, File structure, AI agents,
  Building), a Code of Conduct and GitHub issue/PR templates, the README and docs are translated into
  **21 languages**, and the project wiki is kept in sync from `docs/` automatically.

### Security
- Password login is disabled at runtime by default, keys are the default. When enabled, only a salted,
  high-iteration PBKDF2 hash is stored, never the password.
- Secrets default to credential-encrypted storage, the device-encrypted fallback is opt-in (BFU) and
  documented as an exposure trade-off.

### Notes
- Runs on KernelSU, APatch and Magisk.
- Binaries are **dynamic** (linked against bionic), static-PIE binaries SIGSEGV on-device. Interactive
  PTYs need no patch (`openpty` is auto-detected), and the `-E` flag is dropped (the server is built
  `--disable-syslog`). Validated end-to-end on a real arm64 device: password login succeeds and a wrong
  password is rejected.

<!-- doc-footer -->

---

> _This documentation was generated with Claude (Anthropic) and is maintained by VD171. Corrections and improvements are welcome, see [CONTRIBUTING.md](CONTRIBUTING.md)._
