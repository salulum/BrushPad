; =====================================================================
; LabelWindow.ahk  -  the labels (brush names, categories) and the badges (number / G of a pad):
;                     a shape with a 1 px outline and the text, one per-pixel-alpha window each. No shadow.
; Shapes: Label-hz.svg (horizontal, rounded corners) and Etiquettes-Catego-Test.svg (vertical
; capsule). A label is stretched to the wanted size by PadRender.ahk (CreateCapsulePath).
; The text is drawn here with GDI+ (gray-scale antialiasing: ClearType does not work on a
; per-pixel-alpha window), so the label is a single window: its hwnd is what the mouse handlers see.
; =====================================================================

global LabelShapeSvgFile := A_ScriptDir . "\img\Label-hz.svg"                      ; horizontal label (rounded corners)
global LabelTextInset := 5              ; px at 100 %, from the left (and right) edge to a name
global LabelCategoryShapeSvgFile := A_ScriptDir . "\img\Etiquettes-Catego-Test.svg"  ; vertical capsule
global LabelFillColor := "D9D9D9"
global LabelTextColor := "101010"
global LabelContourColor := "D9D9D9"
global BadgeShapeSvgFile := A_ScriptDir . "\img\Badge.svg"   ; number / G badge of a pad (rounded rectangle)
global BadgeWidth := 28                 ; px at 100 % (Badge.svg stretched in width, like the name labels)
global BadgeHeight := 18                ; px at 100 %
global BadgeTextWidth := 28             ; px at 100 %: the text is centered in this left part of the badge
global BadgeColorNormal := {bg: "E8E8E8", fg: "303030"}     ; not selected
global BadgeColorSelected := {bg: "303030", fg: "FFFFFF"}   ; active Sticky, selected Global
global BadgeColorLast := {bg: "a8a8a8", fg: "FFFFFF"}       ; last Global or Sticky, not selected
global LabelPaintState := Map()         ; hwnd -> what the window shows (to skip a useless redraw)
global LabelPosState := Map()           ; hwnd -> last position given (to skip a useless move)

; A hidden, empty label window (layered, never activated). Everything is drawn by ShowLabelWindow.
CreateLabelWindow(clickThrough := false)
{
    options := "+AlwaysOnTop -Caption +ToolWindow +E0x08080000"
    if (clickThrough)
        options .= " +E0x20"
    g := Gui(options)
    g.MarginX := 0, g.MarginY := 0
    g.Show("Hide x0 y0 w10 h10")      ; a first sized Show: later ones then keep the size drawn by ShowLabelWindow
    return g
}

DestroyLabelWindow(g)
{
    global LabelPaintState, LabelPosState

    hwnd := 0
    try hwnd := g.Hwnd
    if (hwnd && LabelPaintState.Has(hwnd))
        LabelPaintState.Delete(hwnd)
    if (hwnd && LabelPosState.Has(hwnd))
        LabelPosState.Delete(hwnd)
    try g.Hide()
    try g.Destroy()
}

; First letter of a category, shown in its vertical bar until the icons are there.
GetStickyCategoryInitial(category)
{
    text := Trim(GetStickyCategoryShortText(category))
    return (text = "") ? "" : StrUpper(SubStr(text, 1, 1))
}

