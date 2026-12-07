#include <QDir>
#include <QFile>
#include <QTemporaryDir>
#include <QtTest>

#include "backend.h"
#include "cli.h"
#include "sound.h"
#include "theme.h"
#include "translator.h"

class AjandaTests : public QObject {
    Q_OBJECT

private slots:
    void pageWritingPersists()
    {
        QTemporaryDir dir;
        {
            Backend backend(dir.path());
            backend.setSlotText(2, "Toplantı");
            backend.flush();
        }
        Backend reopened(dir.path());
        QCOMPARE(reopened.slotTexts().at(2).toString(), QString("Toplantı"));
        QVERIFY(QFile::exists(dir.path() + "/pages.json"));
    }

    void newPageUsesBookStyle()
    {
        QTemporaryDir dir;
        Backend backend(dir.path());
        QCOMPARE(backend.fontStyle(), QString("book"));
        QVERIFY(backend.textColor().isEmpty());
    }

    void coverPageIsFirstAndPersists()
    {
        QTemporaryDir dir;
        {
            Backend backend(dir.path());
            QVERIFY(backend.coverMode());
            const QString initialYear = backend.coverYear();
            QCOMPARE(initialYear.size(), 4);
            backend.setCoverField("coverYear", "20");
            QCOMPARE(backend.coverYear(), initialYear);
            backend.setCoverField("coverYear", "20a6");
            QCOMPARE(backend.coverYear(), initialYear);
            backend.setCoverField("coverYear", "2099");
            QCOMPARE(backend.coverYear(), QString("2099"));

            backend.setCoverField("coverOwner", QString(40, 'a'));
            QCOMPARE(backend.coverOwner().size(), 30);
            backend.setCoverField("coverOwner", "İlknur");
            backend.setCoverField("coverTheme", "Sakinlik");
            backend.setCoverField("coverNote", "Hatırla");
            backend.setCoverField("unknown", "yok");

            backend.stepDay(-1);
            QVERIFY(backend.coverMode());
            backend.stepDay(1);
            QVERIFY(!backend.coverMode());
            backend.showCover();
            QVERIFY(backend.coverMode());
            backend.goToday();
            QVERIFY(!backend.coverMode());
            backend.flush();
        }
        Backend reopened(dir.path());
        QVERIFY(reopened.coverMode());
        QCOMPARE(reopened.coverOwner(), QString("İlknur"));
        QCOMPARE(reopened.coverTheme(), QString("Sakinlik"));
        QCOMPARE(reopened.coverNote(), QString("Hatırla"));
        QVERIFY(QFile::exists(dir.path() + "/cover.json"));
        QVERIFY(!reopened.pageDates().contains("cover"));
        QVERIFY(reopened.exportJson().contains("\"cover\""));
    }

    void plannerStaysInsideSelectedYear()
    {
        QTemporaryDir dir;
        Backend backend(dir.path());
        backend.setCoverField("coverYear", "2030");
        QCOMPARE(backend.date(), QString("2030-01-01"));

        backend.openNotebook();
        QVERIFY(!backend.coverMode());
        QCOMPARE(backend.date(), QString("2030-01-01"));

        // Going back from 1 January returns to the cover page.
        backend.stepDay(-1);
        QVERIFY(backend.coverMode());
        QCOMPARE(backend.date(), QString("2030-01-01"));

        backend.openNotebook();
        QCOMPARE(backend.date(), QString("2030-01-01"));

        // The last day cannot roll over into the next year.
        backend.setDate("2030-12-31");
        backend.stepDay(1);
        QCOMPARE(backend.date(), QString("2030-12-31"));

        // A date before the selected year goes back to the cover.
        backend.setDate("2029-12-31");
        QVERIFY(backend.coverMode());

        // Today is clamped into the selected year.
        backend.openNotebook();
        backend.goToday();
        QVERIFY(!backend.coverMode());
        QCOMPARE(QDate::fromString(backend.date(), Qt::ISODate).year(), 2030);
    }

