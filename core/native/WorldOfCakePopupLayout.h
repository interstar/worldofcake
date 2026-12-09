#pragma once

// A pop-up's layout, as the generator emits it from a Layla page (docs/POPUPS.md): its size and
// its parts, each with a kind and a rectangle relative to the pop-up's top-left corner, in page
// order. No JUCE or Rack dependency: both read it from the app's control metadata.

#include <cstddef>
#include <cstring>

namespace worldofcake::popup {

struct Part
{
    const char* name;
    /** What the part is, e.g. "curve-graph"; widgets find their parts by kind. */
    const char* kind;
    double x, y, width, height;
};

struct Layout
{
    const char* name;
    /** Which pop-up widget implements it, e.g. "curve-editor". */
    const char* kind;
    /** How the target shows it: "popup" (a floating panel) or "menu" (Rack). */
    const char* presentation;
    double width, height;
    const Part* parts;
    std::size_t partCount;

    /** The first part of this kind, or nullptr. */
    const Part* part(const char* partKind) const
    {
        for (std::size_t i = 0; i < partCount; ++i)
            if (std::strcmp(parts[i].kind, partKind) == 0)
                return &parts[i];
        return nullptr;
    }
};

} // namespace worldofcake::popup
