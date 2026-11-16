#pragma once

// KDiagram's control IDs for its native code (runner, Rack module, JUCE plugin): the generated
// ones (from apps/kdiagram/app.edn), plus the names this code uses for them.
#include "worldofcake/generated/kdiagram/KDiagramControlIdsGenerated.h"

namespace worldofcake::control::kdiagram
{
    constexpr int kPlayArea = kPlayarea;
    constexpr int kCursorSelect = kSelectcursor;
    constexpr int kScaleSelect = kScaleselect;

    // Speed controls by cursor. Control IDs follow layout order, so they are listed, not computed.
    constexpr int speedUid(int index)
    {
        return index == 0 ? kRedspeed : (index == 1 ? kGreenspeed : kBluespeed);
    }
} // namespace worldofcake::control::kdiagram
