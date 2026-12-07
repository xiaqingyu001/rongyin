#include "napi/native_api.h"

static napi_value GetBridgeStatus(napi_env env, napi_callback_info info) {
    napi_value result;
    napi_create_string_utf8(
        env,
        "RongYin HarmonyOS N-API bridge scaffold; native core is not linked yet.",
        NAPI_AUTO_LENGTH,
        &result
    );
    return result;
}

static napi_value Init(napi_env env, napi_value exports) {
    napi_property_descriptor desc[] = {
        { "getBridgeStatus", nullptr, GetBridgeStatus, nullptr, nullptr, nullptr, napi_default, nullptr }
    };
    napi_define_properties(env, exports, sizeof(desc) / sizeof(desc[0]), desc);
    return exports;
}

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
