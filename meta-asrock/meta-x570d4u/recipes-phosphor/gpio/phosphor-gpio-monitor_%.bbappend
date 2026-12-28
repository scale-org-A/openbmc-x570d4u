FILESEXTRAPATHS:prepend := "${THISDIR}/${PN}:"

inherit systemd

SRC_URI += " \
    file://pca9557-fan-fault-led.sh \
    file://pca9557-fan-fault-led-bind.service \
    file://pca9557-fan-fault-led-unbind.service \
    "

SYSTEMD_PACKAGES:append = " ${PN}"

SYSTEMD_SERVICE:${PN} += " \
    pca9557-fan-fault-led-bind.service \
    pca9557-fan-fault-led-unbind.service \
    "

FILES:${PN} += " \
    ${libexecdir}/${PN}/pca9557-fan-fault-led.sh \
    "

do_install:append() {
    install -d ${D}${libexecdir}/${PN}
    install -m 0755 ${UNPACKDIR}/pca9557-fan-fault-led.sh ${D}${libexecdir}/${PN}/

    install -d ${D}${systemd_system_unitdir}
    install -m 0644 ${UNPACKDIR}/pca9557-fan-fault-led-bind.service ${D}${systemd_system_unitdir}/
    install -m 0644 ${UNPACKDIR}/pca9557-fan-fault-led-unbind.service ${D}${systemd_system_unitdir}/
}
