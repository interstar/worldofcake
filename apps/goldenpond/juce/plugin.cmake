# The goldenpond JUCE plugin. Added by core/juce/CMakeLists.txt (WOC_APP_DIR is this app's folder);
# woc_juce_plugin adds what every World of Cake plugin shares.
juce_add_plugin(WorldOfCakeGoldenpond
    COMPANY_NAME "GLR"
    BUNDLE_ID "net.glr.worldofcake.goldenpond"
    PLUGIN_MANUFACTURER_CODE GlrW
    PLUGIN_CODE GldP
    FORMATS VST3 Standalone
    PRODUCT_NAME "WorldOfCake Goldenpond"
    DESCRIPTION "Experimental MIDI score sequencer"
    IS_SYNTH TRUE
    NEEDS_MIDI_INPUT TRUE
    NEEDS_MIDI_OUTPUT TRUE
    IS_MIDI_EFFECT TRUE
    EDITOR_WANTS_KEYBOARD_FOCUS TRUE
    COPY_PLUGIN_AFTER_BUILD FALSE)

target_sources(WorldOfCakeGoldenpond PRIVATE
    "${WOC_APP_DIR}/juce/PluginProcessor.cpp"
    "${WOC_APP_DIR}/juce/PluginProcessor.h"
    "${WOC_APP_DIR}/juce/PluginEditor.cpp"
    "${WOC_APP_DIR}/juce/PluginEditor.h"
    "${WOC_APP_DIR}/native/GoldenpondControlRunner.cpp")

woc_juce_plugin(WorldOfCakeGoldenpond goldenpond)
