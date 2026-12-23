#include "rongyin_playlist.h"

#include <cassert>
#include <vector>

using rongyin::Playlist;
using rongyin::RepeatMode;
using rongyin::Track;

int main() {
    Playlist queue;
    assert(queue.current() == nullptr);
    assert(!queue.next());

    queue.replace({
        {"a", "A", "Artist", "file:///a.mp3", 120000},
        {"b", "B", "Artist", "file:///b.mp3", 180000},
        {"c", "C", "Artist", "file:///c.mp3", 90000},
    });
    assert(queue.tracks().size() == 3);
    assert(queue.current() && queue.current()->id == "a");
    assert(queue.next() && queue.current()->id == "b");
    assert(queue.previous() && queue.current()->id == "a");
    assert(!queue.previous());

    queue.set_repeat_mode(RepeatMode::all);
    assert(queue.previous() && queue.current()->id == "c");
    assert(queue.next() && queue.current()->id == "a");

    queue.set_repeat_mode(RepeatMode::one);
    assert(queue.next() && queue.current()->id == "a");
    assert(queue.select(2) && queue.current()->id == "c");

    assert(queue.remove(0));
    assert(queue.current() && queue.current()->id == "c");
    assert(!queue.remove(99));
    assert(queue.remove(1));
    assert(queue.current() && queue.current()->id == "c");
    assert(queue.remove(0));
    assert(queue.current() == nullptr);

    queue.append({"d", "D", "Artist", "file:///d.mp3", 60000});
    assert(queue.current() && queue.current()->id == "d");
    queue.clear();
    assert(queue.tracks().empty() && queue.current() == nullptr);
}
