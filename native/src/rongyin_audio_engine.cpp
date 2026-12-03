#include "rongyin_audio_engine.h"

#include <algorithm>

namespace rongyin {

void AudioEngine::play() noexcept { state_ = PlaybackState::playing; }
void AudioEngine::pause() noexcept {
    if (state_ == PlaybackState::playing) state_ = PlaybackState::paused;
}
void AudioEngine::stop() noexcept { state_ = PlaybackState::stopped; }
void AudioEngine::setVolume(float value) noexcept {
    volume_ = std::clamp(value, 0.0F, 1.0F);
}
PlaybackState AudioEngine::state() const noexcept { return state_; }
float AudioEngine::volume() const noexcept { return volume_; }

}  // namespace rongyin
