# HRSystem setup window (Install.bat opens it): a normal "Next, Next" wizard instead of a PowerShell console. The owner chooses the drive and the
# folder, the name of the database and, optionally, the GitHub / Cloudflare tokens; the window then runs installer.ps1 without any question
# (HRSYSTEM_AUTO=1) and shows its progress. Text is Albanian. -Preview <folder> draws every page into PNG files and exits (used to check the design).
param([string]$Preview = '', [string]$FakeInstaller = '', [string]$SelfTest = '')
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$installerScript = if ($FakeInstaller) { $FakeInstaller } else { Join-Path $here 'installer.ps1' }
$powerShellExe = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
$log = Join-Path $env:TEMP 'hrsystem-setup.log'

# ------------------------------------------------------------------ facts about this setup
$appVersion = ''
$pkg = Join-Path $here 'HRSystem\package.json'
if (Test-Path $pkg) { try { $appVersion = (Get-Content $pkg -Raw | ConvertFrom-Json).version } catch { } }

# ------------------------------------------------------------------ look
function Rgb([string]$hex) { [System.Drawing.ColorTranslator]::FromHtml($hex) }
$cDark = Rgb '#0F1B33'; $cSide2 = Rgb '#1E293B'; $cAccent = Rgb '#1B2B4B'; $cAccentSoft = Rgb '#E8EDF6'; $cText = Rgb '#0F172A'; $cMuted = Rgb '#64748B'
$cLine = Rgb '#E2E8F0'; $cSoft = Rgb '#F1F5F9'; $cOk = Rgb '#047857'; $cBad = Rgb '#B91C1C'; $cWarn = Rgb '#B45309'; $cWhite = Rgb '#FFFFFF'
$fN = New-Object System.Drawing.Font('Segoe UI', 10)
$fS = New-Object System.Drawing.Font('Segoe UI', 9)
$fB = New-Object System.Drawing.Font('Segoe UI Semibold', 10)
$fH = New-Object System.Drawing.Font('Segoe UI Semibold', 17)
$fLogo = New-Object System.Drawing.Font('Segoe UI Semibold', 19)
$fMono = New-Object System.Drawing.Font('Consolas', 9)

function Add-Label($parent, [string]$text, [int]$x, [int]$y, [int]$w, [int]$h, $font = $fN, $color = $cText) {
    $l = New-Object System.Windows.Forms.Label
    $l.Text = $text; $l.Location = New-Object System.Drawing.Point($x, $y); $l.Size = New-Object System.Drawing.Size($w, $h)
    $l.Font = $font; $l.ForeColor = $color; $l.BackColor = [System.Drawing.Color]::Transparent
    $parent.Controls.Add($l); return $l
}
# A rounded rectangle (redesign 2026-12-20: buttons, fields and cards have soft corners).
function New-RoundPath([float]$x, [float]$y, [float]$w, [float]$h, [float]$r) {
    $p = New-Object System.Drawing.Drawing2D.GraphicsPath; $d = $r * 2
    $p.AddArc($x, $y, $d, $d, 180, 90); $p.AddArc(($x + $w - $d), $y, $d, $d, 270, 90)
    $p.AddArc(($x + $w - $d), ($y + $h - $d), $d, $d, 0, 90); $p.AddArc($x, ($y + $h - $d), $d, $d, 90, 90); $p.CloseFigure(); return $p
}
function Add-Button($parent, [string]$text, [int]$x, [int]$y, [int]$w, [int]$h, [bool]$primary = $false) {
    $b = New-Object System.Windows.Forms.Button
    $b.Text = $text; $b.Location = New-Object System.Drawing.Point($x, $y); $b.Size = New-Object System.Drawing.Size($w, $h)
    $b.FlatStyle = 'Flat'; $b.Font = $fB; $b.Cursor = 'Hand'; $b.UseVisualStyleBackColor = $false; $b.FlatAppearance.BorderSize = 0
    $b.Region = New-Object System.Drawing.Region (New-RoundPath 0 0 $w $h 8)
    if ($primary) {
        $b.BackColor = $cAccent; $b.ForeColor = $cWhite; $b.FlatAppearance.MouseOverBackColor = Rgb '#2A3D63'; $b.FlatAppearance.MouseDownBackColor = Rgb '#132038'
        # Windows draws the text of a disabled button grey, unreadable on navy: a disabled primary button turns pale instead
        $b.Add_EnabledChanged({ $this.BackColor = if ($this.Enabled) { $cAccent } else { Rgb '#C9D1DF' } })
    } else {
        $b.BackColor = $cWhite; $b.ForeColor = $cText; $b.FlatAppearance.MouseOverBackColor = $cSoft; $b.FlatAppearance.MouseDownBackColor = $cLine
        $b.Add_Paint({ param($sender, $e) $e.Graphics.SmoothingMode = 'AntiAlias'; $e.Graphics.DrawPath((New-Object System.Drawing.Pen ((Rgb '#CBD5E1'), 1)), (New-RoundPath 0.5 0.5 ($sender.Width - 1.5) ($sender.Height - 1.5) 7.5)) })
    }
    $parent.Controls.Add($b); return $b
}
# A field: a borderless TextBox inside a rounded frame that turns navy while the field has the focus.
function Add-Input($parent, [int]$x, [int]$y, [int]$w, [bool]$secret = $false) {
    $box = New-Object System.Windows.Forms.Panel
    $box.Location = New-Object System.Drawing.Point($x, $y); $box.Size = New-Object System.Drawing.Size($w, 36); $box.BackColor = $cWhite; $box.Cursor = 'IBeam'
    $t = New-Object System.Windows.Forms.TextBox
    $t.Location = New-Object System.Drawing.Point(12, 8); $t.Size = New-Object System.Drawing.Size(($w - 24), 22); $t.Font = $fN; $t.BorderStyle = 'None'; $t.BackColor = $cWhite
    if ($secret) { $t.UseSystemPasswordChar = $true }
    $box.Controls.Add($t); $box.Tag = $t
    $box.Add_Paint({
        param($sender, $e)
        $e.Graphics.SmoothingMode = 'AntiAlias'
        $tb = $sender.Tag; $focus = $tb.Focused
        $pen = if ($focus) { New-Object System.Drawing.Pen ($cAccent, 2) } else { New-Object System.Drawing.Pen ((Rgb '#CBD5E1'), 1) }
        $e.Graphics.DrawPath($pen, (New-RoundPath 1 1 ($sender.Width - 2.5) ($sender.Height - 2.5) 7))
    })
    $box.Add_Click({ $this.Tag.Focus() })
    $t.Add_GotFocus({ $this.Parent.Invalidate() }); $t.Add_LostFocus({ $this.Parent.Invalidate() })
    $t.Add_EnabledChanged({ $c = if ($this.Enabled) { $cWhite } else { $cSoft }; $this.BackColor = $c; $this.Parent.BackColor = $c })
    $parent.Controls.Add($box); return $t
}
# A list with tall rows: the name on the left, a small grey note on the right (the version, the free space), the chosen row in pale navy.
function Set-NiceCombo($cmb) {
    $cmb.DrawMode = 'OwnerDrawFixed'; $cmb.ItemHeight = 30; $cmb.FlatStyle = 'Flat'; $cmb.IntegralHeight = $false; $cmb.MaxDropDownItems = 8
    $cmb.Add_DrawItem({
        param($sender, $e)
        if ($e.Index -lt 0) { return }
        $g = $e.Graphics; $g.TextRenderingHint = 'ClearTypeGridFit'
        $item = $sender.Items[$e.Index]; $txt = [string]$item.Text
        $parts = $txt -split '\s+·\s+'
        $main = $parts[0]; $note = if ($parts.Count -gt 1) { ($parts[1..($parts.Count - 1)] -join '  ·  ') } else { '' }
        $sel = ($e.State -band [System.Windows.Forms.DrawItemState]::Selected) -and -not ($e.State -band [System.Windows.Forms.DrawItemState]::ComboBoxEdit)
        $g.FillRectangle((New-Object System.Drawing.SolidBrush ($(if ($sel) { $cAccentSoft } else { $cWhite }))), $e.Bounds)
        $sf = New-Object System.Drawing.StringFormat; $sf.LineAlignment = 'Center'; $sf.Trimming = 'EllipsisCharacter'
        $r = New-Object System.Drawing.RectangleF(($e.Bounds.X + 10), $e.Bounds.Y, ($e.Bounds.Width - 20), $e.Bounds.Height)
        $g.DrawString($main, $fB, (New-Object System.Drawing.SolidBrush $cText), $r, $sf)
        if ($note) { $sf2 = New-Object System.Drawing.StringFormat; $sf2.LineAlignment = 'Center'; $sf2.Alignment = 'Far'; $g.DrawString($note, $fS, (New-Object System.Drawing.SolidBrush $cMuted), $r, $sf2) }
    })
}

# ------------------------------------------------------------------ the window
$form = New-Object System.Windows.Forms.Form
$form.Text = 'HRSystem · Instalimi'
$form.ClientSize = New-Object System.Drawing.Size(800, 590)
$form.StartPosition = 'CenterScreen'; $form.FormBorderStyle = 'FixedSingle'; $form.MaximizeBox = $false
$form.BackColor = $cWhite; $form.Font = $fN

$side = New-Object System.Windows.Forms.Panel
$side.Location = New-Object System.Drawing.Point(0, 0); $side.Size = New-Object System.Drawing.Size(240, 590); $side.BackColor = $cDark
$form.Controls.Add($side)
# The HRSystem mark (installer/brand/mark.svg; the dashboard's public/brand/mark.svg is the same picture), drawn from its path so it is sharp
# in every size. The thin line around the shapes has the colour behind them and keeps the gaps open when the mark is small.
$HrMarkPath = 'M34.36 20.45L44.21 20.45C45 20.45 45.94 20.83 46.67 21.12C48.07 21.69 49.66 22.72 50.46 24.03C52.12 26.76 51.44 30.59 48.85 32.47C47.6 33.38 46.06 33.74 44.56 33.86C44.8 33.57 45.19 33.16 45.4 32.79C46.45 30.98 46.04 28.52 44.35 27.25C43.82 26.86 43 26.46 42.32 26.46L37.4 26.46C36.09 26.46 35.85 27.85 35.59 28.83C35.28 29.99 34.52 33.48 34.04 34.32C33.79 34.78 33.37 35.16 32.9 35.38C32.15 35.73 31.24 35.85 30.44 36.05C28.5 36.53 26.56 36.96 24.61 37.41C19.14 38.65 13.28 39.95 9.75 44.72C9.08 45.64 8.56 46.7 8.06 47.68C8.41 46.06 8.92 44.45 9.39 42.86C9.71 41.81 9.92 40.67 10.4 39.68C12.73 34.92 18.56 32.73 23.43 31.8C24.46 31.6 26.37 31.56 27.16 30.9C27.73 30.42 27.88 29.71 28.09 29.04C28.98 26.2 29.82 22.16 32.84 20.88C33.27 20.7 33.89 20.45 34.36 20.45ZM22.18 31.36C18.69 32.34 15.25 33.48 12.52 35.98C12 36.45 11.51 37.04 11.03 37.52C11.33 35.92 11.86 34.35 12.3 32.77C12.82 30.86 13.28 28.89 13.92 27.02C14.15 26.35 14.47 25.71 14.89 25.15C17.3 21.93 22.78 22.7 23.2 26.49C23.36 27.93 22.62 30 22.18 31.36ZM51.84 25.81C54.54 29.81 54.2 35.68 50.08 38.62C48.99 39.4 47.73 39.81 46.48 40.2C47.43 41.49 48.66 42.65 49.77 43.84C51.95 46.18 54.11 48.53 56.27 50.89C56.34 50.97 56.91 51.56 56.9 51.62C56.86 51.85 56.54 51.68 56.54 51.75L47.92 51.75C47.15 51.75 46.28 51.16 45.78 50.63C45.11 49.92 44.64 48.97 44.09 48.16C43.18 46.83 42.27 45.5 41.31 44.2C40.04 42.48 38.77 40.76 37.44 39.08C36.6 38.01 35.62 36.95 34.95 35.83C37.31 35.25 39.8 34.97 42.23 34.71C43.54 34.58 44.86 34.54 46.16 34.25C49.1 33.59 51.45 31.57 51.89 28.49C52.03 27.52 51.8 26.89 51.8 26.04C51.8 25.98 51.84 25.82 51.84 25.81ZM33.66 35.99C33.51 37.13 31.49 46.17 31.13 46.85C30.8 47.48 30.12 48.13 29.35 48.13L23.72 48.13C23.48 48.13 23.43 48.03 23.25 47.97C23.26 47.91 23.21 47.79 23.21 47.72C23.23 47.47 25.75 38.57 25.88 38.32C25.96 38.15 26.04 38.01 26.19 37.9C26.57 37.58 32.8 36.12 33.66 35.99ZM20.4 39.14C20.21 40.41 17.95 49.34 17.46 50.15C17.02 50.89 16.08 51.74 15.15 51.74L7.49 51.74L7.08 51.65C7.08 51.59 7.02 51.47 7.02 51.4C7.02 50.58 8.12 48.34 8.54 47.57C11.12 42.89 15.29 40.32 20.4 39.14Z'
function New-HrMark([int]$size, [string]$bg = '#1B2B4B') {
    $bmp = New-Object System.Drawing.Bitmap($size, $size)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $k = [single]($size / 64.0); $back = [System.Drawing.ColorTranslator]::FromHtml($bg)
    $sq = New-Object System.Drawing.Drawing2D.GraphicsPath; $d = 28 * $k
    $sq.AddArc(0, 0, $d, $d, 180, 90); $sq.AddArc($size - $d - 0.5, 0, $d, $d, 270, 90)
    $sq.AddArc($size - $d - 0.5, $size - $d - 0.5, $d, $d, 0, 90); $sq.AddArc(0, $size - $d - 0.5, $d, $d, 90, 90); $sq.CloseFigure()
    $g.FillPath((New-Object System.Drawing.SolidBrush($back)), $sq)
    $g.ScaleTransform($k, $k)
    $gp = New-Object System.Drawing.Drawing2D.GraphicsPath; $x = [single]0; $y = [single]0
    foreach ($m in [regex]::Matches($HrMarkPath, '([MLCZ])([^MLCZ]*)')) {
        $n = @($m.Groups[2].Value.Split(' ', [StringSplitOptions]::RemoveEmptyEntries) | ForEach-Object { [single]::Parse($_, [Globalization.CultureInfo]::InvariantCulture) })
        switch -CaseSensitive ($m.Groups[1].Value) {
            'M' { $gp.StartFigure(); $x = $n[0]; $y = $n[1] }
            'L' { $gp.AddLine($x, $y, $n[0], $n[1]); $x = $n[0]; $y = $n[1] }
            'C' { $gp.AddBezier($x, $y, $n[0], $n[1], $n[2], $n[3], $n[4], $n[5]); $x = $n[4]; $y = $n[5] }
            'Z' { $gp.CloseFigure() }
        }
    }
    $g.FillPath([System.Drawing.Brushes]::White, $gp)
    $g.DrawPath((New-Object System.Drawing.Pen($back, [single]0.5)), $gp)
    $g.FillEllipse([System.Drawing.Brushes]::White, [single]17.52, [single]12.34, [single]10.31, [single]10.31)
    $g.Dispose()
    return $bmp
}
$logoPic = New-Object System.Windows.Forms.PictureBox
$logoPic.Location = New-Object System.Drawing.Point(18, 22); $logoPic.Size = New-Object System.Drawing.Size(54, 54); $logoPic.SizeMode = 'Zoom'; $logoPic.BackColor = [System.Drawing.Color]::Transparent
try { $logoPic.Image = New-HrMark 162 '#0F1B33'; $form.Icon = [System.Drawing.Icon]::FromHandle((New-HrMark 64).GetHicon()) } catch { }
$side.Controls.Add($logoPic)
$null = Add-Label $side 'HRSystem' 78 26 150 24 (New-Object System.Drawing.Font('Segoe UI Semibold', 13)) ([System.Drawing.Color]::White)
$null = Add-Label $side 'Instalimi' 79 50 150 20 $fS (Rgb '#94A3B8')