; Width of a category label (bold 9 pt Segoe UI at the current UI scale, plus the two rounded ends),
; measured with GDI. Cached per text and scale.
MeasureStickyCategoryLabelWidth(text)
{
    global UiScalePercent
    static widthCache := Map()
    cacheKey := text . "|" . UiScalePercent
    if (widthCache.Has(cacheKey))
        return widthCache[cacheKey]

    screenDC := DllCall("user32\GetDC", "Ptr", 0, "Ptr")
    if (!screenDC)
        throw Error("Could not measure the Sticky category label.")

    font := 0
    oldFont := 0
    try {
        dpiY := DllCall("gdi32\GetDeviceCaps", "Ptr", screenDC, "Int", 90, "Int")
        if (dpiY <= 0)
            throw Error("Could not read the display DPI for Sticky category labels.")
        fontHeight := -DllCall("Kernel32\MulDiv", "Int", UiFont(9), "Int", dpiY, "Int", 72, "Int")
        font := DllCall("gdi32\CreateFontW", "Int", fontHeight, "Int", 0, "Int", 0, "Int", 0
            , "Int", 700, "UInt", 0, "UInt", 0, "UInt", 0, "UInt", 1, "UInt", 0
            , "UInt", 0, "UInt", 5, "UInt", 0, "Str", "Segoe UI", "Ptr")
        if (!font)
            throw Error("Could not create the Sticky category label font.")
        oldFont := DllCall("gdi32\SelectObject", "Ptr", screenDC, "Ptr", font, "Ptr")
        if (!oldFont)
            throw Error("Could not select the Sticky category label font.")

        size := Buffer(8, 0)
        if (!DllCall("gdi32\GetTextExtentPoint32W", "Ptr", screenDC, "Str", text
            , "Int", StrLen(text), "Ptr", size, "Int"))
            throw Error("Could not measure the Sticky category label text.")
        width := Max(UiS(36), NumGet(size, 0, "Int") + UiS(20))     ; + the two rounded ends
        widthCache[cacheKey] := width
        return width
    } finally {
        if (oldFont)
            DllCall("gdi32\SelectObject", "Ptr", screenDC, "Ptr", oldFont, "Ptr")
        if (font)
            DllCall("gdi32\DeleteObject", "Ptr", font, "Int")
        DllCall("user32\ReleaseDC", "Ptr", 0, "Ptr", screenDC, "Int")
    }
}

; Draws the label (only if something changed) and puts it at x, y on the screen.
;   vertical  : vertical capsule; the text (an initial) sits in its top square.
;   bold      : bold text (categories).
;   fillColor : "RRGGBB" fill ("" = LabelFillColor), e.g. the live zone of a pad.
ShowLabelWindow(g, x, y, w, h, text := "", vertical := false, bold := false, fillColor := "")
{
    global LabelPaintState

    hwnd := g.Hwnd
    state := w . "|" . h . "|" . text . "|" . (vertical ? 1 : 0) . "|" . (bold ? 1 : 0) . "|" . fillColor
    if (!LabelPaintState.Has(hwnd) || LabelPaintState[hwnd] != state) {
        PaintLabelWindow(hwnd, w, h, text, vertical, bold, fillColor)
        LabelPaintState[hwnd] := state
    }
    PlaceLabelWindow(g, x, y)
}

; Badge look: 0 = not selected, 1 = selected (active Sticky, selected Global), 2 = last Global not selected.
GetBadgeColors(state)
{
    global BadgeColorNormal, BadgeColorSelected, BadgeColorLast

    if (state = 1)
        return BadgeColorSelected
    if (state = 2)
        return BadgeColorLast
    return BadgeColorNormal
}

; Number / G badge of a pad (Big and Mini): Badge.svg, its colors by state (GetBadgeColors), bold text
; centered in its left part. Drawn only if something changed; x, y = top-left corner on the screen.
ShowBadgeWindow(g, x, y, text, state)
{
    global LabelPaintState, BadgeWidth, BadgeHeight, BadgeTextWidth

    hwnd := g.Hwnd
    w := UiS(BadgeWidth), h := UiS(BadgeHeight)
    paint := "badge|" . w . "|" . h . "|" . text . "|" . state
    if (!LabelPaintState.Has(hwnd) || LabelPaintState[hwnd] != paint) {
        colors := GetBadgeColors(state)
        PaintLabelWindow(hwnd, w, h, text, false, true, colors.bg
            , {fg: colors.fg, textW: Min(w, UiS(BadgeTextWidth))})
        LabelPaintState[hwnd] := paint
    }
    PlaceLabelWindow(g, x, y)
}

; Moves a label window to x, y and shows it. A window that is already in place is left alone: moving
; or showing it again every refresh would change the stacking order of the windows and make them flicker.
PlaceLabelWindow(g, x, y)
{
    global LabelPosState

    hwnd := g.Hwnd
    place := x . "," . y
    if (!LabelPosState.Has(hwnd) || LabelPosState[hwnd] != place) {
        g.Move(x, y)
        LabelPosState[hwnd] := place
    }
    if (!DllCall("user32\IsWindowVisible", "Ptr", hwnd, "Int"))
        g.Show("NoActivate")
}

