# HRSystem on a Windows computer (the local setup)

One setup, one updater, one SQL importer. They live in `installer/` and `scripts/pack.py` puts them in the root of
`HRSystemV<x>-Setup.zip` (the scripts + `client.json`). The setup holds no program: the app is downloaded from GitHub at install time.

## Repo-driven: one program repo
Since 2026-12-21 every company installs and updates the same program from ONE repository, **`rogest-network/HRSystem-APP`** (the constant
`$script:ProductRepo` in `hr-common.ps1`). Its Releases carry the migrations and every Release is kept. There is no repository per company and no
base-program (Template) repository any more:
- a **new feature** = one Release in `rogest-network/HRSystem-APP`; every installation takes it through its dashboard or `update.bat`;
- a **new client** = the Setup from the USB stick plus the company name (asked on the business page of the setup window). No repository is made;
- what differs per company (logo, names, stores, modules, hours) lives in that company's own database.

`update.json` in the install folder: `{ "repo": "rogest-network/HRSystem-APP", "channel": "stable", "locked": true, "company": "<company name>" }`
(`stable` = the newest Release that is not a pre-release; `test` = also pre-releases; `company` = the name the dashboard shows for the
installation). The app zip of a version (`HRSystem-<x>.zip`) is a Release asset. A Release re-published under the same number is installed as
`<version>-b2`, `-b3` ... (marker `.asset` in the release folder: `<asset id>:<updated_at>`). Other keys of `update.json` (e.g. ones the dashboard
writes) are kept on every write; the file is written as pure ASCII (a non-ASCII letter of a company name as a `\u` escape).

**The program on the first page of the setup window:** no list and no choice. The window reads the key (the USB stick's `setup-token.txt`, the
**Çelësi** field with **Lidhu**, `github-token.txt` next to `Install.bat`, or a signed-in GitHub CLI), checks that it reads
`rogest-network/HRSystem-APP` and shows **Programi: HRSystem · v<x>** (the newest version Release). When the key cannot read it, or there is no
internet, the page says so in Albanian and **Vazhdo** stays on the page. The repo goes to the installer as `HRSYSTEM_REPO`, the company name of
the business page (the legal name, else the short name) as `HRSYSTEM_COMPANY`; both are saved to `update.json` (locked).

At install time `installer.ps1` downloads the newest Release of `rogest-network/HRSystem-APP` with the key (`HRSYSTEM_GITHUB_TOKEN` from the setup
window or the USB bootstrap, `github-token.txt` next to `Install.bat`, or a signed-in `gh`). An old `client.json` that names a repo is still
honoured.

