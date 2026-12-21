"""Publish a program version to the TEMPLATE repo as a CLEAN build (owner, 2026-10-24). Setup only: never copied into any repo.

THE TEMPLATE REPO HAS ONE RELEASE ONLY (owner, 2026-10-24), carrying the REAL version of the code (owner, 2026-10-24: "rename the template to its own
version"): the same number as the Regina version of the run (v1.0.5 ...). Every run replaces it (the old Release and every other Release and tag of
the repo are deleted, then v<version> is created with the new zip HRSystem-<version>.zip); the app inside says the same number, so the number, the tag
and the zip agree. The code is the code of the Regina version of the same run.

    python "Setup/scripts/template_release.py" --dry-run     # builds and tests nothing, pushes nothing: shows what would change
    python "Setup/scripts/template_release.py"               # commits to HRSystem-Template main and creates its Release v<version>
    python "Setup/scripts/template_release.py" --files-only  # only replaces the files of HRSystem-Template main (no new Release)

Run it AFTER the Regina release of the same version (it takes the tree of origin/main of the Regina repo, so `git fetch` happens first).
What makes the template CLEAN (the template only starts new, empty databases, no existing company can break):
  - no migration files (Source/migrations/ keeps only a README: the server needs the folder, an empty one means "nothing to run");
  - DatabaseSchema.sql is the final schema, without the list of applied migrations (a new database has no history);
  - tests that need the migration history are removed (tests/migrations-check.mjs, the old schemas), package.json has no test:migrations;
  - what belongs to Regina only (her test-environment scripts, notes, CI) is removed (same list as template.py);
  - blocks marked not-in-template / legacy-names (carry-over for old installations) are dropped, legacy-names.mjs too.
Before publishing, test the tree it builds (see HANDBOOK.md "Template release"): build, unit, contract, server checks need node_modules and MySQL,
so run them on a copy of the tree with the real node_modules linked in (cmd /c mklink /J), then publish.
The zip is HRSystem-<version>.zip, built with pack.py's own writer, and a copy is kept in Setup/Versions/V<version>/Template/.
"""
import io, json, os, shutil, subprocess, sys, tarfile, tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
SETUP = os.path.abspath(os.path.join(HERE, '..'))                 # Setup/ (the HRSystem-Setup repo)
STUDIO = os.path.join(SETUP, 'Claude Studio')                      # the Regina clone
TEMPLATE = 'rogest-network/HRSystem-Template'
CO_AUTHOR = 'Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>'
REGINA_ONLY = ['manual', 'docs/QA', '.github', 'scripts/pc-test', 'scripts/vps', 'docs/rebuild', 'docs/TEST_ENV_PC.md', 'docs/DEPLOYMENT_VPS.md',
               'docs/AUDIT-2026-10-18.md', 'docs/_organize_map.json', 'CHANGELOG.md', 'manager/instances.json']


def run(*cmd, cwd=None, check=True):
    r = subprocess.run(cmd, cwd=cwd, capture_output=True, text=True, encoding='utf-8')
    if check and r.returncode != 0:
        sys.exit(f"{' '.join(cmd[:3])} failed: {(r.stderr or r.stdout).strip()}")
    return r.stdout.strip()


def build_tree(out):
    """The clean template tree of origin/main of the Regina repo, in `out`."""
    run('git', 'fetch', '-q', 'origin', cwd=STUDIO)
    tar = subprocess.run(['git', 'archive', '--format=tar', 'origin/main'], cwd=STUDIO, capture_output=True, check=True).stdout
    tarfile.open(fileobj=io.BytesIO(tar)).extractall(out)
    for rel in REGINA_ONLY:
        p = os.path.join(out, rel)
        shutil.rmtree(p) if os.path.isdir(p) else (os.path.exists(p) and os.remove(p))
    src = os.path.join(out, 'Source')
    mig = os.path.join(src, 'migrations')
    for name in os.listdir(mig):
        os.remove(os.path.join(mig, name))
    with open(os.path.join(mig, 'README.md'), 'w', encoding='utf-8', newline='\n') as f:
        f.write('# migrations\n\nThis template starts every new client on the final `DatabaseSchema.sql`, so it carries no migration history.\n'
                'A client repo made from it adds its own `NNNN_name.sql` files here when it changes its database (see docs/DATABASE.md).\n'
                'The server only compares the `.sql` files of this folder with the table `schema_migrations`; an empty folder means nothing to run.\n')
    for rel in ['tests/migrations-check.mjs', 'tests/fixtures/schema-v2.15.3.sql', 'tests/fixtures/schema-v3.0.0.sql']:
        p = os.path.join(src, rel)
        if os.path.exists(p):
            os.remove(p)
    pj = os.path.join(src, 'package.json')
    data = json.load(open(pj, encoding='utf-8'))
    data['scripts'].pop('test:migrations', None)
    # The Template runs every test the program runs, except the migration check (it has no migration history).
    steps = [s for s in data['scripts']['test'].split(' && ') if s.strip() != 'npm run test:migrations']
    data['scripts']['test'] = ' && '.join(steps)
    regina_version = data['version']   # the Template keeps the real version of the code (package.json and the lock stay as they are)
    with open(pj, 'w', encoding='utf-8', newline='\n') as f:
        json.dump(data, f, indent=2, ensure_ascii=False)
        f.write('\n')
    clean_template_only(src)
    return regina_version