; Draws a label into its window. Nothing is kept: the system holds the picture of a layered window,
; so the bitmap is released as soon as UpdateLayeredWindow returns.
; badge: "" for a label, or {fg, textW} for a badge (Badge.svg, outline = fill, text color fg,
; text centered in the left textW pixels).
PaintLabelWindow(hwnd, w, h, text, vertical, bold, fillColor := "", badge := "")
{
    global LabelShapeSvgFile, LabelCategoryShapeSvgFile, BadgeShapeSvgFile
    global LabelFillColor, LabelTextColor, LabelContourColor, PadShapePixelOffset, LabelTextInset

    EnsurePadGdipStarted()
    w := Max(w, 4), h := Max(h, 4)
    isBadge := IsObject(badge)
    data := GetPadShapeData(isBadge ? BadgeShapeSvgFile : vertical ? LabelCategoryShapeSvgFile : LabelShapeSvgFile)
    contourColor := isBadge ? fillColor : LabelContourColor
    textColor := isBadge ? badge.fg : LabelTextColor

    bmi := Buffer(40, 0)
    NumPut("UInt", 40, bmi, 0), NumPut("Int", w, bmi, 4)
    NumPut("Int", -h, bmi, 8), NumPut("UShort", 1, bmi, 12)
    NumPut("UShort", 32, bmi, 14), NumPut("UInt", 0, bmi, 16)
    NumPut("UInt", w * h * 4, bmi, 20)
    bits := 0
    hbmp := 0
    screenDC := DllCall("user32\GetDC", "Ptr", 0, "Ptr")
    dpiY := 96
    try {
        hbmp := DllCall("gdi32\CreateDIBSection", "Ptr", screenDC, "Ptr", bmi, "UInt", 0
            , "Ptr*", &bits, "Ptr", 0, "UInt", 0, "Ptr")
        dpi := DllCall("gdi32\GetDeviceCaps", "Ptr", screenDC, "Int", 90, "Int")
        if (dpi > 0)
            dpiY := dpi
    } finally {
        DllCall("user32\ReleaseDC", "Ptr", 0, "Ptr", screenDC)
    }
    if (!hbmp)
        throw Error("Could not create the label bitmap.")
    dc := DllCall("gdi32\CreateCompatibleDC", "Ptr", 0, "Ptr")
    oldBitmap := DllCall("gdi32\SelectObject", "Ptr", dc, "Ptr", hbmp, "Ptr")
    bitmap := 0, graphics := 0, axis := 0, brush := 0, pen := 0
    family := 0, font := 0, textFormat := 0, textBrush := 0
    try {
        EnsurePadGdipStatus(DllCall("gdiplus\GdipCreateBitmapFromScan0", "Int", w, "Int", h
            , "Int", w * 4, "Int", 0x000E200B, "Ptr", bits, "Ptr*", &bitmap, "UInt")
            , "wrap the label bitmap")
        EnsurePadGdipStatus(DllCall("gdiplus\GdipGetImageGraphicsContext", "Ptr", bitmap
            , "Ptr*", &graphics, "UInt"), "create a label graphics context")
        EnsurePadGdipStatus(DllCall("gdiplus\GdipSetSmoothingMode", "Ptr", graphics
            , "Int", 4, "UInt"), "enable antialiasing for the label")
        EnsurePadGdipStatus(DllCall("gdiplus\GdipSetPixelOffsetMode", "Ptr", graphics
            , "Int", PadShapePixelOffset, "UInt"), "set label pixel alignment")

        ; Fill and 1 px outline on the same path: the shape inset by half a pixel, so the outline
        ; covers exactly the outermost pixel of the label.
        axis := CreateCapsulePath(data, 0.5, 0.5, w - 1, h - 1, vertical)
        EnsurePadGdipStatus(DllCall("gdiplus\GdipCreateSolidFill"
            , "UInt", PadColorWithAlpha(fillColor != "" ? fillColor : LabelFillColor, 255)
            , "Ptr*", &brush, "UInt"), "create the label fill")
        EnsurePadGdipStatus(DllCall("gdiplus\GdipFillPath", "Ptr", graphics, "Ptr", brush
            , "Ptr", axis, "UInt"), "fill the label")
        EnsurePadGdipStatus(DllCall("gdiplus\GdipCreatePen1", "UInt", PadColorWithAlpha(contourColor, 255)
            , "Float", 1, "Int", 0, "Ptr*", &pen, "UInt"), "create the label outline pen")
        DllCall("gdiplus\GdipSetPenLineJoin", "Ptr", pen, "Int", 2, "UInt")
        EnsurePadGdipStatus(DllCall("gdiplus\GdipDrawPath", "Ptr", graphics, "Ptr", pen
            , "Ptr", axis, "UInt"), "draw the label outline")

        if (text != "") {
            ; Segoe UI like the rest of the interface; size in points at the current scale -> pixels.
            points := bold ? UiFont(9) : UiFont(10)
            emSize := DllCall("kernel32\MulDiv", "Int", points, "Int", dpiY, "Int", 72, "Int")
            EnsurePadGdipStatus(DllCall("gdiplus\GdipSetTextRenderingHint", "Ptr", graphics
                , "Int", 3, "UInt"), "set the label text rendering")         ; AntiAliasGridFit
            EnsurePadGdipStatus(DllCall("gdiplus\GdipCreateFontFamilyFromName", "WStr", "Segoe UI"
                , "Ptr", 0, "Ptr*", &family, "UInt"), "find the label font")
            EnsurePadGdipStatus(DllCall("gdiplus\GdipCreateFont", "Ptr", family, "Float", emSize
                , "Int", bold ? 1 : 0, "Int", 2, "Ptr*", &font, "UInt"), "create the label font")
            EnsurePadGdipStatus(DllCall("gdiplus\GdipCreateStringFormat", "Int", 0, "Int", 0
                , "Ptr*", &textFormat, "UInt"), "create the label text format")
            ; names (not bold): left, at LabelTextInset; categories: centered
            nameText := !vertical && !bold
            DllCall("gdiplus\GdipSetStringFormatAlign", "Ptr", textFormat, "Int", nameText ? 0 : 1, "UInt")
            DllCall("gdiplus\GdipSetStringFormatLineAlign", "Ptr", textFormat, "Int", 1, "UInt")   ; middle
            DllCall("gdiplus\GdipSetStringFormatTrimming", "Ptr", textFormat, "Int", 3, "UInt")    ; "..."
            DllCall("gdiplus\GdipSetStringFormatFlags", "Ptr", textFormat, "Int", 0x1000, "UInt")  ; one line
            EnsurePadGdipStatus(DllCall("gdiplus\GdipCreateSolidFill", "UInt", PadColorWithAlpha(textColor, 255)
                , "Ptr*", &textBrush, "UInt"), "create the label text brush")

            rect := Buffer(16, 0)
            if (isBadge) {
                ; centered in the left part: the text keeps its place when the badge is wider
                NumPut("Float", 0, rect, 0), NumPut("Float", 0, rect, 4)
                NumPut("Float", badge.textW, rect, 8), NumPut("Float", h, rect, 12)
            } else if (vertical) {
                ; the initial sits in the top square of the bar (the round end)
                NumPut("Float", 0, rect, 0), NumPut("Float", 0, rect, 4)
                NumPut("Float", w, rect, 8), NumPut("Float", w, rect, 12)
            } else {
                inset := nameText ? UiS(LabelTextInset)
                    : Round(h * 0.45)        ; the rounded ends take about half the height on each side
                NumPut("Float", inset, rect, 0), NumPut("Float", 0, rect, 4)
                NumPut("Float", Max(1, w - 2 * inset), rect, 8), NumPut("Float", h, rect, 12)
            }
            EnsurePadGdipStatus(DllCall("gdiplus\GdipDrawString", "Ptr", graphics, "WStr", text, "Int", -1
                , "Ptr", font, "Ptr", rect, "Ptr", textFormat, "Ptr", textBrush, "UInt"), "draw the label text")
        }

        ; Hand the picture to the window (position kept: no destination point).
        blend := Buffer(4, 0)
        NumPut("UChar", 0, blend, 0), NumPut("UChar", 0, blend, 1)
        NumPut("UChar", 255, blend, 2), NumPut("UChar", 1, blend, 3)
        src := Buffer(8, 0), dim := Buffer(8, 0)
        NumPut("Int", w, dim, 0), NumPut("Int", h, dim, 4)
        DllCall("user32\UpdateLayeredWindow", "Ptr", hwnd, "Ptr", 0, "Ptr", 0, "Ptr", dim
            , "Ptr", dc, "Ptr", src, "UInt", 0, "Ptr", blend, "UInt", 2, "Int")
    } finally {
        if (textBrush)
            DllCall("gdiplus\GdipDeleteBrush", "Ptr", textBrush, "UInt")
        if (textFormat)
            DllCall("gdiplus\GdipDeleteStringFormat", "Ptr", textFormat, "UInt")
        if (font)
            DllCall("gdiplus\GdipDeleteFont", "Ptr", font, "UInt")
        if (family)
            DllCall("gdiplus\GdipDeleteFontFamily", "Ptr", family, "UInt")
        if (pen)
            DllCall("gdiplus\GdipDeletePen", "Ptr", pen, "UInt")
        if (brush)
            DllCall("gdiplus\GdipDeleteBrush", "Ptr", brush, "UInt")
        if (axis)
            DllCall("gdiplus\GdipDeletePath", "Ptr", axis, "UInt")
        if (graphics)
            DllCall("gdiplus\GdipDeleteGraphics", "Ptr", graphics, "UInt")
        if (bitmap)
            DllCall("gdiplus\GdipDisposeImage", "Ptr", bitmap, "UInt")
        DllCall("gdi32\SelectObject", "Ptr", dc, "Ptr", oldBitmap)
        DllCall("gdi32\DeleteObject", "Ptr", hbmp)
        DllCall("gdi32\DeleteDC", "Ptr", dc)
    }
}

