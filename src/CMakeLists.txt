# The session's text in Yrs, and attributing it to authors (docs/design.md).
add_library(peertype_doc STATIC doc/yrs_codec.cpp doc/project_doc.cpp doc/project_doc_meta.cpp
    doc/attribution.cpp)
target_include_directories(peertype_doc PUBLIC "${CMAKE_CURRENT_SOURCE_DIR}")
target_link_libraries(peertype_doc PUBLIC Qt6::Core PRIVATE peertype_yrs)
target_compile_options(peertype_doc PRIVATE
    $<$<CXX_COMPILER_ID:GNU,Clang>:${peertype_warning_flags}>)

# Reading texts: line diffs, conflict blocks, outlines and search.
add_library(peertype_text STATIC text/line_diff.cpp text/edit_map.cpp text/ai_calls.cpp text/unknown_names.cpp text/conflicts.cpp text/outline.cpp text/search.cpp text/article.cpp
    text/bibtex.cpp text/labels.cpp text/drawings.cpp text/stray_dollar.cpp text/spelling.cpp
    text/speller.cpp)
target_include_directories(peertype_text PUBLIC "${CMAKE_CURRENT_SOURCE_DIR}")
target_link_libraries(peertype_text PUBLIC Qt6::Core)
# Spell checking with Hunspell when pkg-config finds it; without it the app builds the same and
# spell checking is off.
option(PEERTYPE_SPELLING "Spell checking with Hunspell, when it is installed" ON)
find_package(PkgConfig)
if(PEERTYPE_SPELLING AND PkgConfig_FOUND)
    pkg_check_modules(HUNSPELL IMPORTED_TARGET GLOBAL hunspell)
endif()
if(HUNSPELL_FOUND)
    target_link_libraries(peertype_text PRIVATE PkgConfig::HUNSPELL)
    target_compile_definitions(peertype_text PRIVATE PEERTYPE_HAVE_HUNSPELL)
    message(STATUS "Spell checking with Hunspell ${HUNSPELL_VERSION}")
else()
    message(STATUS "Hunspell not found: spell checking is off")
endif()
target_compile_options(peertype_text PRIVATE
    $<$<CXX_COMPILER_ID:GNU,Clang>:${peertype_warning_flags}>)

# git through its plumbing commands (docs/design.md, "Committing").
add_library(peertype_git STATIC git/git.cpp git/git_objects.cpp git/git_history.cpp)
target_include_directories(peertype_git PUBLIC "${CMAKE_CURRENT_SOURCE_DIR}")
target_link_libraries(peertype_git PUBLIC Qt6::Core)
target_compile_options(peertype_git PRIVATE
    $<$<CXX_COMPILER_ID:GNU,Clang>:${peertype_warning_flags}>)

# The Typst engine (engine/, Rust) for C++, and compiling on a thread of its own.
add_library(peertype_typst STATIC typst/typst_world.cpp typst/compiler.cpp typst/formatting.cpp
    typst/inspect.cpp)
target_include_directories(peertype_typst PUBLIC "${CMAKE_CURRENT_SOURCE_DIR}")
target_link_libraries(peertype_typst PUBLIC Qt6::Core Qt6::Gui PRIVATE peertype_typst_engine)
target_compile_options(peertype_typst PRIVATE
    $<$<CXX_COMPILER_ID:GNU,Clang>:${peertype_warning_flags}>)

# An open project: its folder, document and compiler.
add_library(peertype_project STATIC project/folder_files.cpp project/project.cpp project/project_disk.cpp
    project/publish.cpp project/authorship.cpp project/history.cpp project/commit_diff.cpp project/file_tree.cpp project/submodules.cpp project/settings_store.cpp
    project/project_authors.cpp)
target_include_directories(peertype_project PUBLIC "${CMAKE_CURRENT_SOURCE_DIR}")
target_link_libraries(peertype_project PUBLIC peertype_doc peertype_git peertype_typst peertype_text Qt6::Core)
target_compile_options(peertype_project PRIVATE
    $<$<CXX_COMPILER_ID:GNU,Clang>:${peertype_warning_flags}>)

# Live sessions over p2pdc: this device's identity, peers and the scribe.
# Updating the AppImage from the project's GitHub releases.
add_library(peertype_update STATIC update/release.cpp)
target_include_directories(peertype_update PUBLIC "${CMAKE_CURRENT_SOURCE_DIR}")
target_link_libraries(peertype_update PUBLIC Qt6::Core)
target_compile_options(peertype_update PRIVATE
    $<$<CXX_COMPILER_ID:GNU,Clang>:${peertype_warning_flags}>)

add_library(peertype_session STATIC session/identity.cpp session/mesh.cpp session/mesh_config.cpp
    session/mesh_discovery.cpp session/mesh_parts.cpp session/messages.cpp
    session/live_session.cpp session/live_session_view.cpp session/session_codes.cpp
    session/scribe.cpp session/scribe_commits.cpp session/scribe_merge.cpp
    session/scribe_status.cpp)
