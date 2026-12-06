# The session's text in Yrs, and attributing it to authors (docs/design.md).
add_library(typstuff_doc STATIC doc/yrs_codec.cpp doc/project_doc.cpp doc/project_doc_meta.cpp
    doc/attribution.cpp)
target_include_directories(typstuff_doc PUBLIC "${CMAKE_CURRENT_SOURCE_DIR}")
target_link_libraries(typstuff_doc PUBLIC Qt6::Core PRIVATE typstuff_yrs)
target_compile_options(typstuff_doc PRIVATE
    $<$<CXX_COMPILER_ID:GNU,Clang>:${typstuff_warning_flags}>)

# Reading texts: line diffs, conflict blocks, outlines and search.
add_library(typstuff_text STATIC text/line_diff.cpp text/edit_map.cpp text/ai_calls.cpp text/latex_ai_calls.cpp text/unknown_names.cpp text/conflicts.cpp text/outline.cpp text/search.cpp text/article.cpp
    text/bibtex.cpp text/labels.cpp text/drawings.cpp text/stray_dollar.cpp text/spelling.cpp
    text/speller.cpp)
target_include_directories(typstuff_text PUBLIC "${CMAKE_CURRENT_SOURCE_DIR}")
target_link_libraries(typstuff_text PUBLIC Qt6::Core)
# Spell checking with Hunspell when pkg-config finds it; without it the app builds the same and
# spell checking is off.
option(TYPSTUFF_SPELLING "Spell checking with Hunspell, when it is installed" ON)
find_package(PkgConfig)
if(TYPSTUFF_SPELLING AND PkgConfig_FOUND)
    pkg_check_modules(HUNSPELL IMPORTED_TARGET GLOBAL hunspell)
endif()
if(HUNSPELL_FOUND)
    target_link_libraries(typstuff_text PRIVATE PkgConfig::HUNSPELL)
    target_compile_definitions(typstuff_text PRIVATE TYPSTUFF_HAVE_HUNSPELL)
    message(STATUS "Spell checking with Hunspell ${HUNSPELL_VERSION}")
else()
    message(STATUS "Hunspell not found: spell checking is off")
endif()
target_compile_options(typstuff_text PRIVATE
    $<$<CXX_COMPILER_ID:GNU,Clang>:${typstuff_warning_flags}>)

# git through its plumbing commands (docs/design.md, "Committing").
add_library(typstuff_git STATIC git/git.cpp git/git_objects.cpp git/git_history.cpp)
target_include_directories(typstuff_git PUBLIC "${CMAKE_CURRENT_SOURCE_DIR}")
target_link_libraries(typstuff_git PUBLIC Qt6::Core)
target_compile_options(typstuff_git PRIVATE
    $<$<CXX_COMPILER_ID:GNU,Clang>:${typstuff_warning_flags}>)

# A compiled document whatever its language, and compiling it on a thread of its own.
add_library(typstuff_document STATIC document/document_world.cpp document/compiler.cpp
    document/unavailable_world.cpp)
target_include_directories(typstuff_document PUBLIC "${CMAKE_CURRENT_SOURCE_DIR}")
target_link_libraries(typstuff_document PUBLIC Qt6::Core Qt6::Gui)
target_compile_options(typstuff_document PRIVATE
    $<$<CXX_COMPILER_ID:GNU,Clang>:${typstuff_warning_flags}>)

# The Typst engine (engine/, Rust) for C++, as a document engine.
add_library(typstuff_typst STATIC typst/typst_world.cpp typst/highlights.cpp typst/formatting.cpp
    typst/inspect.cpp)
target_include_directories(typstuff_typst PUBLIC "${CMAKE_CURRENT_SOURCE_DIR}")
target_link_libraries(typstuff_typst PUBLIC typstuff_document Qt6::Core Qt6::Gui
    PRIVATE typstuff_typst_engine)
target_compile_options(typstuff_typst PRIVATE
    $<$<CXX_COMPILER_ID:GNU,Clang>:${typstuff_warning_flags}>)

# LaTeX's syntax as the engine reads it (no TeX engine: typstuff's own reading).
add_library(typstuff_latex STATIC latex/latex_syntax.cpp latex/latex_editing.cpp
    latex/latex_completion.cpp latex/latex_navigation.cpp latex/latex_article.cpp)
if(TYPSTUFF_LATEX)
    target_sources(typstuff_latex PRIVATE latex/latex_world.cpp)
