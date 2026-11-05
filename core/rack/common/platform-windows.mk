# Windows policy for the shared WorldOfCake Rack build.
WOC_HOST_PLATFORM := windows
RACK_DIR ?= ../../../cache/Rack-SDK-2.6.4-win-x64/Rack-SDK
HXCPP_OBJDIR := mingw64
HXCPP_PLATFORM_FLAGS := -DHX_WINDOWS -DHXCPP_M64
# HXCPP_NO_CPP11: hxcpp 4.3.2's MinGW toolchain pairs -std=c++11 with -U__STRICT_ANSI__, which
# GCC 16's libstdc++ rejects. Without it GCC uses its default GNU dialect, as hxcpp does on Linux.
HAXE_PLATFORM_FLAGS := -D HXCPP_MINGW -D HXCPP_NO_CPP11

# Rack already requests a static C++ runtime. Keep libgcc and winpthread static
# as well so the plugin can load without MSYS2 runtime DLLs beside Rack.exe.
WOC_POST_DEP_LDFLAGS := -static-libgcc -Wl,--whole-archive -Wl,/mingw64/lib/libwinpthread.a -Wl,--no-whole-archive
