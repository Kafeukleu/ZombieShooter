#!/bin/bash
# Turns a monkeyc / Run No Evil log into GitHub annotations, so the results can be read
# from the pull request, the run page or the checks API.
# Usage: annotate.sh <log file> <title>

log="$1"
title="$2"
[ -f "$log" ] || { echo "::warning title=$title::no log produced"; exit 0; }

escape() {
    # Workflow command escaping: % first, then CR and LF.
    sed -e 's/%/%25/g' -e 's/\r/%0D/g' | awk 'BEGIN { ORS="%0A" } { print }'
}

# Distinct compiler messages, without the device prefix ("ERROR: fenix7: /app/x.mc:1,2: msg").
grep -E '^(ERROR|WARNING): ' "$log" \
    | sed -E 's/^(ERROR|WARNING): [A-Za-z0-9_]+: /\1: /' \
    | sort -u > /tmp/messages.txt

# One annotation per error, on the right file and line (GitHub keeps 10 per step).
grep '^ERROR: ' /tmp/messages.txt | head -8 | while IFS= read -r line; do
    if [[ $line =~ ^ERROR:\ /app/([^:]+):([0-9]+),([0-9]+):\ (.*)$ ]]; then
        echo "::error file=${BASH_REMATCH[1]},line=${BASH_REMATCH[2]},col=${BASH_REMATCH[3]}::${BASH_REMATCH[4]}"
    else
        echo "::error title=$title::$(printf '%s' "${line#ERROR: }" | escape)"
    fi
done

# Older watches (system before Connect IQ 4) have no glance for watch apps: expected, one line in the summary.
GLANCE_WARNING="does not support glances|Glance applications are not supported"

errors=$(grep -c '^ERROR: ' /tmp/messages.txt)
warnings=$(grep -c '^WARNING: ' /tmp/messages.txt)

# Test results (Run No Evil prints one line per test, then PASSED / FAILED).
tests=$(grep -E 'PASS|FAIL|ERROR|Exception|assert|Executing test|Test(s)? ' "$log" | grep -v '^ERROR: ' | tail -60)

# A single summary annotation with everything, readable through the API.
{
    echo "$title: $errors error(s), $warnings warning(s)"
    icons=$(grep -c 'launcher icon' /tmp/messages.txt)
    if [ "$icons" -gt 0 ]; then
        echo "($icons launcher icon warning(s): the icon is scaled automatically)"
    fi
    glances=$(grep -cE "$GLANCE_WARNING" /tmp/messages.txt)
    if [ "$glances" -gt 0 ]; then
        echo "($glances glance warning(s): watches without glances for watch apps, the glance is left out there)"
    fi
    grep -E '^(ERROR|WARNING): ' /tmp/messages.txt | grep -v 'launcher icon' | grep -vE "$GLANCE_WARNING" | head -120
    if [ -n "$tests" ]; then
        echo "--- tests ---"
        echo "$tests"
    fi
    echo "--- end of log ---"
    grep -v 'launcher icon' "$log" | tail -25
} | head -c 30000 > /tmp/summary.txt

if [ "$errors" -gt 0 ] || grep -qE '^(FAILED|Failure!|Compilation failed)' "$log"; then
    echo "::error title=$title summary::$(escape < /tmp/summary.txt)"
else
    echo "::notice title=$title summary::$(escape < /tmp/summary.txt)"
fi

# Same text in the job summary page.
if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then
    { echo "### $title"; echo '```'; cat /tmp/summary.txt; echo '```'; } >> "$GITHUB_STEP_SUMMARY"
fi
exit 0
