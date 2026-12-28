FILESEXTRAPATHS:prepend := "${THISDIR}/${PN}:"

PACKAGECONFIG:append = " json"

# Default upstream monitor-use-host-state is disabled, which makes the
# monitor watch the legacy org.openbmc.control.Power "pgood" interface for
# host power state - an object that doesn't exist on this board (we use
# x86-power-control / xyz.openbmc_project.State.Host instead). Without this,
# Fan::updateState() bails out immediately on every call and Functional never
# updates for any fan, no matter how out of range its tach reading is.
EXTRA_OEMESON:append = " -Dmonitor-use-host-state=enabled"

SRC_URI += " \
    file://phosphor-fan-monitor/config.json \
    file://phosphor-fan-presence/config.json \
    "

do_install:append() {
    install -d ${D}${datadir}/phosphor-fan-presence/monitor
    install -m 0644 ${UNPACKDIR}/phosphor-fan-monitor/config.json ${D}${datadir}/phosphor-fan-presence/monitor/config.json

    install -d ${D}${datadir}/phosphor-fan-presence/presence
    install -m 0644 ${UNPACKDIR}/phosphor-fan-presence/config.json ${D}${datadir}/phosphor-fan-presence/presence/config.json
}
