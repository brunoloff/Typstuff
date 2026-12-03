#include "text/edit_map.hpp"

#include <algorithm>

namespace typstuff::text {

Stretch changedStretch(const QString &before, const QString &after) {
    if (before == after)
        return {before.size(), before.size(), after.size()};
    const qsizetype shorter = std::min(before.size(), after.size());
    qsizetype start = 0;
    while (start < shorter && before[start] == after[start])
        ++start;
    qsizetype end = 0; // the common end's length, not overlapping the common start
    while (end < shorter - start && before[before.size() - 1 - end] == after[after.size() - 1 - end])
        ++end;
    return {start, before.size() - end, after.size() - end};
}

qsizetype positionBefore(const QString &before, const QString &after, qsizetype position) {
    position = std::clamp<qsizetype>(position, 0, after.size());
    const Stretch s = changedStretch(before, after);
    if (position <= s.start)
        return position;
    if (position >= s.afterEnd)
        return position - (s.afterEnd - s.beforeEnd);
    return s.beforeEnd;
}

qsizetype positionAfter(const QString &before, const QString &after, qsizetype position) {
    position = std::clamp<qsizetype>(position, 0, before.size());
    const Stretch s = changedStretch(before, after);
    if (position <= s.start)
        return position;
    if (position >= s.beforeEnd)
        return position + (s.afterEnd - s.beforeEnd);
    return s.afterEnd;
}

qsizetype inCopy(const std::vector<Inserted> &inserted, qsizetype position) {
    qsizetype shift = 0;
    for (const Inserted &i : inserted) {
        if (i.at > position)
            break;
        shift += i.length;
    }
    return position + shift;
}

qsizetype inReal(const std::vector<Inserted> &inserted, qsizetype position) {
    qsizetype shift = 0;
    for (const Inserted &i : inserted) {
        const qsizetype start = i.at + shift; // where it begins in the copy
        if (position < start)
            break;
        if (position < start + i.length)
            return i.at;
        shift += i.length;
    }
    return position - shift;
}

QString withoutInsertions(const QString &copy, const std::vector<Inserted> &inserted) {
    QString real;
    real.reserve(copy.size());
    qsizetype from = 0;
    qsizetype shift = 0;
    for (const Inserted &i : inserted) {
        const qsizetype start = i.at + shift;
        real += copy.mid(from, start - from);
        from = start + i.length;
        shift += i.length;
    }
    real += copy.mid(from);
    return real;
}

} // namespace typstuff::text