$stepNames = @('Mirë se vini', 'Vendi i instalimit', 'Përdoruesi', 'Biznesi', 'Licenca', 'Përmbledhja', 'Instalimi', 'Përfundimi')
# Steps as numbered circles (redesign 2026-12-20): done = green with a tick, current = white with the number and a soft halo,
# next = a thin ring; a green line runs down the road and moves to the new step with an ease-out animation.
$script:CurStep = 0; $script:FillY = 162; $script:FillTarget = 162; $script:Pulse = 0
# Motion only when Windows has its interface animations on (the setting "Animation effects"); otherwise every change is instant.
$script:Motion = [System.Windows.Forms.SystemInformation]::UIEffectsEnabled
$stepLabels = @()
for ($i = 0; $i -lt $stepNames.Count; $i++) {
    $stepLabels += (Add-Label $side $stepNames[$i] 62 (152 + $i * 40) 170 24 $fN (Rgb '#7C8BA5'))
}
$side.GetType().GetProperty('DoubleBuffered', [System.Reflection.BindingFlags]'NonPublic,Instance').SetValue($side, $true, $null)
$side.Add_Paint({
    param($sender, $e)
    $g = $e.Graphics; $g.SmoothingMode = 'AntiAlias'; $g.TextRenderingHint = 'ClearTypeGridFit'
    $fNum = New-Object System.Drawing.Font('Segoe UI Semibold', 9)
    $sf = New-Object System.Drawing.StringFormat; $sf.Alignment = 'Center'; $sf.LineAlignment = 'Center'
    # the road: a dim line through every step, green up to where the animation has reached
    $last = 162 + ($stepNames.Count - 1) * 40
    $g.DrawLine((New-Object System.Drawing.Pen ((Rgb '#24324D'), 2)), 40, 162, 40, $last)
    if ($script:FillY -gt 162) { $g.DrawLine((New-Object System.Drawing.Pen ((Rgb '#10B981'), 2)), 40, 162, 40, [float]$script:FillY) }
    for ($k = 0; $k -lt $stepNames.Count; $k++) {
        $r = New-Object System.Drawing.RectangleF(28, (150 + $k * 40), 24, 24)
        $g.FillEllipse((New-Object System.Drawing.SolidBrush $cDark), $r)
        if ($k -lt $script:CurStep) {
            $g.FillEllipse((New-Object System.Drawing.SolidBrush (Rgb '#10B981')), $r)
            $pen = New-Object System.Drawing.Pen ($cWhite, 2); $pen.StartCap = 'Round'; $pen.EndCap = 'Round'
            $g.DrawLines($pen, [System.Drawing.PointF[]]@((New-Object System.Drawing.PointF(34.5, (162 + $k * 40))), (New-Object System.Drawing.PointF(38.5, (166 + $k * 40))), (New-Object System.Drawing.PointF(45.5, (158 + $k * 40)))))
        } elseif ($k -eq $script:CurStep) {
            $halo = New-Object System.Drawing.RectangleF(22, (144 + $k * 40), 36, 36)
            $g.FillEllipse((New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb([int](40 + 30 * $script:Pulse), 255, 255, 255))), $halo)
            $g.FillEllipse((New-Object System.Drawing.SolidBrush $cWhite), $r)
            $g.DrawString([string]($k + 1), $fNum, (New-Object System.Drawing.SolidBrush $cAccent), $r, $sf)
        } else {
            $g.DrawEllipse((New-Object System.Drawing.Pen ((Rgb '#3B4A66'), 1.5)), $r)
            $g.DrawString([string]($k + 1), $fNum, (New-Object System.Drawing.SolidBrush (Rgb '#7C8BA5')), $r, $sf)
        }
    }
})

$stepCount = Add-Label $form '' 270 22 500 18 (New-Object System.Drawing.Font('Segoe UI Semibold', 8.5)) (Rgb '#7C8BA5')
$title = Add-Label $form '' 270 40 500 36 $fH $cText
$subtitle = Add-Label $form '' 270 78 500 40 $fN $cMuted
$bar = New-Object System.Windows.Forms.Panel
$bar.Location = New-Object System.Drawing.Point(240, 500); $bar.Size = New-Object System.Drawing.Size(560, 90); $bar.BackColor = $cWhite
$form.Controls.Add($bar)
$hair = New-Object System.Windows.Forms.Panel; $hair.Location = New-Object System.Drawing.Point(0, 0); $hair.Size = New-Object System.Drawing.Size(560, 1); $hair.BackColor = $cLine; $bar.Controls.Add($hair)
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
$pages = 0..7 | ForEach-Object { New-Page }

# ---- state shared by the pages
$S = @{ Folder = ''; Db = 'hrsystem'; Gh = ''; Repo = ''; RepoText = ''; Channel = 'stable'; MysqlPw = ''; User = ''; Owner = ''; Pass = ''; Brand = ''; Logo = ''; Icon = ''; LogoName = ''; IconName = ''; SetupNote = ''; Existing = $false; Later = $false; SqlFile = ''; Short = ''; Company = ''; Heading = ''; Desc = ''; PathEdited = $false; Page = 0; Busy = $false; DbTools = '' }

# ------------------------------------------------------------------ page 0: welcome
$null = Add-Label $pages[0] 'Ky asistent instalon HRSystem në këtë kompjuter: aplikacionin, bazën e të dhënave (MySQL) dhe panelin e administrimit (Dashboard).' 0 0 490 48
$info0 = @('Zgjidhni diskun dhe dosjen e instalimit.', 'Krijoni përdoruesin e parë dhe biznesin, ose importoni të dhëna.', 'Node.js, MySQL dhe phpMyAdmin instalohen vetë (me internet).')
for ($i = 0; $i -lt $info0.Count; $i++) {
    $dot = Add-Label $pages[0] '✓' 0 (66 + $i * 28) 22 24 $fB $cOk
    $null = Add-Label $pages[0] $info0[$i] 26 (66 + $i * 28) 460 24
}
$verText = if ($appVersion) { 'Versioni: ' + $appVersion } else { '' }
# The program: one repo for every company (2026-12-21), the constant $script:ProductRepo of hr-common.ps1, read with the key on the USB stick.
# No list and no choice: the window only checks that the key reaches it and shows the newest version.
$productRepo = ''
$commonFile = Join-Path $here 'hr-common.ps1'
if (Test-Path $commonFile) {
    $pm = [regex]::Match([IO.File]::ReadAllText($commonFile), "(?m)^\`$script:ProductRepo\s*=\s*'([^']+)'")
    if ($pm.Success) { $productRepo = $pm.Groups[1].Value }
}
$null = Add-Label $pages[0] 'Programi' 0 164 300 20 $fB
$lblProgram = Add-Label $pages[0] 'HRSystem' 0 188 490 24 $fN
$lblRepo = Add-Label $pages[0] 'Po kontrollohet çelësi...' 0 222 490 36 $fS $cMuted
# The key can also be typed (owner, 2026-12-21): when the stick's key does not arrive, paste it here and press Lidhu.
$null = Add-Label $pages[0] 'Çelësi' 0 270 60 24
$txtKey = Add-Input $pages[0] 64 262 316 $true
$btnKey = Add-Button $pages[0] 'Lidhu' 390 262 100 36
$btnKey.Add_Click({ [void](Connect-Repos) })
$txtKey.Add_KeyDown({ if ($_.KeyCode -eq 'Enter') { $_.SuppressKeyPress = $true; [void](Connect-Repos) } })
$null = Add-Label $pages[0] $verText 0 326 490 24 $fS $cMuted

