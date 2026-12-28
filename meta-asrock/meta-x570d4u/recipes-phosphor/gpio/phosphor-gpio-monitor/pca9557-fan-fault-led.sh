#!/bin/sh
# Binds/unbinds the fan-fault-LED PCA9557 i2c GPIO expander (bus 1,
# address 0x1c), which is only physically present/powered while the host
# is on. The devicetree declares the device statically (so gpio-leds has
# a phandle to defer-probe against), but its driver is never auto-bound
# successfully at boot since the chip isn't there yet - this script drives
# the bind/unbind at the actual host power transitions.

set -e

DEVICE="1-001c"
ACTION="$1"

case "$ACTION" in
    bind)
        echo "$DEVICE" > /sys/bus/i2c/drivers/pca953x/bind 2>/dev/null || true
        ;;
    unbind)
        echo "$DEVICE" > /sys/bus/i2c/drivers/pca953x/unbind 2>/dev/null || true
        ;;
    *)
        echo "usage: $0 {bind|unbind}" >&2
        exit 1
        ;;
esac
