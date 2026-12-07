#include "napi/native_api.h"
#include "rongyin_audio_engine.h"

namespace {
rongyin::AudioEngine g_engine;

napi_value Undefined(napi_env env) {
    napi_value result;
    napi_get_undefined(env, &result);
    return result;
}

napi_value Play(napi_env env, napi_callback_info info) {
    g_engine.play();
    return Undefined(env);
}

napi_value Pause(napi_env env, napi_callback_info info) {
    g_engine.pause();
    return Undefined(env);
}

napi_value Stop(napi_env env, napi_callback_info info) {
    g_engine.stop();
    return Undefined(env);
}

napi_value GetPlaybackState(napi_env env, napi_callback_info info) {
    const char* state = "stopped";
    switch (g_engine.state()) {
        case rongyin::PlaybackState::playing: state = "playing"; break;
        case rongyin::PlaybackState::paused: state = "paused"; break;
        case rongyin::PlaybackState::stopped: state = "stopped"; break;
    }
    napi_value result;
    napi_create_string_utf8(env, state, NAPI_AUTO_LENGTH, &result);
    return result;
}

napi_value SetVolume(napi_env env, napi_callback_info info) {
    size_t argc = 1;
    napi_value argv[1];
    if (napi_get_cb_info(env, info, &argc, argv, nullptr, nullptr) == napi_ok && argc > 0) {
        double value = 1.0;
        if (napi_get_value_double(env, argv[0], &value) == napi_ok) {
            g_engine.setVolume(static_cast<float>(value));
        }
    }
    return Undefined(env);
}

napi_value GetVolume(napi_env env, napi_callback_info info) {
    napi_value result;
    napi_create_double(env, static_cast<double>(g_engine.volume()), &result);
    return result;
}

napi_value Init(napi_env env, napi_value exports) {
    napi_property_descriptor desc[] = {
        { "play", nullptr, Play, nullptr, nullptr, nullptr, napi_default, nullptr },
        { "pause", nullptr, Pause, nullptr, nullptr, nullptr, napi_default, nullptr },
        { "stop", nullptr, Stop, nullptr, nullptr, nullptr, napi_default, nullptr },
        { "getPlaybackState", nullptr, GetPlaybackState, nullptr, nullptr, nullptr, napi_default, nullptr },
        { "setVolume", nullptr, SetVolume, nullptr, nullptr, nullptr, napi_default, nullptr },
        { "getVolume", nullptr, GetVolume, nullptr, nullptr, nullptr, napi_default, nullptr }
    };
    napi_define_properties(env, exports, sizeof(desc) / sizeof(desc[0]), desc);
    return exports;
}
} // namespace

static napi_module rongyinModule = {
    1,
    0,
    nullptr,
    Init,
    "rongyin_native",
    nullptr,
    { 0 }
};

extern "C" __attribute__((constructor)) void RegisterRongYinModule(void) {
    napi_module_register(&rongyinModule);
}
