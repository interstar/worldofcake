# The kdiagram JUCE plugin. Added by core/juce/CMakeLists.txt (WOC_APP_DIR is this app's folder);
# woc_juce_plugin adds what every World of Cake plugin shares.
juce_add_plugin(WorldOfCakeKDiagram
    COMPANY_NAME "GLR"
    BUNDLE_ID "net.glr.worldofcake.kdiagram"
    PLUGIN_MANUFACTURER_CODE GlrW
    PLUGIN_CODE KDgm
    FORMATS VST3 Standalone
    PRODUCT_NAME "WorldOfCake K-Diagram"
    DESCRIPTION "Experimental MIDI note and control sequencer"
    IS_SYNTH TRUE
    NEEDS_MIDI_INPUT TRUE
    NEEDS_MIDI_OUTPUT TRUE
    IS_MIDI_EFFECT TRUE
    EDITOR_WANTS_KEYBOARD_FOCUS TRUE
    COPY_PLUGIN_AFTER_BUILD FALSE)

target_sources(WorldOfCakeKDiagram PRIVATE
    "${WOC_APP_DIR}/juce/PluginProcessor.cpp"
    "${WOC_APP_DIR}/juce/PluginProcessor.h"
    "${WOC_APP_DIR}/juce/PluginEditor.cpp"
    "${WOC_APP_DIR}/juce/PluginEditor.h"
    "${WOC_APP_DIR}/native/KDiagramControlRunner.cpp")

woc_juce_plugin(WorldOfCakeKDiagram kdiagram)