    void styleAndPageTypePersist()
    {
        QTemporaryDir dir;
        {
            Backend backend(dir.path());
            backend.setPageType("dots");
            backend.setFontStyle("hand");
            backend.setFontSize(18);
            backend.setTextColor("#a44a3f");
            backend.setPageText("Bir not");
            backend.flush();
        }
        Backend reopened(dir.path());
        QCOMPARE(reopened.pageType(), QString("dots"));
        QCOMPARE(reopened.fontStyle(), QString("hand"));
        QCOMPARE(reopened.fontSize(), 18);
        QCOMPARE(reopened.textColor(), QString("#a44a3f"));
        reopened.setTextColor("not-a-colour");
        QCOMPARE(reopened.textColor(), QString("#a44a3f"));
        QCOMPARE(reopened.pageText(), QString("Bir not"));
        QVERIFY(!reopened.longDate().isEmpty());
    }

    void everyWritingStyleIsAccepted()
    {
        QTemporaryDir dir;
        Backend backend(dir.path());
        const QStringList styles{"plain", "book", "hand", "cursive",
                                 "print", "news", "typewriter", "mono"};
        for (const QString &style : styles) {
            backend.setFontStyle(style);
            QCOMPARE(backend.fontStyle(), style);
        }
        backend.setFontStyle("unknown");
        QCOMPARE(backend.fontStyle(), QString("mono"));
    }

    void gridPageTypeIsAccepted()
    {
        QTemporaryDir dir;
        {
            Backend backend(dir.path());
            backend.setPageType("grid");
            QCOMPARE(backend.pageType(), QString("grid"));
            backend.flush();
        }
        Backend reopened(dir.path());
        QCOMPARE(reopened.pageType(), QString("grid"));
        reopened.setPageType("not-a-page");
        QCOMPARE(reopened.pageType(), QString("grid"));
    }

    void strokesStayOnTheirPage()
    {
        QTemporaryDir dir;
        {
            Backend backend(dir.path());
            const QString day1 = backend.coverYear() + "-01-02";
            const QString day2 = backend.coverYear() + "-01-03";
            backend.setDate(day1);
            QVariantList stroke;
            QVariantMap mark;
            mark.insert("color", "#FF0000");
            mark.insert("width", 3.0);
            mark.insert("points", QVariantList{0.1, 0.2, 0.3, 0.4});
            stroke << mark;
            backend.saveStrokes(stroke);
            backend.setDate(day2);
            QCOMPARE(backend.strokes().size(), 0);
        }
        Backend reopened(dir.path());
        const QString day1 = reopened.coverYear() + "-01-02";
        const QString day2 = reopened.coverYear() + "-01-03";
        reopened.setDate(day2);
        QCOMPARE(reopened.strokes().size(), 0);
        reopened.setDate(day1);
        QCOMPARE(reopened.strokes().size(), 1);
        QCOMPARE(reopened.strokes().at(0).toMap().value("color").toString(), QString("#FF0000"));
    }

    void remindersPersistAndValidate()
    {
        QTemporaryDir dir;
        {
            Backend backend(dir.path());
            QVERIFY(!backend.addReminder("", "2099-01-01 10:00"));
            QVERIFY(backend.addReminder("Dişçi", "2099-01-01 10:00"));
            QCOMPARE(backend.reminders().size(), 1);
        }
        Backend reopened(dir.path());
        QCOMPARE(reopened.reminders().size(), 1);
        QCOMPARE(reopened.reminders().at(0).toMap().value("title").toString(), QString("Dişçi"));
        const QString id = reopened.reminders().at(0).toMap().value("id").toString();
        reopened.removeReminder(id);
        QCOMPARE(reopened.reminders().size(), 0);
    }

    void dueReminderFiresOnce()
    {
        QTemporaryDir dir;
        Backend backend(dir.path());
        const QString past = QDateTime::currentDateTime().addSecs(-120).toString("yyyy-MM-dd HH:mm");
        QSignalSpy fired(&backend, &Backend::reminderTriggered);
        QVERIFY(backend.addReminder("Eski", past));
        QCOMPARE(fired.count(), 1);
        backend.checkReminders();
        QCOMPARE(fired.count(), 1);
        QVERIFY(backend.reminders().at(0).toMap().value("fired").toBool());
    }

    void cliExportsJson()
    {
        QTemporaryDir dir;
        Backend backend(dir.path());
        backend.setPageText("CLI notu");
        backend.flush();
        QCOMPARE(runCli({"export", "--json"}, backend), 0);
        QCOMPARE(runCli({"list", "--json"}, backend), 0);
        QCOMPARE(runCli({"export"}, backend), 1);
        QCOMPARE(runCli({"unknown", "--json"}, backend), 1);
    }

