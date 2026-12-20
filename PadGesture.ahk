; PadGesture.ahk - decision of the pad gestures. Pure: no Map, no window, no key read, no timer.
;
; A press (one table for Mini and Big): {surface, alt, ctrl, shift, mode, ...}
;   surface         : "live"      live zone under a pad (Mini or Big)
;                     "strip"     command strip (+ / edit / - / spread), Big or Mini
;                     "pad"       pad surface (Big squares, Mini Global pad, Mini Sticky pad)
;                     "label"     label of a pad (number / G square, name capsule)
;                     "tile"      color tile of the Mini palette
;                     "tileLabel" brush name above the tiles of the Mini palette
;   alt, ctrl, shift: modifier keys held at the press
;   mode            : "Mini" | "Big" (display mode)
;   double          : the press is the second click of a double click
;   isGlobal        : the pad is a Global
;   selected        : the pad is in use: the active Sticky, or the Global that is last and selected
;                     (a Global that is not the last one counts as not selected)
;   onOrdinal       : the press is on the number / G square of the pad
;   influenceTarget : the pad can take an influence drag (IsPadInfluenceTarget)
;   hasPad          : the tile has a pad (a Sticky origin, or a Global)
;   onDotPipette    : on the dot, as the pipette sees it (pipette takes color + water + opacity)
;   onDotInfluence  : on the dot, as the influence sees it (Shift on the dot = axis lock, no influence)
;   onDotDrag       : on the dot, as the drag sees it (grab of the dot)
; Missing fields count as false / "".
;
; Actions:
;   "none"         nothing (the press goes on to Windows when the caller does not take it)
;   "liveSelect"   targeted zone = live, Rebelle gets the live color
;   "livePipette"  pipette of the live color
;   "movePalette"  Ctrl + drag moves the Mini palette
;   "moveBig"      Ctrl + drag moves the Big block
;   "command"      command strip (its zone is decided by GetCommandStripAction)
;   "edit"         Shift + click on the number of the pad in use = edit (on release)
;   "influence"    influence drag
;   "delete"       Ctrl + Alt + click = delete (on release)
;   "pipette"      pipette of the color only
;   "pipetteDot"   pipette of the dot: color + water + opacity
;   "select"       selects the pad (on release)
;   "selectDrag"   pad not in use, press on its dot: drag allowed, selection on release
;   "color"        pad in use, press on a zone: that zone's color
;   "drag"         pad in use, press on its dot: water / opacity drag
;   "miniGesture"  Mini tile: select on release, or a drag on the pad (TrackMiniTilePadGesture)

PadPressAction(press)
{
    surface := PadPressField(press, "surface")
    alt := PadPressField(press, "alt"), ctrl := PadPressField(press, "ctrl"), shift := PadPressField(press, "shift")

    ; A double click is a fast second press: Big takes it only when a modifier decides the gesture
    if (PadPressField(press, "double")) {
        if (surface = "pad" || surface = "label") {
            if (!shift && !alt)
                return "none"
        } else if (surface != "tile")
            return "none"
    }

    switch surface {
        case "live":
            ; Alt + click = pipette of the live color (Ctrl + Alt: nothing)
            if (alt)
                return ctrl ? "none" : "livePipette"
            return "liveSelect"

        case "tileLabel":
            ; A label only serves as a handle
            return ctrl ? "movePalette" : "none"

        case "tile":
            if (alt)
                return ctrl ? "delete" : "pipette"
            if (ctrl)
                return "movePalette"
            if (PadPressField(press, "mode") = "Mini" && PadPressField(press, "hasPad"))
                return "miniGesture"
            return "select"

        case "pad", "label", "strip":
            return PadPressActionSurface(press, surface, alt, ctrl, shift)
    }
    return "none"
}

; Pads, labels and command strip (Big, and the Mini pads served by the Big gestures)
PadPressActionSurface(press, surface, alt, ctrl, shift)
{
    if (ctrl && !alt)                                        ; Ctrl + Alt = delete, below
        return PadPressField(press, "mode") = "Mini" ? "movePalette" : "moveBig"
    if (surface = "strip")
        return "command"

    isPad := (surface = "pad")
    selected := PadPressField(press, "selected")
    ; Shift + number: edit on the pad in use; nothing on another pad (a recall with Shift held
    ; would multi-select in Rebelle's Favorites)
    if (shift && !isPad && PadPressField(press, "onOrdinal")) {
        if (selected)
            return "edit"
        if (!alt)                                            ; Alt (pipette / delete) is kept below
            return "none"
    }
    if (shift && isPad && !PadPressField(press, "onDotInfluence") && PadPressField(press, "influenceTarget")
        && (!PadPressField(press, "isGlobal") || selected))
        return "influence"
    if (alt) {
        if (ctrl)
            return "delete"
        return (isPad && PadPressField(press, "onDotPipette")) ? "pipetteDot" : "pipette"
    }

    onDot := PadPressField(press, "onDotDrag")
    if (!selected)
        return onDot ? "selectDrag" : "select"           ; the label selects; the dot keeps priority
    if (onDot)
        return "drag"
    return isPad ? "color" : "select"
}

PadPressField(press, name) => press.HasOwnProp(name) ? press.%name% : ""
