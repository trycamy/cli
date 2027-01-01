#!/bin/sh
# scripts/install_test.sh — exercises scripts/install.sh against a
# fake local channel (a plain `python3 -m http.server` over 127.0.0.1).
# No network access beyond loopback.
#
#   sh scripts/install_test.sh
#
# Each numbered row below is one scenario the installer has to get right:
# some are clean installs, most are channel answers it must refuse.
# Row 12 checks the visible consequence of the atomic
# swap — no leftover .camy.* staging file after a success. The atomicity
# itself is a property of rename(2) rather than of this script, and a
# loopback harness cannot force the race that would test it, so no row
# claims to.
set -eu

SCRIPT_DIR=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
INSTALLER="$SCRIPT_DIR/install.sh"
[ -f "$INSTALLER" ] || { echo "no $INSTALLER" >&2; exit 1; }

WORK=$(mktemp -d "${TMPDIR:-/tmp}/camy-install-test.XXXXXX")
CHAN="$WORK/channel"
mkdir -p "$CHAN"

PASS=0
FAIL=0

# ── build one real tarball + its correct digest, reused by the rows below
# (row 13 builds a second one of its own, with docs in it)
raw_os=$(uname -s | tr '[:upper:]' '[:lower:]')
raw_arch=$(uname -m)
case "$raw_arch" in
  arm64|aarch64) ARCH=arm64 ;;
  x86_64|amd64)  ARCH=amd64 ;;
  *) echo "unsupported test-host arch '$raw_arch'" >&2; exit 1 ;;
esac
OS="$raw_os"
VER="9.9.9"
TARBALL="camy_${VER}_${OS}_${ARCH}.tar.gz"

