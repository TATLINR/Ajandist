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
    Q_PROPERTY(QStringList slotTimes READ slotTimes NOTIFY pageChanged)
    Q_PROPERTY(int agendaStartHour READ agendaStartHour NOTIFY agendaConfigChanged)
    Q_PROPERTY(int agendaEndHour READ agendaEndHour NOTIFY agendaConfigChanged)
    Q_PROPERTY(int agendaStepMinutes READ agendaStepMinutes NOTIFY agendaConfigChanged)
    Q_PROPERTY(QVariantList strokes READ strokes NOTIFY strokesChanged)
    Q_PROPERTY(QVariantList reminders READ reminders NOTIFY remindersChanged)
    Q_PROPERTY(bool soundEnabled READ soundEnabled WRITE setSoundEnabled NOTIFY soundEnabledChanged)
    Q_PROPERTY(bool coverMode READ coverMode NOTIFY coverModeChanged)
    Q_PROPERTY(QString coverOwner READ coverOwner NOTIFY coverChanged)
    Q_PROPERTY(QString coverYear READ coverYear NOTIFY coverChanged)
    // The year is chosen once: opening the planner fixes it for good.
    Q_PROPERTY(bool coverYearLocked READ coverYearLocked NOTIFY coverChanged)
    Q_PROPERTY(QString coverTheme READ coverTheme NOTIFY coverChanged)
    Q_PROPERTY(QString coverIntention READ coverIntention NOTIFY coverChanged)
    Q_PROPERTY(QString coverNote READ coverNote NOTIFY coverChanged)
    Q_PROPERTY(QString coverDesign READ coverDesign NOTIFY coverChanged)
    Q_PROPERTY(QString status READ status NOTIFY statusChanged)
    Q_PROPERTY(QVariantList todos READ todos NOTIFY todosChanged)
    Q_PROPERTY(QStringList labels READ labels NOTIFY labelsChanged)
    Q_PROPERTY(QVariantList stickers READ stickers NOTIFY stickersChanged)
    Q_PROPERTY(QVariantList images READ images NOTIFY imagesChanged)
    Q_PROPERTY(QVariantList notes READ notes NOTIFY notesChanged)
    Q_PROPERTY(QString dataUrl READ dataUrl NOTIFY notebooksChanged)
    Q_PROPERTY(QVariantList stickerLibrary READ stickerLibrary NOTIFY stickerLibraryChanged)
    Q_PROPERTY(QString libraryUrl READ libraryUrl CONSTANT)
    Q_PROPERTY(QVariantList builtinStickers READ builtinStickers CONSTANT)
    Q_PROPERTY(int revision READ revision NOTIFY revisionChanged)
    Q_PROPERTY(QVariantList notebooks READ notebooks NOTIFY notebooksChanged)
    Q_PROPERTY(QString notebookId READ notebookId NOTIFY notebooksChanged)
    Q_PROPERTY(QString notebookName READ notebookName NOTIFY notebooksChanged)
    Q_PROPERTY(QString frontSection READ frontSection WRITE setFrontSection NOTIFY frontSectionChanged)
    Q_PROPERTY(int habitSpread READ habitSpread WRITE setHabitSpread NOTIFY trackersChanged)
    Q_PROPERTY(int yearlySpread READ yearlySpread WRITE setYearlySpread NOTIFY trackersChanged)
    Q_PROPERTY(QVariantList habitSheets READ habitSheets NOTIFY trackersChanged)
    Q_PROPERTY(QVariantMap yearlyEntries READ yearlyEntries NOTIFY trackersChanged)
    Q_PROPERTY(QVariantList yearlyExtraPages READ yearlyExtraPages NOTIFY trackersChanged)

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
    QStringList slotTimes() const { return m_slotTimes; }
    int agendaStartHour() const { return m_agendaStart; }
    int agendaEndHour() const { return m_agendaEnd; }
    int agendaStepMinutes() const { return m_agendaStep; }
    QVariantList strokes() const { return m_strokes; }
    QVariantList reminders() const { return m_reminders; }
    bool soundEnabled() const { return m_soundEnabled; }
    bool coverMode() const { return m_coverMode; }
    QString coverOwner() const { return m_cover.value("owner").toString(); }
    QString coverYear() const { return m_cover.value("year").toString(); }
    bool coverYearLocked() const { return m_cover.value("yearLocked").toBool(); }
    QString coverTheme() const { return m_cover.value("theme").toString(); }
    QString coverIntention() const { return m_cover.value("intention").toString(); }
    QString coverNote() const { return m_cover.value("note").toString(); }
    QString coverDesign() const { return m_cover.value("design").toString("classic"); }
    QString status() const { return m_status; }
    QVariantList todos() const { return m_todos; }
    QStringList labels() const { return m_labels; }
    QVariantList stickers() const { return m_stickers; }
    QVariantList images() const { return m_images; }
    QVariantList notes() const { return m_notes; }
    QString dataUrl() const;
    QVariantList stickerLibrary() const;
    QString libraryUrl() const;
    QVariantList builtinStickers() const;
    int revision() const { return m_revision; }
    QVariantList notebooks() const { return m_notebooks; }
    QString notebookId() const { return m_notebookId; }
    QString notebookName() const;
    QString frontSection() const { return m_frontSection; }
    int habitSpread() const { return m_habitSpread; }
    int yearlySpread() const { return m_yearlySpread; }
    QVariantList habitSheets() const { return m_habitSheets; }
    QVariantMap yearlyEntries() const { return m_yearlyEntries; }
    QVariantList yearlyExtraPages() const { return m_yearlyExtraPages; }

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
    Q_INVOKABLE void setSelectionFontStyle(QQuickTextDocument *document, int start, int end,
                                           const QString &style);
    Q_INVOKABLE int toggleBulletList(QQuickTextDocument *document, int start, int end);
    Q_INVOKABLE int handleBulletReturn(QQuickTextDocument *document, int cursorPos);
    Q_INVOKABLE bool isBulletLine(QQuickTextDocument *document, int cursorPos) const;
    Q_INVOKABLE void reflowTextAroundRects(QQuickTextDocument *document,
                                           const QVariantList &obstacles,
                                           double pageWidth, double padLeft,
                                           double padRight, double padTop);
    Q_INVOKABLE void applyPageText(QQuickTextDocument *document);
    Q_INVOKABLE void storePageText(QQuickTextDocument *document);
    Q_INVOKABLE void applySlotText(int index, QQuickTextDocument *document);
    Q_INVOKABLE void storeSlotText(int index, QQuickTextDocument *document);
    Q_INVOKABLE void setSlotText(int index, const QString &text);
    Q_INVOKABLE void setAgendaHours(int startHour, int endHour, int stepMinutes = 60);
    Q_INVOKABLE bool setSlotTime(int index, const QString &time);
    Q_INVOKABLE bool addCustomSlot(const QString &time);
    Q_INVOKABLE void removeSlot(int index);
    Q_INVOKABLE void setPageText(const QString &text);
    Q_INVOKABLE void saveStrokes(const QVariantList &strokes);
    Q_INVOKABLE void clearStrokes();
    Q_INVOKABLE bool addReminder(const QString &title, const QString &when);
    Q_INVOKABLE void removeReminder(const QString &id);
    Q_INVOKABLE void playPageSound();
    Q_INVOKABLE void setSoundEnabled(bool enabled);
    Q_INVOKABLE void flush();

    // A small checklist that belongs to the open day.
    Q_INVOKABLE bool addTodo(const QString &text);
    Q_INVOKABLE void toggleTodo(int index);
    Q_INVOKABLE void removeTodo(int index);
    // Copies the day's unfinished tasks to the next day and marks them here
    // as moved. Returns how many were carried over.
    Q_INVOKABLE int carryOverTodos();
    // Every day of the open planner whose notes, hours or tasks contain the
    // text. Case-insensitive the Turkish way (I/ı, İ/i). At most 100 hits.
    Q_INVOKABLE QVariantList search(const QString &query);
    // Coloured labels from a fixed set tag the open day.
    Q_INVOKABLE void toggleLabel(const QString &label);
    // Stickers sit on the notes page at fractions of its size.
    Q_INVOKABLE void addSticker(const QString &glyph, double x, double y);
    Q_INVOKABLE void moveSticker(int index, double x, double y);
    Q_INVOKABLE void removeSticker(int index);
    // Pictures are copied into the planner's own folder, so they travel with
    // an export. Position is the centre and width a fraction of the page.
    Q_INVOKABLE bool addImage(const QUrl &source, double x, double y, double width = 0.4);
    Q_INVOKABLE bool addImageAuto(const QUrl &source, double pageWidth, double pageHeight,
                                  double textTop, double textBottom, double width = 0.36);
    // Sticker sheets: a picture of many stickers is cut into separate ones
    // and kept in a library shared by every planner. Returns how many.
    Q_INVOKABLE int importStickerSheet(const QUrl &source);
    Q_INVOKABLE bool placeLibrarySticker(const QString &file);
    Q_INVOKABLE bool placeBuiltinSticker(const QString &name);
    Q_INVOKABLE void removeLibrarySticker(const QString &file);
    Q_INVOKABLE void resizeSticker(int index, double scale);
    // Note papers: small cards on the page to write on, with a pin, clip,
    // tape or star on top. A library sticker can be the paper instead.
    Q_INVOKABLE bool addNote(const QString &style, const QString &deco,
                             const QString &libraryFile = QString());
    Q_INVOKABLE bool addTextBox(double x, double y);
    Q_INVOKABLE void moveNote(int index, double x, double y);
    Q_INVOKABLE void resizeNote(int index, double width);
    Q_INVOKABLE void rotateNote(int index, double angle);
    Q_INVOKABLE void setNoteText(int index, const QString &text);
    Q_INVOKABLE void setNoteLook(int index, const QString &style, const QString &deco);
    Q_INVOKABLE int bringNoteToFront(int index);
    Q_INVOKABLE void removeNote(int index);
    Q_INVOKABLE void moveImage(int index, double x, double y);
    Q_INVOKABLE void resizeImage(int index, double width);
    Q_INVOKABLE void rotateImage(int index, double angle);
    Q_INVOKABLE void setImageFrame(int index, const QString &frame);
    Q_INVOKABLE void removeImage(int index);
    // Every planner, picture and reminder in one zip, and back again. Import
    // first saves the current data to backups/ so nothing is lost.
    Q_INVOKABLE bool exportArchive(const QUrl &target);
    Q_INVOKABLE bool importArchive(const QUrl &source);
    Q_INVOKABLE QString suggestedArchiveName() const;
    // One entry per day of the month: {day, used, labels, todos, done}.
    Q_INVOKABLE QVariantList monthMarks(int year, int month) const;

    // Separate planners, each with its own cover, pages and reminders.
    Q_INVOKABLE QString addNotebook(const QString &name);
    Q_INVOKABLE void switchNotebook(const QString &id);
    Q_INVOKABLE void renameNotebook(const QString &id, const QString &name);

    // Front-matter spreads sitting right after the cover:
    // Habit Tracker (12x31 year-in-pixels grids) and Yearly Log (3 months/page).
    Q_INVOKABLE void setFrontSection(const QString &section);
    Q_INVOKABLE void openFrontSection(const QString &section, int spreadIndex = 0);
    Q_INVOKABLE void setHabitSpread(int spread);
    Q_INVOKABLE void setYearlySpread(int spread);
    Q_INVOKABLE int addHabitSheet();
    Q_INVOKABLE void removeHabitSheet(int sheetIndex);
    Q_INVOKABLE void setHabitSheetTitle(int sheetIndex, const QString &title);
    Q_INVOKABLE void addHabitLegend(int sheetIndex, const QString &name, const QString &color);
    Q_INVOKABLE void updateHabitLegend(int sheetIndex, int habitIndex,
                                       const QString &name, const QString &color);
    Q_INVOKABLE void removeHabitLegend(int sheetIndex, int habitIndex);
    Q_INVOKABLE void toggleHabitMark(int sheetIndex, int month, int day, const QString &color);
    Q_INVOKABLE void setYearlyText(int month, int day, const QString &text);
    Q_INVOKABLE void setYearlyColor(int month, int day, const QString &color);
    Q_INVOKABLE int addYearlyExtraPage();
    Q_INVOKABLE void removeYearlyExtraPage(int extraIndex);
    Q_INVOKABLE void setYearlyExtraTitle(int extraIndex, const QString &title);
    Q_INVOKABLE void setYearlyExtraRow(int extraIndex, int rowIndex,
                                       const QString &label, const QString &text,
                                       const QString &color);
    Q_INVOKABLE int daysInCoverMonth(int month) const;
    Q_INVOKABLE int weekdayOfCoverDate(int month, int day) const;
    Q_INVOKABLE int daysInYearMonth(int year, int month) const;
    Q_INVOKABLE int weekdayOfDate(int year, int month, int day) const;

