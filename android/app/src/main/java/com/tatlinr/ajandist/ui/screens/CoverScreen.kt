package com.tatlinr.ajandist.ui.screens

import androidx.compose.animation.core.FastOutSlowInEasing
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.detectHorizontalDragGestures
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.KeyboardArrowLeft
import androidx.compose.material.icons.automirrored.rounded.KeyboardArrowRight
import androidx.compose.material.icons.rounded.Add
import androidx.compose.material.icons.rounded.Remove
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.tatlinr.ajandist.data.COVER_DESIGNS
import com.tatlinr.ajandist.data.CoverData
import com.tatlinr.ajandist.data.CoverDesignDef
import com.tatlinr.ajandist.ui.theme.AjandistColors
import com.tatlinr.ajandist.ui.theme.AjandistFonts
import com.tatlinr.ajandist.ui.theme.parseColorHex
import com.tatlinr.ajandist.ui.theme.rememberAssetBitmap

/**
 * Non-scrolling two-stage book opening experience:
 *   Stage 0: Closed Front Cover (tap or swipe left to flip open; bottom strip picks cover design)
 *   Stage 1: Inside Cover (owner, year, reflection questions, "Ajandayı Aç"; swipe right returns to front cover)
 */
@Composable
fun CoverScreen(
    cover: CoverData,
    darkPage: Boolean,
    isTablet: Boolean,
    onUpdateCover: ((CoverData) -> CoverData) -> Unit,
    onSelectDesign: (String) -> Unit,
    onOpenDaily: () -> Unit,
    onOpenYearly: () -> Unit
) {
    var opened by remember { mutableStateOf(false) }
    var dragAccum by remember { mutableFloatStateOf(0f) }

    val flipAngle by animateFloatAsState(
        targetValue = if (opened) 180f else 0f,
        animationSpec = tween(durationMillis = 520, easing = FastOutSlowInEasing),
        label = "coverFlip"
    )

    val activeDesign = COVER_DESIGNS.firstOrNull { it.id == cover.design } ?: COVER_DESIGNS.first()
    val paperBg = if (darkPage) AjandistColors.PaperDark else AjandistColors.PaperLight
    val paperInk = if (darkPage) AjandistColors.PaperDarkInk else AjandistColors.PaperLightInk
    val paperSoft = if (darkPage) AjandistColors.PaperDarkSoft else AjandistColors.PaperLightSoft
    val paperRule = if (darkPage) AjandistColors.PaperDarkRule else AjandistColors.PaperLightRule

    Box(
        modifier = Modifier
            .fillMaxSize()
            .pointerInput(opened) {
                detectHorizontalDragGestures(
                    onDragStart = { dragAccum = 0f },
                    onHorizontalDrag = { _, dragAmount -> dragAccum += dragAmount },
                    onDragEnd = {
                        if (!opened && dragAccum < -70f) {
                            opened = true
                        } else if (opened && dragAccum > 70f) {
                            opened = false
                        } else if (opened && dragAccum < -90f) {
                            onOpenDaily()
                        }
                        dragAccum = 0f
                    }
                )
            }
            .padding(horizontal = if (isTablet) 28.dp else 14.dp, vertical = 10.dp),
        contentAlignment = Alignment.Center
    ) {
        if (flipAngle <= 90f) {
            // ── STAGE 0: FRONT COVER (No vertical scrolling) ───────────────
            Column(
                modifier = Modifier
                    .fillMaxSize()
                    .graphicsLayer {
                        rotationY = -flipAngle
                        cameraDistance = 14f * density
                    },
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.SpaceBetween
            ) {
                Spacer(Modifier.height(2.dp))

                // Centered Physical Hardcover Book
                FrontHardcoverBook(
                    cover = cover,
                    design = activeDesign,
                    onTapOpen = { opened = true },
                    modifier = Modifier
                        .weight(1f)
                        .padding(vertical = 8.dp)
                )

                // Compact Cover Design Selector Strip at bottom
                CoverDesignStrip(
                    selectedId = cover.design,
                    selectedTitle = activeDesign.title,
                    onSelectDesign = onSelectDesign
                )
            }
        } else {
            // ── STAGE 1: INSIDE COVER (No vertical scrolling) ──────────────
            Box(
                modifier = Modifier
                    .fillMaxSize()
                    .graphicsLayer {
                        rotationY = 180f - flipAngle
                        cameraDistance = 14f * density
                    },
                contentAlignment = Alignment.Center
            ) {
                if (isTablet) {
                    Row(
                        modifier = Modifier
                            .widthIn(max = 980.dp)
                            .fillMaxHeight(),
                        horizontalArrangement = Arrangement.spacedBy(12.dp)
                    ) {
                        InsideIdentityPage(
                            cover = cover,
                            design = activeDesign,
                            paperBg = paperBg,
                            paperInk = paperInk,
                            paperSoft = paperSoft,
                            paperRule = paperRule,
                            onUpdateCover = onUpdateCover,
                            onBackToCover = { opened = false },
                            modifier = Modifier.weight(1f).fillMaxHeight()
                        )
                        InsideQuestionsPage(
                            cover = cover,
                            paperBg = paperBg,
                            paperInk = paperInk,
                            paperSoft = paperSoft,
                            paperRule = paperRule,
                            onUpdateCover = onUpdateCover,
                            onOpenDaily = onOpenDaily,
                            onOpenYearly = onOpenYearly,
                            modifier = Modifier.weight(1f).fillMaxHeight()
                        )
                    }
                } else {
                    SingleInsideCoverPage(
                        cover = cover,
                        design = activeDesign,
                        paperBg = paperBg,
                        paperInk = paperInk,
                        paperSoft = paperSoft,
                        paperRule = paperRule,
                        onUpdateCover = onUpdateCover,
                        onBackToCover = { opened = false },
                        onOpenDaily = onOpenDaily,
                        onOpenYearly = onOpenYearly,
                        modifier = Modifier.fillMaxSize()
                    )
                }
            }
        }
    }
}

