#pragma once

// Gbloink's control IDs for its native code (runner, Rack module, JUCE plugin): the generated
// ones (from apps/gbloink/app.edn), plus the names this code uses for them.
#include "worldofcake/generated/gbloink/GbloinkControlIdsGenerated.h"

namespace worldofcake::control::gbloink
{
    constexpr int kPlayArea = kPlayarea;
    constexpr int kScaleSelect = kScaleselect;

    // Per-ball controls by ball index. Control IDs follow layout order, so they are listed, not computed.
    constexpr int speedUid(int index)
    {
        return index == 0 ? kRedspeed : (index == 1 ? kGreenspeed : kBluespeed);
    }

    constexpr int noteVelocityUid(int index)
    {
        return index == 0 ? kRedvelocity : (index == 1 ? kGreenvelocity : kBluevelocity);
    }
} // namespace worldofcake::control::gbloink
