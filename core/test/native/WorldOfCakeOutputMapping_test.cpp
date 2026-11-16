// Built with -I core/native (see docs/BUILD_INSTRUCTIONS.md). Each app tests its own generated
// control metadata: apps/<app>/test/native/*ControlMetadata_test.cpp.
#include "WorldOfCakeOutputMapping.h"

#include <cassert>
#include <cmath>

int main()
{
    assert(worldofcake::output::normalizedToMidi7(-1.0) == 0);
    assert(worldofcake::output::normalizedToMidi7(1.0) == 127);
    assert(std::abs(worldofcake::output::normalizedToUnipolar10V(0.5) - 5.0) < 1e-12);
    assert(std::abs(worldofcake::output::normalizedToBipolar5V(0.5)) < 1e-12);
    assert(std::abs(worldofcake::output::midiNoteToOneVoltPerOctave(72) - 1.0) < 1e-12);
    assert(worldofcake::output::gate10V(true) == 10.0);
}
