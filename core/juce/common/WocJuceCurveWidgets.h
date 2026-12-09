#pragma once

// Curve controls for JUCE editors: a button showing a curve, and the curve editor it opens in a
// callout. The curve lives in the Haxe model; these show what the snapshot says (the curve
// sampled, its text, any mistake) and send changes as curve text. They match the OpenFL
// CurveButton and CurveEditor, except that points are drawn by hand only in the Haxe editors.
// The editor's layout is its pop-up page (docs/POPUPS.md), generated as a popup::Layout.

#include "WocJuceEditorSupport.h"
#include "WorldOfCakeBridgeTypes.h"
#include "WorldOfCakePopupLayout.h"

#include <algorithm>
#include <cmath>
#include <functional>
#include <limits>
#include <memory>
#include <string>
#include <utility>
#include <vector>

#include <juce_gui_basics/juce_gui_basics.h>

namespace worldofcake::jucehost {

/** What a curve control shows, from a snapshot. */
struct CurveView
{
    bridge::CurveSamples samples{};
    /** The text in use, the text last submitted, and what is wrong with it ("" when nothing). */
    std::string text = "x";
    std::string draft = "x";
    std::string error;
    /** Where the curve's input is now (0..1); NaN when there is none. */
    double input = std::numeric_limits<double>::quiet_NaN();
};

namespace curvechrome {
inline const juce::Colour error{0xffc0392b};
inline const juce::Colour graph{0xff13161c};
inline const juce::Colour grid{0xff2a2f38};
}

/** The curve's value at x (0..1), read from the samples by straight lines between them. */
inline float curveAt(const bridge::CurveSamples& s, double x)
{
    const double at = juce::jlimit(0.0, 1.0, x) * static_cast<double>(s.size() - 1);
    const auto i = static_cast<std::size_t>(std::floor(at));
    if (i + 1 >= s.size())
        return s.back();
    const float t = static_cast<float>(at - static_cast<double>(i));
    return s[i] + (s[i + 1] - s[i]) * t;
}

/** Draws sampled curve `s` (0..1 both ways) into `box`. */
inline void drawCurve(juce::Graphics& g, const bridge::CurveSamples& s, juce::Rectangle<float> box, juce::Colour colour,
                      float thickness)
{
    juce::Path path;
    for (std::size_t j = 0; j < s.size(); ++j) {
        const float x = box.getX() + box.getWidth() * static_cast<float>(j) / static_cast<float>(s.size() - 1);
        const float y = box.getY() + box.getHeight() * (1.0f - s[j]);
        if (j == 0)
            path.startNewSubPath(x, y);
        else
            path.lineTo(x, y);
    }
    g.setColour(colour);
    g.strokePath(path, juce::PathStrokeType(thickness));
}

/** A button showing a small picture of a curve (as OpenFL's CurveButton); a red dot marks a mistake in the last text. */
class CurveButton final : public juce::Button
{
  public:
    CurveButton() : juce::Button("Curve") {}

    void setCurveColour(juce::Colour colour)
    {
        curveColour = colour;
        repaint();
    }

    void setCurve(const CurveView& next)
    {
        view = next;
        repaint();
    }

    void paintButton(juce::Graphics& g, bool highlighted, bool down) override
    {
        const auto bounds = getLocalBounds().toFloat().reduced(0.5f);
        const bool active = getToggleState();
        g.setColour(down ? chrome::facePressed : (active ? chrome::faceActive : chrome::face));
        g.fillRoundedRectangle(bounds, chrome::corner);
        g.setColour(active || highlighted ? chrome::borderActive : chrome::border);
        g.drawRoundedRectangle(bounds, chrome::corner, 1.0f);
        drawCurve(g, view.samples, getLocalBounds().toFloat().reduced(4.0f), curveColour, 1.5f);
        if (!view.error.empty()) {
            g.setColour(curvechrome::error);
            g.fillEllipse(bounds.getRight() - 9.0f, bounds.getY() + 3.0f, 6.0f, 6.0f);
        }
    }

  private:
    CurveView view;
    juce::Colour curveColour{chrome::text};
};

/**
    The curve editor, shown in a callout: a graph of the curve with the input marked, presets,
    the formula (Return or leaving the field submits it) and a message line. A formula with a
    mistake keeps the last good curve playing; the message says what is wrong. Its parts go where
    its pop-up page puts them; the callout closes on a click outside, so the close box isn't drawn.
*/
class CurveEditorPanel final : public juce::Component
{
  public:
    static constexpr int kMaxText = 255;
    /** Preset rows inside the presets part: at most this tall, with this gap (as CurveEditorModel). */
    static constexpr double kRowHeight = 24, kRowGap = 6;

    /** Sends curve text to the model. Cleared by the owner when it goes away. */
    std::function<void(const juce::String&)> onSubmit;

