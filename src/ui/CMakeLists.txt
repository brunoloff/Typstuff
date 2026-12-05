# The interface: C++ items and the QML, as the static Typstuff QML module (imported in main.cpp
# with Q_IMPORT_QML_PLUGIN).
set_source_files_properties(qml/Theme.qml qml/Icons.qml qml/Tips.qml PROPERTIES QT_QML_SINGLETON_TYPE TRUE)
qt_add_library(typstuff_ui STATIC)
qt_add_qml_module(typstuff_ui URI Typstuff VERSION 1.0
    OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/qml/Typstuff"
    SOURCES workspace.cpp workspace.hpp page_model.cpp page_model.hpp page_images.cpp
        page_images.hpp typst_editor.cpp typst_editor_reading.cpp typst_editor.hpp file_undo.cpp file_undo.hpp typst_highlighter.cpp
        typst_highlighter.hpp editor_gutter.cpp editor_gutter.hpp history_model.cpp
        history_model.hpp page_carets.cpp page_carets.hpp app_settings.cpp app_settings.hpp workspace_tools.cpp workspace_navigation.cpp ai_server.cpp ai_server.hpp ai_runner.cpp ai_runner.hpp ai_history.cpp ai_history.hpp ai_assistant.cpp ai_assistant.hpp ai_tools.cpp ai_chat.cpp ai_chat.hpp ai_permissions.cpp ai_permissions.hpp updater.cpp updater.hpp
        workspace_cards.cpp workspace_search.cpp typst_editor_search.cpp workspace_labels.cpp workspace_compile.cpp workspace_start.cpp
        spell_check.cpp spell_check.hpp snippet_stops.cpp snippet_stops.hpp language_map.cpp language_map.hpp
        bug_recorder.cpp bug_recorder.hpp dev_reload.cpp dev_reload.hpp
    QML_FILES qml/AboutDialog.qml qml/CloneDialog.qml qml/CommandPalette.qml
        qml/CommitDetail.qml qml/CommitRow.qml qml/CompletionPopup.qml qml/EditContextMenu.qml
        qml/ConflictBanner.qml qml/ConflictCard.qml qml/DiffRow.qml qml/EditMenu.qml qml/FormatBar.qml qml/FormatShortcuts.qml
        qml/EditorPane.qml qml/FileMenu.qml qml/FilesPanel.qml qml/HelpMenu.qml
        qml/HistoryPanel.qml qml/Icons.qml qml/JoinDialog.qml qml/Main.qml
        qml/MenuButton.qml qml/NewFileDialog.qml qml/NewProjectDialog.qml qml/OutlinePanel.qml qml/OutlineSections.qml qml/Tips.qml qml/PageCursors.qml qml/PageImage.qml qml/PageLens.qml qml/LinkLens.qml qml/PageMotion.qml qml/PagesWindow.qml qml/UpdateStatus.qml qml/PageMouse.qml
        qml/PreviewPane.qml qml/Problems.qml qml/PushPopover.qml qml/Rail.qml
        qml/RemoteCursors.qml qml/SearchPanel.qml qml/SessionMenu.qml
        qml/SaveIcon.qml qml/SettingsDialog.qml qml/SourceLens.qml qml/SourceText.qml qml/ShareDialog.qml qml/SidePanel.qml qml/StatusStrip.qml
        qml/Theme.qml qml/TopBar.qml qml/RecordButton.qml qml/BugReportDialog.qml qml/BugReporter.qml qml/ReloadButton.qml qml/DevReloader.qml qml/ViewMenu.qml qml/Welcome.qml
        qml/CardFrame.qml qml/PageCards.qml qml/ParamEditor.qml qml/CallInspector.qml qml/TableStrip.qml qml/PageKeys.qml
        qml/RefCard.qml qml/CiteCard.qml qml/SupplementField.qml qml/PickerField.qml qml/LabelField.qml
        qml/FigureCard.qml qml/LatexFigureCard.qml qml/LatexFigure.js qml/FootnoteCard.qml qml/GeneratedCard.qml qml/StylePanel.qml
        qml/SpacerMarkers.qml qml/SpacerMarker.qml qml/NoPages.qml qml/ZoomBar.qml qml/SinglePageView.qml qml/ViewThroughErrors.qml qml/BracketMatch.qml qml/LineMoves.js qml/Comments.js qml/Wheel.js qml/Cards.js qml/Tables.js qml/LatexTables.js qml/SaveState.js qml/SaveTrack.qml qml/FilePlaces.qml qml/FileSwitcher.qml qml/ParamCard.qml qml/ParamHelp.js qml/NavHelp.js qml/PlaceHistory.qml qml/HistoryPopup.qml qml/SourceNavigation.qml qml/ReferenceStrip.qml qml/SourceErrors.qml qml/ErrorHelp.js qml/PageErrors.qml qml/AiCard.qml qml/AiCardAnswers.qml qml/AiText.js qml/AiPermissions.qml qml/AiPopover.qml qml/PageDock.qml qml/AiPanel.qml qml/AiThreadEntry.qml qml/AiEditCard.qml qml/AiAskBox.qml qml/AiRequestRow.qml qml/AiWorking.qml qml/SourceEdits.qml
        qml/FindBar.qml qml/FindMatches.qml qml/FindKeys.qml qml/SourceFindMarks.qml qml/PageFindMarks.qml qml/OptionToggle.qml qml/SearchHitRow.qml
        qml/Inserts.qml qml/InsertTexts.js qml/InsertMenu.qml qml/BibEntryDialog.qml qml/Brackets.js
        qml/SlideText.js qml/BeamerText.js qml/BeamerReveal.js qml/SlideCount.js qml/SlideEdits.js qml/Snippets.js qml/CompletionTriggers.js qml/ClickPlaces.js qml/TextPlaces.js qml/RevealEdits.js qml/RevealPlaces.js qml/RevealPauses.js qml/SlideCommands.qml qml/SlideMap.qml qml/SlideFollow.qml qml/SlideBar.qml
        qml/StepMark.qml qml/SlideKeys.qml qml/PageMarks.qml qml/OutlineSlides.qml
        qml/PageContextMenu.qml qml/BlockMoves.js qml/BlockPlaces.js qml/SectionMoves.js qml/ListItems.js qml/LatexInserts.js qml/LatexStyle.qml qml/Sentences.js qml/PageHover.qml qml/CardMarks.qml qml/BlockHandle.qml
        qml/ListHint.qml qml/LinkPopover.qml qml/TableGrid.qml qml/ShortcutsDialog.qml qml/Shortcuts.js qml/PaletteCommands.js
        qml/PageZoom.qml qml/PageStrip.qml qml/StaleBadge.qml qml/ImageImport.qml qml/DrawingClicks.qml
        qml/ErrorSteps.js qml/KeyReach.qml qml/PanelResizer.qml qml/GreyedTip.qml qml/StyleScopes.js qml/StyleRuleCard.qml qml/ParamPlace.js qml/TableIcon.qml
        qml/Logo.qml qml/Toast.qml qml/PdfExport.qml qml/SaveNotice.qml qml/FolderRefresh.qml qml/CloseProject.qml
        qml/Wave.qml qml/SourceSpelling.qml qml/SpellingSetting.qml qml/GoToLine.qml
        qml/controls/Avatar.qml qml/controls/Badge.qml qml/controls/Card.qml qml/controls/FormatButton.qml
        qml/controls/Hairline.qml qml/controls/Icon.qml qml/controls/ListRow.qml
        qml/controls/PButton.qml qml/controls/PCheckBox.qml qml/controls/PComboBox.qml
        qml/controls/PDialog.qml qml/controls/PMenu.qml qml/controls/PMenuItem.qml
        qml/controls/PMenuSeparator.qml qml/controls/PTextField.qml qml/controls/PTextArea.qml qml/controls/PSlider.qml
        qml/controls/SectionTitle.qml qml/controls/Segmented.qml qml/controls/UiText.qml
    RESOURCES fonts/InterVariable.ttf fonts/JetBrainsMono-Variable.ttf
        fonts/tabler-icons-subset.ttf)
# The wordmark (deploy/logo) for the welcome screen and the About box (Logo.qml).
qt_add_resources(typstuff_ui "typstuff_logo" PREFIX "/logo" BASE "${CMAKE_SOURCE_DIR}/deploy/logo"
    FILES "${CMAKE_SOURCE_DIR}/deploy/logo/typstuff.png" "${CMAKE_SOURCE_DIR}/deploy/logo/typstuff-dark.png")
target_include_directories(typstuff_ui PUBLIC "${CMAKE_CURRENT_SOURCE_DIR}/..")
target_link_libraries(typstuff_ui PUBLIC typstuff_project typstuff_session typstuff_update typstuff_report Qt6::Network Qt6::Quick Qt6::QuickControls2
    PRIVATE typstuff_typst_engine)
target_compile_options(typstuff_ui PRIVATE
    $<$<CXX_COMPILER_ID:GNU,Clang>:${typstuff_warning_flags}>)

# The release version, from VERSION, for the About box and the updater.
target_compile_definitions(typstuff_ui PRIVATE TYPSTUFF_VERSION="${PROJECT_VERSION}")
