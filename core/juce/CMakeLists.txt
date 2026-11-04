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
set(WOC_GBLOINK_HXCPP_DIR "" CACHE PATH "Gbloink hxcpp output directory")
set(WOC_GBLOINK_HXCPP_OBJECT_DIR "" CACHE PATH "Directory containing compiled Gbloink hxcpp .obj files")
set(WOC_TIMESLIDER_HXCPP_DIR "" CACHE PATH "TimeSlider hxcpp output directory")
set(WOC_TIMESLIDER_HXCPP_OBJECT_DIR "" CACHE PATH "Directory containing compiled TimeSlider hxcpp .obj files")
set(WOC_GOLDENPOND_HXCPP_DIR "" CACHE PATH "Goldenpond hxcpp output directory")
set(WOC_GOLDENPOND_HXCPP_OBJECT_DIR "" CACHE PATH "Directory containing compiled Goldenpond hxcpp .obj files")
set(WOC_KDIAGRAM_HXCPP_DIR "" CACHE PATH "K-Diagram hxcpp output directory")
set(WOC_KDIAGRAM_HXCPP_OBJECT_DIR "" CACHE PATH "Directory containing compiled K-Diagram hxcpp .obj files")
set(WOC_ZEWP_HXCPP_DIR "" CACHE PATH "Zewp hxcpp output directory")
set(WOC_ZEWP_HXCPP_OBJECT_DIR "" CACHE PATH "Directory containing compiled Zewp hxcpp .obj files")

foreach(required WOC_JUCE_DIR WOC_HXCPP_ROOT)
    if(NOT ${required})
        message(FATAL_ERROR "${required} must be supplied")
    endif()
endforeach()

if(NOT EXISTS "${WOC_JUCE_DIR}/CMakeLists.txt")
    message(FATAL_ERROR "WOC_JUCE_DIR is not a JUCE source checkout: ${WOC_JUCE_DIR}")
endif()

# Each plugin links the hxcpp objects of its own Haxe build; build-windows.ps1 compiles one plugin
# at a time and points its WOC_<APP>_HXCPP_OBJECT_DIR at that configuration's objects. A plugin not
# built yet has none, and fails only if it is itself built.
foreach(app GBLOINK TIMESLIDER GOLDENPOND KDIAGRAM ZEWP)
    set(WOC_${app}_HXCPP_OBJECTS "")
    if(WOC_${app}_HXCPP_OBJECT_DIR)
        file(GLOB_RECURSE WOC_${app}_HXCPP_OBJECTS CONFIGURE_DEPENDS "${WOC_${app}_HXCPP_OBJECT_DIR}/*.obj")
        set_source_files_properties(${WOC_${app}_HXCPP_OBJECTS} PROPERTIES EXTERNAL_OBJECT TRUE GENERATED TRUE)
    endif()
endforeach()

add_subdirectory("${WOC_JUCE_DIR}" "${CMAKE_BINARY_DIR}/JUCE")

juce_add_plugin(WorldOfCakeGbloink
    COMPANY_NAME "GLR"
    BUNDLE_ID "net.glr.worldofcake.gbloink"
    PLUGIN_MANUFACTURER_CODE GlrW
    PLUGIN_CODE Gblk
    FORMATS VST3 Standalone
    PRODUCT_NAME "WorldOfCake Gbloink"
    DESCRIPTION "Experimental MIDI sequencer"
    IS_SYNTH TRUE
    NEEDS_MIDI_INPUT TRUE
    NEEDS_MIDI_OUTPUT TRUE
    IS_MIDI_EFFECT TRUE
    EDITOR_WANTS_KEYBOARD_FOCUS TRUE
    COPY_PLUGIN_AFTER_BUILD FALSE
    NEEDS_WEB_BROWSER FALSE
    NEEDS_CURL FALSE)

