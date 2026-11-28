# Demo Commands (copy-paste)

Run everything from the repository root with the virtual environment active.

```powershell
Set-ExecutionPolicy -Scope Process Bypass
```

## 1. MCP demo

### Presentation (one line each)

```powershell
. .\demo\mcp-demo\Start-ArgusDemo.ps1; Start-ArgusDemo                 # manual, press Enter per step
. .\demo\mcp-demo\Start-ArgusDemo.ps1; Start-ArgusDemo -Voice          # with voice narration
. .\demo\mcp-demo\Start-ArgusDemo.ps1; Start-ArgusDemo -Auto -Delay 2  # automatic
. .\demo\mcp-demo\Start-ArgusDemo.ps1; Start-ArgusDemo -NoOpen         # dry run, no windows
. .\demo\mcp-demo\Start-ArgusDemo.ps1; Start-ArgusDemo -Full -Extras   # everything
```

| Option | Effect |
|---|---|
| `-Auto -Delay N` | run without pressing Enter, N seconds between steps |
| `-NoOpen` | skip steps that open windows (Notepad, Calculator, browser) |
| `-Voice` | speak each section title |
| `-Full` | all steps (default is the short demo) |
| `-Extras` | screenshot, window list, password, speed test, web automation |

In manual mode the file-delete step asks you to type `DELETE` live. It is skipped in `-Auto` mode.

### Ask Argus in plain English

```powershell
Ask-Argus play lofi music on youtube
Ask-Argus open github.com
Ask-Argus system health
Ask-Argus wifi signal
Ask-Argus take screenshot
```

### Single CLI commands

```powershell
.\start_argus_local.bat --help
.\start_argus_local.bat info
.\start_argus_local.bat health
.\start_argus_local.ps1 mcp list
.\start_argus_local.ps1 mcp list --filter wifi
.\start_argus_local.bat open notepad
.\start_argus_local.bat list downloads
```

### Single MCP tool calls

Every `mcp call` asks you to type `CALL`. Piping it skips the prompt:

```powershell
"CALL" | .\start_argus_local.ps1 mcp call open_youtube_with_search --args '{"search_query":"lofi music"}'
"CALL" | .\start_argus_local.ps1 mcp call check_website_status --args '{"urls":"https://example.com,https://github.com"}'
"CALL" | .\start_argus_local.ps1 mcp call fetch_web_content --args '{"url":"https://example.com"}'
"CALL" | .\start_argus_local.ps1 mcp call system_health_check --args '{}'
"CALL" | .\start_argus_local.ps1 mcp call monitor_for_security_issues --args '{}'
```

Open a website in Chrome (use the full path; plain `chrome` is not on PATH on some machines):

```powershell
"CALL" | .\start_argus_local.ps1 mcp call open_app_with_url --args '{"app_name":"C:\\Program Files\\Google\\Chrome\\Application\\chrome.exe","url":"https://www.youtube.com"}'
```

Show the safety gate (a wrong confirmation blocks the tool):

```powershell
"NO" | .\start_argus_local.ps1 mcp call get_system_info --args '{}'
```

## 2. ML model demo (GUI agent)

### Presentation

```powershell
. .\demo\agent-demo\Start-AgentDemo.ps1; Test-Challenges               # dry run, mark each question y/n
. .\demo\agent-demo\Start-AgentDemo.ps1; Start-AgentDemo               # real demo
. .\demo\agent-demo\Start-AgentDemo.ps1; Start-AgentDemo -VersusBC     # BC vs DAgger on challenge questions
. .\demo\agent-demo\Start-AgentDemo.ps1; Start-AgentDemo -SkipChallenge
. .\demo\agent-demo\Start-AgentDemo.ps1; Start-AgentDemo -PerTier 3    # up to 3 verified questions per level
```

### Challenge bank

| Level | Instructions |
|---|---|
| Medium | `12 x 12`, `15 + 27`, `100 - 37` |
| Hard | `123 + 456`, `144 / 12`, `25 x 4 + 8`, `12 x 12 - 44`, `7 squared + 1` |
| Stretch | `12 x 12 x 2`, `100 / 4 + 5` |
| Tour | `square root of 81`, `reciprocal of 4`, `50 percent of 200`, `negate 9` |
| Grand | `square root of 64, square it, minus 60, reciprocal, times 8, negate, plus 12, divided by 4` (= 2.5) |
| Boss | `98765 x 4321 - 1234567` (= 425,528,998) |
| Paint | `Open Paint and draw a line` |
| Notepad | `Open Notepad and type Hello World` |

Edit the list at the top of `Start-AgentDemo.ps1` to add or remove questions. Avoid mixed-precedence questions such as `2 + 3 x 4`: the standard Windows calculator evaluates left to right and shows 20.

### Individual agent commands

```powershell
python -m argus.core run --ckpt checkpoints/bc_d2.pt --instruction "Open Notepad" --task open_app --no-ask
python -m argus.core run --ckpt checkpoints/bc_v5.pt --instruction "7 squared" --task calculator --no-ask   # BC only
python -m argus.core run --ckpt checkpoints/bc_d2.pt --instruction "7 squared" --task calculator --no-ask   # BC + DAgger
python -m argus.core run --ckpt checkpoints/bc_p2.pt --instruction "Open Paint and draw a zigzag" --task paint --no-ask
python -m argus.core compare --levels 6 --aim model --base bc_v5.pt
```

## 3. Troubleshooting

| Problem | Fix |
|---|---|
| `running scripts is disabled` | `Set-ExecutionPolicy -Scope Process Bypass` |
| Chrome step fails with `WinError 2` | pass the full `chrome.exe` path in `app_name` (see above) |
| A tool call says `Cancelled; the MCP tool was not called` | the `CALL` confirmation was not received; pipe `"CALL" \|` or type it |
| Output is full of warnings and INFO logs | harmless startup logs; the demo hides them on passing steps |
| ML demo picks the wrong repo folder | the scripts fall back to `D:\argus2.o`; run from the repo root |