@Composable
private fun FrontHardcoverBook(
    cover: CoverData,
    design: CoverDesignDef,
    onTapOpen: () -> Unit,
    modifier: Modifier = Modifier
) {
    val trimColor = parseColorHex(design.trimHex, AjandistColors.Cloth)
    val coverBitmap = rememberAssetBitmap(design.assetPath)
    val emblemBitmap = rememberAssetBitmap("emblem.png")

    Box(
        modifier = modifier,
        contentAlignment = Alignment.Center
    ) {
        Box(
            modifier = Modifier
                .fillMaxHeight()
                .aspectRatio(480f / 680f, matchHeightConstraintsFirst = true)
                .clip(RoundedCornerShape(12.dp))
                .background(trimColor)
                .border(1.dp, AjandistColors.Foil.copy(alpha = 0.4f), RoundedCornerShape(12.dp))
                .clickable(onClick = onTapOpen)
        ) {
            if (coverBitmap != null) {
                Image(
                    bitmap = coverBitmap,
                    contentDescription = design.title,
                    contentScale = ContentScale.Crop,
                    modifier = Modifier.fillMaxSize()
                )
            } else {
                Box(
                    modifier = Modifier
                        .fillMaxSize()
                        .padding(start = 24.dp, end = 18.dp, top = 20.dp, bottom = 20.dp)
                        .border(1.dp, AjandistColors.Foil.copy(alpha = 0.35f), RoundedCornerShape(4.dp)),
                    contentAlignment = Alignment.Center
                ) {
                    Column(horizontalAlignment = Alignment.CenterHorizontally) {
                        if (emblemBitmap != null) {
                            Image(
                                bitmap = emblemBitmap,
                                contentDescription = "Ajandist",
                                modifier = Modifier.size(128.dp)
                            )
                        }
                        Spacer(Modifier.height(12.dp))
                        Text(
                            text = cover.year.toString(),
                            color = AjandistColors.Foil,
                            fontFamily = AjandistFonts.Playfair,
                            fontSize = 32.sp,
                            letterSpacing = 5.sp
                        )
                        if (cover.owner.isNotBlank()) {
                            Spacer(Modifier.height(18.dp))
                            Box(
                                modifier = Modifier
                                    .clip(RoundedCornerShape(4.dp))
                                    .background(Color.Black.copy(alpha = 0.25f))
                                    .border(1.dp, AjandistColors.Foil.copy(alpha = 0.5f), RoundedCornerShape(4.dp))
                                    .padding(horizontal = 18.dp, vertical = 7.dp)
                            ) {
                                Text(
                                    text = cover.owner,
                                    color = AjandistColors.Foil,
                                    fontFamily = AjandistFonts.Playfair,
                                    fontStyle = FontStyle.Italic,
                                    fontSize = 17.sp,
                                    textAlign = TextAlign.Center
                                )
                            }
                        }
                    }
                }
            }

            // Spine shadow
            Box(
                modifier = Modifier
                    .width(22.dp)
                    .fillMaxHeight()
                    .background(
                        Brush.horizontalGradient(
                            listOf(Color.Black.copy(alpha = 0.45f), Color.Transparent)
                        )
                    )
            )

            // Elastic band
            Box(
                modifier = Modifier
                    .align(Alignment.CenterEnd)
                    .padding(end = 24.dp)
                    .width(10.dp)
                    .fillMaxHeight()
                    .background(Color(0xB81C0A10))
            )

            // Subtle tap-to-open pill at bottom
            Box(
                modifier = Modifier
                    .align(Alignment.BottomCenter)
                    .padding(bottom = 16.dp)
                    .clip(RoundedCornerShape(16.dp))
                    .background(Color.Black.copy(alpha = 0.52f))
                    .padding(horizontal = 14.dp, vertical = 6.dp)
            ) {
                Text(
                    text = "Açmak için dokun veya sola kaydır →",
                    color = Color(0xFFFAF5EA),
                    fontSize = 11.sp,
                    fontWeight = FontWeight.Medium
                )
            }
        }
    }
}