MARKERS = ('not-in-template', 'legacy-names')        # blocks between "<marker>:start" and "<marker>:end" lines are dropped
CODE_EXT = ('.mjs', '.js', '.jsx', '.html', '.css')
SCHEMA_LIST_START = '-- Every migration in migrations/ is already part of this schema.'


def drop_marked_blocks(text):
    """Every line from one carrying "<marker>:start" to the one carrying "<marker>:end" (both included) is removed."""
    out, skipping = [], False
    for line in text.splitlines(keepends=True):
        if not skipping and any(m + ':start' in line for m in MARKERS):
            skipping = True
            continue
        if skipping:
            if any(m + ':end' in line for m in MARKERS):
                skipping = False
            continue
        out.append(line)
    if skipping:
        sys.exit('a not-in-template block has no end marker')
    return ''.join(out)


def clean_template_only(src):
    """What only an existing installation needs never goes into the template (owner, 2026-12-09):
    - the carry-over of old technical names (server/core/legacy-names.mjs and the marked blocks that use it);
    - every other block marked not-in-template (code that only an old database or an old browser needs);
    - the list of applied migrations in DatabaseSchema.sql (a new database has no migration history; the server
      only runs .sql files it finds in migrations/, and the template has none).
    Then no file may still name the first client or the removed carry-over."""
    legacy = os.path.join(src, 'server', 'core', 'legacy-names.mjs')
    if os.path.exists(legacy):
        os.remove(legacy)
    for folder, dirs, names in os.walk(src):
        dirs[:] = [d for d in dirs if d not in ('node_modules', 'dist', '.git')]
        for name in names:
            if not name.endswith(CODE_EXT):
                continue
            path = os.path.join(folder, name)
            text = open(path, encoding='utf-8', newline='').read()
            if any(m + ':start' in text for m in MARKERS):
                open(path, 'w', encoding='utf-8', newline='').write(drop_marked_blocks(text))
    # Docs: a line that describes the carry-over (it names legacy-names.mjs) is dropped too.
    for folder, dirs, names in os.walk(os.path.dirname(src)):
        dirs[:] = [d for d in dirs if d not in ('node_modules', 'dist', '.git')]
        for name in names:
            if name.endswith('.md'):
                path = os.path.join(folder, name)
                text = open(path, encoding='utf-8', newline='').read()
                if 'legacy-names' in text:
                    kept = [line for line in text.splitlines(keepends=True) if 'legacy-names' not in line]
                    open(path, 'w', encoding='utf-8', newline='').write(''.join(kept))
    schema = os.path.join(src, 'DatabaseSchema.sql')
    text = open(schema, encoding='utf-8', newline='').read()
    start = text.find(SCHEMA_LIST_START)
    if start != -1:
        end = text.index(';', text.index('INSERT INTO `schema_migrations`', start)) + 1
        if text[end:end + 1] == '\n':
            end += 1
        text = text[:start] + text[end:]
    text = text.replace(', and the list of\n-- schema changes already contained here (schema_migrations).', '.')
    open(schema, 'w', encoding='utf-8', newline='').write(text)
    for folder, dirs, names in os.walk(src):
        dirs[:] = [d for d in dirs if d not in ('node_modules', 'dist', '.git')]
        for name in names:
            if name.endswith(CODE_EXT) and 'legacy-names' in open(os.path.join(folder, name), encoding='utf-8', errors='ignore').read():
                sys.exit('the template still uses legacy-names in ' + os.path.relpath(os.path.join(folder, name), src))
    root = os.path.dirname(src)
    left = []
    for folder, _, names in os.walk(root):
        if os.sep + 'node_modules' in folder or os.sep + '.git' in folder:
            continue
        for name in names:
            path = os.path.join(folder, name)
            try:
                if 'regina' in open(path, encoding='utf-8', errors='ignore').read().lower() or 'regina' in name.lower():
                    left.append(os.path.relpath(path, root))
            except OSError:
                pass
    if left:
        sys.exit('the template tree still names Regina in: ' + ', '.join(sorted(left)))


