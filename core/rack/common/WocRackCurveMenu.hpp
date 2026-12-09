#pragma once

// The curve editor pop-up as a Rack context menu (the `:menu` presentation, docs/POPUPS.md).
// Rack modules don't float panels, so the page's parts become menu items in page order: the
// title a label, the formula a text field (Enter submits it), the message the mistake in the
// last formula (if any), the presets check items. The graph and close box have no menu form.
// Curves drawn by hand are made in the OpenFL, VST and web editors; they arrive here as text.

#include "WorldOfCakeBridgeTypes.h"
#include "WorldOfCakePopupLayout.h"

#include <rack.hpp>

#include <cstring>
#include <functional>
#include <string>
#include <utility>
#include <vector>

namespace worldofcake::rack {

/** What the curve menu shows, from the app's snapshot. */
struct CurveMenuState
{
    std::string title;
    /** The curve playing, and the text last submitted (which may have a mistake). */
    std::string inUse = "x";
    std::string draft = "x";
    std::string error;
    std::vector<bridge::CurvePreset> presets;
};

/** The formula field: Enter submits it and closes the menu. */
struct CurveFormulaField : ::rack::ui::TextField
{
    std::function<void(const std::string&)> submit;

    void onSelectKey(const SelectKeyEvent& e) override
    {
        if (e.action == GLFW_PRESS && (e.key == GLFW_KEY_ENTER || e.key == GLFW_KEY_KP_ENTER)) {
            if (submit)
                submit(text);
            if (auto* overlay = getAncestorOfType<::rack::ui::MenuOverlay>())
                overlay->requestDelete();
            e.consume(this);
            return;
        }
        TextField::onSelectKey(e);
    }
};

/** Opens the curve menu for `page` (a curve editor pop-up); `submit` sends curve text to the model. */
inline void openCurveMenu(const popup::Layout& page, const CurveMenuState& state,
                          std::function<void(const std::string&)> submit)
{
    auto* menu = ::rack::createMenu();
    CurveFormulaField* field = nullptr;
    for (std::size_t i = 0; i < page.partCount; ++i) {
        const char* kind = page.parts[i].kind;
        if (std::strcmp(kind, "popup-title") == 0) {
            menu->addChild(::rack::createMenuLabel(state.title));
        } else if (std::strcmp(kind, "curve-formula") == 0) {
            field = new CurveFormulaField;
            field->submit = submit;
            field->placeholder = "x (straight)";
            field->box.size.x = ::rack::mm2px(60.f);
            field->setText(state.draft);
            menu->addChild(field);
        } else if (std::strcmp(kind, "popup-message") == 0) {
            if (!state.error.empty()) {
                menu->addChild(::rack::createMenuLabel("Still playing the last good curve: " + state.inUse));
                menu->addChild(::rack::createMenuLabel(state.error));
            }
        } else if (std::strcmp(kind, "curve-presets") == 0) {
            menu->addChild(new ::rack::ui::MenuSeparator);
            for (const auto& preset : state.presets) {
                const std::string text = preset.text, inUse = state.inUse;
                menu->addChild(::rack::createCheckMenuItem(preset.name, "", [inUse, text] { return inUse == text; },
                                                           [submit, text] { submit(text); }));
            }
            menu->addChild(new ::rack::ui::MenuSeparator);
        }
        // "curve-graph" and "close-box" have no menu form.
    }
    if (field)
        // APP names rack::, which here would mean worldofcake::rack.
        ::rack::contextGet()->event->setSelectedWidget(field);
}

} // namespace worldofcake::rack
