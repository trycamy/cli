## camy runs

what your agents did, and what they said

```
camy runs [flags]
```

### Examples

```
camy runs search "timeout"           every run that mentions it
camy runs search X --status failed   only the ones that failed
```

### Options

```
  -h, --help            help for runs
  -L, --limit int       page size (default 25, newest first) (default 25)
      --offset int      skip this many runs (the next page: --offset LIMIT)
      --source string   scheduled_agent|kernel_schedule|web_monitor|standing_goal
      --status string   running|completed|dispatched|skipped_empty|needs_attention|failed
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
* [camy runs search](camy_runs_search.md)	 - Find a run by what it did or said

