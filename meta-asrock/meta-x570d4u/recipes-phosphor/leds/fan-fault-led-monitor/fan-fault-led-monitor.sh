#!/bin/sh
# Drives the fanN_fault LED groups directly from each fan's live Present
# property, independent of phosphor-fan-monitor's error-log/Functional path.
#
# Functional is computed relative to the zone-wide PID-commanded PWM target,
# so a fail-safe swing on the whole zone can transiently mark unrelated fans
# non-functional; the resulting fault LED then also only clears when its
# error log is deleted. Present instead reflects the tach method's own
# reading-validity check and updates live, so the LED tracks "is this fan
# currently reporting a valid RPM" and self-clears the moment it does again.

FAN_INVENTORY_BASE="/xyz/openbmc_project/inventory/system/chassis/motherboard"
LED_GROUP_BASE="/xyz/openbmc_project/led/groups"
INVENTORY_SVC="xyz.openbmc_project.Inventory.Manager"
LED_SVC="xyz.openbmc_project.LED.GroupManager"
FANS="1 2 3 4 5 6"

update_led()
{
    fan="$1"

    present=$(busctl get-property "$INVENTORY_SVC" \
        "${FAN_INVENTORY_BASE}/fan${fan}" \
        xyz.openbmc_project.Inventory.Item Present 2>/dev/null \
        | awk '{print $2}')

    case "$present" in
        false) assert=true ;;
        true) assert=false ;;
        *) return ;;
    esac

    busctl set-property "$LED_SVC" "${LED_GROUP_BASE}/fan${fan}_fault" \
        xyz.openbmc_project.Led.Group Asserted b "$assert" 2>/dev/null
}

# Sync LED state to whatever Present already is before watching for changes,
# so a daemon restart doesn't leave a stale LED state behind.
for fan in $FANS; do
    update_led "$fan"
done

busctl monitor --match \
    "type='signal',interface='org.freedesktop.DBus.Properties',member='PropertiesChanged',path_namespace='${FAN_INVENTORY_BASE}'" \
    | while IFS= read -r line; do
        case "$line" in
            *"Path=${FAN_INVENTORY_BASE}/fan"*)
                fan=$(printf '%s\n' "$line" | \
                    sed -n "s#.*${FAN_INVENTORY_BASE}/fan\([1-6]\).*#\1#p")
                [ -n "$fan" ] && update_led "$fan"
                ;;
        esac
    done
