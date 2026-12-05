/* typstuff's LaTeX: its syntax as typstuff reads it, and (in a build with the engine's latex
 * feature, TYPSTUFF_LATEX) its documents built by PhiTeX. The same conventions as
 * typstuff_typst.h, whose types (PtHighlights, PtImage, PtCaret) and pt_string_free these use. */
#ifndef TYPSTUFF_LATEX_H
#define TYPSTUFF_LATEX_H

#include "typstuff_typst.h"

#ifdef __cplusplus
extern "C" {
#endif

/* Highlighting for a LaTeX text, from typstuff's LaTeX syntax tree: tagged UTF-16 ranges, in
 * order, not overlapping (pt_highlights_*, the tags typstuff's). */
PtHighlights *pt_latex_highlight(const char *utf8, size_t len);

/* ---- LaTeX's syntax (typstuff's own reading, no TeX engine) ------------------------------ */

/* These parse a LaTeX text and return a JSON string, freed with pt_string_free, or NULL for text
 * that is not UTF-8. Positions are UTF-16. */

/* The outline: [{kind: "heading" | "figure" | "label" | "include", position (where its line
 * starts), line (from 1), level (headings: \part 1 ... \subparagraph 7, a beamer frame 8), text
 * (a heading's or caption's words, a label's name, an included file's name as written), slide (a
 * beamer frame)}], in order. */
char *pt_latex_outline(const char *utf8, size_t len);
/* Every label named: [{name, start, end (the name's), command (where the command naming it
 * starts), definition (\label, else a reference)}], in order. */
char *pt_latex_labels(const char *utf8, size_t len);
/* The prose, for spell checking: [[start, end], ...], in order. */
char *pt_latex_prose(const char *utf8, size_t len);
/* The language the document is written in, as a dictionary's name ("de", "en_GB"), from
 * polyglossia, babel or the class's options; NULL when it does not say. Not JSON. */
char *pt_latex_language(const char *utf8, size_t len);
/* What is at a UTF-16 position, for the editor: {mode: "prose" | "math" | "verbatim" |
 * "comment", environment (the innermost around it, or null), command ({start, end, name}: the
 * command name the position ends or is inside, or null), argument ({command, index, optional,
 * role: "environment" | "reference" | "label" | "citation" | "file" | "package" | "", start,
 * end (its inside)}: the argument it is in, or null)}. */
char *pt_latex_context(const char *utf8, size_t len, size_t position);
/* What the text defines: [{defines: "command" | "environment", name ("\foo", "lemma"), detail,
 * arguments, nameStart, nameEnd, start, end}], in order. */
char *pt_latex_definitions(const char *utf8, size_t len);
/* The commands and environments offered before a document defines any: {commands: [{name,
 * apply (a snippet: ${name} a place to type), detail, math}], environments: [{name, detail,
 * math, line (what a line of its body starts with: "\item ")}]}. */
char *pt_latex_catalog(void);
/* What surrounds a UTF-16 position, in pt_inspect's shape: {leaf: "", mode, calls (commands and
 * environments, innermost first: {name ("\\href", "figure"), range, callee, environment, ...}),
 * reference ({range, name, nameRange, form: "ref" | "cite"} for the key a \\ref or \\cite
 * argument is on, or null), labelled ({kind: "equation" | "figure" | "table", range, label:
 * {range, name} | null, insert (where a \\label goes)} or null), generated: null}, and math
 * ({start, end, innerStart, innerEnd, block}: inside, without its delimiters) and link ({start,
 * end, targetStart, targetEnd, bodyStart, bodyEnd, hasBody, label}: \\href, \\url,
 * \\hyperref) or null. */
char *pt_latex_inspect(const char *utf8, size_t len, size_t position);
/* The format bar on LaTeX, as pt_format_styles and pt_format_apply on Typst: the styles at a
 * UTF-16 position (from the commands and environments around it), and the edit a command
 * makes (\textbf{...}, \section{...}, itemize...; pt_edit_package names a package it needs). */
/* The preamble's settings, for the style panel: [{group: "class" | "geometry" | "hyperref" |
 * "length" | "font", start, end (the command holding them), list ({start, end, text}: its
 * key=value list's inside, where items are added; null without one), items: [{key: {start,
 * end, text}, value: {start, end, text} | null}]}], in order. */
char *pt_latex_preamble(const char *utf8, size_t len);
/* The text of the project's typstuff.sty (\ai{...} and \aiconversation{...}: typstuff's AI
 * requests, adding nothing where the document is compiled elsewhere); static, not freed. */
const char *pt_latex_ai_package(void);
int pt_latex_format_styles(const char *utf8, size_t len, size_t position, PtStyles *out);
PtEdit *pt_latex_format_apply(const char *utf8, size_t len, size_t start, size_t end, int command,
                              int level);

/* ---- LaTeX documents built by PhiTeX (only in a build with the latex feature) ----------- */

/* A project's LaTeX document: its files, and one PhiTeX session for its main file, each build
 * an edit of the last. cache_dir keeps the formats PhiTeX makes; threads build in parallel.
 * Paths are project paths; positions UTF-16. Functions that fail return a PT_ERR_* code, and
 * pt_latex_world_last_error says why, for the user (compile's "LaTeX needs TeX Live", "LuaLaTeX
 * is not supported yet"). Use a world from one thread at a time. */
typedef struct PtLatexWorld PtLatexWorld;
typedef struct PtLatexResult PtLatexResult;
/* allow_downloads: without TeX Live, LaTeX's packages are fetched from Shelf (PhiTeX's TeX Live in
 * packs, shelf.phitex.org) as a document needs them, and kept in cache_dir; 0: say TeX Live is
 * needed. default_program: the engine of a document that names none with % !TEX program,
 * "pdflatex" or "xelatex" (another fails). */
PtLatexWorld *pt_latex_world_new(const char *cache_dir, size_t threads, int allow_downloads,
                                 const char *default_program);
void pt_latex_world_free(PtLatexWorld *world);
const char *pt_latex_world_last_error(const PtLatexWorld *world);
int pt_latex_world_set_main(PtLatexWorld *world, const char *path);
int pt_latex_world_set_text(PtLatexWorld *world, const char *path, const char *utf8, size_t len);
int pt_latex_world_edit(PtLatexWorld *world, const char *path, size_t start, size_t end,
                        const char *utf8, size_t len);
int pt_latex_world_set_bytes(PtLatexWorld *world, const char *path, const uint8_t *data,
                             size_t len);
int pt_latex_world_remove(PtLatexWorld *world, const char *path);
/* 1 when the next build will be slow: the first (a format may be made), or after the preamble
 * changed (everything is built again). */
int pt_latex_world_slow_build_ahead(const PtLatexWorld *world);
/* NULL when it could not build at all (pt_latex_world_last_error says why). */
PtLatexResult *pt_latex_world_compile(PtLatexWorld *world);
/* The build's diagnostics with its warnings at their places, made now (an edit's build leaves
 * them for when the typing pauses): [{error, message, hints, path, start, end}], freed with
 * pt_string_free; NULL when the build had them all already. */
char *pt_latex_world_warnings(PtLatexWorld *world, const PtLatexResult *result);

void pt_latex_result_free(PtLatexResult *result);
size_t pt_latex_result_page_count(const PtLatexResult *result);
int pt_latex_result_page(const PtLatexResult *result, size_t page, double *width, double *height,
                         uint64_t *hash);
/* Drawn on white, RGBA (premultiplied: opaque); free with pt_image_free. Renders lock. */
PtImage *pt_latex_result_render_page(const PtLatexResult *result, size_t page,
                                     float pixels_per_point);
/* The build's PDF, owned by the result; PT_ERR_NOT_FOUND when it made none. */
int pt_latex_result_pdf(const PtLatexResult *result, const uint8_t **data, size_t *len);
size_t pt_latex_result_diagnostic_count(const PtLatexResult *result);
/* strings[0..2]: its message, hints and path (empty: a package's, at no place), owned by the
 * result. */
int pt_latex_result_diagnostic(const PtLatexResult *result, size_t index, int *error,
                               size_t *start, size_t *end, const char **strings);
int pt_latex_result_uses(const PtLatexResult *result, const char *path);
/* Where the pages show the source, from PhiTeX's glyph origins (as pt_result_carets,
 * pt_result_selection and pt_result_position_at do for Typst): a position of a project file
 * once on each page that shows it (the glyph there; in code, faded, at the text that comes
 * next), a range drawn as an editor's selection, and the place nearest a point on a page (*path
 * owned by the result; *aside 1 when a macro made the glyph there: a running head, a number). */
size_t pt_latex_result_carets(const PtLatexResult *result, const char *path, size_t position,
                              PtCaret *out, size_t capacity);
size_t pt_latex_result_selection(const PtLatexResult *result, const char *path, size_t from,
                                 size_t to, PtArea *out, size_t capacity);
/* Where the element a label marks starts (its environment, else the heading before its \label):
 * *path (owned by the result) and *position (UTF-16); PT_ERR_NOT_FOUND for no such label. */
int pt_latex_result_label_place(const PtLatexResult *result, const char *name, const char **path,
                                size_t *position);
int pt_latex_result_position_at(const PtLatexResult *result, size_t page, double x, double y,
                                const char **path, size_t *position, int *exact, int *aside);
int pt_latex_result_source_text(const PtLatexResult *result, const char *path,
                                const char **text, size_t *len);

#ifdef __cplusplus
}
#endif

#endif
