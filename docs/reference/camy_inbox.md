## camy inbox

unified inbox — list, show, reply, undo

```
camy inbox [flags]
```

### Examples

```
camy inbox                       the unified inbox, needs-you first
camy inbox --needs-you           only what's waiting on you
camy inbox show em_7f31          one email with its triage
camy inbox reply em_7f31         the grounded draft; --send puts it up for your tap in Camy
```

### Options

```
      --all             auto-paginate to the end
      --cursor string   start from a next_cursor, for scripts
  -h, --help            help for inbox
  -L, --limit int       page size, 1-200 (default: the server's 60)
      --more            the next page of the list you just saw
      --needs-you       only what's waiting on you
      --tab string      rail tab (needs-you|unread|people|newsletters|receipts|calendar|all)
      --unread          unread only
```

### Options inherited from parent commands

```
      --accessible                linear output: no spinners, boxes, or redraws
      --allow-read stringArray    let commands Camy runs also read this file or folder, for this run (repeat for more; env CAMY_LOCAL_ALLOW_READ)
      --api-url string            API origin override (env CAMY_API_URL)
      --cloud                     use the cloud VM as the default workspace even when the local bridge is live (env CAMY_CLOUD=1)
      --color string              auto|always|never (default "auto")
  -f, --force                     skip destructive-operation prompts (headless)
      --ground string             the palette's ground: dark or light (default: detected — CAMY_GROUND, COLORFGBG, the terminal)
      --ids string                hex: print the old untyped 8-hex ids instead of typed ones (1.0.3 compat)
      --inline                    classic scrollback app instead of the full-screen surface (env CAMY_INLINE=1)
      --jq string                 filter --json output with a jq expression (built in)
      --json                      machine output: stable JSON / NDJSON streams
      --no-input                  never prompt: checkpoints fail closed (exit 4), other prompts exit 2
      --no-local                  disable the local bridge entirely for this session (env CAMY_NO_LOCAL=1)
      --no-pager                  never page output
      --no-project-instructions   never read this project's AGENTS.md/CLAUDE.md into the chat session (env CAMY_NO_PROJECT_INSTRUCTIONS=1)
      --no-truncate               never truncate table/list cells (may overflow narrow terminals)
      --profile string            profile to use (env CAMY_PROFILE)
      --project-instructions      use this project's AGENTS.md/CLAUDE.md without asking, this run only (env CAMY_PROJECT_INSTRUCTIONS=1)
  -q, --quiet                     suppress non-data stderr
      --raw                       --json on a listing emits the endpoint's own envelope, not the normalised array
      --read-only                 local bridge reads only: no run_command/write_file this session (env CAMY_LOCAL_READONLY=1)
      --sandbox string            off|observe|enforce: whether the OS limits what commands Camy runs may read and change, this invocation only (default enforce where the OS can do it; env CAMY_LOCAL_SANDBOX)
      --template string           format --json output with a Go template
  -v, --verbose                   request ids + timings
```

### SEE ALSO

* [camy](camy.md)	 - Camy in your terminal — the same agent, memory, and cloud computer you run at camy.ai
* [camy inbox archive](camy_inbox_archive.md)	 - Archive (provider write-through)
* [camy inbox mark-read](camy_inbox_mark-read.md)	 - Mark read (provider write-through)
* [camy inbox outbox](camy_inbox_outbox.md)	 - Queued sends still inside their undo window
* [camy inbox read](camy_inbox_read.md)	 - Show the email, then mark it read
* [camy inbox reply](camy_inbox_reply.md)	 - Print the grounded draft; --send puts it up for your tap in Camy
* [camy inbox restore](camy_inbox_restore.md)	 - Bring archived or trashed mail back to the inbox
* [camy inbox send](camy_inbox_send.md)	 - Write a new email; it goes out once you tap Send in Camy
* [camy inbox show](camy_inbox_show.md)	 - One email with its triage
* [camy inbox snooze](camy_inbox_snooze.md)	 - Hide it until later — resurfaces to the inbox automatically
* [camy inbox trash](camy_inbox_trash.md)	 - Move to the trash (provider write-through; restore brings it back)
* [camy inbox undo](camy_inbox_undo.md)	 - Pull a queued send back before it leaves
* [camy inbox unread](camy_inbox_unread.md)	 - Mark unread (provider write-through)
* [camy inbox unsnooze](camy_inbox_unsnooze.md)	 - Bring a snoozed email back now
* [camy inbox unsubscribe](camy_inbox_unsubscribe.md)	 - Unsubscribe from the sender; prints the link when it takes a click

