#!/system/bin/sh
# ======================================================================
#  VD Dropbear  ::  standalone, configurable rooted SSH daemon
#  A private SSH server for KernelSU/APatch/Magisk. No invasive ADB exposure.
#  Core library: config, secret-store resolution, daemon lifecycle, argv builder.
#
#  Copyright (C) 2026  VD171
#  SPDX-License-Identifier: Apache-2.0
#
#  Licensed under the Apache License, Version 2.0; you may obtain a copy at
#  http://www.apache.org/licenses/LICENSE-2.0
#
#  Site           : https://vd171.ru
#  Site           : https://vd.priv8.ru
#  Site           : https://vd171.github.io/VD-Modules/
#  Source         : https://github.com/VD171/VD-dropbear
#  GitHub         : @VD171 https://github.com/VD171
#  XDA-Developers : @VD171 https://xdaforums.com/m/vd171.4699873/
#  XDA thread     : https://xdaforums.com/t/VD-Dropbear.4808524/
#  Telegram       : @VD_Priv8 https://t.me/VD_Priv8
#  Channel        : @Priv8_VD https://t.me/Priv8_VD
#  Discord        : @VD.Priv8 https://discord.com/users/1296831918989639721
#  E-mail         : vd.priv8@pm.me
# ======================================================================
# Sourced by service.sh / action.sh / the WebUI backend.
# POSIX sh (Android mksh). No external deps beyond the shipped binaries + toybox.
#
# Responsibilities:
#   - locate the module, the persistent config and the secret store (DE vs CE, per BFU/AFU mode)
#   - load configuration (shipped defaults, then the user's persistent overrides)
#   - manage exactly ONE daemon instance (start / stop / status / restart)
#   - turn the configuration into a dropbear argument vector
#
# Security model (see README):
#   - settings are not secret and live on DE storage (readable at boot).
#   - secrets (host keys, authorized_keys, password hashes) live on CE storage
#     (/data/misc_ce, unlocked only after the user unlocks the device) UNLESS the user
#     opts into START_IN_BFU, in which case they live on DE storage and are readable
#     before first unlock, a deliberate, documented exposure trade-off.

# Root managers run module scripts with umask 0, which would leave everything writable by all.
umask 022

VDDB_NAME="vddropbear"
VDDB_PROC="vddropbear"          # argv[0] the daemon runs under (status/stop match this exactly)

# --- locations -------------------------------------------------------------
# MODDIR is passed by the caller when known, fall back to the standard module path.
[ -n "$MODDIR" ] || MODDIR="/data/adb/modules/$VDDB_NAME"
# Pick the binary dir for this device/emulator ABI. ro.product.cpu.abi already
# reports one of arm64-v8a / armeabi-v7a / x86_64 / x86, which are exactly our dir
# names, fall back to armeabi-v7a if that ABI was not shipped.
VDDB_ABI="$(getprop ro.product.cpu.abi 2>/dev/null)"
[ -d "$MODDIR/bin/$VDDB_ABI" ] || VDDB_ABI="armeabi-v7a"
VDDB_BIN_DIR="$MODDIR/bin/$VDDB_ABI"
# The server binary is shipped under the name "vddropbear" so its process name
# (comm) is exactly that: mksh has no `exec -a`, so this is how pgrep -x matches it.
VDDB_DROPBEAR="$VDDB_BIN_DIR/vddropbear"
VDDB_KEYGEN="$VDDB_BIN_DIR/dropbearkey"
# setsid puts the daemon in its own session so the KSU manager's Action does not
# block on the action's process group. Prefer the shipped toybox, else the system one.
if [ -x "$VDDB_BIN_DIR/toybox" ]; then VDDB_TOYBOX="$VDDB_BIN_DIR/toybox"; else VDDB_TOYBOX="/system/bin/toybox"; fi

# Persistent DE store: settings + runtime state + (only in BFU mode) secrets.
# Lives outside the module dir so it survives module updates/removal.
VDDB_DATA="/data/adb/$VDDB_NAME"
VDDB_CONFIG="$VDDB_DATA/config"
VDDB_GOOD="$VDDB_DATA/config.good"         # the last config the daemon really started with
VDDB_STATE="$VDDB_DATA/state"
VDDB_LOG="$VDDB_STATE/daemon.log"
VDDB_LOG_MAX=1048576                        # past this size only the newest quarter is kept
VDDB_BOOT_RETRY="$VDDB_STATE/boot-retry"   # marks the background retry of a failed start at boot
VDDB_LOCK="/dev/$VDDB_NAME.lock"           # one start or stop at a time (tmpfs: a reboot always clears it)
VDDB_PIDFILE="$VDDB_STATE/vddropbear.pid"  # written by the listener itself, removed when it exits
VDDB_DE_SECRET="$VDDB_DATA/secret"          # used only when START_IN_BFU=1

# Credential-encrypted store: the secure default home for secrets (AFU only).
VDDB_CE_SECRET="/data/misc_ce/0/$VDDB_NAME/secret"

# --- small helpers ---------------------------------------------------------
vddb_log() { echo "$(date '+%Y-%m-%d %H:%M:%S') $*" >> "$VDDB_LOG" 2>/dev/null; }

