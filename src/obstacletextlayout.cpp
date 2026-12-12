#include "obstacletextlayout.h"

#include <QFontMetricsF>
#include <QPainter>
#include <QTextBlock>
#include <QTextCursor>
#include <QTextDocument>
#include <QTextFragment>
#include <QTextLayout>
#include <QTextOption>

ObstacleTextLayout::ObstacleTextLayout(QTextDocument *doc)
    : QAbstractTextDocumentLayout(doc) {
    relayout();
}

void ObstacleTextLayout::setObstacles(const QList<QRectF> &obstacles) {
    if (m_obstacles == obstacles)
        return;
    m_obstacles = obstacles;
    relayout();
}

void ObstacleTextLayout::setFallbackWidth(qreal width) {
    if (qAbs(m_fallbackWidth - width) < 0.5)
        return;
    m_fallbackWidth = width;
    relayout();
}

void ObstacleTextLayout::documentChanged(int, int, int) {
    relayout();
}

void ObstacleTextLayout::relayout() {
    if (m_inLayout)
        return;
    QTextDocument *doc = document();
    if (!doc)
        return;

    m_inLayout = true;
    const qreal margin = doc->documentMargin();
    const qreal rawW = doc->textWidth() > 0.0 ? doc->textWidth() : m_fallbackWidth;
    const qreal colW = qMax(60.0, rawW - 2.0 * margin);
    const qreal minReadable = qMin(110.0, colW * 0.32);

    const QFont defaultFont = doc->defaultFont();
    const QFontMetricsF defaultFm(defaultFont);
    const qreal estLineH = qMax(14.0, defaultFm.lineSpacing());

    QTextOption opt = doc->defaultTextOption();
    if (opt.wrapMode() == QTextOption::NoWrap)
        opt.setWrapMode(QTextOption::WrapAtWordBoundaryOrAnywhere);

    qreal y = margin;
    for (QTextBlock block = doc->begin(); block.isValid(); block = block.next()) {
        QTextLayout *tl = block.layout();
        if (!tl)
            continue;

        tl->setFont(defaultFont);
        tl->setTextOption(opt);

        QList<QTextLayout::FormatRange> formats;
        for (auto it = block.begin(); !it.atEnd(); ++it) {
            const QTextFragment frag = it.fragment();
            if (frag.isValid()) {
                QTextLayout::FormatRange r;
                r.start = frag.position() - block.position();
                r.length = frag.length();
                r.format = frag.charFormat();
                formats << r;
            }
        }
        tl->setFormats(formats);
        tl->setPosition(QPointF(margin, y));

        tl->beginLayout();
        qreal localY = 0.0;
        while (true) {
            QTextLine line = tl->createLine();
            if (!line.isValid())
                break;

            qreal lineX = 0.0;
            qreal lineW = colW;

            if (!m_obstacles.isEmpty()) {
                for (int guard = 0; guard < 12; ++guard) {
                    const qreal bandTop = y + localY - margin;
                    const qreal bandBot = bandTop + estLineH;

                    struct Seg { qreal l, r; };
                    QList<Seg> segs{{0.0, colW}};
                    qreal minBlockBottom = 1e18;
                    bool anyOverlap = false;

                    for (const QRectF &obs : m_obstacles) {
                        if (obs.bottom() <= bandTop + 1.0 || obs.top() >= bandBot - 1.0)
                            continue;
                        anyOverlap = true;
                        minBlockBottom = qMin(minBlockBottom, obs.bottom());
                        QList<Seg> next;
                        for (const Seg &s : segs) {
                            if (obs.right() <= s.l || obs.left() >= s.r) {
                                next << s;
                            } else {
                                if (obs.left() > s.l)
                                    next << Seg{s.l, obs.left()};
                                if (obs.right() < s.r)
                                    next << Seg{obs.right(), s.r};
                            }
                        }
                        segs = next;
                    }

                    if (!anyOverlap) {
                        lineX = 0.0;
                        lineW = colW;
                        break;
                    }

                    qreal bestW = 0.0;
                    qreal bestL = 0.0;
                    for (const Seg &s : segs) {
                        const qreal w = s.r - s.l;
                        if (w > bestW) {
                            bestW = w;
                            bestL = s.l;
                        }
                    }

                    if (bestW >= minReadable) {
                        lineX = bestL;
                        lineW = bestW;
                        break;
                    }

                    // No readable horizontal room at this Y: jump below the obstacle.
                    const qreal targetLocalY = (minBlockBottom + margin) - y + 2.0;
                    if (targetLocalY <= localY + 0.5)
                        break;
                    localY = targetLocalY;
                }
            }

            line.setLineWidth(lineW);
            line.setPosition(QPointF(lineX, localY));
            const qreal h = line.height() > 0.0 ? line.height() : estLineH;
            localY += h + qMax(0.0, line.leading());
        }
        tl->endLayout();
        y += localY;
    }

    const QSizeF nextSize(colW + 2.0 * margin, qMax(y + margin, estLineH + 2.0 * margin));
    const bool sizeChanged = (nextSize != m_size);
    m_size = nextSize;
    m_inLayout = false;

    if (sizeChanged)
        emit documentSizeChanged(m_size);
    emit update();
}