# With minisign installed, every fixture manifest is signed
# with a throwaway key and the installer under test is a copy carrying that
# key, so the signature path runs in every row; rows 16-18 cover its
# failures. Without minisign the signature is mandatory, so the installer would
# refuse every row; run_case then passes the explicit CAMY_REQUIRE_SIGNATURE=0
# opt-out and 16-18 are skipped. Rows 21-26 run in both modes: they put a PATH
# with no minisign on the installer and pin the refusal, the https gate and the
# opt-out.
#
# Those rows sign with minisign only, so the installer under test carries no
# second key: set_pq_pem empties its MLDSA_PUB_PEM. Rows 31-38 give a copy a
# throwaway key and cover that path.
#
# set_pq_pem SRC DEST PEM: SRC copied to DEST with MLDSA_PUB_PEM set to PEM
# ("" for none). The value may span lines, so everything from the assignment
# through the line that closes its quote is replaced. Fails when SRC has no
# MLDSA_PUB_PEM="..." at the start of a line.
set_pq_pem() {
  # The dollar signs below are awk's own fields, not shell expansions.
  # shellcheck disable=SC2016
  env PQ_PEM="$3" awk '
    skip { if ($0 ~ /"$/) skip = 0; next }
    /^MLDSA_PUB_PEM="/ {
      print "MLDSA_PUB_PEM=\"" ENVIRON["PQ_PEM"] "\""
      found = 1
      if (substr($0, 16) !~ /"$/) skip = 1
      next
    }
    { print }
    END { if (!found) exit 1 }' "$1" > "$2"
}
set_pq_pem "$INSTALLER" "$WORK/install-base.sh" "" || {
  echo "$INSTALLER has no MLDSA_PUB_PEM=\"...\" assignment at the start of a line" >&2
  exit 1
}
INSTALLER="$WORK/install-base.sh"

SIGN=""
if command -v minisign >/dev/null 2>&1; then
  minisign -G -W -f -p "$WORK/test.pub" -s "$WORK/test.sec" >/dev/null 2>&1
  minisign -G -W -f -p "$WORK/other.pub" -s "$WORK/other.sec" >/dev/null 2>&1
  TESTKEY=$(sed -n '2p' "$WORK/test.pub")
  sed "s|^MINISIGN_PUB=.*|MINISIGN_PUB=\"$TESTKEY\"|" "$INSTALLER" > "$WORK/install-signed.sh"
  INSTALLER="$WORK/install-signed.sh"
  SIGN=1
fi
# CAMY_REQUIRE_SIGNATURE for the rows that call env directly: 0 (the opt-out)
# only when this host has no minisign to verify with, otherwise the default.
OPTOUT=""
[ -n "$SIGN" ] || OPTOUT=0
sign_manifest() {
  [ -n "$SIGN" ] || return 0
  minisign -S -s "$WORK/test.sec" -m "$1" -x "$1.minisig" >/dev/null 2>&1
}

payload="$WORK/payload"
mkdir -p "$payload"
printf '#!/bin/sh\necho fake-camy\n' > "$payload/camy"
chmod 755 "$payload/camy"

mkdir -p "$CHAN/good"
tar -C "$payload" -czf "$CHAN/good/$TARBALL" camy
HASH=$(shasum -a 256 "$CHAN/good/$TARBALL" 2>/dev/null | awk '{print $1}')
[ -n "$HASH" ] || HASH=$(sha256sum "$CHAN/good/$TARBALL" | awk '{print $1}')
printf '%s  %s\n' "$HASH" "$TARBALL" > "$CHAN/good/SHA256SUMS-$VER"
sign_manifest "$CHAN/good/SHA256SUMS-$VER"
# sha256 of the empty string — a fixed, well-formed, guaranteed-WRONG digest
WRONG=e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855

mkdir -p "$CHAN/r2" && cp "$CHAN/good/$TARBALL" "$CHAN/r2/"
printf '%s0  %s\n' "$HASH" "$TARBALL" > "$CHAN/r2/SHA256SUMS-$VER"           # 65 hex chars
sign_manifest "$CHAN/r2/SHA256SUMS-$VER"

mkdir -p "$CHAN/r3" && cp "$CHAN/good/$TARBALL" "$CHAN/r3/"
printf '%s  %s\n' "$WRONG" "$TARBALL" > "$CHAN/r3/SHA256SUMS-$VER"           # well-formed, wrong
sign_manifest "$CHAN/r3/SHA256SUMS-$VER"

mkdir -p "$CHAN/r4" && cp "$CHAN/good/$TARBALL" "$CHAN/r4/"
UPPER=$(printf '%s' "$HASH" | tr '[:lower:]' '[:upper:]')
printf '%s  %s\n' "$UPPER" "$TARBALL" > "$CHAN/r4/SHA256SUMS-$VER"           # uppercase digest
sign_manifest "$CHAN/r4/SHA256SUMS-$VER"

mkdir -p "$CHAN/r5" && cp "$CHAN/good/$TARBALL" "$CHAN/r5/"
{ printf '%s  %s\n' "$HASH" "$TARBALL"; printf '%s  %s\n' "$HASH" "$TARBALL"; } \
  > "$CHAN/r5/SHA256SUMS-$VER"                                               # duplicate merged lines
sign_manifest "$CHAN/r5/SHA256SUMS-$VER"

mkdir -p "$CHAN/r6" && cp "$CHAN/good/$TARBALL" "$CHAN/r6/"
{ printf '%s  %s\n' "$HASH" "$TARBALL"; printf '%s  %s\n' "$WRONG" "$TARBALL"; } \
  > "$CHAN/r6/SHA256SUMS-$VER"                                               # two disagreeing lines
sign_manifest "$CHAN/r6/SHA256SUMS-$VER"

mkdir -p "$CHAN/r7" && cp "$CHAN/good/$TARBALL" "$CHAN/r7/"
printf '%s *%s\n' "$HASH" "$TARBALL" > "$CHAN/r7/SHA256SUMS-$VER"            # binary-mode marker
sign_manifest "$CHAN/r7/SHA256SUMS-$VER"

mkdir -p "$CHAN/r8" && cp "$CHAN/good/$TARBALL" "$CHAN/r8/" && cp "$CHAN/good/SHA256SUMS-$VER"* "$CHAN/r8/"
printf '<html><body>502 Bad Gateway</body></html>' > "$CHAN/r8/VERSION" # HTML-200 garbage

# r9 deliberately reuses "good" (no VERSION file there) without a pin.
# r10 reuses "good" too, WITH a pin — proves no VERSION round-trip.

# r14: only the merged index
mkdir -p "$CHAN/r14" && cp "$CHAN/good/$TARBALL" "$CHAN/r14/"
printf '%s  %s\n' "$HASH" "$TARBALL" > "$CHAN/r14/SHA256SUMS"
# r15: the channel names a release older than the installer's floor
mkdir -p "$CHAN/r15" && printf '0.9.0' > "$CHAN/r15/VERSION"

# ── serve it
PORT=$((20000 + $$ % 20000))
python3 -m http.server "$PORT" --bind 127.0.0.1 --directory "$CHAN" \
  >"$WORK/server.log" 2>&1 &
SERVER_PID=$!

cleanup() { kill "$SERVER_PID" 2>/dev/null || :; rm -rf "$WORK"; }
trap cleanup EXIT INT TERM

i=0
while ! curl -fsS -o /dev/null "http://127.0.0.1:$PORT/good/SHA256SUMS-$VER" 2>/dev/null; do
  i=$((i + 1))
  [ "$i" -lt 50 ] || { echo "fake channel never came up" >&2; exit 1; }
  sleep 0.1
done

mode_of() { python3 -c "import os,sys; print(oct(os.stat(sys.argv[1]).st_mode & 0o777))" "$1" 2>/dev/null; }

# run_case NAME SUBDIR PIN EXPECT_EXIT MUST_CONTAIN
# SUBDIR is the directory under the fake channel root this case downloads
# from; PIN="" leaves CAMY_VERSION unset, so the installer has to fetch
# VERSION for itself. Each case installs into its own throwaway directory
# with PATH modification off, then the exit code and output are checked.
run_case() {
  name=$1; subdir=$2; pin=$3; want_exit=$4; want_grep=$5
  idir="$WORK/install-$name"
  out="$WORK/out-$name"
  set -- env CAMY_DL_BASE="http://127.0.0.1:$PORT/$subdir" \
             CAMY_INSTALL_DIR="$idir" CAMY_NO_MODIFY_PATH=1
  [ -n "$SIGN" ] || set -- "$@" CAMY_REQUIRE_SIGNATURE=0
  [ -n "$pin" ] && set -- "$@" CAMY_VERSION="$pin"
  got_exit=0
  "$@" sh "$INSTALLER" >"$out" 2>&1 || got_exit=$?
  ok=1
  if [ "$got_exit" != "$want_exit" ]; then
    ok=0
    echo "  x $name: exit $got_exit, want $want_exit" >&2
  fi
  if [ -n "$want_grep" ] && ! grep -qF "$want_grep" "$out"; then
    ok=0
    echo "  x $name: output missing '$want_grep'" >&2
    sed 's/^/      | /' "$out" >&2
  fi
  if [ "$ok" = 1 ]; then
    echo "  ok $name"
    PASS=$((PASS + 1))
  else
    FAIL=$((FAIL + 1))
  fi
  # left behind in a global so callers can make extra assertions about the
  # directory this case installed into
  LAST_IDIR=$idir
}

echo "camy install.sh test suite ($OS/$ARCH, tarball=$TARBALL)"
echo ""

run_case "01-happy-path"            good "$VER" 0 "checksum verified"
r1_idir=$LAST_IDIR
run_case "02-malformed-65hex"       r2   "$VER" 1 "no usable checksum"
run_case "03-wellformed-wrong-hash" r3   "$VER" 1 "checksum verification FAILED"
run_case "04-uppercase-digest"      r4   "$VER" 0 "checksum verified"
run_case "05-duplicate-sums-lines"  r5   "$VER" 0 "checksum verified"
run_case "06-disagreeing-sums"      r6   "$VER" 1 "no usable checksum"
run_case "07-binary-mode-marker"    r7   "$VER" 0 "checksum verified"
run_case "08-html-200-version"      r8   ""     1 "couldn't read the latest version"
run_case "09-version-unreachable"   good ""     1 "couldn't read the latest version"

# row 10, continued: the pin must skip the VERSION fetch entirely. Row 9
# (just above) legitimately DOES hit /good/VERSION, so only the log lines
# written during THIS case count.
log_before=$(wc -l < "$WORK/server.log")
run_case "10-camy-version-pin"      good "$VER" 0 "checksum verified"
if tail -n +$((log_before + 1)) "$WORK/server.log" | grep -q "GET /good/VERSION"; then
  echo "  x 10-camy-version-pin: hit /VERSION despite CAMY_VERSION pin" >&2
  FAIL=$((FAIL + 1))
else
  echo "  ok 10-camy-version-pin: no /VERSION round-trip"
  PASS=$((PASS + 1))
fi

run_case "14-no-signed-manifest"     r14  "$VER" 1 "no signed manifest"
run_case "15-rolled-back-version"    r15  ""     1 "older than the v"

# rows 16-18: the signature path's failures (the success path runs in every
# row above whenever minisign is installed).
if [ -n "$SIGN" ]; then
  mkdir -p "$CHAN/r16" && cp "$CHAN/good/$TARBALL" "$CHAN/good/SHA256SUMS-$VER"* "$CHAN/r16/"
  mkdir -p "$CHAN/r17" && cp "$CHAN/good/$TARBALL" "$CHAN/good/SHA256SUMS-$VER" "$CHAN/r17/"
  minisign -S -s "$WORK/other.sec" -m "$CHAN/r17/SHA256SUMS-$VER" -x "$CHAN/r17/SHA256SUMS-$VER.minisig" >/dev/null 2>&1
  mkdir -p "$CHAN/r18" && cp "$CHAN/good/$TARBALL" "$CHAN/good/SHA256SUMS-$VER" "$CHAN/r18/"
  run_case "16-good-signature"         r16  "$VER" 0 "signature and checksum verified"
  run_case "17-foreign-key-signature"  r17  "$VER" 1 "not signed by camy's release key"
  run_case "18-signature-missing"      r18  "$VER" 1 "release signature is missing"
else
  echo "  -- 16-18 signature rows skipped: minisign is not installed"
fi

# row 1, continued: exact mode + content, not just exit code
if [ "$(mode_of "$r1_idir/camy")" = "0o755" ]; then
  echo "  ok 01-happy-path: mode 0755"
  PASS=$((PASS + 1))
else
  echo "  x 01-happy-path: mode $(mode_of "$r1_idir/camy"), want 0o755" >&2
  FAIL=$((FAIL + 1))
fi
if cmp -s "$r1_idir/camy" "$payload/camy"; then
  echo "  ok 01-happy-path: installed bytes match the tarball"
  PASS=$((PASS + 1))
else
  echo "  x 01-happy-path: installed bytes differ from the tarball" >&2
  FAIL=$((FAIL + 1))
fi
# cosmetic: the "good" tarball packs only the binary, no completions or man
# pages, so the installer must not print a "docs" row for it.
if grep -qF "completions + man pages installed under" "$WORK/out-01-happy-path"; then
  echo "  x 01-happy-path: printed a docs row with no completions/man pages in the tarball" >&2
  FAIL=$((FAIL + 1))
else
  echo "  ok 01-happy-path: no docs row without completions/man pages"
  PASS=$((PASS + 1))
fi

# row 12: no .camy.* staging file survives a successful install
stray=$(find "$r1_idir" -maxdepth 1 -name '.camy.*' 2>/dev/null || :)
if [ -z "$stray" ]; then
  echo "  ok 12-no-stray-staging-file"
  PASS=$((PASS + 1))
else
  echo "  x 12-no-stray-staging-file: $stray" >&2
  FAIL=$((FAIL + 1))
fi

# row 11: unwritable INSTALL_DIR parent — skipped as root, which bypasses
# every permission bit this row exists to exercise.
if [ "$(id -u)" = "0" ]; then
  echo "  -- 11-unwritable-install-dir: skipped (running as root)"
else
  ro="$WORK/readonly"
  mkdir -p "$ro"
  chmod 555 "$ro"
  out="$WORK/out-11"
  got_exit=0
  env CAMY_DL_BASE="http://127.0.0.1:$PORT/good" CAMY_INSTALL_DIR="$ro/sub" \
      CAMY_NO_MODIFY_PATH=1 CAMY_VERSION="$VER" CAMY_REQUIRE_SIGNATURE="$OPTOUT" \
    sh "$INSTALLER" >"$out" 2>&1 || got_exit=$?
  chmod 755 "$ro"
  if [ "$got_exit" = 1 ] && grep -qF "can't create" "$out"; then
    echo "  ok 11-unwritable-install-dir"
    PASS=$((PASS + 1))
  else
    echo "  x 11-unwritable-install-dir: exit $got_exit" >&2
    sed 's/^/      | /' "$out" >&2
    FAIL=$((FAIL + 1))
  fi
fi

# row 13: a tarball that DOES carry completions + man pages (the shape a
# real release ships) → the docs row must print, and the files must land —
# under an isolated XDG_DATA_HOME/XDG_CONFIG_HOME, never the real $HOME, so
# this suite stays side-effect-free on the host running it.
mkdir -p "$CHAN/withdocs"
docs_payload="$WORK/docs_payload"
mkdir -p "$docs_payload/completions" "$docs_payload/manpages"
printf '#!/bin/sh\necho fake-camy\n' > "$docs_payload/camy"
chmod 755 "$docs_payload/camy"
printf '# bash completion\n' > "$docs_payload/completions/camy.bash"
printf '# zsh completion\n'  > "$docs_payload/completions/camy.zsh"
printf '# fish completion\n' > "$docs_payload/completions/camy.fish"
printf 'fake-gz' > "$docs_payload/manpages/camy.1.gz"
tar -C "$docs_payload" -czf "$CHAN/withdocs/$TARBALL" camy completions manpages
DHASH=$(shasum -a 256 "$CHAN/withdocs/$TARBALL" 2>/dev/null | awk '{print $1}')
[ -n "$DHASH" ] || DHASH=$(sha256sum "$CHAN/withdocs/$TARBALL" | awk '{print $1}')
printf '%s  %s\n' "$DHASH" "$TARBALL" > "$CHAN/withdocs/SHA256SUMS-$VER"
sign_manifest "$CHAN/withdocs/SHA256SUMS-$VER"

xdg_data="$WORK/xdg-data-13"
xdg_config="$WORK/xdg-config-13"
idir="$WORK/install-13-docs-row-present"
out="$WORK/out-13"
got_exit=0
env CAMY_DL_BASE="http://127.0.0.1:$PORT/withdocs" CAMY_INSTALL_DIR="$idir" \
    CAMY_NO_MODIFY_PATH=1 CAMY_VERSION="$VER" CAMY_REQUIRE_SIGNATURE="$OPTOUT" \
    XDG_DATA_HOME="$xdg_data" XDG_CONFIG_HOME="$xdg_config" \
  sh "$INSTALLER" >"$out" 2>&1 || got_exit=$?
if [ "$got_exit" = 0 ] && grep -qF "completions + man pages installed under" "$out" \
   && [ -f "$xdg_data/bash-completion/completions/camy" ] \
   && [ -f "$xdg_data/zsh/site-functions/_camy" ] \
   && [ -f "$xdg_config/fish/completions/camy.fish" ] \
   && [ -f "$xdg_data/man/man1/camy.1.gz" ]; then
  echo "  ok 13-docs-row-present: docs row printed, all four artifacts landed"
  PASS=$((PASS + 1))
else
  echo "  x 13-docs-row-present: exit $got_exit" >&2
  sed 's/^/      | /' "$out" >&2
  FAIL=$((FAIL + 1))
fi

# rows 19-20: a CAMY_INSTALL_DIR that is not a plain absolute path is refused
# before anything is downloaded, and no rc file is touched.
inject_home="$WORK/home-19"
mkdir -p "$inject_home"
# Row 19's value reaches the installer unexpanded.
# shellcheck disable=SC2016
for row in '19-install-dir-shell-code:'"$WORK"'/bin$(touch '"$WORK"'/pwned-19)' '20-install-dir-relative:relative/bin'; do
  name=${row%%:*}
  dir=${row#*:}
  out="$WORK/out-$name"
  got_exit=0
  env HOME="$inject_home" SHELL=/bin/zsh CAMY_DL_BASE="http://127.0.0.1:$PORT/good" \
      CAMY_VERSION="$VER" CAMY_INSTALL_DIR="$dir" \
    sh "$INSTALLER" >"$out" 2>&1 || got_exit=$?
  if [ "$got_exit" = 1 ] && grep -qF "CAMY_INSTALL_DIR" "$out" \
     && [ ! -e "$WORK/pwned-19" ] && [ ! -e "$inject_home/.zshrc" ]; then
    echo "  ok $name"
    PASS=$((PASS + 1))
  else
    echo "  x $name: exit $got_exit" >&2
    sed 's/^/      | /' "$out" >&2
    FAIL=$((FAIL + 1))
  fi
done

# rows 21-26: the signature check is mandatory. They run the
# installer under a PATH that holds the tools it needs and NO minisign, so they
# behave the same on a host that has minisign and on one that does not.
NOMS="$WORK/bin-no-minisign"
mkdir -p "$NOMS"
for tool in awk basename cat chmod cp cut curl date dirname env find grep gzip head id ln ls mkdir mktemp mv readlink rm rmdir sed sh shasum sha256sum sleep sort tail tar tr uname wc; do
  tp=$(command -v "$tool" 2>/dev/null || :)
  case "$tp" in /*) ln -sf "$tp" "$NOMS/$tool" ;; esac
done

# run_env NAME WANT_EXIT WANT_GREP ENV...: run the installer under env ENV...
run_env() {
  name=$1; want_exit=$2; want_grep=$3; shift 3
  out="$WORK/out-$name"
  got_exit=0
  "$@" sh "$INSTALLER" >"$out" 2>&1 || got_exit=$?
  if [ "$got_exit" = "$want_exit" ] && grep -qF "$want_grep" "$out"; then
    echo "  ok $name"
    PASS=$((PASS + 1))
  else
    echo "  x $name: exit $got_exit, want $want_exit and '$want_grep'" >&2
    sed 's/^/      | /' "$out" >&2
    FAIL=$((FAIL + 1))
  fi
}

# row 21: a tampered tarball (the manifest still names the genuine digest) on a
# host with no minisign. The installer refuses before it fetches anything.
mkdir -p "$CHAN/r21" && cp "$CHAN/good/SHA256SUMS-$VER"* "$CHAN/r21/"
printf 'tampered' > "$CHAN/r21/$TARBALL"
log_before=$(wc -l < "$WORK/server.log")
run_env "21-tampered-tarball-no-minisign-refused" 1 "minisign isn't installed" \
  env PATH="$NOMS" CAMY_DL_BASE="http://127.0.0.1:$PORT/r21" \
      CAMY_INSTALL_DIR="$WORK/install-21" CAMY_NO_MODIFY_PATH=1 CAMY_VERSION="$VER"
if tail -n +$((log_before + 1)) "$WORK/server.log" | grep -q "GET /r21/" || [ -e "$WORK/install-21/camy" ]; then
  echo "  x 21-tampered-tarball-no-minisign-refused: fetched or installed something" >&2
  FAIL=$((FAIL + 1))
else
  echo "  ok 21-tampered-tarball-no-minisign-refused: nothing fetched, nothing installed"
  PASS=$((PASS + 1))
fi

# row 22: the genuine channel, no minisign, no opt-out: refused, with the way out named
run_env "22-no-minisign-refused-names-fix" 1 "CAMY_REQUIRE_SIGNATURE=0" \
  env PATH="$NOMS" CAMY_DL_BASE="http://127.0.0.1:$PORT/good" \
      CAMY_INSTALL_DIR="$WORK/install-22" CAMY_NO_MODIFY_PATH=1 CAMY_VERSION="$VER"

# row 23: the explicit opt-out still installs, and the summary says the
# signature was NOT checked (never "verified")
run_env "23-opt-out-installs-and-says-so" 0 "signature NOT checked" \
  env PATH="$NOMS" CAMY_DL_BASE="http://127.0.0.1:$PORT/good" \
      CAMY_INSTALL_DIR="$WORK/install-23" CAMY_NO_MODIFY_PATH=1 CAMY_VERSION="$VER" \
      CAMY_REQUIRE_SIGNATURE=0
if grep -qF "signature and checksum verified" "$WORK/out-23-opt-out-installs-and-says-so"; then
  echo "  x 23-opt-out: claimed a verified signature" >&2
  FAIL=$((FAIL + 1))
else
  echo "  ok 23-opt-out: no false 'signature verified' claim"
  PASS=$((PASS + 1))
fi

# row 24: the opt-out does not excuse a tampered tarball: the checksum still fails
run_env "24-opt-out-tampered-tarball-fails" 1 "checksum verification FAILED" \
  env PATH="$NOMS" CAMY_DL_BASE="http://127.0.0.1:$PORT/r21" \
      CAMY_INSTALL_DIR="$WORK/install-24" CAMY_NO_MODIFY_PATH=1 CAMY_VERSION="$VER" \
      CAMY_REQUIRE_SIGNATURE=0

# row 25: a base that is not https is refused before anything is fetched
for base in 'http://dl.example.invalid/stable' 'http://127.0.0.1@dl.example.invalid/stable' \
            'http://127.0.0.1:80@dl.example.invalid/stable' 'http://localhost.example.invalid/stable' \
            'http://127.0.0.1:8x/stable' 'ftp://dl.example.invalid/stable' 'dl.example.invalid/stable'; do
  tag=$(printf '%s' "$base" | tr -c 'a-zA-Z0-9' '-')
  run_env "25-non-https-base-refused-$tag" 1 "must be an https://" \
    env PATH="$NOMS" CAMY_DL_BASE="$base" CAMY_INSTALL_DIR="$WORK/install-25" \
        CAMY_NO_MODIFY_PATH=1 CAMY_VERSION="$VER" CAMY_REQUIRE_SIGNATURE=0
done

# row 26: an https base passes the gate (it fails later, at the download, on a
# closed local port) and so does the localhost spelling of the loopback exception
run_env "26-https-base-passes-the-gate" 1 "download failed" \
  env PATH="$NOMS" CAMY_DL_BASE="https://127.0.0.1:9/stable" CAMY_INSTALL_DIR="$WORK/install-26" \
      CAMY_NO_MODIFY_PATH=1 CAMY_VERSION="$VER" CAMY_REQUIRE_SIGNATURE=0
run_env "26-localhost-loopback-passes-the-gate" 0 "installed" \
  env PATH="$NOMS" CAMY_DL_BASE="http://localhost:$PORT/good" CAMY_INSTALL_DIR="$WORK/install-26b" \
      CAMY_NO_MODIFY_PATH=1 CAMY_VERSION="$VER" CAMY_REQUIRE_SIGNATURE=0

# rows 27-28: which download each system and processor asks for. A fake
# uname answers -s and -m from FAKE_UNAME_S / FAKE_UNAME_M; the channel holds
# one tarball per released pair, so a wrong mapping fails at the download.
FAKEU="$WORK/bin-fake-uname"
mkdir -p "$FAKEU"
cat > "$FAKEU/uname" <<'UNAME'
#!/bin/sh
case "$1" in
  -s) echo "$FAKE_UNAME_S" ;;
  -m) echo "$FAKE_UNAME_M" ;;
  *)  echo "$FAKE_UNAME_S" ;;
esac
UNAME
chmod 755 "$FAKEU/uname"
mkdir -p "$CHAN/plat"
: > "$CHAN/plat/SHA256SUMS-$VER"
for p in darwin_arm64 darwin_amd64 linux_arm64 linux_amd64 linux_386 linux_arm \
         linux_ppc64le linux_s390x linux_riscv64 freebsd_arm64 freebsd_amd64; do
  t="camy_${VER}_${p}.tar.gz"
  tar -C "$payload" -czf "$CHAN/plat/$t" camy
  h=$(shasum -a 256 "$CHAN/plat/$t" 2>/dev/null | awk '{print $1}')
  [ -n "$h" ] || h=$(sha256sum "$CHAN/plat/$t" | awk '{print $1}')
  printf '%s  %s\n' "$h" "$t" >> "$CHAN/plat/SHA256SUMS-$VER"
done
sign_manifest "$CHAN/plat/SHA256SUMS-$VER"

# run_uname NAME S M WANT_EXIT WANT_GREP
run_uname() {
  u_name=$1; u_s=$2; u_m=$3; u_exit=$4; u_grep=$5
  set -- env PATH="$FAKEU:$PATH" FAKE_UNAME_S="$u_s" FAKE_UNAME_M="$u_m" \
             CAMY_DL_BASE="http://127.0.0.1:$PORT/plat" CAMY_INSTALL_DIR="$WORK/install-27-$u_name" \
             CAMY_NO_MODIFY_PATH=1 CAMY_VERSION="$VER"
  if [ -n "$OPTOUT" ]; then set -- "$@" CAMY_REQUIRE_SIGNATURE=0; fi
  run_env "27-$u_name" "$u_exit" "$u_grep" "$@"
}
run_uname linux-aarch64   Linux   aarch64 0 "camy_${VER}_linux_arm64.tar.gz"
run_uname linux-x86_64    Linux   x86_64  0 "camy_${VER}_linux_amd64.tar.gz"
run_uname linux-armv6l    Linux   armv6l  0 "camy_${VER}_linux_arm.tar.gz"
run_uname linux-armv7l    Linux   armv7l  0 "camy_${VER}_linux_arm.tar.gz"
run_uname linux-armv8l    Linux   armv8l  0 "camy_${VER}_linux_arm.tar.gz"
run_uname linux-i686      Linux   i686    0 "camy_${VER}_linux_386.tar.gz"
run_uname linux-ppc64le   Linux   ppc64le 0 "camy_${VER}_linux_ppc64le.tar.gz"
run_uname linux-s390x     Linux   s390x   0 "camy_${VER}_linux_s390x.tar.gz"
run_uname linux-riscv64   Linux   riscv64 0 "camy_${VER}_linux_riscv64.tar.gz"
run_uname freebsd-amd64   FreeBSD amd64   0 "camy_${VER}_freebsd_amd64.tar.gz"
run_uname freebsd-arm64   FreeBSD arm64   0 "camy_${VER}_freebsd_arm64.tar.gz"
run_uname darwin-arm64    Darwin  arm64   0 "camy_${VER}_darwin_arm64.tar.gz"
run_uname freebsd-i386    FreeBSD i386    1 "unsupported architecture 'i386'"
run_uname freebsd-armv7   FreeBSD armv7   1 "unsupported architecture 'armv7'"
run_uname darwin-i386     Darwin  i386    1 "unsupported architecture 'i386'"
run_uname linux-mips      Linux   mips    1 "unsupported architecture 'mips'"
run_uname openbsd-amd64   OpenBSD amd64   1 "unsupported OS 'openbsd' (macOS, Linux and FreeBSD today; WSL2 counts)"

# row 28: a host with neither shasum nor sha256sum but FreeBSD's sha256 -q
# still verifies the checksum (and a wrong digest still fails).
NOSUM="$WORK/bin-freebsd-sum"
mkdir -p "$NOSUM"
for tool in awk basename cat chmod cp cut curl date dirname env find grep gzip head id ln ls mkdir mktemp mv readlink rm rmdir sed sh sleep sort tail tar tr uname wc; do
  tp=$(command -v "$tool" 2>/dev/null || :)
  case "$tp" in /*) ln -sf "$tp" "$NOSUM/$tool" ;; esac
done
real_shasum=$(command -v shasum 2>/dev/null || :)
real_sha256sum=$(command -v sha256sum 2>/dev/null || :)
cat > "$NOSUM/sha256" <<SUM
#!/bin/sh
[ "\$1" = "-q" ] || exit 2
if [ -n "$real_shasum" ]; then "$real_shasum" -a 256 "\$2" | awk '{print \$1}'; else "$real_sha256sum" "\$2" | awk '{print \$1}'; fi
SUM
chmod 755 "$NOSUM/sha256"
run_env "28-freebsd-sha256-verifies" 0 "checksum verified" \
  env PATH="$NOSUM" CAMY_DL_BASE="http://127.0.0.1:$PORT/good" CAMY_INSTALL_DIR="$WORK/install-28" \
      CAMY_NO_MODIFY_PATH=1 CAMY_VERSION="$VER" CAMY_REQUIRE_SIGNATURE=0
run_env "28-freebsd-sha256-wrong-digest-fails" 1 "checksum verification FAILED" \
  env PATH="$NOSUM" CAMY_DL_BASE="http://127.0.0.1:$PORT/r3" CAMY_INSTALL_DIR="$WORK/install-28b" \
      CAMY_NO_MODIFY_PATH=1 CAMY_VERSION="$VER" CAMY_REQUIRE_SIGNATURE=0

# row 29: every download from the channel pins https, redirects included,
# VERSION too, and the pin is set before the first of them.
first_curl=$(grep -n 'curl -f.*DL_BASE/VERSION' "$INSTALLER" | head -1 | cut -d: -f1)
pin_line=$(grep -n '^  proto_pin="--proto =https' "$INSTALLER" | head -1 | cut -d: -f1)
# The channel downloads name DL_BASE or the download helper's literal "$2": the
# pattern is single-quoted so grep sees the dollar sign, not an expansion.
# shellcheck disable=SC2016
channel_dl='DL_BASE\|"\$2"'
unpinned=$(grep 'curl -f' "$INSTALLER" | grep -v '^[[:space:]]*#' | grep -c "$channel_dl" || :)
pinned=$(grep 'curl -f' "$INSTALLER" | grep -v '^[[:space:]]*#' | grep "$channel_dl" | grep -c 'proto_pin' || :)
if [ -n "$pin_line" ] && [ -n "$first_curl" ] && [ "$pin_line" -lt "$first_curl" ] && [ "$unpinned" -gt 0 ] && [ "$unpinned" -eq "$pinned" ]; then
  echo "  ok 29-every-channel-download-pins-https"
  PASS=$((PASS + 1))
else
  echo "  x 29-every-channel-download-pins-https: pin at line '$pin_line', the VERSION fetch at '$first_curl', $pinned of $unpinned channel downloads carry it" >&2
  FAIL=$((FAIL + 1))
fi

# rows 30: the PATH line in the shell's rc file. Only a live
# line that sets PATH counts as already there; a commented-out one (the stock
# oh-my-zsh .zshrc has "# export PATH=$HOME/bin:$HOME/.local/bin:...") or one
# that merely names the folder used to, and then nothing was written. PATH
# holds only the tools ($NOMS), so link_now finds no folder to link into and
# the rc line is the whole answer — and nothing outside $WORK is touched.
# path_row NAME SHELL RC_REL WANT CONTENT: WANT is "added" or "kept".
path_row() {
  name=$1; sh_path=$2; rc_rel=$3; want=$4; content=$5
  home="$WORK/home-$name"
  mkdir -p "$home/.local/bin" "$(dirname "$home/$rc_rel")"
  printf '%s\n' "$content" > "$home/$rc_rel"
  out="$WORK/out-$name"
  got_exit=0
  env PATH="$NOMS" HOME="$home" SHELL="$sh_path" ZDOTDIR="" XDG_CONFIG_HOME="" \
      CAMY_DL_BASE="http://127.0.0.1:$PORT/good" CAMY_INSTALL_DIR="$home/.local/bin" \
      CAMY_VERSION="$VER" CAMY_REQUIRE_SIGNATURE=0 \
    sh "$INSTALLER" >"$out" 2>&1 || got_exit=$?
  added=$(grep -c '^# camy CLI (added by the installer)$' "$home/$rc_rel" || :)
  ok=1
  [ "$got_exit" = 0 ] || ok=0
  case "$want" in
    added) said="PATH added to ~/$rc_rel"; want_lines=1 ;;
    *)     said="PATH kept in ~/$rc_rel"; want_lines=0 ;;
  esac
  grep -qF "$said" "$out" || ok=0
  [ "$added" = "$want_lines" ] || ok=0
  if [ "$ok" = 1 ]; then
    echo "  ok $name"
    PASS=$((PASS + 1))
  else
    echo "  x $name: exit $got_exit, want PATH $want, $added installer lines in ~/$rc_rel" >&2
    sed 's/^/      | /' "$out" >&2
    sed 's/^/      rc| /' "$home/$rc_rel" >&2
    FAIL=$((FAIL + 1))
  fi
}
# The rc contents are the literal lines a shell file holds: the dollar signs
# are meant for the shell that later reads the file, not for this one.
# shellcheck disable=SC2016
path_row "30-zsh-commented-export-is-not-a-path-line" /bin/zsh .zshrc added \
  '# export PATH=$HOME/bin:$HOME/.local/bin:/usr/local/bin:$PATH'
# shellcheck disable=SC2016
path_row "30-zsh-indented-comment-is-not-a-path-line" /bin/zsh .zshrc added \
  '    #export PATH="$HOME/.local/bin:$PATH"'
# shellcheck disable=SC2016
path_row "30-zsh-line-that-only-names-the-folder" /bin/zsh .zshrc added \
  'alias lb="ls $HOME/.local/bin"'
# shellcheck disable=SC2016
path_row "30-zsh-live-export-is-kept" /bin/zsh .zshrc kept \
  'export PATH="$HOME/.local/bin:$PATH"'
# bash's rc is ~/.bash_profile on macOS (Terminal.app runs a login shell)
bash_rc=.bashrc
if [ "$OS" = darwin ]; then bash_rc=.bash_profile; fi
# shellcheck disable=SC2016
path_row "30-bash-live-path-line-is-kept" /bin/bash "$bash_rc" kept \
  'PATH="$HOME/.local/bin:$PATH"; export PATH'
# shellcheck disable=SC2016
path_row "30-fish-commented-add-path-is-not-a-path-line" /usr/bin/fish .config/fish/config.fish added \
  '# fish_add_path "$HOME/.local/bin"'
# shellcheck disable=SC2016
path_row "30-fish-live-add-path-is-kept" /usr/bin/fish .config/fish/config.fish kept \
  'fish_add_path "$HOME/.local/bin"'

# the same folder spelled another way is the same folder; a longer one is not
# shellcheck disable=SC2016
path_row "30-zsh-braced-home-is-kept" /bin/zsh .zshrc kept \
  'export PATH="${HOME}/.local/bin:$PATH"'
# shellcheck disable=SC2016
path_row "30-zsh-tilde-is-kept" /bin/zsh .zshrc kept \
  'path=(~/.local/bin $path)'
path_row "30-zsh-full-path-is-kept" /bin/zsh .zshrc kept \
  "export PATH=$WORK/home-30-zsh-full-path-is-kept/.local/bin/:/usr/bin"
# shellcheck disable=SC2016
path_row "30-zsh-a-longer-folder-is-another-folder" /bin/zsh .zshrc added \
  'export PATH="$HOME/.local/bin.old:$HOME/.local/bin/tools:$PATH"'

# row 31: bash on macOS reads the first of .bash_profile, .bash_login and
# .profile, and no other. The PATH line goes into the one that is read, and a
# file that would hide it is not made.
bash_login_row() {
  name="31-darwin-bash-$1"; have=$2; rc_rel=$3
  home="$WORK/home-$name"
  mkdir -p "$home/.local/bin"
  for f in $have; do echo 'MINE=1' > "$home/$f"; done
  out="$WORK/out-$name"
  got_exit=0
  env PATH="$FAKEU:$NOMS" FAKE_UNAME_S=Darwin FAKE_UNAME_M=arm64 HOME="$home" SHELL=/bin/bash \
      CAMY_DL_BASE="http://127.0.0.1:$PORT/plat" CAMY_INSTALL_DIR="$home/.local/bin" \
      CAMY_VERSION="$VER" CAMY_REQUIRE_SIGNATURE=0 \
    sh "$INSTALLER" >"$out" 2>&1 || got_exit=$?
  ok=1
  [ "$got_exit" = 0 ] || ok=0
  grep -qF "PATH added to ~/$rc_rel" "$out" || ok=0
  for f in .bash_profile .bash_login .profile; do
    lines=0
    if [ -e "$home/$f" ]; then lines=$(grep -c '^# camy CLI (added by the installer)$' "$home/$f" || :); fi
    if [ "$f" = "$rc_rel" ]; then
      [ "$lines" = 1 ] || ok=0
    else
      [ "$lines" = 0 ] || ok=0
    fi
    case " $have " in
      *" $f "*) grep -q '^MINE=1$' "$home/$f" || ok=0 ;;
      *) if [ "$f" != "$rc_rel" ] && [ -e "$home/$f" ]; then ok=0; fi ;;
    esac
  done
  if [ "$ok" = 1 ]; then
    echo "  ok $name"
    PASS=$((PASS + 1))
  else
    echo "  x $name: exit $got_exit, want the PATH line in ~/$rc_rel" >&2
    sed 's/^/      | /' "$out" >&2
    ls -A "$home" >&2
    FAIL=$((FAIL + 1))
  fi
}
bash_login_row keeps-profile ".profile" .profile
bash_login_row keeps-bash-login ".bash_login .profile" .bash_login
bash_login_row prefers-bash-profile ".bash_profile .bash_login .profile" .bash_profile
bash_login_row makes-bash-profile "" .bash_profile

# row 39: CAMY_VERSION set to something that is no version installs nothing.
# Cleaned down to nothing it used to install the newest release instead.
log_before=$(wc -l < "$WORK/server.log")
n=0
for pin in '!!!' ' ' latest 1 1.0 'x1.2.3' '1.0.7;id' '../1.0.7'; do
  n=$((n + 1))
  run_env "39-bad-pin-$n" 1 "CAMY_VERSION is set but isn't a version like 1.0.7 — nothing installed" \
    env PATH="$NOMS" CAMY_DL_BASE="http://127.0.0.1:$PORT/good" CAMY_INSTALL_DIR="$WORK/install-39" \
        CAMY_NO_MODIFY_PATH=1 CAMY_REQUIRE_SIGNATURE=0 CAMY_VERSION="$pin"
done
if [ -e "$WORK/install-39" ] || [ "$(wc -l < "$WORK/server.log")" != "$log_before" ]; then
  echo "  x 39-bad-pin: something was fetched or installed" >&2
  FAIL=$((FAIL + 1))
else
  echo "  ok 39-bad-pin: nothing fetched, nothing installed"
  PASS=$((PASS + 1))
fi
run_env "39-a-leading-v-is-the-same-version" 0 "installing v$VER" \
  env PATH="$NOMS" CAMY_DL_BASE="http://127.0.0.1:$PORT/good" CAMY_INSTALL_DIR="$WORK/install-39v" \
      CAMY_NO_MODIFY_PATH=1 CAMY_REQUIRE_SIGNATURE=0 CAMY_VERSION="v$VER"

# row 40: Ctrl-C and a kill end the install there and then, with the signal's
# exit code and the temp dir gone. A curl that takes a second stands in for a
# download in progress. python3 sends the signal: a shell's own background
# job ignores SIGINT.
SLOW="$WORK/bin-slow-curl"
mkdir -p "$SLOW" "$WORK/tmp-40"
printf '#!/bin/sh\necho started >>"%s"\nsleep 1\nexit 0\n' "$WORK/curl-40" > "$SLOW/curl"
chmod 0755 "$SLOW/curl"
for sig in INT:130 TERM:143 HUP:129; do
  rm -f "$WORK/curl-40"
  out="$WORK/out-40-${sig%%:*}"
  got_exit=0
  env PATH="$SLOW:$NOMS" TMPDIR="$WORK/tmp-40" CAMY_DL_BASE="http://127.0.0.1:$PORT/good" \
      CAMY_INSTALL_DIR="$WORK/install-40" CAMY_NO_MODIFY_PATH=1 CAMY_REQUIRE_SIGNATURE=0 CAMY_VERSION="$VER" \
    "$(command -v python3)" - "$INSTALLER" "${sig%%:*}" "$WORK/curl-40" >"$out" 2>&1 <<'PY' || got_exit=$?
import os, signal, subprocess, sys, time
signal.signal(signal.SIGINT, signal.SIG_DFL)
p = subprocess.Popen(["sh", sys.argv[1]])
for _ in range(100):
    if os.path.exists(sys.argv[3]):
        break
    time.sleep(0.05)
p.send_signal(getattr(signal, "SIG" + sys.argv[2]))
sys.exit(p.wait())
PY
  if [ "$got_exit" = "${sig##*:}" ] && [ "$(wc -l < "$WORK/curl-40" | tr -d ' ')" = 1 ] &&
     [ -z "$(ls -A "$WORK/tmp-40")" ] && [ ! -e "$WORK/install-40" ]; then
    echo "  ok 40-${sig%%:*}-ends-the-install"
    PASS=$((PASS + 1))
  else
    echo "  x 40-${sig%%:*}-ends-the-install: exit $got_exit, want ${sig##*:}, with one curl and no temp dir left" >&2
    sed 's/^/      | /' "$out" >&2
    FAIL=$((FAIL + 1))
  fi
done

# row 41: the link that makes camy work in open terminals never replaces a
# camy this installer did not put there. ~/bin is the one link folder a test
# can own.
# link_row NAME SETUP WANT_TARGET WANT_GREP: SETUP runs in the fake home.
link_row() {
  name=$1; setup=$2; want_to=$3; want_grep=$4
  home="$WORK/home-$name"
  mkdir -p "$home/bin" "$home/.local/bin"
  (cd "$home" && HOME="$home" && eval "$setup")
  out="$WORK/out-$name"
  got_exit=0
  env PATH="$home/bin:$NOMS" HOME="$home" SHELL=/bin/zsh ZDOTDIR="" \
      CAMY_DL_BASE="http://127.0.0.1:$PORT/good" CAMY_VERSION="$VER" CAMY_REQUIRE_SIGNATURE=0 \
    sh "$INSTALLER" >"$out" 2>&1 || got_exit=$?
  if [ "$got_exit" = 0 ] && [ "$(readlink "$home/bin/camy" 2>/dev/null || echo file)" = "$want_to" ] &&
     grep -qF "$want_grep" "$out"; then
    echo "  ok $name"
    PASS=$((PASS + 1))
  else
    echo "  x $name: exit $got_exit, ~/bin/camy -> $(readlink "$home/bin/camy" 2>/dev/null || echo file), want $want_to and '$want_grep'" >&2
    sed 's/^/      | /' "$out" >&2
    FAIL=$((FAIL + 1))
  fi
}
H41="$WORK/home-41"
link_row "41-no-camy-there-is-linked" ":" "$H41-no-camy-there-is-linked/.local/bin/camy" "linked via"
# shellcheck disable=SC2016
link_row "41-our-own-link-is-kept" 'ln -s "$HOME/.local/bin/camy" bin/camy' \
  "$H41-our-own-link-is-kept/.local/bin/camy" "linked via"
link_row "41-another-camys-link-is-left" 'mkdir cellar; echo x >cellar/camy; chmod 755 cellar/camy; ln -s ../cellar/camy bin/camy' \
  "../cellar/camy" "left $H41-another-camys-link-is-left/bin/camy alone — it isn't this installer's"
link_row "41-another-camys-file-is-left" 'echo mine >bin/camy; chmod 755 bin/camy' \
  file "left $H41-another-camys-file-is-left/bin/camy alone — it isn't this installer's"
if [ "$(cat "$H41-another-camys-file-is-left/bin/camy")" = mine ] &&
   grep -qF "open a new terminal" "$WORK/out-41-another-camys-file-is-left"; then
  echo "  ok 41-another-camys-file-is-left: its bytes are untouched, and a new terminal is named"
  PASS=$((PASS + 1))
else
  echo "  x 41-another-camys-file-is-left: the file changed, or the summary says this terminal has the new camy" >&2
  FAIL=$((FAIL + 1))
fi

# rows 42-45. PATH holds only the tools ($NOMS) plus what each row
# adds, so no camy of this host's is found and nothing outside $WORK is linked.

# row 42: another camy earlier on PATH answers: it is named, with how to remove
# it, and this terminal is never called ready.
# shadow_row NAME SETUP FIRST WANT_GREP ENV...: SETUP runs in the fake home,
# FIRST is the folder under it that PATH names before ~/.local/bin.
shadow_row() {
  name=$1; setup=$2; first=$3; want_grep=$4; shift 4
  home="$WORK/home-$name"
  mkdir -p "$home/$first" "$home/.local/bin"
  (cd "$home" && HOME="$home" && eval "$setup")
  run_env "$name" 0 "$want_grep" \
    env PATH="$home/$first:$home/.local/bin:$NOMS" HOME="$home" SHELL=/bin/zsh ZDOTDIR="" \
        CAMY_DL_BASE="http://127.0.0.1:$PORT/good" CAMY_VERSION="$VER" CAMY_REQUIRE_SIGNATURE=0 "$@"
  if grep -qF "$home/$first/camy" "$out" && ! grep -qF "ready in this terminal" "$out"; then
    echo "  ok $name: the other copy is named, and nothing says ready"
    PASS=$((PASS + 1))
  else
    echo "  x $name: the other copy is not named, or the terminal is called ready" >&2
    sed 's/^/      | /' "$out" >&2
    FAIL=$((FAIL + 1))
  fi
}
OLD='printf "#!/bin/sh\necho old\n" >old/camy; chmod 755 old/camy'
shadow_row "42-own-copy-shadows" "$OLD" old "first on your PATH"
shadow_row "42-brew-copy-shadows" \
  'mkdir -p Cellar/camy/1/bin; printf "#!/bin/sh\n" >Cellar/camy/1/bin/camy; chmod 755 Cellar/camy/1/bin/camy; ln -s ../Cellar/camy/1/bin/camy old/camy' \
  old "brew uninstall camy"
shadow_row "42-npm-copy-shadows" \
  'mkdir -p lib/node_modules/@camy/cli/bin; printf "#!/bin/sh\n" >lib/node_modules/@camy/cli/bin/camy.js; chmod 755 lib/node_modules/@camy/cli/bin/camy.js; ln -s ../lib/node_modules/@camy/cli/bin/camy.js old/camy' \
  old "npm uninstall -g @camy/cli"
shadow_row "42-pip-copy-shadows" \
  'mkdir -p env/lib/python3.13/site-packages/camy-1.dist-info; printf "#!/bin/sh\n" >env/bin/camy; chmod 755 env/bin/camy' \
  env/bin "pip uninstall camy"
shadow_row "42-shadows-with-no-path-change" "$OLD" old "another camy answers first" CAMY_NO_MODIFY_PATH=1

# row 43: macOS older than 13 is told before anything is fetched or replaced.
# A fake sw_vers answers FAKE_MACOS.
FAKEM="$WORK/bin-fake-sw-vers"
mkdir -p "$FAKEM"
# shellcheck disable=SC2016 # the fake sw_vers reads FAKE_MACOS when it runs
printf '#!/bin/sh\necho "$FAKE_MACOS"\n' > "$FAKEM/sw_vers"
chmod 755 "$FAKEM/sw_vers"
# mac_row NAME VERSION WANT_EXIT WANT_GREP: ~/camy starts as "old"
mac_row() {
  name=$1
  mkdir -p "$WORK/install-$name"
  echo old > "$WORK/install-$name/camy"
  run_env "$name" "$3" "$4" \
    env PATH="$FAKEM:$FAKEU:$NOMS" FAKE_UNAME_S=Darwin FAKE_UNAME_M=arm64 FAKE_MACOS="$2" \
        CAMY_DL_BASE="http://127.0.0.1:$PORT/plat" CAMY_INSTALL_DIR="$WORK/install-$name" \
        CAMY_NO_MODIFY_PATH=1 CAMY_VERSION="$VER" CAMY_REQUIRE_SIGNATURE=0
}
log_before=$(wc -l < "$WORK/server.log")
mac_row "43-macos-12-refused" 12.7.6 1 "camy needs macOS 13 or later, so nothing was installed"
if [ "$(cat "$WORK/install-43-macos-12-refused/camy")" = old ] &&
   ! tail -n +$((log_before + 1)) "$WORK/server.log" | grep -q "GET /plat/"; then
  echo "  ok 43-macos-12-refused: nothing fetched, the old camy is untouched"
  PASS=$((PASS + 1))
else
  echo "  x 43-macos-12-refused: fetched or replaced something" >&2
  FAIL=$((FAIL + 1))
fi
mac_row "43-macos-13-installs" 13.0 0 "installed"
mac_row "43-macos-27-installs" 27.0 0 "installed"

# row 44: a binary that cannot run is never swapped in
mkdir -p "$CHAN/r44" "$WORK/payload-44" "$WORK/install-44"
printf '#!/bin/sh\nexit 1\n' > "$WORK/payload-44/camy"
chmod 755 "$WORK/payload-44/camy"
tar -C "$WORK/payload-44" -czf "$CHAN/r44/$TARBALL" camy
H44=$(shasum -a 256 "$CHAN/r44/$TARBALL" 2>/dev/null | awk '{print $1}')
[ -n "$H44" ] || H44=$(sha256sum "$CHAN/r44/$TARBALL" | awk '{print $1}')
printf '%s  %s\n' "$H44" "$TARBALL" > "$CHAN/r44/SHA256SUMS-$VER"
echo old > "$WORK/install-44/camy"
run_env "44-binary-that-cannot-run" 1 "can't run on this computer" \
  env PATH="$NOMS" CAMY_DL_BASE="http://127.0.0.1:$PORT/r44" CAMY_INSTALL_DIR="$WORK/install-44" \
      CAMY_NO_MODIFY_PATH=1 CAMY_VERSION="$VER" CAMY_REQUIRE_SIGNATURE=0
if [ "$(cat "$WORK/install-44/camy")" = old ] &&
   [ -z "$(find "$WORK/install-44" -name '.camy.*')" ]; then
  echo "  ok 44-binary-that-cannot-run: the old camy is untouched"
  PASS=$((PASS + 1))
else
  echo "  x 44-binary-that-cannot-run: the old camy was replaced, or a staging file stayed" >&2
  FAIL=$((FAIL + 1))
fi

# row 45: a folder named camy in the way is an error, and nothing goes into it
mkdir -p "$WORK/install-45/camy"
run_env "45-folder-in-the-way" 1 "is a folder, so nothing was installed" \
  env PATH="$NOMS" CAMY_DL_BASE="http://127.0.0.1:$PORT/good" CAMY_INSTALL_DIR="$WORK/install-45" \
      CAMY_NO_MODIFY_PATH=1 CAMY_VERSION="$VER" CAMY_REQUIRE_SIGNATURE=0
if [ -z "$(ls -A "$WORK/install-45/camy")" ]; then
  echo "  ok 45-folder-in-the-way: the folder is still empty"
  PASS=$((PASS + 1))
else
  echo "  x 45-folder-in-the-way: something was moved into it" >&2
  FAIL=$((FAIL + 1))
fi

# rows 31-38: the second release signature.
# row 31: no row above may have asked the channel for a .mldsa65.
if grep -qF '.mldsa65' "$WORK/server.log"; then
  echo "  x 31-no-pq-key-fetches-no-mldsa65: an installer with no MLDSA_PUB_PEM asked for one" >&2
  grep -F '.mldsa65' "$WORK/server.log" | sed 's/^/      | /' >&2
  FAIL=$((FAIL + 1))
else
  echo "  ok 31-no-pq-key-fetches-no-mldsa65"
  PASS=$((PASS + 1))
fi

# Rows 32-38 need minisign. A throwaway key is made with openssl where it
# can; without it the rows that verify a real signature are skipped.
# pq_sign KEY FILE CONTEXT writes FILE.mldsa65.
pq_sign() {
  openssl pkeyutl -sign -inkey "$1" -rawin -in "$2" -out "$2.mldsa65" -pkeyopt "context-string:$3" >/dev/null 2>&1
}
# pq_dir NAME: a copy of the good release (tarball, manifest, .minisig) with no .mldsa65
pq_dir() {
  mkdir -p "$CHAN/$1"
  cp "$CHAN/good/$TARBALL" "$CHAN/good/SHA256SUMS-$VER" "$CHAN/good/SHA256SUMS-$VER.minisig" "$CHAN/$1/"
}
if [ -n "$SIGN" ]; then
  PQ=""
  printf 'probe' > "$WORK/pq-probe"
  if command -v openssl >/dev/null 2>&1 \
     && ! openssl version 2>/dev/null | grep -q '^LibreSSL' \
     && openssl list -signature-algorithms 2>/dev/null | grep -qF 'ML-DSA-65' \
     && openssl genpkey -algorithm ML-DSA-65 -out "$WORK/pq.key" >/dev/null 2>&1 \
     && openssl genpkey -algorithm ML-DSA-65 -out "$WORK/pq-other.key" >/dev/null 2>&1 \
     && openssl pkey -in "$WORK/pq.key" -pubout -out "$WORK/pq.pub" >/dev/null 2>&1 \
     && pq_sign "$WORK/pq.key" "$WORK/pq-probe" camy-release-v1; then
    PQ=1
    PQ_PEM=$(cat "$WORK/pq.pub")
  else
    PQ_PEM=$(printf '%s\n%s\n%s' '-----BEGIN PUBLIC KEY-----' 'c3RhbmQtaW4=' '-----END PUBLIC KEY-----')
  fi
  set_pq_pem "$INSTALLER" "$WORK/install-pq.sh" "$PQ_PEM"

  pq_dir pq-good
  pq_dir pq-missing
  pq_dir pq-optout
  if [ -n "$PQ" ]; then
    pq_sign "$WORK/pq.key" "$CHAN/pq-good/SHA256SUMS-$VER" camy-release-v1
    pq_dir pq-foreign
    pq_sign "$WORK/pq-other.key" "$CHAN/pq-foreign/SHA256SUMS-$VER" camy-release-v1
    pq_dir pq-context
    pq_sign "$WORK/pq.key" "$CHAN/pq-context/SHA256SUMS-$VER" camy-release-v2
    # a second signature over other bytes must not pass
    mkdir -p "$CHAN/pq-bytes" && cp "$CHAN/good/$TARBALL" "$CHAN/pq-bytes/"
    { cat "$CHAN/good/SHA256SUMS-$VER"; cat "$CHAN/good/SHA256SUMS-$VER"; } > "$CHAN/pq-bytes/SHA256SUMS-$VER"
    sign_manifest "$CHAN/pq-bytes/SHA256SUMS-$VER"
    cp "$CHAN/pq-good/SHA256SUMS-$VER.mldsa65" "$CHAN/pq-bytes/"
  else
    printf 'stand-in signature' > "$CHAN/pq-good/SHA256SUMS-$VER.mldsa65"
  fi

  BASE_INSTALLER=$INSTALLER
  INSTALLER="$WORK/install-pq.sh"
  if [ -n "$PQ" ]; then
    run_case "32-pq-both-signatures-verified" pq-good "$VER" 0 "signature and checksum verified"
  fi
  # with a key set, a missing .mldsa65 is refused
  run_case "33-pq-signature-missing" pq-missing "$VER" 1 "release signature is missing"
  if [ -n "$PQ" ]; then
    run_case "34-pq-foreign-key"      pq-foreign "$VER" 1 "not signed by camy's release key"
    run_case "35-pq-wrong-context"    pq-context "$VER" 1 "not signed by camy's release key"
    run_case "36-pq-over-other-bytes" pq-bytes   "$VER" 1 "not signed by camy's release key"
  else
    echo "  -- 32, 34-36 post-quantum rows skipped: this host's openssl can't make ML-DSA-65 signatures"
  fi

  # row 37: an openssl that cannot check the second signature
  NOSSL="$WORK/bin-no-openssl"
  mkdir -p "$NOSSL"
  for tool in awk basename cat chmod cp cut curl date dirname env find grep gzip head id ln ls minisign mkdir mktemp mv readlink rm rmdir sed sh shasum sha256sum sleep sort tail tar tr uname wc; do
    tp=$(command -v "$tool" 2>/dev/null || :)
    case "$tp" in /*) ln -sf "$tp" "$NOSSL/$tool" ;; esac
  done
  run_env "37-pq-no-openssl-installs-on-minisign" 0 "signature and checksum verified" \
    env PATH="$NOSSL" CAMY_DL_BASE="http://127.0.0.1:$PORT/pq-good" CAMY_INSTALL_DIR="$WORK/install-37" \
        CAMY_NO_MODIFY_PATH=1 CAMY_VERSION="$VER"
  run_env "37-pq-no-openssl-signature-missing-refused" 1 "release signature is missing" \
    env PATH="$NOSSL" CAMY_DL_BASE="http://127.0.0.1:$PORT/pq-missing" CAMY_INSTALL_DIR="$WORK/install-37b" \
        CAMY_NO_MODIFY_PATH=1 CAMY_VERSION="$VER"

  # row 38: the CAMY_REQUIRE_SIGNATURE=0 opt-out skips this signature too
  log_before=$(wc -l < "$WORK/server.log")
  run_env "38-pq-opt-out-skips-it" 0 "signature NOT checked" \
    env CAMY_DL_BASE="http://127.0.0.1:$PORT/pq-optout" CAMY_INSTALL_DIR="$WORK/install-38" \
        CAMY_NO_MODIFY_PATH=1 CAMY_VERSION="$VER" CAMY_REQUIRE_SIGNATURE=0
  if tail -n +$((log_before + 1)) "$WORK/server.log" | grep -qF '.mldsa65'; then
    echo "  x 38-pq-opt-out-skips-it: asked for the .mldsa65 under the opt-out" >&2
    FAIL=$((FAIL + 1))
  else
    echo "  ok 38-pq-opt-out-skips-it: no .mldsa65 round-trip"
    PASS=$((PASS + 1))
  fi
  INSTALLER=$BASE_INSTALLER
else
  echo "  -- 32-38 post-quantum rows skipped: minisign is not installed"
fi

echo ""
echo "$PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
