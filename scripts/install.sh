#!/bin/sh
# camy installer — https://camy.ai/cli/install.sh
#
#   curl -fsSL https://camy.ai/cli/install.sh | sh
#
# Hardened against the classic curl-pipe-sh failure modes:
#   - everything lives in main(), invoked on the LAST line: a truncated
#     download defines half a function and executes nothing
#   - downloads land in a temp dir, are checksum-verified against the
#     release's SHA256SUMS, then staged INSIDE the install dir and swapped
#     in with a same-directory rename — the only genuinely atomic mv
#   - no sudo: installs to ~/.local/bin (override: CAMY_INSTALL_DIR)
#   - nothing is replaced on a Mac older than macOS 13, or when the downloaded
#     binary can't run here
#
# Making `camy` work IMMEDIATELY: a curl|sh child can never modify the
# parent shell's environment (OS design — rustup/uv share the constraint),
# so besides writing the rc line for future shells, the installer symlinks
# the binary into a directory that is ALREADY on PATH when one is writable
# (/opt/homebrew/bin, /usr/local/bin, ~/bin) — every open terminal sees
# `camy` instantly, no source, no restart.
#
# Environment knobs, all optional:
#   CAMY_VERSION         install this exact version instead of whichever one
#                        the channel currently publishes
#   CAMY_INSTALL_DIR     where the binary goes (default ~/.local/bin)
#   CAMY_NO_MODIFY_PATH  set to 1 to leave shell rc files and symlinks alone
#   CAMY_DL_BASE         alternate download base URL, for mirrors (default
#                        https://dl.camy.sh/stable). Must be https; plain http
#                        is accepted only for a loopback address (127.0.0.1,
#                        localhost, [::1]) so a local mirror can be tested
#   CAMY_REQUIRE_SIGNATURE
#                        the release signature check is MANDATORY by default.
#                        Set to 0 to install without it (discouraged: the
#                        install is then protected by TLS and a checksum only)
#
# What this script verifies: the release's own signed manifest,
# SHA256SUMS-<version>, is fetched over TLS and verified with minisign against
# the camy release public key built into this script; the tarball's SHA-256 is
# then checked against that manifest. minisign must be installed: without it
# (and without the explicit CAMY_REQUIRE_SIGNATURE=0) the install is refused
# before anything is downloaded. A release older than this installer knows is
# refused unless you pin it. See docs/verifying-releases.md in
# github.com/trycamy/cli.
set -eu

# The minisign public key every camy release manifest is signed with. It is
# also in docs/verifying-releases.md.
MINISIGN_PUB="RWT7bpmBcMfiVQvo6BbIeVDh7f9B8WbapvOEBzs7TxhSkLsjlySfxXG6"
# A second release signature, checked when a key is set here.
MLDSA_PUB_PEM=""
# The oldest release this script installs unless you pin one.
MIN_VERSION="1.0.8"

# ── terminal colors ────────────────────────────────────────────────────────
# Color is only ever put on individual words (the "camy" wordmark, a
# checkmark, an arrow) using foreground codes; nothing paints a whole line's
# background. Enabled only when stderr is a real terminal, TERM is not
# "dumb", and the reader has not set NO_COLOR. Otherwise the color variables
# are empty and the marks fall back to plain ASCII: "camy", "ok", "->".
if [ -t 2 ] && [ "${TERM:-dumb}" != "dumb" ] && [ -z "${NO_COLOR:-}" ]; then
  R="$(printf '\033[0m')"
  EMBER="$(printf '\033[38;5;202m')"; PINK="$(printf '\033[38;5;175m')"
  LAV="$(printf '\033[38;5;140m')";   AMBER="$(printf '\033[38;5;179m')"
  RUST="$(printf '\033[38;5;166m')";  LATTE="$(printf '\033[38;5;180m')"
  GREEN="$(printf '\033[38;5;35m')";  DIMI="$(printf '\033[2m')"
  WM="${EMBER}c${PINK}a${LAV}m${AMBER}y${R}"
  OKM="${GREEN}✓${R}"; ARR="${RUST}→${R}"
else
  R=""; RUST=""; LATTE=""; GREEN=""; DIMI=""; WM="camy"; OKM="ok"; ARR="->"
fi

