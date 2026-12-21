# HRSystem updater (update.bat): puts a newer version on this computer.
#   update.bat            looks at GitHub for the newest Release, and installs it if it is newer than the installed one
#   update.bat check      only says whether a newer version exists
#   update.bat <zip>      installs that HRSystem-<x>.zip (no GitHub needed)
# Steps: database backup -> unzip -> install packages and build -> the SQL of the version (migrations) -> switch -> health check;
# if the new version does not answer, the old one and the database of the backup are put back. The end says SUKSES or GABIM.
param([string]$Zip = '')
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
. (Join-Path (Split-Path -Parent $MyInvocation.MyCommand.Path) 'hr-common.ps1')

$checkOnly = ($Zip -eq 'check')
if ($checkOnly) { $Zip = '' }
New-Item -ItemType Directory -Force -Path $script:Root | Out-Null
# Temporary files on the install disk, not on C: (owner, 2026-12-21).
$tmpDir = Join-Path $script:Root 'tmp'; New-Item -ItemType Directory -Force -Path $tmpDir | Out-Null
$env:TEMP = $tmpDir; $env:TMP = $tmpDir; $env:npm_config_cache = (Join-Path $tmpDir 'npm-cache')
try { Start-Transcript -Path (Join-Path $script:Root 'Updater.log') -Append | Out-Null } catch { }