@Composable
private fun CoverDesignStrip(
    selectedId: String,
    selectedTitle: String,
    onSelectDesign: (String) -> Unit
) {
    val emblemBitmap = rememberAssetBitmap("emblem.png")
    Column(
        modifier = Modifier.fillMaxWidth(),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(6.dp)
    ) {
        Text(
            text = "Kapak · $selectedTitle",
            color = AjandistColors.TextMuted,
            fontSize = 11.sp,
            fontWeight = FontWeight.SemiBold
        )
        Row(
            modifier = Modifier.horizontalScroll(rememberScrollState()),
            horizontalArrangement = Arrangement.spacedBy(8.dp)
        ) {
            COVER_DESIGNS.forEach { item ->
                val selected = item.id == selectedId
                val thumbBmp = rememberAssetBitmap(item.assetPath)
                val thumbColor = parseColorHex(item.trimHex, AjandistColors.Cloth)
                Box(
                    modifier = Modifier
                        .size(width = 44.dp, height = 62.dp)
                        .clip(RoundedCornerShape(6.dp))
                        .background(thumbColor)
                        .border(
                            width = if (selected) 2.2.dp else 1.dp,
                            color = if (selected) AjandistColors.Foil else AjandistColors.BorderStrong,
                            shape = RoundedCornerShape(6.dp)
                        )
                        .clickable { onSelectDesign(item.id) },
                    contentAlignment = Alignment.Center
                ) {
                    if (thumbBmp != null) {
                        Image(
                            bitmap = thumbBmp,
                            contentDescription = item.title,
                            contentScale = ContentScale.Crop,
                            modifier = Modifier.fillMaxSize()
                        )
                    } else if (emblemBitmap != null) {
                        Image(
                            bitmap = emblemBitmap,
                            contentDescription = item.title,
                            modifier = Modifier.size(22.dp)
                        )
                    }
                }
            }
        }
    }
}

