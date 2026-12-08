#!/bin/bash
# Compiles Zombie Shooter FPS for every watch listed in manifest.xml.
# Runs inside the ghcr.io/matco/connectiq-tester image (Connect IQ SDK in /connectiq,
# device files in /root/.Garmin/ConnectIQ/Devices), with the repository mounted on /app.
#
# Output in bin/:
#   ZombieShooterFPS-<device>.prg  one sideloadable program per watch
#   ZombieShooterFPS.iq            store package (signed with a throwaway key, for checking only)
#   devices.txt                 device ids known by the SDK of the image

set -u
cd "${APP_DIR:-/app}"

DEVICES_DIR=/root/.Garmin/ConnectIQ/Devices
TYPECHECK="${TYPECHECK:-3}"
mkdir -p bin

echo "== Connect IQ SDK =="
monkeyc --version 2>&1 | head -3
ls "$DEVICES_DIR" | sort > bin/devices.txt
echo "$(wc -l < bin/devices.txt) device definitions available"

echo "== Throwaway developer key =="
openssl genrsa -out /tmp/key.pem 4096 2>/dev/null
openssl pkcs8 -topk8 -inform PEM -outform DER -in /tmp/key.pem -out /tmp/key.der -nocrypt

products=$(grep -o 'iq:product id="[^"]*"' manifest.xml | sed -e 's/.*id="//' -e 's/"$//')
status=0
built=0

for p in $products; do
    if [ ! -d "$DEVICES_DIR/$p" ]; then
        echo "ERROR: $p: unknown device id (not in the SDK device list)"
        status=1
        continue
    fi
    echo "== $p =="
    if monkeyc -f monkey.jungle -d "$p" -o "bin/ZombieShooterFPS-$p.prg" -y /tmp/key.der -l "$TYPECHECK" -w > /tmp/out.txt 2>&1; then
        built=$((built + 1))
    else
        status=1
    fi
    cat /tmp/out.txt
    # Stop early on a code error: it is the same for every watch.
    if [ $status -ne 0 ] && grep -q '^ERROR: .*\.mc:' /tmp/out.txt; then
        echo "Stopping after the first device with source errors."
        break
    fi
done

if [ $status -eq 0 ]; then
    echo "== Export (.iq, all products) =="
    if ! monkeyc -f monkey.jungle -e -r -o bin/ZombieShooterFPS.iq -y /tmp/key.der -l "$TYPECHECK" 2>&1; then
        status=1
    fi
fi

rm -f bin/*.prg.debug.xml
echo "== $built program(s) built, status $status =="
exit $status
