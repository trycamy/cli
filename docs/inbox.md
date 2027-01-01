# Inbox, sweep, and feed

Three surfaces, one page. `camy inbox` is a unified view across your
connected mail accounts, with a triage verdict on every message.
`camy sweep` sets how much of that triage camy does on its own. `camy feed`
is the separate stream of cards camy raises for you — approvals, alerts,
anything that wants a word.

```bash
camy inbox --needs-you   # what is waiting on you
camy sweep               # the current mode
camy feed                # cards waiting for a word
```

## The unified inbox

```bash
camy inbox
```

Lists mail across your connected accounts, one line per message: a mark for
the triage verdict, a short id, the sender, the subject, and how long ago it
arrived. Unread mail is bold. For mail you sent, the sender column names who
it went to instead (`to jordan@acme.example`). With nothing to show it prints
`inbox zero — nothing here` and exits 0; a filtered view with nothing in it
says `nothing here — this view is filtered` instead.

When camy.ai marks a row as needing you or not, that mark decides the
verdict. A row without one is read locally from whether the message is
read and its classification:

- `!` **needs you** — camy.ai says it needs you; without that answer,
  unread and not in a bulk class
- `✓` **handled** — not in a bulk class, and read or not needing you
- `○` **filed** — classified as newsletter, marketing, automated mail, or
  similar bulk mail, regardless of read state, unless camy.ai says it
  needs you

Above the list, a count line gives your unread and needs-you totals
(`3,342 unread · 7 need you`), with `camy inbox --needs-you` at its right
unless `--needs-you` or `--tab` already narrows the list. Below the rows, a line of commands suggests where to
go next. Both are part of stdout, alongside the rows, so a script that
wants only the messages should use `--json`.

When there's another page after the one shown, a footer says how many
rows you're seeing out of how many the view holds, and how to get the
rest:

```text
showing 60 of 3,342 · --all walks everything · next page: camy inbox --more
```

`camy inbox --more` shows the page after the last one you were shown, in the
same view: after `camy inbox --needs-you`, it goes on through what needs you.
Run it again for the page after that. When there is none, it says
`there is no next page to show` (exit 2). It can't be combined with
`--cursor`, `--all`, `--tab`, `--unread`, or `--needs-you`.

The total counts the same view you asked for: the whole inbox, your unread
mail with `--unread`, what needs you with `--needs-you`, or the tab's own
count with `--tab`. When no count covers the view (`--tab people --unread`,
say), the footer gives the row count alone. The last page of a view has no
footer. That line is part of stdout too.

### Flags

