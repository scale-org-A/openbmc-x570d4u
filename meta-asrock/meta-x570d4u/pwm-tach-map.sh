#!/bin/sh
# pwm-tach-map.sh
#
# Run this ON THE BMC to figure out which fanX_input tacho sysfs node(s)
# react to each pwmX output, for aspeed-bmc-asrock-x570d4u.
#
# Usage: ./pwm-tach-map.sh
#
# For each pwm1..pwm6 it drives the PWM low, then high, waits for the
# fans to settle, and reports which tach inputs changed speed by more
# than a threshold. Restores every pwm/enable file to its original
# value when done (or on Ctrl-C), and forces full speed while testing
# is over the safe range, so cooling is never left disabled.

HWMON=/sys/class/hwmon/hwmon1

PWM_LIST="5 6"
TACH_LIST="5 6 13 14"

PWM_LOW=60
PWM_HIGH=255
SETTLE=8          # seconds to let a fan spin up/down and tach avg update
DELTA_RPM=200      # minimum absolute rpm change to count as "reacted"
DELTA_PCT=15       # minimum percent change (of the higher reading) to count

STATE_DIR=$(mktemp -d /tmp/pwm-tach-map.XXXXXX)

cleanup() {
    echo
    echo "Restoring original pwm/enable values..."
    for p in $PWM_LIST; do
        ef="$STATE_DIR/pwm${p}_enable"
        vf="$STATE_DIR/pwm${p}"
        [ -f "$vf" ] && [ -w "$HWMON/pwm${p}" ] && cat "$vf" > "$HWMON/pwm${p}" 2>/dev/null
        [ -f "$ef" ] && [ -w "$HWMON/pwm${p}_enable" ] && cat "$ef" > "$HWMON/pwm${p}_enable" 2>/dev/null
    done
    rm -rf "$STATE_DIR"
}
trap cleanup EXIT INT TERM

read_tach() {
    # prints "chan value" for every tach channel, one per line
    for t in $TACH_LIST; do
        f="$HWMON/fan${t}_input"
        if [ -r "$f" ]; then
            echo "$t $(cat "$f")"
        else
            echo "$t NA"
        fi
    done
}

echo "hwmon: $HWMON"
echo "pwm channels : $PWM_LIST"
echo "tach channels: $TACH_LIST"
echo

for p in $PWM_LIST; do
    pwm_file="$HWMON/pwm${p}"
    enable_file="$HWMON/pwm${p}_enable"

    if [ ! -w "$pwm_file" ]; then
        echo "== pwm${p}: $pwm_file not writable, skipping =="
        echo
        continue
    fi

    # save current state so we can restore it
    [ -f "$enable_file" ] && cat "$enable_file" > "$STATE_DIR/pwm${p}_enable" 2>/dev/null
    cat "$pwm_file" > "$STATE_DIR/pwm${p}" 2>/dev/null

    echo "== Testing pwm${p} =="

    # force manual control mode if the driver exposes it
    [ -f "$enable_file" ] && echo 1 > "$enable_file" 2>/dev/null

    echo "  setting pwm${p}=$PWM_LOW, waiting ${SETTLE}s..."
    echo "$PWM_LOW" > "$pwm_file"
    sleep "$SETTLE"
    read_tach > "$STATE_DIR/low.txt"

    echo "  setting pwm${p}=$PWM_HIGH, waiting ${SETTLE}s..."
    echo "$PWM_HIGH" > "$pwm_file"
    sleep "$SETTLE"
    read_tach > "$STATE_DIR/high.txt"

    echo "  results:"
    matched=""
    while read -r chan low; do
        high=$(awk -v c="$chan" '$1==c{print $2}' "$STATE_DIR/high.txt")
        if [ "$low" = "NA" ] || [ "$high" = "NA" ]; then
            printf "    fan%-3s low=NA high=NA (no such node)\n" "$chan"
            continue
        fi
        awk -v c="$chan" -v lo="$low" -v hi="$high" \
            -v drpm="$DELTA_RPM" -v dpct="$DELTA_PCT" '
        BEGIN {
            delta = hi - lo
            base = (hi > lo ? hi : lo)
            pct = (base > 0) ? (delta * 100.0 / base) : 0
            reacted = (delta >= drpm && pct >= dpct) ? "YES" : "no"
            printf "    fan%-3s low=%-6s high=%-6s delta=%-6s (%.0f%%)  reacted=%s\n", \
                c, lo, hi, delta, pct, reacted
            if (reacted == "YES") exit 0
            exit 1
        }' && matched="$matched $chan"
    done < "$STATE_DIR/low.txt"

    if [ -n "$matched" ]; then
        echo "  => pwm${p} correlates with fan_input channel(s):$matched"
    else
        echo "  => pwm${p}: no tach channel crossed the threshold, inspect the table above manually"
    fi
    echo

    # leave this pwm at full speed for safety while we test the others
    echo "$PWM_HIGH" > "$pwm_file"
done

echo "Done."
