package com.tatlinr.ajandist.data

import kotlinx.serialization.Serializable

@Serializable
data class TodoItem(
    val id: String,
    val text: String,
    val done: Boolean = false,
    val carried: Boolean = false
)

@Serializable
data class StrokePoint(
    val x: Float,
    val y: Float
)

@Serializable
data class StrokeData(
    val colorHex: String,
    val width: Float,
    val highlighter: Boolean = false,
    val points: List<StrokePoint> = emptyList()
)

@Serializable
data class StickerItem(
    val id: String,
    val glyph: String = "",
    val assetPath: String = "",
    val x: Float = 0.5f,
    val y: Float = 0.5f,
    val scale: Float = 1f
)

@Serializable
data class NoteCardItem(
    val id: String,
    val text: String = "",
    val style: String = "lined", // lined, kraft, grid
    val x: Float = 0.55f,
    val y: Float = 0.35f
)

@Serializable
data class DayPage(
    val type: String = "agenda", // agenda, lines, grid, dots, blank
    val style: String = "book",  // plain, book, hand, cursive, print, news, typewriter, mono
    val size: Int = 16,
    val inkHex: String = "",
    val text: String = "",
    val slots: Map<String, String> = emptyMap(),
    val todos: List<TodoItem> = emptyList(),
    val labels: List<String> = emptyList(),
    val strokes: List<StrokeData> = emptyList(),
    val stickers: List<StickerItem> = emptyList(),
    val notes: List<NoteCardItem> = emptyList()
)

@Serializable
data class CoverData(
    val owner: String = "",
    val year: Int = 2026,
    val yearLocked: Boolean = false,
    val theme: String = "",
    val intention: String = "",
    val note: String = "",
    val design: String = "classic"
)

@Serializable
data class ReminderItem(
    val id: String,
    val title: String,
    val whenText: String,
    val fired: Boolean = false
)

@Serializable
data class HabitRow(
    val id: String,
    val name: String,
    val colorHex: String = "#E58A9E",
    val doneDays: List<String> = emptyList() // ISO dates YYYY-MM-DD
)

@Serializable
data class YearlyEntry(
    val text: String = "",
    val highlightHex: String = ""
)

@Serializable
data class NotebookMeta(
    val id: String,
    val name: String
)

@Serializable
data class PlannerSnapshot(
    val cover: CoverData = CoverData(),
    val pages: Map<String, DayPage> = emptyMap(),
    val reminders: List<ReminderItem> = emptyList(),
    val habits: List<HabitRow> = listOf(
        HabitRow("h1", "Okuma", "#E58A9E"),
        HabitRow("h2", "Yürüyüş", "#7FAE4F"),
        HabitRow("h3", "Su 2L", "#5B84B1")
    ),
    val yearly: Map<Int, YearlyEntry> = emptyMap()
)

data class LabelDef(
    val id: String,
    val title: String,
    val colorHex: String
)

val DEFAULT_LABELS = listOf(
    LabelDef("important", "Önemli", "#E06C75"),
    LabelDef("work", "İş", "#5B84B1"),
    LabelDef("personal", "Kişisel", "#B48EAD"),
    LabelDef("health", "Sağlık", "#5F9E6E"),
    LabelDef("family", "Aile", "#D9774A"),
    LabelDef("idea", "Fikir", "#D2A866")
)

data class CoverDesignDef(
    val id: String,
    val title: String,
    val assetPath: String?,
    val trimHex: String
)

val COVER_DESIGNS = listOf(
    CoverDesignDef("classic", "Klasik Bordo", null, "#561B2A"),
    CoverDesignDef("ataturk-portrait", "Atatürk Portre", "covers/ataturk-portrait.jpg", "#1F1916"),
    CoverDesignDef("ay-yildiz", "Ay Yıldız Bordo", "covers/ay-yildiz.jpg", "#460E16"),
    CoverDesignDef("almond-blossom", "Badem Çiçeği", "covers/almond-blossom.jpg", "#2D424B"),
    CoverDesignDef("burgundy-plaid", "Bordo Ekose", "covers/burgundy-plaid.jpg", "#4D171C"),
    CoverDesignDef("ataturk-kocatepe", "Atatürk Kocatepe", "covers/ataturk-kocatepe.jpg", "#1C2A35")
)

data class StickerPackDef(
    val id: String,
    val title: String
)

val STICKER_PACKS = listOf(
    StickerPackDef("turkiye", "Türkiye"),
    StickerPackDef("winter", "Kış & Yılbaşı"),
    StickerPackDef("midnight", "Gece Mavisi"),
    StickerPackDef("lavender", "Lavanta"),
    StickerPackDef("lace", "Dantel Bantlar"),
    StickerPackDef("mood", "Mod & Mizah"),
    StickerPackDef("cats", "Kediler"),
    StickerPackDef("cozy", "Günlük & Kahve"),
    StickerPackDef("botanical", "Botanik"),
    StickerPackDef("autumn", "Sonbahar")
)

val DEFAULT_HOURS = (8..22).map { "%02d:00".format(it) }
