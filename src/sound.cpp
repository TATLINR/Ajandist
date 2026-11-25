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
    // A new name makes existing machines regenerate the gentler sound.
    m_file = directory + "/soft-page-v3.wav";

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
    m_effect.setVolume(0.35);
}

void Sound::play() {
    // A failed load (no audio device in a headless session) stays silent.
    if (m_effect.status() != QSoundEffect::Ready)
        m_effect.setSource(QUrl::fromLocalFile(m_file));
    m_effect.play();
}

// A very quiet paper breath followed by two soft, warm notes (like a gentle
// marimba). No hiss, no sharp attack; it only marks the turn of a page.
QByteArray Sound::pageFlipWav() {
    constexpr int rate = 22050;
    constexpr int samples = 12128; // 550 ms

    QByteArray pcm;
    QDataStream stream(&pcm, QIODevice::WriteOnly);
    stream.setByteOrder(QDataStream::LittleEndian);

    auto note = [](double seconds, double frequency, double delay) {
        if (seconds < delay)
            return 0.0;
        const double t = seconds - delay;
        const double attack = 1.0 - std::exp(-t * 90.0);
        const double decay = std::exp(-t * 5.2);
        const double angle = 2.0 * M_PI * frequency * t;
        const double body = std::sin(angle) + 0.28 * std::sin(2.0 * angle) + 0.10 * std::sin(3.0 * angle);
        return attack * decay * body * 0.22;
    };

    quint32 seed = 0x9e3779b9u;
    double lowPass = 0.0;
    for (int i = 0; i < samples; ++i) {
        const double seconds = double(i) / rate;
        seed = seed * 1664525u + 1013904223u;
        const double noise = double(seed >> 8) / double(0xffffff) * 2.0 - 1.0;
        lowPass = 0.96 * lowPass + 0.04 * noise;
        const double breath = lowPass * 0.09 * std::pow(std::sin(M_PI * qMin(1.0, seconds / 0.26)), 2.0);

        const double value = qBound(-1.0,
                                    breath + note(seconds, 523.25, 0.03) + note(seconds, 783.99, 0.13),
                                    1.0);
        stream << qint16(value * 9000.0);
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