set(WOC_ROOT "${CMAKE_CURRENT_SOURCE_DIR}/../..")
target_sources(WorldOfCakeGbloink PRIVATE
    ${WOC_ROOT}/apps/gbloink/juce/PluginProcessor.cpp
    ${WOC_ROOT}/apps/gbloink/juce/PluginProcessor.h
    ${WOC_ROOT}/apps/gbloink/juce/PluginEditor.cpp
    ${WOC_ROOT}/apps/gbloink/juce/PluginEditor.h
    ${WOC_ROOT}/apps/gbloink/juce/GbloinkPlayfield.cpp
    ${WOC_ROOT}/apps/gbloink/juce/GbloinkPlayfield.h
    "${WOC_ROOT}/core/native/ControlThread.cpp"
    "${WOC_ROOT}/apps/gbloink/native/GbloinkControlRunner.cpp"
    ${WOC_GBLOINK_HXCPP_OBJECTS})

target_include_directories(WorldOfCakeGbloink PRIVATE
    common
    gbloink
    "${WOC_ROOT}/core/native"
    "${WOC_ROOT}/generated/juce/native"
    "${WOC_GBLOINK_HXCPP_DIR}/include"
    "${WOC_HXCPP_ROOT}/include")

target_compile_definitions(WorldOfCakeGbloink PUBLIC
    JUCE_WEB_BROWSER=0
    JUCE_USE_CURL=0
    JUCE_VST3_CAN_REPLACE_VST2=0
    JUCE_DISPLAY_SPLASH_SCREEN=0
    HX_WINDOWS
    HXCPP_M64
    HXCPP_VISIT_ALLOCS
    HX_SMART_STRINGS
    HXCPP_API_LEVEL=430)

target_link_libraries(WorldOfCakeGbloink PRIVATE
    juce::juce_audio_utils
    juce::juce_opengl
    PUBLIC
    juce::juce_recommended_config_flags
    juce::juce_recommended_lto_flags
    juce::juce_recommended_warning_flags)

if(WIN32)
    target_link_libraries(WorldOfCakeGbloink PRIVATE ws2_32 winmm)
endif()

juce_add_plugin(WorldOfCakeTimeSliders COMPANY_NAME "GLR" BUNDLE_ID "net.glr.worldofcake.timesliders" PLUGIN_MANUFACTURER_CODE GlrW PLUGIN_CODE TmSl FORMATS VST3 Standalone PRODUCT_NAME "WorldOfCake TimeSliders" DESCRIPTION "Experimental MIDI CC sequencer" IS_SYNTH TRUE NEEDS_MIDI_OUTPUT TRUE IS_MIDI_EFFECT TRUE EDITOR_WANTS_KEYBOARD_FOCUS TRUE COPY_PLUGIN_AFTER_BUILD FALSE)
target_sources(WorldOfCakeTimeSliders PRIVATE ${WOC_ROOT}/apps/timeslider/juce/PluginProcessor.cpp ${WOC_ROOT}/apps/timeslider/juce/PluginProcessor.h ${WOC_ROOT}/apps/timeslider/juce/PluginEditor.cpp ${WOC_ROOT}/apps/timeslider/juce/PluginEditor.h "${WOC_ROOT}/core/native/ControlThread.cpp" "${WOC_ROOT}/apps/timeslider/native/TimeSliderControlRunner.cpp" ${WOC_TIMESLIDER_HXCPP_OBJECTS})
target_include_directories(WorldOfCakeTimeSliders PRIVATE common ${WOC_ROOT}/apps/timeslider/juce "${WOC_ROOT}/core/native" "${WOC_ROOT}/generated/juce/native" "${WOC_ROOT}/core/haxe" "${WOC_TIMESLIDER_HXCPP_DIR}" "${WOC_TIMESLIDER_HXCPP_DIR}/include" "${WOC_HXCPP_ROOT}/include")
target_compile_definitions(WorldOfCakeTimeSliders PUBLIC JUCE_WEB_BROWSER=0 JUCE_USE_CURL=0 JUCE_VST3_CAN_REPLACE_VST2=0 JUCE_DISPLAY_SPLASH_SCREEN=0 HX_WINDOWS HXCPP_M64 HXCPP_VISIT_ALLOCS HX_SMART_STRINGS HXCPP_API_LEVEL=430)
target_link_libraries(WorldOfCakeTimeSliders PRIVATE juce::juce_audio_utils PUBLIC juce::juce_recommended_config_flags juce::juce_recommended_lto_flags juce::juce_recommended_warning_flags)
if(WIN32)
 target_link_libraries(WorldOfCakeTimeSliders PRIVATE ws2_32 winmm)
