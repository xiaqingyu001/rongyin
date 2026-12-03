#pragma once

namespace rongyin {

enum class PlaybackState {
    stopped,
    playing,
    paused,
};

// Portable control-state prototype. This does not output audio yet.
class AudioEngine {
public:
    void play() noexcept;
    void pause() noexcept;
    void stop() noexcept;
    void setVolume(float value) noexcept;

    [[nodiscard]] PlaybackState state() const noexcept;
    [[nodiscard]] float volume() const noexcept;

private:
    PlaybackState state_{PlaybackState::stopped};
    float volume_{1.0F};
};

}  // namespace rongyin
