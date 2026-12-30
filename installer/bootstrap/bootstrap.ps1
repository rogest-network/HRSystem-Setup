# HRS-Setup.zip: the one small file that is kept on the USB stick (owner, 2026-10-22). It never changes: every time it runs it downloads the NEWEST Setup
# from the private repo rogest-network/HRSystem-Setup (Releases), unpacks it and opens its Install.bat (the setup window). Nothing has to be copied to the USB again
# when the setup changes. The read-only GitHub token for that repo is in setup-token.txt next to Install.bat (put there when the zip was made); without it
# the window asks once and remembers it for this Windows user (DPAPI).
# -NoLaunch (tests): download and unpack, print the folder, do not open the setup.
param([switch]$NoLaunch)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()
Add-Type -AssemblyName System.Security
$repo = 'rogest-network/HRSystem-Setup'
$zipRoot = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
$cache = Join-Path $env:LOCALAPPDATA 'HRSystem-Setup'
$tokenFile = Join-Path $env:APPDATA 'HRSystem\setup-token.dat'

# ------------------------------------------------------------------ the little window
function Rgb([string]$hex) { [System.Drawing.ColorTranslator]::FromHtml($hex) }
$form = New-Object System.Windows.Forms.Form
$form.Text = 'HRSystem · Setup'; $form.ClientSize = New-Object System.Drawing.Size(460, 190); $form.StartPosition = 'CenterScreen'
$form.FormBorderStyle = 'FixedSingle'; $form.MaximizeBox = $false; $form.MinimizeBox = $false; $form.BackColor = [System.Drawing.Color]::White
$fN = New-Object System.Drawing.Font('Segoe UI', 10); $fB = New-Object System.Drawing.Font('Segoe UI Semibold', 11); $fS = New-Object System.Drawing.Font('Segoe UI', 9)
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
$logo = New-Object System.Windows.Forms.PictureBox; $logo.SizeMode = 'Zoom'; $logo.Location = New-Object System.Drawing.Point(24, 24); $logo.Size = New-Object System.Drawing.Size(48, 48); $form.Controls.Add($logo)
try { $logo.Image = New-HrMark 144; $form.Icon = [System.Drawing.Icon]::FromHandle((New-HrMark 64).GetHicon()) } catch { }
$title = New-Object System.Windows.Forms.Label; $title.Text = 'HRSystem Setup'; $title.Font = New-Object System.Drawing.Font('Segoe UI Semibold', 15); $title.Location = New-Object System.Drawing.Point(82, 22); $title.Size = New-Object System.Drawing.Size(360, 30); $form.Controls.Add($title)
$status = New-Object System.Windows.Forms.Label; $status.Font = $fN; $status.ForeColor = Rgb '#475569'; $status.Location = New-Object System.Drawing.Point(24, 88); $status.Size = New-Object System.Drawing.Size(412, 44); $form.Controls.Add($status)
$bar = New-Object System.Windows.Forms.ProgressBar; $bar.Style = 'Marquee'; $bar.MarqueeAnimationSpeed = 28; $bar.Location = New-Object System.Drawing.Point(24, 142); $bar.Size = New-Object System.Drawing.Size(412, 8); $form.Controls.Add($bar)
$sub = New-Object System.Windows.Forms.Label; $sub.Text = 'Merret versioni i fundit nga interneti'; $sub.Font = $fS; $sub.ForeColor = Rgb '#64748B'; $sub.Location = New-Object System.Drawing.Point(84, 52); $sub.Size = New-Object System.Drawing.Size(360, 20); $form.Controls.Add($sub)
function Say([string]$text) { $status.Text = $text; [System.Windows.Forms.Application]::DoEvents() }

