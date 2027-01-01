# Authentication

`camy` authenticates with an API key. Sign in once with
[`camy auth login`](reference/camy_auth_login.md); after that the key lives
on your machine and every command uses it automatically.

```bash
camy auth login
```

That key reads and chats. A command that sends, changes, or runs something
[asks you in your browser](#when-a-command-needs-another-permission), once for
each permission, and then carries on.

In CI and other headless environments, set
[`CAMY_API_KEY`](#camy_api_key) instead of signing in.

## Browser sign-in

By default, `camy auth login` uses a browser device flow.

1. camy starts a sign-in and prints a short code and a verification link to
   your terminal. Both go to stderr, so `camy auth login >/dev/null` still
   shows them:

   ```text
     camy — sign in from your browser

     confirm this code there   <CODE>
     <verification link> ↗
   ```

   Under the link camy draws its QR code, so you can open it with a phone.
   The code is left out when stderr isn't a terminal, with `--accessible`,
   `CAMY_ACCESSIBLE=1` or `TERM=dumb`, in a locale that isn't UTF-8, and in a
   terminal under 37 columns. [`camy device enroll`](device.md) draws its link's code the same
   way.

2. camy opens the link in your browser, but only when it is on the same
   registrable domain as your `api_url`. If it is not, camy prints
   `sign-in URL … isn't on your api_url's domain — refusing to open it`,
   aborts the sign-in, and points you at `camy auth login --code` (the email
   plus one-time code flow) instead.
3. You confirm the code on the page. camy polls in the background until you
   approve or deny it, showing `waiting for you to click` with
   `ctrl-c cancels · nothing is granted until you click` beneath it. If the
   server reports the code expired, camy stops
   with `that code expired`; camy gives up on its own after 11 minutes with
   `sign-in timed out`. If the server no longer knows the sign-in at all,
   camy stops at once with
   `that sign-in is no longer pending — nothing more will arrive from it`;
   run `camy auth login` again.
4. On approval the server mints an API key with the scopes camy asked for at
   step 1 — the default set, which reads and chats, unless you passed
   [`--scopes`](#scopes) — and hands it back once. camy stores it and
   immediately verifies it by calling the account endpoint. A key that gets
   stored but fails to authenticate is reported as a failure, not a silent
   success.

If you deny the sign-in, `camy auth login` exits with the
[`checkpoint_denied`](exit-codes.md) code. If the code expires or you cancel
with Ctrl-C, nothing is granted. If your account already holds as many API
keys as it can, the approval mints nothing: camy prints camy.ai's reason,
such as `Maximum of 20 API keys reached — nothing was granted`, with the
same exit code as a denial. Revoke keys you no longer use (see
[`camy keys`](#camy-keys)) and sign in again.

On success, camy prints a card to stderr with who you signed in as, the
key's prefix and where it's stored, what it can do, and its expiry (if the
server set one):

```text
  camy — signed in
  ────────────────────────────────────────
  you        <name or email>
  key        <prefix>… (OS keychain)
  scopes     reads and chats · 16 scopes, camy auth status --json lists them
  expires    Oct 4 2026 — camy auth login renews it
  ────────────────────────────────────────
  any other command that writes, sends or runs something asks you once, in your browser
  try: camy status
```

With up to three more permissions, the `scopes` row names them, as in
`reads, chats + mail:write`. A key with more than that gets its scopes
listed in full, without the line about being asked.

stdout stays empty in this flow — the card is chrome, not data. With
`--json`, camy prints one object instead, indented and with its keys sorted
alphabetically (the same rendering every `--json` command uses — see
[Scripting with camy](scripting.md)):

```json
{
  "expires_at": "2026-10-04T00:00:00Z",
  "scopes": [
    "chat:read",
    "chat:write"
  ],
  "status": "signed_in",
  "who": "<name or email>"
}
```

`camy auth login` is interactive by nature and refuses to run under
`--no-input`, in any combination with other flags:

```text
$ camy auth login --no-input
camy: login is interactive
      set CAMY_API_KEY in the environment for headless use
```

If browser sign-in isn't available on the server you're pointed at, camy
falls back to the email-code flow automatically and tells you it's doing so.

See [`camy auth`](reference/camy_auth.md) for the whole sign-in command
group.

## Linking this Mac as you sign in

On an interactive terminal, the browser sign-in also links this Mac to your
account. One approval gives you two credentials: this terminal's key, stored
as above, and this Mac's own credential, stored the same way. Linking also
makes a signing key on this Mac and keeps it in a file (see
[Your Mac as a device](device.md#link-this-mac)). Pass `--no-device` to sign
in without linking:

```bash
camy auth login
camy auth login --no-device
```

The handoff says what the click will also do:

```text
  camy — sign in from your browser

  confirm this code there   <CODE>
  <verification link> ↗

  that click also links MacBook Air — it can't do anything until you say
  ⋮ key kept in a file on this Mac · reads only
```

When you approve, camy prints the signed-in card, then the link, then offers
to let Camy read the folder you ran the command in:

```text
  ✓ linked      MacBook Air · key kept in a file on this Mac · reads only

  ╭──────────────────────────────────────────────────────────────────────────╮
  │ GRANT · read one folder                                      MacBook Air │
  ├──────────────────────────────────────────────────────────────────────────┤
  │ Let Camy read ~/Projects/notes                                           │
  │                                                                          │
  │ reads  files, listings, search · nothing runs, nothing changes           │
  │ scope  this folder and beneath it · nothing else on this Mac             │
  │ later  Settings → Your computers · or camy device scope add              │
  ╰──────────────────────────────────────────────────────────────────────────╯
  y grant · N skip, the default — the Mac stays linked, does nothing
  grant? [y/N]
```

`y` grants reading on that folder. It is also this Mac's yes to it, so you
aren't asked about that folder again:

```text
  ✓ allowed     Camy can read ~/Projects/notes on MacBook Air
```

Adding a grant needs the `keys:manage` permission, which the new key doesn't
hold, so after your `y` camy first
[asks for it in your browser](#when-a-command-needs-another-permission).
Turn that down, or leave it unanswered, and nothing is granted: camy prints
the reason and the command that asks again, such as
`camy device scope add ~/Projects/notes --read asks again`. The
sign-in and the link stand either way. If Camy refuses the grant, camy prints
its reason. When this link replaces an older one, the same ask can come
before the card, for retiring the old link.

`N`, the default, grants nothing, and so does no answer:
the Mac stays linked and can do nothing until you add a grant with
[`camy device scope add`](device.md#grant-and-remove-scopes) or in Settings,
and [say yes to it on this Mac](device.md#say-yes-to-a-grant-on-this-mac).
camy doesn't offer the card when you run it
from your home folder or from `/`.

A folder you pick on the web page does nothing until you say yes to it here.
camy asks about it in this terminal, in place of its own question if that one
is still open. Leave it unanswered and it waits;
[`camy device`](device.md#say-yes-to-a-grant-on-this-mac) asks again.

As it starts the link, camy tells camy.ai which of a few usual folders, such
as Documents and Desktop, your home folder has; see [What this Mac tells Camy
about its folders](device.md#what-this-mac-tells-camy-about-its-folders).

If you deny the sign-in, cancel it, or let the code expire, nothing is linked
either. Ctrl-C while camy waits for your approval also removes the signing
key it had started to make for this Mac.

camy signs in without linking, and says nothing about linking, when:

- you pass `--no-device`, or `CAMY_NO_LOCAL=1` is set
- stdin or stderr isn't a terminal, or you ask for `--json`, `--jq`, or
  `--template`
- this Mac is already linked; the sign-in then renews only this terminal's
  key
- you sign in with `--code` or `--with-key`
- the server doesn't offer linking at sign-in

A Mac counts as already linked while it still holds its local link record
and its own credential, until it learns that the link was revoked or that
its credential expired; the resident agent notes either as soon as it hears
of it. After that, `camy auth login` offers to link it again, and the new
link replaces the old one. Until then, for example right after you revoke
the link on camy.ai while the agent isn't running, run `camy device forget`
first to link it again, whether through `camy auth login` or
`camy device enroll`.

The sign-in completes even when the link doesn't. If the approval comes back
without linking this Mac, camy says so and names the way to link it later,
or prints Camy's own reason when Camy refused the link:

```text
  ⋮ MacBook Air wasn't linked — camy device enroll links it
```

If linking a computer isn't on for your account, it says
`MacBook Air wasn't linked — linking a computer isn't on for your account yet`
instead.

If Camy refuses the combined sign-in before it starts, camy says so once and
runs the plain sign-in:

```text
This Mac won't be linked this time (<reason>) — signing in without it; camy device enroll links it later.
```

## Signing in with a code or a key

### `--code`: email and a one-time code

```bash
camy auth login --code
```

camy prompts for your email, sends a one-time code, then prompts for the
code. If your account has two-factor authentication enabled, camy prompts
for an authenticator code or a backup code next, and checks what you type as
either one. If it matches neither, camy stops with
`that authenticator or backup code didn't match`; run
`camy auth login --code` again.

Before it mints this terminal's key, camy asks for one more, fresh check:

```text
Minting this terminal's key needs a fresh check that it's you.
```

It asks for the proof your account has:

- An account with a password: `password: `, then, with two-factor
  authentication on, `authenticator code (or a backup code): `.
- An account with an authenticator or backup codes but no password:
  `authenticator code (or a backup code): ` alone.
- An account that signs in only with codes by email: camy.ai emails you a
  code for minting keys (`We sent a code to <email>.`), and camy asks for it
  with `code: `.

Right after a sign-in that used an authenticator code, the code prompt asks
for its next one instead:
`your authenticator's NEXT code — not the one you just used: `. A proof
that doesn't confirm it's you gets two more tries. After that camy stops
with `that code didn't confirm it's you` (exit 3), and nothing is changed.

An account that signs in only with a passkey can't give that proof in a
terminal, so camy stops instead of asking for one (exit 3):

```text
camy: Minting this terminal's key needs you to confirm it's you
      — your account signs in with a passkey, which a terminal can't use. camy auth login (the browser sign-in) mints it with one click
```

Like the browser sign-in's key, the key a `--code` sign-in mints is marked
as this terminal's sign-in key, which is the only kind of key
`camy vm logout-everywhere` runs with.

If your account is scheduled for deletion, the sign-in stops right after you
enter the emailed code (and the authenticator code, if your account asks for
one), before camy asks for the fresh check, and no key is minted. camy says
when, in your local time, and how to cancel (exit 3):

```text
camy: Your account is scheduled for deletion on January 2, 2027 at 3:04 PM.
      To cancel, sign in at camy.ai and choose Cancel deletion.
```

When camy.ai gives no date, the first line is
`Your account is scheduled for deletion.` camy has no command that cancels
the deletion; do it on camy.ai.

Accounts whose only second factor is a passkey (WebAuthn) can't complete a
code sign-in from the terminal — camy detects this and points you at creating
a key at `https://camy.ai/p/settings/developer` and signing in with
`--with-key` instead. If code sign-in is disabled on the server you're
pointed at, `--code` fails with `code sign-in is disabled here` and the same
hint.

### `--with-key`: paste an existing key

```bash
camy auth login --with-key
```

camy prompts for a key on the terminal (never on stdin), naming
`https://camy.ai/p/settings/developer` as the place to create one, and checks
that it looks like a camy key (`camy_live_…` or `camy_test_…`) before storing
it.
This is the way to install a key that was created elsewhere — for example
one shown once by `camy keys rotate`.

camy then checks the key with camy.ai before it replaces the key this
profile holds. If the check fails, because the key is mistyped, revoked, or
expired, or camy can't reach camy.ai, camy stores nothing and you stay
signed in with the key you had. For each of these, camy shows its
[diagnosis card](exit-codes.md#diagnosis-cards) for that failure, with the
message starting
`that key fails to authenticate, so it was not stored (this profile keeps its current key):`.
The exit code is the check's own: 3 for a key camy.ai refuses, 1 when camy
can't reach camy.ai. With `--json`, the error object's `hint` names
`https://camy.ai/p/settings/developer` as the place to copy the key again.

There is no `--api-key` flag on any command, by design. Pasting or setting a
key always goes through one of `auth login --with-key` or the
[`CAMY_API_KEY`](#camy_api_key) environment variable.

## Scopes

Scopes control what a key can do. Every sign-in resolves a set of them — the
permissions the stored key carries.

```bash
camy auth login --scopes +datasets:write,-jobs:write
```

`--scopes` applies to the browser flow and `--code` only. With `--with-key`
it is ignored: a pasted key already carries whatever scopes it was created
with, and camy reads them back from your key list.

| `--scopes` | Requests |
|---|---|
| unset | camy's default set, which reads and chats — the scopes marked below |
| `all` | every scope the server registers except `device:link` |
| `+add,-remove` | what this terminal's key has now, adjusted; the default set, adjusted, when it holds no key |
| `chat:read,files:read` | exactly that list, replacing the default set |

Because `+add` starts from the key you have, a permission you added earlier
stays. To go back to a key that only reads and chats, run `camy auth login`
without `--scopes`.

The two list forms can't be mixed: `--scopes +files:read,chat:read` is a
usage error (`don't mix a bare scope list with +/- adjustments`). Any scope
the server doesn't register is rejected as `unknown scope` (exit 2) when you
add it (`+scope`) or name it in a bare list. A `-scope` removal is checked
too: a name camy doesn't recognize, such as a misspelling, is rejected the
same way instead of leaving the whole set in place. Removing a known scope
that isn't in the set does nothing.

When camy can't fetch the server's list of scopes (you're offline, the
server is older, or its answer is malformed), it uses its own compiled-in
list instead, both to check `+scope` and bare lists and to expand `all`.

`device:link` belongs only to this Mac's own credential, never to a
terminal's key.
`--scopes all` leaves it out, so signing in with it still links this Mac, and
naming it (`+device:link`, or in a bare list) is a usage error:

```text
camy: device:link isn't a scope for this terminal's key — it belongs to this Mac's own key
      camy auth login links this Mac as it signs in; camy device enroll links it later
```

| Scope | Covers | Default |
|---|---|---|
| `chat:read` | Reading chats and their history | ✓ |
| `chat:write` | Sending chat messages | ✓ |
| `memory:read` | Reading stored memory | |
| `memory:write` | Writing stored memory | |
| `files:read` | Reading files in your workspace | |
| `files:write` | Writing files in your workspace | |
| `mail:read` | Reading your inbox, threads, and sweep state | ✓ |
| `mail:write` | Sending, replying to, archiving, and sweeping mail | |
| `calendar:read` | Reading calendars and events | |
| `calendar:write` | Creating and changing calendar events | |
| `agents:read` | Reading your agents and their runs | ✓ |
| `agents:write` | Creating, running, and steering agents | |
| `devices:read` | Reading your linked computers, their ledgers, and their rules | ✓ |
| `devices:write` | Managing your linked computers | |
| `computer:read` | Reading your cloud computer and its sessions | ✓ |
| `computer:write` | Starting, stopping, and steering your cloud computer | |
| `phone:read` | Reading your calls and their transcripts | ✓ |
| `phone:write` | Acting on your calls and voice settings | |
| `account:read` | Reading your account, preferences, and usage | ✓ |
| `account:write` | Changing your account and preferences | |
| `apps:read` | Reading your published apps | |
| `apps:write` | Building and publishing apps | |
| `integrations:read` | Reading integration status | ✓ |
| `integrations:write` | Managing integrations | |
| `deploys:read` | Reading your published sites | ✓ |
| `deploys:write` | Publishing sites from Canvas | |
| `jobs:read` | Reading jobs and runs | ✓ |
| `jobs:write` | Creating and managing jobs | |
| `tasks:read` | Reading tasks and schedules | ✓ |
| `tasks:write` | Creating and managing tasks | |
| `webhooks:read` | Reading webhook config and deliveries | ✓ |
| `webhooks:write` | Managing webhooks | |
| `datasets:read` | Reading datasets | |
| `datasets:write` | Writing datasets | |
| `data:read` | Reading inbox and feed data | ✓ |
| `data:actions:draft_email` | Drafting an email as a card action | |
| `data:actions:create_event` | Creating a calendar event as a card action | |
| `data:actions:append_memory` | Appending to memory as a card action | |
| `data:actions:append_dataset` | Appending to a dataset as a card action | |
| `capture:write` | [`camy capture`](reference/camy_capture.md) | |
| `capture:read` | Reading your captures | ✓ |
| `keys:manage` | `camy keys`: listing, rotating, and revoking your keys. Also adding or removing a grant on a linked computer, and revoking its link | |
| `workspace:exec` | Running commands in your cloud workspace: [`camy vm exec`](reference/camy_vm_exec.md) and [`camy vm shell`](reference/camy_vm_shell.md) | |
| `bridge:register` | Letting this terminal offer Camy its local tools; see [The local bridge](local-bridge.md) | ✓ |

camy asks for a default scope only when the server registers it.

The server also registers `proactive:write`, `github:write`,
`history:read`, `secrets:read`, and `secrets:write`, none of which a `camy`
command needs. `--scopes all` includes them, and `+scope` accepts them, from
the server's list or camy's own.

Grant only what you need — `--scopes all` is convenient but broader than
most keys should be.

A chat whose key lacks `chat:read` stops at once with
`this key isn't allowed to do that` and a hint naming
`camy auth login --scopes +chat:read`, instead of trying to reconnect.

Updating camy changes no key: one from an earlier sign-in keeps what it could
do. To swap an older key for one that reads and chats, run `camy auth login`.
[`camy auth status`](#camy-auth-status) and `camy doctor` say when this
terminal's key can do more than that. If a script uses this terminal's stored
key for anything more, give it what it needs with `--scopes`, or a key of its
own in [`CAMY_API_KEY`](#camy_api_key).

A key from an earlier `camy auth login` still offers local tools without
`bridge:register`. When camy.ai won't let a key offer them, the session goes
on without local tools, and camy says so once, in camy.ai's words, or with
`This API key can't register local tools. Run camy auth login to sign in with a key that can.`

## When a command needs another permission

The key from a plain sign-in reads and chats. The first time a command needs
a permission beyond that, camy asks you in your browser, and the command then
carries on by itself. Each permission is asked for once:

```text
  camy — sending mail needs your OK, once

  confirm this code there   <CODE>
  <verification link> ↗

  this terminal can read and chat so far. Allow it to send mail in your browser and this
  command carries on by itself

  ⠹ waiting for you to click · 12s
  ctrl-c cancels · nothing is sent until you click
```

camy opens the link for you, under the same rule as at sign-in: only when it
is on your `api_url`'s domain. Once you allow it, camy prints a receipt and
runs what you asked for:

```text
  ✓ allowed     sending mail · until Oct 4, when this key expires
```

camy gets a new key that holds what the old one did plus that permission, and
stores it in the old one's place. Later commands that need the same
permission don't ask, until the key expires or you sign in again without
[`--scopes`](#scopes). Each ask is for one permission. All of this prints to
stderr, so stdout holds only the command's own output.

camy can ask for the permissions its everyday commands need, such as
`mail:write` or `workspace:exec`. For the rest, the refusal names the sign-in
that adds it.

### If you don't allow it

In each of these the command does nothing. The last words follow the command:
`nothing was sent` for mail, `nothing was granted` for most others.

| What happened | camy prints | Exit code |
|---|---|---|
| You turned it down | `you turned it down — nothing was sent` | 8 |
| Nobody answered | `nobody answered in 10 minutes — nothing was sent` | 1 |
| You pressed Ctrl-C | nothing more; the command ends | 130 |
| camy.ai couldn't start the ask | `couldn't ask for permission — camy.ai answered <status>` | 1, or 5 for a rate limit |
| Your answer didn't reach camy | `your answer was lost on the way here, so nothing was sent` | 1 |
| The new key couldn't be stored | `couldn't save the new key: <reason>` | 1 |

Run the command again to be asked again. After the last two, this terminal's
key may stop working soon; `camy auth login` signs you in again.
[`camy vm exec`](workspace.md#camy-vm-exec) exits 255 for every one of these
except Ctrl-C.

### When camy doesn't ask

camy refuses the command instead, with exit 3 (255 for `camy vm exec`), when:

- stdin or stderr isn't a terminal, or you pass `--no-input`, `--json`,
  `--jq`, or `--template`
- the key comes from [`CAMY_API_KEY`](#camy_api_key)
- the full-screen app or the line-by-line chat is open in this terminal
- camy.ai won't add to the key, such as one you pasted with `--with-key`
- the command needs two permissions at once, or one camy doesn't ask for in the
  browser, such as `datasets:write`

The refusal names the permission and the sign-in that adds it:

```text
camy: this key can read and chat — sending mail needs mail:write
      camy auth login --scopes +mail:write adds it
```

It starts with `this key can only read` for a key that can't chat, and with
`this key can't do that yet` for a key that already does more, or when camy
doesn't know what the key holds, as with `CAMY_API_KEY`. For a permission camy
doesn't ask for in the browser, it reads `this key isn't allowed to do that`,
and the hint ends with the sign-in that adds it, such as
`camy auth login --scopes +datasets:write`.

To run such commands from a script with this terminal's key, add the
permission first: run the command once in a terminal and allow it, or sign in
with `--scopes`.

## Signing in again

Signing in again replaces the key this terminal holds rather than piling up
a new one every time. Without `--scopes`, the new key reads and chats,
whatever the old one could do, so permissions you added are asked for again.

With the default browser flow, every sign-in mints a new key. Once the new
key is stored and verified, camy revokes the key this profile held before,
but only when an earlier `camy auth login` on this profile stored it:

```text
retired the key this terminal held before (<prefix>…<last4>)
```

It never retires a key you pasted with `--with-key`, a key from
[`CAMY_API_KEY`](#camy_api_key), or a key another machine's sign-in minted.
A key stored by an older camy isn't marked as this profile's sign-in key, so
the first sign-in after you update retires nothing. If the revoke fails, the
sign-in still succeeds, and camy names the `camy keys revoke` command, or the
page on camy.ai, that finishes the job. With `--json`, the signed-in object
carries `previous_key_revoked` only when camy tried to retire an earlier
sign-in key: `true` when it revoked it, `false` when the revoke failed.
Otherwise the field is absent.

With `camy auth login --code`, camy looks for this machine's key, the one
named exactly `camy-cli @ <hostname>` that an earlier sign-in on this
profile stored. A key of that name that camy didn't store here, such as
another computer's with the same hostname, is never rotated or revoked:
camy mints a dated key beside it, named as below. When this machine's key
exists, what happens to it depends on whether you passed `--scopes`:

- **No `--scopes`**, and the key holds exactly the scopes the sign-in asks
  for: camy **rotates** the existing key in place, which keeps its scopes.
- **Explicit `--scopes`** (even one that matches what's already granted), or
  a key that holds more or less than the default set: camy mints a fresh key
  with exactly the scopes it asked for, named
  `camy-cli @ <hostname> (code sign-in <date and time>)`, and revokes the
  old key only after the new one exists.

A key that's expired, or one the server won't rotate, gets the same fresh
mint, regardless of `--scopes`. Either way, the key this machine holds is
never revoked before its replacement exists. If revoking the old key fails,
camy says it is still active and names the `camy keys revoke` command.

When there is no key with that exact name (a revoked one doesn't count),
`--code` mints a new key and retires the key this profile held before once
the new one exists, as described above. That is what happens on the sign-in
after a dated mint: the key this machine holds carries the dated name and
the undated key was revoked, so the next `--code` sign-in mints again rather
than rotating.

## Where keys are stored

A key is stored in your OS keychain, under the service name `camy` and an
account name scoped to your profile — each [profile](#profiles) gets its own
entry.

If the keychain can't be reached, camy falls back to a plain file in your
per-profile state directory, created with permissions `0600` (readable only
by you) and rewritten to `0600` on every write. camy tells you when it falls
back to the file, both at sign-in time and from `camy doctor`:

```text
  ! keychain   can't be used, so your key is kept in a private file instead
```

A keychain that can't be used is a caution in `camy doctor` and doesn't fail
the command, because the file fallback works. A keychain that doesn't answer
does fail it, with `your keychain isn't answering`: your key may be in there,
so camy can't check the rest. Look for a window asking for your password, then
run `camy doctor` again. With `CAMY_API_KEY` set, that is a caution too. The
`auth` row (no key found, or the stored key rejected) and the `api` row (the
API can't be reached, or answers with an error other than a rate limit) also
fail the command. The `path` row is only ever a caution, and `terminal` is a
note. See [`camy doctor`](reference/camy_doctor.md) and
[Troubleshooting](troubleshooting.md).

### The Camy a key belongs to

A key camy stores when you sign in is tied to the `api_url` you signed in
at, and camy sends it nowhere else. Pointed at another address, camy sends
nothing and stops with `your stored key was issued for <address>` (exit 2).
To use a different Camy, sign in there with `camy auth login --api-url <url>`.

A key from [`CAMY_API_KEY`](#camy_api_key), or one stored by an earlier
version of camy, isn't tied to an address. **If `config.toml` or a profile
points `api_url` somewhere other than `https://api.camy.ai` or an address on
this machine, sign in again at that address after you update:**

```bash
camy auth login --api-url https://camy.example.com
```

Until you do, camy doesn't send the older key there and stops with
`this key was never tied to a Camy, so it is only sent to https://api.camy.ai — and the api_url in your config points at <url>`
(exit 2). With `CAMY_API_KEY`, pass `--api-url` or set `CAMY_API_URL` on
each command instead. An `--api-url` inside an
[alias](configuration.md#aliases) counts as your config, not as one you
passed: type `--api-url` yourself on that command. See
[Configuration](configuration.md) for `api_url`.

## `camy auth status`

```bash
camy auth status
```

Shows who you're signed in as, the first 12 characters of the key, where it
is kept, your `api_url`, your active profile, and what the key can do:

```text
  ✓ <name or email> · key <prefix>… · source: OS keychain · https://api.camy.ai · profile default
  · reads and chats · expires Oct 4
```

`camy auth status` verifies the key against the account endpoint, so it
needs the network; when a key expiry is on record the line ends with it.

What the key can do reads `reads and chats`, `read only`, or, with up to three
more permissions, names them: `reads, chats + mail:write`. Any other key gets
a count, such as `28 scopes`. When camy doesn't know, that part is left out.

When the stored key can do more than read and chat, and didn't come from a
sign-in that asks for the rest, it gets a count, and a second line on stderr:

```text
this key can write, send and run without asking; camy auth login swaps it for one that only reads and chats
```

`source` says where the key is kept: `OS keychain`, `a private file` for the
[fallback file](#where-keys-are-stored), or `CAMY_API_KEY` when
[that variable](#camy_api_key) supplied it. `--json` gives the full
shape, indented and with its keys sorted alphabetically:

```json
{
  "api_url": "https://api.camy.ai",
  "key_expires": "",
  "key_prefix": "<prefix>…",
  "key_source": "keychain",
  "profile": "default",
  "scopes": [
    "chat:read",
    "chat:write"
  ],
  "user": {
    "email": "<email>",
    "full_name": "<name>",
    "id": "<id>",
    "role": "<role>",
    "username": "<username>"
  }
}
```

The JSON `key_source` uses its own words for the same three places:
`keychain`, `file`, or `env`.

`scopes` lists the key's scopes, or is `null` when camy can't tell. When
the key lacks `workspace:exec` and the server registers it, the object also
carries `"missing_scopes": ["workspace:exec"]`. That is normal for a key that
reads and chats, not a fault: `camy vm exec` and `camy vm shell` ask for the
permission when you first use them. `user` holds only `id`,
`email`, `username`, `full_name`, and `role`, each when your account has
one.

Not signed in is reported as an auth error in both modes, but the shape
differs: in human mode it's the two-line message below on stderr; under
`--json` it's the standard error object on stderr (see
[Scripting with camy](scripting.md)). Either way no status object is
printed and stdout stays empty:

```text
$ camy auth status
camy: not signed in
      run camy auth login
```

A key that is stored but no longer works gets its own message instead:
`your key expired` (or `your session expired <date>` when camy knows the
date) for an expired key, and `this key was revoked — it no longer works`
for a revoked one. Both are auth errors (exit 3), and `camy auth login`
signs this terminal in again.

See [`camy auth status`](reference/camy_auth_status.md).

## `camy auth logout` and `--revoke`

```bash
camy auth logout
```

Removes the key from this machine — the keychain entry or fallback file —
and clears its cached scopes and expiry. This needs no confirmation and
succeeds even if the key was already invalid. With no key stored, it says
`signed out — there was no key on this machine`. It doesn't
touch this Mac's link, its signing key, or its own credential; see
[Take it back](device.md#take-it-back) for those.

A key in [`CAMY_API_KEY`](#camy_api_key) isn't camy's to remove. While the
variable is set, `camy auth logout` adds on stderr:

```text
CAMY_API_KEY is still set, so camy still signs in with that key. Unset it to stop
```

If the keychain refuses to delete the key, for example because it is
locked, camy doesn't claim you're signed out. It exits 1 and says the key is
still there:

```text
camy: couldn't remove the key from this machine — it is still stored: <reason>
      unlock or allow access to the keychain and run camy auth logout again, or delete the "camy" item from it by hand
```

The fallback file, if any, and the cached scopes and expiry are removed
either way. With `--json`, stdout carries an object with `"ok": false` and
`"signed_out": false` before the error. Under `--revoke`, camy revokes the
key on camy.ai before it tries to remove it here. If the keychain then
refuses, the copy still stored here no longer works, and the `--json` object
is still `{"ok": false, "signed_out": false}`, with no `revoked` field.

```bash
camy auth logout --revoke
```

Also revokes the key on the server, so it stops working everywhere, not just
here. The key revokes itself, so this works with a key that only reads and
chats and never opens your browser. Only then does camy remove it here:

```text
✓ signed out — key revoked and removed from this machine
```

A key the server already refuses as expired or revoked has nothing left to
revoke: camy removes it here and says the key no longer worked anyway. If
the revoke fails, for example because camy can't reach the API, camy keeps
the key stored here so you can try again, and exits non-zero with the reason,
starting `didn't revoke this terminal's key`. Check with `camy keys list`, or
revoke by id with `camy keys revoke`. With `--json`, the object says whether it `revoked`, and adds `already_invalid` for a key
that was already dead. With no key stored, `--revoke` has nothing to do: it
asks for no confirmation and signs out like a plain logout.

Because this can't be undone, it asks you to type `revoke` to confirm (or
pass `--confirm revoke` in a script) — `--force` and `--no-input` alone are
not enough for this one:

```bash
camy auth logout --revoke --confirm revoke
```

If the key currently in play for your profile came from
[`CAMY_API_KEY`](#camy_api_key) rather than a stored profile key, `--revoke`
refuses outright, before it even asks for confirmation:

```text
camy: CAMY_API_KEY is overriding profile "default" — refusing to revoke it as that profile's key
      unset CAMY_API_KEY to revoke the profile's own stored key, or use camy keys revoke
```

Unset `CAMY_API_KEY` to revoke the profile's own key, or use
[`camy keys revoke`](reference/camy_keys_revoke.md) to revoke a specific key
by id regardless of which one is stored locally.

See [`camy auth logout`](reference/camy_auth_logout.md).

## `CAMY_API_KEY`

```bash
export CAMY_API_KEY=camy_live_...
camy auth status
```

Setting `CAMY_API_KEY` overrides whatever key your active profile would
otherwise use, for the lifetime of the process. It is never written to disk
by camy. This is the supported way to authenticate non-interactively — in
CI, cron, or any script — since `auth login` itself cannot run headless.
A `CAMY_API_KEY` that holds only spaces, tabs, or a newline counts as
unset, so camy uses the profile's stored key. A key from `CAMY_API_KEY`
isn't tied to an address; see [The Camy a key belongs to](#the-camy-a-key-belongs-to).

When camy.ai refuses the key in `CAMY_API_KEY`, because it is unknown,
expired, or revoked, camy says so, rather than `not signed in`, and exits 3.
Signing in can't help while the variable is set:

```text
camy: CAMY_API_KEY was refused by camy.ai: unset it, or use a current key
```

If you've also explicitly chosen a profile (with `--profile`, `CAMY_PROFILE`,
or `default_profile`) while `CAMY_API_KEY` is set, camy prints a one-time
caution so it's clear which credential actually won:

```text
camy: CAMY_API_KEY overrides profile "work"
```

The caution is stderr chrome: it is suppressed under `--json`, `--jq`, and
`--template`, and by `-q`/`--quiet`. Use `camy auth status`'s `key_source`
field to detect the env key from a script.

## `camy keys`

```bash
camy keys list
```

[`camy keys list`](reference/camy_keys_list.md) lists the API keys on your
account — short id, prefix, name, and when each was created, when it
expires, and when it was last used. Keys that have expired are left out and
counted in the heading, as in `3 keys · 9 expired not shown`;
`camy keys --all` lists them too, with `expired` in the `expires` column.
The key this terminal holds is marked `· this terminal`, and it is also the
key the listing is made with, so when it has expired, `camy keys list` shows
no list. It fails with `your key expired` or `your session expired <date>` (exit 3),
and `camy auth login` fixes it.
`camy keys` with no subcommand runs the same listing. `--json` always prints
every key, expired ones included. Each row's field names are snake_case, such as `created_at` and `last_used_at`,
except with `--raw`, which passes the server's own names through; earlier
versions passed camelCase names such as `createdAt` through, so
update any script that reads them.

Listing your keys takes the `keys:manage` permission, like rotating and
revoking them, so with a key that reads and chats, the first `camy keys`
[asks in your browser](#when-a-command-needs-another-permission). In a script,
or with `--json`, it is refused with exit 3 instead.

```bash
camy keys rotate <id>
camy keys revoke <id> [<id>...]
```

`rotate` replaces a key with a new one carrying the same scopes and prints
the new full key once, to stdout. `revoke` kills one or more keys server-side
immediately, with a single confirmation for the whole set; it carries on past
an id that fails and exits non-zero if any did. Both take a short id prefix
(at least 4 characters) or a full id, and both ask for confirmation unless
you pass `--force`. Answering no changes nothing and exits 8. With `--json`,
revoking one key prints one object and revoking several prints an array with
one result per id.

`revoke` doesn't touch the key stored locally on this machine. When you
rotate the key this terminal holds, the confirmation says so, and camy
stores the replacement in its place, so this terminal keeps working:

```text
this terminal now uses it — kept in the OS keychain
```

If the old key was this terminal's sign-in key, so is the replacement. With
`--json`, the rotate object gains `stored_locally`. A key that came from
`CAMY_API_KEY` is the exception: camy can't change your environment, so it
says
`CAMY_API_KEY still holds the old key — it stops working in 24h; put the new one there`.

If no answer comes back from a rotation, camy can't tell whether it happened.
It says `no answer came back, so the key may be changed already`, with what
to do next; the old key may stop working in 24 hours.

To use a rotated key on another machine, paste it there with:

```bash
camy auth login --with-key
```

See [`camy keys`](reference/camy_keys.md) and
[`camy keys rotate`](reference/camy_keys_rotate.md).

## Profiles

A profile is a named identity: its own stored key, its own state directory,
and optionally its own `api_url`/`editor`/`pager` overrides in
`config.toml`. This lets you keep separate accounts — say, personal and
work — side by side, independent of each other.

```bash
camy profile list
camy profile use work
```

[`camy profile list`](reference/camy_profile_list.md), or bare
`camy profile`, lists `default`, every profile that has a `[profile.NAME]`
table in `config.toml`, and every profile you have signed in to with
`camy auth login --profile NAME`, marking the persisted default. See
[List profiles](configuration.md#list-profiles).

A profile name is a plain name: letters, digits, `.`, `_`, or `-`, starting
with a letter or digit, up to 64 characters. It can't end in `.device`, which
is reserved. camy refuses any other name from `--profile`, `CAMY_PROFILE`, or
`camy profile use`, and ignores one in `default_profile` with a warning, using
`default` instead. If you use a profile whose name breaks the rule, switch to
a plain name and sign in under it. camy also refuses a name that differs from
one of your profiles only in capitals, and tells you which name to use.

[`camy profile use NAME`](reference/camy_profile_use.md) only persists the
default choice: it writes `default_profile`. It takes a profile this computer
already has, one that `camy profile list` shows. Any other name is refused
with `no profile named "NAME": camy profile list shows yours` (exit 2), and
nothing is saved. To add a profile, sign in to it with
`camy auth login --profile NAME`, or give it a `[profile.NAME]` table with
[`camy config edit`](reference/camy_config_edit.md).

`camy profile use` doesn't check that `NAME` has a signed-in key; if it
doesn't, commands run under it report "not signed in" until you run
`camy auth login` there too. A profile this computer doesn't have at all,
named with `--profile`, `CAMY_PROFILE`, or `default_profile`, stops a
command that needs a key with the same `no profile named "NAME"` message
(exit 3).

Select a profile for a single command with `--profile` or `CAMY_PROFILE`:

```bash
camy --profile work auth login
CAMY_PROFILE=work camy auth status
```

See [`camy profile`](reference/camy_profile.md) and
[Configuration](configuration.md) for `config.toml` and the full precedence
ladder.

## Flags and environment variables

| Flag | Command | Meaning |
|---|---|---|
| `--code` | [`camy auth login`](reference/camy_auth_login.md) | email plus a one-time code instead of the browser |
| `--with-key` | [`camy auth login`](reference/camy_auth_login.md) | paste an existing key |
| `--no-device` | [`camy auth login`](reference/camy_auth_login.md) | sign in without linking this Mac |
| `--scopes` | [`camy auth login`](reference/camy_auth_login.md) | scope grammar: `+add,-remove` from what this terminal's key has (the default set when it has none), a bare list, or `all`; browser flow and `--code` only, ignored with `--with-key` |
| `--all` | [`camy keys`](reference/camy_keys.md) | list expired keys too |
| `--revoke` | [`camy auth logout`](reference/camy_auth_logout.md) | also revoke the key server-side |
| `--confirm revoke` | [`camy auth logout`](reference/camy_auth_logout.md) | confirmation word for `--revoke` in scripts |
| `--profile` | any command | run under a named profile instead of the persisted default (env `CAMY_PROFILE`) |
| `--api-url` | any command | the API origin for this command (env `CAMY_API_URL`); with `camy auth login`, the Camy the new key is tied to |

| Variable | Meaning |
|---|---|
| `CAMY_API_KEY` | the key to use; wins over the keychain, never persisted by camy |
| `CAMY_PROFILE` | profile name |
| `CAMY_API_URL` | API origin, default `https://api.camy.ai` |

## See also

- [Configuration](configuration.md) — `config.toml`, the precedence ladder,
  and every environment variable
- [Scripting with camy](scripting.md) — the stdout/stderr contract and
  `--json` output
- [Exit codes](exit-codes.md) — what `auth`, `usage`, and `checkpoint_denied`
  mean here
- [Troubleshooting](troubleshooting.md) — `camy doctor` and common sign-in
  problems
