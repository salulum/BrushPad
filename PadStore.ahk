; =====================================================================
; PadStore.ahk  -  the settings file (StickyBrushPresets.ini)
; Included by the main script (#Include), after PadData.ahk. Do not run it on its own.
; Loads and saves the pads (Stickies, Globals), the display options, the positions of the pads and the shortcuts.
; The only file that reads or writes the settings file: the only one to rewrite for another storage.
; The main script decides when to load (at start) and to save. The color rules are in PadModel.ahk.
; =====================================================================

global StickyPresetsFile := A_ScriptDir . "\StickyBrushPresets.ini"
global GlobalLegacyPending := false        ; an older single [Global] section was converted to G1: delete it at the next save
global StickyPresetsDirty := false         ; a change waits to be written (FlushStickyPresets)
global StickyIniWritten := Map()           ; "section|key" -> text in the file: only what changed is written

; ---- Reading and writing one key or one section ----

IniWriteChanged(value, file, section, key)
{
    global StickyIniWritten

    text := String(value)
    cacheKey := section . "|" . key
    if (StickyIniWritten.Has(cacheKey) && StickyIniWritten[cacheKey] == text)
        return
    IniWrite(text, file, section, key)
    StickyIniWritten[cacheKey] := text
}

ForgetStickyIniSection(section)
{
    global StickyIniWritten

    prefix := section . "|"
    doomed := []
    for cacheKey in StickyIniWritten {
        if (SubStr(cacheKey, 1, StrLen(prefix)) = prefix)
            doomed.Push(cacheKey)
    }
    for cacheKey in doomed
        StickyIniWritten.Delete(cacheKey)
}

; Fills StickyIniWritten with the exact text already in the settings file (existing keys only, first
; occurrence wins, as Windows reads it), so the first save after launch rewrites only what changed.
RememberIniFileContent()
{
    global StickyPresetsFile, StickyIniWritten

    sections := ""
    try sections := IniRead(StickyPresetsFile)
    for section in StrSplit(sections, "`n", "`r") {
        if (section = "")
            continue
        lines := ""
        try lines := IniRead(StickyPresetsFile, section)
        for line in StrSplit(lines, "`n", "`r") {
            pos := InStr(line, "=")
            if (pos <= 1)
                continue
            cacheKey := section . "|" . SubStr(line, 1, pos - 1)
            if (!StickyIniWritten.Has(cacheKey))
                StickyIniWritten[cacheKey] := SubStr(line, pos + 1)
        }
    }
}

; Fields shared by a Sticky and a Global section. Returns {origin, result, influence, dot, water, opacity},
; or "" when the saved color is not valid and there is no defaultColor (the caller then skips the pad).
ReadPadSection(section, defaultColor := "")
{
    global StickyPresetsFile

    color := StrUpper(IniRead(StickyPresetsFile, section, "Color", ""))
    if (!PadIsHexColor(color)) {
        if (defaultColor = "")
            return ""
        color := defaultColor
    }
    state := PadSavedState(color                                    ; rules: PadSavedState
        , IniRead(StickyPresetsFile, section, "PaletteResult", "")
        , IniRead(StickyPresetsFile, section, "InfluenceColor", "")
        , IniRead(StickyPresetsFile, section, "DotColor", "")
        , IniRead(StickyPresetsFile, section, "LiveColor", ""))
    state.water := PadSavedPercent(IniRead(StickyPresetsFile, section, "Water", 50), 50)
    state.opacity := PadSavedPercent(IniRead(StickyPresetsFile, section, "Opacity", 100), 100)
    return state
}

; Writes the fields shared by a Sticky and a Global section. DotColor is written only when state has a dot (Global).
;   state : {origin, result, influence, live, water, opacity [, dot]}
WritePadSection(section, state)
{
    global StickyPresetsFile

    IniWriteChanged(state.origin, StickyPresetsFile, section, "Color")
    IniWriteChanged(state.result, StickyPresetsFile, section, "PaletteResult")
    IniWriteChanged(state.influence, StickyPresetsFile, section, "InfluenceColor")
    if (state.HasOwnProp("dot"))
        IniWriteChanged(state.dot, StickyPresetsFile, section, "DotColor")
    IniWriteChanged(state.live, StickyPresetsFile, section, "LiveColor")
    IniWriteChanged(state.water, StickyPresetsFile, section, "Water")
    IniWriteChanged(state.opacity, StickyPresetsFile, section, "Opacity")
}

; ---- Shortcuts ([Shortcuts]): id = "BrushDelete", "FavoritesCategory" or "AddPad"; hotkey syntax ----

LoadShortcut(id, defaultShortcut) => IniRead(StickyPresetsFile, "Shortcuts", id, defaultShortcut)

SaveShortcut(id, shortcut) => IniWriteChanged(shortcut, StickyPresetsFile, "Shortcuts", id)

; ---- Loading (at start) ----

; The saved scale as written in the file ("100" if none): UiSetScale checks it. Loaded first, before any size.
LoadUiScale() => IniRead(StickyPresetsFile, "StickyDisplay", "Scale", "100")

; Loads everything saved: display options, Globals, Stickies. Returns the key of the last Sticky used ("" if none).
LoadStickyPresets()
{
    global StickyPresetsFile, StickyOrphanCount

    RememberIniFileContent()
    try StickyOrphanCount := Max(0, Integer(IniRead(StickyPresetsFile, "StickyCleanup", "OrphanCount", "0")))
    LoadStickyDisplaySettings()
    LoadGlobalPresets()

    count := 0
    try {
        count := Max(0, Integer(IniRead(StickyPresetsFile, "StickyPresets", "Count", 0)))
    } catch {
        return ""
    }

    Loop count {
        section := "Sticky" . A_Index
        try {
            key := IniRead(StickyPresetsFile, section, "Key", "")
            brushKey := IniRead(StickyPresetsFile, section, "BrushKey", key)
            category := IniRead(StickyPresetsFile, section, "Category", "")
            name := IniRead(StickyPresetsFile, section, "Name", "")
            groupName := IniRead(StickyPresetsFile, section, "Group", "")
            fullName := IniRead(StickyPresetsFile, section, "FullName", "")
            location := IniRead(StickyPresetsFile, section, "Location", "")
            active := IniRead(StickyPresetsFile, section, "Active", "0")
            saved := ReadPadSection(section)
        } catch {
            continue
        }
        if (key = "" || category = "" || name = "" || !IsObject(saved))
            continue

        info := {brushKey: brushKey, category: category, name: name, group: groupName
            , fullName: fullName, location: location}
        RestoreSticky(key, info, saved, active = "1")
    }
    ; the last Sticky used, for the caller: "" if none is saved
    last := ""
    try last := IniRead(StickyPresetsFile, "StickyPresets", "Last", "")
    return last
}

; Display options and saved positions of the pads ([StickyDisplay], [BigLayout], [Layout]): not pad data.
LoadStickyDisplaySettings()
{
    global BannerOnColorPanel, BannerOnMixingPalette, BannerOnWaterOpacityPad, LiveZoneEnabled, OpacityMaxAtTop
    global StickyPresetsFile
    global StickyTileSavedRelX, StickyTileSavedRelY
    global StickyDisplayMode, MiniStickyLayout, BigStickyLayout, BigStickySavedRelX, BigStickySavedRelY
    global StickyBackgroundMode, StickyBackgroundHex

    try {
        mode := IniRead(StickyPresetsFile, "StickyDisplay", "Mode", "Big")
        StickyDisplayMode := (mode = "Big") ? "Big" : "Mini"
        layout := IniRead(StickyPresetsFile, "StickyDisplay", "MiniLayout", "Horizontal")
        MiniStickyLayout := (layout = "Vertical") ? "Vertical" : "Horizontal"
        layout := IniRead(StickyPresetsFile, "StickyDisplay", "BigLayout", "Horizontal")
        BigStickyLayout := (layout = "Vertical") ? "Vertical" : "Horizontal"   ; an older "Auto" becomes Horizontal
        ; the background is shared by Big and Mini ("Background"); older files used "BigBackground"
        bgMode := IniRead(StickyPresetsFile, "StickyDisplay", "Background"
            , IniRead(StickyPresetsFile, "StickyDisplay", "BigBackground", "White"))
        StickyBackgroundMode := (bgMode = "White" || bgMode = "Hex") ? bgMode : "Transparent"
        StickyBackgroundHex := NormalizeStickyBackgroundHex(IniRead(StickyPresetsFile
            , "StickyDisplay", "BackgroundHex", IniRead(StickyPresetsFile, "StickyDisplay", "BigBackgroundHex", "FFFFFF")))
        BannerOnColorPanel := IniRead(StickyPresetsFile, "StickyDisplay", "BannerOnColorPanel", "1") = "1"
        BannerOnMixingPalette := IniRead(StickyPresetsFile, "StickyDisplay", "BannerOnMixingPalette", "1") = "1"
        BannerOnWaterOpacityPad := IniRead(StickyPresetsFile, "StickyDisplay", "BannerOnWaterOpacityPad", "0") = "1"
        LiveZoneEnabled := IniRead(StickyPresetsFile, "StickyDisplay", "LiveZone", "0") = "1"
        OpacityMaxAtTop := IniRead(StickyPresetsFile, "StickyDisplay", "OpacityMaxAtTop", "0") = "1"
    } catch {
    }
    try {
        BigStickySavedRelX := Integer(IniRead(StickyPresetsFile, "BigLayout", "RelX", ""))
        BigStickySavedRelY := Integer(IniRead(StickyPresetsFile, "BigLayout", "RelY", ""))
    } catch {
        BigStickySavedRelX := ""
        BigStickySavedRelY := ""
    }

    try {
        StickyTileSavedRelX := Integer(IniRead(StickyPresetsFile, "Layout", "RelX", ""))
        StickyTileSavedRelY := Integer(IniRead(StickyPresetsFile, "Layout", "RelY", ""))
    } catch {
        StickyTileSavedRelX := ""
        StickyTileSavedRelY := ""
    }
}

; ---- Categories that accept a new Sticky ---------------------------------------------------------
; White list in the settings file ([StickyDisplay] AllowedCategories=Oil,ExpressOil,...). It is written
; with the default value when missing, so it can be edited there. Only the creation of a Sticky (Add)
; is concerned: existing Stickies stay usable whatever their category.
LoadStickyAllowedCategories()
{
    global StickyPresetsFile
    static defaults := "Oil,ExpressOil,Watercolor,Ink,Pencil,Pastel,Marker,Airbrush"

    allowed := ""
    try allowed := Trim(IniRead(StickyPresetsFile, "StickyDisplay", "AllowedCategories", ""))
    if (allowed = "") {
        allowed := defaults
        try IniWrite(allowed, StickyPresetsFile, "StickyDisplay", "AllowedCategories")
    }
    SetStickyAllowedCategories(StrSplit(allowed, ","))
}

; [GlobalList] Count / Last and sections Global1..N. An older file has one [Global] section: it becomes G1.
LoadGlobalPresets()
{
    global StickyPresetsFile, GlobalLegacyPending

    count := 0
    try count := Max(0, Integer(IniRead(StickyPresetsFile, "GlobalList", "Count", 0)))
    if (count = 0) {
        RestoreGlobal("GLOBAL-1", ReadPadSection("Global", "808080"))
        GlobalLegacyPending := FileExist(StickyPresetsFile) ? true : false
    } else {
        Loop count {
            key := ""
            try key := IniRead(StickyPresetsFile, "Global" . A_Index, "Key", "")
            if (!RegExMatch(key, "^GLOBAL-\d+$") || IsGlobalKey(key))
                continue
            RestoreGlobal(key, ReadPadSection("Global" . A_Index, "808080"))
        }
        if (GetGlobalKeys().Length = 0)
            RestoreGlobal("GLOBAL-1", ReadPadSection("Global", "808080"))
    }
    last := ""
    try last := IniRead(StickyPresetsFile, "GlobalList", "Last", "")
    SetLastGlobalKey(IsGlobalKey(last) ? last : GetGlobalKeys()[1])
}

; ---- Saving ----

; Presets are written at most once per burst of changes (about 0.8 s after the last one,
; and when the script exits) instead of on every recall, and only the keys whose value
; changed are rewritten.
SaveStickyPresets()
{
    global StickyPresetsDirty

    StickyPresetsDirty := true
    SetTimer FlushStickyPresets, -800
}

FlushStickyPresets()
{
    global StickyPresetsDirty

    if (!StickyPresetsDirty)
        return
    StickyPresetsDirty := false
    SaveStickyPresetsNow()
}

SaveStickyPresetsNow()
{
    global StickyIniWritten
    global BannerOnColorPanel, BannerOnMixingPalette, BannerOnWaterOpacityPad
    global StickyPresetsFile
    global StickyTileX, StickyTileY, StickyTileAnchorMon
    global StickyDisplayMode, MiniStickyLayout, BigStickyLayout, BigStickyX, BigStickyY
    global BigStickyAnchorMon, UiScalePercent
	global StickyBackgroundMode, StickyBackgroundHex
    global StickyOrphanCount, LastStickyKey, LastStickyUsed

    try {
        if (!FileExist(StickyPresetsFile))
            StickyIniWritten := Map()       ; file gone: everything must be written again
        oldCount := Max(0, Integer(IniRead(StickyPresetsFile, "StickyPresets", "Count", 0)))
        index := 0
        for key in GetStickyKeys() {
            color := GetStickyOriginColor(key)
            index += 1
            section := "Sticky" . index
            info := GetStickyInfo(key)
            values := GetStickyValues(key)
            IniWriteChanged(key, StickyPresetsFile, section, "Key")
            IniWriteChanged(info.HasOwnProp("brushKey") ? info.brushKey : key
                , StickyPresetsFile, section, "BrushKey")
            WritePadSection(section, {origin: color, result: GetPadResult(key)
                , influence: GetPadInfluence(key), live: GetPadLiveColor(key)
            , water: values.water, opacity: values.opacity})
            IniWriteChanged(info.category, StickyPresetsFile, section, "Category")
            IniWriteChanged(info.name, StickyPresetsFile, section, "Name")
            IniWriteChanged(info.group, StickyPresetsFile, section, "Group")
            IniWriteChanged(info.fullName, StickyPresetsFile, section, "FullName")
            IniWriteChanged(info.location, StickyPresetsFile, section, "Location")
            brushKey := info.HasOwnProp("brushKey") ? info.brushKey : key
            IniWriteChanged(IsActiveStickyForBrush(brushKey, key) ? "1" : "0", StickyPresetsFile, section, "Active")
        }
        IniWriteChanged(index, StickyPresetsFile, "StickyPresets", "Count")
        ; the last Sticky used (grey badge, Mini Sticky pad), like [GlobalList] Last; "" if none or deleted
        IniWriteChanged((LastStickyUsed && HasStickyOrigin(LastStickyKey)) ? LastStickyKey : ""
            , StickyPresetsFile, "StickyPresets", "Last")
        Loop Max(0, oldCount - index) {
            IniDelete(StickyPresetsFile, "Sticky" . (index + A_Index))
            ForgetStickyIniSection("Sticky" . (index + A_Index))
        }
        IniWriteChanged(StickyOrphanCount, StickyPresetsFile, "StickyCleanup", "OrphanCount")
        SaveGlobalPresets()
        IniWriteChanged(StickyDisplayMode, StickyPresetsFile, "StickyDisplay", "Mode")
        IniWriteChanged(MiniStickyLayout, StickyPresetsFile, "StickyDisplay", "MiniLayout")
        IniWriteChanged(BigStickyLayout, StickyPresetsFile, "StickyDisplay", "BigLayout")
        IniWriteChanged(StickyBackgroundMode, StickyPresetsFile, "StickyDisplay", "Background")
        IniWriteChanged(StickyBackgroundHex, StickyPresetsFile, "StickyDisplay", "BackgroundHex")
        IniWriteChanged(UiScalePercent, StickyPresetsFile, "StickyDisplay", "Scale")
        IniWriteChanged(BannerOnColorPanel ? "1" : "0", StickyPresetsFile, "StickyDisplay", "BannerOnColorPanel")
        IniWriteChanged(BannerOnMixingPalette ? "1" : "0", StickyPresetsFile, "StickyDisplay", "BannerOnMixingPalette")
        IniWriteChanged(BannerOnWaterOpacityPad ? "1" : "0", StickyPresetsFile, "StickyDisplay", "BannerOnWaterOpacityPad")
        IniWriteChanged(LiveZoneEnabled ? "1" : "0", StickyPresetsFile, "StickyDisplay", "LiveZone")
        IniWriteChanged(OpacityMaxAtTop ? "1" : "0", StickyPresetsFile, "StickyDisplay", "OpacityMaxAtTop")
        if (IsNumber(StickyTileX) && IsNumber(StickyTileY) && IsObject(StickyTileAnchorMon)) {
            IniWriteChanged(StickyTileX - StickyTileAnchorMon.l, StickyPresetsFile, "Layout", "RelX")
            IniWriteChanged(StickyTileY - StickyTileAnchorMon.t, StickyPresetsFile, "Layout", "RelY")
        }
        if (IsNumber(BigStickyX) && IsNumber(BigStickyY) && IsObject(BigStickyAnchorMon)) {
            IniWriteChanged(BigStickyX - BigStickyAnchorMon.l, StickyPresetsFile, "BigLayout", "RelX")
            IniWriteChanged(BigStickyY - BigStickyAnchorMon.t, StickyPresetsFile, "BigLayout", "RelY")
        }
    } catch as err {
        ShowOSD("Could not save Sticky presets:`n" . err.Message, 3500)
    }
}

SaveGlobalPresets()
{
    global StickyPresetsFile, LastGlobalKey, GlobalLegacyPending

    keys := GetGlobalKeys()
    oldCount := 0
    try oldCount := Max(0, Integer(IniRead(StickyPresetsFile, "GlobalList", "Count", 0)))
    for i, key in keys {
        section := "Global" . i
        values := GetGlobalValues(key)
        IniWriteChanged(key, StickyPresetsFile, section, "Key")
        WritePadSection(section, {origin: values.color, result: GetPadResult(key)
            , influence: GetPadInfluence(key)
            , dot: HasPadDotColor(key) ? GetPadDotColor(key)
                : (key = LastGlobalKey ? ResolvePadDotColor(key) : values.color)
            , live: GetPadLiveColor(key)
            , water: values.water, opacity: values.opacity})
    }
    IniWriteChanged(keys.Length, StickyPresetsFile, "GlobalList", "Count")
    IniWriteChanged(LastGlobalKey, StickyPresetsFile, "GlobalList", "Last")
    Loop Max(0, oldCount - keys.Length) {
        IniDelete(StickyPresetsFile, "Global" . (keys.Length + A_Index))
        ForgetStickyIniSection("Global" . (keys.Length + A_Index))
    }
    if (GlobalLegacyPending) {              ; the older [Global] section is now G1 (Global1)
        GlobalLegacyPending := false
        IniDelete(StickyPresetsFile, "Global")
        ForgetStickyIniSection("Global")
    }
}
