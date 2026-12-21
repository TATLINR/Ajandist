package com.tatlinr.ajandist.ui.screens

import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.aspectRatio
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
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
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
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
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
    val activeDesign = COVER_DESIGNS.firstOrNull { it.id == cover.design } ?: COVER_DESIGNS.first()
    val paperBg = if (darkPage) AjandistColors.PaperDark else AjandistColors.PaperLight
    val paperInk = if (darkPage) AjandistColors.PaperDarkInk else AjandistColors.PaperLightInk
    val paperSoft = if (darkPage) AjandistColors.PaperDarkSoft else AjandistColors.PaperLightSoft
    val paperRule = if (darkPage) AjandistColors.PaperDarkRule else AjandistColors.PaperLightRule

    Box(
        modifier = Modifier
            .fillMaxSize()
            .padding(horizontal = if (isTablet) 28.dp else 12.dp, vertical = 12.dp),
        contentAlignment = Alignment.Center
    ) {
        if (isTablet) {
            Row(
                modifier = Modifier
                    .widthIn(max = 980.dp)
                    .fillMaxSize(),
                horizontalArrangement = Arrangement.spacedBy(12.dp)
            ) {
                CoverVisualCard(
                    cover = cover,
                    design = activeDesign,
                    onSelectDesign = onSelectDesign,
                    modifier = Modifier.weight(1f)
                )
                CoverQuestionsCard(
                    cover = cover,
                    paperBg = paperBg,
                    paperInk = paperInk,
                    paperSoft = paperSoft,
                    paperRule = paperRule,
                    onUpdateCover = onUpdateCover,
                    onOpenDaily = onOpenDaily,
                    onOpenYearly = onOpenYearly,
                    modifier = Modifier.weight(1f)
                )
            }
        } else {
            Column(
                modifier = Modifier
                    .fillMaxSize()
                    .verticalScroll(rememberScrollState()),
                verticalArrangement = Arrangement.spacedBy(14.dp),
                horizontalAlignment = Alignment.CenterHorizontally
            ) {
                CoverVisualCard(
                    cover = cover,
                    design = activeDesign,
                    onSelectDesign = onSelectDesign,
                    modifier = Modifier.fillMaxWidth()
                )
                CoverQuestionsCard(
                    cover = cover,
                    paperBg = paperBg,
                    paperInk = paperInk,
                    paperSoft = paperSoft,
                    paperRule = paperRule,
                    onUpdateCover = onUpdateCover,
                    onOpenDaily = onOpenDaily,
                    onOpenYearly = onOpenYearly,
                    modifier = Modifier.fillMaxWidth()
                )
            }
        }
    }
}

