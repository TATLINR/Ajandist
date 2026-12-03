#include "fonts.h"

#include <QFontDatabase>
#include <QString>

void registerBundledFonts() {
    static bool registered = false;
    if (registered)
        return;
    registered = true;

    const char *paths[] = {
        ":/fonts/Caveat.ttf",
        ":/fonts/DancingScript.ttf",
        ":/fonts/PatrickHand.ttf",
        ":/fonts/PlayfairDisplay.ttf",
        ":/fonts/CourierPrime.ttf",
    };
    for (const char *path : paths)
        QFontDatabase::addApplicationFont(QString::fromLatin1(path));
}
