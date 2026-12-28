#pragma once

#include <gpiod.hpp>

#include <boost/asio/io_context.hpp>
#include <boost/asio/posix/stream_descriptor.hpp>
#include <boost/asio/steady_timer.hpp>
#include <sdbusplus/asio/connection.hpp>
#include <sdbusplus/asio/object_server.hpp>

#include <string>

namespace phosphor
{
namespace led
{

/**
 * @class LocatorLed
 * @brief Drives the X570D4U locator/identify LED.
 *
 * The LED can't be set directly - a hardware toggle latch flips it whenever
 * "control-locatorbutton-n" sees a button press, real or emulated. This
 * class watches "input-locatorled-n" for hardware state changes (covering
 * both a human pressing the real button and our own emulated presses) and,
 * on a State property write that differs from the current state, emulates a
 * press by briefly driving "control-locatorbutton-n" low.
 */
class LocatorLed
{
  public:
    LocatorLed(boost::asio::io_context& io,
               std::shared_ptr<sdbusplus::asio::connection>& conn,
               sdbusplus::asio::object_server& objectServer);

  private:
    // Confirmed reliable down to 1ms pulses on real hardware; 5ms used
    // here for margin.
    static constexpr int pulseDurationMs = 5;

    std::shared_ptr<sdbusplus::asio::connection> conn;
    gpiod::line ledLine;
    gpiod::line buttonLine;
    boost::asio::posix::stream_descriptor ledEventDescriptor;
    boost::asio::steady_timer pulseTimer;
    std::shared_ptr<sdbusplus::asio::dbus_interface> ledInterface;
    std::string currentState;

    void requestLines();
    void scheduleEventHandler();
    void handleEvent();
    void updateState(const std::string& state);
    void pulseButton();
    void updateGroupAsserted(bool asserted);
};

} // namespace led
} // namespace phosphor
