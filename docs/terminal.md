# Terminal output and accessibility

`camy` adapts to the terminal it runs in. Color, hyperlinks, inline images,
paging, and width all follow what your terminal and your environment
variables advertise. Every one of these is best-effort and degrades quietly
— a wrong guess never breaks a command, it just draws less.

Read on when the output looks wrong: escape codes in a log file, no color
in CI, an image that won't draw, or a surface that needs to be linear for a
screen reader. Start with the `render` row in `camy doctor`, which says how
camy draws in this terminal.

```bash
camy doctor
```

Machine output (`--json`, `--jq`, or `--template`) is always plain,
unstyled data. When machine output prints to a terminal, camy strips
terminal control sequences from `--jq` and `--template` output and escapes
them inside `--json` strings. Output sent to a pipe or a file is unchanged,
byte for byte. See [Scripting with camy](scripting.md).

## Color

```bash
camy status --color never                      # off
FORCE_COLOR=1 camy status | cat                # on through a pipe
FORCE_COLOR=1 TERM=xterm-256color camy status  # on in a TERM-less CI job
```

Color is decided in two steps: whether it is on at all, then which rung it
uses — truecolor, 256-color, 16-color, or none.

`--color` is checked first. `never` means off; `always` skips the TTY and
environment checks below and goes straight to the rung table. With no
`--color` flag, `camy` walks, in order:

1. `NO_COLOR` (any non-empty value), `CLICOLOR=0`, or `TERM=dumb` — color
   off.
2. `FORCE_COLOR` (any non-empty value) or `CLICOLOR_FORCE` (any non-empty
   value) — color on, even when stdout is piped or redirected.
3. Otherwise: color on only if stdout is a real terminal.

Once color is on, the rung comes from `COLORTERM` and `TERM`:

| Signal | Rung |
| --- | --- |
| `COLORTERM=truecolor` or `COLORTERM=24bit` | truecolor (24-bit) |
| `TERM` contains `256color` | 256-color |
| `TERM` is set and isn't `dumb` | 16-color |
| `TERM` unset or `dumb` | no color |

`--color` (`auto`, `always`, or `never`; default `auto`) sits above all of
this. Any other word is a usage error (exit 2):
`unknown value "bogus" for --color: use auto, always or never`.

The config key `color` accepts `auto`, `always`, `never`, and `off`, but
only `never` and `off` have an effect — both force color off; `always` in
config is accepted and ignored, so use `--color always` (or `FORCE_COLOR`)
to force color on. An explicit `--color always`/`--color never` wins over
the config key. See [camy config](reference/camy_config.md).

Forcing color on still takes its rung from the table above, with one
difference: where the table gives no color because `TERM` is unset or
empty, `--color always`, `FORCE_COLOR`, and `CLICOLOR_FORCE` give 16
colors. `COLORTERM=truecolor` (or `24bit`) is read first, so it yields
truecolor even with `TERM` unset. Set `TERM` as well (`TERM=xterm-256color`,
say) when you want more than 16 colors in a `TERM`-less environment such as
a CI job or cron.

Under `TERM=dumb`, `FORCE_COLOR` and `CLICOLOR_FORCE` are overruled
outright by step 1 above; only `--color always` gets as far as the rung
table.

Stdout and stderr are judged independently. If you redirect stderr to a
file (`2> log`) while stdout stays an interactive terminal, the stderr
chrome (notes, hints, spinners) is written unstyled to that file even
though stdout is still painted — so `2> file` never captures escape codes
by accident.