endif()
target_include_directories(typstuff_latex PUBLIC "${CMAKE_CURRENT_SOURCE_DIR}")
target_link_libraries(typstuff_latex PUBLIC typstuff_document Qt6::Core
    PRIVATE typstuff_typst typstuff_typst_engine typstuff_text)
target_compile_options(typstuff_latex PRIVATE
    $<$<CXX_COMPILER_ID:GNU,Clang>:${typstuff_warning_flags}>)

# What typstuff knows of each file's language (Typst, and others): editing, reading, compiling.
add_library(typstuff_language STATIC language/language.cpp language/typst_language.cpp
    language/typst_diagnostics.cpp language/latex_language.cpp language/latex_outline.cpp
    language/latex_diagnostics.cpp)
target_include_directories(typstuff_language PUBLIC "${CMAKE_CURRENT_SOURCE_DIR}")
target_link_libraries(typstuff_language PUBLIC typstuff_document typstuff_typst typstuff_text
    Qt6::Core PRIVATE typstuff_latex)
target_compile_options(typstuff_language PRIVATE
    $<$<CXX_COMPILER_ID:GNU,Clang>:${typstuff_warning_flags}>)

# An open project: its folder, document and compiler.
add_library(typstuff_project STATIC project/app_folder.cpp project/folder_files.cpp project/project.cpp project/project_disk.cpp
    project/publish.cpp project/authorship.cpp project/history.cpp project/commit_diff.cpp project/file_tree.cpp project/submodules.cpp project/settings_store.cpp
    project/project_authors.cpp project/backends.cpp project/starter.cpp)
target_include_directories(typstuff_project PUBLIC "${CMAKE_CURRENT_SOURCE_DIR}")
target_link_libraries(typstuff_project PUBLIC typstuff_doc typstuff_document typstuff_language typstuff_latex typstuff_git typstuff_typst typstuff_text Qt6::Core)
target_compile_options(typstuff_project PRIVATE
    $<$<CXX_COMPILER_ID:GNU,Clang>:${typstuff_warning_flags}>)

# Live sessions over p2pdc: this device's identity, peers and the scribe.
# Updating the AppImage from the project's GitHub releases.
add_library(typstuff_update STATIC update/release.cpp)
target_include_directories(typstuff_update PUBLIC "${CMAKE_CURRENT_SOURCE_DIR}")
target_link_libraries(typstuff_update PUBLIC Qt6::Core)
target_compile_options(typstuff_update PRIVATE
    $<$<CXX_COMPILER_ID:GNU,Clang>:${typstuff_warning_flags}>)

add_library(typstuff_session STATIC session/identity.cpp session/mesh.cpp session/mesh_config.cpp
    session/mesh_discovery.cpp session/mesh_parts.cpp session/messages.cpp
    session/live_session.cpp session/live_session_view.cpp session/session_codes.cpp
    session/scribe.cpp session/scribe_commits.cpp session/scribe_merge.cpp
    session/scribe_status.cpp)
target_include_directories(typstuff_session PUBLIC "${CMAKE_CURRENT_SOURCE_DIR}")
target_include_directories(typstuff_session SYSTEM PRIVATE "${SODIUM_INCLUDE_DIR}")
target_link_libraries(typstuff_session PUBLIC typstuff_project p2pdc::p2pdc Qt6::Core Qt6::Qml
    PRIVATE "${SODIUM_LIBRARY}")
target_compile_options(typstuff_session PRIVATE
    $<$<CXX_COMPILER_ID:GNU,Clang>:${typstuff_warning_flags}>)

# Bug reports: recording input, logs and screenshots, and writing reports
# (docs/bug-reports.md). The build's commit is read at every build, into a header of its own.
set(typstuff_commit_header "${CMAKE_CURRENT_BINARY_DIR}/generated/typstuff_build_commit.hpp")
add_custom_target(typstuff_build_commit
    COMMAND ${CMAKE_COMMAND} -DSOURCE=${CMAKE_SOURCE_DIR} -DOUTPUT=${typstuff_commit_header}
        -P "${CMAKE_SOURCE_DIR}/cmake/BuildCommit.cmake"
    BYPRODUCTS "${typstuff_commit_header}"
    COMMENT "Reading the build's commit")
