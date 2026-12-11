find_package(Qt6 6.12.1 REQUIRED COMPONENTS Widgets Network Multimedia Quick QuickControls2)
qt_standard_project_setup(REQUIRES 6.12)

include(cmake/LiveKit.cmake)

add_library(voysik_session STATIC
    src/audio_io.cpp
    src/audio_io.h
    src/room_session.cpp
    src/room_session.h
    src/media_worker.cpp
    src/media_worker.h
)
target_compile_features(voysik_session PUBLIC cxx_std_20)
target_link_libraries(voysik_session PUBLIC Qt6::Network PRIVATE Qt6::Multimedia LiveKit::livekit)

qt_add_executable(voysik WIN32 MACOSX_BUNDLE
    src/main.cpp
    src/main_window.cpp
    src/main_window.h
    src/account_panel.cpp
    src/account_panel.h
    src/account_session.cpp
    src/account_session.h
    src/chat_session.cpp
    src/chat_session.h
    src/community_session.cpp
    src/community_session.h
    src/credential_store.cpp
    src/credential_store.h
)
set_target_properties(voysik PROPERTIES
    OUTPUT_NAME "Voysik"
    MACOSX_BUNDLE_GUI_IDENTIFIER "app.voysik.desktop"
    MACOSX_BUNDLE_INFO_PLIST "${CMAKE_CURRENT_SOURCE_DIR}/Info.plist.in"
    MACOSX_BUNDLE_BUNDLE_VERSION "${PROJECT_VERSION}"
    MACOSX_BUNDLE_SHORT_VERSION_STRING "${PROJECT_VERSION}"
)
target_link_libraries(voysik PRIVATE Qt6::Widgets Qt6::Quick Qt6::QuickControls2 voysik_session)

qt_add_qml_module(voysik
    URI Voysik.UI
    QML_FILES
        qml/CommunityAvatar.qml
        qml/CommunitiesWindow.qml
        qml/IconButton.qml
        qml/IconGlyph.qml
        qml/ModalDialog.qml
        qml/ServerDialog.qml
        qml/SignInWindow.qml
        qml/Theme.js
        qml/VoiceMark.qml
    RESOURCES
        qml/assets/community-planet.png
)

if(APPLE)
    find_library(VOYSIK_SECURITY_FRAMEWORK Security REQUIRED)
    target_link_libraries(voysik PRIVATE "${VOYSIK_SECURITY_FRAMEWORK}")
elseif(WIN32)
    target_link_libraries(voysik PRIVATE Advapi32)
endif()

if(MSVC)
    target_compile_options(voysik_session PRIVATE /utf-8 /W4)
    target_compile_options(voysik PRIVATE /utf-8 /W4)
    add_custom_command(TARGET voysik POST_BUILD
        COMMAND ${CMAKE_COMMAND} -E copy_if_different
            "$<TARGET_FILE:LiveKit::livekit>"
            "$<TARGET_FILE_DIR:LiveKit::livekit>/livekit_ffi.dll"
            "$<TARGET_FILE_DIR:voysik>"
        VERBATIM
    )
endif()

if(BUILD_TESTING)
    add_test(NAME desktop_smoke COMMAND voysik --smoke-test)
    set_tests_properties(desktop_smoke PROPERTIES
        ENVIRONMENT "QT_QPA_PLATFORM=offscreen"
        TIMEOUT 15
    )
endif()
