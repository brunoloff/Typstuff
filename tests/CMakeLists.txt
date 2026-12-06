find_package(GTest REQUIRED)
include(GoogleTest)

add_executable(typstuff_doc_tests yrs_codec_test.cpp project_doc_test.cpp attribution_test.cpp)
target_link_libraries(typstuff_doc_tests PRIVATE typstuff_doc GTest::gtest_main)
target_compile_options(typstuff_doc_tests PRIVATE
    $<$<CXX_COMPILER_ID:GNU,Clang>:${typstuff_warning_flags}>)
gtest_discover_tests(typstuff_doc_tests)

add_executable(typstuff_git_tests git_test.cpp)
target_link_libraries(typstuff_git_tests PRIVATE typstuff_git GTest::gtest_main)
target_compile_options(typstuff_git_tests PRIVATE
    $<$<CXX_COMPILER_ID:GNU,Clang>:${typstuff_warning_flags}>)
gtest_discover_tests(typstuff_git_tests)

find_package(Qt6 REQUIRED COMPONENTS Test)
add_executable(typstuff_document_tests document_test.cpp)
target_link_libraries(typstuff_document_tests PRIVATE typstuff_document Qt6::Test GTest::gtest)
target_compile_options(typstuff_document_tests PRIVATE
    $<$<CXX_COMPILER_ID:GNU,Clang>:${typstuff_warning_flags}>)
gtest_discover_tests(typstuff_document_tests PROPERTIES ENVIRONMENT "QT_QPA_PLATFORM=offscreen")

add_executable(typstuff_language_tests language_test.cpp latex_language_test.cpp latex_ide_test.cpp)
target_link_libraries(typstuff_language_tests PRIVATE typstuff_language typstuff_latex GTest::gtest_main)
target_compile_definitions(typstuff_language_tests PRIVATE
    TYPSTUFF_LATEX_CORPUS="${CMAKE_CURRENT_SOURCE_DIR}/latex")
target_compile_options(typstuff_language_tests PRIVATE
    $<$<CXX_COMPILER_ID:GNU,Clang>:${typstuff_warning_flags}>)
gtest_discover_tests(typstuff_language_tests)

add_executable(typstuff_typst_tests typst_world_test.cpp inspect_test.cpp)
target_link_libraries(typstuff_typst_tests PRIVATE typstuff_typst Qt6::Test GTest::gtest)
target_compile_options(typstuff_typst_tests PRIVATE
    $<$<CXX_COMPILER_ID:GNU,Clang>:${typstuff_warning_flags}>)
gtest_discover_tests(typstuff_typst_tests PROPERTIES ENVIRONMENT "QT_QPA_PLATFORM=offscreen")

add_executable(typstuff_project_tests project_test.cpp submodule_test.cpp backends_test.cpp starter_test.cpp)
target_link_libraries(typstuff_project_tests PRIVATE typstuff_project Qt6::Test GTest::gtest)
target_compile_options(typstuff_project_tests PRIVATE
    $<$<CXX_COMPILER_ID:GNU,Clang>:${typstuff_warning_flags}>)
gtest_discover_tests(typstuff_project_tests PROPERTIES ENVIRONMENT "QT_QPA_PLATFORM=offscreen")

# The session test runs its own DHT node, so it uses OpenDHT (and msgpack, header-only) directly.
find_library(TYPSTUFF_OPENDHT_LIBRARY NAMES opendht REQUIRED)
find_path(TYPSTUFF_MSGPACK_INCLUDE_DIR msgpack.hpp REQUIRED)
add_executable(typstuff_session_tests session_test.cpp)
# msgpack (header-only) without Boost, which it otherwise needs for its byte-order checks.
target_compile_definitions(typstuff_session_tests PRIVATE MSGPACK_NO_BOOST)
target_include_directories(typstuff_session_tests SYSTEM PRIVATE "${SODIUM_INCLUDE_DIR}"
    "${TYPSTUFF_MSGPACK_INCLUDE_DIR}")
target_link_libraries(typstuff_session_tests PRIVATE typstuff_session typstuff_ui Qt6::Test GTest::gtest
    "${SODIUM_LIBRARY}" "${TYPSTUFF_OPENDHT_LIBRARY}")
target_compile_options(typstuff_session_tests PRIVATE
    $<$<CXX_COMPILER_ID:GNU,Clang>:${typstuff_warning_flags}>)
gtest_discover_tests(typstuff_session_tests PROPERTIES TIMEOUT 120
    ENVIRONMENT "QT_QPA_PLATFORM=offscreen")

add_executable(typstuff_publish_tests publish_test.cpp commit_diff_test.cpp)
target_link_libraries(typstuff_publish_tests PRIVATE typstuff_project GTest::gtest_main)
target_compile_options(typstuff_publish_tests PRIVATE
    $<$<CXX_COMPILER_ID:GNU,Clang>:${typstuff_warning_flags}>)
gtest_discover_tests(typstuff_publish_tests)

