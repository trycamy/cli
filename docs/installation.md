# Installation

camy ships as a single static binary. Install it with the one-line script,
with Homebrew, or from a tarball you download by hand — then confirm it's
working with [`camy doctor`](reference/camy_doctor.md).

## Supported platforms

- macOS 13 or later, arm64 or amd64
- Linux, arm64 or amd64, and from 1.0.7 also 386, 32-bit ARM (ARMv6 and
  ARMv7), ppc64le, s390x and riscv64
- FreeBSD, arm64 or amd64, from 1.0.7

The one-line installer and a manual download cover every platform above.
Homebrew, npm and PyPI carry macOS and Linux on arm64 and amd64 only.

On FreeBSD, commands Camy runs on your computer are refused unless you turn
the local sandbox off, because camy has no OS sandbox for it yet.
`camy --version` says so on stderr:

```text
Commands don't run on FreeBSD: camy has no OS sandbox for it yet. Everything else works.
```

Running under WSL2 counts as Linux: install and update the same way you
would on a native Linux machine.

## The one-line installer

```bash
curl -fsSL https://camy.ai/cli/install.sh | sh
```

The installer needs [minisign](https://jedisct1.github.io/minisign/) to
check the release signature, and since 1.0.6 it won't install without it.
Install it first, including on CI machines that run the script:

```bash
brew install minisign       # macOS
sudo apt install minisign   # Debian and Ubuntu
```

Without it the script stops before downloading anything and says how to
get it. To install anyway, protected by TLS and a checksum only, set
`CAMY_REQUIRE_SIGNATURE=0`; that is discouraged.

The script itself never uses `sudo`. In order, it:

1. **Resolves what to install.** It picks a download base (default
   `https://dl.camy.sh/stable`), which must be an `https://` address, and
   an install directory (default `~/.local/bin`), which must be an
   absolute path. If that directory holds a folder named `camy`, it stops
   and installs nothing. It checks that `minisign` is there. Then it picks the
   version to fetch: either the value you passed in `CAMY_VERSION`, or the
   current version from that base's `VERSION` file. A `VERSION` that is too old
   is refused, so a rolled-back mirror can't steer a fresh install onto an
   old build. To install an older version on purpose, set `CAMY_VERSION`.
2. **Detects your platform.** OS (`darwin`, `linux` or `freebsd`) and
   architecture (`arm64` or `amd64`, with `aarch64` and `x86_64` accepted as
   aliases, and on Linux also `i386` to `i686`, `armv6l`, `armv7l` or
   `armv8l`, `ppc64le`, `s390x` or `riscv64`). A system or chip the release doesn't build stops the install
   with a message that names it, before any tarball is downloaded. So does a
   Mac older than macOS 13:
   `camy needs macOS 13 or later, so nothing was installed on this Mac (it runs macOS 12.7).`
3. **Downloads and verifies.** It fetches your platform's release tarball
   and that release's own checksum manifest, `SHA256SUMS-<version>`. It
   verifies the manifest's signature with the camy release key built into
   the script, and a missing signature or one by any other key stops the
   install. It then checks the tarball's SHA-256 against the manifest. Any
   mismatch, or no match, stops the install, and the temp download
   directory is removed on the way out. The summary line reads
   `signature and checksum verified`, or, with
   `CAMY_REQUIRE_SIGNATURE=0`, `checksum verified` and
   `signature NOT checked — you set CAMY_REQUIRE_SIGNATURE=0`.
   [Verifying releases](verifying-releases.md#what-the-installer-and-camy-update-check)
   covers what each check proves.
4. **Stages and installs atomically.** The tarball is unpacked in a temporary
   directory. The binary is staged as a randomly-named file inside your
   install directory — so the final swap is a same-filesystem rename — and
   made executable. The script runs it once, and if it can't start here the
   install stops with `the downloaded camy can't run on this computer, so
   nothing was installed or replaced.` Then it is moved into place with a
   single rename. There's never a moment where `camy` at its final path is a
   partial file.
5. **Installs completions and man pages, best-effort.** If the release
   tarball includes them, shell completions and man pages are copied into
   the XDG locations listed under [After installing](#after-installing). A
   missing completion or man page never fails the install.
6. **Wires up your `PATH`.** Two steps, below.

### PATH wiring

Unless you've set `CAMY_NO_MODIFY_PATH=1`, the script does two things.

**For the terminals you already have open.** If your install directory
isn't already on `PATH`, it symlinks the binary into the first writable,
already-on-`PATH` directory it finds among `/opt/homebrew/bin`,
`/usr/local/bin`, and `~/bin`, so every open terminal picks up `camy`
immediately. If one of them already holds a `camy` this installer didn't
link there, the script leaves it alone, says so, and tries the next. If it
can't link into any of them, open a new terminal instead.

**For the shells you open next.** It appends a `PATH` line to your rc file
— `export PATH="…"` for zsh, bash, and other POSIX shells, or
`fish_add_path …` for fish — commented, so it's easy to find and remove.
It's added even when the directory is on `PATH` some other way, and
skipped only when a line of the rc file that isn't commented out already
sets `PATH` with it, spelled as `$HOME/…`, `${HOME}/…`, `~/…` or the full
path.

The rc file is chosen from your `$SHELL`:

| Shell | File |
|---|---|
| zsh | `~/.zshrc`, or `$ZDOTDIR/.zshrc` |
| bash | On macOS, the first of `~/.bash_profile`, `~/.bash_login` and `~/.profile` that exists, or a new `~/.bash_profile` when none does. `~/.bashrc` on Linux and FreeBSD |
| fish | `~/.config/fish/config.fish` |
| anything else | `~/.profile` |

On macOS, bash reads only the first of those three files it finds, so the
line goes into the one it already reads.

### When another camy answers first

If a different `camy` comes earlier on your `PATH`, such as one from
Homebrew or npm, the script still installs, then names the other one and
how to remove it. It removes nothing itself:

```text
  → left /opt/homebrew/bin/camy alone — it isn't this installer's
  ✓ PATH added to                      ~/.zshrc, open a new terminal to use this one
  → another camy answers first         /opt/homebrew/bin/camy
                                      to remove it: brew uninstall camy

  → try:  /Users/you/.local/bin/camy
```

When it can't tell what installed the other copy, the last row reads
`remove it, or put <directory> first on your PATH`. Until you do either,
run the new one by the full path on the `try:` line.

### Environment variables

| Variable | Effect |
|---|---|
| `CAMY_VERSION` | Install this exact version instead of whatever the channel's `VERSION` file currently points at. It must be a full version, like `1.0.0`; a leading `v` is accepted. With anything else the installer says so and stops, and installs nothing. |
| `CAMY_INSTALL_DIR` | Install to this directory instead of `~/.local/bin`. It must be an absolute path; the installer names the problem and stops otherwise. |
| `CAMY_NO_MODIFY_PATH` | Set to `1` to skip both the `PATH` symlink and the rc-file edit. The script prints the export line for you to add yourself. |
| `CAMY_REQUIRE_SIGNATURE` | The signature check is on by default. Set to `0` to install without `minisign`, protected by TLS and a checksum only (discouraged). |
| `CAMY_DL_BASE` | Download from this base URL instead of `https://dl.camy.sh/stable`. It must be an `https://` address; plain `http://` is accepted only for `127.0.0.1`, `localhost` or `[::1]`. Pointing it at a mirror is how the script itself is retargeted. Once `camy` is installed, `camy update` treats `CAMY_DL_BASE` differently; see [Updating](#updating). |

```bash
# Pin a version
curl -fsSL https://camy.ai/cli/install.sh | CAMY_VERSION=1.0.0 sh

# Install somewhere else
curl -fsSL https://camy.ai/cli/install.sh | CAMY_INSTALL_DIR="$HOME/bin" sh

# Skip PATH changes
curl -fsSL https://camy.ai/cli/install.sh | CAMY_NO_MODIFY_PATH=1 sh
```

## Homebrew

```bash
brew tap trycamy/tap
brew install camy
```

The tap is added once; from then on `brew install camy`, `brew upgrade camy`,
and `brew uninstall camy` work by the short name. The one-line form
`brew install trycamy/tap/camy` taps and installs in a single step.

The formula installs shell completions and man pages alongside the binary,
so there's nothing extra to set up. It is regenerated from the release
channel by the tap's own workflow whenever a version ships, so
`brew upgrade camy` follows releases without anyone editing it by hand.

A Homebrew-managed `camy` isn't updated or removed by `camy update` or
`camy uninstall` — both detect a Homebrew install and point you at
`brew upgrade camy` or `brew uninstall camy` instead. `camy update --check`
still reports what's out, and names `brew upgrade camy` as the way to
install it. Only a binary inside Homebrew's `Cellar` counts as
Homebrew-managed: a `camy` copied straight into a Homebrew `bin` folder
updates in place.

## npm

```bash
npm install -g @camy/cli
```

`@camy/cli` is a small launcher; the binary for your platform arrives
as an optional dependency (`@camy/cli-darwin-arm64` and its siblings), so
nothing is downloaded when the package installs. `npx @camy/cli` works without a
global install. Update with `npm update -g @camy/cli` and remove with
`npm uninstall -g @camy/cli`; `camy update` and `camy uninstall` detect an npm
install and point you at those, and `camy update --check` still reports
what's out. Packages are published by this repository's
own [release workflow](../.github/workflows/release-mirror.yml) from the
channel's verified tarballs, with npm provenance.

## pip, pipx and uv

```bash
uv tool install camy     # or: pipx install camy
```

`pip install camy` works too, inside a virtual environment, and `uvx camy`
runs it without installing. The package is
[camy on PyPI](https://pypi.org/project/camy/): one wheel per platform and
no source package. Each wheel carries the binary from the signed release,
byte for byte, and installs it as `camy` in the environment's `bin` folder,
so nothing else is downloaded when you install.

`camy update` and `camy uninstall` detect such an install and point you at
the tool that made it, and `camy update --check` still reports what's out:

| Installed with | Update | Remove |
| --- | --- | --- |
| `uv tool install camy` | `uv tool upgrade camy` | `uv tool uninstall camy` |
| `pipx install camy` | `pipx upgrade camy` | `pipx uninstall camy` |
| `pip install camy` | `pip install --upgrade camy` | `pip uninstall camy` |
| `uvx camy` | `uvx camy@latest` | `uv cache prune`, then `uv cache clean camy` |

`uv cache prune` clears every unused entry in uv's cache, not only camy's.

Wheels are published by this repository's own
[release workflow](../.github/workflows/release-mirror.yml) from the
channel's verified tarballs, with PyPI attestations.

## Camy for Mac

Running Camy's resident agent [on your own Mac](device.md) needs the Mac
application, `Camy.app`: a notarized bundle around the same `camy` binary,
available from 1.0.2 as `Camy_<version>_darwin.zip` on each
[GitHub Release](https://github.com/trycamy/cli/releases/latest). Unzip it,
move `Camy.app` to `/Applications` or `~/Applications`, and run
`camy device install` from it to start the resident agent at every login.
Apart from updating and uninstalling, below, every other command on this
site works the same from the bundle's `camy` as from any other install, and
you can link this Mac from any install. Only
[`camy device install`](reference/camy_device_install.md) insists on the
bundle. From any other install it exits 2 with this message:

```text
camy: Linking a computer only works from the Camy app — download it at
      https://github.com/trycamy/cli/releases/latest and try again from there.
```

Despite its wording, the refusal is about installing the resident agent, not
about linking. The link it gives is the latest GitHub Release, where the zip
is.

From 1.0.7, `camy update` and `camy uninstall` refuse the `camy` inside
`Camy.app`, since it is part of the app, and exit 2 with
`this camy is part of the Camy app`. The hint for `camy update` is
`download the new Camy app at https://github.com/trycamy/cli/releases/latest`,
and for `camy uninstall` it is `remove Camy from Applications`.
`camy update --check` still reports what's out, and names that download.

## Manual download

Download a release tarball directly from `https://dl.camy.sh/stable/`.
Each platform's tarball is named:

```text
camy_<version>_<os>_<arch>.tar.gz
```

for example `camy_1.0.0_darwin_arm64.tar.gz`. The tarball contains the
`camy` binary at its root, plus `README.md`, `THIRD-PARTY-NOTICES.md` and,
when the release ships them, `completions/` and `manpages/` directories.

A `SHA256SUMS` file alongside the tarballs lets you verify the download
yourself:

```bash
shasum -a 256 -c <(grep camy_1.0.0_darwin_arm64.tar.gz SHA256SUMS)
```

For a stronger, signature-based verification of a specific release, see
[Verifying releases](verifying-releases.md).

Once you trust the tarball, unpack it and put `camy` somewhere on your
`PATH` — for example:

```bash
tar -xzf camy_1.0.0_darwin_arm64.tar.gz
mkdir -p ~/.local/bin
mv camy ~/.local/bin/camy
chmod +x ~/.local/bin/camy
```

## After installing

```bash
camy doctor
camy version
```

[`camy doctor`](reference/camy_doctor.md) checks the binary, your `PATH`,
the version, keychain access, sign-in status, API reachability, and
terminal capabilities, and prints a fix for anything that needs one. Only
`auth`, `api` and a `keychain` that doesn't answer can fail the command;
every other row is a caution at most.

Before you sign in, the `auth` row fails and `camy doctor` exits 1 —
that's expected, and the `api` row doesn't appear at all until there's a
key to check with. [Troubleshooting](troubleshooting.md#start-with-camy-doctor)
reads each row in full.

[`camy version`](reference/camy_version.md) prints the installed version
and platform on stdout, for example `camy v1.0.6 (darwin/arm64)`, and a
sentence about the local command sandbox on stderr. Add `--json` for a
machine-readable object that also carries the build `commit`.

### Shell completions

If the installer or Homebrew didn't already put completions in place,
generate them yourself:

```bash
mkdir -p ~/.local/share/bash-completion/completions ~/.local/share/zsh/site-functions ~/.config/fish/completions
camy completion bash > ~/.local/share/bash-completion/completions/camy
camy completion zsh > ~/.local/share/zsh/site-functions/_camy
camy completion fish > ~/.config/fish/completions/camy.fish
```

For zsh, make sure `~/.local/share/zsh/site-functions` is on your `$fpath`
before `compinit` runs.

The installer and `camy update` write completions to these paths, where
`$XDG_DATA_HOME` defaults to `~/.local/share` and `$XDG_CONFIG_HOME` to
`~/.config`:

| Shell | File |
|---|---|
| bash | `$XDG_DATA_HOME/bash-completion/completions/camy` |
| zsh | `$XDG_DATA_HOME/zsh/site-functions/_camy` |
| fish | `$XDG_CONFIG_HOME/fish/completions/camy.fish` |

### Man pages

Man pages, when present in the release tarball, are installed to
`man/man1/` under `$XDG_DATA_HOME`. Add the `man` directory above it —
`~/.local/share/man`, or `$XDG_DATA_HOME/man` — to your `MANPATH` if it
isn't picked up automatically.

## Updating

```bash
camy update
```

[`camy update`](reference/camy_update.md) fetches the new release's signed
manifest and verifies its signature with the minisign key built into camy,
then downloads the current version for your platform, checks it against
that manifest, and swaps it into place with a single atomic rename. The
running binary is never touched until the new one has been fully downloaded
and verified, so a failed download or check leaves you exactly where you
started. [Verifying releases](verifying-releases.md#what-the-installer-and-camy-update-check)
covers the checks in full.

Before the swap, camy keeps a copy of the version you were running in
`~/.local/state/camy/update/` (`$XDG_STATE_HOME/camy/update/` when that is
set). After the swap it runs the new binary once, and only when that binary
starts and reports the version it was meant to be does camy say it updated:

```text
✓ updated — v1.0.3 → v1.0.4
signature and checksum verified · swapped in place · next run is the new one
```

If the new binary doesn't start, camy exits 1 and, when it was able to keep
a copy, puts the version you were running back in place:

```text
camy: camy v1.0.4 didn't pass its check after install, so v1.0.3 is back in
      place
      try again later, or report it at https://camy.ai/support
```

Otherwise reinstall with the installer and `CAMY_VERSION`; see
[Troubleshooting](troubleshooting.md#when-the-new-version-doesnt-start).
camy keeps one copy, and the next update replaces it.

Run with `sudo`, `camy update` keeps that copy, and writes shell
completions, only in folders that belong to root. When the update folder
is yours, as it is when `sudo` keeps your `HOME`, the update still
installs, but without a copy to put back if the new version doesn't start.
From 1.0.7 it also leaves no record of when it last checked for an update
in your folders, so nothing is left there that you can't replace.

If the channel has nothing newer than the binary you are running, `camy
update` prints `up to date` and exits 0 without downloading anything. It
never downgrades.

On the `stable` channel, `camy update` and `camy update --check` also look
for a recent signed statement that the channel offers the newest release.
When the last one camy verified is too old, or names a newer release than
the channel does, one more line follows the result:

```text
! can't confirm that's the newest release — the update channel last checked in Dec 28
```

That line never stops an update or changes the exit code. Under `--json`
the same answer is two fields, on the result of an update, of `--check` and
of `up to date`: `channel_current` (`true` or `false`) and
`channel_checked`, the date of the last statement camy verified
(`"2026-12-28"`), or `null` when there is none, and then the line above isn't
printed. See
[Is this the newest release?](verifying-releases.md#is-this-the-newest-release).

Check what's available without installing it:

```bash
camy update --check
camy update --check --json
```

`--check` works on a Homebrew, npm, pip, pipx or uv install too. After
`camy v<version> is out` it names that install's own command, such as
`brew upgrade camy`, `npm update -g @camy/cli` or `uv tool upgrade camy`,
rather than `camy update installs it in place`.

Switch channels with `--channel`:

```bash
camy update --channel canary
```

`--channel` accepts `stable` or `canary`. Without it, camy uses
`CAMY_CHANNEL` when that names a channel, and `stable` otherwise; a
`CAMY_CHANNEL` that is neither is ignored with a note, not an error.

`CAMY_DL_BASE` does not redirect `camy update` on a released binary. That
override is inert once `camy` has an actual version stamped into it, which
closes off a shell environment being used to point your live install at an
untrusted host.

It only has an effect on an unreleased development build, and even there
only when it is an `https://` URL; anything else is ignored. Either way
`camy update` says so on stderr rather than ignoring the variable
silently.

### The update note

After a command that succeeds, if a newer version is available, camy prints
a one-line note about it to stderr — at most once per day. Silence it with:

```bash
export CAMY_NO_UPDATE_NOTE=1
```

`CAMY_NO_UPDATE_CHECK=1` is accepted as an alias of `CAMY_NO_UPDATE_NOTE=1`.
The note never appears in `--json`/`--jq`/`--template` output, under
`--quiet`, or when stderr isn't a terminal. On a Homebrew, npm, pip, pipx
or uv install it names that install's own command. When the
channel can't be reached, camy tries again an hour later rather than
waiting until the next day.

### When the install directory isn't writable

If `camy update` can't write to the directory the binary lives in, it
doesn't fail with a raw permission error. It prints a diagnosis explaining
why (for example, the directory belongs to another user, or to root) and a
concrete fix, such as re-running the installer or using `sudo`.

Re-running the installer reinstalls into `~/.local/bin`, which you always
own. If the old copy is still earlier in your `PATH`, or you reached it
through a symlink, the diagnosis also tells you to remove that symlink, or
to put `~/.local/bin` ahead of the old directory in `PATH`, before the new
copy takes over.

[Troubleshooting](troubleshooting.md#the-diagnosis-card-when-the-binarys-directory-isnt-writable)
shows the shapes that card takes.

## Uninstalling

```bash
camy uninstall
```

[`camy uninstall`](reference/camy_uninstall.md) is interactive by default.
It asks you to type `uninstall` to confirm before removing the binary, then
asks separately whether to also remove your config, state, cache, and
stored key. Answering no to the second prompt leaves your config and stored
key in place, in case you're reinstalling.

A yes removes the key of every [profile](configuration.md#profiles) on this
computer, not only the current one. When another profile has a key stored,
the question says so:

```text
also remove config, state, and every profile's key? [y/N]
```

`✓ clean` is printed only when every key is gone. A key camy couldn't
remove is named on stderr instead.

On a Mac linked to Camy, from 1.0.7, it asks one more question before that
one:

```text
this Mac is linked to Camy; also remove the link? [y/N]
```

A yes does what [`camy device forget`](device.md#take-it-back) does: it
stops the resident agent, deletes this Mac's keys, and revokes the link, or
says to revoke it on camy.ai when it can't. No, or no answer, leaves the
link.

For scripts, pass `--confirm uninstall` to satisfy the confirmation gate
and `--no-input` to skip the second prompt; `--no-input` without
`--confirm` exits 2 (see [Exit codes](exit-codes.md)):

```bash
camy uninstall --confirm uninstall --no-input
```

`--no-input` never removes config, state, or your keychain entry on its
own: that step always requires an interactive answer, so a scripted
uninstall never silently wipes a stored credential. It asks nothing about
the link either, and leaves it.

With `--json`, `camy uninstall` prints one object: `ok`, `removed` (the
paths it deleted) and `clean`, which is `true` only when config, state and
every key went too. When you said yes to that question, `keys_left` lists
the profiles whose key is still stored.

## Next steps

- [Quick start](quickstart.md) — sign in and do something useful
- [Authentication](authentication.md) — device-flow sign-in, keys, and profiles