endif()

juce_add_plugin(WorldOfCakeGoldenpond COMPANY_NAME "GLR" BUNDLE_ID "net.glr.worldofcake.goldenpond" PLUGIN_MANUFACTURER_CODE GlrW PLUGIN_CODE GldP FORMATS VST3 Standalone PRODUCT_NAME "WorldOfCake Goldenpond" DESCRIPTION "Experimental MIDI score sequencer" IS_SYNTH TRUE NEEDS_MIDI_INPUT TRUE NEEDS_MIDI_OUTPUT TRUE IS_MIDI_EFFECT TRUE EDITOR_WANTS_KEYBOARD_FOCUS TRUE COPY_PLUGIN_AFTER_BUILD FALSE)
target_sources(WorldOfCakeGoldenpond PRIVATE ${WOC_ROOT}/apps/goldenpond/juce/PluginProcessor.cpp ${WOC_ROOT}/apps/goldenpond/juce/PluginProcessor.h ${WOC_ROOT}/apps/goldenpond/juce/PluginEditor.cpp ${WOC_ROOT}/apps/goldenpond/juce/PluginEditor.h "${WOC_ROOT}/core/native/ControlThread.cpp" "${WOC_ROOT}/apps/goldenpond/native/GoldenpondControlRunner.cpp" ${WOC_GOLDENPOND_HXCPP_OBJECTS})
target_include_directories(WorldOfCakeGoldenpond PRIVATE common ${WOC_ROOT}/apps/goldenpond/juce "${WOC_ROOT}/core/native" "${WOC_ROOT}/generated/juce/native" "${WOC_ROOT}/core/haxe" "${WOC_GOLDENPOND_HXCPP_DIR}" "${WOC_GOLDENPOND_HXCPP_DIR}/include" "${WOC_HXCPP_ROOT}/include")
target_compile_definitions(WorldOfCakeGoldenpond PUBLIC JUCE_WEB_BROWSER=0 JUCE_USE_CURL=0 JUCE_VST3_CAN_REPLACE_VST2=0 JUCE_DISPLAY_SPLASH_SCREEN=0 HX_WINDOWS HXCPP_M64 HXCPP_VISIT_ALLOCS HX_SMART_STRINGS HXCPP_API_LEVEL=430)
target_link_libraries(WorldOfCakeGoldenpond PRIVATE juce::juce_audio_utils PUBLIC juce::juce_recommended_config_flags juce::juce_recommended_lto_flags juce::juce_recommended_warning_flags)
if(WIN32)
 target_link_libraries(WorldOfCakeGoldenpond PRIVATE ws2_32 winmm)
endif()

juce_add_plugin(WorldOfCakeKDiagram COMPANY_NAME "GLR" BUNDLE_ID "net.glr.worldofcake.kdiagram" PLUGIN_MANUFACTURER_CODE GlrW PLUGIN_CODE KDgm FORMATS VST3 Standalone PRODUCT_NAME "WorldOfCake K-Diagram" DESCRIPTION "Experimental MIDI note and control sequencer" IS_SYNTH TRUE NEEDS_MIDI_INPUT TRUE NEEDS_MIDI_OUTPUT TRUE IS_MIDI_EFFECT TRUE EDITOR_WANTS_KEYBOARD_FOCUS TRUE COPY_PLUGIN_AFTER_BUILD FALSE)
target_sources(WorldOfCakeKDiagram PRIVATE ${WOC_ROOT}/apps/kdiagram/juce/PluginProcessor.cpp ${WOC_ROOT}/apps/kdiagram/juce/PluginProcessor.h ${WOC_ROOT}/apps/kdiagram/juce/PluginEditor.cpp ${WOC_ROOT}/apps/kdiagram/juce/PluginEditor.h "${WOC_ROOT}/core/native/ControlThread.cpp" "${WOC_ROOT}/apps/kdiagram/native/KDiagramControlRunner.cpp" ${WOC_KDIAGRAM_HXCPP_OBJECTS})
target_include_directories(WorldOfCakeKDiagram PRIVATE common ${WOC_ROOT}/apps/kdiagram/juce "${WOC_ROOT}/core/native" "${WOC_ROOT}/generated/juce/native" "${WOC_ROOT}/core/haxe" "${WOC_KDIAGRAM_HXCPP_DIR}" "${WOC_KDIAGRAM_HXCPP_DIR}/include" "${WOC_HXCPP_ROOT}/include")
target_compile_definitions(WorldOfCakeKDiagram PUBLIC JUCE_WEB_BROWSER=0 JUCE_USE_CURL=0 JUCE_VST3_CAN_REPLACE_VST2=0 JUCE_DISPLAY_SPLASH_SCREEN=0 HX_WINDOWS HXCPP_M64 HXCPP_VISIT_ALLOCS HX_SMART_STRINGS HXCPP_API_LEVEL=430)
target_link_libraries(WorldOfCakeKDiagram PRIVATE juce::juce_audio_utils PUBLIC juce::juce_recommended_config_flags juce::juce_recommended_lto_flags juce::juce_recommended_warning_flags)
if(WIN32)
 target_link_libraries(WorldOfCakeKDiagram PRIVATE ws2_32 winmm)