def main():
    dry = '--dry-run' in sys.argv[1:]
    # --files-only (owner, 2026-12-09): only the files of the repo are replaced (a change that needs no new version);
    # the Release and its zip stay as they are.
    files_only = '--files-only' in sys.argv[1:]
    work = tempfile.mkdtemp(prefix='hrsystem-template-clean-')
    try:
        content = os.path.join(work, 'content')
        os.makedirs(content)
        version = build_tree(content)
        sys.path.insert(0, HERE)
        import pack
        pack.SRC = os.path.join(content, 'Source')
        zip_path = os.path.join(SETUP, 'Versions', f'V{version}', 'Template', f'HRSystem-{version}.zip')
        if not dry and not files_only:
            os.makedirs(os.path.dirname(zip_path), exist_ok=True)
            for old in os.listdir(os.path.dirname(zip_path)):
                if old.endswith('.zip'):
                    os.remove(os.path.join(os.path.dirname(zip_path), old))
            pack.write(zip_path, '', pack.source_files())
            print('zip ->', zip_path)
        repo = os.path.join(work, 'repo')
        run('gh', 'repo', 'clone', TEMPLATE, repo)
        run('git', 'checkout', '-B', 'main', 'origin/main', cwd=repo)
        for name in os.listdir(repo):
            if name != '.git':
                p = os.path.join(repo, name)
                shutil.rmtree(p) if os.path.isdir(p) else os.remove(p)
        for name in os.listdir(content):
            src, dst = os.path.join(content, name), os.path.join(repo, name)
            shutil.copytree(src, dst) if os.path.isdir(src) else shutil.copy2(src, dst)
        run('git', 'add', '-A', cwd=repo)
        changes = run('git', 'status', '--porcelain', cwd=repo)
        print(f'Regina V{version} as Template {version}: {len(changes.splitlines())} changed files in the template repo')
        if dry:
            print(changes[:2000] or 'Template is already up to date.')
            return
        if changes:
            sha = run('git', 'rev-parse', '--short', 'origin/main', cwd=STUDIO)
            msg = f'HRSystem template {version} (clean build: final DatabaseSchema.sql, no migration history)\n\nFrom source main {sha} (V{version}).\n\n{CO_AUTHOR}'
            run('git', 'commit', '-q', '-m', msg, cwd=repo)
            run('git', 'push', '-q', 'origin', 'HEAD:main', cwd=repo)
            print('pushed to', TEMPLATE)
        if files_only:
            print('files only: the Release stays as it is')
            return
        # ONE Release only (owner, 2026-10-24). The new Release is made FIRST and the others are deleted only after it exists, so a failed step
        # never leaves the Template without a Release (installs without a token take its newest Release).
        tag = f'v{version}'
        notes = os.path.join(work, 'notes.txt')
        open(notes, 'w', encoding='utf-8').write("- Build i pastër për klientë të rinj: databaza e plotë e rregulluar (DatabaseSchema.sql), pa histori migrimesh.\n"
                                                  f"- Kodi i programit është ai i versionit V{version}.\n"
                                                  "- Ky është i vetmi release i Template-it: çdo version i ri e zëvendëson.\n")
        releases = run('gh', 'release', 'list', '-R', TEMPLATE, '--limit', '200', '--json', 'tagName', '--jq', '.[].tagName', check=False).split()
        if tag in releases:
            # The same number again (a B build): the zip is replaced in place, the tag is moved to the new main commit.
            run('gh', 'release', 'upload', tag, zip_path, '-R', TEMPLATE, '--clobber')
            run('gh', 'release', 'edit', tag, '-R', TEMPLATE, '--title', f'V{version}', '--notes-file', notes)
            head = run('git', 'rev-parse', 'HEAD', cwd=repo).strip()
            run('gh', 'api', '-X', 'PATCH', f'repos/{TEMPLATE}/git/refs/tags/{tag}', '-f', f'sha={head}', '-F', 'force=true')
        else:
            run('gh', 'release', 'create', tag, zip_path, '-R', TEMPLATE, '--target', 'main', '--title', f'V{version}', '--notes-file', notes)
        for name in releases:
            if name != tag:
                run('gh', 'release', 'delete', name, '-R', TEMPLATE, '--cleanup-tag', '--yes')
        for name in run('gh', 'api', f'repos/{TEMPLATE}/tags', '--paginate', '--jq', '.[].name', check=False).split():
            if name != tag:
                run('gh', 'api', '-X', 'DELETE', f'repos/{TEMPLATE}/git/refs/tags/{name}', check=False)
        print(f'Release {tag} ready in {TEMPLATE} (the only one): code of V{version}.')
    finally:
        def force(fn, path, exc):
            os.chmod(path, 0o700)
            fn(path)
        shutil.rmtree(work, onerror=force)


if __name__ == '__main__':
    main()
