#pragma once

#include <QImage>
#include <QList>
#include <QRect>

// Cuts a sheet of stickers (a photo or screenshot of many stickers on a
// plain background) into separate stickers with transparent backgrounds.
//
// The background is the plain colour found along the image's edge; every
// region of it that reaches the edge is cleared. What is left falls apart
// into stickers. Drawn outlines are thickened by a pixel first so a small
// gap in a line cannot let the background leak into a white body.
struct CutSticker {
    QImage image;   // ARGB32, transparent around the sticker
    QRect source;   // where it was on the sheet
};

QList<CutSticker> cutStickerSheet(const QImage &sheet);
