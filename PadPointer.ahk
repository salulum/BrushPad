; =====================================================================
; PadPointer.ahk  -  what the mouse and the pen do on the pads: hover, press, drag, release
; Included by the main script (#Include), after PadInput.ahk. Do not run it on its own.
; Follows a gesture from the press to the release, with the Windows messages and timers it needs.
; Reading of the buttons and windows: PadInput.ahk. What a press means: PadGesture.ahk. Colors: PadModel.ahk.
; The main script registers the messages (OnMessage) at start, and starts the pen timer (PadPollClick, in Watchdog).
; =====================================================================

global StickyTileMouseKey := ""
global StickyTilePendingAction := ""
global CommandStripAction := ""
global PadGesture := ""                 ; the press on a pad waiting for its release, "" when none (fields: NewPadGesture)
global PadMsgTick := 0
global PadPressTick := 0
global MiniTilePadGesture := ""
global MiniTilePadGestureSerial := 0
global MiniTilePadGestureDragThreshold := 6
global MiniTilePadGestureHoldMs := 450
global StickyTileMove := ""             ; the move of the Mini palette in progress, "" when none (fields: NewPaletteMove)
global BigStickyMove := ""              ; the move of the Big block in progress, "" when none (fields: NewPaletteMove)
global MiniPadPreviewTarget := ""       ; tile under the pointer: previewed after the delay ("" = back to the pads in use)
global MiniPadPreviewDelayMs := 150

; ---- Drag of the dot: soft start, for changes of 1 % at the first try (rule: PadSoftStart) ----
; deadZone: px before the dot moves (a click stays a click). fine: px at the constant speed "speed" (dot px per
; pointer px, 0.2 = 5 px for 1 %). ramp: px to reach speed 1. No catch-up: the pointer then keeps its lead.
; back: speed of the dot when the pointer comes back toward it, until they meet (rule: PadGapMove).
global PadDragSoftStart := {deadZone: 8, speed: 0.2, fine: 10, ramp: 20, back: 0.5}

; ---- Mix gesture (Shift + drag on a split pad, Big or Mini): see "Mix gesture" further down ----
global MixGesture := ""                 ; the mix drag in progress, "" when none (fields: BeginMixGesture)
global PadMixDeadZone := 4        ; px of movement before the drag counts (a tap does nothing)
global PadMixSpan := 1.2          ; drag length for 100 %, in pad widths
global PadMixCurve := 1.7         ; > 1: finer control for the first values (1 = straight)

; ---- Presses and releases: Windows messages (every press comes in through StickyTileMouseDown) ----

; double = second click of a double click (StickyTileMouseDoubleClick)
StickyTileMouseDown(wParam, lParam, msg, hwnd, double := false)
{
    global StickyTileControls, StickyTileMouseKey, StickyTilePendingAction
    global StickyLabelControls
    global PadHwndKeys, PadLabelKeys
    global StickyDisplayMode, LastGlobalKey
    global MiniTilePadGesture, MiniTilePadGestureSerial, MiniPadPreviewKey

    DropUnreleasedPress()
    hwnd := GetPressWindow(hwnd)
    ; The press acts on the pads in use. A pressed tile ends the preview below, once its action is known.
    if (!StickyTileControls.Has(hwnd))
        EndMiniPadPreview()
    liveKey := GetLiveZoneKey(hwnd)
    if (liveKey = "" && (PadHwndKeys.Has(hwnd) || PadLabelKeys.Has(hwnd) || IsCommandStripWindow(hwnd)))
        return PadMouseDown(hwnd, lParam, double) = "none" ? "" : 0

    if (liveKey != "")
        surface := "live", key := liveKey
    else if (StickyLabelControls.Has(hwnd))
        surface := "tileLabel", key := ""
    else if (StickyTileControls.Has(hwnd))
        surface := "tile", key := StickyTileControls[hwnd]
    else
        return
    press := PadPressKeys(surface, double)
    if (surface = "tile")
        press.hasPad := HasStickyOrigin(key) || IsGlobalKey(key)
    action := PadPressAction(press)
    ; Pressed on the previewed tile: its pad stays shown, the click or the drag takes over. On another tile the
    ; preview ends; a possible drag ends it later, once the canvas is protected (the redraw takes time).
    endsPreview := surface = "tile" && key != MiniPadPreviewKey
    if (endsPreview && action != "miniGesture")
        EndMiniPadPreview()

    switch action {
        case "none":
            return (surface = "live") ? 0 : ""
        case "livePipette":
            ; the live color goes to the targeted zone of the selected pad
            StartPipette(GetPadLiveZoneColor(liveKey))
            return 0
        case "liveSelect":
            SetTimer (*) => SelectPadLiveZoneOnRelease(liveKey), -1
            return 0
        case "movePalette":
            ; a palette label only serves as a handle; a tile keeps its key
            StickyTileMouseKey := (surface = "tile") ? key : "__label__"
            StickyTilePendingAction := "move"
            DllCall("SetCapture", "Ptr", hwnd)
            BeginStickyTileMove()
            return 0
        case "delete", "pipette":
            ; Ctrl + Alt + click = delete (applied on release). Alt + click = pipette: the tile's color only.
            StickyTileMouseKey := key
            StickyTilePendingAction := (action = "delete") ? "delete" : "ignore"
            DllCall("SetCapture", "Ptr", hwnd)
            if (action = "pipette")
                StartPipette(GetTilePipetteColor(key))
            return 0
    }

    ; "select" / "miniGesture": selected on release, unless a pad gesture takes over
    StickyTileMouseKey := key
    StickyTilePendingAction := "select"
    DllCall("SetCapture", "Ptr", hwnd)
    if (IsObject(MiniTilePadGesture))
        MiniTilePadGesture.released := true
    if (action = "miniGesture") {
        MouseGetPos &x, &y
        MiniTilePadGestureSerial += 1
        MiniTilePadGesture := {
            token: MiniTilePadGestureSerial,
            key: key,
            targetHwnd: GetNavWindowHwnd(),
            startX: x,
            startY: y,
            startedTick: A_TickCount,
            phase: "pending",
            released: false
        }
        SetTimer TrackMiniTilePadGesture, 0
        SetTimer TrackMiniTilePadGesture, 20
        ; From the press on: a pen can leave the tile before the drag is recognized. On failure the drag tries again.
        try ShowCanvasGuard()
        if (!IsObject(MiniTilePadGesture))      ; released meanwhile
            HidePadDragGuard()
        if (endsPreview)
            EndMiniPadPreview()
    }
}

; A press still waiting when another one starts: its release was lost. It is dropped, never applied late.
DropUnreleasedPress()
{
    global PadGesture, StickyTileMouseKey, StickyTilePendingAction, CommandStripAction

    if (!IsObject(PadGesture) && StickyTileMouseKey = "" && CommandStripAction = "")
        return
    PadGesture := "", StickyTileMouseKey := "", StickyTilePendingAction := "", CommandStripAction := ""
    SetTimer TrackPadGesture, 0
    HidePadDragGuard()                      ; a lost click leaves it on the canvas
    DllCall("ReleaseCapture")
}

StickyTileMouseDoubleClick(wParam, lParam, msg, hwnd)
{
    global StickyTileControls, PadHwndKeys, PadLabelKeys

    ; Windows sends a fast second click as a double click: PadPressAction decides (Big: only with a
    ; modifier; a tile: like a normal press, which keeps the pad gesture and its drag guard working).
    hwnd := GetPressWindow(hwnd)
    if (!PadHwndKeys.Has(hwnd) && !PadLabelKeys.Has(hwnd) && !StickyTileControls.Has(hwnd))
        return
    return StickyTileMouseDown(wParam, lParam, msg, hwnd, true)
}

StickyTileMouseUp(wParam, lParam, msg, hwnd)
{
    global StickyTileMouseKey, StickyTilePendingAction, StickyTileMove
    global PadGesture, BigStickyMove, CommandStripAction
    global MiniTilePadGesture

    if (IsObject(PadGesture) || IsObject(BigStickyMove) || CommandStripAction != "")
        return PadMouseUp()

    if (StickyTileMouseKey = "")
        return

    key := StickyTileMouseKey
    action := StickyTilePendingAction
    if (IsObject(MiniTilePadGesture) && MiniTilePadGesture.key = key) {
        MiniTilePadGesture.released := true
        if (MiniTilePadGesture.phase = "pending") {         ; a tap: no drag started
            MiniTilePadGesture := ""
            SetTimer TrackMiniTilePadGesture, 0
            HidePadDragGuard()              ; before the selection, which may click in Rebelle
        }
    }
    StickyTileMouseKey := ""
    StickyTilePendingAction := ""
    DllCall("ReleaseCapture")

    if (IsObject(StickyTileMove)) {
        FinishStickyTileMove()
        return 0
    }
    if (action = "delete") {
        if (IsGlobalKey(key))
            DeleteGlobalTile(key)
        else
            DeleteStickyPadLocal(key)             ; local only: the brush stays in Favorites > Sticky (see CleanStickyFavorites)
        return 0
    }
    if (action = "mini-pad-gesture")
        return 0
    if (action = "select") {
        targetHwnd := GetNavWindowHwnd()
        if (IsGlobalKey(key))
            SetTimer (*) => SelectGlobalTile(key), -1
        else
            SetTimer (*) => RecallStickyBrush(key, targetHwnd), -1
        return 0
    }
    return 0
}

; Returns the action decided by PadPressAction. double = second click of a double click.
PadMouseDown(hwnd, lParam, double := false)
{
    global PadHwndKeys, PadLabelKeys, PadGesture, CommandStripAction
    global PadLastClickKey, PadLastClickZone
    global ActiveStickyKey, GlobalTileSelected
    global PadHoverTipVisible, PadHoverActionTipVisible
    global StickyTileMouseKey, StickyTilePendingAction

    ; Also here: the pen fallback (PadPollClick) comes straight to this function
    DropUnreleasedPress()
    EndMiniPadPreview()
    surface := IsCommandStripWindow(hwnd) ? "strip" : PadHwndKeys.Has(hwnd) ? "pad"
        : PadLabelKeys.Has(hwnd) ? "label" : ""
    press := PadPressKeys(surface, double)
    ; First pass on the keys only: a move, a command or nothing needs no pad lookup
    action := PadPressAction(press)
    if (action = "none" && double)
        return action                                   ; second click left to Windows, as a plain release

    global PadMsgTick
    PadMsgTick := A_TickCount
    SetTimer TrackPadHover, 0
    SetTimer ShowPadHoverTip, 0
    if (PadHoverTipVisible || PadHoverActionTipVisible)
        HidePadHoverTip()
    PadHoverTipVisible := false, PadHoverActionTipVisible := false

    switch action {
        case "none":
            return action
        case "movePalette":
            ; The Global pad of the Mini row is part of the Mini palette: Ctrl + drag moves that palette
            ; (the Big origin variables are empty while the Big block has never been shown).
            StickyTileMouseKey := "__label__"
            StickyTilePendingAction := "move"
            DllCall("SetCapture", "Ptr", hwnd)
            BeginStickyTileMove()
            return action
        case "moveBig":
            BeginBigStickyMove()
            DllCall("SetCapture", "Ptr", hwnd)
            return action
        case "command":
            stripM := CmdStripMargin(GetCommandStripGui(hwnd).Hwnd)      ; client coordinates include the shadow margin
            CommandStripAction := GetCommandStripAction((lParam & 0xFFFF) - stripM, (lParam >> 16 & 0xFFFF) - stripM)
            DllCall("SetCapture", "Ptr", hwnd)
            return action
    }

    key := PadHwndKeys.Has(hwnd) ? PadHwndKeys[hwnd] : PadLabelKeys[hwnd]
    MouseGetPos &pressX, &pressY
    isPad := PadHwndKeys.Has(hwnd)
    if (isPad)
        clickedColor := GetPadColorAtPoint(key, pressX, &pressedOnDot)
    else {
        clickedColor := IsGlobalKey(key) ? ResolvePadDotColor(key)
            : GetStickyOriginColor(key)
        pressedOnDot := false
    }
    ; Grab of the dot (the dot keeps priority over a label it overlaps)
    onDot := IsPointOnPadDot(key, pressX, pressY, &grabX, &grabY)
    ; Second pass with the pad (same rules for Sticky and Global)
    press.isGlobal := IsGlobalKey(key)
    press.selected := IsGlobalKey(key) ? IsGlobalSelected(key) : (key = ActiveStickyKey)
    press.onOrdinal := !isPad && IsPadBadgeWindow(key, hwnd)
    press.canMix := isPad && IsPadMixable(key)
    press.onDotMix := isPad && IsPressOnPadDot(key)
    press.onDotPipette := pressedOnDot
    press.onDotDrag := onDot
    action := PadPressAction(press)

    switch action {
        case "edit", "delete":
            ; Applied on release. Edit = Shift + click on the number (or G) of the selected pad, like the
            ; edit button; delete = Ctrl + Alt + click.
            PadGesture := NewPadGesture(key, action, pressX, pressY, grabX, grabY, clickedColor, isPad)
            DllCall("SetCapture", "Ptr", hwnd)
            return action
        case "mix":
            ; Shift on the split pad being edited, off the dot (Shift on the dot stays the axis lock)
            BeginMixGesture(key, hwnd)
            return action
        case "pipette", "pipetteDot":
            ; Alt + click = pipette, instant
            PadLastClickKey := "", PadLastClickZone := ""     ; the lookup above must not retarget a zone
            if (action = "pipetteDot") {                      ; dot = color + water + opacity
                GetPadAxesSettings(key, &water, &opacity)
                StartPipette(clickedColor, water, opacity)
            } else                                            ; zone or label = color only
                StartPipette(clickedColor)
            return action
    }

    ; "select" / "selectDrag" / "color" / "drag"
    if (IsGlobalKey(key) && !IsLastGlobal(key)) {
        ; Pressing a Global makes it the one the gesture acts on (its values are the live ones);
        ; it is selected on release, like an inactive sticky.
        SetLastGlobal(key)
        GlobalTileSelected := false
    }
    if (onDot)
        clickedColor := ResolvePadDotColor(key)
    PadGesture := NewPadGesture(key, action, pressX, pressY, grabX, grabY, clickedColor, isPad)
    ; A pad not in use (the Global square until it has been selected, like an inactive sticky):
    ; a press on the dot allows an immediate drag, applied on release together with the selection
    ; ("selectDrag"); a press elsewhere only selects. A pad in use: zone = its color, dot = drag.
    if (action = "selectDrag" || action = "drag") {
        SetTimer HideXYColorSquare, 0
        SetTimer TrackPadGesture, 15
    }
    if (action != "select")
        ShowPadDragGuard(key)
    DllCall("SetCapture", "Ptr", hwnd)
	RaiseBigStickyOverlays()
    SetTimer RaiseBigStickyOverlays, -30
    return action
}

GetPadColorAtPoint(key, x, &isDot := false)
{
    global BigStickyWindows, PadLastClickKey, PadLastClickZone

    isDot := IsPressOnPadDot(key)
    if (isDot) {
        PadLastClickKey := key, PadLastClickZone := ""      ; the dot is not a zone: the target stays
        return ResolvePadDotColor(key)
    }
    surface := GetPadSurface(key)
    if !IsObject(surface)
        return ""
    pctX := Max(0, Min(100, (x - surface.x) / surface.size * 100))
    return GetPadZoneColorAt(key, pctX, &isInfluence)
}

PadMouseUp()
{
    global PadGesture
    global BigStickyMove, CommandStripAction

    HidePadDragGuard()
    DllCall("ReleaseCapture")
    SetTimer ClearPadGestureTip, 0
    ToolTip()                                     ; value tooltip stops as soon as the click is released
    if (IsObject(PadGesture) && PadGesture.moved)
        SetTimer HideXYColorSquare, -500
    if (IsMixGestureActive()) {
        FinishMixGesture()
        return 0
    }
    if (IsObject(BigStickyMove)) {
        FinishBigStickyMove()
        return 0
    }
    if (CommandStripAction != "") {
        action := CommandStripAction
        CommandStripAction := ""
        RunCommandStripAction(action)
        return 0
    }
    ; Taken and emptied together: the timer and the release message may both end the same gesture
    gesture := PadGesture, PadGesture := ""
    if (!IsObject(gesture))
        return
    key := gesture.key
    action := gesture.action
    clickedColor := gesture.color
    SetTimer TrackPadGesture, 0

    if (action = "delete") {
        if (IsGlobalKey(key))
            DeleteGlobalTile(key)
        else
            DeleteStickyPadLocal(key)             ; local only: the brush stays in Favorites > Sticky (see CleanStickyFavorites)
        return 0
    }
    if (action = "edit") {
        RunStickyAction("stickyEdit")
        return 0
    }
    if (action = "color") {
        if (!gesture.moved)
            SelectPadColor(key, clickedColor, GetNavWindowHwnd())
        return 0
    }
    if (action = "select" || !gesture.moved) {
        if (gesture.onPad) {
            SelectPadColor(key, clickedColor, GetNavWindowHwnd())
        } else if (IsGlobalKey(key)) {
            SetLastGlobal(key)
            SelectLastGlobal(clickedColor)
        } else {
            targetHwnd := GetNavWindowHwnd()
            SetTimer (*) => RecallStickyBrush(key, targetHwnd, false, clickedColor), -1
        }
        return 0
    }
    if (action = "selectDrag") {
        ; Dragged on an inactive sticky: keep the new values, then select it (the recall
        ; writes the stored water/opacity into the brush).
        SaveStickyPresets()
        if (IsGlobalKey(key)) {
            ; Global : applies its color, then its (dragged) water/opacity.
            SelectPadColor(key, clickedColor, GetNavWindowHwnd())
            return 0
        }
        targetHwnd := GetNavWindowHwnd()
        SetTimer (*) => RecallStickyBrush(key, targetHwnd, false, clickedColor), -1
        return 0
    }
    FinishPadGesture(key)
    return 0
}

; ---- Pen: presses that Windows sends no message for ----

; Pen safety net. Light 30 ms poll: the idle path is a single GetAsyncKeyState call.
; No conditional hotkeys (they make the input hook wait for the busy script thread,
; which slows down the physical clicks sent during a sticky recall).
PadPollClick()
{
    static wasDown := false, fallbackActive := false, target := 0, lp := 0, pressTick := 0
    global StickyDisplayMode, PadPressTick, RecallDepth, MiniGlobalPadVisible, MiniPadVisible

    down := IsPhysicalLButtonDown()
    if (!down && !wasDown)
        return
    if (down && !wasDown) {                       ; press
        wasDown := true
        target := 0, fallbackActive := false
        ; Big mode, or Mini mode with its Global pad shown (the only Mini pad served by the Big gestures)
        if ((StickyDisplayMode != "Big" && !MiniGlobalPadVisible && !MiniPadVisible) || RecallDepth > 0)
            return
        pressTick := A_TickCount
        PadPressTick := pressTick
        target := PadFindPressTarget(&lp)
        return
    }
    if (down) {                                   ; held
        if (target && !fallbackActive && RecallDepth = 0 && A_TickCount - pressTick >= 60
            && !PadMessageSeen()) {
            fallbackActive := true
            PadMouseDown(target, lp)
        }
        return
    }
    wasDown := false                              ; release
    t := target, wasFallback := fallbackActive
    target := 0, fallbackActive := false
    ; A press started by the fallback is also ended here: PadMouseDown sets PadMsgTick, so PadMessageSeen is true
    if (!t || RecallDepth > 0 || (!wasFallback && PadMessageSeen()))
        return
    if (!wasFallback)                             ; short click: released before the 60 ms check
        PadMouseDown(t, lp)
    PadMouseUp()
}

; Safety net for the pen, without polling: triggered by the
; ~*LButton hotkeys (event-driven). If no Windows message was processed for the press,
; we start the click on the big square ourselves.
PadFindPressTarget(&lParam)
{
    global PadHwndKeys, PadLabelKeys

    lParam := 0
    MouseGetPos(&mx, &my, &winHwnd, &ctlHwnd, 2)
    winHwnd := GetPressWindow(winHwnd)
    for h in [ctlHwnd, winHwnd] {
        if (h && (PadHwndKeys.Has(h) || PadLabelKeys.Has(h) || IsCommandStripWindow(h))) {
            if IsCommandStripWindow(h) {
                try {
                    WinGetPos(&wx, &wy, , , "ahk_id " . h)
                    lParam := (((my - wy) & 0xFFFF) << 16) | ((mx - wx) & 0xFFFF)
                }
            }
            return h
        }
    }
    return 0
}

; True if a Windows mouse-down message was processed for the current press.
; Order-independent: the message may arrive just before or just after the hotkey.
PadMessageSeen()
{
    global PadMsgTick, PadPressTick
    return PadMsgTick && Abs(PadMsgTick - PadPressTick) <= 200
}

; ---- Press on a pad, and drag of its dot ----

; A press on a pad that waits for its release (click, edit, delete, drag), for the global PadGesture.
; Same object for a press on a pad (PadMouseDown) and a drag from a Mini tile (ActivateMiniTilePadGesture).
NewPadGesture(key, action, startX, startY, grabX, grabY, color, onPad)
{
    return {
        key: key,
        action: action,             ; from PadPressAction: edit, delete, select, selectDrag, color, drag
        startX: startX,             ; press point
        startY: startY,
        grabX: grabX,               ; from the center of the dot to the press point
        grabY: grabY,
        color: color,               ; color under the press
        onPad: onPad,               ; false: label or Mini tile
        moved: false,               ; true once the drag has passed the click threshold
        gap: "",                    ; once the soft start is over: from the dot to the pointer (TrackPadGesture, PadGapMove)
        axisLock: ""                ; Shift held during the drag: the lock on one axis (TrackPadGesture)
    }
}

; True while a press on a pad waits for its release (click, edit, delete, drag; not the mix gesture).
; Uses the logical button state too: with a pen the physical state (IsPointerButtonDown) can read "up"
; during the whole drag.
IsPadGestureActive()
{
    global PadGesture

    return IsObject(PadGesture) && IsLButtonDown()
}

TrackPadGesture()
{
    global PadGesture
    global OpacityMaxAtTop, PadDragSoftStart
    global DotDiameter, DotOuterWidth
    gesture := PadGesture             ; local copy: a release during this call empties the global
    if (!IsObject(gesture) || gesture.action = "select")
        return
    if !IsLButtonDown() {
        SetTimer TrackPadGesture, 0
        return PadMouseUp()
    }
    MouseGetPos &mx, &my
    key := gesture.key
    padSurface := GetPadSurface(key)      ; Big pad, or the Mini Global pad
    size := padSurface.size
    zoneSize := size - 2
    ; Click/drag safety: below this total movement (|dx| + |dy|, in px) the press stays a plain click,
    ; so the dot does not move. Raise it to tolerate more hand shake, lower it for a more reactive drag.
    ; Latched: once the threshold has been crossed it no longer applies, so coming back over the start point does not freeze the dot.
    if (!gesture.moved && Abs(mx - gesture.startX) + Abs(my - gesture.startY) < PadDragSoftStart.deadZone)
        return
    firstMove := !gesture.moved
    gesture.moved := true
    ; Soft start (rule: PadSoftStart), then the dot follows with a gap that only closes on the way back (PadGapMove).
    px := mx, py := my
    if (IsObject(gesture.gap)) {
        gesture.gap := PadGapMove(gesture.gap, mx, my, PadDragSoftStart.back)
        px -= gesture.gap.x, py -= gesture.gap.y
    } else {
        soft := PadSoftStart(mx - gesture.startX, my - gesture.startY, PadDragSoftStart)
        px := gesture.startX + soft.x, py := gesture.startY + soft.y
        if (soft.done)
            gesture.gap := {x: mx - px, y: my - py, mouseX: mx, mouseY: my}
    }
    zx := px - gesture.grabX - (padSurface.x + 1)
    zy := py - gesture.grabY - (padSurface.y + 1)
    pctX := Max(0, Min(100, zx / zoneSize * 100))
    pctY := Max(0, Min(100, zy / zoneSize * 100))
    if GetKeyState("Shift", "P") {
        if (!IsObject(gesture.axisLock)) {
            startValues := GetPadValues(key)
            dotPctX := PadWaterToPct(startValues.water), dotPctY := PadOpacityToPct(startValues.opacity, OpacityMaxAtTop)
            ; Shift held from the start: the lock counts from the press. Pressed later: from the current positions.
            gesture.axisLock := firstMove
                ? PadAxisLockStart(gesture.startX, gesture.startY, dotPctX, dotPctY, true)
                : PadAxisLockStart(mx, my, dotPctX, dotPctY, false)
        }
        locked := PadAxisLockMove(gesture.axisLock, mx, my, pctX, pctY)
        gesture.axisLock := locked.lock
        pctX := locked.pctX, pctY := locked.pctY
    } else {
        gesture.axisLock := ""
    }
    water := PadPctToWater(pctX)
    opacity := PadPctToOpacity(pctY, OpacityMaxAtTop)
    ; brush without Water field: the water of the pad does not move (Sticky: 0, centered; Global: its own value)
    noWaterTile := IsGlobalKey(key) ? CurrentToolHasNoWater() : GetPadValues(key).water = 0
    if (noWaterTile)
        water := GetPadValues(key).water
    bigDot := SetPadValues(key, water, opacity)
    RaisePadDragGuard()
    bannerColor := ResolvePadDotColor(key)
    ShowXYColorSquare(opacity, "waterOpacityPad", bannerColor)
    ; shown right under the dot, roughly centered on it
    ToolTip((noWaterTile ? "" : "Water " . water . "  /  ") . "Opacity " . opacity
        , Integer(bigDot.centerX) - 65, Integer(bigDot.centerY) + DotDiameter // 2 + DotOuterWidth + 6)
    SetTimer ClearPadGestureTip, 0
    SetTimer ClearPadGestureTip, -1200
}

ClearPadGestureTip()
{
    ToolTip()
}

FinishPadGesture(key)
{
    global LastGlobalKey
    global ActiveStickyKey
    if (key = LastGlobalKey) {
        if (HasOpacityField()) {        ; the Water field may not exist (pencil...)
            values := GetPadValues(key)
            WriteBrushValues(values.water, values.opacity)
        }
    } else if (key = ActiveStickyKey && IsObject(info := GetStickyInfo(key))) {
        SetPropsElementsForCategory(info.category)
        values := GetPadValues(key)
        WriteBrushValues(values.water, values.opacity)
    }
    SaveStickyPresets()
}

; ---- Drag from a Mini tile ----

BeginMiniTilePadGesture(gesture)
{
    global StickyTileMouseKey, StickyTilePendingAction, MiniTilePadGesture

    if (!IsObject(gesture) || gesture.phase != "pending" || gesture.released
        || !IsPhysicalLButtonDown())
        return
    if (!IsObject(MiniTilePadGesture) || MiniTilePadGesture.token != gesture.token)
        return
    gesture.phase := "activating"
    if (StickyTileMouseKey = gesture.key)
        StickyTilePendingAction := "mini-pad-gesture"
    SetTimer (*) => ActivateMiniTilePadGesture(gesture), -1
}

TrackMiniTilePadGesture()
{
    global MiniTilePadGesture, MiniTilePadGestureDragThreshold, MiniTilePadGestureHoldMs

    gesture := MiniTilePadGesture
    if (!IsObject(gesture)) {
        SetTimer TrackMiniTilePadGesture, 0
        return
    }
    if (gesture.phase != "pending") {
        SetTimer TrackMiniTilePadGesture, 0
        return
    }
    if (!IsPhysicalLButtonDown()) {
        if (IsObject(MiniTilePadGesture) && MiniTilePadGesture.token = gesture.token) {
            MiniTilePadGesture := ""
            HidePadDragGuard()
        }
        SetTimer TrackMiniTilePadGesture, 0
        return
    }

    MouseGetPos &x, &y
    if (!IsObject(MiniTilePadGesture) || MiniTilePadGesture.token != gesture.token)
        return
    moved := Max(Abs(x - gesture.startX), Abs(y - gesture.startY))
    if (moved >= MiniTilePadGestureDragThreshold
        || A_TickCount - gesture.startedTick >= MiniTilePadGestureHoldMs)
        BeginMiniTilePadGesture(gesture)
}

ActivateMiniTilePadGesture(gesture)
{
    global StickyDisplayMode, MiniPadVisible, LastStickyKey, LastStickyUsed, ActiveStickyKey
    global MiniTilePadGesture, StickyTileMouseKey, StickyTilePendingAction
    global PadGesture, MiniPadPreviewKey, PadDragGuards
    global GlobalTileSelected, LastGlobalKey, MiniGlobalPadVisible

    key := gesture.key
    if (!IsObject(MiniTilePadGesture) || MiniTilePadGesture.token != gesture.token)
        return
    SetTimer TrackMiniTilePadGesture, 0
    try {
        isGlobal := IsGlobalKey(key)
        if (StickyDisplayMode != "Mini" || !(isGlobal || HasStickyOrigin(key))) {
            CancelMiniTilePadGesturePreview(gesture)
            return
        }
        ; The drag now shows the pad itself (redrawn once, by RefreshPads below)
        ClearMiniPadPreviewTarget()
        MiniPadPreviewKey := ""
        gesture.previousSourceKey := LastStickyKey
        gesture.previousSourceUsed := LastStickyUsed
        if (isGlobal) {
            ; The Global pad shows the pressed Global (its values are the live ones); it is selected on release.
            gesture.previousGlobalKey := LastGlobalKey
            gesture.previousGlobalSelected := GlobalTileSelected
            if (!IsGlobalSelected(key)) {
                SetLastGlobal(key)
                GlobalTileSelected := false
            }
        } else
            SetLastStickyKey(key)
        RefreshPads()
        if (!MiniPadVisible || (isGlobal ? !MiniGlobalPadVisible : LastStickyKey != key)) {
            CancelMiniTilePadGesturePreview(gesture, "Mini pad is not ready for this tile.")
            return
        }
        if (!isGlobal)
            MoveDotToPad(true)
        if (gesture.released || !IsPhysicalLButtonDown()) {
            ; released before the pad was ready: a plain tile click
            MiniTilePadGesture := ""
            HidePadDragGuard()              ; before the selection, which may click in Rebelle
            targetHwnd := gesture.targetHwnd
            SetTimer (*) => (isGlobal ? SelectGlobalTile(key) : RecallStickyBrush(key, targetHwnd)), -1
            return
        }
        dot := GetPadDot(key)
        if (!IsObject(dot)) {
            CancelMiniTilePadGesturePreview(gesture, "Mini pad is not ready for this tile.")
            return
        }
        ; The press now belongs to the Big pad gesture: same engine as a drag started on the pad dot. The grab
        ; offset keeps the dot where it is (the drag is relative to the press point on the tile); an inactive
        ; Sticky keeps the dragged values, then is selected on release (the recall writes them into the brush).
        action := (isGlobal ? IsGlobalSelected(key) : key = ActiveStickyKey) ? "drag" : "selectDrag"
        dotColor := ResolvePadDotColor(key)
        StickyTileMouseKey := "", StickyTilePendingAction := ""
        PadGesture := NewPadGesture(key, action, gesture.startX, gesture.startY
            , gesture.startX - dot.centerX, gesture.startY - dot.centerY, dotColor, false)
        MiniTilePadGesture := ""
        SetTimer HideXYColorSquare, 0
        ; Shown at the press and kept: only raised above the redrawn pads
        if (PadDragGuards.Length)
            RaisePadDragGuard()
        else
            ShowPadDragGuard(key)
        SetTimer TrackPadGesture, 15
    } catch as err {
        CancelMiniTilePadGesturePreview(gesture)
        ShowOSD("Mini pad drag could not start:`n" . err.Message, 3500)
    }
}

; The press ended (or the pad could not be prepared) before the drag took over: the previous pad is restored.
CancelMiniTilePadGesturePreview(gesture, message := "")
{
    global MiniTilePadGesture, StickyDisplayMode, GlobalTileSelected

    SetTimer TrackMiniTilePadGesture, 0
    HidePadDragGuard()
    HideXYColorSquare()
    if (gesture.HasOwnProp("previousSourceKey")) {
        SetLastStickyKey(gesture.previousSourceKey, gesture.previousSourceUsed)
        if (gesture.HasOwnProp("previousGlobalKey")) {      ; a Global tile was pressed: the previous Global comes back
            SetLastGlobal(gesture.previousGlobalKey)
            GlobalTileSelected := gesture.previousGlobalSelected
        }
        if (StickyDisplayMode = "Mini")
            RefreshPads()
        MoveDotToPad(true)
    }
    if (IsObject(MiniTilePadGesture) && MiniTilePadGesture.token = gesture.token)
        MiniTilePadGesture := ""
    if (message != "")
        ShowOSD(message, 3000)
}

; ---- Mix gesture: one tracking for the Big pads and the Mini pad ------------------------------------
; Pours the origin or the influence color into the result of the pad.
; key = the pad (Big, Mini Global or Mini Sticky), hwnd = its window, captured.
IsMixGestureActive()
{
    global MixGesture
    return IsObject(MixGesture)
}

BeginMixGesture(key, hwnd)
{
    global MixGesture
    global StickyPaletteSelectionKey, StickyPaletteSelectionColor

    GetPadMixEnds(key, &origin, &current)
    influence := current
    if (HasPadInfluence(key))
        influence := NormalizeHexColor(GetPadInfluence(key))
    MouseGetPos &startX
    MixGesture := {
        key: key,
        originColor: origin,        ; left zone, poured in by a drag to the right
        influenceColor: influence,  ; right zone, poured in by a drag to the left
        baseColor: current,         ; result at the press: every mix of the drag starts from it
        mixColor: current,          ; result shown now
        startX: startX,
        moved: false,               ; true once the drag has left the dead zone
        lastRate: 2                 ; impossible rate: forces the first update (rates are in -1..1)
    }
    if (StickyPaletteSelectionKey = key)
        StickyPaletteSelectionKey := "", StickyPaletteSelectionColor := ""
    try ShowPadDragGuard(key)         ; nothing reaches the canvas during the drag
    DllCall("SetCapture", "Ptr", hwnd)
    SetTimer TrackMixGesture, 15
    RaiseBigStickyOverlays()
    SetTimer RaiseBigStickyOverlays, -30
}

TrackMixGesture()
{
    global MixGesture, LiveZoneEnabled
    global PadMixDeadZone, PadMixSpan, PadMixCurve

    gesture := MixGesture             ; local copy: a release during this call empties the global
    if (!IsObject(gesture)) {
        SetTimer TrackMixGesture, 0
        return
    }
    if !IsLButtonDown() {
        SetTimer TrackMixGesture, 0
        return PadMouseUp()           ; releases the capture and the guard, then FinishMixGesture
    }
    MouseGetPos &mx
    dx := mx - gesture.startX
    if (!gesture.moved) {
        if (Abs(dx) < PadMixDeadZone)
            return                          ; still a tap: nothing changes
        gesture.moved := true
    }
    ; Direction of the drag = what is poured into the result: LEFT = the influence (the zone on the right
    ; flows toward the result), RIGHT = the origin (the zone on the left flows toward it).
    rate := PadMixRate(dx, PadMixDeadZone, UiPadSize() * PadMixSpan, PadMixCurve)
    if (rate = gesture.lastRate)
        return
    gesture.lastRate := rate
    mix := ComputeMultiMix(gesture.baseColor, gesture.originColor, gesture.influenceColor, rate)
    gesture.mixColor := mix
    ApplyPadMix(gesture.key, gesture.influenceColor, mix)       ; the right half shows the mix; Rebelle is not touched yet
    RememberPadDotColor(gesture.key, mix)
    tip := (rate < 0 ? "Origin " . Round(-rate * 100) : "Influence " . Round(rate * 100)) . " %"
    UpdatePadColor(gesture.key, mix)
    if (LiveZoneEnabled)
        ShowPadLiveZones()                  ; live follows the mix: the sync is stopped while the mouse button is down
    surface := GetPadSurface(gesture.key)
    if IsObject(surface)
        ToolTip(tip, surface.x + surface.size // 2 - 40, surface.y + surface.size + 6)
}

; Called by PadMouseUp when the button is released.
FinishMixGesture()
{
    global MixGesture

    SetTimer TrackMixGesture, 0
    if (!IsObject(MixGesture))
        return
    gesture := MixGesture, MixGesture := ""
    if (!gesture.moved) {
        return                              ; a tap: nothing happened, the sync stays as it was
    }
    ApplyPadMix(gesture.key, gesture.influenceColor, gesture.mixColor)
    RememberPadDotColor(gesture.key, gesture.mixColor)
    SaveStickyPresets()
    CommitPadMix(gesture.key, gesture.mixColor)      ; the mix goes into Rebelle
}

; ---- Move of the palettes (Ctrl + drag) ----

; Ctrl + drag of the Mini palette or of the Big block, for the globals StickyTileMove / BigStickyMove.
; originX / originY: position of the palette at the press.
NewPaletteMove(originX, originY)
{
    MouseGetPos &startX, &startY
    return {startX: startX, startY: startY, originX: originX, originY: originY}
}

BeginStickyTileMove()
{
    global StickyTileMove, StickyTileX, StickyTileY

    StickyTileMove := NewPaletteMove(StickyTileX, StickyTileY)
    SetTimer TrackStickyTileMove, 20
}

TrackStickyTileMove()
{
    global StickyTileMove, StickyTileX, StickyTileY

    move := StickyTileMove            ; local copy: a release during this call empties the global
    if (!IsObject(move))
        return
    if (!GetKeyState("LButton") && !GetKeyState("LButton", "P")) {
        FinishStickyTileMove()
        return
    }

    MouseGetPos &x, &y
    StickyTileX := move.originX + x - move.startX
    StickyTileY := move.originY + y - move.startY
    RefreshPads()
}

FinishStickyTileMove()
{
    global StickyTileMove

    if (!IsObject(StickyTileMove))
        return
    StickyTileMove := ""
    SetTimer TrackStickyTileMove, 0
    SaveStickyPresets()
}

BeginBigStickyMove()
{
    global BigStickyMove, BigStickyX, BigStickyY

    BigStickyMove := NewPaletteMove(BigStickyX, BigStickyY)
    SetTimer TrackBigStickyMove, 20
}

TrackBigStickyMove()
{
    global BigStickyMove, BigStickyX, BigStickyY, BigStickyAnchorMon

    move := BigStickyMove             ; local copy: a release during this call empties the global
    if (!IsObject(move))
        return
    if !IsLButtonDown() {
        FinishBigStickyMove()
        return
    }
    MouseGetPos &x, &y
    desiredX := move.originX + x - move.startX
    desiredY := move.originY + y - move.startY
    if IsObject(BigStickyAnchorMon) {
        BigStickyX := Max(BigStickyAnchorMon.l, Min(desiredX, BigStickyAnchorMon.r - UiBigBlockW()))
        BigStickyY := Max(BigStickyAnchorMon.t, Min(desiredY, BigStickyAnchorMon.b - UiBigBlockH()))
    } else {
        BigStickyX := desiredX, BigStickyY := desiredY
    }
    RefreshBigStickyGroup()
}

FinishBigStickyMove()
{
    global BigStickyMove

    if (!IsObject(BigStickyMove))
        return
    BigStickyMove := ""
    SetTimer TrackBigStickyMove, 0
    SaveStickyPresets()
}

; ---- Hover ----

StickyTileMouseMove(wParam, lParam, msg, hwnd)
{
    global StickyTileControls, StickyTileHoverKey, StickyTileHoverTipVisible
    global PadHwndKeys, PadLabelKeys

    hwnd := GetPressWindow(hwnd)
    if (PadHwndKeys.Has(hwnd) || PadLabelKeys.Has(hwnd) || IsCommandStripWindow(hwnd)) {
        EndMiniPadPreview()                 ; on a pad: the pads in use come back at once
        PadMouseMove(hwnd)
        return
    }

    key := GetStickyHoverKeyFromControl(hwnd)
    if (key = "")
        return
    if (key = StickyTileHoverKey)
        return

    StickyTileHoverKey := key
    if (StickyTileHoverTipVisible) {
        ToolTip()
        StickyTileHoverTipVisible := false
    }
    SetTimer ShowStickyTileHoverTip, 0
    SetTimer ShowStickyTileHoverTip, -450
    SetTimer TrackStickyTileHover, 50
    TargetMiniPadPreview(hwnd)
}

PadMouseMove(hwnd)
{
    global PadHwndKeys, PadLabelKeys, PadHoverKey
    global PadHoverTipVisible, PadHoverAction, PadHoverActionTipVisible
    if IsCommandStripWindow(hwnd) {
        MouseGetPos &mx, &my
        WinGetPos(&x, &y,,, "ahk_id " . GetCommandStripGui(hwnd).Hwnd)
        stripM := CmdStripMargin(GetCommandStripGui(hwnd).Hwnd)
        x += stripM, y += stripM
        action := GetCommandStripAction(mx - x, my - y)
        if (action != PadHoverAction) {
            PadHoverAction := action
            if (PadHoverTipVisible || PadHoverActionTipVisible)
                HidePadHoverTip()
            PadHoverTipVisible := false, PadHoverActionTipVisible := false
            SetTimer ShowPadHoverTip, 0
            SetTimer ShowPadHoverTip, -800
        }
        SetTimer TrackPadHover, 50
        return
    }
    if (!PadHwndKeys.Has(hwnd) && !PadLabelKeys.Has(hwnd))
        return
    key := PadHwndKeys.Has(hwnd) ? PadHwndKeys[hwnd] : PadLabelKeys[hwnd]
    if (key = PadHoverKey)
        return
    PadHoverKey := key
    PadHoverAction := ""
    if (PadHoverTipVisible || PadHoverActionTipVisible)
        HidePadHoverTip()
    PadHoverTipVisible := false, PadHoverActionTipVisible := false
    SetTimer ShowPadHoverTip, 0
    SetTimer ShowPadHoverTip, -450
    SetTimer TrackPadHover, 50
}

TrackPadHover()
{
    global PadHwndKeys, PadLabelKeys, PadHoverKey
    global PadHoverAction, PadHoverActionTipVisible

    panel := GetCommandStripUnderMouse(&my, &panelY)
    if (IsObject(panel) && !GetKeyState("LButton", "P")) {
        action := GetCommandStripAction(GetCommandStripLocalX(panel), my - panelY)
        if (action != PadHoverAction) {
            PadHoverAction := action
            HidePadHoverTip()
            SetTimer ShowPadHoverTip, 0
            SetTimer ShowPadHoverTip, -450
        } else if (PadHoverActionTipVisible) {
            PositionPadHoverTip(panel)
        }
        return
    }
    SetTimer TrackPadHover, 0
    SetTimer ShowPadHoverTip, 0
    PadHoverKey := "", PadHoverAction := ""
    HidePadHoverTip()
}

TrackStickyTileHover()
{
    global StickyTileControls, StickyTileHoverKey, StickyTileHoverTipVisible, MiniTilePadGesture

    if (IsObject(MiniTilePadGesture))       ; a tile is pressed: the canvas guard hides it from the pointer
        return
    MouseGetPos(, , , &controlHwnd, 2)
    key := GetStickyHoverKeyFromControl(controlHwnd)
    TargetMiniPadPreview(controlHwnd)
    if (key = "") {
        SetTimer TrackStickyTileHover, 0
        SetTimer ShowStickyTileHoverTip, 0
        StickyTileHoverKey := ""
        if (StickyTileHoverTipVisible) {
            ToolTip()
            StickyTileHoverTipVisible := false
        }
        return
    }

    if (key != StickyTileHoverKey) {
        StickyTileHoverKey := key
        if (StickyTileHoverTipVisible) {
            ToolTip()
            StickyTileHoverTipVisible := false
        }
        SetTimer ShowStickyTileHoverTip, 0
        SetTimer ShowStickyTileHoverTip, -450
    }
}

; ---- Preview of a pad while its Mini tile is hovered: shown only, never selected ----------------------
; The window under the pointer decides the next preview: a tile = its pad, anything else = the pads in use.
TargetMiniPadPreview(hwnd)
{
    global StickyTileControls, MiniPadPreviewTarget, MiniPadPreviewDelayMs

    key := StickyTileControls.Has(hwnd) ? StickyTileControls[hwnd] : ""
    if (key = MiniPadPreviewTarget)
        return
    MiniPadPreviewTarget := key
    SetTimer ApplyMiniPadPreview, -MiniPadPreviewDelayMs
}

ApplyMiniPadPreview()
{
    global MiniPadPreviewTarget, MiniPadPreviewDelayMs, RecallDepth

    ; Button held (click, drag) or recall in progress: tried again later
    if (IsLButtonDown() || RecallDepth > 0) {
        SetTimer ApplyMiniPadPreview, -MiniPadPreviewDelayMs
        return
    }
    ShowMiniPadPreview(MiniPadPreviewTarget)
}

; Back to the pads in use, without delay.
EndMiniPadPreview()
{
    ClearMiniPadPreviewTarget()
    ShowMiniPadPreview("")
}

ClearMiniPadPreviewTarget()
{
    global MiniPadPreviewTarget

    MiniPadPreviewTarget := ""
    SetTimer ApplyMiniPadPreview, 0
}
