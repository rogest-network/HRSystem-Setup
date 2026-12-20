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
# the HRSystem logo (PNG, 336 px wide, transparent: it is drawn on the dark side panel; source: installer/brand/installer-logo.svg)
$logoB64 = 'iVBORw0KGgoAAAANSUhEUgAAAVAAAADICAYAAAC+qrlDAAAbr0lEQVR4nO3dD3AcV30H8N872XGwHXQwTYZpinViwlDbMD6XJu3USbVqKMQDHctQQgsYycy0BexM5BZKA5S7o0Cg0Fqe2NA/M0iKgZbQYGUKtaFQ7TVxhybN+Dxgux1SfDLNDE0oSMQ2lv/c9vtOd/H+3713+pPovp+Z530na9++Xd376u3u3UkJEREZYYASERligBIRGWKAEhEZYoASERligBIRGWKAEhEZYoASERligBIRGWKAEhEZYoASERligBIRGWKAEhEZYoASERligBIRGWKAEhEZYoASERligBIRGWKAEhEZYoASERligBIRGWKAEhEZYoASERligBIRGWKAEhEZYoASERligBIRGWKAEhEZYoASERligBIRGWKAEhEZYoASERligBIRGWKAEhEZYoASERligBIRGWKAEhEZYoASERligBIRGWKAEhEZYoASERligBIRGWKAEhEZYoASERligBIRGWKAEhEZYoASERligBIRGWKAEhEZYoASERligBIRGWKAEhEZYoASERligBIRGWKAEhEZYoASERligBIRGWKAEhEZYoASERligBIRGWKAEhEZYoASERligBIRGWKAEhEZYoASERligBIRGWKAEhEZYoASERligBIRGWKAEhEZYoASERligBIRGWKAEhEZYoASERligBIRGWKAEhEZYoASERligBIRGWKAEhEZYoASERligBIRGZq3AM3lrZxcudKDqtSuOJY8R2W6lC1aV9dUtWJXhYjIkEIxltto5aV2uc9RzpDjSB5fel5RSirKUWOSWVGunrAr+BIRUWpGAaqD06ld3uvIc3em2SolylaZFXsYpESUVksBitP0bO3ipb3iyJAsV0rGMtes3FOt2NN4REQUKXWAzs06Lx1yUJVlrn5qr1bu5GyUiOIolES59bcN4DrnqOM4WTzsCEqpaVwf3Vk99fAEHhIRBSQGqJ551mqXjqHakTKZlZs5EyWiMLEBimueOefi5WOdNPP0q89Er1nRy2uiROQXG6A9G7YgPJ9/L0+ab/qa6NTJo5tRJSJ6VmSA5jbeNlSr1UZRJchkMrip9PCYEBE1hAYoTt2zOHU/7XTwqbsfDlRVrcL1UJ7KE1EDciFo3YZbi+I4BVTJTanSmZOPFIWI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tyyqmiUNC7Ef/uPWzjaabaGNPNrI4kuCdqtotxr1XvflRKF49Ky/1UbK9qFKIZSo8tSpRyyhjoRT4QkJeUmPyoR/6jwtbwzQFjFAO1f06Xu615LS8hMI0Nz6LcO15E/P6VgZkT3VU0dHUKUOc1/EdTFR6V6QTstPMEDzVq42e+k0qhQis2plb7ViV4U6ir7Wd+7srB4XWRS3lm8e0fIRCFCtZ8OWCu7bbkKVXJSS41Mnj+ZRpQ5zIOJtlBhBnH12sNAAXbfh1qI4TgFVclOqdObkI0WhjlGfeZ6b3SuODEkAr312utAAxWl81pm9XMXNpG48JMCBmlKrVuZx+j6Nh7QMNa5x9qHYUld/X70lwdP2OoyP/rt2bLWFOhZyIVxu421DtVptFFWCTCazs3ri4TGhZasRoAVUE7X6riNaniIDVOO10Dm89tkZUgcor3tSQ2yA4lQ+h1P5Ck5VuvGwI2FAzahVK3I8dV/+UgTojCgpMjypKTZAtdxGK1+rXTqGakfKZFZurp6wK6jSMhcToPUP71i79toRvlyJ3BIDVMutv20AT6AxlG487AgYSDMoQ9VTD0/gIXUIhKglLgjNCkOToqQKUE3PRJ3apQkHl0bxcFnT1zyVWjlUPWFX8JCIKFTqANVwTTRbm700guogynI1nlm1cpjXPIkoSUsB2jQ3G708glP6PjxcFnC6XsbNoiEEZ1WIiFIwCtAmHaRSu2Q5Soaejy93qp+qOzImmZU2T9eJqFVtBagbTu9zcvlyTqBWq7974zkpkxFbtBUrqpxtElE7FAoRERlggBIRGWKAEhEZYoASERligBIRGWKAEhEZYoASERligBIRGWKAEhEZYoASERligBIRGWKAEhEZYoASERligBIRGWKAEhEZYoASERligBIRGWKAEhEZYoASERligBIRGWKAEhEZYoASERligBIRGWKAEhEZYoASERligBIRGWKAEhEZYoASERligBIRGWKAEhEZYoASERligBIRGWKAEhEZYoASERligBIRGWKAEhEZYoASERligBIRGWKAEhEZYoASERligBIRGWKAEhEZYoASERligBIRGWKAEhEZ+n8yzK6bcYjzmgAAAABJRU5ErkJggg=='
$logoPic = New-Object System.Windows.Forms.PictureBox
$logoPic.Location = New-Object System.Drawing.Point(24, 14); $logoPic.Size = New-Object System.Drawing.Size(168, 100); $logoPic.SizeMode = 'Zoom'; $logoPic.BackColor = [System.Drawing.Color]::Transparent
try { $logoPic.Image = [System.Drawing.Image]::FromStream((New-Object System.IO.MemoryStream(, [Convert]::FromBase64String($logoB64)))) } catch { }
$side.Controls.Add($logoPic)
$null = Add-Label $side 'Instalimi' 26 116 190 20 $fS (Rgb '#94A3B8')

