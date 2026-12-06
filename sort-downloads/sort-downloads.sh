#!/bin/sh
# Sort the Download folder by file type, and move files that have sat in a
# type folder for more than ARCHIVE_AFTER_DAYS into its Archive subfolder.
#
# Usage: sh sort-downloads.sh [download_dir]
# Prints the old and new path of every moved file, one per line, for Tasker
# to count or log. Exits 1 if anything failed; the other files still move.

ROOT="${1:-/storage/emulated/0/Download}"
ARCHIVE_AFTER_DAYS=30

# folder: extensions (lowercase, space separated). Add a line to add a type.
RULES='
Pictures: jpg jpeg png gif webp heic
PDF: pdf
APK: apk
Music: mp3 m4a flac ogg opus wav aac
Video: mp4 mkv webm mov 3gp avi
Documents: doc docx xls xlsx txt odt ods csv
'

# Print a path in dir for name that does not exist yet: "a.pdf", "a (1).pdf", ...
free_path() {
	dir=$1 name=$2
	case $name in
	*.*) base=${name%.*} ext=.${name##*.} ;;
	*) base=$name ext= ;;
	esac
	path="$dir/$name" n=1
	while [ -e "$path" ]; do
		path="$dir/$base ($n)$ext"
		n=$((n + 1))
	done
	printf '%s\n' "$path"
}

# move FILE DIR: move file into dir without overwriting, report both paths and
# set DEST (empty if the file vanished first, e.g. a second run took it).
# mv -n never overwrites: if another file took the name since free_path
# looked, the source is still there and we pick a new name.
move() {
	DEST=
	mkdir -p "$2" || return 1
	tries=0
	while [ -e "$1" ]; do
		[ "$tries" -lt 5 ] || { printf 'could not move %s\n' "$1" >&2; return 1; }
		DEST=$(free_path "$2" "${1##*/}")
		mv -n "$1" "$DEST"
		tries=$((tries + 1))
	done
	[ -z "$DEST" ] || printf '%s\n%s\n' "$1" "$DEST"
}

folder_for() {
	ext=$(printf '%s' "$1" | tr '[:upper:]' '[:lower:]')
	printf '%s\n' "$RULES" | while IFS=: read -r folder exts; do
		for e in $exts; do
			[ "$e" = "$ext" ] && printf '%s\n' "$folder" && return
		done
	done
}

# Moves rely on mv -n (no overwrite). Check it works here, and that ROOT is
# writable, before touching any real file.
probe="$ROOT/.sort-downloads-probe-$$"
if ! { : > "$probe" && mv -n "$probe" "$probe.2" && [ -e "$probe.2" ]; }; then
	rm -f "$probe" "$probe.2"
	printf 'cannot move files in %s (no permission, or mv has no -n)\n' "$ROOT" >&2
	exit 1
fi
rm -f "$probe.2"

failed=0

# Archive first, so nothing sorted on this run can be archived on this run.
# Loops read here-documents rather than pipes so they run in this shell and
# can set failed.
while IFS=: read -r folder _; do
	[ -n "$folder" ] && [ -d "$ROOT/$folder" ] || continue
	old=$(find "$ROOT/$folder" -maxdepth 1 -type f ! -name '.*' -mmin +$((ARCHIVE_AFTER_DAYS * 24 * 60))) || {
		failed=1
		continue
	}
	while IFS= read -r f; do
		[ -n "$f" ] || continue
		move "$f" "$ROOT/$folder/Archive" || failed=1
	done <<EOF
$old
EOF
done <<EOF
$RULES
EOF

for f in "$ROOT"/*; do
	[ -f "$f" ] || continue
	name=${f##*/}
	case $name in *.*) ;; *) continue ;; esac
	folder=$(folder_for "${name##*.}")
	[ -n "$folder" ] || continue
	# Reset the modified time so the 30 days count from arrival in the folder.
	if move "$f" "$ROOT/$folder"; then
		[ -z "$DEST" ] || touch "$DEST" || {
			printf 'could not reset date of %s; it may be archived early\n' "$DEST" >&2
			failed=1
		}
	else
		failed=1
	fi
done

exit "$failed"
