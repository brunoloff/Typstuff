#include "ui/editor_gutter.hpp"

#include <QAbstractTextDocumentLayout>
#include <QPainter>
#include <QTextBlock>
#include <QTextDocument>

namespace peertype::ui {
namespace {

constexpr qreal stripeWidth = 3;
constexpr qreal stripeGap = 6;
constexpr qreal numberRight = 10;
const QColor errorColor{0xC9, 0x3B, 0x3B};
const QColor warningColor{0xBA, 0x75, 0x17};

} // namespace

EditorGutter::EditorGutter(QQuickItem *parent) : QQuickPaintedItem(parent) {
    setAntialiasing(true);
    connect(this, &EditorGutter::textTopChanged, this, [this] { update(); });
    connect(this, &EditorGutter::currentLineChanged, this, [this] { update(); });
    connect(this, &EditorGutter::fontChanged, this, [this] { update(); });
}

void EditorGutter::setDocument(QQuickTextDocument *document) {
    if (document_ == document)
        return;
    disconnect(layoutConnection_);
    document_ = document;
    if (document_ && document_->textDocument())
        layoutConnection_ =
            connect(document_->textDocument()->documentLayout(),
                    &QAbstractTextDocumentLayout::update, this, [this] { update(); });
    emit documentChanged();
    update();
}

void EditorGutter::setContentY(qreal contentY) {
    if (qFuzzyCompare(contentY_, contentY))
        return;
    contentY_ = contentY;
    emit contentYChanged();
    update();
}

void EditorGutter::setLineColors(const QVariantList &colors) {
    lineColors_ = colors;
    emit lineColorsChanged();
    update();
}

void EditorGutter::setErrorLines(const QVariantList &lines) {
    errorLines_ = lines;
    emit marksChanged();
    update();
}

void EditorGutter::setWarningLines(const QVariantList &lines) {
    warningLines_ = lines;
    emit marksChanged();
    update();
}

void EditorGutter::paint(QPainter *painter) {
    QTextDocument *text = document_ ? document_->textDocument() : nullptr;
    if (text == nullptr)
        return;
    QAbstractTextDocumentLayout *layout = text->documentLayout();
    painter->setFont(font_);
    const qreal lineHeight = QFontMetricsF(font_).height();
    int number = 1;
    for (QTextBlock block = text->begin(); block.isValid(); block = block.next(), ++number) {
        const QRectF box = layout->blockBoundingRect(block);
        const qreal top = box.top() + textTop_ - contentY_;
        if (top > height())
            break;
        if (top + box.height() < 0)
            continue;
        const QVariant color =
            number - 1 < lineColors_.size() ? lineColors_[number - 1] : QVariant();
        if (color.isValid() && color.toString() != QString())
            painter->fillRect(QRectF(0, top, stripeWidth, box.height()), QColor(color.toString()));
        const QRectF numberBox(stripeWidth + stripeGap, top,
                               width() - stripeWidth - stripeGap - numberRight, lineHeight);
        const bool error = errorLines_.contains(number);
        if (error || warningLines_.contains(number)) {
            // A mark behind the number, the number in white on it.
            const QString digits = QString::number(number);
            const qreal wide = QFontMetricsF(font_).horizontalAdvance(digits) + 8;
            const QRectF mark(numberBox.right() - wide + 4, top + 1, wide, lineHeight - 2);
            painter->setRenderHint(QPainter::Antialiasing);
            painter->setPen(Qt::NoPen);
            painter->setBrush(error ? errorColor : warningColor);
            painter->drawRoundedRect(mark, mark.height() / 2, mark.height() / 2);
            painter->setPen(Qt::white);
        } else {
            painter->setPen(number == currentLine_ ? currentColor_ : numberColor_);
        }
        painter->drawText(numberBox, Qt::AlignRight | Qt::AlignVCenter, QString::number(number));
    }
}

} // namespace peertype::ui