signals:
    void dateChanged();
    void pageChanged();
    void agendaConfigChanged();
    void styleChanged();
    void strokesChanged();
    void remindersChanged();
    void soundEnabledChanged();
    void coverModeChanged();
    void coverChanged();
    void statusChanged();
    void reminderTriggered(const QString &title);
    void todosChanged();
    void labelsChanged();
    void stickersChanged();
    void imagesChanged();
    void stickerLibraryChanged();
    void notesChanged();
    void revisionChanged();
    void notebooksChanged();
    void frontSectionChanged();
    void trackersChanged();

public slots:
    void savePage();
    void checkReminders();

private:
    void load();
    void loadPage();
    QDate coverYearStart() const;
    void lockCoverYear();
    QDate coverYearEnd() const;
    void persistPages();
    void persistCover();
    void persistReminders();
    void persistTrackers();
    void ensureDefaultHabitSheets();
    void notify(const QString &title);
    void say(const QString &text);
    void loadNotebooks();
    void persistNotebooks();
    QString notebookDirectory(const QString &id) const;
    void openDirectory();

    QString m_rootDirectory;
    QString m_dataDirectory;
    QVariantList m_notebooks;
    QString m_notebookId = "main";
    QString m_frontSection; // "", "habits", "yearly"
    int m_habitSpread = 0;
    int m_yearlySpread = 0;
    QVariantList m_habitSheets;
    QVariantMap m_yearlyEntries;
    QVariantList m_yearlyExtraPages;
    QVariantList m_todos;
    QStringList m_labels;
    QVariantList m_stickers;
    QVariantList m_images;
    QVariantList m_notes;
    int m_revision = 0;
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
    QStringList m_slotTimes;
    int m_agendaStart = 8;
    int m_agendaEnd = 23;
    int m_agendaStep = 60;
    QVariantList m_strokes;
    bool m_soundEnabled = true;
    bool m_coverMode = true;
    QString m_status;
    QTimer m_saveTimer;
    QTimer m_reminderTimer;
    Sound m_sound;
};