`TERM=dumb` does double duty: it forces color off and switches `camy` into
[accessible mode](#accessible-mode).

### Themes

`camy` wears the theme you picked in the Camy app, your own accent color
and custom themes included. The setting is `theme`, and its default, `app`,
follows the app. To keep one theme here whatever the app shows, name it:

```bash
camy config set theme forest
camy config set theme app      # follow the app again
```

The names are `camy`, `twilight`, `rust`, `sepia`, `ink`, `sage`, `indigo`,
`rose`, `gold`, `crimson`, `sky`, `lilac`, `charcoal`, `plum`, `forest`,
`midnight`, `ember`, `mist`, `sunset`, `ocean`, `meadow`, `nebula` and
`storm`. Any other name is a usage error (exit 2), and nothing is saved.
`camy config list` shows which theme `app` comes to, as in
`theme = app (midnight)`.

Commands, ids and Camy's own marks take the theme's color. Labels, lines,
times and hints take its gray. camy makes a color lighter or darker only as
far as it needs to be readable on your terminal. Green, amber, red and the
gold of an approval card mean the same in every theme, so they don't
change, and neither do the words or your terminal's background. A theme
with no color of its own, such as `ink`, marks commands in bold.

A command never waits for the theme before it prints. It uses the one camy
last saw, and asks camy.ai for the current one alongside its own work, so a
theme you change in the app usually shows from the next command on. The
full-screen app puts it on as soon as it has the answer. Offline, the last
theme stays. Signing in or out forgets it.

Themes need 256 colors or truecolor; a 16-color terminal keeps Camy's own
colors. camy asks camy.ai for the theme only when `theme` is `app`, stderr
is a terminal, and accessible mode, machine output and the `CI` variable
are all off. Camy's own colors are used when you have picked no theme, or
when the key can't read your account.

## Accessible mode

```bash
camy status --accessible
```

`--accessible` (or `CAMY_ACCESSIBLE=1`, or a plain `TERM=dumb`) asks for
linear output: no spinners, no redrawn boxes, no cursor movement. Every
line is written once, in order, and stays in scrollback — the shape a
screen reader or a dumb terminal needs.

Accessible mode also turns off:

- the pager (long output prints straight through instead)
- inline images
- the full-screen app — bare `camy` in an accessible terminal runs the
  plain-line REPL instead. Ctrl-C or Ctrl-D at its prompt leaves it the
  way `/quit` does, with the goodbye line.

Glyphs degrade too, to the ASCII fallbacks below.

## Marks, glyphs and Unicode

Every state `camy` shows is carried by a mark — one shape per meaning — so
the meaning survives without colour. Colour rides on top; the shape is the
contract:

| Mark | Meaning | ASCII | `--accessible` |
| --- | --- | --- | --- |
| `!` | needs you — the only warning | `!` | `NEEDS` |
| `●` | live, running right now | `*` | `LIVE` |
| `○` | at rest, nothing here, asleep | `o` | `REST` |
| `✓` | done, handled, a check that passed | `+` | `OK` |
| `✗` | broken, denied, failed | `x` | `FAIL` |
| `?` | the fetch failed — nothing is claimed | `?` | `UNK` |
| `·` | a neutral note | `-` | `NOTE` |
| `↗` | a browser destination, not a command | `>` | `WEB` |
| `✦` | Camy speaking | `*` | `CAMY` |
| `⋮` | a tool call in flight | `:` | `TOOL` |
| `⌂` `☁` `✉` `$` | where an approval's bite lands: this machine, your workspace, leaves camy, costs money | `@` `~` `>` `$` | `HERE` `CLOUD` `MAIL` `MONEY` |

The ASCII column is used whenever your locale doesn't name UTF-8; the word
column whenever accessible mode is on — six columns wide, so lists still
align and a screen reader says "needs", not "exclamation". The ellipsis
`…` becomes `...` on the same rule.

The locale comes from `LC_ALL`, then `LC_CTYPE`, then `LANG` — the first
one set wins. A value that mentions neither `UTF-8` nor `UTF8` switches
spinners, box-drawing, marks, and the ellipsis to plain ASCII. With none of
the three set at all, `camy` assumes a modern UTF-8 terminal and uses the
Unicode glyphs.

## Ground: dark or light

```bash
camy status --ground light
CAMY_GROUND=light camy status
```

The palette has two grounds. `camy` picks one in order: `--ground`, then
`CAMY_GROUND`, then the `COLORFGBG` variable some terminals export, then — on
a real terminal, outside `tmux`, `screen` and CI, and not from a background
job such as `camy status &` — a quick query of the terminal's own background
colour, and finally dark. A light terminal gets colours measured for
a white ground; Camy's own accent stays the same, and a [theme](#themes) is
adjusted to be readable on either. `camy doctor`'s `render` row names the
ground it chose.

A terminal that never answers colour queries, such as one opened by
`docker run -t` or `ssh -tt` from a script, costs a command no more than
that short wait.

## The full-screen app and `--inline`

Bare `camy` with no command, in a real terminal, opens the full-screen
app — the same surface described in [Chat](chat.md).

`--inline` (or `CAMY_INLINE=1`) keeps the same app — same composer, same
slash commands — but renders into your terminal's native scrollback
instead of taking over the screen with an alternate-screen layout, so what
the session prints stays in your terminal's history.

`--accessible` always wins over both: an accessible terminal gets the
plain-line REPL regardless of `--inline`.

Started in your home folder, or in a folder that holds your shell's
startup files or Camy's own settings, the app (full-screen or `--inline`)
asks whether to work in that folder before it draws its first screen, and
remembers your answer for the session. See
[The project root](local-bridge.md#the-project-root).

## Paging

```bash
camy docs scripting --no-pager
CAMY_PAGER="less -FX" camy docs approvals
```

Long output — [`camy docs <topic>`](reference/camy_docs.md) is the common
case — is sent through a pager when all of these hold:

- stdout is a real terminal
- accessible mode is off
- `--no-pager` wasn't passed
- the output is taller than your terminal's height

Anything shorter than one screen, or any of those conditions being false,
prints straight to stdout instead.

The pager command itself is chosen in order:

1. `CAMY_PAGER`
2. the config key `pager`
3. `PAGER`
4. `less -FRX`

A blank or whitespace-only value at any rung is skipped, not treated as
"no pager" — it falls through to the next one. Setting the pager to `off`
or `cat` disables paging outright, same as `--no-pager`. If the chosen
pager command fails to run, `camy` falls back to printing unpaged rather
than losing the output.

## Hyperlinks (OSC 8)

Where the terminal is recognized as hyperlink-capable, a link `camy` prints
is wrapped as a clickable OSC 8 hyperlink — the camy.ai link from [`camy
status -w`](reference/camy_status.md), or the workspace URL from [`camy vm
url`](reference/camy_vm_url.md). The visible text stays the plain URL, so a
wrong guess costs nothing: you still see it and can copy it.

Markdown links inside agent prose and feed bodies are the one exception.
There the link text stays the label, and when hyperlinks are off (the
terminal isn't recognized, or color is off) the URL is printed after it in
parentheses: `label (url)`. A link inside a `>` quote always prints as
`label (url)`. A link whose label names a different address from the one
it opens is never made clickable: it prints as `label (address)` too.

`camy` recognizes:

- `TERM_PROGRAM` of `iTerm.app`, `WezTerm`, or `vscode`
- `TERM` containing `kitty`
- a non-empty `VTE_VERSION` (VTE-based terminals)
- a non-empty `WT_SESSION` (Windows Terminal)

Hyperlinks are off in accessible mode, whenever stdout isn't a terminal,
and whenever color is off (`NO_COLOR`, `CLICOLOR=0`, `--color never`, or a
terminal with no color rung).

A link in a table cell that goes on to a second line stays clickable on
each one.

## Inline images

Two places draw an image straight into the terminal instead of just naming
it:

- the last image an agent generates during a [`camy
  chat`](reference/camy_chat.md) turn
- [`camy download`](reference/camy_download.md)'s post-save preview, when
  the saved file is an image

For a chat turn, the CLI only fetches images hosted on Camy's own CDN over
HTTPS, never an arbitrary host named in server text, and a fetch that fails
or times out just leaves the link line standing.

Both draw only in terminals that speak one of two protocols:

- **iTerm2** (also WezTerm, and any terminal reporting `LC_TERMINAL=iTerm2`)
  — any format the terminal can decode: PNG, JPEG, GIF, WebP.
- **kitty** (`TERM` containing `kitty`, or a non-empty `KITTY_WINDOW_ID`)
  — PNG only; other formats draw nothing extra, but the path/URL line
  already printed still stands.

Both previews are capped at 8 MB — a larger image is named but not drawn.
The chat-turn preview belongs to the one-shot `camy chat` surface only;
both the full-screen app and `--inline` print the image's link line instead
of drawing it.

Inline images never draw inside `tmux` (it re-frames the escape sequences,
so a half-drawn image would be worse than none), and never draw when
output is piped, paged, or in accessible mode. Set `CAMY_NO_INLINE_IMAGES=1`
to disable them outright — checked before any terminal detection.

## Width

`COLUMNS` comes first: when it is set to a positive integer, that is the
width `camy` uses, even inside a real terminal. Otherwise `camy` measures
the terminal itself, and falls back to 80 columns when there is nothing to
measure.

Not every surface uses the full width:

| Surface | Width |
| --- | --- |
| Lists, panes, cards, the status page | the content width: the terminal minus 4, between 36 and 120 |
| Agent prose, email bodies, `camy docs` text | the prose measure: 72, or the content width when that is narrower |
| Right-aligned rails (the command a row points at) | drop under their row below 64 columns |

Below 60 columns every list stacks: the first and last cells on one line when
they fit, the rest beneath, and a cell wider than the window wraps at its
words. In accessible mode a list that would cut a cell short takes this shape
too, so nothing is cut. Nothing is squeezed — the least important column is
dropped first, and a measured value is never truncated to make room. Widening
`COLUMNS` past the caps changes nothing but the margin.

In a table inside a reply, a cell too wide for its column goes on
underneath itself, so nothing in it is lost. A table with more columns than
the window can hold prints one row at a time instead, each cell beside its
own heading.

The full-screen app measures again when you resize the window and lays the
transcript out at the new width, so narrowing the window wraps lines and
tables instead of cutting off their ends.

## What `camy doctor` reports

[`camy doctor`](reference/camy_doctor.md) ends with two notes on the
terminal, `render` and, when camy finds no inline graphics, `terminal`.
Neither is a thing to fix, and neither affects the exit code.

```text
$ camy doctor
  ...
  · render     truecolor · dark ground (osc11) · 100 columns · hyperlinks yes
  · terminal   no inline graphics — iTerm2 and kitty draw pictures here
```

The `render` row answers "why is my output plain" in one line — the colour
rung, the ground and how it was decided (`flag`, `env`, `COLORFGBG`, `osc11`,
or `default`), the width, and whether hyperlinks are on; it ends in
`accessible` when that mode is on. The `terminal` row names two terminals
that draw the inline image previews described above.

That row is left out only when `TERM_PROGRAM` is `iTerm.app` or `TERM`
contains `kitty` — narrower than the full inline-image detection above.
WezTerm, for instance, draws images but still gets the row. When a capability
you expect is missing, see [Troubleshooting](troubleshooting.md).

## Environment variables

| Variable | Effect |
| --- | --- |
| `NO_COLOR` | any non-empty value forces color off |
| `FORCE_COLOR` | any non-empty value forces color on |
| `CLICOLOR` | `0` forces color off |
| `CLICOLOR_FORCE` | any non-empty value forces color on |
| `COLORTERM` | `truecolor`/`24bit` selects the truecolor rung |
| `TERM` | `dumb` forces color off and accessible mode; `*256color*` selects the 256-color rung |
| `CAMY_ACCESSIBLE` | `1` forces accessible (linear) output |
| `CAMY_GROUND` | `light` or `dark` picks the palette's ground; `--ground` wins over it |
| `COLORFGBG` | read as a ground hint when neither `--ground` nor `CAMY_GROUND` is set |
| `CAMY_INLINE` | `1` keeps the classic scrollback app instead of full-screen |
| `CAMY_PAGER` | pager command, highest-precedence rung |
| `PAGER` | pager command, fallback rung |
| `COLUMNS` | width override; when set to a positive integer it wins over the measured terminal width |
| `TERM_PROGRAM` | drives hyperlink and inline-image terminal detection |
| `VTE_VERSION`, `WT_SESSION` | additional hyperlink-capable-terminal signals |
| `LC_TERMINAL` | `iTerm2` selects the iTerm2 inline-image protocol |
| `KITTY_WINDOW_ID` | non-empty selects the kitty inline-image protocol |
| `TMUX` | any non-empty value disables inline images |
| `CAMY_NO_INLINE_IMAGES` | `1` disables inline image rendering outright |
| `LC_ALL`, `LC_CTYPE`, `LANG` | first non-empty one sets the UTF-8/ASCII glyph fallback |

The full variable list, including the ones that control auth, profiles, and
update behavior rather than rendering, is in
[Configuration](configuration.md).
