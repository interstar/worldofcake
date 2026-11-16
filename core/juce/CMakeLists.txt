cmake_minimum_required(VERSION 3.22)
project(WorldOfCakePlugins VERSION 0.1.1 LANGUAGES C CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)
# hxcpp 4.3.2 emits /MT objects for both optimized and debug-symbol builds.
# Every JUCE wrapper target must use the same CRT ABI.
set(CMAKE_MSVC_RUNTIME_LIBRARY "MultiThreaded")

set(WOC_JUCE_DIR "" CACHE PATH "Path to a JUCE source checkout")
set(WOC_HXCPP_ROOT "" CACHE PATH "Path to the installed hxcpp library")
option(WOC_INCUBATING "Also add the plugins of incubating apps" OFF)

foreach(required WOC_JUCE_DIR WOC_HXCPP_ROOT)
    if(NOT ${required})
        message(FATAL_ERROR "${required} must be supplied")
    endif()
endforeach()

if(NOT EXISTS "${WOC_JUCE_DIR}/CMakeLists.txt")
    message(FATAL_ERROR "WOC_JUCE_DIR is not a JUCE source checkout: ${WOC_JUCE_DIR}")
endif()

set(WOC_ROOT "${CMAKE_CURRENT_SOURCE_DIR}/../..")
# The apps with a JUCE target, from their manifests (apps/<app>/manifest.edn).
set(WOC_APPS_CMAKE "${WOC_ROOT}/generated/apps/apps.cmake")
if(NOT EXISTS "${WOC_APPS_CMAKE}")
    message(FATAL_ERROR "Missing ${WOC_APPS_CMAKE}: run generate.ps1 (or generate.sh) first")
endif()
include("${WOC_APPS_CMAKE}")

add_subdirectory("${WOC_JUCE_DIR}" "${CMAKE_BINARY_DIR}/JUCE")

# What every World of Cake plugin has, for the plugin target TARGET of app APP: the shared control
# thread, the app's hxcpp build (WOC_<APP>_HXCPP_DIR and _OBJECT_DIR), the include paths, the hxcpp
# definitions and the JUCE libraries. An app's juce/plugin.cmake calls juce_add_plugin, adds its
# own sources, then calls this.
function(woc_juce_plugin TARGET APP)
    string(TOUPPER "${APP}" app_upper)
    set(hxcpp_dir "${WOC_${app_upper}_HXCPP_DIR}")
    set(object_dir "${WOC_${app_upper}_HXCPP_OBJECT_DIR}")
    # Each plugin links the hxcpp objects of its own Haxe build; build-windows.ps1 compiles one
    # plugin at a time and points its WOC_<APP>_HXCPP_OBJECT_DIR at that configuration's objects.
    # A plugin not built yet has none, and fails only if it is itself built.
    set(objects "")
    if(object_dir)
        file(GLOB_RECURSE objects CONFIGURE_DEPENDS "${object_dir}/*.obj")
        set_source_files_properties(${objects} PROPERTIES EXTERNAL_OBJECT TRUE GENERATED TRUE)
    endif()
    target_sources(${TARGET} PRIVATE "${WOC_ROOT}/core/native/ControlThread.cpp" ${objects})
    target_include_directories(${TARGET} PRIVATE
        "${WOC_ROOT}/core/juce/common"
        "${WOC_ROOT}/apps/${APP}/juce"
        "${WOC_ROOT}/apps/${APP}/native"
        "${WOC_ROOT}/core/native"
        "${WOC_ROOT}/generated/juce/native"
        "${WOC_ROOT}/core/haxe"
        "${hxcpp_dir}"
        "${hxcpp_dir}/include"
        "${WOC_HXCPP_ROOT}/include")
    target_compile_definitions(${TARGET} PUBLIC
        JUCE_WEB_BROWSER=0
        JUCE_USE_CURL=0
        JUCE_VST3_CAN_REPLACE_VST2=0
        JUCE_DISPLAY_SPLASH_SCREEN=0
        HX_WINDOWS
        HXCPP_M64
        HXCPP_VISIT_ALLOCS
        HX_SMART_STRINGS
        HXCPP_API_LEVEL=430)
    target_link_libraries(${TARGET} PRIVATE
        juce::juce_audio_utils
        PUBLIC
        juce::juce_recommended_config_flags
        juce::juce_recommended_lto_flags
        juce::juce_recommended_warning_flags)
    if(WIN32)
        target_link_libraries(${TARGET} PRIVATE ws2_32 winmm)
    endif()
endfunction()

# One plugin per app, from the app's own juce/plugin.cmake. Incubating apps only with WOC_INCUBATING.
foreach(app ${WOC_JUCE_APPS})
    string(TOUPPER "${app}" app_upper)
    set(WOC_${app_upper}_HXCPP_DIR "" CACHE PATH "${app} hxcpp output directory")
    set(WOC_${app_upper}_HXCPP_OBJECT_DIR "" CACHE PATH "Directory containing compiled ${app} hxcpp .obj files")
    if(WOC_JUCE_STATUS_${app} STREQUAL "incubating" AND NOT WOC_INCUBATING)
        continue()
    endif()
    set(WOC_APP "${app}")
    set(WOC_APP_DIR "${WOC_ROOT}/apps/${app}")
    include("${WOC_APP_DIR}/juce/plugin.cmake")
    if(NOT TARGET WorldOfCake${WOC_JUCE_PLUGIN_${app}})
        message(FATAL_ERROR "apps/${app}/juce/plugin.cmake must add the target WorldOfCake${WOC_JUCE_PLUGIN_${app}} (its manifest's :juce :plugin)")
    endif()
endforeach()

# Shared native note scheduler used by every host adapter; plain C++, no JUCE.
add_executable(NoteOutputSchedulerTest "${WOC_ROOT}/core/test/native/NoteOutputScheduler_test.cpp")
target_include_directories(NoteOutputSchedulerTest PRIVATE "${WOC_ROOT}/core/native")
target_compile_features(NoteOutputSchedulerTest PRIVATE cxx_std_17)