; =====================================================================
; Category logos (Big): replace the vertical category bar when a logo file exists.
; File: img\<Category>-logo.svg (the category as the script writes it, e.g. Pencil-logo.svg).
; The logo is drawn with the colors of its paths, with a soft shadow around it (a logo made of light grays
; would otherwise vanish on a light background). Without a file, the caller keeps its category-label fallback.
; =====================================================================
global CategoryLogoDir := A_ScriptDir . "\img"
global CategoryLogoHeight := 50         ; height of a logo, px at 100 % UI scale (all logos share it)
global CategoryLogoShadow := 4          ; room of the shadow around the logo, px at 100 %
global CategoryLogoTopPercent := 5      ; where the logo starts, in % of its cell height
                                        ; (0 = at the top edge, 10 = a tenth of the height lower; 27 = centered for 46 px in 100 px)
global CategoryLogoTopPercentMini := 0  ; Mini Sticky logos have their own adjustable vertical offset
global CategoryLogoWidthMini := 18      ; fixed Mini logo box width, px at 100 % UI scale
global CategoryLogoGapMini := 5         ; gap from the Mini logo box to the brush-name label, px at 100 % scale
global CategoryLogoShadowAlpha := 0.10  ; opacity of the shadow at the edge of the logo (0 to 1)
global CategoryLogoShadowPower := 2.0   ; fall-off: 1 = linear, 2 = softer
global CategoryLogoFiles := Map()       ; category -> logo file ("" if there is none); read once

