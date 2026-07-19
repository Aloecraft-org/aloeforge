# aloeforge
<div align="center">

<img src="https://raw.githubusercontent.com/Aloecraft-org/aloelite/refs/heads/main/doc/aloelite.png" style="height:96px; width:96px;"/>
</div>

A portable, self-contained Git forge: [Gitea](https://about.gitea.com/)
with all persistent state on an [aloelite](https://github.com/Aloecraft-org/aloelite)
volume. Your entire forge — repositories, issues, users, LFS,
attachments, SSH host keys — is **two files** in one directory. Run it
anywhere with one `docker run`; back it up live by copying two files;
move it by moving the directory.

## Quick start

```bash
mkdir forge-data
docker run -d --name forge \
  -p 3000:3000 -p 2222:22 \
  --device /dev/fuse --cap-add SYS_ADMIN \
  --security-opt apparmor=unconfined \
  -v ./forge-data:/forge \
  aloeforge
```

Open http://localhost:3000, complete the install form (the database
defaults are pre-filled correctly — leave the DB path as
`/forge/gitea.db`), and you have a working forge with HTTP and SSH
cloning.

`forge-data/` now contains:

- `forge.sqlite` — an aloelite volume holding the git repositories and
  all of Gitea's application data (mounted inside the container at
  `/data`)
- `gitea.db` — Gitea's own SQLite database (issues, users, settings)

That directory **is** the forge. Copy it, and you've copied the forge.

## Container flags explained

| Flag | Why |
|---|---|
| `--device /dev/fuse` | the volume is served over FUSE inside the container |
| `--cap-add SYS_ADMIN` | required for the mount syscall |
| `--security-opt apparmor=unconfined` | Docker's default AppArmor profile denies mount (Ubuntu hosts); `--privileged` also works |
| `-p 2222:22` | Gitea's built-in SSH server; 2222 is the advertised port |

## Deployment configuration

Server identity is supplied by environment variables (applied on every
boot via Gitea's env-to-ini mechanism):

```bash
  -e GITEA__server__DOMAIN=git.example.org \
  -e GITEA__server__SSH_DOMAIN=git.example.org \
  -e GITEA__server__ROOT_URL=https://git.example.org/ \
```

Any `GITEA__section__KEY` variable works; see the Gitea config
cheat-sheet. Note env-provided values overwrite hand-edits to app.ini on
restart.

## Encryption

Set a PIN on the **first** run to create the volume encrypted:

```bash
  -e FORGE_PIN=your-secret            # or
  -e FORGE_PIN_FILE=/run/secrets/forge_pin
```

The same PIN is then required on every boot; a wrong or missing PIN
fails fast and Gitea does not start. Encryption is decided at volume
creation and cannot be added to an existing volume.

What this protects: repository and application data content at rest
inside `forge.sqlite`. What it does not protect: the volume's tree
metadata (names, paths, sizes) and everything in `gitea.db` (issues,
users, settings). For full at-rest coverage place `forge-data/` on an
encrypted disk.

### Interactive PIN entry

To keep the PIN out of shell history and `ps` output, prompt for it and
pass it through the environment (`-e FORGE_PIN` with no value inherits
the variable rather than embedding it in the command line)

`start-forge.py` is included for convenience
``` sh
$ chmod +x start-forge.py
$ ./start-forge.py

Forge PIN:
```

A wrong PIN on a later boot fails fast — the mount is refused, Gitea
never starts, and the container exits nonzero. Note the PIN is still
visible via `docker inspect` to anyone with Docker-socket access (which
is root-equivalent regardless); `FORGE_PIN_FILE` with a Docker secret is
the stricter arrangement for multi-admin hosts.

## Backup

Both files can be snapshotted **live**, without stopping the forge:

```bash
# coherent snapshot of the aloelite volume
docker exec forge /opt/aloelite/bin/python3 -c "
import sqlite3; c = sqlite3.connect('/forge/forge.sqlite', timeout=5)
c.execute('PRAGMA busy_timeout=5000'); c.execute('PRAGMA wal_checkpoint(TRUNCATE)'); c.close()"
cp forge-data/forge.sqlite /backups/forge-$(date +%F).sqlite

# coherent snapshot of the gitea database
docker exec forge sqlite3 /forge/gitea.db "VACUUM INTO '/forge/gitea-backup.db'"
mv forge-data/gitea-backup.db /backups/gitea-$(date +%F).db
```

Run the two back to back to minimize skew between them. Restore is
copying both files into a fresh `forge-data/` and starting the
container.

## How it works

The container runs `aloelite-fuse` (as the `git` user) mounting the
volume at `/data` — exactly where the stock Gitea image keeps its state
— then hands off to Gitea's normal entrypoint. Gitea's mmap-dependent
stores are configured away (issue indexer, sessions → database; queues →
in-memory), which is what allows every persistent byte to live in the
two files. Shutdown is ordered: Gitea stops, the volume unmounts, the
WAL checkpoints.

## Status

Working; early. Validated: install, HTTP and SSH clone/push, state
surviving container restarts. Known rough edges: in-memory queues drop
in-flight webhooks/notifications on restart; backup/restore scripts not
yet bundled as in-image commands.
