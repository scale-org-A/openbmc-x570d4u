#include "locator_led.hpp"

#include <boost/asio/io_context.hpp>
#include <sdbusplus/asio/connection.hpp>
#include <sdbusplus/asio/object_server.hpp>

static constexpr auto busName = "xyz.openbmc_project.LED.Controller.Locator";

int main()
{
    boost::asio::io_context io;
    auto conn = std::make_shared<sdbusplus::asio::connection>(io);
    conn->request_name(busName);

    sdbusplus::asio::object_server objectServer(conn);

    phosphor::led::LocatorLed locatorLed(io, conn, objectServer);

    io.run();

    return 0;
}
