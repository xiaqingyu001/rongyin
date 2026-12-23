#pragma once

#include <cstddef>
#include <cstdint>
#include <optional>
#include <string>
#include <vector>

namespace rongyin {

struct Track {
    std::string id;
    std::string title;
    std::string artist;
    std::string uri;
    std::int64_t duration_ms{0};
};

enum class RepeatMode {
    off,
    all,
    one,
};

// Platform-independent playback queue state. This class manages metadata and
// navigation only; decoding, audio output, persistence and system media
// controls remain the responsibility of each platform audio adapter.
class Playlist {
public:
    void replace(std::vector<Track> tracks);
    void append(Track track);
    bool remove(std::size_t index);
    void clear() noexcept;

    [[nodiscard]] const std::vector<Track>& tracks() const noexcept;
    [[nodiscard]] std::optional<std::size_t> current_index() const noexcept;
    [[nodiscard]] const Track* current() const noexcept;
    [[nodiscard]] RepeatMode repeat_mode() const noexcept;

    void set_repeat_mode(RepeatMode mode) noexcept;
    bool select(std::size_t index) noexcept;
    bool next() noexcept;
    bool previous() noexcept;

private:
    std::vector<Track> tracks_;
    std::optional<std::size_t> current_index_;
    RepeatMode repeat_mode_{RepeatMode::off};
};

}  // namespace rongyin