@Composable
private fun SingleInsideCoverPage(
    cover: CoverData,
    design: CoverDesignDef,
    paperBg: Color,
    paperInk: Color,
    paperSoft: Color,
    paperRule: Color,
    onUpdateCover: ((CoverData) -> CoverData) -> Unit,
    onBackToCover: () -> Unit,
    onOpenDaily: () -> Unit,
    onOpenYearly: () -> Unit,
    modifier: Modifier = Modifier
) {
    val trimColor = parseColorHex(design.trimHex, AjandistColors.Cloth)
    Box(
        modifier = modifier
            .clip(RoundedCornerShape(14.dp))
            .background(trimColor)
            .padding(8.dp)
    ) {
        Column(
            modifier = Modifier
                .fillMaxSize()
                .clip(RoundedCornerShape(10.dp))
                .background(paperBg)
                .padding(horizontal = 18.dp, vertical = 14.dp),
            verticalArrangement = Arrangement.SpaceBetween
        ) {
            // Top bar: Back to front cover + Year stepper
            Row(
                modifier = Modifier.fillMaxWidth(),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.SpaceBetween
            ) {
                TextButton(onClick = onBackToCover) {
                    Icon(Icons.AutoMirrored.Rounded.KeyboardArrowLeft, contentDescription = null, tint = paperSoft, modifier = Modifier.size(18.dp))
                    Text("Ön kapak", color = paperSoft, fontSize = 12.sp)
                }
                Row(verticalAlignment = Alignment.CenterVertically) {
                    if (!cover.yearLocked) {
                        IconButton(
                            onClick = { onUpdateCover { it.copy(year = (it.year - 1).coerceAtLeast(2026)) } },
                            modifier = Modifier.size(28.dp)
                        ) { Icon(Icons.Rounded.Remove, contentDescription = null, tint = paperInk, modifier = Modifier.size(16.dp)) }
                    }
                    Text(
                        text = cover.year.toString(),
                        color = paperInk,
                        fontFamily = AjandistFonts.Playfair,
                        fontWeight = FontWeight.Bold,
                        fontSize = 20.sp
                    )
                    if (!cover.yearLocked) {
                        IconButton(
                            onClick = { onUpdateCover { it.copy(year = (it.year + 1).coerceAtMost(2100)) } },
                            modifier = Modifier.size(28.dp)
                        ) { Icon(Icons.Rounded.Add, contentDescription = null, tint = paperInk, modifier = Modifier.size(16.dp)) }
                    }
                }
            }

            // Owner + Reflection fields neatly fitted on one screen (no scroll)
            Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                CompactCoverField(
                    label = "Bu ajanda şuna ait",
                    value = cover.owner,
                    placeholder = "Adın",
                    paperInk = paperInk,
                    paperSoft = paperSoft,
                    paperRule = paperRule,
                    italic = true,
                    fontSize = 20,
                    onChange = { v -> onUpdateCover { it.copy(owner = v.take(30)) } }
                )
                CompactCoverField(
                    label = "Hayat amacım ne, ne istiyorum?",
                    value = cover.theme,
                    placeholder = "Buraya yaz...",
                    paperInk = paperInk,
                    paperSoft = paperSoft,
                    paperRule = paperRule,
                    onChange = { v -> onUpdateCover { it.copy(theme = v) } }
                )
                CompactCoverField(
                    label = "Bu yıl en büyük hedefin ne?",
                    value = cover.intention,
                    placeholder = "Buraya yaz...",
                    paperInk = paperInk,
                    paperSoft = paperSoft,
                    paperRule = paperRule,
                    onChange = { v -> onUpdateCover { it.copy(intention = v) } }
                )
                CompactCoverField(
                    label = "Kendime not",
                    value = cover.note,
                    placeholder = "Buraya yaz...",
                    paperInk = paperInk,
                    paperSoft = paperSoft,
                    paperRule = paperRule,
                    onChange = { v -> onUpdateCover { it.copy(note = v) } }
                )
            }

            // Bottom Actions
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.spacedBy(10.dp)
            ) {
                OutlinedButton(
                    onClick = onOpenYearly,
                    modifier = Modifier.weight(1f),
                    colors = ButtonDefaults.outlinedButtonColors(contentColor = paperInk)
                ) { Text("Yıllık", fontSize = 13.sp) }

                Button(
                    onClick = onOpenDaily,
                    modifier = Modifier.weight(1.5f),
                    colors = ButtonDefaults.buttonColors(
                        containerColor = AjandistColors.Cloth,
                        contentColor = Color(0xFFFAF5EA)
                    )
                ) {
                    Text("Ajandayı Aç", fontSize = 14.sp)
                    Spacer(Modifier.width(4.dp))
                    Icon(Icons.AutoMirrored.Rounded.KeyboardArrowRight, contentDescription = null, modifier = Modifier.size(18.dp))
                }
            }
        }
    }
}

@Composable
private fun InsideIdentityPage(
    cover: CoverData,
    design: CoverDesignDef,
    paperBg: Color,
    paperInk: Color,
    paperSoft: Color,
    paperRule: Color,
    onUpdateCover: ((CoverData) -> CoverData) -> Unit,
    onBackToCover: () -> Unit,
    modifier: Modifier = Modifier
) {
    val trimColor = parseColorHex(design.trimHex, AjandistColors.Cloth)
    val emblemBitmap = rememberAssetBitmap("emblem.png")
    Box(
        modifier = modifier
            .clip(RoundedCornerShape(14.dp))
            .background(trimColor)
            .padding(12.dp)
    ) {
        Column(
            modifier = Modifier
                .fillMaxSize()
                .clip(RoundedCornerShape(8.dp))
                .background(paperBg)
                .padding(24.dp),
            verticalArrangement = Arrangement.SpaceBetween,
            horizontalAlignment = Alignment.CenterHorizontally
        ) {
            Column(modifier = Modifier.fillMaxWidth()) {
                TextButton(onClick = onBackToCover) {
                    Icon(Icons.AutoMirrored.Rounded.KeyboardArrowLeft, contentDescription = null, tint = paperSoft)
                    Text("Ön kapağa dön", color = paperSoft)
                }
                Spacer(Modifier.height(8.dp))
                CompactCoverField(
                    label = "Bu ajanda şuna ait",
                    value = cover.owner,
                    placeholder = "Adın",
                    paperInk = paperInk,
                    paperSoft = paperSoft,
                    paperRule = paperRule,
                    italic = true,
                    fontSize = 24,
                    onChange = { v -> onUpdateCover { it.copy(owner = v.take(30)) } }
                )
            }

            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                if (!cover.yearLocked) {
                    IconButton(onClick = { onUpdateCover { it.copy(year = (it.year - 1).coerceAtLeast(2026)) } }) {
                        Icon(Icons.Rounded.Remove, contentDescription = null, tint = paperInk)
                    }
                }
                Text(
                    text = cover.year.toString(),
                    color = paperInk,
                    fontFamily = AjandistFonts.Playfair,
                    fontWeight = FontWeight.Bold,
                    fontSize = 44.sp
                )
                if (!cover.yearLocked) {
                    IconButton(onClick = { onUpdateCover { it.copy(year = (it.year + 1).coerceAtMost(2100)) } }) {
                        Icon(Icons.Rounded.Add, contentDescription = null, tint = paperInk)
                    }
                }
            }

            if (emblemBitmap != null) {
                Image(bitmap = emblemBitmap, contentDescription = "Ajandist", modifier = Modifier.size(84.dp))
            }
        }
    }
}

