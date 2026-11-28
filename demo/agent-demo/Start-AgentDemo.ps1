<#
  GUI AGENT DEMO  (BC vs BC + DAgger)

  Pehli baar (presentation se pehle):
      . .\Start-AgentDemo.ps1
      Test-Challenges            # har hard question ek baar chalao, y/n batao
  Presentation:
      Start-AgentDemo            # 7 steps, challenge round mein sirf verified questions
      Start-AgentDemo -VersusBC  # challenge round mein BC model bhi chalega (comparison)
      Start-AgentDemo -SkipChallenge
      Start-AgentDemo -PerTier 3 # har level se max 3 verified sawal (default 2)
#>

# Repo root auto-detect (demo/<folder>/ se do level upar). Na mile to D:\argus2.o use hoga.
$script:ArgusRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
if (-not ((Test-Path (Join-Path $script:ArgusRoot "start_argus_local.bat")) -or (Test-Path (Join-Path $script:ArgusRoot "argus")))) {
    $script:ArgusRoot = "D:\argus2.o"
}


# ---------- Helpers ----------
function Pause-Demo($msg) {
    Write-Host "`n>>> $msg" -ForegroundColor Cyan
    Read-Host "Enter dabao" | Out-Null
}

function Close-Apps {
    taskkill /F /IM CalculatorApp.exe 2>$null | Out-Null
    taskkill /F /IM mspaint.exe 2>$null | Out-Null
    taskkill /F /IM notepad.exe 2>$null | Out-Null
}

function Run-Agent($ckpt, $instruction, $task) {
    python -m argus.core run --ckpt $ckpt --instruction $instruction --task $task --no-ask
}

# ---------- Challenge bank (apne hisaab se edit karo) ----------
# Tier: Medium / Hard / Stretch.  Expected: screen par jo dikhna chahiye.
$script:Challenges = @(
    # ---- Calculator (sirf calculator mein hard sawal) ----
    [pscustomobject]@{ Id = 1;  Tier = "Medium";  Task = "calculator"; Ckpt = "checkpoints/bc_d2.pt"; Instr = "12 x 12";        Expected = "144" }
    [pscustomobject]@{ Id = 2;  Tier = "Medium";  Task = "calculator"; Ckpt = "checkpoints/bc_d2.pt"; Instr = "15 + 27";        Expected = "42" }
    [pscustomobject]@{ Id = 3;  Tier = "Medium";  Task = "calculator"; Ckpt = "checkpoints/bc_d2.pt"; Instr = "100 - 37";       Expected = "63" }
    [pscustomobject]@{ Id = 4;  Tier = "Hard";    Task = "calculator"; Ckpt = "checkpoints/bc_d2.pt"; Instr = "123 + 456";       Expected = "579 (3-digit numbers)" }
    [pscustomobject]@{ Id = 5;  Tier = "Hard";    Task = "calculator"; Ckpt = "checkpoints/bc_d2.pt"; Instr = "144 / 12";        Expected = "12" }
    [pscustomobject]@{ Id = 6;  Tier = "Hard";    Task = "calculator"; Ckpt = "checkpoints/bc_d2.pt"; Instr = "25 x 4 + 8";      Expected = "108 (2 operations)" }
    [pscustomobject]@{ Id = 7;  Tier = "Hard";    Task = "calculator"; Ckpt = "checkpoints/bc_d2.pt"; Instr = "12 x 12 - 44";    Expected = "100 (2 operations)" }
    [pscustomobject]@{ Id = 8;  Tier = "Hard";    Task = "calculator"; Ckpt = "checkpoints/bc_d2.pt"; Instr = "7 squared + 1";   Expected = "50 (2 operations)" }
    [pscustomobject]@{ Id = 9;  Tier = "Stretch"; Task = "calculator"; Ckpt = "checkpoints/bc_d2.pt"; Instr = "12 x 12 x 2";     Expected = "288 (3 numbers)" }
    [pscustomobject]@{ Id = 10; Tier = "Stretch"; Task = "calculator"; Ckpt = "checkpoints/bc_d2.pt"; Instr = "100 / 4 + 5";     Expected = "30 (2 operations)" }
    # ---- Full calculator tour: har function ek baar (x squared, sqrt, reciprocal, percent, negate) ----
    [pscustomobject]@{ Id = 14; Tier = "Tour";    Task = "calculator"; Ckpt = "checkpoints/bc_d2.pt"; Instr = "square root of 81";     Expected = "9  (sqrt button)" }
    [pscustomobject]@{ Id = 15; Tier = "Tour";    Task = "calculator"; Ckpt = "checkpoints/bc_d2.pt"; Instr = "reciprocal of 4";      Expected = "0.25  (1/x button)" }
    [pscustomobject]@{ Id = 16; Tier = "Tour";    Task = "calculator"; Ckpt = "checkpoints/bc_d2.pt"; Instr = "50 percent of 200";    Expected = "100  (% button)" }
    [pscustomobject]@{ Id = 17; Tier = "Tour";    Task = "calculator"; Ckpt = "checkpoints/bc_d2.pt"; Instr = "negate 9";             Expected = "-9  (+/- button)" }
    # ---- Grand finale: ek hi sawal mein sab operations ----
    [pscustomobject]@{ Id = 18; Tier = "Grand";   Task = "calculator"; Ckpt = "checkpoints/bc_d2.pt"; Instr = "square root of 64, square it, minus 60, reciprocal, times 8, negate, plus 12, divided by 4"; Expected = "2.5  (sqrt, x squared, -, 1/x, x, +/-, +, /)" }
    # ---- Boss: bhoot bada sawal (5-digit x 4-digit, phir minus) ----
    [pscustomobject]@{ Id = 13; Tier = "Boss";    Task = "calculator"; Ckpt = "checkpoints/bc_d2.pt"; Instr = "98765 x 4321 - 1234567"; Expected = "425,528,998 (bahut bade numbers)" }
    # ---- Paint: sirf line ----
    [pscustomobject]@{ Id = 11; Tier = "Paint";   Task = "paint";      Ckpt = "checkpoints/bc_p2.pt"; Instr = "Open Paint and draw a line"; Expected = "Canvas par seedhi line" }
    # ---- Notepad: open + type ----
    [pscustomobject]@{ Id = 12; Tier = "Notepad"; Task = "open_app";   Ckpt = "checkpoints/bc_d2.pt"; Instr = "Open Notepad and type Hello World"; Expected = "Notepad mein Hello World" }
)

