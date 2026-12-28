#!/bin/sh
# locator-led-test.sh
#
# Run this ON THE BMC to characterize the X570D4U's locator/identify LED
# hardware before it gets baked into a permanent daemon.
#
# The LED can't be set directly - it's flipped by a hardware toggle latch
# whenever "control-locatorbutton-n" sees a button press (real or
# emulated). This script:
#   1. Reads "input-locatorled-n" (active-low) to report current LED state.
#   2. Emulates a button press: drives "control-locatorbutton-n" low for
#      a configurable duration, then explicitly releases it back to input
#      (a timed gpioset release alone may leave the pin configured as an
#      output rather than reverting to input, so we force an input
#      request afterwards).
#   3. Re-reads "input-locatorled-n" and reports whether it toggled.
#
# Usage: ./locator-led-test.sh [pulse_ms]
#   pulse_ms defaults to 200 (matching PowerPulseMs elsewhere on this
#   board). Try several values to find the shortest reliable pulse.

PULSE_MS="${1:-200}"

LED_LINE_NAME="input-locatorled-n"
BUTTON_LINE_NAME="control-locatorbutton-n"

LED_LINE=$(gpiofind "$LED_LINE_NAME")
BUTTON_LINE=$(gpiofind "$BUTTON_LINE_NAME")

if [ -z "$LED_LINE" ]; then
    echo "ERROR: could not find gpio line '$LED_LINE_NAME' (gpiofind returned nothing)"
    exit 1
fi
if [ -z "$BUTTON_LINE" ]; then
    echo "ERROR: could not find gpio line '$BUTTON_LINE_NAME' (gpiofind returned nothing)"
    exit 1
fi

read_led() {
    # active-low: raw 0 means asserted (LED on), raw 1 means LED off
    raw=$(gpioget $LED_LINE)
    if [ "$raw" = "0" ]; then
        echo "on (raw=$raw)"
    else
        echo "off (raw=$raw)"
    fi
}

echo "LED line:    $LED_LINE ($LED_LINE_NAME)"
echo "Button line: $BUTTON_LINE ($BUTTON_LINE_NAME)"
echo "Pulse width: ${PULSE_MS}ms"
echo

echo "Current LED state: $(read_led)"

PULSE_USEC=$((PULSE_MS * 1000))

echo "Pulsing $BUTTON_LINE_NAME low for ${PULSE_MS}ms..."
gpioset --mode=time --usec="$PULSE_USEC" $BUTTON_LINE=0

echo "Releasing $BUTTON_LINE_NAME back to input..."
gpioget $BUTTON_LINE > /dev/null

echo "LED state after pulse: $(read_led)"
echo
echo "If the state above didn't change, try a longer pulse:"
echo "  ./locator-led-test.sh 500"