target_include_directories(peertype_session PUBLIC "${CMAKE_CURRENT_SOURCE_DIR}")
target_include_directories(peertype_session SYSTEM PRIVATE "${SODIUM_INCLUDE_DIR}")
target_link_libraries(peertype_session PUBLIC peertype_project p2pdc::p2pdc Qt6::Core Qt6::Qml
    PRIVATE "${SODIUM_LIBRARY}")
target_compile_options(peertype_session PRIVATE
    $<$<CXX_COMPILER_ID:GNU,Clang>:${peertype_warning_flags}>)

# Bug reports: recording input, logs and screenshots, and writing reports
# (docs/bug-reports.md). The build's commit is read at every build, into a header of its own.
set(peertype_commit_header "${CMAKE_CURRENT_BINARY_DIR}/generated/peertype_build_commit.hpp")
add_custom_target(peertype_build_commit
    COMMAND ${CMAKE_COMMAND} -DSOURCE=${CMAKE_SOURCE_DIR} -DOUTPUT=${peertype_commit_header}
        -P "${CMAKE_SOURCE_DIR}/cmake/BuildCommit.cmake"
    BYPRODUCTS "${peertype_commit_header}"
    COMMENT "Reading the build's commit")
add_library(peertype_report STATIC report/build_info.cpp report/input_events.cpp
    report/event_recorder.cpp report/log_capture.cpp report/project_state.cpp
    report/repro_test.cpp report/report_writer.cpp report/report_text.cpp report/environment.cpp)
add_dependencies(peertype_report peertype_build_commit)
target_include_directories(peertype_report PUBLIC "${CMAKE_CURRENT_SOURCE_DIR}"
    PRIVATE "${CMAKE_CURRENT_BINARY_DIR}/generated")
target_link_libraries(peertype_report PUBLIC peertype_git peertype_text Qt6::Gui Qt6::Quick)
target_compile_options(peertype_report PRIVATE
    $<$<CXX_COMPILER_ID:GNU,Clang>:${peertype_warning_flags}>)
if(PEERTYPE_RELEASE_BUILD)
    set(peertype_release 1)
else()
    set(peertype_release 0)
endif()
set_source_files_properties(report/build_info.cpp PROPERTIES COMPILE_DEFINITIONS
    "PEERTYPE_VERSION=\"${PROJECT_VERSION}\";PEERTYPE_RELEASE_BUILD=${peertype_release}")

add_subdirectory(ui)

qt_add_executable(peertype app/main.cpp app/mcp_relay.cpp app/mcp_relay.hpp)
target_link_libraries(peertype PRIVATE peertype_ui peertype_uiplugin peertype_session Qt6::Gui
    Qt6::Quick Qt6::QuickControls2)
target_compile_options(peertype PRIVATE
    $<$<CXX_COMPILER_ID:GNU,Clang>:${peertype_warning_flags}>)
set_target_properties(peertype PROPERTIES RUNTIME_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/bin")
target_compile_definitions(peertype PRIVATE PEERTYPE_VERSION="${PROJECT_VERSION}")
install(TARGETS peertype RUNTIME DESTINATION ${CMAKE_INSTALL_BINDIR})
install(FILES "${CMAKE_SOURCE_DIR}/deploy/linux/io.github.brunoloff.PeerType.desktop"
    DESTINATION ${CMAKE_INSTALL_DATADIR}/applications)
# The app's icon in the sizes desktops ask for (deploy/icons, made by
# packages/typstuff/examples/icon.typ): built in for the window, and installed in the
# hicolor theme under the app's id, which the desktop file and the window name.
set(peertype_icon_sizes 16 22 24 32 48 64 128 256 512)
set(peertype_icon_files "${CMAKE_SOURCE_DIR}/deploy/icons/peertype.svg")
foreach(size IN LISTS peertype_icon_sizes)
    list(APPEND peertype_icon_files "${CMAKE_SOURCE_DIR}/deploy/icons/peertype-${size}.png")
    install(FILES "${CMAKE_SOURCE_DIR}/deploy/icons/peertype-${size}.png"
        DESTINATION ${CMAKE_INSTALL_DATADIR}/icons/hicolor/${size}x${size}/apps
        RENAME io.github.brunoloff.PeerType.png)
endforeach()
install(FILES "${CMAKE_SOURCE_DIR}/deploy/icons/peertype.svg"
    DESTINATION ${CMAKE_INSTALL_DATADIR}/icons/hicolor/scalable/apps
    RENAME io.github.brunoloff.PeerType.svg)
qt_add_resources(peertype "peertype_icons" PREFIX "/icons" BASE "${CMAKE_SOURCE_DIR}/deploy/icons"
    FILES ${peertype_icon_files})
