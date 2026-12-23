; PadView.ahk - drawing and placing of the pad windows (OSD, pads, names, live zones, badges).
; Moved out of BrushPad.ahk without behaviour change; included by BrushPad.ahk.

; =====================================
; OSD NOTIFICATIONS
; =====================================
ShowOSD(Text, Duration := 2000)
{
    global MyGui
    SetTimer HideOSD, 0
    if (IsObject(MyGui)) {
        MyGui.Destroy()
        MyGui := ""
    }

    MyGui := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x20")
    MyGui.BackColor := "3a3a3a"
    MyGui.MarginX := 16
    MyGui.MarginY := 12
    MyGui.SetFont("s11 Bold cWhite", "Segoe UI")
    MyGui.Add("Text", "", Text)

    PlaceOSD(MyGui)
    if (Duration > 0)
        SetTimer HideOSD, -Duration
    KeepOsdOnTop()
    SetTimer KeepOsdOnTop, 100            ; the other overlays are raised from time to time: stay above them
}

KeepOsdOnTop()
{
    global MyGui
    if (!IsObject(MyGui)) {
        SetTimer KeepOsdOnTop, 0
        return
    }
    try DllCall("SetWindowPos", "Ptr", MyGui.Hwnd, "Ptr", -1
        , "Int", 0, "Int", 0, "Int", 0, "Int", 0, "UInt", 0x13)
}

