#pragma once

// TileLand's snapshot types: what its control runner hands the host's UI thread (Rack module, JUCE
// editor). The shared types (points, commands, events) are in core's WorldOfCakeBridgeTypes.h.
#include "WorldOfCakeBridgeTypes.h"

namespace worldofcake
{
    namespace bridge
    {
        struct TileLandCursorSnapshot
        {
            double x = 0.0;
            double y = 0.0;
            int colour = 0;
            double speed = 0.0;
            // Where the cursor's speed knob is turned to (0..1), from the knob's curve in Haxe.
            double speedPosition = 0.0;
        };

        struct TileLandControlSnapshot
        {
            std::uint64_t generation = 0;
            bool modelReady = false;
            std::uint64_t stateRevision = 0;
            double logicalTime = 0.0;
            /** X/Y pairs for cursors 1..3, normalized to MIDI-style 0..127. */
            std::array<int, 6> values{};
        };

        enum class TileOrientation : std::uint8_t
        {
            A = 1,
            B = 2
        };
        struct TileVisual
        {
            TileOrientation orientation = TileOrientation::A;
            operator int() const noexcept
            {
                return orientation == TileOrientation::A ? 1 : 0;
            }
        };
        struct TileLandVisualSnapshot
        {
            std::uint64_t generation = 0;
            bool modelReady = false;
            std::uint64_t stateRevision = 0;
            double logicalTime = 0.0;
            bool paused = false;
            int rows = 0;
            int cols = 0;
            std::array<TileVisual, 144> tileTypes{};
            std::array<TileLandCursorSnapshot, 3> cursors{};
        };
    } // namespace bridge
} // namespace worldofcake