say()  { printf '%s\n' "$*" >&2; }
row()  { printf '  %s %-34s %s\n' "$1" "$2" "${LATTE}$3${R}" >&2; }
fail() { printf '  %s %s\n' "${RUST}x${R}" "$*" >&2; exit 1; }

# version_below A B: true when A is an older release than B, comparing the
# three numeric fields and ignoring anything after them.
version_below() {
  awk -v a="$1" -v b="$2" 'BEGIN {
    n = split(a, x, "."); m = split(b, y, ".")
    for (i = 1; i <= 3; i++) { p = (i <= n) ? x[i] + 0 : 0; q = (i <= m) ? y[i] + 0 : 0
      if (p < q) exit 0; if (p > q) exit 1 }
    exit 1 }'
}

# require_minisign: without minisign nothing is downloaded, unless you set
# CAMY_REQUIRE_SIGNATURE=0. Sets SIG_REQUIRED=1, or "" under that opt-out.
require_minisign() {
  SIG_REQUIRED=1
  if [ "${CAMY_REQUIRE_SIGNATURE:-}" = "0" ]; then
    SIG_REQUIRED=""
    return 0
  fi
  command -v minisign >/dev/null 2>&1 || \
    fail "minisign isn't installed, and camy won't install a release it can't verify. Install minisign (macOS: brew install minisign · Debian/Ubuntu: apt install minisign · other: https://jedisct1.github.io/minisign/) and run this again. To skip the signature check anyway, set CAMY_REQUIRE_SIGNATURE=0 (discouraged: the install is then protected by TLS and a checksum only)."
}

