#pragma once

#include <array>
#include <cmath>
#include <cstdint>
#include <stdexcept>
#include <string>
#include <vector>

namespace worldofcake
{
    struct BasePoint
    {
        double x = 0.0;
        double y = 0.0;

        BasePoint() = default;
        BasePoint(double x_, double y_) : x(x_), y(y_)
        {
        }
    };

    struct ScreenPoint : BasePoint
    {
        ScreenPoint() = default;
        ScreenPoint(double x_, double y_) : BasePoint(x_, y_)
        {
        }
    };

    struct PanelPoint : BasePoint
    {
        PanelPoint() = default;
        PanelPoint(double x_, double y_) : BasePoint(x_, y_)
        {
        }
    };

    struct LocalPoint : BasePoint
    {
        LocalPoint() = default;
        LocalPoint(double x_, double y_) : BasePoint(x_, y_)
        {
        }
    };

    class CoordinateMapper
    {
      public:
        CoordinateMapper(BasePoint space1Min, BasePoint space1Max, BasePoint space2Min, BasePoint space2Max)
            : x_(space1Min.x, space1Max.x, space2Min.x, space2Max.x),
              y_(space1Min.y, space1Max.y, space2Min.y, space2Max.y)
        {
        }

        BasePoint forward(double x, double y) const
        {
            return {x_.forward(x), y_.forward(y)};
        }

        BasePoint backward(double x, double y) const
        {
            return {x_.backward(x), y_.backward(y)};
        }

        double lengthForward(double length) const
        {
            return length / x_.space1Range() * x_.space2Range();
        }

        double lengthBackward(double length) const
        {
            return length / x_.space2Range() * x_.space1Range();
        }

      private:
        struct OneDMapper
        {
            double a = 0.0;
            double b = 0.0;
            double c = 0.0;
            double d = 0.0;

            OneDMapper(double a_, double b_, double c_, double d_) : a(a_), b(b_), c(c_), d(d_)
            {
                if (a == b || c == d) {
                    throw std::invalid_argument("CoordinateMapper requires non-zero ranges");
                }
            }

            double forward(double v) const
            {
                return c + (v - a) * (d - c) / (b - a);
            }

            double backward(double v) const
            {
                return a + (v - c) * (b - a) / (d - c);
            }

            double space1Range() const
            {
                return b - a;
            }
            double space2Range() const
            {
                return d - c;
            }
        };

        OneDMapper x_;
        OneDMapper y_;
    };
} // namespace worldofcake

namespace worldofcake
{
    namespace bridge
    {
        enum class CommandKind : std::uint8_t
        {
            playAreaClick,
            setValue,
            playAreaDrag,
            playAreaRelease,
            textSubmitted,
            // Lifecycle commands every sequencer understands; no app control ID needed.
            setPaused,
            setMuted,
            reset
        };

        struct ControlCommand
        {
            CommandKind kind = CommandKind::playAreaClick;
            std::uint64_t sequence = 0;
            int controlId = 0;
            double x = 0.0;
            double y = 0.0;
            double value = 0.0;
            // Fixed-size so ControlCommand remains safe to pass through the SPSC queues.
            char text[256] = {};
        };

        inline ControlCommand lifecycleCommand(CommandKind kind, bool value = true) noexcept
        {
            ControlCommand command;
            command.kind = kind;
            command.value = value ? 1.0 : 0.0;
            return command;
        }
        inline ControlCommand pauseCommand(bool paused) noexcept
        {
            return lifecycleCommand(CommandKind::setPaused, paused);
        }
        inline ControlCommand muteCommand(bool muted) noexcept
        {
            return lifecycleCommand(CommandKind::setMuted, muted);
        }
        inline ControlCommand resetCommand() noexcept
        {
            return lifecycleCommand(CommandKind::reset);
        }

        struct PreparedEvent
        {
            double timestamp = 0.0;
            std::uint64_t transportEpoch = 0;
            int type = -1;
            int channel = 0;
            int data2 = 0;
            int data3 = 0;
        };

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
        };

        /** One lane: value and target from 0 (bottom) to 1 (top). Views place the lane themselves. */
        struct TimeSliderValueSnapshot
        {
            double value = 0.0;
            double target = 0.0;
            bool moving = false;
            int channel = 1;
            int ccNumber = 0;
            std::string label;
        };

        struct TimeSliderControlSnapshot
        {
            std::uint64_t generation = 0;
            bool modelReady = false;
            std::uint64_t stateRevision = 0;
            double logicalTime = 0.0;
            bool paused = false;
            /** One entry per lane; the count is the target's (`:model :lanes`). */
            std::vector<TimeSliderValueSnapshot> sliders;
        };

        struct TileLandCursorSnapshot
        {
            double x = 0.0;
            double y = 0.0;
            int colour = 0;
            double speed = 0.0;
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

        struct KDiagramNodeSnapshot
        {
            int type = 0; // circle=0, triangle=1, square=2, terminus=3; matches NodeType.hx
            double x = 0.0;
            double y = 0.0;
        };
        struct KDiagramArcSnapshot
        {
            int source = -1;
            int destination = -1;
        };
        struct KDiagramCursorSnapshot
        {
            double x = 0.0, y = 0.0, targetX = 0.0, targetY = 0.0;
            double speed = 0.0;
            int colour = 0, channel = 1;
            bool moving = false;
        };
        struct KDiagramVisualSnapshot
        {
            std::uint64_t generation = 0;
            bool modelReady = false;
            std::uint64_t stateRevision = 0;
            double logicalTime = 0.0;
            bool paused = false;
            bool terminusEnabled = true;
            double radius = 0.9;
            int selectedCursor = 0;
            int scaleIndex = 0;
            double noteLength = 0.05;
            std::vector<KDiagramNodeSnapshot> nodes;
            std::vector<KDiagramArcSnapshot> arcs;
            std::array<KDiagramCursorSnapshot, 3> cursors{};
        };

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
            std::vector<ZewpAgentSnapshot> agents;
            std::vector<ZewpBlockSnapshot> blocks;
        };

        struct GalileoPendulumSnapshot
        {
            double x = 0.0, y = 0.0, anchorX = 0.0, anchorY = 0.0;
            int colour = 0xffffff;
        };

        struct GalileoVisualSnapshot
        {
            std::uint64_t generation = 0;
            bool modelReady = false;
            std::uint64_t stateRevision = 0;
            double logicalTime = 0.0;
            bool paused = false;
            bool muted = false;
            int symmetry = 3;
            int pendulumsPerSector = 16;
            double cycleTime = 120.0;
            int baseOscillations = 51;
            double worldSize = 600.0;
            double anchorRadius = 180.0;
            double swingAmplitude = 102.0;
            double bobRadius = 4.8;
            bool showLines = true;
            bool showGuides = true;
            bool showTrails = true;
            std::string colorPalette = "cyan";
            /** symmetry(6) * pendulumsPerSector(24) = 144 maximum bobs. */
            std::array<GalileoPendulumSnapshot, 144> pendulums{};
            int pendulumCount = 0;
        };
    } // namespace bridge
} // namespace worldofcake