$stepNames = @('Mirë se vini', 'Vendi i instalimit', 'Përdoruesi', 'Biznesi', 'Përmbledhja', 'Instalimi', 'Përfundimi')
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
$pages = 0..6 | ForEach-Object { New-Page }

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
# The program: the key on the USB stick (one fine-grained key for all repositories) lists the HRSystem programs it reaches and the owner
# picks one. No token field (owner, 2026-12-20): the key is never typed here.
$null = Add-Label $pages[0] 'Programi' 0 164 300 20 $fB
$cmbRepo = New-Object System.Windows.Forms.ComboBox
$cmbRepo.Location = New-Object System.Drawing.Point(0, 188); $cmbRepo.Size = New-Object System.Drawing.Size(490, 28); $cmbRepo.DropDownStyle = 'DropDownList'; $cmbRepo.Font = $fN
$cmbRepo.DisplayMember = 'Text'; Set-NiceCombo $cmbRepo
$pages[0].Controls.Add($cmbRepo)
$lblRepo = Add-Label $pages[0] 'Po kërkohen programet...' 0 222 490 36 $fS $cMuted
$null = Add-Label $pages[0] $verText 0 326 490 24 $fS $cMuted

# The HRSystem repositories a token reaches, each with at least one version Release (never the Dashboard / Setup repos); the Template last.
function Get-RepoChoices([string]$Token) {
    $h = @{ Authorization = "Bearer $Token"; 'User-Agent' = 'hrsystem-setup'; Accept = 'application/vnd.github+json' }
    # (Windows PowerShell 5.1 hands a JSON array over as ONE object: the ForEach-Object below unrolls it)
    $repos = @((Invoke-RestMethod -Uri 'https://api.github.com/user/repos?per_page=100&sort=updated' -Headers $h -TimeoutSec 20) | ForEach-Object { $_ })
    $names = @($repos | ForEach-Object { [string]$_.full_name } | Where-Object { $_ -match '/HRSystem-' -and $_ -notmatch '-(Dashboard|Setup)$' })
    $names = @($names | Where-Object { $_ -notmatch '-Template$' }) + @($names | Where-Object { $_ -match '-Template$' })
    $out = @()
    foreach ($n in $names) {
        try {
            $rel = @((Invoke-RestMethod -Uri "https://api.github.com/repos/$n/releases?per_page=5" -Headers $h -TimeoutSec 20) | ForEach-Object { $_ })
            $ver = $rel | Where-Object { -not $_.draft -and $_.tag_name -match '^[vV]\d+\.\d+\.\d+$' } | Select-Object -First 1
            if (-not $ver) { continue }
            $short = $n.Split('/')[1]
            $label = if ($short -match '-Template$') { "$short (versioni bazë)" } else { $short }
            $out += [pscustomobject]@{ Repo = $n; Text = ($label + '   ·   ' + $ver.tag_name) }
        } catch { }
    }
    return $out
}
# The key from the USB stick, else github-token.txt next to Install.bat, else the signed-in GitHub CLI (never shown or stored by the window).
function Get-SetupToken {
    # One fine-grained key for all repositories, kept on the USB stick (owner, 2026-12-20): the stick's setup passes it on
    # (HRSYSTEM_GITHUB_TOKEN, from setup-token.txt next to Install.bat on the stick), or github-token.txt next to this Install.bat.
    if ($env:HRSYSTEM_GITHUB_TOKEN) { return ([string]$env:HRSYSTEM_GITHUB_TOKEN).Trim() }
    $f = Join-Path $here 'github-token.txt'
    if (Test-Path $f) { $t = (Get-Content $f | Where-Object { $_.Trim() } | Select-Object -First 1); if ($t) { return ([string]$t).Trim() } }
    $gh = Get-Command gh -ErrorAction SilentlyContinue
    if ($gh) { try { $t = (& $gh.Source auth token 2>$null | Select-Object -First 1); if ($t) { return ([string]$t).Trim() } } catch { } }
    return ''
}
function Connect-Repos([bool]$Quiet = $false) {
    $token = Get-SetupToken
    if (-not $token) { if (-not $Quiet) { $lblRepo.ForeColor = $cBad; $lblRepo.Text = 'Mungon çelësi: vendoseni setup-token.txt pranë Install.bat në USB.' }; return $false }
    $form.Cursor = 'WaitCursor'; $lblRepo.ForeColor = $cMuted; $lblRepo.Text = 'Po lidhet me GitHub...'; $form.Refresh()
    try {
        $list = @(Get-RepoChoices $token)
        $cmbRepo.Items.Clear()
        foreach ($item in $list) { [void]$cmbRepo.Items.Add($item) }
        if ($list.Count) {
            $cmbRepo.SelectedIndex = -1   # nothing chosen by default (owner, 2026-12-20)
            $lblRepo.ForeColor = $cOk; $lblRepo.Text = "U gjetën $($list.Count) programe. Zgjidhni atë që do të instalohet."
            return $true
        }
        $lblRepo.ForeColor = $cBad; $lblRepo.Text = 'Çelësi nuk arrin asnjë program HRSystem me version.'
        return $false
    } catch {
        $cmbRepo.Items.Clear()
        $lblRepo.ForeColor = $cBad; $lblRepo.Text = 'Çelësi nuk u pranua nga GitHub ose nuk ka internet.'
        return $false
    } finally { $form.Cursor = 'Default' }
}
# With the GitHub CLI signed in on this PC the list is filled at once (no token to type).
# With the key on the USB stick (or the GitHub CLI signed in) the list is filled at once: Next, pick the program, Next.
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

