#!/bin/sh
# Produce a listening copy at the initial settings. Never changes the game streams.
set -eu
ffmpeg -loglevel error -y -i game/media/last_light.ogg -stream_loop -1 -i game/media/rails.ogg -stream_loop -1 -i game/media/rain.ogg \
 -filter_complex '[0:a][1:a][2:a]amix=inputs=3:duration=first:weights=0.5251 0.5712 0.4238:normalize=0,afade=t=in:d=1.2,afade=t=out:st=313:d=7' \
 -ar 44100 -b:a 192k -metadata title="Last Light (Window Mix)" -metadata artist="Night Transit" "$1"