# True once user 0's credential-encrypted storage is available (i.e. after unlock).
vddb_ce_ready() { [ "$(getprop sys.user.0.ce_available 2>/dev/null)" = "true" ]; }

# --- configuration ---------------------------------------------------------
# Defaults are defined here so a missing/partial config file can never leave a
# value unset. The shipped common/config.default documents every key for users;
# this block is the authoritative fallback.
vddb_defaults() {
    ENABLED=1
    START_IN_BFU=0
    PORT=2222
    # Listening is composable: any combination of the toggles below is allowed,
    # and they are merged into one set of binds. LISTEN_IPV4/IPV6 filter the family
    # of the loopback/all binds, specific addresses carry their own family and may
    # carry their own ":port". If nothing is selected we fall back to loopback.
    LISTEN_LOOPBACK=1           # localhost only (127.0.0.1 / ::1)
    LISTEN_ALL=0               # every interface (0.0.0.0 / ::), exposes the device
    LISTEN_IPV4=1
    LISTEN_IPV6=1
    LISTEN_ADDRESSES=""        # extra specific binds: "addr" (uses PORT) or "addr:port", comma-separated
    HIDE_IDENT=1
    IDENT_STRING=""             # empty => neutral built-in (set by the patched binary)
    PASSWORD_AUTH=0             # a login defaults to ROOT: keys are strongly preferred
    PUBKEY_AUTH=1
    MAX_AUTH_TRIES=3
    LOGIN_SHELL=""
    HOME_DIR=/data/adb
    EXTRA_ENV=""
    PASS_ENV=1                  # pass the daemon's environment on to login sessions (dropbear -e)
    IDLE_TIMEOUT=0
    KEEPALIVE=0
    ALLOW_LOCAL_FORWARD=0
    ALLOW_REMOTE_FORWARD=0
    GATEWAY_PORTS=0
    RECEIVE_WINDOW=""
    HOSTKEY_TYPE="ed25519"
}

vddb_load_config() {
    vddb_defaults
    # shellcheck disable=SC1090
    # A syntax error in a sourced file ends the shell, so a hand-edited config is checked first.
    VDDB_CONFIG_BAD=0
    if [ -f "$VDDB_CONFIG" ]; then
        if sh -n "$VDDB_CONFIG" 2>/dev/null; then . "$VDDB_CONFIG"; else VDDB_CONFIG_BAD=1; fi
    fi
    # Normalise the values that flow unquoted into the daemon argv.
    { [ "$PORT" -gt 0 ] && [ "$PORT" -le 65535 ]; } 2>/dev/null || PORT=2222
    case "$HOSTKEY_TYPE" in ed25519|ecdsa) ;; *) HOSTKEY_TYPE=ed25519 ;; esac
    case "$RECEIVE_WINDOW" in *[!0-9]*) RECEIVE_WINDOW= ;; esac
    # keep the numeric knobs numeric: a corrupt value would silently drop its flag in
    # vddb_build_args, so reset each to its documented default instead (for the auth
    # tries that also covers 0, which would mean Dropbear's laxer built-in of 10)
    case "$MAX_AUTH_TRIES" in ''|0|*[!0-9]*) MAX_AUTH_TRIES=3 ;; esac
    case "$IDLE_TIMEOUT"   in ''|*[!0-9]*) IDLE_TIMEOUT=0 ;; esac
    case "$KEEPALIVE"      in ''|*[!0-9]*) KEEPALIVE=0 ;; esac
}

# Resolve the active secret directory for the CURRENT boot stage + mode.
# BFU mode  -> DE store (readable before unlock, exposed: documented trade-off).
# AFU mode  -> CE store (unlocked only after the user authenticates).
vddb_secret_dir() {
    if [ "$START_IN_BFU" = "1" ]; then
        echo "$VDDB_DE_SECRET"
    else
        echo "$VDDB_CE_SECRET"
    fi
}

# --- host key --------------------------------------------------------------
vddb_hostkey_path() { echo "$(vddb_secret_dir)/hostkey_${HOSTKEY_TYPE}"; }

vddb_ensure_hostkey() {
    _d="$(vddb_secret_dir)"; _k="$(vddb_hostkey_path)"
    mkdir -p "$_d" 2>/dev/null; chmod 700 "$_d" 2>/dev/null
    if [ ! -s "$_k" ]; then
        vddb_log "generating $HOSTKEY_TYPE host key at $_k"
        "$VDDB_KEYGEN" -t "$HOSTKEY_TYPE" -f "$_k" >/dev/null 2>&1
        chmod 600 "$_k" 2>/dev/null
    fi
    [ -s "$_k" ]
}

# --- authorized_keys shim --------------------------------------------------
# Dropbear's checkpubkeyperms() walks every PARENT directory of the authorized_keys
# path and rejects any that is group/other-writable or not owned by root/the user.
# Android's /data tree is system-owned and group-writable (0771), so a keys file
# under /data (CE or DE) is rejected and pubkey auth fails. Expose it through a
# root-owned 0700 shim on tmpfs (/dev): the parent walk then sees a clean
# /dev/vddropbear -> /dev -> / chain, all root-owned and non-writable by others.
# The real key file is reachable only through that root-only 0700 shim dir, so no
# non-root process can substitute it (the shim, not the leaf's own mode, is what
# makes it safe, checkpubkeyperms checks the parents, not the file). tmpfs is
# recreated each start (service.sh), so it persists across reboots in practice.
# Falls back to the real path if the shim can't be made.
vddb_authkeys_link() {
    _real="$1"; _shim=/dev/vddropbear
    if mkdir -p "$_shim" 2>/dev/null && chmod 700 "$_shim" 2>/dev/null; then
        chown 0:0 "$_shim" 2>/dev/null
        ln -sfn "$_real" "$_shim/authorized_keys" 2>/dev/null && { echo "$_shim/authorized_keys"; return 0; }
    fi
    echo "$_real"
}

