#!/bin/sh
# uboot-mac-env.sh
#
# U-Boot on this board has no way to read a MAC address from the FRU
# EEPROM itself (the ftgmac100 driver in this U-Boot version has no
# devicetree/nvmem/i2c MAC-reading path at all), so with no "ethaddr"
# environment variable set it falls back to generating a new random MAC
# on every boot.
#
# The devicetree wires up nvmem-cells for both MACs (aspeed-bmc-asrock-x570d4u.dts,
# &mac0/&mac1, offsets 0x3f80/0x3f88 in the FRU EEPROM at i2c7 0x57), but on
# this board the kernel's ftgmac100 driver does NOT actually apply them -
# device_get_mac_address() fails silently and the driver falls back to
# whatever is latched in the chip's own MAC address hardware registers
# (logged as "Read MAC address ... from chip" in dmesg), which is just
# whatever U-Boot last programmed there. So /sys/class/net/*/address can't be
# trusted as a source - it's not kernel-derived, it's U-Boot's own MAC
# round-tripped through the chip registers.
#
# Instead, this script reads the real MAC addresses directly from the FRU
# EEPROM at the same offsets the devicetree nvmem-cells reference, and
# persists them into U-Boot's environment via fw_setenv. Once U-Boot has the
# real ethaddr/eth1addr, it programs the chip's hardware registers with the
# correct MAC before booting Linux - which fixes the kernel-visible MAC too,
# via that same "from chip" fallback path. No kernel/dts change needed.

EEPROM=/sys/bus/i2c/devices/7-0057/eeprom
ETH0_OFFSET=$((0x3f80))
ETH1_OFFSET=$((0x3f88))

wait_for_eeprom() {
    i=0
    while [ "$i" -lt 30 ]; do
        if [ -r "$EEPROM" ]; then
            return 0
        fi
        i=$((i + 1))
        sleep 1
    done
    return 1
}

read_mac() {
    offset="$1"
    xxd -p -s "$offset" -l 6 "$EEPROM" 2>/dev/null \
        | sed 's/\(..\)/\1:/g; s/:$//'
}

set_uboot_mac() {
    offset="$1"
    envname="$2"

    mac=$(read_mac "$offset")

    case "$mac" in
        ""|00:00:00:00:00:00|ff:ff:ff:ff:ff:ff)
            echo "EEPROM offset $offset has no valid MAC ($mac), skipping $envname"
            return
            ;;
    esac

    current=$(fw_printenv -n "$envname" 2>/dev/null)

    if [ "$mac" = "$current" ]; then
        echo "U-Boot $envname already set to $mac"
        return
    fi

    echo "Setting U-Boot $envname to $mac (was: ${current:-unset})"
    fw_setenv "$envname" "$mac"
}

if ! wait_for_eeprom; then
    echo "FRU EEPROM never appeared, skipping MAC persistence"
    exit 0
fi

set_uboot_mac "$ETH0_OFFSET" ethaddr
set_uboot_mac "$ETH1_OFFSET" eth1addr
