#include "rongyin_audio_engine.h"

#include <cassert>

int main() {
    rongyin::AudioEngine engine;
    assert(engine.state() == rongyin::PlaybackState::stopped);
    engine.play();
    assert(engine.state() == rongyin::PlaybackState::playing);
    engine.pause();
    assert(engine.state() == rongyin::PlaybackState::paused);
    engine.stop();
    assert(engine.state() == rongyin::PlaybackState::stopped);
    engine.setVolume(1.5F);
    assert(engine.volume() == 1.0F);
    engine.setVolume(-0.5F);
    assert(engine.volume() == 0.0F);
    return 0;
}
