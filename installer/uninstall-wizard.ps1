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
$cDark = Rgb '#0F1B33'; $cAccent = Rgb '#1B2B4B'; $cText = Rgb '#0F172A'; $cMuted = Rgb '#64748B'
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
# The HRSystem mark of the dashboard (public/brand/mark-dark.svg: a navy square with three people), drawn here in the same
# 64-unit geometry so the setup windows carry the same logo and colours as the dashboard (2026-12-21).
function New-HrMark([int]$size, [string]$bg = '#24396A') {
    $bmp = New-Object System.Drawing.Bitmap($size, $size)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $k = $size / 64.0
    $P = { param($x, $y) New-Object System.Drawing.PointF(([single]($x * $k)), ([single]($y * $k))) }
    $sq = New-Object System.Drawing.Drawing2D.GraphicsPath; $d = 32 * $k
    $sq.AddArc(0, 0, $d, $d, 180, 90); $sq.AddArc($size - $d - 0.5, 0, $d, $d, 270, 90)
    $sq.AddArc($size - $d - 0.5, $size - $d - 0.5, $d, $d, 0, 90); $sq.AddArc(0, $size - $d - 0.5, $d, $d, 90, 90); $sq.CloseFigure()
    $g.FillPath((New-Object System.Drawing.SolidBrush([System.Drawing.ColorTranslator]::FromHtml($bg))), $sq)
    $side = New-Object System.Drawing.SolidBrush([System.Drawing.ColorTranslator]::FromHtml('#8FA8DA'))
    $mid = [System.Drawing.Brushes]::White
    $g.FillEllipse($side, [single](12 * $k), [single](21.5 * $k), [single](10 * $k), [single](10 * $k))
    $g.FillEllipse($side, [single](42 * $k), [single](21.5 * $k), [single](10 * $k), [single](10 * $k))
    $g.FillEllipse($mid, [single](25 * $k), [single](13.5 * $k), [single](14 * $k), [single](14 * $k))
    $l = New-Object System.Drawing.Drawing2D.GraphicsPath
    $l.AddBezier((& $P 7 47), (& $P 7 40.8), (& $P 11.4 36.5), (& $P 17 36.5))
    $l.AddBezier((& $P 17 36.5), (& $P 19.6 36.5), (& $P 21.9 37.4), (& $P 23.6 39))
    $l.AddBezier((& $P 23.6 39), (& $P 21.9 41), (& $P 21 43.8), (& $P 21 47)); $l.CloseFigure(); $g.FillPath($side, $l)
    $r = New-Object System.Drawing.Drawing2D.GraphicsPath
    $r.AddBezier((& $P 57 47), (& $P 57 40.8), (& $P 52.6 36.5), (& $P 47 36.5))
    $r.AddBezier((& $P 47 36.5), (& $P 44.4 36.5), (& $P 42.1 37.4), (& $P 40.4 39))
    $r.AddBezier((& $P 40.4 39), (& $P 42.1 41), (& $P 43 43.8), (& $P 43 47)); $r.CloseFigure(); $g.FillPath($side, $r)
    $c = New-Object System.Drawing.Drawing2D.GraphicsPath
    $c.AddBezier((& $P 19.5 47), (& $P 19.5 39.2), (& $P 25.1 33.7), (& $P 32 33.7))
    $c.AddBezier((& $P 32 33.7), (& $P 38.9 33.7), (& $P 44.5 39.2), (& $P 44.5 47)); $c.CloseFigure(); $g.FillPath($mid, $c)
    $g.Dispose()
    return $bmp
}
$logoPic = New-Object System.Windows.Forms.PictureBox
$logoPic.Location = New-Object System.Drawing.Point(24, 26); $logoPic.Size = New-Object System.Drawing.Size(44, 44); $logoPic.SizeMode = 'Zoom'; $logoPic.BackColor = [System.Drawing.Color]::Transparent
try { $logoPic.Image = New-HrMark 88; $form.Icon = [System.Drawing.Icon]::FromHandle((New-HrMark 64).GetHicon()) } catch { }
$side.Controls.Add($logoPic)
$null = Add-Label $side 'HRSystem' 78 26 150 24 (New-Object System.Drawing.Font('Segoe UI Semibold', 13)) ([System.Drawing.Color]::White)
$null = Add-Label $side 'Çinstalimi' 79 50 150 20 $fS (Rgb '#94A3B8')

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
$lblPrgNote = Add-Label $pages[1] 'Po: programet mbeten. Jo: çinstalohen (MySQL mbetet vetëm nëse e përdor një program tjetër).' 0 262 490 40 $fS $cMuted
# Only a program installed OUTSIDE the installation folder can be kept (an installed Windows program). Node.js, MySQL and cloudflared that
# the setup put into <folder>\nodejs, \mysql, \cloudflared are part of the folder and are removed with it: then "Po" is not offered.
$prodNames = @(Get-ItemProperty 'HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*' -ErrorAction SilentlyContinue |
    Where-Object { $_.DisplayName -and $_.PSChildName -match '^\{[0-9A-Fa-f-]+\}$' } | ForEach-Object { [string]$_.DisplayName })
