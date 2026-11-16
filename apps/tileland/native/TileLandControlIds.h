#pragma once

// TileLand's control IDs for its native code (runner, Rack module, JUCE plugin): the generated
// ones (from apps/tileland/app.edn), plus the names this code uses for them.
#include "worldofcake/generated/tileland/TileLandControlIdsGenerated.h"

namespace worldofcake::control::tileland
{
    constexpr int kPlayArea = kPlayarea;
    constexpr int kSpeedCount = 3;

    // Speed controls by cursor. Control IDs follow each target's order, so they are listed, not computed.
    constexpr int speedUid(int index)
    {
        return index == 0 ? kRedspeed : (index == 1 ? kGreenspeed : kBluespeed);
    }
} // namespace worldofcake::control::tileland
