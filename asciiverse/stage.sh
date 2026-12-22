#!/bin/sh
# Lays out one story's av archive in stage/<story>: the start script named
# after the story at the top, the interpreter it needs in lib/ with its
# licence, and everything in the story's folder (the story file, LICENSE,
# README.md and, where the licence asks for it, the source).
#   sh asciiverse/stage.sh lost-pig   (after building the interpreter)
set -eu
story=$1
out=stage/$story
rm -rf "$out" && mkdir -p "$out/lib"
# Windows (build/play.exe, from asciiverse/play.c): the start program is
# <story>.exe and the interpreters in lib/ are .exe (linked statically)
x=
if [ -f build/play.exe ]; then
  x=.exe
  cp build/play.exe "$out/$story.exe"
else
  cp asciiverse/play "$out/$story"
  chmod 755 "$out/$story"
fi
cp -R "$story"/. "$out/"
case "$(ls "$story")" in
  *.ulx*|*.gblorb*) cp build/glulxe$x "$out/lib/"; cp build/LICENSE.glulxe build/LICENSE-glkterm "$out/lib/" ;;
  *.t3*|*.gam*)     cp build/frob$x "$out/lib/"; cp build/COPYING.frobtads build/LICENSE.TADS2 build/LICENSE.TADS3 build/NOTICE.frobtads "$out/lib/" ;;
  *.dat*)           cp build/scottfree$x "$out/lib/"; cp build/COPYING.scottfree "$out/lib/" ;;
  *)                cp build/frotz$x "$out/lib/"; cp build/COPYING "$out/lib/COPYING.frotz" ;;
esac