void ObstacleTextLayout::draw(QPainter *painter, const PaintContext &context) {
    QTextDocument *doc = document();
    if (!doc)
        return;
    painter->save();
    if (context.clip.isValid())
        painter->setClipRect(context.clip, Qt::IntersectClip);

    for (QTextBlock b = doc->begin(); b.isValid(); b = b.next()) {
        QTextLayout *tl = b.layout();
        if (!tl || tl->lineCount() == 0)
            continue;
        QList<QTextLayout::FormatRange> selections;
        for (const auto &sel : context.selections) {
            const int bStart = b.position();
            const int bEnd = bStart + b.length();
            const int sStart = qMax(sel.cursor.selectionStart(), bStart);
            const int sEnd = qMin(sel.cursor.selectionEnd(), bEnd);
            if (sEnd > sStart) {
                QTextLayout::FormatRange r;
                r.start = sStart - bStart;
                r.length = sEnd - sStart;
                r.format = sel.format;
                selections << r;
            }
        }
        tl->draw(painter, QPointF(0, 0), selections, context.clip);
    }

    if (context.cursorPosition >= 0) {
        const QTextBlock b = doc->findBlock(context.cursorPosition);
        if (b.isValid() && b.layout())
            b.layout()->drawCursor(painter, QPointF(0, 0), context.cursorPosition - b.position());
    }
    painter->restore();
}

int ObstacleTextLayout::hitTest(const QPointF &point, Qt::HitTestAccuracy accuracy) const {
    QTextDocument *doc = document();
    if (!doc)
        return -1;
    const QTextLine::CursorPosition mode = (accuracy == Qt::ExactHit)
        ? QTextLine::CursorOnCharacter : QTextLine::CursorBetweenCharacters;

    QTextBlock bestBlock;
    int bestLineIdx = -1;
    qreal bestDist = 1e18;

    for (QTextBlock b = doc->begin(); b.isValid(); b = b.next()) {
        QTextLayout *tl = b.layout();
        if (!tl || tl->lineCount() == 0)
            continue;
        const QPointF pos = tl->position();
        for (int i = 0; i < tl->lineCount(); ++i) {
            const QTextLine line = tl->lineAt(i);
            const QRectF r = line.rect().translated(pos);
            if (accuracy == Qt::ExactHit) {
                if (r.contains(point))
                    return b.position() + line.xToCursor(point.x() - pos.x(), mode);
            } else {
                qreal dy = 0.0;
                if (point.y() < r.top())
                    dy = r.top() - point.y();
                else if (point.y() > r.bottom())
                    dy = point.y() - r.bottom();
                if (dy < bestDist) {
                    bestDist = dy;
                    bestBlock = b;
                    bestLineIdx = i;
                }
            }
        }
    }

    if (accuracy == Qt::ExactHit || !bestBlock.isValid() || bestLineIdx < 0)
        return -1;
    QTextLayout *tl = bestBlock.layout();
    const QTextLine line = tl->lineAt(bestLineIdx);
    return bestBlock.position() + line.xToCursor(point.x() - tl->position().x(), mode);
}

int ObstacleTextLayout::pageCount() const {
    return 1;
}

QSizeF ObstacleTextLayout::documentSize() const {
    return m_size;
}

QRectF ObstacleTextLayout::frameBoundingRect(QTextFrame *) const {
    return QRectF(QPointF(0, 0), m_size);
}

QRectF ObstacleTextLayout::blockBoundingRect(const QTextBlock &block) const {
    if (!block.isValid() || !block.layout())
        return QRectF();
    return block.layout()->boundingRect().translated(block.layout()->position());
}