# --- argument vector -------------------------------------------------------
# Emits the dropbear argv (one token per line) from the loaded config.
# The patched binary honours DROPBEAR_AUTHKEYS / DROPBEAR_PASSWD_FILE / DROPBEAR_IDENT
# via the environment (exported by vddb_export_env), so paths stay config-driven.
vddb_build_args() {
    _sdir="$(vddb_secret_dir)"
    # host key
    printf '%s\n' -r "$(vddb_hostkey_path)"
    # composable listen binds: any mix of all / loopback / specific, filtered by family
    _bound=0
    if [ "$LISTEN_ALL" = "1" ]; then
        [ "$LISTEN_IPV4" = "1" ] && { printf '%s\n' -p "0.0.0.0:$PORT"; _bound=1; }
        [ "$LISTEN_IPV6" = "1" ] && { printf '%s\n' -p "[::]:$PORT";    _bound=1; }
    elif [ "$LISTEN_LOOPBACK" = "1" ]; then
        [ "$LISTEN_IPV4" = "1" ] && { printf '%s\n' -p "127.0.0.1:$PORT"; _bound=1; }
        [ "$LISTEN_IPV6" = "1" ] && { printf '%s\n' -p "[::1]:$PORT";     _bound=1; }
    fi
    for _b in $(echo "$LISTEN_ADDRESSES" | tr ',' ' '); do
        [ -n "$_b" ] || continue
        case "$_b" in
            *]:[0-9]*)  : ;;                  # [ipv6]:port already complete
            \[*\])      _b="$_b:$PORT" ;;      # [ipv6] without a port
            *:*:*)      _b="[$_b]:$PORT" ;;    # bare ipv6 -> bracket it and add the port
            *:[0-9]*)   : ;;                  # ipv4:port already complete
            *)          _b="$_b:$PORT" ;;      # ipv4 without a port
        esac
        printf '%s\n' -p "$_b"; _bound=1
    done
    # Safety net: if the user cleared every option, bind loopback rather than
    # letting dropbear fall back to listening on every interface.
    [ "$_bound" = "1" ] || printf '%s\n' -p "127.0.0.1:$PORT"
    # Foreground + log to stderr (captured by service.sh). The pid file MUST go to the state
    # dir, never /dev/null: dropbear unlinks its pid file on exit, so `-P /dev/null` deleted
    # the /dev/null char device each restart -> every app died at launch until reboot.
    printf '%s\n' -F -P "$VDDB_PIDFILE"
    # pass the server process environment on to login sessions (dropbear -e). A rooted ops
    # daemon is started by the module service with the platform environment set (on Android:
    # BOOTCLASSPATH, ANDROID_ROOT/DATA, etc.), tools launched over SSH that fork app_process
    # (am, content, pm instrument) need it, and a bare login env silently breaks them.
    [ "$PASS_ENV" = "1" ] && printf '%s\n' -e
    # auth policy
    [ "$PASSWORD_AUTH" = "1" ] || printf '%s\n' -s          # -s disables password auth
    [ "$MAX_AUTH_TRIES" -gt 0 ] 2>/dev/null && printf '%s\n' -T "$MAX_AUTH_TRIES"
    # forwarding (vectors): off by default
    [ "$ALLOW_LOCAL_FORWARD" = "1" ]  || printf '%s\n' -j
    [ "$ALLOW_REMOTE_FORWARD" = "1" ] || printf '%s\n' -k
    [ "$GATEWAY_PORTS" = "1" ] && printf '%s\n' -a
    # session timers
    [ "$IDLE_TIMEOUT" -gt 0 ] 2>/dev/null && printf '%s\n' -I "$IDLE_TIMEOUT"
    [ "$KEEPALIVE" -gt 0 ] 2>/dev/null && printf '%s\n' -K "$KEEPALIVE"
    [ -n "$RECEIVE_WINDOW" ] && printf '%s\n' -W "$RECEIVE_WINDOW"
}

