#pragma once

#include "document/document_types.hpp"

#include <vector>

struct PtHighlights;

namespace typstuff::typst {

// The engine's highlights (pt_highlight's, pt_latex_highlight's) as typstuff's, freeing them;
// none for null.
[[nodiscard]] std::vector<document::Highlight> takeHighlights(PtHighlights *found);

} // namespace typstuff::typst
