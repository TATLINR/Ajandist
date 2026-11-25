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
    // A new name makes existing machines regenerate the softer sound.
    m_file = directory + "/soft-page-v2.wav";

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
    m_effect.setVolume(0.45);
}

void Sound::play() {
    // A failed load (no audio device in a headless session) stays silent.
    if (m_effect.status() != QSoundEffect::Ready)
        m_effect.setSource(QUrl::fromLocalFile(m_file));
    m_effect.play();
}

// A soft book-page turn: low-passed paper rustle, a quiet second brush as the
// corner lifts, and a warm woody tap. No hiss and no sharp edges.
QByteArray Sound::pageFlipWav() {
    constexpr int rate = 22050;
    constexpr int samples = 8379; // 380 ms

    QByteArray pcm;
    QDataStream stream(&pcm, QIODevice::WriteOnly);
    stream.setByteOrder(QDataStream::LittleEndian);

    quint32 seed = 0x9e3779b9u;
    double lowPass = 0.0, softPass = 0.0;
    for (int i = 0; i < samples; ++i) {
        seed = seed * 1664525u + 1013904223u;
        const double noise = double(seed >> 8) / double(0xffffff) * 2.0 - 1.0;
        lowPass = 0.88 * lowPass + 0.12 * noise;
        softPass = 0.97 * softPass + 0.03 * noise;

        const double t = double(i) / samples;
        const double seconds = double(i) / rate;
        const double envelope = std::pow(std::sin(M_PI * t), 2.0);
        const double rustle = lowPass * 0.28 * envelope;
        const double corner = std::exp(-std::pow((t - 0.58) * 10.0, 2.0)) * softPass * 0.16;
        const double tap = std::exp(-t * 26.0) * std::sin(2.0 * M_PI * 130.0 * seconds) * 0.15;
        const double body = std::exp(-t * 7.0) * std::sin(2.0 * M_PI * 205.0 * seconds) * 0.06;
        const double value = qBound(-1.0, rustle + corner + tap + body, 1.0);
        stream << qint16(value * 15000.0);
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
