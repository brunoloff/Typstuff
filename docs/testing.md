# typstuff — testing

How each feature in [features.md](features.md) is tested, and the manual checks for those that
cannot be automated. Status: 2026-11-27.

## Running the tests

```bash
cmake --build build/linux && ctest --preset linux          # C++, QML and app tests
cd engine && RUSTUP_TOOLCHAIN=1.96.1 cargo test --release   # the Typst engine
```

Layers:

| Layer | Where | Runs |
|---|---|---|
| Engine | `engine/tests/engine/*.rs`, one binary (shared fixtures in `engine/tests/engine/common/`); `engine/tests/latex_no_texlive.rs` on its own (it empties `PATH`), and `engine/tests/latex_memory.rs` (it reads the process's resident memory; the corpus's helpers shared from `engine/tests/engine/latex_fixtures.rs`) | `cargo test` |
| C++ | `tests/*_test.cpp` (GoogleTest) | `ctest` |
| QML components | `tests/qml/tst_*.qml` (`qmltestrunner`) | `ctest` (`qml_tests`) |
| The whole app | `tests/app/tst_*.qml` (Qt Quick Test, `typstuff_app_tests`) | `ctest` (`app_tests`) |
| The app binary | `tests/screenshot_test.cmake` | `ctest` (`app_screenshot`) |

### The app tests (`tests/app`)

`typstuff_app_tests` runs typstuff's real main window (`Main.qml`) with the app's own
`Workspace`, in a temporary data folder with the network off, and drives it with keys and
clicks. `AppCase.qml` is the base of every test file: it opens a project made for the test
(`AppTest.makeProject`, optionally a git repository with a bare remote), waits for compiles and
carets (`settle`, `caretSettled`), and has helpers for both sides (`toPage`, `toSource`,
`press`, `type`, `place`, `clickPage`, `myCaret`, `caretOf`). The parts it drives are reached
through read-only aliases marked "for the app's tests" in `Main.qml`, `PreviewPane.qml`,
`EditorPane.qml`, `SidePanel.qml` and `PageCards.qml`.

One file, or some of its functions:

```bash
QT_QPA_PLATFORM=offscreen QT_QPA_PLATFORMTHEME= build/linux/tests/typstuff_app_tests \
    -input tests/app/tst_page_motion.qml PageMotion::test_down_keeps_the_column
```

`tst_real_document.qml` walks the page-side keys (Right, Left, Down, Up from about 50 places)
through a real document. It is skipped unless it is given one, and works on a copy:

```bash
TYPSTUFF_TEST_FOLDER=~/some/project TYPSTUFF_TEST_FILE=main.typ QT_QPA_PLATFORM=offscreen \
    build/linux/tests/typstuff_app_tests -input tests/app/tst_real_document.qml
```

**Both languages.** `tst_both_languages.qml` runs shared features data-driven, a row per
language over one document written in Typst and in LaTeX (typing reaching the pages, a click on
them, typing on them, bold, the outline, the math lens, the link card, an error listed, a line
commented and moved). The LaTeX-only files (`tst_latex_*.qml`) keep what only LaTeX has, and a
LaTeX row skips in a build without LaTeX's engine. `tst_latex_corpus.qml` opens each corpus
document (`tests/latex`, but minted): it previews without errors, a click on its text puts the
cursor there in its file, and a letter typed builds again within 1.5 s, the time printed.

Keys and clicks in a row are given the event loop between them, as a person's are
(`clicksAt` in `tst_page_mouse.qml`). A map read out of a list property (`Workspace.carets.carets`)
stays a live view of that property in Qt 6: tests copy carets before comparing old with new.

## Coverage by feature

Files are in `tests/app/` unless another folder is named. Engine files are in `engine/tests/engine/`.

### 1. Projects and files

| ID | Tests |
|---|---|
| PR-01 | Manual: start without a project; the Welcome screen shows Open folder, Clone, Join, Recent; `tst_welcome` (each card inside the column with its text whole, wide and narrow; the LaTeX detail); `tst_latex_start` test_a_new_project_is_an_article, `starter_test` Starter.* |
| PR-02 | `tst_project` (opens with its files), `project_test` ProjectStartsFromTheCommit… |
| PR-03 | `tst_app_misc` test_subfolder_of_a_repository, `git_test` ReplacesOnlyTheSubtree |
| PR-04 | `tst_app_misc` test_plain_folder, `project_test` OpensFoldersOutsideRepositories |
| PR-05 | `tst_app_misc` test_recents, `authorship_test` Settings.RecentsKeepTheNewestTen |
| PR-06 | `app_screenshot` (the project named on the command line opens) |
| PR-07 | `tst_project` test_clone_opens_the_clone |
| PR-08 | `tst_project` test_files_panel_opens_text_files, `file_tree_test` FileTree.* (tree order, collapsing) |
| PR-09, PR-10, PR-11 | `tst_project` test_new_file_main_file_and_delete, `authorship_test` Settings.MainFilesAreRememberedPerProject; LaTeX: `tst_latex_start` test_a_new_file_is_tex |
| PR-12 | `tst_project` test_opens_with_its_files |
| PR-13 | `tst_project` test_edits_reach_the_disk, `project_test` ProjectEditsCompileAndSave |
| PR-14 | `tst_project` test_changes_by_other_programs, `project_test` EditsFromOtherPrograms… |
| PR-15, PR-16 | `project_test` FolderFiles.ClassifiesTextsAndBinaries, TakesImagesWhileOpen |
| PR-17 | `tst_project` test_opens_with_its_files, `project_test` HiddenCommittedFilesAreLeftAlone, FolderFiles.HiddenPaths… |
| PR-18 | `tst_formatting` test_import_image; LaTeX: `tst_latex_editor` test_a_figure_from_an_image |
| PR-19 | `tst_project` test_export_pdf, `tst_feedback` test_export_says_pages_and_offers_to_open, test_export_of_one_page; manual: Open and Show in folder open the PDF and its folder; LaTeX: `tst_latex_preview` test_export_pdf_is_the_builds |
| PR-20 | Manual: File → Quit saves (and pushes if set, see CM-10) and the app exits |
| PR-23 | `tst_project` test_ctrl_enter_compiles_an_unused_file, engine `a_compile_lists_the_files_it_used` |
| PR-24 | `submodule_test` SubmoduleTest.* (texts as of the gitlink, no spurious edits, commits keep the gitlink, push inside then move the gitlink, a moved remote stops it, untouched left alone, clone with submodules, missing one reported, session key, an origin with the branch checked out keeps the commit here), `tst_app_misc` test_save_icon_says_why, `file_tree_test` FileTree.SubmodulesAreMarked, `commit_diff` (submodule pointer changes) |
| PR-25 | `authorship_test` Settings.EditingPlacesAreRememberedPerProject, `tst_project` test_reopening_goes_back_where_it_was_left, test_another_project_with_the_same_file; manual: the pages scroll to the place and the pages side is active again |
| PR-26 | `tst_project` test_closing_goes_back_to_the_welcome_screen, `tst_feedback` test_close_project_is_by_quit, test_close_confirms_uncommitted_edits, test_close_without_edits_closes_at_once |
| PR-27 | `tst_project` test_refresh_shows_files_added_outside, `tst_feedback` test_refresh_says_no_changes |
| PR-29 | `tst_feedback` test_refresh_when_the_window_is_back |
| PR-30 | `tst_feedback` test_files_outside_the_project_are_marked |
| PR-31 | `tst_feedback` test_recent_cards_read_again_on_close |
| PR-28 | `tst_hints` test_the_main_files_dot_explains_itself |
| ST-09, ST-10 | `release_test` Release.* (versions, release parsing, checksums, names, launchers), `updater_test` UpdaterTest.* (install end to end from file URLs, damaged download, same version, non-AppImage); manual: Restart now starts the new AppImage |
| PR-21, PR-22 | `file_tree_test` FileTree.EmptyFoldersShowWithTheirParents, `tst_project` test_new_folder_and_a_file_in_it, test_file_tree_folds_folders; manual: a folder's row buttons (hover) and right-click menu |

