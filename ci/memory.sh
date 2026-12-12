#!/bin/bash
# Memory check of the watches that give apps 128 KB (fēnix 6, Forerunner 245, Venu Sq...).
# Runs ci/memory in the simulator: the game played by an autopilot through its heaviest moments, while a
# ballast of BALLAST_KB kilobytes is held so that the game cannot use it. A run passes when it gets to the
# end without an "Out Of Memory Error": the game then has at least BALLAST_KB to spare at its peak.
# Runs inside the ghcr.io/matco/connectiq-tester image with the repository mounted on /app.
# DEVICES, FLAVORS (zombie, cute) and BALLAST_KB narrow or change the run.
# Release builds (-r), like the store package.
# Output: memory/[cute-]<device>.log (simulator output, with a "MEM" line per scene).

set -u
cd /app

BALLAST_KB="${BALLAST_KB:-12}"
# The 128 KB watches of manifest.xml: keep this list in step with it.
devices="${DEVICES:-fenix6 fenix6s enduro fr245 venusq}"
# Lick Attack! needs more memory than these watches give (less than 8 KB to spare) and leaves them out of
# cute/manifest.xml: zombie only by default.
flavors="${FLAVORS:-zombie}"

openssl genrsa -out /tmp/key.pem 4096 2> /dev/null
openssl pkcs8 -topk8 -inform PEM -outform DER -in /tmp/key.pem -out /tmp/key.der -nocrypt

export DISPLAY=:1
Xvfb "$DISPLAY" -screen 0 1280x1024x24 &
sleep 2
simulator > /tmp/simulator.log 2>&1 &
sleep 8

mkdir -p memory bin ci/memory/gen
printf 'module Ballast {\n    const BYTES = %d;\n}\n' $((BALLAST_KB * 1024)) > ci/memory/gen/Ballast.mc
echo "== Ballast: $BALLAST_KB KB =="

status=0
for flavor in $flavors; do
for dev in $devices; do
    if [ "$flavor" = cute ]; then
        jungle=ci/memory/memory-cute.jungle
        name="cute-$dev"
    else
        jungle=ci/memory/memory.jungle
        name="$dev"
    fi
    if ! monkeyc -f "$jungle" -d "$dev" -o "bin/memory-$name.prg" -y /tmp/key.der -l 3 -r > "memory/$name-build.txt" 2>&1; then
        cat "memory/$name-build.txt"
        echo "ERROR: $name: build failed"
        status=1
        continue
    fi
    log="memory/$name.log"
    monkeydo "bin/memory-$name.prg" "$dev" > "$log" 2>&1 &
    pid=$!
    result="timed out"
    for i in $(seq 1 300); do
        if grep -q "MEMORY CHECK DONE" "$log"; then
            result=ok
            break
        fi
        if grep -qiE 'error|exception' "$log"; then
            result="crashed"
            break
        fi
        sleep 1
    done
    sleep 1
    kill "$pid" 2> /dev/null
    sleep 2
    if [ "$result" = ok ]; then
        echo "== $name: OK with $BALLAST_KB KB held back =="
        grep -E '^(BALLAST|MEM)' "$log"
    else
        echo "ERROR: $name: $result with $BALLAST_KB KB held back"
        cat "$log"
        status=1
    fi
done
done

exit $status
