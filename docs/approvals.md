# Approvals

Anything camy's agent wants to do that carries real risk — running a command
on your machine, writing a file, sending a message, publishing something —
pauses first. That pause is a checkpoint. You clear it by approving,
denying, or answering it, from wherever you happen to be: the terminal that
hit it, the full-screen app, the web, or a different terminal entirely.

```bash
camy approvals                  # what's waiting
camy approvals show ID...       # the full checkpoint, before you decide
camy approvals approve ID...    # approve
camy approvals deny ID...       # deny
camy approvals answer ID TEXT...   # answer a question/choice/form
```

Those five commands clear a checkpoint the same way no matter where it
surfaced. Each one's reference page carries its full flag list.

## The model

A checkpoint pauses one of four kinds of thing:

- an **approval** — a plain yes/no, most often a local command or file write
- a **question** — free text
- a **choice** — pick from a list (one, or several when the question asks
  for several), or type your own answer when the card allows it
- a **form** — a few fields, filled in one at a time

Nothing runs on a timeout. A checkpoint nobody decides is never approved and
never denied — it stays pending until someone decides it, or until the
server's own `expires_at` passes and it is recorded as expired. Stopping the
turn it belongs to cancels it too. When the turn was paused on approvals,
the camy app says how many it cancelled.

One carve-out: a local command the CLI can itself verify is read-only and
confined to your project root, or one covered by a grant you added with
[`camy local trust`](reference/camy_local_trust.md) or by the exact grant
`a` records, is answered automatically on a turn camy.ai has marked eligible
for auto-answering (a verified read may also arrive with no card at all),
at a terminal or under `--no-input` alike; otherwise it gets a card like
any other — see [The local bridge](local-bridge.md).

Three kinds of command still get a card:

- A command that starts in the background on your machine.
- The first `aws`, `gh`, or `gcloud` read in each chat, unless a grant covers
  the command. A yes covers the reads camy knows for that tool, in that chat,
  for up to 30 days; any other command of that tool gets its own card.
- A trusted command after a file that decides what it does changes, such as
  `package.json` or a `Makefile`; the card names the file. An exact or
  `--prefix` grant also holds only in the folder it was given for.

### Checkpoint ids

`ID` accepts the typed short id `camy approvals` prints in its list
(`ap_789a`), a bare prefix of at least 4 hex characters of the checkpoint
id, or the full id. The list lengthens a short id past four characters only
when two pending checkpoints would otherwise share it. `--ids=hex` prints the
older untyped 8-character form instead, for this release.

- A short id or prefix that matches no pending checkpoint is looked up by
  `approve`, `deny` and `answer` among the checkpoints this profile listed
  or decided recently, so one that has run since still answers by its short
  id. One never seen is passed straight to the API, which reports it as not
  found. `show` instead fails locally with `no approval … is waiting`. For
  a typed short id it names the hex part without the `ap_` prefix
  (`ap_789a` comes back as `789a`).
- A prefix that matches more than one pending checkpoint is a usage error
  asking for a longer one.

## Listing and reading

```bash
camy approvals
camy approvals --web
camy approvals show ap_789a
```

[`camy approvals`](reference/camy_approvals.md) groups what is waiting by
what the decision is — NEEDS AN ANSWER, WANTS TO RUN SOMETHING, WANTS TO
SEND SOMETHING — one row per checkpoint: a typed short id (`ap_789a`),
what it wants in plain words, the detail, where the bite would land and how
bad (`⌂ this machine · low · reversible`,
`✉ leaves camy · high · not undoable`), and how long ago it arrived.
Repeats of the same question collapse into one row with a count and a date
range, and the list ends in the verbs that apply to its rows. A connector
tool is named in plain words (`Linear · create issue`). An email draft the
agent saves without sending reads `saves a draft in your mailbox` and isn't
filed under WANTS TO SEND SOMETHING. With nothing pending it prints
"no approvals waiting — the leash is slack" and exits 0.

An approval you already gave can stay on camy.ai's list while its tool
runs. Nothing is left to decide on it, so the list leaves it out and its
header counts it instead (`1 approved, still running`); when nothing else is
pending, the empty list says so. camy.ai sends at most 200 decisions
at once. When the list comes back full, the count in its header carries a
`+` (`200+ waiting`), and a note under the list says more may be waiting and
that `camy approvals --web` has every one.

The list also shows other decisions waiting on you that are not
checkpoints, such as a card or an agent run asking to go ahead. They sit
under NEEDS AN ANSWER. A card from your feed shows its own id, such as
`fd_30c4`, which [`camy feed show`](reference/camy_feed_show.md) opens; any
other shows `—` where the id would be. `show`, `approve`, `deny`, and
`answer` act only on checkpoints: `camy approvals show fd_30c4` exits 2 and
points you at `camy feed show fd_30c4`.