@Composable
private fun InsideQuestionsPage(
    cover: CoverData,
    paperBg: Color,
    paperInk: Color,
    paperSoft: Color,
    paperRule: Color,
    onUpdateCover: ((CoverData) -> CoverData) -> Unit,
    onOpenDaily: () -> Unit,
    onOpenYearly: () -> Unit,
    modifier: Modifier = Modifier
) {
    Column(
        modifier = modifier
            .clip(RoundedCornerShape(14.dp))
            .background(paperBg)
            .border(1.dp, paperRule, RoundedCornerShape(14.dp))
            .padding(24.dp),
        verticalArrangement = Arrangement.SpaceBetween
    ) {
        Column(verticalArrangement = Arrangement.spacedBy(16.dp)) {
            Text(
                text = "Bu yıl",
                color = paperInk,
                fontFamily = AjandistFonts.Playfair,
                fontSize = 28.sp,
                fontWeight = FontWeight.Bold
            )
            HorizontalDivider(color = paperRule)
            CompactCoverField("Hayat amacım ne, ne istiyorum?", cover.theme, "Buraya yaz...", paperInk, paperSoft, paperRule) { v ->
                onUpdateCover { it.copy(theme = v) }
            }
            CompactCoverField("Bu yıl en büyük hedefin ne?", cover.intention, "Buraya yaz...", paperInk, paperSoft, paperRule) { v ->
                onUpdateCover { it.copy(intention = v) }
            }
            CompactCoverField("Kendime not", cover.note, "Buraya yaz...", paperInk, paperSoft, paperRule) { v ->
                onUpdateCover { it.copy(note = v) }
            }
        }

        Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
            OutlinedButton(
                onClick = onOpenYearly,
                modifier = Modifier.weight(1f),
                colors = ButtonDefaults.outlinedButtonColors(contentColor = paperInk)
            ) { Text("Yıllık Takip") }
            Button(
                onClick = onOpenDaily,
                modifier = Modifier.weight(1.4f),
                colors = ButtonDefaults.buttonColors(containerColor = AjandistColors.Cloth, contentColor = Color(0xFFFAF5EA))
            ) {
                Text("Ajandayı Aç")
                Spacer(Modifier.width(4.dp))
                Icon(Icons.AutoMirrored.Rounded.KeyboardArrowRight, contentDescription = null, modifier = Modifier.size(18.dp))
            }
        }
    }
}

@Composable
private fun CompactCoverField(
    label: String,
    value: String,
    placeholder: String,
    paperInk: Color,
    paperSoft: Color,
    paperRule: Color,
    italic: Boolean = false,
    fontSize: Int = 15,
    onChange: (String) -> Unit
) {
    Column(modifier = Modifier.fillMaxWidth()) {
        Text(label, color = paperSoft, fontSize = 11.sp, fontWeight = FontWeight.SemiBold)
        Spacer(Modifier.height(3.dp))
        BasicTextField(
            value = value,
            onValueChange = onChange,
            singleLine = true,
            textStyle = TextStyle(
                color = paperInk,
                fontFamily = AjandistFonts.Playfair,
                fontStyle = if (italic) FontStyle.Italic else FontStyle.Normal,
                fontSize = fontSize.sp
            ),
            cursorBrush = SolidColor(AjandistColors.Foil),
            decorationBox = { inner ->
                if (value.isEmpty()) Text(placeholder, color = paperSoft.copy(alpha = 0.55f), fontSize = fontSize.sp)
                inner()
            },
            modifier = Modifier.fillMaxWidth().padding(vertical = 3.dp)
        )
        HorizontalDivider(color = paperRule)
    }
}