# ------------------------------------------------------------------ page 4: summary
# The choices as one card with a line between the rows (redesign 2026-12-20).
$sumCard = New-Object System.Windows.Forms.Panel; $sumCard.Location = New-Object System.Drawing.Point(0, 0); $sumCard.Size = New-Object System.Drawing.Size(490, 218); $sumCard.BackColor = $cSoft
$pages[4].Controls.Add($sumCard)
$summaryRows = @()
for ($i = 0; $i -lt 6; $i++) {
    $summaryRows += ,@((Add-Label $sumCard '' 16 (10 + $i * 34) 150 24 $fS $cMuted), (Add-Label $sumCard '' 170 (9 + $i * 34) 310 24 $fB $cText))
    if ($i -lt 5) { $ln = New-Object System.Windows.Forms.Panel; $ln.Location = New-Object System.Drawing.Point(16, (39 + $i * 34)); $ln.Size = New-Object System.Drawing.Size(458, 1); $ln.BackColor = $cLine; $sumCard.Controls.Add($ln) }
}
$lblSummary = Add-Label $pages[4] '' 0 232 490 110 $fS $cMuted

# ------------------------------------------------------------------ page 5: installing
$lblStep = Add-Label $pages[5] 'Po përgatitet...' 0 4 490 26 $fB
$progressTrack = New-Object System.Windows.Forms.Panel
$progressTrack.Location = New-Object System.Drawing.Point(0, 38); $progressTrack.Size = New-Object System.Drawing.Size(490, 14); $progressTrack.BackColor = $cLine
$pages[5].Controls.Add($progressTrack)
$progressFill = New-Object System.Windows.Forms.Panel
$progressFill.Location = New-Object System.Drawing.Point(0, 0); $progressFill.Size = New-Object System.Drawing.Size(0, 14); $progressFill.BackColor = $cAccent
$progressTrack.Controls.Add($progressFill)
$lblPct = Add-Label $pages[5] '0%' 0 60 490 22 $fS $cMuted
$null = Add-Label $pages[5] 'Ju lutemi mos e mbyllni dritaren. Instalimi i Node.js, MySQL, ndërtimi i aplikacionit dhe, në fund, PHP me phpMyAdmin mund të zgjasin disa minuta.' 0 94 490 40 $fS $cMuted
$btnDetails = Add-Button $pages[5] 'Shfaq detajet' 0 140 130 28
$txtLog = New-Object System.Windows.Forms.TextBox
$txtLog.Location = New-Object System.Drawing.Point(0, 176); $txtLog.Size = New-Object System.Drawing.Size(490, 190); $txtLog.Multiline = $true; $txtLog.ReadOnly = $true
$txtLog.ScrollBars = 'Vertical'; $txtLog.Font = $fMono; $txtLog.BackColor = $cSoft; $txtLog.Visible = $false
$pages[5].Controls.Add($txtLog)
$btnDetails.Add_Click({ $txtLog.Visible = -not $txtLog.Visible; $btnDetails.Text = if ($txtLog.Visible) { 'Fshih detajet' } else { 'Shfaq detajet' } })

