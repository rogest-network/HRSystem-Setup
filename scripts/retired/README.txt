Retired 2026-12-21: one program repo.

Every company now installs and updates the same program from ONE repository, rogest-network/HRSystem-APP
(Releases WITH migrations, every Release kept). There is no Template repository and no repository per
company any more:

- a new feature = one Release in rogest-network/HRSystem-APP; every installation takes it through its dashboard;
- a new client = the Setup from the USB stick plus the company name (the setup window asks it);
- what differs per company (logo, names, stores, modules, hours) lives in its own database.

The scripts in this folder belonged to the old way and are kept only as history. Do not run them:

  template_release.py   built the clean Template repo and its single Release
  template.py           the older Template builder
  new_client.py         created a repository and a Setup zip for one client

The scripts still in use are in the folder above: pack.py (HRSystem-<x>.zip and the Setup zip),
status_audit.py (checks the one program repo), catchup_sql.py, website-qa/.
