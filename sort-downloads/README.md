# Sort Downloads (Tasker)

`sort-downloads.sh` moves files from `Download/` into type folders: `Pictures`,
`PDF`, `APK`, `Music`, `Video` and `Documents` (see `RULES` in the script for
the extensions). Files that have been in a type folder for more than 30 days
move to that folder's `Archive/`. The 30 days count from when the file arrived
in the type folder, so sorting resets a file's modified time.

Unknown types, partial downloads (`.crdownload`, etc.) and hidden files
(`.nomedia`, `.trashed-*`) are left alone. Name clashes get a suffix
(`report (1).pdf`); nothing is overwritten.

To add a type, add a line to `RULES` at the top of the script, with no spaces
before the folder name or the colon:

```
Ebooks: epub mobi
```

If any file can't be moved or have its date reset, the script still moves the
rest, then exits with status 1, so Tasker's Run Shell action reports an error.
It stops before moving anything if it can't write to `Download/` or the
phone's `mv` doesn't support `-n`.

## Limitations

- **Downloads in progress:** files are recognised only by extension. Browsers
  and Download Manager use temporary names while downloading (`.crdownload`,
  hidden `.pending-*`), which are skipped, but an app that writes straight to
  the final name could have its file moved mid-download. Don't run the
  shortcut while such a download is going.
- **Newlines in file names:** a file whose name contains a newline is sorted
  but never archived, and its path is split across lines in `%moved`.
- **First run check:** after the first run, open a sorted file's details in My
  Files. Its date should be today. If it isn't, Android refused the date
  reset (Run Shell will also have failed), and files will be archived early.

## Phone setup

1. **Permission:** Settings → Apps → Tasker → Permissions → Files → *Allow
   management of all files*.
2. **Copy the script** to `/storage/emulated/0/Tasker/scripts/sort-downloads.sh`.
   No `chmod` needed; it's run via `sh`.
3. **Create a task** in Tasker called *Sort Downloads*:
   1. *Code → Run Shell*
      - Command: `sh /storage/emulated/0/Tasker/scripts/sort-downloads.sh`
      - Timeout: `120`
      - Store Output In: `%moved`
      - Store Errors In: `%errors`
      - Leave *Continue Task After Error* off, so the task stops and
        "Downloads sorted" only shows when everything moved.
   2. *Media → Scan Card* (search "scan" if the name differs)
      - Directory: `/storage/emulated/0/Download`, Subdirectories: on
   3. *Alert → Flash*: `Downloads sorted`
4. **Shortcut:** long-press the home screen → Widgets → Tasker → *Task Shortcut*
   → pick *Sort Downloads*.

`%moved` holds the old and new path of every moved file, one per line, if you
want to show a count or log it.

## Development

```
make test   # behaviour tests, run under dash (close to Android's mksh)
make lint   # shellcheck
```
