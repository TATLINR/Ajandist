#include <QDir>
#include <QFile>
#include <QTemporaryDir>
#include <QImage>
#include <QPainter>
#include <QQmlApplicationEngine>
#include <QQmlComponent>
#include <QQmlContext>
#include <QQmlEngine>
#include <QQuickItem>
#include <QQuickTextDocument>
#include <QQuickWindow>
#include <QTextBlock>
#include <QTextBlockFormat>
#include <QTextDocument>
#include <QTextLayout>
#include "stickersheet.h"
#include <QUrl>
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

    void agendaHoursConfigureEditAndPersist()
    {
        QTemporaryDir dir;
        {
            Backend backend(dir.path());
            backend.openNotebook();
            QCOMPARE(backend.agendaStartHour(), 8);
            QCOMPARE(backend.agendaEndHour(), 23);
            QCOMPARE(backend.slotTimes().first(), QString("08:00"));
            QCOMPARE(backend.slotTimes().last(), QString("23:00"));

            // Write a plan at 10:00 (index 2), then expand schedule to 06:00-22:00 every 30 min.
            backend.setSlotText(2, "Diş randevusu");
            backend.setAgendaHours(6, 22, 30);
            QCOMPARE(backend.agendaStartHour(), 6);
            QCOMPARE(backend.agendaEndHour(), 22);
            QCOMPARE(backend.agendaStepMinutes(), 30);
            const int tenIdx = backend.slotTimes().indexOf("10:00");
            QVERIFY(tenIdx >= 0);
            QCOMPARE(backend.slotTexts().at(tenIdx).toString(), QString("Diş randevusu"));

            // Edit a slot time inline, add a custom time, and remove a slot.
            QVERIFY(backend.setSlotTime(0, "6:15"));
            QCOMPARE(backend.slotTimes().at(0), QString("06:15"));
            QVERIFY(!backend.setSlotTime(0, "99:99"));
            QVERIFY(backend.addCustomSlot("22:45"));
            QCOMPARE(backend.slotTimes().last(), QString("22:45"));
            const int beforeCount = backend.slotTimes().size();
            backend.removeSlot(beforeCount - 1);
            QCOMPARE(backend.slotTimes().size(), beforeCount - 1);
            backend.flush();
        }
        Backend reopened(dir.path());
        reopened.openNotebook();
        QCOMPARE(reopened.agendaStartHour(), 6);
        QCOMPARE(reopened.agendaEndHour(), 22);
        QCOMPARE(reopened.agendaStepMinutes(), 30);
        QCOMPARE(reopened.slotTimes().at(0), QString("06:15"));
        const int tenIdx = reopened.slotTimes().indexOf("10:00");
        QVERIFY(tenIdx >= 0);
        QCOMPARE(reopened.slotTexts().at(tenIdx).toString(), QString("Diş randevusu"));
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

            QVERIFY(!backend.coverYearLocked());
            backend.stepDay(-1);
            QVERIFY(backend.coverMode());
            backend.stepDay(1);
            QVERIFY(!backend.coverMode());
            // Opening the planner fixes the year for good.
            QVERIFY(backend.coverYearLocked());
            backend.showCover();
            backend.setCoverField("coverYear", "2040");
            QCOMPARE(backend.coverYear(), QString("2099"));
            backend.showCover();
            QVERIFY(backend.coverMode());
            backend.goToday();
            QVERIFY(!backend.coverMode());
            backend.flush();
        }
        Backend reopened(dir.path());
        QVERIFY(reopened.coverMode());
        QVERIFY(reopened.coverYearLocked());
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

    void highlighterStrokesPersistAndValidate()
    {
        QTemporaryDir dir;
        const QString day = Backend(dir.path()).coverYear() + "-01-05";
        {
            Backend backend(dir.path());
            backend.setDate(day);
            QVariantMap pen;
            pen.insert("color", "#3f6f95");
            pen.insert("width", 40.0);
            pen.insert("tool", "unknown");
            pen.insert("points", QVariantList{0.1, 0.2, 0.4, 0.2});

            QVariantMap highlight;
            highlight.insert("color", "#f7e052");
            highlight.insert("width", 32.0);
            highlight.insert("tool", "highlighter");
            highlight.insert("points", QVariantList{0.1, 0.5, 0.8, 0.5});

            QVariantMap wideHighlight;
            wideHighlight.insert("color", "#ff9ec7");
            wideHighlight.insert("width", 90.0);
            wideHighlight.insert("tool", "highlighter");
            wideHighlight.insert("points", QVariantList{0.2, 0.6, 0.7, 0.6});

            backend.saveStrokes({pen, highlight, wideHighlight});
        }
        Backend reopened(dir.path());
        reopened.setDate(day);
        QCOMPARE(reopened.strokes().size(), 3);

        const QVariantMap savedPen = reopened.strokes().at(0).toMap();
        QCOMPARE(savedPen.value("width").toDouble(), 24.0);
        QVERIFY(!savedPen.contains("tool"));

        const QVariantMap savedHighlight = reopened.strokes().at(1).toMap();
        QCOMPARE(savedHighlight.value("color").toString(), QString("#f7e052"));
        QCOMPARE(savedHighlight.value("width").toDouble(), 32.0);
        QCOMPARE(savedHighlight.value("tool").toString(), QString("highlighter"));

        const QVariantMap savedWide = reopened.strokes().at(2).toMap();
        QCOMPARE(savedWide.value("width").toDouble(), 48.0);
        QCOMPARE(savedWide.value("tool").toString(), QString("highlighter"));
    }

    void shapeStrokesPersistAndValidate()
    {
        QTemporaryDir dir;
        const QString day = Backend(dir.path()).coverYear() + "-01-06";
        const QStringList shapes{"triangle", "rect", "circle", "heart", "star", "arrow"};
        {
            Backend backend(dir.path());
            backend.setDate(day);
            QVariantList list;
            for (const QString &shape : shapes) {
                QVariantMap mark;
                mark.insert("color", "#000000");
                mark.insert("width", 4.0);
                mark.insert("tool", "shape");
                mark.insert("shape", shape);
                mark.insert("points", QVariantList{0.1, 0.2, 0.5, 0.6});
                list << mark;
            }
            QVariantMap bogus;
            bogus.insert("color", "#ffffff");
            bogus.insert("width", 4.0);
            bogus.insert("tool", "shape");
            bogus.insert("shape", "hexagon");
            bogus.insert("points", QVariantList{0.1, 0.2, 0.5, 0.6});
            list << bogus;
            backend.saveStrokes(list);
        }
        Backend reopened(dir.path());
        reopened.setDate(day);
        QCOMPARE(reopened.strokes().size(), 7);
        for (int i = 0; i < shapes.size(); ++i) {
            const QVariantMap mark = reopened.strokes().at(i).toMap();
            QCOMPARE(mark.value("tool").toString(), QString("shape"));
            QCOMPARE(mark.value("shape").toString(), shapes.at(i));
        }
        const QVariantMap sanitized = reopened.strokes().at(6).toMap();
        QVERIFY(!sanitized.contains("tool"));
        QVERIFY(!sanitized.contains("shape"));
    }

    void imageFramesPersistAndValidate()
    {
        QTemporaryDir dir;
        QTemporaryDir outside;
        const QString picture = outside.path() + "/framed.png";
        QImage img(16, 12, QImage::Format_RGB32);
        img.fill(Qt::blue);
        QVERIFY(img.save(picture));
        {
            Backend backend(dir.path());
            backend.openNotebook();
            QVERIFY(backend.addImage(QUrl::fromLocalFile(picture), 0.28, 0.28));
            backend.setImageFrame(0, "polaroid");
            QCOMPARE(backend.images().at(0).toMap().value("frame").toString(), QString("polaroid"));
            backend.setImageFrame(0, "invalid-frame");
            QCOMPARE(backend.images().at(0).toMap().value("frame").toString(), QString("polaroid"));
            backend.setImageFrame(0, "vintage");
            backend.flush();
        }
        Backend reopened(dir.path());
        reopened.openNotebook();
        QCOMPARE(reopened.images().size(), 1);
        QCOMPARE(reopened.images().at(0).toMap().value("frame").toString(), QString("vintage"));
        reopened.setImageFrame(0, "none");
        QVERIFY(!reopened.images().at(0).toMap().contains("frame"));
    }

    void bulletListTogglesAndContinues()
    {
        QQmlEngine engine;
        QQmlComponent comp(&engine);
        comp.setData("import QtQuick\nTextEdit { textFormat: TextEdit.RichText }", QUrl());
        std::unique_ptr<QObject> obj(comp.create());
        QVERIFY(obj);
        auto *doc = obj->property("textDocument").value<QQuickTextDocument *>();
        QVERIFY(doc && doc->textDocument());

        QTemporaryDir dir;
        Backend backend(dir.path());

        // Toggle bullet on an empty document adds "• " and moves cursor to 2.
        int pos = backend.toggleBulletList(doc, 0, 0);
        QCOMPARE(doc->textDocument()->toPlainText(), QStringLiteral("• "));
        QCOMPARE(pos, 2);
        QVERIFY(backend.isBulletLine(doc, pos));

        // Pressing Enter on an empty bullet exits bullet mode.
        pos = backend.handleBulletReturn(doc, pos);
        QCOMPARE(doc->textDocument()->toPlainText(), QString());
        QCOMPARE(pos, 0);
        QVERIFY(!backend.isBulletLine(doc, pos));

        // Toggle bullets on multiple selected lines, then auto-continue on Enter.
        doc->textDocument()->setPlainText(QStringLiteral("Birinci\nİkinci"));
        pos = backend.toggleBulletList(doc, 0, doc->textDocument()->toPlainText().size());
        QCOMPARE(doc->textDocument()->toPlainText(), QStringLiteral("• Birinci\n• İkinci"));

        pos = backend.handleBulletReturn(doc, pos);
        QCOMPARE(doc->textDocument()->toPlainText(), QStringLiteral("• Birinci\n• İkinci\n• "));
        QVERIFY(backend.isBulletLine(doc, pos));

        // Pressing Enter at the very start of a bullet line inserts a blank
        // line above it so the user can push text down from the top.
        int pushed = backend.handleBulletReturn(doc, 0);
        QCOMPARE(doc->textDocument()->toPlainText(), QStringLiteral("\n• Birinci\n• İkinci\n• "));
        QCOMPARE(pushed, 1);

        // Toggling when all selected lines are bulleted removes bullets cleanly.
        doc->textDocument()->setPlainText(QStringLiteral("• Birinci\n• İkinci"));
        backend.toggleBulletList(doc, 0, doc->textDocument()->toPlainText().size());
        QCOMPARE(doc->textDocument()->toPlainText(), QStringLiteral("Birinci\nİkinci"));
    }

    void selectionStylePersistsOnlyOnSelectedText()
    {
        QQmlEngine engine;
        QQmlComponent comp(&engine);
        comp.setData("import QtQuick\nTextEdit { textFormat: TextEdit.RichText }", QUrl());
        std::unique_ptr<QObject> obj(comp.create());
        QVERIFY(obj);
        auto *doc = obj->property("textDocument").value<QQuickTextDocument *>();
        QVERIFY(doc && doc->textDocument());
        doc->textDocument()->setPlainText("Merhaba dünya");

        QTemporaryDir dir;
        {
            Backend backend(dir.path());
            backend.openNotebook();
            backend.setSelectionFontStyle(doc, 8, 13, "hand");
            backend.storePageText(doc);
            backend.flush();
        }
        Backend reopened(dir.path());
        reopened.openNotebook();
        QVERIFY(reopened.pageText().contains("Caveat"));
        QVERIFY(reopened.pageText().contains("Merhaba"));
        QCOMPARE(reopened.pageText().contains("dünya"), true);
    }

    void freeformTextBoxPersistsAtPosition()
    {
        QTemporaryDir dir;
        {
            Backend backend(dir.path());
            backend.openNotebook();
            QVERIFY(backend.addTextBox(0.75, 0.8));
            backend.setNoteText(0, "Köşedeki not");
            backend.resizeNote(0, 0.10);
            backend.rotateNote(0, -45.0);
            backend.flush();
        }
        Backend reopened(dir.path());
        reopened.openNotebook();
        QCOMPARE(reopened.notes().size(), 1);
        const QVariantMap box = reopened.notes().at(0).toMap();
        QCOMPARE(box.value("style").toString(), QString("text"));
        QCOMPARE(box.value("x").toDouble(), 0.75);
        QCOMPARE(box.value("y").toDouble(), 0.8);
        QCOMPARE(box.value("w").toDouble(), 0.10);
        QCOMPARE(box.value("r").toDouble(), 315.0);
        QCOMPARE(box.value("text").toString(), QString("Köşedeki not"));
    }

    void splitScreenKeepsBalancedPageProportions()
    {
        QTemporaryDir dir;
        Backend backend(dir.path());
        backend.openNotebook();
        Theme theme(dir.path());
        QQmlApplicationEngine engine;
        engine.rootContext()->setContextProperty("backend", &backend);
        engine.rootContext()->setContextProperty("theme", &theme);
        engine.load(QUrl("qrc:/Main.qml"));
        QVERIFY(!engine.rootObjects().isEmpty());

        auto *window = qobject_cast<QQuickWindow *>(engine.rootObjects().first());
        QVERIFY(window);
        // Vertical split-screen geometry (half of a 1920x1080 display).
        window->resize(940, 1020);
        window->show();
        QVERIFY(QTest::qWaitForWindowExposed(window));
        QTest::qWait(40);

        std::function<QQuickItem *(QQuickItem *, const QString &)> findItem;
        findItem = [&findItem](QQuickItem *root, const QString &name) -> QQuickItem * {
            if (!root) return nullptr;
            if (root->objectName() == name) return root;
            for (QQuickItem *c : root->childItems())
                if (auto *hit = findItem(c, name))
                    return hit;
            return nullptr;
        };

        QQuickItem *single = findItem(window->contentItem(), "singleSheet");
        QVERIFY(single && single->isVisible());
        const double ratio = single->width() / single->height();
        QVERIFY2(ratio >= 0.55 && ratio <= 0.86, qPrintable(QString("ratio=%1").arg(ratio)));
    }

    void photoFrameResizeAndDeleteWorkInUi()
    {
        QTemporaryDir dir;
        QTemporaryDir outside;
        const QString picture = outside.path() + "/photo.png";
        QImage img(120, 90, QImage::Format_RGB32);
        img.fill(Qt::darkGreen);
        QVERIFY(img.save(picture));

        Backend backend(dir.path());
        backend.openNotebook();
        backend.setPageType("lines");
        QVERIFY(backend.addImage(QUrl::fromLocalFile(picture), 0.4, 0.4, 0.3));

        Theme theme(dir.path());
        QQmlApplicationEngine engine;
        engine.rootContext()->setContextProperty("backend", &backend);
        engine.rootContext()->setContextProperty("theme", &theme);
        engine.load(QUrl("qrc:/Main.qml"));
        QVERIFY(!engine.rootObjects().isEmpty());

        auto *window = qobject_cast<QQuickWindow *>(engine.rootObjects().first());
        QVERIFY(window);
        window->resize(1200, 800);
        window->show();
        QVERIFY(QTest::qWaitForWindowExposed(window));

        // Select the image just like FormatBar does after adding a photo.
        QMetaObject::invokeMethod(window, "selectObject", Q_ARG(QVariant, "image"), Q_ARG(QVariant, 0));
        QTest::qWait(50);

        std::function<void(QQuickItem *, const QString &, QList<QQuickItem *> &)> collect;
        collect = [&collect](QQuickItem *root, const QString &name, QList<QQuickItem *> &out) {
            if (!root)
                return;
            if (root->objectName() == name)
                out << root;
            for (QQuickItem *child : root->childItems())
                collect(child, name, out);
        };
        auto findVisible = [window, &collect](const QString &name) -> QQuickItem * {
            QList<QQuickItem *> items;
            collect(window->contentItem(), name, items);
            for (QQuickItem *it : items) {
                bool vis = it->isVisible();
                for (QQuickItem *p = it->parentItem(); p && vis; p = p->parentItem())
                    vis = p->isVisible();
                if (vis && it->width() > 0 && it->height() > 0)
                    return it;
            }
            return nullptr;
        };

        // 1) Click the Polaroid frame button on the photo toolbar.
        QQuickItem *polaroidBtn = findVisible("frameButton_polaroid");
        QVERIFY(polaroidBtn);
        const QPoint polaroidPt = polaroidBtn->mapToScene(QPointF(polaroidBtn->width() / 2, polaroidBtn->height() / 2)).toPoint();
        QTest::mouseClick(window, Qt::LeftButton, Qt::NoModifier, polaroidPt);
        QTRY_COMPARE(backend.images().at(0).toMap().value("frame").toString(), QString("polaroid"));

        // 2) Drag a corner resize handle outward to enlarge the photo.
        QQuickItem *handle = nullptr;
        QTRY_VERIFY((handle = findVisible("resizeHandle")) != nullptr);
        const QPoint hStart = handle->mapToScene(QPointF(handle->width() / 2, handle->height() / 2)).toPoint();
        QQuickItem *pageImg = findVisible("pageImage");
        QVERIFY(pageImg);
        const QPoint center = pageImg->mapToScene(QPointF(pageImg->width() / 2, pageImg->height() / 2)).toPoint();
        const QPoint dirVec = hStart - center;
        const QPoint hEnd = hStart + QPoint(dirVec.x() > 0 ? 80 : -80, dirVec.y() > 0 ? 60 : -60);
        const double beforeW = backend.images().at(0).toMap().value("w").toDouble();
        QTest::mousePress(window, Qt::LeftButton, Qt::NoModifier, hStart);
        QTest::mouseMove(window, hEnd, 20);
        QTest::mouseRelease(window, Qt::LeftButton, Qt::NoModifier, hEnd);
        QTRY_VERIFY(backend.images().at(0).toMap().value("w").toDouble() > beforeW + 0.05);

        // 3) Drag the 360° rotate handle sideways to rotate the photo & frame.
        QQuickItem *rotHandle = nullptr;
        QTRY_VERIFY((rotHandle = findVisible("rotateHandle")) != nullptr);
        const QPoint rStart = rotHandle->mapToScene(QPointF(rotHandle->width() / 2, rotHandle->height() / 2)).toPoint();
        const QPoint rEnd = rStart + QPoint(70, -40);
        QTest::mousePress(window, Qt::LeftButton, Qt::NoModifier, rStart);
        QTest::mouseMove(window, rEnd, 20);
        QTest::mouseRelease(window, Qt::LeftButton, Qt::NoModifier, rEnd);
        QTRY_VERIFY(backend.images().at(0).toMap().value("r").toDouble() > 1.0);

        // 4) Click the delete button on the photo toolbar.
        QQuickItem *delBtn = nullptr;
        QTRY_VERIFY((delBtn = findVisible("removeObject")) != nullptr);
        const QPoint delPt = delBtn->mapToScene(QPointF(delBtn->width() / 2, delBtn->height() / 2)).toPoint();
        QTest::mouseClick(window, Qt::LeftButton, Qt::NoModifier, delPt);
        QTRY_COMPARE(backend.images().size(), 0);
    }

    void photoRotationAutoPlacementAndTextReflow()
    {
        QTemporaryDir dir;
        QTemporaryDir outside;
        const QString picture = outside.path() + "/auto.png";
        QImage img(200, 150, QImage::Format_RGB32);
        img.fill(Qt::darkCyan);
        QVERIFY(img.save(picture));

        // 1) Rotation normalization and persistence.
        {
            Backend backend(dir.path());
            backend.openNotebook();
            // Text occupies top y=24..200 of a 600x700 page; auto-placed photo should sit below it.
            QVERIFY(backend.addImageAuto(QUrl::fromLocalFile(picture), 600, 700, 24, 200, 0.36));
            const QVariantMap first = backend.images().at(0).toMap();
            QVERIFY(first.value("y").toDouble() > 0.35);

            // Second photo should find a different non-overlapping spot.
            QVERIFY(backend.addImageAuto(QUrl::fromLocalFile(picture), 600, 700, 24, 200, 0.36));
            const QVariantMap second = backend.images().at(1).toMap();
            QVERIFY(qAbs(first.value("x").toDouble() - second.value("x").toDouble()) > 0.1
                    || qAbs(first.value("y").toDouble() - second.value("y").toDouble()) > 0.1);

            backend.rotateImage(0, -30.0);
            QCOMPARE(backend.images().at(0).toMap().value("r").toDouble(), 330.0);
            backend.rotateImage(1, 360.0);
            QVERIFY(!backend.images().at(1).toMap().contains("r"));
            backend.flush();
        }
        {
            Backend reopened(dir.path());
            reopened.openNotebook();
            QCOMPARE(reopened.images().at(0).toMap().value("r").toDouble(), 330.0);
        }

        // 2) Per-line text reflow: a SINGLE continuous paragraph narrows beside
        // a photo and immediately expands back to full width once below it!
        QQmlEngine engine;
        QQmlComponent comp(&engine);
        comp.setData("import QtQuick\nTextEdit { width: 500; wrapMode: TextEdit.Wrap; textFormat: TextEdit.RichText }", QUrl());
        std::unique_ptr<QObject> obj(comp.create());
        QVERIFY(obj);
        auto *doc = obj->property("textDocument").value<QQuickTextDocument *>();
        QVERIFY(doc && doc->textDocument());
        doc->textDocument()->setTextWidth(452.0);
        doc->textDocument()->setPlainText(QString(600, QChar('a')));

        Backend backend(dir.path());

        // Right-side photo at y=20..120: top lines narrow to left of photo,
        // lines below y=120 expand all the way across the full width (~452px)!
        QVariantMap rightPhoto{{"x", 310.0}, {"y", 20.0}, {"w", 160.0}, {"h", 100.0}};
        backend.reflowTextAroundRects(doc, {rightPhoto}, 500, 24, 24, 24);
        QTextLayout *tl = doc->textDocument()->begin().layout();
        QVERIFY(tl && tl->lineCount() >= 8);
        QVERIFY2(tl->lineAt(0).width() < 300.0, qPrintable(QString("line0 width=%1").arg(tl->lineAt(0).width())));
        QVERIFY2(tl->lineAt(tl->lineCount() - 1).width() > 420.0,
                 qPrintable(QString("lastLine width=%1").arg(tl->lineAt(tl->lineCount() - 1).width())));

        // Left-side photo -> top line starts to the right of photo (x > 150),
        // bottom line returns to x == 0 and full width!
        QVariantMap leftPhoto{{"x", 24.0}, {"y", 20.0}, {"w", 160.0}, {"h", 100.0}};
        backend.reflowTextAroundRects(doc, {leftPhoto}, 500, 24, 24, 24);
        tl = doc->textDocument()->begin().layout();
        QVERIFY(tl && tl->lineCount() >= 8);
        QVERIFY(tl->lineAt(0).x() > 150.0);
        QCOMPARE(tl->lineAt(tl->lineCount() - 1).x(), 0.0);
        QVERIFY(tl->lineAt(tl->lineCount() - 1).width() > 420.0);

        // Wide centered photo -> first line jumps cleanly below the photo (y > 100)!
        QVariantMap widePhoto{{"x", 60.0}, {"y", 20.0}, {"w", 380.0}, {"h", 100.0}};
        backend.reflowTextAroundRects(doc, {widePhoto}, 500, 24, 24, 24);
        tl = doc->textDocument()->begin().layout();
        QVERIFY(tl && tl->lineCount() >= 1);
        QVERIFY(tl->lineAt(0).y() > 100.0);

        // Clearing obstacles restores line 0 to x=0, y=0, full width!
        backend.reflowTextAroundRects(doc, {}, 500, 24, 24, 24);
        tl = doc->textDocument()->begin().layout();
        QCOMPARE(tl->lineAt(0).x(), 0.0);
        QCOMPARE(tl->lineAt(0).y(), 0.0);
        QVERIFY(tl->lineAt(0).width() > 420.0);
    }

    void continuousParagraphExpandsBelowPhotoInUi()
    {
        QTemporaryDir dir;
        QTemporaryDir outside;
        const QString picture = outside.path() + "/top_right.png";
        QImage img(200, 150, QImage::Format_RGB32);
        img.fill(Qt::darkMagenta);
        QVERIFY(img.save(picture));

        Backend backend(dir.path());
        backend.openNotebook();
        backend.setPageType("lines");
        backend.setPageText(QString(900, QChar('a')));
        // Place a Polaroid photo in the top-right corner, matching the user's layout.
        QVERIFY(backend.addImage(QUrl::fromLocalFile(picture), 0.78, 0.18, 0.36));
        backend.setImageFrame(0, "polaroid");

        Theme theme(dir.path());
        QQmlApplicationEngine engine;
        engine.rootContext()->setContextProperty("backend", &backend);
        engine.rootContext()->setContextProperty("theme", &theme);
        engine.load(QUrl("qrc:/Main.qml"));
        QVERIFY(!engine.rootObjects().isEmpty());

        auto *window = qobject_cast<QQuickWindow *>(engine.rootObjects().first());
        QVERIFY(window);
        window->resize(1200, 800);
        window->show();
        QVERIFY(QTest::qWaitForWindowExposed(window));
        QTest::qWait(80);

        std::function<void(QQuickItem *, const QString &, QList<QQuickItem *> &)> collect;
        collect = [&collect](QQuickItem *root, const QString &name, QList<QQuickItem *> &out) {
            if (!root) return;
            if (root->objectName() == name) out << root;
            for (QQuickItem *child : root->childItems())
                collect(child, name, out);
        };
        QList<QQuickItem *> edits;
        collect(window->contentItem(), "noteEdit", edits);
        QQuickItem *noteEdit = nullptr;
        for (QQuickItem *it : edits) {
            bool vis = it->isVisible();
            for (QQuickItem *p = it->parentItem(); p && vis; p = p->parentItem())
                vis = p->isVisible();
            if (vis && it->width() > 200) {
                noteEdit = it;
                break;
            }
        }
        QVERIFY(noteEdit);
        auto *qdoc = noteEdit->property("textDocument").value<QQuickTextDocument *>();
        QVERIFY(qdoc && qdoc->textDocument());

        // Wait for the obstacle layout to kick in on the visible noteEdit.
        auto firstLineW = [&]() -> double {
            QTextLayout *tl = qdoc->textDocument()->begin().layout();
            return (tl && tl->lineCount() >= 2) ? tl->lineAt(0).width() : 0.0;
        };
        auto lastLineW = [&]() -> double {
            QTextLayout *tl = qdoc->textDocument()->begin().layout();
            return (tl && tl->lineCount() >= 2) ? tl->lineAt(tl->lineCount() - 1).width() : 0.0;
        };
        QTRY_VERIFY2(qdoc->textDocument()->begin().layout()
                         && qdoc->textDocument()->begin().layout()->lineCount() >= 8
                         && lastLineW() > firstLineW() + 100.0,
                     qPrintable(QString("firstW=%1 lastW=%2 editW=%3")
                                    .arg(firstLineW()).arg(lastLineW()).arg(noteEdit->width())));
    }

    void stickersAndNoteCardsSwitchFrontAndDeleteInUi()
    {
        QTemporaryDir dir;
        Backend backend(dir.path());
        backend.openNotebook();
        backend.setPageType("lines");
        backend.addSticker(QStringLiteral("⭐"), 0.3, 0.3);
        QVERIFY(backend.placeBuiltinSticker("flowers-01"));
        QVERIFY(backend.addNote("lined", "none"));
        backend.setNoteText(0, "Alt kart");
        QVERIFY(backend.addNote("kraft", "clip"));
        backend.setNoteText(1, "Üst kart");

        Theme theme(dir.path());
        QQmlApplicationEngine engine;
        engine.rootContext()->setContextProperty("backend", &backend);
        engine.rootContext()->setContextProperty("theme", &theme);
        engine.load(QUrl("qrc:/Main.qml"));
        QVERIFY(!engine.rootObjects().isEmpty());

        auto *window = qobject_cast<QQuickWindow *>(engine.rootObjects().first());
        QVERIFY(window);
        window->resize(1200, 800);
        window->show();
        QVERIFY(QTest::qWaitForWindowExposed(window));
        QTest::qWait(50);

        std::function<void(QQuickItem *, const QString &, QList<QQuickItem *> &)> collect;
        collect = [&collect](QQuickItem *root, const QString &name, QList<QQuickItem *> &out) {
            if (!root) return;
            if (root->objectName() == name) out << root;
            for (QQuickItem *child : root->childItems())
                collect(child, name, out);
        };
        auto findVisible = [window, &collect](const QString &name) -> QQuickItem * {
            QList<QQuickItem *> items;
            collect(window->contentItem(), name, items);
            for (QQuickItem *it : items) {
                bool vis = it->isVisible();
                for (QQuickItem *p = it->parentItem(); p && vis; p = p->parentItem())
                    vis = p->isVisible();
                if (vis && it->width() > 0 && it->height() > 0)
                    return it;
            }
            return nullptr;
        };

        // 1) Delete emoji sticker via toolbar trash button (#9).
        QMetaObject::invokeMethod(window, "selectObject", Q_ARG(QVariant, "sticker"), Q_ARG(QVariant, 0));
        QQuickItem *delSticker = nullptr;
        QTRY_VERIFY((delSticker = findVisible("removeObject")) != nullptr);
        QTest::mouseClick(window, Qt::LeftButton, Qt::NoModifier,
                          delSticker->mapToScene(QPointF(delSticker->width() / 2, delSticker->height() / 2)).toPoint());
        QTRY_COMPARE(backend.stickers().size(), 0);

        // 2) Delete built-in vector sticker via toolbar trash button (#9).
        QMetaObject::invokeMethod(window, "selectObject", Q_ARG(QVariant, "image"), Q_ARG(QVariant, 0));
        QQuickItem *delSvg = nullptr;
        QTRY_VERIFY((delSvg = findVisible("removeObject")) != nullptr);
        QTest::mouseClick(window, Qt::LeftButton, Qt::NoModifier,
                          delSvg->mapToScene(QPointF(delSvg->width() / 2, delSvg->height() / 2)).toPoint());
        QTRY_COMPARE(backend.images().size(), 0);

        // 3) Select lower note card (0), switch its style & deco via toolbar (#10).
        QMetaObject::invokeMethod(window, "selectObject", Q_ARG(QVariant, "note"), Q_ARG(QVariant, 0));
        QQuickItem *kraftBtn = nullptr;
        QTRY_VERIFY((kraftBtn = findVisible("noteStyle_kraft")) != nullptr);
        QTest::mouseClick(window, Qt::LeftButton, Qt::NoModifier,
                          kraftBtn->mapToScene(QPointF(kraftBtn->width() / 2, kraftBtn->height() / 2)).toPoint());
        QTRY_COMPARE(backend.notes().at(0).toMap().value("style").toString(), QString("kraft"));

        QQuickItem *pinBtn = nullptr;
        QTRY_VERIFY((pinBtn = findVisible("noteDeco_pin")) != nullptr);
        QTest::mouseClick(window, Qt::LeftButton, Qt::NoModifier,
                          pinBtn->mapToScene(QPointF(pinBtn->width() / 2, pinBtn->height() / 2)).toPoint());
        QTRY_COMPARE(backend.notes().at(0).toMap().value("deco").toString(), QString("pin"));

        // 4) Bring lower note card (0) to front (#11), then delete it via toolbar (#11).
        QQuickItem *frontBtn = nullptr;
        QTRY_VERIFY((frontBtn = findVisible("bringNoteFront")) != nullptr);
        QTest::mouseClick(window, Qt::LeftButton, Qt::NoModifier,
                          frontBtn->mapToScene(QPointF(frontBtn->width() / 2, frontBtn->height() / 2)).toPoint());
        QTRY_COMPARE(backend.notes().at(1).toMap().value("text").toString(), QString("Alt kart"));

        QQuickItem *delNote = nullptr;
        QTRY_VERIFY((delNote = findVisible("removeObject")) != nullptr);
        QTest::mouseClick(window, Qt::LeftButton, Qt::NoModifier,
                          delNote->mapToScene(QPointF(delNote->width() / 2, delNote->height() / 2)).toPoint());
        QTRY_COMPARE(backend.notes().size(), 1);
        QCOMPARE(backend.notes().at(0).toMap().value("text").toString(), QString("Üst kart"));
    }

    void todosLabelsAndStickersStayOnTheirDay()
    {
        QTemporaryDir dir;
        const QString year = Backend(dir.path()).coverYear();
        const QString day1 = year + "-03-04";
        const QString day2 = year + "-03-05";
        {
            Backend backend(dir.path());
            backend.setDate(day1);
            QVERIFY(!backend.addTodo("   "));
            QVERIFY(backend.addTodo("Süt al"));
            QVERIFY(backend.addTodo("Rapor"));
            backend.toggleTodo(1);
            backend.removeTodo(0);
            backend.toggleLabel("work");
            backend.toggleLabel("important");
            backend.toggleLabel("not-a-label");
            backend.addSticker(QStringLiteral("⭐"), 0.25, 1.7);
            backend.addSticker(QStringLiteral("🌱"), 0.5, 0.5);
            backend.moveSticker(1, -3, 0.4);
            backend.removeSticker(0);
            backend.setDate(day2);
            QCOMPARE(backend.todos().size(), 0);
            QCOMPARE(backend.labels().size(), 0);
            QCOMPARE(backend.stickers().size(), 0);
            backend.flush();
        }
        Backend reopened(dir.path());
        reopened.setDate(day1);
        QCOMPARE(reopened.todos().size(), 1);
        QCOMPARE(reopened.todos().at(0).toMap().value("text").toString(), QString("Rapor"));
        QVERIFY(reopened.todos().at(0).toMap().value("done").toBool());
        QCOMPARE(reopened.labels(), QStringList({"important", "work"}));
        QCOMPARE(reopened.stickers().size(), 1);
        const QVariantMap sticker = reopened.stickers().at(0).toMap();
        QCOMPARE(sticker.value("glyph").toString(), QStringLiteral("🌱"));
        QCOMPARE(sticker.value("x").toDouble(), 0.0);

        const QVariantList marks = reopened.monthMarks(year.toInt(), 3);
        QCOMPARE(marks.size(), 31);
        const QVariantMap fourth = marks.at(3).toMap();
        QVERIFY(fourth.value("used").toBool());
        QCOMPARE(fourth.value("todos").toInt(), 1);
        QCOMPARE(fourth.value("done").toInt(), 1);
        QCOMPARE(fourth.value("labels").toStringList(), QStringList({"important", "work"}));
        QVERIFY(!marks.at(4).toMap().value("used").toBool());
    }

    void notebooksKeepTheirOwnPages()
    {
        QTemporaryDir dir;
        QString second;
        {
            Backend backend(dir.path());
            QCOMPARE(backend.notebooks().size(), 1);
            QCOMPARE(backend.notebookId(), QString("main"));
            backend.setCoverField("coverOwner", "Ana");
            backend.setPageText("ana not");
            QVERIFY(backend.addNotebook("  ").isEmpty());
            second = backend.addNotebook("İş");
            QVERIFY(!second.isEmpty());
            QCOMPARE(backend.notebookId(), second);
            QCOMPARE(backend.notebookName(), QString("İş"));
            QVERIFY(backend.coverMode());
            QVERIFY(backend.coverOwner().isEmpty());
            backend.openNotebook();
            QVERIFY(backend.pageText().isEmpty());
            backend.setPageText("iş notu");
            backend.renameNotebook(second, "Ofis");
            backend.flush();
        }
        Backend reopened(dir.path());
        QCOMPARE(reopened.notebooks().size(), 2);
        QCOMPARE(reopened.notebookId(), second);
        QCOMPARE(reopened.notebookName(), QString("Ofis"));
        QCOMPARE(reopened.pageText(), QString("iş notu"));
        reopened.switchNotebook("main");
        QCOMPARE(reopened.coverOwner(), QString("Ana"));
        QCOMPARE(reopened.pageText(), QString("ana not"));
        reopened.switchNotebook("missing");
        QCOMPARE(reopened.notebookId(), QString("main"));
    }

    void unfinishedTasksCarryToTomorrow()
    {
        QTemporaryDir dir;
        Backend backend(dir.path());
        backend.openNotebook();
        backend.setDate(QString::number(QDate::currentDate().year()) + "-03-10");
        QVERIFY(backend.addTodo("Faturaları öde"));
        QVERIFY(backend.addTodo("Sunumu bitir"));
        backend.toggleTodo(1);
        QCOMPARE(backend.carryOverTodos(), 1);
        QVERIFY(backend.todos().at(0).toMap().value("moved").toBool());
        // Running it again moves nothing twice.
        QCOMPARE(backend.carryOverTodos(), 0);
        backend.stepDay(1);
        QCOMPARE(backend.todos().size(), 1);
        QCOMPARE(backend.todos().at(0).toMap().value("text").toString(), QString("Faturaları öde"));
        QVERIFY(!backend.todos().at(0).toMap().value("done").toBool());
    }

    void searchFindsNotesHoursAndTasks()
    {
        QTemporaryDir dir;
        Backend backend(dir.path());
        backend.openNotebook();
        const QString year = QString::number(QDate::currentDate().year());
        backend.setDate(year + "-02-01");
        backend.setPageText("İstanbul'a gidiş");
        backend.setDate(year + "-02-02");
        backend.setSlotText(2, "Diş randevusu");
        QVERIFY(backend.addTodo("Bilet al ISTANBUL"));

        QVERIFY(backend.search("i").isEmpty());
        const QVariantList city = backend.search("istanbul");
        QCOMPARE(city.size(), 1);
        QCOMPARE(city.at(0).toMap().value("date").toString(), year + "-02-01");
        const QVariantList hour = backend.search("randevu");
        QCOMPARE(hour.size(), 1);
        QCOMPARE(hour.at(0).toMap().value("kind").toString(), QString("hour"));
        QCOMPARE(hour.at(0).toMap().value("detail").toString(), QString("10:00"));
        // Turkish casing: "ISTANBUL" lowers to "ıstanbul", not "istanbul".
        QCOMPARE(backend.search("ıstanbul").size(), 1);
        QCOMPARE(backend.search("ıstanbul").at(0).toMap().value("kind").toString(), QString("task"));
    }

    void stickerSheetIsCutIntoSeparateStickers()
    {
        // Three coloured blobs and one ringed "body" (white inside a dark
        // outline with a gap) on a light card that sits on white.
        QImage sheet(300, 200, QImage::Format_RGB32);
        sheet.fill(Qt::white);
        QPainter painter(&sheet);
        painter.setRenderHint(QPainter::Antialiasing);
        painter.setPen(Qt::NoPen);
        painter.setBrush(QColor(245, 245, 245));
        painter.drawRoundedRect(10, 10, 280, 180, 20, 20);
        painter.setBrush(QColor("#d04040"));
        painter.drawEllipse(30, 40, 50, 50);
        painter.setBrush(QColor("#4060d0"));
        painter.drawRect(110, 40, 50, 60);
        painter.setBrush(QColor("#40a060"));
        painter.drawEllipse(30, 120, 60, 50);
        painter.setBrush(Qt::white);
        painter.setPen(QPen(QColor("#333333"), 3));
        painter.drawArc(190, 60, 70, 70, 100 * 16, 340 * 16);
        painter.end();

        const QList<CutSticker> cuts = cutStickerSheet(sheet);
        QCOMPARE(cuts.size(), 4);
        // Transparent around the shape, solid inside it.
        const QImage &first = cuts.at(0).image;
        QCOMPARE(qAlpha(first.pixel(0, 0)), 0);
        QCOMPARE(qAlpha(first.pixel(first.width() / 2, first.height() / 2)), 255);
        // The ringed body keeps its white inside despite the gap.
        const QImage &ring = cuts.at(2).image.width() > 60 ? cuts.at(2).image : cuts.at(1).image;
        QCOMPARE(qAlpha(ring.pixel(ring.width() / 2, ring.height() / 2)), 255);

        QTemporaryDir dir;
        QTemporaryDir outside;
        QVERIFY(sheet.save(outside.path() + "/sheet.png"));
        Backend backend(dir.path());
        QCOMPARE(backend.importStickerSheet(QUrl::fromLocalFile(outside.path() + "/sheet.png")), 4);
        QCOMPARE(backend.stickerLibrary().size(), 4);
        backend.openNotebook();
        const QString file = backend.stickerLibrary().at(0).toMap().value("file").toString();
        QVERIFY(backend.placeLibrarySticker(file));
        QCOMPARE(backend.images().size(), 1);
        QVERIFY(!backend.placeLibrarySticker("../../etc/passwd"));
        backend.removeLibrarySticker(file);
        QCOMPARE(backend.stickerLibrary().size(), 3);
    }

    void notePapersKeepTheirText()
    {
        QTemporaryDir dir;
        {
            Backend backend(dir.path());
            backend.openNotebook();
            QVERIFY(backend.addNote("kraft", "clip"));
            QVERIFY(backend.addNote("nonsense", "nonsense"));
            backend.setNoteText(0, "Süt al");
            backend.setNoteLook(1, "spiral", "pin");
            backend.resizeNote(1, 5.0);
            backend.flush();
        }
        Backend again(dir.path());
        again.openNotebook();
        QCOMPARE(again.notes().size(), 2);
        const QVariantMap first = again.notes().at(0).toMap();
        QCOMPARE(first.value("style").toString(), QString("kraft"));
        QCOMPARE(first.value("deco").toString(), QString("clip"));
        QCOMPARE(first.value("text").toString(), QString("Süt al"));
        const QVariantMap second = again.notes().at(1).toMap();
        QCOMPARE(second.value("style").toString(), QString("spiral"));
        QCOMPARE(second.value("deco").toString(), QString("pin"));
        QCOMPARE(second.value("w").toDouble(), 0.9);
        again.removeNote(0);
        QCOMPARE(again.notes().size(), 1);
    }

    void drawnStickersAreCopiedOntoThePage()
    {
        QTemporaryDir dir;
        Backend backend(dir.path());
        backend.openNotebook();
        QVERIFY(!backend.builtinStickers().isEmpty());
        QVERIFY(!backend.placeBuiltinSticker("../flowers-01"));
        QVERIFY(!backend.placeBuiltinSticker("flowers-99"));
        QVERIFY(backend.images().isEmpty());
        QVERIFY(backend.placeBuiltinSticker("flowers-01"));
        QVERIFY(backend.placeBuiltinSticker("flowers-01"));
        QCOMPARE(backend.images().size(), 2);
        const QVariantMap first = backend.images().at(0).toMap();
        const QVariantMap second = backend.images().at(1).toMap();
        QVERIFY(first.value("file").toString().endsWith(".svg"));
        QVERIFY(first.value("file") != second.value("file"));
        // Placed apart, so the second does not hide the first.
        QVERIFY(first.value("x") != second.value("x"));
        const QString copy = QUrl(backend.dataUrl()).toLocalFile() + "/" + first.value("file").toString();
        QFile file(copy);
        QVERIFY(file.open(QIODevice::ReadWrite));
        QVERIFY(file.readAll().contains("<svg"));
    }

    void imagesAreCopiedIntoThePlanner()
    {
        QTemporaryDir dir;
        QTemporaryDir outside;
        const QString picture = outside.path() + "/foto.png";
        QImage image(8, 8, QImage::Format_RGB32);
        image.fill(Qt::red);
        QVERIFY(image.save(picture));
        QFile notImage(outside.path() + "/note.png");
        QVERIFY(notImage.open(QIODevice::WriteOnly));
        notImage.write("not a picture");
        notImage.close();

        Backend backend(dir.path());
        backend.openNotebook();
        QVERIFY(!backend.addImage(QUrl::fromLocalFile(notImage.fileName()), 0.5, 0.5));
        QVERIFY(backend.addImage(QUrl::fromLocalFile(picture), 0.3, 2.0));
        QCOMPARE(backend.images().size(), 1);
        const QVariantMap stored = backend.images().at(0).toMap();
        QCOMPARE(stored.value("y").toDouble(), 1.0);
        const QString file = dir.path() + "/" + stored.value("file").toString();
        QVERIFY(QFile::exists(file));
        backend.resizeImage(0, 5.0);
        QCOMPARE(backend.images().at(0).toMap().value("w").toDouble(), 1.0);
        backend.removeImage(0);
        QCOMPARE(backend.images().size(), 0);
        QVERIFY(!QFile::exists(file));
    }

    void archiveRoundTripKeepsEverything()
    {
        QTemporaryDir source;
        QTemporaryDir target;
        QTemporaryDir outside;
        const QString archive = outside.path() + "/yedek.zip";
        {
            Backend backend(source.path());
            backend.setCoverField("coverOwner", "Deniz");
            backend.openNotebook();
            backend.setPageText("dışa aktarılan not");
            const QString second = backend.addNotebook("İş");
            QVERIFY(!second.isEmpty());
            QVERIFY(backend.exportArchive(QUrl::fromLocalFile(archive)));
        }
        QVERIFY(QFile::exists(archive));

        Backend other(target.path());
        other.setCoverField("coverOwner", "Eski");
        other.flush();
        QVERIFY(!other.importArchive(QUrl::fromLocalFile(outside.path() + "/yok.zip")));
        QVERIFY(other.importArchive(QUrl::fromLocalFile(archive)));
        QCOMPARE(other.notebooks().size(), 2);
        other.switchNotebook("main");
        QCOMPARE(other.coverOwner(), QString("Deniz"));
        other.openNotebook();
        other.goToday();
        QCOMPARE(other.pageText(), QString("dışa aktarılan not"));
        // The data that was replaced is kept as a backup.
        const QStringList backups = QDir(target.path() + "/backups").entryList({"*.zip"});
        QCOMPARE(backups.size(), 1);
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
        QCOMPARE(theme.accent(), QString("#D2A866"));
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

    void habitTrackerPersistsAndValidatesCalendarDates()
    {
        QTemporaryDir dir;
        {
            Backend backend(dir.path());
            QCOMPARE(backend.habitSheets().size(), 1);
            backend.openFrontSection("habits", 0);
            QCOMPARE(backend.frontSection(), QString("habits"));
            QVERIFY(!backend.coverMode());

            backend.updateHabitLegend(0, 0, "Kitap okuma", "#e58a9e");
            backend.toggleHabitMark(0, 1, 15, "#e58a9e");
            // Invalid date (Feb 30 in 2026) must be ignored.
            backend.toggleHabitMark(0, 2, 30, "#e58a9e");
            // Calendar day counts & weekdays follow the exact year (including leap years).
            QCOMPARE(backend.daysInYearMonth(2026, 2), 28);
            QCOMPARE(backend.daysInYearMonth(2028, 2), 29);
            QCOMPARE(backend.daysInYearMonth(2026, 4), 30);
            QCOMPARE(backend.daysInYearMonth(2026, 1), 31);
            QCOMPARE(backend.weekdayOfDate(2026, 1, 1), 4);  // 2026-01-01 Thursday
            QCOMPARE(backend.weekdayOfDate(2027, 1, 1), 5);  // 2027-01-01 Friday
            QCOMPARE(backend.weekdayOfDate(2028, 2, 29), 2); // 2028-02-29 Tuesday
            const QVariantMap marks = backend.habitSheets().at(0).toMap().value("marks").toMap();
            QCOMPARE(marks.value("01-15").toString(), QString("#e58a9e"));
            QVERIFY(!marks.contains("02-30"));

            // Recolouring the legend item updates existing marks.
            backend.updateHabitLegend(0, 0, "Kitap okuma", "#84c99b");
            QCOMPARE(backend.habitSheets().at(0).toMap().value("marks").toMap().value("01-15").toString(),
                     QString("#84c99b"));

            // Adding a second habit with its own colour allows multi-colour same-day marks.
            backend.addHabitLegend(0, "Spor", "#ebd057");
            backend.toggleHabitMark(0, 1, 15, "#ebd057");
            const QVariantList multi = backend.habitSheets().at(0).toMap().value("marks").toMap().value("01-15").toList();
            QCOMPARE(multi.size(), 2);
            QCOMPARE(multi.at(0).toString(), QString("#84c99b"));
            QCOMPARE(multi.at(1).toString(), QString("#ebd057"));
            // Toggling only the second habit leaves the first intact.
            backend.toggleHabitMark(0, 1, 15, "#ebd057");
            QCOMPARE(backend.habitSheets().at(0).toMap().value("marks").toMap().value("01-15").toString(),
                     QString("#84c99b"));

            // Adding a second habit spread moves to spread 1.
            QCOMPARE(backend.addHabitSheet(), 1);
            QCOMPARE(backend.habitSheets().size(), 2);
            QCOMPARE(backend.habitSpread(), 1);
        }
        {
            Backend reopened(dir.path());
            QCOMPARE(reopened.habitSheets().size(), 2);
            const QVariantMap sheet0 = reopened.habitSheets().at(0).toMap();
            QCOMPARE(sheet0.value("habits").toList().at(0).toMap().value("name").toString(),
                     QString("Kitap okuma"));
            QCOMPARE(sheet0.value("marks").toMap().value("01-15").toString(), QString("#84c99b"));
        }
    }

    void yearlyLogAndExtraPagesSurviveArchiveRoundTrip()
    {
        QTemporaryDir dir;
        QTemporaryDir targetDir;
        const QUrl archiveUrl = QUrl::fromLocalFile(targetDir.path() + "/backup.zip");
        {
            Backend backend(dir.path());
            backend.openFrontSection("yearly", 0);
            QCOMPARE(backend.frontSection(), QString("yearly"));
            backend.setYearlyText(1, 2, "Ruhların Sonbaharı");
            backend.setYearlyColor(1, 2, "#e8d5b7");
            backend.setYearlyText(2, 30, "Impossible");
            QVERIFY(!backend.yearlyEntries().contains("02-30"));

            QCOMPARE(backend.addYearlyExtraPage(), 0);
            QCOMPARE(backend.yearlySpread(), 2);
            backend.setYearlyExtraTitle(0, "Okunan Kitaplar");
            backend.setYearlyExtraRow(0, 0, "Ocak", "Gece Yarısı Kütüphanesi", "#f3e48c");
            QVERIFY(backend.exportArchive(archiveUrl));
        }
        QTemporaryDir restoredDir;
        {
            Backend restored(restoredDir.path());
            QVERIFY(restored.importArchive(archiveUrl));
            const QVariantMap jan2 = restored.yearlyEntries().value("01-02").toMap();
            QCOMPARE(jan2.value("text").toString(), QString("Ruhların Sonbaharı"));
            QCOMPARE(jan2.value("color").toString(), QString("#e8d5b7"));
            QCOMPARE(restored.yearlyExtraPages().size(), 1);
            const QVariantMap extra = restored.yearlyExtraPages().at(0).toMap();
            QCOMPARE(extra.value("title").toString(), QString("Okunan Kitaplar"));
            QCOMPARE(extra.value("rows").toList().at(0).toMap().value("text").toString(),
                     QString("Gece Yarısı Kütüphanesi"));
        }
    }

    void monthIntroOpensWhenTransitioningToFirstOfMonth()
    {
        QTemporaryDir dir;
        Backend backend(dir.path());
        const QString year = backend.coverYear();
        backend.openNotebook();
        backend.setDate(year + "-01-31");

        Theme theme(dir.path());
        QQmlApplicationEngine engine;
        engine.rootContext()->setContextProperty("backend", &backend);
        engine.rootContext()->setContextProperty("theme", &theme);
        engine.load(QUrl("qrc:/Main.qml"));
        QVERIFY(!engine.rootObjects().isEmpty());

        auto *window = qobject_cast<QQuickWindow *>(engine.rootObjects().first());
        QVERIFY(window);
        window->setProperty("monthIntroEnabled", true);
        window->setProperty("pageTurnEnabled", false);
        window->setProperty("sidebarOpen", false);
        window->resize(1200, 800);
        window->show();
        QVERIFY(QTest::qWaitForWindowExposed(window));

        std::function<QQuickItem *(QQuickItem *, const QString &)> findItem;
        findItem = [&findItem](QQuickItem *root, const QString &name) -> QQuickItem * {
            if (!root) return nullptr;
            if (root->objectName() == name) return root;
            for (QQuickItem *c : root->childItems())
                if (auto *hit = findItem(c, name))
                    return hit;
            return nullptr;
        };

        QQuickItem *intro = findItem(window->contentItem(), "monthIntro");
        QVERIFY(intro);
        QCOMPARE(intro->property("shown").toBool(), false);

        // Turning forward from Jan 31 -> Feb 1 opens February's month intro.
        QMetaObject::invokeMethod(window, "turnDay", Q_ARG(QVariant, 1));
        QCOMPARE(backend.date(), year + "-02-01");
        QCOMPARE(intro->property("shown").toBool(), true);
        QCOMPARE(intro->property("month").toInt(), 1);

        // Pressing forward while the month intro is open enters Feb 1 instead of skipping to Feb 2.
        QMetaObject::invokeMethod(window, "turnDay", Q_ARG(QVariant, 1));
        QCOMPARE(backend.date(), year + "-02-01");
        QCOMPARE(intro->property("shown").toBool(), false);

        // Stepping into Feb 2 keeps the intro closed; stepping back to Feb 1 does not reopen it.
        QMetaObject::invokeMethod(window, "turnDay", Q_ARG(QVariant, 1));
        QCOMPARE(backend.date(), year + "-02-02");
        QCOMPARE(intro->property("shown").toBool(), false);

        QMetaObject::invokeMethod(window, "turnDay", Q_ARG(QVariant, -1));
        QCOMPARE(backend.date(), year + "-02-01");
        QCOMPARE(intro->property("shown").toBool(), false);

        // Stepping forward from Feb's last day -> Mar 1 opens March's intro even across months.
        const QDate febLast(year.toInt(), 2, backend.daysInYearMonth(year.toInt(), 2));
        backend.setDate(febLast.toString(Qt::ISODate));
        QCOMPARE(intro->property("shown").toBool(), false);
        QMetaObject::invokeMethod(window, "turnDay", Q_ARG(QVariant, 1));
        QCOMPARE(backend.date(), year + "-03-01");
        QCOMPARE(intro->property("shown").toBool(), true);
        QCOMPARE(intro->property("month").toInt(), 2);

        // Stepping backward while the intro is open dismisses it and returns to Feb's last day.
        QMetaObject::invokeMethod(window, "turnDay", Q_ARG(QVariant, -1));
        QCOMPARE(backend.date(), febLast.toString(Qt::ISODate));
        QCOMPARE(intro->property("shown").toBool(), false);

        // Turning forward from Habit Tracker into Jan 1 opens January's intro.
        backend.setDate(year + "-01-01");
        QCOMPARE(intro->property("shown").toBool(), true);
        QCOMPARE(intro->property("month").toInt(), 0);
        QMetaObject::invokeMethod(intro, "hide");
        backend.openFrontSection("habits", 0);
        QCOMPARE(intro->property("shown").toBool(), false);
        QMetaObject::invokeMethod(window, "turnDay", Q_ARG(QVariant, 1));
        QCOMPARE(backend.frontSection(), QString());
        QCOMPARE(backend.date(), year + "-01-01");
        QCOMPARE(intro->property("shown").toBool(), true);
        QCOMPARE(intro->property("month").toInt(), 0);

        // Jumping from Cover to a non-1st date while saved date was Jan 1 must not show Jan's intro.
        backend.showCover();
        QCOMPARE(intro->property("shown").toBool(), false);
        backend.setDate(year + "-03-15");
        QCOMPARE(backend.coverMode(), false);
        QCOMPARE(backend.date(), year + "-03-15");
        QCOMPARE(intro->property("shown").toBool(), false);

        // Opening Yearly Log from Cover while date is Jan 1 must not flash Jan's intro.
        backend.setDate(year + "-01-01");
        QMetaObject::invokeMethod(intro, "hide");
        backend.showCover();
        backend.openFrontSection("yearly", 0);
        QCOMPARE(backend.frontSection(), QString("yearly"));
        QCOMPARE(intro->property("shown").toBool(), false);

        // Turning the setting off prevents auto-opening on the 1st.
        window->setProperty("monthIntroEnabled", false);
        backend.setDate(year + "-04-30");
        QMetaObject::invokeMethod(window, "turnDay", Q_ARG(QVariant, 1));
        QCOMPARE(backend.date(), year + "-05-01");
        QCOMPARE(intro->property("shown").toBool(), false);
        window->setProperty("monthIntroEnabled", true);
    }

    void futureYearPlannerThroughFrontSectionsDoesNotJumpBackToCover()
    {
        QTemporaryDir dir;
        const QString futureYear = QString::number(QDate::currentDate().year() + 1);
        {
            Backend setup(dir.path());
            setup.setCoverField("year", futureYear);
            setup.openFrontSection("yearly", 0);
        }

        // Reopen fresh: cover year is next year while today is still this year.
        Backend backend(dir.path());
        QVERIFY(backend.coverMode());
        QCOMPARE(backend.coverYear(), futureYear);
        QCOMPARE(backend.date(), futureYear + "-01-01");

        Theme theme(dir.path());
        QQmlApplicationEngine engine;
        engine.rootContext()->setContextProperty("backend", &backend);
        engine.rootContext()->setContextProperty("theme", &theme);
        engine.load(QUrl("qrc:/Main.qml"));
        QVERIFY(!engine.rootObjects().isEmpty());

        auto *window = qobject_cast<QQuickWindow *>(engine.rootObjects().first());
        QVERIFY(window);
        window->setProperty("monthIntroEnabled", true);
        window->setProperty("pageTurnEnabled", false);
        window->setProperty("sidebarOpen", false);
        window->resize(1200, 800);
        window->show();
        QVERIFY(QTest::qWaitForWindowExposed(window));

        std::function<QQuickItem *(QQuickItem *, const QString &)> findItem;
        findItem = [&findItem](QQuickItem *root, const QString &name) -> QQuickItem * {
            if (!root) return nullptr;
            if (root->objectName() == name) return root;
            for (QQuickItem *c : root->childItems())
                if (auto *hit = findItem(c, name))
                    return hit;
            return nullptr;
        };

        QQuickItem *intro = findItem(window->contentItem(), "monthIntro");
        QVERIFY(intro);

        // Cover -> Yearly Log (spread 0 -> spread 1) -> Habit Tracker -> Daily Pages (Jan 1).
        QMetaObject::invokeMethod(window, "turnDay", Q_ARG(QVariant, 1));
        QCOMPARE(backend.coverMode(), false);
        QCOMPARE(backend.frontSection(), QString("yearly"));
        QCOMPARE(backend.yearlySpread(), 0);
        QCOMPARE(intro->property("shown").toBool(), false);

        QMetaObject::invokeMethod(window, "turnDay", Q_ARG(QVariant, 1));
        QCOMPARE(backend.frontSection(), QString("yearly"));
        QCOMPARE(backend.yearlySpread(), 1);
        QCOMPARE(intro->property("shown").toBool(), false);

        QMetaObject::invokeMethod(window, "turnDay", Q_ARG(QVariant, 1));
        QCOMPARE(backend.frontSection(), QString("habits"));
        QCOMPARE(intro->property("shown").toBool(), false);

        QMetaObject::invokeMethod(window, "turnDay", Q_ARG(QVariant, 1));
        QCOMPARE(backend.coverMode(), false);
        QCOMPARE(backend.frontSection(), QString());
        QCOMPARE(backend.date(), futureYear + "-01-01");
        QCOMPARE(intro->property("shown").toBool(), true);
        QCOMPARE(intro->property("month").toInt(), 0);

        // Dismiss Jan intro -> enters Jan 1 -> next turn goes to Jan 2 (never back to cover!).
        QMetaObject::invokeMethod(window, "turnDay", Q_ARG(QVariant, 1));
        QCOMPARE(intro->property("shown").toBool(), false);
        QCOMPARE(backend.date(), futureYear + "-01-01");

        QMetaObject::invokeMethod(window, "turnDay", Q_ARG(QVariant, 1));
        QCOMPARE(backend.coverMode(), false);
        QCOMPARE(backend.date(), futureYear + "-01-02");

        QMetaObject::invokeMethod(window, "turnDay", Q_ARG(QVariant, 1));
        QCOMPARE(backend.coverMode(), false);
        QCOMPARE(backend.date(), futureYear + "-01-03");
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
