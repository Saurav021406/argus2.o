# Argus Demo Kit

Two terminal demos for presenting the project, both written in PowerShell:

| Demo | What it shows | Script |
|---|---|---|
| **MCP demo** | Argus 2.0 local MCP agent: 200+ tools, safety confirmation, system/network/security tools, web + file automation | `mcp-demo/Start-ArgusDemo.ps1` |
| **ML model demo** | GUI agent trained with imitation learning: Behavioural Cloning (BC) vs BC + DAgger on Notepad, Calculator and Paint | `agent-demo/Start-AgentDemo.ps1` |

## Requirements

- Windows 10/11, PowerShell (7 recommended)
- Project virtual environment activated (`.venv`)
- Run from the repository root (the scripts auto-detect it; fallback is `D:\argus2.o`)
- MCP demo: `start_argus_local.bat` and `start_argus_local.ps1` present, Chrome installed
- ML demo: checkpoints `checkpoints/bc_v5.pt` (BC only), `checkpoints/bc_d2.pt` (BC + DAgger), `checkpoints/bc_p2.pt` (Paint) and `python -m argus.core` working

If scripts are blocked, run this once per terminal:

```powershell
Set-ExecutionPolicy -Scope Process Bypass
```

## Quick start

**MCP demo**

```powershell
. .\demo\mcp-demo\Start-ArgusDemo.ps1
Start-ArgusDemo -NoOpen      # dry run first (no windows opened)
Start-ArgusDemo -Voice       # real presentation (Argus speaks each section)
```

**ML model demo**

```powershell
. .\demo\agent-demo\Start-AgentDemo.ps1
Test-Challenges              # dry run: mark each hard question y/n
Start-AgentDemo              # real presentation
```

See [COMMANDS.md](COMMANDS.md) for every command and option.

## What the MCP demo covers

1. System snapshot, CLI info and health check
2. Tool discovery: lists all registered tools, groups them by category, keyword search
3. Open apps/folders, folder listing
4. Safe file lifecycle (create, delete with typed confirmation, verify)
5. Apps and websites through MCP tool calls, web content fetch, uptime check
6. Fetch → save → open pipeline
7. Human-in-the-loop safety gate: a wrong confirmation (`NO`) blocks the tool
8. Mission Control: system info, security scan, WiFi signal, ML engine status and prediction
9. Scoreboard (PASS/FAIL per step), HTML report and transcript in `demo-logs/`

Default mode is short (about 24 steps). `-Full` runs everything, `-Extras` adds screenshot, window list, password generator, speed test and web automation.

## What the ML demo covers

1. Open Notepad from a plain instruction
2. Calculator with BC only (expected to be wrong)
3. Same question with BC + DAgger (expected to be right)
4. An unseen question (`7 x 9`)
5. Paint: zigzag
6. Challenge round (calculator levels Medium/Hard/Stretch, a full calculator tour, a grand multi-operation question, a Boss question, Paint line, Notepad typing)
7. Statistical comparison of BC vs DAgger with confidence intervals and p-value (`python -m argus.core compare`)

The challenge round runs only the questions you marked correct during `Test-Challenges`, so the live demo does not depend on luck. Questions that failed are good material for a "limitations / future work" slide.

## Notes

- Add `demo-logs/` to `.gitignore`; the demos write reports and transcripts there.
- Do not touch the mouse or keyboard while the ML demo is running; the agent controls them.
- Some tools may need arguments or extra setup (for example ChromeDriver for web automation). Check the scoreboard after a dry run.
