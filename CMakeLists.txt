cmake_minimum_required(VERSION 3.21)
project(cripto LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)
set(CMAKE_AUTORCC ON)
if(NOT CMAKE_BUILD_TYPE)
  set(CMAKE_BUILD_TYPE Release)
endif()

find_package(Qt6 REQUIRED COMPONENTS Core Gui Network Qml Quick QuickControls2 DBus Test)

# Everything but main.cpp, shared by the app and the tests, so each source
# compiles once and a new file in src/ needs no line here.
file(GLOB cripto_sources CONFIGURE_DEPENDS src/*.cpp src/*.h)
list(REMOVE_ITEM cripto_sources ${CMAKE_SOURCE_DIR}/src/main.cpp)
add_library(cripto_core STATIC ${cripto_sources})
target_include_directories(cripto_core PUBLIC src)
target_link_libraries(cripto_core PUBLIC
  Qt6::Core Qt6::Gui Qt6::Network Qt6::Qml Qt6::Quick Qt6::QuickControls2 Qt6::DBus)
target_compile_options(cripto_core PUBLIC -Wall -Wextra)

add_executable(cripto src/main.cpp src/resources.qrc)
target_link_libraries(cripto PRIVATE cripto_core)

# The tests load the real Main.qml, so they carry the resources too.
enable_testing()
add_executable(cripto_tests tests/cripto_tests.cpp src/resources.qrc)
target_link_libraries(cripto_tests PRIVATE cripto_core Qt6::Test)
add_test(NAME cripto_tests COMMAND cripto_tests)
set_tests_properties(cripto_tests PROPERTIES ENVIRONMENT QT_QPA_PLATFORM=offscreen)

# `cmake --install build --prefix ~/.local` puts the app in the launcher
# before it is packaged; a package installs the same files under /usr.
include(GNUInstallDirs)
install(TARGETS cripto RUNTIME DESTINATION ${CMAKE_INSTALL_BINDIR})
install(FILES share/cripto.desktop DESTINATION ${CMAKE_INSTALL_DATADIR}/applications)
install(FILES share/cripto.svg DESTINATION ${CMAKE_INSTALL_DATADIR}/icons/hicolor/scalable/apps)
install(FILES LICENSE DESTINATION ${CMAKE_INSTALL_DATADIR}/licenses/cripto)
