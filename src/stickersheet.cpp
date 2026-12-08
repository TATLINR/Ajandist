#include "stickersheet.h"

#include <QHash>
#include <QVector>
#include <algorithm>

namespace {

int distance(QRgb a, QRgb b) {
    return qMax(qAbs(qRed(a) - qRed(b)), qMax(qAbs(qGreen(a) - qGreen(b)), qAbs(qBlue(a) - qBlue(b))));
}

// The most common colour along the edge, in coarse steps so JPEG noise
// falls into one bucket.
QRgb edgeColour(const QImage &image) {
    QHash<int, int> counts;
    QHash<int, QRgb> sample;
    const int w = image.width(), h = image.height();
    auto add = [&](int x, int y) {
        const QRgb p = image.pixel(x, y);
        const int key = (qRed(p) / 6) << 16 | (qGreen(p) / 6) << 8 | (qBlue(p) / 6);
        ++counts[key];
        sample.insert(key, p);
    };
    for (int x = 0; x < w; ++x) { add(x, 0); add(x, h - 1); }
    for (int y = 0; y < h; ++y) { add(0, y); add(w - 1, y); }
    int best = -1, bestCount = 0;
    for (auto it = counts.cbegin(); it != counts.cend(); ++it)
        if (it.value() > bestCount) { best = it.key(); bestCount = it.value(); }
    return sample.value(best, qRgb(255, 255, 255));
}

// Box dilation of a mask by r pixels (separable: rows, then columns).
QVector<quint8> dilate(const QVector<quint8> &mask, int w, int h, int r) {
    QVector<quint8> rows(w * h, 0), out(w * h, 0);
    for (int y = 0; y < h; ++y) {
        int last = -1000000;
        for (int x = 0; x < w; ++x)
            if (mask[y * w + x])
                last = x;
            else if (x - last <= r)
                rows[y * w + x] = 1;
        for (int x = 0; x < w; ++x)
            if (mask[y * w + x])
                rows[y * w + x] = 1;
        last = 1000000;
        for (int x = w - 1; x >= 0; --x)
            if (mask[y * w + x])
                last = x;
            else if (last - x <= r)
                rows[y * w + x] = 1;
    }
    for (int x = 0; x < w; ++x) {
        int last = -1000000;
        for (int y = 0; y < h; ++y)
            if (rows[y * w + x])
                last = y;
            else if (y - last <= r)
                out[y * w + x] = 1;
        for (int y = 0; y < h; ++y)
            if (rows[y * w + x])
                out[y * w + x] = 1;
        last = 1000000;
        for (int y = h - 1; y >= 0; --y)
            if (rows[y * w + x])
                last = y;
            else if (last - y <= r)
                out[y * w + x] = 1;
    }
    return out;
}

// Splits a shape into pieces: shrink it, take each solid core as a piece,
// then grow the cores back over the shape (nearest first). Cores smaller
// than minimumCore are not pieces of their own. Returns a label per pixel
// (-1 for none) and the number of pieces.
int splitShape(const QVector<quint8> &shape, int w, int h, int shrink, int minimumCore,
               QVector<int> &label) {
    QVector<quint8> core = shape;
    for (int pass = 0; pass < shrink; ++pass) {
        QVector<quint8> next = core;
        for (int y = 0; y < h; ++y)
            for (int x = 0; x < w; ++x) {
                const int i = y * w + x;
                if (core[i] && (x == 0 || y == 0 || x == w - 1 || y == h - 1
                                || !core[i - 1] || !core[i + 1] || !core[i - w] || !core[i + w]))
                    next[i] = 0;
            }
        core = next;
    }
    label.fill(-1, w * h);
    QVector<int> stack;
    QVector<int> raw(w * h, -1);
    QVector<int> rawArea;
    for (int start = 0; start < w * h; ++start) {
        if (!core[start] || raw[start] >= 0)
            continue;
        const int id = rawArea.size();
        int area = 0;
        raw[start] = id;
        stack << start;
        while (!stack.isEmpty()) {
            const int i = stack.takeLast();
            const int x = i % w, y = i / w;
            ++area;
            for (int dy = -1; dy <= 1; ++dy)
                for (int dx = -1; dx <= 1; ++dx) {
                    const int nx = x + dx, ny = y + dy;
                    if (nx < 0 || ny < 0 || nx >= w || ny >= h)
                        continue;
                    const int j = ny * w + nx;
                    if (core[j] && raw[j] < 0) {
                        raw[j] = id;
                        stack << j;
                    }
                }
        }
        rawArea << area;
    }
    QVector<int> renumber(rawArea.size(), -1);
    int pieces = 0;
    for (int id = 0; id < rawArea.size(); ++id)
        if (rawArea[id] >= minimumCore)
            renumber[id] = pieces++;
    QVector<int> queue;
    queue.reserve(w * h);
    for (int i = 0; i < w * h; ++i)
        if (raw[i] >= 0 && renumber[raw[i]] >= 0) {
            label[i] = renumber[raw[i]];
            queue << i;
        }
    for (int head = 0; head < queue.size(); ++head) {
        const int i = queue[head];
        const int x = i % w, y = i / w;
        const int next[4][2] = {{x + 1, y}, {x - 1, y}, {x, y + 1}, {x, y - 1}};
        for (const auto &n : next) {
            if (n[0] < 0 || n[1] < 0 || n[0] >= w || n[1] >= h)
                continue;
            const int j = n[1] * w + n[0];
            if (shape[j] && label[j] < 0) {
                label[j] = label[i];
                queue << j;
            }
        }
    }
    return pieces;
}

} // namespace

