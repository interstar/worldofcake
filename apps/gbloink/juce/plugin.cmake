# The gbloink JUCE plugin. Added by core/juce/CMakeLists.txt (WOC_APP_DIR is this app's folder);
# woc_juce_plugin adds what every World of Cake plugin shares.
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

target_sources(WorldOfCakeGbloink PRIVATE
    "${WOC_APP_DIR}/juce/PluginProcessor.cpp"
    "${WOC_APP_DIR}/juce/PluginProcessor.h"
    "${WOC_APP_DIR}/juce/PluginEditor.cpp"
    "${WOC_APP_DIR}/juce/PluginEditor.h"
    "${WOC_APP_DIR}/native/GbloinkControlRunner.cpp")

woc_juce_plugin(WorldOfCakeGbloink gbloink)

# Gbloink's own: the OpenGL playfield.
target_sources(WorldOfCakeGbloink PRIVATE
    "${WOC_APP_DIR}/juce/GbloinkPlayfield.cpp"
    "${WOC_APP_DIR}/juce/GbloinkPlayfield.h")
target_link_libraries(WorldOfCakeGbloink PRIVATE juce::juce_opengl)
