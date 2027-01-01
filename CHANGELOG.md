# Changelog

All notable changes to the camy CLI are recorded here.

Versions follow [Semantic Versioning](https://semver.org/). The public API is
the `--json` output shapes and the [exit-code table](docs/exit-codes.md); a
change to either that is not backward compatible bumps the major version.

Each GitHub Release on this repository carries the same notes as its section
below, plus the signed checksums for that version.

## 1.0.9 — 2027-01-01

**Downloads:** `curl -fsSL https://camy.ai/cli/install.sh | sh` · `brew tap
trycamy/tap && brew install camy` · `npm install -g @camy/cli` · `uv tool
install camy` · Camy for Mac: `Camy_1.0.9_darwin.zip` among the release's
assets. See [Installation](docs/installation.md).

A new sign-in from the terminal now gives a key that reads and chats. The
first time a command needs more, such as sending mail, camy asks you in your
browser, once for each permission. A folder you give a linked computer now
waits until someone at that computer says yes, and the folders you gave before
wait too: run `camy device` there once after you update. In the full-screen
app, a tall approval card takes a yes only after you have seen its end, and a
card that opens while you type no longer takes your keys.

If you script camy, check three things first: `camy calls --json` and `camy
runs --json` now print an array, a no to most `[y/N]` questions exits 8, and
the key from a new sign-in can't send or change things until it has the
permission. The rest is under Compatibility.

**Compatibility**

Linked computers

- **If you have a linked computer, run `camy device` in a terminal on it after
  you update.** Every folder and permission you gave it before (a grant) now
  waits for a yes there, and Camy can't use one until you answer, from the
  next time the background agent starts. On each card, `y` allows it, `n`
  removes it, and Enter leaves it waiting. New grants wait the same way. No
  flag answers for you. A yes covers what its card said; camy asks again if
  the grant later gets wider. See [Say yes to a grant on this
  Mac](docs/device.md#say-yes-to-a-grant-on-this-mac).
- `camy device` on its own now asks about the grants that wait (was: always
  printed help). With none waiting it prints help as before. It exits 2 when
  grants wait and it can't ask: with no terminal, or with `--json`, `--jq`,
  `--template` or `--no-input`.
- `camy device scope add` now draws that card and asks. With `--no-input` or
  no terminal it adds the grant and says it is waiting, and with `--json` the
  grant it prints has `"waiting": true`. These exit 0 once the grant is added,
  so a script that counts on the folder needs a person to run `camy device`
  once. With a key from a new sign-in, adding or removing a grant needs a
  permission first: a terminal asks in your browser, and a script is refused
  with exit 3. See [Grant and remove
  scopes](docs/device.md#grant-and-remove-scopes).
- `camy device status --json` and `camy device scope list --json` now include
  the grants that wait, each with `"waiting": true`. Skip those rows if you
  read the list as what Camy can touch.
- When you link a computer as you sign in and say yes to its first folder,
  camy now asks once more in your browser, because the new key needs a
  permission to add it. That yes also counts as this computer's.

Sign-in and keys

- `camy auth login` now gives this terminal a key that reads and chats, with
  fewer permissions (scopes) than before. Updating changes no key: the one you
  have keeps its permissions and can still send, change and run things without
  asking. Run `camy auth login` to swap it for the narrower one. If a script
  uses this terminal's stored key, sign in with the permissions it needs, such
  as `camy auth login --scopes +mail:write`, or its commands will be refused
  with exit 3 (255 for `camy vm exec`). `camy keys` needs a permission too,
  although it only lists. Keys from `CAMY_API_KEY` or `--with-key` don't
  change. See [Scopes](docs/authentication.md#scopes).
- The words for a key that lacks a permission changed (was: `this key lacks a
  required scope`). They now say what the key can do and what is needed, such
  as `this key can read and chat — sending mail needs mail:write`. The exit
  code is still 3, and the `--json` error `code` is still `auth`.
- `camy auth login --scopes +x,-y` now starts from the permissions this
  terminal already has (was: from the default set), so one you added earlier
  stays. `camy auth login --code` now also gives the narrower key. See
  [Signing in again](docs/authentication.md#signing-in-again).
- `camy auth status` and `camy doctor` now say what a new sign-in's key can do
  in words, such as `reads and chats` (was: a count of scopes). A key from
  before still shows its count, with a line that says it can write without
  asking. In `camy auth status`, `source:` reads `OS keychain`, `a private
  file` or `CAMY_API_KEY` (was: `profile <name>` or `env`). In `--json`,
  `missing_scopes` lists `workspace:exec`, the permission to run commands on
  your cloud computer, for a key from a plain sign-in. That is normal.
- `camy vm shell` may now ask for a code from your authenticator or your email
  before it opens. If the connection of such a shell drops, run it again; it
  doesn't reconnect. With `--no-input` it exits 3 when a code is needed. See
  [`camy vm shell`](docs/workspace.md#camy-vm-shell).
- `camy keys` now leaves expired keys out of its list and counts them, as in
  `3 keys · 9 expired not shown`; `camy keys --all` lists them. `--json` still
  has every key.

`--json` output

- `camy calls --json` and `camy runs --json` now print an array of rows (was:
  one object with the rows under `items`). Read `.[]` in place of `.items[]`,
  or add `--raw` to get the object as before. The `search` commands under them
  are unchanged. See [Listings, single things, and
  ids](docs/scripting.md#listings-single-things-and-ids).
- `--json` output now has only the fields meant for scripts, and `--raw` the
  same (was: rows passed through field for field). Internal ids and server
  details are gone from `camy jobs`, `camy vm`, `camy status` and other
  listings; in `camy jobs`, read `status`. If a script reads a field that is
  now missing, see [Fields camy leaves
  out](docs/scripting.md#fields-camy-leaves-out).
- `camy chat --json` and `camy chat attach --json` events no longer carry
  internal measurements.
- `error` events in that stream have four new `code` values, each with exit 1:
  `delivery_unknown`, `no_answer`, `answer_cut_off` and `answer_parked`. See
  [NDJSON for streams](docs/scripting.md#ndjson-for-streams).
- `camy status --json` now prints `[]` for `approvals` or `jobs` when there
  are none, and `null` only when they couldn't be read (was: `null` could mean
  either).
- `camy canvas cat`, `camy uninstall` and the commands that open a link in
  your browser (`--web`, `camy canvas open`) now print JSON under `--json`
  (was: the file's bytes, plain lines, or the bare link).
- `camy jobs cancel` on a job that had already finished now says so and prints
  `"cancelled": false` with the job's `status` (was: always `"cancelled":
  true`). It still exits 0.
- `camy schedule`, its `--json` too, now also lists routines you made another
  way that run on a schedule. `camy schedule delete` exits 2 for one; `camy
  schedule pause` stops it.
- The `message` text inside a JSON error changed in places: `HTTP 422: …` is
  now `camy.ai couldn't do that: … (code 422)`. The fields, the `code` names
  and the exit numbers are the same.
- `camy config list --json` has one more row, `theme`, after `color`. The
  printed output of `camy config list`, `camy alias`, `camy profile`, `camy
  ledger` and `camy mode` is now indented by two spaces; `camy mode` prints
  its next steps on lines of their own, and an empty `camy ledger` says so on
  stdout (was: stderr). Use `--json` if a script reads these.

Exit codes

- Answering no when one of these commands asks `[y/N]` now exits 8 with
  `nothing done`, and the `--json` error `code` is `checkpoint_denied` (was:
  exit 2, `cancelled`): `camy jobs cancel`, `camy schedule delete`, `camy
  tasks rm`, `camy keys revoke` and `rotate`, the `camy canvas` commands that
  ask, `camy chats prune`, `camy device scope remove`, `camy feed act`, `camy
  inbox send`, `camy inbox reply --send`, `camy connectors remove` and `camy
  vm stop`. With nobody to ask and no `--force` it is still exit 2, and a no
  to `camy vm logout-everywhere` still exits 2. See [8 — checkpoint
  denied](docs/exit-codes.md#8--checkpoint-denied).
- A command whose output can't be written, as on a full disk, now exits 1 and
  says so on stderr (was: most exited 0). `| head` is still fine.
- An extra word after a command is now refused with exit 2 (was: ignored). For
  example, `camy chat attach ch_1234` joined your last chat, not `ch_1234`;
  use `camy chat attach --chat ch_1234`.
- `camy vm stop` now exits 7 with the reason when it couldn't stop your cloud
  computer, and says `already stopped` when it was (was: the same line and
  exit 0 either way). It no longer asks first when your cloud computer is
  stopped, starting, being set up or changing size. See [`camy vm
  stop`](docs/workspace.md#camy-vm-stop).
- `camy connectors remove` now asks `remove <name>? [y/N]` first (was: removed
  at once). `--force` skips the question; with `--no-input` or no terminal it
  exits 2.
- When an email needs you to press Send in the Camy app or at camy.ai, `camy
  inbox send` and `camy inbox reply --send` now exit 4 and say where (was:
  shown as a refusal). See [Sending new mail](docs/inbox.md#sending-new-mail).
- `camy inbox reply --send --at` is now refused with exit 3 before a reply is
  drafted: only the Camy app or camy.ai can schedule a reply (was: drafted
  first, then refused).
- An answer that was cut short is now followed to its end when it goes on. If
  the rest doesn't come, `camy chat` exits 1 and says how to get it (was: the
  cut answer could end the turn as if it were whole).
- `camy chat attach` now exits 8 only when your no ended the turn (was: also
  when the turn went on after it). For a full chat id that doesn't exist it
  exits 1 (was: `nothing running`, exit 0); a short id that matches no chat is
  still exit 2.
- A binary file piped into `camy chat` is now refused with exit 2 (was: sent
  as text with its bytes replaced). `camy chat --attach FILE` sends a file as
  it is.
- `camy connectors review` now exits 1 when it couldn't read all of the
  connection's tools (was: exit 0).
- `camy feed act` and `camy feed dismiss` now exit 1 when camy.ai did not
  carry the press out, such as a reject that lost to an approve on another
  screen (was: `✓`, exit 0).
- `camy doctor` now fails its `keychain` row, with exit 1, when the keychain
  doesn't answer (was: it waited). With `CAMY_API_KEY` set that is a warning,
  and the other checks go on. Its `terminal` row is a note, with `"note":
  true` in `--json` (was: a warning). See [Start with `camy
  doctor`](docs/troubleshooting.md#start-with-camy-doctor).
- When nothing could be read, `camy status` now exits with camy.ai's own
  error, such as 5 for a rate limit (was: `can't reach`, exit 1).
- `camy schedule pause`, `resume` and `delete` now exit 2 for the schedule
  that belongs to a job; use `camy jobs`. See [Pausing, resuming, and
  deleting](docs/automation.md#pausing-resuming-and-deleting).
- Refused with exit 2 where camy used to go on: `camy profile use` with a
  profile this computer doesn't have (sign in first with `camy auth login
  --profile NAME`), `camy connectors add` with the name of a built-in app such
  as `github`, `camy canvas sites rm` with a name you don't have, and `camy
  tasks add ""`.
- On a network that needs its own sign-in, such as hotel Wi-Fi, a change now
  exits 1 with `that reply didn't come from Camy` (was: could be reported as
  done).
- `camy config set`, `config unset`, `alias set` and `alias rm` now exit 2 for
  a typing mistake and 1 when the file can't be read or written (was: one code
  for both). An alias name with a space, and some profile names, are refused;
  if your profile's name is refused, sign in under a plain one with `camy auth
  login --profile NAME`.
- `-o -` on `camy download` and `camy canvas export` now prints the file to
  standard output, for a pipe or a file (was: saved a file named `-`). On a
  terminal, or with `--json`, it exits 2.

Commands Camy runs on your computer

- A saved "always allow" may ask once more after you update, and again when
  the files behind the command change; a yes keeps it. Some commands now have
  no "always" and ask every time, and `camy local trust add` exits 2 for them.
  See [Trust](docs/local-bridge.md#trust).
- Some git commands that read files now ask first. With `--no-input`, a read
  that asks stops the turn with exit 4. See [What the agent can
  touch](docs/local-bridge.md#what-the-agent-can-touch).
- One yes to `aws`, `gh` or `gcloud` reads now covers fewer commands; others
  ask each time.
- camy now checks commands started through a package runner, such as `npx`,
  more closely, so some are refused. See [The destructive-command
  guard](docs/local-bridge.md#the-destructive-command-guard).
- Some scripts that change a project's git setup now fail in the sandbox, and
  Camy can offer to run them outside. If `git push -u` says it couldn't save
  the upstream, run `git branch -u origin/<branch>` by itself. See [The
  boundary, and the
  sandbox](docs/local-bridge.md#the-boundary-and-the-sandbox).
- Only you can run `camy device` and the `camy local trust` commands that
  change what runs without asking.

The full-screen app

- On an approval card too tall for the screen, you can now say yes only after
  its last line has been on screen. The hint counts the lines left. `N` says
  no, and Esc leaves the card waiting, without reading to the end. See [The
  approval card](docs/approvals.md#the-approval-card).
- A card that opens while you are typing no longer takes your keys as its
  answer. Your keys stay with the message and Tab gives them to the card. A
  new card ignores Enter and Esc for a moment. See [When a card opens while
  you type](docs/approvals.md#when-a-card-opens-while-you-type).
- At a yes-or-no card, a line that starts with `/` is now a command: one that
  only reads runs at once, any other waits its turn, and the card stays. A
  mistyped yes such as `yy` sends nothing (was: both were taken as a no).

The installer and schedules

- The install script now stops, with nothing installed or replaced, on a Mac
  older than macOS 13, when the downloaded `camy` can't run on this computer,
  and when the install folder already holds a folder named `camy` (was: it
  installed anyway). See [The one-line
  installer](docs/installation.md#the-one-line-installer).
- A new schedule made without `--tz` now uses this computer's time zone when
  your account's is UTC, which is also what an account with none set says
  (was: UTC). If you want UTC, pass `--tz UTC`.

What camy sends

- While you link a computer, camy now tells camy.ai which of these folders
  exist in your home: Documents, Desktop, Developer, Projects, Code, Sites and
  iCloud Drive, so the approval page offers only those. It doesn't open or
  list them. A linked computer also tells camy.ai where your home folder is,
  as before, and now which of the folders you allowed, or of those seven when
  a grant names one, are missing. See [What this Mac tells Camy about its
  folders](docs/device.md#what-this-mac-tells-camy-about-its-folders).
- On macOS and Linux, camy's requests now include your system and processor
  type, such as `(macOS 27.0; arm64)`, so a security email can say which
  computer signed in. Signing in and linking send your computer's name, as
  before, and so does asking for a permission.

**New**

- At a terminal, a command that needs a permission your key lacks now asks for
  it in your browser and then carries on by itself. camy prints a code and a
  link, as sign-in does, and waits. When you allow it, the permission lasts as
  long as the key. If you turn it down the command exits 8, and if nobody
  answers in 10 minutes it exits 1 (`camy vm exec` exits 255 in both cases);
  nothing is sent either way. In the full-screen app, in a script, with
  `--json` or `--no-input`, and with a key from `CAMY_API_KEY` or
  `--with-key`, camy refuses the command and names the permission instead. See
  [When a command needs another
  permission](docs/authentication.md#when-a-command-needs-another-permission).
- `camy device resume` clears a `camy stop` on this computer, so Camy can run
  here again (was: only `camy device install` did, which needs Camy for Mac).
  It doesn't start the background agent by itself. `camy stop` and `camy
  device status` now say when a computer is stopped and name the command. See
  [Stop it now](docs/device.md#stop-it-now).
- `camy jobs resume ID` starts a stopped or paused job again. See [Cancelling
  and re-firing](docs/automation.md#cancelling-and-re-firing).
- camy now wears the theme you picked in the Camy app, your own accent color
  included. A change made there usually shows on the next command. `camy
  config set theme forest` keeps one named theme, and `camy config set theme
  app` follows the Camy app again. Green, amber, red and the approval card's
  gold never change. See [Themes](docs/terminal.md#themes).
- `camy update` can now say `can't confirm that's the newest release`, with
  the day the release channel last checked in, and `--json` gains
  `channel_current` and `channel_checked`. The update still goes ahead. See
  [Is this the newest
  release?](docs/verifying-releases.md#is-this-the-newest-release).
- `camy calls show ID` opens one call: who, when, how long, the summary and
  what was said. Each call in `camy calls` now has an id, and `--offset`
  reaches the later pages. See [Your call
  history](docs/chat.md#your-call-history).
- `-o` on `camy download` and `camy canvas export` now takes a folder, which
  gets the file under its own name.
- `camy inbox --more` shows the next page. `camy inbox snooze --until` and
  `camy inbox send --at` also take times in words, such as `tomorrow`, `mon
  9:00` or `jan 5 14:30`. See [Times for `--until` and
  `--at`](docs/inbox.md#times-for---until-and---at).
- On a feed card that asks a question, `camy feed show` now numbers the
  answers and `camy feed act ID 2` presses the second. See [Acting on a
  card](docs/inbox.md#acting-on-a-card).
- `camy legal` prints where the terms and the privacy policy are, and `camy
  local` on its own says what Camy may touch in this folder.
- On a linked computer, one line after a command says when grants are waiting
  for your OK there.

**Improvements**

- When the connection has dropped as you send a message, camy now notices,
  reconnects and picks up the answer, or sends the message again. If it can't,
  it exits 1 and says what it knows. After a reconnect, `camy chat attach` and
  the full-screen app show the rest of the answer, and `camy chat` stays for
  the reply that follows a card you answered. See [When the connection drops
  or camy.ai
  restarts](docs/chat.md#when-the-connection-drops-or-camyai-restarts).
- An answer to a card that never reached camy.ai draws the card again, and a
  card answered on your phone or the web now closes here with a line that says
  how.
- The full-screen app now opens at once and stays open without a connection. A
  message camy.ai did not take goes back to the box, Esc keeps your draft for
  ↑, and `/approvals` shows what each request asks.
- Approval cards now show more exactly what you are approving.
- The steps of a turn now read as words, such as `Searching your emails for
  “invoice”`. `--json` events keep the tool names.
- `camy inbox show` keeps an email's paragraphs and lists, and numbers its
  links under `LINKS` with the site each one goes to.
- When an email was archived, marked or restored in Camy only, camy now says
  that no mailbox was changed, and `--json` rows gain `provider_synced`.
- `camy vm status` shows the state and your plan's size, and `camy vm exec`
  says what starting a stopped cloud computer costs before it starts it.
- Changing a setting with `camy config set`, `camy profile use` or `camy alias
  set` now changes only that line, so your comments in `config.toml` stay.
  With a mistake in `config.toml`, `camy crisis`, `camy stop`, `camy help` and
  `camy config edit` now run, after a line that says so (was: every command
  stopped). See [Changing a setting keeps your
  comments](docs/configuration.md#changing-a-setting-keeps-your-comments).
- A bad `--jq` or `--template` is now refused before the command does
  anything.
- `camy update` now says why it stopped when the new version didn't pass its
  check, and whether your old version is back in place (was: exit 1 with no
  message).
- The install script now says when another `camy` still answers first on your
  `PATH`, and how to remove it, and on macOS with bash it no longer creates a
  `~/.bash_profile` that stops `~/.profile` from loading.
- `camy uninstall` now removes every profile's key when you say yes to
  removing config and state.
- A command Camy is running in the foreground on your computer now ends when
  you close the window or end camy. Background jobs go on.
- When you sign in with a different account from the one this computer is
  linked to, Camy can now work with your files and run commands in `camy chat`
  (was: it couldn't, and nothing said so).
- A light terminal on a Mac now gets the light colors without `--ground`.
- Some commands Camy refused by mistake now run.

**Security**

- Hardens what Camy may do on your computer and what camy prints. A few
  commands that ran on their own now ask first. Updating is recommended.

## 1.0.8 — 2026-12-23

**Downloads:** `curl -fsSL https://camy.ai/cli/install.sh | sh` · `brew tap
trycamy/tap && brew install camy` · `npm install -g @camy/cli` · Camy for Mac:
`Camy_1.0.8_darwin.zip` among the release's assets. See
[Installation](docs/installation.md).

Commands Camy runs on your computer can now read only your project, your
tools and system files, unless you allow more. `camy` also asks before it
uses a project's instructions file, before the first `aws`, `gh` or `gcloud`
read in a chat, and again when a trusted command's files change. It marks a
reply read once `camy` has shown it, and shows dots as you type a private
number in the full-screen app.

**Compatibility**

- A command Camy runs can now read only your project and the git repository
  it is in, temp and cache folders, your installed tools and system files
  (was: it could read almost any file you can). This is on by default on
  macOS, and on Linux where bubblewrap works; `camy --version` says whether
  it is on. Reading anything else, such as a file in `~/Downloads` or another
  project, fails with `Operation not permitted` on macOS; on Linux the file
  looks missing. To allow it for one command, approve the card in `camy` if
  Camy offers one. To allow it until camy exits, start camy with
  `--allow-read PATH`. A tool's saved sign-in, such as `~/.aws`, opens for a
  command line that runs that tool or one that works with it, not for a
  script that calls the tool; a card can offer it then. `--sandbox observe`
  turns off these limits and the write limits. See
  [What a command can read](docs/local-bridge.md#what-a-command-can-read).
- camy now asks before it sends a project's `AGENTS.md` or `CLAUDE.md` to
  Camy, and asks again when the file changes (was: sent with every chat,
  with a one-line notice). Your answer is kept for the project. With nobody
  to ask, as in CI or with `--no-input`, a file you haven't said yes to is
  left out and the command goes on; add `--project-instructions` or
  `CAMY_PROJECT_INSTRUCTIONS=1` to use it for that run without asking. See
  [Project instructions](docs/local-bridge.md#project-instructions).
- The first `aws`, `gh` or `gcloud` command that only reads now draws an
  approval card in each chat, unless a grant of yours covers the command. A
  yes in camy covers that tool's reads for the rest of the chat, up to 30
  days (was: these ran without asking). With `--no-input`, or with no
  terminal, the turn stops with exit 4, as it does for any approval. See
  [What the agent can touch](docs/local-bridge.md#what-the-agent-can-touch).
- An exact or `--prefix` "always allow" grant now holds only in its folder,
  and only while the files that decide what the command runs stay the same,
  such as `package.json` for `npm test`. When one changes, a card names the
  file. Each grant you already have counts for the project's top folder and
  asks once more there after you update; a yes keeps it. For another folder,
  press `a` there. Where camy can't tell which files decide, as with some
  `make`, `ruby`, `perl` and `node` commands, there is no "always": the
  command asks every time, and `camy local trust add` exits 2. See
  [Trust](docs/local-bridge.md#trust).
- A command that Camy starts in the background now always draws an approval
  card, a trusted or read-only one included. This shows with
  `--sandbox observe` or `off`, and on a computer that can't enforce the
  sandbox; under `enforce` such a command was already refused.
- In the full-screen app, an approval card too tall to fit above the prompt
  now scrolls in place; the wheel, Shift+↓ and PgDn read on (was: the card
  did not all fit on screen). On such a card for a command that runs on
  your computer, `y` and `a` are taken only once the last line of the
  command has been on screen; `N` and Esc work at any time. See
  [The approval card](docs/approvals.md#the-approval-card).
- A command running in the sandbox can no longer write to the project's
  `.git/hooks` or change macOS preferences. A command that installs a hook
  there now fails with `Operation not permitted` (macOS) or
  `Read-only file system` (Linux). When Camy offers to run it outside the
  sandbox, you can approve that, or run it yourself. See [The boundary, and
  the sandbox](docs/local-bridge.md#the-boundary-and-the-sandbox).
- `camy jobs show`, `camy jobs cancel` and `camy jobs run-now` now look
  through all your jobs for a short id (was: only your first 100; a job
  further down was not found), and exit 2 with `matches N jobs` when it fits
  more than one (was: when one of them was past your first 100 jobs, the
  command acted on the other). Pass more of the id, or the full id. See
  [One job in detail](docs/automation.md#one-job-in-detail).
- `camy doctor` no longer shows your key as rejected, or tells you to sign
  in again, after a server error or a rate limit. For a server error the
  `api` row fails with camy.ai's own message and the `auth` row reads
  `not checked — needs the api`; in `--json` the `auth` row then has `ok`
  true with `note` set, so read the `api` row too. A rate limit is a
  warning and exits 0 (was 1). See
  [Start with `camy doctor`](docs/troubleshooting.md#start-with-camy-doctor).
- `camy approvals answer` now exits 2, sending nothing, for a question that
  asks for a private number, because the answer would stay in your shell
  history. Use `camy chat attach`, which asks with your typing hidden.
- `camy update` and `camy uninstall` now exit 2 for a camy that pip, pipx or
  uv installed, and print that tool's own command; the update note names
  that command too (was: camy treated such an install as its own).
- An `--api-url` inside an alias now counts as a setting, not as something
  you typed. If you use such an alias with a key that was never tied to an
  address, such as one from `CAMY_API_KEY`, the command exits 2; type
  `--api-url` on the command itself instead. See
  [Aliases](docs/configuration.md#aliases).

**New**

- `--allow-read PATH`, which you can repeat, lets commands Camy runs also
  read a file or folder outside your project until camy exits.
  `CAMY_LOCAL_ALLOW_READ` does the same, with colons between paths. Neither
  opens your whole home folder, a sign-in folder such as `~/.ssh`, or a path
  that isn't there: the flag exits 2, and the variable skips that entry. See
  [What a command can read](docs/local-bridge.md#what-a-command-can-read).
- A reply you read in `camy` is now marked read, so your phone no longer
  alerts you for it. While it is open, `camy` (the full-screen app, and with
  `--inline` or `--accessible`) tells camy.ai that it is open, which chat a
  reply is being shown in, and how long ago you last typed or scrolled; it
  marks each reply read once it is shown. A one-shot `camy chat "…"`,
  `--temp` included, sends none of this. See
  [The full-screen app](docs/chat.md#the-full-screen-app).
- When Camy asks for a private number, such as a passport number, the
  full-screen app now draws a dot for each character you type, says the
  typing is hidden, and shows `hidden` in the answered card. See
  [The approval card](docs/approvals.md#the-approval-card).

**Improvements**

- `camy crisis` now prints its lines within about 10 seconds even when the
  system keychain does not answer, such as a locked keychain or an access
  prompt nobody answers (was: it printed nothing until the keychain
  answered).
- A chart that compares several series, such as stacked bars, grouped bars
  or several lines, now shows every series' numbers, each on its own line of
  bars and in its own table column (was: every figure drawn as 0).
- `camy inbox show` no longer shows the opening lines of an email as if they
  were Camy's summary of it. When Camy has no summary of its own, the summary
  line is left out.
- Some commands Camy refused by mistake now draw an approval card, such as
  `python3 -m pytest -c pytest.ini` and `node server.js -p 3000`, where the
  flag belongs to the script.
- A background command no longer loses part of its output while Camy reads a
  long log, and a finished one is no longer shown as still running.
- The install script now stops when `CAMY_VERSION` is not a version such as
  `1.0.7` (a leading `v` is fine), ends when you press Ctrl-C, leaves a
  `camy` it did not link in `/opt/homebrew/bin`, `/usr/local/bin` or `~/bin`
  where it is and names it (was: replaced it with a link), and no longer
  adds a second `PATH` line beside one that spells the folder another way.
  See [The one-line installer](docs/installation.md#the-one-line-installer).
- `camy connectors review` now prints each changed tool's own description
  under it, so you can read it before you approve. See
  [Review what changed](docs/connectors.md#review-what-changed).
- The card line `this file runs on its own — read every line` now also shows
  on writes to shell startup files, sign-in and scheduled items, editor
  tasks, build and CI files, and agent settings.

**Security**

- Hardens which commands Camy may run on your computer without asking and
  which it refuses, what a sandboxed command may read and write, how a linked
  computer applies your rules, and what approval cards and reply drafts
  show; more secrets are masked. A few commands that ran on their own now ask
  first. Updating is recommended.

## 1.0.7 — 2026-11-27

**Downloads:** `curl -fsSL https://camy.ai/cli/install.sh | sh` · `brew tap
trycamy/tap && brew install camy` · `npm install -g @camy/cli` · Camy for Mac:
`Camy_1.0.7_darwin.zip` among the release's assets. See
[Installation](docs/installation.md).

This update brings camy to FreeBSD and five more Linux chips, draws a QR code
at sign-in, makes exit codes and `camy api` more exact for scripts, steadies
approvals, the full-screen app and linked Macs, and hardens what Camy may run
on your computer.

**Compatibility**

- `camy api` now reads a request body from stdin only with `--input -`, and
  `--input FILE` sends a file (was: any waiting stdin became the body of a
  POST, PUT or PATCH). Add `--input -` to scripts that pipe a body in. A
  method other than GET, POST, PUT, PATCH or DELETE exits 2. See
  [`camy api`](docs/scripting.md#camy-api-the-escape-hatch).
- Exits 1 where a command that did not do its work exited 0:
  `camy canvas domain verify` until the record is seen,
  `camy integrations connect` when the wait runs out (Ctrl-C still exits 0),
  `camy canvas preview` when no browser can open, `camy canvas pull` when
  every file name was refused, and `camy feed act` on a card already decided
  elsewhere. Update scripts that test these. See
  [exit 1](docs/exit-codes.md#1--runtime-or-api-error).
- Exits 2, before anything is sent, for a flag value its help rules out (was
  accepted or ignored): a word not on the list for `--color`, for `--status`
  on `camy jobs` and `camy jobs search`, or for `camy inbox send --provider`;
  a `-L` below 1 on `camy inbox`, `camy chats` and `camy chats list`; and an
  inbox `--cursor` that isn't shaped like one camy.ai hands out. Fix the
  value in scripts that pass one. See
  [exit 2](docs/exit-codes.md#2--usage-error).
- A bare `camy calls` or `camy runs` now lists your calls or runs (was the
  help text, also under `--json`), and takes the same flags as its `search`.
  With `--json`, each prints camy.ai's own object, with the rows under
  `items`, not an array; read `.items`. See [Listings, single things, and
  ids](docs/scripting.md#listings-single-things-and-ids).
- `camy ledger` and `camy local trust list` now print their rows on stdout
  (was stderr), so `$(camy ledger)` and pipes capture them and `-q` no longer
  hides them; the header line stays on stderr. Update scripts that read the
  rows from stderr. See [Listings, single things, and
  ids](docs/scripting.md#listings-single-things-and-ids).
- `camy inbox reply <id> --send` with no `--body` or `--edit` now prints the
  draft and asks before it sends; without a terminal it exits 2 unless you
  add `--force`. Under `--json` the draft goes to stderr. See
  [Replying](docs/inbox.md#replying).
- `camy schedule create` now exits 2 for a list or range of days, such as
  `mon-fri 09:00` or `tue/thu 09:00`, and for a word that only starts like a
  day, such as `month 09:00` (was a weekly schedule on the first day named,
  exit 0). Full day names such as `Monday` still work. Check any schedule you
  created that way with `camy schedule`. See
  [Creating a schedule](docs/automation.md#creating-a-schedule).
- `camy connectors` commands that take a name, `review` included, now exit 2
  when two of your connections share it, and list each one's id (was the
  first one listed). In scripts, pass the id the message names, or one from
  `camy connectors list --json`. See [Check, pause, resume,
  remove](docs/connectors.md#check-pause-resume-remove).
- When AI processing is off for your account, a command camy.ai refuses for
  that reason now says `Turn on AI processing to use this.` and exits 1 (was
  `blocked at the edge or forbidden` or another message, and exit 7 for
  `camy connectors`). Update scripts that test `camy connectors` for 7. See
  [A server refusal](docs/troubleshooting.md#a-server-refusal-exit-1).
- A chat message refused because your key lacks a scope now exits 3 and names
  the scope (was exit 1, `camy.ai closed this connection`). Update scripts
  that test for 1, and add the scope with `camy auth login --scopes +<scope>`.
  See [exit 3](docs/exit-codes.md#3--auth).
- A mistyped `--sandbox` or `CAMY_LOCAL_SANDBOX` value now gets the default
  mode, as if no mode were set, and the warning names that mode (was
  `observe`). Check the spelling where you set it. See [The boundary, and the
  sandbox](docs/local-bridge.md#the-boundary-and-the-sandbox).

**New**

- camy now runs on FreeBSD (amd64 and arm64) and on Linux 386, 32-bit ARM,
  ppc64le, s390x and riscv64. The install script and the release channel
  carry these builds; Homebrew, npm and the GitHub Release carry macOS and
  Linux on amd64 and arm64, as before. On FreeBSD, Camy doesn't run commands
  on your computer yet, since camy has no OS sandbox there, unless you turn
  the sandbox off. See
  [Supported platforms](docs/installation.md#supported-platforms).
- `camy auth login` and `camy device enroll` now draw the sign-in link's QR
  code under the link, so you can open it with a phone. It is left out where
  it can't be drawn well, such as with `--accessible` or when stderr isn't a
  terminal; `--json` output is unchanged. See
  [Sign in](docs/quickstart.md#sign-in).
- `camy chats show` now draws the card a turn is still waiting on, and
  `camy chats export` ends on that card's sentence, so the transcript says
  when Camy is waiting for you.
- `camy feed show` now prints the draft Camy will send, with who it goes to
  and its subject, and `camy feed act <id> edit` rewrites its words with
  `--body` or `--edit`; a draft that changed since it was shown exits 4.
  Sending stays in the Camy app or at camy.ai. See
  [Reading a card](docs/inbox.md#reading-a-card).
- A write to an existing file Camy hasn't read now shows the read-first card:
  `r` has Camy read the file and show you the change, and any other answer
  leaves the file alone, so nothing is overwritten blind. See
  [The approval card](docs/approvals.md#the-approval-card).
- When camy.ai sends a card with several questions, camy now numbers each
  step and shows its keys under it: Enter alone takes Camy's pick, a number
  picks a choice, `0` is none of these and `?` is I don't know where the card
  offers them, Ctrl-D closes the card and keeps your answers, and Ctrl-C
  leaves it waiting. A private step is typed with nothing shown on screen.
  See [The approval card](docs/approvals.md#the-approval-card).
- `camy uninstall` on a linked Mac now asks whether to remove the link too; a
  yes stops the Mac's background agent, removes the Mac's keys and revokes
  the link. With `--no-input` it asks nothing and leaves the link. See
  [Uninstalling](docs/installation.md#uninstalling).
- `camy auth login` now also asks for `capture:read`, the scope for reading
  your captures. A key from an earlier sign-in keeps its scopes; run
  `camy auth login` again to add this one. See
  [Scopes](docs/authentication.md#scopes).

**Improvements**

- `camy approvals approve --wait` keeps waiting, up to ten minutes, while an
  approved cloud step is still running, instead of giving up after two
  minutes. See
  [Streaming with --wait](docs/approvals.md#streaming-with---wait).
- The `a` key (Always allow) on a connector write card is now offered only
  where camy.ai accepts it.
- A card to edit a `~/` file on a linked Mac now shows the change, not
  `does not exist`.
- A read-only command this computer holds back when there is no terminal to
  ask on now gets an approval card on camy.ai, instead of a refusal nobody
  could approve.
- A command approved in the Camy app or on the web with a wider sandbox is no
  longer refused on this computer; it runs inside the usual sandbox, without
  the wider access. See
  [Approved elsewhere](docs/approvals.md#approved-elsewhere).
- An approval card's labels, such as costs money or leaves camy, now match
  whole words of the tool's name, so a tool like `payload_read` is no longer
  labelled as costing money, or `postgres_query` as leaving camy.
- `camy auth login --code` now asks for the proof your account has: your
  password, an authenticator or backup code, or, for an account with neither,
  a code by email; an account that signs in with a passkey is pointed to
  `camy auth login`. A `--code` sign-in no longer replaces the key of another
  computer with the same name.
- A `CAMY_API_KEY` that camy.ai refuses now says so, instead of
  `not signed in`, and a `--profile`, `CAMY_PROFILE` or `default_profile`
  this computer doesn't have says `no profile named "<name>"`; both exit 3.
- A yes/no form field takes `y`, `yes`, `true`, `n`, `no` and `false`, and
  asks again for anything else.
- Steadies the full-screen app: closing `/approvals` or `/chats` mid-turn
  returns to the turn, and a list that loads late no longer hides a live
  approval card; Esc early in a new turn stops that turn; Enter in `/queue`
  no longer crashes the app, and held messages stay with their own chat; a
  second message sent while the first is still going out survives closing
  `/plan` or `/queue`; a finished turn no longer shows as busy.
- In the full-screen app, approving another chat's local action now says to
  open that chat, instead of switching chats mid-turn, and quitting after a
  reconnect now stops the long-running commands the app started.
- The local bridge comes back after a reconnect that happens while an
  approval card is waiting, instead of answering `local bridge not active`
  until the next one, and a local command running between turns can no
  longer crash camy when a new turn starts.
- In `camy chat`, an empty list in a reply now prints one line, such as
  `Search Results · no emails`.
- `camy chat --temp` can now answer a question card at a terminal, so the
  turn goes on, and a `--temp` chat no longer shows up beside your saved
  chats on another device.
- `camy inbox` now labels each row with camy.ai's own verdict, so in
  `--needs-you` your own reply no longer reads `needs you`.
- `camy schedule` works on a machine with no time zone files, such as a slim
  container, and says on stderr when some schedules couldn't be read (still
  exit 0, `--json` unchanged).
- A `camy schedule create`, `camy tasks add` or `camy inbox reply --send`
  that fails mid-way now says it may already have gone through, so you can
  check before you retry.
- A command Camy runs on your computer now takes an empty argument, as in
  `sed -i ''` or `git commit -m ''`, and a timeout or cancel stops every
  process the command started.
- A command with a `case` pattern such as `*.txt)` is no longer refused as
  unreadable, and listing a folder with a malformed pattern, such as `[`, is
  refused instead of showing no files.
- `camy connectors review` counts only the tools that changed.
- `camy canvas pull` refuses clashing names with exit 2, even with `--force`,
  before it writes anything, and an interrupted `camy canvas export` leaves
  no partial file.
- Steadies linked Macs: `camy device enroll` stops as soon as camy.ai says
  its code is gone, instead of waiting eleven minutes, and
  `camy device forget` now says so and exits 1 when it can't remove the Mac's
  key, and can be run again. See [Take it back](docs/device.md#take-it-back).
- A linked Mac's background agent no longer takes an exported `CAMY_API_KEY`
  as a revoked link, and keeps logging after a failed write.
- Keys typed while `camy vm shell` reconnects are dropped, not run in the new
  shell, and very large numbers keep every digit in `--json`.
- `camy update` and `camy uninstall` refuse the camy inside the Camy app with
  exit 2 and say how to update or remove the app. `sudo camy update` no
  longer leaves files you can't replace, and nothing prints an update note
  after `camy uninstall`. See
  [Camy for Mac](docs/installation.md#camy-for-mac).
- The install script now adds camy to your `PATH` when your shell file only
  mentions the folder in a comment.

**Security**

- Hardens which commands Camy may run on your computer and what they can
  read, the sandbox on macOS and Linux, how camy protects your keys, what
  approval cards, the ledger and camy's output show, and the install script;
  more secrets are masked. A few commands that ran once you approved them are
  now refused. Updating is recommended.

## 1.0.6 — 2026-11-07

**Downloads:** `curl -fsSL https://camy.ai/cli/install.sh | sh` · `brew tap
trycamy/tap && brew install camy` · `npm install -g @camy/cli` · Camy for Mac:
`Camy_1.0.6_darwin.zip` among the release's assets. See
[Installation](docs/installation.md).

This update has approvals act exactly on what you were shown, makes exit codes
and `--json` output more exact for scripts, steadies chats, the full-screen
app and the local bridge, adds crisis lines and the legal notice to the
terminal, and hardens the local bridge and sign-in.

**Compatibility**

- `camy auth login` now asks for every scope camy's commands need, including
  the one that lets this terminal offer its local tools. A key from an earlier
  sign-in keeps its old scopes, so run `camy auth login` again after updating
  to keep every command working; local tools keep working with an older key.
  See [Scopes](docs/authentication.md#scopes).
- `api_url`, `--api-url` and `CAMY_API_URL` now take only an `https://`
  address, or `http://` for a local one such as `localhost`; anything else
  exits 2, or is ignored with a warning when it comes from your config. If
  your config or a profile sets `api_url` to an address other than
  `https://api.camy.ai` or a local one, run `camy auth login --api-url <url>`
  after updating, since commands exit 2 until you do; with `CAMY_API_KEY`,
  pass `--api-url` or set `CAMY_API_URL` on each command instead. See [Where
  your key is sent](docs/configuration.md#where-your-key-is-sent).
- Exits 2, a usage error, for a malformed `--api-url` or `CAMY_API_URL` (was
  1), for `camy help` on an unknown topic (was 0), and for a chat or schedule
  id that matches none of yours (was 1). Update scripts that test the old
  codes. See [exit 2](docs/exit-codes.md#2--usage-error).
- Exits 7, unavailable, for `camy calls search`, `camy runs search`, `camy
  jobs search` and linking a computer before that is on for your account (was
  1), and for a device command on a Mac that isn't linked (was 2). See [exit
  7](docs/exit-codes.md#7--unavailable).
- Exits 3 for an action camy.ai takes only from your signed-in Camy app or
  browser, such as `camy sweep set auto`, with a hint to do it there (was 1,
  or 6 for billing). `camy vm resize` now stops this way at once, before it
  asks anything, `--force` included; its help and `camy vm provision`'s now
  say they are refused here. Move a scripted resize or provision to the Camy
  app or camy.ai. See [Only in the Camy app or at
  camy.ai](docs/troubleshooting.md#only-in-the-camy-app-or-at-camyai-exit-3).
- Gives account refusals their own codes: an account scheduled for deletion
  exits 3 (was 1) and names the date and how to cancel, one waiting for your
  month and year of birth exits 2 and links where to answer, one closed
  because Camy is only for adults exits 3, and an age check camy.ai can't make
  just now exits 7. See [Account
  refusals](docs/troubleshooting.md#account-refusals-exit-3) and [Usage
  errors](docs/troubleshooting.md#usage-errors-exit-2).
- Reports three outcomes that used to exit 0: `camy approvals approve` on a
  checkpoint that already ran says `too late` and exits 1; a `camy feed act
  <id> approve` that camy.ai didn't carry out exits 4 when camy.ai holds it
  for another check, or 1 when it failed, expired or was stopped; and `camy
  auth logout` exits 1, and says so, when the keychain keeps your key (`camy
  uninstall` now says so too). See [Deciding](docs/approvals.md#deciding) and
  [Acting on a card](docs/inbox.md#acting-on-a-card).
- `camy api` now returns an answer up to 50 MB whole and exits 1 past that,
  instead of printing the first 10 MB as text with exit 0. On any command, a
  camy.ai answer cut off mid-way now fails as a connection error (exit 1) that
  may have gone through, never as an empty success. See [exit
  1](docs/exit-codes.md#1--runtime-or-api-error).
- `camy connectors review` with no terminal now approves only with `--yes` or
  `--force`, and otherwise exits 2; a script that piped `y` into it needs
  `--yes` now. See [Review what
  changed](docs/connectors.md#review-what-changed).
- `camy schedule create` now refuses a time it can't read whole, such as
  `9:00pm`, with exit 2, instead of scheduling 09:00 and exiting 0; write
  `21:00`. See [Creating a schedule](docs/automation.md#creating-a-schedule).
- `camy tasks add --due` now reads a time with no offset as this computer's
  local time, and a bare date as local midnight, instead of as UTC; add an
  offset or `Z` to send a UTC time. See [Tasks](docs/automation.md#tasks).
- Fixes `--json` shapes; update scripts that read the old ones. `camy config
  get --json` now prints `{"key", "value", "origin"}` instead of the bare
  value, so read `.value`; `camy keys list --json` rows use `created_at` and
  `last_used_at` in place of `createdAt` and `lastUsedAt`; and `camy ledger
  --json`, `camy alias --json` and `camy local trust list --json` print `[]`
  or `{}` for an empty list instead of `null`. See [`--json` and machine
  mode](docs/scripting.md#--json-and-machine-mode).
- `camy status --json`, `camy approvals show --json` and `camy auth status
  --json` now print only their documented fields; for your workspace's full
  record, use `camy vm status --json`. See [Listings, single things, and
  ids](docs/scripting.md#listings-single-things-and-ids).
- camy now stops with exit 1 when `HOME` isn't an absolute path, or when
  `--profile` or `CAMY_PROFILE` isn't a plain name (letters, digits, `.`, `_`,
  `-`); a `default_profile` in your config that isn't one is ignored, with a
  note. See [exit 1](docs/exit-codes.md#1--runtime-or-api-error).
- `editor` and `pager` in `config.toml` must now be a program name or an
  absolute path followed by plain arguments: `camy config set` refuses
  anything else, and a value already there is ignored, with a note each time
  camy runs. Set a plain command, such as `camy config set editor "code
  --wait"`. See [config.toml](docs/configuration.md#configtoml).
- The install script now requires `minisign` and won't install a release whose
  signature it can't check: install minisign first, CI included, or set
  `CAMY_REQUIRE_SIGNATURE=0` to skip the check. `CAMY_DL_BASE` must be an
  `https://` address (`http://` only for a local one), and `CAMY_INSTALL_DIR`
  an absolute path. Homebrew, npm and `camy update` are unaffected. See
  [Environment variables](docs/installation.md#environment-variables).
- On Linux, a sandboxed command now has no network unless it is a tool that
  fetches code or packages or connects to another machine (`git`, `npm`,
  `pip`, `curl`, `ssh` and the like); one started through a wrapper such as
  `sh -c` runs offline, and each command gets its own empty `/tmp`. See [The
  boundary, and the
  sandbox](docs/local-bridge.md#the-boundary-and-the-sandbox).
- `--sandbox enforce` now refuses to run a command on a machine that can't
  sandbox it, and says why; install bubblewrap from your distribution's
  packages (Linux) or use `--sandbox observe`. See [Local commands and the
  sandbox](docs/troubleshooting.md#local-commands-and-the-sandbox).
- A card that asks to run a local command outside the sandbox now takes typing
  `outside`; `y` refuses. Only a card where you typed `outside` runs a command
  outside the sandbox. See [The approval
  card](docs/approvals.md#the-approval-card).
- camy now asks before working in your home folder, a folder above it, or one
  that holds your shell's startup files or Camy's own settings; with no
  terminal to ask, that run goes without local tools. Start camy from a
  project folder to use them. See [The project
  root](docs/local-bridge.md#the-project-root).
- On a Mac forgotten with an earlier version, run `camy device uninstall` to
  remove the leftover LaunchAgent. If your config sets `default_profile` to
  another profile and an earlier version installed the agent for `default`,
  run `camy device install` again to tie it to `default`. See [Run it in the
  background](docs/device.md#run-it-in-the-background).

**New**

- Adds `camy crisis`, which lists the crisis lines for your country without
  signing in; when your country's lines can't be loaded it prints the US lines
  and a worldwide helpline finder, and still exits 0. When camy.ai includes
  crisis lines with a reply, camy shows them after it, on stderr, and `-q`
  doesn't hide them; under `--json` the `done` event carries them as `care`.
  See [Crisis lines](docs/chat.md#crisis-lines).
- Adds `camy legal notice` to read the current Terms of Service and Privacy
  Policy notice. Until you have read it, a command run at a terminal while
  signed in reminds you on stderr at most once a day, never under `--json` or
  `--no-input`. See [camy legal notice](docs/reference/camy_legal_notice.md).
- `camy chat`, `camy --inline` and a one-shot turn now say that Camy is an AI,
  not a person; a one-shot turn says it on stderr, never under `--json`, and
  `-q` doesn't hide it. See [One-shot chat](docs/chat.md#one-shot-chat).
- Every chat surface, the full-screen app included, now shows camy.ai's
  reminder lines when it sends them, `--json` `start` and `done` events carry
  `ai_notice` when camy.ai sends one, and `camy --help` closes with a note
  that Camy is an AI. See [NDJSON for
  streams](docs/scripting.md#ndjson-for-streams).
- `camy chat`'s trailer now names the tier that ran, or `quick → agent` when
  the turn moved, and `--json` `done` events add `tier_requested`,
  `tier_effective` and `tier_reason` when camy.ai reports them. See [Mode:
  agent or quick](docs/chat.md#mode-agent-or-quick).
- `camy auth status` now counts the scopes your key holds and lists them under
  `scopes` in `--json`; it and `camy doctor` say when the key can't run
  commands on your cloud computer. See [`camy auth
  status`](docs/authentication.md#camy-auth-status).
- `camy vm status` now names your workspace's size and what it costs in
  credits per hour, such as `plus · 15 credits/h`, or the instance type when
  it can't read the size. See [`camy vm
  status`](docs/workspace.md#camy-vm-status).
- Adds `camy profile list`; it and `camy profile` list `default` first, then
  the rest by name, a profile you signed in to with `camy auth login
  --profile NAME` included. See [List
  profiles](docs/configuration.md#list-profiles).

**Improvements**

- Approving or declining now acts on a request exactly as camy showed it to
  you, on its card, in `camy approvals show` or in a `--json` listing; if it
  has changed since, nothing runs, and camy exits 4 and points you back at the
  request to look again. An id camy never showed is answered as it stands, and
  `camy approvals --json` rows carry `action_version` when the request has
  one. See [Deciding](docs/approvals.md#deciding).
- An approval prompt now closes as soon as the card is decided elsewhere, a
  sentence typed at a `y/N` prompt is no longer taken as a no, a choice card
  takes several picks only when the question asks for several, as in the
  iPhone app and on the web, and a card that asks several questions asks
  each in turn; its `--json` `checkpoint` event lists them as `fields`. See
  [The approval card](docs/approvals.md#the-approval-card).
- `camy approvals show` now draws the whole card in plain words, numbers a
  choice card's options, and shows a local command or file change as the
  command or a diff. A card for an email draft no longer reads as a send, and
  a connector tool's name no longer ends in a stray code. See [Listing and
  reading](docs/approvals.md#listing-and-reading).
- A headless turn that stops on a question now points at `camy approvals
  answer`, in the `--json` hint too. `approve --wait` and `answer --wait` take
  the short chat id `camy chats` prints, and they and `camy chat attach` now
  end with the reply once an approved cloud action finishes. See [Streaming
  with `--wait`](docs/approvals.md#streaming-with---wait).
- Fixes chat turns that hung on a local action that never started or that you
  stopped mid-run, and `still running on your machine…` no longer lands inside
  a reply.
- A reply camy.ai corrects after streaming now prints once, and when the
  model restarts an answer, the full-screen app drops the abandoned attempt,
  or says how much above came from it once it has settled, and piped or
  accessible-mode output says so on stderr. Under `--json`, a correction that
  rewrites text already streamed is a `retry` event with reason `replace`.
  See [NDJSON for streams](docs/scripting.md#ndjson-for-streams).
- `camy chat` now works in a folder with a large `AGENTS.md` or many files,
  and stops at once with exit 3 when the key lacks `chat:read`, with `camy
  auth login --scopes +chat:read` as the hint. A key that can't let this
  computer offer local tools now says so once instead of doing nothing. See
  [Scopes](docs/authentication.md#scopes).
- A `y` to `resume?` that resumed nothing now says why when the chat was
  already running a turn or the hold was gone. A resume card answers only for
  the held turn it was drawn for, and an offer camy.ai withdraws is no longer
  drawn. See [An interrupted turn, offered
  back](docs/chat.md#an-interrupted-turn-offered-back).
- `camy chat --temp`'s help now says a temporary chat isn't saved to your
  history or memory, and when camy.ai keeps a 30-day safety copy, the chat
  says so as it starts at a terminal. See [Continuing, targeting, and
  temporary chats](docs/chat.md#continuing-targeting-and-temporary-chats).
- An `--attach` folder or file over 50 MB now stops the send with exit 2
  before a chat is created, and an unreadable one no longer leaves an empty
  chat behind; a `--chat` id camy.ai refuses no longer breaks `camy chat -c`,
  and `camy chats --all` and `-L` work as the footer suggests. A `-L` you pass
  now limits `camy chats list --json` too; without it, `--json` still returns
  every chat. See [Attachments](docs/chat.md#attachments).
- `camy chat` now cuts piped input past 2 MB at a line break and says so in
  the `stdin ·` note, except under `--json` or `-q`. See [stdin as
  context](docs/chat.md#stdin-as-context).
- Piped and accessible-mode replies leave out cards' layout lines and
  suggestion chips, and a turn waiting on a question reads `waiting for your
  answer`.
- Links in replies now print as `label (url)` under `NO_COLOR`, `CLICOLOR=0`
  or `--color never`, and a shortened table cell keeps its link and colour.
  See [Hyperlinks](docs/terminal.md#hyperlinks-osc-8).
- `--color always`, `FORCE_COLOR` and `CLICOLOR_FORCE` now give 16 colours
  when `TERM` is empty, and a 5-second wait before every command on a terminal
  that never answers colour queries, such as `docker run -t`, is gone. A camy
  command started as a background job, such as `camy status &`, no longer
  stops until you bring it back with `fg`. See
  [Color](docs/terminal.md#color).
- `camy --version` now prints one line on stdout, with the sandbox note on
  stderr, so `$(camy --version)` captures the version alone, and `camy mode`
  now prints on stdout. `-v` prints one line per request on stderr with its
  method, path, status, time and request id, `-q` also hides the notes printed
  before a command starts, and a bad flag is reported as a JSON error when
  `--json` is on the command line. See [Quiet
  mode](docs/scripting.md#quiet-mode).
- Steadies the full-screen app: a message after a stopped turn sends, even
  when the app had rejoined that turn, several slash commands no longer
  freeze or crash it, a message that can't go out says so and ↑ brings it
  back, and a `/queue` message a turn didn't use goes back to `/queue`.
  `/attach` now rejoins a turn that is still running, and `/capture` points
  you at `camy capture` instead of saving without asking. See [Slash
  commands](docs/chat.md#slash-commands).
- The full-screen app re-wraps the transcript when the window is resized,
  wraps a long URL instead of cutting it off, keeps the cursor in view and the
  masthead on screen when you scroll up, and shows the last exchange of the
  chat it resumes; Ctrl-D on an empty composer leaves. In `/approvals`, `a`
  shows each marked approval before one `y` approves them all.
- The full-screen app's status row and `camy status` no longer show `ctx 0%`
  before a turn has a reading, and in accessible mode Ctrl-C at the prompt
  leaves with the goodbye line, as Ctrl-D does.
- Camy's file changes on your computer keep a file's line endings and byte
  order mark and add no stray blank lines, the card says when only line
  endings or the final newline change, and a write that asks for a file mode
  camy can't read is refused, not written without it. See [Writes and
  edits](docs/local-bridge.md#writes-and-edits).
- The agent's local search finds matches after very long lines, names the
  dependency, build or hidden folders it skipped, searches inside one when
  pointed there, and reports no matches as an empty result, not a failure. It
  no longer reads a file with one huge line all at once, and local tools no
  longer refuse every file in a project because of its folder's name. See
  [Read-only scope](docs/local-bridge.md#read-only-scope).
- A local command that runs without asking at a terminal now also runs under
  `--no-input`, under `--json` and in pipes, instead of stopping the turn with
  exit 4, and `python3 -m <module>` can be trusted. `camy local trust remove`
  applies at once in every running session. See
  [Trust](docs/local-bridge.md#trust).
- The trace line for a call on your computer now names the file, search
  pattern or command, and says why a call failed. See [What the agent can
  touch](docs/local-bridge.md#what-the-agent-can-touch).
- Fixes sandboxed commands that all failed on a Linux machine where bubblewrap
  can't start or there is no `~/.cache`; on macOS, sandboxed commands can
  write to `/dev/null` and their own output again.
- `camy device forget` now stops this Mac's running agent and removes its
  LaunchAgent, so macOS no longer restarts it every 10 seconds after your next
  login; `--json` gains `launch_agent_removed`. `camy device install` now runs
  the profile it was installed for, `default` included. `camy stop` now holds
  even when the agent checks in with Camy just after it, and it and `camy
  device status` no longer treat an agent that crashed as running. On a Mac
  whose screen is locked, or where no one is logged in at the desktop, a
  device command that needs the Secure Enclave now says so instead of failing
  with an unexplained error. See [Take it back](docs/device.md#take-it-back).
- `camy auth login --with-key` now checks a pasted key before it replaces
  yours, so a bad key leaves you signed in, and `--scopes` refuses `-<scope>`
  for a scope it doesn't know instead of asking for the whole default set. See
  [`--with-key`](docs/authentication.md#--with-key-paste-an-existing-key).
- Says plainly when Camy or publishing isn't available in your country or
  region, instead of `blocked at the edge or forbidden` (still exit 1), and an
  error from camy.ai that already says to try again no longer repeats it.
- `camy api` with POST, PUT or PATCH no longer hangs on an open stdin that
  sends nothing. See [`camy
  api`](docs/scripting.md#camy-api-the-escape-hatch).
- `camy schedule` no longer lists a cron that runs at several hours a day as a
  single daily time, shows the next hourly run on the hour in half-hour and
  45-minute time zones, and keeps the typed time for a daily or weekly
  schedule whose first day skips it for daylight saving. At the limit on
  active schedules, `camy schedule create` and `resume` say so instead of
  `rate limited`, still with exit 5.
- `camy vm apps` now leaves out the workspace's own system processes; `--json`
  still lists them all. `camy vm exec` refuses a command over 4,096 characters
  with exit 2 before waking the workspace, a `camy vm shell` the workspace
  closed at its time limit points you at `camy vm shell` to open a new one,
  and no message suggests `camy vm provision` any more. See
  [Workspace](docs/workspace.md).
- `camy plan` and `camy status` now show the same credit balance, `camy
  status` counts the same approvals `camy approvals` lists, `camy capture`
  says where a capture went and prints its id, and `camy inbox show` finds an
  id from any `--tab` view. A `CAMY_API_KEY` that holds only whitespace no
  longer hides your stored key, and a form's number field asks again for `nan`
  or `inf`.
- `camy sweep` no longer offers `camy sweep set auto` as the next step, and
  `camy sweep set auto --dry-run` says the terminal can't make that move. See
  [Modes](docs/inbox.md#modes).
- `camy inbox reply --send` now refuses an empty reply, such as an editor
  emptied under `--edit` or a `--body` of only spaces, with exit 2, instead
  of queueing one that sends only the quoted message. See
  [Replying](docs/inbox.md#replying).
- Aliases now honour `--profile` and `--api-url` in their expansion. See
  [Aliases](docs/configuration.md#aliases).
- Ctrl-C in the editor that `--edit` opens goes to the editor, and Ctrl-C
  during `camy download`, `camy device enroll` or a `camy auth login` that
  links this Mac removes the partly written file. Ctrl-C at a prompt that
  hides what you type, such as the key prompt of `camy auth login
  --with-key`, no longer leaves your terminal that way. `camy download` saves
  files readable only by you, and a download that fails leaves an existing
  file as it was.
- `camy update --check` now works on Homebrew and npm installs and names their
  update command, as does the daily new-version note. The note tries again an
  hour after a failed check instead of going quiet for a day, and stays quiet
  after a successful `camy update` instead of naming the version just
  installed. A camy placed in `/opt/homebrew/bin` by other means is no longer
  taken for a Homebrew install. A new version that doesn't start is now
  rolled back even after an earlier update stopped part-way. See
  [Updating](docs/installation.md#updating).

**Security**

- Hardens how camy handles your key, the files it writes and the commands Camy
  runs on your computer, and masks more secrets in what it shows. A few local
  commands that ran on their own now ask first. Updating is recommended.

## 1.0.5 — 2026-09-27

This update keeps a linked Mac working on its own, makes sign-in, keys and
exit codes more predictable, has chats, mail and approvals report what
really happened, and adds a command that logs your cloud computer out of
every site.

**New**

- Adds `camy vm logout-everywhere`: forgets the logins Camy saved, clears
  your cloud computer's browser and stops its running tasks, after a
  confirmation and a fresh code. It runs only with the key `camy auth login`
  gave this terminal; sign in again first if you used `--code` before this
  update. See [camy vm logout-everywhere](docs/workspace.md#camy-vm-logout-everywhere).
- Adds `camy inbox trash` and `camy inbox unread`, each taking several ids;
  `camy inbox restore` brings trashed mail back. See
  [Batch actions](docs/inbox.md#batch-actions).
- `camy chats search`, `camy runs search` and `camy jobs search` now page
  with `--offset`; a full page names the offset for the next one. See
  [Searching past chats](docs/chat.md#searching-past-chats).
- A linked Mac now renews its own credential before it expires, including
  while the link is paused, and `camy device status` says by when to resume
  a Mac that cannot. See [Status](docs/device.md#status).
- Adds `--no-gpu` to `camy vm resize`; a resize without `--gpu` or
  `--no-gpu` now keeps the GPU add-on as it is. `camy vm sizes` marks the
  sizes your plan cannot run. See [camy vm resize](docs/workspace.md#camy-vm-resize).
- `camy keys list` now shows when each key expires, and in `camy approvals`
  a checkout hold names the amount and the merchant.

**Improvements**

- A linked Mac keeps its grants when its credential expires or its
  connection drops; only a revoke clears them. One resident agent runs per
  profile, and `camy device forget` also revokes the link on camy.ai. See
  [Run it in the background](docs/device.md#run-it-in-the-background).
- Fixes commands a linked Mac refused instead of running: read-only
  commands run under a `shell.read` grant, a grant on a single file covers
  that file, `~` means this Mac's home wherever the grant was added, and a
  clock slightly behind no longer refuses approved writes. See
  [Grant and remove scopes](docs/device.md#grant-and-remove-scopes).
- `camy auth login` now asks for the `workspace:exec` scope that
  `camy vm exec` and `camy vm shell` need. A key from an earlier version is
  refused with a hint to sign in again, so run `camy auth login` after
  updating if you use either. See
  [The workspace:exec scope](docs/workspace.md#the-workspaceexec-scope).
- `camy auth login` now retires the key this terminal held before, only
  once the new one works, and never a key you pasted or set in
  `CAMY_API_KEY`. `--code` completes a first sign-in, which used to end in
  exit 3, and a sign-in stops waiting the moment it is no longer pending.
  See [Signing in again](docs/authentication.md#signing-in-again).
- `camy keys rotate` on this terminal's own key stores the replacement, so
  the terminal keeps working, and `camy auth logout --revoke` says whether
  it revoked. See [camy keys](docs/authentication.md#camy-keys).
- Tells you why camy.ai refused a key: expired or revoked says which, a
  missing scope names the `--scopes +scope` that adds it, and a rate limit
  longer than two minutes fails at once with exit 5 and names the wait. See
  [Not signed in (exit 3)](docs/troubleshooting.md#not-signed-in-exit-3).
- `camy vm exec` now finishes waking a stopped workspace, or waits out one
  already starting or stopping, before your command runs, so the command
  gets its whole `--timeout`; `--no-wake` still exits 7. With no workspace
  it exits 255 instead of 7, and camy's own timeout exits 255 with
  `timed out after Ns` instead of 124. See
  [Exit codes](docs/workspace.md#exit-codes).
- `camy vm exec` runs a single argument after `--` as a shell line, passes
  piped standard output through byte for byte, and says when the workspace
  cut the output short. `camy vm shell` explains a refusal as it connects
  rather than showing a raw connection error, and typed or pasted input no
  longer closes the shell. See [camy vm exec](docs/workspace.md#camy-vm-exec).
- `camy canvas sites`, `camy canvas versions` and `camy vm apps` no longer
  start a stopped workspace just to list it; they exit 7 and point at
  `camy vm start`. `canvas publish` and `rollback` say before confirming
  that they start the workspace, then wait for it. See
  [Sites and your workspace](docs/canvas.md#sites-and-your-workspace).
- `camy connectors check` on a server whose tools changed now exits 2 and
  points at `review`, and `review` under `--json` or `--no-input` approves
  only with the new `--yes` or with `--force`. `check`, `pause` and
  `resume` say what the connection is, and the CHECKED column shows when
  Camy last heard from it. See
  [Review what changed](docs/connectors.md#review-what-changed).
- `camy chat` ends a failed connection on its real exit code instead of 1:
  3 for a refused key, 5 for a rate refusal or the connection cap, 7 when
  camy.ai is unavailable; after a camy.ai restart it redials and resends.
  `--tier` takes only `agent` or `quick`. See
  [After the turn](docs/chat.md#after-the-turn).
- `camy chat` picks up where the stream left off after a reconnect
  mid-turn, and says so if part of the reply may be missing. A turn that
  finished while the connection was down no longer hangs, a failed tool is
  never shown as a success, and a turn stopped for lack of credits says so
  and exits 6.
- A headless `camy chat` no longer waits on an open stdin that sends
  nothing, `--attach` accepts `.txt`, `.md` and `.csv` files, and piped
  input past 64 KB is sent as a `stdin.txt` attachment, except in a
  `--temp` chat, which never uploads piped input on its own. See
  [stdin as context](docs/chat.md#stdin-as-context).
- Ctrl-\ now exits 131 instead of dumping the runtime; `CAMY_DEBUG_DUMP=1`
  keeps the dump. See [Exit codes](docs/exit-codes.md#131--quit).
- Under `--json`, a `checkpoint` event carries the tool, risk, prompt,
  command, expiry and any choices, a `tool_call` event carries its
  parameter, a replayed card is reported once as `checkpoint_replayed`, and
  other chats' events are left out. See
  [NDJSON for streams](docs/scripting.md#ndjson-for-streams).
- Fixes approvals reported as yours when the app, the web or another
  terminal settled them first. Typing a choice's number, id or label now
  picks it, `approve` on an agent's question points at `answer`, a decision
  that lives on the web says so, and `approve --wait` no longer asks again
  for a card you just approved. See [Deciding](docs/approvals.md#deciding).
- `camy inbox unsnooze` and `restore` find a short id among your snoozed,
  archived and trashed mail, and one that matches none is a usage error.
  The list footer counts the view you asked for and names the next cursor,
  sent rows name who they went to, and `inbox show` says read or unread.
  See [The unified inbox](docs/inbox.md#the-unified-inbox).
- `camy inbox reply` says so when camy.ai did not actually queue a
  scheduled reply, and `camy inbox send` tells you to check before retrying
  a send that may have gone out. See [Replying](docs/inbox.md#replying).
- `camy integrations connect` waits for your sign-in to land and stops at
  once when it grants fewer permissions than Camy needs; a broken account
  reads `reconnect`, and a broken Microsoft sign-in names the service. See
  [Integrations](docs/automation.md#integrations).
- Steadies the full-screen app: a steer is never sent twice, the connection
  heals in place and stops retrying a refused key, and the terminal is
  restored when Camy disconnects this computer.
- `camy schedule` shows a paused job's schedule as paused, `camy tasks`
  never shows a done task as overdue, `camy jobs show` shows fractional
  credits, `camy plan` reads the daily allowance in credits, and
  `camy status` no longer counts approvals already running as waiting.
- `camy sweep restore --items` with no ids is refused instead of restoring
  the whole batch, `camy feed act` can press card actions it used to
  refuse, and `camy webhooks dead-letters` says when there are more than it
  shows. See
  [Reviewing and restoring](docs/inbox.md#reviewing-and-restoring).

**Security**

- Hardens how a linked Mac enforces the rules and grants you set, how
  sign-in keys are issued and revoked, how the workspace terminal connects,
  and how approval cards are shown. Updating is recommended.

## 1.0.4 — 2026-09-25

This update makes camy more careful on your machine and easier to search
from it. An edit shows its diff before you approve it, your chats are
searchable from the terminal, a turn carries on after you answer its card,
and from 6 October commands camy runs on your machine write only inside your
project by default, wherever the OS can enforce it.

**New**

- Adds `camy chats search` to find a message across your chats by what was
  said. See [Searching past chats](docs/chat.md#searching-past-chats).
  `camy calls search`, `camy runs search` and `camy jobs search` follow as
  search reaches your account; until then each says so.
- `camy auth login` signs in and links this Mac in one approval, from any
  install. `--no-device` signs in without linking, `--scopes all` no longer
  skips the link, and a backup code completes `camy auth login --code`. See
  [Linking this Mac as you sign in](docs/authentication.md#linking-this-mac-as-you-sign-in).
- Adds `camy schedule resume`, the undo for `camy schedule pause`. See
  [Pausing, resuming, and deleting](docs/automation.md#pausing-resuming-and-deleting).
- Adds `camy webhooks dead-letters`: the deliveries that ran out of retries,
  with the ids `camy webhooks replay` takes. See
  [Dead letters](docs/automation.md#dead-letters).
- `camy device status` names the folders this Mac has granted and says
  whether the resident agent is running. See [Status](docs/device.md#status).

**Improvements**

- From 6 October 2026, commands camy runs on your machine can write only
  inside your project, wherever the OS can enforce it. A blocked command can
  ask you for wider access. `--sandbox observe` or
  `CAMY_LOCAL_SANDBOX=observe` keeps today's behaviour. See
  [The boundary, and the sandbox](docs/local-bridge.md#the-boundary-and-the-sandbox).
- Shows the real diff on the approval card for an edit to part of a file on
  your machine, as it already did for a whole-file write, and what you
  approve is exactly what runs. See
  [Writes and edits](docs/local-bridge.md#writes-and-edits).
- Fixes a turn going quiet after you answered its approval card; the agent's
  reply now follows. Another chat's activity no longer takes over or ends
  your turn, a turn stopped elsewhere says it was stopped, and `--json`
  streams carry only this turn's events.
- Fixes Approve on a connector's approval card, which rejected the write,
  and `camy connectors` commands failing on some accounts. `connectors
  remove` confirms it is you with a code, `connectors review` can approve a
  server whose tools changed, and the list flags an expired sign-in or an
  unreachable server. See [Connectors](docs/connectors.md).
- Gives commands on your machine more time, two minutes by default and up
  to thirty, keeps a result that could not reach camy.ai for up to an hour
  so the next connection delivers it, and runs more read-only `aws`, `gh`
  and `gcloud` commands without an approval card. See
  [What the agent can touch](docs/local-bridge.md#what-the-agent-can-touch).
- Lets the agent read a large file on your machine a page at a time and
  find files by name in subfolders; searching and listing skip hidden and
  cache folders.
- Tells camy.ai where a local session runs, so the agent stops guessing the
  project root: the project's root, branch and remote without credentials,
  whether it has uncommitted changes, your OS and shell, and up to 40
  top-level names, never file contents. `--cloud` turns send none of it.
  See [What the server sees](docs/local-bridge.md#what-the-server-sees).
- In the full-screen app, `esc` stops a command running on your machine,
  stopping a turn parked on an approval cancels its card, and Enter on a
  message in `/queue` steers it into the running turn.
- Offers an interrupted turn back once the current one ends, so you can
  resume it. `--json` turns get a `resume_offer` event instead, and headless
  runs are never asked. See
  [An interrupted turn, offered back](docs/chat.md#an-interrupted-turn-offered-back).
- Fixes commands that reported success when camy.ai refused or changed
  nothing: `inbox undo`, `archive`, `restore` and `mark-read`, `sweep set`
  and `restore`, `feed act` and `dismiss`, `approvals answer`, `approve` and
  `deny`, `webhooks trigger` and `device scope remove` now fail instead.
- Fixes exit codes for scripts: a one-shot `camy chat` whose agent carries
  on after a no exits 0, not 8; `camy chat --json` no longer exits 4 over
  another task's card; and a refusal for lack of credits exits 6, not 3.
  `approve --wait --json` and `answer --wait --json` end with a one-line
  verdict, so the stream is valid NDJSON, and `camy approvals --json` rows
  carry `family`, `subject_id` and the checkpoint's `parameters`. See
  [Exit codes](docs/exit-codes.md).
- Refuses a `--limit` camy.ai would reject, and `camy capture` text over
  20,000 characters or piped input over 1 MiB, before sending anything.
  Out-of-credits and plan refusals say what they are, and server, workspace
  and canvas refusals read as plain sentences.
- `camy approvals -w` and `camy status -w` open For You, `camy jobs show -w`
  opens Activity, `camy inbox show -w` opens the message, `camy canvas open`
  opens the canvas, and `o` on a card opens its chat.
- On a linked Mac, `camy stop` keeps the resident agent stopped until
  `camy device install` starts it again, `device scope add` requires a
  path, and the agent's log rotates at 5 MB. See
  [Stop it now](docs/device.md#stop-it-now).
- `camy inbox show` lists the recipients, `inbox unsubscribe` says when an
  email has no way to unsubscribe, `sweep review` prints the ids
  `sweep restore --items` takes, `feed --all` lists cards of every status,
  and short ids resolve for done cards, archived chats and older mail.
- Fixes `camy schedule create`, whose schedules never ran their
  instruction: it now makes a scheduled task that does, reporting to the
  thread and by email unless `--channels` says otherwise. A schedule
  created with an earlier version never ran; delete it and create it
  again. `camy schedule` lists scheduled tasks with your other schedules,
  shows when a recurring one really fires next, and keeps paused ones
  listed.
- `camy integrations connect` takes the catalog's names and waits until the
  account is connected, and `integrations health` reads `not connected` for
  a provider you never connected.
- `camy canvas versions` lists a site's archived versions, `canvas rollback`
  names the version it restored, and `canvas domain verify` says why a
  check failed.
- `camy vm exec --timeout` goes up to an hour, `vm exec` with no workspace
  exits 7 and points to `camy vm provision` instead of provisioning one,
  `vm status`, `vm sizes` and `vm ls` fill in blank fields, and
  `camy vm shell` keeps reconnecting after dropped connections. See
  [camy vm exec](docs/workspace.md#camy-vm-exec).
- `camy update` keeps the version you were running and checks that the new
  one starts before reporting success; if it does not, the previous version
  is put back. See [Updating](docs/installation.md#updating).
- Fixes camy hanging at startup in some Linux terminals.

**Security**

- Hardens how camy protects the files, credentials and commands on your
  machine, and how it trusts a linked Mac. Updating is recommended.

**Compatibility**

- camy and Camy for Mac now require macOS 13 or later.

## 1.0.3 — 2026-09-15

The terminal has been redesigned. Every screen follows the same layout and
ends with what to do next, approvals are a card with the question on its
own line, the full-screen app shows what is happening right above your
input, and help leads with examples.

**New**

- Adds `camy plan`: your plan, today's turns and when they reset, and your
  balance for the month, with where to change it.
- Adds a help overlay to the full-screen app (`?` or F1), and runs any
  read-only command inside it as `/command`. See
  [The full-screen app](docs/terminal.md#the-full-screen-app-and---inline).
- Adds `/plan`, `/queue` and `/usage` to the app: the agent's checklist for
  the current turn, the messages waiting behind it (Enter sends one next,
  `d` drops it), and your plan and credits. Credits no longer sit on the
  status row.
- Adds multi-select to the app's `/approvals` picker: press space to mark
  rows, then `a` to approve or `d` to deny them together.
- Adds `camy tasks reopen`, the undo for `camy tasks done`.
- Adds `--ground dark|light` to force the colour palette, `--no-truncate`
  to keep list cells whole, and `--raw` to get a listing's unmodified
  response under `--json`.

**Improvements**

- Ids are short and typed, such as `ap_789a` or `jb_aab2`, and every
  command accepts one alongside a prefix or a full id. `--json` keeps full
  ids, and `--ids=hex` prints the old eight-character form for one more
  release.
- Commands that take an id now take several: `approvals show`, `approve`
  and `deny`; `inbox show`, `undo`, `mark-read`, `archive` and `restore`;
  `jobs show` and `cancel`; `tasks done`, `reopen` and `rm`; `schedule
  show` and `delete`; `feed show` and `dismiss`; `keys revoke`. One
  confirmation covers the set, and `--json` returns one result per id.
- Makes `--json` consistent: a listing is always an array, an empty listing
  is `[]`, a single item is an object, and a `--all` sweep that partly
  fails keeps what it fetched in a `partial` envelope. `camy connectors`
  and `camy integrations` no longer wrap their listings. See
  [Scripting](docs/scripting.md#listings-single-things-and-ids).
- `camy approvals` groups what is waiting by the kind of decision, collapses
  repeats, and shows only the actions that apply. The card names the kind,
  id, lane, risk, origin and age, with the question and its keys beneath.
  `[y/N/o(pen web)]` is unchanged. See [Approvals](docs/approvals.md).
- `camy status` shows the command behind each row, marks a row it could
  not fetch with `?` instead of hiding it, and marks browser destinations
  with `↗`.
- `camy jobs show` and `camy feed show` put a job's blocker first, with the
  command that clears it. `camy chats show` renders a transcript the way
  the app does.
- The full-screen app keeps a fixed header, shows what the turn is doing
  right above your input, lists its keys along the bottom with a
  connection indicator, and keeps the transcript plain text you can copy.
- In a chat, each tool call closes on its own line with what it returned
  and how long it took, and a one-shot turn ends with a short trailer
  naming the tier, the time and the chat.
- Errors are two lines, what went wrong and how to fix it. When camy can
  diagnose the cause (network, sign-in, credits, a sleeping workspace), the
  fix is shown as a command.
- Shows progress on any read that takes longer than 150 ms, with a way to
  cancel.
- Help leads with examples on every command, followed by its verbs, flags
  and what to run next. The root page lists commands in the order you are
  likely to need them.
- Shell completion completes ids from the same lists the commands print,
  instead of local filenames.
- Everything fits 60 columns and works under `NO_COLOR` and with
  `--accessible`, which uses words a screen reader can say instead of
  symbols, frames and spinners. A light terminal background is detected
  and gets its own palette. See
  [Terminal output and accessibility](docs/terminal.md).
- Fixes the full-screen app freezing when a turn got stuck. The menu works
  while a turn runs, and `esc` always returns you to the composer.

## 1.0.2 — 2026-09-13

Camy now runs on your Mac as a resident agent, connectors have a home in
the CLI, and every release ships signed and notarized macOS binaries.

**New**

- Adds `camy device`: link your Mac to your account, grant it read or write
  access to the folders you choose and, if you want, the terminal, and let
  it work in the background. `camy stop` halts it at once and `camy ledger`
  lists everything it accepted or refused. See
  [Your Mac as a device](docs/device.md).
- Adds Camy for Mac, the notarized app the resident agent runs from,
  published with each release as `Camy_<version>_darwin.zip`. Everything
  else works from any install; only linking a Mac and installing the agent
  need the app. See [Camy for Mac](docs/installation.md#camy-for-mac).
- Adds `camy connectors` to see the accounts and tool servers Camy acts
  through, and to check, pause, resume, review, or remove one. Adding still
  happens on camy.ai. See [Connectors](docs/connectors.md).
- Adds `camy schedule update` and `camy schedule run-now` for scheduled
  agents: change the cron, timezone, or channels in place, or fire one on
  the next tick.
- Adds `--sandbox` to confine what local commands can write. `enforce`
  refuses writes outside your project wherever the OS can enforce it; the
  default, `observe`, leaves commands unconfined. See
  [The local bridge](docs/local-bridge.md).

**Improvements**

- Creates a chat only when its first message is sent, and adds
  `camy chats prune` to clear the empty ones left behind.
- Lets a local command keep running after the turn that started it ends;
  the approval card says so before you answer.
- Reads your own `~/.camy/AGENTS.md` alongside a project's `AGENTS.md` or
  `CLAUDE.md`.
- `/attach` and `/resume` now work inside the REPL.
- `camy approvals` and a connector's approval card now name the connection
  and the action.
- Fixes edits landing in the wrong place in a file, and duplicated text
  when the model restarts an answer mid-stream.

**Security**

- Signs and notarizes the macOS binary in every release, so a tarball
  downloaded in a browser is no longer refused by Gatekeeper. See
  [Verifying releases](docs/verifying-releases.md#macos-signed-and-notarized).
- Hardens how camy runs commands on your machine and what an approval card
  shows before you answer. Updating is recommended.

## 1.0.1 — 2026-09-06

This update adds a credit balance and a live run gauge to `camy status`,
brings camy to npm, and includes stability, security, and supply-chain
improvements.

**New**

- Adds your credit balance and a live gauge of context and credits to
  `camy status`, and `credits` and `run_meter` to `camy status --json`.
- Adds `/compact` to the full-screen app to summarize older context on
  demand.
- Adds a diff against the file on disk to approval cards for local file
  writes.
- Adds npm as an install method: `npm install -g @camy/cli`, or
  `npx @camy/cli` with no global install. See
  [Installation](docs/installation.md#npm).

**Improvements**

- `camy vm shell` now reconnects in place when its connection drops,
  opening a fresh shell and saying so.
- `camy update`, `camy uninstall`, and `camy doctor` now recognize an
  npm-managed install.
- Improves the durability of camy's own files: an interrupted write can no
  longer leave one truncated.

**Security**

- `camy update` now verifies each release's minisign signature with a key
  built into the binary before it downloads anything. The installer does the
  same where `minisign` is installed, and always reads the release's signed
  manifest rather than the shared index.
- Every release now ships SLSA provenance, verifiable with `slsa-verifier`.
- Hardens the local bridge's safety checks and `camy approvals --wait`.
  Updating is recommended.

For release verification, see
[Verifying releases](docs/verifying-releases.md).

## 1.0.0 — 2026-09-04

The first public release. [The documentation](docs/README.md) covers the full
command surface. Highlights:

- One static binary for macOS and Linux, arm64 and amd64. Install without
  sudo: `curl -fsSL https://camy.ai/cli/install.sh | sh` or
  `brew tap trycamy/tap && brew install camy`.
- Browser device-flow sign-in that leaves an expiring, scoped key in the OS
  keychain. No API key ever appears on a command line.
- [`camy chat`](docs/reference/camy_chat.md) for one-shot and continued
  conversations, with stdin as context, file attachments, and streamed tool
  calls. Bare `camy` opens the full-screen interactive surface.
- [Approvals](docs/approvals.md) are the safety model: anything risky pauses
  for a human, headless runs fail closed with exit code 4, and timeouts never
  approve.
- A unified inbox with triage verdicts and the sweep dial, plus jobs,
  schedules, tasks, capture, integrations, and webhooks.
- A dedicated cloud workspace:
  [`camy vm exec`](docs/reference/camy_vm_exec.md) mirrors remote exit codes
  ssh-style and [`camy vm shell`](docs/reference/camy_vm_shell.md) opens a PTY.
- An optional local bridge. The agent reads inside a project on your machine,
  and writes and runs there only with explicit trust, behind per-action
  approval cards and a secret-path denylist.
- `--json` everywhere, with built-in `--jq` and `--template`, and NDJSON for
  streams.
- Checksum-verified in-place updates with
  [`camy update`](docs/reference/camy_update.md).

## Earlier versions

Versions 0.10 through 0.13 were internal pre-releases and are not documented
here. Reinstall with the command above to move to 1.0.
