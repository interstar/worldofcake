#pragma once

// Goldenpond's snapshot types: what its control runner hands the host's UI thread (Rack module, JUCE
// editor). The shared types (points, commands, events) are in core's WorldOfCakeBridgeTypes.h.
#include "WorldOfCakeBridgeTypes.h"

namespace worldofcake
{
    namespace bridge
    {
        struct GoldenpondNoteSnapshot
        {
            int partId = 0;
            int pitch = 0;
            int velocity = 100;
            double startTick = 0.0;
            double durationTicks = 0.0;
        };

        struct GoldenpondVisualSnapshot
        {
            std::uint64_t generation = 0;
            bool modelReady = false;
            bool compileError = false;
            std::uint64_t stateRevision = 0;
            double logicalTime = 0.0;
            double positionTicks = 0.0;
            double loopLengthTicks = 1.0;
            double bpm = 120.0;
            std::array<int, 4> octaves{};
            std::array<int, 4> velocities{{100, 100, 100, 100}};
        bool paused = false;
        bool muted = false;
        std::string chordInput;
        std::array<std::string, 4> rhythmInputs;
        std::vector<GoldenpondNoteSnapshot> notes;
        };
    } // namespace bridge
} // namespace worldofcake