# check_dl_base: CAMY_DL_BASE must be https, or http on this computer only.
check_dl_base() {
  base_msg="CAMY_DL_BASE must be an https:// address (plain http is accepted only for 127.0.0.1, localhost or [::1]) — refusing to download over an unencrypted connection"
  case "$1" in
    https://*) return 0 ;;
    http://*) ;;
    *) fail "$base_msg" ;;
  esac
  rest=${1#http://}
  auth=${rest%%/*}
  case "$auth" in
    *@*|*\\*|*\?*|*\#*) fail "$base_msg" ;;
  esac
  host=$auth; port=""
  case "$auth" in
    \[*\]:*) host=${auth%%\]:*}"]"; port=${auth##*\]:} ;;
    \[*\]) host=$auth ;;
    *:*) host=${auth%%:*}; port=${auth#*:} ;;
  esac
  case "$port" in *[!0-9]*) fail "$base_msg" ;; esac
  case "$host" in
    127.0.0.1|localhost|"[::1]") return 0 ;;
  esac
  fail "$base_msg"
}

# verify_signature MANIFEST URL-OF-MINISIG: when the signature is required
# (the default) the manifest must carry a valid signature from the camy
# release key, or nothing is installed. Sets SIGNED=1 when it verified; with
# the explicit CAMY_REQUIRE_SIGNATURE=0 opt-out SIGNED stays empty and the
# summary says so.
verify_signature() {
  SIGNED=""
  [ -n "$SIG_REQUIRED" ] || return 0
  # shellcheck disable=SC2086
  curl -fsSL --retry 2 --retry-delay 1 $proto_pin -o "$1.minisig" "$2" || \
    fail "the release signature is missing — refusing to install unverified binaries"
  minisign -Vq -m "$1" -x "$1.minisig" -P "$MINISIGN_PUB" >/dev/null 2>&1 || \
    fail "the release manifest is not signed by camy's release key — not installing (a tampered mirror? report it at camy.ai/support)"
  SIGNED=1
}

# openssl_mldsa: true when the openssl on PATH can verify ML-DSA-65 (OpenSSL
# 3.5 or later). LibreSSL, which is macOS's /usr/bin/openssl, cannot.
openssl_mldsa() {
  command -v openssl >/dev/null 2>&1 || return 1
  case "$(openssl version 2>/dev/null)" in LibreSSL*) return 1 ;; esac
  openssl list -signature-algorithms 2>/dev/null | grep -qF 'ML-DSA-65'
}

# verify_pq_signature MANIFEST URL-OF-MLDSA65: checks the second release
# signature when a key is set above and openssl can verify it.
verify_pq_signature() {
  [ -n "$SIG_REQUIRED" ] || return 0
  [ -n "$MLDSA_PUB_PEM" ] || return 0
  # A signature is small, so the download is capped.
  # shellcheck disable=SC2086
  curl -fsSL --retry 2 --retry-delay 1 --max-filesize 8192 $proto_pin -o "$1.mldsa65" "$2" || \
    fail "the release signature is missing — refusing to install unverified binaries"
  openssl_mldsa || return 0
  printf '%s\n' "$MLDSA_PUB_PEM" > "$1.mldsa65.pem"
  openssl pkeyutl -verify -pubin -inkey "$1.mldsa65.pem" -rawin -in "$1" \
      -sigfile "$1.mldsa65" -pkeyopt context-string:camy-release-v1 >/dev/null 2>&1 || \
    fail "the release manifest is not signed by camy's release key — not installing (a tampered mirror? report it at camy.ai/support)"
}

main() {
  DL_BASE="${CAMY_DL_BASE:-https://dl.camy.sh/stable}"
  check_dl_base "$DL_BASE"
  INSTALL_DIR="${CAMY_INSTALL_DIR:-$HOME/.local/bin}"
  # The folder's name goes into your shell's rc file, so only a plain absolute
  # path is taken.
  case "$INSTALL_DIR" in
    /*) ;;
    *) fail "CAMY_INSTALL_DIR must be an absolute path" ;;
  esac
  case "$INSTALL_DIR" in
    *[\"\$\`\\]*|*"
"*) fail "CAMY_INSTALL_DIR can't contain a quote, \$, a backtick, a backslash or a line break" ;;
  esac
  # mv would move the new binary INTO a folder of that name and call it done
  [ ! -d "$INSTALL_DIR/camy" ] || \
    fail "$INSTALL_DIR/camy is a folder, so nothing was installed. Move or rename it, then run this again."
  require_minisign
  # Every download from the channel uses https, redirects included.
  proto_pin="--proto =https --proto-default https --proto-redir =https"
  case "$DL_BASE" in http://*) proto_pin="" ;; esac
  # The channel's VERSION file names the current release; CAMY_VERSION pins
  # another. A pin that is not a version stops here.
  VERSION=${CAMY_VERSION:-}
  VERSION=${VERSION#v}
  if [ -n "${CAMY_VERSION:-}" ]; then
    case "$VERSION" in
      *[!0-9a-zA-Z.-]*) VERSION="" ;;
      [0-9]*.[0-9]*.[0-9]*) ;;
      *) VERSION="" ;;
    esac
    [ -n "$VERSION" ] || fail "CAMY_VERSION is set but isn't a version like 1.0.7 — nothing installed"
  else
    # --retry covers 5xx/timeouts mid-release-flip; DNS/connection failures
    # are not "transient" to curl and fall straight through to the message.
    # shellcheck disable=SC2086
    VERSION=$(curl -fsSL --retry 2 --retry-delay 1 $proto_pin "$DL_BASE/VERSION" 2>/dev/null | tr -cd '0-9a-zA-Z.-' | cut -c1-32)
    # a captive portal or an HTML error body served 200 survives tr as
    # non-empty garbage — require something version-shaped before trusting it
    case "$VERSION" in
      [0-9]*.[0-9]*) ;;
      *) fail "couldn't read the latest version from $DL_BASE/VERSION — check your connection and retry, or pin one:
     curl -fsSL https://camy.ai/cli/install.sh | CAMY_VERSION=x.y.z sh" ;;
    esac
    # a CAMY_VERSION pin is your own choice
    if version_below "$VERSION" "$MIN_VERSION"; then
      fail "the channel offered v$VERSION, older than the v$MIN_VERSION this installer knows — refusing (a rolled-back mirror? retry later, or pin a version deliberately with CAMY_VERSION)"
    fi
  fi

  OTHER=""
  os=$(uname -s | tr '[:upper:]' '[:lower:]')
  arch=$(uname -m)
  uname_m=$arch
  case "$os" in
    darwin|linux|freebsd) ;;
    *) fail "unsupported OS '$os' (macOS, Linux and FreeBSD today; WSL2 counts)" ;;
  esac
  # uname -m spellings -> the release's GOARCH names. 32-bit ARM ships once,
  # built for ARMv6, which also runs on ARMv7 and on a 32-bit userland over
  # a 64-bit kernel (armv8l).
  case "$arch" in
    arm64|aarch64)              arch=arm64 ;;
    x86_64|amd64)               arch=amd64 ;;
    i386|i486|i586|i686)        arch=386 ;;
    armv6l|armv7l|armv8l)       arch=arm ;;
    ppc64le|s390x|riscv64)      ;;
    *) fail "unsupported architecture '$arch'" ;;
  esac
  # Only the systems camy is released for.
  case "$os/$arch" in
    darwin/arm64|darwin/amd64|linux/*|freebsd/arm64|freebsd/amd64) ;;
    *) fail "unsupported architecture '$uname_m'" ;;
  esac
  [ "$os" != darwin ] || require_macos13

  say ""
  say "  $WM ${LATTE}— installing v$VERSION${R}"
  say ""

  tarball="camy_${VERSION}_${os}_${arch}.tar.gz"
  tmp=$(mktemp -d "${TMPDIR:-/tmp}/camy-install.XXXXXX")
  trap 'rm -rf "$tmp"' EXIT
  # Ctrl-C or a kill ends the install; exit runs the EXIT trap.
  trap 'exit 129' HUP
  trap 'exit 130' INT
  trap 'exit 143' TERM

  # on a terminal, show curl's own progress bar; otherwise stay silent but
  # still print the reason if the transfer fails (that is what -sS buys)
  bar="-sS"
  [ -t 2 ] && bar="--progress-bar"
  # shellcheck disable=SC2086
  curl -fL $bar --retry 2 --retry-delay 1 $proto_pin -o "$tmp/$tarball" "$DL_BASE/$tarball" || \
    fail "download failed — is $DL_BASE reachable?"
  # The manifest is the release's own SHA256SUMS-<version>.
  manifest="SHA256SUMS-$VERSION"
  # shellcheck disable=SC2086
  curl -fsSL --retry 2 --retry-delay 1 $proto_pin -o "$tmp/$manifest" "$DL_BASE/$manifest" || \
    fail "no signed manifest for v$VERSION on $DL_BASE — refusing to install unverified binaries"
  verify_signature "$tmp/$manifest" "$DL_BASE/$manifest.minisig"
  verify_pq_signature "$tmp/$manifest" "$DL_BASE/$manifest.mldsa65"

  # Compare the digests ourselves; no usable checksum line means no install.
  want=$(awk -v f="$tarball" '$2 == f || $2 == "*" f { print tolower($1) }' "$tmp/$manifest" | sort -u)
  case "$want" in *[!0-9a-f]*|"") want="" ;; esac
  [ "${#want}" -eq 64 ] || \
    fail "no usable checksum for $tarball in $manifest — refusing to install unverified binaries"
  # shasum (macOS, most Linux), sha256sum (coreutils), sha256 -q (FreeBSD base)
  got=$( { shasum -a 256 "$tmp/$tarball" 2>/dev/null || sha256sum "$tmp/$tarball" 2>/dev/null ||
           sha256 -q "$tmp/$tarball" 2>/dev/null; } | awk '{print tolower($1)}')
  [ -n "$got" ] || fail "no sha256 tool found (need shasum or sha256sum) — refusing to install unverified binaries"
  [ "$got" = "$want" ] || fail "checksum verification FAILED — not installing"

  size=$(wc -c < "$tmp/$tarball" | tr -d ' ')
  size_mb=$(awk "BEGIN{printf \"%.1f\", $size/1048576}")
  if [ -n "$SIGNED" ]; then
    row "$OKM" "$tarball" "${size_mb} MB · signature and checksum verified"
  else
    row "$OKM" "$tarball" "${size_mb} MB · checksum verified"
    row "$DIMI" ""        "signature NOT checked — you set CAMY_REQUIRE_SIGNATURE=0"
  fi

  tar -xzf "$tmp/$tarball" -C "$tmp" || fail "couldn't unpack $tarball"
  [ -f "$tmp/camy" ] || fail "no camy binary in $tarball — not installing"
  mkdir -p "$INSTALL_DIR" || fail "can't create $INSTALL_DIR"
  # Stage inside INSTALL_DIR so the swap is a same-directory rename, with the
  # mode set before it.
  newbin=$(mktemp "$INSTALL_DIR/.camy.XXXXXX") || fail "can't write to $INSTALL_DIR — check permissions"
  trap 'rm -rf "$tmp"; rm -f "$newbin"' EXIT
  cp "$tmp/camy" "$newbin" || fail "couldn't stage the binary in $INSTALL_DIR"
  chmod 0755 "$newbin"
  # before the swap, so a binary that can't start never replaces one that does
  can_run "$newbin" || \
    fail "the downloaded camy can't run on this computer, so nothing was installed or replaced."
  mv -f "$newbin" "$INSTALL_DIR/camy"   # same directory: rename(2), atomic
  newbin=""
  home_disp=$INSTALL_DIR
  # shellcheck disable=SC2088 # display text, not a path — the literal "~/"
  # is what we want printed, not a tilde expansion.
  case "$INSTALL_DIR" in "$HOME"/*) home_disp="~/${INSTALL_DIR#"$HOME"/}" ;; esac
  row "$OKM" "installed" "$home_disp/camy"

  # --- completions + man pages -----------------------------------------
  # Best effort, never fatal: a doc file must not fail an install. Not every
  # tarball carries completions or man pages, so every branch is guarded.
  # docs_installed tracks whether any branch below actually copied something,
  # so the "docs" row (and its fpath/MANPATH hint) only prints when there is
  # something under $share for it to point at.
  share="${XDG_DATA_HOME:-$HOME/.local/share}"
  docs_installed=""
  if [ -f "$tmp/completions/camy.bash" ] && mkdir -p "$share/bash-completion/completions" 2>/dev/null &&
     cp "$tmp/completions/camy.bash" "$share/bash-completion/completions/camy" 2>/dev/null; then
    docs_installed=1
  fi
  if [ -f "$tmp/completions/camy.zsh" ] && mkdir -p "$share/zsh/site-functions" 2>/dev/null &&
     cp "$tmp/completions/camy.zsh" "$share/zsh/site-functions/_camy" 2>/dev/null; then
    docs_installed=1
  fi
  if [ -f "$tmp/completions/camy.fish" ] && mkdir -p "${XDG_CONFIG_HOME:-$HOME/.config}/fish/completions" 2>/dev/null &&
     cp "$tmp/completions/camy.fish" "${XDG_CONFIG_HOME:-$HOME/.config}/fish/completions/camy.fish" 2>/dev/null; then
    docs_installed=1
  fi
  if [ -d "$tmp/manpages" ] && mkdir -p "$share/man/man1" 2>/dev/null &&
     cp "$tmp"/manpages/*.1.gz "$share/man/man1/" 2>/dev/null; then
    docs_installed=1
  fi
  if [ -n "$docs_installed" ]; then
    row "$OKM" "docs" "completions + man pages installed under $share"
    row "$DIMI" ""    "zsh: add $share/zsh/site-functions to \$fpath · man: add $share/man to \$MANPATH"
  fi

  configure_path "$INSTALL_DIR"

  say ""
  try=camy
  [ -z "$OTHER" ] || try="$INSTALL_DIR/camy"
  say "  $ARR try:  ${RUST}$try${R}"
  say ""
}

# require_macos13: the camy binary needs macOS 13 or later, so an older Mac
# is told before anything is downloaded or replaced. SYSTEM_VERSION_COMPAT=0
# because a shell that sets it to 1 is told 10.16 on every newer macOS. With
# no sw_vers, or an answer that is no version, the run of the staged binary
# before the swap is what decides.
require_macos13() {
  command -v sw_vers >/dev/null 2>&1 || return 0
  mac=$(SYSTEM_VERSION_COMPAT=0 sw_vers -productVersion 2>/dev/null) || return 0
  major=${mac%%.*}
  case "$major" in ""|*[!0-9]*) return 0 ;; esac
  [ "$major" -ge 13 ] || \
    fail "camy needs macOS 13 or later, so nothing was installed on this Mac (it runs macOS $mac)."
}

# can_run FILE: true when FILE starts on this computer. It gets an empty home
# of its own, so no setting of the person's can fail it and it writes nothing
# of theirs.
can_run() {
  HOME="$tmp/home" XDG_CONFIG_HOME="$tmp/home" XDG_STATE_HOME="$tmp/home" \
  XDG_CACHE_HOME="$tmp/home" XDG_DATA_HOME="$tmp/home" \
  CAMY_NO_UPDATE_CHECK=1 CAMY_NO_UPDATE_NOTE=1 "$1" version </dev/null >/dev/null 2>&1
}

# shadowing_camy DIR: sets $OTHER to the camy that answers in this shell when
# it is not the one just installed in DIR (nor a link to it, nor the same
# bytes).
shadowing_camy() {
  OTHER=""
  hash -r 2>/dev/null || true
  found=$(command -v camy 2>/dev/null) || return 1
  [ "$found" != "$1/camy" ] || return 1
  [ "$(readlink "$found" 2>/dev/null)" != "$1/camy" ] || return 1
  if cmp -s "$found" "$1/camy" 2>/dev/null; then return 1; fi
  OTHER=$found
}

# removal_cmd FILE: the command that removes the camy at FILE when Homebrew,
# npm or a Python tool put it there, or nothing.
removal_cmd() {
  to=$(readlink "$1" 2>/dev/null) || to=""
  case "$1 $to" in
    */Cellar/*) echo "brew uninstall camy" ;;
    */node_modules/@camy/*) echo "npm uninstall -g @camy/cli" ;;
    */pipx/*) echo "pipx uninstall camy" ;;
    */uv/tools/*) echo "uv tool uninstall camy" ;;
    *)
      for record in "${1%/*}"/../lib/python*/site-packages/camy-*.dist-info; do
        if [ -d "$record" ]; then echo "pip uninstall camy"; return 0; fi
      done
      ;;
  esac
}

# say_shadowed DIR: this terminal would run $OTHER, so say that in place of
# "ready", with the way to remove it.
say_shadowed() {
  row "$ARR" "another camy answers first" "$OTHER"
  how=$(removal_cmd "$OTHER")
  if [ -n "$how" ]; then
    row "$DIMI" "" "to remove it: $how"
  else
    row "$DIMI" "" "remove it, or put $1 first on your PATH"
  fi
}

# link_now makes `camy` resolvable in EVERY ALREADY-OPEN terminal by
# symlinking into a writable directory that is already on PATH. Returns the
# directory used via $LINKED, or fails silently (the rc line still covers
# future shells). A camy this installer did not put there (Homebrew's, npm's,
# your own build) is never replaced: it is left alone and named.
link_now() {
  dir="$1"
  LINKED=""
  case ":$PATH:" in *":$dir:"*) LINKED="$dir"; return 0 ;; esac
  for cand in /opt/homebrew/bin /usr/local/bin "$HOME/bin"; do
    case ":$PATH:" in *":$cand:"*) ;; *) continue ;; esac
    [ -d "$cand" ] || continue
    [ -w "$cand" ] || continue
    if [ -e "$cand/camy" ] && ! ours "$cand/camy"; then
      printf '  %s %s\n' "$ARR" "left $cand/camy alone — it isn't this installer's" >&2
      continue
    fi
    ln -sf "$dir/camy" "$cand/camy" 2>/dev/null || continue
    # another camy earlier on PATH still answers in this terminal
    hash -r 2>/dev/null || true
    [ "$(command -v camy 2>/dev/null)" = "$cand/camy" ] || return 1
    LINKED="$cand"
    return 0
  done
  return 1
}