function Get-ResultsPath {
    $dir = Join-Path (Get-Location) "demo-logs"
    New-Item -ItemType Directory -Force -Path $dir | Out-Null
    Join-Path $dir "challenge-results.json"
}

# ---------- Dry run: kaunse questions sach mein kaam karte hain ----------
function Test-Challenges {
    Close-Apps; Clear-Host
    Write-Host "CHALLENGE DRY RUN - har question chalega, tum batao sahi aaya ya nahi" -ForegroundColor Yellow
    $out = @()
    foreach ($c in $script:Challenges) {
        Pause-Demo ("[{0}] {1}: '{2}'  (expected: {3})" -f $c.Tier, $c.Task, $c.Instr, $c.Expected)
        try { Run-Agent $c.Ckpt $c.Instr $c.Task } catch { Write-Host "Run error: $_" -ForegroundColor Red }
        $a = Read-Host "Sahi aaya? (y/n)"
        $ok = ($a -match '^(y|yes|h|haan)$')
        $out += [pscustomobject]@{
            Id = $c.Id; Tier = $c.Tier; Task = $c.Task; Instr = $c.Instr
            Expected = $c.Expected; Verified = $ok
        }
        Close-Apps
    }
    $out | ConvertTo-Json | Set-Content (Get-ResultsPath)
    Write-Host ""
    $out | Format-Table Id, Tier, Instr, Verified -AutoSize
    $n = ($out | Where-Object Verified).Count
    Write-Host ("{0}/{1} questions verified. Demo mein sirf yahi chalenge." -f $n, $out.Count) -ForegroundColor Green
    Write-Host "Jo fail hue wo 'limitations / future work' slide ke liye achhe hain." -ForegroundColor DarkGray
}

