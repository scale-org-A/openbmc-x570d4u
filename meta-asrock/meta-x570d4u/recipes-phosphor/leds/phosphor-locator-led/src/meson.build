project('phosphor-locator-led', 'cpp',
    version: '1.0',
    default_options: [
        'cpp_std=c++23',
        'warning_level=3',
        'werror=true',
    ])

boost_args = ['-DBOOST_ASIO_DISABLE_THREADS', '-DBOOST_ALL_NO_LIB']

deps = [
    dependency('libgpiodcxx'),
    dependency('phosphor-logging'),
    dependency('sdbusplus'),
    dependency('boost'),
]

executable(
    'phosphor-locator-led',
    'locator_led.cpp',
    'main.cpp',
    dependencies: deps,
    cpp_args: boost_args,
    implicit_include_directories: false,
    install: true,
)