function Ask-Token {
    $dlg = New-Object System.Windows.Forms.Form
    $dlg.Text = 'HRSystem · Setup'; $dlg.ClientSize = New-Object System.Drawing.Size(460, 170); $dlg.StartPosition = 'CenterScreen'; $dlg.FormBorderStyle = 'FixedDialog'; $dlg.MaximizeBox = $false; $dlg.MinimizeBox = $false
    $l = New-Object System.Windows.Forms.Label; $l.Text = 'Ngjit tokenin GitHub vetëm-lexim (ai hap setup-in dhe merr programin e klientit; vetëm herën e parë në këtë kompjuter):'; $l.Font = $fN; $l.Location = New-Object System.Drawing.Point(16, 14); $l.Size = New-Object System.Drawing.Size(428, 44); $dlg.Controls.Add($l)
    $t = New-Object System.Windows.Forms.TextBox; $t.UseSystemPasswordChar = $true; $t.Font = $fN; $t.Location = New-Object System.Drawing.Point(16, 66); $t.Size = New-Object System.Drawing.Size(428, 28); $dlg.Controls.Add($t)
    $ok = New-Object System.Windows.Forms.Button; $ok.Text = 'Vazhdo'; $ok.Location = New-Object System.Drawing.Point(344, 116); $ok.Size = New-Object System.Drawing.Size(100, 34); $ok.DialogResult = 'OK'; $dlg.Controls.Add($ok); $dlg.AcceptButton = $ok
    if ($dlg.ShowDialog() -eq 'OK') { return $t.Text.Trim() }
    return ''
}
function Get-SetupToken {
    if ($env:HRSYSTEM_SETUP_TOKEN) { return $env:HRSYSTEM_SETUP_TOKEN.Trim() }
    $file = Join-Path $zipRoot 'setup-token.txt'
    if (Test-Path $file) { $v = (Get-Content $file | Where-Object { $_.Trim() } | Select-Object -First 1); if ($v) { return $v.Trim() } }
    if (Test-Path $tokenFile) {
        try { return [Text.Encoding]::UTF8.GetString([Security.Cryptography.ProtectedData]::Unprotect([Convert]::FromBase64String((Get-Content $tokenFile -Raw).Trim()), $null, 'CurrentUser')) } catch { }
    }
    # No token is asked here (owner, 2026-10-23): the token is optional and is typed in the setup window itself. Without one the newest setup is tried anonymously and,
    # when the repo is private or there is no internet, the copy of the setup that is inside this zip (setup\) is used.
    return ''
}
# GitHub sends the file from another address; the token must not follow it, so the redirect is followed by hand.
function Save-Asset([string]$url, [string]$token, [string]$target) {
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $req = [Net.HttpWebRequest]::Create($url); $req.AllowAutoRedirect = $false; $req.UserAgent = 'hrsystem-bootstrap'; $req.Accept = 'application/octet-stream'; if ($token) { $req.Headers.Add('Authorization', "Bearer $token") }
    $res = $req.GetResponse()
    try {
        if ([int]$res.StatusCode -in 301, 302, 303, 307, 308) { $loc = $res.Headers['Location']; $res.Close(); Invoke-WebRequest -UseBasicParsing -Uri $loc -OutFile $target | Out-Null }
        else { $f = [IO.File]::Create($target); try { $res.GetResponseStream().CopyTo($f) } finally { $f.Close() } }
    } finally { $res.Close() }
}
# Install.bat restarts itself as Administrator and that drops the environment, so the key is also left encrypted for this Windows user (DPAPI);
# the setup window reads it from there. The uninstall removes the file.
function Save-TokenForSetup([string]$token) {
    if (-not $token) { return }
    try {
        New-Item -ItemType Directory -Force -Path (Split-Path -Parent $tokenFile) | Out-Null
        $enc = [Security.Cryptography.ProtectedData]::Protect([Text.Encoding]::UTF8.GetBytes($token), $null, 'CurrentUser')
        Set-Content -Path $tokenFile -Value ([Convert]::ToBase64String($enc)) -Encoding ascii
    } catch { }
}
function Open-Setup([string]$folder) {
    $bat = Join-Path $folder 'Install.bat'
    if (-not (Test-Path $bat)) { throw 'Install.bat nuk u gjet te setup-i i shkarkuar.' }
    if ($NoLaunch) { Write-Output ('SETUP_FOLDER=' + $folder); return }
    Start-Process -FilePath $bat -WorkingDirectory $folder
}

