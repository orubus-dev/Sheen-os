#!/bin/sh
set -eu
ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
src="$ROOT/casting/webrtc"
header="$src/include/sheen/webrtc.h"
for file in "$header" "$src/sdp.c" "$src/stun-ice.c"; do
    [ -f "$file" ] || { echo "Missing WebRTC source $file" >&2; exit 1; }
done
check_api() {
    for file in "$header" "$2"; do
        grep -q "$1(" "$file" || { echo "Missing $1 in $file" >&2; exit 1; }
    done
}
check_api sheen_webrtc_parse_sdp "$src/sdp.c"
for action in open fd process port close; do
    check_api "sheen_webrtc_ice_$action" "$src/stun-ice.c"
done
echo "WebRTC SDP and ICE contract valid"
