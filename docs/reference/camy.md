## camy

Camy in your terminal — the same agent, memory, and cloud computer you run at camy.ai

```
camy [flags]
```

### Options

```
      --accessible                linear output: no spinners, boxes, or redraws
      --allow-read stringArray    let commands Camy runs also read this file or folder, for this run (repeat for more; env CAMY_LOCAL_ALLOW_READ)
      --api-url string            API origin override (env CAMY_API_URL)
      --cloud                     use the cloud VM as the default workspace even when the local bridge is live (env CAMY_CLOUD=1)
      --color string              auto|always|never (default "auto")
  -f, --force                     skip destructive-operation prompts (headless)
      --ground string             the palette's ground: dark or light (default: detected — CAMY_GROUND, COLORFGBG, the terminal)
  -h, --help                      help for camy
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
  -V, --version                   print version
```

### SEE ALSO

* [camy alias](camy_alias.md)	 - User-defined command aliases
* [camy api](camy_api.md)	 - Any endpoint, authenticated — the escape hatch for what the tree hasn't wrapped
* [camy approvals](camy_approvals.md)	 - the leash — approve · deny · answer
* [camy auth](camy_auth.md)	 - sign in, inspect, sign out
* [camy calls](camy_calls.md)	 - your call history, and what each call was about
* [camy canvas](camy_canvas.md)	 - what the agent built — files, sites, snapshots
* [camy capture](camy_capture.md)	 - Save text from stdin or arguments to Camy
* [camy chat](camy_chat.md)	 - talk to your agent — streams the reply and every tool call
* [camy chats](camy_chats.md)	 - Sessions: list, show, export
* [camy config](camy_config.md)	 - Settings — get, set, unset, list, edit
* [camy connectors](camy_connectors.md)	 - Your connections — accounts, servers, and what each may do
* [camy crisis](camy_crisis.md)	 - Crisis lines
* [camy device](camy_device.md)	 - Link this computer to your Camy account, and answer what Camy asks to use on it
* [camy docs](camy_docs.md)	 - the reference, in your terminal
* [camy doctor](camy_doctor.md)	 - diagnostics with fixes — exit 1 if anything fails
* [camy download](camy_download.md)	 - Save a chat attachment to disk — the handle every 📎 receipt prints
* [camy feed](camy_feed.md)	 - cards that need a decision
* [camy inbox](camy_inbox.md)	 - unified inbox — list, show, reply, undo
* [camy integrations](camy_integrations.md)	 - Connected accounts, with health
* [camy jobs](camy_jobs.md)	 - long-running work — list, show, cancel
* [camy keys](camy_keys.md)	 - list, rotate, revoke API keys
* [camy ledger](camy_ledger.md)	 - This device's own record — every call it accepted or refused
* [camy legal](camy_legal.md)	 - Camy's Terms of Service and Privacy Policy
* [camy local](camy_local.md)	 - what Camy may touch on THIS machine
* [camy mode](camy_mode.md)	 - how deep it thinks — agent · quick
* [camy plan](camy_plan.md)	 - Your plan and credits — what's left today, this month, and where to change it
* [camy profile](camy_profile.md)	 - Profiles: list, use
* [camy runs](camy_runs.md)	 - what your agents did, and what they said
* [camy schedule](camy_schedule.md)	 - recurring work — and when it fires next
* [camy status](camy_status.md)	 - what's happening right now — one glance
* [camy stop](camy_stop.md)	 - stop the resident agent, now
* [camy sweep](camy_sweep.md)	 - the inbox dial — off · shadow · suggest · auto
* [camy tasks](camy_tasks.md)	 - quick to-dos, tracked across surfaces
* [camy uninstall](camy_uninstall.md)	 - Remove the binary; asks before touching config, state, or your keychain
* [camy update](camy_update.md)	 - Update camy in place — signature-verified from the release channel
* [camy version](camy_version.md)	 - Print version
* [camy vm](camy_vm.md)	 - your cloud workspace — exec, shell, status
* [camy webhooks](camy_webhooks.md)	 - Send events to a server of yours: addresses, deliveries, retries

