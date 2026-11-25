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
    // A new name makes existing machines regenerate the even softer sound.
    m_file = directory + "/soft-page-v5.wav";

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
    m_effect.setVolume(0.42);
}

void Sound::play() {
    // A failed load (no audio device in a headless session) stays silent.
    if (m_effect.status() != QSoundEffect::Ready)
        m_effect.setSource(QUrl::fromLocalFile(m_file));
    m_effect.play();
}

// An even gentler book page turn: one broad, low-passed paper brush, a very
// faint corner lift and almost no impact. No musical notes and no sharp edges.
QByteArray Sound::pageFlipWav() {
    constexpr int rate = 22050;
    constexpr int samples = 10584; // 480 ms

    QByteArray pcm;
    QDataStream stream(&pcm, QIODevice::WriteOnly);
    stream.setByteOrder(QDataStream::LittleEndian);

    auto thump = [](double t, double start, double frequency, double strength) {
        if (t < start)
            return 0.0;
        return std::exp(-(t - start) * 18.0) * std::sin(2.0 * M_PI * frequency * (t - start)) * strength;
    };

    quint32 seed = 0x9e3779b9u;
    double lowPass = 0.0, softPass = 0.0;
    for (int i = 0; i < samples; ++i) {
        const double t = double(i) / samples;
        const double seconds = double(i) / rate;

        seed = seed * 1664525u + 1013904223u;
        const double noise = double(seed >> 8) / double(0xffffff) * 2.0 - 1.0;
        lowPass = 0.92 * lowPass + 0.08 * noise;
        softPass = 0.985 * softPass + 0.015 * noise;

        const double envelope = std::pow(std::sin(M_PI * t), 2.0);
        const double brush = lowPass * 0.30 * envelope;
        const double corner = std::exp(-std::pow((t - 0.66) * 5.0, 2.0)) * softPass * 0.09;
        const double fibers = noise * 0.006 * envelope;
        const double cover = thump(seconds, 0.0, 110.0, 0.025);
        const double close = thump(seconds, 0.32, 90.0, 0.010);

        const double value = qBound(-1.0, brush + corner + fibers + cover + close, 1.0);
        stream << qint16(value * 12500.0);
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