QList<CutSticker> cutStickerSheet(const QImage &input) {
    QList<CutSticker> result;
    if (input.isNull())
        return result;
    // Work at a sensible size: large photos are scaled down, tiny ones up.
    QImage image = input.convertToFormat(QImage::Format_ARGB32);
    const int longest = qMax(image.width(), image.height());
    if (longest > 2400)
        image = image.scaled(image.size() * (2400.0 / longest), Qt::KeepAspectRatio, Qt::SmoothTransformation);
    const int w = image.width(), h = image.height();
    if (w < 16 || h < 16)
        return result;

    const int tolerance = 12;
    QVector<quint8> outside(w * h, 0);
    QVector<int> stack;
    stack.reserve(w * h / 4);
    auto at = [&](int x, int y) { return reinterpret_cast<const QRgb *>(image.constScanLine(y))[x]; };

    // Clears background of one colour, starting from the given pixels.
    // Anything clearly different, grown by one pixel, is a wall the flood
    // cannot pass, which closes hairline gaps in drawn outlines.
    const int grow = 1;
    auto clearBackground = [&](QRgb background, const QVector<int> &seeds) {
        QVector<quint8> wall(w * h, 0);
        for (int y = 0; y < h; ++y)
            for (int x = 0; x < w; ++x)
                if (!outside[y * w + x] && distance(at(x, y), background) > tolerance * 2)
                    for (int dy = -grow; dy <= grow; ++dy)
                        for (int dx = -grow; dx <= grow; ++dx) {
                            const int nx = x + dx, ny = y + dy;
                            if (nx >= 0 && ny >= 0 && nx < w && ny < h)
                                wall[ny * w + nx] = 1;
                        }
        for (int i : seeds) {
            if (!outside[i] && !wall[i] && distance(at(i % w, i / w), background) <= tolerance) {
                outside[i] = 1;
                stack << i;
            }
        }
        while (!stack.isEmpty()) {
            const int i = stack.takeLast();
            const int x = i % w, y = i / w;
            const int next[4][2] = {{x + 1, y}, {x - 1, y}, {x, y + 1}, {x, y - 1}};
            for (const auto &n : next) {
                if (n[0] < 0 || n[1] < 0 || n[0] >= w || n[1] >= h)
                    continue;
                const int j = n[1] * w + n[0];
                if (outside[j] || wall[j] || distance(at(n[0], n[1]), background) > tolerance)
                    continue;
                outside[j] = 1;
                stack << j;
            }
        }
    };

    // Stage 1: the plain colour along the edge.
    QVector<int> edge;
    for (int x = 0; x < w; ++x) edge << x << (h - 1) * w + x;
    for (int y = 0; y < h; ++y) edge << y * w << y * w + w - 1;
    clearBackground(edgeColour(image), edge);

    // Stage 2: stickers often sit on a card (a rounded panel of another
    // colour). If one colour still covers much of what is left, it is that
    // card: clear it too, starting where it meets what was already cleared.
    for (int round = 0; round < 2; ++round) {
        QHash<int, int> counts;
        QHash<int, QRgb> sample;
        int remaining = 0;
        for (int i = 0; i < w * h; ++i) {
            if (outside[i])
                continue;
            ++remaining;
            const QRgb p = at(i % w, i / w);
            const int key = (qRed(p) / 6) << 16 | (qGreen(p) / 6) << 8 | (qBlue(p) / 6);
            ++counts[key];
            sample.insert(key, p);
        }
        int best = -1, bestCount = 0;
        for (auto it = counts.cbegin(); it != counts.cend(); ++it)
            if (it.value() > bestCount) { best = it.key(); bestCount = it.value(); }
        // JPEG noise spreads one flat colour over neighbouring buckets, so
        // measure the card by everything close to its colour.
        int close = 0;
        for (int i = 0; i < w * h; ++i)
            if (!outside[i] && distance(at(i % w, i / w), sample.value(best)) <= tolerance)
                ++close;
        if (remaining == 0 || close < remaining / 4)
            break;
        QVector<int> rim;
        for (int i = 0; i < w * h; ++i) {
            if (outside[i])
                continue;
            const int x = i % w, y = i / w;
            const bool border = x == 0 || y == 0 || x == w - 1 || y == h - 1;
            if (border || outside[i - 1] || outside[i + 1] || outside[i - w] || outside[i + w])
                rim << i;
        }
        clearBackground(sample.value(best), rim);
    }

    const QVector<quint8> plainOutside = outside;
    // A drawn outline with a small gap lets the background in and wipes a
    // white body. Close such gaps one piece at a time (so neighbouring
    // stickers are never bridged): thicken the piece, see which inside
    // areas the background can no longer reach, and give those back.
    {
        const int r = qMax(3, longest / 100);
        const int minimumBody = w * h / 1500;
        QVector<int> piece(w * h, -1);
        QVector<QRect> frames;
        for (int start = 0; start < w * h; ++start) {
            if (outside[start] || piece[start] >= 0)
                continue;
            const int id = frames.size();
            QRect frame(start % w, start / w, 1, 1);
            piece[start] = id;
            stack << start;
            while (!stack.isEmpty()) {
                const int i = stack.takeLast();
                const int x = i % w, y = i / w;
                frame = frame.united(QRect(x, y, 1, 1));
                for (int dy = -1; dy <= 1; ++dy)
                    for (int dx = -1; dx <= 1; ++dx) {
                        const int nx = x + dx, ny = y + dy;
                        if (nx < 0 || ny < 0 || nx >= w || ny >= h)
                            continue;
                        const int j = ny * w + nx;
                        if (!outside[j] && piece[j] < 0) {
                            piece[j] = id;
                            stack << j;
                        }
                    }
            }
            frames << frame;
        }
        for (int id = 0; id < frames.size(); ++id) {
            const QRect area = frames[id].adjusted(-r - 2, -r - 2, r + 2, r + 2).intersected(QRect(0, 0, w, h));
            const int lw = area.width(), lh = area.height();
            if (lw * lh < 64)
                continue;
            QVector<quint8> mine(lw * lh, 0);
            for (int y = 0; y < lh; ++y)
                for (int x = 0; x < lw; ++x)
                    mine[y * lw + x] = piece[(area.top() + y) * w + area.left() + x] == id;
            const QVector<quint8> thick = dilate(mine, lw, lh, r);
            QVector<quint8> reached(lw * lh, 0);
            auto reach = [&](int i) {
                if (!thick[i] && !reached[i]) {
                    reached[i] = 1;
                    stack << i;
                }
            };
            for (int x = 0; x < lw; ++x) { reach(x); reach((lh - 1) * lw + x); }
            for (int y = 0; y < lh; ++y) { reach(y * lw); reach(y * lw + lw - 1); }
            while (!stack.isEmpty()) {
                const int i = stack.takeLast();
                const int x = i % lw, y = i / lw;
                if (x > 0) reach(i - 1);
                if (x < lw - 1) reach(i + 1);
                if (y > 0) reach(i - lw);
                if (y < lh - 1) reach(i + lw);
            }
            const QVector<quint8> nearOutside = dilate(reached, lw, lh, r);
            // Only real enclosed bodies are given back, not the thin
            // slivers closing fills into every narrow notch.
            QVector<quint8> fill(lw * lh, 0);
            for (int y = 0; y < lh; ++y)
                for (int x = 0; x < lw; ++x)
                    fill[y * lw + x] = !nearOutside[y * lw + x]
                                       && outside[(area.top() + y) * w + area.left() + x];
            const int bodyArea = qMax(60, minimumBody);
            QVector<quint8> seen(lw * lh, 0);
            QVector<int> blob;
            for (int start = 0; start < lw * lh; ++start) {
                if (!fill[start] || seen[start])
                    continue;
                blob.clear();
                seen[start] = 1;
                stack << start;
                while (!stack.isEmpty()) {
                    const int i = stack.takeLast();
                    blob << i;
                    const int x = i % lw, y = i / lw;
                    const int next[4] = {x > 0 ? i - 1 : -1, x < lw - 1 ? i + 1 : -1,
                                         y > 0 ? i - lw : -1, y < lh - 1 ? i + lw : -1};
                    for (int j : next)
                        if (j >= 0 && fill[j] && !seen[j]) {
                            seen[j] = 1;
                            stack << j;
                        }
                }
                if (blob.size() < bodyArea)
                    continue;
                // Give back the body grown by r, which covers the ring the
                // closing could not judge.
                for (int i : blob)
                    outside[(area.top() + i / lw) * w + area.left() + i % lw] = 0;
            }
        }
    }

    // 3. Split what is left into stickers. Stickers that touch usually meet
    //    at a thin neck (two outlines brushing). A light split separates
    //    most; a piece much bigger than a typical sticker is two or more
    //    stuck together, so it is split again, harder, until it parts.
    const int minimumArea = qMax(120, w * h / 400);
    // Split on the shape as drawn; the bodies given back above only fill in
    // afterwards, so they cannot glue neighbours together.
    QVector<quint8> shape(w * h);
    for (int i = 0; i < w * h; ++i)
        shape[i] = !plainOutside[i];
    // Try a few strengths and keep the one that gives the most stickers of
    // a sensible, similar size: too weak leaves stickers stuck together,
    // too strong breaks single stickers into scraps.
    auto score = [&](const QVector<int> &labels, int pieces, int *typicalOut) {
        QVector<int> area(pieces, 0);
        for (int id : labels)
            if (id >= 0)
                ++area[id];
        QVector<int> sizes;
        for (int a : area)
            if (a >= minimumArea)
                sizes << a;
        if (sizes.isEmpty())
            return -1000;
        std::sort(sizes.begin(), sizes.end());
        const int typical = sizes[sizes.size() / 2];
        if (typicalOut)
            *typicalOut = typical;
        int good = 0, scraps = 0;
        for (int a : area) {
            if (a < minimumArea / 3)
                continue;
            if (a < typical * 3 / 10)
                ++scraps;
            else if (a <= typical * 2)
                ++good;
        }
        return good * 2 - scraps * 3;
    };
    QVector<int> label;
    int count = 0;
    int bestScore = -100000;
    const int strongest = qMax(8, longest / 70);
    for (int strength = 1; strength <= strongest; ++strength) {
        QVector<int> trial;
        const int n = splitShape(shape, w, h, strength, minimumArea / 3, trial);
        const int value = score(trial, n, nullptr);
        if (value > bestScore) {
            bestScore = value;
            label = trial;
            count = n;
        }
    }

    int stickers = count;
    QVector<QRect> boxes(stickers);
    QVector<int> areas(stickers, 0);
    for (int i = 0; i < w * h; ++i) {
        const int id = label[i];
        if (id < 0)
            continue;
        boxes[id] = boxes[id].isNull() ? QRect(i % w, i / w, 1, 1) : boxes[id].united(QRect(i % w, i / w, 1, 1));
        ++areas[id];
    }

    // One sticker broken in two (a head and a body) leaves two pieces whose
    // frames mostly overlap; stickers that are merely neighbours do not.
    for (bool merged = true; merged;) {
        merged = false;
        for (int a = 0; a < stickers && !merged; ++a)
            for (int b = a + 1; b < stickers && !merged; ++b) {
                if (areas[a] == 0 || areas[b] == 0)
                    continue;
                const QRect both = boxes[a].intersected(boxes[b]);
                if (both.isEmpty())
                    continue;
                const qint64 smaller = qMin<qint64>(qint64(boxes[a].width()) * boxes[a].height(),
                                                    qint64(boxes[b].width()) * boxes[b].height());
                if (qint64(both.width()) * both.height() * 10 < smaller * 4)
                    continue;
                for (int i = 0; i < w * h; ++i)
                    if (label[i] == b)
                        label[i] = a;
                boxes[a] = boxes[a].united(boxes[b]);
                areas[a] += areas[b];
                areas[b] = 0;
                merged = true;
            }
    }

    // Loose bits no core reached (a tear, a sparkle) join the sticker they
    // sit in or right next to; anything else is dropped.
    const int reach = qMax(4, longest / 60);
    for (int start = 0; start < w * h; ++start) {
        if (outside[start] || label[start] >= 0)
            continue;
        QVector<int> bit;
        QRect box(start % w, start / w, 1, 1);
        label[start] = -2;
        stack << start;
        while (!stack.isEmpty()) {
            const int i = stack.takeLast();
            bit << i;
            const int x = i % w, y = i / w;
            box = box.united(QRect(x, y, 1, 1));
            for (int dy = -1; dy <= 1; ++dy)
                for (int dx = -1; dx <= 1; ++dx) {
                    const int nx = x + dx, ny = y + dy;
                    if (nx < 0 || ny < 0 || nx >= w || ny >= h)
                        continue;
                    const int j = ny * w + nx;
                    if (!outside[j] && label[j] == -1) {
                        label[j] = -2;
                        stack << j;
                    }
                }
        }
        // Who touches this bit? A hole inside one sticker is ringed by that
        // sticker alone; a gap between two stickers is ringed by both and
        // belongs to neither.
        QHash<int, int> ring;
        int ringTotal = 0;
        for (int i : bit) {
            const int x = i % w, y = i / w;
            const int next[4] = {x > 0 ? i - 1 : -1, x < w - 1 ? i + 1 : -1,
                                 y > 0 ? i - w : -1, y < h - 1 ? i + w : -1};
            for (int j : next)
                if (j >= 0 && label[j] >= 0) {
                    ++ring[label[j]];
                    ++ringTotal;
                }
        }
        int owner = -1, ownerArea = 0;
        if (ringTotal > 0) {
            int top = -1, topCount = 0;
            for (auto it = ring.cbegin(); it != ring.cend(); ++it)
                if (it.value() > topCount) { top = it.key(); topCount = it.value(); }
            if (topCount * 10 >= ringTotal * 8)
                owner = top;
            else
                ownerArea = -1;   // between stickers: drop it
        } else {
            for (int id = 0; id < stickers; ++id)
                if (areas[id] >= minimumArea && areas[id] > ownerArea
                    && boxes[id].adjusted(-reach, -reach, reach, reach).contains(box.center())) {
                    owner = id;
                    ownerArea = areas[id];
                }
        }
        // A large piece nothing claimed is a sticker of its own (a thin
        // line drawing has no solid core to start from).
        if (owner < 0 && ownerArea >= 0 && bit.size() >= minimumArea) {
            owner = stickers++;
            boxes << box;
            areas << 0;
        }
        for (int i : bit)
            label[i] = owner;
        if (owner >= 0) {
            boxes[owner] = boxes[owner].united(box);
            areas[owner] += bit.size();
        }
    }

    // On a sheet of similar stickers, a piece well under half the usual
    // size sitting against another one is a broken-off part of it.
    {
        QVector<int> sizes;
        for (int id = 0; id < stickers; ++id)
            if (areas[id] >= minimumArea)
                sizes << areas[id];
        std::sort(sizes.begin(), sizes.end());
        const int typical = sizes.isEmpty() ? 0 : sizes[sizes.size() / 2];
        for (int small = 0; small < stickers && typical > 0; ++small) {
            if (areas[small] == 0 || areas[small] >= typical * 45 / 100)
                continue;
            int into = -1, intoArea = 0;
            for (int big = 0; big < stickers; ++big)
                if (big != small && areas[big] > areas[small] && areas[big] > intoArea
                    && boxes[big].adjusted(-2, -2, 2, 2).intersects(boxes[small])) {
                    into = big;
                    intoArea = areas[big];
                }
            if (into < 0)
                continue;
            for (int i = 0; i < w * h; ++i)
                if (label[i] == small)
                    label[i] = into;
            boxes[into] = boxes[into].united(boxes[small]);
            areas[into] += areas[small];
            areas[small] = 0;
        }
    }

    QVector<int> order;
    for (int id = 0; id < stickers; ++id)
        if (areas[id] >= minimumArea
            && qMin(boxes[id].width(), boxes[id].height()) > qMax(12, longest / 40))
            order << id;
    // Reading order: rows from top, then left to right.
    const int rowHeight = qMax(1, h / 12);
    std::sort(order.begin(), order.end(), [&](int a, int b) {
        const int ra = boxes[a].center().y() / rowHeight, rb = boxes[b].center().y() / rowHeight;
        return ra != rb ? ra < rb : boxes[a].center().x() < boxes[b].center().x();
    });
    for (int id : order) {
        const QRect box = boxes[id].adjusted(-2, -2, 2, 2).intersected(QRect(0, 0, w, h));
        QImage cut(box.size(), QImage::Format_ARGB32);
        cut.fill(Qt::transparent);
        for (int y = 0; y < box.height(); ++y) {
            const int sy = box.top() + y;
            const QRgb *src = reinterpret_cast<const QRgb *>(image.constScanLine(sy));
            QRgb *dst = reinterpret_cast<QRgb *>(cut.scanLine(y));
            for (int x = 0; x < box.width(); ++x) {
                const int sx = box.left() + x;
                if (label[sy * w + sx] != id)
                    continue;
                // Soften the edge: a pixel with background around it is
                // made partly transparent.
                int around = 0;
                for (int dy = -1; dy <= 1; ++dy)
                    for (int dx = -1; dx <= 1; ++dx) {
                        const int nx = sx + dx, ny = sy + dy;
                        if (nx < 0 || ny < 0 || nx >= w || ny >= h || label[ny * w + nx] != id)
                            ++around;
                    }
                const int alpha = 255 - around * 255 / 12;
                const QRgb p = src[sx];
                dst[x] = qRgba(qRed(p), qGreen(p), qBlue(p), alpha);
            }
        }
        result << CutSticker{cut, box};
    }
    return result;
}