# The newest version tag of the program repo the key reads ('' when the repo has no version Release). Throws when GitHub refuses the key.
function Get-ProgramVersion([string]$Token) {
    $h = @{ Authorization = "Bearer $Token"; 'User-Agent' = 'hrsystem-setup'; Accept = 'application/vnd.github+json' }
    # (Windows PowerShell 5.1 hands a JSON array over as ONE object: the ForEach-Object below unrolls it)
    $rel = @((Invoke-RestMethod -Uri "https://api.github.com/repos/$productRepo/releases?per_page=10" -Headers $h -TimeoutSec 20) | ForEach-Object { $_ })
    $ver = $rel | Where-Object { $_ -and -not $_.draft -and -not $_.prerelease -and $_.tag_name -match '^[vV]\d+\.\d+\.\d+$' } | Select-Object -First 1
    if ($ver) { return [string]$ver.tag_name } else { return '' }
}
# The key from the USB stick, else github-token.txt next to Install.bat, else the signed-in GitHub CLI (never shown or stored by the window).
function Get-SetupToken {
    # One fine-grained key for all repositories, kept on the USB stick (owner, 2026-12-20): the stick's setup passes it on
    # (HRSYSTEM_GITHUB_TOKEN, from setup-token.txt next to Install.bat on the stick), or github-token.txt next to this Install.bat.
    if ($txtKey -and $txtKey.Text.Trim()) { return $txtKey.Text.Trim() }
    if ($env:HRSYSTEM_GITHUB_TOKEN) { return ([string]$env:HRSYSTEM_GITHUB_TOKEN).Trim() }
    # The stick's setup also leaves the key encrypted for this Windows user (DPAPI): the Administrator restart of Install.bat drops the environment.
    $dat = Join-Path $env:APPDATA 'HRSystem\setup-token.dat'
    if (Test-Path $dat) { try { Add-Type -AssemblyName System.Security; $t = [Text.Encoding]::UTF8.GetString([Security.Cryptography.ProtectedData]::Unprotect([Convert]::FromBase64String((Get-Content $dat -Raw).Trim()), $null, 'CurrentUser')); if ($t) { return $t.Trim() } } catch { } }
    # The stick itself (owner, 2026-12-21: the window finds the key alone): <drive>:\HRS-Setup\setup-token.txt or <drive>:\setup-token.txt, first on
    # the drive the setup was started from, then on removable drives (USB). Never on another fixed disk of this PC.
    $startDrive = ''
    try { $startDrive = [IO.Path]::GetPathRoot($here).TrimEnd('\').ToUpper() } catch { }
    $drives = @([IO.DriveInfo]::GetDrives() | Where-Object { $_.IsReady -and (($_.Name.TrimEnd('\').ToUpper() -eq $startDrive) -or $_.DriveType -eq 'Removable') } |
        Sort-Object { if ($_.Name.TrimEnd('\').ToUpper() -eq $startDrive) { 0 } else { 1 } })
    foreach ($d in $drives) {
        foreach ($rel in 'HRS-Setup\setup-token.txt', 'setup-token.txt') {
            $p = Join-Path $d.RootDirectory.FullName $rel
            if (Test-Path $p) { $t = (Get-Content $p | Where-Object { $_.Trim() } | Select-Object -First 1); if ($t) { return ([string]$t).Trim() } }
        }
    }
    $f = Join-Path $here 'github-token.txt'
    if (Test-Path $f) { $t = (Get-Content $f | Where-Object { $_.Trim() } | Select-Object -First 1); if ($t) { return ([string]$t).Trim() } }
    $gh = Get-Command gh -ErrorAction SilentlyContinue
    if ($gh) { try { $t = (& $gh.Source auth token 2>$null | Select-Object -First 1); if ($t) { return ([string]$t).Trim() } } catch { } }
    return ''
}
function Connect-Repos([bool]$Quiet = $false) {
    $S.Repo = ''; $S.RepoText = ''; $lblProgram.Text = 'HRSystem'
    if (-not $productRepo) { $lblRepo.ForeColor = $cBad; $lblRepo.Text = 'Setup-i është i paplotë (mungon hr-common.ps1). Shkarkojeni sërish.'; return $false }
    $token = Get-SetupToken
    if (-not $token) { if (-not $Quiet) { $lblRepo.ForeColor = $cBad; $lblRepo.Text = 'Mungon çelësi: shkruajeni te fusha Çelësi dhe shtypni Lidhu.' }; return $false }
    $form.Cursor = 'WaitCursor'; $lblRepo.ForeColor = $cMuted; $lblRepo.Text = 'Po lidhet me GitHub...'; $form.Refresh()
    try {
        $tag = Get-ProgramVersion $token
        if ($tag) {
            $S.Repo = $productRepo; $S.RepoText = 'HRSystem   ·   ' + $tag
            $lblProgram.Text = $S.RepoText
            $lblRepo.ForeColor = $cOk; $lblRepo.Text = 'Çelësi u pranua. Do të instalohet versioni më i ri.'
            return $true
        }
        $lblRepo.ForeColor = $cBad; $lblRepo.Text = 'Programi HRSystem nuk ka ende asnjë version për instalim.'
        return $false
    } catch {
        $lblRepo.ForeColor = $cBad; $lblRepo.Text = 'Çelësi nuk e lexon programin HRSystem, ose nuk ka internet. Kontrolloni çelësin dhe lidhjen.'
        return $false
    } finally { $form.Cursor = 'Default' }
}
# With the key on the USB stick (or the GitHub CLI signed in) the check runs at once: Next, Next.
$form.Add_Shown({ if (-not $Preview -and -not $SelfTest) { [void](Connect-Repos) } })

# ------------------------------------------------------------------ page 1: where
$null = Add-Label $pages[1] 'Disku' 0 0 200 20 $fB
$cmbDrive = New-Object System.Windows.Forms.ComboBox
$cmbDrive.Location = New-Object System.Drawing.Point(0, 24); $cmbDrive.Size = New-Object System.Drawing.Size(490, 28); $cmbDrive.DropDownStyle = 'DropDownList'; $cmbDrive.Font = $fN
$cmbDrive.DisplayMember = 'Text'; Set-NiceCombo $cmbDrive
$pages[1].Controls.Add($cmbDrive)
$null = Add-Label $pages[1] 'Dosja e instalimit (p.sh. D:\HRSystem)' 0 68 490 20 $fB
$txtFolder = Add-Input $pages[1] 0 92 390
$btnBrowse = Add-Button $pages[1] 'Zgjidh...' 398 92 92 36
$lblData = Add-Label $pages[1] '' 0 130 490 22 $fS $cMuted
$lblSpace = Add-Label $pages[1] '' 0 154 490 22 $fS $cMuted
$lblLoc = Add-Label $pages[1] '' 0 186 490 120 $fN $cBad

function Get-DriveList {
    $list = @()
    foreach ($d in [System.IO.DriveInfo]::GetDrives()) {
        if ($d.IsReady -and ($d.DriveType -eq 'Fixed' -or $d.DriveType -eq 'Removable')) {
            $free = [math]::Round($d.AvailableFreeSpace / 1GB, 1)
            $kind = if ($d.DriveType -eq 'Removable') { 'USB / i lëvizshëm' } else { 'disk' }
            $name = if ($d.VolumeLabel) { $d.VolumeLabel } else { $kind }
            $list += [pscustomobject]@{ Letter = $d.Name.Substring(0, 2); Type = [string]$d.DriveType; FreeGB = $free; Text = ($d.Name + '   ·   ' + $name + '   ·   ' + $free + ' GB të lira') }
        }
    }
    return $list
}
function Get-ExistingRoot {
    try {
        $t = Get-ScheduledTask -TaskName 'HRSystem' -ErrorAction Stop
        $txt = ($t.Actions | ForEach-Object { $_.Execute + ' ' + $_.Arguments }) -join ' '
        $m = [regex]::Match($txt, '([A-Za-z]:\\[^"]+?)\\start-hrsystem\.ps1')
        if ($m.Success) { return $m.Groups[1].Value }
    } catch { }
    return ''
}
function Test-Location {
    $f = $txtFolder.Text.Trim().TrimEnd('\')
    if (-not $f) { return 'Shkruani dosjen e instalimit.' }
    if ($f -notmatch '^[A-Za-z]:\\[A-Za-z0-9_\-\.\\]+$' -or $f -match '\.\.') { return 'Dosja duhet të jetë një rrugë si D:\HRSystem: vetëm shkronja, numra, _ dhe -, pa hapësira.' }
    if ($f -match '^[A-Za-z]:\\(Windows|Program Files|Program Files \(x86\)|Users)(\\|$)') { return 'Instalimi nuk lejohet te Windows, Program Files ose Users.' }
    $drive = $null
    try { $drive = New-Object System.IO.DriveInfo($f.Substring(0, 2)) } catch { }
    if (-not $drive -or -not $drive.IsReady) { return 'Disku ' + $f.Substring(0, 2) + ' nuk është i gatshëm.' }
    $needNew = -not (Test-Path (Join-Path $f 'current.txt'))
    if ($needNew -and ($drive.AvailableFreeSpace / 1GB) -lt 3) { return 'Disku ka më pak se 3 GB hapësirë të lirë; zgjidhni një tjetër.' }
    $old = Get-ExistingRoot
    if ($old -and ($old.TrimEnd('\') -ne $f)) { return 'Ky kompjuter ka tashmë një instalim te ' + $old + '. Zgjidhni të njëjtën dosje (për përditësim) ose çinstalojeni së pari me Uninstall.bat.' }
    return ''
}
function Update-Location {
    $f = $txtFolder.Text.Trim().TrimEnd('\')
    $lblData.Text = if ($f) { 'Të dhënat (databaza, backup-et): ' + $f + 'Data' } else { '' }
    $err = Test-Location
    $note = ''
    if (-not $err -and $f) {
        $drv = $cmbDrive.SelectedItem
        if ($drv -and $drv.Type -eq 'Removable') { $note = 'Kujdes: ky është disk USB / i lëvizshëm. Nëse shkëputet, aplikacioni ndalon së funksionuari.' }
        elseif ($f.Substring(0, 2).ToUpper() -ne 'C:') { $note = 'Kujdes: nëse ky është disk i jashtëm dhe shkëputet, aplikacioni ndalon së funksionuari.' }
        if (Test-Path (Join-Path $f 'current.txt')) { $note = 'Instalim ekzistues: do të përditësohet dhe të dhënat ruhen.' }
    }
    $lblLoc.ForeColor = if ($err) { $cBad } elseif ($note -like 'Instalim ekzistues*') { $cOk } else { $cWarn }
    $lblLoc.Text = if ($err) { $err } else { $note }
    $S.Existing = [bool]($f -and (Test-Path (Join-Path $f 'current.txt')))
    if ($f -and $f.Length -ge 2) {
        try { $d = New-Object System.IO.DriveInfo($f.Substring(0, 2)); if ($d.IsReady) { $lblSpace.Text = 'Vend i lirë në ' + $f.Substring(0, 2) + ' ' + [math]::Round($d.AvailableFreeSpace / 1GB, 1) + ' GB (nevojiten rreth 3 GB)' } } catch { $lblSpace.Text = '' }
    }
    return (-not $err)
}
foreach ($d in (Get-DriveList)) { [void]$cmbDrive.Items.Add($d) }
if ($cmbDrive.Items.Count -gt 0) { $cmbDrive.SelectedIndex = 0 }
$existingRoot = Get-ExistingRoot
$txtFolder.Text = if ($existingRoot) { $existingRoot } else { 'C:\HRSystem' }
foreach ($i in 0..($cmbDrive.Items.Count - 1)) { if ($cmbDrive.Items[$i].Letter -eq $txtFolder.Text.Substring(0, 2)) { $cmbDrive.SelectedIndex = $i } }
$cmbDrive.Add_SelectedIndexChanged({
    if ($cmbDrive.SelectedItem -and -not $S.PathEdited) { $txtFolder.Text = $cmbDrive.SelectedItem.Letter + '\HRSystem' }
    elseif ($cmbDrive.SelectedItem -and $txtFolder.Text.Length -ge 2) { $txtFolder.Text = $cmbDrive.SelectedItem.Letter + $txtFolder.Text.Substring(2) }
    [void](Update-Location)
})
$txtFolder.Add_TextChanged({
    if ($txtFolder.Focused) { $S.PathEdited = $true }
    if ($txtFolder.Text.Length -ge 2) { for ($k = 0; $k -lt $cmbDrive.Items.Count; $k++) { if ($cmbDrive.Items[$k].Letter -eq $txtFolder.Text.Substring(0, 2).ToUpper() -and $cmbDrive.SelectedIndex -ne $k) { $S.PathEdited = $true; $cmbDrive.SelectedIndex = $k } } }
    [void](Update-Location)
})
$btnBrowse.Add_Click({
    $dlg = New-Object System.Windows.Forms.FolderBrowserDialog
    $dlg.Description = 'Zgjidhni dosjen ku do të instalohet HRSystem (p.sh. një dosje e re HRSystem)'
    $dlg.ShowNewFolderButton = $true
    if ($dlg.ShowDialog() -eq 'OK') { $S.PathEdited = $true; $txtFolder.Text = $dlg.SelectedPath.TrimEnd('\') }
})

# ------------------------------------------------------------------ page 2: the first owner
# (owner, 2026-10-22: the setup asks only what a person must decide: the first owner and the business; the database, the tokens and the rest are automatic)
# Three clear ways (redesign 2026-12-20): create the owner now, bring everything from a database file, or create the owner later.
$null = Add-Label $pages[2] 'Si krijohet pronari (përdoruesi i parë)?' 0 0 490 20 $fB
# Each way is a card: a title and one line under it; the chosen card gets a navy frame and a pale navy fill.
function Add-Choice([string]$head, [string]$line, [int]$x, [int]$w) {
    $r = New-Object System.Windows.Forms.RadioButton
    $r.Appearance = 'Button'; $r.FlatStyle = 'Flat'; $r.Cursor = 'Hand'; $r.FlatAppearance.BorderSize = 0
    $r.FlatAppearance.CheckedBackColor = $cAccentSoft; $r.FlatAppearance.MouseOverBackColor = $cSoft; $r.BackColor = $cWhite
    $r.Location = New-Object System.Drawing.Point($x, 26); $r.Size = New-Object System.Drawing.Size($w, 58); $r.Text = ''
    $r.Tag = @($head, $line)
    $r.Region = New-Object System.Drawing.Region (New-RoundPath 0 0 $w 58 10)
    $r.Add_Paint({
        param($sender, $e)
        $g = $e.Graphics; $g.SmoothingMode = 'AntiAlias'; $g.TextRenderingHint = 'ClearTypeGridFit'
        $pen = if ($sender.Checked) { New-Object System.Drawing.Pen ($cAccent, 2) } else { New-Object System.Drawing.Pen ((Rgb '#CBD5E1'), 1) }
        $g.DrawPath($pen, (New-RoundPath 1 1 ($sender.Width - 2.5) ($sender.Height - 2.5) 9))
        $dot = New-Object System.Drawing.RectangleF(12, 12, 14, 14)
        $g.DrawEllipse((New-Object System.Drawing.Pen ($(if ($sender.Checked) { $cAccent } else { Rgb '#94A3B8' }), 1.5)), $dot)
        if ($sender.Checked) { $g.FillEllipse((New-Object System.Drawing.SolidBrush $cAccent), 15.5, 15.5, 7, 7) }
        $g.DrawString([string]$sender.Tag[0], $fB, (New-Object System.Drawing.SolidBrush $cText), 32, 9)
        $g.DrawString([string]$sender.Tag[1], $fS, (New-Object System.Drawing.SolidBrush $cMuted), (New-Object System.Drawing.RectangleF(12, 32, ($sender.Width - 18), 22)))
    })
    $r.Add_CheckedChanged({ $this.Invalidate() })
    $pages[2].Controls.Add($r); return $r
}
$rbNow = Add-Choice 'Tani' 'Krijoje pronarin këtu' 0 158
$rbImport = Add-Choice 'Nga një backup' 'Merr një databazë .sql' 166 158
$rbLater = Add-Choice 'Më vonë' 'Pas instalimit, te /setup' 332 158
$pnlNow = New-Object System.Windows.Forms.Panel; $pnlNow.Location = New-Object System.Drawing.Point(0, 100); $pnlNow.Size = New-Object System.Drawing.Size(500, 266); $pages[2].Controls.Add($pnlNow)
$null = Add-Label $pnlNow 'Përdoruesi' 0 0 230 20 $fB
$txtUser = Add-Input $pnlNow 0 24 230; $txtUser.MaxLength = 60
$null = Add-Label $pnlNow 'Emri i pronarit' 250 0 240 20 $fB
$txtOwner = Add-Input $pnlNow 250 24 240; $txtOwner.MaxLength = 120
$null = Add-Label $pnlNow 'Fjalëkalimi' 0 70 230 20 $fB
$txtPass = Add-Input $pnlNow 0 94 230 $true; $txtPass.MaxLength = 256
$null = Add-Label $pnlNow 'Përsërite fjalëkalimin' 250 70 240 20 $fB
$txtPass2 = Add-Input $pnlNow 250 94 240 $true; $txtPass2.MaxLength = 256
$null = Add-Label $pnlNow 'Përdoruesi: 3-60 shkronja, numra ose . _ -   ·   Fjalëkalimi: të paktën 4 shkronja (më mirë 8 ose më shumë).' 0 134 490 40 $fS $cMuted
$lblOwnerErr = Add-Label $pnlNow '' 0 178 490 44 $fS $cBad
$pnlImport = New-Object System.Windows.Forms.Panel; $pnlImport.Location = New-Object System.Drawing.Point(0, 100); $pnlImport.Size = New-Object System.Drawing.Size(500, 266); $pages[2].Controls.Add($pnlImport)
$null = Add-Label $pnlImport 'Zgjidhni një backup (.sql) nga Dashboard-i ose phpMyAdmin. Pronari, biznesi dhe të gjitha të dhënat merren nga ai skedar.' 0 0 490 40 $fN $cMuted
$btnImport = Add-Button $pnlImport 'Zgjidh skedarin...' 0 50 160 32
$lblImport = Add-Label $pnlImport 'Asnjë skedar i zgjedhur.' 170 57 320 22 $fS $cMuted
$lblImportErr = Add-Label $pnlImport '' 0 96 490 24 $fS $cBad
$pnlLater = New-Object System.Windows.Forms.Panel; $pnlLater.Location = New-Object System.Drawing.Point(0, 100); $pnlLater.Size = New-Object System.Drawing.Size(500, 266); $pages[2].Controls.Add($pnlLater)
$null = Add-Label $pnlLater 'Instalohet pa asnjë përdorues. Pronarin dhe biznesin i krijoni pas instalimit, te faqja /setup e aplikacionit ose nga Dashboard-i.' 0 0 490 44 $fN $cMuted
# (kept for the rest of the window: "later" = no owner and no business now; an imported database brings its own)
$chkLater = New-Object System.Windows.Forms.CheckBox; $chkLater.Visible = $false; $pages[2].Controls.Add($chkLater)
function Update-OwnerMode {
    $pnlNow.Visible = $rbNow.Checked; $pnlImport.Visible = $rbImport.Checked; $pnlLater.Visible = $rbLater.Checked
    $chkLater.Checked = -not $rbNow.Checked
    if (-not $rbImport.Checked) { $S.SqlFile = ''; $lblImport.Text = 'Asnjë skedar i zgjedhur.' }
    $lblOwnerErr.Text = ''; $lblImportErr.Text = ''
}
foreach ($r in @($rbNow, $rbImport, $rbLater)) { $r.Add_CheckedChanged({ if ($this.Checked) { Update-OwnerMode } }) }
$btnImport.Add_Click({
    $dlg = New-Object System.Windows.Forms.OpenFileDialog
    $dlg.Title = 'Zgjidh databazën (.sql)'; $dlg.Filter = 'SQL (*.sql)|*.sql|Të gjitha (*.*)|*.*'
    if ($dlg.ShowDialog() -ne 'OK') { return }
    $S.SqlFile = $dlg.FileName; $lblImport.Text = [System.IO.Path]::GetFileName($dlg.FileName); $lblImport.ForeColor = $cOk; $lblImportErr.Text = ''
})
$rbNow.Checked = $true; Update-OwnerMode
function Test-Owner {
    $u = $txtUser.Text.Trim(); $n = $txtOwner.Text.Trim()
    if ($u -notmatch '^[A-Za-z0-9_.\-]{3,60}$') { return 'Emri i përdoruesit: 3-60 shkronja, numra ose . _ - (pa hapësira).' }
    if ($n.Length -lt 2) { return 'Shkruani emrin e pronarit (të paktën 2 shkronja).' }
    if ($txtPass.Text.Length -lt 4) { return 'Fjalëkalimi duhet të ketë të paktën 4 karaktere.' }
    if ($txtPass.Text -ne $txtPass2.Text) { return 'Dy fjalëkalimet nuk janë njësoj.' }
    return ''
}

# ------------------------------------------------------------------ page 3: the business (name, logo, icon)
# Everything here is optional (owner, 2026-10-23): a field left empty gets "HRSystem" (or the app's own default), a missing logo/icon becomes a plain HRSystem one.
# Two names only (owner, 2026-12-20): the legal name (documents) and one short name, used as the business name, the name under the phone
# icon and the sign-in title. No description.
$null = Add-Label $pages[3] 'Emri i kompanisë (ligjor)' 0 0 240 20 $fB
$txtCompany = Add-Input $pages[3] 0 22 240; $txtCompany.MaxLength = 100
$null = Add-Label $pages[3] 'Emri i shkurtër' 250 0 240 20 $fB
$txtBrand = Add-Input $pages[3] 250 22 240; $txtBrand.MaxLength = 24
$null = Add-Label $pages[3] 'Kontratat, vërtetimet, raportet.' 0 54 240 20 $fS $cMuted
$null = Add-Label $pages[3] 'Në aplikacion, te telefoni dhe te hyrja.' 250 54 240 20 $fS $cMuted
$null = Add-Label $pages[3] 'Logoja (PNG, JPG ose WebP)' 0 96 240 20 $fB
$btnLogo = Add-Button $pages[3] 'Zgjidh logon...' 0 118 120 30
$lblLogo = Add-Label $pages[3] 'Standarde: HRSystem' 0 152 240 20 $fS $cMuted
$picLogo = New-Object System.Windows.Forms.PictureBox
$picLogo.Location = New-Object System.Drawing.Point(128, 116); $picLogo.Size = New-Object System.Drawing.Size(100, 34); $picLogo.SizeMode = 'Zoom'; $picLogo.BorderStyle = 'FixedSingle'; $picLogo.BackColor = $cSoft
$pages[3].Controls.Add($picLogo)
$null = Add-Label $pages[3] 'Ikona (min. 192×192)' 250 96 240 20 $fB
$btnIcon = Add-Button $pages[3] 'Zgjidh ikonën...' 250 118 120 30
$lblIcon = Add-Label $pages[3] 'Standarde: HRSystem' 250 152 240 20 $fS $cMuted
$picIcon = New-Object System.Windows.Forms.PictureBox
$picIcon.Location = New-Object System.Drawing.Point(378, 114); $picIcon.Size = New-Object System.Drawing.Size(40, 40); $picIcon.SizeMode = 'Zoom'; $picIcon.BorderStyle = 'FixedSingle'; $picIcon.BackColor = $cSoft
$pages[3].Controls.Add($picIcon)
$lblBrandErr = Add-Label $pages[3] '' 0 188 490 40 $fS $cBad
$null = Add-Label $pages[3] 'Fushat e lëna bosh plotësohen me vlerën "HRSystem". Gjithçka mund të ndryshohet më vonë te /developer.' 0 236 490 40 $fS $cMuted

# The same compression the app's /setup page does in the browser: the logo up to 1200x600 (PNG, or JPEG when it would pass 900 KB), the icon a square 512x512 PNG.
function ConvertTo-BrandImage([string]$path, [string]$kind) {
    $bytes = [System.IO.File]::ReadAllBytes($path)
    if ($bytes.Length -gt 12MB) { throw 'Fotoja origjinale është shumë e madhe (maks. 12 MB).' }
    $ms = New-Object System.IO.MemoryStream(,$bytes)
    $img = [System.Drawing.Image]::FromStream($ms)
    try {
        $w = $img.Width; $h = $img.Height
        if ($kind -eq 'icon') {
            if ($w -lt 192 -or $h -lt 192) { throw 'Ikona duhet të jetë të paktën 192×192.' }
            $bmp = New-Object System.Drawing.Bitmap(512, 512, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
            $g = [System.Drawing.Graphics]::FromImage($bmp)
            $g.Clear([System.Drawing.Color]::Transparent); $g.InterpolationMode = 'HighQualityBicubic'; $g.SmoothingMode = 'HighQuality'; $g.PixelOffsetMode = 'HighQuality'
            $ratio = [math]::Min(512 / $w, 512 / $h); $dw = [int][math]::Max(1, [math]::Round($w * $ratio)); $dh = [int][math]::Max(1, [math]::Round($h * $ratio))
            $g.DrawImage($img, [int][math]::Round((512 - $dw) / 2), [int][math]::Round((512 - $dh) / 2), $dw, $dh)
            $g.Dispose()
            $out = New-Object System.IO.MemoryStream; $bmp.Save($out, [System.Drawing.Imaging.ImageFormat]::Png); $bmp.Dispose()
            if ($out.Length -gt 1MB) { throw 'Ikona është shumë e rëndë pas ngjeshjes; zgjidh një tjetër.' }
            return ('data:image/png;base64,' + [Convert]::ToBase64String($out.ToArray()))
        }
        $scale = [math]::Min(1, [math]::Min(1200 / $w, 600 / $h)); $tw = [int][math]::Max(1, [math]::Round($w * $scale)); $th = [int][math]::Max(1, [math]::Round($h * $scale))
        $bmp = New-Object System.Drawing.Bitmap($tw, $th, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
        $g = [System.Drawing.Graphics]::FromImage($bmp)
        $g.Clear([System.Drawing.Color]::Transparent); $g.InterpolationMode = 'HighQualityBicubic'; $g.SmoothingMode = 'HighQuality'; $g.PixelOffsetMode = 'HighQuality'
        $g.DrawImage($img, 0, 0, $tw, $th); $g.Dispose()
        $out = New-Object System.IO.MemoryStream; $bmp.Save($out, [System.Drawing.Imaging.ImageFormat]::Png)
        if ($out.Length -le 900KB) { $bmp.Dispose(); return ('data:image/png;base64,' + [Convert]::ToBase64String($out.ToArray())) }
        # too heavy as PNG: JPEG on white
        $flat = New-Object System.Drawing.Bitmap($tw, $th); $g2 = [System.Drawing.Graphics]::FromImage($flat); $g2.Clear([System.Drawing.Color]::White); $g2.DrawImage($bmp, 0, 0, $tw, $th); $g2.Dispose(); $bmp.Dispose()
        $codec = [System.Drawing.Imaging.ImageCodecInfo]::GetImageEncoders() | Where-Object { $_.MimeType -eq 'image/jpeg' } | Select-Object -First 1
        $ep = New-Object System.Drawing.Imaging.EncoderParameters(1); $ep.Param[0] = New-Object System.Drawing.Imaging.EncoderParameter([System.Drawing.Imaging.Encoder]::Quality, [long]86)
        $jo = New-Object System.IO.MemoryStream; $flat.Save($jo, $codec, $ep); $flat.Dispose()
        if ($jo.Length -gt 1MB) { throw 'Logoja është shumë e rëndë pas ngjeshjes; zgjidh një tjetër.' }
        return ('data:image/jpeg;base64,' + [Convert]::ToBase64String($jo.ToArray()))
    } finally { $img.Dispose(); $ms.Dispose() }
}
# The plain HRSystem logo (600x200) and icon (512x512), drawn here when no picture was chosen.
function New-DefaultBrandImage([string]$kind) {
    # No logo chosen: the short business name in the program's navy (2026-12-21: it was "HRSystem" in the old indigo whatever the name was)
    $indigo = [System.Drawing.ColorTranslator]::FromHtml('#1B2B4B')
    $name = if ($S.Brand -and $S.Brand.Trim().Length -ge 2) { $S.Brand.Trim() } else { 'HRSystem' }
    $words = @($name -split '\s+' | Where-Object { $_ })
    $initials = if ($words.Count -ge 2) { ($words[0].Substring(0, 1) + $words[1].Substring(0, 1)).ToUpper() } else { $name.Substring(0, [math]::Min(2, $name.Length)).ToUpper() }
    $icon = ($kind -eq 'icon')
    $bmp = if ($icon) { New-Object System.Drawing.Bitmap(512, 512, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb) } else { New-Object System.Drawing.Bitmap(600, 200, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb) }
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = 'AntiAlias'; $g.TextRenderingHint = 'AntiAliasGridFit'
    $fmt = New-Object System.Drawing.StringFormat; $fmt.Alignment = 'Center'; $fmt.LineAlignment = 'Center'
    $rect = New-Object System.Drawing.RectangleF(0, 0, $bmp.Width, $bmp.Height)
    if ($icon) {
        $g.Clear($indigo)
        $f = New-Object System.Drawing.Font('Segoe UI', 200, [System.Drawing.FontStyle]::Bold, [System.Drawing.GraphicsUnit]::Pixel)
        $g.DrawString($initials, $f, [System.Drawing.Brushes]::White, $rect, $fmt)
    } else {
        $g.Clear([System.Drawing.Color]::Transparent)
        $size = 96
        do { $f = New-Object System.Drawing.Font('Segoe UI', $size, [System.Drawing.FontStyle]::Bold, [System.Drawing.GraphicsUnit]::Pixel); $size -= 4 } while ($size -gt 24 -and $g.MeasureString($name, $f).Width -gt 580)
        $br = New-Object System.Drawing.SolidBrush($indigo)
        $g.DrawString($name, $f, $br, $rect, $fmt)
    }
    $g.Dispose()
    $ms = New-Object System.IO.MemoryStream; $bmp.Save($ms, [System.Drawing.Imaging.ImageFormat]::Png); $bmp.Dispose()
    return ('data:image/png;base64,' + [Convert]::ToBase64String($ms.ToArray()))
}
function Show-Preview($pic, [string]$dataUrl) {
    try { $raw = [Convert]::FromBase64String(($dataUrl -split ',', 2)[1]); $pic.Image = [System.Drawing.Image]::FromStream((New-Object System.IO.MemoryStream(,$raw))) } catch { }
}
function Pick-Brand([string]$kind) {
    $dlg = New-Object System.Windows.Forms.OpenFileDialog
    $dlg.Filter = 'Foto (*.png;*.jpg;*.jpeg;*.webp)|*.png;*.jpg;*.jpeg;*.webp'; $dlg.Title = $(if ($kind -eq 'icon') { 'Zgjidh ikonën' } else { 'Zgjidh logon' })
    if ($dlg.ShowDialog() -ne 'OK') { return }
    $lblBrandErr.Text = ''
    try {
        $url = ConvertTo-BrandImage $dlg.FileName $kind
        $name = [System.IO.Path]::GetFileName($dlg.FileName)
        if ($kind -eq 'icon') { $S.Icon = $url; $S.IconName = $name; $lblIcon.Text = $name; Show-Preview $picIcon $url } else { $S.Logo = $url; $S.LogoName = $name; $lblLogo.Text = $name; Show-Preview $picLogo $url }
    } catch { $lblBrandErr.Text = $_.Exception.Message }
}
$btnLogo.Add_Click({ Pick-Brand 'logo' })
$btnIcon.Add_Click({ Pick-Brand 'icon' })

# After the install the first owner and the business are created in the running app, the same call the /setup page makes (SETUP_TOKEN from HRSystem-Keys.txt).
# Returns '' when done, 'EXISTS' when the app already has an owner, otherwise the reason.
# True only when the installed app answers that it already has an owner (/api/setup ready = false). Not running or no answer = false,
# so the owner is asked; creating it later answers "EXISTS" when there was one after all.
function Test-HasOwner {
    try {
        $port = 3000
        $envf = Join-Path $S.Folder '.env'
        if (-not $S.Folder) { $envf = Join-Path ($txtFolder.Text.Trim().TrimEnd('\') + '\') '.env' }
        if (Test-Path $envf) { $pl = Get-Content $envf -ErrorAction SilentlyContinue | Where-Object { $_ -match '^PORT=\d+' } | Select-Object -First 1; if ($pl) { $port = [int]($pl -replace '^PORT=', '') } }
        $st = Invoke-RestMethod -Uri ('http://127.0.0.1:' + $port + '/api/setup') -TimeoutSec 4
        return ($st.ready -eq $false)
    } catch { return $false }
}
function Invoke-OwnerSetup {
    try {
        $keys = Join-Path $S.Folder 'HRSystem-Keys.txt'
        $tok = ''
        if (Test-Path $keys) { $tok = ((Get-Content $keys | Where-Object { $_ -match '^SETUP_TOKEN=' } | Select-Object -First 1) -replace '^SETUP_TOKEN=', '').Trim() }
        if (-not $tok) { return 'SETUP_TOKEN nuk u gjet te HRSystem-Keys.txt.' }
        $port = 3000; $configuredOrigin = ''
        $envf = Join-Path $S.Folder '.env'
        if (Test-Path $envf) {
            $pl = Get-Content $envf | Where-Object { $_ -match '^PORT=\d+' } | Select-Object -First 1; if ($pl) { $port = [int]($pl -replace '^PORT=', '') }
            $ol = Get-Content $envf | Where-Object { $_ -match '^APP_ORIGIN=\S+' } | Select-Object -First 1; if ($ol) { $configuredOrigin = ($ol -replace '^APP_ORIGIN=', '').Trim() }
        }
        $base = 'http://127.0.0.1:' + $port
        # The app accepts a change only from its own address (CSRF protection): the Origin is its configured address, else the address we call.
        $origin = if ($configuredOrigin) { $configuredOrigin } else { $base }
        $st = Invoke-RestMethod -Uri ($base + '/api/setup') -TimeoutSec 20
        if (-not $st.ready) { return 'EXISTS' }
        $logo = if ($S.Logo) { $S.Logo } else { New-DefaultBrandImage 'logo' }
        $icon = if ($S.Icon) { $S.Icon } else { New-DefaultBrandImage 'icon' }
        $body = @{ token = $tok; username = $S.User; name = $S.Owner; password = $S.Pass; brandName = $S.Brand; logo = $logo; icon = $icon } | ConvertTo-Json -Compress
        Invoke-RestMethod -Uri ($base + '/api/setup') -Method Post -Headers @{ Origin = $origin } -ContentType 'application/json' -Body ([System.Text.Encoding]::UTF8.GetBytes($body)) -TimeoutSec 60 | Out-Null
        # The other names (short name, company, description, login title) are saved through the developer settings, unlocked with the same SETUP_TOKEN.
        # A failure here is not fatal: they can be changed later at /developer.
        try {
            $cur = Invoke-RestMethod -Uri ($base + '/api/branding') -TimeoutSec 20
            $desc = if ($S.Desc.Length -ge 2) { $S.Desc } else { [string]$cur.description }
            $head = if ($S.Heading.Length -ge 2) { $S.Heading } else { [string]$cur.loginHeading }
            $unlock = @{ token = $tok } | ConvertTo-Json -Compress
            Invoke-RestMethod -Uri ($base + '/api/developer/unlock') -Method Post -Headers @{ Origin = $origin } -ContentType 'application/json' -Body $unlock -SessionVariable ses -TimeoutSec 20 | Out-Null
            $set = @{ brandName = $S.Brand; shortName = $S.Short; description = $desc; loginHeading = $head; companyName = $S.Company } | ConvertTo-Json -Compress
            Invoke-RestMethod -Uri ($base + '/api/developer/settings') -Method Put -Headers @{ Origin = $origin } -ContentType 'application/json' -Body ([System.Text.Encoding]::UTF8.GetBytes($set)) -WebSession $ses -TimeoutSec 20 | Out-Null
            # No logo chosen: the setup had to send one, so it is removed again and the app writes the business name as text, black in light
            # mode and white in dark mode (2026-12-21: a picture of the name kept one colour in both).
            if (-not $S.LogoName) { Invoke-RestMethod -Uri ($base + '/api/developer/assets/logo') -Method Delete -Headers @{ Origin = $origin } -WebSession $ses -TimeoutSec 20 | Out-Null }
        } catch { }
        return ''
    } catch {
        $msg = $_.Exception.Message
        try { $r = New-Object System.IO.StreamReader($_.Exception.Response.GetResponseStream()); $msg = $r.ReadToEnd() } catch { }
        return $msg
    }
}

# Loads the chosen .sql file with the installed sql-import.ps1 (backup, whole-dump handling and the missing migrations included). Returns 'IMPORTED' or the reason.
function Invoke-DatabaseImport {
    try {
        $script = Join-Path $S.Folder 'sql-import.ps1'
        if (-not (Test-Path $script)) { return 'sql-import.ps1 nuk u gjet te folderi i instalimit.' }
        $env:HRSYSTEM_AUTO = '1'; $env:HRSYSTEM_ROOT = $S.Folder
        $out = & $powerShellExe -NoProfile -ExecutionPolicy Bypass -File $script $S.SqlFile 2>&1 | Out-String
        if ($LASTEXITCODE -ne 0) { return 'Importi i databazës dështoi. Provoje me sql-import.bat. ' + (($out -split "`r?`n" | Where-Object { $_ -match 'GABIM' } | Select-Object -First 1)) }
        return 'IMPORTED'
    } catch { return $_.Exception.Message }
}

# ------------------------------------------------------------------ page 4: the licence
# The key is asked about at RN Admin before anything is installed; the signed answer is handed to the app after the install, which checks the signature
# itself (Windows PowerShell has no Ed25519). The key and the answer never go to the installer or to its log.
$licenceUrl = 'https://admin.rogestnetwork.com/?rn_license=check'
$S.LicKey = ''; $S.LicToken = ''; $S.LicText = ''; $S.LicNote = ''; $S.Install = [guid]::NewGuid().ToString()
$null = Add-Label $pages[4] 'Çelësi i licencës' 0 0 300 20 $fB
$txtLicence = Add-Input $pages[4] 0 24 370; $txtLicence.MaxLength = 18; $txtLicence.CharacterCasing = 'Upper'
$btnLicence = Add-Button $pages[4] 'Kontrollo' 380 24 110 36
$null = Add-Label $pages[4] 'Si HRS-XXXX-XXXX-XXXX' 0 66 490 20 $fS $cMuted
$lblLicence = Add-Label $pages[4] '' 0 96 490 44 $fN $cBad
$chkLicence = New-Object System.Windows.Forms.CheckBox
$chkLicence.Text = 'Vendose më vonë, te Dashboard-i (pa çelës nuk ka përditësime)'; $chkLicence.Location = New-Object System.Drawing.Point(2, 150); $chkLicence.Size = New-Object System.Drawing.Size(488, 26); $chkLicence.Font = $fN; $chkLicence.ForeColor = $cText
$pages[4].Controls.Add($chkLicence)
function Read-LicencePayload([string]$token) {
    $b = ($token -split '\.')[0].Replace('-', '+').Replace('_', '/'); while ($b.Length % 4) { $b += '=' }
    return ([Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($b)) | ConvertFrom-Json)
}
function Test-Licence {
    $key = $txtLicence.Text.Trim().ToUpper()
    $S.LicKey = ''; $S.LicToken = ''; $S.LicText = ''; $lblLicence.ForeColor = $cBad
    if ($key -notmatch '^HRS(-[A-Z0-9]{4}){3}$') { $lblLicence.Text = 'Çelësi duhet të jetë si HRS-XXXX-XXXX-XXXX.'; return $false }
    $form.Cursor = 'WaitCursor'; $lblLicence.ForeColor = $cMuted; $lblLicence.Text = 'Po kontrollohet...'; $form.Refresh()
    $code = 0; $answer = $null
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
        $ver = [regex]::Match([string]$S.RepoText, '\d+\.\d+\.\d+').Value; if (-not $ver) { $ver = [string]$appVersion }
        $body = @{ key = $key; install = $S.Install; host = 'localhost'; version = $ver } | ConvertTo-Json -Compress
        $answer = Invoke-RestMethod -Uri $licenceUrl -Method Post -ContentType 'application/json' -Body $body -TimeoutSec 15
        $code = 200
    } catch { try { $code = [int]$_.Exception.Response.StatusCode } catch { $code = 0 } }
    finally { $form.Cursor = 'Default' }
    $lblLicence.ForeColor = $cBad
    if ($code -eq 401) { $lblLicence.Text = 'Çelësi nuk ekziston.'; return $false }
    if ($code -eq 409) { $lblLicence.Text = 'Ky çelës përdoret në një server tjetër. Kontaktoni Rogest Network.'; return $false }
    if ($code -eq 429) { $lblLicence.Text = 'Shumë kërkesa. Provoni prapë pas pak.'; return $false }
    if ($code -ne 200 -or -not $answer.ok -or -not $answer.token) { $lblLicence.Text = 'Nuk u lidh me serverin, provoni prapë.'; return $false }
    $d = $null; try { $d = Read-LicencePayload ([string]$answer.token) } catch { }
    if (-not $d -or $d.v -ne 1 -or $d.key -ne $key -or $d.install -ne $S.Install -or @('year', 'life') -notcontains $d.plan) { $lblLicence.Text = 'Përgjigjja e licencës nuk është e vlefshme.'; return $false }
    if ($d.status -ne 'active') { $lblLicence.Text = 'Kjo licencë është anuluar.'; return $false }
    if ($d.plan -eq 'year' -and [string]$d.exp -lt (Get-Date -Format 'yyyy-MM-dd')) { $lblLicence.Text = 'Kjo licencë ka skaduar.'; return $false }
    $S.LicKey = $key; $S.LicToken = [string]$answer.token
    $S.LicText = if ($d.plan -eq 'life') { 'Pa afat' } else { 'Vjetore, deri më ' + (([string]$d.exp -split '-')[2, 1, 0] -join '.') }
    $lblLicence.ForeColor = $cOk; $lblLicence.Text = 'Licenca vlen: ' + $S.LicText
    return $true
}
$btnLicence.Add_Click({ [void](Test-Licence) })
$txtLicence.Add_KeyDown({ if ($_.KeyCode -eq 'Enter') { $_.SuppressKeyPress = $true; [void](Test-Licence) } })
$txtLicence.Add_TextChanged({ if ($S.LicKey -and $txtLicence.Text.Trim().ToUpper() -ne $S.LicKey) { $S.LicKey = ''; $S.LicToken = ''; $S.LicText = ''; $lblLicence.Text = '' } })
$chkLicence.Add_CheckedChanged({ $on = -not $chkLicence.Checked; $txtLicence.Enabled = $on; $btnLicence.Enabled = $on; if (-not $on) { $lblLicence.Text = '' } elseif ($S.LicKey) { $lblLicence.ForeColor = $cOk; $lblLicence.Text = 'Licenca vlen: ' + $S.LicText } })
# After the install: the key, the signed answer and the installation id go to the app (/api/setup/licence, SETUP_TOKEN). '' = done, else the note.
function Send-Licence {
    if (-not $S.LicToken) { return '' }
    $port = if ($S.AppPort) { $S.AppPort } else { 3000 }; $base = 'http://127.0.0.1:' + $port; $origin = $base; $tok = ''
    try {
        $tok = ((Get-Content (Join-Path $S.Folder 'HRSystem-Keys.txt') | Where-Object { $_ -match '^SETUP_TOKEN=' } | Select-Object -First 1) -replace '^SETUP_TOKEN=', '').Trim()
        $ol = Get-Content (Join-Path $S.Folder '.env') | Where-Object { $_ -match '^APP_ORIGIN=\S+' } | Select-Object -First 1; if ($ol) { $origin = ($ol -replace '^APP_ORIGIN=', '').Trim() }
    } catch { }
    $body = @{ token = $tok; install = $S.Install; key = $S.LicKey; licence = $S.LicToken } | ConvertTo-Json -Compress
    foreach ($try in 1..5) { # an imported database restarts the app: a few tries
        try { [void](Invoke-RestMethod -Uri ($base + '/api/setup/licence') -Method Post -Headers @{ Origin = $origin } -ContentType 'application/json' -Body $body -TimeoutSec 20); return '' } catch { if ($_.Exception.Response) { break } }
        Start-Sleep -Seconds 3
    }
    return 'Licenca nuk u ruajt: vendoseni çelësin te Dashboard-i, faqja Licenca.'
}

# ------------------------------------------------------------------ page 5: summary
# The choices as one card with a line between the rows (redesign 2026-12-20).
$sumCard = New-Object System.Windows.Forms.Panel; $sumCard.Location = New-Object System.Drawing.Point(0, 0); $sumCard.Size = New-Object System.Drawing.Size(490, 252); $sumCard.BackColor = $cSoft
$pages[5].Controls.Add($sumCard)
$summaryRows = @()
for ($i = 0; $i -lt 7; $i++) {
    $summaryRows += ,@((Add-Label $sumCard '' 16 (10 + $i * 34) 150 24 $fS $cMuted), (Add-Label $sumCard '' 170 (9 + $i * 34) 310 24 $fB $cText))
    if ($i -lt 6) { $ln = New-Object System.Windows.Forms.Panel; $ln.Location = New-Object System.Drawing.Point(16, (39 + $i * 34)); $ln.Size = New-Object System.Drawing.Size(458, 1); $ln.BackColor = $cLine; $sumCard.Controls.Add($ln) }
}
$lblSummary = Add-Label $pages[5] '' 0 264 490 104 $fS $cMuted

# ------------------------------------------------------------------ page 6: installing
$lblStep = Add-Label $pages[6] 'Po përgatitet...' 0 4 490 26 $fB
$progressTrack = New-Object System.Windows.Forms.Panel
$progressTrack.Location = New-Object System.Drawing.Point(0, 38); $progressTrack.Size = New-Object System.Drawing.Size(490, 14); $progressTrack.BackColor = $cLine
$pages[6].Controls.Add($progressTrack)
$progressFill = New-Object System.Windows.Forms.Panel
$progressFill.Location = New-Object System.Drawing.Point(0, 0); $progressFill.Size = New-Object System.Drawing.Size(0, 14); $progressFill.BackColor = $cAccent
$progressTrack.Controls.Add($progressFill)
$lblPct = Add-Label $pages[6] '0%' 0 60 490 22 $fS $cMuted
$null = Add-Label $pages[6] 'Ju lutemi mos e mbyllni dritaren. Instalimi i Node.js, MySQL, ndërtimi i aplikacionit dhe, në fund, PHP me phpMyAdmin mund të zgjasin disa minuta.' 0 94 490 40 $fS $cMuted
$btnDetails = Add-Button $pages[6] 'Shfaq detajet' 0 140 130 28
$txtLog = New-Object System.Windows.Forms.TextBox
$txtLog.Location = New-Object System.Drawing.Point(0, 176); $txtLog.Size = New-Object System.Drawing.Size(490, 190); $txtLog.Multiline = $true; $txtLog.ReadOnly = $true
$txtLog.ScrollBars = 'Vertical'; $txtLog.Font = $fMono; $txtLog.BackColor = $cSoft; $txtLog.Visible = $false
$pages[6].Controls.Add($txtLog)
$btnDetails.Add_Click({ $txtLog.Visible = -not $txtLog.Visible; $btnDetails.Text = if ($txtLog.Visible) { 'Fshih detajet' } else { 'Shfaq detajet' } })

# ------------------------------------------------------------------ page 7: done
$lblDone = Add-Label $pages[7] '' 0 0 490 140 $fN $cText
$btnDash = Add-Button $pages[7] 'Hap dashboard-in' 0 160 180 36 $true
$btnApp = Add-Button $pages[7] 'Hap aplikacionin' 190 160 150 36
$btnKeys = Add-Button $pages[7] 'Çelësat' 350 160 100 36
$btnLog = Add-Button $pages[7] 'Hap log-un' 0 206 150 30
$btnRetry = Add-Button $pages[7] 'Provo përsëri' 160 206 150 30 $true
foreach ($b in @($btnDash, $btnApp, $btnKeys, $btnLog, $btnRetry)) { $b.Visible = $false }

# ------------------------------------------------------------------ progress from the installer's output
# The installer prints "=== step ===" for each stage; each stage has a share of the bar. The build is the long one: inside it the bar creeps.
$stages = @(
    @('Shkarkimi i aplikacionit', 8, 'Shkarkimi i aplikacionit'), @('Node.js', 14, 'Node.js'), @('Visual C++', 18, 'Microsoft Visual C++ Runtime'), @('MySQL binaries', 28, 'MySQL'),
    @('MySQL HRSystem configuration', 40, 'Konfigurimi i MySQL'), @('Database + schema', 50, 'Databaza dhe skema'), @('Skedaret e HRSystem', 58, 'Skedarët e aplikacionit'),
    @('Paketat + build', 62, 'Paketat dhe build (disa minuta)'), @('Windows auto-start', 86, 'Nisja me Windows'), @('Health check', 90, 'Kontrolli i shëndetit'),
    @('Rrjeti', 92, 'Rrjeti'), @('Perditesimet nga GitHub', 93, 'Përditësimet'), @('Mjetet e databazes', 94, 'Mjetet e databazës (PHP, phpMyAdmin)'), @('READY', 100, 'Përfundim')
)
$script:Pct = 2; $script:Label = 'Po nis...'; $script:BuildStarted = $null; $script:ToolsStarted = $null
function Add-LogText([string]$text) {
    foreach ($line in ($text -split "`r?`n")) {
        if (-not $line.Trim()) { continue }
        $txtLog.AppendText($line + "`r`n")
        $m = [regex]::Match($line, '^=== (.+) ===$')
        if ($m.Success) {
            foreach ($st in $stages) { if ($m.Groups[1].Value.StartsWith($st[0])) { $script:Pct = $st[1]; $script:Label = $st[2]; if ($st[0] -eq 'Paketat + build') { $script:BuildStarted = Get-Date }; if ($st[0] -eq 'Mjetet e databazes') { $script:ToolsStarted = Get-Date } } }
        }
    }
    if ($txtLog.TextLength -gt 60000) { $txtLog.Text = $txtLog.Text.Substring($txtLog.TextLength - 30000) }
}
function Update-Progress {
    $pct = $script:Pct
    if ($script:Label -like 'Paketat dhe build*' -and $script:BuildStarted) { $pct = [math]::Min(84, 62 + [int](((Get-Date) - $script:BuildStarted).TotalSeconds / 7)) }
    # the dashboard downloads PHP + phpMyAdmin while the installer waits (up to about 4 minutes): the bar creeps here too
    if ($script:Label -like 'Mjetet e databaz*' -and $script:ToolsStarted) { $pct = [math]::Min(97, 94 + [int](((Get-Date) - $script:ToolsStarted).TotalSeconds / 60)) }
    $progressFill.Width = [int](490 * [math]::Max(0, [math]::Min(100, $pct)) / 100)
    $lblStep.Text = $script:Label
    $lblPct.Text = $pct.ToString() + '%'
}

# ------------------------------------------------------------------ navigation
# Page change: the new page slides in from the side it comes from (from the right going on, from the left going back), title and
# subtitle with it, 220 ms with a strong ease-out; the road's green line grows to the new step at the same time.
$script:PrevPage = -1
$anim = New-Object System.Windows.Forms.Timer; $anim.Interval = 15
$script:AnimStart = $null; $script:AnimFrom = 0; $script:AnimFillFrom = 162
$anim.Add_Tick({
    $t = [math]::Min(1.0, ((Get-Date) - $script:AnimStart).TotalMilliseconds / 220.0)
    $ease = 1 - [math]::Pow(1 - $t, 3)
    $dx = [int]($script:AnimFrom * (1 - $ease))
    $pages[$S.Page].Left = 270 + $dx; $title.Left = 270 + $dx; $subtitle.Left = 270 + $dx; $stepCount.Left = 270 + $dx
    $script:FillY = $script:AnimFillFrom + ($script:FillTarget - $script:AnimFillFrom) * $ease
    $side.Invalidate()
    if ($t -ge 1) { $anim.Stop() }
})
# the halo around the current step breathes slowly (only with motion on)
$haloTimer = New-Object System.Windows.Forms.Timer; $haloTimer.Interval = 60
$haloTimer.Add_Tick({ $script:Pulse = (1 + [math]::Sin((Get-Date).TimeOfDay.TotalMilliseconds / 450.0)) / 2; $side.Invalidate((New-Object System.Drawing.Rectangle(18, (140 + $script:CurStep * 40), 44, 44))) })
function Show-Page([int]$i) {
    $S.Page = $i
    for ($k = 0; $k -lt $pages.Count; $k++) { $pages[$k].Visible = ($k -eq $i) }
    $script:FillTarget = 162 + $i * 40
    if ($script:Motion -and -not $Preview -and $script:PrevPage -ge 0 -and $script:PrevPage -ne $i) {
        $script:AnimFrom = if ($i -gt $script:PrevPage) { 48 } else { -48 }
        $script:AnimFillFrom = $script:FillY; $script:AnimStart = Get-Date
        $pages[$i].Left = 270 + $script:AnimFrom; $anim.Start()
    } else {
        $pages[$i].Left = 270; $title.Left = 270; $subtitle.Left = 270; $stepCount.Left = 270; $script:FillY = $script:FillTarget
    }
    if ($script:Motion -and -not $Preview) { $haloTimer.Start() }
    $script:PrevPage = $i
    $heads = @(
        @('Mirë se vini', 'Instalimi i HRSystem në disa hapa të thjeshtë.'),
        @('Vendi i instalimit', 'Zgjidhni diskun dhe dosjen. Të dhënat ruhen në një dosje pranë saj.'),
        @('Përdoruesi i parë', 'Llogaria e pronarit, me të cilën hyhet në aplikacion.'),
        @('Biznesi', 'Emri, logoja dhe ikona (të gjitha opsionale).'),
        @('Licenca', 'Çelësi i licencës nga Rogest Network.'),
        @('Gati për instalim', 'Kontrolloni zgjedhjet. Shtypni "Instalo" për të filluar.'),
        @('Instalimi në vazhdim', 'Ju lutemi prisni deri sa të përfundojë; mos e mbyllni dritaren.'),
        @('', '')
    )
    $title.Text = $heads[$i][0]; $subtitle.Text = $heads[$i][1]
    $script:CurStep = $i
    for ($k = 0; $k -lt $stepLabels.Count; $k++) {
        if ($k -lt $i) { $stepLabels[$k].ForeColor = Rgb '#A7B4CA'; $stepLabels[$k].Font = $fN }
        elseif ($k -eq $i) { $stepLabels[$k].ForeColor = $cWhite; $stepLabels[$k].Font = $fB }
        else { $stepLabels[$k].ForeColor = Rgb '#7C8BA5'; $stepLabels[$k].Font = $fN }
    }
    $side.Invalidate()
    $stepCount.Text = if ($i -le 5) { 'HAPI ' + ($i + 1) + ' NGA 6' } else { '' }
    $btnBack.Visible = ($i -ge 1 -and $i -le 5)
    $btnCancel.Visible = ($i -le 5)
    $btnNext.Text = switch ($i) { 5 { 'Instalo' } 6 { 'Instalimi...' } 7 { 'Mbyll' } default { 'Vazhdo' } }
    $btnNext.Enabled = ($i -ne 6)
    if ($i -eq 1) { [void](Update-Location) }
    if ($i -eq 5) { Update-Summary }
}
function Update-Summary {
    $f = $txtFolder.Text.Trim().TrimEnd('\')
    $rows = @(
        @('Programi', $(if ($S.RepoText) { $S.RepoText } else { 'HRSystem' })),
        @('Dosja e instalimit', $f),
        @('Të dhënat', ($f + 'Data')),
        @('Përdoruesi', $(if ($S.Existing) { 'ekziston tashmë (nuk ndryshon)' } elseif ($S.SqlFile) { 'vjen me databazën e importuar' } elseif ($S.Later) { 'do krijohet më vonë' } else { $S.User + '  (' + $S.Owner + ')' })),
        @('Biznesi', $(if ($S.Existing -or $S.Later) { '-' } else { $S.Brand })),
        @('Licenca', $(if ($S.Existing) { 'nuk ndryshon' } elseif ($chkLicence.Checked -or -not $S.LicText) { 'vendoset më vonë' } else { $S.LicText })),
        @('Logo / ikona', $(if ($S.Existing -or $S.Later) { '-' } else { $(if ($S.LogoName) { $S.LogoName } else { 'standarde' }) + '  /  ' + $(if ($S.IconName) { $S.IconName } else { 'standarde' }) }))
    )
    for ($i = 0; $i -lt 7; $i++) { $summaryRows[$i][0].Text = $rows[$i][0]; $summaryRows[$i][1].Text = $rows[$i][1] }
    $extra = 'Baza e të dhënave, Node.js, MySQL dhe mjetet e databazës (PHP, phpMyAdmin) konfigurohen automatikisht (kërkohet internet). Tuneli Cloudflare dhe tokeni GitHub mund të shtohen më vonë nga Dashboard-i.'
    if ($S.Existing) { $extra += "`
`
`
`
Kjo dosje ka tashmë një instalim: do të përditësohet dhe të dhënat ruhen." }
    $lblSummary.Text = $extra
}
function Test-Page([int]$i) {
    if ($i -eq 0) {
        if (-not $S.Repo) { if (-not (Connect-Repos)) { return $false } }
        return $true
    }
    if ($i -eq 1) {
        if (-not (Update-Location)) { return $false }
        $S.Folder = $txtFolder.Text.Trim().TrimEnd('\')
        return $true
    }
    if ($i -eq 2) {
        $S.Later = [bool]$chkLater.Checked
        if ($rbImport.Checked -and -not $S.SqlFile) { $lblImportErr.Text = 'Zgjidhni skedarin .sql ose një mënyrë tjetër.'; return $false }
        if ($S.Later) { return $true }
        $err = Test-Owner
        $lblOwnerErr.Text = $err
        if ($err) { return $false }
        $S.User = $txtUser.Text.Trim().ToLower(); $S.Owner = $txtOwner.Text.Trim(); $S.Pass = $txtPass.Text
        return $true
    }
    if ($i -eq 3) {
        # nothing is required: empty fields become HRSystem (the description and the login title keep the app's own text)
        # one short name = business name, phone name and sign-in title; the legal name, else the short one
        $co = $txtCompany.Text.Trim()
        $b = $txtBrand.Text.Trim(); if ($b.Length -lt 2) { $b = if ($co.Length -ge 2) { $co.Substring(0, [math]::Min(24, $co.Length)) } else { 'HRSystem' } }
        if (-not $co) { $co = $b }
        $lblBrandErr.Text = ''
        $S.Brand = $b; $S.Short = $b; $S.Company = $co; $S.Heading = $b; $S.Desc = ''
        return $true
    }
    if ($i -eq 4) {
        # go on only with a licence RN Admin confirmed, or when the key is entered later
        if ($chkLicence.Checked) { $S.LicKey = ''; $S.LicToken = ''; $S.LicText = ''; return $true }
        if ($S.LicToken) { return $true }
        return (Test-Licence)
    }
    return $true
}
$btnNext.Add_Click({
    $i = $S.Page
    if ($i -eq 7) { $form.Close(); return }
    if (-not (Test-Page $i)) { return }
    if ($i -eq 5) { Show-Page 6; Start-Install; return }
    # An existing installation skips the owner and business only when its app already has an owner (2026-12-21: an install that failed
    # before the owner was created was found as "existing" on the next run, so the owner was never made and /setup asked for it again).
    if ($i -eq 1 -and $S.Existing) { if (Test-HasOwner) { Show-Page 5; return } else { $S.Existing = $false } }
    if ($i -eq 2 -and $S.Later) { Show-Page 4; return }       # owner and business are created later
    Show-Page ($i + 1)
})
$btnBack.Add_Click({ if ($S.Page -eq 5 -and $S.Existing) { Show-Page 1 } elseif ($S.Page -eq 4 -and $S.Later) { Show-Page 2 } elseif ($S.Page -gt 0) { Show-Page ($S.Page - 1) } })
$btnCancel.Add_Click({ if ([System.Windows.Forms.MessageBox]::Show('Ta anuloj instalimin?', 'HRSystem', 'YesNo', 'Question') -eq 'Yes') { $form.Close() } })
$form.Add_FormClosing({
    param($sender, $e)
    if ($S.Busy) { $e.Cancel = $true; [void][System.Windows.Forms.MessageBox]::Show('Instalimi po vazhdon. Prit sa të mbarojë.', 'HRSystem') }
})

# ------------------------------------------------------------------ running the installer
$script:Proc = $null; $script:LogPos = 0
$timer = New-Object System.Windows.Forms.Timer
$timer.Interval = 500
# The installer's output goes through cmd.exe "> log" in a new hidden console: PowerShell writes it in that console's OEM code page (852, 437 ...,
# the system locale's), not the ANSI one.
$script:LogEncoding = try { [Text.Encoding]::GetEncoding((Get-WinSystemLocale).TextInfo.OEMCodePage) } catch { try { [Text.Encoding]::GetEncoding([Globalization.CultureInfo]::CurrentCulture.TextInfo.OEMCodePage) } catch { [Console]::OutputEncoding } }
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
                Add-LogText ($script:LogEncoding.GetString($buf, 0, $n))
            }
        } finally { $fs.Dispose() }
    } catch { }
}
function Start-Install {
    $S.Busy = $true
    $script:Pct = 2; $script:Label = 'Po nis...'; $script:BuildStarted = $null; $script:ToolsStarted = $null; $script:LogPos = 0; $S.DbTools = ''
    $txtLog.Clear(); Remove-Item $log -Force -ErrorAction SilentlyContinue
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = $env:ComSpec
    $psi.Arguments = '/d /s /c ""' + $powerShellExe + '" -NoProfile -ExecutionPolicy Bypass -File "' + $installerScript + '" > "' + $log + '" 2>&1"'
    $psi.UseShellExecute = $false; $psi.CreateNoWindow = $true
    # The database is named automatically; the program is the one program repo checked on the first page (HRSYSTEM_REPO), read with the key
    # (the USB stick, the field there, the signed-in GitHub CLI, or github-token.txt next to Install.bat, which the installer reads itself).
    # The legal company name of the business page goes to update.json "company" (HRSYSTEM_COMPANY; empty for an existing install).
    $vars = @{ HRSYSTEM_AUTO = '1'; HRSYSTEM_ROOT = $S.Folder; HRSYSTEM_DATA = ($S.Folder + 'Data'); HRSYSTEM_MYSQL_ROOT_PASSWORD = $S.MysqlPw; HRSYSTEM_GITHUB_TOKEN = (Get-SetupToken); HRSYSTEM_REPO = $S.Repo; HRSYSTEM_COMPANY = $S.Company }
    # Temporary files on the chosen disk, not on C: (owner, 2026-12-21: C: may be full; the downloads, unpacking and npm cache go there).
    $tmpDir = Join-Path $S.Folder 'tmp'; New-Item -ItemType Directory -Force -Path $tmpDir | Out-Null
    $vars.TEMP = $tmpDir; $vars.TMP = $tmpDir; $vars.npm_config_cache = (Join-Path $tmpDir 'npm-cache')
    foreach ($k in $vars.Keys) { if ($vars[$k]) { $psi.EnvironmentVariables[$k] = [string]$vars[$k] } }
    $script:Proc = [System.Diagnostics.Process]::Start($psi)
    $timer.Start()
}
function Show-Result([bool]$ok, [string]$detail) {
    $S.Busy = $false
    $timer.Stop()
    Show-Page 7
    foreach ($b in @($btnDash, $btnApp, $btnKeys, $btnLog)) { $b.Visible = $true }
    $btnLog.Visible = $true; $btnRetry.Visible = (-not $ok)
    if ($ok) {
        $title.Text = 'Instalimi u krye'; $title.ForeColor = $cOk
        $subtitle.Text = 'HRSystem është gati dhe niset vetë me Windows.'
        $dashUrl = ''
        $uf = Join-Path $S.Folder 'dashboard-url.txt'
        if (Test-Path $uf) { $dashUrl = (Get-Content $uf -Raw).Trim() }
        $next = if ($S.SetupNote -eq 'IMPORTED') { 'Baza e të dhënave u importua. Hyni në aplikacion me llogarinë që ekziston në të.' } elseif ($S.SetupNote -eq 'LATER') { 'Përdoruesi i parë nuk u krijua: hapni aplikacionin te /setup për ta krijuar, ose importoni bazën e të dhënave nga Dashboard-i.' } elseif ($S.Existing -or $S.SetupNote -eq 'EXISTS') { 'Hapi tjetër: hapni aplikacionin dhe hyni me llogarinë ekzistuese.' } elseif ($S.SetupNote) { 'Pronari nuk u krijua vetë (' + $S.SetupNote + '). Hap aplikacionin te /setup dhe krijoje atje.' } else { 'Përdoruesi u krijua. Hyni në aplikacion me emrin "' + $S.User + '" dhe fjalëkalimin që zgjodhët.' }
        # PHP + phpMyAdmin (the dashboard's "Hap databazën"): ready, or the dashboard is still installing them by itself (no internet, slow PC)
        $dbLine = if ($S.DbTools -like 'READY|*') { 'gati (' + $S.DbTools.Substring(6) + ')' } else { 'Dashboard-i e instalon vetë pas pak (kërkon internet)' }
        $lblDone.Text = ('Aplikacioni:  http://localhost:' + $(if ($S.AppPort) { $S.AppPort } else { 3000 }) + "`r`n" + 'Dashboard-i:  ' + $(if ($dashUrl) { $dashUrl } else { '(hapet nga shortcut-i "HRSystem Dashboard" në desktop)' }) + "`r`n" + 'phpMyAdmin:  ' + $dbLine + "`r`n`r`n" + $next + $(if ($S.LicNote) { "`r`n" + $S.LicNote } else { '' }) + "`r`n" + 'Çelësat ruhen te skedari HRSystem-Keys.txt: ruajeni në një vend të sigurt.')
        $btnDash.Enabled = [bool]$dashUrl; $btnKeys.Visible = $true; $btnApp.Visible = $true; $btnDash.Visible = $true
    } else {
        $title.Text = 'Instalimi nuk u krye'; $title.ForeColor = $cBad
        $subtitle.Text = if ($S.UpdateNote) { 'Përditësimi nuk u krye. Më poshtë: çfarë ndodhi me versionin, me të dhënat dhe ku është backup-i.' } else { 'Të dhënat tuaja nuk u rrezikuan. Shihni arsyen më poshtë dhe provoni përsëri.' }
        $lblDone.Text = $detail
        $btnDash.Visible = $false; $btnApp.Visible = $false; $btnKeys.Visible = $false
    }
    $btnNext.Text = 'Mbyll'; $btnNext.Enabled = $true
}
function Complete-Install {
    $code = $script:Proc.ExitCode
    Read-LogTail
    $text = if (Test-Path $log) { try { [IO.File]::ReadAllText($log, $script:LogEncoding) } catch { Get-Content $log -Raw } } else { '' }
    if ($code -eq 0 -and $text -match '=== READY ===') {
        # The installer's last step says whether PHP + phpMyAdmin are ready: "DBTOOLS=READY|phpMyAdmin 5.2.3, PHP 8.3.36" or "DBTOOLS=LATER|<why>".
        $dbm = [regex]::Match($text, '(?m)^DBTOOLS=(READY|LATER)\|(.*?)\s*$')
        # The installer names the app's port (3000, or the next free one when 3000 was taken; kept in .env for ever)
        $pm = [regex]::Match($text, '(?m)^APPPORT=(\d+)\s*$'); $S.AppPort = if ($pm.Success) { [int]$pm.Groups[1].Value } else { 3000 }
        $S.DbTools = if ($dbm.Success -and $dbm.Groups[1].Value -eq 'READY') { 'READY|' + $dbm.Groups[2].Value } elseif ($dbm.Success) { 'LATER' } else { '' }
        $script:Pct = 98; $script:Label = 'Krijimi i pronarit'; Update-Progress; [System.Windows.Forms.Application]::DoEvents()
        $S.SetupNote = if ($S.Existing) { '' } elseif ($S.SqlFile) { Invoke-DatabaseImport } elseif ($S.Later) { 'LATER' } else { Invoke-OwnerSetup }
        $S.LicNote = if ($S.Existing) { '' } else { Send-Licence }
        $script:Pct = 100; $script:Label = 'Përfundim'; Update-Progress
        Show-Result $true ''; return
    }
    if ($text -match 'MYSQL_ROOT_PASSWORD_NEEDED') {
        $pw = Read-PasswordDialog 'Ky kompjuter ka tashmë një MySQL me fjalëkalim. Shkruaje fjalëkalimin e "root" për ta vazhduar instalimin:'
        if ($pw) { $S.MysqlPw = $pw; $S.Busy = $false; Show-Page 6; Start-Install; return }
    }
    # Colour codes of the build output (ESC[..m) are removed; a "GABIM:" line is the reason, other lines only when there is none
    # (2026-12-21: a build line "showError-....js" was shown as the reason, full of colour codes).
    $plain = @(($text -split "`r?`n") | ForEach-Object { ($_ -replace '\x1B\[[0-9;]*[A-Za-z]', '').TrimEnd() })
    $errLines = @($plain | Where-Object { $_ -match '^\s*GABIM' } | Select-Object -Last 3)
    if (-not $errLines.Count) { $errLines = @($plain | Where-Object { $_ -match '\bGABIM\b|\bERROR\b|\bError:|deshtoi|nuk u |mungon' } | Select-Object -Last 4) }
    if (-not $errLines.Count) { $errLines = @($plain | Where-Object { $_.Trim() } | Select-Object -Last 4) }
    # An update of an existing installation (the installer printed UPDATE=, BACKUP=, ROLLBACK=, ROLLBACK_DB=): say what happened to the version
    # and to the data, and where the backup is, instead of a general "nothing was at risk".
    $S.UpdateNote = ''
    $upd = [regex]::Match($text, '(?m)^UPDATE=(.+?)\s*$')
    if ($upd.Success) {
        $prev = $upd.Groups[1].Value
        $bk = [regex]::Match($text, '(?m)^BACKUP=(.+?)\s*$')
        $rb = [regex]::Match($text, '(?m)^ROLLBACK=(OK|FAIL)\|')
        $rbDb = [regex]::Match($text, '(?m)^ROLLBACK_DB=(OK|FAIL)\|')
        $notes = @()
        if (-not $bk.Success) { $notes += 'Backup-i i databazës nuk u bë, prandaj asgjë nuk u ndryshua: versioni ' + $prev + ' vazhdon si më parë.' }
        elseif (-not $rb.Success) { $notes += 'Aplikacioni nuk u ndërrua: versioni ' + $prev + ' vazhdon. Nëse SQL-i i versionit të ri u ndal në mes, databaza mund të jetë ndryshuar pjesërisht.' }
        else {
            $notes += $(if ($rb.Groups[1].Value -eq 'OK') { 'Versioni i ri nuk u nis: u kthye versioni ' + $prev + '.' } else { 'Versioni i ri nuk u nis dhe as versioni ' + $prev + ' nuk po përgjigjet: shihni HRSystem-Server.log.' })
            if ($rbDb.Success) { $notes += $(if ($rbDb.Groups[1].Value -eq 'OK') { 'Databaza u rikthye nga backup-i.' } else { 'Databaza NUK u rikthye: rikthejeni vetë backup-in (Dashboard-i ose sql-import.bat).' }) }
        }
        if ($bk.Success) { $notes += 'Backup-i i databazës para ndryshimit: ' + $bk.Groups[1].Value }
        $S.UpdateNote = $notes -join "`r`n"
    }
    $detail = 'Arsyeja:' + "`r`n" + ($errLines -join "`r`n")
    if ($S.UpdateNote) { $detail = $S.UpdateNote + "`r`n`r`n" + $detail }
    Show-Result $false ($detail + "`r`n`r`n" + 'Log-u i plotë: ' + $log)
}
$timer.Add_Tick({
    Read-LogTail
    Update-Progress
    if ($script:Proc -and $script:Proc.HasExited) { $timer.Stop(); Complete-Install }
})
function Read-PasswordDialog([string]$prompt) {
    $dlg = New-Object System.Windows.Forms.Form
    $dlg.Text = 'HRSystem'; $dlg.ClientSize = New-Object System.Drawing.Size(460, 170); $dlg.StartPosition = 'CenterParent'; $dlg.FormBorderStyle = 'FixedDialog'; $dlg.MaximizeBox = $false; $dlg.MinimizeBox = $false
    $null = Add-Label $dlg $prompt 16 14 428 44 $fN $cText
    $t = Add-Input $dlg 16 66 428 $true
    $ok = Add-Button $dlg 'Vazhdo' 344 116 100 34 $true
    $ok.DialogResult = 'OK'; $dlg.AcceptButton = $ok
    $r = $dlg.ShowDialog($form)
    if ($r -eq 'OK') { return $t.Text }
    return ''
}
$btnDash.Add_Click({ $uf = Join-Path $S.Folder 'dashboard-url.txt'; if (Test-Path $uf) { Start-Process ((Get-Content $uf -Raw).Trim()) } })
$btnApp.Add_Click({ $u = 'http://localhost:' + $(if ($S.AppPort) { $S.AppPort } else { 3000 }); if ($S.SetupNote -and $S.SetupNote -ne 'EXISTS') { $u += '/setup' }; Start-Process $u })
$btnKeys.Add_Click({ $k = Join-Path $S.Folder 'HRSystem-Keys.txt'; if (Test-Path $k) { Start-Process notepad.exe $k } })
$btnLog.Add_Click({ if (Test-Path $log) { Start-Process notepad.exe $log } })
$btnRetry.Add_Click({ $title.ForeColor = $cText; Show-Page 6; Start-Install })

# ------------------------------------------------------------------ start
if ($Preview) {
    New-Item -ItemType Directory -Force -Path $Preview | Out-Null
    # drawn off screen: a window that is not shown draws none of its child controls
    $form.StartPosition = 'Manual'; $form.Location = New-Object System.Drawing.Point(-3000, 60); $form.ShowInTaskbar = $false
    $form.Show(); [System.Windows.Forms.Application]::DoEvents(); if (Get-SetupToken) { [void](Connect-Repos $true) }
    function Save-Shot([string]$name) {
        [System.Windows.Forms.Application]::DoEvents()
        $bmp = New-Object System.Drawing.Bitmap($form.Width, $form.Height)
        $form.DrawToBitmap($bmp, (New-Object System.Drawing.Rectangle(0, 0, $form.Width, $form.Height)))
        $bmp.Save((Join-Path $Preview ($name + '.png')), [System.Drawing.Imaging.ImageFormat]::Png); $bmp.Dispose()
    }
    $S.Folder = 'C:\HRSystem'; $S.User = 'pronari'; $S.Owner = 'Emri Mbiemri'; $S.Brand = 'Biznesi Im'; $S.LogoName = 'logo.png'; $S.IconName = 'ikona.png'; $txtUser.Text = 'pronari'; $txtOwner.Text = 'Emri Mbiemri'; $txtBrand.Text = 'Biznesi Im'; $lblLogo.Text = 'logo.png'; $lblIcon.Text = 'ikona.png'
    foreach ($i in 0..5) { Show-Page $i; if ($i -eq 1) { $S.PathEdited = $true; $txtFolder.Text = 'C:\HRSystem' }; if ($i -eq 5) { Update-Summary }; Save-Shot ('page' + $i) }
    Show-Page 2; $rbImport.Checked = $true; Save-Shot 'page2_import'; $rbLater.Checked = $true; Save-Shot 'page2_later'; $rbNow.Checked = $true
    Show-Page 6; $txtLog.Visible = $true
    foreach ($chunk in @('=== Node.js ===', 'Node.js v22 - OK', '=== MySQL binaries ===', '=== Database + schema ===', '=== Paketat + build (disa minuta) ===')) { Add-LogText $chunk }
    $script:BuildStarted = (Get-Date).AddSeconds(-70); Update-Progress; Save-Shot 'page6'
    $S.Folder = 'C:\HRSystem'; $S.DbTools = 'READY|phpMyAdmin 5.2.3, PHP 8.3.36'; Show-Result $true ''; Save-Shot 'page7_ok'
    $S.DbTools = 'LATER'; $S.SetupNote = 'LATER'; Show-Result $true ''; Save-Shot 'page7_ok_later'; $S.SetupNote = ''
    Show-Result $false ("Arsyeja:`r`nGABIM: MySQL nuk u be ready pas nisjes.`r`n`r`nLog-u i plotë: $log"); Save-Shot 'page7_fail'
    $form.Dispose(); return
}
if ($SelfTest) {
    $form.StartPosition = 'Manual'; $form.Location = New-Object System.Drawing.Point(-3000, 60); $form.ShowInTaskbar = $false
    $form.Show(); [System.Windows.Forms.Application]::DoEvents()
    $S.Folder = Join-Path $env:TEMP 'hrsystem-selftest'; $S.Existing = $true
    Show-Page 6; Start-Install
    $t0 = Get-Date; $mid = $false
    while ($S.Busy -and ((Get-Date) - $t0).TotalSeconds -lt 90) {
        Start-Sleep -Milliseconds 200; [System.Windows.Forms.Application]::DoEvents()
        if (-not $mid -and $script:Pct -ge 40) { $mid = $true; $b = New-Object System.Drawing.Bitmap($form.Width, $form.Height); $form.DrawToBitmap($b, (New-Object System.Drawing.Rectangle(0, 0, $form.Width, $form.Height))); $b.Save((Join-Path $SelfTest 'selftest_mid.png')); $b.Dispose() }
    }
    [System.Windows.Forms.Application]::DoEvents()
    $b = New-Object System.Drawing.Bitmap($form.Width, $form.Height); $form.DrawToBitmap($b, (New-Object System.Drawing.Rectangle(0, 0, $form.Width, $form.Height))); $b.Save((Join-Path $SelfTest 'selftest_end.png')); $b.Dispose()
    'selftest: busy=' + $S.Busy + ' title=' + $title.Text + ' pct=' + $script:Pct
    $form.Dispose(); return
}
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin -and -not $FakeInstaller) {
    [void][System.Windows.Forms.MessageBox]::Show('Hape Install.bat si Administrator (klik i djathtë, Run as administrator).', 'HRSystem')
    return
}
Show-Page 0
[void]$form.ShowDialog()
