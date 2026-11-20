; =====================================================================
; DotWindow.ahk  -  the color dot (gray ring, white border, pure-color band,
;                   applied-color zone) used by Big, Mini and the live dot
; Included by the main script (#Include). Do not run it on its own.
; UpdateDot calls ReadHexColorFast / ReadOpacity / BlendColorWithWhite, which
; stay in the main script (they read Rebelle).
; Globals used here and declared in the main script: DotGui, PureColor,
;   AppliedColor, LastDotX, LastDotY, LastDotVisible, LastDotSyncKey,
;   MiniPadLastDotColor, MiniPadLastDotAppliedColor.
; =====================================================================

global DotDiameter := 0                 ; total size, including the white border (set by ApplyDotMetrics)
global DotBorderWidth := 1
global DotOuterWidth := 1
global DotOuterColor := "575757"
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

; The one dot used by Big and Mini: gray ring, white border, a narrow band with the pure color and
; a main zone with the color as it comes out at the current opacity (simulated on white).
BuildDotWindow(tintColor, appliedColor)
{
    global DotDiameter, DotBorderWidth, DotOuterWidth, DotOuterColor, TintWidth, OpacityWidth

    ow := DotOuterWidth, d := DotDiameter, b := DotBorderWidth
    inner := d - 2 * b, total := d + 2 * ow
    g := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x80020")
    g.BackColor := DotOuterColor
    g.Add("Progress", Format("x{} y{} w{} h{} BackgroundFFFFFF", ow, ow, d, d))
    tintCtrl := g.Add("Progress", Format("x{} y{} w{} h{} Background{}", ow + b, ow + b, TintWidth, inner, tintColor))
    appliedCtrl := g.Add("Progress", Format("x{} y{} w{} h{} Background{}"
        , ow + b + TintWidth, ow + b, OpacityWidth, inner, appliedColor))
    g.Show(Format("Hide x0 y0 w{} h{}", total, total))
    WinSetTransparent(254, g.Hwnd)
    return {gui: g, tintCtrl: tintCtrl, appliedCtrl: appliedCtrl}
}

; Half of the dot window (ring included): its center sits on the pad position.
DotHalf()
{
    global DotDiameter, DotOuterWidth

    return (DotDiameter + 2 * DotOuterWidth) / 2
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
