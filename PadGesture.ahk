; PadGesture.ahk - decision of the pad gestures. Pure: no Map, no window, no key read, no timer.
;
; A press (one table for Mini and Big): {surface, alt, ctrl, shift, mode, ...}
;   surface         : "live"      live zone under a pad (Mini or Big)
;                     "strip"     command strip (G / B / edit / delete / spread), Big or Mini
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
;   canMix          : the pad can take a mix gesture (IsPadMixable)
;   hasPad          : the tile has a pad (a Sticky origin, or a Global)
;   onDotPipette    : on the dot, as the pipette sees it (pipette takes color + water + opacity)
;   onDotMix        : on the dot, as the mix gesture sees it (Shift on the dot = axis lock, no mix)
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
;   "mix"          mix gesture: Shift + drag pours the origin or the influence into the result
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
    if (shift && isPad && !PadPressField(press, "onDotMix") && PadPressField(press, "canMix")
        && (!PadPressField(press, "isGlobal") || selected))
        return "mix"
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

; Start of a dot drag: travel of the dot {x, y} for a travel of the pointer (dx, dy, in px, from the press).
; soft = {deadZone, speed, fine, ramp}: no move in the dead zone, then "speed" over "fine" px, then up to speed 1
; over "ramp" px. Never faster than the pointer. done: speed 1 reached, PadGapMove takes over.
PadSoftStart(dx, dy, soft)
{
    dist := Abs(dx) + Abs(dy)
    past := dist - soft.deadZone
    if (past <= 0)
        return {x: 0, y: 0, done: false}
    inFine := Min(past, soft.fine)
    inRamp := Max(0, Min(past - soft.fine, soft.ramp))
    atFullSpeed := Max(0, past - soft.fine - soft.ramp)
    travel := (inFine + inRamp) * soft.speed + atFullSpeed
    if (inRamp > 0)
        travel += (1 - soft.speed) * inRamp ** 2 / (2 * soft.ramp)
    k := travel / dist
    return {x: dx * k, y: dy * k, done: past >= soft.fine + soft.ramp}
}

; After the soft start, the pointer moves: new gap {x, y, mouseX, mouseY} (from the dot to the pointer, and the
; last pointer, in px). Going on: same gap. Coming back toward the dot: the dot moves at the speed "back" and the gap
; closes, then both move together. Each axis on its own.
PadGapMove(gap, mouseX, mouseY, back)
{
    return {x: PadGapAxis(gap.x, mouseX - gap.mouseX, back)
        , y: PadGapAxis(gap.y, mouseY - gap.mouseY, back)
        , mouseX: mouseX, mouseY: mouseY}
}

PadGapAxis(gap, move, back)
{
    if (gap * move >= 0)
        return gap
    closed := Min(Abs(gap), Abs(move) * (1 - back))
    return gap > 0 ? gap - closed : gap + closed
}

; Axis lock of a dot drag (Shift held): only one axis moves, the other one keeps its value.
; mouseX, mouseY: pointer (px) the choice of the axis counts from; dotPctX, dotPctY: place of the dot (%);
; fromPress: Shift held from the start of the drag, the pointer given is the press point.
PadAxisLockStart(mouseX, mouseY, dotPctX, dotPctY, fromPress)
{
    ; pctX, pctY: place on the pad the travel counts from (at the press: the dot itself)
    return {axis: "", fromPress: fromPress, mouseX: mouseX, mouseY: mouseY
        , pctX: dotPctX, pctY: dotPctY, dotPctX: dotPctX, dotPctY: dotPctY}
}

; The pointer moves (px, and place on the pad in %): {lock, pctX, pctY}. The axis is chosen once the pointer has
; moved by 5 px, then kept. Shift pressed during the drag: the travel counts from that choice, so the dot does not jump.
PadAxisLockMove(lock, mouseX, mouseY, pctX, pctY)
{
    next := lock.Clone()
    if (next.axis = "") {
        dx := Abs(mouseX - next.mouseX), dy := Abs(mouseY - next.mouseY)
        if (Max(dx, dy) >= 5) {
            next.axis := dx >= dy ? "horizontal" : "vertical"
            if (!next.fromPress)
                next.pctX := pctX, next.pctY := pctY
        }
    }
    newX := next.dotPctX + (next.axis = "horizontal" ? pctX - next.pctX : 0)
    newY := next.dotPctY + (next.axis = "vertical" ? pctY - next.pctY : 0)
    return {lock: next, pctX: Max(0, Min(100, newX)), pctY: Max(0, Min(100, newY))}
}

; Mix gesture (Shift + drag): rate (-1..1) for a horizontal travel dx (px) from the press. The mix starts from the
; result at the press: rate > 0 (to the left) = toward the influence, rate < 0 (to the right) = toward the origin.
; span: travel for 100 % after the dead zone, in px. curve > 1: finer control for the first values.
PadMixRate(dx, deadZone, span, curve)
{
    u := Max(0, Min(1, (Abs(dx) - deadZone) / span))
    return (dx < 0 ? 1 : -1) * (u ** curve)
}
