<#
  ARGUS 2.0 - MCP LIVE DEMO
  Usage:
    . .\Start-ArgusDemo.ps1
    Start-ArgusDemo                 # manual mode (Enter dabao har step par)
    Start-ArgusDemo -Auto -Delay 3  # auto mode
    Start-ArgusDemo -NoOpen         # GUI windows (notepad, calculator) skip
    Start-ArgusDemo -Voice          # Argus har section bolta hai (Windows TTS)
    Start-ArgusDemo -Full           # saare steps (default: chhota presentation demo)
    Start-ArgusDemo -Extras         # screenshot, windows list, password, speed test, web automation
    Ask-Argus play lofi music on youtube   # English se command
#>

# Repo root auto-detect (demo/<folder>/ se do level upar). Na mile to D:\argus2.o use hoga.
$script:ArgusRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
if (-not ((Test-Path (Join-Path $script:ArgusRoot "start_argus_local.bat")) -or (Test-Path (Join-Path $script:ArgusRoot "argus")))) {
    $script:ArgusRoot = "D:\argus2.o"
}


function Start-ArgusDemo {
    param(
        [switch]$Auto,
        [int]$Delay = 3,
        [switch]$NoOpen,
        [switch]$Voice,
        [switch]$Extras,
        [switch]$Full,
        [string]$Root = $script:ArgusRoot
    )

    $bat = Join-Path $Root "start_argus_local.bat"
    $ps1 = Join-Path $Root "start_argus_local.ps1"
    $logDir = Join-Path $Root "demo-logs"
    New-Item -ItemType Directory -Force -Path $logDir | Out-Null
    $stamp = Get-Date -Format "yyyyMMdd-HHmmss"
    $reportPath = Join-Path $logDir "argus-demo-report-$stamp.html"
    $sandbox = Join-Path (Join-Path $HOME "Downloads") "argus-sandbox-$stamp"

    $results = New-Object System.Collections.ArrayList
    $state = @{ Last = ""; Tools = @() }
    $demoWatch = [System.Diagnostics.Stopwatch]::StartNew()

    Set-Location $Root

    # Argus emoji (UP, WEBSITE STATUS...) print karta hai; captured/piped output mein UTF-8 force karo
    $env:PYTHONIOENCODING = "utf-8"
    $env:PYTHONUTF8 = "1"
    $env:PYTHONWARNINGS = "ignore"
    try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8; $OutputEncoding = [System.Text.Encoding]::UTF8 } catch {}

    try { Start-Transcript -Path (Join-Path $logDir "transcript-$stamp.txt") | Out-Null } catch {}

    # ---------- UI helpers ----------
    function Type-Text($text, $color = "White", $ms = 12) {
        foreach ($ch in $text.ToCharArray()) {
            Write-Host -NoNewline $ch -ForegroundColor $color
            Start-Sleep -Milliseconds $ms
        }
        Write-Host ""
    }

    function Speak($text) {
        if (-not $Voice) { return }
        try {
            Add-Type -AssemblyName System.Speech
            $syn = New-Object System.Speech.Synthesis.SpeechSynthesizer
            $syn.Speak($text)
            $syn.Dispose()
        } catch {}
    }

    function Mcp($tool, $json = '{}') {
        "CALL" | & $ps1 mcp call $tool --args $json
    }

    function Show-Section($num, $title, $subtitle) {
        Speak "Section $num. $title"
        Write-Host ""
        Write-Host ("=" * 70) -ForegroundColor DarkCyan
        Write-Host ("  [{0}] {1}" -f $num, $title.ToUpper()) -ForegroundColor Cyan
        Write-Host ("      {0}" -f $subtitle) -ForegroundColor DarkGray
        Write-Host ("=" * 70) -ForegroundColor DarkCyan
    }

    function Invoke-Step {
        param([string]$Label, [scriptblock]$Code, [switch]$Quiet, [switch]$Live)
        Write-Host ""
        Write-Host ">> $Label" -ForegroundColor Yellow
        Write-Host ("   $ " + ($Code.ToString().Trim() -replace "\s+", " ")) -ForegroundColor DarkGray
        if ($Auto) { Start-Sleep -Seconds $Delay }
        else { Read-Host "   [Enter dabao]" | Out-Null }

        $global:LASTEXITCODE = 0
        $ok = $true
        $out = ""
        $sw = [System.Diagnostics.Stopwatch]::StartNew()
        try {
            if ($Live) {
                # Interactive: prompt screen par dikhta hai, presenter khud type karta hai
                & $Code
                if ($LASTEXITCODE -ne 0) { $ok = $false }
            } else {
                $out = (& $Code 2>&1 | Out-String).TrimEnd()
                if ($LASTEXITCODE -ne 0) { $ok = $false }
            }
        } catch {
            $ok = $false
            $out = "ERROR: $_"
        }
        $sw.Stop()

        $exitCode = $LASTEXITCODE

        # Argus ke startup logs (warnings, ML INFO banner) PASS hone par chhupao; FAIL par sab dikhao
        if ($ok -and $out) {
            $noise = 'IncompleteFieldDefinitionWarning|^\s*warnings\.warn|argus_server\.py:\d+|^\s{12,}\S|FIRST-TIME SETUP|start_ml_monitoring\(\)|After first activation|^\[\d\d/\d\d/\d\d \d\d:\d\d:\d\d\]|\sINFO\s'
            $out = (($out -split "`r?`n") | Where-Object { $_ -notmatch $noise }) -join "`n"
        }

        if ((-not $Quiet -or -not $ok) -and $out) {
            $limit = $(if ($ok) { 22 } else { 40 })
            $lineColor = $(if ($ok) { "Gray" } else { "DarkYellow" })
            $lines = $out -split "`r?`n"
            $lines | Select-Object -First $limit | ForEach-Object { Write-Host "   | $_" -ForegroundColor $lineColor }
            if ($lines.Count -gt $limit) {
                Write-Host ("   | ... (+{0} more lines)" -f ($lines.Count - $limit)) -ForegroundColor DarkGray
            }
        }
        if ($ok) { Write-Host ("   [PASS] {0} ms" -f $sw.ElapsedMilliseconds) -ForegroundColor Green }
        else     { Write-Host ("   [FAIL] {0} ms (exit code: {1})" -f $sw.ElapsedMilliseconds, $exitCode) -ForegroundColor Red }

        $state.Last = $out
        [void]$results.Add([pscustomobject]@{
            Step = $Label
            Status = $(if ($ok) { "PASS" } else { "FAIL" })
            Ms = $sw.ElapsedMilliseconds
        })
    }

    function Close-Apps {
        Start-Sleep -Seconds 1
        foreach ($p in "notepad", "CalculatorApp", "Calculator", "win32calc") {
            Stop-Process -Name $p -ErrorAction SilentlyContinue -Force
        }
    }

    try {
        # ---------- BANNER ----------
        Clear-Host
        $banner = @"
    _    ____  ____ _   _ ____    ____   ___
   / \  |  _ \/ ___| | | / ___|  |___ \ / _ \
  / _ \ | |_) | |  _| | | \___ \    __) | | | |
 / ___ \|  _ <| |_| | |_| |___) |  / __/| |_| |
