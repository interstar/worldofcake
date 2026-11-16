#pragma once

// Zewp's control IDs for its native code (runner, Rack module, JUCE plugin): the generated
// ones (from apps/zewp/app.edn), plus the names this code uses for them.
#include "worldofcake/generated/zewp/ZewpControlIdsGenerated.h"

namespace worldofcake::control::zewp
{
    constexpr int kPlayArea = kPlayarea;
} // namespace worldofcake::control::zewp
