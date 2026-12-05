#include "document/document_world.hpp"

#include <algorithm>

namespace typstuff::document {

bool CompiledDocument::failed() const {
    const std::vector<Diagnostic> &all = diagnostics();
    return std::any_of(all.begin(), all.end(), [](const Diagnostic &d) { return d.error; });
}

const std::map<QString, CompiledDocument::Insertions> &CompiledDocument::marked() const {
    static const std::map<QString, Insertions> none;
    return none;
}

std::optional<Equation> CompiledDocument::equationAt(const QString &, qsizetype) const {
    return std::nullopt;
}

std::optional<Link> CompiledDocument::linkAt(const QString &, qsizetype) const {
    return std::nullopt;
}

std::optional<SourcePosition> CompiledDocument::labelPlace(const QString &) const {
    return std::nullopt;
}

QString DocumentWorld::compileNote() const { return {}; }

std::optional<std::vector<Diagnostic>> DocumentWorld::lateDiagnostics(const CompiledDocument &) {
    return std::nullopt;
}

std::optional<SourcePosition> DocumentWorld::jumpFromClick(const CompiledDocument &, std::size_t,
                                                           double, double) {
    return std::nullopt;
}

Completions DocumentWorld::complete(const CompiledDocument *, const QString &, qsizetype, bool) {
    return {};
}

std::optional<Definition> DocumentWorld::definition(const CompiledDocument *, const QString &,
                                                    qsizetype) {
    return std::nullopt;
}

std::vector<LabelReading> DocumentWorld::labels(const CompiledDocument *) { return {}; }

} // namespace typstuff::document
