#include "typst/highlights.hpp"

#include <typstuff_typst.h>

namespace typstuff::typst {

static_assert(PT_TAG_ERROR == static_cast<int>(document::HighlightTag::Error),
              "PT_TAG_* and HighlightTag list the same tags in the same order");

std::vector<document::Highlight> takeHighlights(PtHighlights *found) {
    if (found == nullptr)
        return {};
    std::vector<document::Highlight> highlights;
    const std::size_t count = pt_highlights_count(found);
    highlights.reserve(count);
    for (std::size_t i = 0; i < count; ++i)
        highlights.push_back({static_cast<qsizetype>(pt_highlights_start(found, i)),
                              static_cast<qsizetype>(pt_highlights_end(found, i)),
                              static_cast<document::HighlightTag>(pt_highlights_tag(found, i))});
    pt_highlights_free(found);
    return highlights;
}

} // namespace typstuff::typst