# ours FILE: true when FILE is the symlink an earlier run of this installer
# made, to the folder being installed into or to the default one.
ours() {
  to=$(readlink "$1" 2>/dev/null) || return 1
  [ "$to" = "$dir/camy" ] || [ "$to" = "$HOME/.local/bin/camy" ]
}

# names_dir DIR: the lines of stdin that hold DIR as a whole path, spelled in
# full or through $HOME, ${HOME} or ~. DIR.old and DIR/sub are other folders.
names_dir() {
  awk -v full="$1" -v home="$HOME" '
    function holds(line, p,   i, next_char) {
      while ((i = index(line, p)) > 0) {
        next_char = substr(line, i + length(p), 1)
        if (next_char == "/") next_char = substr(line, i + length(p) + 1, 1)
        if (next_char == "" || next_char ~ /[:"'"'"' \t;)]/) return 1
        line = substr(line, i + 1)
      }
      return 0
    }
    BEGIN {
      n = 1; want[1] = full
      if (home != "" && index(full, home "/") == 1) {
        rest = substr(full, length(home) + 1)
        want[2] = "$HOME" rest; want[3] = "${HOME}" rest; want[4] = "~" rest; n = 4
      }
    }
    { for (j = 1; j <= n; j++) if (holds($0, want[j])) { print; next } }'
}

