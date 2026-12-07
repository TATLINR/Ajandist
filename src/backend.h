#pragma once

#include <QDate>
#include <QJsonObject>
#include <QObject>
#include <QStringList>
#include <QTimer>
#include <QVariantList>

class QQuickTextDocument;

#include "sound.h"

// One planner: a dated page with text, drawing and reminders, kept as JSON in
// the app's local data directory. QML sees only properties and invokables.
class Backend : public QObject {
    Q_OBJECT
    Q_PROPERTY(QString date READ date WRITE setDate NOTIFY dateChanged)
    Q_PROPERTY(QString longDate READ longDate NOTIFY dateChanged)
    Q_PROPERTY(QString pageType READ pageType WRITE setPageType NOTIFY pageChanged)
    Q_PROPERTY(QString fontStyle READ fontStyle WRITE setFontStyle NOTIFY styleChanged)
    Q_PROPERTY(int fontSize READ fontSize WRITE setFontSize NOTIFY styleChanged)
    Q_PROPERTY(QString textColor READ textColor WRITE setTextColor NOTIFY styleChanged)
    Q_PROPERTY(QString pageText READ pageText NOTIFY pageChanged)
    Q_PROPERTY(QVariantList slotTexts READ slotTexts NOTIFY pageChanged)
    Q_PROPERTY(QVariantList strokes READ strokes NOTIFY strokesChanged)
    Q_PROPERTY(QVariantList reminders READ reminders NOTIFY remindersChanged)
    Q_PROPERTY(bool soundEnabled READ soundEnabled WRITE setSoundEnabled NOTIFY soundEnabledChanged)
    Q_PROPERTY(bool coverMode READ coverMode NOTIFY coverModeChanged)
    Q_PROPERTY(QString coverOwner READ coverOwner NOTIFY coverChanged)
    Q_PROPERTY(QString coverYear READ coverYear NOTIFY coverChanged)
    Q_PROPERTY(QString coverTheme READ coverTheme NOTIFY coverChanged)
    Q_PROPERTY(QString coverIntention READ coverIntention NOTIFY coverChanged)
    Q_PROPERTY(QString coverNote READ coverNote NOTIFY coverChanged)
    Q_PROPERTY(QString status READ status NOTIFY statusChanged)

public:
    explicit Backend(const QString &dataDirectory = {}, QObject *parent = nullptr);

    QString date() const { return m_date.toString(Qt::ISODate); }
    QString longDate() const;
    QString pageType() const { return m_pageType; }
    QString fontStyle() const { return m_fontStyle; }
    int fontSize() const { return m_fontSize; }
    QString textColor() const { return m_textColor; }
    QString pageText() const { return m_pageText; }
    QVariantList slotTexts() const;
    QVariantList strokes() const { return m_strokes; }
    QVariantList reminders() const { return m_reminders; }
    bool soundEnabled() const { return m_soundEnabled; }
    bool coverMode() const { return m_coverMode; }
    QString coverOwner() const { return m_cover.value("owner").toString(); }
    QString coverYear() const { return m_cover.value("year").toString(); }
    QString coverTheme() const { return m_cover.value("theme").toString(); }
    QString coverIntention() const { return m_cover.value("intention").toString(); }
    QString coverNote() const { return m_cover.value("note").toString(); }
    QString status() const { return m_status; }

    QStringList pageDates() const { return m_pages.keys(); }
    QString exportJson() const;
    Q_INVOKABLE QStringList defaultReminder() const;

    Q_INVOKABLE void setDate(const QString &isoDate);
    Q_INVOKABLE void stepDay(int delta);
    Q_INVOKABLE void goToday();
    Q_INVOKABLE void showCover();
    Q_INVOKABLE void openNotebook();
    Q_INVOKABLE void setCoverField(const QString &field, const QString &value);
    Q_INVOKABLE void setPageType(const QString &type);
    Q_INVOKABLE void setFontStyle(const QString &style);
    Q_INVOKABLE void setFontSize(int size);
    Q_INVOKABLE void setTextColor(const QString &color);
    Q_INVOKABLE void setSelectionColor(QQuickTextDocument *document, int start, int end,
                                       const QString &color);
    Q_INVOKABLE void applyPageText(QQuickTextDocument *document);
    Q_INVOKABLE void storePageText(QQuickTextDocument *document);
    Q_INVOKABLE void applySlotText(int index, QQuickTextDocument *document);
    Q_INVOKABLE void storeSlotText(int index, QQuickTextDocument *document);
    Q_INVOKABLE void setSlotText(int index, const QString &text);
    Q_INVOKABLE void setPageText(const QString &text);
    Q_INVOKABLE void saveStrokes(const QVariantList &strokes);
    Q_INVOKABLE void clearStrokes();
    Q_INVOKABLE bool addReminder(const QString &title, const QString &when);
    Q_INVOKABLE void removeReminder(const QString &id);
    Q_INVOKABLE void playPageSound();
    Q_INVOKABLE void setSoundEnabled(bool enabled);
    Q_INVOKABLE void flush();

signals:
    void dateChanged();
    void pageChanged();
    void styleChanged();
    void strokesChanged();
    void remindersChanged();
    void soundEnabledChanged();
    void coverModeChanged();
    void coverChanged();
    void statusChanged();
    void reminderTriggered(const QString &title);

public slots:
    void savePage();
    void checkReminders();

private:
    void load();
    void loadPage();
    QDate coverYearStart() const;
    QDate coverYearEnd() const;
    void persistPages();
    void persistCover();
    void persistReminders();
    void notify(const QString &title);
    void say(const QString &text);

    QString m_dataDirectory;
    QDate m_date;
    QJsonObject m_pages;
    QJsonObject m_cover;
    QVariantList m_reminders;
    QString m_pageType = "agenda";
    QString m_fontStyle = "book";
    int m_fontSize = 15;
    QString m_textColor; // empty follows the page's ink colour
    QString m_pageText;
    QStringList m_slots;
    QVariantList m_strokes;
    bool m_soundEnabled = true;
    bool m_coverMode = true;
    QString m_status;
    QTimer m_saveTimer;
    QTimer m_reminderTimer;
    Sound m_sound;
};