# Environment the daemon inherits (and passes to login sessions). Only ever called in the
# child that becomes the daemon: EXTRA_ENV may name anything, the settings included, and
# must not reach the shell that builds the arguments and reports the status.
vddb_export_env() {
    _sdir="$(vddb_secret_dir)"
    export HOME="${HOME_DIR:-$MODDIR}"
    # Session HOME + starting dir come from DROPBEAR_HOME (dropbear patch 0004): an
    # absolute HOME_DIR overrides root's passwd home (/), blank keeps /. Absolute only.
    case "$HOME_DIR" in /*) export DROPBEAR_HOME="$HOME_DIR" ;; *) unset DROPBEAR_HOME ;; esac
    # the bundled tools (scp/rsync/sftp-server) live under the module's stable bin dir
    case ":$PATH:" in
        *":$VDDB_DATA/bin:"*) ;;
        *) export PATH="$VDDB_DATA/bin:${PATH:-/system/bin:/system/xbin}" ;;
    esac
    # Public-key auth: point dropbear at the keys file only when the toggle is on.
    # With it off, no authorized_keys is exported, so no key authenticates.
    if [ "$PUBKEY_AUTH" = "1" ]; then
        export DROPBEAR_AUTHKEYS="$(vddb_authkeys_link "$_sdir/authorized_keys")"
    else
        # Off = off: point at a keys file that does not exist, so dropbear's built-in
        # ~/.ssh/authorized_keys fallback cannot authenticate either (true disable).
        export DROPBEAR_AUTHKEYS="$_sdir/.pubkey-disabled"
    fi
    export DROPBEAR_PASSWD_FILE="$_sdir/passwd"         # honoured by the VD patch
    # Cleared when off: a restart issued from an SSH session inherits the previous value.
    if [ "$HIDE_IDENT" = "1" ]; then export DROPBEAR_IDENT="${IDENT_STRING:-SSH-2.0-}"; else unset DROPBEAR_IDENT; fi
    # Login shell: DROPBEAR_SHELL (dropbear patch 0004) overrides the account shell
    # for the SHELL env and the exec'd shell. Absolute path only, blank keeps default.
    case "$LOGIN_SHELL" in /*) export DROPBEAR_SHELL="$LOGIN_SHELL" ;; *) unset DROPBEAR_SHELL ;; esac
    # extra "K=V;K2=V2" pairs
    if [ -n "$EXTRA_ENV" ]; then
        _IFS="$IFS"; IFS=';'; set -f
        for _kv in $EXTRA_ENV; do
            # `export` of a malformed name is fatal to the shell, which would leave the
            # daemon down after a restart: skip anything that is not NAME=value.
            case "$_kv" in *=*) ;; *) continue ;; esac
            # The variables that carry the login policy are not the user's to set here.
            case "${_kv%%=*}" in ''|[0-9]*|*[!A-Za-z0-9_]*|DROPBEAR_*|IFS) continue ;; esac
            ( export "$_kv" ) 2>/dev/null || continue      # a read-only name
            export "$_kv"
        done
        IFS="$_IFS"; set +f
    fi
}

# --- daemon lifecycle (single instance) ------------------------------------
# Every open SSH session is a fork of the listener with the same process name, and it
# outlives the listener. "Running" therefore means the LISTENER is up, never merely
# that some process carries the name.
_vddb_comm() { cat "/proc/$1/comm" 2>/dev/null; }
_vddb_ppid() { sed -n 's/^PPid:[[:space:]]*//p' "/proc/$1/status" 2>/dev/null; }

# True if the process owns a listening TCP socket (state 0A).
_vddb_listens() {
    for _ino in $(ls -l "/proc/$1/fd" 2>/dev/null | sed -n 's/.*socket:\[\([0-9]*\)\].*/\1/p'); do
        awk -v i="$_ino" '$4 == "0A" && $10 == i { f = 1 } END { exit !f }' /proc/net/tcp /proc/net/tcp6 2>/dev/null && return 0
    done
    return 1
}

# Pid of the listener, empty when it is down.
vddb_pid() {
    _lp=""
    [ -f "$VDDB_PIDFILE" ] && read -r _lp < "$VDDB_PIDFILE" 2>/dev/null
    case "$_lp" in
        ''|*[!0-9]*) ;;
        *)  if [ "$(_vddb_comm "$_lp")" = "$VDDB_PROC" ] && [ "$(_vddb_comm "$(_vddb_ppid "$_lp")")" != "$VDDB_PROC" ]; then
                echo "$_lp"; return 0
            fi ;;
    esac
    # Pid file lost or stale: identify the listener by its socket.
    for _lp in $(pgrep -x "$VDDB_PROC" 2>/dev/null); do
        [ "$(_vddb_comm "$(_vddb_ppid "$_lp")")" = "$VDDB_PROC" ] && continue
        _vddb_listens "$_lp" && { echo "$_lp"; return 0; }
    done
}
vddb_is_running() { [ -n "$(vddb_pid)" ]; }

# Terminate the given pids, forcing whatever is left after two seconds.
_vddb_kill() {
    [ "$#" -gt 0 ] || return 0
    kill "$@" 2>/dev/null
    _i=0
    while [ "$_i" -lt 10 ]; do
        _left=""
        for _q in "$@"; do [ "$(_vddb_comm "$_q")" = "$VDDB_PROC" ] && _left="$_left $_q"; done
        [ -n "$_left" ] || return 0
        _i=$((_i+1)); "$VDDB_TOYBOX" sleep 0.2 2>/dev/null
    done
    kill -9 $_left 2>/dev/null
}

