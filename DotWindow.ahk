; =====================================================================
; DotWindow.ahk  -  the color dot (rounded shape, 1 px outline, drop shadow, pure-color band,
;                   applied-color zone) used by Big, Mini and the live dot
; Included by the main script (#Include). Do not run it on its own.
; UpdateDot calls ReadHexColorFast / ReadOpacity / BlendColorWithWhite, which
; stay in the main script (they read Rebelle).
; The dot is a per-pixel-alpha layered window drawn with GDI+ (PadRender.ahk provides the shape,
; the 1 px outline and the shadow helpers). Its shape and shadow room come from PastilleArrondis.svg
; (same conventions as CoinsArrondisA.svg: first path = outer edge of the dot, viewBox larger than
; the path = room for the shadow, in proportion to the dot).
; Globals used here and declared in the main script: DotGui, PureColor,
;   AppliedColor, LastDotX, LastDotY, LastDotVisible, LastDotSyncKey,
;   MiniPadLastDotColor, MiniPadLastDotAppliedColor.
; =====================================================================

global DotDiameter := 0                 ; size of the dot, outline included (set by ApplyDotMetrics)
global DotBorderWidth := 1              ; the 1 px outline
global DotOuterWidth := 0               ; no ring outside the dot any more (kept: BrushPad.ahk adds it to DotDiameter)
global DotShapeSvgFile := A_ScriptDir . "\img\PastilleArrondis.svg"
global DotContourColor := "767676"      ; the 1 px outline of the dot (opaque)
global DotShadowAlpha := 0.15           ; opacity of the shadow at the edge of the dot (0 to 1)
global DotShadowPower := 2.0            ; fall-off: 1 = linear, 2 = softer, 3 = shorter
global TintWidth := 0
global OpacityWidth := 0
ApplyDotMetrics()

; Sizes of the dot at the current UI scale (UiScale.ahk). Also called when the scale changes: the
; dot window must then be rebuilt (CreateDotGui).
ApplyDotMetrics()
{
    global DotDiameter, DotBorderWidth, TintWidth, OpacityWidth

    DotDiameter := UiDotDiameter()
    TintWidth := UiDotTintWidth()
    OpacityWidth := DotDiameter - 2 * DotBorderWidth - TintWidth   ; the rest of the inside
}

; Size of the dot shape (outer edge of the outline).
DotShapeSize()
{
    global DotDiameter, DotOuterWidth

    return DotDiameter + 2 * DotOuterWidth
}

; The one dot used by Big and Mini: a rounded shape with a 1 px outline and a shadow, a narrow band with
; the pure color and a main zone with the color as it comes out at the current opacity (simulated
; on white). The window is the dot plus the room of its shadow; it is click-through.
BuildDotWindow(tintColor, appliedColor)
{
    global DotShapeSvgFile

    size := DotShapeSize()
    margin := PadShadowMargin(size, DotShapeSvgFile)
    win := size + 2 * margin
    g := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x80020")
    g.MarginX := 0, g.MarginY := 0
    g.Show(Format("Hide x0 y0 w{} h{}", win, win))
    try {
        PaintDotWindow(g.Hwnd, tintColor, appliedColor)
    } catch as err {
        try g.Destroy()
        throw err
    }
    return {gui: g, margin: margin, win: win}
}

DotHexColor(color)
{
    color := RegExReplace(Trim(String(color)), "^(#|0[xX])")
    return RegExMatch(color, "^[0-9A-Fa-f]{6}$") ? color : "FFFFFF"
}

; Draws (or redraws) the dot into its window. Nothing is kept: the system holds the picture of a
; layered window, so the bitmap is released as soon as UpdateLayeredWindow returns. The window
; position is not touched.
PaintDotWindow(hwnd, tintColor, appliedColor)
{
    global DotShapeSvgFile, DotContourColor, DotShadowAlpha, DotShadowPower
    global DotBorderWidth, TintWidth, PadShapePixelOffset

    EnsurePadGdipStarted()
    tintColor := DotHexColor(tintColor)
    appliedColor := DotHexColor(appliedColor)
    size := DotShapeSize()
    margin := PadShadowMargin(size, DotShapeSvgFile)
    win := size + 2 * margin
    b := DotBorderWidth
    axis := GetPadShapeAxis(size, DotShapeSvgFile)
    shadow := GetPadShadowBuffer(size, DotShapeSvgFile, DotShadowAlpha, DotShadowPower)

    bmi := Buffer(40, 0)
    NumPut("UInt", 40, bmi, 0), NumPut("Int", win, bmi, 4)
    NumPut("Int", -win, bmi, 8), NumPut("UShort", 1, bmi, 12)
    NumPut("UShort", 32, bmi, 14), NumPut("UInt", 0, bmi, 16)
    NumPut("UInt", win * win * 4, bmi, 20)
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
        throw Error("Could not create the dot bitmap.")
    dc := DllCall("gdi32\CreateCompatibleDC", "Ptr", 0, "Ptr")
    oldBitmap := DllCall("gdi32\SelectObject", "Ptr", dc, "Ptr", hbmp, "Ptr")
    bitmap := 0, graphics := 0, brush := 0, pen := 0
    try {
        DllCall("RtlMoveMemory", "Ptr", bits, "Ptr", shadow.Ptr, "UPtr", win * win * 4)
        EnsurePadGdipStatus(DllCall("gdiplus\GdipCreateBitmapFromScan0", "Int", win, "Int", win
            , "Int", win * 4, "Int", 0x000E200B, "Ptr", bits, "Ptr*", &bitmap, "UInt")
            , "wrap the dot bitmap")
        EnsurePadGdipStatus(DllCall("gdiplus\GdipGetImageGraphicsContext", "Ptr", bitmap
            , "Ptr*", &graphics, "UInt"), "create a dot graphics context")
        EnsurePadGdipStatus(DllCall("gdiplus\GdipSetCompositingMode", "Ptr", graphics
            , "Int", 0, "UInt"), "set dot alpha composition")
        EnsurePadGdipStatus(DllCall("gdiplus\GdipSetSmoothingMode", "Ptr", graphics
            , "Int", 0, "UInt"), "set dot edge rendering")
        EnsurePadGdipStatus(DllCall("gdiplus\GdipSetPixelOffsetMode", "Ptr", graphics
            , "Int", 3, "UInt"), "set dot pixel alignment")
        EnsurePadGdipStatus(DllCall("gdiplus\GdipTranslateWorldTransform", "Ptr", graphics
            , "Float", margin, "Float", margin, "Int", 0, "UInt"), "offset the dot inside its window")
        ; Same principle as the pads: the colors stay inside the rounded outline (aliased clip hidden
        ; under the 1 px outline drawn last).
        EnsurePadGdipStatus(DllCall("gdiplus\GdipSetClipPath", "Ptr", graphics
            , "Ptr", axis, "Int", 0, "UInt"), "clip the dot to its outline")

        inner := size - 2 * b
        EnsurePadGdipStatus(DllCall("gdiplus\GdipCreateSolidFill", "UInt", PadColorWithAlpha(tintColor, 255)
            , "Ptr*", &brush, "UInt"), "create the dot brush")
        DllCall("gdiplus\GdipFillRectangleI", "Ptr", graphics, "Ptr", brush
            , "Int", b, "Int", b, "Int", TintWidth, "Int", inner)
        DllCall("gdiplus\GdipSetSolidFillColor", "Ptr", brush, "UInt", PadColorWithAlpha(appliedColor, 255))
        DllCall("gdiplus\GdipFillRectangleI", "Ptr", graphics, "Ptr", brush
            , "Int", b + TintWidth, "Int", b, "Int", inner - TintWidth, "Int", inner)

        DllCall("gdiplus\GdipResetClip", "Ptr", graphics, "UInt")
        EnsurePadGdipStatus(DllCall("gdiplus\GdipSetSmoothingMode", "Ptr", graphics
            , "Int", 4, "UInt"), "enable antialiasing for the dot outline")
        EnsurePadGdipStatus(DllCall("gdiplus\GdipSetPixelOffsetMode", "Ptr", graphics
            , "Int", PadShapePixelOffset, "UInt"), "set dot outline pixel alignment")
        EnsurePadGdipStatus(DllCall("gdiplus\GdipCreatePen1", "UInt", PadColorWithAlpha(DotContourColor, 255)
            , "Float", 1, "Int", 0, "Ptr*", &pen, "UInt"), "create the dot outline pen")
        DllCall("gdiplus\GdipSetPenLineJoin", "Ptr", pen, "Int", 2, "UInt")
        EnsurePadGdipStatus(DllCall("gdiplus\GdipDrawPath", "Ptr", graphics, "Ptr", pen
            , "Ptr", axis, "UInt"), "draw the dot outline")

        ; Hand the picture to the window (position kept: no destination point).
        blend := Buffer(4, 0)
        NumPut("UChar", 0, blend, 0), NumPut("UChar", 0, blend, 1)
        NumPut("UChar", 255, blend, 2), NumPut("UChar", 1, blend, 3)
        src := Buffer(8, 0), dim := Buffer(8, 0)
        NumPut("Int", win, dim, 0), NumPut("Int", win, dim, 4)
        DllCall("user32\UpdateLayeredWindow", "Ptr", hwnd, "Ptr", 0, "Ptr", 0, "Ptr", dim
            , "Ptr", dc, "Ptr", src, "UInt", 0, "Ptr", blend, "UInt", 2, "Int")
    } finally {
        if (pen)
            DllCall("gdiplus\GdipDeletePen", "Ptr", pen, "UInt")
        if (brush)
            DllCall("gdiplus\GdipDeleteBrush", "Ptr", brush, "UInt")
        if (graphics)
            DllCall("gdiplus\GdipDeleteGraphics", "Ptr", graphics, "UInt")
        if (bitmap)
            DllCall("gdiplus\GdipDisposeImage", "Ptr", bitmap, "UInt")
        DllCall("gdi32\SelectObject", "Ptr", dc, "Ptr", oldBitmap)
        DllCall("gdi32\DeleteObject", "Ptr", hbmp)
        DllCall("gdi32\DeleteDC", "Ptr", dc)
    }
}

; Half of the dot WINDOW (dot + shadow room): its center sits on the pad position. The dot itself
; is centered in it; to test a click on the dot, use (DotDiameter + 2 * DotOuterWidth) / 2.
DotHalf()
{
    global DotShapeSvgFile

    size := DotShapeSize()
    return (size + 2 * PadShadowMargin(size, DotShapeSvgFile)) / 2
}

CreateDotGui(pColor, aColor, updateLiveState := true)
{
    global DotGui
    global PureColor, AppliedColor
    global MiniPadLastDotColor, MiniPadLastDotAppliedColor
    static liveDots := []          ; every window this function built and still owns

    ; Atomic: building a Gui lets other timers run (TrackXYGesture, SyncDotColor,
    ; MoveDotToPad all end up here). A second call used to see DotGui empty, build another
    ; window, and the first call then overwrote DotGui: the second dot was orphaned for good.
    wasCritical := A_IsCritical
    Critical "On"
    try {
        newGui := BuildDotWindow(pColor, aColor).gui
        for g in liveDots
            try g.Destroy()
        liveDots := [newGui]       ; the new dot is the only live one
        DotGui := newGui
    } finally {
        Critical wasCritical
    }

    if (updateLiveState) {
        PureColor := pColor
        AppliedColor := aColor
        MiniPadLastDotColor := ""
        MiniPadLastDotAppliedColor := ""
    } else {
        MiniPadLastDotColor := pColor
        MiniPadLastDotAppliedColor := aColor
    }
}

DotGuiWindowExists()
{
    global DotGui, LastDotSyncKey

    if (!IsObject(DotGui))
        return false
    try {
        hwnd := DotGui.Hwnd
        if (DllCall("user32\IsWindow", "Ptr", hwnd, "Int"))
            return true
    } catch {
    }
    DotGui := ""
    LastDotSyncKey := ""
    return false
}

UpdateDot(x, y, opacityOverride := "", colorOverride := "")
{
    global DotGui, LastDotX, LastDotY, LastDotVisible
    global PureColor, AppliedColor
    global MiniPadLastDotColor, MiniPadLastDotAppliedColor

    LastDotX := x
    LastDotY := y
    LastDotVisible := true

    newPureColor := colorOverride != "" ? colorOverride : ReadHexColorFast()
    opacity := IsNumber(opacityOverride) ? opacityOverride : ReadOpacity()
    newAppliedColor := BlendColorWithWhite(newPureColor, opacity)

    if (colorOverride != "") {
        if (newPureColor != MiniPadLastDotColor
            || newAppliedColor != MiniPadLastDotAppliedColor || !DotGuiWindowExists())
            CreateDotGui(newPureColor, newAppliedColor, false)
    } else if (newPureColor != PureColor || newAppliedColor != AppliedColor || !DotGuiWindowExists()) {
        CreateDotGui(newPureColor, newAppliedColor)
    }

    if (!IsObject(DotGui))
        return

    DotGui.Move(Integer(x - DotHalf()), Integer(y - DotHalf()))
    DotGui.Show("NoActivate")
}
