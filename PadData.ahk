; =====================================================================
; PadData.ahk  -  the data of the pads, in memory
; Included by the main script (#Include). Do not run it on its own.
; The rest of the script goes through the functions, the settings file (PadStore.ahk) included. One exception:
;   LastGlobalKey may be read anywhere; it is changed only by SetLastGlobal / SetLastGlobalKey.
; Only stores and returns values: the color rules are in PadModel.ahk. No settings file, no window, no Rebelle.
; =====================================================================

global StickyColors := Map()              ; key -> origin color of a Sticky (a Global's is in GlobalValues)
global StickyBrushValues := Map()         ; key -> {water, opacity} of a Sticky (a Global's are in GlobalValues)
global PadResultColors := Map()       ; key -> current result color, kept separate from saved origin
global PadInfluenceColors := Map()       ; key -> persistent influence color
global PadDotColors := Map()      ; key -> remembered dot color for this run
global PadLiveColors := Map()               ; key -> live color of the pad (Sticky or Global), saved as LiveColor
global PadTargetZone := Map()           ; key -> "origin" | "result" | "influence" | "live": zone clicked last (Multi mix: where a color change made in Rebelle goes)
global StickyBrushInfo := Map()           ; key -> {brushKey, category, name, group, fullName, location}: the brush of a Sticky
global ActiveStickyByBrush := Map()       ; brush key -> its active Sticky (the last one used)
global NextStickyId := 1
global StickyAllowedCategories := Map()   ; categories that accept a NEW Sticky (normalized, see NormalizeStickyCategory)
global GlobalKeys := []                    ; every Global in display order: the displayed number (G1, G2...) is the position (filled at start, never empty after)
global LastGlobalKey := "GLOBAL-1"         ; the last Global used (never a Sticky): the one the gestures act on
global NextGlobalId := 2
global GlobalValues := Map()               ; key -> {color, water, opacity}: the only place of a Global's values

; ---- Influence color of a pad: the only place that touches PadInfluenceColors ----
HasPadInfluence(key)
{
    global PadInfluenceColors
    return PadInfluenceColors.Has(key)
}

GetPadInfluence(key)
{
    global PadInfluenceColors
    return PadInfluenceColors.Has(key) ? PadInfluenceColors[key] : ""
}

SetPadInfluence(key, color)
{
    global PadInfluenceColors
    PadInfluenceColors[key] := color
}

ClearPadInfluence(key)
{
    global PadInfluenceColors
    if (PadInfluenceColors.Has(key))
        PadInfluenceColors.Delete(key)
}

; ---- Result color (the mix) of a pad: the only place that touches PadResultColors ----
HasPadResult(key)
{
    global PadResultColors
    return PadResultColors.Has(key)
}

GetPadResult(key)
{
    global PadResultColors
    return PadResultColors.Has(key) ? PadResultColors[key] : ""
}

SetPadResult(key, color)
{
    global PadResultColors
    PadResultColors[key] := color
}

ClearPadResult(key)
{
    global PadResultColors
    if (PadResultColors.Has(key))
        PadResultColors.Delete(key)
}

; ---- Zone clicked last on a pad: the only place that touches PadTargetZone ----
GetPadTargetZone(key)
{
    global PadTargetZone

    return PadTargetZone.Has(key) ? PadTargetZone[key] : "influence"
}

SetPadTargetZone(key, zone)
{
    global PadTargetZone

    PadTargetZone[key] := zone
}

; Forgotten: the target goes back to the influence zone.
ResetPadTargetZone(key)
{
    global PadTargetZone

    if (PadTargetZone.Has(key))
        PadTargetZone.Delete(key)
}

; Option Live zone turned off: every pad that targeted its live zone targets the influence zone again.
ResetPadLiveTargetZones()
{
    global PadTargetZone

    liveKeys := []
    for key, zone in PadTargetZone
        if (zone = "live")
            liveKeys.Push(key)
    for key in liveKeys
        PadTargetZone.Delete(key)
}

; ---- Water / opacity of a Sticky pad {water, opacity}: the only place that touches StickyBrushValues ----
; (a Global's values are in GlobalValues, managed by the Global functions: GetGlobalValues...)
HasStickyValues(key)
{
    global StickyBrushValues
    return StickyBrushValues.Has(key)
}

GetStickyValues(key)
{
    global StickyBrushValues
    return StickyBrushValues.Has(key) ? StickyBrushValues[key] : ""
}

; Creates the values, or updates the existing object in place (whoever holds it sees the change)
SetStickyValues(key, water, opacity)
{
    global StickyBrushValues

    if (StickyBrushValues.Has(key)) {
        values := StickyBrushValues[key]
        values.water := water
        values.opacity := opacity
    } else
        StickyBrushValues[key] := {water: water, opacity: opacity}
}

DeleteStickyValues(key)
{
    global StickyBrushValues
    if (StickyBrushValues.Has(key))
        StickyBrushValues.Delete(key)
}

; ---- Dot color of a pad (Sticky or Global): the only place that touches PadDotColors ----
HasPadDotColor(key)
{
    global PadDotColors
    return PadDotColors.Has(key)
}

GetPadDotColor(key)
{
    global PadDotColors
    return PadDotColors.Has(key) ? PadDotColors[key] : ""
}

SetPadDotColor(key, color)
{
    global PadDotColors
    PadDotColors[key] := color
}

ClearPadDotColor(key)
{
    global PadDotColors
    if (PadDotColors.Has(key))
        PadDotColors.Delete(key)
}

; ---- Live color of a pad (Sticky or Global): the only place that touches PadLiveColors ----
GetPadLiveColor(key)
{
    global PadLiveColors
    return PadLiveColors.Has(key) ? PadLiveColors[key] : ""
}

SetPadLiveColor(key, color)
{
    global PadLiveColors
    PadLiveColors[key] := color
}

ClearPadLiveColor(key)
{
    global PadLiveColors
    if (PadLiveColors.Has(key))
        PadLiveColors.Delete(key)
}

; ---- Origin color of a Sticky pad: the only place that touches StickyColors (Sticky only, a Global's color is in GlobalValues) ----
HasStickyOrigin(key)
{
    global StickyColors
    return StickyColors.Has(key)
}

GetStickyOriginColor(key)
{
    global StickyColors
    return StickyColors.Has(key) ? StickyColors[key] : ""
}

SetStickyOriginColor(key, color)
{
    global StickyColors
    StickyColors[key] := color
}

DeleteStickyOrigin(key)
{
    global StickyColors
    if (StickyColors.Has(key))
        StickyColors.Delete(key)
}

; Keys of the usable Sticky pads (origin color, brush info and values), in StickyColors order.
GetStickyKeys()
{
    global StickyColors, StickyBrushInfo
    keys := []
    for key in StickyColors {
        if (StickyBrushInfo.Has(key) && HasStickyValues(key))
            keys.Push(key)
    }
    return keys
}

; ---- Stickies: ids, brush of a Sticky, categories that accept a new one ----

; The brush of a Sticky ({brushKey, category, name, group, fullName, location}), "" if unknown
GetStickyInfo(key)
{
    global StickyBrushInfo
    return StickyBrushInfo.Has(key) ? StickyBrushInfo[key] : ""
}

SetStickyInfo(key, info)
{
    global StickyBrushInfo
    StickyBrushInfo[key] := info
}

; The Sticky last used for a brush (see FindActiveStickyForBrush)
SetActiveStickyForBrush(brushKey, key)
{
    global ActiveStickyByBrush
    ActiveStickyByBrush[brushKey] := key
}

; Is it the Sticky last used for its brush? Only reads (FindActiveStickyForBrush may choose another one).
IsActiveStickyForBrush(brushKey, key)
{
    global ActiveStickyByBrush
    return ActiveStickyByBrush.Has(brushKey) && ActiveStickyByBrush[brushKey] = key
}

; Puts back a saved Sticky. info: its brush (see GetStickyInfo); saved: {origin, result, influence, live, water, opacity};
; isActive: the last one used for its brush (the first one restored otherwise).
RestoreSticky(key, info, saved, isActive)
{
    global ActiveStickyByBrush, NextStickyId

    SetStickyOriginColor(key, saved.origin)
    RestorePadColors(key, saved)
    SetStickyInfo(key, info)
    SetStickyValues(key, saved.water, saved.opacity)
    if (isActive || !ActiveStickyByBrush.Has(info.brushKey))
        SetActiveStickyForBrush(info.brushKey, key)
    if (RegExMatch(key, "i)^STICKY-(\d+)$", &idMatch))
        NextStickyId := Max(NextStickyId, Integer(idMatch[1]) + 1)
}

; Colors a saved pad keeps besides its origin (result, influence, live): only non-empty values are restored.
; Shared by RestoreSticky and RestoreGlobal.
RestorePadColors(key, saved)
{
    if (saved.result != "")
        SetPadResult(key, saved.result)
    if (saved.influence != "")
        SetPadInfluence(key, saved.influence)
    if (saved.live != "")
        SetPadLiveColor(key, saved.live)
}

; Removes a Sticky from the lists: origin color, brush, water / opacity. Its brush keeps an active Sticky if it
; still has one. What every pad keeps by key (result, influence, dot...) is erased by RemovePadKeyData.
DeleteStickyData(key)
{
    global StickyBrushInfo, ActiveStickyByBrush

    info := GetStickyInfo(key)
    brushKey := IsObject(info) && info.HasOwnProp("brushKey") ? info.brushKey : key
    DeleteStickyOrigin(key)
    if (StickyBrushInfo.Has(key))
        StickyBrushInfo.Delete(key)
    DeleteStickyValues(key)
    remaining := FindStickyIdsForBrush(brushKey)
    if (remaining.Length) {
        if (!ActiveStickyByBrush.Has(brushKey)
            || !HasStickyOrigin(ActiveStickyByBrush[brushKey]))
            ActiveStickyByBrush[brushKey] := remaining[1]
    } else {
        if (ActiveStickyByBrush.Has(brushKey))
            ActiveStickyByBrush.Delete(brushKey)
    }
}

; The Sticky to show in the Mini Sticky pad once this one is deleted (rule: PadReplacementKey), "" if none.
; Called before DeleteStickyData.
GetStickyReplacement(key)
{
    entries := []
    for stickyKey in GetStickyKeys() {
        info := GetStickyInfo(stickyKey)
        entries.Push({key: stickyKey, brushKey: info.brushKey, category: info.category})
    }
    return PadReplacementKey(entries, key)
}

; Brush names still used by a pad (normalized name -> true): "Clean Sticky Favorites" deletes the others.
GetUsedBrushNames()
{
    global StickyBrushInfo

    used := Map()
    for stickyId, info in StickyBrushInfo {
        if (!IsObject(info))
            continue
        name := ""
        if (info.HasOwnProp("fullName") && info.fullName != "")
            name := info.fullName
        else if (info.HasOwnProp("name"))
            name := info.name
        if (name != "")
            used[NormalizeBrushName(name)] := true
    }
    return used
}

CreateStickyId()
{
    global NextStickyId
    loop {
        key := "STICKY-" . NextStickyId
        NextStickyId += 1
        if (!HasStickyOrigin(key))
            return key
    }
}

; The Mini Sticky pad (and its name and tile) appear with the first Sticky: before, only the Global pad exists
HasStickyPads()
{
    return GetStickyKeys().Length > 0
}

NormalizeBrushName(name)
{
    return StrLower(Trim(RegExReplace(name, "\s+", " ")))
}

FindStickyIdsForBrush(brushKey)
{
    global StickyBrushInfo
    ids := []
    for stickyId, info in StickyBrushInfo {
        if (StickyInfoMatchesBrushKey(info, brushKey)
            || (!info.HasOwnProp("brushKey") && stickyId = brushKey))
            ids.Push(stickyId)
    }
    return ids
}

StickyInfoMatchesBrushKey(info, brushKey)
{
    if (!IsObject(info) || !RegExMatch(brushKey, "^([^|]+)\|(.*)$", &match))
        return false

    category := StrLower(match[1])
    brushName := StrLower(match[2])
    if (info.HasOwnProp("brushKey") && StrLower(info.brushKey) = StrLower(brushKey))
        return true
    if (!info.HasOwnProp("category") || StrLower(info.category) != category)
        return false

    fullName := info.HasOwnProp("fullName") ? info.fullName : ""
    name := info.HasOwnProp("name") ? info.name : ""
    return (fullName != "" && StrLower(fullName) = brushName)
        || (name != "" && StrLower(name) = brushName)
}

FindActiveStickyForBrush(brushKey)
{
    global ActiveStickyByBrush
    if (ActiveStickyByBrush.Has(brushKey) && HasStickyOrigin(ActiveStickyByBrush[brushKey]))
        return ActiveStickyByBrush[brushKey]
    ids := FindStickyIdsForBrush(brushKey)
    if (!ids.Length)
        return ""
    ActiveStickyByBrush[brushKey] := ids[1]
    return ids[1]
}

; Maps the name of the selected Favorites item back to the original brush name stored with its Sticky
; ("" = no Sticky has this copy). Given to the host at start (SetFavoriteNameLookup).
StickyBrushNameForFavorite(category, favoriteName)
{
    global StickyBrushInfo

    wanted := NormalizeBrushName(favoriteName)
    if (wanted = "")
        return ""
    for stickyId, info in StickyBrushInfo {
        if (!IsObject(info) || !info.HasOwnProp("fullName") || info.fullName = ""
            || !info.HasOwnProp("category") || StrLower(info.category) != StrLower(category))
            continue
        if (NormalizeBrushName(info.fullName) = wanted)
            return info.name
    }
    return ""
}

; "AQUARELLE_PAINT_EXPRESS_OIL", "ExpressOil" and "Express Oil" all give "EXPRESSOIL".
NormalizeStickyCategory(category)
{
    category := Trim(category)
    if RegExMatch(category, "i)(?:^|_)PAINT_(.+)$", &match)
        category := match[1]
    return StrUpper(StrReplace(StrReplace(category, "_", ""), " ", ""))
}

; The categories that accept a new Sticky, from a list of names in any spelling
SetStickyAllowedCategories(names)
{
    global StickyAllowedCategories

    StickyAllowedCategories := Map()
    for name in names {
        category := NormalizeStickyCategory(name)
        if (category != "")
            StickyAllowedCategories[category] := true
    }
}

; True when a new Sticky may be created for this brush (a recognized brush of an allowed category).
IsStickyCategoryAllowed(brush)
{
    global StickyAllowedCategories

    if (!IsObject(brush) || !brush.HasOwnProp("category"))
        return false
    return StickyAllowedCategories.Has(NormalizeStickyCategory(brush.category))
}

; ---- Globals: list, last one used, values ----

; Every Global in display order. The list itself, not a copy: to read only.
GetGlobalKeys()
{
    global GlobalKeys
    return GlobalKeys
}

; Puts back a saved Global in the last place. saved: {origin, result, influence, dot, live, water, opacity}
RestoreGlobal(key, saved)
{
    global GlobalKeys, GlobalValues, NextGlobalId

    GlobalKeys.Push(key)
    GlobalValues[key] := {color: saved.origin, water: saved.water, opacity: saved.opacity}
    RestorePadColors(key, saved)
    if (saved.dot != "")
        SetPadDotColor(key, saved.dot)
    if (RegExMatch(key, "^GLOBAL-(\d+)$", &idMatch))
        NextGlobalId := Max(NextGlobalId, Integer(idMatch[1]) + 1)
}

; Removes a Global from the list, with its values. The caller chooses the new last Global.
DeleteGlobalData(key)
{
    global GlobalKeys, GlobalValues

    position := GetGlobalOrdinal(key)
    if (position)
        GlobalKeys.RemoveAt(position)
    if (GlobalValues.Has(key))
        GlobalValues.Delete(key)
}

; Is this the key of a Global?
IsGlobalKey(key)
{
    global GlobalKeys

    for k in GlobalKeys {
        if (k = key)
            return true
    }
    return false
}

; Displayed number of a Global = its position in the list (0 if it is not a Global)
GetGlobalOrdinal(key)
{
    global GlobalKeys

    for i, k in GlobalKeys {
        if (k = key)
            return i
    }
    return 0
}

IsLastGlobal(key)
{
    global LastGlobalKey

    return key = LastGlobalKey
}

; Makes another Global the last one: the gestures now act on it
SetLastGlobal(key)
{
    global GlobalValues, LastGlobalKey

    if (!IsGlobalKey(key) || key = LastGlobalKey || !GlobalValues.Has(key))
        return false
    SetLastGlobalKey(key)
    return true
}

; The given Global becomes the last one (LastGlobalKey)
SetLastGlobalKey(key)
{
    global LastGlobalKey

    LastGlobalKey := key
}

; Letter + position of a Global ("G1", "G2"...), for the Mini pad tag
GetGlobalLabel(key)
{
    return "G" . GetGlobalOrdinal(key)
}

; Adds a Global in the last place, starting from the values of the last Global
CreateGlobalKey()
{
    global GlobalKeys, GlobalValues, NextGlobalId, LastGlobalKey

    loop {
        key := "GLOBAL-" . NextGlobalId
        NextGlobalId += 1
        if (!IsGlobalKey(key))
            break
    }
    GlobalKeys.Push(key)
    last := GlobalValues[LastGlobalKey]
    GlobalValues[key] := {color: last.color, water: last.water, opacity: last.opacity}
    return key
}

; Values of a Global ({color, water, opacity}); an unknown key gives the last Global's
GetGlobalValues(key)
{
    global GlobalValues, LastGlobalKey

    if (!GlobalValues.Has(key))
        key := LastGlobalKey
    return GlobalValues[key]
}

GetGlobalColor(key)
{
    return GetGlobalValues(key).color
}

; ---- Any pad, Sticky or Global: origin color, water / opacity, dot color, whole state ----

; Origin color of a pad: the Sticky color, or the Global color for Global.
GetPadOriginColor(key)
{
    return IsGlobalKey(key) ? GetGlobalColor(key) : GetStickyOriginColor(key)
}

; New origin color of a pad: the Sticky color, or the Global color for Global.
SetPadOriginColor(key, color)
{
    global GlobalValues

    if (IsGlobalKey(key)) {
        if (GlobalValues.Has(key))
            GlobalValues[key].color := color
    } else if (HasStickyOrigin(key))
        SetStickyOriginColor(key, color)
}

; The settings on the two axes of a pad, whatever the brush calls them: water (or oiliness) and opacity (or loading).
; 0 for water = this brush has a single axis; opacity -1 = the pad has no stored values.
GetPadAxesSettings(key, &water, &opacity)
{
    water := 0, opacity := -1
    if (IsGlobalKey(key)) {
        values := GetGlobalValues(key)
        water := values.water, opacity := values.opacity
    } else if (HasStickyValues(key))
        water := GetStickyValues(key).water, opacity := GetStickyValues(key).opacity
}

; Water / opacity of any pad (Sticky or Global) as {water, opacity}; water 0 / opacity -1 when the pad has none.
GetPadValues(key)
{
    GetPadAxesSettings(key, &water, &opacity)
    return {water: water, opacity: opacity}
}

; Stores water / opacity of a pad (state only, nothing is drawn): in the Global's own entry, or in the Sticky's values.
StorePadValues(key, water, opacity)
{
    global GlobalValues

    if (IsGlobalKey(key) && GlobalValues.Has(key)) {
        GlobalValues[key].water := water
        GlobalValues[key].opacity := opacity
    } else
        SetStickyValues(key, water, opacity)
}

; Color of the dot of a Sticky / Global pad (rule: PadDotColor). A remembered color the pad no longer accepts is replaced.
ResolvePadDotColor(key)
{
    if (!IsGlobalKey(key) && !HasStickyOrigin(key))
        return ""
    state := GetPadState(key)
    color := PadDotColor(state, state.dot)
    if (!PadAcceptsDot(state, state.dot))
        SetPadDotColor(key, color)
    return color
}

; Can the dot of this pad take this color? (rule: PadAcceptsDot)
PadAcceptsDotColor(key, color)
{
    if (!IsGlobalKey(key) && !HasStickyOrigin(key))
        return false
    return PadAcceptsDot(GetPadState(key), color)
}

; Color the pipette takes from a Mini tile: the dot color of a Global, the origin color of a Sticky.
GetTilePipetteColor(key)
{
    global LastGlobalKey

    if (IsGlobalKey(key))
        return ResolvePadDotColor(key)
    return GetStickyOriginColor(key)
}

; The state of a pad as PadModel.ahk reads it, and the writing of a new state (only what changed is written).
GetPadState(key)
{
    values := GetPadValues(key)
    return {origin: GetPadOriginColor(key)
        , result: HasPadResult(key) ? GetPadResult(key) : ""
        , influence: HasPadInfluence(key) ? GetPadInfluence(key) : ""
        , zone: GetPadTargetZone(key)
        , dot: GetPadDotColor(key)
        , live: GetPadLiveColor(key)
        , water: values.water, opacity: values.opacity}
}

ApplyPadState(key, old, next)
{
    if (next.HasOwnProp("resetZone") && next.resetZone)
        ResetPadTargetZone(key)
    else if (next.zone !== old.zone)
        SetPadTargetZone(key, next.zone)
    if (next.origin !== old.origin)
        SetPadOriginColor(key, next.origin)
    if (next.result !== old.result) {
        if (next.result == "")
            ClearPadResult(key)
        else
            SetPadResult(key, next.result)
    }
    if (next.influence !== old.influence) {
        if (next.influence == "")
            ClearPadInfluence(key)
        else
            SetPadInfluence(key, next.influence)
    }
    if (next.dot !== old.dot) {
        if (next.dot == "")
            ClearPadDotColor(key)
        else
            SetPadDotColor(key, next.dot)
    }
    if (next.HasOwnProp("live") && next.live !== old.live) {
        if (next.live == "")
            ClearPadLiveColor(key)
        else
            SetPadLiveColor(key, next.live)
    }
    if (next.water !== old.water || next.opacity !== old.opacity)
        StorePadValues(key, next.water, next.opacity)
}
