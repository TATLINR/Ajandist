package com.tatlinr.ajandist.ui.theme

import android.content.Context
import android.graphics.BitmapFactory
import android.util.LruCache
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.Font
import androidx.compose.ui.text.font.FontFamily
import com.tatlinr.ajandist.R

object AjandistColors {
    val Bg = Color(0xFF1A1B26)
    val Sunk = Color(0xFF13141C)
    val Surface = Color(0xFF1F2130)
    val Raised = Color(0xFF24283B)
    val Border = Color(0xFF2C3048)
    val BorderStrong = Color(0xFF414868)
    val Text = Color(0xFFC0CAF5)
    val TextBody = Color(0xFFA9B1D6)
    val TextMuted = Color(0xFF7F88B3)
    val TextFaint = Color(0xFF565F89)
    val Danger = Color(0xFFF7768E)
    val Cloth = Color(0xFF561B2A)
    val Foil = Color(0xFFD2A866)

    // Paper palettes (Light & Dark paper)
    val PaperLight = Color(0xFFFAF5EA)
    val PaperLightRule = Color(0x26483A2C)
    val PaperLightInk = Color(0xFF27211B)
    val PaperLightSoft = Color(0xFF73685B)

    val PaperDark = Color(0xFF1E202C)
    val PaperDarkRule = Color(0x26D2A866)
    val PaperDarkInk = Color(0xFFECE6DA)
    val PaperDarkSoft = Color(0xFF9C968B)
}

object AjandistFonts {
    val Playfair = FontFamily(Font(R.font.playfair_display))
    val Caveat = FontFamily(Font(R.font.caveat))
    val Dancing = FontFamily(Font(R.font.dancing_script))
    val Patrick = FontFamily(Font(R.font.patrick_hand))
    val Courier = FontFamily(Font(R.font.courier_prime))

    fun forStyle(style: String): FontFamily = when (style) {
        "book", "news" -> Playfair
        "hand" -> Caveat
        "cursive" -> Dancing
        "print" -> Patrick
        "typewriter", "mono" -> Courier
        else -> FontFamily.SansSerif
    }
}

fun parseColorHex(hex: String, fallback: Color): Color {
    if (hex.isBlank()) return fallback
    return runCatching { Color(android.graphics.Color.parseColor(hex)) }.getOrElse { fallback }
}

@Composable
fun rememberAssetBitmap(assetPath: String?): ImageBitmap? {
    val context = LocalContext.current
    return remember(assetPath) {
        if (assetPath.isNullOrBlank()) null
        else loadAssetBitmap(context, assetPath)
    }
}

// Covers and stickers are drawn by several screens; decoding them again mid-animation drops frames.
private val assetBitmaps = object : LruCache<String, ImageBitmap>(48 * 1024 * 1024) {
    override fun sizeOf(key: String, value: ImageBitmap): Int = value.width * value.height * 4
}

private fun loadAssetBitmap(context: Context, assetPath: String): ImageBitmap? {
    assetBitmaps.get(assetPath)?.let { return it }
    return runCatching {
        context.assets.open(assetPath).use { stream ->
            BitmapFactory.decodeStream(stream)?.asImageBitmap()
        }
    }.getOrNull()?.also { assetBitmaps.put(assetPath, it) }
}

private val DarkScheme = darkColorScheme(
    primary = AjandistColors.Foil,
    onPrimary = Color(0xFF1A1510),
    secondary = AjandistColors.Cloth,
    onSecondary = Color(0xFFF6F1E6),
    background = AjandistColors.Bg,
    onBackground = AjandistColors.Text,
    surface = AjandistColors.Surface,
    onSurface = AjandistColors.Text,
    surfaceVariant = AjandistColors.Raised,
    onSurfaceVariant = AjandistColors.TextMuted,
    outline = AjandistColors.Border
)

@Composable
fun AjandistTheme(content: @Composable () -> Unit) {
    MaterialTheme(
        colorScheme = DarkScheme,
        content = content
    )
}
