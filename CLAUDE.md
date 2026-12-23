# Stories (Asciiverse packaging)

Text adventures for the Asciiverse Text adventures category, one folder
per story, each story file unchanged and packaged with its interpreter.
Catalog ids are the folder names (kind `adventure`); the manifests are in
hub/catalog/<id>.toml and .md. Zork I to III live in their own repo,
theasciiverse/zork.

- No code of ours in the stories. Provenance and checksums are in each
  folder's README.md, the exact licence wording and its source in LICENSE;
  never replace a story file without updating both. Fate's GPL needs its
  source, so Fate-source.zip ships with it.
- Each av archive: `<story>` (the start script, asciiverse/play, which picks
  the interpreter by the story file's extension), `lib/<interpreter>`, the
  story folder's files. Saves go to ~/.local/share/<story>.
- Windows (x64 and ARM64, `<story>-<target>.zip`, 2026-12-22): the av
  start program is `<story>.exe` (asciiverse/play.c, what play does), the
  interpreters are built in MSYS2 with clang (UCRT64, CLANGARM64) against PDCurses 3.9 (asciiverse/win-pdcurses.sh), statically, with
  asciiverse/win-compat.h and one patch each (*-windows.patch; FrobTADS
  also asciiverse/frobtads-osnetwin.h, a one-thread TADS 3 OS layer).
  Saves go to %APPDATA%\<story>. Windows checkouts must keep LF (the
  workflow sets core.autocrlf false) or the patches do not apply.
- Archives are ustar (`tar --format=ustar`): macOS's tar wrote story files
  with zero-filled blocks as pax "GNU sparse 1.0" entries, which av
  extracted as GNUSparseFile.0/<file>, so six stories had "no story file"
  on Mac (fixed in v1-av.8).
- Interpreters: asciiverse/build-*.sh, each self-contained and pinned.
  build-frobtads.sh carries theasciiverse/frobtads' fixes as inline
  diffs; the third (v1-av.9) is frob's fallback stricmp(), which read
  uninitialised heap, so on Windows x64 "us-ascii" often failed to match
  itself, TADS 3 loaded no character map and every TADS 3 game crashed at
  start (0xC0000005; fine under a debugger, whose debug heap hid it).
  Frotz carries asciiverse/frotz-blorb-name.patch (a heap overread that
  crashed the static build under long install paths). ScottFree 1.14
  (Scott Adams .dat stories, 2026-11-03) is Sam Trenholme's 2007 copy in
  asciiverse/scottfree, unchanged, plus asciiverse/scottfree-fixes.patch
  (headers, a printf format, a restore that wrote past a short).
- ScottFree restores only from its command line, so asciiverse/play lists
  the saved games of a .dat story and asks which to restore (Enter: new).
  Its previews end with QUIT GAME (QUIT alone only explains that).
- No sex content in the catalog (asciiverse/CLAUDE.md); check new stories.
- Release: tag `v1-av.<n>` and push it.
- Previews: build the interpreters, `sh asciiverse/stage.sh <story>`, then
  `python3 asciiverse/record-preview.py <story>` (moves listed in it); I Am
  Prey pages with [More], so it has its own, asciiverse/record-preview-tads.py.
- Two real-time Z-machine games live here too, catalog kind `game`
  (2026-11-16): ZRacer (`zracer-c40`, David Fisher's 2007 C-40 racer; not
  lRem's ZRacer, which David pulled) and The Mad Bomber (`mad-bomber`).
  They read single keys against the clock (Frotz's timed input, tested at
  80x24 and 100x30), so their previews come from
  asciiverse/record-preview-realtime.py. ZRacer: lowercase p pauses (P
  does not), Esc opens the pause menu, q then y quits.
- Counterfeit Monkey's mild sexual references are fine (David, 2026-10-17).
- Tested in tmux at 80x24 (2026-10-17): all five Glulx stories and I Am
  Prey save to ~/.local/share/<story>, restore, reflow at 60x18 and quit
  cleanly. I Am Prey opens with a screen reader question, a difficulty
  number (1 to 6) and about seven [More] pages before the first prompt.