### 2. Source editor

| ID | Tests |
|---|---|
| ED-01 | `tst_source_editor` test_typing_compiles; both languages: `tst_both_languages` test_typing_shows_on_the_pages |
| ED-02 | `tst_source_editor` test_line_and_column, test_line_and_column_in_a_new_file; manual: the gutter highlights the current line |
| ED-03 | `tst_source_editor` test_wrap_long_lines |
| ED-04, ED-05 | `tst_source_editor` test_undo_redo_cut_copy_paste, `tst_page_editing` test_undo_and_redo |
| ED-06 | `tst_source_editor` test_right_click_menu |
| ED-07 | `tst_source_editor` test_enter_in_a_list_continues_it, test_enter_on_an_empty_item_ends_the_list; LaTeX: `tst_latex_editor` test_enter_in_a_list, `tests/qml/tst_list_items.qml` |
| ED-08 | `tst_source_editor` test_shift_enter_inserts_a_line_break |
| ED-09 | `tst_source_editor` test_ctrl_down_and_up_by_paragraphs |
| ED-10 | `tst_source_editor` test_page_down_and_up |
| ED-11 | `tst_source_editor` test_wheel_scrolls_four_lines_a_notch |
| ED-12 | `tst_source_editor` test_ctrl_wheel_font_size, `tst_page_mouse` test_zoom_shortcuts_act_on_the_active_side |
| ED-13, ED-14 | `tst_source_editor` test_double_and_triple_click, test_unit_bounds |
| ED-15 | `tst_source_editor` test_long_text_typing, `tst_performance` |
| ED-16 | `tst_source_editor` test_cursor_blinks_only_on_the_source_side; manual: watch the blink |
| ED-17 | `tst_page_mouse` test_ctrl_enter_switches_sides (name shown, then hidden after 2 s) |
| ED-18, ED-19 | `tst_file_switcher` (test_a_file_seen_first_opens_at_its_top) |
| ED-20, ED-21, ED-22 | `tst_go_to`, `ffi.rs` definitions_of_names_files_labels_and_typst_s_own_functions; LaTeX: `tst_latex_editor` test_f12_goes_to_definitions, test_the_strip_lists_a_labels_references, `latex_ide_test` LatexIde.GoesToDefinitions, `tests/qml/tst_nav_help.qml` |
| ED-23 | `tests/qml/tst_line_moves.qml` (lines, paragraphs, list items, on the pages; test_an_item_passes_the_pauses_to_the_next_item); both languages: `tst_both_languages` test_move_a_line |
| ED-24 | `tst_source_editor` test_closing_brackets, test_closing_bracket_after_a_completion_list; `tst_typing_pairs` (`$[0, 1]$` typed a key at a time in several places, and on the pages; test_backspace_on_the_pages_next_to_brackets, test_backspace_in_the_source_after_a_closer); `tests/qml/tst_brackets.qml`; `authorship_test` Settings.RoundTripAndClamp; LaTeX: `tst_latex_editor` test_escaped_parentheses_pair, `tests/qml/tst_brackets.qml` test_latexs_escaped_pairs |
| ED-25 | `tst_insert` test_inserts_without_packages, test_the_projects_own_theorem_function, test_palette_insert_with_a_selection; `tests/qml/tst_inserts.qml` (test_the_projects_own_functions_with_their_parameters, test_menu_order_for_a_deck_and_an_article); `article_test` ArticleSetup.* (HowTheProjectsOwnTheoremsAreCalled); `text_test` Outline.TheoremFiguresAreNamedByTheirKind; `tst_insert` test_insert_menu_puts_the_articles_parts_first, `tst_slides` test_insert_menu_puts_the_slides_first, `tests/qml/tst_inserts.qml` test_menu_order_for_a_deck_and_an_article; `tst_slide_follow` test_insert_menu_items_survive_garbage_collection, test_insert_menu_keeps_its_items_while_open; `tests/qml/tst_block_places.qml`, `tst_insert` test_block_inserts_go_after_the_heading_or_the_paragraph, test_a_numbered_equation_stays_in_its_sentence (where a block goes); LaTeX: `tst_latex_editor` test_insert_theorems, `tests/qml/tst_latex_inserts.qml`, `latex_ide_test` LatexIde.ReadsAnArticlesSetup |
| ED-26 | `tst_insert` test_citation_completes_bib_keys, test_reference_completions_say_what_they_read; LaTeX: `tests/qml/tst_latex_inserts.qml` test_citations_references_and_notes |
| ED-27 | `tst_insert` test_new_bibliography_entry, test_new_entry_cited_inside_a_footnote; `labels_test` BibTeX.WritesAnEntryThatReadsBack, EmptyFieldsAreLeftOutAndKeysChecked, JournalBooktitlePublisherAndPages; `tests/qml/tst_inserts.qml` test_a_bibliography_key_from_author_and_year; `tst_citations` test_not_cited_in_math, test_cited_apart_from_a_word, test_undo_takes_back_both, test_refusals_are_marked_in_place, test_the_key_from_the_first_keys; `tests/qml/tst_inserts.qml` test_a_new_entrys_citation; LaTeX: `latex_ide_test` LatexIde.ABibliographyIsAddedAsTheDocumentCitesThem |
| ED-28 | `tst_insert` test_speaker_note; `tests/qml/tst_inserts.qml` test_a_speaker_note_on_a_line_of_its_own; `tst_slide_follow` test_speaker_note_at_the_end_of_the_slide, test_speaker_note_outside_a_slide; `tests/qml/tst_slides.qml` test_speaker_note_at_a_slides_end; `tst_slide_follow` test_speaker_note_at_the_end_of_the_slide (the dock's notes button goes to the note); LaTeX: `tests/qml/tst_latex_inserts.qml` test_citations_references_and_notes |
| ED-29 | `spelling_test` Spelling.LanguageFromTheSetRule, WhetherADictionaryCoversTheLanguage; `tst_spelling` test_a_missing_dictionary_is_said_once; `tst_page_menu` test_corrections_on_the_pages; `tst_spelling` (skipped without Hunspell or en_US; test_many_words_on_the_pages: placed on the pages a few at a time), `spelling_test` Spelling.*, Speller.ChecksSuggestsAndLearns, engine `highlight::tests::prose_*`; manual: a German document with `hunspell-de` installed; `tst_spelling` test_wavy_line_follows_a_new_wrap, `tst_layouts` test_source_marks_follow_a_new_wrap; `tst_spelling` test_f7_goes_through_the_misspelt_words, test_f7_with_no_misspelt_word; `tst_navigation` test_the_listed_keys_are_the_apps (F7 listed); LaTeX: engine `latex_syntax::prose::tests`, `latex_syntax::language::tests`, `latex_language_test` LatexLanguage.ReadsProseAndTheDocumentsLanguage |
| ED-30 | `tst_insert` test_tab_through_the_projects_theorem, test_tab_out_of_a_proof, test_tab_through_a_tables_cells, test_insert_menu_items_are_made_in_the_menu; `tests/qml/tst_inserts.qml` (the stops of each insert), test_a_theorems_name_is_left_out; `tests/qml/tst_typing_helpers.qml` test_places_in_their_order; `article_test` ArticleSetup.HowTheProjectsOwnTheoremsAreCalled |
| ED-31 | `tests/qml/tst_section_moves.qml`; `tst_sections` test_alt_down_on_a_heading_moves_its_section, test_a_section_stays_in_its_parent, test_on_the_pages_too; `tst_page_menu` test_nothing_to_move_at_the_start; LaTeX: `tst_latex_editor` test_alt_down_moves_a_section, `tests/qml/tst_section_moves.qml` test_latexs_sections |
| ED-32 | `tst_comment_lines` test_ctrl_slash_comments_lines, test_not_on_the_pages; both languages: `tst_both_languages` test_comment_a_line |

### 3. Syntax colouring and completion

| ID | Tests |
|---|---|
| SY-01, SY-02 | `highlight_positions.rs`, `typst_highlighter_test`; LaTeX: engine `latex_syntax::highlight::tests`, `latex_corpus.rs`, `latex_language_test` LatexLanguage.ColoursFromTheSyntaxTree |
| SY-03 | `typst_highlighter_test` ReplacingAllTheTextColoursTheNewText, SaysWhenItHasColouredAParse, TheTextItemCanBeToldToDrawItsColours; manual: a file opened in a project with many files shows its colours without typing |
| SY-04, SY-05 | `tst_formatting` test_completion_on_hash, test_completion_matching, test_completion_narrows_and_closes, test_undo_after_a_completion; LaTeX: `tst_latex_editor` test_a_command_completes, test_maths_commands_in_math, test_begin_brings_its_end, `latex_ide_test` LatexIde.*, engine `latex_syntax::context`, `latex_syntax::definitions`, `ffi::latex_editing` |
| SY-07 | `tst_param_card`, `inspect.rs` documentation_comes_as_plain_text |
| SY-06 | `tst_formatting` test_reference_offers_labels; LaTeX: `tst_latex_editor` test_references_and_citations_complete |
| SY-08 | `tst_insert` test_reference_completions_say_what_they_read; `label_reading.rs`; `typst_world_test` World.SaysWhatReferencesToLabelsRead; `labels_test` BibTeX.CitationReadingIsAuthorsAndYear; `tst_insert` test_citation_completes_bib_keys (authors, year and title) |
| SY-09 | `typst_highlighter_test` SpeakerNotesHaveAColourOfTheirOwn |
| SY-10 | `tst_hints` test_the_parameter_card_goes_beside_the_code, `tests/qml/tst_param_place.qml` |
| SY-11 | `tst_citations` test_at_asks_for_references; `tests/qml/tst_typing_helpers.qml` test_what_asks_for_completions, test_what_narrows_the_list; LaTeX: `tst_latex_editor` test_references_and_citations_complete, `tests/qml/tst_typing_helpers.qml` test_latexs_triggers |

### 4. Compiling and the preview

| ID | Tests |
|---|---|
| CP-01, CP-02 | `tst_source_editor` test_typing_compiles, `typst_world_test` Compiler.*; LaTeX: `latex_world.rs` (the corpus built and edited, timings), `tst_latex_preview` test_an_article_previews_and_follows_an_edit, test_a_preamble_edit_says_it_rebuilds_everything, `document_test` Compiler.SaysASlowCompileAndBringsTheLateDiagnostics |
| CP-03 | `tst_source_editor` test_error_count_shows, `tst_project` test_errors_keep_the_pages |
| CP-04 | `tst_app_misc` test_no_pages_yet; manual: the explanation reads well (`NoPages.qml`) |
| CP-05 | `tst_app_misc` test_only_changed_pages_redrawn |
| CP-06 | `page_images_test` PageSource.KnowsWhichPagesAreOnScreen |
| CP-07 | `tst_page_mouse` test_ctrl_wheel_zooms, test_zoom_limits, test_pages_get_wider_with_zoom, `tst_layouts` test_zoom_in_every_layout |
| CP-08 | `tst_page_mouse` test_wheel_scrolls_the_pages |
| CP-09 | `relayout_positions.rs`, `relayout.rs` |
| CP-10 | Manual: Settings → Packages and fonts → system fonts; after a restart a system font is usable |
| CP-11 | Manual (needs the network): `#import "@preview/…"` downloads once into the data folder's `packages` |
| CP-12 | `tst_project` test_bibliography_and_include_compile |
| CP-13 | `tst_project`, `tst_page_motion_hard`, `caret_positions.rs`, `relayout_positions.rs` |
| CP-14, CP-15 | `tst_errors`, `shown_errors.rs`, `page_carets_test` APointOnOldPagesIsAPlaceInTheTextNow, `text_test` EditMap (insertions too); `tst_errors` test_the_card_stays_inside_the_view; LaTeX: `latex_world.rs` errors_are_placed_in_the_source_and_warnings_come_later, typed_a_key_at_a_time_the_carets_stay, `tst_latex_preview` test_an_error_shows_in_the_source_and_on_the_pages, test_warnings_come_once_the_typing_pauses; LaTeX's box warnings: `tst_latex_start` test_box_warnings_are_hidden_until_shown, `document_test` Diagnostics.BoxWarningsAreTold, engine `latex_world` a_box_too_full_is_a_warning; both languages: `tst_both_languages` test_an_error_is_listed |
| CP-16 | `tst_page_mouse` test_fit_width_and_fit_page, test_the_sideways_bar_shows_while_wider |
| CP-17 | `tst_errors` test_a_badge_while_the_pages_are_behind (the state where even marked code does not compile is set on a badge of its own: no document reliably reaches it) |
| CP-18 | `tst_reach` test_the_status_bar_names_the_first_error_and_f8_goes_through_them, test_a_packages_problems_are_never_opened_in_the_package, test_no_typing_into_a_file_the_project_has_not; `tests/qml/tst_error_steps.qml` (test_package_files_are_not_gone_to); engine `tests/engine.rs` package_errors_point_at_the_projects_call, package_warnings_without_a_call_stay_in_the_package |
| CP-19 | `tst_reach` test_a_stray_dollar_is_marked_where_it_is, `text_test` StrayDollar.*; LaTeX: `latex_language_test` LatexLanguage.PlacesAMissingDollarAtTheDollarLeftOpen |
| CP-20 | `tests/qml/tst_error_help.qml` test_a_missing_font_says_what_to_do; LaTeX: `tests/qml/tst_error_help.qml` test_texs_common_errors_say_what_they_mean |
| CP-21 | `page_images_test` PageImages.AMissingPageIsEmptyAndSaysNothing, AMalformedIdIsEmptyToo; manual: delete slides of a deck, no "no longer in the document" in the log |

### 5. The shared cursor and the active side

| ID | Tests |
|---|---|
| CU-01, CU-05 | `tst_page_mouse` test_ctrl_enter_switches_sides, `tst_layouts` |
| CU-02…CU-04, CU-06…CU-13, PF-03, PF-04 (LaTeX) | `tst_latex_cursor`, engine `latex::pages::tests`, `latex_world.rs` carets_and_clicks_meet_in_the_source, a_selection_is_drawn_as_an_editors_over_pages, carets_inside_math, `page_geometry::tests` |
| CU-02 | `tst_page_motion` test_caret_follows_source_cursor, `caret_positions.rs` |
| CU-03 | `tst_page_motion` test_caret_in_code, `caret_breaks.rs` |
| CU-04 | `tst_page_editing` test_trailing_space_moves_the_caret, `caret_breaks.rs` |
| CU-06 | `tst_page_mouse` test_click_puts_the_cursor_there, test_click_far_down…, `hit_positions.rs`; both languages: `tst_both_languages` test_a_click_on_the_pages; the LaTeX corpus: `tst_latex_corpus`; beamer's frame text placed where it is drawn: `page_carets_test` ChosenCaret.*, engine `latex_world` a_frames_text_has_carets; XeLaTeX's words: engine `latex_world` xelatex_clicks_land_on_their_character, PhiTeX's `origins::tests::a_native_words_glyphs_have_their_own_bytes` |
| CU-07 | `tst_page_mouse` test_ctrl_click_makes_the_source_active |
| CU-08 | `tst_page_mouse` test_reveal_scrolls_to_the_cursor; manual: the ring pulses |
| CU-09 | `tst_page_motion_hard` test_pages_follow_the_cursor, test_page_down_and_up |
| CU-10 | `tst_page_motion` test_shift_selects_and_escape_clears, `selection_positions.rs` |
| CU-11 | `tst_math_lens` test_carets_inside_math, `math_positions.rs` |
| CU-12 | `tst_math_lens` test_errors_show_in_the_footer |
| CU-13 | `page_carets_test` ACursorAheadOfTheCompileStaysAtTheEndOfWhatShows, `text_test` EditMap |

### 6. Editing on the pages

| ID | Tests |
|---|---|
| PG-01 | `tst_page_editing` test_typing_edits_the_source, `tst_layouts` test_page_side_works_in_every_layout; LaTeX: `tst_latex_pages` test_typing_and_enter_on_the_pages; both languages: `tst_both_languages` test_typing_on_the_pages |
| PG-02 | `tst_page_motion` (right/left through everything, link code), `tst_page_motion_hard` (tables), `tst_page_footnotes`, `footnote_caret.rs`, `tst_real_document` |
| PG-03 | `tst_page_motion` test_down_and_up_visit_every_line, `tst_page_motion_hard` (table across pages, included file), `table_pages.rs`, `tst_page_motion_book` (chapters with a template, headers, outline), `aside.rs`, `tst_real_document` |
| PG-04 | `tst_page_motion` test_home_and_end, `tst_page_motion_hard` test_home_end_in_a_table_cell |
| PG-05 | `tst_page_motion` test_ctrl_down_by_paragraphs |
| PG-06 | `tst_page_motion_hard` test_page_down_and_up, test_shift_page_down_selects |
| PG-07 | `tst_page_motion` test_shift_selects…, test_shift_home_end, `tst_page_motion_hard` test_shift_down_stops_at_the_included_file |
| PG-08 | `tst_page_mouse` test_drag_selects, test_drag_backwards_selects, test_shift_click_extends |
| PG-09 | `tst_page_mouse` test_double_click_selects_a_word, test_triple_click_selects_a_line, test_double_click_and_drag_by_words |
| PG-10 | `tst_page_mouse` test_right_click_outside/inside_the_selection…, `tst_page_menu` test_show_in_source, test_move_item_down_and_up, test_nothing_to_move_at_the_start, test_slide_commands_in_a_slide; `tst_page_menu` test_right_click_on_another_copy_keeps_the_view |
| PG-11 | `tst_page_editing` test_copy_and_paste_use_the_source, test_cut_and_select_all |
| PG-12 | `tst_page_editing` test_enter_*, `caret_breaks.rs`; LaTeX: `tst_latex_pages` test_enter_in_an_item_and_a_table_row, `tests/qml/tst_list_items.qml` test_rows_enter_makes |
| PG-13 | `tst_page_editing` test_shift_enter_breaks_the_line; LaTeX: `tst_latex_pages` test_typing_and_enter_on_the_pages |
| PG-14 | `tst_page_motion` test_shift_selects_and_escape_clears |
| PG-15 | `tst_page_mouse` test_drag_across_files_selects_nothing |
| PG-16 | `tst_page_editing` test_backspace_*; LaTeX: `tst_latex_pages` test_backspace_takes_a_dash |
| PG-17 | `tst_page_menu` test_alt_click_selects_a_sentence, test_help_says_what_the_mouse_does; `tests/qml/tst_block_moves.qml` test_sentences; LaTeX: `tests/qml/tst_block_moves.qml` test_sentences |
| PG-18 | `tst_page_menu` test_drag_a_paragraph_down, test_drag_an_item_up_and_a_paragraph_to_the_end, test_dropped_on_itself_nothing_moves; `tests/qml/tst_block_moves.qml`; `tst_slides` test_step_marks_clear_of_the_handle; `tests/qml/tst_block_moves.qml` test_a_paused_item_dragged_keeps_the_steps; LaTeX: `tst_latex_format` test_drag_a_paragraph_down, `tests/qml/tst_line_moves.qml` test_latexs_lines, test_a_latex_paragraph_under_a_heading |
| PG-20 | `tst_drawing_click`, `drawings_test` (the function around a place, the call in a range); LaTeX: `tst_latex_cards` test_a_click_on_an_image |

### 7. Math lens, 8. Link card

| ID | Tests |
|---|---|
| ML-01…ML-10 | `tst_math_lens` (one or more tests each, named by ID in comments; ML-09 test_the_dollars_stay, ML-10 test_arrows_do_not_open_the_field), `tst_page_motion` test_lens_opens_on_enter_and_closes_with_arrows, `math_positions.rs`; LaTeX: `tst_latex_pages` test_the_lens_opens_on_math, test_the_lens_edits_between_the_delimiters, test_the_lens_knows_an_equations_label, engine `latex_syntax::around`; both languages: `tst_both_languages` test_the_math_lens |
| ML-11…ML-13 | `tst_math_lens` test_a_click_at_a_display_equations_edge_opens_it, test_enter_at_a_display_equations_end_keeps_its_label, test_the_pages_stay_after_an_error_fixed_in_the_dock; `tests/qml/tst_typing_helpers.qml` test_where_a_click_by_an_equation_goes |
| PD-01…PD-08 | `tst_page_dock` (PD-08: test_12_switching_sides_keeps_the_dock), `tst_errors` (PD-06); LaTeX: `tst_latex_pages` test_the_dock_names_where_the_cursor_is |
| LK-01, LK-02 | `tst_link_card` test_opens_on_links, test_field_shows_destination, test_edit_destination_then_come_back, test_field_follows_source_edits, test_edit_label_destination, test_escape_restores; `inspect_test` FindsTheLinkAround…; `link_positions.rs`; LaTeX: `tst_latex_pages` test_the_link_card_edits_the_address, test_remove_link_keeps_the_text, test_new_link_from_a_selection, engine `latex_syntax::around`, `ffi::latex_editing`; both languages: `tst_both_languages` test_the_link_card |
| LK-03 | Manual: the Open button opens the address in the browser |
| LK-04 | `tst_link_card` test_remove_link |
| LK-05 | `tst_link_card` test_typing_edits_body |
| LK-06 | `tst_link_card` test_go_to_label, `link_positions.rs` (label_place); LaTeX: `tst_latex_pages` test_hyperref_goes_to_the_labelled_equation, engine `latex_world` a_label_places_its_element |
| LK-07 | `tst_link_card` test_new_link_from_selection |

### 9. Formatting

| ID | Tests |
|---|---|
| FM-01 | `tst_formatting` test_paragraph_styles, test_quote_style; LaTeX: `tst_latex_format` test_paragraph_styles, engine `latex_syntax::format_blocks` |
| FM-02…FM-05 | `tst_formatting` test_inline_shortcuts, test_more_styles_and_toggle_off, test_word_at_the_cursor, test_inside_a_word…; `format_positions.rs`; LaTeX: `tst_latex_format` test_bold_on_and_off, test_strike_loads_its_package, engine `latex_syntax::format`; both languages: `tst_both_languages` test_bold |
| FM-06, FM-07 | `tst_formatting` test_lit_and_faded_buttons, test_format_in_code_does_not_apply |
| FM-08 | `tst_formatting` test_lists_toggle, `tst_toolbar_tools` test_a_tight_list_from_paragraphs, `format.rs` lists_from_paragraphs_are_tight; LaTeX: `tst_latex_format` test_paragraph_styles |
| FM-09 | `tst_formatting` test_inline_shortcuts (math), test_display_math |
| FM-10 | `tst_formatting` test_link, test_link_on_an_address, `tst_toolbar_tools` test_link_popover, test_link_needs_an_address, `tests/qml/tst_inserts.qml` test_a_link_from_address_and_text, `tst_toolbar_tools` test_popovers_have_a_card_under_their_button |
| FM-11 | `tst_formatting` test_inline_shortcuts (footnote) |
| FM-12 | `tst_formatting` test_reference_offers_labels |
| FM-13 | `tst_formatting` test_figure, test_image_size_choice; manual: the image file dialog |
| FM-14 | `tst_formatting` test_table, `tst_toolbar_tools` test_table_grid, test_table_grid_stays_in_bounds, `tests/qml/tst_inserts.qml` test_a_table_of_any_size, `tst_toolbar_tools` test_popovers_have_a_card_under_their_button, test_table_grid_by_the_mouse ("3 columns × 4 rows"); LaTeX: `tst_latex_format` test_a_table_from_the_toolbar, `tests/qml/tst_latex_inserts.qml` test_a_table_and_a_link |
| FM-15 | `tst_layouts` test_format_shortcut_in_every_layout |
| FM-16 | `tst_toolbar_tools` test_the_list_hint_shows_once, test_no_hint_in_a_list_already; `authorship_test` Settings.RoundTripAndClamp |
| FM-17 | `tst_hints` test_greyed_buttons_say_why |

### 10. Layouts, panels and zoom

| ID | Tests |
|---|---|
| LY-01…LY-05, LY-14 | `tst_layouts` |
| LY-06, LY-07 | `tst_layouts` test_side_panels |
| LY-08 | `tst_layouts` test_zoom_in_every_layout, `tst_page_mouse` test_zoom_shortcuts… |
| LY-09 | Manual: the window and the task bar show typstuff's icon at small and large sizes |
| LY-10 | `tst_app_misc` test_edit_menu_actions, test_dialogs_open, `tst_layouts` test_left_and_right_walk_the_menus; manual: each menu opens and shows its shortcuts |
| LY-11, LY-12 | `tst_app_misc` test_dialogs_open, `tst_navigation` test_keyboard_shortcuts_are_listed, `tests/qml/tst_typing_helpers.qml` test_the_shortcuts_list; manual: read them; `tst_navigation` test_the_listed_keys_are_the_apps, test_edit_go_to_opens_the_line_box (AppTest.shortcutKeys); LaTeX's licence: `tst_latex_start` test_the_about_box_states_the_agpl, `report_files_test` BuildInfo.TheSourceIsTheCommitsTree |
| LY-13 | Manual: Help → Typst documentation opens typst.app/docs in the browser; LaTeX: `tst_latex_editor` test_the_documentation_is_latexs |
| LY-15 | `tst_single_page` |
| LY-16 | `tst_single_page` test_a_page_sits_in_the_middle |
| LY-17…LY-19 | `tst_go_to` test_ctrl_g_on_the_pages_moves_the_cursor (continuous pages: the cursor and the source follow); `tst_slides` test_ctrl_g_takes_the_cursor_to_the_slide, test_typing_a_number_goes_to_that_slide (the hint); `tst_single_page_long` test_the_page_strip, test_the_wheel_over_the_strip_turns_pages, test_ctrl_g_goes_to_a_page, test_shift_wheel_turns_five_pages; `authorship_test` Settings.RoundTripAndClamp (the strip remembered) |
| LY-20…LY-22 | `tst_reach` test_f6_goes_round_the_areas, test_alt_letters_open_the_menus; manual: Tab from the rail to the toolbar shows the ring |
| LY-23 | `tst_reach` test_one_width_for_the_side_panels, `authorship_test` Settings.RoundTripAndClamp |
| LY-24 | `tst_layouts` test_page_thumbnails_item_in_both_modes |
| LY-25 | `tst_toolbar_tools` test_a_tip_goes_when_a_menu_opens; `tst_sections` test_no_outline_tip_from_a_menu_closing |
| AI-01…AI-05 | `tst_ai` (a stand-in agent, `tests/app/data/fake_agent.py`, through the relay and the MCP server), `ai_test` (the commands, the MCP answers), `ai_library.rs`, `text_test` AiCalls, `project_test` OpeningAProjectRenamesItsOldAppFolder and AppFolder.* (the history folder of the old name); manual: with Claude Code installed, `#ai[…]`, Send; LaTeX: `tst_latex_ai`, engine `latex_ai.rs`, `text_test` LatexAiCalls.*, `tests/qml/tst_ai_text.qml` test_latex_answers |
| AI-06…AI-08 | `tst_ai` test_7…test_9c (the thread, the box and its context, Accept then Ctrl+Z, Reject, the refusal of an `old_text` that occurs twice), `ai_test` AiEdit.OldTextOccursOnce; manual: with Claude Code installed, ask for a change in the AI panel |
| AI-09…AI-11 | `tst_ai` test_9d (marks and the source's card, Accept all), test_9z (edits kept across a reopening, Reject all), test_9f (Stop), test_9g (Ctrl+Shift+A with the selection, the right button's Improve the writing, Ask AI to fix on an error's card); manual: the Problems list's sparkles |

### 11. Navigation

| ID | Tests |
|---|---|
| NV-01, NV-02 | `tst_navigation` test_outline_*, `text_test` Outline.*; LaTeX: engine `latex_syntax::outline::tests`, `latex_corpus.rs`, `latex_language_test` LatexLanguage.Outlines*, `tst_latex_source` test_the_outline_reads_across_includes; both languages: `tst_both_languages` test_the_outline |
| NV-03 | Manual (two devices): the outline shows a dot in each person's colour by their section |
| NV-04, NV-08 | `tst_navigation` test_problems |
| NV-05, NV-06 | `tst_navigation` test_search, test_ctrl_shift_f_takes_the_selection, test_search_escape_goes_back |
| NV-07 | `tst_navigation` test_palette, test_palette_files_and_commands |
| NV-09 | `tst_source_editor` test_line_and_column |
| NV-10, NV-11 | `tst_find` test_ctrl_f_finds_in_the_file, test_typing_finds_from_the_cursor, test_find_options, test_matches_marked_in_source_and_pages; `search_test` Search.MatchCaseAndWholeWord, MatchesDoNotOverlap, test_find_marks_go_with_their_file; `tests/selection.rs` text_shown_on_several_pages_is_selected_alone_on_each |
| NV-12 | `tst_find` test_replace_in_the_file, test_replace_with_no_match, test_replace_bar_keyboard, test_replace_keeps_the_case, test_replace_lowercases_for_a_lowercase_match; `search_test` Search.ReplacementsTakeTheMatchsCase, CaseLikeLowercaseMatch, CaseLikeEdgeCases; `search_test` Search.ReplacementEdits*; `tst_find` test_undo_of_replace_all_goes_to_the_change |
| NV-13 | `tst_find` test_project_search_options_and_counts; `search_test` Search.PreviewsAreCutAtWords, CountsPerFile, EveryMatchAndOptions, ALineOfSeveralCountsThem; `tst_find` test_project_counts_agree |
| NV-14 | `tst_find` test_f3_steps_the_project_search, test_project_replace; `file_undo_test` FileUndo.ARecordedEdit*, RecordedStepsAreCapped; `tst_find` test_project_replace_undo_and_other_files, test_replace_toggle_focuses_its_field, test_project_replace_keeps_the_case |
| NV-15 | `tst_insert` test_palette_labels_say_what_they_mark; `label_reading.rs`; `tst_insert` test_palette_in_an_article; `tests/qml/tst_typing_helpers.qml` test_the_palettes_order; LaTeX: `tst_latex_editor` test_the_palette_says_what_labels_mark, `latex_ide_test` LatexIde.ReadsWhatLabelsMark |
| NV-16, NV-17 | `tst_reach` test_the_top_bar_names_the_cursors_section, test_the_pages_follow_a_file_change; LaTeX: `tst_latex_editor` test_the_top_bar_names_the_section |
| NV-18 | `tst_go_to` test_ctrl_g_goes_to_a_line |
| NV-19 | `tst_navigation` test_the_outline_is_filtered; `text_test` Outline.FigureCaptionsArePlainText |
| NV-20 | `tst_sections` test_outline_menu_moves_a_section, test_outline_drag_moves_a_section; LaTeX: `tests/qml/tst_section_moves.qml` test_latexs_sections |

### 12–15. Sessions, cursors, committing, conflicts

These need several devices and a network; the C++ session tests run two devices in one process
over a local DHT node.

| ID | Tests |
|---|---|
| LS-01, LS-02, LS-09 | `tst_app_misc` test_session_offline, `session_test` Invites.* |
| LS-03, LS-05, LS-06 | `session_test` TwoDevicesEditTogether |
| LS-04 | Manual: `TYPSTUFF_JOIN=<code> typstuff <folder>` joins once the project opens |
| LS-07 | `tst_app_misc` test_session_offline (leave); `session_test` TwoDevicesEditTogether (the other leaves) |
| LS-08 | Manual (two devices on different commits): listed in Share, "On commit …", not synced |
| LS-10 | Manual: Settings → Network fields are used on the next session (`mesh_config.cpp`) |
| LS-11 | `session_test` Parts.* |
| RC-01, RC-02, RC-05 | `session_test` TwoDevicesEditTogether (cursors reach the peer), APeersCursorShowsOnLaTeXPages; manual: the colours on both sides |
| RC-03 | Manual: Settings → Collaboration → names on/off |
| RC-04 | `tst_app_misc` test_cursors_on_pages_toggle |
| CM-01, CM-05 | `session_test` TheScribeCommitsPerAuthorAndMergesWithTheRemote, `attribution_test` |
| CM-02, CM-03 | `session_test` (short intervals); manual: with the default 30 s / 60 s |
| CM-04, CM-06 | `tst_project` test_save_and_push_and_history |
| CM-06 | `tst_app_misc` test_save_icon_states, test_save_icon_without_a_remote; `session_test` WithoutARemoteSavingCommitsAndSaysSo |
| CM-07 | `tst_project` test_push_preview, test_save_popover_opens_on_hover |
| CM-08 | `publish_test` PublishReportsDivergenceAndMergesTexts, FastForward…, `git_test` PushIsRejected… |
| CM-09 | Manual: a clone without push access keeps editing; a peer who can commits |
| CM-10, ST-08 | Manual: Settings → When quitting → push; quit with unpushed edits, the push happens within 15 s |
| CM-11 | `project_test` ProjectStartsFromTheCommitAndCountsTheWorkingTreeAsLocal |
| CM-12 | `tst_feedback` test_first_save_says_it_pushed, test_a_failed_push_says_so, test_saving_a_plain_folder_says_saved |
| CF-01 | `project_test` RemoteChangesReachTheProjectsEditors, `publish_test` PublishReportsDivergence… |
| CF-02, CF-03 | `tst_app_misc` test_conflict_cards, `text_test` Conflicts.FindsBlocksAndResolves |
| CF-04 | Manual: with a conflict card open, Save and push waits until it is resolved |

### 16–18. Authorship, history, settings

| ID | Tests |
|---|---|
| AU-01, AU-02 | `tst_app_misc` test_author_margin, `authorship_test` |
| AU-03 | `tst_project` test_identity |
| HI-01…HI-04 | `tst_project` test_save_and_push_and_history, test_history_filters, `authorship_test` History.* |
| HI-05 | `commit_diff_test` AFirstCommitListsItsFilesBySize |
| HI-06 | `tst_project` test_preview_a_commit; `tst_slide_follow` test_history_preview_counts_pages; LaTeX: `tst_latex_preview` test_a_past_commit_previews |
| HI-07, HI-08 | `tst_project` test_compare_and_restore, `project_test` ReplacedTextsReachTheEditors… |
| HI-09 | `authorship_test` History.GroupsPushesAndLabelsTimes, History.CollapsesSavesInARow, `tst_feedback` test_history_rows, test_a_rows_numbers_are_its_diffs |
| ST-01 | `tst_app_misc` test_dialogs_open; manual: each page of the dialog; LaTeX: `tst_latex_start` test_the_settings_page, `tst_app_misc` test_settings_fit_the_dialog (its LaTeX page), `text_test` Settings.LatexsEngineAndTexLive, `backends_test` TexLivesFolderGoesFirstOnThePath, engine `latex::program` |
| ST-02 | `authorship_test` Settings.RoundTripAndClamp, `tst_layouts` test_layout_is_remembered |
| ST-03 | `tst_project` test_identity (TYPSTUFF_NAME, TYPSTUFF_EMAIL); every app test runs with TYPSTUFF_NETWORK=off |
| ST-04 | `data_folder_test` DataFolder.*; the app tests use TYPSTUFF_DATA_DIR |
| ST-05 | Manual: the "typstuff (Dev)" desktop entry starts the local build |
| ST-06, ST-07 | `app_screenshot` |

### 19. Page-side widgets, 20. Performance

| ID | Tests |
|---|---|
| WG-01…WG-10 | `tst_page_cards` (which card opens where, placement, an edit through each card), `tests/qml/tst_cards.qml`, `tst_tables.qml`, `inspect_positions.rs`, `inspect_test`, `labels_test`; LaTeX: `tst_latex_format` test_the_footnote_card, test_the_reference_card, test_the_style_panel, engine `latex_syntax::preamble`; LaTeX (phase 12): `tst_latex_cards` (the spacer markers, the generated card, a heading's label chip, the inspector on `\hypersetup`, the figure card, the table strip), `tests/qml/tst_cards.qml` test_latexOptions, `tst_latex_figure.qml`, `tst_latex_tables.qml`, engine `latex_syntax::params`, `latex_syntax::around` a_heading_is_labelled_by_the_label_after_it |
| WG-07 | Also manual: the figure card's Replace… file dialog |
| WG-08 | Also `tst_page_cards` test_footnote_field_wraps |
| WG-09 | Also `tst_page_cards` test_style_panel_size_fields_show_their_number |
| WG-11 | `tst_page_cards` test_marks_open_their_cards, test_plain_text_has_no_mark |
| WG-12, WG-13 | `tst_page_cards` test_table_tools_are_grouped_icons_with_tips_above, test_a_markers_tip_is_beside_it |
| WG-14, WG-15 | `tst_hints` test_the_style_panel_says_which_rule_applies, test_a_deck_says_where_its_text_size_is, `tests/qml/tst_style_scopes.qml` |
| PF-01…PF-04, PF-06 | `tst_performance` (bounds several times the measured times); `tests/qml/tst_slides.qml` test_a_long_document_without_slides; `typst_world_test` World.DrawsASelectionOverManyPages; LaTeX: `tst_latex_performance` (a 330 KB article: the times printed, "perf …"), `tst_latex_corpus`, engine `latex_syntax::cache` |
| PF-05 | By design (`docs/design.md`): colours, styles, history and past commits are read on other threads; `tst_performance` fails if typing in a 330 KB file stalls |

### 22. Slide decks

| ID | Tests |
|---|---|
| SL-01 | `tst_slides` test_move_duplicate_and_delete_are_one_step_each, test_select_a_slide, test_outside_a_slide_nothing_changes, test_palette_lists_the_slide_commands; `tests/qml/tst_slides.qml` (slides read from the source, delete, duplicate, move); `tst_slides` test_dock_delete_stays_in_place, test_escape_after_a_page_menu; `tst_slide_follow` test_pages_follow_a_slide_duplicated_from_the_outline, test_pages_follow_a_new_slide_and_a_move; `tst_slides` test_palette_greys_slide_commands_outside_a_slide, test_slide_commands_say_so_with_undo; `tests/qml/tst_inserts.qml` test_menu_order_for_a_deck_and_an_article; `tst_slides` test_insert_menu_puts_the_slides_first, test_ctrl_alt_arrows_move_the_slide; `tst_navigation` test_keyboard_shortcuts_are_listed (Ctrl+Alt+Up / Down listed); Beamer: `tst_latex_slides` test_slide_commands |
| SL-02 | `tst_slides` test_new_slide_with_steps_goes_after_the_slide; `tests/qml/tst_slides.qml` test_new_slides; `tst_slides` test_tab_goes_through_a_new_slides_places, test_tab_after_leaving_a_new_slide_is_tab; `snippet_stops_test` SnippetStops.*; `tests/qml/tst_slides.qml` test_new_slides (the last stop after the slide); Beamer: `tst_latex_slides` test_new_slide_with_steps, `tests/qml/tst_slides.qml` test_beamer_new_slides_and_notes |
| SL-03 | `tst_slides` test_outline_menu_moves_a_slide, test_outline_drag_moves_a_slide; `tests/qml/tst_slides.qml` test_move_to_the_end; `tst_slide_follow` test_outline_menu_marks_its_row_and_offers_undo |
| SL-04 | `tst_slides` test_counter_shows_slide_and_step, test_next_slide_skips_the_steps, test_typing_a_number_goes_to_that_slide, test_ctrl_g_takes_the_cursor_to_the_slide; `tst_slide_follow` test_next_slide_from_the_source, test_next_slide_from_the_outline_with_continuous_pages, test_the_arrows_keep_the_cursor_in_the_slide_shown; `tst_slide_follow` test_the_page_follows_the_source_cursor_to_another_slide, test_typing_before_a_slide_leaves_the_page_looked_at, test_undo_of_a_duplicate_shows_the_cursors_slide, test_the_arrows_stay_put_as_the_counter_changes, test_next_slide_on_continuous_pages_moves_the_caret; `tst_slides` test_page_arrows_say_their_way; Beamer: `tst_latex_slides` test_frames_and_their_steps; Beamer's frame forms: `tests/qml/tst_slides.qml` test_beamer_frame_forms |
| SL-05 | `text_test` Outline.SlidesMadeByCalls, Outline.RepeatedSlidesShowTheirFirstWords, Outline.EmptySlideTitleIsUntitled; `tst_slides` test_outline_tooltip_and_untitled_slide; `tst_feedback` (the commit tip under its row); Beamer: `tst_latex_slides` test_the_outline_names_the_frames; Beamer's first words: engine `latex_syntax::outline` frames_keep_their_first_words_and_the_command_form_is_one |
| SL-06 | `tst_slides` test_steps_are_marked_on_the_pages, test_steps_past_the_slides_pages_are_marked; `tst_slide_subslides` test_the_mark_shows_every_step, test_the_dock_shows_every_step, test_pages_too_many_are_taken_away, test_not_offered_out_of_typslides; `tests/qml/tst_slide_count.qml` (highest step of a specification, nested reveals not counted, `subslides:` written in each form of the call, changed, lowered, taken away, nothing offered out of typslides); `tests/qml/tst_slides.qml` test_steps_of_a_slide, test_step_marks_clear_of_the_handle; `tests/qml/tst_slides.qml` test_step_marks_at_one_height_merge; Beamer: `tst_latex_slides` test_steps_are_marked, `tests/qml/tst_slides.qml` test_beamer_frames_and_their_steps |
| SL-07 | `tst_slides` test_reveal_from_step_in_the_dock, test_reveal_has_nothing_to_do_on_a_slides_own_line; `tests/qml/tst_slides.qml` test_reveal_*; `tests/qml/tst_reveal.qml` (uncover in code, arguments wrapped alone, list items after their marker, #pause steps moved by pauses, nested content after a pause); `tests/qml/tst_reveal.qml` test_the_uncover_around_a_call_is_the_captions, test_the_step_typed_is_checked; Beamer: `tst_latex_slides` test_reveal_from_step, `tests/qml/tst_beamer_reveal.qml` |
| SL-08 | `tst_slides` test_footnote_hint_on_animated_slides; `tests/qml/tst_slides.qml` test_animated_slides; manual: the footnote button's tip |

### 23. Bug reports

`report_*_test.cpp` make `typstuff_report_tests`.

| ID | Tests |
|---|---|
| BR-01 | `tst_bug_report` test_setting_shows_the_button, test_settings_checkbox, `authorship_test` Settings.MissingFieldsComeFromTheDefaults |
| BR-02 | `tst_bug_report` test_record_type_click_and_save, test_shortcut, test_snapshot |
| BR-03 | `tst_bug_report` test_recording_across_a_file_switch, `report_events_test` Recording.*, PasswordField.*, LogCapture.* |
| BR-04 | `tst_bug_report` test_record_type_click_and_save, test_discard_writes_nothing |
| BR-05 | `tst_bug_report` test_record_type_click_and_save, `report_files_test` (ProjectState, ProjectGit, ReportWriter, ReportText, Environment), `report_repro_test` ReproTest.*; manual: a generated `tst_repro.qml` runs with `typstuff_app_tests -input`, and Show bug reports opens the folder |
| BR-06 | `tst_bug_report` test_opening_another_project_stops_it, `report_events_test` Recording.KeepsAtMostItsLimit…, LogCapture.KeepsAtMostItsLimit…, `report_files_test` ReportWriter.LeavesNothingWhenItFails |
