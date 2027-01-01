## camy device

Link this computer to your Camy account, and answer what Camy asks to use on it

```
camy device [flags]
```

### Examples

```
camy device
```

### Options

```
  -h, --help   help for device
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
* [camy device enroll](camy_device_enroll.md)	 - Link this Mac to your Camy account; it can do nothing until you allow something
* [camy device forget](camy_device_forget.md)	 - Forget this Mac's link — its key, record and trail
* [camy device install](camy_device_install.md)	 - Start Camy on this Mac by itself from now on (from the Camy app)
* [camy device logs](camy_device_logs.md)	 - What Camy wrote while it ran on this Mac
* [camy device resume](camy_device_resume.md)	 - Let Camy run on this computer again after camy stop
* [camy device scope](camy_device_scope.md)	 - Grant, remove, or list what a linked computer may touch
* [camy device status](camy_device_status.md)	 - This Mac's link to Camy: what it may touch, and when it last connected
* [camy device uninstall](camy_device_uninstall.md)	 - Stop Camy on this Mac, and don't start it by itself again