**Installations made before the one program repo** (`update.json` naming an old per-company repo `HRSystem-<name>` or the Template repo, any owner,
any case): on every run `Resolve-UpdateRepo` (`update.bat`, the installer) first asks `rogest-network/HRSystem-APP` with the PC's key. Only when it
answers and has a `vX.Y.Z` Release is `update.json` rewritten: `repo` = `rogest-network/HRSystem-APP`, `locked` = true, `company` = the old name
without `HRSystem-` (unless one is already set), `movedFrom` = the old repo; the other keys stay. Otherwise nothing changes (the old name keeps
working through GitHub's redirect while it exists).

**Version numbers renumbered on 2026-12-21:** the Releases 2.1.1, 2.3.0 ... 2.3.5 became 2.0.3, 2.0.4 ... 2.0.9 and the old 2.1.0 became 2.0.2.
An installation still named by its old number (`current.txt`, `-bN` suffix too) counts as the new number when the updater compares it with GitHub
(`Get-ProductVersion` in `hr-common.ps1`): 2.1.1 = 2.0.3, 2.3.0 = 2.0.4, 2.3.1 = 2.0.5, 2.3.2 = 2.0.6, 2.3.3 = 2.0.7, 2.3.4 = 2.0.8, 2.3.5 = 2.0.9;
2.1.0 = 2.0.2 only when its `releases\<name>\.asset` starts with the asset id of the old 2.1.0 zip (a new 2.1.0 stays 2.1.0). The folder names
never change. The updater never installs the very zip that is already installed (same `.asset` marker), whatever its number.

**The dashboard is installed from its own public repo:** `installer.ps1` downloads
`https://github.com/rogest-network/HRSystem-Dashboard/archive/refs/heads/main.zip`, unpacks it and copies it to `<install>\manager`, so a fresh
install always has the newest dashboard. Only when that is unreachable (no internet) it uses the copy bundled in the setup zip (`files/manager`).

## The setup window
`Install.bat` opens `files/wizard.ps1`, a WinForms "Next, Next" window (no console). It asks only what a person must decide: the **folder**, the
**first owner** (user, name, password) and the **business** (name, short name, company name, login title, description, logo, icon). It does not ask
for the database name or the Cloudflare token: the database is named and made automatically. The program is always `rogest-network/HRSystem-APP`
(see "Repo-driven: one program repo"); a key put into the zip (`github-token.txt`) is still read by the installer itself.

The **licence** key is asked about at RN Admin with "Kontrollo" (`Test-Licence`): the window goes on only with a licence that is valid today, or with
"Vendose më vonë" (then the dashboard asks for it). The installation id is made in the window; after the install (and after a database import) the key, the
signed answer and the id are handed to the app (`/api/setup/licence`, SETUP_TOKEN), which checks the signature. Skipped over an existing installation.
The key never goes to `installer.ps1` or a log.

Pages: Welcome, Location (drive list with free space, folder, data folder = `<folder>Data`; blocks Windows / Program Files / Users, needs 3 GB,
warns about USB / external disks and refuses a second location when the `HRSystem` task already points elsewhere), User, Business, Licence, Summary,
Progress (from the `=== step ===` lines of the installer), Done (dashboard, app, keys, log; "Provo përsëri" on failure). It runs `installer.ps1`
hidden with `HRSYSTEM_AUTO=1` and `HRSYSTEM_ROOT / DATA / DBNAME / REPO / COMPANY / CHANNEL / GITHUB_TOKEN [/ MYSQL_ROOT_PASSWORD]`: no question is asked
in a console or a dialog. An existing MySQL with an unknown root password ends with `MYSQL_ROOT_PASSWORD_NEEDED`: the window asks for it and runs
again. `hr-common.ps1` and `uninstall.ps1` take the installation folder from where they sit (next to `current.txt`).

After the install the window creates the owner and the business through the app's own `/api/setup` (SETUP_TOKEN from `HRSystem-Keys.txt`;
logo / icon compressed like the browser does: logo up to 1200x600, icon 512x512 PNG; `Origin` = `APP_ORIGIN` or the address called). The other
names are saved through the developer settings, unlocked with the same SETUP_TOKEN. An existing installation skips the owner and business pages.

`wizard.ps1 -Preview <folder>` draws every page into PNG files; `-FakeInstaller <script> -SelfTest <folder>` runs the whole flow against a
stand-in installer (nothing is installed). The side-panel logo is `$logoB64` (source: `installer/brand/`).

## The first owner (`/setup`)
Without the window, `http://localhost:3000/setup#token=<SETUP_TOKEN>` opens the same step in the browser: the part after `#` never goes to the
server, the page reads it, removes it from the address bar and hides the token field. After the owner exists `/setup` closes itself.

