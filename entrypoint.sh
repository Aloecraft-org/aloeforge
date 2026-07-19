#!/bin/sh
set -eu

FORGE_FILE="${FORGE_FILE:-/forge/forge.sqlite}"
FORGE_VOLUME="${FORGE_VOLUME:-gitea}"
MOUNTPOINT=/data

# --- PIN resolution: FORGE_PIN (value) or FORGE_PIN_FILE (path) ------------
PIN_ARGS=""
if [ -n "${FORGE_PIN:-}" ]; then
    PIN_ARGS="--pin-env FORGE_PIN"
elif [ -n "${FORGE_PIN_FILE:-}" ]; then
    PIN_ARGS="--pin-file $FORGE_PIN_FILE"
fi

# --- mount the volume (root + allow_other; gitea's s6 runs as git/1000) ----
if ! /opt/aloelite/bin/python3 -c "import aloelite.fuse" 2>/dev/null; then
    echo "forge: aloelite install broken in image" >&2
    exit 1
fi
if [ ! -e /dev/fuse ]; then
    echo "forge: /dev/fuse missing — run with --device /dev/fuse --cap-add SYS_ADMIN" >&2
    exit 1
fi
chown git:git /forge 2>/dev/null || true
[ -e /forge/gitea.db ] && chown git:git /forge/gitea.db 2>/dev/null || true
chown -R git:git /forge/*.sqlite* 2>/dev/null || true
mkdir -p "$MOUNTPOINT"
chown git:git "$MOUNTPOINT"
su git -s /bin/sh -c "/opt/aloelite/bin/python3 -m aloelite.fuse '$FORGE_FILE' '$FORGE_VOLUME' '$MOUNTPOINT' \
    --create --allow-other $PIN_ARGS" &
FUSE_PID=$!

# --- readiness: a live FUSE mount has a different st_dev than its parent ---
i=0
until grep -q "^aloefuse $MOUNTPOINT fuse" /proc/mounts; do
    i=$((i + 1))
    if [ "$i" -gt 50 ]; then
        echo "forge: mount not ready after 5s" >&2
        kill "$FUSE_PID" 2>/dev/null || true
        exit 1
    fi
    if ! kill -0 "$FUSE_PID" 2>/dev/null; then
        echo "forge: aloelite-fuse exited before ready (bad PIN?)" >&2
        exit 1
    fi
    sleep 0.1
done

# --- ordered shutdown: gitea first, then unmount, then checkpoint ----------
GITEA_PID=""
shutdown() {
    trap - TERM INT
    [ -n "$GITEA_PID" ] && kill -TERM "$GITEA_PID" 2>/dev/null && wait "$GITEA_PID" 2>/dev/null || true
    fusermount3 -u "$MOUNTPOINT" 2>/dev/null || fusermount3 -uz "$MOUNTPOINT" 2>/dev/null || true
    wait "$FUSE_PID" 2>/dev/null || true
    /opt/aloelite/bin/python3 -c "
import sqlite3
c = sqlite3.connect('$FORGE_FILE', timeout=5.0)
c.execute('PRAGMA busy_timeout=5000'); c.execute('PRAGMA wal_checkpoint(TRUNCATE)'); c.close()
" 2>/dev/null || true
    exit 0
}
trap shutdown TERM INT

# --- hand off to the stock gitea entrypoint (s6) ---------------------------
/usr/bin/entrypoint &
GITEA_PID=$!
wait "$GITEA_PID"