# configure_path wires camy onto the PATH twice over: a symlink into an
# already-on-PATH dir for THIS terminal (link_now), and one guarded,
# idempotent rc line for machines without such a dir. CAMY_NO_MODIFY_PATH=1
# keeps hands off both rc files and symlinks (for a PATH you manage yourself).
configure_path() {
  dir="$1"

  if [ "${CAMY_NO_MODIFY_PATH:-}" = "1" ]; then
    row "$ARR" "add to PATH yourself" "export PATH=\"$dir:\$PATH\""
    if shadowing_camy "$dir"; then say_shadowed "$dir"; fi
    return 0
  fi

  now_note="open a new terminal"
  if link_now "$dir"; then
    if [ "$LINKED" = "$dir" ]; then
      now_note="already on your PATH"
    else
      now_note="linked via $LINKED"
    fi
  fi
  # whatever the link did, another camy earlier on PATH may still answer
  shadowed=""
  if shadowing_camy "$dir"; then shadowed=1; fi

  # the rc line covers future shells on machines where no linkable dir exists
  disp="$dir"
  case "$dir" in "$HOME"/*) disp="\$HOME/${dir#"$HOME"/}" ;; esac
  shell_name=$(basename "${SHELL:-sh}")
  case "$shell_name" in
    zsh)  rc="${ZDOTDIR:-$HOME}/.zshrc"; line="export PATH=\"$disp:\$PATH\"" ;;
    bash)
      case "$os" in
        darwin)
          # Terminal.app runs a login shell, and bash reads only the first of
          # these that exists.
          rc="$HOME/.bash_profile"
          for f in "$HOME/.bash_profile" "$HOME/.bash_login" "$HOME/.profile"; do
            if [ -f "$f" ]; then rc=$f; break; fi
          done
          ;;
        *)      rc="$HOME/.bashrc" ;;
      esac
      line="export PATH=\"$disp:\$PATH\""
      ;;
    fish)
      rc="${XDG_CONFIG_HOME:-$HOME/.config}/fish/config.fish"
      line="fish_add_path \"$disp\""
      ;;
    *)    rc="$HOME/.profile"; line="export PATH=\"$disp:\$PATH\"" ;;
  esac

  rc_disp=$rc
  # shellcheck disable=SC2088 # display text, not a path — see above.
  case "$rc" in "$HOME"/*) rc_disp="~/${rc#"$HOME"/}" ;; esac

  # Only a live line that sets PATH counts, however it spells the folder:
  # $HOME, ${HOME}, ~ or in full.
  if [ -f "$rc" ] && grep -v '^[[:space:]]*#' "$rc" 2>/dev/null | names_dir "$dir" \
       | grep -E '(^|[^A-Za-z0-9_])(PATH|path)[+]?=|fish_add_path|set[[:space:]].*PATH' >/dev/null 2>&1; then
    if [ -n "$shadowed" ]; then
      say_shadowed "$dir"
    else
      row "$OKM" "ready in this terminal" "$now_note · PATH kept in $rc_disp"
    fi
    return 0
  fi
  mkdir -p "$(dirname "$rc")" 2>/dev/null || true
  if printf '\n# camy CLI (added by the installer)\n%s\n' "$line" >>"$rc" 2>/dev/null; then
    if [ -n "$shadowed" ]; then
      row "$OKM" "PATH added to" "$rc_disp, open a new terminal to use this one"
    else
      row "$OKM" "ready in this terminal" "$now_note · PATH added to $rc_disp"
    fi
  else
    row "$ARR" "add to PATH yourself" "export PATH=\"$dir:\$PATH\""
  fi
  if [ -n "$shadowed" ]; then say_shadowed "$dir"; fi
}

main "$@"
