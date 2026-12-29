
#!/usr/bin/env bash

################################################################################
# sync-master.sh
#
# Synchronize a remote Linux host to a local master directory.
#
# - Automatic SSH host fingerprint acceptance on first connection.
# - Rsync synchronization with exclusions.
# - Preserve deleted and modified files in hourly history directories.
# - Deduplicate historical files.
# - Compress historical files using gzip.
#
# Usage: sync-master.sh user@hostname
################################################################################

set -Eeuo pipefail

################################################################################
# Configuration
################################################################################

BASE_DIR="/Storage"
MASTER_DIR="$BASE_DIR/Master"
HISTORY_DIR="$BASE_DIR/History"

RSYNC_OPTIONS=(
    -a
    -v
    --safe-links
    --delete
    --delete-after
    -b
)

EXCLUDES=(
    "/var/lib/mlocate"
    "/var/mail"
    "/var/log"
    "/var/lib/ispell"
    "/var/lib/dpkg"
    "/var/lib/apt"
    "/var/cache"
    "/bin"
    "/boot"
    "/dev"
    "/initrd*"
    "/lib*"
    "/mount"
    "/sbin"
    "/srv"
    "/usr"
    "/vmlinuz*"
    "/proc"
    "/sys"
    "/tmp"
    "/run"
    "/mnt"
    "/media"
    "/lost+found"
    "/Storage"
)

################################################################################
# Functions
################################################################################

log() {
    printf '[%s] %s\n' "$(date '+%F %T')" "$*"
}

die() {
    log "ERROR: $*"
    exit 1
}

################################################################################
# Validation
################################################################################

[[ $# -eq 1 ]] || die "Usage: $0 user@hostname"

HOST="$1"

[[ "$HOST" =~ ^[a-zA-Z0-9._@-]+$ ]] || die "Invalid SSH target"

NAME="${HOST##*@}"
NAME="${NAME%%.*}"

[[ -n "$NAME" ]] || die "Unable to determine hostname"

for CMD in ssh rsync find gzip bunzip2 fdupes; do
    command -v "$CMD" >/dev/null 2>&1 || die "Missing command: $CMD"
done

################################################################################
# Paths
################################################################################

SRC="$HOST:/"
DST="$MASTER_DIR/$NAME/"
HST="$HISTORY_DIR/$NAME/$(date '+%Y/%m/%d/%H')/"

log "Source:      $SRC"
log "Destination: $DST"
log "History:     $HST"

################################################################################
# SSH
################################################################################

log "Checking SSH connectivity..."

ssh -o BatchMode=yes -o ConnectTimeout=10 -o StrictHostKeyChecking=accept-new "$HOST" true || die "SSH connection failed"

log "SSH connectivity OK."

################################################################################
# Synchronization
################################################################################

mkdir -p "$DST" "$HST"

log "Starting rsync..."

RSYNC_ARGS=("${RSYNC_OPTIONS[@]}")

for EXCLUDE in "${EXCLUDES[@]}"; do
    RSYNC_ARGS+=(--exclude="$EXCLUDE")
done

RSYNC_ARGS+=(--backup-dir="$HST")

rsync "${RSYNC_ARGS[@]}" "$SRC" "$DST" || die "Rsync failed"

################################################################################
# History maintenance
################################################################################

log "Decompressing existing bzip2 files..."

find "$HST" -type f -iname '*.bz2' -exec bunzip2 -fv {} + || die "Bzip2 decompression failed"

log "Deduplicating history..."

fdupes -drNI "$HST" || die "History deduplication failed"

log "Compressing historical files..."

find "$HST" -type f ! -name '*.gz' ! -name '*.bz2' -exec gzip -fv {} + || die "Gzip compression failed"

log "Updating history timestamps..."

find "$HST" -type f -exec touch {} + || die "Timestamp update failed"

################################################################################
# Finished
################################################################################

log "Synchronization completed successfully."
