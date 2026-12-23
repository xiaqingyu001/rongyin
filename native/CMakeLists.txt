cmake_minimum_required(VERSION 3.16)
project(rongyin_native LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)

add_library(rongyin_audio_engine\n    src/rongyin_audio_engine.cpp\n    src/rongyin_playlist.cpp\n)
target_include_directories(rongyin_audio_engine PUBLIC include)

add_executable(rongyin_audio_engine_smoke tests/audio_engine_smoke.cpp)
target_link_libraries(rongyin_audio_engine_smoke PRIVATE rongyin_audio_engine)

enable_testing()
add_test(NAME audio_engine_smoke COMMAND rongyin_audio_engine_smoke)

add_executable(rongyin_playlist_test tests/playlist_test.cpp)
target_link_libraries(rongyin_playlist_test PRIVATE rongyin_audio_engine)
add_test(NAME playlist_test COMMAND rongyin_playlist_test)
