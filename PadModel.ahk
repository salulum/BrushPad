; PadModel.ahk - decision logic of the colors of a pad. Pure: no Map, no saving, no drawing.
;
; State of a pad: {origin, result, influence, zone}
;   origin    : left color (Sticky color, or Global color)
;   result    : the mix ("" = none, the pad shows its origin)
;   influence : right color ("" = none)
;   zone      : zone clicked last ("origin" | "result" | "influence" | "live")
;   live      : the live zone under the pad: the last color used ("" = none). Optional field.
;               zone = "live" (canvas touched since the last zone click): a color made in Rebelle changes live only.
; Colors are kept as they are stored (raw); this file normalizes them only to compare.
; A state may carry other fields (e.g. dot, water, opacity): the functions below keep them (PadStateCopy).
; Needs NormalizeHexColor and MixColors (ColorUtils.ahk).

; A color change made in Rebelle: does it replace the origin?
; Zone origin: yes. Zone result: only while it is still the origin (no mix), where both are the same color.
; originColor : normalized.
PadTargetsOrigin(zone, result, originColor)
{
    if (zone = "origin")
        return true
    if (zone != "result")
        return false
    return result = "" || NormalizeHexColor(result) = originColor
}

; New state of a pad after a color change made in Rebelle (rules: see SetPaletteResultCore in BrushPad.ahk).
;   state            : the pad's state before
;   color            : the new color, "RRGGBB" in upper case
;   replaceInfluence : false = the change goes to the result (spread click), true = the usual change
; Mix mode: Multi only (the mix is kept; a new influence never resets it).
; Returns the new state, plus a flag for what a state cannot say:
;   resetZone : the remembered zone is forgotten
; (A color given back to the origin never resets the pad: the influence keeps its place.)
PadColorChange(state, color, replaceInfluence)
{
    originColor := NormalizeHexColor(state.origin)
    hasResult := state.result != ""
    hasInfluence := state.influence != ""
    next := PadStateCopy(state)
    next.resetZone := false
    next.live := color                    ; live follows every color change of the pad

    ; Live zone targeted (canvas touched since the last zone click): only live changes.
    ; A Shift + drag (replaceInfluence = false) is a gesture on the pad itself: it still goes to the result.
    if (replaceInfluence && state.zone = "live")
        return next

    if (replaceInfluence && hasInfluence && PadTargetsOrigin(state.zone, state.result, originColor)) {
        ; Zone clicked = origin (or the result while it is still the origin): the mix stays,
        ; the result follows the new origin only when there is no mix.
        hasMix := hasResult && NormalizeHexColor(state.result) != originColor
        next.origin := color
        if (!hasMix)
            next.result := color          ; no mix: the result is the origin, it follows
    } else if (replaceInfluence && hasInfluence && state.zone = "result") {
        ; Result zone holding a mix: the result takes the color, origin and influence stay
        next.result := color
    } else if (replaceInfluence && hasInfluence) {
        ; Pad already showing three colors: the influence takes the color, even if it equals the origin.
        ; The result (the mix) stays as it is.
        if (!hasResult)
            next.result := originColor
        next.influence := color
    } else if (color = originColor && !hasInfluence) {
        ; single-colored pad, color unchanged: nothing to keep
        next.result := ""
    } else if (replaceInfluence && !hasInfluence) {
        ; single-colored pad modified in Rebelle: only the influence takes the new color,
        ; the result stays the origin (the mix starts from there)
        next.zone := "influence", next.resetZone := true
        next.result := originColor
        next.influence := color
    } else {
        next.result := color
    }
    return next
}