## USB bootstrap
`HRS-Setup.zip` (built with `python scripts/pack.py --bootstrap`) is one small file that never changes. Its `Install.bat` runs `bootstrap.ps1`,
which downloads the newest setup zip from the Releases of this repo, unpacks it to `%LOCALAPPDATA%\HRSystem-Setup\<tag>` (only the newest is kept;
unchanged = no new download) and opens its `Install.bat`. Offline or a wrong token: it offers the last unpacked copy. A read-only token can be
built into the zip (`setup-token.txt`) or asked once per Windows user (kept with DPAPI). The setup window looks for `setup-token.txt`
(`<drive>:\HRS-Setup\` or the drive root) first on the drive it was started from, then on removable drives; never on other fixed disks.

## What the zip shows
Only three files: **Install.bat**, **Uninstall.bat** and **Dashboard.bat** (everything else is in the `files` folder). At the end the install
opens the **Dashboard** and puts a *HRSystem Dashboard* shortcut on the desktop. The Dashboard (fixed port 3500, or the next free one; the address is
written to `<install>\dashboard-url.txt`; it runs as the administrator who installed and starts at sign-in) shows where everything is installed,
the address, domain and tunnel, and has Stop / Start / Restart of the application, backups, update, SQL, import and uninstall. Uninstall is also a
file of its own (`Uninstall.bat`, in the install folder too) so it works even when the Dashboard does not.

| File | What it does |
|---|---|
| `Install.bat` | Installs Node.js, the Microsoft Visual C++ runtime and MySQL 8.4 when they are missing (winget), makes the database, installs the app, starts it with Windows, installs the dashboard and, as its last step, waits until the dashboard has PHP + phpMyAdmin ready (section "Database tools"). Running it again is safe and is how a tunnel or a token is added later (see "Install.bat over an existing installation"). |
| `update.bat` | Fetches the newest GitHub Release and installs it. `update.bat check` only says if there is a newer one; `update.bat <zip>` installs a local `HRSystem-<x>.zip`. |
| `sql-import.bat` | Runs one `.sql` file on the database (a window chooses it, or `sql-import.bat file.sql`), after a backup. A whole-database export (header `-- MySQL dump`, `-- MariaDB dump` or `-- phpMyAdmin SQL Dump` in its first lines) replaces the database after a PO: the tables are dropped, the export is loaded, missing migrations run; if loading fails the backup is loaded back by itself. Any other file (e.g. a one-time SQL with `CREATE TABLE IF NOT EXISTS`) only runs, nothing is dropped. |
| `uninstall.bat` | Stops and removes the app (asks before deleting data). |

All of them open as Administrator and end with **SUKSES** or **GABIM** (details in `Updater.log`, `Sql-Import.log`, `HRSystem-Install.log`).

## What `update.bat` does, in order
1. Reads the installed version (`<install>\current.txt`); asks GitHub for the newest Release of its channel (tags `test-*` are never offered) and
   stops with "you have the newest" when it is not newer.
2. Downloads the Release's `HRSystem-<x>.zip`.
3. Database backup to `<data>\Backups` (the last 14 kept).
4. Unzips to `<install>\releases\<version>`, installs the packages (`npm ci` with the lockfile), builds, checks the built CSS.
5. **The SQL of the version**: `node server/core/migrate-cli.mjs` against the installation's database; every migration it applies is shown. A
   failing migration stops everything before the switch: the installed version keeps running, the message says GABIM.
6. Names the new release in `current.txt`, restarts the app and checks `/api/health` (up to 3 minutes). If it does not answer, the old release
   is put back and the database is restored from the backup of step 3 (every table dropped, the backup loaded with the installation's `mysql`
   client); if that restore fails the message says plainly that the database was NOT restored and where the backup is.
7. Keeps the previous release and removes older ones. The downloaded zip is always deleted.

## `Install.bat` over an existing installation
A finished installation (marker `install-complete.marker` and `current.txt`) is updated like `update.bat`: database backup first (its path is
printed as `BACKUP=`), the release goes to a new folder (`<version>-b2` ... when that folder exists, so the running one is never touched),
build, the migrations of the new version, then the switch in `current.txt` and the health check. If the new version does not become healthy,
the old `current.txt` comes back, the database is restored from the backup when migrations already ran, and the old version is started again
(`ROLLBACK=` / `ROLLBACK_DB=` lines); the setup window then says what happened and where the backup is. The secrets (`DB_PASSWORD`,
`APP_SECRET`, `SETUP_TOKEN`) and `DB_PORT` come from `HRSystem-Keys.txt`, else from the existing `.env`: they are never replaced by new random
ones. `SETUP_TOKEN` is not printed: it is in `HRSystem-Keys.txt`. The GitHub key and the MySQL root password the window passes are removed
from the installer's environment as soon as they are read, before any npm or node process starts.

## On the computer
`<install>\` (default `C:\HRSystem\`: releases, `current.txt`, `.env`, `HRSystem-Keys.txt`, the launcher `start-hrsystem.ps1`, the scripts, logs,
`manager\` = the dashboard, `tools\` = PHP + phpMyAdmin) and `<install>Data\` (the MySQL data folder and the backups). The Task Scheduler task
`HRSystem` starts the launcher at Windows start (as SYSTEM); the launcher starts the release named in `current.txt` and starts it again if it stops.
MySQL is the service `HRSystemMySQL` (a free port from 3307). The app listens on `PORT` of `.env`: a new installation takes 3000, or
the next free port up to 3099 when another program holds 3000; the port is kept for ever (updates, the dashboard and the start-up task read it
from `.env`) and is shown on the last page of the setup window, in `HRSystem-Keys.txt` and in the tunnel hint. The health check waits up to 3 minutes. `github.token` is encrypted with Windows DPAPI (this machine) and readable by
administrators only. Only `.env`, `HRSystem-Keys.txt`, `github.token` and `tools\phpmyadmin-data` are closed to other Windows users.

## Database tools: Visual C++ runtime, PHP, phpMyAdmin
The dashboard's button "Hap databazën (phpMyAdmin)" needs PHP for Windows and phpMyAdmin in `<install>\tools\{php, phpmyadmin, phpmyadmin-data}`.
**The dashboard is the only downloader** (both downloads SHA-256 checked; 30 s after it starts and every 30 minutes while they are missing). The
installer does three things:
1. **Step "Visual C++ Runtime"** (after Node.js, before MySQL; `Install-VcRuntime` in `hr-common.ps1`). php.exe does not start without the
   Microsoft Visual C++ Redistributable 2015-2022 x64 and refuses one older than it was linked with. Detection (`Get-VcRuntimeVersion`):
   `vcruntime140.dll` + `vcruntime140_1.dll` in System32, version from the file. Missing or below `$script:HrVcMinVersion`: Microsoft's installer
   is downloaded, `Test-MicrosoftSigned` (Authenticode `Valid`, subject and issuer = Microsoft Corporation) must pass BEFORE it runs, then
   `/install /quiet /norestart`. A failure is a yellow line and the install goes on.
2. **`tools\phpmyadmin-data` is made and closed before the dashboard first starts** (`Protect-Folder` in `installer.ps1`: only SYSTEM and
   Administrators). While phpMyAdmin is open its PHP session file holds the database password (like `.env`); `secret.hex` and the one-time sign-in
   token live there too.
3. **Last step "Mjetet e databazes (PHP, phpMyAdmin)"** (`Wait-DbTools` in `hr-common.ps1`): it waits up to 240 s for the dashboard to finish,
   checks `php.exe -v` and prints `DBTOOLS=READY|...` or `DBTOOLS=LATER|<why>`; the install ends with READY either way and the dashboard goes on by
   itself. The last page of the window shows `phpMyAdmin: gati (...)` or `phpMyAdmin: Dashboard-i e instalon vetë pas pak (kërkon internet)`.

`update.bat` only writes `releases\`, `current.txt` and logs: `tools\` survives every program update. `uninstall.ps1` ends the php.exe that runs
from this installation's `tools\` folder (never another PHP on the PC) so the folder can be removed.

## Uninstall
`Uninstall.bat` opens a window like the setup (`uninstall-wizard.ps1`; `Uninstall.bat /console` runs the console version). Pages: welcome,
**Çka mban**: Keep: Database [Po] [Jo] (default Po), Keep: Cloudflared [Po] [Jo] and Keep: Node.js + MySQL [Po] [Jo]
(both default Jo), summary (red "Çinstalo"), progress, done.
- **Po:** BEFORE anything is deleted, two files go to the Desktop: `HRSystem-databaza-<date>.sql` (export) and `HRSystem-celesat.txt` (copy of
  `HRSystem-Keys.txt`). If the export cannot be made nothing is deleted.
- **Jo:** nothing is saved.
- Then everything is removed: application and files, dashboard, tasks, launcher, node / cloudflared / php processes of the folder, database service
  and files (backups included), Cloudflare tunnel service, shortcuts, setup logs. cloudflared, Node.js and MySQL Server are uninstalled (silent MSI)
  unless kept; MySQL Server stays anyway when another MySQL service uses it. Only programs installed OUTSIDE the installation folder can be kept
  ("Po" is offered only when such a program exists): Node.js, MySQL and cloudflared that the setup put into `<install>\nodejs`, `\mysql`,
  `\cloudflared` go with the folder, and their Machine PATH entries are removed. The application folder goes about 30 s after the window ends. The uninstall stops the running application and the dashboard by itself.
- `uninstall.ps1` is the engine (`HRSYSTEM_AUTO=1`, `HRSYSTEM_KEEP_DB=1|0`, `HRSYSTEM_KEEP_CLOUDFLARED=1|0`, `HRSYSTEM_KEEP_PROGRAMS=1|0` (no variable = programs kept), `HRSYSTEM_ROOT`, `HRSYSTEM_DATA`); `HRSYSTEM_SANDBOX=1` is for tests only
  (other task / service names, no shortcuts / tunnel, no admin needed). `uninstall-wizard.ps1 -Preview <folder>` draws every page into PNG files.

After that a new install is clean, and the export can be imported (Dashboard: *Importo databazen*, or `sql-import.bat`).

## The GitHub token
One read-only key that can read `rogest-network/HRSystem-APP` (a fine-grained token with Contents: read, kept on the USB stick as
`setup-token.txt`, or a classic token with `repo`). It is never typed into a file of this repo; on the computer it is stored encrypted
(`github.token`, DPAPI) and used by `update.bat` and the dashboard.

## Testing
The scripts parse without errors; `HRSYSTEM_ROOT` / `HRSYSTEM_DATA` point the updater and the uninstall engine at a sandbox (no Administrator
needed, the real installation is never touched). A full `Install.bat` on a clean Windows computer must be checked by hand.