add_library(typstuff_report STATIC report/build_info.cpp report/input_events.cpp
    report/event_recorder.cpp report/log_capture.cpp report/project_state.cpp
    report/repro_test.cpp report/report_writer.cpp report/report_text.cpp report/environment.cpp)
add_dependencies(typstuff_report typstuff_build_commit)
target_include_directories(typstuff_report PUBLIC "${CMAKE_CURRENT_SOURCE_DIR}"
    PRIVATE "${CMAKE_CURRENT_BINARY_DIR}/generated")
target_link_libraries(typstuff_report PUBLIC typstuff_git typstuff_text Qt6::Gui Qt6::Quick)
target_compile_options(typstuff_report PRIVATE
    $<$<CXX_COMPILER_ID:GNU,Clang>:${typstuff_warning_flags}>)
if(TYPSTUFF_RELEASE_BUILD)
    set(typstuff_release 1)
else()
    set(typstuff_release 0)
endif()
set_source_files_properties(report/build_info.cpp PROPERTIES COMPILE_DEFINITIONS
    "TYPSTUFF_VERSION=\"${PROJECT_VERSION}\";TYPSTUFF_RELEASE_BUILD=${typstuff_release}")

add_subdirectory(ui)

qt_add_executable(typstuff app/main.cpp app/mcp_relay.cpp app/mcp_relay.hpp)
target_link_libraries(typstuff PRIVATE typstuff_ui typstuff_uiplugin typstuff_session Qt6::Gui
    Qt6::Quick Qt6::QuickControls2)
target_compile_options(typstuff PRIVATE
    $<$<CXX_COMPILER_ID:GNU,Clang>:${typstuff_warning_flags}>)
set_target_properties(typstuff PROPERTIES RUNTIME_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/bin")
target_compile_definitions(typstuff PRIVATE TYPSTUFF_VERSION="${PROJECT_VERSION}")
install(TARGETS typstuff RUNTIME DESTINATION ${CMAKE_INSTALL_BINDIR})
install(FILES "${CMAKE_SOURCE_DIR}/deploy/linux/io.github.brunoloff.typstuff.desktop"
    DESTINATION ${CMAKE_INSTALL_DATADIR}/applications)
# The app's icon in the sizes desktops ask for (deploy/icons, made by
# packages/typstuff/examples/icon.typ): built into the interface (for the window, and the
# launcher the updater adds), and installed in the hicolor theme under the app's id, which the
# desktop file and the window name. The icon theme has no dark variant, so typstuff-dark* (the
# tile on ink) stays beside them for dark pages.
set(typstuff_icon_sizes 16 22 24 32 48 64 128 256 512)
set(typstuff_icon_files "${CMAKE_SOURCE_DIR}/deploy/icons/typstuff.svg")
foreach(size IN LISTS typstuff_icon_sizes)
    list(APPEND typstuff_icon_files "${CMAKE_SOURCE_DIR}/deploy/icons/typstuff-${size}.png")
    install(FILES "${CMAKE_SOURCE_DIR}/deploy/icons/typstuff-${size}.png"
        DESTINATION ${CMAKE_INSTALL_DATADIR}/icons/hicolor/${size}x${size}/apps
        RENAME io.github.brunoloff.typstuff.png)
endforeach()
install(FILES "${CMAKE_SOURCE_DIR}/deploy/icons/typstuff.svg"
    DESTINATION ${CMAKE_INSTALL_DATADIR}/icons/hicolor/scalable/apps
    RENAME io.github.brunoloff.typstuff.svg)
# The licences, in share/doc/typstuff: MIT for our own files; with LaTeX's engine, PhiTeX's
# AGPL-3.0 too, which then covers the binary as a whole (README, "Licence").
install(FILES "${CMAKE_SOURCE_DIR}/LICENSE" DESTINATION ${CMAKE_INSTALL_DOCDIR})
if(TYPSTUFF_LATEX)
    install(FILES "${CMAKE_SOURCE_DIR}/LICENSE-AGPL-3.0" DESTINATION ${CMAKE_INSTALL_DOCDIR})
    install(FILES "${CMAKE_SOURCE_DIR}/third_party/phitex/LICENSE" DESTINATION ${CMAKE_INSTALL_DOCDIR}
        RENAME LICENSE-PhiTeX)
endif()
qt_add_resources(typstuff_ui "typstuff_icons" PREFIX "/icons" BASE "${CMAKE_SOURCE_DIR}/deploy/icons"
    FILES ${typstuff_icon_files})
