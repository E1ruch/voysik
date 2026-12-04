set(VOYSIK_LIVEKIT_SDK_ROOT "" CACHE PATH "Optional path to the unpacked LiveKit 1.13.2 SDK")

if(VOYSIK_LIVEKIT_SDK_ROOT)
    list(PREPEND CMAKE_PREFIX_PATH "${VOYSIK_LIVEKIT_SDK_ROOT}")
else()
    include(FetchContent)
    set(sdk_version 1.13.2)
    if(CMAKE_SYSTEM_NAME STREQUAL "Darwin" AND CMAKE_SYSTEM_PROCESSOR STREQUAL "arm64")
        set(sdk_asset "macos-arm64-${sdk_version}.tar.gz")
        set(sdk_hash 1091eec1fa06d8146a4506c33a97adfbc962df0cbfe15a1287210434358dc44b)
    elseif(CMAKE_SYSTEM_NAME STREQUAL "Darwin" AND CMAKE_SYSTEM_PROCESSOR MATCHES "^(x86_64|AMD64)$")
        set(sdk_asset "macos-x64-${sdk_version}.tar.gz")
        set(sdk_hash 35ae0b805a221d51586e336687b4541308a540952bbad55f7da0bbe711a70572)
    elseif(CMAKE_SYSTEM_NAME STREQUAL "Windows" AND CMAKE_GENERATOR_PLATFORM STREQUAL "x64")
        set(sdk_asset "windows-x64-${sdk_version}.zip")
        set(sdk_hash 97da515974c910ab8ae499c00a7e0fb622cfe0af62bd8b105a275a38e1cc9da5)
    else()
        message(FATAL_ERROR "Use a macOS or Windows x64 preset, or provide VOYSIK_LIVEKIT_SDK_ROOT.")
    endif()
    FetchContent_Declare(livekit_sdk
        URL "https://github.com/livekit/client-sdk-cpp/releases/download/v${sdk_version}/livekit-sdk-${sdk_asset}"
        URL_HASH "SHA256=${sdk_hash}"
        TLS_VERIFY ON
        DOWNLOAD_EXTRACT_TIMESTAMP TRUE
    )
    FetchContent_MakeAvailable(livekit_sdk)
    list(PREPEND CMAKE_PREFIX_PATH "${livekit_sdk_SOURCE_DIR}")
endif()

find_package(LiveKit CONFIG REQUIRED)
