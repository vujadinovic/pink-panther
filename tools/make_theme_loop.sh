#!/bin/sh
# Builds the seamless background loop `assets/audio/pink_panther_theme_loop.ogg` from the theme song in art_source/.
# The song fades in at the start and fades out at the end, so a plain loop would be heard as an end and a restart.
# Here the final fade (after 182 s) is cut off and the last SECONDS of the song are cross-faded into its first SECONDS
# (equal-power curves): the file starts at second SECONDS of the song and its end flows into the song's opening bass line,
# which in turn leads to the same point where the file starts. Needs ffmpeg with libvorbis.
# Run from the repo root: sh tools/make_theme_loop.sh
set -e
SRC=art_source/audio/pink_panther_theme_song.mp3
OUT=assets/audio/pink_panther_theme_loop.ogg
SECONDS_FADE=6
END=182
ffmpeg -y -hide_banner -loglevel error -i "$SRC" -filter_complex \
  "[0:a]atrim=start=$SECONDS_FADE:end=$END,asetpts=PTS-STARTPTS[body];\
[0:a]atrim=start=0:end=$SECONDS_FADE,asetpts=PTS-STARTPTS[head];\
[body][head]acrossfade=d=$SECONDS_FADE:c1=qsin:c2=qsin[out]" \
  -map "[out]" -c:a libvorbis -q:a 4 "$OUT"
ffprobe -v error -show_entries format=duration -of default=nw=1 "$OUT"