| Flag | Effect |
|---|---|
| `--unread` | unread only |
| `--needs-you` | only what's waiting on you |
| `--tab string` | one of `needs-you`, `unread`, `people`, `newsletters`, `receipts`, `calendar`, `all` |
| `--more` | the next page of the list you just saw |
| `--cursor string` | resume from a `next_cursor`, which `--json --raw` prints |
| `-L, --limit int` | page size, 1 to 200 (default: the server's 60) |
| `--all` | auto-paginate to the end, following `next_cursor` |

```bash
camy inbox --needs-you
camy inbox --tab newsletters -L 50
camy inbox --all
```

An unrecognized `--tab` value, a `-L` above 200 or below 1
(`-L must be 1 or more`), or a `--cursor` that isn't shaped like a
`next_cursor` camy.ai hands out (`that cursor is not one camy.ai gave out`)
is a usage error (exit 2) before any request goes out. See
[camy inbox](reference/camy_inbox.md) for the complete flag reference.

### Reading a message

```bash
camy inbox show em_7f31
camy inbox show em_7f31 em_2a0c
```

Prints one message in full: the short id and subject, with the list's triage
verdict at the right, or plain `unread` or `read` when camy.ai didn't send
enough to give one; then the sender, every recipient on `to`, `cc`, and
`bcc` lines, the date received, and an attachment count if there are any;
then the commands you can run on it (`reply`, `archive`, `mark-read`); then
the AI summary and why-it-matters line when triage is available, and the
body last. On a narrow terminal a long subject wraps under itself and that
word takes its own line, so the header never runs past the edge.

The body keeps the email's own layout, with its paragraphs and lists. Each
link is numbered where it stands in the text and listed under `LINKS` at the
end with the site it really goes to, whatever the email calls it, or with its
whole address where your terminal can't open links. The first 12 are listed.
Nothing in the email is fetched or run.

Attachments open on the web, not from the CLI. Name several ids to get one
message after another.

If the message carries a List-Unsubscribe method, the commands line offers
`unsubscribe` too. Pass `-w`/`--web` to open the message itself in the web
inbox at `https://camy.ai/p/inbox` instead of printing it in the terminal.
`-w` takes one id at a time. A short id or prefix that matches no email in
your inbox is refused (exit 2) rather than opening the page on nothing. A
full id opens the page without being checked.

An id that resolves to nothing is a runtime error (exit 1), not an empty
success — a missing message never looks like an empty one.

```bash
camy inbox read em_7f31
```

Shows the message exactly like `show`, then marks it read — two steps
fused into one, never a silent write with no output.

See [camy inbox show](reference/camy_inbox_show.md) and
[camy inbox read](reference/camy_inbox_read.md).

### Batch actions

```bash
camy inbox mark-read em_7f31 em_a01c
camy inbox archive em_7f31
camy inbox trash em_7f31 em_2a0c
camy inbox unread em_7f31
camy inbox restore em_7f31
```

Each takes one or more ids and applies the same action to each. Every id
is resolved first, then every one that resolved is acted on: an id that
fails doesn't stop the rest. Each success prints its own line
(`✓ archived — em_7f31`). If any failed, the command ends with a summary
such as `1 of 3 didn't work`, naming each id that failed and why, and
exits non-zero; what went through stays done, and nothing is rolled back.
When none of them worked it says so, as in `none of the 3 worked`.

A change can reach Camy and not your mailbox. Then the line reads
`✓ archived in Camy only — em_7f31`, followed by
`no mailbox was changed. If Gmail or Outlook holds this email, it is still there as before`.
The exit is still 0. Under `--json`, `provider_synced` says which it was:
`true` when your mail provider took the change, `false` when it changed in
Camy only. It is left out when camy.ai doesn't say.

The server can accept a request and still change nothing, for instance
for an id that isn't one of your emails. That counts as a failure, never a
✓: `archive didn't apply — the server changed nothing for that email`
(exit 1). The same goes for the mark `camy inbox read` makes after showing
the message.

`restore` finds a short id among the 1,000 most recently received
messages in your archived mail and in your trash. When camy can read those
folders, a short id none of them holds is refused before anything is sent:
`no archived or trashed email matches em_7f31` (exit 2). A message received
earlier than those needs its full id (`--json` on `archive` or `trash`
prints it), even if you archived or trashed it a moment ago.

See [camy inbox mark-read](reference/camy_inbox_mark-read.md),
[camy inbox archive](reference/camy_inbox_archive.md), and
[camy inbox restore](reference/camy_inbox_restore.md).

### Moving mail to the trash

```bash
camy inbox trash em_7f31 em_2a0c
```

Moves each message to the trash and prints a line for each one that went
(`✓ trashed — em_7f31`). The ✓ line means the message moved to the trash in
Camy. camy.ai also tries to make the same change at your mail provider, and
the line reads `✓ trashed in Camy only` when it says that no mailbox was
changed. Trashing a message also marks it read. It follows the batch rules
above and asks for no confirmation: `camy inbox restore` brings trashed mail
back.

See [camy inbox trash](reference/camy_inbox_trash.md).

### Marking mail unread

```bash
camy inbox unread em_7f31 em_2a0c
```

The opposite of `mark-read`: marks each message unread and prints a line for
each (`✓ unread — em_7f31`). The ✓ line means the message was marked unread
in Camy. camy.ai also tries to make the same change at your mail provider,
and the line reads `✓ unread in Camy only` when it says that no mailbox was
changed. `camy inbox mark-unread` is the same command. It follows the batch
rules above.

See [camy inbox unread](reference/camy_inbox_unread.md).

### Unsubscribing

```bash
camy inbox unsubscribe em_7f31
```

Acts on the message's List-Unsubscribe header. A one-click or `mailto`
method runs server-side and confirms directly
(`✓ unsubscribed — via one-click`). A link method never fetches itself — a
`GET` isn't an unsubscribe — so the CLI prints the link for you to open
instead. A message with no unsubscribe method fails with
`this email carries no unsubscribe method` (exit 1): nothing was done, and
`camy inbox archive` files it instead.

See [camy inbox unsubscribe](reference/camy_inbox_unsubscribe.md).

### Replying

```bash
camy inbox reply em_7f31
```

With no `--body`, this drafts a reply grounded in the message and prints
it — nothing is sent. Add `--send` to put it up for your tap in Camy:

```bash
camy inbox reply em_7f31 --edit --send
camy inbox reply em_7f31 --body "sounds good" --send
```

When an email needs your tap, camy.ai holds it on a card, and it goes out when
you press Send in the Camy app or at camy.ai. camy prints camy.ai's own
sentence, says where to press Send, and exits 4. Otherwise it reports `queued`
or `sent`. The hint for an email on a card reads:

```text
press Send in the Camy app or at camy.ai. camy feed show fd_3f2a shows what will go out
```

With `--send` but neither `--body` nor `--edit`, camy prints the draft and
asks `send this reply? [y/N]` first; `--force` skips the question. Anything
but `y` or `yes` does nothing and exits 8. Without a terminal and without
`--force`, it exits 2 with `send this reply needs confirmation`. Under
`--json` the draft goes to stderr, so stdout stays one JSON value.

| Flag | Effect |
|---|---|
| `--body string` | skip the AI draft and use your text instead |
| `--edit` | open the draft (or your `--body` text) in `$EDITOR` first |
| `--send` | put the reply up for your tap in Camy |
| `--at string` | when to send it, with `--send`; only the Camy app or camy.ai can do this |
| `--no-wait` | accepted; the send path is identical either way |

- `--edit` needs a real terminal; in a headless session use `--body`
  instead. While the editor is open, Ctrl-C goes to the editor, not to
  camy: camy waits for the editor to close, as git does.
- With `--send`, an empty reply, such as an editor you emptied or a `--body`
  of only spaces, is refused with `--body TEXT or --edit is required` (exit
  2), and nothing is put up for your tap.
- A reply can't be scheduled from the terminal. `--send --at` is refused
  before anything is drafted, so it costs no credits:
  `This send can only be made from your signed-in Camy app or browser, not with an API key`
  (exit 3). `--at` without `--send`, or with a time that isn't in the
  future, is a usage error.
- If a reply fails in a way that may still have reached camy.ai, such as a
  server error or a dropped connection, the hint says
  `check camy inbox outbox before retrying — it may already be queued`, so a
  retry doesn't send it twice.
- Under `--json` with no `--send`, the draft path emits
  `{"draft": "…", "sent": false}`. A reply held for your tap prints nothing
  on stdout: the error object on stderr has `"code":"checkpoint_pending"`,
  `"exit":4`, the hint above, and no `checkpoint_id`.

```bash
camy inbox undo ob_31f2
camy inbox undo ob_31f2 ob_9c4d
```

Pulls one or more queued replies back before they leave, such as one you
sent from the Camy app, inside its undo window. A reply that still waits for
your tap isn't queued yet: leave it on its card, or turn it down there. It
takes the `ob_` short id `camy inbox outbox` prints, a prefix of at least 4
characters, or the full id, and resolves it against what is still queued: an
id that matches nothing queued is refused (`nothing queued matches ob_31f2`,
exit 2). That includes an `ob_` short id for a reply that already left or
was already cancelled. It reports `✓ cancelled — ob_31f2 never left` only
when the send was actually pulled back. `not cancelled` (exit 1) happens
only for a full outbox id, or when the send goes out between the lookup and
the cancel.

```bash
camy inbox outbox
```

Lists everything queued to go out, such as a reply you sent from the Camy app
and can still undo: an id, its kind, and when it sends.

See [camy inbox reply](reference/camy_inbox_reply.md),
[camy inbox undo](reference/camy_inbox_undo.md), and
[camy inbox outbox](reference/camy_inbox_outbox.md).

### Sending new mail

```bash
camy inbox send jordan@acme.example --subject "Redlines" --body "see attached"
camy inbox send a@team.example,b@team.example --subject Update --edit
camy inbox send a@team.example --subject "Standup" --body "…" --at "mon 9:00"
```

`TO...` takes one or more recipients — each may itself be a comma-separated
list.

When the email needs your tap, as a reply can, camy.ai holds it on a card
until you press Send, and the command exits 4 with the hint
`press Send in the Camy app or at camy.ai. camy feed show fd_… shows what will go out`.
Exit 4 here means the email is waiting for you, not that it failed, so a
script shouldn't send it again. Under `--json` the error object on stderr
carries the same hint and no `checkpoint_id`.

Sending needs the `mail:write` permission, which the key from a plain
`camy auth login` doesn't have. At a terminal camy asks for it once, in your
browser, and then carries on; if you turn it down, nothing is sent and the
command exits 8. In a script it exits 3 and names the permission. See
[Authentication](authentication.md).

| Flag | Effect |
|---|---|
| `--subject string` | required |
| `--body string` | email body (skips `$EDITOR`) |
| `--edit` | open the body in `$EDITOR` first (Ctrl-C there goes to the editor) |
| `--cc string`, `--bcc string` | comma-separated addresses |
| `--provider string` | `gmail` or `outlook`; defaults to your first connected account; any other word is a usage error (exit 2) before anything is sent |
| `--at string` | schedule it: [a time in words](#times-for---until-and---at), a duration, or an RFC3339 timestamp |

Every send asks for confirmation first — `send to <recipients>? [y/N]`, or
the scheduled equivalent with `--at`. Anything but `y` or `yes` does nothing
and exits 8. In a script, pass `--force` once you trust the addresses;
without a terminal and without `--force`, the command exits 2 rather than
sending. `--force` skips this question only, never the tap in Camy. This
confirmation applies even under `--json`.

The recipient count (`to` + `cc` + `bcc` combined) is capped at 50; going
over it is a usage error before any request is sent. An empty body after
`--edit`/`--body` is also a usage error.

If the send returns success at the HTTP level but the mail provider itself
rejected it, `camy inbox send` still exits non-zero — under `--json` the
response body is printed first so you can see why, and the exit code is 1. A
bounced send is never reported as sent, to a script or otherwise.

A send can also fail in a way that leaves it unclear whether the mail
left: camy.ai answers with a server error, or no answer comes back in time.
Then camy doesn't tell you to just try again. The hint says
`check your Sent folder before retrying — it may have gone out`, or for a
scheduled send
`check camy inbox outbox before retrying — it may already be queued`.
Without `--provider` it adds
`if it didn't, retry with --provider gmail|outlook`.

See [camy inbox send](reference/camy_inbox_send.md).

### Snoozing

```bash
camy inbox snooze em_7f31 --until 3h
camy inbox snooze em_7f31 --until tomorrow
camy inbox snooze em_7f31 --until "mon 9:00"
camy inbox snooze em_7f31 --until 2026-09-03T09:00:00-07:00
camy inbox unsnooze em_7f31
```

`--until` is required on `snooze` and takes any of the
[times below](#times-for---until-and---at). A snoozed message resurfaces to
the inbox automatically once the time passes; `unsnooze` brings it back
immediately instead and says `✓ back in the inbox — em_7f31`.

`unsnooze` looks a short id up among your snoozed mail (the newest 1,000),
not in the inbox, and never sends one it couldn't find there. A short id
that matches no snoozed email is a usage error
(`no snoozed email matches em_7f31 — nothing to bring back`, exit 2). A
full id goes through as typed, unless camy can tell from your snoozed mail
that it isn't snoozed: then it fails with
`em_7f31 isn't snoozed — nothing to bring back` (exit 1).

See [camy inbox snooze](reference/camy_inbox_snooze.md) and
[camy inbox unsnooze](reference/camy_inbox_unsnooze.md).

### Times for `--until` and `--at`

`snooze --until` and `send --at` read a time the way you would say it, on
this computer's clock:

| You write | Means |
|---|---|
| `30m`, `3h` | that long from now |
| `"today 14:00"`, `tomorrow`, `"tomorrow 14:00"` | that day |
| `2d`, `1w` | that many days or weeks from today |
| `mon`, `"mon 9:00"`, `monday` | the next one, never today |
| `"jan 5"`, `"jan 5 14:30"` | that date, next year's when it has passed |
| `9:00` | the next time the clock says so |
| `2026-09-03T09:00:00-07:00` | exactly that moment |

A day with no time means nine in the morning. Times are 24-hour `H:MM`. Quote
a value with a space in it. Anything else, and any time that isn't strictly in
the future, is a usage error (exit 2).

### Short ids

Every email id in this section accepts the typed short id `camy inbox`
prints (`em_7f31`), a bare prefix of at least 4 characters of the full id,
or the full id. A short id is looked up in every view the list prints
from: your whole inbox, your needs-you view, your unread mail and each
`--tab` (the newest 200 of each), then further back, among the newest
1,000 messages in your whole inbox. So an id any `camy inbox` view
printed resolves, even for a message that sits far down a large inbox.
When `inbox show` can't find a message, it names the id as you typed it
(`no email em_198f`). `restore` and
`unsnooze` look where that mail lives instead: your archived mail and
trash, or your snoozed mail (the newest 1,000 of each).

- A prefix under 4 characters is refused outright.
- A prefix matching nothing is passed through to the API, and the command
  fails there rather than guessing.
- A prefix matching more than one message is a usage error asking for a
  longer one. Resolution never guesses between candidates.

Four verbs refuse a prefix that matches nothing instead of passing it on:
`inbox show -w`, because the web page needs the full id; `inbox undo`,
which resolves outbox ids against `camy inbox outbox`; `inbox unsnooze`;
and `inbox restore`, whenever it can read your archived mail and trash.
`inbox send`'s recipients are addresses, taken exactly as typed.

## The sweep dial

`camy sweep` controls how much triage camy is allowed to do to your inbox
without asking each time.

```bash
camy sweep
```

Prints the dial: all four modes, each with a line on what it does, the
current one marked `← now` (`← now, paused` when it's paused), then the
commands to review what it filed, restore it, and step the dial up or
down. When the step up would start the sweep filing on its own (a step
to `auto` while the dial isn't paused), that row names where to make it
instead of a command (`auto  in the Camy app or at camy.ai`): see
[Modes](#modes).

### Modes

The dial takes exactly four values: `off`, `shadow`, `suggest`, `auto`.

```bash
camy sweep set suggest
camy sweep set auto --dry-run
```

`camy sweep set` refuses anything else as a usage error before any request
goes out.

The CLI does not carry out the four modes — `sweep set` checks the name
you typed and hands it to your account, which applies it server-side, so
`camy sweep` reads back whatever your account is set to. Whatever a sweep
files stays listed and reversible through `camy sweep review` and
`camy sweep restore`.

On success `sweep set` prints
`✓ sweep dial → suggest — you can always camy sweep review`. If the server
doesn't save the change, it fails with the reason (exit 1) instead of
confirming a dial that didn't move.

Turning the dial up to `auto`, so the sweep starts filing on its own, is
the one move the terminal can't make: camy.ai takes it only from the Camy
app or camy.ai. `camy sweep set auto` then fails with camy.ai's reason
(exit 3) and a hint naming where to do it. Stepping down, and every other
move, works from the terminal.

`--dry-run` shows the current mode against the one you're about to set,
without writing anything. For a step up to `auto` it says the terminal
can't make it, with a `!` instead of a ✓:

```text
! dry run — dial is suggest; the terminal can't turn it up to auto — do it in the Camy app or at camy.ai
```

Under `--json` the dry run's object carries `needs_signed_in_app`, `true`
for that move.

See [camy sweep](reference/camy_sweep.md) and
[camy sweep set](reference/camy_sweep_set.md).

### Reviewing and restoring

```bash
camy sweep review
```

Lists every batch the sweep has filed, restorable: a batch id, how many
messages, and when. Under each batch comes one line per message it filed:
the item id `restore --items` takes, then the sender and subject, with
`(back in the inbox)` after one that has already been restored. With
nothing filed yet, it says so rather than printing an empty table.

`sweep review` shortens the batch id it prints to its first 8 characters,
and `sweep restore` resolves that short id, or any prefix of at least 4
characters, against the same list. A prefix that matches no batch is a
usage error (exit 2) before anything is restored.

```bash
camy sweep restore 9f2c41ab
camy sweep restore 9f2c41ab --items gmail_18f2a9c0d1,gmail_18f2a9c0d2
```

Brings a filed batch back to the inbox. `--items` restores only the listed
items from that batch instead of the whole batch — the list is split on
commas and each id trimmed, so `--items "a, b"` works. An `--items` that
names no ids (`--items ""`) is a usage error (exit 2), never a whole-batch
restore; drop the flag to restore the whole batch.
The CLI reports how many came back
(`✓ restored 26 emails — back in the inbox, sender remembered`). If
nothing came back, because no such batch exists or everything in it is
already in the inbox, `restore` says `nothing restored` and exits 1.

See [camy sweep review](reference/camy_sweep_review.md) and
[camy sweep restore](reference/camy_sweep_restore.md).

## The feed

`camy feed` is a separate surface from the inbox: cards camy surfaces for
you — approvals, alerts, things that need a word — the same feed the web
home shows.

```bash
camy feed                     # new + pending cards
camy feed show 3f2a
camy feed act 3f2a 1
camy feed dismiss 3f2a
```

Each line shows a short id (`fd_3f2a`), the kind of card, the title, and how
long ago it arrived. The title prints as plain text on one line, without
markdown marks; `--json` keeps it as camy.ai sent it. Approval, needs-input,
escalation and alert cards that are still new or pending are marked `!` and
counted in the line above the list (`2 cards · 1 needs a decision`). Other
cards are listed without the mark. When there are more cards than the list
shows, the count reads `40+ cards`, and a line under the list names the
command for a longer one: `there are more: camy feed --limit 100`. With
nothing to show, `camy feed` prints `nothing needs a decision`.

By default `camy feed` lists new and pending cards only; `--all` lists
every card whatever its status, including held, snoozed, done, dismissed,
expired, and archived ones. It lists them newest first, with each card's
state beside it, such as `needs you` or `dismissed`; under `--json` they stay
in camy.ai's own order. `-L, --limit int` sets the page size, 1 to 100
(default 40); anything outside that is a usage error (exit 2) before any
request goes out.

See [camy feed](reference/camy_feed.md).

### Reading a card

```bash
camy feed show 3f2a
camy feed show 3f2a 90ac
```

Prints the full card: title, type, body, and — when the card offers any —
one line per available action: what to type for it, then its label. That is
the action's id where the id is a plain word, such as `approve`, and its
number in the list where several buttons share one id, as on a card that asks
a question, or where the id isn't a plain word. Name several ids to get a card
each.

When the card holds a draft Camy will send for you, `feed show` also prints
it under `WHAT CAMY WILL SEND`: who it goes to, its subject, and its words,
with where the draft stands, such as `Review · drafted for you`. While the
draft can still change, the card offers `edit`:

```bash
camy feed act 3f2a edit --edit
camy feed act 3f2a edit --body "Thursday works, see you then."
```

`edit` rewrites the draft's words, from `--body` or in `$EDITOR` with
`--edit`, and answers the draft `feed show` printed: if it changed since,
nothing is rewritten and the command exits 4. `--body` and `--edit` go
with `edit` only. Sending the draft stays in the Camy app or on the web:
`camy feed act 3f2a send` exits 3 with
`Sends to other people can only be approved from your signed-in Camy app or browser, not with an API key`.

See [camy feed show](reference/camy_feed_show.md).

### Acting on a card

```bash
camy feed act 3f2a approve
camy feed act 3f2a 2
camy feed act 3f2a 1 --note "already handled" --force
```

`ACTION_ID` is what `camy feed show` lists: an action id, or a button's
number. An action id works too where `feed show` lists the number. When the
card resolves, the CLI checks it against the card's own action list before any
request is sent, so a typo surfaces as a usage error rather than an opaque
server failure.

On a card that asks a question, press the answer you want by its number. An
id that several buttons share is refused
(`"answer" is 3 different buttons on card fd_3f2a`, exit 2). The button for
your own words takes them from `--note "…"`; without it, the command says
`that one is your own words` and exits 2.

When a button opens a link or a report, the web address is printed under the
✓ line.

Acting on a card older than the newest 100 by its full id skips the local
check, and the server has the last word; name the action's id there, not a
number. `--note` attaches an optional note to the action.

Like `inbox send`, this confirms before firing: a TTY asks y/N, naming the
button, where anything but `y` or `yes` does nothing and exits 8. A
headless run without `--force` exits 2 — including under `--json`. Script
it with `--force` once you trust the action id.

If the server doesn't carry the press out, for instance because it came too
late, lost to an answer on another screen, or needs a confirmation in the
Camy app first, `act` fails with the server's reason (exit 1) instead of
printing ✓. The same goes for an approve that failed, expired or was stopped
before it ran (camy.ai's reason, or `camy.ai couldn't approve that card`).
An approve camy.ai holds for another check is no ✓ either: it exits 4, with
`camy feed show` and the card's id as the hint. A card already decided
somewhere else, such as in the Camy app, runs nothing and exits 1 with
`that card was already decided somewhere else — your approve changed nothing`
(naming the action you pressed); an `edit` of a draft already sent says
`Already handled — nothing is waiting on you.`

An approve, reject or edit answers the version of the card you were
shown. When `camy feed show`, or a `--json` listing, printed the card in
the last 24 hours, camy sends back which version of its request that was,
and camy.ai runs only that version. If the request was edited somewhere
else since, nothing runs and the card keeps waiting: camy prints camy.ai's
reason and exits 4, with `camy feed show` and the card's id as the hint,
so you can read it again before you act. A card nothing printed is
answered as it stands. camy keeps only the ids and versions, per profile,
never what the cards say.

```bash
camy feed dismiss 3f2a
camy feed dismiss 3f2a 90ac
```

Puts one or more cards away, and fails the same way when the server
refuses. Unlike `act`, `dismiss` does **not** ask for confirmation — a
deliberate difference between the two, worth knowing before scripting
either one.

See [camy feed act](reference/camy_feed_act.md) and
[camy feed dismiss](reference/camy_feed_dismiss.md).

### Short ids in the feed

`show`, `act`, and `dismiss` resolve a short id against the first 100 new
and pending cards, highest priority first and then newest. If it isn't
there, they resolve it against the first 100 cards of any status in the
same order, so a done or dismissed card's short id resolves too. The server
has no way to look further back by id prefix. A card outside that
window is only reachable by its full id, and only for `act`/`dismiss`;
`feed show` has no such fallback and reports the card as unreachable
within the newest 100.

`camy feed --all -L 100` lists that second window — `--all` on its own
widens the status filter but keeps the default page size of 40.

## `--json` output

| Command | Emits |
|---|---|
| `inbox`, `inbox outbox`, `feed` | the array of rows the server returned — no counts line, no pager |
| `inbox show`, `inbox read`, `feed show`, `sweep` | the server's object for the one item requested |
| `inbox show -w` | `{"url": "https://…"}`, and the browser still opens |
| `sweep review` | the server's whole review object, with the batches under a `batches` key |
| `unsubscribe`, `reply`, `send`, `snooze`, `unsnooze`, `undo`, `sweep set`, `sweep restore`, `feed act`, `feed dismiss` | a small result object on success: either the server's own response, or a locally built `{"ok": true, ...}` for the few that construct their own confirmation |
| `mark-read`, `unread`, `archive`, `trash`, `restore` | a locally built `{"ok": true, "email_id": "…", "action": "archive"}`, with the full email id, and `provider_synced` (`true` or `false`) when camy.ai says whether your mailbox changed too |

Rows and objects come as the server sent them, less the
[fields camy leaves out](scripting.md#fields-camy-leaves-out). A reply or an
email held for your tap prints no result object: see
[Sending new mail](#sending-new-mail).

An empty list is `[]`, never `null`, for all three listings, so
`jq '.[]'` is safe on an empty inbox. `--raw` swaps the array for the
server's own response object, which is where `next_cursor` lives for
`--cursor`; with `--all` there is no single response to hand back, so the
array stands.

The verbs that take several ids (`inbox show`, `mark-read`, `unread`,
`archive`, `trash`, `restore`, `undo`, `feed show`, `feed dismiss`) emit
the object above when you name one id. Name several and you get an array with one object per id,
each carrying the `ref` you typed, `ok`, and an `error` when that id
failed. A single id that fails emits that same per-id object before the
command exits non-zero.

`inbox read` emits the same object `inbox show` does, then marks the
message read.

The reference pages list flags, not payloads — run the command once with
`--json` (or `--jq .`) to see the exact object a given verb returns.

## See also

- [Approvals](approvals.md) — the approval model that other risky actions
  in camy go through; `inbox send` and `feed act` use a separate,
  lighter-weight confirmation instead, described above
- [Scripting with camy](scripting.md) — the `--json`/`--jq`/`--template`
  contract, `--no-input`, and exit codes in general
- [Exit codes](exit-codes.md) — the frozen table
- [Command reference](reference/camy.md) — every flag on every command in
  this document
