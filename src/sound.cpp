#include "sound.h"

#include <QDataStream>
#include <QDir>
#include <QFileInfo>
#include <QSaveFile>
#include <QStandardPaths>
#include <QUrl>
#include <QtMath>

Sound::Sound(const QString &cacheDirectory, QObject *parent) : QObject(parent) {
    const QString directory = cacheDirectory.isEmpty() ? QStandardPaths::writableLocation(QStandardPaths::CacheLocation)
                                                       : cacheDirectory;
    QDir().mkpath(directory);
    m_file = directory + "/page-flip.wav";

    const QByteArray wav = pageFlipWav();
    QFile file(m_file);
    if (!file.exists() || file.size() != wav.size()) {
        QSaveFile out(m_file);
        if (out.open(QIODevice::WriteOnly)) {
            out.write(wav);
            out.commit();
        }
    }
    m_effect.setSource(QUrl::fromLocalFile(m_file));
    m_effect.setVolume(0.65);
}

void Sound::play() {
    // A failed load (no audio device in a headless session) stays silent.
    if (m_effect.status() != QSoundEffect::Ready)
        m_effect.setSource(QUrl::fromLocalFile(m_file));
    m_effect.play();
}

// A noise burst through a one-pole low-pass filter, shaped like a page turning:
// quick rustle, soft thump, no sharp edges at either end.
QByteArray Sound::pageFlipWav() {
    constexpr int rate = 22050;
    constexpr int samples = 6615; // 300 ms
    QByteArray pcm;
    QDataStream stream(&pcm, QIODevice::WriteOnly);
    stream.setByteOrder(QDataStream::LittleEndian);

    quint32 seed = 12345;
    double lowPass = 0.0;
    for (int i = 0; i < samples; ++i) {
        seed = seed * 1664525u + 1013904223u;
        const double noise = double(seed >> 8) / double(0xffffff) * 2.0 - 1.0;
        lowPass = 0.86 * lowPass + 0.14 * noise;
        const double t = double(i) / samples;
        const double envelope = std::pow(std::sin(M_PI * t), 1.6);
        const double thump = std::exp(-t * 24.0) * std::sin(2.0 * M_PI * 190.0 * i / rate) * 0.22;
        const double value = qBound(-1.0, (lowPass * 0.95 + thump) * envelope, 1.0);
        stream << qint16(value * 22000.0);
    }

    QByteArray wav;
    QDataStream out(&wav, QIODevice::WriteOnly);
    out.setByteOrder(QDataStream::LittleEndian);
    out.writeRawData("RIFF", 4);
    out << quint32(36 + pcm.size());
    out.writeRawData("WAVE", 4);
    out.writeRawData("fmt ", 4);
    out << quint32(16) << quint16(1) << quint16(1) << quint32(rate)
        << quint32(rate * 2) << quint16(2) << quint16(16);
    out.writeRawData("data", 4);
    out << quint32(pcm.size());
    out.writeRawData(pcm.constData(), pcm.size());
    return wav;
}
