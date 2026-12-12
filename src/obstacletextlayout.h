#pragma once

#include <QAbstractTextDocumentLayout>
#include <QList>
#include <QRectF>
#include <QSizeF>

// Per-line QTextDocument layout that wraps every line individually around
// rectangular obstacles (such as photos), so a single continuous paragraph
// narrows beside a photo and expands back to full width the instant it passes
// below the photo's bottom edge.
class ObstacleTextLayout : public QAbstractTextDocumentLayout {
    Q_OBJECT
public:
    explicit ObstacleTextLayout(QTextDocument *doc);

    void setObstacles(const QList<QRectF> &obstacles);
    void setFallbackWidth(qreal width);
    void relayout();

    void draw(QPainter *painter, const PaintContext &context) override;
    int hitTest(const QPointF &point, Qt::HitTestAccuracy accuracy) const override;
    int pageCount() const override;
    QSizeF documentSize() const override;
    QRectF frameBoundingRect(QTextFrame *frame) const override;
    QRectF blockBoundingRect(const QTextBlock &block) const override;

protected:
    void documentChanged(int from, int oldLength, int length) override;

private:
    QList<QRectF> m_obstacles;
    QSizeF m_size{0, 0};
    qreal m_fallbackWidth = 500.0;
    bool m_inLayout = false;
};