    CurveEditorPanel(const popup::Layout& page, juce::String titleText, juce::Colour colour,
                     const std::vector<bridge::CurvePreset>& curvePresets)
        : layout(page), title(std::move(titleText)), curveColour(colour), presets(curvePresets)
    {
        formula.setMultiLine(false);
        formula.setFont(juce::FontOptions(juce::Font::getDefaultMonospacedFontName(), 14.0f, juce::Font::plain));
        // Native text commands carry at most this much.
        formula.setInputRestrictions(kMaxText);
        formula.setTextToShowWhenEmpty("x (straight)", chrome::borderActive);
        formula.onReturnKey = [this] { submitFormula(); };
        formula.onFocusLostCallback = [this] { submitFormula(); };
        addAndMakeVisible(formula);

        message.setFont(juce::FontOptions(12.0f));
        message.setJustificationType(juce::Justification::centredLeft);
        addAndMakeVisible(message);

        for (const auto& preset : presets) {
            auto button = std::make_unique<juce::TextButton>(juce::String::fromUTF8(preset.name.c_str()));
            const auto text = juce::String::fromUTF8(preset.text.c_str());
            button->onClick = [this, text] { submit(text); };
            addAndMakeVisible(*button);
            presetButtons.push_back(std::move(button));
        }
        setSize(static_cast<int>(std::lround(layout.width)), static_cast<int>(std::lround(layout.height)));
    }

    ~CurveEditorPanel() override
    {
        formula.onReturnKey = {};
        formula.onFocusLostCallback = {};
    }

    /** The model's curve (each editor tick: the input marker moves). */
    void update(const CurveView& next)
    {
        view = next;
        const auto draft = juce::String::fromUTF8(view.draft.c_str());
        if (!formula.hasKeyboardFocus(true) && formula.getText() != draft)
            formula.setText(draft, juce::dontSendNotification);
        const bool mistake = !view.error.empty();
        message.setText(mistake ? "Still playing the last good curve. " + juce::String::fromUTF8(view.error.c_str())
                                : juce::String("Type a curve in x, or pick a preset. Empty is straight."),
                        juce::dontSendNotification);
        message.setColour(juce::Label::textColourId, mistake ? curvechrome::error : chrome::borderActive);
        formula.setColour(juce::TextEditor::outlineColourId, mistake ? curvechrome::error : chrome::border);
        for (std::size_t i = 0; i < presetButtons.size(); ++i)
            presetButtons[i]->setToggleState(presets[i].text == view.text, juce::dontSendNotification);
        repaint();
    }

    void resized() override
    {
        graph = part("curve-graph");
        titleArea = part("popup-title");
        // Preset rows fill the presets part from the top, shrinking when they don't fit.
        const auto area = part("curve-presets");
        const auto count = static_cast<double>(presetButtons.size());
        if (count > 0) {
            const double row = std::min(kRowHeight, (area.getHeight() - kRowGap * (count - 1)) / count);
            const double gap = count > 1 ? std::min(kRowGap, (area.getHeight() - row * count) / (count - 1)) : 0.0;
            for (std::size_t i = 0; i < presetButtons.size(); ++i)
                presetButtons[i]->setBounds(juce::Rectangle<double>(area.getX(), area.getY() + static_cast<double>(i) * (row + gap),
                                                                    area.getWidth(), row).toNearestInt());
        }
        formula.setBounds(part("curve-formula").toNearestInt());
        // The label's own inset is 4: widen it so its text lines up with the field's.
        message.setBounds(part("popup-message").expanded(4.0f, 0.0f).toNearestInt());
    }

    void paint(juce::Graphics& g) override
    {
        g.fillAll(chrome::face);
        g.setColour(chrome::text);
        g.setFont(juce::FontOptions(14.0f, juce::Font::bold));
        g.drawText(title, titleArea, juce::Justification::centredLeft, true);

        g.setColour(curvechrome::graph);
        g.fillRoundedRectangle(graph, chrome::corner * 0.5f);
        g.setColour(curvechrome::grid);
        for (int i = 1; i < 4; ++i) {
            const float fx = graph.getX() + graph.getWidth() * static_cast<float>(i) / 4.0f;
            const float fy = graph.getY() + graph.getHeight() * static_cast<float>(i) / 4.0f;
            g.drawLine(fx, graph.getY(), fx, graph.getBottom());
            g.drawLine(graph.getX(), fy, graph.getRight(), fy);
        }
        g.drawLine(graph.getX(), graph.getBottom(), graph.getRight(), graph.getY());
        drawCurve(g, view.samples, graph, curveColour, 2.0f);

        // Where the input is now, and what comes out.
        if (std::isfinite(view.input)) {
            const float px = graph.getX() + graph.getWidth() * static_cast<float>(view.input);
            const float py = graph.getY() + graph.getHeight() * (1.0f - curveAt(view.samples, view.input));
            g.setColour(juce::Colours::white.withAlpha(0.35f));
            g.drawLine(px, graph.getBottom(), px, py);
            g.drawLine(graph.getX(), py, px, py);
            g.setColour(juce::Colours::white);
            g.fillEllipse(px - 3.0f, py - 3.0f, 6.0f, 6.0f);
        }
    }

  private:
    /** A part's rectangle (pop-up coordinates); empty when the page has none of that kind. */
    juce::Rectangle<float> part(const char* kind) const
    {
        const auto* p = layout.part(kind);
        return p ? juce::Rectangle<double>(p->x, p->y, p->width, p->height).toFloat() : juce::Rectangle<float>{};
    }

    void submit(const juce::String& text)
    {
        if (onSubmit)
            onSubmit(text);
    }

    void submitFormula()
    {
        if (formula.getText() != juce::String::fromUTF8(view.draft.c_str()))
            submit(formula.getText());
    }

    popup::Layout layout;
    juce::String title;
    juce::Colour curveColour;
    std::vector<bridge::CurvePreset> presets;
    CurveView view;
    CommitTextEditor formula;
    juce::Label message;
    std::vector<std::unique_ptr<juce::TextButton>> presetButtons;
    juce::Rectangle<float> graph, titleArea;
};

} // namespace worldofcake::jucehost