try {
  if (-not (Is-Admin) -and -not $env:HRSYSTEM_ROOT) { throw 'Hape update.bat si Administrator.' }  # a test root (HRSYSTEM_ROOT) cannot touch the real install
  $installed = Get-InstalledVersion
  # A rebuild of the same version is installed as <version>-b2, -b3 ...; an install named by a number of before the 2026-12-21 renumbering
  # counts as its new number (Get-ProductVersion). The folder name ($installed) stays as it is.
  $installedVersion = Get-ProductVersion $installed
  if (-not $installed) { throw "HRSystem nuk eshte instaluar ne $($script:Root) (mungon current.txt)." }
  $cfg = Use-HrEnv
  $port = [int]$cfg['PORT']
  if (-not $port) { $port = 3000 }
  Banner 'Versioni i instaluar'
  Write-Host $installed

  $tempZip = $null
  if ($Zip) {
    if (-not (Test-Path $Zip)) { throw "Skedari nuk u gjet: $Zip" }
    $zipPath = (Resolve-Path $Zip).Path
  } else {
    Banner 'GitHub'
    $token = Get-GitHubToken
    if (-not $token) { throw 'Mungon tokeni i GitHub (github.token). Shtoje me setup.bat, ose perdor: update.bat <skedari.zip>' }
    $settings = Get-UpdateSettings
    $repo = Resolve-UpdateRepo $token $settings
    if (-not $repo) { throw 'Nuk u gjet repo e perditesimeve: tokeni GitHub nuk lexon asnje repo.' }
    $release = Get-TargetRelease $repo $token $settings.channel
    $latest = $release.tag_name.TrimStart('v', 'V')
    Write-Host "Versioni me i ri ne GitHub ($repo, kanali $($settings.channel)): $latest"
    $asset = Find-AppAsset $release
    # While a version is being stabilised its Release gets a new zip under the same number: the marker tells if this one is installed.
    $assetMark = if ($asset) { "$($asset.id):$($asset.updated_at)" } else { '' }
    $markFile = Join-Path (Join-Path $script:Releases $installed) '.asset'
    $sameBuild = (Test-Path $markFile) -and ((Get-Content $markFile -Raw).Trim() -eq $assetMark)
    $newer = (Compare-Version $latest $installedVersion) -gt 0
    # The very zip that is installed is never installed again (e.g. an old 2.3.5 install while GitHub still names that Release v2.3.5).
    # An install on an old number (2.3.5 counted as 2.0.9) already has that code: another build of the same number is not installed again.
    $oldNumber = ($installedVersion -ne ($installed -replace '-b\d+$', ''))
    if ($sameBuild -or (-not $newer -and ($oldNumber -or (Compare-Version $latest $installedVersion) -lt 0))) {
      Show-Result $true "Ke versionin me te ri ($installed). Nuk ka cfare te perditesohet."
      try { Stop-Transcript | Out-Null } catch { }
      exit 0
    }
    if ($checkOnly) {
      Show-Result $true "Ka version te ri: $latest (ti ke $installed). Hape update.bat pa 'check' per ta instaluar."
      try { Stop-Transcript | Out-Null } catch { }
      exit 0
    }
    if (-not $asset) { throw "Release $($release.tag_name) nuk ka skedarin e aplikacionit (HRSystem-<versioni>.zip)." }
    $tempZip = Join-Path $env:TEMP $asset.name
    Write-Host "Po shkarkohet $($asset.name) ($([Math]::Round($asset.size / 1MB, 1)) MB)..."
    Save-ReleaseAsset $asset.url $token $tempZip
    if ((Get-Item $tempZip).Length -ne $asset.size) { throw 'Shkarkimi nuk u plotesua (madhesia nuk perputhet).' }
    $zipPath = $tempZip
  }

  Add-Type -AssemblyName System.IO.Compression.FileSystem
  $archive = [IO.Compression.ZipFile]::OpenRead($zipPath)
  $reader = New-Object IO.StreamReader($archive.GetEntry('package.json').Open())
  $newVersion = ($reader.ReadToEnd() | ConvertFrom-Json).version
  $reader.Close(); $archive.Dispose()
  Banner "Versioni i ri: $newVersion"
  if ($newVersion -eq $installed -and $Zip) {
    Show-Result $true "Versioni $installed eshte tashme i instaluar."
    try { Stop-Transcript | Out-Null } catch { }
    exit 0
  }
  $newName = $newVersion
  # A rebuild of a number already here goes to a NEW folder (-b2, -b3 ...): an existing folder may be the running one.
  for ($n = 2; (Test-Path (Join-Path $script:Releases $newName)) -or ($newName -eq $installed); $n++) { $newName = "$newVersion-b$n" }

  Banner 'Backup i databazes'
  $backup = Backup-Database
  Ok "U ruajt: $backup"

  Banner 'Skedaret e versionit'
  $releaseDir = Join-Path $script:Releases $newName
  if (Test-Path $releaseDir) { Remove-Item $releaseDir -Recurse -Force }
  New-Item -ItemType Directory -Force -Path $releaseDir | Out-Null
  Expand-Archive -Path $zipPath -DestinationPath $releaseDir -Force

  Banner 'Paketat dhe build (disa minuta)'
  $node = (Get-Command node.exe -ErrorAction Stop).Source
  Push-Location $releaseDir
  # A newer npm prints warnings ("npm warn ...") on stderr; with 'Stop' and 2>&1 PowerShell 5.1 turns that text into an error although npm succeeded
  # (found 2026-10-24 on the office PC after Node.js 24.22). The real result is the exit code, which is checked after each call.
  $prevEap = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
  try {
    if ((Install-HrPackages) -ne 0) { throw 'npm install deshtoi.' }
    npm run build 2>&1 | Out-Null
    if ($LASTEXITCODE -ne 0) {
      Warn 'Build-i deshtoi; po riparohet Rollup per Windows...'
      npm install --no-save --include=optional --no-audit --no-fund '@rollup/rollup-win32-x64-msvc' 2>&1 | Out-Null
      npm run build 2>&1 | Out-Null
      if ($LASTEXITCODE -ne 0) { throw 'npm run build deshtoi.' }
    }
    npm run check 2>&1 | Out-Null
    if ($LASTEXITCODE -ne 0) { throw 'npm run check deshtoi.' }
    npm prune --omit=dev --omit=optional 2>&1 | Out-Null
  } finally { $ErrorActionPreference = $prevEap; Pop-Location }
  if (-not (Test-Path (Join-Path $releaseDir 'dist\index.html'))) { throw 'Build-i nuk krijoi dist\index.html.' }
  # Before the switch: a build whose CSS is broken is never put in front of the staff (versioni $installed keeps running).
  $cssProblem = Test-BuiltCss $releaseDir
  if ($cssProblem) { throw "$cssProblem Versioni $installed vazhdon; asgje nuk u ndryshua." }
  if ($assetMark) { Set-Content -Path (Join-Path $releaseDir '.asset') -Value $assetMark -NoNewline }
  Ok 'Build-i u krye.'

  Banner 'SQL i versionit (migrimet)'
  Push-Location $releaseDir
  # A warning of node on stderr must not become an error under 'Stop': only the exit code tells whether the migrations ran.
  $prevEap = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
  try {
    $lines = & $node 'server/core/migrate-cli.mjs' 2>&1
    $code = $LASTEXITCODE
  } finally { $ErrorActionPreference = $prevEap; Pop-Location }
  $lines | ForEach-Object { Write-Host "  $_" }
  if ($code -ne 0) {
    Show-Result $false "SQL-i i versionit $newVersion deshtoi. Asgje nuk u ndryshua te aplikacioni (versioni $installed vazhdon). Backup: $backup"
    try { Stop-Transcript | Out-Null } catch { }
    exit 1
  }
  Ok 'SQL u ekzekutua me sukses.'

  Banner 'Ndrrimi i versionit'
  Set-Content -Path $script:CurrentFile -Value $newName -NoNewline
  Restart-HrApp
  # Up to 3 minutes, as the setup: the first start of a new version on a slow PC can take longer than one.
  if (Wait-Health $port 180) {
    Get-ChildItem $script:Releases -Directory | Where-Object { $_.Name -ne $newName -and $_.Name -ne $installed } |
      Sort-Object LastWriteTime -Descending | Select-Object -Skip 1 | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
    Show-Result $true "HRSystem u perditesua nga $installed ne $newVersion."
    try { Stop-Transcript | Out-Null } catch { }
    exit 0
  }
  Warn "Versioni $newVersion nuk u pergjigj. Po kthehet versioni $installed..."
  Set-Content -Path $script:CurrentFile -Value $installed -NoNewline
  # The migrations of the new version have already changed the database: the old version gets the database of the backup back.
  Banner 'Rikthimi i databazes'
  $restoreError = Restore-Database $backup
  if ($restoreError) { Warn "Databaza NUK u rikthye ($restoreError). Backup-i eshte ketu: $backup" } else { Ok "Databaza u rikthye nga backup-i: $backup" }
  Restart-HrApp
  $back = Wait-Health $port 180
  $dbText = if ($restoreError) { " Databaza NUK u rikthye ($restoreError): rikthe vete backup-in $backup (Dashboard ose sql-import.bat)." } else { " Databaza u rikthye nga backup-i $backup." }
  Show-Result $false ("Versioni $newVersion nuk u pergjigj" + $(if ($back) { "; u kthye versioni $installed." } else { "; edhe versioni $installed nuk pergjigjet: shiko HRSystem-Server.log." }) + $dbText)
  try { Stop-Transcript | Out-Null } catch { }
  exit 1
}
catch {
  Show-Result $false $_.Exception.Message
  Write-Host "Log: $(Join-Path $script:Root 'Updater.log')" -ForegroundColor Yellow
  try { Stop-Transcript | Out-Null } catch { }
  exit 1
}
finally {
  # the downloaded zip (in <install>\tmp) never stays behind, whatever the result (an exit inside try still runs this block)
  if ($tempZip) { Remove-Item -LiteralPath $tempZip -Force -ErrorAction SilentlyContinue }
}
