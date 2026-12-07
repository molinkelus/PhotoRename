# Change history

Numbering follows [SemVer](https://semver.org/): `MAJOR.MINOR.PATCH`.

For this tool that means:

- **MAJOR** — the default name format changes, or a parameter disappears. After such a change, running the tool again on an already renamed folder will propose new names, so it has to be a deliberate decision.
- **MINOR** — a new parameter, a new format marker, a new feature in the window. Existing commands give the same result as before.
- **PATCH** — a bug fix or a refresh of `tzdata.bin`, with no interface changes.

The version number lives in the `VERSION` file and that is the only place it has to be raised. The script and the window read it from there.

To check the version: `.\Rename-Photos.ps1 -Version`, or the window title bar.

---

## 1.4.0 — 2026-12-07

### Added

- **English interface, picked automatically.** Every text the tool shows — console, window and the messages coming out of the C# layer — now exists in English and in Polish. With nothing chosen the language follows the Windows display language; `-Language en` or `-Language pl` overrides it, in `Rename-Photos.ps1` and in `PhotoRename-GUI.ps1` alike. The window passes its own language on to the engine, so notes and skip reasons in the table never come back in the other language.

  All the texts live in one new file, `Strings.ps1`, as one table per language. Adding a language means adding one branch to that table and nothing else; a key missing from a translation falls back to English rather than failing. The C# layer keeps English defaults and takes the translations through `[PhotoTime.Msg]::Set`, so there is still one place where the texts are kept, not two programming languages' worth.

- **A language list in the window, and it is remembered.** The list at the top right switches the interface without restarting the window: the controls are relabelled in place, so the settings, the ticks and the preview result stay where they are. The "Source" and "Notes" columns arrive as finished text from the engine, so right after the switch the folder is read again and the whole table ends up in one language.

  The choice goes into `PhotoRename.config.json` next to the scripts — in the tool's own folder, not in the user profile, so copying the folder takes the settings along. The console reads it too, otherwise one program would speak with two voices depending on which way it was started. A `-Language` on the command line beats the saved choice, and the saved choice beats the Windows language. A read-only folder is not an error: the language works until the window is closed and the status bar says it could not be saved. A damaged or unknown setting is ignored rather than trusted.

- **Documentation in English.** `README.md`, `CHANGELOG.md`, `NOTICE.md`, the note in `LICENSE` and the comments in both `.cmd` launchers.

### Changed

- The objects returned by `-PassThru` carry the skipped-file properties under their English names: `File` and `Reason` instead of `Plik` and `Powod` (`Folder` is unchanged). This matters only to anyone driving the engine from their own script.
- The columns of the table in the window have fixed internal names and translated headers, so switching the language cannot break a reference to a cell.

## 1.3.0 — 2026-09-11

### Added

- **Picking the files to rename.** The first column of the table is a tick box, and the **Select all** button handles the whole set in one click (turning into **Clear all**). After a folder is loaded nothing is ticked: renaming touches the disk, so it has to be told what it applies to. The **Rename** button shows the number ticked in brackets and stays disabled until something is chosen. To tick a larger number of files: select the rows with the mouse (Shift, Ctrl) and press space.

  Ticking **does not change the computed names**. The engine gained an `-Only` parameter, which narrows the rename only after the names for the whole set have been settled. Narrowing the input (`-Path`) instead would settle collisions within a smaller set: a file that got `_1` in the preview because someone else took the clean name would, if ticked on its own, get the name without `_1`. Checked on the test set — ticking `IMG_12-kolizja-b.jpg` alone gives the name with `_1`, exactly the one from the preview.

  Files sharing a base name are ticked together: clicking `IMG_1.jpg` takes `IMG_1.dng` as well, because both names have to stay the same. The group is worked out by the engine and returned with the result (the new `Group` field), so the window guesses nothing here. The same pairing happens inside `-Only`, no matter who calls it.

- **Dropping files loads only those files.** Until now, dropping a single photo opened its whole folder. Now exactly what was pointed at lands on the list — selecting three photos is no reason to open a table of a thousand rows. The "Folder" field then shows a summary, and typing a path by hand goes back to the ordinary mode.

  It works the same way when a selection is dropped onto `PhotoRename-GUI.cmd`. Paths go there positionally, without `-Path`: with a named parameter PowerShell would bind only the first one and reject the rest as surplus.

## 1.2.0 — 2026-09-11

### Added

- **The device name in video file names.** Until now the `%m` marker was empty in mp4 files and disappeared together with its separator, because mp4 has no EXIF. The model lives there in the container atoms, and the tool now reads it from four places: `moov/udta/©mod` (the QuickTime standard), `moov/udta/smta/mdln` (Samsung), and the `keys`/`ilst` lists in `moov/udta/meta` and `moov/meta` — which is where `com.android.model` (Android, Pixel included) and `com.apple.quicktime.model` (iOS) come from. Every key ending in `.model` is taken, and the maker from `.make`/`.manufacturer`, so it works for brands I had none of to test with.

  Checked on two real videos: Pixel 10 Pro → `Pixel_10_Pro`, Galaxy A54 5G → `SM-A546B`. Both parts are **identical to the ones in the photo names from those phones**, which was the whole point.

  The `auth` field in Samsung files holds a prettier `Galaxy A54 5G`, but it is an author field and in other files may hold anything — so it is not used.

> **A note when updating.** Videos renamed by an older version will now get new names with the model part added, so running again on such a folder will show them as to rename. Photos are unaffected. Old names can be restored with `-Undo` from a log file written before the update.

### Fixed

- In the `-Inspect` printout the "camera" line no longer starts with a space when the file gives a model without a maker.

## 1.1.3 — 2026-09-08

### Made faster

Three changes in the PowerShell layer, chosen on the strength of profiling. Measured by alternating A/B on 915 photos: **median 2222 ms → 1562 ms**, that is 29.7%.

- **One directory listing instead of a `Test-Path` per candidate name.** 185 ms → 11 ms on 915 files. Collisions are settled before any renaming happens, so the set has no way of going stale.
- **`New-Object` replaced with `::new()`** everywhere. 109 ms → 7 ms over 915 allocations, that is 15×.
- **`Join-Path` and `Split-Path` replaced with the static `[System.IO.Path]`** on the per-file paths. Every cmdlet is a full pipeline invocation; the static method is about 6× cheaper.

Together, since 1.1.1: **6771 ms → 1562 ms**, that is 4.3×.

### Considered and rejected

- **Caching zone lookups by rounded coordinates.** I measured it: 903 photos with GPS fit into 207 cells of 0.001° (a 4.4× reduction) or 64 cells of 0.01° (14×). But a zone boundary edge can run through the inside of a cell, so the cache would add up to ~111 m (or ~1.1 km) of uncertainty near boundaries — doubling the error that already comes from snapping the boundaries to a grid. For a saving of about 150 ms (4% of the time) that is a bad bargain in a tool whose selling point is being right. A cache on literal coordinates gives a reduction of only 1.3× (695 unique out of 903), so there is no point.

## 1.1.2 — 2026-09-08

### Fixed

- **The progress bar was eating 62% of the running time.** `Write-Progress` was called on every iteration, and a single call redraws the bar in the console at a cost of about 4.5 ms. On 915 photos that came to **4.2 s out of 6.8 s** — more than reading the EXIF itself, which takes about 0.55 s. The bar now refreshes at most 40 times per run.

  Measured on 915 photos: **6771 ms → 2446 ms**, that is 2.8×. Identical result (915 to rename, 0 skipped). The window gets 42 progress records instead of 916 and the bar still moves smoothly.

## 1.1.1 — 2026-09-08

Two fixes found while verifying the daylight saving handling. Both were in the PowerShell layer — the time conversion engine in `PhotoTime.cs` was correct.

### Fixed

- **The `%z` marker printed the wrong hour for zones that are not whole hours.** PowerShell **rounds** when casting to `[int]`, it does not truncate, so `[int](20700 / 3600)` gave `6` instead of `5` and Kathmandu `+05:45` went into the name as `+0645`. It affected every zone off the hour: India `+05:30`, Nepal `+05:45`, Iran `+03:30`, Newfoundland `-03:30`, Lord Howe `+10:30`, Chatham `+12:45`. The fix: `[Math]::Floor`.

  It did not affect the default format (which has no `%z`), the "UTC" column in the report (computed in C# with integer division), or the time conversion itself.

- **When the clocks go back, the order of collision suffixes could reverse.** The hour 02:00–02:59 then occurs twice and both occurrences have identical local times. Collisions were settled by local time and then by file name — that is, at random. The later photo could get the clean name and the earlier one the `_1` suffix. The fix: sorting by the UTC instant to the millisecond.

  It affected only formats without `%u`; in the default one the UTC part forces the right order anyway.

### Added to the test set

- a pair of photos from an hour that occurs twice (`IMG_21`, `IMG_22`) — the case that caught the second bug
- a photo from the off-the-hour zone `Asia/Kolkata +05:30` (`IMG_23`) for checking `%z`

### Verified

19 checks of daylight saving handling against rules known in advance, all of them matching: the moment of the switch to the second in both directions (EU), the southern hemisphere (Sydney), 30-minute summer time (Lord Howe), a zone that abolished DST (Iran, before and after 2022), zones without DST and zones off the hour.

## 1.1.0 — 2026-09-08

### Added

- **The table fills itself as soon as a folder is pointed at.** Before, "Preview" still had to be clicked, and the window showed empty or stale contents meanwhile. It works for all three ways of pointing at a folder: the button, dropping onto the window, and the start-up parameter (dropping a folder onto `PhotoRename-GUI.cmd`).
- **Stopping a running preview.** The "Preview" button turns into "Stop" while scanning. Since the scan now starts by itself, there has to be a way to stop it — otherwise dropping a folder with 50 thousand photos would tie your hands for several minutes.

### Design notes

- Only **the preview** can be stopped, because it merely reads files. Renaming and undoing cannot be interrupted on purpose: the undo log is written once the loop finishes, so breaking it halfway would leave renamed files with no way back. During those operations the button is greyed out and reads "Preview" again.
- The automatic run shows no error dialogs — a path that does not exist goes into the status bar. A modal window during an action the user did not explicitly ask for would be intrusive.

## 1.0.0 — 2026-09-07

The first released version. The tool works in practice: tested on 380 photos from a Greece–Albania trip and on 21 generated files covering the edge cases.

### How it establishes the time

- The moment in UTC from `DateTimeOriginal` minus the camera clock offset (`OffsetTimeOriginal`, or, when missing, from the difference against GPS time, rounded to 15 minutes).
- The IANA time zone worked out from the GPS coordinates by checking which zone boundary polygon the point falls in.
- UTC converted into the local time of that zone, taking into account the daylight saving in force on that day.
- GPS time is never taken as the moment of the photo — it is the time of the last satellite fix, older by 26 s on average in the data examined, and by up to 404 s.

### Supported files

JPG, HEIC/HEIF, DNG, TIF and — with `-IncludeVideo` — MP4/MOV/3GP (time from the `mvhd` atom, coordinates from `©xyz`).

### Name format

- `%u-yyyyMMdd_HHmmss-%m` by default, e.g. `20260819_040725644Z-20260819_070725-Pixel_10_Pro.jpg`
- Markers: `%u` (UTC with milliseconds), `%m` (camera model), `%z` (offset), `%Z` (zone name)
- The `-Prefix` and `-Suffix` parameters are inserted literally, outside the date format
- `-ReferenceZone` expresses every time in one zone; `-Sequence` adds a sequence number by UTC

### Safety

- Nothing happens without `-Commit` — a preview only
- It never overwrites: collisions get a `_1`, `_2` suffix
- It recognises swaps and chains of names, untangling them through a temporary name
- Every rename carried out writes a log to `logs\` that can undo it
- It changes names only — it does not touch file contents or EXIF

### The window

`PhotoRename-GUI.cmd` — a table of every file with a state column (`to rename` / `unchanged` / `skipped`), a view filter, double-click opens the photo in the default viewer, a progress bar, scanning in the background. The window holds no naming logic — it runs the engine with `-PassThru`.

### Time zone data

- Boundaries: timezone-boundary-builder, the `with-oceans-1970` variant, 304 zones, 992 polygons, a 0.001° grid (~111 m)
- Daylight saving rules: IANA **tzdata 2026c**, 116,928 transitions
- 2.8 MB in all after compression; refreshed with `build\Update-TzData.ps1`

### Requirements

Windows with .NET Framework 4 (present in the system since Windows 8). No installations.