PlaceOSD(g, gap := 8)
{
    global BigStickyCommandGui, MiniPadCmdGui, MiniPadVisible

    g.Show("Hide AutoSize")
    g.GetPos(, , &w, &h)

    panelHwnd := 0
    if (MiniPadVisible && IsObject(MiniPadCmdGui)
        && DllCall("user32\IsWindowVisible", "Ptr", MiniPadCmdGui.Hwnd, "Int"))
        panelHwnd := MiniPadCmdGui.Hwnd
    else if (IsObject(BigStickyCommandGui)
        && DllCall("user32\IsWindowVisible", "Ptr", BigStickyCommandGui.Hwnd, "Int"))
        panelHwnd := BigStickyCommandGui.Hwnd

    if (panelHwnd) {
        WinGetPos(&panelX, &panelY, &panelW, &panelH, "ahk_id " . panelHwnd)
        stripM := CmdStripMargin(panelHwnd)
        panelX += stripM, panelY += stripM, panelW -= 2 * stripM, panelH -= 2 * stripM
        workArea := GetStickyTileMonitor(panelHwnd)
        l := workArea.l, t := workArea.t, r := workArea.r, b := workArea.b
        x := panelX + ((panelW - w) // 2)
        aboveY := panelY - gap - h
        belowY := panelY + panelH + gap
        if (aboveY >= t)
            y := aboveY
        else
            y := belowY
    } else {
        monitorHwnd := GetMainNavWindowHwnd()
        if (monitorHwnd) {
            workArea := GetStickyTileMonitor(monitorHwnd)
            l := workArea.l, t := workArea.t, r := workArea.r, b := workArea.b
        } else {
            MonitorGetWorkArea(MonitorGetPrimary(), &l, &t, &r, &b)
        }
        x := l + ((r - l) - w) // 2
        y := t + Round((b - t) * 0.2) - (h // 2)
    }

    x := Max(l, Min(x, r - w))
    y := Max(t, Min(y, b - h))
    g.Show("x" . x . " y" . y . " NoActivate")
}

HideOSD()
{
    global MyGui
    SetTimer KeepOsdOnTop, 0
    if (IsObject(MyGui)) {
        MyGui.Hide()
        MyGui := ""
    }
}

; =====================================
; MINI PADS (pads, names, live zones, tags, dot)
; =====================================
; x, y = top-left of the pad block (the command strip); the square starts one strip width to the right.
ShowMiniPad(x, y)
{
    global MiniPadSize, MiniPadSurface, MiniPadCmdGui, MiniPadCmdSurface, MiniPadVisible
    global MiniPadRect, MiniPadCmdRect, LastDotSyncKey
    global MiniPadPendingColor, MiniStickyPadShown

    ; Order (like Big): command strip, Global pad (glued), gap, Sticky pad
    globalPadX := x + UiStripW() + UiStripGap()
    padX := globalPadX + MiniPadSize + MiniGlobalPadGap()
    nameH := UiBigNameH()
    stripY := y + nameH            ; the name band sits above the pads and the strip
    padY := stripY + 1
    GetMiniPadValues(&color, &water, &opacity)
    color := NormalizeHexColor(color)
    MiniPadPendingColor := ""
    SetTimer FlushMiniPadColor, 0
    bg := GetStickyBackground()
    wasVisible := MiniPadVisible
    stickyWanted := HasStickyPads()
    moved := !wasVisible || MiniPadRect.l != padX || MiniPadRect.t != padY || stickyWanted != MiniStickyPadShown

    try {
        if (stickyWanted) {
        if (!IsObject(MiniPadSurface))
            MiniPadSurface := CreatePadSurface("__mini_pad__", color, padX, padY, MiniPadSize)
        surface := MiniPadSurface
        surface.x := padX, surface.y := padY
        GetMiniPadRenderColors(color, &leftColor, &rightColor, &influenceColor, &paletteLayout)
        if (surface.tint != leftColor || surface.newTint != rightColor
            || !surface.HasOwnProp("influenceTint") || surface.influenceTint != influenceColor
            || !surface.HasOwnProp("paletteLayout") || surface.paletteLayout != paletteLayout
            || surface.bg != bg) {
            if !RenderXYPadSurface(surface, leftColor, rightColor, influenceColor, paletteLayout)
                throw Error("Could not update the water/opacity pad.")
        }
        }
    } catch as err {
        ; Most likely DropLevel.svg is missing or could not be parsed.
        static warned := false
        if (!warned) {
            warned := true
            ShowOSD("Water/opacity pad unavailable:`n" . err.Message, 4000)
        }
        HideMiniPad()
        return
    }
    if (moved) {
        if (stickyWanted) {
            surface.gui.Move(padX - surface.margin, padY - surface.margin)
            surface.gui.Show("NoActivate")
        } else if (IsObject(MiniPadSurface))
            try MiniPadSurface.gui.Hide()
    }

    cmdNew := false
    if (!IsObject(MiniPadCmdGui)) {
        strip := CreateStickyCmdStrip(x, stripY)
        if (IsObject(strip)) {
            MiniPadCmdSurface := strip
            MiniPadCmdGui := strip.gui
            cmdNew := true
        } else {
            path := A_ScriptDir . "\img\cmd-sticky-mini.png"
            if FileExist(path) {
                panel := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x08000000")
                panel.MarginX := 0, panel.MarginY := 0
                panel.Add("Picture", Format("x0 y0 w{} h{}", UiStripW(), UiStripH()), path)
                MiniPadCmdGui := panel
                cmdNew := true
            }
        }
    }
    if (IsObject(MiniPadCmdGui)) {
        if (moved || cmdNew) {
            if (IsObject(MiniPadCmdSurface)) {
                MiniPadCmdSurface.x := x
                MiniPadCmdSurface.y := stripY
                ComposeCmdStripSurface(MiniPadCmdSurface, GetStickyCmdAltZones())
                PushCmdStripSurface(MiniPadCmdSurface)
                MiniPadCmdGui.Show("NoActivate")
            } else {
                MiniPadCmdGui.Show(Format("NoActivate x{} y{} w{} h{}", x, stripY, UiStripW(), UiStripH()))
            }
        }
        MiniPadCmdRect := {l: x, t: stripY, r: x + UiStripW(), b: stripY + UiStripH()}
    } else {
        MiniPadCmdRect := {l: 0, t: 0, r: 0, b: 0}
    }

    MiniPadRect := {l: padX, t: padY, r: padX + MiniPadSize, b: padY + MiniPadSize}
    MiniPadVisible := true
    RegisterMiniPadSurface()
    ShowMiniGlobalPad(globalPadX, padY)
    MiniStickyPadShown := stickyWanted
    ShowMiniPadNames(globalPadX, padX, padY - nameH, nameH, stickyWanted)
    ShowMiniPadLiveZones()
    ShowMiniPadTags(globalPadX, padX, padY)
    if (moved) {
        LastDotSyncKey := ""
        MoveDotToPad(true)              ; the pad is shown: its dot too, even when Rebelle is not in front
    }
    RaiseMiniPadDot()
}

; Name capsules above the Global pad and the Sticky pad (same look as the Big names).
ShowMiniPadNames(globalX, stickyX, y, nameH, showSticky := true)
{
    global MiniGlobalNameGui, MiniStickyNameGui, MiniPadSize, StickyLabelControls

    if (!IsObject(MiniGlobalNameGui))
        MiniGlobalNameGui := CreateLabelWindow()
    if (!IsObject(MiniStickyNameGui))
        MiniStickyNameGui := CreateLabelWindow()
    ; Served like the palette names: Ctrl + drag moves the palette, a plain click does nothing.
    ; Registered on every call: the palette rebuilds StickyLabelControls.
    StickyLabelControls[MiniGlobalNameGui.Hwnd] := true
    StickyLabelControls[MiniStickyNameGui.Hwnd] := true
    ShowLabelWindow(MiniGlobalNameGui, globalX, y, MiniPadSize, nameH, "Global")
    if (showSticky)
        ShowLabelWindow(MiniStickyNameGui, stickyX, y, MiniPadSize, nameH, GetMiniStickyPadName())
    else
        try MiniStickyNameGui.Hide()
}

; Live zones under the Mini pads (option Live zone): the shape of a name label, filled with the live color
; (none yet: the dot's, see PadClickZone). Glued under each pad and kept just behind it (its shadow falls
; on the zone). Called again on every sync: a zone is repainted only when its color changes.
ShowMiniPadLiveZones()
{
    global LiveZoneEnabled, MiniPadVisible, MiniGlobalPadVisible, MiniStickyPadShown
    global MiniGlobalLiveGui, MiniStickyLiveGui, MiniPadRect, MiniGlobalPadRect, MiniPadSize
    global MiniGlobalPadSurface, MiniPadSurface

    if (!LiveZoneEnabled || !MiniPadVisible) {
        HideMiniPadLiveZones()
        return
    }
    if (!IsObject(MiniGlobalLiveGui))
        MiniGlobalLiveGui := CreateLabelWindow()
    if (!IsObject(MiniStickyLiveGui))
        MiniStickyLiveGui := CreateLabelWindow()
    zones := [{gui: MiniGlobalLiveGui, key: MiniShownGlobalKey(), rect: MiniGlobalPadRect
            , surface: MiniGlobalPadSurface, shown: MiniGlobalPadVisible}
        , {gui: MiniStickyLiveGui, key: MiniShownStickyKey(), rect: MiniPadRect
            , surface: MiniPadSurface, shown: MiniStickyPadShown}]
    for zone in zones {
        if (!zone.shown || zone.key = "" || !IsObject(zone.rect)) {
            try zone.gui.Hide()
            continue
        }
        ShowPadLiveZone(zone.gui, zone.rect.l, zone.rect.b, MiniPadSize, UiLiveZoneH(), GetPadLiveZoneColor(zone.key))
        if (IsObject(zone.surface))         ; just behind the pad
            DllCall("SetWindowPos", "Ptr", zone.gui.Hwnd, "Ptr", zone.surface.hwnd
                , "Int", 0, "Int", 0, "Int", 0, "Int", 0, "UInt", 0x13)
    }
}

HideMiniPadLiveZones()
{
    global MiniGlobalLiveGui, MiniStickyLiveGui

    if (IsObject(MiniGlobalLiveGui))
        try MiniGlobalLiveGui.Hide()
    if (IsObject(MiniStickyLiveGui))
        try MiniStickyLiveGui.Hide()
}

; Repaints the live zones of the Big pads with their live color (a zone is redrawn only when its color changed).
ShowBigPadLiveZones()
{
    global BigStickyLiveZones

    for hwnd, zone in BigStickyLiveZones {
        if (!DllCall("user32\IsWindowVisible", "Ptr", hwnd, "Int"))
            continue
        ShowPadLiveZone(zone.gui, zone.x, zone.y, zone.w, zone.h, GetPadLiveZoneColor(zone.key))
    }
}

; One live zone, Mini or Big: the shape of a name label filled with the given color (repainted only on change).
ShowPadLiveZone(gui, x, y, w, h, color)
{
    ShowLabelWindow(gui, x, y, w, h, "", false, false, color)
}

; Repaints the live zones of the pads shown, Big or Mini (option Live zone).
ShowPadLiveZones()
{
    global StickyDisplayMode

    if (StickyDisplayMode = "Big")
        ShowBigPadLiveZones()
    else
        ShowMiniPadLiveZones()
}

HideMiniPadNames()
{
    global MiniGlobalNameGui, MiniStickyNameGui

    if (IsObject(MiniGlobalNameGui))
        try MiniGlobalNameGui.Hide()
    if (IsObject(MiniStickyNameGui))
        try MiniStickyNameGui.Hide()
}

; Square tags in the corner of the Mini pads, same look as the Big number square: "G" on the Global pad,
; the Sticky's number on the Sticky pad. Active = dark square with a white letter, otherwise inverted.
ShowMiniPadTags(globalX, stickyX, y)
{
    global MiniStickyOrdinals

    stickyKey := MiniShownStickyKey()
    offX := UiS(4), offY := UiS(3)
    globalKey := MiniShownGlobalKey()
    ShowMiniPadTag("global", globalX + offX, y + offY, GetGlobalLabel(globalKey), GetGlobalBadgeState(globalKey))
    ordinal := (stickyKey != "" && MiniStickyOrdinals.Has(stickyKey))
        ? String(MiniStickyOrdinals[stickyKey]) : ""
    ShowMiniPadTag("sticky", stickyX + offX, y + offY, ordinal, GetStickyBadgeState(stickyKey))
    RegisterMiniPadTags()
}

; Square window (clickable like a Big label, see RegisterMiniPadTags). Repainted only when its text or state changes.
ShowMiniPadTag(id, x, y, text, isActive)
{
    global MiniPadTags

    if (text = "") {
        HideMiniPadTag(id)
        return
    }
    state := isActive ? Integer(isActive) : 0
    if (!MiniPadTags.Has(id))
        MiniPadTags[id] := {gui: CreateLabelWindow()}      ; clickable (RegisterMiniPadTags); same badge as Big
    tag := MiniPadTags[id]
    ShowBadgeWindow(tag.gui, x, y, text, state)
    DllCall("SetWindowPos", "Ptr", tag.gui.Hwnd, "Ptr", -1
        , "Int", 0, "Int", 0, "Int", 0, "Int", 0, "UInt", 0x13)   ; above the pad (the dot is raised afterwards)
}

RaiseMiniPadTags()
{
    global MiniPadTags

    for id, tag in MiniPadTags
        try DllCall("SetWindowPos", "Ptr", tag.gui.Hwnd, "Ptr", -1
            , "Int", 0, "Int", 0, "Int", 0, "Int", 0, "UInt", 0x13)
}

HideMiniPadTag(id)
{
    global MiniPadTags

    if (MiniPadTags.Has(id))
        try MiniPadTags[id].gui.Hide()
}

HideMiniPadTags()
{
    HideMiniPadTag("global")
    HideMiniPadTag("sticky")
}

; Mini Global pad: same look as the Big Global square (split colors, influence band, dot),
; always bound to the last Global (never to a Sticky or to an anodyne brush). Its presses go to the Big gestures.
ShowMiniGlobalPad(x, y)
{
    global MiniGlobalPadSurface, MiniGlobalPadDot, MiniGlobalPadVisible, MiniGlobalPadRect
    global MiniPadSize
    global PadHwndKeys

    key := MiniShownGlobalKey()
    left := NormalizeHexColor(GetGlobalColor(key))
    right := HasPadResult(key) ? NormalizeHexColor(GetPadResult(key)) : ""
    influence := HasPadInfluence(key) ? NormalizeHexColor(GetPadInfluence(key)) : ""
    bg := GetStickyBackground()

    try {
        if (IsObject(MiniGlobalPadSurface) && MiniGlobalPadSurface.size != MiniPadSize) {
            if (PadHwndKeys.Has(MiniGlobalPadSurface.hwnd))
                PadHwndKeys.Delete(MiniGlobalPadSurface.hwnd)
            DestroyPadSurface(MiniGlobalPadSurface)
            MiniGlobalPadSurface := ""
        }
        if (!IsObject(MiniGlobalPadSurface))
            MiniGlobalPadSurface := CreatePadSurface("__mini_global_pad__", left, x, y, MiniPadSize)
        surface := MiniGlobalPadSurface
        PadHwndKeys[surface.hwnd] := key     ; clicks on this pad go to the Big gestures, as Global
        surface.x := x, surface.y := y
        if (surface.tint != left || surface.newTint != right
            || !surface.HasOwnProp("influenceTint") || surface.influenceTint != influence
            || !surface.HasOwnProp("paletteLayout") || surface.paletteLayout != true
            || surface.bg != bg) {
            if !RenderPadSurface(surface, left, right, influence, true)
                throw Error("Could not update the Global pad.")
        }
        surface.gui.Move(x - surface.margin, y - surface.margin)
        surface.gui.Show("NoActivate")

        values := GetPadValues(key)
        entry := {key: key, color: left, newColor: right, dotColor: ResolvePadDotColor(key)
            , water: values.water, opacity: values.opacity}
        if (IsObject(MiniGlobalPadDot) && !DllCall("user32\IsWindow", "Ptr", MiniGlobalPadDot.gui.Hwnd, "Int"))
            MiniGlobalPadDot := ""
        if (!IsObject(MiniGlobalPadDot))
            MiniGlobalPadDot := CreateBigStickyDot(entry, x, y, MiniPadSize)
        dot := MiniGlobalPadDot
        dot.x := x, dot.y := y
        UpdatePadDot(dot, entry)
        DllCall("SetWindowPos", "Ptr", dot.gui.Hwnd, "Ptr", -1
            , "Int", 0, "Int", 0, "Int", 0, "Int", 0, "UInt", 0x13)
    } catch {
        HideMiniGlobalPad()
        return false
    }
    MiniGlobalPadRect := {l: x, t: y, r: x + MiniPadSize, b: y + MiniPadSize}
    MiniGlobalPadVisible := true
    return true
}

HideMiniGlobalPad()
{
    global MiniGlobalPadSurface, MiniGlobalPadDot, MiniGlobalPadVisible

    if (IsObject(MiniGlobalPadSurface))
        try MiniGlobalPadSurface.gui.Hide()
    if (IsObject(MiniGlobalPadDot))
        try MiniGlobalPadDot.gui.Hide()
    MiniGlobalPadVisible := false
}

HideMiniPad()
{
    global MiniPadSurface, MiniPadCmdGui, MiniPadVisible, PadHoverAction
    global DotGui, LastDotSyncKey, MiniPadPreviewKey

    ClearMiniPadPreviewTarget()
    MiniPadPreviewKey := ""
    if (IsObject(MiniPadSurface))
        try MiniPadSurface.gui.Hide()
    if (DotGuiWindowExists())           ; the dot goes with its pad, even when Rebelle is not in front (no sync then)
        DotGui.Hide()
    LastDotSyncKey := ""
    ; Only when the Mini pad was really shown: this function is also called on every refresh
    ; in Big mode, where it must not touch the Big command tooltip.
    if (MiniPadVisible) {
        SetTimer TrackPadHover, 0
        SetTimer ShowPadHoverTip, 0
        PadHoverAction := ""
        HidePadHoverTip()
    }
    if (IsObject(MiniPadCmdGui))
        try MiniPadCmdGui.Hide()
    HideMiniGlobalPad()
    HideMiniPadNames()
    HideMiniPadLiveZones()
    HideMiniPadTags()
    MiniPadVisible := false
}

; Puts the dot back on the pad from its selected source (no UIA read).
MoveDotToPad(force := false)
{
    global MiniPadVisible, DotGui, DotDiameter
    global LastDotX, LastDotY, LastDotVisible
    global MiniPadLastDotColor, MiniPadLastDotAppliedColor

    if (!MiniPadVisible || !DotGuiWindowExists()
        || (!force && !GetActiveNavWindowHwnd()))
        return
    GetMiniPadValues(&color, &water, &opacity)
    if (MiniStickyPadEmpty())
        return
    color := StrUpper(NormalizeHexColor(color))
    dot := GetMiniPadDot()
    if (!IsObject(dot))
        return
    ; same call as the Big dots: repainted and moved in place, never rebuilt
    try {
        UpdatePadDot(dot, {key: dot.key, color: color, dotColor: color, water: water, opacity: opacity})
        SyncMiniDotCache(dot)
    }
}

RaiseMiniPadDot()
{
    global DotGui, MiniPadVisible

    if (!MiniPadVisible)
        return
    RaiseMiniGlobalOverlays()           ; the square tags stay under both dots (Global dot raised right after them)
    if (!DotGuiWindowExists())
        return
    ; the dot window is recreated when the color changes: its Gui object can be stale
    try DllCall("SetWindowPos", "Ptr", DotGui.Hwnd, "Ptr", -1
        , "Int", 0, "Int", 0, "Int", 0, "Int", 0, "UInt", 0x13)
}

; Re-renders the pad when the brush color changes. Renders are spaced out (a color drag
; changes the color every few milliseconds): the last color is applied by a short timer.
; Colors the Mini pad is drawn with. Whole pad = the live color. Split pad: left half = the color before
; the change, right half = the live color (being edited). Active Sticky: the saved color, until it is
; validated with edit. No active Sticky (Global): the color when the change started, only while it changes.
GetMiniPadRenderColors(liveColor, &leftColor, &rightColor, &influenceColor := "", &paletteLayout := false)
{
    key := MiniShownStickyKey()
    leftColor := liveColor, rightColor := ""
    influenceColor := "", paletteLayout := false
    ; Exactly like a Big pad (BuildBigStickyEntries): only the stored data of the Sticky is drawn,
    ; never the live color of Rebelle (which may belong to Global).
    if (key != "" && HasStickyOrigin(key)) {
        paletteLayout := true
        drawn := PadRenderColors(GetStickyOriginColor(key)
            , GetPadResult(key), GetPadInfluence(key))
        leftColor := drawn.color
        rightColor := drawn.newColor
        influenceColor := drawn.influenceColor
    }
}

UpdateMiniPadColor(color, force := false)
{
    global MiniPadSurface, MiniPadVisible, MiniPadLastRender, MiniPadPendingColor, MiniPadTintColor
    global ActiveStickyKey

    ; The Sticky pad only takes the live color while its own Sticky is the active one. A color
    ; change made for Global (color panel, anodyne brush) never reaches it.
    key := MiniShownStickyKey()
    if (key = "") {
        MiniPadTintColor := ""
        return
    }
    if (ActiveStickyKey != key)
        color := ResolvePadDotColor(key)
    color := NormalizeHexColor(color)
    MiniPadTintColor := color
    if (!MiniPadVisible || !IsObject(MiniPadSurface)) {
        MiniPadPendingColor := ""
        SetTimer FlushMiniPadColor, 0
        return
    }
    GetMiniPadRenderColors(color, &leftColor, &rightColor, &influenceColor, &paletteLayout)
    if (MiniPadSurface.tint = leftColor && MiniPadSurface.newTint = rightColor
        && MiniPadSurface.HasOwnProp("influenceTint") && MiniPadSurface.influenceTint = influenceColor
        && MiniPadSurface.HasOwnProp("paletteLayout") && MiniPadSurface.paletteLayout = paletteLayout) {
        MiniPadPendingColor := ""
        return
    }
    if (!force && A_TickCount - MiniPadLastRender < 100) {
        MiniPadPendingColor := color
        SetTimer FlushMiniPadColor, -120
        return
    }
    MiniPadPendingColor := ""
    RenderXYPadSurface(MiniPadSurface, leftColor, rightColor, influenceColor, paletteLayout)
}

FlushMiniPadColor()
{
    global MiniPadPendingColor

    if (MiniPadPendingColor != "")
        UpdateMiniPadColor(MiniPadPendingColor, true)
}

; =====================================
; BIG PADS (surfaces, dots, overlays, command strip, hover tip)
; =====================================
DestroyStickyCmdStrip(strip, surface)
{
    if (IsObject(surface))
        DestroyPadSurface(surface)
    else if (IsObject(strip))
        try strip.Destroy()
}


UpdatePadColor(key, color)
{
    global BigStickyWindows, BigStickyDots
    global MiniGlobalPadVisible, MiniGlobalPadRect

    ; Big pad, or the Mini Sticky pad (served by the same functions)
    surface := IsMiniStickyPadKey(key) ? GetPadSurface(key)
        : (BigStickyWindows.Has(key) ? BigStickyWindows[key] : "")
    if IsObject(surface) {
        old := ""
        newColor := "", influenceColor := "", paletteLayout := false
        if (IsGlobalKey(key)) {
            old := GetGlobalColor(key)
            newColor := GetPadResult(key)
            influenceColor := GetPadInfluence(key)
            paletteLayout := true
        } else if HasStickyOrigin(key) {
            old := GetStickyOriginColor(key)
            newColor := GetPadResult(key)
            influenceColor := GetPadInfluence(key)
            paletteLayout := true
        }
        if !RenderPadSurface(surface, old, newColor, influenceColor, paletteLayout)
            return false
    }
    dot := IsMiniStickyPadKey(key) ? GetPadDot(key)
        : (BigStickyDots.Has(key) ? BigStickyDots[key] : "")
    if IsObject(dot) {
        shown := ResolvePadDotColor(key)
        applied := BlendColorWithWhite(shown, dot.opacity)
        PaintDotWindow(dot.gui.Hwnd, shown, applied)
        dot.color := shown
        dot.appliedColor := applied
        SyncMiniDotCache(dot)
    }
    if (key = MiniShownGlobalKey() && MiniGlobalPadVisible)
        ShowMiniGlobalPad(MiniGlobalPadRect.l, MiniGlobalPadRect.t)
    return true
}

CreateBigStickyDot(entry, x, y, size)
{
    applied := BlendColorWithWhite(entry.color, entry.opacity)
    parts := BuildDotWindow(entry.color, applied)
    dot := {gui: parts.gui, key: entry.key
        , x: x, y: y, size: size, color: entry.color, opacity: entry.opacity
        , appliedColor: applied}
    UpdatePadDot(dot, entry)
    return dot
}

UpdatePadDot(dot, entry)
{
    global OpacityMaxAtTop

    shown := (entry.HasOwnProp("dotColor") && entry.dotColor != "")
        ? entry.dotColor
        : ((entry.HasOwnProp("newColor") && entry.newColor != "") ? entry.newColor : entry.color)
    tintChanged := dot.color != shown
    applied := BlendColorWithWhite(shown, entry.opacity)
    if (tintChanged || dot.appliedColor != applied) {
        PaintDotWindow(dot.gui.Hwnd, shown, applied)     ; the dot is drawn per pixel: redraw it
        dot.color := shown
        dot.appliedColor := applied
    }
    dot.opacity := entry.opacity
    half := DotHalf()          ; half of the dot WINDOW (shadow room included), centered on the dot
    zoneSize := dot.size - 2
    pctX := PadWaterToPct(entry.water)
    pctY := PadOpacityToPct(entry.opacity, OpacityMaxAtTop)
    dot.centerX := dot.x + 1 + zoneSize * pctX / 100
    dot.centerY := dot.y + 1 + zoneSize * pctY / 100
    dot.gui.Move(Integer(dot.centerX - half), Integer(dot.centerY - half))
    dot.gui.Show("NoActivate")
}

RaiseBigStickyDots()
{
    global BigStickyDots
    for key, dot in BigStickyDots
        DllCall("SetWindowPos", "Ptr", dot.gui.Hwnd, "Ptr", -1
            , "Int", 0, "Int", 0, "Int", 0, "Int", 0, "UInt", 0x13)
}

GetBigStickyLabelWindow(id)
{
    global BigStickyLabelWindows, BigStickyZDirty

    if !BigStickyLabelWindows.Has(id) {
        BigStickyLabelWindows[id] := CreateLabelWindow(false)
        BigStickyZDirty := true
    }
    return BigStickyLabelWindows[id]
}

RaiseBigStickyLabelWindows()
{
    global BigStickyLabelWindows
    for id, lbl in BigStickyLabelWindows
        DllCall("SetWindowPos", "Ptr", lbl.Hwnd, "Ptr", -1
            , "Int", 0, "Int", 0, "Int", 0, "Int", 0, "UInt", 0x13)
}

RaiseBigStickyPadWindows()
{
    global BigStickyWindows
    for key, surface in BigStickyWindows
        DllCall("SetWindowPos", "Ptr", surface.hwnd, "Ptr", -1
            , "Int", 0, "Int", 0, "Int", 0, "Int", 0, "UInt", 0x13)
}

RaiseBigStickyLabelGui()
{
    global BigStickyLabelGui, BigStickyBadgeWindows

    if IsObject(BigStickyLabelGui)
        DllCall("SetWindowPos", "Ptr", BigStickyLabelGui.Hwnd, "Ptr", -1
            , "Int", 0, "Int", 0, "Int", 0, "Int", 0, "UInt", 0x13)
    for key, badge in BigStickyBadgeWindows          ; the badges sit on the pads (the dots are raised after)
        DllCall("SetWindowPos", "Ptr", badge.Hwnd, "Ptr", -1
            , "Int", 0, "Int", 0, "Int", 0, "Int", 0, "UInt", 0x13)
}

RaiseBigStickyOverlays()
{
    RaiseBigStickyLabelGui()
    RaiseBigStickyDots()
    RaiseMiniGlobalOverlays()
    RaiseMiniPadDot()
    RaisePadDragGuard()
}

; Mini: a press on the Global pad brings its surface above its dot and the square tags (same reason as
; the Big overlays above): they are raised again, tags first, dot on top.
RaiseMiniGlobalOverlays()
{
    global MiniGlobalPadDot, MiniGlobalPadVisible

    if (!MiniGlobalPadVisible)
        return
    RaiseMiniPadTags()
    if (IsObject(MiniGlobalPadDot))
        try DllCall("SetWindowPos", "Ptr", MiniGlobalPadDot.gui.Hwnd, "Ptr", -1
            , "Int", 0, "Int", 0, "Int", 0, "Int", 0, "UInt", 0x13)
}

ShowPadDragGuard(key)
{
    if IsObject(GetPadSurface(key))
        ShowCanvasGuard()
    else
        HidePadDragGuard()
}

; Transparent window over Rebelle: nothing reaches the canvas until HidePadDragGuard
ShowCanvasGuard()
{
    global PadDragGuards

    HidePadDragGuard()

    appHwnd := GetMainNavWindowHwnd()
    if !appHwnd
        appHwnd := GetNavWindowHwnd()
    if !appHwnd
        throw Error("Could not locate Rebelle to protect the Big Sticky drag.")

    WinGetPos(&x, &y, &width, &height, "ahk_id " . appHwnd)
    if (width <= 0 || height <= 0)
        throw Error("Could not read Rebelle's bounds for the Big Sticky drag guard.")

    guard := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x00080000 +E0x08000000")
    guard.BackColor := "000000"
    WinSetTransparent(1, guard.Hwnd)
    guard.Show(Format("NoActivate x{} y{} w{} h{}", x, y, width, height))
    PadDragGuards.Push(guard)
    RaisePadDragGuard()
}

RaisePadDragGuard()
{
    global PadDragGuards

    for guard in PadDragGuards
        DllCall("SetWindowPos", "Ptr", guard.Hwnd, "Ptr", -1
            , "Int", 0, "Int", 0, "Int", 0, "Int", 0, "UInt", 0x13)
}

HidePadDragGuard()
{
    global PadDragGuards

    for guard in PadDragGuards {
        guard.Hide()
        guard.Destroy()
    }
    PadDragGuards := []
}

; The command strip drawn from cmd-sticky-mini.svg (layered window with alpha), or "" when the
; SVG is missing or unusable: the caller then falls back to the PNG strip.
CreateStickyCmdStrip(x, y)
{
    global CmdStripSvgFile
    static warned := false, warnedAlt := false

    if !FileExist(CmdStripSvgFile)
        return ""
    try {
        strip := CreateCmdStripSurface(x, y, UiStripW(), UiStripH())
        if (strip.altError != "" && !warnedAlt) {
            warnedAlt := true
            ShowOSD("cmd-sticky-mini-alt.svg ignored:`n" . strip.altError, 4500)
        }
        return strip
    } catch as err {
        if (!warned) {
            warned := true
            ShowOSD("Command strip SVG unavailable (the PNG is used):`n" . err.Message, 4500)
        }
        return ""
    }
}

; Redraws the visible command strips after a state change.
RefreshStickyCmdStrips()
{
    global BigStickyCommandSurface, MiniPadCmdSurface

    zones := GetStickyCmdAltZones()
    for surface in [BigStickyCommandSurface, MiniPadCmdSurface] {
        if (IsObject(surface) && ComposeCmdStripSurface(surface, zones))
            PushCmdStripSurface(surface)
    }
}

ShowBigStickyCommand()
{
    global BigStickyCommandGui, BigStickyCommandHwnd, BigStickyCommandSurface, BigStickyPositions
    global BigStickyX, BigStickyY
    firstGlobal := GetGlobalKeys()[1]               ; the strip sits against the first Global
    if !BigStickyPositions.Has(firstGlobal)
        return
    pos := BigStickyPositions[firstGlobal]
    x := BigStickyX + pos.x - UiStripW() - UiStripGap()
    y := BigStickyY + pos.y - 1
    if !IsObject(BigStickyCommandGui) {
        strip := CreateStickyCmdStrip(x, y)
        if (IsObject(strip)) {
            BigStickyCommandSurface := strip
            BigStickyCommandGui := strip.gui
            BigStickyCommandHwnd := strip.hwnd
        } else {
            path := A_ScriptDir . "\img\cmd-sticky-mini.png"
            if !FileExist(path)
                return
            panel := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x08000000")
            panel.MarginX := 0, panel.MarginY := 0
            pic := panel.Add("Picture", Format("x0 y0 w{} h{}", UiStripW(), UiStripH()), path)
            BigStickyCommandGui := panel
            BigStickyCommandHwnd := pic.Hwnd
        }
    }
    if (IsObject(BigStickyCommandSurface)) {
        BigStickyCommandSurface.x := x
        BigStickyCommandSurface.y := y
        ComposeCmdStripSurface(BigStickyCommandSurface, GetStickyCmdAltZones())
        PushCmdStripSurface(BigStickyCommandSurface)
        BigStickyCommandGui.Show("NoActivate")
    } else {
        BigStickyCommandGui.Show(Format("NoActivate x{} y{} w{} h{}", x, y, UiStripW(), UiStripH()))
    }
}

; The Global / the Sticky shown by the two Mini pads: display, position and clicks read these.
; Selection, sync, saving and Rebelle read LastGlobalKey / LastStickyKey (the pads in use) instead.
; While a tile is hovered, its pad takes the place of the one in use (MiniPadPreviewKey).
MiniShownGlobalKey()
{
    global LastGlobalKey, MiniPadPreviewKey
    return IsGlobalKey(MiniPadPreviewKey) ? MiniPadPreviewKey : LastGlobalKey
}

MiniShownStickyKey()
{
    global LastStickyKey, MiniPadPreviewKey
    return (HasStickyOrigin(MiniPadPreviewKey) && HasStickyValues(MiniPadPreviewKey))
        ? MiniPadPreviewKey : LastStickyKey
}

; Shows the pad of a tile without selecting it; "" = the pads in use. Redrawn only when a shown pad changes.
ShowMiniPadPreview(key)
{
    global MiniPadPreviewKey, StickyDisplayMode, MiniPadVisible, LastDotSyncKey

    if (key = MiniPadPreviewKey)
        return
    shownBefore := MiniShownGlobalKey() . "|" . MiniShownStickyKey()
    MiniPadPreviewKey := key
    if (StickyDisplayMode = "Big" || !MiniPadVisible)
        return
    if (MiniShownGlobalKey() . "|" . MiniShownStickyKey() = shownBefore)
        return
    LastDotSyncKey := ""
    RefreshPads()
    MoveDotToPad(true)
}

; Pad surface / dot of a key: the Mini Global pad when Mini mode is on and the key is Global,
; otherwise the Big one. Lets the Big gestures (drag, pipette, mix) serve both pads.
GetPadSurface(key)
{
    global BigStickyWindows, StickyDisplayMode
    global MiniGlobalPadSurface, MiniGlobalPadVisible
    global MiniPadSurface, MiniPadVisible

    if (key = MiniShownGlobalKey() && StickyDisplayMode != "Big")
        return (MiniGlobalPadVisible && IsObject(MiniGlobalPadSurface)) ? MiniGlobalPadSurface : ""
    if (IsMiniStickyPadKey(key))
        return (MiniPadVisible && IsObject(MiniPadSurface)) ? MiniPadSurface : ""
    ; Mini: the Big windows may still exist, hidden; a pad that is not shown has no surface
    return (StickyDisplayMode = "Big" && BigStickyWindows.Has(key)) ? BigStickyWindows[key] : ""
}

; The Mini Sticky pad dot is the single DotGui window; this object lets the Big gestures drive it like a Big dot
; (UpdatePadDot repaints and moves it in place, the window is not rebuilt).
GetMiniPadDot()
{
    global DotGui, MiniPadVisible, MiniPadRect, MiniPadSize
    global LastDotX, LastDotY, MiniPadLastDotColor, MiniPadLastDotAppliedColor
    static dot := ""

    if (!MiniPadVisible || !DotGuiWindowExists())
        return ""
    if (!IsObject(dot) || dot.gui != DotGui)
        dot := {gui: DotGui, key: "", x: 0, y: 0, size: MiniPadSize, color: "", opacity: 0
            , appliedColor: "", centerX: 0, centerY: 0, mini: true}
    dot.key := MiniShownStickyKey()
    dot.x := MiniPadRect.l, dot.y := MiniPadRect.t, dot.size := MiniPadSize
    dot.color := MiniPadLastDotColor, dot.appliedColor := MiniPadLastDotAppliedColor
    dot.centerX := LastDotX, dot.centerY := LastDotY
    GetMiniPadValues(&padColor, &padWater, &padOpacity)
    dot.opacity := padOpacity
    return dot
}

; After a Big dot update: the Mini dot's color cache and position follow what was painted.
SyncMiniDotCache(dot)
{
    global MiniPadLastDotColor, MiniPadLastDotAppliedColor, LastDotX, LastDotY, LastDotVisible

    if (!IsObject(dot) || !dot.HasOwnProp("mini"))
        return
    MiniPadLastDotColor := dot.color
    MiniPadLastDotAppliedColor := dot.appliedColor
    LastDotX := dot.centerX, LastDotY := dot.centerY
    LastDotVisible := true
}

GetPadDot(key)
{
    global BigStickyDots, StickyDisplayMode
    global MiniGlobalPadDot, MiniGlobalPadVisible

    if (key = MiniShownGlobalKey() && StickyDisplayMode != "Big")
        return (MiniGlobalPadVisible && IsObject(MiniGlobalPadDot)) ? MiniGlobalPadDot : ""
    if (IsMiniStickyPadKey(key))
        return GetMiniPadDot()
    return (StickyDisplayMode = "Big" && BigStickyDots.Has(key)) ? BigStickyDots[key] : ""      ; see GetPadSurface
}

ShowPadHoverTip()
{
    global PadHoverAction, PadHoverActionTipVisible
    global PadHoverTipGui, PadHoverTipLabel

    if (PadHoverAction = "" || GetKeyState("LButton", "P"))
        return
    panel := GetCommandStripUnderMouse(&my, &panelY)
    if (!IsObject(panel))
        return
    if (GetCommandStripAction(GetCommandStripLocalX(panel), my - panelY) != PadHoverAction)
        return
    labels := Map("globalAdd", "New Global pad", "stickyAdd", "New Sticky brush pad", "stickyEdit", "Edit selected pad"
        , "stickyDelete", "Delete selected pad", "stickySpread", "Non-Sticky gets sticky color")
    if !IsObject(PadHoverTipGui) {
        tip := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x20")
        tip.BackColor := "FFFBEA"
        tip.MarginX := 6, tip.MarginY := 5
        tip.SetFont("s9 Norm c202020", "Segoe UI")
        PadHoverTipLabel := tip.Add("Text", "w150 h20", "")
        PadHoverTipGui := tip
    }
    PadHoverTipLabel.Text := labels[PadHoverAction]
    PositionPadHoverTip(panel)
    PadHoverActionTipVisible := true
}

; Anchored to the command strip it describes (Big or Mini), on its left when there is room.
PositionPadHoverTip(panel)
{
    global PadHoverAction, PadHoverTipGui

    if (!IsObject(panel) || !IsObject(PadHoverTipGui) || PadHoverAction = "")
        return
    WinGetPos(&panelX, &panelY, &panelW,, "ahk_id " . panel.Hwnd)
    stripM := CmdStripMargin(panel.Hwnd)
    panelX += stripM, panelY += stripM, panelW -= 2 * stripM
    tipW := 162, tipH := 30
    mon := GetStickyTileMonitor(panel.Hwnd)
    x := panelX - tipW - 4
    if (x < mon.l + 4)
        x := panelX + panelW + 4      ; no room on the left: show it on the right of the strip
    y := Max(mon.t + 4, Min(panelY + UiStripCenterY(PadHoverAction) - tipH // 2, mon.b - tipH - 4))
    PadHoverTipGui.Show(Format("NoActivate x{} y{} w{} h{}", x, y, tipW, tipH))
}

HidePadHoverTip()
{
    global PadHoverTipGui, PadHoverActionTipVisible
    if IsObject(PadHoverTipGui)
        try PadHoverTipGui.Hide()
    PadHoverActionTipVisible := false
}

; =====================================
; BIG GROUP (entries, layout, labels, tiles, show / hide)
; =====================================
RefreshBigStickyGroup()
{
    static refreshInProgress := false
    if refreshInProgress
        return
    refreshInProgress := true
    try {
        RefreshBigStickyGroupCore()
    } finally {
        refreshInProgress := false
    }
}

RefreshBigStickyGroupCore()
{
    global BigStickyX, BigStickyY
    global BigStickyAnchorMon, BigStickySavedRelX, BigStickySavedRelY

    centerOnFirstShow := false
    refHwnd := GetNavWindowHwnd()
    if (!refHwnd)
        refHwnd := GetMainNavWindowHwnd()
    if (!refHwnd) {
        HideBigStickyGroup()
        return
    }
    try {
        mon := GetStickyTileMonitor(refHwnd)
    } catch {
        HideBigStickyGroup()
        return
    }
    if (!IsObject(BigStickyAnchorMon)) {
        BigStickyAnchorMon := mon
        if (IsNumber(BigStickySavedRelX) && IsNumber(BigStickySavedRelY)) {
            BigStickyX := mon.l + BigStickySavedRelX
            BigStickyY := mon.t + BigStickySavedRelY
            BigStickySavedRelX := "", BigStickySavedRelY := ""
        } else {
            centerOnFirstShow := true
            BigStickyX := mon.l
            BigStickyY := mon.t
        }
    } else if (mon.idx != BigStickyAnchorMon.idx || mon.l != BigStickyAnchorMon.l
        || mon.t != BigStickyAnchorMon.t || mon.r != BigStickyAnchorMon.r || mon.b != BigStickyAnchorMon.b) {
        BigStickyAnchorMon := mon
        BigStickyX := Max(mon.l, Min(BigStickyX, mon.r - UiStripH()))
        BigStickyY := Max(mon.t, Min(BigStickyY, mon.b - UiStripH()))
    }

    if (!centerOnFirstShow) {
        BigStickyX := Max(mon.l, Min(BigStickyX, mon.r - UiBigBlockW()))
        BigStickyY := Max(mon.t, Min(BigStickyY, mon.b - UiBigBlockH()))
    }

    entriesData := BuildBigStickyEntries()
    layoutData := CalculateBigStickyLayout(entriesData, mon, centerOnFirstShow)
    EnsureBigStickyLabelGui()
    RemoveObsoleteBigStickyWindows(entriesData.entries)
    UpdateBigStickyLabels(layoutData)
    UpdateBigStickyTiles(entriesData.entries, layoutData)
    FinishBigStickyGroup(layoutData.groupW, layoutData.groupH)
}

BuildBigStickyEntries()
{
    global LastGlobalKey

    entries := []
    for globalKey in GetGlobalKeys() {       ; every Global, in order (G1, G2...)
        values := GetGlobalValues(globalKey)
        entries.Push({key: globalKey, color: values.color, category: "Global"
            , name: "Global color", label: "", brushKey: "", water: values.water
            , opacity: values.opacity, isGlobal: true, brushName: ""})
    }
    presetOrdinals := Map()
    for key in GetStickyKeys() {
        color := GetStickyOriginColor(key)
        info := GetStickyInfo(key)
        category := GetStickyPickerCategoryLabel(info.category)
        brushKey := info.HasOwnProp("brushKey") ? info.brushKey : key
        ordinal := presetOrdinals.Has(brushKey) ? presetOrdinals[brushKey] + 1 : 1
        presetOrdinals[brushKey] := ordinal
        values := GetPadValues(key)
        entries.Push({key: key, color: color, category: category, name: info.name
            , label: String(ordinal), brushKey: brushKey, water: values.water
            , opacity: values.opacity, isGlobal: false
            , brushName: ordinal = 1 ? (info.fullName != "" ? info.fullName : info.name) : ""})
    }

    for entry in entries {                   ; same drawing rule for Global and Sticky, Mini and Big
        drawn := PadRenderColors(entry.color, GetPadResult(entry.key), GetPadInfluence(entry.key))
        entry.color := drawn.color
        entry.newColor := drawn.newColor
        entry.influenceColor := drawn.influenceColor
        entry.paletteLayout := true
        entry.dotColor := ResolvePadDotColor(entry.key)
        if (entry.dotColor != "")
            entry.dotColor := NormalizeHexColor(entry.dotColor)
    }

    ; Same category order as Mini (PadLayout.ahk), then each category regrouped by brush
    grouped := PadCategoryGroups(entries)
    return {entries: entries, groups: PadGroupByBrush(grouped.groups), categories: grouped.categories}
}

CalculateBigStickyLayout(entriesData, mon, centerOnFirstShow)
{
    global BigStickyLayout, BigStickyX, BigStickyY, LiveZoneEnabled

    tileSize := UiPadSize(), tileGap := UiBigGap(), labelH := UiBigLabelH(), nameH := UiBigNameH()
    liveH := LiveZoneEnabled ? UiLiveZoneH() : 0      ; the live zone under each pad (option Live zone)
    stripW := UiStripW() + UiStripGap()               ; room for the command strip + its gap
    layout := BigStickyLayout
    buildAt := (px, py) => BuildBigStickyPositions(entriesData.groups, entriesData.categories, layout, px, py
        , mon, tileSize, tileGap, labelH, nameH, liveH, stripW)
    sizes := {tileSize: tileSize, tileGap: tileGap, nameH: nameH, liveH: liveH, blockW: UiBigBlockW()}
    placed := PlaceBigGroup(layout, BigStickyX, BigStickyY, mon, sizes, GetGlobalKeys(), centerOnFirstShow, buildAt)
    BigStickyX := placed.x, BigStickyY := placed.y
    layoutData := placed.layoutData
    layoutData.tileSize := tileSize
    layoutData.nameH := nameH
    layoutData.groupW := placed.groupW
    layoutData.groupH := placed.groupH
    return layoutData
}

EnsureBigStickyLabelGui()
{
    global BigStickyLabelGui
    if IsObject(BigStickyLabelGui)
        return
    BigStickyLabelGui := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x00080000 +E0x08000000")
    BigStickyLabelGui.MarginX := 0, BigStickyLabelGui.MarginY := 0
    BigStickyLabelGui.BackColor := "FF00FF"
    BigStickyLabelGui.SetFont(Format("s{} Bold", UiFont(9)), "Segoe UI")
    WinSetTransColor("FF00FF", BigStickyLabelGui.Hwnd)
}

RemoveObsoleteBigStickyWindows(entries)
{
    global BigStickyWindows, PadHwndKeys, BigStickyDots, BigStickyPositions

    wantedKeys := Map()
    for entry in entries
        wantedKeys[entry.key] := true
    removedKeys := []
    for key, surface in BigStickyWindows {
        if !wantedKeys.Has(key)
            removedKeys.Push(key)
    }
    for key in removedKeys {
        surface := BigStickyWindows[key]
        if PadHwndKeys.Has(surface.hwnd)
            PadHwndKeys.Delete(surface.hwnd)
        DestroyPadSurface(surface)
        BigStickyWindows.Delete(key)
        if BigStickyDots.Has(key) {
            dot := BigStickyDots[key]
            dotHwnd := dot.gui.Hwnd
            try dot.gui.Hide()
            try dot.gui.Destroy()
            if DllCall("user32\IsWindow", "Ptr", dotHwnd, "Int")
                DllCall("user32\DestroyWindow", "Ptr", dotHwnd, "Int")
            BigStickyDots.Delete(key)
        }
        if BigStickyPositions.Has(key)
            BigStickyPositions.Delete(key)
    }
}

UpdateBigStickyLabels(layoutData)
{
    global BigStickyX, BigStickyY, BigStickyLabelWindows, PadLabelKeys, BigStickyLiveZones

    activeLabels := Map()
    for position in layoutData.labels {
        id := "cat|" . position.text
        activeLabels[id] := true
        lbl := GetBigStickyLabelWindow(id)
        logoFile := GetCategoryLogoFile(position.text)
        if (logoFile = "" || !ShowLogoWindow(lbl, BigStickyX + position.x, BigStickyY + position.y
            , position.w, position.h, logoFile))
            ShowLabelWindow(lbl, BigStickyX + position.x, BigStickyY + position.y, position.w, position.h
                , GetStickyCategoryInitial(position.text), true, true)
        PadLabelKeys[lbl.Hwnd] := position.key
    }
    for position in layoutData.names {
        id := "name|" . position.key
        activeLabels[id] := true
        lbl := GetBigStickyLabelWindow(id)
        ShowLabelWindow(lbl, BigStickyX + position.x, BigStickyY + position.y
            , layoutData.tileSize, layoutData.nameH, position.text)
        PadLabelKeys[lbl.Hwnd] := position.key
    }
    ; Live zones (option Live zone): glued under each pad, filled with its live color (rule: PadClickZone).
    ; Kept out of PadLabelKeys: a click on a live zone is not a click on the pad's name.
    if (layoutData.liveH > 0) {
        for key, pos in layoutData.tiles {
            id := "live|" . key
            activeLabels[id] := true
            lbl := GetBigStickyLabelWindow(id)
            zone := {key: key, gui: lbl, x: BigStickyX + pos.x, y: BigStickyY + pos.y + layoutData.tileSize
                , w: layoutData.tileSize, h: layoutData.liveH}
            BigStickyLiveZones[lbl.Hwnd] := zone
            ShowPadLiveZone(lbl, zone.x, zone.y, zone.w, zone.h, GetPadLiveZoneColor(key))
        }
    }
    unusedLabels := []
    for id, lbl in BigStickyLabelWindows {
        if !activeLabels.Has(id)
            unusedLabels.Push(id)
    }
    for id in unusedLabels {
        lbl := BigStickyLabelWindows[id]
        if PadLabelKeys.Has(lbl.Hwnd)
            PadLabelKeys.Delete(lbl.Hwnd)
        if BigStickyLiveZones.Has(lbl.Hwnd)
            BigStickyLiveZones.Delete(lbl.Hwnd)
        DestroyLabelWindow(lbl)
        BigStickyLabelWindows.Delete(id)
    }
}

UpdateBigStickyTiles(entries, layoutData)
{
    global BigStickyWindows, PadHwndKeys, BigStickyDots, BigStickyPositions
    global BigStickyBadgeWindows, PadLabelKeys, BigStickyLabelGui
    global BigStickyX, BigStickyY, ActiveStickyKey, BigStickyZDirty, GlobalTileSelected

    activeOrdinals := Map()
    for entry in entries {
        pos := layoutData.tiles[entry.key]
        if !BigStickyWindows.Has(entry.key) {
            surface := CreatePadSurface(entry.key, entry.color, BigStickyX + pos.x
                , BigStickyY + pos.y, layoutData.tileSize)
            BigStickyWindows[entry.key] := surface
            PadHwndKeys[surface.hwnd] := entry.key
        } else {
            surface := BigStickyWindows[entry.key]
        }
        surface.x := BigStickyX + pos.x, surface.y := BigStickyY + pos.y
        if ((surface.tint != entry.color || surface.newTint != entry.newColor
            || !surface.HasOwnProp("influenceTint") || surface.influenceTint != entry.influenceColor
            || !surface.HasOwnProp("paletteLayout") || surface.paletteLayout != entry.paletteLayout
            || surface.bg != GetStickyBackground())
        && !RenderPadSurface(surface, entry.color, entry.newColor
            , entry.influenceColor, entry.paletteLayout))
            throw Error("Could not update Big Sticky color surface.")
        surface.gui.Move(surface.x - surface.margin, surface.y - surface.margin)
        surface.gui.Show("NoActivate")

        if !BigStickyDots.Has(entry.key)
            BigStickyDots[entry.key] := CreateBigStickyDot(entry, surface.x, surface.y, layoutData.tileSize)
        dot := BigStickyDots[entry.key]
        dot.x := surface.x, dot.y := surface.y
        UpdatePadDot(dot, entry)
        BigStickyPositions[entry.key] := pos

        ordinalText := entry.isGlobal ? "G" . GetGlobalOrdinal(entry.key) : entry.label      ; Global: the letter G in the same square
        if (ordinalText != "") {
            activeOrdinals[entry.key] := true
            if !BigStickyBadgeWindows.Has(entry.key)
                BigStickyBadgeWindows[entry.key] := CreateLabelWindow()      ; clickable: served by the Big gestures
            badge := BigStickyBadgeWindows[entry.key]
            ShowBadgeWindow(badge, BigStickyX + pos.x + UiS(4), BigStickyY + pos.y + UiS(3), ordinalText
                , entry.isGlobal ? GetGlobalBadgeState(entry.key) : GetStickyBadgeState(entry.key))
            PadLabelKeys[badge.Hwnd] := entry.key
        }
    }
    for key, badge in BigStickyBadgeWindows {
        if !activeOrdinals.Has(key) {
            try badge.Hide()
            if PadLabelKeys.Has(badge.Hwnd)
                PadLabelKeys.Delete(badge.Hwnd)
        }
    }
    if (BigStickyZDirty) {
        BigStickyZDirty := false
        RaiseBigStickyLabelWindows()
        RaiseBigStickyPadWindows()
    }
}

FinishBigStickyGroup(groupW, groupH)
{
    global BigStickyLabelGui, BigStickyX, BigStickyY

    ShowBigStickyCommand()
    RaiseBigStickyDots()
    if IsObject(BigStickyLabelGui) {
        if DllCall("user32\IsWindowVisible", "Ptr", BigStickyLabelGui.Hwnd, "Int")
            BigStickyLabelGui.Move(BigStickyX, BigStickyY, groupW, groupH)
        else
            BigStickyLabelGui.Show(Format("NoActivate x{} y{} w{} h{}", BigStickyX, BigStickyY, groupW, groupH))
    }
    RaiseBigStickyLabelGui()
    RaiseBigStickyDots()
}


HideBigStickyGroup()
{
    global MiniTilePadGesture
    global BigStickyWindows, BigStickyDots, BigStickyLabelGui, BigStickyCommandGui, BigStickyLabelWindows
    global BigStickyBadgeWindows
    global PadHoverTipVisible, BigStickyZDirty, PadHoverActionTipVisible, PadHoverKey, PadHoverAction
    global MiniPadVisible
    if (IsPadGestureActive())
        return          ; never hide the pads (or destroy the drag guard) while one is being dragged
    if (!IsObject(MiniTilePadGesture))      ; a pressed Mini tile keeps the guard shown at the press
        HidePadDragGuard()
    ; Mini mode refreshes call this every few hundred ms: while the Mini pad is shown, the shared
    ; command tooltip belongs to the Mini strip and must not be reset here.
    if (!MiniPadVisible) {
        SetTimer TrackPadHover, 0
        SetTimer ShowPadHoverTip, 0
        if (PadHoverTipVisible || PadHoverActionTipVisible)
            HidePadHoverTip()
        PadHoverTipVisible := false, PadHoverActionTipVisible := false
        PadHoverKey := "", PadHoverAction := ""
    }
    for key, surface in BigStickyWindows
        try surface.gui.Hide()
    for key, dot in BigStickyDots
        try dot.gui.Hide()
    for id, lbl in BigStickyLabelWindows
        try lbl.Hide()
    for key, badge in BigStickyBadgeWindows
        try badge.Hide()
    BigStickyZDirty := true
    if IsObject(BigStickyLabelGui)
        try BigStickyLabelGui.Hide()
    if IsObject(BigStickyCommandGui)
        try BigStickyCommandGui.Hide()
}

; =====================================
; MINI PALETTE (tiles, category / name labels, underline, monitor)
; =====================================
RefreshPads()
{
    global StickyDisplayMode
    global StickyTileX, StickyTileY, StickyTileAnchorMon, StickyTileSavedRelX, StickyTileSavedRelY

    ; Every change of the selected Sticky / Global / brush ends here: refresh the strip buttons' state
    ; (nothing is redrawn unless a button actually changed).
    RefreshStickyCmdStrips()

    centerOnFirstShow := false
    if (StickyDisplayMode = "Big") {
        DestroyStickyTileGui()
        RefreshBigStickyGroup()
        return
    }
    HideBigStickyGroup()

    entryData := BuildMiniStickyEntries()
    entries := entryData.entries
    signature := entryData.signature

    ; (no early exit when there is no Sticky: the pads must stay available for Global)

    ; Anchored on the Rebelle window (like Big).
    refHwnd := GetNavWindowHwnd()
    if (!refHwnd) {
        HideStickyTileGui()
        return
    }

    try {
        mon := GetStickyTileMonitor(refHwnd)
    } catch {
        HideStickyTileGui()
        return
    }

    if (!IsObject(StickyTileAnchorMon)) {
        StickyTileAnchorMon := mon
        if (IsNumber(StickyTileSavedRelX) && IsNumber(StickyTileSavedRelY)) {
            StickyTileX := mon.l + StickyTileSavedRelX
            StickyTileY := mon.t + StickyTileSavedRelY
            StickyTileSavedRelX := ""
            StickyTileSavedRelY := ""
        } else {
            centerOnFirstShow := true
            StickyTileX := mon.l
            StickyTileY := mon.t
        }
    } else if (mon.idx != StickyTileAnchorMon.idx || mon.l != StickyTileAnchorMon.l
        || mon.t != StickyTileAnchorMon.t || mon.r != StickyTileAnchorMon.r
        || mon.b != StickyTileAnchorMon.b) {
        relativeX := StickyTileX - StickyTileAnchorMon.l
        relativeY := StickyTileY - StickyTileAnchorMon.t
        StickyTileAnchorMon := mon
        StickyTileX := mon.l + relativeX
        StickyTileY := mon.t + relativeY
    }

    layoutData := CalculateMiniStickyLayout(entries, signature, mon, centerOnFirstShow)
    RenderMiniStickyPalette(entries, layoutData)
}

BuildMiniStickyEntries()
{
    global LastGlobalKey
    global MiniStickyOrdinals

    MiniStickyOrdinals := Map()
    entries := []
    signature := "mini|"      ; never empty: the palette and its pads stay up even with no Sticky
    presetOrdinals := Map()
    for globalKey in GetGlobalKeys() {       ; the Globals are tiles too, in the "Global" group (first), numbered by position
        ordinal := GetGlobalOrdinal(globalKey)
        globalColor := StrUpper(NormalizeHexColor(GetGlobalColor(globalKey)))
        MiniStickyOrdinals[globalKey] := ordinal
        entries.Push({key: globalKey, color: globalColor, category: "Global", brushKey: ""
            , label: String(ordinal), brushName: ordinal = 1 ? "Global" : ""})
        signature .= StrLen(globalKey) . ":" . globalKey . "::" . globalColor . ":Global:" . (ordinal = 1 ? "Global" : "") . "|"
    }
    for key in GetStickyKeys() {
        color := GetStickyOriginColor(key)
        info := GetStickyInfo(key)
        category := GetStickyPickerCategoryLabel(info.category)
        brushKey := info.HasOwnProp("brushKey") ? info.brushKey : key
        ordinal := presetOrdinals.Has(brushKey) ? presetOrdinals[brushKey] + 1 : 1
        presetOrdinals[brushKey] := ordinal
        MiniStickyOrdinals[key] := ordinal
        brushName := ordinal = 1 ? (info.name != "" ? info.name : (info.HasOwnProp("fullName") ? info.fullName : "")) : ""
        entries.Push({key: key, color: color, category: category, brushKey: brushKey
            , label: String(ordinal), brushName: brushName})
        signature .= StrLen(key) . ":" . key . ":" . brushKey . ":" . color . ":" . category . ":" . brushName . "|"
    }
    return {entries: entries, signature: signature}
}

CalculateMiniStickyLayout(entries, signature, mon, centerOnFirstShow)
{
    global MiniStickyLayout, StickyTileX, StickyTileY, MiniPadSize, LiveZoneEnabled
    global CategoryLogoHeight, CategoryLogoWidthMini, CategoryLogoGapMini

    ; Sizes and category data are read here; the positions come from MiniLayoutPositions (PadLayout.ahk).
    ui := UiMini()
    logoH := UiS(CategoryLogoHeight), logoW := UiS(CategoryLogoWidthMini), logoGap := UiS(CategoryLogoGapMini)
    grouped := PadCategoryGroups(entries)
    cats := Map()
    for category in grouped.categories {
        style := GetStickyTileCategoryStyle(category)
        ; Global: no logo and no category label, only the name above its tiles (like a sticky's brush name)
        cats[category] := {style: style
            , labelW: (category = "Global") ? 0 : MeasureStickyCategoryLabelWidth(style.text)
            , logoFile: (category = "Global") ? "" : GetCategoryLogoFile(category)}
        signature .= "|MiniLogo:" . category . ":" . cats[category].logoFile
    }
    signature .= "|MiniLogoHeight:" . logoH
    signature .= "|MiniLogoWidth:" . logoW . "|MiniLogoGap:" . logoGap
    layout := (MiniStickyLayout = "Vertical") ? "Vertical" : "Horizontal"
    signature .= "|Layout:" . layout . "|Cluster"

    ; Water/opacity pad block (command strip + pads): left of the palette in
    ; Horizontal layout, above it in Vertical layout.
    padBlockW := UiStripW() + UiStripGap() + MiniPadSize                       ; strip + Global pad
    if (HasStickyPads())
        padBlockW += MiniGlobalPadGap() + MiniPadSize                          ; + Sticky pad (first Sticky added)
    padBlockH := UiBigNameH() + MiniPadSize + 2   ; name band + pads
    if (LiveZoneEnabled)
        padBlockH += UiLiveZoneH()                ; + the live zones under the pads
    signature .= LiveZoneEnabled ? "|Live" : ""
    signature .= "|Pad:" . MiniPadSize . (HasStickyPads() ? "|StickyPad" : "")

    sizes := {ui: ui, layout: layout, maxWidth: mon.r - mon.l, monH: mon.b - mon.t
        , logoW: logoW, logoH: logoH, logoGap: logoGap, rowStep: Max(ui.clusterH, logoH) + UiS(6)
        , padBlockW: padBlockW, padBlockH: padBlockH}
    pos := MiniLayoutPositions(grouped.categories, grouped.groups, cats, sizes)

    place := PadPlacePalette(mon, StickyTileX, StickyTileY, pos.paletteW, pos.paletteH, centerOnFirstShow)
    StickyTileX := place.x, StickyTileY := place.y

    return {signature: signature, ui: ui, tileSize: ui.tile
        , tilePositions: pos.tilePositions, labelPositions: pos.labelPositions, namePositions: pos.namePositions
        , paletteW: pos.paletteW, paletteH: pos.paletteH, nameH: ui.nameH, padShiftX: pos.padShiftX}
}

RenderMiniStickyPalette(entries, layoutData)
{
    global StickyTileGui, StickyTileControls, StickyLabelControls, StickyTileSignature
    global CategoryLogoTopPercentMini, StickyNameBackgroundGuis
    global StickyTileX, StickyTileY, StickyTilePositions
    global StickyUnderlineTop, StickyUnderlineBottom, StickyUnderlineShownKey

    ui := layoutData.ui
    tileSize := layoutData.tileSize
    tilePositions := layoutData.tilePositions
    labelPositions := layoutData.labelPositions
    namePositions := layoutData.namePositions
    paletteW := layoutData.paletteW
    paletteH := layoutData.paletteH
    nameH := layoutData.nameH
    signature := layoutData.signature
    padShiftX := layoutData.padShiftX

    if (!IsObject(StickyTileGui) || signature != StickyTileSignature) {
        if (IsObject(StickyTileGui)) {
            try StickyTileGui.Destroy()
        }
        StickyTileControls := Map()
        StickyLabelControls := Map()
        StickyTilePositions := Map()
        palette := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x08000000")
        transparentColor := GetStickyTileTransparentColor(entries)
        palette.BackColor := transparentColor
        palette.SetFont(Format("s{} Bold", UiFont(9)), "Segoe UI")
        ; (category and brush-name labels are windows of their own, not controls: see the label windows below)
        for position in tilePositions {
            entry := position.entry
            tileText := entry.HasOwnProp("label") ? entry.label : ""
            tile := palette.Add("Text", Format("x{} y{} w{} h{} Center +0x200 +0x100 cFFFFFF Background{}"
                , position.x, position.y, tileSize, tileSize, entry.color), tileText)
            StickyTileControls[tile.Hwnd] := entry.key
            StickyTilePositions[entry.key] := {x: position.x, y: position.y
                , indicatorAboveName: position.indicatorAboveName}
        }
        StickyUnderlineTop := palette.Add("Text", Format("x0 y0 w{} h{} BackgroundFFFFFF Hidden", tileSize, ui.underlineH))
        StickyUnderlineBottom := palette.Add("Text", Format("x0 y0 w{} h{} Background454545 Hidden", tileSize, ui.underlineH))
        StickyUnderlineShownKey := ""
        WinSetTransColor(transparentColor, palette.Hwnd)
        StickyTileGui := palette
        StickyTileSignature := signature
    }

    ; Category logos or fallback capsules, and brush-name capsules, are separate label windows.
    wantedNameBackgrounds := Map()
    for index, label in labelPositions {
        id := "cat|" . index
        wantedNameBackgrounds[id] := true
        labelGui := GetStickyLabelWindow(id)
        shownLogo := label.logoFile != "" && ShowLogoWindow(labelGui
            , StickyTileX + label.x, StickyTileY + label.y, label.w, label.h
            , label.logoFile, CategoryLogoTopPercentMini)
        if (!shownLogo)
            ShowLabelWindow(labelGui, StickyTileX + label.x, StickyTileY + label.y, label.w, ui.titleH
                , label.text, false, true)
        StickyLabelControls[labelGui.Hwnd] := true
    }
    for nm in namePositions {
        id := "name|" . nm.key
        wantedNameBackgrounds[id] := true
        labelGui := GetStickyLabelWindow(id)
        ShowLabelWindow(labelGui, StickyTileX + nm.x, StickyTileY + nm.y, nm.w, nameH, nm.text)
        StickyLabelControls[labelGui.Hwnd] := nm.key   ; the brush name also gives the tooltip
    }
    removedNameBackgrounds := []
    for key, bgGui in StickyNameBackgroundGuis {
        if !wantedNameBackgrounds.Has(key)
            removedNameBackgrounds.Push(key)
    }
    for key in removedNameBackgrounds {
        removedGui := StickyNameBackgroundGuis[key]
        try StickyLabelControls.Delete(removedGui.Hwnd)
        DestroyLabelWindow(removedGui)
        StickyNameBackgroundGuis.Delete(key)
    }

    StickyTileGui.Show(Format("NoActivate x{} y{} w{} h{}", StickyTileX, StickyTileY, paletteW, paletteH))
    for key, bgGui in StickyNameBackgroundGuis {
        if wantedNameBackgrounds.Has(key)
            if !DllCall("user32\SetWindowPos", "Ptr", bgGui.Hwnd, "Ptr", StickyTileGui.Hwnd
                , "Int", 0, "Int", 0, "Int", 0, "Int", 0, "UInt", 0x13, "Int")
                throw Error("Could not place a label behind the Sticky palette.")
    }
    UpdateStickyUnderline()
    ShowMiniPad(StickyTileX + padShiftX, StickyTileY)
}

GetStickyLabelWindow(id)
{
    global StickyNameBackgroundGuis

    if !StickyNameBackgroundGuis.Has(id)
        StickyNameBackgroundGuis[id] := CreateLabelWindow(false)
    return StickyNameBackgroundGuis[id]
}


HideStickyTileGui()
{
    global StickyTileGui, StickyTileControls, StickyLabelControls
    global StickyTilePositions, StickyTileSignature, StickyNameBackgroundGuis
    global StickyUnderlineTop, StickyUnderlineBottom, StickyUnderlineShownKey

    HideMiniPad()
    for key, bgGui in StickyNameBackgroundGuis
        try bgGui.Hide()

    if (!IsObject(StickyTileGui))
        return
    try {
        StickyTileGui.Hide()
    } catch {
        ; The object exists, but its window has already been destroyed.
        StickyTileGui := ""
        StickyTileControls := Map()
        StickyLabelControls := Map()
        StickyTilePositions := Map()
        StickyTileSignature := ""
        StickyUnderlineTop := ""
        StickyUnderlineBottom := ""
        StickyUnderlineShownKey := ""
    }
}

DestroyStickyTileGui()
{
    global StickyTileGui, StickyTileControls, StickyLabelControls
    global StickyTilePositions, StickyTileSignature, StickyNameBackgroundGuis
    global StickyUnderlineTop, StickyUnderlineBottom, StickyUnderlineShownKey

    HideMiniPad()
    for key, bgGui in StickyNameBackgroundGuis
        DestroyLabelWindow(bgGui)
    StickyNameBackgroundGuis := Map()
    if IsObject(StickyTileGui) {
        try StickyTileGui.Hide()
        try StickyTileGui.Destroy()
    }
    StickyTileGui := ""
    StickyTileControls := Map()
    StickyLabelControls := Map()
    StickyTilePositions := Map()
    StickyTileSignature := ""
    StickyUnderlineTop := ""
    StickyUnderlineBottom := ""
    StickyUnderlineShownKey := ""
}


UpdateStickyUnderline()
{
    global ActiveStickyKey, StickyTilePositions, StickyUnderlineTop, StickyUnderlineBottom
    global StickyUnderlineShownKey, GlobalTileSelected, LastGlobalKey

    if (!IsObject(StickyUnderlineTop) || !IsObject(StickyUnderlineBottom))
        return
    ui := UiMini()

    ; the marked tile: the active sticky, else the selected Global
    activeKey := ActiveStickyKey != "" ? ActiveStickyKey : (GlobalTileSelected ? LastGlobalKey : "")
    if (activeKey != "" && StickyTilePositions.Has(activeKey)) {
        pos := StickyTilePositions[activeKey]
        if (pos.indicatorAboveName) {
            StickyUnderlineTop.Move(pos.x, pos.y - 2 * ui.underlineH)
            StickyUnderlineBottom.Move(pos.x, pos.y - ui.underlineH)
        } else {
            StickyUnderlineTop.Move(pos.x, pos.y + ui.tile)
            StickyUnderlineBottom.Move(pos.x, pos.y + ui.tile + ui.underlineH)
        }
        StickyUnderlineTop.Visible := true
        StickyUnderlineBottom.Visible := true
        StickyUnderlineShownKey := activeKey
    } else if (StickyUnderlineShownKey != "") {
        StickyUnderlineTop.Visible := false
        StickyUnderlineBottom.Visible := false
        StickyUnderlineShownKey := ""
    }
}

GetStickyTileCategoryStyle(category)
{
    normalized := StrLower(category)
    if (normalized = "watercolor")
        return {text: "WCo", background: "C4CBF8", foreground: "000000"}
    if (normalized = "ink")
        return {text: "Ink", background: "000000", foreground: "FFFFFF"}
    return {text: GetStickyCategoryShortText(category), background: "454545", foreground: "FFFFFF"}
}

GetStickyTileTransparentColor(entries)
{
    colors := Map()
    for entry in entries
        colors[StrUpper(entry.color)] := true

    candidate := 1
    Loop 0xFFFFFF {
        color := Format("{:06X}", candidate)
        if (!colors.Has(color))
            return color
        candidate += 1
    }
    throw Error("Could not choose a transparent background color for the Sticky palette.")
}

ShowStickyTileHoverTip()
{
    global StickyTileHoverKey, StickyTileHoverTipVisible
    global LastGlobalKey, StickyTilePositions

    key := StickyTileHoverKey
    if (key = "" || !StickyTilePositions.Has(key))
        return

    if (IsGlobalKey(key)) {
        tipText := "Global color"
    } else if (IsObject(info := GetStickyInfo(key))) {
        ; full brush name as it is in Favorites (the short label can be cut)
        tipText := (info.fullName != "") ? info.fullName : info.name
    } else {
        return
    }

    ToolTip(tipText)
    StickyTileHoverTipVisible := true
}

GetStickyTileMonitor(refHwnd)
{
    WinGetPos(&x, &y, &w, &h, "ahk_id " . refHwnd)
    centerX := x + w // 2
    centerY := y + h // 2
    monitor := MonitorGetPrimary()
    Loop MonitorGetCount() {
        MonitorGetWorkArea(A_Index, &left, &top, &right, &bottom)
        if (centerX >= left && centerX < right && centerY >= top && centerY < bottom) {
            monitor := A_Index
            break
        }
    }
    MonitorGetWorkArea(monitor, &left, &top, &right, &bottom)
    return {idx: monitor, l: left, t: top, r: right, b: bottom}
}

; =====================================
; OPTION WINDOWS, UI SCALE, COLOR BANNER
; =====================================
ShowStickyModesGui(*)
{
    global StickyModesGui, StickyModesCtrls

    if (IsObject(StickyModesGui)) {
        try {
            StickyModesGui.Show()
            return
        }
        StickyModesGui := ""
    }

    layouts := ["Horizontal", "Vertical"]      ; Mini and Big
    g := Gui("+AlwaysOnTop +ToolWindow", "BrushPad UI")
    g.SetFont("s9")

    ; ---- Mini Sticky ----
    g.Add("GroupBox", "x10 y8 w240 h78", "Mini Sticky")
    rMini := g.Add("Radio", "x24 y30 w210", "Use Mini Sticky")
    g.Add("Text", "x24 y60 w60", "Layout")
    ddMini := g.Add("DropDownList", "x90 y56 w140", layouts)

    ; ---- Big Sticky ----
    g.Add("GroupBox", "x10 y98 w240 h76", "Big Sticky")
    rBig := g.Add("Radio", "x24 y120 w210", "Use Big Sticky")
    g.Add("Text", "x24 y150 w60", "Layout")
    ddBig := g.Add("DropDownList", "x90 y146 w140", layouts)

    ; ---- Background, shared by Big and Mini ----
    g.Add("GroupBox", "x10 y182 w240 h92", "Sticky background (Big and Mini)")
    g.Add("Text", "x24 y208 w64", "Background")
    ddBg := g.Add("DropDownList", "x90 y204 w140", ["Transparent", "White", "Hex"])
    g.Add("Text", "x24 y238 w60", "Hex")
    edHex := g.Add("Edit", "x90 y234 w80 Limit7", "FFFFFF")

    ; ---- UI scale, shared by Big and Mini ----
    g.Add("GroupBox", "x10 y282 w240 h58", "UI Scale")
    g.Add("Text", "x24 y310 w60", "Scale")
    ddScale := g.Add("DropDownList", "x90 y306 w140", UiScaleChoices())

    ; ---- Opacity axis, shared by Big and Mini ----
    g.Add("GroupBox", "x10 y348 w240 h52", "Opacity axis")
    cbOpacityTop := g.Add("CheckBox", "x24 y372 w210", "Max opacity at top")

    rMini.OnEvent("Click", (*) => SetStickyDisplayMode("Mini"))
    rBig.OnEvent("Click", (*) => SetStickyDisplayMode("Big"))
    ddMini.OnEvent("Change", (ctrl, *) => SetStickyLayout("Mini", ctrl.Text))
    ddBig.OnEvent("Change", (ctrl, *) => SetStickyLayout("Big", ctrl.Text))
    ddBg.OnEvent("Change", (ctrl, *) => SetStickyBackground(ctrl.Text))
    edHex.OnEvent("Change", OnStickyBackgroundHexChange)
    ddScale.OnEvent("Change", OnUiScaleChange)
    cbOpacityTop.OnEvent("Click", (ctrl, *) => SetOpacityMaxAtTop(ctrl.Value))
    g.OnEvent("Close", CloseStickyModesGui)
    g.OnEvent("Escape", CloseStickyModesGui)

    StickyModesGui := g
    StickyModesCtrls := {mini: rMini, big: rBig, ddMini: ddMini, ddBig: ddBig
        , ddBg: ddBg, edHex: edHex, ddScale: ddScale, cbOpacityTop: cbOpacityTop}
    RefreshStickyModesGui()
    ; Same placement as the Sticky presets picker: centered on the monitor of Rebelle's main window
    ; (not where the tray menu was clicked).
    g.Show("Hide AutoSize")
    g.GetPos(, , &modesW, &modesH)
    GetStickyPickerMonitorArea(&left, &top, &right, &bottom)
    modesX := Max(left, Min(left + (right - left - modesW) // 2, right - modesW))
    modesY := Max(top, Min(top + (bottom - top - modesH) // 2, bottom - modesH))
    g.Show("x" . modesX . " y" . modesY)
}

CloseStickyModesGui(*)
{
    global StickyModesGui, StickyModesCtrls

    if (IsObject(StickyModesGui)) {
        try StickyModesGui.Destroy()
    }
    StickyModesGui := ""
    StickyModesCtrls := ""
}

RefreshStickyModesGui()
{
    global StickyModesGui, StickyModesCtrls, StickyDisplayMode
    global MiniStickyLayout, BigStickyLayout
	global StickyBackgroundMode, StickyBackgroundHex, UiScalePercent, OpacityMaxAtTop

    if (!IsObject(StickyModesGui) || !IsObject(StickyModesCtrls))
        return
    try {
        c := StickyModesCtrls
        c.mini.Value := (StickyDisplayMode = "Big") ? 0 : 1
        c.big.Value := (StickyDisplayMode = "Big") ? 1 : 0
        c.ddMini.Choose(MiniStickyLayout)
        c.ddBig.Choose(BigStickyLayout)
        c.ddScale.Choose(UiScalePercent . " %")
        c.cbOpacityTop.Value := OpacityMaxAtTop ? 1 : 0
		c.ddBg.Choose(StickyBackgroundMode)
        if (c.edHex.Value != StickyBackgroundHex)
            c.edHex.Value := StickyBackgroundHex
			c.edHex.Enabled := (StickyBackgroundMode = "Hex")
    }
}

; Tray "Shortcuts...": the Rebelle shortcut, the user shortcuts (each with Default), and the gestures (read only)
ShowShortcutsGui(*)
{
    global ShortcutsGui, ShortcutsCtrls

    if (IsObject(ShortcutsGui)) {
        try {
            ShortcutsGui.Show()
            return
        }
        ShortcutsGui := ""
    }

    g := Gui("+AlwaysOnTop +ToolWindow", "Shortcuts")
    g.SetFont("s9")

    ; ---- Rebelle shortcut ----
    ; A field is a framed text: a click on it starts the capture (StartShortcutCapture)
    g.Add("GroupBox", "x10 y8 w420 h130", "Rebelle shortcuts")
    g.Add("Text", "x24 y28 w396 h44"
        , "Delete brush preset is not set in Rebelle by default: add it in Rebelle's shortcuts. "
        . "Favorites brushes is Shift + B in Rebelle by default. To use another shortcut, change it both here and in Rebelle.")
    g.Add("Text", "x24 y80 w150", "Delete brush preset")
    edDelete := g.Add("Text", "x180 y76 w170 h22 Border Center 0x200")
    btDelete := g.Add("Button", "x356 y75 w64 h24", "Default")
    g.Add("Text", "x24 y108 w150", "Favorites brushes")
    edFavorites := g.Add("Text", "x180 y104 w170 h22 Border Center 0x200")
    btFavorites := g.Add("Button", "x356 y103 w64 h24", "Default")

    ; ---- User shortcuts ----
    g.Add("GroupBox", "x10 y144 w420 h56", "User shortcuts")
    g.Add("Text", "x24 y170 w150", "Add brush / Global pad")
    edAdd := g.Add("Text", "x180 y166 w170 h22 Border Center 0x200")
    btAdd := g.Add("Button", "x356 y165 w64 h24", "Default")

    ; ---- Information ----
    g.Add("GroupBox", "x10 y208 w420 h300", "Information")
    g.Add("Edit", "x24 y228 w396 h268 ReadOnly Multi VScroll", ShortcutsInfoText())

    edDelete.OnEvent("Click", (*) => StartShortcutCapture("BrushDelete"))
    edFavorites.OnEvent("Click", (*) => StartShortcutCapture("FavoritesCategory"))
    edAdd.OnEvent("Click", (*) => StartShortcutCapture("AddPad"))
    btDelete.OnEvent("Click", (*) => (StopShortcutCapture(), ApplyShortcut("BrushDelete", GetDefaultBrushDeleteShortcut())))
    btFavorites.OnEvent("Click", (*) => (StopShortcutCapture(), ApplyShortcut("FavoritesCategory", GetDefaultFavoritesShortcut())))
    btAdd.OnEvent("Click", (*) => (StopShortcutCapture(), ApplyShortcut("AddPad", GetDefaultAddPadShortcut())))
    g.OnEvent("Close", CloseShortcutsGui)
    g.OnEvent("Escape", CloseShortcutsGui)

    ShortcutsGui := g
    ShortcutsCtrls := {BrushDelete: edDelete, FavoritesCategory: edFavorites, AddPad: edAdd}
    RefreshShortcutsGui()
    ; Same placement as BrushPad UI: centered on the monitor of Rebelle's main window
    g.Show("Hide AutoSize")
    g.GetPos(, , &winW, &winH)
    GetStickyPickerMonitorArea(&left, &top, &right, &bottom)
    winX := Max(left, Min(left + (right - left - winW) // 2, right - winW))
    winY := Max(top, Min(top + (bottom - top - winH) // 2, bottom - winH))
    g.Show("x" . winX . " y" . winY)
}

CloseShortcutsGui(*)
{
    global ShortcutsGui, ShortcutsCtrls

    StopShortcutCapture()
    if (IsObject(ShortcutsGui)) {
        try ShortcutsGui.Destroy()
    }
    ShortcutsGui := ""
    ShortcutsCtrls := ""
}

RefreshShortcutsGui()
{
    global ShortcutsGui, ShortcutsCtrls

    if (!IsObject(ShortcutsGui) || !IsObject(ShortcutsCtrls))
        return
    try {
        ShortcutsCtrls.BrushDelete.Value := ShortcutDisplayText(GetBrushDeleteShortcut())
        ShortcutsCtrls.FavoritesCategory.Value := ShortcutDisplayText(GetFavoritesShortcut())
        ShortcutsCtrls.AddPad.Value := ShortcutDisplayText(GetAddPadShortcut())
    }
}

; The field of a shortcut (id = "BrushDelete", "FavoritesCategory" or "AddPad") while it captures
ShowShortcutCapturePrompt(id)
{
    global ShortcutsCtrls

    if (IsObject(ShortcutsCtrls))
        try ShortcutsCtrls.%id%.Value := "Press keys... (Esc to cancel)"
}

; Hotkey syntax -> text shown to the user: "^Backspace" -> "Ctrl + Backspace", "Space & b" -> "Space + B"
ShortcutDisplayText(shortcut)
{
    if (InStr(shortcut, " & ")) {
        parts := StrSplit(shortcut, " & ")
        return ShortcutKeyDisplayName(Trim(parts[1])) . " + " . ShortcutKeyDisplayName(Trim(parts[2]))
    }
    if (!RegExMatch(shortcut, "^([\^+!#]*)(.+)$", &m))
        return shortcut
    text := ""
    for mod in StrSplit(m[1])
        text .= Map("^", "Ctrl", "+", "Shift", "!", "Alt", "#", "Win")[mod] . " + "
    return text . ShortcutKeyDisplayName(m[2])
}

ShortcutKeyDisplayName(key) => StrUpper(SubStr(key, 1, 1)) . SubStr(key, 2)

; The gestures of the pads, tiles and live zone (fixed, not editable)
ShortcutsInfoText()
{
    return "
(
PADS (Big, and Mini pads)
- Click: select the pad.
- Click a zone of the pad in use: send its color.
- Drag the dot: water / opacity. Hold Shift: one axis only.
- Shift + drag on the pad: mix a side color into the middle one. Drag left to add the right color, drag right to add the left color.
- Shift + click the number of the pad in use: edit the pad.
- Alt + click: pipette of the color.
- Alt + click on the dot: pipette of color, water and opacity.
- Ctrl + Alt + click: delete the pad.
- Ctrl + drag: move the Big block (Mini: the palette).

MINI TILES
- Click: select. Drag on a tile: acts on its pad.
- Alt + click: pipette of the color.
- Ctrl + Alt + click: delete.
- Ctrl + drag: move the palette.

LIVE ZONE (tray option "Live zone")
- Click: the live zone becomes the target.
- Alt + click: pipette of the live color.
- Once you touch the canvas, changing the color in Rebelle only modifies the live zone, until you click another zone.
- Alt + click on the canvas (Rebelle's pipette) does not count as a touch.

IN REBELLE
- Alt + click (Rebelle's pipette) on the mixing palette or the canvas: the pad follows the picked color.
)"
}


; Picks the monitor the Sticky picker opens on : the one holding Rebelle's main
; window. When Rebelle is minimized there is no visible main window, so the
; position it will be restored to is used, then the cursor as a last resort.
; Never throws : a wrong monitor is better than no picker.
GetStickyPickerMonitorArea(&left, &top, &right, &bottom)
{
    centerX := ""
    centerY := ""

    hwnd := GetMainNavWindowHwnd()
    if (hwnd) {
        try {
            WinGetPos(&windowX, &windowY, &windowW, &windowH, "ahk_id " . hwnd)
            centerX := windowX + windowW // 2
            centerY := windowY + windowH // 2
        }
    }
    if (centerX = "") {
        anyHwnd := GetNavWindowHwnd()
        if (anyHwnd)
            GetRestoredWindowCenter(anyHwnd, &centerX, &centerY)
    }
    if (centerX = "")
        MouseGetPos &centerX, &centerY

    monitor := MonitorGetPrimary()
    Loop MonitorGetCount() {
        MonitorGetWorkArea(A_Index, &workLeft, &workTop, &workRight, &workBottom)
        if (centerX >= workLeft && centerX < workRight
            && centerY >= workTop && centerY < workBottom) {
            monitor := A_Index
            break
        }
    }
    MonitorGetWorkArea(monitor, &left, &top, &right, &bottom)
}

; Center of the rectangle a (possibly minimized) window returns to when restored.
; Returns false if it cannot be read.
GetRestoredWindowCenter(hwnd, &centerX, &centerY)
{
    placement := Buffer(44, 0)
    NumPut("UInt", 44, placement, 0)
    if (!DllCall("GetWindowPlacement", "Ptr", hwnd, "Ptr", placement))
        return false
    left := NumGet(placement, 28, "Int")
    top := NumGet(placement, 32, "Int")
    right := NumGet(placement, 36, "Int")
    bottom := NumGet(placement, 40, "Int")
    if (right <= left || bottom <= top)
        return false
    centerX := (left + right) // 2
    centerY := (top + bottom) // 2
    return true
}

; ---- UI scale ----------------------------------------------------------------------
OnUiScaleChange(ctrl, *)
{
    if !RegExMatch(ctrl.Text, "\d+", &m)
        return
    if (!ApplyUiScale(Integer(m[0]))) {
        ShowOSD("The scale cannot change while a pad is being dragged.", 2500)
        RefreshStickyModesGui()                       ; put the list back on the current scale
    }
}

; Changes the scale of the Sticky interface while the script runs: every window built at the old
; size (pads, dots, command strips, Mini palette) is destroyed, the sizes are recomputed and the
; normal refresh rebuilds everything. Returns false when it cannot be done right now.
ApplyUiScale(percent)
{
    global UiScalePercent, MiniPadSize, MiniPadSurface, MiniPadCmdGui, MiniPadCmdSurface
    global MiniPadCmdRect, MiniPadRenderCache, AppliedColor, LastDotSyncKey
    global BigStickyWindows, PadHwndKeys, BigStickyDots, BigStickyPositions
    global BigStickyCommandGui, BigStickyCommandHwnd, BigStickyCommandSurface
    global BigStickyLabelGui, PadLabelKeys, BigStickyLabelWindows, BigStickyLiveZones
    global BigStickyCategoryLabelControls, BigStickyBadgeWindows, BigStickyBrushLabelControls
    global MiniGlobalPadDot, BigStickyZDirty

    percent := UiClampScale(percent)
    if (percent = UiScalePercent)
        return true
    if (IsPadGestureActive())
        return false

    wasCritical := A_IsCritical
    Critical "On"
    try {
        DestroyStickyTileGui()                        ; Mini palette; also hides the Mini pad
        HideBigStickyGroup()                          ; also resets the hover tooltips

        for key, surface in BigStickyWindows
            DestroyPadSurface(surface)
        BigStickyWindows.Clear()
        PadHwndKeys.Clear()
        for key, dot in BigStickyDots {
            dotHwnd := 0
            try dotHwnd := dot.gui.Hwnd
            try dot.gui.Hide()
            try dot.gui.Destroy()
            if (dotHwnd && DllCall("user32\IsWindow", "Ptr", dotHwnd, "Int"))
                DllCall("user32\DestroyWindow", "Ptr", dotHwnd, "Int")
        }
        BigStickyDots.Clear()
        BigStickyPositions.Clear()
        if (IsObject(BigStickyLabelGui))              ; its font and controls were built at the old scale
            try BigStickyLabelGui.Destroy()
        BigStickyLabelGui := ""
        PadLabelKeys.Clear()
        for id, lbl in BigStickyLabelWindows
            DestroyLabelWindow(lbl)
        BigStickyLabelWindows.Clear()
        BigStickyLiveZones.Clear()
        BigStickyZDirty := true
        BigStickyCategoryLabelControls.Clear()
        for key, badge in BigStickyBadgeWindows
            DestroyLabelWindow(badge)
        BigStickyBadgeWindows.Clear()
        BigStickyBrushLabelControls.Clear()

        DestroyStickyCmdStrip(BigStickyCommandGui, BigStickyCommandSurface)
        BigStickyCommandGui := "", BigStickyCommandSurface := "", BigStickyCommandHwnd := 0
        DestroyStickyCmdStrip(MiniPadCmdGui, MiniPadCmdSurface)
        MiniPadCmdGui := "", MiniPadCmdSurface := ""
        MiniPadCmdRect := {l: 0, t: 0, r: 0, b: 0}

        if (IsObject(MiniPadSurface))
            DestroyPadSurface(MiniPadSurface)
        MiniPadSurface := ""
        MiniPadRenderCache := Map()
        ; The Mini Global pad dot: ShowMiniGlobalPad rebuilds it at the new size only when it is gone
        if (IsObject(MiniGlobalPadDot))
            try MiniGlobalPadDot.gui.Destroy()
        MiniGlobalPadDot := ""

        UiSetScale(percent)
        MiniPadSize := UiPadSize()
        ApplyDotMetrics()
        if (GetLastHexColor() != "" && AppliedColor != "")
            CreateDotGui(GetLastHexColor(), AppliedColor)     ; same colors, new size
        LastDotSyncKey := ""
    } finally {
        Critical wasCritical
    }

    SaveStickyPresets()
    RefreshPads()
    RefreshStickyModesGui()
    return true
}

ShowXYColorSquare(opacity, space := "", color := "")
{
    global XYColorSquareGui, XYColorSquareColor, XYColorSquareOpacity
    global XYColorSquareVisible, XYColorSquareRect

    if (!IsBannerEnabled(space))
        return

    hwnd := GetMainNavWindowHwnd()
    if (!hwnd)
        return

    WinGetPos(&windowX, &windowY, &windowW, &windowH, "ahk_id " . hwnd)
    if (windowW <= 0 || windowH <= 0)
        return

    color := color != "" ? NormalizeHexColor(color) : ReadHexColorFast()
    if (!IsObject(XYColorSquareGui)) {
        XYColorSquareGui := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x80020")
        XYColorSquareGui.MarginX := 0
        XYColorSquareGui.MarginY := 0
        XYColorSquareGui.BackColor := color
        XYColorSquareColor := color
        XYColorSquareOpacity := -1
        XYColorSquareVisible := false
        XYColorSquareRect := ""
    } else if (color != XYColorSquareColor) {
        XYColorSquareGui.BackColor := color
        XYColorSquareColor := color
    }

    barWidth := Max(1, Round(windowW * 0.80))
    barHeight := Max(1, Round(windowH * 0.15))
    x := windowX + (windowW - barWidth) // 2
    y := windowY + (windowH - barHeight) // 2
    rect := x . "," . y . "," . barWidth . "," . barHeight
    if (!XYColorSquareVisible) {
        XYColorSquareGui.Show("NoActivate x" . x . " y" . y
            . " w" . barWidth . " h" . barHeight)
        XYColorSquareVisible := true
        XYColorSquareRect := rect
    } else if (rect != XYColorSquareRect) {
        XYColorSquareGui.Move(x, y, barWidth, barHeight)
        XYColorSquareRect := rect
    }

    alpha := Round(Max(0, Min(100, opacity)) * 255 / 100)
    if (alpha != XYColorSquareOpacity) {
        WinSetTransparent(alpha, XYColorSquareGui.Hwnd)
        XYColorSquareOpacity := alpha
    }
}

HideXYColorSquare(*)
{
    global XYColorSquareGui, XYColorSquareVisible

    if (IsObject(XYColorSquareGui)) {
        XYColorSquareGui.Hide()
        XYColorSquareVisible := false
    }
}
