#include "ui/page_images.hpp"

#include <QQuickTextureFactory>

#include <gtest/gtest.h>

#include <memory>

using peertype::ui::PageImages;
using peertype::ui::PageSource;

TEST(PageSource, KnowsWhichPagesAreOnScreen) {
    PageSource source;
    source.setVisible(2, 4);
    EXPECT_FALSE(source.isVisible(1));
    EXPECT_TRUE(source.isVisible(2));
    EXPECT_TRUE(source.isVisible(4));
    EXPECT_FALSE(source.isVisible(5));
}

TEST(PageSource, TakesTheRangeEitherWayRound) {
    PageSource source;
    EXPECT_TRUE(source.isVisible(0)); // before the preview says, the first page
    EXPECT_FALSE(source.isVisible(1));
    source.setVisible(7, 3);
    EXPECT_TRUE(source.isVisible(3));
    EXPECT_TRUE(source.isVisible(7));
    EXPECT_FALSE(source.isVisible(8));
}

namespace {

// The response to a request for `id`, once drawn: the images' pool waits for its threads as it
// goes.
std::unique_ptr<QQuickImageResponse> drawn(const QString &id) {
    PageImages images(std::make_shared<PageSource>());
    return std::unique_ptr<QQuickImageResponse>(images.requestImageResponse(id, QSize(100, 0)));
}

} // namespace

// A page no longer kept (a deck lost pages) answers an empty picture without an error, so that
// nothing is logged; the preview keeps the picture it has.
TEST(PageImages, AMissingPageIsEmptyAndSaysNothing) {
    const auto response = drawn(QStringLiteral("ab12/3"));
    EXPECT_TRUE(response->errorString().isEmpty());
    const std::unique_ptr<QQuickTextureFactory> picture(response->textureFactory());
    EXPECT_TRUE(picture == nullptr || picture->image().isNull());
}

TEST(PageImages, AMalformedIdIsEmptyToo) {
    EXPECT_TRUE(drawn(QStringLiteral("nothex"))->errorString().isEmpty());
}