; New state of a pad after Edit / update: single-colored again, with this origin.
; Result, influence and the remembered zone are cleared (the influence memory goes with the influence).
;   state : the pad's state before (its colors are ignored: an Edit does not depend on them; its other fields are kept)
;   color : the new origin, "RRGGBB" in upper case
PadEditOrigin(state, color)
{
    next := PadStateCopy(state)
    next.origin := color, next.result := "", next.influence := ""
    next.zone := "influence", next.resetZone := true
    next.live := color         ; Edit gives every zone the same color (the dot's), live included
    return next
}

; Multi mix of a mix gesture: the mix starts from the current mix (never reset to the origin) and moves toward the
; influence (rate > 0, drag to the left) or toward the origin (rate < 0, drag to the right). Always computed from the drag's base color.
ComputeMultiMix(base, origin, influence, rate)
{
    if (rate = 0)
        return base
    if (rate < 0)
        return MixColors(base, origin, -rate)
    return MixColors(base, influence, rate)
}

; New state of a pad during or at the end of a mix gesture: the influence color is kept and the result is the mix.
; The origin does not change; the remembered zone becomes the result (where the dot is).
;   state  : the pad's state before
PadMixResult(state, influence, mix)
{
    next := PadStateCopy(state)
    next.result := mix, next.influence := influence, next.resetZone := false
    next.zone := "result"      ; the dot shows the mix: the next color change made in Rebelle goes to the result
    next.live := mix           ; Rebelle receives the mix: it is the color now in use
    return next
}

; A click on a zone of a pad. zone = "origin" | "result" | "influence", already read from the click position
; (PadZoneAt, PadRender.ahk). Gives the color of that zone, and the zone to remember as the target of the next
; color changes made in Rebelle. A single-colored pad (no result) has no distinct zone: its origin, nothing to remember.
; A pad with a mix but no influence shows two zones only: the color of the zone is given, nothing is remembered.
; Returns {color, isInfluence, zone}; zone "" = nothing to remember.
PadClickZone(state, zone)
{
    originColor := NormalizeHexColor(state.origin)
    ; The live zone is always a zone of its own; without a live color yet it gives the dot's color.
    if (zone = "live") {
        live := (state.HasOwnProp("live") && state.live != "") ? state.live
            : PadDotColor(state, state.HasOwnProp("dot") ? state.dot : "")
        return {color: NormalizeHexColor(live), isInfluence: false, zone: "live"}
    }
    ; Pad without influence: no zone to remember, except to leave the live zone (the default target, influence)
    leaveLive := (state.zone = "live") ? "influence" : ""
    if (state.result = "")
        return {color: originColor, isInfluence: false, zone: leaveLive}
    remembered := (state.influence != "") ? zone : leaveLive
    if (zone = "origin")
        return {color: originColor, isInfluence: false, zone: remembered}
    if (zone = "result")
        return {color: NormalizeHexColor(state.result), isInfluence: false, zone: remembered}
    return {color: NormalizeHexColor(state.influence), isInfluence: true, zone: remembered}
}

; New state of a pad after a touch on the canvas (Rebelle's GLWidget): the live zone becomes the target,
; and live takes the color being painted (the last color used). A color that is not "RRGGBB" leaves live as it is.
;   paintedColor : the color in Rebelle at the touch
PadCanvasTouch(state, paintedColor)
{
    next := PadStateCopy(state)
    next.zone := "live", next.resetZone := false
    if (PadIsHexColor(paintedColor))
        next.live := StrUpper(paintedColor)
    return next
}

; New state of a pad whose live takes the dot color of another pad, and whose live zone becomes the target
; (anodyne brush with Sticky color spread on: the marked Global takes the color shown by the last Sticky's
; dot, the color Rebelle still has; the user did not pick a zone of that Global, so its live is the target).
; A source without a valid color leaves the target as it is.
PadTakeLive(target, source)
{
    next := PadStateCopy(target)
    if (!PadShowsLive(source) && !PadIsHexColor(source.origin))
        return next
    color := PadDotColor(source, source.HasOwnProp("dot") ? source.dot : "")
    if (!PadIsHexColor(color))
        return next
    next.live := color
    next.zone := "live"
    return next
}

; Copy of a state with all its fields (the colors and any other), to build the next state from.
PadStateCopy(state)
{
    copy := {}
    for name, value in state.OwnProps()
        copy.%name% := value
    return copy
}

; Does the dot of a pad show its live? Only while the live zone is the target and live has a color.
PadShowsLive(state)
{
    return state.HasOwnProp("zone") && state.zone = "live"
        && state.HasOwnProp("live") && PadIsHexColor(state.live)
}

; Can the dot of a pad take this color? Only one of the pad's own colors (origin, result, influence),
; or live while the live zone is the target.
PadAcceptsDot(state, color)
{
    if (color = "")
        return false
    color := NormalizeHexColor(color)
    for field in ["origin", "result", "influence"] {
        if (state.%field% != "" && color = NormalizeHexColor(state.%field%))
            return true
    }
    ; Live zone targeted: the dot can also show live
    return PadShowsLive(state) && color = NormalizeHexColor(state.live)
}

; Color of the dot of a pad: the live while the live zone is the target, else the remembered one when
; the pad still accepts it, else the result, else the origin.
;   remembered : the dot color stored for the pad ("" = none)
PadDotColor(state, remembered)
{
    if (PadShowsLive(state))
        return NormalizeHexColor(state.live)
    if (PadAcceptsDot(state, remembered))
        return NormalizeHexColor(remembered)
    return NormalizeHexColor(state.result != "" ? state.result : state.origin)
}

; Water to write for a pipette: the target keeps its own water when the source or the target has none (0).
; A target without stored values has no water of its own: the source's water is used.
PadPipetteWater(sourceWater, targetWater, targetHasValues)
{
    tw := targetHasValues ? targetWater : sourceWater
    return (sourceWater = 0 || tw = 0) ? tw : sourceWater
}

; True for "RRGGBB" (no "#"): the only form that is saved.
PadIsHexColor(color)
{
    return RegExMatch(color, "i)^[0-9a-f]{6}$") ? true : false
}

; State of a pad read from the saved file: only what is valid is kept. Same rules for a Sticky and a Global.
;   color         : the origin, already valid (the caller skips the pad or takes a default when the saved one is not)
;   paletteResult, influence, dot : the texts as saved ("" = none)
; result    : kept when it is a color different from the origin, or when a valid influence goes with it
; influence : kept when it is a color and the result is kept
; dot, live : kept when it is a color
; Returns {origin, result, influence, dot, live}, colors in upper case ("" = none). Zone, water, opacity are not part of it.
PadSavedState(color, paletteResult, influence, dot, live := "")
{
    color := StrUpper(color), paletteResult := StrUpper(paletteResult)
    influence := StrUpper(influence), dot := StrUpper(dot), live := StrUpper(live)
    result := ""
    if (PadIsHexColor(paletteResult) && (paletteResult != color || PadIsHexColor(influence)))
        result := paletteResult
    return {origin: color, result: result
        , influence: (result != "" && PadIsHexColor(influence)) ? influence : ""
        , dot: PadIsHexColor(dot) ? dot : ""
        , live: PadIsHexColor(live) ? live : ""}
}

; Water or opacity read from the saved file: a number is kept between 0 and 100, anything else gives defaultValue.
PadSavedPercent(text, defaultValue)
{
    if (!IsNumber(text))
        return defaultValue
    return Max(0, Min(100, Integer(text)))
}

; Water or opacity as Rebelle takes it: 1 to 100 (Rebelle has no 0). The pad keeps 0 for "no water";
; the caller does not send water 0.
PadRebellePercent(value)
{
    return Max(1, Min(100, Integer(value)))
}

; Colors a pad is drawn with (Mini and Big), from its stored state only (never Rebelle's live color).
; The result is shown only when it differs from the origin or an influence exists.
; Non-empty colors are normalized ("RRGGBB"); the origin always is.
PadRenderColors(origin, result, influence)
{
    color := NormalizeHexColor(origin)
    newColor := result != "" ? NormalizeHexColor(result) : ""
    influenceColor := influence != "" ? NormalizeHexColor(influence) : ""
    if (newColor != "" && newColor = color && influenceColor = "")
        newColor := ""
    return {color: color, newColor: newColor, influenceColor: influenceColor}
}

; State of a pad badge (Sticky or Global, Mini and Big): 1 = selected, 2 = last one but not selected (grey), 0 = other.
PadBadgeState(isSelected, isLast)
{
    return isSelected ? 1 : (isLast ? 2 : 0)
}

; The Sticky that takes the place of a deleted one in the Mini Sticky pad: same brush first, then same category,
; then any other; each time the previous one, otherwise the next one. "" if there is no other Sticky.
; entries: every Sticky in list order ({key, brushKey, category}), the deleted one included.
PadReplacementKey(entries, deletedKey)
{
    deleted := ""
    for entry in entries {
        if (entry.key = deletedKey)
            deleted := entry
    }
    if (!IsObject(deleted))
        return ""

    bestKey := "", bestRank := 0, isAfter := false
    for entry in entries {
        if (entry.key = deletedKey) {
            isAfter := true
            continue
        }
        rank := entry.brushKey = deleted.brushKey ? 3 : (entry.category = deleted.category ? 2 : 1)
        ; before the deleted one, the last of equal rank wins (the closest); after it, only a better rank does
        if (rank > bestRank || (rank = bestRank && !isAfter))
            bestKey := entry.key, bestRank := rank
    }
    return bestKey
}
