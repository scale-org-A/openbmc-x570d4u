SUMMARY = "X570D4U Locator/Identify LED Controller"
DESCRIPTION = "Drives the X570D4U locator LED, which is toggled by a \
hardware latch circuit rather than being directly settable: watches \
input-locatorled-n for state changes and emulates button presses on \
control-locatorbutton-n to change it."
LICENSE = "Apache-2.0"
LIC_FILES_CHKSUM = "file://${COMMON_LICENSE_DIR}/Apache-2.0;md5=89aea4e17d99a7cacdbeed46a0096b10"

DEPENDS += "boost"
DEPENDS += "libgpiod"
DEPENDS += "phosphor-logging"
DEPENDS += "sdbusplus"

SRC_URI = " \
    file://src/main.cpp \
    file://src/locator_led.cpp \
    file://src/locator_led.hpp \
    file://src/meson.build \
    file://phosphor-locator-led.service \
    "

S = "${UNPACKDIR}/src"

inherit meson pkgconfig
inherit obmc-phosphor-systemd

SYSTEMD_SERVICE:${PN} = "phosphor-locator-led.service"

do_install:append() {
    install -d ${D}${systemd_system_unitdir}
    install -m 0644 ${UNPACKDIR}/phosphor-locator-led.service ${D}${systemd_system_unitdir}/
}
