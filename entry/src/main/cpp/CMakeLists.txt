cmake_minimum_required(VERSION 3.5.0)
project(rongyin_native)

add_library(rongyin_native SHARED napi_init.cpp)
target_link_libraries(rongyin_native PUBLIC libace_napi.z.so)
