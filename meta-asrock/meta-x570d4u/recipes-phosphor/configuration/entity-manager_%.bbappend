FILESEXTRAPATHS:prepend := "${THISDIR}/${PN}:"

SRC_URI += " \
    file://x570d4u.json \
    file://x570d4u-2l2t.json \
    "

do_install:append() {
    install -d ${D}${datadir}/entity-manager/configurations/asrock
    install -m 0644 ${UNPACKDIR}/x570d4u.json ${D}${datadir}/entity-manager/configurations/asrock/
    install -m 0644 ${UNPACKDIR}/x570d4u-2l2t.json ${D}${datadir}/entity-manager/configurations/asrock/
}