# ---------- Main demo ----------
function Start-AgentDemo {
    param(
        [switch]$SkipChallenge,
        [switch]$VersusBC,
        [int]$PerTier = 2,
        [string]$Root = $script:ArgusRoot
    )
    Set-Location $Root
    Close-Apps; Clear-Host
    $total = $(if ($SkipChallenge) { 6 } else { 7 })

    Pause-Demo "1/$total  Model Notepad khud kholta hai (Win, type, Enter)"
    python -m argus.core run --ckpt checkpoints/bc_d2.pt --instruction "Open Notepad" --task open_app --no-ask
    Close-Apps

    Pause-Demo "2/$total  PEHLE: sirf behavioural cloning (BC). Galat jawab aana chahiye"
    python -m argus.core run --ckpt checkpoints/bc_v5.pt --instruction "7 squared" --task calculator --no-ask
    Pause-Demo "Calculator par 78 dikha? Sahi jawab 49 hai"
    Close-Apps

    Pause-Demo "3/$total  BAAD MEIN: BC + DAgger, wahi sawal"
    python -m argus.core run --ckpt checkpoints/bc_d2.pt --instruction "7 squared" --task calculator --no-ask
    Pause-Demo "Ab 49"
    Close-Apps

    Pause-Demo "4/$total  Naya sawal jo training mein nahi tha"
    python -m argus.core run --ckpt checkpoints/bc_d2.pt --instruction "7 x 9" --task calculator --no-ask
    Pause-Demo "63"
    Close-Apps

    Pause-Demo "5/$total  Paint: zigzag"
    python -m argus.core run --ckpt checkpoints/bc_p2.pt --instruction "Open Paint and draw a zigzag" --task paint --no-ask
    Pause-Demo "Canvas par zigzag dikha?"
    Close-Apps

    $step = 6
    if (-not $SkipChallenge) {
        $path = Get-ResultsPath
        if (Test-Path $path) {
            $bank = @(Get-Content $path -Raw | ConvertFrom-Json | Where-Object Verified)
        } else {
            Write-Host "`n(Dry run nahi hua: saare challenges chalenge. Pehle Test-Challenges chalana behtar hai.)" -ForegroundColor DarkYellow
            $bank = $script:Challenges
        }

        $tierOrder = "Medium", "Hard", "Stretch", "Tour", "Grand", "Boss", "Paint", "Notepad"
        $plan = @()
        foreach ($t in $tierOrder) {
            $n = $(if ($t -eq "Tour" -or $t -eq "Grand") { 99 } else { $PerTier })   # Tour/Grand mein saare verified sawal
            $plan += @($bank | Where-Object Tier -eq $t | Select-Object -First $n)
        }
        Pause-Demo "6/$total  CHALLENGE ROUND: calculator ke hard sawal + Paint line + Notepad typing ($($plan.Count) tasks)"
        $i = 0
        foreach ($tier in $tierOrder) {
            foreach ($b in ($plan | Where-Object Tier -eq $tier)) {
                $i++
                $c = $script:Challenges | Where-Object Id -eq $b.Id
                Write-Host ("`n[{0}] Level: {1}   Sawal: '{2}'   Expected: {3}" -f $i, $tier.ToUpper(), $c.Instr, $c.Expected) -ForegroundColor Yellow
                if ($VersusBC -and $c.Task -eq "calculator") {
                    Pause-Demo "Pehle BC model (DAgger ke bina)"
                    Run-Agent "checkpoints/bc_v5.pt" $c.Instr $c.Task
                    Close-Apps
                    Pause-Demo "Ab BC + DAgger"
                } else {
                    Pause-Demo "Chalao"
                }
                Run-Agent $c.Ckpt $c.Instr $c.Task
                Pause-Demo ("Screen par {0} dikha?" -f $c.Expected)
                Close-Apps
            }
        }
        $step = 7
    }

    Pause-Demo "$step/$total  Numbers: BC vs DAgger, confidence interval aur p-value ke saath"
    python -m argus.core compare --levels 6 --aim model --base bc_v5.pt
}

Write-Host "Loaded. Pehle: Test-Challenges   Phir: Start-AgentDemo  (-VersusBC / -SkipChallenge)" -ForegroundColor Green