; The logo file of a category, or "" if there is none.
GetCategoryLogoFile(category)
{
    global CategoryLogoFiles, CategoryLogoDir

    if CategoryLogoFiles.Has(category)
        return CategoryLogoFiles[category]
    clean := RegExReplace(category, '[\\/:*?"<>|]', "")
    file := CategoryLogoDir . "\" . clean . "-logo.svg"
    result := (clean != "" && FileExist(file)) ? file : ""
    CategoryLogoFiles[category] := result
    return result
}

; Size of the logo: every logo has the same height (the height of its drawing, whatever its canvas is);
; a logo wider than the cell is reduced to fit it.
GetLogoGeometry(file, cellW)
{
    global CategoryLogoHeight, CategoryLogoShadow

    data := GetIconData(file)
    h := UiS(CategoryLogoHeight)
    scale := h / data.height
    w := data.width * scale
    maxW := Max(4, cellW - UiS(2))
    if (w > maxW) {
        scale := maxW / data.width
        w := maxW
        h := data.height * scale
    }
    margin := UiS(CategoryLogoShadow)
    iconW := Ceil(w), iconH := Ceil(h)
    return {data: data, scale: scale, w: w, h: h, iconW: iconW, iconH: iconH
        , margin: margin, winW: iconW + 2 * margin, winH: iconH + 2 * margin}
}