/_/   \_\_| \_\\____|\___/|____/  |_____|\___/
"@
        Write-Host $banner -ForegroundColor Green
        Type-Text "  Local MCP Agent  |  Automate. Discover. Control." Cyan 15
        Write-Host ""

        # ---------- 0. SYSTEM SNAPSHOT ----------
        Show-Section 0 "System Snapshot" "Argus kis machine par chal raha hai"
        Invoke-Step "Environment dashboard" {
            $os  = Get-CimInstance Win32_OperatingSystem
            $cpu = Get-CimInstance Win32_Processor | Select-Object -First 1
            $ramT = [math]::Round($os.TotalVisibleMemorySize / 1MB, 1)
            $ramF = [math]::Round($os.FreePhysicalMemory / 1MB, 1)
            "User      : $env:USERNAME @ $env:COMPUTERNAME"
            "OS        : $($os.Caption) ($($os.OSArchitecture))"
            "CPU       : $($cpu.Name.Trim())"
            "RAM       : $ramF GB free / $ramT GB total"
            "PowerShell: $($PSVersionTable.PSVersion)"
            "Time      : $(Get-Date -Format 'dddd, dd MMM yyyy HH:mm:ss')"
        }

        # ---------- 1. BASICS ----------
        Show-Section 1 "Start & Health" "CLI ready hai ya nahi"
        if ($Full) { Invoke-Step "CLI help" { & $bat --help } }
        Invoke-Step "Basic info"    { & $bat info }
        Invoke-Step "Health check"  { & $bat health }

        # ---------- 2. TOOL DISCOVERY ----------
        Show-Section 2 "MCP Tool Discovery" "Argus apne tools khud batata hai - dynamic registry"
        Invoke-Step "Saare local MCP tools" { & $ps1 mcp list }
        $all = $state.Last
        $count = ($all -split "`r?`n" | Where-Object { $_.Trim() -ne "" }).Count
        Write-Host ""
        Write-Host ("   >> Registry mein approx {0} output lines (tools + descriptions)" -f $count) -ForegroundColor Magenta

        $toolTotal = $count
        if ($all -match '(\d+) tool\(s\)') { $toolTotal = [int]$Matches[1] }
        Write-Host ("   >> Total registered tools: {0}" -f $toolTotal) -ForegroundColor Magenta
        Speak "Argus has $toolTotal tools registered."
        $catMap = [ordered]@{
            "WiFi"          = '^wifi_'
            "Spotify"       = '^spotify_'
            "Display"       = '^monitor_(status|list|brightness|set|display|resolution|power|color)'
            "ML / AI"       = 'ml_|^train_|^predict_|retrain|auto_optimize|automation_recommendations|^record_'
            "Office"        = '^(office|word|excel|powerpoint|outlook)_'
            "UI control"    = '^(click|type_text|send_keyboard|scroll|drag|move_mouse|get_mouse|find_image|focus_window|get_window|take_screenshot)'
            "Web"           = 'web_automation|^navigate_to|^find_and_click|^type_in_element|^get_page_title|fetch_web|check_website|^open_'
            "Network"       = 'network|dns|firewall|bluetooth|scan_open_ports'
            "Windows admin" = 'service|registry|event_log|task_scheduler|windows_|^drivers|certificates|^user_|device_manager|system_file'
        }
        $catCount = [ordered]@{}
        $names = [regex]::Matches($all, '(?m)^([a-z][a-z0-9_]*):') | ForEach-Object { $_.Groups[1].Value }
        foreach ($n in $names) {
            $placed = "Other"
            foreach ($c in $catMap.Keys) { if ($n -match $catMap[$c]) { $placed = $c; break } }
            if (-not $catCount.Contains($placed)) { $catCount[$placed] = 0 }
            $catCount[$placed] = $catCount[$placed] + 1
        }
        Write-Host ""
        Write-Host "   >> Tool categories (approx):" -ForegroundColor Yellow
        foreach ($c in ($catCount.GetEnumerator() | Sort-Object Value -Descending)) {
            Write-Host ("   {0,-14} {1,3}  {2}" -f $c.Key, $c.Value, ("#" * [math]::Ceiling($c.Value / 2))) -ForegroundColor Cyan
        }

        Write-Host ""
        Write-Host ">> Capability heatmap (keyword search across tools)" -ForegroundColor Yellow
        if (-not $Auto) { Read-Host "   [Enter dabao]" | Out-Null } else { Start-Sleep -Seconds $Delay }
        $keywords = $(if ($Full) { "wifi", "spotify", "monitor", "network", "firewall", "ml", "screenshot", "web" } else { "wifi", "spotify", "ml", "network" })
        foreach ($k in $keywords) {
            $r = (& $ps1 mcp list --filter $k 2>&1 | Out-String)
            $n = ($r -split "`r?`n" | Where-Object { $_.Trim() -ne "" }).Count
            $bar = "#" * [math]::Min($n, 40)
            Write-Host ("   {0,-12} {1,3}  {2}" -f $k, $n, $bar) -ForegroundColor Cyan
        }
        [void]$results.Add([pscustomobject]@{ Step = "Capability heatmap"; Status = "PASS"; Ms = 0 })

        # ---------- 3. OPEN ----------
        Show-Section 3 "Natural Commands" "Ek line mein apps aur folders kholna"
        if ($NoOpen) {
            Write-Host "   (NoOpen mode: GUI steps skipped)" -ForegroundColor DarkGray
        } else {
            Invoke-Step "Open Notepad"     { & $bat open notepad }
            Invoke-Step "Open Calculator"  { & $bat open calculator }
            Close-Apps
            if ($Full) {
                Invoke-Step "Open Downloads"   { & $bat open downloads }
                Invoke-Step "Open Desktop"     { & $bat open ([Environment]::GetFolderPath('Desktop')) }
                Invoke-Step "Open Documents"   { & $bat open documents }
                Invoke-Step "Open Home"        { & $bat open home }
            }
        }

        # ---------- 4. LISTING ----------
        Show-Section 4 "Folder Intelligence" "Kisi bhi folder ko terminal se explore karo"
        Invoke-Step "Downloads (default)" { & $bat list }
        if ($Full) {
            Invoke-Step "Desktop"             { & $bat list ([Environment]::GetFolderPath('Desktop')) }
            Invoke-Step "Project folder"      { & $bat list $Root }
        }

        # ---------- 5. SANDBOX ----------
        Show-Section 5 "Safe File Lifecycle" "Create > List > Delete > Verify (sirf demo sandbox mein)"
        Invoke-Step "Sandbox + sample files banao" {
            New-Item -ItemType Directory -Force -Path $sandbox | Out-Null
            1..3 | ForEach-Object { "Argus demo file $_" | Set-Content (Join-Path $sandbox "report$_.txt") }
            "Created in: $sandbox"
        }
        if ($Full) { Invoke-Step "Argus se sandbox list karo" { & $bat list $sandbox } }
        if ($Auto) {
            Write-Host ""
            Write-Host "   (Auto mode: delete mein DELETE type karna padta hai, isliye ye step skip hai. Manual mode mein live dikhao.)" -ForegroundColor DarkGray
        } else {
            Write-Host ""
            Write-Host "   >> Delete ka safety prompt aayega. Teacher ke saamne DELETE type karke Enter dabao." -ForegroundColor Magenta
            Invoke-Step "Argus se ek exact file delete (live confirm)" -Live { & $bat delete (Join-Path $sandbox "report2.txt") }
            Invoke-Step "Verify: report2.txt nahi hona chahiye" {
                if (Test-Path (Join-Path $sandbox "report2.txt")) { throw "File abhi bhi hai (confirm nahi hua?)" }
                "Confirmed deleted. Remaining:"
                Get-ChildItem $sandbox | Select-Object -ExpandProperty Name
            }
        }

        # ---------- 6. APPS & WEB ----------
        Show-Section 6 "Apps & Websites via MCP" "Direct tool calls with JSON arguments"
        if (-not $NoOpen) {
            if ($Full) {
                Invoke-Step "open_app_with_url: notepad" {
                    "CALL" | & $ps1 mcp call open_app_with_url --args '{"app_name":"notepad"}'
                }
                Close-Apps
            }
            $chromePath = $null
            foreach ($rk in 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths\chrome.exe', 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths\chrome.exe') {
                $p = (Get-ItemProperty $rk -ErrorAction SilentlyContinue).'(default)'
                if ($p -and (Test-Path $p)) { $chromePath = $p; break }
            }
            if (-not $chromePath) { $chromePath = "chrome" }
            $chromeArgs = @{ app_name = $chromePath; url = "https://example.com" } | ConvertTo-Json -Compress
            Invoke-Step "open_app_with_url: chrome + website" {
                "CALL" | & $ps1 mcp call open_app_with_url --args $chromeArgs
            }
            Invoke-Step "open_youtube_with_search: lofi music" {
                "CALL" | & $ps1 mcp call open_youtube_with_search --args '{"search_query":"lofi music"}'
            }
        }

        # ---------- 7. WEB INTELLIGENCE ----------
        Show-Section 7 "Web Intelligence" "Bina browser khole internet se data lana"
        Invoke-Step "fetch_web_content (browserless)" {
            "CALL" | & $ps1 mcp call fetch_web_content --args '{"url":"https://example.com"}'
        }
        $fetched = $state.Last
        $fetchOk = ($results[$results.Count - 1].Status -eq "PASS")

        Invoke-Step "check_website_status: 4 sites ek saath" {
            Mcp "check_website_status" '{"urls":"https://example.com,https://github.com,https://www.wikipedia.org,https://www.google.com"}'
        }

        # ---------- 8. PIPELINE ----------
        Show-Section 8 "End-to-End Automation Pipeline" "Fetch > Process > Save > Open - ek hi flow mein"
        $notes = Join-Path $sandbox "web-summary.txt"
        Invoke-Step "Pipeline: web content ko file mein save karo" {
            if (-not $fetchOk) { throw "fetch_web_content fail hua, isliye pipeline ruk gaya" }
            $header = @(
                "ARGUS AUTO-GENERATED WEB SUMMARY",
                "Generated : $(Get-Date)",
                "Source    : https://example.com",
                ("-" * 50)
            )
            ($header + $fetched) | Set-Content $notes
            "Saved: $notes  ($((Get-Item $notes).Length) bytes)"
        }
        if (-not $NoOpen) {
            Invoke-Step "Pipeline: Argus se saved file kholo" { & $bat open $notes }
            Close-Apps
        }

        # ---------- 9. BROWSER AUTOMATION ----------
        if ($Full) {
            Show-Section 9 "Browser Automation" "Agent ke browser control tools (auto-discovered)"
            Invoke-Step "Browser-related tools dhoondho" { & $ps1 mcp list --filter browser }
        }
        # Apne exact tool names mil jaye to yahan add karo:
        # Invoke-Step "Browser tool call" { "CALL" | & $ps1 mcp call <tool_name> --args '{...}' }

        # ---------- 10. SAFETY GATE ----------
        Show-Section 10 "Human-in-the-loop Safety Gate" "Galat confirmation de to tool BLOCK ho jata hai"
        Invoke-Step "Galat confirmation ('NO') - tool run nahi hona chahiye" {
            $r = ("NO" | & $ps1 mcp call get_system_info --args '{}' 2>&1 | Out-String)
            $r.Trim()
            $global:LASTEXITCODE = 0
            if ($r -notmatch "Cancelled") { throw "Safety gate trigger nahi hua" }
        }

        # ---------- 11. MISSION CONTROL ----------
        Show-Section 11 "Mission Control" "Real Windows tools: health, security, network aur AI"
        Invoke-Step "get_system_info (sahi CALL ke saath chalta hai)" { Mcp "get_system_info" }
        if ($Full) {
            Invoke-Step "system_health_check" { Mcp "system_health_check" }
            Invoke-Step "system_uptime"       { Mcp "system_uptime" }
        }
        Invoke-Step "monitor_for_security_issues (security scan)" { Mcp "monitor_for_security_issues" }
        if ($Full) {
            Invoke-Step "firewall_status_summary"  { Mcp "firewall_status_summary" }
            Invoke-Step "network_adapters_summary" { Mcp "network_adapters_summary" }
        }
        Invoke-Step "wifi_signal_strength"                { Mcp "wifi_signal_strength" }
        Invoke-Step "get_ml_stats (Argus ka ML engine)"   { Mcp "get_ml_stats" }
        if ($Full) {
            Invoke-Step "get_automation_recommendations (AI suggestions)" { Mcp "get_automation_recommendations" }
        }
        Invoke-Step "predict_next_action (AI prediction)" { Mcp "predict_next_action" }

        # ---------- 12. EXTRAS ----------
        if ($Extras) {
            Show-Section 12 "Extras" "Screen, windows, utilities, browser automation"
            Invoke-Step "get_window_list"      { Mcp "get_window_list" }
            Invoke-Step "take_screenshot"      { Mcp "take_screenshot" }
            Invoke-Step "generate_password"    { Mcp "generate_password" }
            Invoke-Step "network_speed_test"   { Mcp "network_speed_test" }
            if (-not $NoOpen) {
                Invoke-Step "start_web_automation"  { Mcp "start_web_automation" }
                Invoke-Step "navigate_to_url"       { Mcp "navigate_to_url" '{"url":"https://example.com"}' }
                Invoke-Step "get_page_title"        { Mcp "get_page_title" }
                Invoke-Step "close_web_automation"  { Mcp "close_web_automation" }
            }
        }

        # ---------- 13. CLEANUP ----------
        Show-Section 13 "Cleanup" "Demo ka koi nishaan nahi chhodna"
        Invoke-Step "Sandbox hatao" {
            Remove-Item $sandbox -Recurse -Force -ErrorAction SilentlyContinue
            if (Test-Path $sandbox) { throw "Cleanup fail" } else { "Sandbox removed." }
        }
    }
    finally {
        $demoWatch.Stop()

        # ---------- SCOREBOARD ----------
        $pass = ($results | Where-Object Status -eq "PASS").Count
        $fail = ($results | Where-Object Status -eq "FAIL").Count
        $total = $results.Count
        $pct = if ($total) { [math]::Round(100 * $pass / $total) } else { 0 }

        Write-Host ""
        Write-Host ("=" * 70) -ForegroundColor Green
        Write-Host "  DEMO SCOREBOARD" -ForegroundColor Green
        Write-Host ("=" * 70) -ForegroundColor Green
        $results | Format-Table Step, Status, Ms -AutoSize | Out-String | Write-Host
        $barFill = "#" * [math]::Floor($pct / 4)
        $barEmpty = "-" * (25 - $barFill.Length)
        Write-Host ("  Success rate : [{0}{1}] {2}%" -f $barFill, $barEmpty, $pct) -ForegroundColor Green
        Write-Host ("  Steps        : {0} total | {1} passed | {2} failed" -f $total, $pass, $fail) -ForegroundColor White
        Write-Host ("  Total time   : {0:N1} sec" -f $demoWatch.Elapsed.TotalSeconds) -ForegroundColor White

        # ---------- HTML REPORT ----------
        try {
            $rows = ($results | ForEach-Object {
                $cls = if ($_.Status -eq "PASS") { "pass" } else { "fail" }
                "<tr><td>$([System.Net.WebUtility]::HtmlEncode($_.Step))</td><td class='$cls'>$($_.Status)</td><td>$($_.Ms) ms</td></tr>"
            }) -join "`n"
            $html = @"
<!DOCTYPE html><html><head><meta charset="utf-8"><title>Argus 2.0 Demo Report</title>
<style>
body{font-family:Segoe UI,Arial,sans-serif;background:#0d1117;color:#e6edf3;margin:0;padding:40px}
h1{color:#58a6ff;margin-bottom:4px} .sub{color:#8b949e;margin-bottom:24px}
.cards{display:flex;gap:16px;margin-bottom:24px}
.card{background:#161b22;border:1px solid #30363d;border-radius:10px;padding:16px 24px;min-width:140px}
.card b{display:block;font-size:28px;color:#3fb950} .card span{color:#8b949e;font-size:13px}
table{border-collapse:collapse;width:100%;background:#161b22;border-radius:10px;overflow:hidden}
th,td{padding:10px 14px;text-align:left;border-bottom:1px solid #30363d}
th{background:#21262d;color:#58a6ff} .pass{color:#3fb950;font-weight:bold} .fail{color:#f85149;font-weight:bold}
</style></head><body>
<h1>ARGUS 2.0 - MCP Demo Report</h1>
<div class="sub">Generated $(Get-Date -Format 'dd MMM yyyy HH:mm:ss') on $env:COMPUTERNAME</div>
<div class="cards">
<div class="card"><b>$total</b><span>Total steps</span></div>
<div class="card"><b>$pass</b><span>Passed</span></div>
<div class="card"><b>$fail</b><span>Failed</span></div>
<div class="card"><b>$pct%</b><span>Success rate</span></div>
<div class="card"><b>$([math]::Round($demoWatch.Elapsed.TotalSeconds,1))s</b><span>Total time</span></div>
</div>
<table><tr><th>Step</th><th>Status</th><th>Time</th></tr>
$rows
</table></body></html>
"@
            Set-Content -Path $reportPath -Value $html -Encoding UTF8
            Write-Host ("  HTML report  : {0}" -f $reportPath) -ForegroundColor Cyan
            if (-not $NoOpen) { Start-Process $reportPath }
        } catch { Write-Host "  Report generate nahi ho paya: $_" -ForegroundColor Red }

        Write-Host ""
        Type-Text "  Demo complete. Thank you!" Green 25
        Speak "Demo complete. Thank you!"
        try { Stop-Transcript | Out-Null } catch {}
    }
}

function Ask-Argus {
    <#
      English se Argus ko command do:
        Ask-Argus play lofi music on youtube
        Ask-Argus open github.com
        Ask-Argus system health
        Ask-Argus wifi signal
        Ask-Argus take screenshot
    #>
    param(
        [Parameter(Mandatory = $true, ValueFromRemainingArguments = $true)][string[]]$Words,
        [string]$Root = $script:ArgusRoot
    )
    $q = ($Words -join " ").ToLower().Trim()
    $ps1 = Join-Path $Root "start_argus_local.ps1"

    function Run($tool, $json = '{}') {
        Write-Host ("Argus understood -> {0} {1}" -f $tool, $json) -ForegroundColor Cyan
        "CALL" | & $ps1 mcp call $tool --args $json
    }
    function Chrome {
        foreach ($rk in 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths\chrome.exe', 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths\chrome.exe') {
            $p = (Get-ItemProperty $rk -ErrorAction SilentlyContinue).'(default)'
            if ($p -and (Test-Path $p)) { return $p }
        }
        return "chrome"
    }

    if ($q -match 'youtube' -and $q -match '^(play|search|find)\s+(.+?)(\s+on\s+youtube)?$') {
        Run "open_youtube_with_search" (@{ search_query = $Matches[2] } | ConvertTo-Json -Compress)
    }
    elseif ($q -match '^(open|go to|visit)\s+(\S+\.\S+)$') {
        $u = $Matches[2]; if ($u -notmatch '^https?://') { $u = "https://$u" }
        Run "open_app_with_url" (@{ app_name = (Chrome); url = $u } | ConvertTo-Json -Compress)
    }
    elseif ($q -match '^open\s+notepad')   { Run "open_app_with_url" '{"app_name":"notepad"}' }
    elseif ($q -match 'health')            { Run "system_health_check" }
    elseif ($q -match 'uptime')            { Run "system_uptime" }
    elseif ($q -match 'security')          { Run "monitor_for_security_issues" }
    elseif ($q -match 'firewall')          { Run "firewall_status_summary" }
    elseif ($q -match 'wifi.*(signal|strength)') { Run "wifi_signal_strength" }
    elseif ($q -match 'wifi')              { Run "wifi_scan_networks" }
    elseif ($q -match 'screenshot')        { Run "take_screenshot" }
    elseif ($q -match 'speed')             { Run "network_speed_test" }
    elseif ($q -match 'password')          { Run "generate_password" }
    elseif ($q -match 'system info|specs') { Run "get_system_info" }
    elseif ($q -match 'predict|next action') { Run "predict_next_action" }
    elseif ($q -match 'recommend')         { Run "get_automation_recommendations" }
    else {
        $kw = ($q -split '\s+' | Where-Object { $_.Length -gt 3 } | Select-Object -Last 1)
        Write-Host "Samajh nahi aaya. Is keyword se milte tools: '$kw'" -ForegroundColor Yellow
        & $ps1 mcp list --filter $kw
    }
}

# Auto-run hint
Write-Host "Loaded. Run: Start-ArgusDemo   (options: -Auto -Delay 3 -NoOpen -Voice -Extras)  |  Ask-Argus <english command>" -ForegroundColor Green