A checkout hold, the card Camy raises before it pays on a site
("Camy needs your OK before paying"), names the amount and the merchant
in its row's detail when camy.ai sends them. The amount comes first, so a
column cut short loses the merchant name before the amount:

```text
49.99 USD · Acme (acme.example)
```

Two holds with different totals never collapse into one row.

`--web` opens For You at camy.ai, where approvals wait, in your browser
instead of printing the list.

[`camy approvals show`](reference/camy_approvals_show.md) prints the
checkpoint in full — the whole card, never capped, not the truncated
summary from the list — so you can read exactly what you'd be approving.
It numbers a choice card's options, so `camy approvals answer ID` can name
one, and shows a command on your machine as the command, a file write as
its path and contents, and an edit as `-`/`+` lines. Read a checkpoint you
don't recognize with `show` rather than deciding from the list line alone.

## Deciding

```bash
camy approvals approve a1b2c3d4
camy approvals deny a1b2c3d4
camy approvals answer a1b2c3d4 use the staging database
```

[`approve`](reference/camy_approvals_approve.md),
[`deny`](reference/camy_approvals_deny.md), and
[`show`](reference/camy_approvals_show.md) take one or more ids:

```bash
camy approvals approve ap_789a ap_2c40
```

Each id is tried in turn, and one that fails doesn't stop the rest; the
command then exits on the worst code any of them produced.
[`answer`](reference/camy_approvals_answer.md) takes exactly one id plus one
or more words of free text, joined with spaces and sent as the answer.

On a choice checkpoint, `answer` reads your text against the card's
options. A number (`2`, or `1,3` on a card that takes several), an option's
id, or its label, in any case, is sent as that pick. Other text is sent as a
free-text answer, but only when the card takes one. A number that isn't one
of the options, two picks on a card that takes one, or free text on a card
that takes none exits 2 before anything is sent, and the error lists the
options:

```bash
camy approvals answer ap_789a 2
```