# ------------------------------------------------------------------ page 6: done
$lblDone = Add-Label $pages[6] '' 0 0 490 140 $fN $cText
$btnDash = Add-Button $pages[6] 'Hap dashboard-in' 0 160 180 36 $true
$btnApp = Add-Button $pages[6] 'Hap aplikacionin' 190 160 150 36
$btnKeys = Add-Button $pages[6] 'Çelësat' 350 160 100 36
$btnLog = Add-Button $pages[6] 'Hap log-un' 0 206 150 30
$btnRetry = Add-Button $pages[6] 'Provo përsëri' 160 206 150 30 $true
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
    $stepCount.Text = if ($i -le 4) { 'HAPI ' + ($i + 1) + ' NGA 5' } else { '' }
    $btnBack.Visible = ($i -ge 1 -and $i -le 4)
    $btnCancel.Visible = ($i -le 4)
    $btnNext.Text = switch ($i) { 4 { 'Instalo' } 5 { 'Instalimi...' } 6 { 'Mbyll' } default { 'Vazhdo' } }
    $btnNext.Enabled = ($i -ne 5)
    if ($i -eq 1) { [void](Update-Location) }
    if ($i -eq 4) { Update-Summary }
}
function Update-Summary {
    $f = $txtFolder.Text.Trim().TrimEnd('')
    $rows = @(
        @('Programi', $(if ($S.RepoText) { $S.RepoText } else { 'versioni bazë' })),
        @('Dosja e instalimit', $f),
        @('Të dhënat', ($f + 'Data')),
        @('Përdoruesi', $(if ($S.Existing) { 'ekziston tashmë (nuk ndryshon)' } elseif ($S.SqlFile) { 'vjen me databazën e importuar' } elseif ($S.Later) { 'do krijohet më vonë' } else { $S.User + '  (' + $S.Owner + ')' })),
        @('Biznesi', $(if ($S.Existing -or $S.Later) { '-' } else { $S.Brand })),
        @('Logo / ikona', $(if ($S.Existing -or $S.Later) { '-' } else { $(if ($S.LogoName) { $S.LogoName } else { 'standarde' }) + '  /  ' + $(if ($S.IconName) { $S.IconName } else { 'standarde' }) }))
    )
    for ($i = 0; $i -lt 6; $i++) { $summaryRows[$i][0].Text = $rows[$i][0]; $summaryRows[$i][1].Text = $rows[$i][1] }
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
        if (-not $cmbRepo.Items.Count) { if (-not (Connect-Repos)) { return $false } }
        if (-not $cmbRepo.SelectedItem) { $lblRepo.ForeColor = $cBad; $lblRepo.Text = 'Zgjidhni programin që do të instalohet.'; return $false }
        $S.Repo = if ($cmbRepo.SelectedItem) { [string]$cmbRepo.SelectedItem.Repo } else { '' }
        $S.RepoText = if ($cmbRepo.SelectedItem) { [string]$cmbRepo.SelectedItem.Text } else { '' }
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
    return $true
}
$btnNext.Add_Click({
    $i = $S.Page
    if ($i -eq 6) { $form.Close(); return }
    if (-not (Test-Page $i)) { return }
    if ($i -eq 4) { Show-Page 5; Start-Install; return }
    # An existing installation skips the owner and business only when its app already has an owner (2026-12-21: an install that failed
    # before the owner was created was found as "existing" on the next run, so the owner was never made and /setup asked for it again).
    if ($i -eq 1 -and $S.Existing) { if (Test-HasOwner) { Show-Page 4; return } else { $S.Existing = $false } }
    if ($i -eq 2 -and $S.Later) { Show-Page 4; return }       # owner and business are created later
    Show-Page ($i + 1)
})
$btnBack.Add_Click({ if ($S.Page -eq 4 -and $S.Existing) { Show-Page 1 } elseif ($S.Page -eq 4 -and $S.Later) { Show-Page 2 } elseif ($S.Page -gt 0) { Show-Page ($S.Page - 1) } })
$btnCancel.Add_Click({ if ([System.Windows.Forms.MessageBox]::Show('Ta anuloj instalimin?', 'HRSystem', 'YesNo', 'Question') -eq 'Yes') { $form.Close() } })
$form.Add_FormClosing({
    param($sender, $e)
    if ($S.Busy) { $e.Cancel = $true; [void][System.Windows.Forms.MessageBox]::Show('Instalimi po vazhdon. Prit sa të mbarojë.', 'HRSystem') }
})

