cmake_minimum_required(VERSION 3.16)
project(rongyin_native)

# Reuse the portable C++ control-state core from the repository root.
# This core currently models playback state and volume; it does not output audio.
add_library(rongyin_native SHARED
    napi_init.cpp
    ../../../../native/src/rongyin_audio_engine.cpp
)

target_include_directories(rongyin_native PRIVATE
    ../../../../native/include
)

target_compile_features(rongyin_native PRIVATE cxx_std_17)
target_link_libraries(rongyin_native PUBLIC libace_napi.z.so)