You fill a form's fields one at a time on the
[approval card](#the-approval-card): live in a turn, or opened from the
full-screen app's `/approvals` picker. `camy approvals answer` sends your
text as a single answer. It doesn't take a private number, such as a
passport number, because the command stays in your shell history: it exits 2,
sends nothing, and points you at `camy chat attach`, which asks for it with
your typing hidden.

`approve` acts only on a checkpoint that asks for a yes or no. On one that
wants an answer, including an agent's question that camy.ai lists as an
approval, it exits 2 and points you at `answer`, or at `camy chat attach`
when the answer is a private number. An agent run's escalation is decided on
camy.ai, not from here: `approve` and `deny` exit 2 before sending anything
and point you at For You, and `show` offers `camy approvals --web` in place
of the verbs. When `approve` or `deny` meets a checkpoint that
stands for another kind of decision, such as a phone action, and camy.ai
can't decide it from here, it exits 1 with the same pointer; nothing was
decided.

`approve`, `deny`, and `answer` print a success line only when camy.ai took
the decision. Otherwise they print what actually happened, with no success
line, and exit 1: for `approve` and `answer`, the checkpoint had already
expired or been cancelled; someone had already denied, answered, or approved
it, in the app, on the web, or in another terminal, so yours changed
nothing; or it was approved but the write it released didn't run. A
decision that lost the race to another surface says so on stderr:

```text
camy: that checkpoint was already decided somewhere else — your approval changed nothing
      camy approvals lists what's still waiting
```

Approving a checkpoint that already ran, by its short id or its full id,
says so the same way and exits 1; with `--wait` it returns at once:

```text
camy: too late — it was already approved and ran; your approval changed nothing
      camy approvals lists what's still waiting
```

`approve` and `deny` act only on the version of the request you were
shown: on its card, in `camy approvals show`, or in a `--json` listing
(the table's one-line row doesn't count; camy remembers what it showed you
for a day). If the request was edited somewhere else since, nothing runs
and the checkpoint keeps waiting: camy prints camy.ai's own sentence,
points you at `camy approvals show` with the checkpoint's id so you can
read it again, and exits 4. An id nothing printed acts on the request as it
stands.

Denying a checkpoint that had already expired or been cancelled still
succeeds, since nothing runs either way. When the checkpoint still waits on
an approval, the command exits 4 and names the checkpoint it waits on when
camy.ai says which, the same handle a fail-closed turn gives. When the
response was recorded but the paused turn couldn't be restarted, the success
line stands and a warning follows it on stderr.

`approve` prints `✓ approved ap_789a — the turn resumes` only when a paused
turn continues, and `✓ approved ap_789a` otherwise, such as for a write that
a task or a call queued, which no chat is waiting on. `deny` prints
`○ rejected ap_789a — nothing happens; the agent moves on`, shortened to
`— nothing happens` when no paused turn continues.

The full-screen app's [`/approvals` picker](chat.md#slash-commands) reads
camy.ai's answer the same way. Each row shows its own question, or what it
would do. A question there gets an answer box, never a yes, and a bulk approve
skips questions and says so. A request that only camy.ai can decide reads
`on camy.ai`: it can't be marked, and Enter tells you where to decide it. `a`
on the rows you marked first shows what each one will do, with the rows its
own card shows, then asks once:

```text
approve all 3? y approves them · anything else goes back
```

`y` approves exactly the approvals shown, and any other key returns to the
list with your marks kept. `d` on the rows you marked asks for a second `d`
before it denies them. A checkpoint settled somewhere else leaves the
list with camy.ai's account as its note, and one camy.ai still holds open
stays.

`camy approvals deny` always exits 0 on success: it succeeded at telling the
agent no. Exit code 8 (checkpoint denied) is a different signal — within the
approvals surface it comes only from a live turn whose approval card was
denied: answered no at its own prompt, or denied somewhere else while that
prompt was up. See [Exit codes](exit-codes.md) for every command
that can return 8.

## Streaming with `--wait`

`approve` and `answer` both take `--wait`:

```bash
camy approvals approve a1b2c3d4 --wait
camy approvals answer a1b2c3d4 "use option B" --wait --chat ch_9f8e
```

It stays attached after responding and streams the resumed turn to your
terminal, instead of just confirming the checkpoint was cleared. `--wait`
follows one turn, so `approve --wait` takes a single id; naming several is a
usage error (exit 2).

`--wait` attaches to the chat named by `--chat ID`, which takes the short
chat id `camy chats` prints or a full one. A `--chat` that matches no chat
stops the command with exit 2 (`no chat matches …`) before anything is
approved or answered. Without it, `--wait` attaches
to the chat the checkpoint belongs to (for a delegated agent's checkpoint,
the chat that delegated it), and when camy can't read that, to the last chat
you were in on this profile. With none available, it prints a note and exits
0 without streaming anything.

An approval that continues no paused turn, such as a write a task or a call
queued, has nothing to stream: `approve --wait` prints
`nothing to follow — this decision doesn't start anything` and exits 0.

Attaching takes a moment. The resume is spawned on the server
asynchronously, so the CLI waits up to 120 seconds before it trusts that the
turn is actually idle rather than just not-yet-resumed.

It then keeps waiting while the turn is paused, or while the cloud step you
approved is still running, up to a total of ten minutes from the approve,
and says so once. For a command on your machine it prints
`waiting — the command is being decided in your other open camy session`.
For an action in the cloud it prints
`still running — the reply follows when it finishes`. Both lines appear
only in human mode. Budget up to about
ten minutes worst case before `--wait` either finishes or gives up.

When the resumed turn's reply is stored but its stream never reaches this
process, `--wait` finds the stored reply, prints it as the stream would
have, and exits 0, rather than waiting on.

If the checkpoint's own outcome reaches a terminal state — completed,
failed, rejected, expired, cancelled — `--wait` reports it and exits
accordingly: 0 for completed, 1 otherwise. It only ever reports an outcome
it can tie back to the approval it's actually waiting on — a different
step's result landing on the same chat around the same time is never read
as this one finishing.

If the turn never resumes within that window, `--wait` exits 1. When it
never found any result it could tie to this approval, it says the turn did
not resume; when it saw one but couldn't tell whether it belonged to this
approval or some other step, it says that instead of guessing. Either way
the approval was not undone; only this CLI process gave up watching. Use
[`camy chats show ID`](reference/camy_chats_show.md) to see what actually
happened.

## The approval card

When a checkpoint pauses a chat you're watching live — in a terminal or the
full-screen app — it draws as a rounded card in the amber the CLI reserves for the leash.
The header row names what's being asked — `APPROVAL`, `QUESTION`, `CHOICE`,
or `FORM`, with the tool or action in plain words — and carries the
checkpoint's id at the right; a divider, the body, then labelled rows:
where the bite lands (`lane`), how bad (`risk`), where it came from
(`from`), and when it was asked. The question is never inside the frame:
it is its own line beneath the card, with its keys, and
`[y/N/o(pen web)]` is unchanged.

The body shows the summary as plain text, without markdown marks (a link keeps
only its label; `--json` keeps the original text), capped at a few lines, with
a "… +N more — o opens the full card" marker when it runs long. For a local
command it shows the verbatim command instead, wrapped but never truncated, so
nothing risky can hide past a cutoff: each argument quoted the way a shell
reads it back, with any control or invisible character spelled out. When the
command runs in a folder other than the project root, the card names it
(`runs in <folder> — your real computer, not the cloud VM`). When the run
would get more than the usual sandbox, an amber line under the command says
so; see [The boundary, and the
sandbox](local-bridge.md#the-boundary-and-the-sandbox). A command card can
also state how this machine confines commands, the same sentence
`camy --version` prints, but only once per connection: the first command card
you actually see may not carry it if an earlier one was answered for you, so
`camy --version` is the dependable place to read it. A local file write shows
the verbatim path the same way. When that path really leads somewhere else,
through a link for example, a line under it says `this path leads to <place>`.
Then comes what the write would actually change: when the file already exists,
a diff against the copy on disk, capped with an "o opens the full card" note
if it runs long, or why no diff could be read. When the diff is empty the card
says the file already has these contents, or that only its line endings or its
final newline change, for example
`only line endings change — LF (\n) becomes CRLF (\r\n)`. When the file is new
there's nothing to diff against, so the card shows its line count and size
instead. Whenever no diff is shown — a new file, or a diff that couldn't be
read — a preview of the content that will be written follows. When the write
asks for a file mode, a `mode 0755`-style row shows it, with the caution
`other accounts on this computer could change this file` when the mode lets
them.

In the full-screen app a card too tall to fit above the prompt scrolls in
place: its heading stays, its rows start at the first one, and a row under
them counts what is above and below, such as
`↓ 40 lines below · read on: wheel · ⇧↓ · PgDn`. The wheel, Shift+↓ and
PgDn read on, and a page moves one row less than the card shows, so no row
is skipped. At the top of the card, scrolling up moves the chat when the
screen has room to show it.

A card headed `APPROVAL` that scrolls like this takes a yes only once its
last line has been on screen, whether it is an email, a payment, a file
edit, or a connected app's write. On the card for a local command the yes
waits for the last line of the command: the row that says where it runs
stays in view, and so do the card's notes and cautions as far as the screen
has room. A note or caution that has no room to stay in view scrolls after
the command, and the yes waits for that too. Until then the hint counts what
is left:

```text
a yes waits until the end of the card has been on screen · 12 lines to go
```

On a command's card it says `the end of the command`. The count is left off
when the window has no room for it. Meanwhile the prompt and the key bar
leave out the letters that say yes, so `approve? [y/N/o(pen web)]` reads
`approve? [N/o(pen web)]`, and on a card that lists its answers the rows that
approve are drawn quiet. A yes sent early sends nothing: the hint says
`not sent · the end of the card has not been on screen yet`.

Saying no doesn't wait for the end: `N` refuses, and Esc leaves the card
waiting. Neither does `o`, on a card that offers it; after `o` the card starts
again at its first row. Only a card's [first
moment](#when-a-card-opens-while-you-type) takes no Enter or Esc. A card that
asks for the word `outside` holds that word back the same way, and any other
word still refuses at once. The read-first card below, and a card that wants
an answer rather than a yes, hold nothing back. In a very small window the yes
may never be taken: make the window larger. With `--inline` or `--accessible`
the card is drawn whole, and nothing is held.

A write camy.ai marks as one to an existing file Camy hasn't read draws the
read-first card instead, headed `Camy hasn't read <file>`. It shows only the file's path,
never the contents or a diff, and says
`The only copy is there — Camy reads it first and shows you the change. Nothing is overwritten blind.`
Its prompt is `r read it first · N leave it alone`: `r` sends Camy to read
the file first, and nothing is written from this card; `N`, and anything
else, `y` included, leaves the file alone.

A local edit, which changes part of an existing file, gets the same body:
the path, then the diff the edit would make against the copy on disk, under
the same cap. When that diff can't be computed, for example because a
search block no longer matches the file, the card says why where it can,
and shows the proposed search-and-replace blocks instead. A write or edit
to a file that runs on its own, such as a shell startup file, a git hook or
git config file, a CI workflow, `package.json`, or a `Makefile`, carries the
warning `this file runs on its own — read every line` under the path. So does
one whose path leads to such a file under another name.

A connector write draws as a box headed by the connection and what the tool
does, in plain words (`Linear · create issue`), with one row per value as
it will be sent. A value is shown whole, however long. When one arrives
ending in `…`, the box says it is cut short there and that
`camy approvals show ID --json` prints it whole, a queued write's box
included. camy draws a connector box only for an
approval camy.ai marks as a connector write. Every other approval,
including an email, a calendar write, or a payment, shows its arguments on
the plain card, each value whole. On either one, spaces and indentation are
kept as they are (a tab shows as four spaces), and a control or invisible
character in a value is spelled out.

What answers it depends on the kind:

| Kind | Prompt | What counts |
|---|---|---|
| Approval | `approve? [y/N/o(pen web)]` | `y`/`yes` approves; `o` prints a link to the checkpoint's chat at camy.ai, or to For You when it has no chat (a clickable hyperlink where the terminal supports one), and asks again; an answer with a space in it, such as a sentence, isn't taken as an answer, and the prompt asks again; anything else, including nothing typed, denies. |
| Approval, a local `run_command` card | `y run · N deny · a always · o web` | as above, plus `a` — see below. |
| Approval, a local command that would run outside the sandbox | `run it outside the sandbox? type outside to approve, anything else to refuse` | only `outside`, in any case, approves; `y`, `a`, and nothing typed refuse, and no `a` grant is offered. |
| Approval, a connector write | `approve? [y/N/a(lways for this tool)/o(pen web)]` | as above, plus `a`: it approves and tells Camy to stop asking before that tool runs in that connection, which you can undo in Connections. `a` is offered only where camy.ai accepts it: not on a destructive tool's card, where a typed `a` denies, and not on a write no chat drafted, such as a task's or a call's. |
| Question | `answer (empty rejects):` | anything typed answers; nothing typed rejects. |
| Choice | `pick (1 or 1,3) or type — empty rejects:` | a number or comma-separated numbers picks by position, and an option's id or label picks it too; other text is sent as free text; nothing typed rejects. A card takes several picks only when the question asks for several. The prompt offers only what the card takes: `pick (1)` on a card that takes one pick, and no `or type` on one that takes no free text. A number that isn't an option, two picks on a one-pick card, or text the card can't take is refused with the options listed, and the card asks again. |
| Form | one prompt per field, in order; a card that asks several questions at once is a form with one field per question | a required field re-prompts if left blank; an optional field may be left blank. A value the field can't take, such as a word in a number field (`nan` and `inf` included), prints why and asks for that field again. A field that takes one pick from its options lists them numbered (`pick 1-N`) and asks again for anything else; one that takes several picks or free text shows its options after the question and takes any text. A field that asks for a file is skipped: the terminal can't attach a file to a card. Each answer goes back to its own question. |

In the full-screen app and with `--inline`, a yes-or-no card reads two more
things without taking them as a no. A line that starts with `/` is a command:
one that only reads runs at once, any other is queued, and the card stays. A
word that looks like a mistyped yes, such as `yy` or `yep`, sends nothing:
`that is not a yes or a no, so nothing was sent. Type y or n, then press enter`.
On a card that lists its answers, a number that names no row sends nothing
either.

When camy.ai sends a question card with several questions, the command
line asks it one step at a time, each numbered (`1/4`), with two lines of
keys under the card. Enter sends your answer, and Enter alone takes Camy's pick, the
choice marked `· Camy's pick`; a number picks a choice; `0` is none of
these; `?` is I don't know; Ctrl-D closes the card and keeps the answers you
already gave, and is never a denial; Ctrl-C decides later and leaves the
card waiting. A key the card doesn't take is left out. A step with no pick
of Camy's waits for your answer.

A private step, such as a passport number, is never shown as you type it: the
full-screen app draws a dot for each character, and elsewhere nothing appears.
The answered card shows `hidden` in place of the number. When it is left
waiting, or there is no terminal to ask it on, camy points you at the command
that asks it again with your typing hidden, rather than at `camy approvals
answer`, which doesn't take a private number:

```text
still waiting — camy chat attach --chat <chat id> asks it again, with your typing hidden
```

Prompts read `/dev/tty` directly, never stdin — piping input at a
[`camy chat`](reference/camy_chat.md) turn (`echo y | camy chat "..."`) can
never answer a checkpoint, by design. Anything typed before such a prompt
appears is discarded, so only keys you press once you can see the card answer
it; the full-screen app has [its own rules](#when-a-card-opens-while-you-type)
for that. Every piece of server text shown on a card — the summary, choice
labels, field descriptions — is sanitized before it reaches your terminal.

When the card is settled somewhere else while its prompt is up, on the web,
in the app, or in another terminal, the prompt closes on its own, says how in
one line, and the turn goes on with what that decision started. The line is
`approved elsewhere`, `rejected elsewhere`, `answered elsewhere`, or
`cancelled elsewhere`; for a card whose time ran out it is
`ap_789a expired before anyone answered — nothing ran`.

Your answer is judged by what camy.ai says came of it. The `✓` line appears
only for an answer camy.ai took, and says `— the turn resumes` only when a
paused turn does. When the checkpoint was settled somewhere else just as
you answered, for example approved on the web as you typed `n`, camy
prints camy.ai's account instead and the turn keeps streaming:

```text
too late — it was already approved and is running; your denial changed nothing
```

When the connection drops as you answer and camy.ai never got your answer,
the card is drawn again under
`your answer did not reach camy.ai. Here is the card again.` camy doesn't send
the earlier answer by itself. When the answer couldn't be sent at all, camy
says `your answer did not reach camy.ai`, the card keeps waiting, and a
one-shot `camy chat` exits 1.

### When a card opens while you type

In the full-screen app and with `--inline`, a card can arrive while your hands
are on something else. It doesn't take those keys as its answer:

- With a message in the box, your keys stay with the message, and Enter
  queues it. The hint reads
  `you are still typing a message. Press tab to answer the card above`. Tab
  gives the keys to the card, and the message stays in the box.
- For its first moment, a card takes no Enter and no Esc: `enter came too soon, so nothing was sent. Wait a second, then press it again`.
  Letters you type in that moment go into the box as a message, except on a
  card that asks for a private number.
- A key meant for a list or pane the card replaced isn't used, and the hint
  says so. Enter then does nothing on that card until you choose a row or type
  an answer.
- When a card closes while you are answering it, what you typed goes to the
  box, and Enter asks before it sends it:
  `not sent: that card had closed. Press enter again to send this as a message`.
  A private number never goes to the box.

A card you open yourself from `/approvals` starts with an empty answer line,
and the Enter that opened it doesn't answer it.

### `a` on a local command card

`a` approves the checkpoint and grants this exact command for this project,
in the folder the command runs in, and records a dated family grant beside
it for commands of the same shape — see [Trust](local-bridge.md#trust). The
grant is saved once camy.ai accepts the approval; an approval camy.ai refuses
saves nothing. When a card says a command you trusted needs a yes again, `y`
is enough to trust it again; a grant for commands of the same shape needs `a`.

`a` is offered only when the command isn't destructive or content-unvetted,
and camy can tell which files decide what it does. Where it isn't offered,
`a` is not a no-op:

- On a destructive command it denies the checkpoint outright.
- On a command that would run outside the sandbox it refuses, like any
  answer other than `outside`.
- On a content-unvetted one — a script run through an interpreter — or one
  where camy can't tell which files decide what it does, it approves this one
  run without granting anything.
- On a connector write it does what the connector row above says.
- On any other card that isn't a local `run_command`, it falls through to
  the same web-link-and-reprompt as `o`.

### The build-grant offer

Some cards carry an extra block: an offer for a standing build grant, a
single acceptance that would cover every further action in a class of
tools for the rest of the build, with no card for any of them. When a card
carries one, it lists exactly what's on offer:

- which actions the grant would cover, named tool by tool
- which read-only checks never need approval either way, grant or no grant
- that anything else — publishing, deploying, deleting a file, paying —
  still gets its own card regardless

Answering from the CLI never grants the standing authorization: `y` here
approves only the one action in front of you. The standing grant is offered
only on Camy's own approval card, in Camy's app or at camy.ai, not on any
card camy draws in your terminal.

## Headless behavior

Outside a real interactive session a checkpoint is never prompted: it's left
pending, and the command that hit it fails closed. That covers `--no-input`,
machine mode (`--json`/`--jq`/`--template`, even on a real TTY), and a
process with no controlling terminal. Under `--no-input` or with no
controlling terminal, a local command that would run without asking at a
terminal, a verified read or one this project trusts, runs without asking
too instead of stopping the turn.
A command camy.ai treats as a read but this computer won't run without
asking, for example one that reaches outside the project or the first `aws`
read in a chat, gets an ordinary approval card on camy.ai when there is no
terminal to ask on, instead of a refusal;
[Approved elsewhere](#approved-elsewhere) says where it runs once approved.
Approving the command doesn't lift the sandbox, which can still refuse a
read outside the project; see
[What a command can read](local-bridge.md#what-a-command-can-read).

```bash
camy --no-input chat "clean up the build directory"
```

That exits **4**, with the checkpoint id on stderr in human mode and in the
`checkpoint_id` field of the JSON error object in machine mode. This is not
a failure in the ordinary sense — it's the documented way a risky action
defers to a human. Clear it out of band:

```bash
camy approvals approve <checkpoint id>
```

Add `--wait` to see the full turn finish in the same process instead of just
clearing the checkpoint:

```bash
camy approvals approve <checkpoint id> --wait
```

A question is answered, never approved, so a turn that stops on one points
you at `answer` instead, in its human message and in the JSON error's
`message` and `hint`:

```text
checkpoint <id> is a question — it's answered, never approved:
  camy approvals answer <id> "…"
```

A temporary chat (`--temp`) can never hold an approval at all. Hitting a
checkpoint there still exits 4, but with no checkpoint id, since a temp chat
has nothing for `camy approvals` to attach to later.

## Timeouts

Every checkpoint prompt — the single-line approval/question/choice line and
each form field — waits **120 seconds** on `/dev/tty`. A timeout is not a
decision: it leaves the checkpoint pending, never an implicit approve and
never an implicit deny. No flag turns this wait into an approval, and there
is none that approves everything automatically.

## Approved elsewhere

A checkpoint that pauses a local action — a command, file write, or file
edit on your machine — can only actually run on a machine that itself witnessed the
approval. That's true even when the checkpoint is cleared somewhere else:

- Approving or answering a local checkpoint with `camy approvals` and no
  `--wait` clears the checkpoint, but nothing executes in that one-shot
  process. It prints a note that the command runs in your other open camy
  session instead — the camy app, meaning `camy` with no arguments for the
  full-screen surface or `camy --inline` for the classic scrollback one —
  wherever that session's socket is still live. Add `--wait` to run it right
  there instead.
- An approval made from the web or from a different device works the same
  way: it clears the checkpoint, but a local command, write, or edit still
  needs a live camy session on the machine it targets.
- When the camy app picks the resumed turn back up, it shows the card again
  — "not approved on this screen · run it here?" — rather than executing
  silently. A command confirmed there runs inside the sandbox, whatever
  the original card asked for.
  Only a session that itself witnessed a decision (a keystroke on a card, a
  trusted auto-run, a read-only command the CLI verified itself,
  `approve --wait`, or a live re-confirm like this one) is allowed to run a
  local command, write, or edit, so you confirm it once more, there.
- Any other session — the REPL,
  [`camy chat attach`](reference/camy_chat_attach.md), a one-shot
  `camy chat`, or anything headless — has no way to draw that
  re-confirmation, so it refuses the call outright and says so.

This is deliberate: a server telling a CLI process to execute something is
never enough on its own.

## `--json` output

### `camy approvals --json`

A JSON array, one object per pending checkpoint or other decision, with
repeats never collapsed. The shape is deliberately scrubbed — it drops the
server's internal replay data — and carries these fields:

```json
{
  "checkpoint_id": "...",
  "family": "checkpoint",
  "subject_id": "...",
  "chat_id": "...",
  "kind": "approval",
  "tool_name": "local__run_command",
  "prompt": "...",
  "parameters": {"argv": ["npm", "test"], "cwd": "."},
  "status": "pending",
  "created_at": "2026-09-03T12:00:00Z",
  "expires_at": "2026-09-03T12:05:00Z"
}
```

`parameters` holds the checkpoint's tool arguments. For a local command that
includes its `argv` and `cwd`; for other kinds, such as connector writes, it
is the checkpoint's own argument envelope. A checkpoint's `family` is
`"checkpoint"` and its `subject_id` is its `checkpoint_id`. A row that is a
different kind of decision carries its own `family` and `subject_id`, an empty
`checkpoint_id`, and null `chat_id`, `tool_name`, `parameters`, `status` and
`created_at`; `kind`, `prompt` and `expires_at` are filled from the decision.
The checkpoint verbs can't act on it, so filter on `family` before piping
`checkpoint_id` into `approve`.

A row also carries `action_version` when the request has one: the version
of the request the row shows. Reading the list with `--json` counts as being
shown it, so a following `approve` or `deny` acts only on that version, as
[Deciding](#deciding) describes.

`status` is `pending` for a checkpoint still waiting on you, or `executing`
for an approval already given whose tool is still running; the human list
leaves executing rows out. A checkout hold's row also carries `merchant` and
`amount` when camy.ai sends them, and no other row has either key:

```json
{
  "merchant": "Acme (acme.example)",
  "amount": {"value": "49.99", "currency": "USD"}
}
```

### `camy approvals show ID --json`

The list's shape for that one checkpoint, plus, when camy.ai sends them,
the fields you need to answer it: `message_id`, `description`,
`risk_level`, `choices`, `input_schema`, `answer_text`,
`selected_choice_ids`, `presentation`, `priority`, `pages`, `updated_at`,
and `queued_behind_pending`. It never prints camy.ai's raw record.

### `approve` / `deny` / `answer --json` (without `--wait`)

```bash
camy approvals approve a1b2c3d4 --json
```

```json
{"ok": true, "checkpoint_id": "a1b2c3d4...", "action": "approve", "runs_locally": true}
```

`deny` omits `runs_locally` — there's nothing to run — and reports
`"action": "reject"`, the wire word for a denial, not `deny`. `runs_locally`
is true only for a local (`local__`) checkpoint: it is the field a script
checks to decide whether it also needs `--wait`, or a run on the machine
that holds the session, to see the command actually execute. The object
also carries `resume_state` and camy.ai's `message` whenever camy.ai reports
one: `"pending"` when the turn is resuming, `"unconfirmed"` when the
response was recorded but the turn couldn't be restarted. Only
`"unconfirmed"` prints the warning on stderr in human mode.

When camy.ai reports them, the object also carries `status`, the state camy.ai
settled the checkpoint in, and `resumed`, whether a paused turn continues;
`resumed` is false for a decision that continues no turn, such as a write a
task or a call queued. `already_resolved: true` means another surface had
decided it first.

With two or more ids, `approve`, `deny`, and `show` print an array instead,
one object per id, each with the `ref` you typed, the full `id` when it
resolved, `ok`, and `error` when that id failed.

### `--wait --json`

With `--wait`, the resumed turn streams as NDJSON, in the same event shapes
any `camy chat` / `camy chat attach --json` stream uses. When the turn
streams here, that stream is the whole output.

When the resumed turn's reply is stored but its stream never reaches this
process, `--wait` ends the output the way the stream would have: a `final`
event with the reply's text, then a `done` event, and exits 0:

```json
{"type": "done", "chat_id": "...", "message_id": "...", "checkpoint_id": "a1b2c3d4..."}
```

If instead the CLI finds the chat idle and the checkpoint resolved somewhere
else, it prints one extra object, on a single line so the whole output stays
NDJSON, and stops. A completed checkpoint prints this — `ran_elsewhere` is
always true on this path:

```json
{"type": "done", "chat_id": "...", "checkpoint_id": "a1b2c3d4...", "ran_elsewhere": true}
```

Any other terminal outcome prints this instead:

```json
{"type": "error", "code": "checkpoint_rejected", "chat_id": "...", "checkpoint_id": "a1b2c3d4...", "message": "..."}
```

`code` is `checkpoint_` followed by the outcome: `failed`, `rejected`,
`expired`, or `cancelled`. `checkpoint_uncorrelated` is a fifth code in the
same object shape, but it isn't an outcome — it means `--wait` gave up
without ever being able to tell which result, if any, was this approval's.

An approval that continues no paused turn prints one object and stops,
without attaching:

```json
{"type": "done", "checkpoint_id": "a1b2c3d4...", "status": "approved", "resumed": false}
```

### The `checkpoint` event

When a turn under `--json` pauses on a checkpoint, in a
[`camy chat`](reference/camy_chat.md) turn or one that `--wait` streams, the
`checkpoint` event carries what a script needs to decide without a second
`camy approvals show`:

```json
{"type": "checkpoint", "id": "...", "kind": "approval", "summary": "...", "tool_name": "vm_exec", "risk_level": "high", "prompt": "...", "description": "Run: npm test", "expires_at": "2026-09-26T17:33:51Z"}
```

Every key above is always present, as a string that may be empty.
`description` is the command or the arguments you'd be approving. Where it
lists arguments, a value longer than 600 characters is cut and ends
`… (+N chars)`; `camy approvals show ID --json` has it whole. A choice
checkpoint adds `choices` (`[{id, label, description}]`), and a form adds
`fields` (`[{key, title, type, required}]`, with `description` and `enum`
when a field has them). Anything that looks like a secret is redacted from
the event's text.

A card camy.ai replays whose status is no longer `pending`, such as an
approval already given whose tool is still running, is never drawn and
never exits 4. The stream reports it once, and only for a card this process
didn't answer itself:

```json
{"type": "checkpoint_replayed", "id": "...", "status": "executing"}
```

`executing` means the tool hasn't finished; attach again for its outcome.

## See also

- [The local bridge](local-bridge.md) — what a local
  `run_command`/`write_file`/`edit_file` checkpoint actually authorizes, trust grants, and the destructive floor
- [Exit codes](exit-codes.md) — the full frozen table, including 4 and 8
- [Chat](chat.md) — where a live checkpoint card is drawn mid-turn
- [Scripting with camy](scripting.md) — the stdout/stderr and `--json`
  contract this document assumes
