# HRSystem Setup

Ky repo mban **setup-in e Windows** të HRSystem: skriptet e instalimit (`installer/`), skriptet që ndërtojnë dhe publikojnë
versionet (`scripts/`) dhe dokumentet e tyre (`docs/`). Zip-i i gatshëm i setup-it (`HRSystemV<version>-Setup.zip`) është te
**Releases**, jo në git. Asnjë token, fjalëkalim apo kod aplikacioni nuk mbahet këtu.

## Si instalohet në një kompjuter të ri

1. Hap **Releases** të këtij repo dhe shkarko zip-in e fundit (`HRSystemV…-Setup.zip`).
2. Nxirre zip-in në një folder (p.sh. Desktop).
3. Kliko dy herë **Install.bat** (Run as administrator).
4. Dritarja kërkon vetëm folderin, pronarin e parë (përdorues, emër, fjalëkalim) dhe biznesin (emri i kompanisë, emri i shkurtër, logo, ikonë). Programi merret gjithmonë nga repo i vetëm i programit, `rogest-network/HRSystem-APP`, me çelësin e USB-së. Databaza, Node.js dhe MySQL bëhen vetë.

**Klient i ri** = Setup-i nga USB-ja + emri i kompanisë. Nuk krijohet asnjë repo: çdo kompani merr të njëjtin program dhe çdo veçori e re del si një Release te `rogest-network/HRSystem-APP`. Ajo që ndryshon nga një kompani te tjetra (logo, emrat, pikat, modulet, oraret) ruhet në databazën e saj.

Heqja: **Uninstall.bat** (zgjedh a ruhet databaza; ndalon vetë aplikacionin).

## Udhëzuesi i plotë

## Në kompjuterin e kompanisë (Windows)
1. **Instalimi:** `Install.bat` hap dritaren e instalimit (folderi, pronari i parë, biznesi; pa pyetje për token ose databazë). Me USB mjafton një skedar i vogël, `HRS-Setup.zip` (`installer/bootstrap/`): zbërthe dhe kliko dy herë **`Install.bat`**; ai shkarkon vetë setup-in e fundit nga Releases të këtij repo dhe hap të njëjtën dritare.
   Instalimi i bën vetë, pa asnjë hap me dorë (kërkohet internet): Node.js, **Microsoft Visual C++ Runtime** (nëse mungon ose është i vjetër, shkarkohet nga Microsoft dhe verifikohet nënshkrimi), MySQL 8.4, aplikacionin, Dashboard-in dhe, si hap i fundit, **mjetet e databazës (PHP + phpMyAdmin)** për butonin "Hap databazën (phpMyAdmin)" të Dashboard-it. Faqja e fundit e dritares tregon `phpMyAdmin: gati (...)`.
2. **Përditësim:** `update.bat` merr automatikisht Release-n e fundit nga GitHub (backup, build, SQL, kontroll, kthim automatik i versionit dhe i databazës nga backup-i) dhe tregon **SUKSES** ose **GABIM**. `Install.bat` mbi një instalim ekzistues bën të njëjtën gjë (backup, SQL i versionit, kthim nëse versioni i ri nuk niset). `sql-import.bat` ekzekuton një skedar `.sql`; vetëm një eksport i plotë (mysqldump / phpMyAdmin) e zëvendëson databazën, dhe nëse ngarkimi dështon, backup-i rikthehet vetë. Përditësimi nuk e prek dosjen `tools` (PHP, phpMyAdmin).

## phpMyAdmin / PHP: nëse diçka nuk shkon
- **Faqja e fundit thotë "phpMyAdmin: Dashboard-i e instalon vetë pas pak":** instalimi mbaroi pa to (pa internet, ose kompjuter i ngadaltë: pritet deri në 4 minuta). Nuk duhet bërë asgjë: Dashboard-i provon vetë çdo 30 minuta, ose menjëherë kur shtyp "Hap databazën (phpMyAdmin)". Duhet internet (php.net, phpmyadmin.net).
- **"PHP nuk niset: mungon Microsoft Visual C++ Redistributable":** instalimi e vendos vetë; nëse atëherë nuk kishte internet, shkarko `vc_redist.x64.exe` nga Microsoft (https://aka.ms/vs/17/release/vc_redist.x64.exe), instaloje dhe shtyp përsëri "Hap databazën".
- **Ku janë:** `<dosja e instalimit>\tools\php`, `tools\phpmyadmin`, `tools\phpmyadmin-data` (rreth 150 MB). Dosja `tools\phpmyadmin-data` hapet vetëm nga Administratorët dhe SYSTEM (aty rri përkohësisht fjalëkalimi i databazës sa kohë phpMyAdmin është hapur).
- **Çinstalimi** e ndal vetë `php.exe` të kësaj dosjeje dhe e heq `tools` bashkë me instalimin.

## Çfarë ka në këtë repo

| Dosja | Çfarë |
|---|---|
| `installer/` | `Install.bat`, `Uninstall.bat`, `Dashboard.bat`, `installer.ps1`, `wizard.ps1`, `updater.ps1` / `update.bat`, `sql-import`, `uninstall`, `bootstrap/` (zip-i i USB-së), `brand/` (burimi SVG i logos së dritareve), `test-env.*` (hapësira e provës së zhvilluesit; nuk përdoret nga një instalim) |
| `scripts/` | `pack.py` (ndërton `HRSystem-<x>.zip` dhe zip-in e setup-it; `--setup-only <ver> --publish` publikon setup-in këtu), `status_audit.py` (kontrolli i gjendjes së repos së programit), `catchup_sql.py`, `website-qa/`: mjetet e prodhuesit për ndërtimin dhe publikimin. `retired/`: skriptet e vjetra (repo për klient, Template), jo më në përdorim |
| `docs/` | `WINDOWS_SETUP.md` (instalimi në detaje) |

## Rregull

Programi jeton në një repo të vetëm, `rogest-network/HRSystem-APP` (për çdo kompani), dashboard-i te `HRSystem-Dashboard`. Ky repo është publik:
kurrë token, `.env`, `secrets\` apo të dhëna të një kompanie.

---

English: the HRSystem Windows setup (installer scripts, the release/packaging scripts and their docs). The ready setup zip is
under Releases: download it, extract, run `Install.bat` as administrator.