$canKeepPrograms = (($prodNames -contains 'Node.js') -or [bool]@($prodNames | Where-Object { $_ -match '^MySQL Server \d' }).Count)
$canKeepTunnel = ($prodNames -contains 'cloudflared')
$inRootList = @()
if ($root) {
    if (Test-Path -LiteralPath (Join-Path $root 'nodejs\node.exe')) { $inRootList += 'Node.js' }
    if (Test-Path -LiteralPath (Join-Path $root 'mysql\bin\mysqld.exe')) { $inRootList += 'MySQL' }
    if (Test-Path -LiteralPath (Join-Path $root 'cloudflared\cloudflared.exe')) { $inRootList += 'cloudflared' }
}
if ($inRootList.Count) { $lblPrgNote.Text = 'Brenda dosjes së instalimit, hiqen bashkë me të: ' + ($inRootList -join ', ') + '.' + $(if ($canKeepPrograms) { ' Po: mbeten vetëm ato të instaluara jashtë saj.' } else { '' }) }
if (-not $canKeepPrograms) { $btnPrgYes.Enabled = $false }
if (-not $canKeepTunnel) { $btnTunYes.Enabled = $false }
function Set-Pair($yes, $no, [bool]$on) {
    foreach ($pair in @(@($yes, $on, $cOk), @($no, (-not $on), $cAccent))) {
        $b = $pair[0]
        if ($pair[1]) { $b.BackColor = $pair[2]; $b.ForeColor = $cWhite; $b.FlatAppearance.BorderSize = 0 }
        else { $b.BackColor = $cWhite; $b.ForeColor = $cText; $b.FlatAppearance.BorderSize = 1; $b.FlatAppearance.BorderColor = $cLine }
    }
}
function Set-KeepTunnel([bool]$on) { $on = ($on -and $canKeepTunnel); $S.KeepTunnel = $on; Set-Pair $btnTunYes $btnTunNo $on }
function Set-KeepPrograms([bool]$on) { $on = ($on -and $canKeepPrograms); $S.KeepPrograms = $on; Set-Pair $btnPrgYes $btnPrgNo $on }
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
        @('Cloudflared', $(if ($S.KeepTunnel) { 'mbahet (tuneli hiqet)' } elseif ($inRootList -contains 'cloudflared') { 'hiqet bashkë me dosjen (dhe tuneli)' } else { 'çinstalohet (bashkë me tunelin)' })),
        @('Node.js + MySQL', $(if ($S.KeepPrograms) { 'mbahen ato jashtë dosjes' + $(if (@($inRootList | Where-Object { $_ -ne 'cloudflared' }).Count) { '; ato brenda saj hiqen' } else { '' }) } elseif (@($inRootList | Where-Object { $_ -ne 'cloudflared' }).Count) { 'hiqen (bashkë me dosjen ose çinstalohen)' } else { 'çinstalohen' }))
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
