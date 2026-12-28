SUMMARY = "X570D4U Fan Fault LED Monitor"
DESCRIPTION = "Drives the fanN_fault LED groups directly from each fan's \
live Present property instead of phosphor-led-manager's error-log-driven \
fault path, so the LED tracks whether a fan is currently reporting a valid \
RPM and self-clears on recovery instead of latching until its error log is \
deleted."
LICENSE = "Apache-2.0"
LIC_FILES_CHKSUM = "file://${COMMON_LICENSE_DIR}/Apache-2.0;md5=89aea4e17d99a7cacdbeed46a0096b10"

SRC_URI = " \
    file://fan-fault-led-monitor.sh \
    file://fan-fault-led-monitor.service \
    "

S = "${UNPACKDIR}"

inherit obmc-phosphor-systemd

SYSTEMD_SERVICE:${PN} = "fan-fault-led-monitor.service"

do_install() {
    install -d ${D}${libexecdir}/fan-fault-led-monitor
    install -m 0755 ${UNPACKDIR}/fan-fault-led-monitor.sh ${D}${libexecdir}/fan-fault-led-monitor/

    install -d ${D}${systemd_system_unitdir}
    install -m 0644 ${UNPACKDIR}/fan-fault-led-monitor.service ${D}${systemd_system_unitdir}/
}

FILES:${PN} += " \
    ${libexecdir}/fan-fault-led-monitor/fan-fault-led-monitor.sh \
    ${systemd_system_unitdir}/fan-fault-led-monitor.service \
    "
