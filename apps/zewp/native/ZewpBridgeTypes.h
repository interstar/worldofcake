#pragma once

// Zewp's snapshot types: what its control runner hands the host's UI thread (Rack module, JUCE
// editor). The shared types (points, commands, events) are in core's WorldOfCakeBridgeTypes.h.
#include "WorldOfCakeBridgeTypes.h"

namespace worldofcake
{
    namespace bridge
    {
        struct ZewpAgentSnapshot
        {
            double x = 0.0, y = 0.0, angle = 0.0, length = 0.0;
            int colour = 0, channel = 1, ccNumber = 0;
        };
        struct ZewpBlockSnapshot
        {
            double x = 0.0, y = 0.0, width = 0.0, height = 0.0;
            int colour = 0;
        };
        struct ZewpControlSnapshot
        {
            std::uint64_t generation = 0;
            bool modelReady = false;
            std::uint64_t stateRevision = 0;
            double logicalTime = 0.0;
            // Six fixed Zewp slots × (X CV, Y CV, gate). Unpopulated slots publish zero.
            std::array<int, 18> values{};
        };
        struct ZewpVisualSnapshot
        {
            std::uint64_t generation = 0;
            bool modelReady = false;
            std::uint64_t stateRevision = 0;
            double logicalTime = 0.0;
            bool paused = false;
            int population = 0;
            double speedMultiplier = 1.0;
            // Where the speed knob is turned to (0..1), from the knob's curve in Haxe.
            double speedPosition = 0.0;
            std::vector<ZewpAgentSnapshot> agents;
            std::vector<ZewpBlockSnapshot> blocks;
        };
    } // namespace bridge
} // namespace worldofcake
