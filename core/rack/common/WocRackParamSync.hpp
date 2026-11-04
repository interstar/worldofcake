#pragma once

#include <cmath>

namespace worldofcake
{
    namespace rack
    {
        template <typename LastValue, typename SendValue>
        inline void syncControlValue(double value, LastValue& lastValue, double epsilon, int controlId,
                                     const SendValue& sendValue)
        {
            if (std::abs(value - static_cast<double>(lastValue)) > epsilon) {
                sendValue(controlId, value);
                lastValue = static_cast<LastValue>(value);
            }
        }

        /**
            syncControlValue for a knob whose 0..1 Rack position must be converted
            to model units first, e.g. by a generated logarithmic denormalize().

            process() runs once per sample, and that conversion (a mapping-name
            strcmp plus std::pow) is expensive enough to dominate a module's CPU
            meter when done every sample. So compare the raw position first and
            convert only when the knob has moved. The converted value still goes
            through syncControlValue, so the model receives exactly what it would
            without this cache. lastPosition starts outside 0..1 (e.g. -1) so the
            first call always converts.
        */
        template <typename Convert, typename LastValue, typename SendValue>
        inline void syncConvertedControlValue(float position, float& lastPosition, const Convert& convert,
                                              LastValue& lastValue, double epsilon, int controlId,
                                              const SendValue& sendValue)
        {
            if (position == lastPosition)
                return;
            lastPosition = position;
            syncControlValue(convert(position), lastValue, epsilon, controlId, sendValue);
        }

        template <typename LastValue, typename SendValue>
        inline void syncControlValueExact(int value, LastValue& lastValue, int controlId, const SendValue& sendValue)
        {
            if (value != lastValue) {
                sendValue(controlId, value);
                lastValue = static_cast<LastValue>(value);
            }
        }

        template <typename LastValue, typename SendValue>
        inline void syncBoundedControlValueExact(int value, int minimum, int maximum, LastValue& lastValue,
                                                 int controlId, const SendValue& sendValue)
        {
            if (value != lastValue) {
                if (value >= minimum && value <= maximum) {
                    sendValue(controlId, value);
                }
                lastValue = static_cast<LastValue>(value);
            }
        }

        template <typename ReadValue, typename SendValue>
        inline void syncIndexedControlValues(int count, int firstControlId, float* lastValues, double epsilon,
                                             const ReadValue& readValue, const SendValue& sendValue)
        {
            for (int i = 0; i < count; i++) {
                syncControlValue(readValue(i), lastValues[i], epsilon, firstControlId + i, sendValue);
            }
        }
    } // namespace rack
} // namespace worldofcake
