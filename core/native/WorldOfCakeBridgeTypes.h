#pragma once

#include <array>
#include <cmath>
#include <cstddef>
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
        /** Points sampled along a curve (worldofcake.curve.Curve), x = 0 .. 1, for hosts to draw it. */
        constexpr std::size_t kCurveSamples = 65;
        using CurveSamples = std::array<float, kCurveSamples>;

        /** A ready-made curve the curve editors offer (worldofcake.curve.CurveEditorModel.PRESETS). */
        struct CurvePreset
        {
            std::string name;
            std::string text;
        };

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
            reset,
            // A curved knob's raw position (0..1, in `value`); the harness's KnobScale makes it a value.
            setKnobPosition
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
        /**
            A curved knob's position (0..1). Hosts send positions for knobs whose metadata says
            `curved`; the Haxe harness maps them to values, so no curve maths lives in C++.
        */
        inline ControlCommand knobPositionCommand(int controlId, double position) noexcept
        {
            ControlCommand command;
            command.kind = CommandKind::setKnobPosition;
            command.controlId = controlId;
            command.value = position;
            return command;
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
    } // namespace bridge
} // namespace worldofcake
