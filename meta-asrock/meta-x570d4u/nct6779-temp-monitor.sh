#!/bin/sh
# nct6779-temp-monitor.sh
#
# Run this ON THE BMC to help identify which NCT6779 (Super I/O) temp
# channel corresponds to which physical sensor on the X570D4U.
#
# Unlike the PWM/tach mapping, the BMC can't "actuate" a temperature the
# way it can drive a PWM output, so this script just live-monitors every
# temp*_input channel the chip exposes over I2C (bus 1, address 0x2d) so
# you can correlate a channel with a physical location yourself: touch/
# warm a component (finger on a heatsink, hot air on a VRM, etc.) or put
# load on a specific rail, and watch which column moves.
#
# If the nct6779 i2c device isn't already bound (e.g. dbus-sensors/
# entity-manager isn't running the NCT6779 config yet), this script will
# instantiate it itself for the duration of the test, and remove it again
# on exit so it doesn't conflict with the real service later.

I2C_BUS=1
I2C_ADDR=0x2d
INTERVAL=2   # seconds between samples

# Channels confirmed unused/unpopulated on the X570D4U (see mapping notes):
#   temp2            CPUTIN   - open-circuit fault sentinel, always 100.5
#   temp6            AUXTIN3  - open-circuit fault sentinel, always -59.0
#   temp7-temp12     PCH_*    - Intel PCH monitoring block, no PCH on this AMD board
#   temp15-temp20    TSI2-7   - unpopulated multi-die/multi-socket TSI channels, garbage reads
SKIP_CHANNELS="temp2 temp6 temp7 temp8 temp9 temp10 temp11 temp12 temp15 temp16 temp17 temp18 temp19 temp20"

is_skipped() {
    chan="$1"
    for s in $SKIP_CHANNELS; do
        [ "$chan" = "$s" ] && return 0
    done
    return 1
}

BUS_DEV="/sys/bus/i2c/devices/i2c-${I2C_BUS}"
ADDR_HEX=$(printf '%04x' $((I2C_ADDR)) | tail -c 5)
CLIENT_DIR="/sys/bus/i2c/devices/${I2C_BUS}-${ADDR_HEX}"

WE_INSTANTIATED=0

cleanup() {
    if [ "$WE_INSTANTIATED" = "1" ]; then
        echo
        echo "Removing i2c device we instantiated (${I2C_BUS}-${ADDR_HEX})..."
        echo "$I2C_ADDR" > "${BUS_DEV}/delete_device" 2>/dev/null
    fi
}
trap cleanup EXIT INT TERM

if [ ! -d "$BUS_DEV" ]; then
    echo "ERROR: $BUS_DEV does not exist. Is i2c bus $I2C_BUS correct?"
    exit 1
fi

if [ ! -d "$CLIENT_DIR" ]; then
    echo "nct6779 not yet bound at ${I2C_BUS}-${ADDR_HEX}, instantiating..."
    echo "nct6779 $I2C_ADDR" > "${BUS_DEV}/new_device" 2>/dev/null
    if [ ! -d "$CLIENT_DIR" ]; then
        echo "ERROR: failed to instantiate nct6779 at bus $I2C_BUS addr $I2C_ADDR."
        echo "Check CONFIG_SENSORS_NCT6775_CORE / CONFIG_SENSORS_NCT6775_I2C are built in,"
        echo "and that nothing else already claimed this address."
        exit 1
    fi
    WE_INSTANTIATED=1
    sleep 1
else
    echo "nct6779 already bound at ${I2C_BUS}-${ADDR_HEX} (leaving it as-is on exit)."
fi

HWMON_DIR=$(find "$CLIENT_DIR/hwmon" -mindepth 1 -maxdepth 1 -name "hwmon[0-9]*" 2>/dev/null | head -n1)
if [ -z "$HWMON_DIR" ] || [ ! -d "$HWMON_DIR" ]; then
    echo "ERROR: no hwmon directory found under $CLIENT_DIR"
    exit 1
fi

echo "hwmon: $HWMON_DIR"

ls $HWMON_DIR

ALL_TEMP_INPUTS=$(find "$HWMON_DIR" -maxdepth 1 -name "temp*_input" | sort -t p -k2 -n)
if [ -z "$ALL_TEMP_INPUTS" ]; then
    echo "ERROR: no temp*_input nodes found under $HWMON_DIR"
    exit 1
fi

TEMP_INPUTS=""
for f in $ALL_TEMP_INPUTS; do
    chan=$(basename "$f" _input)
    if ! is_skipped "$chan"; then
        TEMP_INPUTS="$TEMP_INPUTS $f"
    fi
done

echo "Found channels:"
for f in $TEMP_INPUTS; do
    chan=$(basename "$f" _input)
    label_file="$HWMON_DIR/${chan}_label"
    if [ -r "$label_file" ]; then
        label=$(cat "$label_file")
    else
        label="(no label)"
    fi
    echo "  $chan  $label"
done
echo

echo "Live monitor: touch/warm one component at a time and watch which"
echo "channel's value changes. Press Ctrl-C to stop."
echo

# header
printf "%-9s" "time"
for f in $TEMP_INPUTS; do
    chan=$(basename "$f" _input)
    printf "%10s" "$chan"
done
printf "\n"

while true; do
    printf "%-9s" "$(date +%H:%M:%S)"
    for f in $TEMP_INPUTS; do
        raw=$(cat "$f" 2>/dev/null)
        if [ -z "$raw" ]; then
            printf "%10s" "NA"
        else
            printf "%10s" "$(awk -v r="$raw" 'BEGIN{printf "%.1f", r/1000}')"
        fi
    done
    printf "\n"
    sleep "$INTERVAL"
done
