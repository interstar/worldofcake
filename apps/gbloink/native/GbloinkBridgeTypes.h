#pragma once

// Gbloink's snapshot types: what its control runner hands the host's UI thread (Rack module, JUCE
// editor). The shared types (points, commands, events) are in core's WorldOfCakeBridgeTypes.h.
#include "WorldOfCakeBridgeTypes.h"

namespace worldofcake
{
    namespace bridge
    {
        struct BallSnapshot
        {
            double x = 0.0;
            double y = 0.0;
            double radius = 0.0;
            int colour = 0xffffff;
        };

        struct GbloinkBlockSnapshot
        {
            int id = -1;
            double left = 0.0;
            double top = 0.0;
            double right = 0.0;
            double bottom = 0.0;
            int colour = 0x888888;
        };

        struct GbloinkCollisionCue
        {
            int serial = 0;
            double time = 0.0, x = 0.0, y = 0.0;
            int velocity = 0, colour = 0xffffff, kind = 0;
            int blockId = -1;
        };

        struct GbloinkVisualSnapshot
        {
            std::uint64_t generation = 0;
            bool modelReady = false;
            std::uint64_t stateRevision = 0;
            double logicalTime = 0.0;
            std::array<BallSnapshot, 3> balls{};
            std::array<double, 3> ballSpeeds{};
            // Where each speed knob is turned to (0..1), from the knob's curve in Haxe.
            std::array<double, 3> ballSpeedPositions{};
            std::array<int, 3> ballNoteVelocities{{100, 100, 100}};
            std::vector<GbloinkBlockSnapshot> blocks;
            // Bounded cosmetic history. Readers do not consume the musical event queue.
            std::array<GbloinkCollisionCue, 32> collisions{};
            int collisionCount = 0;
            int collisionEpoch = 0;
            double collisionModelTime = 0.0;
            bool paused = false;
            bool muted = false;
            bool edgeNotes = false;
            int scaleIndex = 0;
            double noteLength = 0.05;
            double noteLengthPosition = 0.0;
        };
    } // namespace bridge
} // namespace worldofcake
