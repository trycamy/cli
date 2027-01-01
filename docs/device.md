# Your Mac as a device

Camy can run on your own Mac as a resident agent: a background process that
stays linked to your account, holds only the capabilities you grant it and
then allow on this Mac, and keeps a local record of everything it accepted or
refused. This page covers installing it, linking it, granting it scopes,
saying yes to them, and taking it back.

You can link this Mac from any install of `camy`: `camy device enroll`, and
linking as you sign in with `camy auth login`, work from the one-line
installer, Homebrew, npm, PyPI, or a downloaded tarball. Only `camy device install`,
which runs the resident agent in the background, needs **Camy.app**, the
notarized Mac application. The other installs carry the same binary and run
every other command on this site, but a bare executable has no bundle
identity, so it can't hold a macOS permission grant. From one of them,
`camy device install` refuses with:

```text
camy: Linking a computer only works from the Camy app — download it at https://github.com/trycamy/cli/releases/latest and try again from there.
```

Despite that wording, linking works from any install; only the background
agent needs the app. See [Camy for Mac](installation.md#camy-for-mac).

## Link this Mac

The quickest way is to sign in. On an interactive terminal, `camy auth login`
signs you in and links this Mac in the same browser approval; see
[Linking this Mac as you sign in](authentication.md#linking-this-mac-as-you-sign-in).
To link it on its own, for example after signing in with `--no-device`:

```bash
camy device enroll
```

The command prints a short code and a link on camy.ai, and from 1.0.7 a QR
code of the link under it, in the cases
[Quick start](quickstart.md#sign-in) lists. Open the link, confirm
the code, and approve the link in the browser; the command waits until you
do. Ctrl-C while it waits stops it and removes the signing key it had
started to make. If camy.ai no longer knows the code, the command stops at
once with `that sign-in is no longer pending — nothing more will arrive from it`
and the hint `run camy device enroll again`, exit 1. Under `--no-input` it
refuses, because linking needs a browser approval:

```text
camy: linking a computer needs a browser approval
      run it without --no-input
```

`--label` gives this Mac a name other than its host name. A Mac that is
already linked refuses (`This Mac is already linked as <name>.`); run
`camy device forget` first to link it again. A link this Mac already knows
was revoked doesn't count: linking again replaces it. `camy device enroll`
treats a link whose credential expired the same way, but only once the
resident agent has run and recorded the expiry. `camy auth login` links this
Mac again as soon as the expiry date it has on record has passed. When the
old link is still listed at Camy, camy revokes it with your terminal's
sign-in, or tells you to revoke it under Settings, then Your computers. If
linking isn't available for your account, the command says
`Linking a computer isn't on for your account yet.` and exits 7; versions
before 1.0.6 exited 1 here, so update any script that checks for that code.

Linking leaves two things on this Mac. The first is a signing key, made on
this Mac, that never leaves it. This release keeps that key in a file, and
says so before you approve:

```text
  ⋮ key made on this Mac (software) · never leaves it · reads only, for good
```

A Mac whose signing key is kept in a file can only ever be granted reading.

The second is this Mac's own Camy credential, which the approval returns.
camy stores it the way it stores your terminal's key, and this Mac uses it
whenever it talks to Camy for itself. The credential expires. It is renewed
only while the resident agent, which `camy device install` starts from
Camy.app, is running during the last days before the expiry (see
[Run it in the background](#run-it-in-the-background)). Without the agent,
the link expires and `camy auth login` links this Mac again (see
[Status](#status)). `camy device forget` removes both.

A freshly linked Mac can do nothing. Every capability is a grant you add, and
each grant does nothing until someone
[says yes to it on this Mac](#say-yes-to-a-grant-on-this-mac).

## Grant and remove scopes

```bash
camy device scope add ~/Projects --read
camy device scope list
camy device scope remove <id>
```

A grant names a capability and the paths it covers. `add` needs one of
`--read`, `--write`, or `--capability NAME`, and at least one PATH. `--read`
grants `files.read`, `--write` grants `files.write`, and `--capability` names
any other capability; it wins if you also give `--read` or `--write`.
`--read` and `--write` together are refused
(`pick one of --read/--write, or use --capability for anything else`). With
no capability flag, `add` refuses with
`say what it may do: --read, --write, or --capability NAME`; with a flag but
no path, it refuses with `which folders? give at least one PATH`.
`--network` allows outbound network for that grant, `--expires` gives it an
RFC 3339 end time instead of standing, and `--mode-ceiling` sets the highest
mode the grant is honored in (`watching` unless you set it).

At a terminal, `add` makes the grant and then asks you to allow it, as
described in [the next section](#say-yes-to-a-grant-on-this-mac). With
`--no-input`, or without a terminal, it makes the grant, leaves it waiting,
and exits 0:

```text
  ○ waiting for you on MacBook Air — run camy device in its terminal to allow it
```

With `--json` it prints the grant with `"waiting": true`, also exit 0. A
script that adds a grant can't count on it until a person has run
`camy device` on this Mac.

Adding or removing a grant needs the `keys:manage` permission, which a plain
`camy auth login` doesn't give this terminal's key. camy
[asks for it once in your browser](authentication.md#when-a-command-needs-another-permission),
as `managing keys`, and carries on. Where it can't ask, such as in a script or
with `--json`, the command is refused with exit 3 and nothing changes.

A PATH can be a folder, which covers everything beneath it, or a single
file, which covers only that file. `~` means your home folder on this Mac,
whether you add the grant here or in Settings. The resident agent skips a
single-file grant whose path is a link, and a command grant on a file,
since commands run in folders, and says so in its log.

A Mac whose signing key is kept in a file can only be granted reading. camy
refuses anything more before it asks Camy:

```text
camy: MacBook Air's key isn't hardware-backed, so it can only be granted reading — files.write needs a Secure Enclave key.
```

`camy device scope list` shows each live grant's capability, paths, and id. A
grant nobody has allowed here yet is marked `waiting for you — camy device`,
and with `--json` its row carries `"waiting": true`; the field is absent on a
grant you allowed. A script that reads the list as what Camy can touch must
skip the rows with `waiting`. Revoked and expired grants are left out.

`camy device scope remove` takes a grant's id, or a prefix of it that matches
only one live grant, and asks before it removes anything. Give the exact id
of a grant that is already revoked or expired and camy reports
`<id> was already off.` and sends nothing. A prefix only matches live grants,
so a prefix of a revoked or expired grant, like an id this Mac has no grant
for, is a usage error (`<name> has no permission "<prefix>"`) that points you
at `camy device scope list`.

## Say yes to a grant on this Mac

```bash
camy device
```

A grant can be made from elsewhere, such as Settings on camy.ai, so it does
nothing until a person allows it in a terminal on this Mac. After you update,
grants you already had ask once too. A `y` to the folder question at the end of
`camy auth login` already counts as this yes for that folder.

With grants waiting, `camy device` shows a card for each in turn, headed
`GRANT · waiting for you`. Its first line says what you would allow, such as
`Let Camy read ~/Documents`, or `Let Camy keep reading ~/Documents` for one
you already had. Under it are what the grant does, how far it reaches
(`this folder and beneath it`, or `this file only`), and, for a grant that
lapses if nobody answers, when it does. Network, a higher mode, an end time,
or a single task is listed when the grant has one. A folder that is a link is
named by where it leads, and one that isn't there is marked
`not on this Mac right now`. Then it asks `allow? [y/n]`:

| Answer | What happens |
|---|---|
| `y` | The grant works from then on: `✓ allowed     Camy can read ~/Documents on MacBook Air` |
| `n` | The grant is removed: `○ declined    reading ~/Documents · the grant is gone` |
| Enter, or anything else | It stays as it is: `○ still waiting — it does nothing until you allow it · camy device asks again` |

Only an answer typed at the terminal counts. There is no `--yes`, and
`--force` doesn't answer for you. All three answers exit 0. When grants wait
but camy can't ask, `camy device` exits 2: without a terminal it says
`allowing a grant needs a terminal on this Mac`, and at one, with `--json`,
`--jq`, `--template`, or `--no-input`, it says
`allowing a grant needs your answer here`. If Camy can't be reached, it says
so and takes no answer. With nothing waiting, or on a Mac that isn't linked,
`camy device` prints its help.

A yes covers what the card showed and nothing more. If the grant gets wider, or
the folder changes to lead somewhere else, camy asks again. Removing a grant,
here or in Settings, removes its yes with it. The agent uses a grant only when
both Camy and your yes on this Mac allow it.

While grants wait, other camy commands that succeed at a terminal on this Mac
end with a reminder on stderr. `--quiet` turns it off:

```text
  ○ 2 grants are waiting for your OK on this Mac · camy device
```

Camy never runs `camy device` for you. A command from the agent that tries is
refused with
`camy device is yours to run, in your own terminal — Camy never runs it`. The
`camy local trust` commands that change what runs without asking are refused
the same way; see [Trust](local-bridge.md#trust).

## Status

```bash
camy device status
```

One sentence about the link, then the mode, what this Mac can do (each
capability you allowed, with the folders it covers, such as
`files.read on /Users/you/Projects`), the last time this Mac reached Camy
(`last talked`, shown only when Camy answered this status read), its offline
lease, and whether the resident agent is running, with its process id while it
is. Grants that still need your yes are in a row of their own, `waiting`,
which ends `— camy device to allow it`; while none is allowed, `can do` reads
`nothing until you say yes`. A link can be **active**, still **pending**
setup, **paused** with its scopes frozen but kept, in need of a **recheck**
with scopes suspended until Camy confirms it is still running genuine Camy
software, **suspended**, or **revoked**. A Mac that has not reached Camy for a
few days, or for the shorter limit Camy sets for it, suspends itself and
refuses every capability until it reconnects; one that stays quiet for a long
while is suspended on the server side, and reconnecting resumes it with its
scopes intact. `--json` gives the same as an object, with `agent_running` and,
while the agent runs, `agent_pid`. Its `scopes` include the grants that wait,
each with `"waiting": true`. It also carries `key_expired`,
`key_renewal_blocked`, and, once this Mac knows it, `key_expires_at`, the
expiry of this Mac's own credential.

The resident agent renews that credential on its own as its expiry nears,
while the link is active or paused. A suspended Mac, or one waiting on a
recheck, can't renew, and `status` says by when to resume it:

```text
  MacBook Air can't renew its link while it isn't active — resume it by Oct 20, 3:04pm or it will need linking again.
```

If the credential expires anyway, for example because the agent wasn't
running, nothing is wiped. The agent stops instead of running on it, and
`status` says:

```text
  MacBook Air's link expired — its grants are kept. camy auth login (or camy device enroll) links it again.
```

When only `status` has seen the expiry, as when the agent wasn't running,
use `camy auth login`. `camy device enroll` refuses with
`This Mac is already linked as <name>.` until the agent has run once and
recorded the expiry, or until you run `camy device forget`.

`status` asks Camy with this Mac's own credential, so an expired sign-in in
your terminal doesn't make the Mac look revoked. When Camy can't be reached,
it says so and shows what this Mac last reported: the cached mode and grants,
the offline lease, and the agent row, with no last-contact time. If linking
isn't on for your account, the sentence about the link is
`Linking a computer isn't on for your account yet.` instead.

On a Mac that isn't linked, `status`, `resume`, `forget`, and `logs` stop with
`This Mac isn't linked to a Camy account.` and point you at
`camy device enroll`. The `scope` verbs give the same refusal once this
terminal is signed in (and, for `scope add`, once its flags and PATH are
valid), and `install` gives it once it runs from Camy.app. They exit 7;
versions before 1.0.6 exited 2, so update any script that checks for that
code.

## Run it in the background

```bash
camy device install
camy device logs
camy device uninstall
```

`install` registers the resident agent as a per-user LaunchAgent that runs
`camy device run` at every login, and starts it now. It needs Camy.app and a
linked Mac, and refuses without either. The LaunchAgent names the profile
you ran `install` under, `default` included, so the agent runs that profile
whatever `default_profile` says. An agent that an earlier version installed
for `default` runs whichever profile `default_profile` names; run
`camy device install` again to tie it to `default`. `uninstall` stops the
agent and removes the LaunchAgent, and nothing else. This Mac has one
LaunchAgent, so `camy device install` under another profile replaces the one
installed before, and `uninstall` removes it whatever profile it runs. The
agent acts only while the link is active.

`logs` shows the last 200 lines of the agent's own log. The log lives in
`~/Library/Logs/Camy/` and rotates at 5 MB, keeping three older files, so it
never grows without bound. When the agent exits with an error, the log usually
says why.

Only one agent runs per profile. A second `camy device run`, the command the
LaunchAgent starts (`camy device --help` doesn't list it), stops before it
contacts Camy and exits 0 without printing anything in the terminal, so the
LaunchAgent doesn't restart it. It writes this line to the agent's log, where
`camy device logs` shows it:

```text
  ⋮ MacBook Air is already being watched by another camy device run (pid 4812) — this one stops.
```

The agent refuses to start, without touching the network, when this Mac isn't
linked, its own credential is missing, it was stopped with
[`camy stop`](#stop-it-now), its link is already known to be revoked, or an
earlier run already recorded that its credential expired. Each of these
refusals writes its reason to the agent's log and ends without an error, so
the LaunchAgent doesn't start it again before your next login. When the Mac
isn't linked, the reason is in `~/Library/Logs/Camy/agent.log`, and
`camy device logs` won't show it until the Mac is linked again. The first
start after an expiry no run has recorded reaches Camy once, learns of the
expiry, records it, and stops without wiping anything.

While it runs, the agent checks in with Camy regularly. A change to this Mac's
grants, or a yes you give with `camy device`, reaches it without a restart.
Taking something away, such as a grant removed or expired, or a new Off rule,
applies at once and stops anything still running under the old grants. Adding
something gives running commands time to finish first. Until then a new call
is refused with `try again in a moment`.

With each check-in the agent also reads the folder and command rules set for
this Mac in Settings, and refuses anything set to Off on its own: a file tool
refuses a path in a folder set to Off, searches and listings skip that
folder, and a command set to Off is refused before it runs, however it is
written, including behind a wrapper such as `env`, `nice`, `xargs`, or
`nohup`, or inside an `sh -c` script. So is a command that names a path in a
folder set to Off. A rule value this Mac doesn't recognize counts as Off. If
one read of the rules fails, the agent keeps the rules it last read, and a
start with no network uses them too. If Camy won't let this Mac's own
credential read the rules, the agent says so once in its log and refuses only
the Off rules it last read.

Whatever this Mac's grants cover, the agent's file tools never read, list,
search, or write camy's own settings, or the secret files and credential
stores that [the secret-path denylist](local-bridge.md#the-secret-path-denylist)
names, and a read-only command that runs without asking you is kept away
from secret files and credential stores too.

A rule set to Allow never adds a grant. A Mac whose signing key is kept in a
file skips every `files.write` and `shell.exec` grant, so no write runs under
an Allow rule there. On a Mac with a hardware-backed key, when Camy approves a
write or a command under an Allow rule without asking you, this Mac runs it on
Camy's signed approval, as it would your own yes, and only inside the grants
it already holds. For a folder's Allow rule, this Mac first follows every link
on the way to the target. A write or command that a link leads outside that
folder, or into a folder set to Ask or Off, is refused and nothing runs;
asking again shows you a card.

## What this Mac tells Camy about its folders

When you link this Mac, with `camy device enroll` or `camy auth login`, camy
tells Camy which of seven usual folders your home folder has: Documents,
Desktop, Developer, Projects, Code, Sites, and iCloud Drive.

After that, each check-in of the resident agent, and each yes or no you give
to a grant, says where your home folder is, and which of the folders you
allowed, and of the usual ones a grant names, aren't on this Mac right now.

For all of this camy only checks whether a folder is there. It doesn't open
it or list what is in it.

## Stop it now

```bash
camy stop
```

Stops the resident agent on this Mac immediately. It needs no network, so it
works when nothing else does:

```text
✓ stopped — the agent isn't watching this Mac anymore.
  camy device resume  lets Camy run here again
```

On a linked Mac the stop also holds: the agent refuses to start again, even at
your next login, until you run `camy device resume` or `camy device install`.
Resuming this Mac in Settings doesn't undo the stop. While it holds,
`camy device status` says `<name> is stopped here, with camy stop.` and names
`camy device resume`. When no agent is running, `camy stop` says
`the agent on this Mac isn't running.`

To undo the stop:

```bash
camy device resume
```

```text
✓ MacBook Air isn't stopped anymore. Camy can run here again.
```

It needs no network and no Camy.app, so it works on any linked computer. It
lifts the stop and doesn't start the agent: an installed agent starts at your
next login, and `camy device install` starts it now. It undoes only
`camy stop`. If this Mac is also paused, suspended, or revoked at Camy, that
still holds, and camy says so. On a Mac that isn't stopped it says
`<name> isn't stopped.` and exits 0. `--json` gives
`{"ok": true, "resumed": true}`, with `resumed` `false` when there was no stop
to undo.

## The ledger

```bash
camy ledger
```

This Mac's own record: every call the agent accepted or refused, kept
locally as a chain the command verifies before it shows anything. A chain
that does not verify is shown with a warning and should be treated as
untrusted until the cause is found. `camy ledger` shows control, escape, and
text-direction characters in a recorded row as visible text instead of
letting them act on your terminal.

The resident agent also sends each row to Camy, so Camy keeps a copy of the
record. Before a row leaves this Mac, the agent masks the passwords, tokens,
and keys it finds in what the row records; the ledger on this Mac keeps the
row as it was written. If the ledger on this Mac starts over, the agent sends
the new one from its first row, so Camy's copy has no gap.

## Take it back

Three actions, deliberately separate:

- **Pause or revoke** on camy.ai, under Settings, then Your computers. Pausing
  freezes the scopes; revoking ends the link on the server. The resident
  agent acts on a revoke as soon as it hears of it, and a Mac that was asleep
  or offline hears of it when it next reaches Camy. It clears the grants it
  had cached and this Mac's own credential, notes the revoke in the ledger,
  writes `<name> was revoked — stopping.` to its log, and does not start
  again. `camy auth login` or `camy device enroll` then links the Mac again,
  with no `camy device forget` first.
- **`camy device forget`** erases this Mac's half of the link: the key, the
  stored credential, the record, the ledger, the grants you allowed, and the
  link's cached files, so nothing of it carries over to a link you make later.
  The agent's log in `~/Library/Logs/Camy/` stays; nothing in it affects a new
  link. First it stops this profile's resident agent, if it is running, so the
  agent can't keep working on the old link or bring it back, and it removes
  the agent's LaunchAgent, so macOS doesn't start the agent again at your next
  login. A LaunchAgent that runs another profile is left alone. When this
  terminal is signed in to your account, it also revokes the link on the
  server (`✓ this Mac forgot its link to Camy, and <name> is revoked.`);
  otherwise it says to revoke it there too. Revoking needs `keys:manage` as
  well; if this terminal's key doesn't have it, camy asks for it in your
  browser, and if you turn that down the link isn't revoked. With `--json`, the object
  carries `launch_agent_removed`, `true` when it removed the LaunchAgent. If
  this Mac's own credential can't be removed, for example because the keychain
  is locked or denies access, `forget` stops before it erases the record, the
  ledger or the cached files, and exits 1 saying the key is still stored.
  Unlock or allow access to the keychain and run `camy device forget` again. A
  Mac you forgot with an earlier version keeps its LaunchAgent, which now
  starts once at each login and stops; `camy device uninstall` removes it.
- **`camy device uninstall`** stops the background agent. The link stays.

Camy clears this Mac's grants only when the link is revoked, or when Camy
keeps refusing this Mac's credential. An expired credential, a suspended
account, or a server error leaves them in place.

A `camy` chat session that offers this computer through
[the local bridge](local-bridge.md) is taken back when Camy disconnects it:
the session stops offering this computer at once, does not reconnect, and
ends. The resident agent does the same: it writes
`<name> was disconnected from Camy — stopping.` to its log and stops, and the
link and its grants stay.

## See also

- [Installation](installation.md#camy-for-mac), the Camy.app download
- [Authentication](authentication.md#linking-this-mac-as-you-sign-in), linking this Mac as you sign in
- [The local bridge](local-bridge.md), what the agent may read, write, or run inside a project, and the `--sandbox` flag
- [`camy device`](reference/camy_device.md), [`camy stop`](reference/camy_stop.md), and [`camy ledger`](reference/camy_ledger.md) in the reference