add_executable(typstuff_text_tests text_test.cpp latex_ai_calls_test.cpp search_test.cpp article_test.cpp authorship_test.cpp labels_test.cpp file_tree_test.cpp drawings_test.cpp
    spelling_test.cpp)
target_link_libraries(typstuff_text_tests PRIVATE typstuff_project GTest::gtest_main)
target_compile_options(typstuff_text_tests PRIVATE
    $<$<CXX_COMPILER_ID:GNU,Clang>:${typstuff_warning_flags}>)
gtest_discover_tests(typstuff_text_tests)

add_executable(typstuff_update_tests release_test.cpp)
target_link_libraries(typstuff_update_tests PRIVATE typstuff_update GTest::gtest_main)
target_compile_options(typstuff_update_tests PRIVATE
    $<$<CXX_COMPILER_ID:GNU,Clang>:${typstuff_warning_flags}>)
gtest_discover_tests(typstuff_update_tests)

# Bug reports (docs/bug-reports.md): recording, the project's state, the report folder.
add_executable(typstuff_report_tests report_events_test.cpp report_files_test.cpp
    report_repro_test.cpp)
target_link_libraries(typstuff_report_tests PRIVATE typstuff_report Qt6::Test GTest::gtest)
target_compile_options(typstuff_report_tests PRIVATE
    $<$<CXX_COMPILER_ID:GNU,Clang>:${typstuff_warning_flags}>)
gtest_discover_tests(typstuff_report_tests PROPERTIES ENVIRONMENT "QT_QPA_PLATFORM=offscreen")

add_executable(typstuff_ui_tests language_map_test.cpp file_undo_test.cpp snippet_stops_test.cpp page_images_test.cpp page_carets_test.cpp typst_highlighter_test.cpp updater_test.cpp ai_test.cpp
    data_folder_test.cpp dev_reload_test.cpp)
target_link_libraries(typstuff_ui_tests PRIVATE typstuff_ui Qt6::Test GTest::gtest)
target_compile_options(typstuff_ui_tests PRIVATE
    $<$<CXX_COMPILER_ID:GNU,Clang>:${typstuff_warning_flags}>)
gtest_discover_tests(typstuff_ui_tests PROPERTIES ENVIRONMENT "QT_QPA_PLATFORM=offscreen")

# QML components that stand alone, tested with Qt's qmltestrunner.
find_program(TYPSTUFF_QMLTESTRUNNER qmltestrunner HINTS "${QT6_INSTALL_PREFIX}/bin" REQUIRED)
add_test(NAME qml_tests COMMAND "${TYPSTUFF_QMLTESTRUNNER}" -input "${CMAKE_CURRENT_SOURCE_DIR}/qml")
set_tests_properties(qml_tests PROPERTIES ENVIRONMENT "QT_QPA_PLATFORM=offscreen")

# The whole app under Qt Quick Test (tests/app): the real main window against projects made for
# each test, driven by keys and clicks.
find_package(Qt6 REQUIRED COMPONENTS QuickTest)
add_executable(typstuff_app_tests app/app_test_main.cpp app/app_fixture.cpp app/app_fixture.hpp)
target_link_libraries(typstuff_app_tests PRIVATE typstuff_ui typstuff_uiplugin typstuff_session
    Qt6::QuickTest Qt6::Quick Qt6::QuickControls2)
target_compile_definitions(typstuff_app_tests PRIVATE
    QUICK_TEST_SOURCE_DIR="${CMAKE_CURRENT_SOURCE_DIR}/app"
    TYPSTUFF_APP_TEST_DATA="${CMAKE_CURRENT_SOURCE_DIR}/app/data"
    TYPSTUFF_LATEX_CORPUS="${CMAKE_CURRENT_SOURCE_DIR}/latex"
    TYPSTUFF_RELAY="$<TARGET_FILE:typstuff>")
add_dependencies(typstuff_app_tests typstuff) # the AI tests' relay
target_compile_options(typstuff_app_tests PRIVATE
    $<$<CXX_COMPILER_ID:GNU,Clang>:${typstuff_warning_flags}>)
# The whole app suite in one process: about 15 minutes with the LaTeX tests, at nice -n 19.
add_test(NAME app_tests COMMAND typstuff_app_tests)
set_tests_properties(app_tests PROPERTIES TIMEOUT 1500
    ENVIRONMENT "QT_QPA_PLATFORM=offscreen;QT_QPA_PLATFORMTHEME=")

# The app itself, started as a user would, in screenshot mode (tests/screenshot_test.cmake).
add_test(NAME app_screenshot COMMAND "${CMAKE_COMMAND}" -DAPP=$<TARGET_FILE:typstuff>
    -DWORK=${CMAKE_CURRENT_BINARY_DIR}/screenshot_work -P "${CMAKE_CURRENT_SOURCE_DIR}/screenshot_test.cmake")
set_tests_properties(app_screenshot PROPERTIES TIMEOUT 90)
