# The 64MiB SPI flash (openbmc-flash-layout-64.dtsi) already holds images
# past the 30MiB default limit, so bump it to leave headroom for growth.
EXTRA_OEMESON:append = " -Dhttp-body-limit=64"
