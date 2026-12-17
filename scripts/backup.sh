#!/usr/bin/env bash
# Archive the site folder and retain the three most recent successful backups.
set -u
fail() { echo "Error: $*" >&2; exit 1; }
if (( $# > 1 )); then
    echo "Usage: $0 [site-directory]" >&2
    exit 2
fi
root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)" || fail "Cannot locate project."
source_dir="${1:-$root/site}"
[[ -d "$source_dir" && -f "$source_dir/index.html" ]] || { echo "Error: invalid website directory." >&2; exit 2; }
source_dir="$(cd -- "$source_dir" && pwd)" || fail "Cannot resolve website directory."
backup_dir="$HOME/backups"
umask 077
mkdir -p "$backup_dir" || fail "Cannot create backup directory."
# Do not archive the output into itself.
case "$backup_dir/" in "$source_dir/"*) fail "Backup destination is inside the site directory.";; esac
archive="$backup_dir/site-$(date -u +%Y%m%d-%H%M%S-%N).tar.gz"
temporary=$(mktemp "$backup_dir/.backup-XXXXXX") || fail "Cannot create temporary archive."
trap 'rm -f -- "$temporary"' EXIT
tar -czf "$temporary" -C "$(dirname -- "$source_dir")" -- "$(basename -- "$source_dir")" || fail "Archive failed."
mv -- "$temporary" "$archive" || fail "Cannot write final backup."
# Filenames have UTC timestamps, so reverse alphabetical order is newest first.
mapfile -t backups < <(find "$backup_dir" -maxdepth 1 -type f -name 'site-????????-??????-?????????.tar.gz' -printf '%f\n' | sort -r)
for ((i=3; i<${#backups[@]}; i++)); do
    rm -- "$backup_dir/${backups[i]}" || fail "Could not remove old backup."
done
echo "Backup created: $archive"