    void soundIsGeneratedLocally()
    {
        QTemporaryDir dir;
        Sound sound(dir.path() + "/cache");
        QVERIFY(QFile::exists(sound.file()));
        const QByteArray wav = Sound::pageFlipWav();
        QVERIFY(wav.startsWith("RIFF"));
        QVERIFY(wav.contains("WAVE"));
        QVERIFY(wav.size() > 44);
    }

    void themeFallsBack()
    {
        QTemporaryDir dir;
        Theme theme(dir.path());
        QCOMPARE(theme.accent(), QString("#FFD60A"));
        QCOMPARE(theme.accentForeground(), QString("black"));
    }

    void themeReadsAccent()
    {
        QTemporaryDir dir;
        QDir(dir.path()).mkpath("theme");
        QFile colors(dir.path() + "/theme/colors.toml");
        QVERIFY(colors.open(QIODevice::WriteOnly));
        colors.write("accent = \"#112233\"\n");
        colors.close();

        Theme theme(dir.path());
        QCOMPARE(theme.accent(), QString("#112233"));
        QCOMPARE(theme.accentForeground(), QString("white"));
    }

    void themeFollowsHyprlandRounding()
    {
        QTemporaryDir dir;
        const QString response = dir.filePath("response.json"), command = dir.filePath("hyprctl");
        auto write = [](const QString &path, const QByteArray &data) {
            QFile file(path);
            return file.open(QIODevice::WriteOnly) && file.write(data) == data.size();
        };
        QVERIFY(write(command, "#!/bin/sh\ncat '" + response.toUtf8() + "'\n"));
        QVERIFY(QFile::setPermissions(command, QFile::ReadOwner | QFile::WriteOwner | QFile::ExeOwner));
        QVERIFY(write(response, "{\"int\":0}"));

        Theme theme(dir.path(), nullptr, command);
        QCOMPARE(theme.radius(), 0);
        QVERIFY(write(response, "{\"int\":6}"));
        QTRY_COMPARE(theme.radius(), 6);
    }

    void translatorFallsBackToEnglish()
    {
        QTemporaryDir dir;
        Translator translator(dir.path() + "/language", dir.path());
        QCOMPARE(translator.language(), QString("en"));
        QVERIFY(translator.translate("Main", "Save").isNull());
    }

    void translatorFollowsTheLanguageFile()
    {
        QTemporaryDir dir;
        write(dir.path() + "/language", "pt-BR\n");
        write(dir.path() + "/pt.json", R"({"Save": "Guardar", "Open": "Abrir"})");
        write(dir.path() + "/pt-BR.json", R"({"Save": "Salvar"})");

        Translator translator(dir.path() + "/language", dir.path());
        QCOMPARE(translator.language(), QString("pt-BR"));
        QCOMPARE(translator.translate("Main", "Save"), QString("Salvar"));
        QCOMPARE(translator.translate("Main", "Open"), QString("Abrir"));
        QVERIFY(translator.translate("Main", "Quit").isNull());
    }

    void translatorPicksPluralForms()
    {
        QTemporaryDir dir;
        write(dir.path() + "/language", "ru\n");
        write(dir.path() + "/en.json", R"({"%n clips": {"one": "%n clip", "other": "%n clips"}})");
        write(dir.path() + "/ru.json", R"({"%n clips": {"one": "%n клип", "few": "%n клипа", "many": "%n клипов", "other": "%n клипа"}})");

        Translator translator(dir.path() + "/language", dir.path());
        QCOMPARE(translator.translate("Main", "%n clips", nullptr, 21), QString("%n клип"));
        QCOMPARE(translator.translate("Main", "%n clips", nullptr, 22), QString("%n клипа"));
        QCOMPARE(translator.translate("Main", "%n clips", nullptr, 25), QString("%n клипов"));
        QCOMPARE(Translator::pluralCategory("ar", 11), QString("many"));
        QCOMPARE(Translator::pluralCategory("ja", 1), QString("other"));
    }

private:
    static void write(const QString &path, const QByteArray &contents)
    {
        QFile file(path);
        QVERIFY(file.open(QIODevice::WriteOnly));
        file.write(contents);
    }
};

QTEST_MAIN(AjandaTests)
#include "ajanda_tests.moc"