endif()

juce_add_plugin(WorldOfCakeZewp COMPANY_NAME "GLR" BUNDLE_ID "net.glr.worldofcake.zewp" PLUGIN_MANUFACTURER_CODE GlrW PLUGIN_CODE Zewp FORMATS VST3 Standalone PRODUCT_NAME "WorldOfCake Zewp" DESCRIPTION "Experimental MIDI control sequencer" IS_SYNTH TRUE NEEDS_MIDI_OUTPUT TRUE IS_MIDI_EFFECT TRUE EDITOR_WANTS_KEYBOARD_FOCUS TRUE COPY_PLUGIN_AFTER_BUILD FALSE)
target_sources(WorldOfCakeZewp PRIVATE ${WOC_ROOT}/apps/zewp/juce/PluginProcessor.cpp ${WOC_ROOT}/apps/zewp/juce/PluginProcessor.h ${WOC_ROOT}/apps/zewp/juce/PluginEditor.cpp ${WOC_ROOT}/apps/zewp/juce/PluginEditor.h "${WOC_ROOT}/core/native/ControlThread.cpp" "${WOC_ROOT}/apps/zewp/native/ZewpControlRunner.cpp" ${WOC_ZEWP_HXCPP_OBJECTS})
target_include_directories(WorldOfCakeZewp PRIVATE common ${WOC_ROOT}/apps/zewp/juce "${WOC_ROOT}/core/native" "${WOC_ROOT}/generated/juce/native" "${WOC_ROOT}/core/haxe" "${WOC_ZEWP_HXCPP_DIR}" "${WOC_ZEWP_HXCPP_DIR}/include" "${WOC_HXCPP_ROOT}/include")
target_compile_definitions(WorldOfCakeZewp PUBLIC JUCE_WEB_BROWSER=0 JUCE_USE_CURL=0 JUCE_VST3_CAN_REPLACE_VST2=0 JUCE_DISPLAY_SPLASH_SCREEN=0 HX_WINDOWS HXCPP_M64 HXCPP_VISIT_ALLOCS HX_SMART_STRINGS HXCPP_API_LEVEL=430)
target_link_libraries(WorldOfCakeZewp PRIVATE juce::juce_audio_utils PUBLIC juce::juce_recommended_config_flags juce::juce_recommended_lto_flags juce::juce_recommended_warning_flags)
if(WIN32)
 target_link_libraries(WorldOfCakeZewp PRIVATE ws2_32 winmm)
endif()

# Shared native note scheduler used by every host adapter; plain C++, no JUCE.
add_executable(NoteOutputSchedulerTest "${WOC_ROOT}/core/test/native/NoteOutputScheduler_test.cpp")
target_include_directories(NoteOutputSchedulerTest PRIVATE "${WOC_ROOT}/core/native")
target_compile_features(NoteOutputSchedulerTest PRIVATE cxx_std_17)
