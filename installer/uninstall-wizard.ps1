# HRSystem uninstall window (Uninstall.bat opens it): a normal "Next, Next" wizard like the setup window (wizard.ps1), not a console with words to type.
# One click decides what happens with the data: Keep: Database  [Po] [Jo]. The window then runs uninstall.ps1 without any question (HRSYSTEM_AUTO=1,
# HRSYSTEM_KEEP_DB=1|0) and shows its progress. Text is Albanian. -Preview <folder> draws every page into PNG files and exits (used to check the design).
param([string]$Preview = '', [string]$Engine = '', [string]$FakeEngine = '')
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$engineScript = if ($FakeEngine) { $FakeEngine } elseif ($Engine) { $Engine } else { Join-Path $here 'uninstall.ps1' }
$powerShellExe = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
$log = Join-Path $env:TEMP 'hrsystem-uninstall-run.log'

# ------------------------------------------------------------------ facts about this installation
function Get-ExistingRoot {
    if ($env:HRSYSTEM_ROOT -and (Test-Path (Join-Path $env:HRSYSTEM_ROOT 'current.txt'))) { return $env:HRSYSTEM_ROOT.TrimEnd('\') }
    try {
        $t = Get-ScheduledTask -TaskName 'HRSystem' -ErrorAction Stop
        $txt = ($t.Actions | ForEach-Object { $_.Execute + ' ' + $_.Arguments }) -join ' '
        $m = [regex]::Match($txt, '([A-Za-z]:\\[^"]+?)\\start-hrsystem\.ps1')
        if ($m.Success) { return $m.Groups[1].Value }
    } catch { }
    if (Test-Path 'C:\HRSystem\current.txt') { return 'C:\HRSystem' }
    return ''
}
$root = Get-ExistingRoot
$dataRoot = if ($env:HRSYSTEM_DATA) { $env:HRSYSTEM_DATA.TrimEnd('\') } elseif ($root) { $root + 'Data' } else { '' }
$appVersion = ''
if ($root -and (Test-Path (Join-Path $root 'current.txt'))) { try { $appVersion = (Get-Content (Join-Path $root 'current.txt') -Raw).Trim() } catch { } }
$desktop = [Environment]::GetFolderPath('Desktop'); if (-not $desktop) { $desktop = Join-Path $env:USERPROFILE 'Desktop' }

# ------------------------------------------------------------------ look (same as the setup window)
function Rgb([string]$hex) { [System.Drawing.ColorTranslator]::FromHtml($hex) }
$cDark = Rgb '#0F172A'; $cAccent = Rgb '#4F46E5'; $cText = Rgb '#0F172A'; $cMuted = Rgb '#64748B'
$cLine = Rgb '#E2E8F0'; $cSoft = Rgb '#F1F5F9'; $cOk = Rgb '#047857'; $cBad = Rgb '#B91C1C'; $cWarn = Rgb '#B45309'; $cWhite = Rgb '#FFFFFF'
$fN = New-Object System.Drawing.Font('Segoe UI', 10)
$fS = New-Object System.Drawing.Font('Segoe UI', 9)
$fB = New-Object System.Drawing.Font('Segoe UI Semibold', 10)
$fH = New-Object System.Drawing.Font('Segoe UI Semibold', 17)
$fLogo = New-Object System.Drawing.Font('Segoe UI Semibold', 19)
$fBig = New-Object System.Drawing.Font('Segoe UI Semibold', 13)
$fMono = New-Object System.Drawing.Font('Consolas', 9)

function Add-Label($parent, [string]$text, [int]$x, [int]$y, [int]$w, [int]$h, $font = $fN, $color = $cText) {
    $l = New-Object System.Windows.Forms.Label
    $l.Text = $text; $l.Location = New-Object System.Drawing.Point($x, $y); $l.Size = New-Object System.Drawing.Size($w, $h)
    $l.Font = $font; $l.ForeColor = $color; $l.BackColor = [System.Drawing.Color]::Transparent
    $parent.Controls.Add($l); return $l
}
function Add-Button($parent, [string]$text, [int]$x, [int]$y, [int]$w, [int]$h, [bool]$primary = $false) {
    $b = New-Object System.Windows.Forms.Button
    $b.Text = $text; $b.Location = New-Object System.Drawing.Point($x, $y); $b.Size = New-Object System.Drawing.Size($w, $h)
    $b.FlatStyle = 'Flat'; $b.Font = $fB; $b.Cursor = 'Hand'; $b.UseVisualStyleBackColor = $false
    if ($primary) { $b.BackColor = $cAccent; $b.ForeColor = $cWhite; $b.FlatAppearance.BorderSize = 0 }
    else { $b.BackColor = $cWhite; $b.ForeColor = $cText; $b.FlatAppearance.BorderColor = $cLine }
    $parent.Controls.Add($b); return $b
}

# ------------------------------------------------------------------ the window
$form = New-Object System.Windows.Forms.Form
$form.Text = 'HRSystem · Çinstalimi'
$form.ClientSize = New-Object System.Drawing.Size(800, 590)
$form.StartPosition = 'CenterScreen'; $form.FormBorderStyle = 'FixedSingle'; $form.MaximizeBox = $false
$form.BackColor = $cWhite; $form.Font = $fN

$side = New-Object System.Windows.Forms.Panel
$side.Location = New-Object System.Drawing.Point(0, 0); $side.Size = New-Object System.Drawing.Size(240, 590); $side.BackColor = $cDark
$form.Controls.Add($side)
# the HRSystem logo (PNG, 336 px wide, transparent: it is drawn on the dark side panel; source: installer/brand/installer-logo.svg)
$logoB64 = 'iVBORw0KGgoAAAANSUhEUgAAAVAAAADICAYAAAC+qrlDAAAbr0lEQVR4nO3dD3AcV30H8N872XGwHXQwTYZpinViwlDbMD6XJu3USbVqKMQDHctQQgsYycy0BexM5BZKA5S7o0Cg0Fqe2NA/M0iKgZbQYGUKtaFQ7TVxhybN+Dxgux1SfDLNDE0oSMQ2lv/c9vtOd/H+3713+pPovp+Z530na9++Xd376u3u3UkJEREZYYASERligBIRGWKAEhEZYoASERligBIRGWKAEhEZYoASERligBIRGWKAEhEZYoASERligBIRGWKAEhEZYoASERligBIRGWKAEhEZYoASERligBIRGWKAEhEZYoASERligBIRGWKAEhEZYoASERligBIRGWKAEhEZYoASERligBIRGWKAEhEZYoASERligBIRGWKAEhEZYoASERligBIRGWKAEhEZYoASERligBIRGWKAEhEZYoASERligBIRGWKAEhEZYoASERligBIRGWKAEhEZYoASERligBIRGWKAEhEZYoASERligBIRGWKAEhEZYoASERligBIRGWKAEhEZYoASERligBIRGWKAEhEZYoASERligBIRGWKAEhEZYoASERligBIRGWKAEhEZYoASERligBIRGWKAEhEZYoASERligBIRGWKAEhEZYoASERligBIRGWKAEhEZYoASERligBIRGWKAEhEZYoASERligBIRGWKAEhEZYoASERligBIRGWKAEhEZYoASERligBIRGZq3AM3lrZxcudKDqtSuOJY8R2W6lC1aV9dUtWJXhYjIkEIxltto5aV2uc9RzpDjSB5fel5RSirKUWOSWVGunrAr+BIRUWpGAaqD06ld3uvIc3em2SolylaZFXsYpESUVksBitP0bO3ipb3iyJAsV0rGMtes3FOt2NN4REQUKXWAzs06Lx1yUJVlrn5qr1bu5GyUiOIolES59bcN4DrnqOM4WTzsCEqpaVwf3Vk99fAEHhIRBSQGqJ551mqXjqHakTKZlZs5EyWiMLEBimueOefi5WOdNPP0q89Er1nRy2uiROQXG6A9G7YgPJ9/L0+ab/qa6NTJo5tRJSJ6VmSA5jbeNlSr1UZRJchkMrip9PCYEBE1hAYoTt2zOHU/7XTwqbsfDlRVrcL1UJ7KE1EDciFo3YZbi+I4BVTJTanSmZOPFIWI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tyyqmiUNC7Ef/uPWzjaabaGNPNrI4kuCdqtotxr1XvflRKF49Ky/1UbK9qFKIZSo8tSpRyyhjoRT4QkJeUmPyoR/6jwtbwzQFjFAO1f06Xu615LS8hMI0Nz6LcO15E/P6VgZkT3VU0dHUKUOc1/EdTFR6V6QTstPMEDzVq42e+k0qhQis2plb7ViV4U6ir7Wd+7srB4XWRS3lm8e0fIRCFCtZ8OWCu7bbkKVXJSS41Mnj+ZRpQ5zIOJtlBhBnH12sNAAXbfh1qI4TgFVclOqdObkI0WhjlGfeZ6b3SuODEkAr312utAAxWl81pm9XMXNpG48JMCBmlKrVuZx+j6Nh7QMNa5x9qHYUld/X70lwdP2OoyP/rt2bLWFOhZyIVxu421DtVptFFWCTCazs3ri4TGhZasRoAVUE7X6riNaniIDVOO10Dm89tkZUgcor3tSQ2yA4lQ+h1P5Ck5VuvGwI2FAzahVK3I8dV/+UgTojCgpMjypKTZAtdxGK1+rXTqGakfKZFZurp6wK6jSMhcToPUP71i79toRvlyJ3BIDVMutv20AT6AxlG487AgYSDMoQ9VTD0/gIXUIhKglLgjNCkOToqQKUE3PRJ3apQkHl0bxcFnT1zyVWjlUPWFX8JCIKFTqANVwTTRbm700guogynI1nlm1cpjXPIkoSUsB2jQ3G708glP6PjxcFnC6XsbNoiEEZ1WIiFIwCtAmHaRSu2Q5Soaejy93qp+qOzImmZU2T9eJqFVtBagbTu9zcvlyTqBWq7974zkpkxFbtBUrqpxtElE7FAoRERlggBIRGWKAEhEZYoASERligBIRGWKAEhEZYoASERligBIRGWKAEhEZYoASERligBIRGWKAEhEZYoASERligBIRGWKAEhEZYoASERligBIRGWKAEhEZYoASERligBIRGWKAEhEZYoASERligBIRGWKAEhEZYoASERligBIRGWKAEhEZYoASERligBIRGWKAEhEZYoASERligBIRGWKAEhEZYoASERligBIRGWKAEhEZYoASERligBIRGWKAEhEZYoASERligBIRGWKAEhEZYoASERligBIRGWKAEhEZ+n8yzK6bcYjzmgAAAABJRU5ErkJggg=='
$logoPic = New-Object System.Windows.Forms.PictureBox
$logoPic.Location = New-Object System.Drawing.Point(24, 14); $logoPic.Size = New-Object System.Drawing.Size(168, 100); $logoPic.SizeMode = 'Zoom'; $logoPic.BackColor = [System.Drawing.Color]::Transparent
try { $logoPic.Image = [System.Drawing.Image]::FromStream((New-Object System.IO.MemoryStream(, [Convert]::FromBase64String($logoB64)))) } catch { }
$side.Controls.Add($logoPic)
$null = Add-Label $side 'Çinstalimi' 26 116 190 20 $fS (Rgb '#94A3B8')

$stepNames = @('Mirëseardhe', 'Çka mban', 'Përmbledhja', 'Çinstalimi', 'Gati')
$stepLabels = @()
for ($i = 0; $i -lt $stepNames.Count; $i++) {
    $stepLabels += (Add-Label $side ('   ' + $stepNames[$i]) 24 (150 + $i * 36) 200 26 $fN (Rgb '#64748B'))
}

$title = Add-Label $form '' 270 26 500 36 $fH $cText
$subtitle = Add-Label $form '' 270 66 500 40 $fN $cMuted
$bar = New-Object System.Windows.Forms.Panel
$bar.Location = New-Object System.Drawing.Point(240, 500); $bar.Size = New-Object System.Drawing.Size(560, 90); $bar.BackColor = $cSoft
$form.Controls.Add($bar)
$credit = Add-Label $bar 'Krijuar nga Rogest Network' 290 62 250 18 $fS $cMuted
$credit.TextAlign = 'MiddleRight'
$btnCancel = Add-Button $bar 'Anulo' 20 13 100 34
$btnBack = Add-Button $bar 'Prapa' 328 13 100 34
$btnNext = Add-Button $bar 'Vazhdo' 440 13 100 34 $true

function New-Page {
    $p = New-Object System.Windows.Forms.Panel
    $p.Location = New-Object System.Drawing.Point(270, 120); $p.Size = New-Object System.Drawing.Size(500, 370); $p.BackColor = $cWhite; $p.Visible = $false
    $form.Controls.Add($p); return $p
}
$pages = 0..4 | ForEach-Object { New-Page }

# ---- state shared by the pages
$S = @{ Keep = $true; KeepTunnel = $false; KeepPrograms = $false; Page = 0; Busy = $false; Ok = $false }

# ------------------------------------------------------------------ page 0: welcome
$null = Add-Label $pages[0] 'Ky program do ta heqë HRSystem nga ky kompjuter.' 0 0 490 28
$what0 = @('Aplikacioni dhe të gjitha skedarët e tij', 'Dashboard-i, detyrat e nisjes dhe tuneli Cloudflare', 'Databaza me gjithë të dhënat dhe backup-et e saj', 'Node.js, MySQL Server, cloudflared dhe çdo gjë tjetër')
for ($i = 0; $i -lt $what0.Count; $i++) {
    $null = Add-Label $pages[0] '✕' 0 (48 + $i * 30) 22 24 $fB $cBad
    $null = Add-Label $pages[0] $what0[$i] 26 (48 + $i * 30) 460 24
}
$null = Add-Label $pages[0] 'Hapi tjetër: zgjidh çka mban (databazën, cloudflared, Node.js + MySQL).' 0 188 490 24 $fN $cMuted
$null = Add-Label $pages[0] ($(if ($root) { 'Instalimi: ' + $root + $(if ($appVersion) { '   ·   versioni ' + $appVersion } else { '' }) } else { 'Nuk u gjet asnjë instalim në këtë kompjuter.' })) 0 238 490 24 $fS $cMuted

# ------------------------------------------------------------------ page 1: keep the database?  Keep: Database [Po] [Jo]
# Three choices (owner, 2026-12-21): only what the user keeps stays; everything else is removed.
$null = Add-Label $pages[1] 'Keep: Database' 0 6 230 30 $fBig
$btnYes = Add-Button $pages[1] 'Po' 280 0 100 38
$btnNo = Add-Button $pages[1] 'Jo' 386 0 100 38
$lblKeep = Add-Label $pages[1] '' 0 44 490 96 $fS $cText
$null = Add-Label $pages[1] 'Keep: Cloudflared' 0 154 270 30 $fBig
$btnTunYes = Add-Button $pages[1] 'Po' 280 148 100 38
$btnTunNo = Add-Button $pages[1] 'Jo' 386 148 100 38
$null = Add-Label $pages[1] 'Programi i Cloudflare (cloudflared). Tuneli i HRSystem hiqet gjithsesi. Jo: çinstalohet.' 0 190 490 22 $fS $cMuted
$null = Add-Label $pages[1] 'Keep: Node.js + MySQL' 0 226 270 30 $fBig
$btnPrgYes = Add-Button $pages[1] 'Po' 280 220 100 38
$btnPrgNo = Add-Button $pages[1] 'Jo' 386 220 100 38
$null = Add-Label $pages[1] 'Po: programet mbeten. Jo: çinstalohen (MySQL mbetet vetëm nëse e përdor një program tjetër).' 0 262 490 40 $fS $cMuted
function Set-Pair($yes, $no, [bool]$on) {
    foreach ($pair in @(@($yes, $on, $cOk), @($no, (-not $on), $cAccent))) {
        $b = $pair[0]
        if ($pair[1]) { $b.BackColor = $pair[2]; $b.ForeColor = $cWhite; $b.FlatAppearance.BorderSize = 0 }
        else { $b.BackColor = $cWhite; $b.ForeColor = $cText; $b.FlatAppearance.BorderSize = 1; $b.FlatAppearance.BorderColor = $cLine }
    }
}
function Set-KeepTunnel([bool]$on) { $S.KeepTunnel = $on; Set-Pair $btnTunYes $btnTunNo $on }
function Set-KeepPrograms([bool]$on) { $S.KeepPrograms = $on; Set-Pair $btnPrgYes $btnPrgNo $on }
$btnTunYes.Add_Click({ Set-KeepTunnel $true }); $btnTunNo.Add_Click({ Set-KeepTunnel $false })
$btnPrgYes.Add_Click({ Set-KeepPrograms $true }); $btnPrgNo.Add_Click({ Set-KeepPrograms $false })
function Set-Keep([bool]$keep) {
    $S.Keep = $keep
    foreach ($pair in @(@($btnYes, $keep, $cOk), @($btnNo, (-not $keep), $cBad))) {
        $b = $pair[0]
        if ($pair[1]) { $b.BackColor = $pair[2]; $b.ForeColor = $cWhite; $b.FlatAppearance.BorderSize = 0 }
        else { $b.BackColor = $cWhite; $b.ForeColor = $cText; $b.FlatAppearance.BorderSize = 1; $b.FlatAppearance.BorderColor = $cLine }
    }
    if ($keep) {
        $lblKeep.ForeColor = $cText
        $lblKeep.Text = "Po: në Desktop ruhen vetëm dy skedarë:`r`n" +
            "   •  HRSystem-databaza-<data>.sql   (eksporti i databazës)`r`n" +
            "   •  HRSystem-celesat.txt   (fjalëkalimet e databazës, APP_SECRET, tokenat)`r`n" +
            "Me ta mund të instalosh sërish dhe të importosh të dhënat."
    } else {
        $lblKeep.ForeColor = $cBad
        $lblKeep.Text = "Jo: NUK ruhet asgjë.`r`nDatabaza me të gjitha të dhënat fshihet përgjithmonë dhe nuk mbetet asnjë skedar në këtë kompjuter. Kjo nuk kthehet më."
    }
}
$btnYes.Add_Click({ Set-Keep $true })
$btnNo.Add_Click({ Set-Keep $false })

# ------------------------------------------------------------------ page 2: summary
$summaryRows = @()
for ($i = 0; $i -lt 5; $i++) {
    $a = Add-Label $pages[2] '' 0 (4 + $i * 34) 150 24 $fB
    $b = Add-Label $pages[2] '' 160 (4 + $i * 34) 330 24 $fN $cMuted
    $summaryRows += , @($a, $b)
}
$lblSummary = Add-Label $pages[2] '' 0 186 490 110 $fS $cMuted

# ------------------------------------------------------------------ page 3: uninstalling
$lblStep = Add-Label $pages[3] 'Po përgatitet...' 0 4 490 26 $fB
$progressTrack = New-Object System.Windows.Forms.Panel
$progressTrack.Location = New-Object System.Drawing.Point(0, 38); $progressTrack.Size = New-Object System.Drawing.Size(490, 14); $progressTrack.BackColor = $cLine
$pages[3].Controls.Add($progressTrack)
$progressFill = New-Object System.Windows.Forms.Panel
$progressFill.Location = New-Object System.Drawing.Point(0, 0); $progressFill.Size = New-Object System.Drawing.Size(0, 14); $progressFill.BackColor = $cBad
$progressTrack.Controls.Add($progressFill)
$lblPct = Add-Label $pages[3] '0%' 0 60 490 22 $fS $cMuted
$null = Add-Label $pages[3] 'Mos e mbyll dritaren. Çinstalimi zgjat pak.' 0 94 490 40 $fS $cMuted
$btnDetails = Add-Button $pages[3] 'Shfaq detajet' 0 140 130 28
$txtLog = New-Object System.Windows.Forms.TextBox
$txtLog.Location = New-Object System.Drawing.Point(0, 176); $txtLog.Size = New-Object System.Drawing.Size(490, 190); $txtLog.Multiline = $true; $txtLog.ReadOnly = $true
$txtLog.ScrollBars = 'Vertical'; $txtLog.Font = $fMono; $txtLog.BackColor = $cSoft; $txtLog.Visible = $false
$pages[3].Controls.Add($txtLog)
$btnDetails.Add_Click({ $txtLog.Visible = -not $txtLog.Visible; $btnDetails.Text = if ($txtLog.Visible) { 'Fshih detajet' } else { 'Shfaq detajet' } })

# ------------------------------------------------------------------ page 4: done
$lblDone = Add-Label $pages[4] '' 0 0 490 190 $fN $cText
$btnDesk = Add-Button $pages[4] 'Hap Desktop-in' 0 200 160 36 $true
$btnLog = Add-Button $pages[4] 'Hap log-un' 170 200 130 36
$btnDesk.Visible = $false; $btnLog.Visible = $false

# ------------------------------------------------------------------ progress from the script's output ("=== step ===" lines)
$stages = @(
    @('Eksporti i databazes', 10, 'Eksporti i databazës'), @('Aplikacioni dhe dashboard-i', 35, 'Aplikacioni dhe dashboard-i'),
    @('Databaza dhe skedaret e saj', 60, 'Databaza dhe skedarët e saj'), @('Tuneli Cloudflare', 72, 'Tuneli Cloudflare'), @('Programet', 80, 'Node.js dhe MySQL Server'),
    @('Skedaret e mbetur', 88, 'Skedarët e mbetur'), @('Folderi i aplikacionit', 95, 'Folderi i aplikacionit'), @('READY', 100, 'Përfundim')
)
$script:Pct = 2; $script:Label = 'Po nis...'
function Add-LogText([string]$text) {
    foreach ($line in ($text -split "`r?`n")) {
        if (-not $line.Trim()) { continue }
        $txtLog.AppendText($line + "`r`n")
        $m = [regex]::Match($line, '^=== (.+) ===$')
        if ($m.Success) { foreach ($st in $stages) { if ($m.Groups[1].Value.StartsWith($st[0])) { $script:Pct = $st[1]; $script:Label = $st[2] } } }
    }
}
function Update-Progress {
    $progressFill.Width = [int](490 * [math]::Max(0, [math]::Min(100, $script:Pct)) / 100)
    $lblStep.Text = $script:Label
    $lblPct.Text = $script:Pct.ToString() + '%'
}

# ------------------------------------------------------------------ navigation
function Show-Page([int]$i) {
    $S.Page = $i
    for ($k = 0; $k -lt $pages.Count; $k++) { $pages[$k].Visible = ($k -eq $i) }
    $heads = @(
        @('Mirë se erdhe', 'Çinstalimi i HRSystem në disa hapa të shkurtër.'),
        @('Çka mban', 'Zgjidh çka mbetet në kompjuter; gjithçka tjetër fshihet.'),
        @('Gati për çinstalim', 'Kontrollo zgjedhjen. Shtyp "Çinstalo" për të filluar.'),
        @('Po çinstalohet', 'Prit sa të mbarojë; mos e mbyll dritaren.'),
        @('', '')
    )
    $title.Text = $heads[$i][0]; $subtitle.Text = $heads[$i][1]
    for ($k = 0; $k -lt $stepLabels.Count; $k++) {
        if ($k -lt $i) { $stepLabels[$k].Text = '✓  ' + $stepNames[$k]; $stepLabels[$k].ForeColor = Rgb '#34D399'; $stepLabels[$k].Font = $fN }
        elseif ($k -eq $i) { $stepLabels[$k].Text = '●  ' + $stepNames[$k]; $stepLabels[$k].ForeColor = $cWhite; $stepLabels[$k].Font = $fB }
        else { $stepLabels[$k].Text = '    ' + $stepNames[$k]; $stepLabels[$k].ForeColor = Rgb '#64748B'; $stepLabels[$k].Font = $fN }
    }
    $btnBack.Visible = ($i -ge 1 -and $i -le 2)
    $btnCancel.Visible = ($i -le 2)
    $btnNext.Text = switch ($i) { 2 { 'Çinstalo' } 3 { 'Çinstalimi...' } 4 { 'Mbyll' } default { 'Vazhdo' } }
    $btnNext.Enabled = ($i -ne 3)
    if ($i -eq 2) {
        $btnNext.BackColor = $cBad
        Update-Summary
    } else { $btnNext.BackColor = $cAccent }
    if ($i -eq 1) { Set-Keep $S.Keep; Set-KeepTunnel $S.KeepTunnel; Set-KeepPrograms $S.KeepPrograms }
}
function Update-Summary {
    $rows = @(
        @('Instalimi', $root),
        @('Të dhënat', $dataRoot),
        @('Databaza', $(if ($S.Keep) { 'ruhet në Desktop (eksport + çelësat)' } else { 'fshihet, nuk ruhet asgjë' })),
        @('Cloudflared', $(if ($S.KeepTunnel) { 'mbahet (tuneli hiqet)' } else { 'çinstalohet (bashkë me tunelin)' })),
        @('Node.js + MySQL', $(if ($S.KeepPrograms) { 'mbahen' } else { 'çinstalohen' }))
    )
    for ($i = 0; $i -lt 5; $i++) { $summaryRows[$i][0].Text = $rows[$i][0]; $summaryRows[$i][1].Text = $rows[$i][1] }
    $summaryRows[2][1].ForeColor = $(if ($S.Keep) { $cOk } else { $cBad })
    $lblSummary.ForeColor = $(if ($S.Keep) { $cMuted } else { $cBad })
    $lblSummary.Text = $(if ($S.Keep) { "Do të fshihet gjithçka tjetër: aplikacioni, dashboard-i, detyrat, tunelet, databaza, backup-et dhe log-et.`r`n`r`nNë Desktop mbeten vetëm eksporti i databazës dhe teksti me çelësat." } else { "Do të fshihet gjithçka, pa kopje.`r`n`r`nPas kësaj nuk mbetet asgjë e HRSystem në këtë kompjuter." })
}
# Is the application (its port) or the dashboard running now?
function Test-InstallRunning {
    if (-not $root) { return $false }
    $ports = @()
    $envFile = Join-Path $root '.env'
    if (Test-Path $envFile) { $pl = Get-Content $envFile | Where-Object { $_ -match '^PORT=\d+' } | Select-Object -First 1; if ($pl) { $ports += [int]($pl -replace '^PORT=', '') } }
    $urlFile = Join-Path $root 'dashboard-url.txt'
    if (Test-Path $urlFile) { try { $ports += ([uri]((Get-Content $urlFile -Raw).Trim())).Port } catch { } }
    foreach ($p in $ports) { if (Get-NetTCPConnection -LocalPort $p -State Listen -ErrorAction SilentlyContinue) { return $true } }
    $hit = Get-CimInstance Win32_Process -Filter "Name='node.exe'" -ErrorAction SilentlyContinue | Where-Object { $_.CommandLine -and $_.CommandLine -like ('*' + $root + '*') } | Select-Object -First 1
    return [bool]$hit
}
$btnNext.Add_Click({
    $i = $S.Page
    if ($i -eq 4) { $form.Close(); return }
    if ($i -eq 2) {
        # A running server must not stop the uninstall (owner, 2026-10-22): the window says so, and after a Yes it stops the application and the dashboard itself.
        if (Test-InstallRunning) {
            $ans = [System.Windows.Forms.MessageBox]::Show("Aplikacioni ose dashboard-i po punon.`r`n`r`nPër të çinstaluar duhet të ndalen: do të ndalen automatikisht dhe çinstalimi vazhdon.`r`n`r`nJe i sigurt?", 'HRSystem', 'YesNo', 'Warning')
            if ($ans -ne 'Yes') { return }
        }
        Show-Page 3; Start-Uninstall; return
    }
    Show-Page ($i + 1)
})
$btnBack.Add_Click({ if ($S.Page -gt 0) { Show-Page ($S.Page - 1) } })
$btnCancel.Add_Click({ if ([System.Windows.Forms.MessageBox]::Show('Ta anuloj çinstalimin? Asgjë nuk është ndryshuar.', 'HRSystem', 'YesNo', 'Question') -eq 'Yes') { $form.Close() } })
$form.Add_FormClosing({
    param($sender, $e)
    if ($S.Busy) { $e.Cancel = $true; [void][System.Windows.Forms.MessageBox]::Show('Çinstalimi po vazhdon. Prit sa të mbarojë.', 'HRSystem') }
})

# ------------------------------------------------------------------ running the uninstall
$script:Proc = $null; $script:LogPos = 0
$timer = New-Object System.Windows.Forms.Timer
$timer.Interval = 500
function Read-LogTail {
    if (-not (Test-Path $log)) { return }
    try {
        $fs = New-Object System.IO.FileStream($log, 'Open', 'Read', 'ReadWrite,Delete')
        try {
            if ($fs.Length -gt $script:LogPos) {
                $fs.Seek($script:LogPos, 'Begin') | Out-Null
                $buf = New-Object byte[] ($fs.Length - $script:LogPos)
                $n = $fs.Read($buf, 0, $buf.Length)
                $script:LogPos += $n
                Add-LogText ([System.Text.Encoding]::Default.GetString($buf, 0, $n))
            }
        } finally { $fs.Dispose() }
    } catch { }
}
function Start-Uninstall {
    $S.Busy = $true
    $script:Pct = 2; $script:Label = 'Po nis...'; $script:LogPos = 0
    $txtLog.Clear(); Remove-Item $log -Force -ErrorAction SilentlyContinue
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = $env:ComSpec
    $psi.Arguments = '/d /s /c ""' + $powerShellExe + '" -NoProfile -ExecutionPolicy Bypass -File "' + $engineScript + '" > "' + $log + '" 2>&1"'
    $psi.UseShellExecute = $false; $psi.CreateNoWindow = $true
    $vars = @{ HRSYSTEM_AUTO = '1'; HRSYSTEM_ROOT = $root; HRSYSTEM_DATA = $dataRoot; HRSYSTEM_KEEP_DB = $(if ($S.Keep) { '1' } else { '0' }); HRSYSTEM_KEEP_CLOUDFLARED = $(if ($S.KeepTunnel) { '1' } else { '0' }); HRSYSTEM_KEEP_PROGRAMS = $(if ($S.KeepPrograms) { '1' } else { '0' }) }
    foreach ($k in $vars.Keys) { if ($vars[$k]) { $psi.EnvironmentVariables[$k] = [string]$vars[$k] } }
    $script:Proc = [System.Diagnostics.Process]::Start($psi)
    $timer.Start()
}
function Show-Result([bool]$ok, [string]$detail) {
    $S.Busy = $false; $S.Ok = $ok
    $timer.Stop()
    Show-Page 4
    $btnLog.Visible = $true
    if ($ok) {
        $title.Text = 'Çinstalimi u krye'; $title.ForeColor = $cOk
        $subtitle.Text = 'HRSystem u hoq plotësisht nga ky kompjuter.'
        if ($S.Keep) {
            $lblDone.Text = "Në Desktop mbetën vetëm:`r`n`r`n   •  HRSystem-databaza-<data>.sql   (eksporti i databazës)`r`n   •  HRSystem-celesat.txt   (çelësat: databaza, APP_SECRET, tokenat)`r`n`r`nRuaji në vend të sigurt. Me ta mund të instalosh sërish dhe të importosh të dhënat."
            $btnDesk.Visible = $true
        } else {
            $lblDone.Text = "Databaza nuk u ruajt: nuk mbeti asgjë e HRSystem në këtë kompjuter."
            $btnDesk.Visible = $false
        }
    } else {
        $title.Text = 'Çinstalimi nuk u krye'; $title.ForeColor = $cBad
        $subtitle.Text = 'Nëse eksporti dështoi, asgjë nuk u fshi. Shiko arsyen.'
        $lblDone.Text = $detail
        $btnDesk.Visible = $false
    }
    $btnNext.Text = 'Mbyll'; $btnNext.Enabled = $true
}
function Complete-Uninstall {
    $code = $script:Proc.ExitCode
    Read-LogTail
    $text = if (Test-Path $log) { Get-Content $log -Raw } else { '' }
    if ($code -eq 0 -and $text -match '=== READY ===') { $script:Pct = 100; $script:Label = 'Përfundim'; Update-Progress; Show-Result $true ''; return }
    $errLines = @(($text -split "`r?`n") | Where-Object { $_ -match 'GABIM|ERROR|Error|deshtoi|nuk u|mungon' } | Select-Object -Last 6)
    if (-not $errLines.Count) { $errLines = @(($text -split "`r?`n") | Where-Object { $_.Trim() } | Select-Object -Last 6) }
    Show-Result $false (('Arsyeja:' + "`r`n" + ($errLines -join "`r`n")) + "`r`n`r`n" + 'Log-u i plotë: ' + $log)
}
$timer.Add_Tick({
    Read-LogTail
    Update-Progress
    if ($script:Proc -and $script:Proc.HasExited) { $timer.Stop(); Complete-Uninstall }
})
$btnDesk.Add_Click({
    $f = Get-ChildItem $desktop -Filter 'HRSystem-databaza-*.sql' -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if ($f) { Start-Process explorer.exe ('/select,"' + $f.FullName + '"') } else { Start-Process explorer.exe $desktop }
})
$btnLog.Add_Click({ if (Test-Path $log) { Start-Process notepad.exe $log } })

# ------------------------------------------------------------------ start
if ($Preview) {
    New-Item -ItemType Directory -Force -Path $Preview | Out-Null
    # drawn off screen: a window that is not shown draws none of its child controls
    $form.StartPosition = 'Manual'; $form.Location = New-Object System.Drawing.Point(-3000, 60); $form.ShowInTaskbar = $false
    $form.Show(); [System.Windows.Forms.Application]::DoEvents()
    function Save-Shot([string]$name) {
        [System.Windows.Forms.Application]::DoEvents()
        $bmp = New-Object System.Drawing.Bitmap($form.Width, $form.Height)
        $form.DrawToBitmap($bmp, (New-Object System.Drawing.Rectangle(0, 0, $form.Width, $form.Height)))
        $bmp.Save((Join-Path $Preview ($name + '.png')), [System.Drawing.Imaging.ImageFormat]::Png); $bmp.Dispose()
    }
    if (-not $root) { $root = 'C:\HRSystem'; $dataRoot = 'C:\HRSystemData' }
    Show-Page 0; Save-Shot 'u0'
    Show-Page 1; Save-Shot 'u1_po'
    Set-Keep $false; Save-Shot 'u1_jo'
    Show-Page 2; Save-Shot 'u2_jo'
    Set-Keep $true; Update-Summary; Save-Shot 'u2_po'
    Show-Page 3; $txtLog.Visible = $true
    foreach ($chunk in @('=== Eksporti i databazes ===', 'Eksporti i databazes: C:\Users\x\Desktop\HRSystem-databaza-1.sql', '=== Aplikacioni dhe dashboard-i ===')) { Add-LogText $chunk }
    Update-Progress; Save-Shot 'u3'
    Show-Result $true ''; Save-Shot 'u4_ok'
    Show-Result $false ("Arsyeja:`r`nGABIM: mysqldump.exe nuk u gjet.`r`n`r`nLog-u i plotë: $log"); Save-Shot 'u4_fail'
    $form.Dispose(); return
}
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin -and -not $FakeEngine) {
    [void][System.Windows.Forms.MessageBox]::Show('Hape Uninstall.bat si Administrator (klik i djathtë, Run as administrator).', 'HRSystem')
    return
}
if (-not $root -and -not $FakeEngine) {
    [void][System.Windows.Forms.MessageBox]::Show('Nuk u gjet asnjë instalim i HRSystem në këtë kompjuter. Nuk ka çfarë të hiqet.', 'HRSystem')
    return
}
Show-Page 0
[void]$form.ShowDialog()
Remove-Item $log -Force -ErrorAction SilentlyContinue
