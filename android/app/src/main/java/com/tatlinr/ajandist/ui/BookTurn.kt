package com.tatlinr.ajandist.ui

import androidx.compose.foundation.pager.PagerState
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.ColorFilter
import androidx.compose.ui.graphics.drawscope.ContentDrawScope
import androidx.compose.ui.graphics.drawscope.clipRect
import androidx.compose.ui.graphics.drawscope.translate
import androidx.compose.ui.graphics.layer.GraphicsLayer
import androidx.compose.ui.graphics.layer.drawLayer
import androidx.compose.ui.graphics.rememberGraphicsLayer
import androidx.compose.ui.layout.layout
import kotlin.math.absoluteValue
import kotlin.math.acos
import kotlin.math.sin

/**
 * Camera distance (in the layer's 72 px units) for a sheet [width] px wide. Tied to the width so the
 * free edge grows by the same few percent on every screen instead of swelling over the toolbar.
 */
fun turnCameraDistance(width: Float): Float = width * 30f / 72f

/**
 * Turns a pager page like a sheet bound in a book instead of sliding it.
 *
 * The sheet's free edge stays under the finger. A single page swings around its left edge; a
 * [spread] folds its right half over the spine, with the arriving day's left half on the back.
 * The scroll position is only read while placing and drawing, so a turn never recomposes the page,
 * and an idle page is drawn directly.
 */
@Composable
fun Modifier.bookTurn(pager: PagerState, page: Int, spread: Boolean): Modifier {
    val left = rememberGraphicsLayer()
    val right = rememberGraphicsLayer()

    // 0 = open in front of the reader, 0..1 = turning away to the left, -1..0 = arriving
    fun turned() = (pager.currentPage - page) + pager.currentPageOffsetFraction

    return this
        .layout { measurable, constraints ->
            val placeable = measurable.measure(constraints)
            layout(placeable.width, placeable.height) {
                // Earlier days lie on top; in a spread the arriving sheet takes over at the spine.
                val onTop = if (spread) (0.5f - turned().absoluteValue) * 2f else -page.toFloat()
                placeable.place(0, 0, zIndex = onTop)
            }
        }
        .drawWithContent {
            val t = turned()
            when {
                t == 0f -> drawContent()
                t.absoluteValue >= 1f -> Unit
                // The pager slides pages sideways; undo that so the book itself stays still.
                else -> translate(left = t * size.width) {
                    if (spread) this@drawWithContent.drawSpread(t, left, right) else this@drawWithContent.drawSheet(t, right)
                }
            }
        }
}

private fun ContentDrawScope.drawSheet(t: Float, sheet: GraphicsLayer) {
    if (t < 0f) {
        drawHalf(sheet, 0f, size.width, shade = -t * 0.28f)
    } else {
        val angle = acos(1f - t)
        drawHalf(sheet, 0f, size.width, -angle, pivotX = 0f, shade = sin(angle) * 0.22f)
    }
}

private fun ContentDrawScope.drawSpread(t: Float, left: GraphicsLayer, right: GraphicsLayer) {
    val spine = size.width / 2f
    // 0..PI: how far the shared sheet has folded over the spine
    val fold = acos(1f - 2f * (if (t > 0f) t else 1f + t))
    val halfTurn = (Math.PI / 2).toFloat()
    if (t > 0f) {
        drawHalf(left, 0f, spine, shade = ((fold - halfTurn) / halfTurn).coerceAtLeast(0f) * 0.2f)
        if (fold < halfTurn) drawHalf(right, spine, size.width, -fold, spine, sin(fold) * 0.22f)
    } else {
        drawHalf(right, spine, size.width, shade = (1f - fold / halfTurn).coerceAtLeast(0f) * 0.2f)
        if (fold > halfTurn) drawHalf(left, 0f, spine, Math.PI.toFloat() - fold, spine, sin(fold) * 0.22f)
    }
}

private fun ContentDrawScope.drawHalf(
    layer: GraphicsLayer,
    from: Float,
    to: Float,
    angle: Float = 0f,
    pivotX: Float = 0f,
    shade: Float = 0f
) {
    layer.record {
        clipRect(left = from, right = to) { this@drawHalf.drawContent() }
    }
    val light = 1f - shade
    layer.colorFilter = if (shade > 0f) ColorFilter.lighting(Color(light, light, light), Color.Black) else null
    layer.pivotOffset = Offset(pivotX, size.height / 2f)
    layer.cameraDistance = turnCameraDistance(to - from)
    layer.rotationY = Math.toDegrees(angle.toDouble()).toFloat()
    drawLayer(layer)
}
