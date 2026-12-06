#!/bin/sh
# Behaviour tests for sort-downloads.sh. Run with: make test
# Each test builds a throwaway Download folder and runs the script against it.

SCRIPT="$(cd "$(dirname "$0")/.." && pwd)/sort-downloads.sh"
SHELL_UNDER_TEST="${SHELL_UNDER_TEST:-dash}"
failures=0

setup() {
	ROOT=$(mktemp -d)
}

teardown() {
	rm -rf "$ROOT"
}

run_script() {
	OUTPUT=$("$SHELL_UNDER_TEST" "$SCRIPT" "$ROOT" 2>/dev/null)
	STATUS=$?
}

# run_script_with_failing CMD: run the script with CMD always failing.
run_script_with_failing() {
	fakes=$(mktemp -d)
	printf '#!/bin/sh\nexit 1\n' > "$fakes/$1"
	chmod +x "$fakes/$1"
	OUTPUT=$(PATH="$fakes:$PATH" "$SHELL_UNDER_TEST" "$SCRIPT" "$ROOT" 2>/dev/null)
	STATUS=$?
	rm -rf "$fakes"
}

# Set a file's modified time to N days ago.
age_days() {
	stamp=$(date -v-"$2"d +%Y%m%d%H%M 2>/dev/null || date -d "$2 days ago" +%Y%m%d%H%M)
	touch -t "$stamp" "$1"
}

fail() {
	echo "  FAIL: $1"
	failures=$((failures + 1))
}

assert_file() { [ -f "$1" ] || fail "expected file: ${1#"$ROOT"/}"; }
assert_no_file() { [ ! -e "$1" ] || fail "did not expect: ${1#"$ROOT"/}"; }

test_downloads_move_into_type_folder_whatever_the_extension_case() {
	echo photo > "$ROOT/holiday.JPG"
	echo doc > "$ROOT/invoice.pdf"
	run_script
	assert_file "$ROOT/Pictures/holiday.JPG"
	assert_file "$ROOT/PDF/invoice.pdf"
	assert_no_file "$ROOT/holiday.JPG"
}

test_unknown_types_and_partial_downloads_stay_put() {
	echo x > "$ROOT/notes.xyz"
	echo x > "$ROOT/big.apk.crdownload"
	run_script
	assert_file "$ROOT/notes.xyz"
	assert_file "$ROOT/big.apk.crdownload"
}

test_name_clash_keeps_both_files() {
	mkdir -p "$ROOT/PDF"
	echo old > "$ROOT/PDF/report.pdf"
	echo new > "$ROOT/report.pdf"
	run_script
	[ "$(cat "$ROOT/PDF/report.pdf")" = old ] || fail "existing report.pdf was overwritten"
	assert_file "$ROOT/PDF/report (1).pdf"
}

test_files_in_type_folder_over_30_days_go_to_archive() {
	mkdir -p "$ROOT/APK"
	echo x > "$ROOT/APK/old.apk"
	echo x > "$ROOT/APK/recent.apk"
	age_days "$ROOT/APK/old.apk" 31
	age_days "$ROOT/APK/recent.apk" 29
	run_script
	assert_file "$ROOT/APK/Archive/old.apk"
	assert_file "$ROOT/APK/recent.apk"
}

test_archive_name_clash_keeps_both_files() {
	mkdir -p "$ROOT/PDF/Archive"
	echo archived > "$ROOT/PDF/Archive/report.pdf"
	echo current > "$ROOT/PDF/report.pdf"
	age_days "$ROOT/PDF/report.pdf" 31
	run_script
	[ "$(cat "$ROOT/PDF/Archive/report.pdf")" = archived ] || fail "archived report.pdf was overwritten"
	assert_file "$ROOT/PDF/Archive/report (1).pdf"
}

test_name_clash_without_extension_appends_number_only() {
	mkdir -p "$ROOT/PDF/Archive"
	echo archived > "$ROOT/PDF/Archive/notes"
	echo current > "$ROOT/PDF/notes"
	age_days "$ROOT/PDF/notes" 31
	run_script
	assert_file "$ROOT/PDF/Archive/notes (1)"
}

test_archive_age_counts_from_arrival_in_type_folder() {
	echo x > "$ROOT/ancient.pdf"
	age_days "$ROOT/ancient.pdf" 90
	run_script
	run_script
	assert_file "$ROOT/PDF/ancient.pdf"
}

test_hidden_files_in_type_folder_are_not_archived() {
	mkdir -p "$ROOT/Pictures"
	echo > "$ROOT/Pictures/.nomedia"
	age_days "$ROOT/Pictures/.nomedia" 31
	run_script
	assert_file "$ROOT/Pictures/.nomedia"
}

test_backslash_in_file_name_is_kept() {
	echo x > "$ROOT/tab\\tname.pdf"
	run_script
	assert_file "$ROOT/PDF/tab\\tname.pdf"
}

test_failed_move_makes_script_exit_with_error() {
	echo "not a folder" > "$ROOT/PDF"
	echo x > "$ROOT/report.pdf"
	echo x > "$ROOT/cat.png"
	run_script
	[ "$STATUS" -ne 0 ] || fail "exit status was 0 after a failed move"
	assert_file "$ROOT/Pictures/cat.png"
}

test_failed_date_reset_makes_script_exit_with_error() {
	echo x > "$ROOT/report.pdf"
	run_script_with_failing touch
	[ "$STATUS" -ne 0 ] || fail "exit status was 0 after touch failed"
}

test_failed_archive_search_makes_script_exit_with_error() {
	mkdir -p "$ROOT/PDF"
	run_script_with_failing find
	[ "$STATUS" -ne 0 ] || fail "exit status was 0 after find failed"
}

test_output_lists_old_and_new_paths_for_media_scan() {
	echo x > "$ROOT/cat.png"
	run_script
	echo "$OUTPUT" | grep -qx "$ROOT/cat.png" || fail "old path not reported"
	echo "$OUTPUT" | grep -qx "$ROOT/Pictures/cat.png" || fail "new path not reported"
}

tests=$(grep -o '^test_[a-z0-9_]*' "$0")
for t in $tests; do
	echo "$t"
	setup
	$t
	teardown
done

if [ "$failures" -ne 0 ]; then
	echo "$failures failure(s)"
	exit 1
fi
echo "All tests passed"