; Draws the logo (and its shadow) into the label window and puts it in the cell (x, y, cellW, cellH):
; centered across, and at topPercent of the cell height down it.
; Returns false if the logo cannot be used (the caller then draws its category-label fallback).
ShowLogoWindow(g, x, y, cellW, cellH, file, topPercent := -1)
{
    global LabelPaintState, LabelPosState, CategoryLogoTopPercent

    if (topPercent < 0)
        topPercent := CategoryLogoTopPercent
    try {
        geo := GetLogoGeometry(file, cellW)
        hwnd := g.Hwnd
        state := "logo|" . file . "|" . geo.winW . "x" . geo.winH
        if (!LabelPaintState.Has(hwnd) || LabelPaintState[hwnd] != state) {
            PaintLogoWindow(hwnd, geo)
            LabelPaintState[hwnd] := state
        }
        wx := x + Round((cellW - geo.winW) / 2)
        ; the logo itself (not its shadow) starts at topPercent of the cell height, and never
        ; goes below the bottom of the cell
        iconTop := y + Round(cellH * Max(0, Min(100, topPercent)) / 100)
        iconTop := Min(iconTop, y + cellH - geo.iconH)
        wy := iconTop - geo.margin
        place := wx . "," . wy
        if (!LabelPosState.Has(hwnd) || LabelPosState[hwnd] != place) {
            g.Move(wx, wy)
            LabelPosState[hwnd] := place
        }
        if (!DllCall("user32\IsWindowVisible", "Ptr", hwnd, "Int"))
            g.Show("NoActivate")
        return true
    } catch {
        return false
    }
}