@Composable
private fun CoverVisualCard(
    cover: CoverData,
    design: CoverDesignDef,
    onSelectDesign: (String) -> Unit,
    modifier: Modifier = Modifier
) {
    val trimColor = parseColorHex(design.trimHex, AjandistColors.Cloth)
    val coverBitmap = rememberAssetBitmap(design.assetPath)
    val emblemBitmap = rememberAssetBitmap("emblem.png")

    Column(
        modifier = modifier
            .clip(RoundedCornerShape(16.dp))
            .background(AjandistColors.Surface)
            .border(1.dp, AjandistColors.Border, RoundedCornerShape(16.dp))
            .padding(16.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(14.dp)
    ) {
        // Hardcover Book Preview
        Box(
            modifier = Modifier
                .widthIn(max = 260.dp)
                .fillMaxWidth(0.75f)
                .aspectRatio(480f / 680f)
                .clip(RoundedCornerShape(10.dp))
                .background(trimColor)
                .border(1.dp, AjandistColors.Foil.copy(alpha = 0.35f), RoundedCornerShape(10.dp))
        ) {
            if (coverBitmap != null) {
                Image(
                    bitmap = coverBitmap,
                    contentDescription = design.title,
                    contentScale = ContentScale.Crop,
                    modifier = Modifier.fillMaxSize()
                )
            } else {
                // Classic Burgundy Cloth Cover
                Box(
                    modifier = Modifier
                        .fillMaxSize()
                        .padding(14.dp)
                        .border(1.dp, AjandistColors.Foil.copy(alpha = 0.35f), RoundedCornerShape(4.dp)),
                    contentAlignment = Alignment.Center
                ) {
                    Column(horizontalAlignment = Alignment.CenterHorizontally) {
                        if (emblemBitmap != null) {
                            Image(
                                bitmap = emblemBitmap,
                                contentDescription = "Ajandist",
                                modifier = Modifier.size(92.dp)
                            )
                        }
                        Spacer(Modifier.height(10.dp))
                        Text(
                            text = cover.year.toString(),
                            color = AjandistColors.Foil,
                            fontFamily = AjandistFonts.Playfair,
                            fontSize = 26.sp,
                            letterSpacing = 4.sp
                        )
                        if (cover.owner.isNotBlank()) {
                            Spacer(Modifier.height(14.dp))
                            Text(
                                text = cover.owner,
                                color = AjandistColors.Foil,
                                fontFamily = AjandistFonts.Playfair,
                                fontStyle = FontStyle.Italic,
                                fontSize = 15.sp,
                                textAlign = TextAlign.Center
                            )
                        }
                    }
                }
            }

            // Subtle spine shadow + elastic band
            Box(
                modifier = Modifier
                    .width(18.dp)
                    .fillMaxSize()
                    .background(
                        Brush.horizontalGradient(
                            listOf(Color.Black.copy(alpha = 0.4f), Color.Transparent)
                        )
                    )
            )
            Box(
                modifier = Modifier
                    .align(Alignment.CenterEnd)
                    .padding(end = 18.dp)
                    .width(8.dp)
                    .fillMaxSize()
                    .background(Color(0xB31C0A10))
            )
        }

        // Cover Picker Strip
        Column(modifier = Modifier.fillMaxWidth()) {
            Text(
                text = "Kapak tasarımı · ${design.title}",
                color = AjandistColors.TextMuted,
                fontSize = 12.sp,
                fontWeight = FontWeight.SemiBold
            )
            Spacer(Modifier.height(8.dp))
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .horizontalScroll(rememberScrollState()),
                horizontalArrangement = Arrangement.spacedBy(10.dp)
            ) {
                COVER_DESIGNS.forEach { item ->
                    val selected = item.id == cover.design
                    val thumbBmp = rememberAssetBitmap(item.assetPath)
                    val thumbColor = parseColorHex(item.trimHex, AjandistColors.Cloth)
                    Box(
                        modifier = Modifier
                            .size(width = 52.dp, height = 74.dp)
                            .clip(RoundedCornerShape(7.dp))
                            .background(thumbColor)
                            .border(
                                width = if (selected) 2.5.dp else 1.dp,
                                color = if (selected) AjandistColors.Foil else AjandistColors.BorderStrong,
                                shape = RoundedCornerShape(7.dp)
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
                                modifier = Modifier.size(28.dp)
                            )
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun CoverQuestionsCard(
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
            .clip(RoundedCornerShape(16.dp))
            .background(paperBg)
            .border(1.dp, paperRule, RoundedCornerShape(16.dp))
            .padding(20.dp),
        verticalArrangement = Arrangement.spacedBy(14.dp)
    ) {
        Text(
            text = "Bu yıl · ${cover.year}",
            color = paperInk,
            fontFamily = AjandistFonts.Playfair,
            fontSize = 26.sp,
            fontWeight = FontWeight.Bold
        )
        HorizontalDivider(color = paperRule)

        // Owner & Year row
        Row(
            modifier = Modifier.fillMaxWidth(),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            Column(modifier = Modifier.weight(1f)) {
                Text("Bu ajanda şuna ait", color = paperSoft, fontSize = 12.sp, fontWeight = FontWeight.SemiBold)
                Spacer(Modifier.height(4.dp))
                BasicTextField(
                    value = cover.owner,
                    onValueChange = { v -> onUpdateCover { it.copy(owner = v.take(30)) } },
                    singleLine = true,
                    textStyle = TextStyle(
                        color = paperInk,
                        fontFamily = AjandistFonts.Playfair,
                        fontStyle = FontStyle.Italic,
                        fontSize = 20.sp
                    ),
                    cursorBrush = SolidColor(AjandistColors.Foil),
                    decorationBox = { inner ->
                        if (cover.owner.isEmpty()) {
                            Text("Adın", color = paperSoft.copy(alpha = 0.6f), fontSize = 18.sp)
                        }
                        inner()
                    },
                    modifier = Modifier.fillMaxWidth()
                )
            }
            if (!cover.yearLocked) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    IconButton(
                        onClick = { onUpdateCover { it.copy(year = (it.year - 1).coerceAtLeast(2026)) } },
                        modifier = Modifier.size(32.dp)
                    ) {
                        Icon(Icons.Rounded.Remove, contentDescription = "Önceki yıl", tint = paperInk)
                    }
                    Text(
                        text = cover.year.toString(),
                        color = paperInk,
                        fontFamily = AjandistFonts.Playfair,
                        fontWeight = FontWeight.Bold,
                        fontSize = 18.sp
                    )
                    IconButton(
                        onClick = { onUpdateCover { it.copy(year = (it.year + 1).coerceAtMost(2100)) } },
                        modifier = Modifier.size(32.dp)
                    ) {
                        Icon(Icons.Rounded.Add, contentDescription = "Sonraki yıl", tint = paperInk)
                    }
                }
            }
        }
        HorizontalDivider(color = paperRule)

        CoverPromptField(
            label = "Hayat amacım ne, ne istiyorum?",
            value = cover.theme,
            paperInk = paperInk,
            paperSoft = paperSoft,
            paperRule = paperRule,
            onChange = { v -> onUpdateCover { it.copy(theme = v) } }
        )
        CoverPromptField(
            label = "Bu yıl en büyük hedefin ne?",
            value = cover.intention,
            paperInk = paperInk,
            paperSoft = paperSoft,
            paperRule = paperRule,
            onChange = { v -> onUpdateCover { it.copy(intention = v) } }
        )
        CoverPromptField(
            label = "Kendime not",
            value = cover.note,
            paperInk = paperInk,
            paperSoft = paperSoft,
            paperRule = paperRule,
            onChange = { v -> onUpdateCover { it.copy(note = v) } }
        )

        Spacer(Modifier.height(6.dp))
        Row(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.spacedBy(10.dp)
        ) {
            OutlinedButton(
                onClick = onOpenYearly,
                modifier = Modifier.weight(1f),
                colors = ButtonDefaults.outlinedButtonColors(contentColor = paperInk)
            ) {
                Text("Yıllık Takip")
            }
            Button(
                onClick = onOpenDaily,
                modifier = Modifier.weight(1.3f),
                colors = ButtonDefaults.buttonColors(
                    containerColor = AjandistColors.Cloth,
                    contentColor = Color(0xFFFAF5EA)
                )
            ) {
                Text("Ajandayı Aç")
                Spacer(Modifier.width(4.dp))
                Icon(Icons.AutoMirrored.Rounded.KeyboardArrowRight, contentDescription = null, modifier = Modifier.size(18.dp))
            }
        }
    }
}

@Composable
private fun CoverPromptField(
    label: String,
    value: String,
    paperInk: Color,
    paperSoft: Color,
    paperRule: Color,
    onChange: (String) -> Unit
) {
    Column(modifier = Modifier.fillMaxWidth()) {
        Text(label, color = paperSoft, fontSize = 12.sp, fontWeight = FontWeight.SemiBold)
        Spacer(Modifier.height(4.dp))
        BasicTextField(
            value = value,
            onValueChange = onChange,
            textStyle = TextStyle(color = paperInk, fontFamily = AjandistFonts.Playfair, fontSize = 15.sp),
            cursorBrush = SolidColor(AjandistColors.Foil),
            decorationBox = { inner ->
                if (value.isEmpty()) Text("Buraya yaz...", color = paperSoft.copy(alpha = 0.55f), fontSize = 15.sp)
                inner()
            },
            modifier = Modifier
                .fillMaxWidth()
                .padding(vertical = 4.dp)
        )
        HorizontalDivider(color = paperRule)
    }
}
