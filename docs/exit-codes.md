# Exit codes

Every `camy` command ends with one of eleven exit codes. [`camy vm exec`](reference/camy_vm_exec.md)
is the one exception: it also mirrors your remote command's own 0-254 code.
A signal that stops a download mid-way exits 128 plus the signal number, the
shell's own convention (see [131](#131--quit)).

Scripts and CI should branch on the code, not on the wording of an error
message. Message text is free to change between releases; the codes are
[frozen for 1.x](#stability).

The binary never prints its own exit code — read it from your shell
(`echo $?`) or your process runner. What it does print is either a two-line
human message on stderr or, under [`--json`](scripting.md), a single JSON
object on stderr.

## The table

```bash
camy help exit-codes   # the same table, from the binary
```

| Code | Meaning | JSON `code` |
| --- | --- | --- |
| 0 | success | — |
| 1 | runtime or API error | `runtime` |
| 2 | usage error | `usage` |
| 3 | auth — bad key or missing scope | `auth` |
| 4 | checkpoint pending — approve out of band, then re-attach; also an email held for your tap | `checkpoint_pending` |
| 5 | rate limited | `rate_limited` |
| 6 | plan — payment required or a paid-tier feature | `plan` |
| 7 | unavailable — workspace asleep with `--no-wake`, a listing that won't wake it, the workspace terminal unreachable, a workspace that `camy vm stop` couldn't stop, a feature not yet on for your account, or a Mac that isn't linked | `unavailable` |
| 8 | checkpoint denied — a human said no, to an approval or to a `[y/N]` question | `checkpoint_denied` |
| 131 | quit — you pressed Ctrl-\\ (SIGQUIT, 128+3) | — |
| 255 | `camy vm exec` only: camy's own failure | `runtime` |

## What each code means

### 0 — success

The command did what it was asked. Stderr carries only the command's own
progress and chrome lines — a workspace waking up, `camy vm exec`'s
mirrored-exit note, one line per request under `-v` — plus, at most once a
day, an update note and, until you have read it, the Terms of Service and
Privacy Policy reminder ([`camy legal notice`](reference/camy_legal_notice.md)).
An extra line names a non-default API origin when `--api-url`,
`CAMY_API_URL`, or config sets one, and a startup note says when an
`editor`, `pager` or `default_profile` value in your config was ignored.

### 1 — runtime or API error

Something went wrong that isn't a usage mistake, an auth problem, or one of
the other named conditions below: a failed HTTP call, a server-side error, a
[`camy chat`](reference/camy_chat.md) turn hitting `error` mid-turn, or
[`camy update`](reference/camy_update.md) refusing to overwrite a binary it
doesn't own. Also exit 1: a [`camy api`](reference/camy_api.md) answer over
50 MB, or one cut off mid-way (reported as a connection error that may have
gone through); `Camy is not available in your country or region.` and
`Publishing is not available in your country or region.`; a `HOME` that is
not an absolute path; a `--profile` or `CAMY_PROFILE` name that is not a
plain name (letters, digits, `.`, `_`, `-`); and a
[`camy inbox reply`](reference/camy_inbox_reply.md) whose drafted reply
comes back empty (`the draft came back empty`). A command camy.ai refuses
because AI processing is off for your account says
`Turn on AI processing to use this.` and exits 1.

From 1.0.7, a command that ran but didn't do its work exits 1 where it
exited 0 before:

- [`camy canvas domain verify`](reference/camy_canvas_domain_verify.md)
  until the record is seen, `--json` included.
- [`camy integrations connect`](reference/camy_integrations_connect.md)
  when the wait runs out with the account not connected; stopping the
  wait with Ctrl-C still exits 0.
- [`camy canvas preview`](reference/camy_canvas_preview.md) when no browser
  can open (`can't open a browser from here`).
- [`camy canvas pull`](reference/camy_canvas_pull.md) when every file name
  in the canvas was refused
  (`no file written — every name in this canvas was refused`); nothing is
  written.
- [`camy feed act`](reference/camy_feed_act.md) on a card already decided
  somewhere else
  (`that card was already decided somewhere else — your <action> changed nothing`).

These exit 1 as well:

- Any command whose output can't be written, such as to a full disk
  (`couldn't write the output: the disk is full`, with the hint
  `the command ran, but what it printed is cut short`). A command that
  failed for its own reason keeps its own code, and a reader that closes
  early, such as `| head`, is not an error.
- A `camy chat` or [`camy chat attach`](reference/camy_chat_attach.md)
  answer that camy.ai didn't finish and that didn't continue in time
  (`camy.ai restarted before this answer was finished`, or
  `camy.ai can't run this right now`), and a message whose answer never
  came or whose delivery isn't known. The `--json` codes for each are under
  [Error codes in the stream](scripting.md#error-codes-in-the-stream).
- `camy chat attach` on a chat camy.ai doesn't have (`not found: …`).
- [`camy connectors review`](reference/camy_connectors_review.md) when the
  approval didn't take: camy.ai couldn't read the app's tools
  (`couldn't finish reading <name>'s tools — camy.ai may not have reached it`),
  or only then read what changed (`nothing is approved yet: …`).
- [`camy canvas export`](reference/camy_canvas_export.md) when what came
  back isn't an export, and
  [`camy canvas sites rm`](reference/camy_canvas_sites_rm.md) when your
  sites couldn't be read to check the name.
- A permission camy asked for in the browser that nobody answered
  (`nobody answered in 10 minutes — nothing was sent`, or the same with
  `granted`). Inside `camy vm exec` it is 255.
- A reply that came from a network's own sign-in page instead of camy.ai
  (`that reply didn't come from Camy`).
- A setting that couldn't be written to your config file, such as on a full
  disk. A key, value or name camy can't take exits 2 instead.

Some runtime errors carry a [diagnosis card](#diagnosis-cards) instead of the
plain two-line message — `camy update` explaining exactly why it wouldn't
touch the installed binary, with the paths involved and a runnable fix. See
[Installation](installation.md) and
[`camy doctor`](reference/camy_doctor.md).

### 2 — usage error

```bash
camy approvals approve
```

```text
camy: camy approvals approve needs an ID
      camy approvals approve ID...
```

What exits 2:

- A missing argument, an unknown command, an unknown flag, or a word given to
  a command that takes none: `camy chat attach ch_1234` says
  `camy chat attach doesn't take "ch_1234"`.
- A `--jq` or `--template` that can't be read (`bad --jq: …`), refused before
  the command does anything.
- A value the CLI rejects before any request goes out — an unparseable
  `--until`, an `--at` that isn't in the future. From 1.0.7 that includes
  a word outside the flag's own list for `--color`, `camy jobs` and
  `camy jobs search` `--status`, and `camy inbox send` `--provider`
  (`unknown value "<word>" for --<flag>: use …`); a `-L` below 1 on
  `camy inbox`, `camy chats` and `camy chats list` (`-L must be 1 or more`);
  an inbox `--cursor` that isn't shaped like one camy.ai hands out
  (`that cursor is not one camy.ai gave out`); and a
  [`camy api`](reference/camy_api.md) method other than GET, POST, PUT,
  PATCH or DELETE, or a body it can't send (`--field` and `--input`
  together, an `--input` that isn't JSON or is over 10 MiB), or a full
  address that isn't on the server camy uses.
- A short ID that turns out to match more than one row once the list comes
  back, or a short chat or schedule id that matches none (`no chat
  matches …`, `no schedule matches …`).
- A name that isn't yours: `camy canvas sites rm` with no such
  site (`you have no site named "<name>"`), and
  [`camy profile use`](reference/camy_profile_use.md) with a profile this
  computer doesn't have.
- Pausing, resuming or deleting a job's own timer with `camy schedule`
  (`… is the next run of job …, and only the job can change it`), and
  deleting a whole routine there. See
  [Jobs, schedules, tasks, and data](automation.md#pausing-resuming-and-deleting).
- A malformed `--api-url` or `CAMY_API_URL`, or an address the stored key
  was not issued for (`your stored key was issued for <origin>`, or `this
  key was never tied to a Camy, so it is only sent to https://api.camy.ai`).
  Both exited 1 before 1.0.6.
- `camy help <topic>` on a topic that doesn't exist (`Unknown help topic`;
  it printed the root help and exited 0 before 1.0.6), a
  [`camy vm exec`](reference/camy_vm_exec.md) command over 4,096 characters,
  and a [`camy schedule create`](reference/camy_schedule_create.md) time it
  can't read whole, such as `9:00pm`, or, from 1.0.7, a list or range of
  days such as `mon-fri 09:00`.
- An account that still owes its month and year of birth: camy.ai refuses
  every command until it is answered in the Camy app or at camy.ai.
- A [`camy chat`](reference/camy_chat.md) `--attach` that is a folder or a
  file over 50 MB, checked before any chat is created, and a
  [`camy inbox reply`](reference/camy_inbox_reply.md) `--send` whose reply
  is empty (an editor you emptied, or a blank `--body`); nothing is queued.
  Also a binary file piped into `camy chat` (`what you piped in isn't text`)
  and a [`camy tasks add`](reference/camy_tasks_add.md) with an empty title.
- `-o -` on `camy download` or `camy canvas export` at a terminal or beside
  `--json`, `--jq` or `--template`; `camy inbox --more` with no next page to
  show; `camy jobs --offset` below 0; and `camy connectors add` with the name
  of an app that is built in.
- A destructive-operation confirmation prompt running headless
  (`--no-input` or no controlling TTY) without `--force`. From 1.0.7 that
  includes `camy inbox reply <id> --send` with neither `--body` nor
  `--edit` (`send this reply needs confirmation`). Answering no to the
  question is [exit 8](#8--checkpoint-denied), not 2.
- Bare [`camy device`](reference/camy_device.md) when grants wait for your yes
  and it can't ask: there is no terminal, or the run has `--json`, `--jq`,
  `--template` or `--no-input`. With nothing waiting it prints its help and
  exits 0.

Irreversible operations are stricter: `--force` does not satisfy them.
Interactively they ask you to type a fixed confirmation word back —
`uninstall` for [`camy uninstall`](reference/camy_uninstall.md), `revoke` for
[`camy auth logout`](reference/camy_auth_logout.md) `--revoke`. Headless,
they exit 2 until you pass that word as `--confirm <word>`. A wrong word
exits 2 as well (`names didn't match — nothing done`).

### 3 — auth

The stored API key is missing, invalid, or lacks the scope the command
needs. See [Authentication](authentication.md). At a terminal, a command that
needs a permission your key lacks may ask for it once in your browser and
carry on. Where camy can't ask, as in a script, under `--json` or
`--no-input`, or with a key from `CAMY_API_KEY`, it exits 3 and names the
permission ([`camy vm exec`](#255--camy-vm-execs-own-failure) exits 255):

```text
camy: this key can read and chat — sending mail needs mail:write
      camy auth login --scopes +mail:write adds it
```

From 1.0.7 also exit 3: a chat message refused because your key lacks a
scope, which names the scope (it exited 1 before); a key from `CAMY_API_KEY`
that camy.ai refuses
(`CAMY_API_KEY was refused by camy.ai: unset it, or use a current key`); and
a profile named by `--profile`, `CAMY_PROFILE` or `default_profile` that
this computer doesn't have
(`no profile named "<name>": camy profile list shows yours`).

Also exit 3, from 1.0.6: an action camy.ai takes only from your signed-in
Camy app or browser, never with an API key —
`… from your signed-in Camy app or browser, not with an API key`, with the
hint
`do it in the Camy app or at camy.ai — the terminal always signs in with an API key`.
That covers [`camy vm resize`](reference/camy_vm_resize.md) and
[`camy vm provision`](reference/camy_vm_provision.md), and
`camy sweep set auto`; these exited 1 (or 6) before. It also covers
`camy inbox reply --send --at`, refused before anything is drafted. An
account scheduled for deletion (the message names the date and how to
cancel), an account closed for age, and an account whose email address isn't
confirmed yet also exit 3.

### 4 — checkpoint pending

A chat turn hit a checkpoint — a pause for a human decision — and the
process couldn't ask: it was running with `--no-input`, under `--json`, or
with no `/dev/tty` to prompt on. A 120-second prompt timeout is treated the
same way: never approved, never denied, left pending.

The message carries the checkpoint's ID, so you can act on it separately:

```text
checkpoint <id> requires approval:
  camy approvals approve <id>
```

A checkpoint that is a question rather than an approval reads
`checkpoint <id> is a question — it's answered, never approved:` with
`camy approvals answer <id> "…"` as the hint; the `--json` error carries the
same message and hint.

Exit 4 has a second cause from 1.0.6: answering a request that was edited
somewhere else since you were shown it. [`camy approvals approve`](reference/camy_approvals_approve.md),
`deny`, the card inside a chat, the `/approvals` browser and
[`camy feed act`](reference/camy_feed_act.md) all run nothing in that case,
print camy.ai's own sentence with the hint `camy approvals show <id>`, and
send no `checkpoint_id`. Look at the request again, then answer it again.
`camy feed act <id> approve` also exits 4 when camy.ai holds the approval for
another check instead of carrying it out.

A third cause is an email held for your tap.
[`camy inbox send`](reference/camy_inbox_send.md) and
`camy inbox reply --send` put the email on a card, and it goes out when you
press Send in the Camy app or at camy.ai. camy prints camy.ai's own sentence
with the hint
`press Send in the Camy app or at camy.ai. camy feed show fd_… shows what will go out`,
and sends no `checkpoint_id`. There is nothing to run again: the email waits
on the card. See [Sending new mail](inbox.md#sending-new-mail).

Resolve a pending checkpoint from another session with
[`camy approvals`](reference/camy_approvals.md) — `approve`, `deny`, or
`answer`, described in full in [Approvals](approvals.md).

`approve` and `answer` take `--wait` to stream the resumed turn straight back
to you; otherwise [`camy chat attach`](reference/camy_chat_attach.md)
`--chat <id>` re-joins it, or [`camy chats show`](reference/camy_chats_show.md)
`<id>` shows how it continued.

A `--temp` chat can never hold an approval at all. It fails closed with its
own message instead of a checkpoint ID, since there is no chat row to attach
a pending approval to.

### 5 — rate limited

The API returned HTTP 429. How much retrying already happened depends on the
request:

- `GET` requests through the wrapped commands retry a few times, waiting
  as the server asks, before giving up.
- The [`camy api`](reference/camy_api.md) escape hatch and file uploads make
  exactly one attempt.
- A non-`GET` request — a write — never retries automatically.

So a 5 on the last two means the retry is yours to make.

[`camy schedule create`](reference/camy_schedule_create.md) and
[`camy schedule resume`](reference/camy_schedule_resume.md) also exit 5 at
the limit on active schedules; they print camy.ai's own sentence, with no
retry hint, because waiting will not help.

### 6 — plan

The API returned HTTP 402, or a 403 that means "available on a paid tier,"
rather than an auth problem. The message is `your plan doesn't include
this`, with `camy.ai/pricing` as the hint.

A chat turn whose entire answer is a plan-or-credit refusal also exits 6.
The refusal has already been shown as part of the turn, so no extra error
line — and no `--json` error object — follows it.

### 7 — unavailable

```bash
camy vm exec --no-wake -- pytest -q
```

The thing the command needs isn't reachable right now, or isn't there yet.
These cases produce it. The feature and device cases moved here in 1.0.6, so
a script that tested for 1 or 2 there needs updating:

- `camy vm exec --no-wake` against a stopped or sleeping workspace: it
  refuses to spend a multi-minute wake-up silently. See
  [Workspace](workspace.md).
- A read that will not wake a stopped workspace on its own: `camy vm apps`,
  `camy canvas sites` and `camy canvas versions` exit 7 and point at
  [`camy vm start`](reference/camy_vm_start.md) instead of booting the
  workspace to answer, unless camy.ai can answer without starting it. See
  [Canvas](canvas.md).
- `camy canvas rollback` when you have no workspace at all.
- [`camy vm shell`](reference/camy_vm_shell.md) when the workspace terminal
  socket won't open or won't complete its handshake. Check
  [`camy vm status`](reference/camy_vm_status.md), then
  [`camy vm start`](reference/camy_vm_start.md).
- [`camy vm stop`](reference/camy_vm_stop.md) when the workspace was not
  stopped, such as while it is still starting
  (`The workspace is still starting, so it wasn't stopped.`). A workspace
  that is already stopped exits 0.
- A feature that isn't on for your account yet: `camy calls search`,
  `camy runs search`, `camy jobs search`, and linking a computer with
  [`camy device enroll`](reference/camy_device_enroll.md)
  (`Linking a computer isn't on for your account yet.`). These exited 1
  before 1.0.6.
- A device command on a Mac that isn't linked (`This Mac isn't linked to a
  Camy account.`), and an age record camy.ai can't read. The first exited 2
  before 1.0.6. See [Camy on your Mac](device.md).
- A chat connection camy.ai can't serve just now
  ([Chat service unavailable](troubleshooting.md#chat-service-unavailable-exit-7)),
  and `camy connectors` on an account that doesn't have it yet
  (`connectors isn't available on this account yet`).

### 8 — checkpoint denied

A person was asked, and said no. It comes from these places:

- A human rejecting an approval at this process's own prompt during a live
  chat turn — the interactive `y/N` card a one-shot `camy chat` draws in a
  terminal.
- [`camy auth login`](reference/camy_auth_login.md) when you refuse the
  sign-in in the browser: it exits 8 with
  `you denied the sign-in — nothing was granted`, and nothing is stored.
  Refusing to link a computer with
  [`camy device enroll`](reference/camy_device_enroll.md) exits 8 too
  (`linking wasn't approved — nothing was granted`).
- Anything but `y` or `yes` to the `[y/N]` question a command asks before it
  acts, such as `camy jobs cancel`, `camy tasks rm`, `camy keys revoke`,
  `camy canvas publish`, `camy feed act` or `camy inbox send`. It prints
  `nothing done`. With nobody to ask and no `--force` the same command exits
  [2](#2--usage-error).
- A permission you turn down in the browser when a command asks for one
  (`you turned it down — nothing was sent`, or the same with `granted`).
  Inside `camy vm exec` it is 255.

Refusals that do not exit 8:

- A denial inside the full-screen app or the REPL is just a decided card,
  and the session still exits 0 when you leave it.
- [`camy approvals deny`](reference/camy_approvals_deny.md) run on its own
  reports success and exits 0 when it records the denial.
- A `camy chat` turn where the agent carried on and finished some other way
  after a mid-turn no is a success and exits 0. `camy chat attach` follows
  the same rule: it exits 8 only when the turn it re-joined ended at the no.
- A no to `camy connectors review` leaves the changed tools off and exits 0,
  and so does declining a grant in `camy device`.
- A no to [`camy vm logout-everywhere`](reference/camy_vm_logout-everywhere.md)
  exits 2.

### 131 — quit

Ctrl-\\ sends SIGQUIT. Without a handler, the Go runtime would answer it by
dumping every goroutine to stderr and exiting 2; camy exits 131 instead,
the shell's 128+signal convention, and prints no dump.
Set `CAMY_DEBUG_DUMP=1` to keep the dump when you are reporting a hang.
There is no JSON error object for 131: the process was told to quit.

The same 128+signal convention applies to a Ctrl-C (130), `SIGTERM` or
`SIGHUP` that stops [`camy download`](reference/camy_download.md),
[`camy device enroll`](reference/camy_device_enroll.md) or the linking step
of [`camy auth login`](reference/camy_auth_login.md) mid-way: the partly
written file is removed first.

### 255 — camy vm exec's own failure

`camy vm exec` follows the ssh convention. The command you ran on your
workspace can exit anything from 0 to 254, and that code is mirrored
straight to your shell — camy adds no error of its own, only a plain
`exit <n> — mirrored to your shell` note on stderr (suppressed under
`--json`, `--jq`, and `--template`).

A remote command that exits 255 or higher reaches your shell as 254, so a
mirrored code can never be mistaken for camy's own 255; the stderr note
still names the raw remote code.

255 is camy failing to make the exec happen at all — not signed in, a
permission missing, turned down or left unanswered in the browser, a network
failure, the workspace unreachable, a workspace agent error — with the reason
on stderr.

Inside `camy vm exec` it replaces the ordinary code: an auth, rate-limit or
plan failure that would exit 3, 5 or 6 anywhere else exits 255 here, so a
failure camy hit while making the request itself can never be confused with
your remote command's.

Camy-side codes that still escape as themselves:

| Failure | Code | When |
| --- | --- | --- |
| a bad flag, or an unparseable `--jq`/`--template` expression | 2 | before anything runs remotely |
| `--no-wake` refusing to wake a stopped workspace | 7 | before anything runs remotely |
| a `--jq` or `--template` expression failing while rendering the result | 1 | after the run — replaces the mirrored code |

Under `--json` a camy-side 255 carries `"code":"runtime"` with `"exit":255`;
a mirrored remote code emits no error object at all. See
[`camy vm exec`](reference/camy_vm_exec.md).

## The JSON error shape

Under [`--json`](scripting.md) (or `--jq`/`--template`), a failing command
writes one JSON object to stderr instead of the two-line message, wrapped in
`error`:

```bash
camy status --json
```

```json
{"error":{"code":"auth","exit":3,"hint":"run camy auth login","message":"not signed in","request_id":""}}
```

| Field | Always present | Notes |
| --- | --- | --- |
| `code` | yes | the stable machine name from the table above |
| `exit` | yes | the numeric exit code |
| `message` | yes | the error text |
| `hint` | yes | second-line guidance; empty string when there is none |
| `request_id` | yes | the server request ID, or `""` when there isn't one |
| `checkpoint_id` | only on exit 4 for a pending checkpoint | the pending checkpoint's ID; absent when the request changed since it was shown, and when an email is held for your tap |
| `title`, `details`, `fixes` | only on a diagnosis-card error | structured form of the [card](#diagnosis-cards) |

`request_id` is often empty: it's populated for errors that came back from a
REST call, but a chat turn's checkpoint and error frames arrive over the
WebSocket connection and never carry one.

## The human-readable shape

Without `--json`, most errors print two lines to stderr:

```text
camy: <message>
      <hint>
```

The `camy:` prefix is the CLI speaking in its own voice: it fronts every
two-line error, and also the startup notices that name a non-default API
origin or an ignored `api_url`.

A pending checkpoint that carries a checkpoint ID (exit 4) is printed
without it, in a neutral voice, because fail-closed is the CLI declining to
guess, not an error condition. The exit-4 cases that have no ID to hand
back — a `--temp` chat, for one — use the ordinary `camy:` voice.

### Diagnosis cards

A handful of runtime errors print a fuller card instead of the two lines —
today, `camy update`'s refusal to overwrite a binary it doesn't own. A card
has a titled header, the message, sometimes a chain of labeled details (for
example the path you ran versus the real binary it resolves to), and one or
more runnable fix commands, most with a short note under them.

The `hint` field in `--json` mode still carries the one-line collapse of
those fix steps, so a script reading `hint` loses nothing.

## Stability

This table, the JSON error shape, and the machine `code` names are frozen
for the entire 1.x series. A script that branches on exit code or on
`error.code` today will keep working across every 1.x release.

## See also

- [Scripting with camy](scripting.md) — `--json`, `--jq`, `--template`, and `--no-input`
- [Approvals](approvals.md) — the full checkpoint lifecycle behind exits 4 and 8
- [`camy status`](reference/camy_status.md), [`camy doctor`](reference/camy_doctor.md), and [`camy auth status`](reference/camy_auth_status.md) — checking what's wrong before you act on an exit code
