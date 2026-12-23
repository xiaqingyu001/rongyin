#include "rongyin_playlist.h"

#include <utility>

namespace rongyin {

void Playlist::replace(std::vector<Track> tracks) {
    tracks_ = std::move(tracks);
    current_index_ = tracks_.empty() ? std::nullopt : std::optional<std::size_t>{0};
}

void Playlist::append(Track track) {
    tracks_.push_back(std::move(track));
    if (!current_index_) current_index_ = 0;
}

bool Playlist::remove(std::size_t index) {
    if (index >= tracks_.size()) return false;
    tracks_.erase(tracks_.begin() + static_cast<std::ptrdiff_t>(index));
    if (tracks_.empty()) {
        current_index_.reset();
    } else if (!current_index_) {
        current_index_ = 0;
    } else if (index < *current_index_) {
        --(*current_index_);
    } else if (index == *current_index_) {
        if (*current_index_ >= tracks_.size()) *current_index_ = tracks_.size() - 1;
    }
    return true;
}

void Playlist::clear() noexcept {
    tracks_.clear();
    current_index_.reset();
}

const std::vector<Track>& Playlist::tracks() const noexcept { return tracks_; }

std::optional<std::size_t> Playlist::current_index() const noexcept {
    return current_index_;
}

const Track* Playlist::current() const noexcept {
    if (!current_index_ || *current_index_ >= tracks_.size()) return nullptr;
    return &tracks_[*current_index_];
}

RepeatMode Playlist::repeat_mode() const noexcept { return repeat_mode_; }

void Playlist::set_repeat_mode(RepeatMode mode) noexcept { repeat_mode_ = mode; }

bool Playlist::select(std::size_t index) noexcept {
    if (index >= tracks_.size()) return false;
    current_index_ = index;
    return true;
}

bool Playlist::next() noexcept {
    if (!current_index_ || tracks_.empty()) return false;
    if (repeat_mode_ == RepeatMode::one) return true;
    if (*current_index_ + 1 < tracks_.size()) {
        ++(*current_index_);
        return true;
    }
    if (repeat_mode_ == RepeatMode::all) {
        current_index_ = 0;
        return true;
    }
    return false;
}

bool Playlist::previous() noexcept {
    if (!current_index_ || tracks_.empty()) return false;
    if (repeat_mode_ == RepeatMode::one) return true;
    if (*current_index_ > 0) {
        --(*current_index_);
        return true;
    }
    if (repeat_mode_ == RepeatMode::all) {
        current_index_ = tracks_.size() - 1;
        return true;
    }
    return false;
}

}  // namespace rongyin
