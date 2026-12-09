#!/bin/bash
# Compiles both flavors of the game for every watch listed in their manifests:
#   Zombie Shooter FPS (monkey.jungle, manifest.xml) and Lick Attack! (cute/monkey.jungle, cute/manifest.xml).
# Runs inside the ghcr.io/matco/connectiq-tester image (Connect IQ SDK in /connectiq,
# device files in /root/.Garmin/ConnectIQ/Devices), with the repository mounted on /app.
#
# Output in bin/:
#   ZombieShooterFPS-<device>.prg, LickAttack-<device>.prg   one sideloadable program per watch
#   ZombieShooterFPS.iq, LickAttack.iq                       store packages (signed with a throwaway key, for checking only)
#   devices.txt                                              device ids known by the SDK of the image
# FLAVORS="zombie" or "cute" builds only one of them.

set -u
cd "${APP_DIR:-/app}"

DEVICES_DIR=/root/.Garmin/ConnectIQ/Devices
TYPECHECK="${TYPECHECK:-3}"
FLAVORS="${FLAVORS:-zombie cute}"
mkdir -p bin

echo "== Connect IQ SDK =="
monkeyc --version 2>&1 | head -3
ls "$DEVICES_DIR" | sort > bin/devices.txt
echo "$(wc -l < bin/devices.txt) device definitions available"

echo "== Throwaway developer key =="
openssl genrsa -out /tmp/key.pem 4096 2>/dev/null
openssl pkcs8 -topk8 -inform PEM -outform DER -in /tmp/key.pem -out /tmp/key.der -nocrypt

status=0
built=0

# build_flavor <jungle> <manifest> <name>
build_flavor() {
    local jungle=$1 manifest=$2 name=$3
    local products flavor_status=0
    products=$(grep -o 'iq:product id="[^"]*"' "$manifest" | sed -e 's/.*id="//' -e 's/"$//')

    for p in $products; do
        if [ ! -d "$DEVICES_DIR/$p" ]; then
            echo "ERROR: $p: unknown device id (not in the SDK device list)"
            flavor_status=1
            continue
        fi
        echo "== $name: $p =="
        if monkeyc -f "$jungle" -d "$p" -o "bin/$name-$p.prg" -y /tmp/key.der -l "$TYPECHECK" -w > /tmp/out.txt 2>&1; then
            built=$((built + 1))
        else
            flavor_status=1
        fi
        cat /tmp/out.txt
        # Stop early on a code error: it is the same for every watch.
        if [ $flavor_status -ne 0 ] && grep -q '^ERROR: .*\.mc:' /tmp/out.txt; then
            echo "Stopping $name after the first device with source errors."
            break
        fi
    done

    if [ $flavor_status -eq 0 ]; then
        echo "== $name: export (.iq, all products) =="
        if ! monkeyc -f "$jungle" -e -r -o "bin/$name.iq" -y /tmp/key.der -l "$TYPECHECK" 2>&1; then
            flavor_status=1
        fi
    fi
    if [ $flavor_status -ne 0 ]; then
        status=1
    fi
}

for f in $FLAVORS; do
    case "$f" in
        zombie) build_flavor monkey.jungle manifest.xml ZombieShooterFPS ;;
        cute)   build_flavor cute/monkey.jungle cute/manifest.xml LickAttack ;;
        *)      echo "ERROR: unknown flavor $f"; status=1 ;;
    esac
done

rm -f bin/*.prg.debug.xml
echo "== $built program(s) built, status $status =="
exit $status