# The IPv4 addresses of LISTEN_ADDRESSES the listener does not hold, as addr:port. One
# address can be absent (Wi-Fi down, tethering off) while the rest is up and the daemon
# runs. IPv6 entries are not checked.
vddb_missing_binds() {
    _p="$(vddb_pid)"; [ -n "$_p" ] || return 0
    _inos="$(ls -l "/proc/$_p/fd" 2>/dev/null | sed -n 's/.*socket:\[\([0-9]*\)\].*/\1/p' | tr '\n' ' ')"
    _miss=""
    for _b in $(echo "$LISTEN_ADDRESSES" | tr ',' ' '); do
        case "$_b" in *:*:*|\[*) continue ;; *:*) _bp="${_b##*:}"; _ba="${_b%:*}" ;; *) _bp="$PORT"; _ba="$_b" ;; esac
        case "$_ba.$_bp" in *[!0-9.]*) continue ;; esac
        _IFS="$IFS"; IFS=.; set -f; set -- $_ba; set +f; IFS="$_IFS"
        [ "$#" = 4 ] || continue
        _hex="$(printf '%02X%02X%02X%02X:%04X' "$4" "$3" "$2" "$1" "$_bp" 2>/dev/null)" || continue
        awk -v h="$_hex" -v inos="$_inos" 'BEGIN { n = split(inos, a, " "); for (i = 1; i <= n; i++) s[a[i]] = 1 }
            $4 == "0A" && $2 == h && ($10 in s) { f = 1 } END { exit !f }' /proc/net/tcp 2>/dev/null \
            || _miss="$_miss${_miss:+,}$_ba:$_bp"
    done
    echo "$_miss"
}
# True when one of those addresses is on the device now, so a restart can bind it.
_vddb_addr_present() { # addr:port,addr:port
    command -v ip >/dev/null 2>&1 || return 0
    _have="$(ip -4 -o addr show 2>/dev/null)"
    for _b in $(echo "$1" | tr ',' ' '); do
        case "$_have" in *"inet ${_b%:*}/"*) return 0 ;; esac
    done
    return 1
}

# One start or stop at a time. The boot retry, the Action button and the WebUI can meet,
# and two of them half way through each other leave a daemon nobody asked for.
vddb_lock() {
    _n=0
    while ! mkdir "$VDDB_LOCK" 2>/dev/null; do
        _h="$(cat "$VDDB_LOCK/pid" 2>/dev/null)"
        # the holder died, or never got to write its pid in five seconds
        if { [ -n "$_h" ] && [ ! -d "/proc/$_h" ]; } || { [ -z "$_h" ] && [ "$_n" -ge 25 ]; }; then
            rm -f "$VDDB_LOCK/pid" 2>/dev/null; rmdir "$VDDB_LOCK" 2>/dev/null; _n=0; continue
        fi
        _n=$((_n+1)); [ "$_n" -lt 300 ] || return 1
        "$VDDB_TOYBOX" sleep 0.2 2>/dev/null || sleep 1
    done
    vddb_own_pid; echo "$VDDB_OWN_PID" > "$VDDB_LOCK/pid" 2>/dev/null
    return 0
}
vddb_unlock() { rm -f "$VDDB_LOCK/pid" 2>/dev/null; rmdir "$VDDB_LOCK" 2>/dev/null; }

# Stop the listener only: open sessions survive, so a restart never cuts the
# connection it may have been issued from.
vddb_stop() {
    _p="$(vddb_pid)"
    [ -n "$_p" ] || return 0
    vddb_log "stopping daemon pid $_p"
    _vddb_kill "$_p"
    vddb_is_running && return 1
    rm -f "$VDDB_PIDFILE" 2>/dev/null
    return 0
}

# Stop everything, listener first so nothing new gets in, then every open session.
vddb_stop_all() { vddb_lock || return 1; _vddb_stop_all; _r=$?; vddb_unlock; return "$_r"; }
_vddb_stop_all() {
    vddb_stop
    _s="$(pgrep -x "$VDDB_PROC" 2>/dev/null)"
    [ -n "$_s" ] && { vddb_log "closing open sessions:" $_s; _vddb_kill $_s; }
    ! vddb_is_running
}

# The daemon starts in its own session and takes a moment to come up. Wait a short,
# bounded window so callers report what really happened.
vddb_wait_up() {
    _i=0
    while [ "$_i" -lt 25 ]; do
        vddb_is_running && return 0
        _i=$((_i+1)); "$VDDB_TOYBOX" sleep 0.2 2>/dev/null
    done
    vddb_is_running
}