# ------------------------------------------------------------------ running the installer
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
function Start-Install {
    $S.Busy = $true
    $script:Pct = 2; $script:Label = 'Po nis...'; $script:BuildStarted = $null; $script:ToolsStarted = $null; $script:LogPos = 0; $S.DbTools = ''
    $txtLog.Clear(); Remove-Item $log -Force -ErrorAction SilentlyContinue
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = $env:ComSpec
    $psi.Arguments = '/d /s /c ""' + $powerShellExe + '" -NoProfile -ExecutionPolicy Bypass -File "' + $installerScript + '" > "' + $log + '" 2>&1"'
    $psi.UseShellExecute = $false; $psi.CreateNoWindow = $true
    # The database is named automatically; the program is the repository chosen on the first page (HRSYSTEM_REPO), read with the token typed there
    # (or the signed-in GitHub CLI, or github-token.txt next to Install.bat, which the installer reads itself).
    $vars = @{ HRSYSTEM_AUTO = '1'; HRSYSTEM_ROOT = $S.Folder; HRSYSTEM_DATA = ($S.Folder + 'Data'); HRSYSTEM_MYSQL_ROOT_PASSWORD = $S.MysqlPw; HRSYSTEM_GITHUB_TOKEN = (Get-SetupToken); HRSYSTEM_REPO = $S.Repo }
    foreach ($k in $vars.Keys) { if ($vars[$k]) { $psi.EnvironmentVariables[$k] = [string]$vars[$k] } }
    $script:Proc = [System.Diagnostics.Process]::Start($psi)
    $timer.Start()
}
function Show-Result([bool]$ok, [string]$detail) {
    $S.Busy = $false
    $timer.Stop()
    Show-Page 6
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
        $lblDone.Text = ('Aplikacioni:  http://localhost:' + $(if ($S.AppPort) { $S.AppPort } else { 3000 }) + "`r`n" + 'Dashboard-i:  ' + $(if ($dashUrl) { $dashUrl } else { '(hapet nga shortcut-i "HRSystem Dashboard" në desktop)' }) + "`r`n" + 'phpMyAdmin:  ' + $dbLine + "`r`n`r`n" + $next + "`r`n" + 'Çelësat ruhen te skedari HRSystem-Keys.txt: ruajeni në një vend të sigurt.')
        $btnDash.Enabled = [bool]$dashUrl; $btnKeys.Visible = $true; $btnApp.Visible = $true; $btnDash.Visible = $true
    } else {
        $title.Text = 'Instalimi nuk u krye'; $title.ForeColor = $cBad
        $subtitle.Text = 'Të dhënat tuaja nuk u rrezikuan. Shihni arsyen më poshtë dhe provoni përsëri.'
        $lblDone.Text = $detail
        $btnDash.Visible = $false; $btnApp.Visible = $false; $btnKeys.Visible = $false
    }
    $btnNext.Text = 'Mbyll'; $btnNext.Enabled = $true
}
function Complete-Install {
    $code = $script:Proc.ExitCode
    Read-LogTail
    $text = if (Test-Path $log) { Get-Content $log -Raw } else { '' }
    if ($code -eq 0 -and $text -match '=== READY ===') {
        # The installer's last step says whether PHP + phpMyAdmin are ready: "DBTOOLS=READY|phpMyAdmin 5.2.3, PHP 8.3.36" or "DBTOOLS=LATER|<why>".
        $dbm = [regex]::Match($text, '(?m)^DBTOOLS=(READY|LATER)\|(.*?)\s*$')
        # The installer names the app's port (3000, or the next free one when 3000 was taken; kept in .env for ever)
        $pm = [regex]::Match($text, '(?m)^APPPORT=(\d+)\s*$'); $S.AppPort = if ($pm.Success) { [int]$pm.Groups[1].Value } else { 3000 }
        $S.DbTools = if ($dbm.Success -and $dbm.Groups[1].Value -eq 'READY') { 'READY|' + $dbm.Groups[2].Value } elseif ($dbm.Success) { 'LATER' } else { '' }
        $script:Pct = 98; $script:Label = 'Krijimi i pronarit'; Update-Progress; [System.Windows.Forms.Application]::DoEvents()
        $S.SetupNote = if ($S.Existing) { '' } elseif ($S.SqlFile) { Invoke-DatabaseImport } elseif ($S.Later) { 'LATER' } else { Invoke-OwnerSetup }
        $script:Pct = 100; $script:Label = 'Përfundim'; Update-Progress
        Show-Result $true ''; return
    }
    if ($text -match 'MYSQL_ROOT_PASSWORD_NEEDED') {
        $pw = Read-PasswordDialog 'Ky kompjuter ka tashmë një MySQL me fjalëkalim. Shkruaje fjalëkalimin e "root" për ta vazhduar instalimin:'
        if ($pw) { $S.MysqlPw = $pw; $S.Busy = $false; Show-Page 5; Start-Install; return }
    }
    # Colour codes of the build output (ESC[..m) are removed; a "GABIM:" line is the reason, other lines only when there is none
    # (2026-12-21: a build line "showError-....js" was shown as the reason, full of colour codes).
    $plain = @(($text -split "`r?`n") | ForEach-Object { ($_ -replace '\x1B\[[0-9;]*[A-Za-z]', '').TrimEnd() })
    $errLines = @($plain | Where-Object { $_ -match '^\s*GABIM' } | Select-Object -Last 3)
    if (-not $errLines.Count) { $errLines = @($plain | Where-Object { $_ -match '\bGABIM\b|\bERROR\b|\bError:|deshtoi|nuk u |mungon' } | Select-Object -Last 4) }
    if (-not $errLines.Count) { $errLines = @($plain | Where-Object { $_.Trim() } | Select-Object -Last 4) }
    Show-Result $false (('Arsyeja:' + "`r`n" + ($errLines -join "`r`n")) + "`r`n`r`n" + 'Log-u i plotë: ' + $log)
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
$btnRetry.Add_Click({ $title.ForeColor = $cText; Show-Page 5; Start-Install })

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
    foreach ($i in 0..4) { Show-Page $i; if ($i -eq 1) { $S.PathEdited = $true; $txtFolder.Text = 'C:\HRSystem' }; if ($i -eq 4) { Update-Summary }; Save-Shot ('page' + $i) }
    Show-Page 2; $rbImport.Checked = $true; Save-Shot 'page2_import'; $rbLater.Checked = $true; Save-Shot 'page2_later'; $rbNow.Checked = $true
    Show-Page 5; $txtLog.Visible = $true
    foreach ($chunk in @('=== Node.js ===', 'Node.js v22 - OK', '=== MySQL binaries ===', '=== Database + schema ===', '=== Paketat + build (disa minuta) ===')) { Add-LogText $chunk }
    $script:BuildStarted = (Get-Date).AddSeconds(-70); Update-Progress; Save-Shot 'page5'
    $S.Folder = 'C:\HRSystem'; $S.DbTools = 'READY|phpMyAdmin 5.2.3, PHP 8.3.36'; Show-Result $true ''; Save-Shot 'page6_ok'
    $S.DbTools = 'LATER'; $S.SetupNote = 'LATER'; Show-Result $true ''; Save-Shot 'page6_ok_later'; $S.SetupNote = ''
    Show-Result $false ("Arsyeja:`r`nGABIM: MySQL nuk u be ready pas nisjes.`r`n`r`nLog-u i plotë: $log"); Save-Shot 'page6_fail'
    $form.Dispose(); return
}
if ($SelfTest) {
    $form.StartPosition = 'Manual'; $form.Location = New-Object System.Drawing.Point(-3000, 60); $form.ShowInTaskbar = $false
    $form.Show(); [System.Windows.Forms.Application]::DoEvents()
    $S.Folder = Join-Path $env:TEMP 'hrsystem-selftest'; $S.Existing = $true
    Show-Page 5; Start-Install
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
