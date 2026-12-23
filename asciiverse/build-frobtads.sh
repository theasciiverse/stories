#!/bin/sh
# Builds frob, the FrobTADS interpreter for TADS 2 and TADS 3 stories:
# FrobTADS 2.0 from upstream's own repository at a pinned commit, plus the
# three fixes listed in theasciiverse/frobtads PATCHES.md (carried here as
# diffs, so this script needs nothing but itself). Curses interface; no
# TADS networking (so no libcurl) and no compilers.
#
# Linux: run inside alpine:3.22 for a fully static binary with ncurses
# linked in. macOS: run on the runner with CC_ARCH set to x86_64 or arm64;
# it links only the system's own ncurses and fails if otool shows any other
# library.
#   docker run --rm -v "$PWD":/src -w /src alpine:3.22 sh build-frobtads.sh
#
# Leaves build/frob, the licences (build/COPYING.frobtads, build/LICENSE.TADS2,
# build/LICENSE.TADS3) and build/NOTICE.frobtads (who made this build and where its
# source is; the TADS licence asks ports to carry contact details).
set -eu
FROBTADS_TAG=v2.0
FROBTADS_COMMIT=934b0e4900d9a3a1ab291aa711919f209276c421

if [ -f /etc/alpine-release ]; then
  apk add --no-cache build-base cmake ncurses-dev ncurses-static git >/dev/null
fi
rm -rf build/frobtads-src build/obj build/frob && mkdir -p build
src=$PWD/build/frobtads-src
git clone -q --branch "$FROBTADS_TAG" https://github.com/realnc/frobtads.git "$src"
[ "$(git -C "$src" rev-parse HEAD)" = "$FROBTADS_COMMIT" ] \
  || { echo "frobtads $FROBTADS_TAG is not $FROBTADS_COMMIT" >&2; exit 1; }
# 1. Build without libcurl when networking is off
git -C "$src" apply <<'EOF'
diff --git a/tads3/unix/osnetunix.h b/tads3/unix/osnetunix.h
index 2abfca1..3fafb0c 100644
--- a/tads3/unix/osnetunix.h
+++ b/tads3/unix/osnetunix.h
@@ -43,9 +43,6 @@ Modified
 /* infinite timeout value */
 #define OS_FOREVER  ((ulong)-1)

-/* libcurl headers */
-#include <curl/curl.h>
-
 /* OS X spinlocks */
 #ifdef __APPLE__
 #include <libkern/OSAtomic.h>
EOF
# 2. Keep TADS 3 files in the current directory with --no-chdir
git -C "$src" apply <<'EOF'
diff --git a/src/frobtadsapp.cc b/src/frobtadsapp.cc
index 34b59e0..f5030fa 100644
--- a/src/frobtadsapp.cc
+++ b/src/frobtadsapp.cc
@@ -127,6 +127,14 @@ FrobTadsApplication::fRunTads3( char* filename, int argc, const char* const* arg
     params.saved_state = savedState;
     params.netconfig = netconfig;

+    // The T3VM resolves file names (saved games included) against the
+    // game's directory unless told otherwise, so --no-chdir alone would
+    // still save next to the game. Use the current directory instead, for
+    // file names and the file safety sandbox alike.
+    if (not this->options.changeDir) {
+        params.file_dir = ".";
+    }
+
     // Invoke the VM to run the program.
     int vmRet = vm_run_image(&params);

EOF
# 3. Case-insensitive compares that read past their buffers
git -C "$src" apply <<'EOF'
diff --git a/src/missing.cc b/src/missing.cc
index 2cae952..5f52452 100644
--- a/src/missing.cc
+++ b/src/missing.cc
@@ -21,6 +21,31 @@ memicmp( const void* s1, const void* s2, size_t len )
 #endif
 
 
+// Asciiverse: stricmp() and strnicmp() compare in place. The fallbacks
+// copied lowercased characters into buffers of strlen() (or n) bytes, with
+// no room for the terminating '\0' and filled only up to the shorter
+// string, then compared the buffers with strcmp(), which read uninitialised
+// heap: "us-ascii" could differ from "us-ascii". They are used where the C
+// library has neither stricmp() nor strcasecmp(), as on Windows x64 with
+// clang and UCRT, where TADS 3 then found no character map at all and
+// crashed printing its warning about that.
+#if (not HAVE_STRICMP and not HAVE_STRCASECMP) \
+    or (not HAVE_STRNICMP and not HAVE_STRNCASECMP)
+static int
+compare_nocase( const char* s1, const char* s2, size_t n )
+{
+    for (size_t i = 0; i < n; ++i) {
+        const int c1 = tolower(static_cast<unsigned char>(s1[i]));
+        const int c2 = tolower(static_cast<unsigned char>(s2[i]));
+        if (c1 != c2 or c1 == '\0') {
+            return c1 - c2;
+        }
+    }
+    return 0;
+}
+#endif
+
+
 #if not HAVE_STRICMP
 int
 stricmp( const char* s1, const char* s2 )
@@ -28,14 +53,7 @@ stricmp( const char* s1, const char* s2 )
 #if HAVE_STRCASECMP
     return strcasecmp(s1, s2);
 #else
-    const auto x1 = std::make_unique<char[]>(strlen(s1));
-    const auto x2 = std::make_unique<char[]>(strlen(s2));
-
-    for (size_t i = 0; s1[i] != '\0' and s2[i] != '\0'; ++i) {
-        x1[i] = tolower(s1[i]);
-        x2[i] = tolower(s2[i]);
-    }
-    return strcmp(x1.get(), x2.get());
+    return compare_nocase(s1, s2, static_cast<size_t>(-1));
 #endif
 }
 #endif