# --- moving the secret store ------------------------------------------------
# START_IN_BFU selects the store, so changing it must carry the secrets along:
# otherwise the keys seem to vanish, the host key changes, and turning BFU off would
# leave a readable copy behind on DE storage. Two steps, so the config is switched
# only once the copy is complete, and the source is removed only after that.
vddb_copy_secrets() { # from to
    mkdir -p "$1" "$2" 2>/dev/null && chmod 700 "$1" "$2" 2>/dev/null || return 1
    for _f in "$1"/hostkey_* "$1"/authorized_keys "$1"/passwd; do
        [ -f "$_f" ] || continue
        case "$_f" in *.bak|*.new) continue ;; esac
        _t="$2/${_f##*/}"
        cp "$_f" "$_t.new" 2>/dev/null && chmod 600 "$_t.new" && cmp -s "$_f" "$_t.new" || { rm -f "$2"/*.new; return 1; }
    done
    # Set aside whatever an earlier switch left there, also what has no counterpart: an
    # old account must not become valid again. Kept on encrypted storage only. A host key
    # with no counterpart opens nothing, so it stays.
    for _t in "$2"/hostkey_* "$2"/authorized_keys "$2"/passwd; do
        [ -f "$_t" ] || continue
        case "$_t" in *.bak|*.new) continue ;; esac
        case "$_t" in */hostkey_*) [ -f "$_t.new" ] || continue ;; esac
        cp "$_t" "$VDDB_CE_SECRET/${_t##*/}.bak" 2>/dev/null && rm -f "$_t" || { rm -f "$2"/*.new; return 1; }
    done
    for _t in "$2"/*.new; do
        [ -f "$_t" ] || continue
        mv "$_t" "${_t%.new}" || return 1
    done
}
# With BFU off nothing belongs on DE storage, but switching it off used to leave the
# secrets there, readable before unlock. Move such leftovers to encrypted storage.
vddb_clear_de_leftovers() {
    [ "$START_IN_BFU" != "1" ] && [ -d "$VDDB_DE_SECRET" ] && vddb_ce_ready || return 0
    [ -s "$VDDB_CE_SECRET/authorized_keys" ] || [ -s "$VDDB_CE_SECRET/passwd" ] || return 0
    for _f in "$VDDB_DE_SECRET"/hostkey_* "$VDDB_DE_SECRET"/authorized_keys* "$VDDB_DE_SECRET"/passwd*; do
        [ -f "$_f" ] || continue
        _t="$VDDB_CE_SECRET/${_f##*/}"
        cp "$_f" "${_t%.bak}.bak" 2>/dev/null && rm -f "$_f" && vddb_log "moved leftover ${_f##*/} off DE storage"
    done
}
vddb_drop_secrets() {
    for _f in "$1"/hostkey_* "$1"/authorized_keys "$1"/passwd; do
        case "$_f" in *.bak) continue ;; esac
        rm -f "$_f" 2>/dev/null
    done
    # copies set aside may stay on encrypted storage, never on DE
    [ "$1" = "$VDDB_DE_SECRET" ] && rm -f "$1"/*.bak 2>/dev/null
    return 0
}

# A short human summary of where the daemon listens, for logs and the manager.
vddb_listen_summary() {
    _ls=""
    if [ "$LISTEN_ALL" = "1" ]; then
        _ls="all-interfaces"
    elif [ "$LISTEN_LOOPBACK" = "1" ]; then
        _ls="loopback"
    fi
    [ -n "$LISTEN_ADDRESSES" ] && _ls="${_ls:+$_ls,}$LISTEN_ADDRESSES"
    [ -n "$_ls" ] || _ls="loopback"
    printf '%s port %s' "$_ls" "$PORT"
}

# --- freezer isolation -----------------------------------------------------
# Android's CachedAppOptimizer freezes a cached app together with every process left
# in the app's cgroup. The manager's Action button and the WebUI both run inside the
# manager app, so a daemon (re)started from either inherits
# /sys/fs/cgroup/apps/uid_<manager-uid>/pid_<manager-pid> and is frozen with it a
# minute later. A frozen dropbear still owns its listening socket (the backlog lives
# in the kernel): TCP connects keep completing, but the process never accept()s them
# and never sends its identification banner, so clients hang forever at
# "Connection established ... Local version string" with no timeout of their own.
# /proc/<pid>/wchan then reads do_freezer_trap instead of do_select.
# setsid() detaches the session, not the cgroup, hence this step.
# The root cgroup is exempt from the freezer, so leave any /apps/* group before the
# daemon is forked and let the daemon inherit the exit. No-op when service.sh starts
# the daemon at boot (already at /) and wherever the platform has no freezer.
# The pid must be read by a builtin, in this shell: a command substitution would fork
# and report the (already dead) subshell's pid instead of ours.
vddb_own_pid() { read -r VDDB_OWN_PID _ < /proc/self/stat 2>/dev/null; }

vddb_escape_freezer() {
    [ -w /sys/fs/cgroup/cgroup.procs ] || return 0
    case "$(sed -n 's/^0:://p' /proc/self/cgroup 2>/dev/null)" in
        /apps/*) ;;
        *) return 0 ;;
    esac
    vddb_own_pid || return 1
    [ -n "$VDDB_OWN_PID" ] || return 1
    echo "$VDDB_OWN_PID" > /sys/fs/cgroup/cgroup.procs 2>/dev/null || return 1
    vddb_log "moved pid $VDDB_OWN_PID from an app cgroup to / (freezer escape)"
}

# The log only grows, so keep its tail. Rewritten in place: an open session that still
# holds the file keeps appending to it.
vddb_trim_log() {
    _sz="$(wc -c < "$VDDB_LOG" 2>/dev/null | tr -dc '0-9')"
    [ "${_sz:-0}" -gt "$VDDB_LOG_MAX" ] || return 0
    # never from an empty copy: on a full disk the tail is lost and the log would be wiped
    tail -c "$((VDDB_LOG_MAX / 4))" "$VDDB_LOG" 2>/dev/null | sed 1d > "$VDDB_LOG.tmp" 2>/dev/null
    [ -s "$VDDB_LOG.tmp" ] && cat "$VDDB_LOG.tmp" > "$VDDB_LOG"
    rm -f "$VDDB_LOG.tmp"
}

# Launch the single daemon in its own session (so the KSU manager's action.sh does
# not block waiting for the process group to drain), detached from stdio and outside
# any app freezer cgroup (see vddb_escape_freezer).
vddb_spawn() {
    mkdir -p "$VDDB_STATE" 2>/dev/null
    vddb_trim_log
    vddb_escape_freezer
    # Word-splitting here is intentional: every token is a flag or a normalised
    # value (PORT, HOSTKEY_TYPE and RECEIVE_WINDOW are validated in
    # vddb_load_config, binds are addr:port), none of which contain whitespace.
    # set -f disables globbing first: IPv6 binds like [::1]:PORT contain [ ] which
    # would otherwise be glob-expanded against the cwd.
    # Login sessions inherit the umask of the daemon, so it must not depend on who started it.
    umask 022
    set -f
    set -- "$VDDB_TOYBOX" setsid "$VDDB_DROPBEAR" $(vddb_build_args | tr '\n' ' ')
    set +f
    # The whole command line is fixed before the environment is touched.
    ( vddb_export_env; exec "$@" ) </dev/null >>"$VDDB_LOG" 2>&1 &
    vddb_log "spawned daemon (port $PORT, listen $(vddb_listen_summary), mode $([ "$START_IN_BFU" = 1 ] && echo BFU || echo AFU))"
}

# Expose the bundled file-transfer tools at a stable, ABI-correct path so the SFTP
# subsystem (SFTPSERVER_PATH) and the login PATH (DEFAULT_PATH) find them. This is
# what makes sftp, sftp-based scp and rsync work over the connection.
vddb_link_tools() {
    mkdir -p "$VDDB_DATA/bin" 2>/dev/null
    for _t in sftp-server scp rsync dropbearconvert; do
        [ -e "$VDDB_BIN_DIR/$_t" ] && ln -sf "$VDDB_BIN_DIR/$_t" "$VDDB_DATA/bin/$_t" 2>/dev/null
    done
}

# One attempt with the config as it is now. 0 = up, 1 = could not get ready (the old
# daemon keeps serving), 2 = launched but it did not come up, 3 = the config turns it off.
_vddb_try() {
    vddb_load_config
    [ "$VDDB_CONFIG_BAD" = 0 ] || { vddb_log "FATAL: the config has a syntax error, aborting"; return 1; }
    [ "$ENABLED" = "1" ] || return 3
    # Before stopping anything: with no host key the old daemon must keep serving.
    vddb_ensure_hostkey || { vddb_log "FATAL: no host key, aborting"; return 1; }
    vddb_clear_de_leftovers
    vddb_link_tools
    vddb_stop
    vddb_spawn
    vddb_wait_up || { vddb_log "FATAL: the daemon did not come up"; return 2; }
}

# Settings that can keep the daemon from starting: only these are rolled back.
VDDB_LAUNCH_KEYS="PORT LISTEN_LOOPBACK LISTEN_ALL LISTEN_IPV4 LISTEN_IPV6 LISTEN_ADDRESSES RECEIVE_WINDOW HOSTKEY_TYPE START_IN_BFU"

# The current config, launched the way the last working one was. The old addresses may be
# wider than the new ones, so together with them password login and forwarding stay on only
# if BOTH configs grant them. Key login follows the new config, and is kept from the old one
# when the new config wanted a password that is refused here: a way in must remain.
_vddb_merged_config() {
    cat "$VDDB_CONFIG"; echo
    (
        vddb_load_config
        _pw=$PASSWORD_AUTH; _pk=$PUBKEY_AUTH; _tries=$MAX_AUTH_TRIES
        _lf=$ALLOW_LOCAL_FORWARD; _rf=$ALLOW_REMOTE_FORWARD; _gw=$GATEWAY_PORTS
        VDDB_CONFIG="$VDDB_GOOD"; vddb_load_config
        # Password login refused here but wanted by the new config: keep a way in, by key.
        if [ "$_pw" = 1 ] && [ "$PASSWORD_AUTH" != 1 ]; then [ "$_pk" = 1 ] || _pk=$PUBKEY_AUTH; fi
        PUBKEY_AUTH=$_pk
        [ "$_pw" = 1 ] || PASSWORD_AUTH=0
        [ "$_lf" = 1 ] || ALLOW_LOCAL_FORWARD=0
        [ "$_rf" = 1 ] || ALLOW_REMOTE_FORWARD=0
        [ "$_gw" = 1 ] || GATEWAY_PORTS=0
        [ "$_tries" -ge "$MAX_AUTH_TRIES" ] || MAX_AUTH_TRIES=$_tries
        for _k in $VDDB_LAUNCH_KEYS PASSWORD_AUTH PUBKEY_AUTH MAX_AUTH_TRIES ALLOW_LOCAL_FORWARD ALLOW_REMOTE_FORWARD GATEWAY_PORTS; do
            eval "_v=\$$_k"
            printf "%s='%s'\n" "$_k" "$(printf '%s' "$_v" | sed "s/'/'\\\\''/g")"
        done
    )
}

# Full (re)start of the listener. 0 = up, 1 = failed, 2 = the config disables the daemon
# (which also closes whatever is still open), 3 = up, but with the launch settings of the
# last config that worked, because the current ones never did. When it is up, VDDB_MISSING
# lists the addresses it could not bind.
vddb_start() {
    vddb_lock || { vddb_log "another start or stop is still running"; return 1; }
    _vddb_start; _r=$?
    vddb_unlock
    return "$_r"
}
_vddb_off() { vddb_log "disabled (ENABLED=0), not starting"; _vddb_stop_all; return 2; }
# A config is recorded as good only when every address it names is being listened on.
_vddb_settle() {
    VDDB_MISSING="$(vddb_missing_binds)"
    [ -z "$VDDB_MISSING" ] || { vddb_log "up, but not listening on $VDDB_MISSING"; return 0; }
    [ -n "$1" ] || return 0
    cp "$VDDB_CONFIG" "$VDDB_GOOD.new" 2>/dev/null && chmod 600 "$VDDB_GOOD.new" && mv "$VDDB_GOOD.new" "$VDDB_GOOD"
    return 0
}
_vddb_start() {
    VDDB_MISSING=""
    # The user's own settings, left aside by a roll back that could not put them back.
    if [ -f "$VDDB_DATA/config.failed" ]; then vddb_load_config; vddb_install_config "$VDDB_DATA/config.failed"; fi
    vddb_load_config
    [ "$ENABLED" = "1" ] || { _vddb_off; return 2; }
    _vddb_try
    case "$?" in
        0)  _vddb_settle good; return 0 ;;
        1)  return 1 ;;
        3)  _vddb_off; return 2 ;;
    esac
    # A config that did start once is kept: the cause is passing (an address not there yet).
    [ -f "$VDDB_GOOD" ] && ! cmp -s "$VDDB_CONFIG" "$VDDB_GOOD" || return 1
    cp "$VDDB_CONFIG" "$VDDB_DATA/config.failed" 2>/dev/null && chmod 600 "$VDDB_DATA/config.failed" || return 1
    _vddb_merged_config > "$VDDB_DATA/config.new.$$" 2>/dev/null && chmod 600 "$VDDB_DATA/config.new.$$" \
        && vddb_install_config "$VDDB_DATA/config.new.$$" \
        || { rm -f "$VDDB_DATA/config.new.$$" "$VDDB_DATA/config.failed"; vddb_load_config; return 1; }
    vddb_log "went back to the last launch settings that worked"
    _vddb_try; _t=$?
    if [ "$_t" = 0 ]; then rm -f "$VDDB_DATA/config.failed"; _vddb_settle; return 3; fi
    # Not the settings then: leave the user's own in place.
    vddb_load_config; vddb_install_config "$VDDB_DATA/config.failed"; vddb_load_config
    [ "$_t" = 3 ] && { _vddb_off; return 2; }
    return 1
}
vddb_restart() { vddb_start; }

# Start at boot. What fails then may only be waiting for an address the device does not
# have yet (Wi-Fi still connecting, tethering off): the daemon is down, or up without one
# of its addresses. Keep trying in the background, less and less often, until every address
# is bound, the config turns the daemon off, or someone stops it by hand, which removes
# the marker. A start by hand leaves the retry alone: if it fails too, the retry still has
# to bring the daemon up. A newer loop takes the marker over.
vddb_boot_retry_off() { rm -f "$VDDB_BOOT_RETRY" 2>/dev/null; }
vddb_boot_start() {
    vddb_boot_retry_off
    vddb_start; _rc=$?
    { [ "$_rc" = 1 ] || [ -n "$VDDB_MISSING" ]; } || return "$_rc"
    (
        vddb_own_pid; _me="$VDDB_OWN_PID"
        [ -n "$_me" ] && echo "$_me" > "$VDDB_BOOT_RETRY" 2>/dev/null || exit 0
        vddb_log "the start at boot is not complete, trying again in the background"
        _w=5
        while :; do
            sleep "$_w"
            _w=$((_w * 2)); [ "$_w" -le 300 ] || _w=300
            vddb_lock || continue
            # Checked with the lock held: no start or stop by hand is half way through.
            [ "$(cat "$VDDB_BOOT_RETRY" 2>/dev/null)" = "$_me" ] || { vddb_unlock; exit 0; }
            vddb_load_config
            if vddb_is_running; then
                _m="$(vddb_missing_binds)"
                [ -n "$_m" ] || { vddb_unlock; break; }
                # Still absent: the daemon that is serving the other addresses is left alone.
                _vddb_addr_present "$_m" || { vddb_unlock; continue; }
            fi
            _vddb_start; _r=$?
            vddb_unlock
            { [ "$_r" = 1 ] || [ -n "$VDDB_MISSING" ]; } || break
        done
        [ "$(cat "$VDDB_BOOT_RETRY" 2>/dev/null)" = "$_me" ] && vddb_boot_retry_off
    ) </dev/null >/dev/null 2>&1 &
    return "$_rc"
}

# Put a config in place, carrying the secrets along when it selects the other store.
vddb_install_config() { # new-file
    _from="$(vddb_secret_dir)"
    START_IN_BFU="$(vddb_defaults; . "$1" >/dev/null 2>&1; echo "$START_IN_BFU")"
    _to="$(vddb_secret_dir)"
    if [ "$_from" != "$_to" ]; then
        vddb_ce_ready || return 2
        vddb_copy_secrets "$_from" "$_to" || return 3
    fi
    mv "$1" "$VDDB_CONFIG" 2>/dev/null || return 1
    [ "$_from" = "$_to" ] || vddb_drop_secrets "$_from"
    return 0
}