$form.Show(); Say 'Po kontrollohet versioni i fundit...'
try {
    $token = Get-SetupToken
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $headers = @{ 'User-Agent' = 'hrsystem-bootstrap'; Accept = 'application/vnd.github+json' }
    if ($token) { $headers.Authorization = "Bearer $token" }
    $rel = Invoke-RestMethod -Uri "https://api.github.com/repos/$repo/releases/latest" -Headers $headers -TimeoutSec 30
    $asset = $rel.assets | Where-Object { $_.name -match '-Setup\.zip$' } | Select-Object -First 1
    if (-not $asset) { throw 'Release-i i fundit nuk ka skedarin e setup-it.' }
    $folder = Join-Path $cache ($rel.tag_name -replace '[^A-Za-z0-9._-]', '_')
    $stamp = Join-Path $folder '.asset'
    $mark = "$($asset.id):$($asset.updated_at)"
    if (-not ((Test-Path (Join-Path $folder 'Install.bat')) -and (Test-Path $stamp) -and ((Get-Content $stamp -Raw).Trim() -eq $mark))) {
        Say ('Po shkarkohet ' + $asset.name + ' (' + [math]::Round($asset.size / 1MB, 1) + ' MB)...')
        $tmp = Join-Path $env:TEMP $asset.name
        Save-Asset $asset.url $token $tmp
        if ((Get-Item $tmp).Length -ne $asset.size) { throw 'Shkarkimi nuk u plotësua.' }
        Say 'Po hapet setup-i...'
        if (Test-Path $folder) { Remove-Item $folder -Recurse -Force }
        New-Item -ItemType Directory -Force -Path $folder | Out-Null
        Expand-Archive -Path $tmp -DestinationPath $folder -Force
        Remove-Item $tmp -Force
        Set-Content -Path $stamp -Value $mark -Encoding ascii
        # only the newest unpacked setup is kept
        Get-ChildItem $cache -Directory -ErrorAction SilentlyContinue | Where-Object { $_.FullName -ne $folder } | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
    } else { Say 'Setup-i i fundit është tashmë këtu. Po hapet...' }
    $form.Close()
    # The same read-only token also lets the installer fetch the client's program from the client's own repo (the repo is found from the token),
    # so nothing has to be asked again in the setup window.
    if ($token) { $env:HRSYSTEM_GITHUB_TOKEN = $token; Save-TokenForSetup $token }
    Open-Setup $folder
}
catch {
    $reason = $_.Exception.Message
    $form.Hide()
    # private repo, no token or no internet: the last unpacked setup, else the copy inside this zip (setup\), opens without asking anything
    $old = Get-ChildItem $cache -Directory -ErrorAction SilentlyContinue | Where-Object { Test-Path (Join-Path $_.FullName 'Install.bat') } | Sort-Object LastWriteTime -Descending | Select-Object -First 1
    $bundled = Join-Path $zipRoot 'setup'
    if (-not $old -and (Test-Path (Join-Path $bundled 'Install.bat'))) { $old = Get-Item $bundled }
    if ($old) {
        if ($token) { $env:HRSYSTEM_GITHUB_TOKEN = $token; Save-TokenForSetup $token }
        Open-Setup $old.FullName
    } else {
        if ($NoLaunch) { Write-Output ('GABIM: ' + $reason) } else { [void][System.Windows.Forms.MessageBox]::Show("Setup-i nuk u mor: $reason`r`n`r`nKontrollo internetin dhe tokenin.", 'HRSystem Setup', 'OK', 'Error') }
    }
}
finally { try { $form.Dispose() } catch { } }