@@ -48,14 +66,7 @@ strnicmp( const char* s1, const char* s2, size_t n )
 #if HAVE_STRNCASECMP
     return strncasecmp(s1, s2, n);
 #else
-    const auto x1 = std::make_unique<char[]>(n);
-    const auto x2 = std::make_unique<char[]>(n);
-
-    for (size_t i = 0; i < n and s1[i] != '\0' and s2[i] != '\0'; ++i) {
-        x1[i] = tolower(s1[i]);
-        x2[i] = tolower(s2[i]);
-    }
-    return strncmp(x1.get(), x2.get(), n);
+    return compare_nocase(s1, s2, n);
 #endif
 }
 #endif
EOF
obj=$PWD/build/obj
set -- -DCMAKE_BUILD_TYPE=Release -DENABLE_TADSNET=OFF \
  -DENABLE_T2_COMPILER=OFF -DENABLE_T3_COMPILER=OFF
if [ -n "${MSYSTEM:-}" ]; then
  # Windows: against PDCurses, linked statically, with the changes Windows
  # needs (frobtads-windows.patch, win-compat.h) and a one-thread stand-in
  # for the TADS 3 OS thread layer (frobtads-osnetwin.h; no TADSNET)
  here=$(cd "$(dirname "$0")" && pwd)
  sh "$here/win-pdcurses.sh"
  pdc=$(cygpath -m "$PWD/build/pdcurses"); hw=$(cygpath -m "$here")
  git -C "$src" apply "$here/frobtads-windows.patch"
  cp "$here/frobtads-osnetwin.h" "$src/tads3/unix/osnetfrobwin.h"
  win="-DPDC_WIDE -DPDC_FORCE_UTF8 -I$pdc -include $hw/win-compat.h"
  cmake -S "$src" -B "$obj" "$@" -G Ninja -DCMAKE_POLICY_VERSION_MINIMUM=3.5 \
    -DCURSES_INCLUDE_PATH="$pdc" -DCURSES_LIBRARY="$pdc/pdcurses.a" \
    -DCMAKE_C_FLAGS="$win" -DCMAKE_CXX_FLAGS="$win" -DCMAKE_EXE_LINKER_FLAGS=-static
  cmake --build "$obj" --target frob
elif [ -f /etc/alpine-release ]; then
  # only static libraries, so ncurses (and its terminfo reader) is linked in
  cmake -S "$src" -B "$obj" "$@" -DCMAKE_FIND_LIBRARY_SUFFIXES=.a \
    -DCMAKE_EXE_LINKER_FLAGS=-static >/dev/null
  cmake --build "$obj" --target frob -j "$(nproc)"
else
  # the SDK's ncurses, never Homebrew's (pkg-config and Homebrew's prefixes
  # are kept out of the search)
  sdk=$(xcrun --show-sdk-path)
  PKG_CONFIG_LIBDIR=/nonexistent PKG_CONFIG_PATH= \
  cmake -S "$src" -B "$obj" "$@" -DCMAKE_OSX_ARCHITECTURES="$CC_ARCH" \
    -DCMAKE_IGNORE_PREFIX_PATH="/opt/homebrew;/usr/local" \
    -DCURSES_INCLUDE_PATH="$sdk/usr/include" \
    -DCURSES_LIBRARY="$sdk/usr/lib/libncurses.tbd" >/dev/null
  cmake --build "$obj" --target frob -j "$(sysctl -n hw.ncpu)"
  otool -L "$obj/frob"
  if otool -L "$obj/frob" | tail -n +2 | grep -v -E "^\s*/(usr/lib|System/Library)/"; then
    echo "frob links a library outside the system" >&2; exit 1
  fi
  lipo -archs "$obj/frob" | grep -qx "$CC_ARCH" \
    || { echo "frob is not built for $CC_ARCH" >&2; exit 1; }
fi
f=frob; [ -f "$obj/frob.exe" ] && f=frob.exe
strip "$obj/$f"
cp "$obj/$f" build/$f
cp "$src/doc/COPYING" build/COPYING.frobtads
cp "$src/tads2/LICENSE.TXT" build/LICENSE.TADS2
cp "$src/tads3/LICENSE.TXT" build/LICENSE.TADS3
cat > build/NOTICE.frobtads <<'EOF'
frob, the FrobTADS 2.0 interpreter for TADS 2 and TADS 3 stories.

FrobTADS: Nikos Chantziaras, https://github.com/realnc/frobtads
TADS: Michael J. Roberts, https://www.tads.org
Free software under the TADS 2 and TADS 3 Freeware Source Code Licenses
(LICENSE.TADS2, LICENSE.TADS3, COPYING): it may be copied and given away,
never sold or bundled with anything that is sold.

This build: Asciiverse, for Unix terminals (static Linux, macOS), with
three small fixes over upstream's 2.0. Complete source, the changes and how
it is built: https://github.com/theasciiverse/frobtads (PATCHES.md).
Questions about this build: packages@asciiverse.sh or an issue there.
EOF
ls -l build/frob
