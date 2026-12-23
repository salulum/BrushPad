; =====================================================================
; PadInput.ahk  -  reading of the mouse, the pen and the keyboard (Windows)
; Included by the main script (#Include), after PadShortcuts.ahk. Do not run it on its own.
; Buttons and keys held, window under the pointer, press on the dot, command strip under the mouse.
; These functions only read: they change neither a pad nor a gesture. What a press means is decided by PadGesture.ahk.
; =====================================================================

; ---- Buttons and keys ----

IsLButtonDown()
{
    return GetKeyState("LButton") || GetKeyState("LButton", "P")
        || ((DllCall("user32\GetAsyncKeyState", "Int", 0x01, "Short") & 0x8000) != 0)
}

IsPhysicalLButtonDown()
{
    return (DllCall("user32\GetAsyncKeyState", "Int", 0x01, "Short") & 0x8000) != 0
}

IsPointerButtonDown()
{
    return GetKeyState("LButton", "P")
        || GetKeyState("RButton", "P")
        || GetKeyState("MButton", "P")
}

; Modifier keys and display mode of a press, for PadPressAction (PadGesture.ahk)
PadPressKeys(surface, double := false)
{
    global StickyDisplayMode
    return {surface: surface, double: double, mode: StickyDisplayMode
        , alt: GetKeyState("Alt", "P"), ctrl: GetKeyState("Ctrl", "P"), shift: GetKeyState("Shift", "P")}
}

; Waits until Shift, Ctrl and Alt are physically released (at most timeoutMs). False if still held.
WaitModifierKeysUp(timeoutMs)
{
    start := A_TickCount
    while (GetKeyState("Shift", "P") || GetKeyState("Ctrl", "P") || GetKeyState("Alt", "P")) {
        if (A_TickCount - start >= timeoutMs)
            return false
        Sleep 10
    }
    return true
}

; True while a keyboard key is physically down (mouse buttons never count; Alt / Shift / Ctrl / Win only
; if StickyHoldIncludeModifiers). Used only at the moment the observed brush changes.
IsStickyHoldKeyDown()
{
    global StickyHoldIncludeModifiers

    Loop 247 {                              ; virtual keys 0x08 .. 0xFE
        vk := A_Index + 7
        if (!StickyHoldIncludeModifiers && (vk = 0x10 || vk = 0x11 || vk = 0x12 || vk = 0x5B || vk = 0x5C
            || (vk >= 0xA0 && vk <= 0xA5)))
            continue
        if (DllCall("GetAsyncKeyState", "Int", vk, "Short") & 0x8000)
            return true
    }
    return false
}

; ---- Window under the pointer ----

IsMouseOverPads()
{
    global PadHwndKeys, PadLabelKeys, MiniPadSurface, MiniPadVisible
    MouseGetPos(, , &windowHwnd, &controlHwnd, 2)
    windowHwnd := GetPressWindow(windowHwnd)
    ; the Mini Sticky pad counts even when no Sticky is bound to it (its surface is then not registered)
    if (MiniPadVisible && IsObject(MiniPadSurface)
        && (controlHwnd = MiniPadSurface.hwnd || windowHwnd = MiniPadSurface.hwnd))
        return true
    return PadHwndKeys.Has(controlHwnd) || PadLabelKeys.Has(controlHwnd)
        || PadHwndKeys.Has(windowHwnd) || PadLabelKeys.Has(windowHwnd)
        || IsCommandStripWindow(controlHwnd) || IsCommandStripWindow(windowHwnd)
}

IsMouseOverStickyTile()
{
    global StickyTileControls

    MouseGetPos(, , , &controlHwnd, 2)
    return StickyTileControls.Has(controlHwnd)
}

; The window a press or a hover acts on: a dot stands for its pad (even where it sticks out of it).
GetPressWindow(hwnd)
{
    padHwnd := GetDotPadHwnd(hwnd)
    return padHwnd ? padHwnd : hwnd
}

; The pad window a dot window belongs to (Big, Mini Global, Mini Sticky); 0 when hwnd is not a dot.
GetDotPadHwnd(hwnd)
{
    global DotGui, MiniPadSurface, MiniGlobalPadDot, MiniGlobalPadSurface
    global BigStickyDots, BigStickyWindows

    if (!hwnd)
        return 0
    if (IsDotWindow(DotGui, hwnd))
        return IsObject(MiniPadSurface) ? MiniPadSurface.hwnd : 0
    if (IsObject(MiniGlobalPadDot) && IsDotWindow(MiniGlobalPadDot.gui, hwnd))
        return IsObject(MiniGlobalPadSurface) ? MiniGlobalPadSurface.hwnd : 0
    for key, dot in BigStickyDots {
        if (IsDotWindow(dot.gui, hwnd))
            return BigStickyWindows.Has(key) ? BigStickyWindows[key].hwnd : 0
    }
    return 0
}

; A destroyed Gui (scale change, new dot) has no Hwnd any more: it is no window.
IsDotWindow(dotGui, hwnd)
{
    try return IsObject(dotGui) && dotGui.Hwnd = hwnd
    return false
}

; The number (or G) label of a Sticky / Global: a Big label control, or a Mini square.
IsPadBadgeWindow(key, hwnd)
{
    global BigStickyBadgeWindows, MiniPadTags

    if (BigStickyBadgeWindows.Has(key) && BigStickyBadgeWindows[key].Hwnd = hwnd)
        return true
    for id, tag in MiniPadTags {
        if (tag.gui.Hwnd = hwnd)
            return true
    }
    return false
}

; Sticky key under a palette control: a color tile, or the brush name written above its tiles.
GetStickyHoverKeyFromControl(hwnd)
{
    global StickyTileControls, StickyLabelControls

    if (StickyTileControls.Has(hwnd))
        return StickyTileControls[hwnd]
    if (StickyLabelControls.Has(hwnd)) {
        value := StickyLabelControls[hwnd]
        return Type(value) = "String" ? value : ""
    }
    return ""
}

; The pad whose live zone this window shows, Mini or Big (option Live zone), or "".
GetLiveZoneKey(hwnd)
{
    global MiniGlobalLiveGui, MiniStickyLiveGui, BigStickyLiveZones

    if (IsObject(MiniGlobalLiveGui) && hwnd = MiniGlobalLiveGui.Hwnd)
        return MiniShownGlobalKey()
    if (IsObject(MiniStickyLiveGui) && hwnd = MiniStickyLiveGui.Hwnd)
        return MiniShownStickyKey()
    return BigStickyLiveZones.Has(hwnd) ? BigStickyLiveZones[hwnd].key : ""
}

; ---- The dot ----

; Is this screen point on the dot of the pad? offsetX / offsetY: from the center of the dot to the point (0 when it is not).
IsPointOnPadDot(key, x, y, &offsetX := 0, &offsetY := 0)
{
    offsetX := 0, offsetY := 0
    dot := GetPadDot(key)
    if !IsObject(dot)
        return false
    half := DotShapeSize() / 2
    if (Abs(x - dot.centerX) > half || Abs(y - dot.centerY) > half)
        return false
    offsetX := x - dot.centerX, offsetY := y - dot.centerY
    return true
}

; Same test for the current position of the pointer.
IsPressOnPadDot(key)
{
    MouseGetPos &mx, &my
    return IsPointOnPadDot(key, mx, my)
}

; WM_NCHITTEST of a dot window: it takes the pointer on the dot only. Its shadow answers HTTRANSPARENT (-1),
; so that the pad, label or live zone below still gets the press.
DotWindowHitTest(wParam, lParam, msg, hwnd)
{
    if (!GetDotPadHwnd(hwnd))
        return
    x := lParam << 48 >> 48, y := lParam << 32 >> 48       ; signed screen coordinates
    WinGetPos(&winX, &winY, &winW, &winH, "ahk_id " . hwnd)
    half := DotShapeSize() / 2
    onDot := Abs(x - winX - winW / 2) <= half && Abs(y - winY - winH / 2) <= half
    return onDot ? 1 : -1
}

; ---- Command strip (G / B / edit / delete / spread image), Big and Mini ----
; Both modes use the same strip image and the same tooltip (ShowPadHoverTip, PadView.ahk).

IsBigStickyCommandWindow(hwnd)
{
    global BigStickyCommandHwnd, BigStickyCommandGui
    if (BigStickyCommandHwnd && hwnd = BigStickyCommandHwnd)
        return true
    return IsObject(BigStickyCommandGui) && hwnd = BigStickyCommandGui.Hwnd
}

IsMiniPadCmdWindow(hwnd)
{
    global MiniPadCmdGui, MiniPadVisible

    if (!MiniPadVisible || !IsObject(MiniPadCmdGui) || !hwnd)
        return false
    if (hwnd = MiniPadCmdGui.Hwnd)
        return true
    ; the Picture control itself, when it receives the message
    return DllCall("GetAncestor", "Ptr", hwnd, "UInt", 2, "Ptr") = MiniPadCmdGui.Hwnd
}

IsCommandStripWindow(hwnd)
{
    return IsBigStickyCommandWindow(hwnd) || IsMiniPadCmdWindow(hwnd)
}

; The Gui of the command strip (Big or Mini) that this window/control belongs to, or "".
GetCommandStripGui(hwnd)
{
    global BigStickyCommandGui, MiniPadCmdGui

    if (IsBigStickyCommandWindow(hwnd))
        return BigStickyCommandGui
    if (IsMiniPadCmdWindow(hwnd))
        return MiniPadCmdGui
    return ""
}

; The command strip under the mouse; also returns the mouse Y and the strip's top Y.
GetCommandStripUnderMouse(&mouseY, &panelY)
{
    mouseY := 0, panelY := 0
    MouseGetPos(, &mouseY, &windowHwnd, &controlHwnd, 2)
    panel := GetCommandStripGui(controlHwnd)
    if (!IsObject(panel))
        panel := GetCommandStripGui(windowHwnd)
    if (!IsObject(panel))
        return ""
    WinGetPos(, &panelY,,, "ahk_id " . panel.Hwnd)
    panelY += CmdStripMargin(panel.Hwnd)         ; the window is larger than the strip by its shadow margin
    return panel
}

; Horizontal position of the mouse inside a command strip window
GetCommandStripLocalX(panel)
{
    MouseGetPos(&mouseX)
    WinGetPos(&panelX,,,, "ahk_id " . panel.Hwnd)
    panelX += CmdStripMargin(panel.Hwnd)
    return mouseX - panelX
}
