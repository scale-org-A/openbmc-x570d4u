#include "locator_led.hpp"

#include <phosphor-logging/lg2.hpp>

#include <chrono>
#include <stdexcept>
#include <variant>

namespace phosphor
{
namespace led
{

static constexpr auto ledLineName = "input-locatorled-n";
static constexpr auto buttonLineName = "control-locatorbutton-n";
static constexpr auto consumer = "phosphor-locator-led";
static constexpr auto objectPath = "/xyz/openbmc_project/led/physical/locator";
static constexpr auto interfaceName = "xyz.openbmc_project.Led.Physical";

// sdbusplus codegen'd enum properties (e.g. what phosphor-led-manager's
// generated client bindings send/expect) are marshaled on the wire as
// "<interface>.<value>", e.g. "xyz.openbmc_project.Led.Physical.On" - not
// the bare "On". Accept either form on the way in, always publish the
// fully-qualified form on the way out so proper codegen clients can parse
// it too.
static std::string shortState(const std::string& wireValue)
{
    auto pos = wireValue.rfind('.');
    if (pos == std::string::npos)
    {
        return wireValue;
    }
    return wireValue.substr(pos + 1);
}

static std::string wireState(const std::string& state)
{
    return std::string(interfaceName) + "." + state;
}

// The group this LED belongs to (see led-group-config.json). phosphor-
// led-manager only ever writes to physical LEDs, it never reads them back,
// so when our state changes for a reason it doesn't know about (a real
// button press, or someone bypassing the group and writing our State
// property directly) we have to push the correction to it ourselves.
static constexpr auto groupService = "xyz.openbmc_project.LED.GroupManager";
static constexpr auto groupPath =
    "/xyz/openbmc_project/led/groups/enclosure_identify";
static constexpr auto groupInterface = "xyz.openbmc_project.Led.Group";

LocatorLed::LocatorLed(boost::asio::io_context& io,
                       std::shared_ptr<sdbusplus::asio::connection>& conn,
                       sdbusplus::asio::object_server& objectServer) :
    conn(conn), ledEventDescriptor(io), pulseTimer(io)
{
    requestLines();

    currentState = ledLine.get_value() != 0 ? "On" : "Off";

    ledInterface = objectServer.add_interface(objectPath, interfaceName);
    ledInterface->register_property(
        "State", wireState(currentState),
        [this](const std::string& req, std::string& resp) {
            std::string desired = shortState(req);
            if (desired == "Blink")
            {
                // The hardware toggle latch has no concept of blinking;
                // treat a blink request as a request to turn on.
                desired = "On";
            }
            if (desired != "On" && desired != "Off")
            {
                throw std::runtime_error("Invalid locator LED State value");
            }

            if (desired == currentState)
            {
                resp = wireState(currentState);
                return 1;
            }

            // Optimistically report the requested state; the async event
            // handler will correct this if the pulse doesn't land as
            // expected (e.g. a race with a real button press).
            currentState = desired;
            resp = wireState(desired);
            updateGroupAsserted(desired == "On");
            pulseButton();
            return 1;
        });
    ledInterface->initialize();

    scheduleEventHandler();
}

void LocatorLed::requestLines()
{
    ledLine = gpiod::find_line(ledLineName);
    if (!ledLine)
    {
        throw std::runtime_error(
            std::string("Failed to find gpio line ") + ledLineName);
    }

    buttonLine = gpiod::find_line(buttonLineName);
    if (!buttonLine)
    {
        throw std::runtime_error(
            std::string("Failed to find gpio line ") + buttonLineName);
    }

    // Active-low: libgpiod normalizes get_value()/event polarity so that
    // 1/RISING_EDGE means "asserted" (LED on) regardless of the physical
    // electrical level.
    ledLine.request({consumer, gpiod::line_request::EVENT_BOTH_EDGES,
                     gpiod::line_request::FLAG_ACTIVE_LOW});

    // Idle state: input, so the physical button still works normally and
    // so we're not driving anything until a press is emulated.
    buttonLine.request({consumer, gpiod::line_request::DIRECTION_INPUT, {}});

    ledEventDescriptor.assign(ledLine.event_get_fd());

    lg2::info("Locator LED monitoring started on {LED_LINE}, button control "
              "on {BUTTON_LINE}",
              "LED_LINE", ledLineName, "BUTTON_LINE", buttonLineName);
}

void LocatorLed::scheduleEventHandler()
{
    ledEventDescriptor.async_wait(
        boost::asio::posix::stream_descriptor::wait_read,
        [this](const boost::system::error_code& ec) {
            if (ec == boost::asio::error::operation_aborted)
            {
                return;
            }
            if (ec)
            {
                lg2::error("Locator LED event handler error: {ERROR}",
                          "ERROR", ec.message());
                return;
            }
            handleEvent();
        });
}

void LocatorLed::handleEvent()
{
    gpiod::line_event event = ledLine.event_read();
    bool ledOn = (event.event_type == gpiod::line_event::RISING_EDGE);

    lg2::info("Locator LED hardware state changed to {STATE}", "STATE",
              ledOn ? "On" : "Off");
    updateState(ledOn ? "On" : "Off");

    scheduleEventHandler();
}

void LocatorLed::updateState(const std::string& state)
{
    currentState = state;
    ledInterface->set_property("State", wireState(state));
    updateGroupAsserted(state == "On");
}

void LocatorLed::updateGroupAsserted(bool asserted)
{
    conn->async_method_call(
        [asserted](const boost::system::error_code& ec) {
            if (ec)
            {
                lg2::error(
                    "Failed to sync enclosure_identify group Asserted to "
                    "{ASSERTED}: {ERROR}",
                    "ASSERTED", asserted, "ERROR", ec.message());
            }
        },
        groupService, groupPath, "org.freedesktop.DBus.Properties", "Set",
        groupInterface, "Asserted", std::variant<bool>(asserted));
}

void LocatorLed::pulseButton()
{
    lg2::info("Emulating locator button press ({DURATION}ms pulse)",
              "DURATION", pulseDurationMs);

    buttonLine.set_direction_output(0);

    pulseTimer.expires_after(std::chrono::milliseconds(pulseDurationMs));
    pulseTimer.async_wait([this](const boost::system::error_code& ec) {
        if (ec == boost::asio::error::operation_aborted)
        {
            return;
        }
        if (ec)
        {
            lg2::error("Locator button pulse timer error: {ERROR}", "ERROR",
                      ec.message());
        }
        buttonLine.set_direction_input();
    });
}

} // namespace led
} // namespace phosphor
