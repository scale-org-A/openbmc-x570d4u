SUMMARY = "Persist FRU EEPROM MAC addresses into U-Boot environment"
DESCRIPTION = "U-Boot on this board can't read a MAC address from the FRU \
EEPROM itself and falls back to a new random MAC every boot; the kernel's \
nvmem-cells-based MAC read for the same EEPROM also silently fails to \
apply, so /sys/class/net/*/address can't be trusted either - it just \
reflects whatever U-Boot last wrote to the MAC chip's hardware registers. \
This reads the real MAC addresses directly from the FRU EEPROM and \
persists them into U-Boot's environment via fw_setenv, so U-Boot's env \
var (which takes precedence over its random-MAC fallback) is set on the \
next boot. Once U-Boot has the real value, the kernel picks it up too, \
via the same chip-register fallback path."
LICENSE = "Apache-2.0"
LIC_FILES_CHKSUM = "file://${COMMON_LICENSE_DIR}/Apache-2.0;md5=89aea4e17d99a7cacdbeed46a0096b10"

SRC_URI = " \
    file://uboot-mac-env.sh \
    file://uboot-mac-env.service \
    "

S = "${UNPACKDIR}"

RDEPENDS:${PN} = "u-boot-fw-utils"

inherit obmc-phosphor-systemd

SYSTEMD_SERVICE:${PN} = "uboot-mac-env.service"

do_install() {
    install -d ${D}${libexecdir}/uboot-mac-env
    install -m 0755 ${UNPACKDIR}/uboot-mac-env.sh ${D}${libexecdir}/uboot-mac-env/

    install -d ${D}${systemd_system_unitdir}
    install -m 0644 ${UNPACKDIR}/uboot-mac-env.service ${D}${systemd_system_unitdir}/
}
