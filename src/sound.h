#pragma once

#include <QObject>
#include <QSoundEffect>
#include <QString>

// A short paper-flip sound is synthesized at startup, so the app has no audio
// asset to ship and no external command to wait on when a page opens.
class Sound : public QObject {
    Q_OBJECT

public:
    explicit Sound(const QString &cacheDirectory = {}, QObject *parent = nullptr);

    Q_INVOKABLE void play();
    static QByteArray pageFlipWav();
    QString file() const { return m_file; }

private:
    QSoundEffect m_effect;
    QString m_file;
};