; Nothing is kept: the system holds the picture of a layered window.
PaintLogoWindow(hwnd, geo)
{
    global CategoryLogoShadowAlpha, CategoryLogoShadowPower, PadShapePixelOffset

    EnsurePadGdipStarted()
    data := geo.data
    w := geo.winW, h := geo.winH
    margin := geo.margin

    bmi := Buffer(40, 0)
    NumPut("UInt", 40, bmi, 0), NumPut("Int", w, bmi, 4)
    NumPut("Int", -h, bmi, 8), NumPut("UShort", 1, bmi, 12)
    NumPut("UShort", 32, bmi, 14), NumPut("UInt", 0, bmi, 16)
    NumPut("UInt", w * h * 4, bmi, 20)
    bits := 0
    hbmp := 0
    screenDC := DllCall("user32\GetDC", "Ptr", 0, "Ptr")
    try {
        hbmp := DllCall("gdi32\CreateDIBSection", "Ptr", screenDC, "Ptr", bmi, "UInt", 0
            , "Ptr*", &bits, "Ptr", 0, "UInt", 0, "Ptr")
    } finally {
        DllCall("user32\ReleaseDC", "Ptr", 0, "Ptr", screenDC)
    }
    if (!hbmp)
        throw Error("Could not create the logo bitmap.")
    dc := DllCall("gdi32\CreateCompatibleDC", "Ptr", 0, "Ptr")
    oldBitmap := DllCall("gdi32\SelectObject", "Ptr", dc, "Ptr", hbmp, "Ptr")
    bitmap := 0, graphics := 0, pen := 0
    shapes := []
    try {
        EnsurePadGdipStatus(DllCall("gdiplus\GdipCreateBitmapFromScan0", "Int", w, "Int", h
            , "Int", w * 4, "Int", 0x000E200B, "Ptr", bits, "Ptr*", &bitmap, "UInt")
            , "wrap the logo bitmap")
        EnsurePadGdipStatus(DllCall("gdiplus\GdipGetImageGraphicsContext", "Ptr", bitmap
            , "Ptr*", &graphics, "UInt"), "create a logo graphics context")
        EnsurePadGdipStatus(DllCall("gdiplus\GdipSetCompositingMode", "Ptr", graphics
            , "Int", 0, "UInt"), "set logo alpha composition")
        EnsurePadGdipStatus(DllCall("gdiplus\GdipSetSmoothingMode", "Ptr", graphics
            , "Int", 4, "UInt"), "enable antialiasing for the logo")
        EnsurePadGdipStatus(DllCall("gdiplus\GdipSetPixelOffsetMode", "Ptr", graphics
            , "Int", PadShapePixelOffset, "UInt"), "set logo pixel alignment")

        ; the drawing of the logo, centered in its icon box (the box is the drawing, not the file canvas)
        tx := margin + (geo.iconW - geo.w) / 2 - data.minX * geo.scale
        ty := margin + (geo.iconH - geo.h) / 2 - data.minY * geo.scale
        for item in data.paths
            shapes.Push(CreateOpsPath(item.ops, geo.scale, tx, ty))

        ; shadow: stacked strokes of every contour, drawn first; the opaque logo covers the inner half
        if (margin >= 1) {
            EnsurePadGdipStatus(DllCall("gdiplus\GdipCreatePen1", "UInt", 0xFF000000, "Float", 1
                , "Int", 0, "Ptr*", &pen, "UInt"), "create the logo shadow pen")
            DllCall("gdiplus\GdipSetPenLineJoin", "Ptr", pen, "Int", 2, "UInt")
            layers := Min(24, margin * 4)
            targets := []
            Loop layers
                targets.Push(CategoryLogoShadowAlpha * (1 - (A_Index - 0.5) / layers) ** CategoryLogoShadowPower)
            outerTarget := 0
            Loop layers {
                band := layers - A_Index + 1
                target := targets[band]
                alpha := Round(Max(0, 1 - (1 - target) / (1 - outerTarget)) * 255)
                outerTarget := target
                if (alpha < 1)
                    continue
                DllCall("gdiplus\GdipSetPenColor", "Ptr", pen, "UInt", alpha << 24, "UInt")
                DllCall("gdiplus\GdipSetPenWidth", "Ptr", pen, "Float", 2 * band * margin / layers, "UInt")
                for shape in shapes
                    DllCall("gdiplus\GdipDrawPath", "Ptr", graphics, "Ptr", pen, "Ptr", shape, "UInt")
            }
        }

        ; the logo: each path with its own color, in the order of the file
        for index, shape in shapes {
            brush := 0
            EnsurePadGdipStatus(DllCall("gdiplus\GdipCreateSolidFill"
                , "UInt", PadColorWithAlpha(data.paths[index].color, 255), "Ptr*", &brush, "UInt")
                , "create a logo brush")
            try {
                EnsurePadGdipStatus(DllCall("gdiplus\GdipFillPath", "Ptr", graphics, "Ptr", brush
                    , "Ptr", shape, "UInt"), "fill a logo path")
            } finally {
                DllCall("gdiplus\GdipDeleteBrush", "Ptr", brush, "UInt")
            }
        }

        blend := Buffer(4, 0)
        NumPut("UChar", 0, blend, 0), NumPut("UChar", 0, blend, 1)
        NumPut("UChar", 255, blend, 2), NumPut("UChar", 1, blend, 3)
        src := Buffer(8, 0), dim := Buffer(8, 0)
        NumPut("Int", w, dim, 0), NumPut("Int", h, dim, 4)
        DllCall("user32\UpdateLayeredWindow", "Ptr", hwnd, "Ptr", 0, "Ptr", 0, "Ptr", dim
            , "Ptr", dc, "Ptr", src, "UInt", 0, "Ptr", blend, "UInt", 2, "Int")
    } finally {
        for shape in shapes {
            if (shape)
                DllCall("gdiplus\GdipDeletePath", "Ptr", shape, "UInt")
        }
        if (pen)
            DllCall("gdiplus\GdipDeletePen", "Ptr", pen, "UInt")
        if (graphics)
            DllCall("gdiplus\GdipDeleteGraphics", "Ptr", graphics, "UInt")
        if (bitmap)
            DllCall("gdiplus\GdipDisposeImage", "Ptr", bitmap, "UInt")
        DllCall("gdi32\SelectObject", "Ptr", dc, "Ptr", oldBitmap)
        DllCall("gdi32\DeleteObject", "Ptr", hbmp)
        DllCall("gdi32\DeleteDC", "Ptr", dc)
    }
}
