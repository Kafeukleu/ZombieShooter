#!/bin/bash
# Captures screenshots of the demo build (ci/demo) in the Connect IQ simulator.
# Runs inside the ghcr.io/matco/connectiq-tester image with the repository mounted on /app.
# Output: shots/<device>-<scene>.png and shots/<device>.log (simulator output).

set -u
cd /app

apt-get update -qq > /dev/null && apt-get install -y -qq imagemagick x11-apps > /dev/null 2>&1
if ! command -v xwd > /dev/null || ! command -v convert > /dev/null; then
    echo "ERROR: could not install xwd / imagemagick"
    exit 1
fi

openssl genrsa -out /tmp/key.pem 4096 2> /dev/null
openssl pkcs8 -topk8 -inform PEM -outform DER -in /tmp/key.pem -out /tmp/key.der -nocrypt

export DISPLAY=:1
Xvfb "$DISPLAY" -screen 0 1600x1200x24 &
sleep 2
simulator > /tmp/simulator.log 2>&1 &
sleep 8

mkdir -p shots bin
devices="${DEVICES:-fenix7 venu3 fr255s venusq2 fenix6pro}"
scenes="game attack intro title result"
status=0

capture() {
    xwd -root -silent | convert xwd:- "$1"
}

now() {
    date +%s.%N
}

for dev in $devices; do
    echo "== $dev =="
    if ! monkeyc -f ci/demo/demo.jungle -d "$dev" -o "bin/demo-$dev.prg" -y /tmp/key.der 2>&1; then
        status=1
        continue
    fi
    monkeydo "bin/demo-$dev.prg" "$dev" > "shots/$dev.log" 2>&1 &
    pid=$!

    # Scene 0 is magenta: find where the watch screen is.
    geo=""
    for i in $(seq 1 80); do
        capture /tmp/full.png
        geo=$(convert /tmp/full.png -fill black +opaque "#FF00FF" -trim -format "%wx%h%X%Y" info: 2> /dev/null)
        w=${geo%%x*}
        if [ "${w:-0}" -gt 60 ]; then
            break
        fi
        geo=""
        sleep 0.5
    done
    t0=$(now)
    if [ -z "$geo" ]; then
        echo "ERROR: $dev: the demo screen never showed up"
        convert /tmp/full.png -resize 50% "shots/$dev-debug.png"
        status=1
        kill "$pid" 2> /dev/null
        continue
    fi
    echo "$dev screen at $geo"

    k=1
    for scene in $scenes; do
        wait=$(awk -v t0="$t0" -v k="$k" -v n="$(now)" 'BEGIN { w = t0 + k * 5 + 1.2 - n; printf "%.2f", (w > 0 ? w : 0) }')
        sleep "$wait"
        capture /tmp/full.png
        convert /tmp/full.png -crop "$geo" +repage -colors 64 "shots/$dev-$scene.png"
        k=$((k + 1))
    done
    kill "$pid" 2> /dev/null
    sleep 2
    if grep -qiE 'error|exception' "shots/$dev.log"; then
        echo "ERROR: $dev: runtime error, see the log"
        status=1
    fi
    cat "shots/$dev.log"
done

ls -la shots
exit $status
