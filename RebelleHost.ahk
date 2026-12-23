; =====================================================================
; RebelleHost.ahk  -  everything that talks to Rebelle (through UIA)
; Included by the main script (#Include). Do not run it on its own.
;   A  Favorites panel: groups, tabs, brush items, delete
;   B  Sticky brush recall: UIA item cache and selection
;   C  Brush reading and selection (current brush, tool id, lists, panels)
;   D  Properties and color: water / opacity / HEX read and write
;   E  Rebelle window
;   F  UIA primitives   G  Brush categories   H  Favorites groups and items   I  Brush name, water scan
; This is the layer to rewrite for another host application: the rest of the script only
; calls these functions (GetCurrentBrushInfo, TryReadCurrentHex, WriteHexColor, SelectStickyBrush...).
; ---- Interface: the only functions the rest of the script may call -------------------------
;   Window   GetNavWindowHwnd, GetMainNavWindowHwnd, GetActiveNavWindowHwnd, IsTextFieldFocused
;   Brush    GetCurrentBrushInfo, GetFullBrushName, GetStickyPickerCategoryLabel,
;            SelectStickyBrush, TrySelectStickyBrushFromCache,
;            EnsureBrushInFavorites, CaptureStickyBrushValues,
;            ReadStickyBrushAndColor, CacheCurrentBrush,
;            RefreshCurrentBrush, IsBrushCacheFresh, ForceBrushCheck, GetCachedBrush, IsBrushKnown,
;            IsOriginalBrush, IsFavoriteCopyBrush, IsBrushNameReliable, BrushWithIdentity,
;            CacheRecalledStickyBrush, GetBrushPanelHwnd
;   Favorites  CleanStickyFavoritesCore, GetFavoritesGroupName, SetFavoriteNameLookup
;   Shortcut  GetDefaultBrushDeleteShortcut, GetBrushDeleteShortcut, SetBrushDeleteShortcut,
;            GetDefaultFavoritesShortcut, GetFavoritesShortcut, SetFavoritesShortcut
;   Color   TryReadCurrentHex, ReadHexColorFast, GetLastHexColor, WriteHexColor, EnsureHexElement, HasHexField
;   Water / opacity  ReadWater, ReadOpacity, ReadBrushOpacityFresh, TryReadBrushValues,
;            WriteBrushValues, SetPropsElementsForCategory, EnsurePropsElements,
;            PropsElementsMissing, HasOpacityField, CurrentToolHasNoWater
;   Tool     GetLastToolId, GetLastToolCategory
;   Canvas and panels  IsPointOnRebelleCanvas, IsPointInPaintModesPanel, GetColorDragTarget,
;            RefreshUiAState
; Every other function is internal. What this file still takes from the main script:
;   Utility functions kept outside on purpose (generic, not Rebelle-specific): ShowOSD (message on
;     screen, PadView.ahk); NormalizeBrushName (text, PadData.ahk); SafeMapDelete (Map helper,
;     BrushPad.ahk); IsPhysicalLButtonDown (mouse state, PadInput.ahk); PadRebellePercent (PadModel.ahk).
;   No call into the Sticky data: the name of a Favorites copy is mapped back to its original brush
;     by the function the script gives once at start (SetFavoriteNameLookup).
;   No global of the main script is read or written here. LastHexColor (HEX read last) is declared and used
;     here only; the rest of the script reads it through GetLastHexColor.
;   The current brush cache (CachedBrushInfo, BrushReadFailed...) is declared and used here only.
;     A brush object is the host's: the rest of the script reads only key, category and name, and passes it back.
; =====================================================================

; ---- Rebelle UI identifiers and cached UIA elements -----------------------------------------
global NavWinExe := "RebelleGroup"
GroupAdd NavWinExe, "ahk_exe Rebelle 8.exe"
GroupAdd NavWinExe, "ahk_exe Rebelle 7.exe"
global PropsPanelId := "MainWindow.DockProperties.PanelControls"
global PropsWaterSuffix := ".frameToolSettings.spinboxWater"
global PropsOpacitySuffix := ".frameToolSettings.spinboxOpacity"
global ColorPanelId := "MainWindow.DockColorAndColorSeet.PanelColorAndColorSet"
global MixingPaletteCanvasId := "MainWindow.DockPaleteMixer.PanelColorMixingPalette.ImageWidget"
global ColorHexId := "MainWindow.DockColorAndColorSeet.PanelColorAndColorSet.color_panel_splitter.widget.widget_color_sliders.frameSliders.frameHEX.lineEditHEX"
global FavoritesTargetGroup := "Sticky"  ; the Favorites group of the Sticky brushes (GetFavoritesGroupName)
global FavoriteNameLookup := ""          ; Favorites copy name -> original brush name, given by the script (SetFavoriteNameLookup)
global BrushDeleteShortcut := "^Backspace"   ; Rebelle shortcut that deletes the selected brush presets (SetBrushDeleteShortcut)
global FavoritesShortcut := "+b"         ; Rebelle shortcut that shows the Favorites brush category (SetFavoritesShortcut)
global LastToolId := ""                  ; tool id read last (GetLastToolId, GetLastToolCategory)
global WaterEl := ""
global OpacityEl := ""
global HexEl := ""
global LastHexColor := "808080"          ; HEX color read last in Rebelle (GetLastHexColor)
global LastWaterValue := 50
global LastOpacityValue := 100
global StickyItemCache := Map()
global StickyFavoritesCacheDirty := false
global StickyCacheWindowSig := ""
global StickyListCache := ""
global LastFavoriteGroupList := ""
global StickyCategoryPanelCache := ""
global StickyGroupHeaderCache := ""
global FavoriteTabCache := ""
global RecentTabCache := ""
global FavoriteTabsWindowSig := ""
global PropsElCache := Map()
global CategorySwitched := false
global BrushListPanelCache := Map()      ; panel AutomationId -> UIA element (periodic brush read only)
global BrushListPanelMissTick := Map()   ; panel AutomationId -> tick when it was found absent
global BrushPanelMissMs := 3000          ; a panel found absent is not searched again for this long (no physical input)
global BrushFramesContainer := ""        ; parent of the brush category frames (see GetBrushFramesContainer)
global BrushFramesContainerMissTick := 0 ; when it was last searched and not found
global PropsPanelCache := ""             ; Properties container (PropsPanelId), see GetPropsPanel
global PropsPanelCacheHwnd := 0          ; the window it was found in
; ---- Current brush cache: the last read of the current brush and when to read it again (RefreshCurrentBrush)
global CachedBrushInfo := ""             ; the brush read last ({key, category, name, hwnd, nameSource...}), "" = none
global BrushReadFailed := false          ; the last periodic read of the current brush found none (tool without brush)
global CachedBrushHwnd := 0              ; the Rebelle window that was read
global CachedBrushPanelHwnd := 0         ; the window where the brush panel was found (docked or floating)
global LastBrushCheck := 0               ; last quick read in the brush panel window
global LastBrushSearch := 0              ; last search through every Rebelle window

; =====================================================================
; Favorites panel: groups, tabs, brush items, delete
; =====================================================================

; Given by the script at start: fn(category, favoriteName) -> original brush name of that Favorites copy,
; "" when unknown (ResolveSelectedBrushName). The host never reads the script's data itself.
SetFavoriteNameLookup(fn)
{
    global FavoriteNameLookup
    FavoriteNameLookup := fn
}

; Shortcut sent to Rebelle to delete the selected brush presets. Not set in Rebelle by default:
; the user adds it in Rebelle's shortcuts.
GetDefaultBrushDeleteShortcut() => "^Backspace"
GetBrushDeleteShortcut() => BrushDeleteShortcut

; Hotkey syntax: modifiers (^ + !) then one key. False (shortcut unchanged) if not valid.
SetBrushDeleteShortcut(shortcut)
{
    global BrushDeleteShortcut
    if (!ParseShortcut(shortcut, &mods, &key))
        return false
    BrushDeleteShortcut := shortcut
    return true
}

; Shortcut sent to Rebelle to show the Favorites brush category. Set in Rebelle by default (Shift + B):
; changed here only when the user changed it in Rebelle.
GetDefaultFavoritesShortcut() => "+b"
GetFavoritesShortcut() => FavoritesShortcut

; Hotkey syntax: modifiers (^ + !) then one key. False (shortcut unchanged) if not valid.
SetFavoritesShortcut(shortcut)
{
    global FavoritesShortcut
    if (!ParseShortcut(shortcut, &mods, &key))
        return false
    FavoritesShortcut := shortcut
    return true
}

SendFavoritesShortcut()
{
    if (!ParseShortcut(FavoritesShortcut, &mods, &key))
        return false
    Send mods . "{" . key . "}"
    return true
}

; Splits a shortcut in hotkey syntax ("^Backspace") into its modifiers ("^") and its key ("Backspace")
ParseShortcut(shortcut, &mods, &key)
{
    mods := "", key := ""
    if (!RegExMatch(shortcut, "^([\^+!]*)([^\^+!\s]+)$", &m) || !GetKeyVK(m[2]))
        return false
    mods := m[1], key := m[2]
    return true
}

; Name of the Favorites group that holds the Sticky brushes (for messages)
GetFavoritesGroupName()
{
    global FavoritesTargetGroup
    return FavoritesTargetGroup
}

; Makes sure the brush is in Favorites (group 'Sticky').
; Returns {status, name, detail}, status = "exists" | "added" | "nogroup" | "unseen"
; (name = full brush name as listed in Favorites). Throws on UIA failure.
EnsureBrushInFavorites(info)
{
    global FavoritesTargetGroup

    brushName := GetFullBrushName(info)

    ; Copy the current brush preset
    Send "^+c"
    Sleep 50



    ; Reach Favorites
    categoryId := GetBrushCategoryPanelId("FAVORITE")
    ; The brush read just before (non-periodic, every window) saw Favorites hidden: skip the
    ; search that would fail and send the shortcut at once. If the shortcut cannot be
    ; sent (text field focused), fall back to the search, as before.
    seenState := info.HasOwnProp("favoritesState") ? info.favoritesState : -1
    seenAge := info.HasOwnProp("readTick") ? A_TickCount - info.readTick : -1
    if (seenState = 0 && seenAge >= 0 && seenAge < 1000) {
        panel := ""
        if (!TrySwitchCategoryByShortcut("FAVORITE", categoryId, &panel)) {
            panel := FindBrushCategoryPanel(categoryId)
            if (!panel || !IsUiaElementAlive(panel))
                throw Error("Favorites category not reachable")
        }
    } else {
        panel := FindBrushCategoryPanel(categoryId)
        if (!panel || !IsUiaElementAlive(panel)) {
            if (!TrySwitchCategoryByShortcut("FAVORITE", categoryId, &panel))
                throw Error("Favorites category not reachable")
        }
    }
    if (!EnsureFavoriteTabSelected())
        throw Error("Could not open the Favorite tab.")

    box := GetFavoritesBox(categoryId, panel)
    if (!box)
        throw Error("Favorites brush box not found")

    header := FindFavoriteGroupHeader(box)
    if (!header)
        return {status: "nogroup", name: brushName, detail: "", group: ""}

        ; Select Sticky as the paste target
    SelectFavoriteGroup(header)

    box := GetFavoritesBox(categoryId, panel)
    header := box ? FindFavoriteGroupHeader(box) : ""
    if (!box || !header) {
        Sleep 80
        box := GetFavoritesBox(categoryId, panel)
        header := box ? FindFavoriteGroupHeader(box) : ""
    }
    if (!box || !header)
        throw Error("Favorites Sticky group was lost")



    ; Always wait and re-read the tree before any further click or paste:
    ; stale coordinates can make Rebelle interpret a click as a brush move.
    EnsureFavoriteGroupOpen(header)

    box := GetFavoritesBox(categoryId, panel)
    header := box ? FindFavoriteGroupHeader(box) : ""

    if (!box || !header) {
        Sleep 100
        box := GetFavoritesBox(categoryId, panel)
        header := box ? FindFavoriteGroupHeader(box) : ""
    }

    if (!box || !header)
        throw Error("Favorites Sticky group was lost while opening it")


        

    ; Snapshot only Sticky; copies in other groups do not count.
    before := GetFavoriteGroupBrushNames(header)

    if (FavoritesHasBrush(before, brushName)) {
        return {status: "exists", name: brushName
            , detail: SelectFavoriteBrush(brushName, panel), group: FavoritesTargetGroup}
    }

    ; Add it to Sticky even if it exists in a different Favorites group
    Send "^+v"

    start := A_TickCount
    newName := WaitForNewFavorite(categoryId, before, 800, &after, &header, panel)
    if (newName = "") {
        if (!EnsureFavoriteTabSelected())
            throw Error("Could not reopen the Favorite tab.")
        box := GetFavoritesBox(categoryId, panel)
        header := box ? FindFavoriteGroupHeader(box) : ""
        if (header) {
            EnsureFavoriteGroupOpen(header)
            Sleep 100
        }
        newName := WaitForNewFavorite(categoryId, before, 500, &after, &header, panel)

        ; Confirm the new item after ensuring the Sticky list is visible.
        if (newName = "") {
            box := GetFavoritesBox(categoryId, panel)
            header := box ? FindFavoriteGroupHeader(box) : ""
            if (header) {
                EnsureFavoriteGroupOpen(header)
                Sleep 150
            }
            newName := WaitForNewFavorite(categoryId, before, 500, &after, &header, panel)
        }
    }

    if (newName = "") {
        return {status: "unseen", name: brushName, group: ""
            , detail: "Items before/after : " . before.Length . " / " . after.Length}
    }


    detail := SelectFavoriteBrush(newName, panel)
    return {status: "added", name: newName, group: FavoritesTargetGroup
        , detail: detail}
}

GetFavoritesBox(categoryId, panel := "")
{
    if (!panel || !IsUiaElementAlive(panel))
        panel := FindBrushCategoryPanel(categoryId)
    if (!panel)
        return ""
    return panel.FindFirst({AutomationId: categoryId . ".frameBrushPresets.boxBrushPresets"})
}

FindFavoriteGroupHeader(box)
{
    global FavoritesTargetGroup

    try {
        return box.FindFirst({Name: FavoritesTargetGroup, Type: "Text"})
    } catch {
        return ""
    }
}

ToggleFavoriteGroup(header)
{
    ; Clicking the arrow opens a closed group (and closes an open one)
    images := header.Parent.FindAll({Type: "Image"}, 2)
    if (images.Length = 0)
        throw Error("The group header arrow image was not found.")
    images[1].Click("left", 1, "", "", false, 0)
}

GetFavoriteGroupBrushNames(header)
{
    names := []
    try {
        list := header.Parent.Parent.Parent.FindFirst({Type: "List"})
        if (!list)
            return names

        for item in list.FindAll({Type: "ListItem"}) {
            try names.Push(item.Name)
        }
    }
    return names
}

; Searches only the current Sticky list and returns fresh ListItem elements.
FindFavoriteGroupBrushItemInList(header, brushName, &status, cacheGroupItems := false)
{
    global LastFavoriteGroupList, StickyItemCache

    LastFavoriteGroupList := ""
    status := "unknown"
    if (!IsFavoriteStickyHeaderValid(header))
        return ""

    try {
        list := header.Parent.Parent.Parent.FindFirst({Type: "List"})
        if (!list)
            return ""
        LastFavoriteGroupList := list
        wanted := NormalizeBrushName(brushName)
        matchedItem := ""
        for item in list.FindAll({Type: "ListItem"}) {
            try {
                itemName := NormalizeBrushName(item.Name)
                if (cacheGroupItems && itemName != "" && !StickyItemCache.Has(itemName))
                    StickyItemCache[itemName] := item
                if (itemName = wanted && !matchedItem) {
                    matchedItem := item
                    if (!cacheGroupItems) {
                        status := "found"
                        return item
                    }
                }
            }
        }
        if (matchedItem) {
            status := "found"
            return matchedItem
        }
        status := "missing"
    } catch {
    }
    return ""
}

; Reuses the Sticky header when valid, but always reads the list items fresh.
FindStickyFavoriteBrushItem(brushName, &status, &headerOut)
{
    global StickyGroupHeaderCache, LastFavoriteGroupList

    LastFavoriteGroupList := ""
    status := "unknown"
    headerOut := IsFavoriteStickyHeaderValid(StickyGroupHeaderCache)
        ? StickyGroupHeaderCache : ""
    if (!headerOut) {
        categoryId := GetBrushCategoryPanelId("FAVORITE")
        box := GetFavoritesBox(categoryId)
        headerOut := box ? FindFavoriteGroupHeader(box) : ""
    }
    if (!headerOut) {
        status := "missing"
        return ""
    }
    StickyGroupHeaderCache := headerOut

    item := FindFavoriteGroupBrushItemInList(headerOut, brushName, &status)
    return item
}

; Opens Sticky if needed, then selects the brush.
SelectFavoriteBrushByOpeningGroup(brushName)
{
    global LastFavoriteGroupList

    categoryId := GetBrushCategoryPanelId("FAVORITE")
    box := GetFavoritesBox(categoryId)
    header := box ? FindFavoriteGroupHeader(box) : ""
    if (!header)
        return ""

    EnsureFavoriteGroupOpen(header)

    wanted := NormalizeBrushName(brushName)
    Loop 6 {
        box := GetFavoritesBox(categoryId)
        header := box ? FindFavoriteGroupHeader(box) : ""
        if (!header)
            return ""
        item := ""
        try {
            list := header.Parent.Parent.Parent.FindFirst({Type: "List"})
            if (list) {
                for candidate in list.FindAll({Type: "ListItem"}) {
                    try {
                        if (NormalizeBrushName(candidate.Name) = wanted) {
                            item := candidate
                            break
                        }
                    }
                }
            }
        }
        if (item) {
            if (SelectStickyBrushItem(item, 500)) {
                LastFavoriteGroupList := list
                return item
            }
            break
        }
        Sleep 50
    }

    return ""
}

; The only place that knows the Rebelle version: true when the Rebelle window is Rebelle 7.
; Read from the process name, kept per window. Every Rebelle 7 / 8 difference asks it, here in the host.
IsRebelle7()
{
    static lastHwnd := 0, lastResult := false

    hwnd := GetNavWindowHwnd()
    if (!hwnd)
        return lastResult
    if (hwnd != lastHwnd) {
        try {
            lastResult := (WinGetProcessName("ahk_id " . hwnd) = "Rebelle 7.exe")
            lastHwnd := hwnd
        }
    }
    return lastResult
}

; Rebelle 8 shows two tabs above its Favorites list (Favorite / Recent); Rebelle 7 has none, its
; Favorites panel always shows the Favorites groups.
RebelleHasFavoriteTabs()
{
    return !IsRebelle7()
}

; Rebelle 8 deletes several selected brushes at once; Rebelle 7 allows one selected brush only.
RebelleDeletesSeveralBrushes()
{
    return !IsRebelle7()
}

; Without tabs (Rebelle 7), Favorites is the displayed view as soon as its panel is shown.
IsFavoritePanelShown()
{
    panel := FindBrushCategoryPanel(GetBrushCategoryPanelId("FAVORITE"))
    return !!panel && IsUiaElementAlive(panel)
}

IsFavoriteTabSelected()
{
    if (!RebelleHasFavoriteTabs())
        return IsFavoritePanelShown()
    if (!GetFavoriteTabElements(&favoriteTab, &recentTab))
        return false

    try {
        return favoriteTab.TogglePattern.CurrentToggleState = 1
            && recentTab.TogglePattern.CurrentToggleState = 0
    } catch {
        return false
    }
}

EnsureFavoriteTabSelected()
{
    if (!RebelleHasFavoriteTabs())
        return IsFavoritePanelShown() ? 1 : false      ; no tab to switch: 1 = nothing changed
    if (!GetFavoriteTabElements(&favoriteTab, &recentTab))
        return false

    try {
        ; Fast path: already in the right state, nothing to click or wait for.
        if (favoriteTab.TogglePattern.CurrentToggleState = 1
            && recentTab.TogglePattern.CurrentToggleState = 0)
            return 1                       ; already on Favorites: nothing changed
    } catch {
    }

    try {
        ; These two UIA checkboxes control separate Favorite and Recent views.
        ; Turn Recent off before enabling Favorite so the displayed list changes.
        recentState := recentTab.TogglePattern.CurrentToggleState
        if (recentState != 0) {
            recentTab.Click()
            ; Rebelle may switch to Favorites by itself once Recent is off, and the toggle
            ; state is read back with a delay. Clicking Favorite on that stale reading would
            ; toggle it off again and fall back to Recent: give it a moment first.
            start := A_TickCount
            while (A_TickCount - start < 200
                && favoriteTab.TogglePattern.CurrentToggleState != 1)
                Sleep 10
        }

        if (favoriteTab.TogglePattern.CurrentToggleState != 1)
            favoriteTab.Click()

        start := A_TickCount
        while (A_TickCount - start < 500) {
            if (favoriteTab.TogglePattern.CurrentToggleState = 1
                && recentTab.TogglePattern.CurrentToggleState = 0)
                return 2                   ; switched to Favorites
            Sleep 20
        }
    } catch {
    }
    return false
}

GetFavoriteTabElements(&favoriteTab, &recentTab)
{
    global FavoriteTabCache, RecentTabCache, FavoriteTabsWindowSig

    sig := GetRebelleWindowSig()
    if (sig != FavoriteTabsWindowSig) {
        FavoriteTabCache := ""
        RecentTabCache := ""
        FavoriteTabsWindowSig := sig
    }

    if (!IsUiaElementAlive(FavoriteTabCache)
        || !IsUiaElementAlive(RecentTabCache)) {
        FavoriteTabCache := ""
        RecentTabCache := ""

        panelId := GetBrushCategoryPanelId("FAVORITE")
        favoriteTabId := panelId . ".frameBrushPresets.buttonShowFavoriteBrushes"
        recentTabId := panelId . ".frameBrushPresets.buttonShowBrushHistory"
        ; Both tabs sit inside the Favorites frame: search that frame, not every Rebelle window.
        favoritePanel := ""
        try favoritePanel := FindBrushCategoryPanel(panelId)
        if (favoritePanel) {
            try FavoriteTabCache := favoritePanel.FindFirst({AutomationId: favoriteTabId})
            try RecentTabCache := favoritePanel.FindFirst({AutomationId: recentTabId})
        }
        if (!FavoriteTabCache || !RecentTabCache) {
            FavoriteTabCache := FindRebelleElement({AutomationId: favoriteTabId})
            RecentTabCache := FindRebelleElement({AutomationId: recentTabId})
        }
    }

    favoriteTab := FavoriteTabCache
    recentTab := RecentTabCache
    return !!favoriteTab && !!recentTab
}

IsFavoriteStickyHeaderValid(header)
{
    global FavoritesTargetGroup

    if (!header || !IsUiaElementAlive(header))
        return false
    try {
        return NormalizeBrushName(header.Name) = NormalizeBrushName(FavoritesTargetGroup)
    } catch {
        return false
    }
}

GetFavoriteGroupOpenStateByHeight(header)
{
    if (!IsFavoriteStickyHeaderValid(header))
        return -1

    try {
        list := header.Parent.Parent.Parent.FindFirst({Type: "List"})
        if (!list)
            return -1
        rect := list.Location
        if (!IsNumber(rect.h))
            return -1
        return rect.h > 0 ? 1 : 0
    } catch {
    }
    return -1
}

; Opens Favorites > Sticky before a deletion selection.
EnsureFavoriteStickyGroupOpen(&headerOut)
{
    global FavoritesTargetGroup, StickyGroupHeaderCache

    headerOut := ""
    if (!EnsureBrushCategoryVisible("FAVORITE", &panel))
        throw Error("Could not open the Favorite brush category.")

    tabResult := EnsureFavoriteTabSelected()
    if (!tabResult)
        throw Error("Could not open the Favorite tab.")
    if (tabResult = 2)
        Sleep 120

    categoryId := GetBrushCategoryPanelId("FAVORITE")
    box := GetFavoritesBox(categoryId)
    header := box ? FindFavoriteGroupHeader(box) : ""
    if (!header)
        throw Error("Favorites group '" . FavoritesTargetGroup . "' was not found.")

    EnsureFavoriteGroupOpen(header)
    box := GetFavoritesBox(categoryId)
    headerOut := box ? FindFavoriteGroupHeader(box) : ""
    if (!headerOut)
        throw Error("Favorites group '" . FavoritesTargetGroup . "' was lost after opening it.")
    StickyGroupHeaderCache := headerOut
    return true
}

; True when el, or one of its ancestors, has this AutomationId.
UiaHasAncestorId(el, automationId)
{
    try {
        Loop 20 {
            if (!el)
                return false
            if (el.AutomationId = automationId)
                return true
            el := el.Parent
        }
    } catch {
    }
    return false
}

; Last check before the delete shortcut (Ctrl+Backspace by default), which deletes what is selected in the list that has the keyboard focus.
; Everything must point at Favorites: the brushes to delete are selected and inside the Favorites panel (never a
; brush of its original category), Favorites (not Recent) is the displayed view, and the keyboard focus is inside
; the Favorites panel. At the slightest doubt nothing is deleted.
CanSendBrushDelete(items, &reason, source := "")
{
    global NavWinExe

    reason := ""
    if (!WinActive("ahk_group " . NavWinExe)) {
        reason := "Rebelle is not active"
        return false
    }
    favoriteId := GetBrushCategoryPanelId("FAVORITE")
    for item in items {
        if (!IsUiaElementAlive(item) || !IsBrushSelected(item)) {
            reason := "a brush is not selected in Favorites"
            return false
        }
        if (!UiaHasAncestorId(item, favoriteId)) {
            reason := "a brush is not in the Favorites panel"
            return false
        }
    }
    try {
        if (RebelleHasFavoriteTabs() && GetFavoriteTabElements(&favoriteTab, &recentTab)
            && (favoriteTab.TogglePattern.CurrentToggleState != 1
                || recentTab.TogglePattern.CurrentToggleState != 0)) {
            reason := "Favorites is not the displayed view"
            return false
        }
    } catch {
    }
    focused := ""
    try focused := UIA.GetFocusedElement()
    focusInFavorites := focused && UiaHasAncestorId(focused, favoriteId)
    if (!focusInFavorites) {
        reason := "the keyboard focus is not in Favorites"
        return false
    }
    return true
}

IsRebelleDeleteConfirmation(hwnd, expectedPid, expectedNames)
{
    try {
        if (WinGetPID("ahk_id " . hwnd) != expectedPid)
            return false

        root := UIA.ElementFromHandle(hwnd)
        ; Rebelle 7: the message box and its parts have no AutomationId, and two buttons (Yes, No).
        rebelle7 := IsRebelle7()
        if (root.Type != 50032 || root.ClassName != "QMessageBox"
            || (!rebelle7 && root.AutomationId != "MainWindow.MessageBox"))
            return false

        label := rebelle7
            ? root.FindFirst({Type: "Text", ClassName: "QLabel"})
            : root.FindFirst({AutomationId: "MainWindow.MessageBox.qt_msgbox_label"})
        if (!label)
            return false

        message := NormalizeBrushName(label.Name)
        if (!expectedNames.Length)
            return false
        for brushName in expectedNames
            if (!InStr(message, NormalizeBrushName(brushName)))
                return false

        if (rebelle7) {
            buttonBox := root.FindFirst({ClassName: "QDialogButtonBox"})
            return buttonBox && buttonBox.FindAll({Type: "Button"}).Length = 2
        }
        buttonBox := root.FindFirst({AutomationId: "MainWindow.MessageBox.qt_msgbox_buttonbox"
            , ClassName: "QDialogButtonBox"})
        return buttonBox && buttonBox.FindAll({Type: "Button"}).Length = 3
    } catch {
        return false
    }
}

; =====================================
; FAVORITES CLEANUP, BRUSH READ AND CACHE
; =====================================
; Reads the current brush and Rebelle's HEX color (the context of every Sticky command).
; quiet = no OSD on failure (prefetch while waiting for a 2nd press).
ReadStickyBrushAndColor(&brush, &color, quiet := false)
{
    brush := ""
    color := ""
    hwnd := GetNavWindowHwnd()
    if (!hwnd) {
        if (!quiet)
            ShowOSD("Rebelle window was not found.", 2500)
        return false
    }
    brush := GetCurrentBrushInfo(hwnd, true)
    if (!IsObject(brush)) {
        if (!quiet)
            ShowOSD("Cannot identify the current brush.", 3000)
        return false
    }
    CacheCurrentBrush(brush, hwnd, true)
    if (!TryReadCurrentHex(&color)) {
        if (!quiet)
            ShowOSD("Cannot read Rebelle's current HEX color.", 3000)
        return false
    }
    return true
}

CacheCurrentBrush(brush, navHwnd, searchedAllWindows := false)
{
    global CachedBrushInfo, CachedBrushHwnd, CachedBrushPanelHwnd
    global LastBrushCheck, LastBrushSearch, BrushReadFailed

    BrushReadFailed := false
    CachedBrushInfo := brush
    CachedBrushHwnd := navHwnd
    CachedBrushPanelHwnd := brush.hwnd
    LastBrushCheck := A_TickCount
    if (searchedAllWindows)
        LastBrushSearch := A_TickCount
}

; Periodic read of the current brush (SyncWithRebelle), at its own pace: another Rebelle window or no brush
; panel known = search every window (at most every 500 ms); otherwise a quick read in the brush panel
; window (every 450 ms) and a full search every second. Returns the cached brush ("" = none).
; While Alt is held (Rebelle's pipette, rule 11), Rebelle shows its pipette tool: not a brush change,
; so the cached brush is kept (the pad in use stays the same) and read again once Alt is released.
RefreshCurrentBrush(hwnd)
{
    global CachedBrushInfo, CachedBrushHwnd, CachedBrushPanelHwnd
    global LastBrushCheck, LastBrushSearch, BrushReadFailed

    panelCacheInvalid := !IsObject(CachedBrushInfo)
        || !CachedBrushPanelHwnd || !WinExist("ahk_id " . CachedBrushPanelHwnd)
    altHeld := GetKeyState("Alt", "P")
    if (altHeld) {
    } else if (hwnd != CachedBrushHwnd
        || (panelCacheInvalid && A_TickCount - LastBrushSearch >= 500)) {
        brush := GetCurrentBrushInfo(hwnd, true, true)
        if (IsObject(brush))
            CacheCurrentBrush(brush, hwnd, true)
        else {
            CachedBrushInfo := ""
            CachedBrushHwnd := hwnd
            CachedBrushPanelHwnd := 0
            LastBrushSearch := A_TickCount
            BrushReadFailed := true
        }
    } else if (!panelCacheInvalid && A_TickCount - LastBrushCheck >= 450) {
        brush := GetCurrentBrushInfo(CachedBrushPanelHwnd, false, true)
        LastBrushCheck := A_TickCount
        if (IsObject(brush))
            CacheCurrentBrush(brush, hwnd)
        else
            BrushReadFailed := true     ; tool without brush: the cached one is no longer the current tool

        if (A_TickCount - LastBrushSearch >= 1000) {
            fullBrushInfo := GetCurrentBrushInfo(hwnd, true, true)
            if (IsObject(fullBrushInfo))
                CacheCurrentBrush(fullBrushInfo, hwnd, true)
            else
                LastBrushSearch := A_TickCount
        }
    }
    return CachedBrushInfo
}

; Is a brush cached for this Rebelle window? (SyncWithRebelle may then skip its reads while nothing was touched)
IsBrushCacheFresh(hwnd)
{
    global CachedBrushInfo, CachedBrushHwnd

    return IsObject(CachedBrushInfo) && hwnd = CachedBrushHwnd
}

; The next RefreshCurrentBrush reads the brush panel again at once
ForceBrushCheck()
{
    global LastBrushCheck

    LastBrushCheck := 0
}

; The brush read last ("" = none). onlyIfCurrent: "" too when the last read found no brush (tool without brush).
; The object is for the host: the rest of the script reads only key, category and name, and passes it back.
GetCachedBrush(onlyIfCurrent := false)
{
    global CachedBrushInfo, BrushReadFailed

    return (onlyIfCurrent && BrushReadFailed) ? "" : CachedBrushInfo
}

; Is a brush known for the current tool? (a brush cached and the last read found one)
IsBrushKnown()
{
    global CachedBrushInfo, BrushReadFailed

    return IsObject(CachedBrushInfo) && !BrushReadFailed
}

; The original brush, selected in its category list (not its Favorites copy): never a Sticky
IsOriginalBrush(brush)
{
    return IsObject(brush) && brush.HasOwnProp("nameSource") && brush.nameSource = "list"
}

; The Favorites copy of the brush (the one a Sticky recalls)
IsFavoriteCopyBrush(brush)
{
    return IsObject(brush) && brush.HasOwnProp("nameSource") && brush.nameSource = "favorite"
}

; Is the brush name complete? Not when it was read from the Properties label, which Rebelle may truncate.
IsBrushNameReliable(brush)
{
    return !(brush.HasOwnProp("nameSource") && brush.nameSource = "label")
}

; The same brush (same category and window) with the stored identity of a Sticky (name and key)
BrushWithIdentity(brush, name, key)
{
    return {category: brush.category, name: name, key: key, hwnd: brush.hwnd, nameSource: "sticky"}
}

; The window where the brush panel was found last (Properties may be docked or floating) if it still
; exists, otherwise the given Rebelle window
GetBrushPanelHwnd(navHwnd)
{
    global CachedBrushPanelHwnd

    return (CachedBrushPanelHwnd && WinExist("ahk_id " . CachedBrushPanelHwnd))
        ? CachedBrushPanelHwnd : navHwnd
}

; After a Sticky recall: its Favorites copy is the current brush (cached in the brush panel window),
; and Favorites is the list that holds the selection (ResolveSelectedBrushName)
CacheRecalledStickyBrush(category, name, key, navHwnd)
{
    global BrushListLastSource
    BrushListLastSource := "favorite"
    CacheCurrentBrush({category: category, name: name, key: key, hwnd: GetBrushPanelHwnd(navHwnd)
        , nameSource: "favorite"}, navHwnd, true)
}

; used: Map of the normalized brush names still used by a pad (built by the caller).
; Returns the number of orphan brushes left in Favorites > Sticky, or -1 when stopped before the end.
CleanStickyFavoritesCore(used, isRetry := false)
{
    global FavoritesTargetGroup, StickyGroupHeaderCache

    mainHwnd := GetMainNavWindowHwnd()
    if (!mainHwnd) {
        ShowOSD("Cannot find Rebelle's main window.", 3000)
        return -1
    }
    WinActivate("ahk_id " . mainHwnd)
    if (!WinWaitActive("ahk_id " . mainHwnd, , 2)) {
        ShowOSD("Rebelle could not be activated.", 3000)
        return -1
    }

    ShowOSD("Looking for orphan brushes...", 3000)
    try {
        EnsureFavoriteStickyGroupOpen(&header)
    } catch as err {
        ShowOSD(err.Message, 3500)
        return -1
    }
    StickyGroupHeaderCache := header
    if (!IsFavoriteStickyHeaderValid(header)) {
        ShowOSD("Could not check Favorites > " . FavoritesTargetGroup . ".", 3500)
        return -1
    }

    ; One read of the group: keep the brushes without any pad.
    orphans := []
    list := ""
    try {
        list := header.Parent.Parent.Parent.FindFirst({Type: "List"})
        if (!list)
            throw Error("list not found")
        for item in list.FindAll({Type: "ListItem"}) {
            try {
                itemName := item.Name
                if (itemName != "" && !used.Has(NormalizeBrushName(itemName)))
                    orphans.Push({name: itemName, item: item})
            }
        }
    } catch {
        ShowOSD("Could not read Favorites > " . FavoritesTargetGroup . ".", 3500)
        return -1
    }
    if (!orphans.Length) {
        ShowOSD("No orphan brush in Favorites > " . FavoritesTargetGroup . ".", 2500)
        return 0
    }

    ; Rebelle 7 deletes one selected brush at a time: this pass takes the first orphan only, and
    ; the next pass (at the end) takes the following one, each with its own confirmation.
    orphanCount := orphans.Length
    if (!RebelleDeletesSeveralBrushes() && orphans.Length > 1)
        orphans := [orphans[1]]

    ShowOSD("Selecting " . orphans.Length . " orphan brush(es)...", 3000)
    selectedItems := []
    expectedNames := []
    try {
        SelectFavoriteGroup(header)
        Sleep 80
        try list.SetFocus()                 ; the keyboard focus must be in the Favorites list, not on the canvas
        for index, orphan in orphans {
            item := orphan.item
            if (!IsUiaElementAlive(item)) {
                item := FindStickyFavoriteBrushItem(orphan.name, &membership, &header)
                if (membership != "found" || !item)
                    throw Error("Could not find '" . orphan.name . "' in Favorites > "
                        . FavoritesTargetGroup . ".")
            }
            ; First brush: normal click; the following ones: Ctrl+click (multiple selection).
            if (index = 1) {
                item.Click("left", 1, "", "", false, 0)
            } else {
                Send "{Ctrl down}"
                try {
                    item.Click("left", 1, "", "", false, 0)
                } finally {
                    Send "{Ctrl up}"
                }
            }
            if (!WaitBrushSelected(item, 500))
                throw Error("Could not select '" . orphan.name . "' in Favorites > "
                    . FavoritesTargetGroup . ".")
            selectedItems.Push(item)
            expectedNames.Push(orphan.name)
        }
    } catch as err {
        ShowOSD(err.Message . " Nothing was deleted.", 3500)
        return -1
    }

    ; Last check before the delete shortcut (Favorites panel, selection and keyboard focus).
    ; Selecting a different brush makes Rebelle give the focus back to the canvas, so the focus
    ; is recovered here without losing the multiple selection. The check stays the safety net.
    start := A_TickCount
    why := ""
    attempt := 0
    while (!CanSendBrushDelete(selectedItems, &why, "Clean Sticky Favorites")) {
        if (A_TickCount - start >= 1500) {
            ; A second pass from scratch has always worked after a first failure: try it once.
            if (!isRetry) {
                Sleep 150
                return CleanStickyFavoritesCore(used, true)
            }
            focusInfo := ""
            try {
                f := UIA.GetFocusedElement()
                focusInfo := " | focus: " . f.AutomationId . " / " . f.Type
            }
            ShowOSD("Not deleted (" . why . ")" . focusInfo . ".", 5000)
            return -1
        }
        attempt += 1
        lastItem := selectedItems[selectedItems.Length]
        try {
            if (attempt = 1) {
                list.SetFocus()
            } else if (selectedItems.Length = 1) {
                ; Already selected brush: a plain click only gives the focus back to the list.
                lastItem.Click("left", 1, "", "", false, 0)
            } else if (attempt = 2) {
                ; Deselect, then reselect the last brush with Ctrl+click: the brush is already the
                ; current one, so the focus stays in the list.
                Send "{Ctrl down}"
                try {
                    lastItem.Click("left", 1, "", "", false, 0)
                    Sleep 60
                    lastItem.Click("left", 1, "", "", false, 0)
                } finally {
                    Send "{Ctrl up}"
                }
                WaitBrushSelected(lastItem, 500)
            } else {
                list.SetFocus()
            }
        }
        Sleep 80
    }

    ParseShortcut(BrushDeleteShortcut, &deleteMods, &deleteKey)
    Send deleteMods . "{" . deleteKey . "}"
    Sleep 120
    confirmationHwnd := WaitForRebelleConfirmation(mainHwnd, expectedNames, 3000)
    if (!confirmationHwnd) {
        ShowOSD("Rebelle's deletion confirmation was not detected; nothing was deleted.", 3500)
        return -1
    }
    if (!WinWaitClose("ahk_id " . confirmationHwnd, , 60)) {
        ShowOSD("Deletion was not confirmed.", 3500)
        return -1
    }

    ; The confirmation modal swallowed the key-up events of the delete shortcut
    ; above, so Rebelle/Qt keeps a stale chord: pressing Ctrl alone later
    ; reformed the shortcut and reopened the deletion dialog. Any key
    ; event resynchronizes Qt, so purge the stuck keys, then send one
    ; complete press/release of an inert key (F24 is unused here) to force
    ; that resync while the focus is back in Rebelle's main window.
    if (WinActive("ahk_id " . mainHwnd)) {
        Send "{" . deleteKey . " up}"
        Sleep 10
        for mod in StrSplit(deleteMods) {
            Send "{" . Map("^", "Ctrl", "+", "Shift", "!", "Alt")[mod] . " up}"
            Sleep 10
        }
        Send "{F24}"
        Sleep 40
    }

    ; Count what Rebelle really removed.

    removed := 0
    for orphan in orphans {
        if (WaitForStickyFavoriteRemoval(orphan.name, 1000, &membership))
            removed += 1
    }
    InvalidateStickyItemsAfterFavoriteRemoval()
    ShowOSD(removed . " orphan brush(es) removed from Favorites > " . FavoritesTargetGroup . ".", 3000)
    left := orphanCount - removed
    ; Rebelle 7: next orphan. Stops when the brush was not removed (No, or an error).
    if (removed && left > 0 && !RebelleDeletesSeveralBrushes())
        return CleanStickyFavoritesCore(used)
    return left
}

; Confirms removal with repeated fresh searches of Favorites > Sticky.
WaitForStickyFavoriteRemoval(brushName, timeoutMs, &status)
{
    global LastFavoriteGroupList

    start := A_TickCount
    missingReads := 0
    loop {
        FindStickyFavoriteBrushItem(brushName, &status, &header)
        if (status = "missing" && IsObject(LastFavoriteGroupList)) {
            missingReads += 1
            if (missingReads >= 2)
                return true
        } else {
            missingReads := 0
        }
        if (A_TickCount - start >= timeoutMs)
            return false
        Sleep 120
    }
}

WaitForRebelleConfirmation(mainHwnd, expectedNames, timeoutMs)
{
    try pid := WinGetPID("ahk_id " . mainHwnd)
    catch
        return 0

    start := A_TickCount
    while (A_TickCount - start < timeoutMs) {
        for hwnd in WinGetList("ahk_pid " . pid)
            if (IsRebelleDeleteConfirmation(hwnd, pid, expectedNames))
                return hwnd
        Sleep 50
    }
    return 0
}

; =====================================================================
; Sticky brush recall: UIA item cache and selection
; =====================================================================

; Sticky stored in Favorites : select the copy there (full name, group 'Sticky').
; If it is gone, error msg
; ---- Sticky recall UIA cache -------------------------------------------------------
; After the first recall, the repeated root-level UIA searches (Favorites panel, tabs, group
; list) are skipped. They are slow when the brush panel is docked, because the UIA tree is
; then the whole main window. Every cached element is validated (visible, same name) before
; use, and any doubt falls back to the original full lookup: a floating panel never pays
; more than a few property reads.
ClearStickyUiaCache()
{
    global StickyItemCache, StickyListCache, StickyCategoryPanelCache, StickyGroupHeaderCache
    global FavoriteTabCache, RecentTabCache, FavoriteTabsWindowSig

    StickyItemCache := Map()
    StickyListCache := ""
    StickyCategoryPanelCache := ""
    StickyGroupHeaderCache := ""
    FavoriteTabCache := ""
    RecentTabCache := ""
    FavoriteTabsWindowSig := ""
}

InvalidateStickyItemsAfterFavoriteRemoval()
{
    global StickyItemCache, StickyListCache, LastFavoriteGroupList
    global StickyFavoritesCacheDirty

    StickyItemCache := Map()
    StickyListCache := ""
    LastFavoriteGroupList := ""
    StickyFavoritesCacheDirty := true
}

IsStickyItemValid(item, wanted)
{
    if (!item || !IsUiaElementAlive(item))
        return false
    try {
        if (NormalizeBrushName(item.Name) != wanted)
            return false
        r := item.BoundingRectangle
        return r.r > r.l && r.b > r.t
    } catch {
        return false
    }
}

TrySelectStickyBrushFromCache(info, brushKey, contextReady := false)
{
    global CachedBrushInfo, CachedBrushPanelHwnd, StickyItemCache, StickyCacheWindowSig
    global StickyCategoryPanelCache

    ; A different brush cannot be clicked before the Favorites context is ready.
    ; Reuse the current selection when it is already the requested Sticky brush.
    if (!contextReady && (!IsObject(CachedBrushInfo) || CachedBrushInfo.key != brushKey))
        return false
    ; The original brush is selected in its category (not the Favorites copy): the Favorites item may
    ; still look selected (stale), so the full route that opens Favorites must run.
    if (!contextReady && CachedBrushInfo.HasOwnProp("nameSource") && CachedBrushInfo.nameSource = "list")
        return false

    ; Only use cached items for a docked panel; floating-panel behavior stays unchanged.
    mainHwnd := GetMainNavWindowHwnd()
    if (!mainHwnd || CachedBrushPanelHwnd != mainHwnd)
        return false

    sig := GetRebelleWindowSig()
    if (sig != StickyCacheWindowSig) {
        ClearStickyUiaCache()
        StickyCacheWindowSig := sig
        return false
    }

    ; A cached ListItem can resolve to the same row index in another visible category.
    ; Only click it while the Favorites category panel itself is still visible.
    if (!IsUiaElementAlive(StickyCategoryPanelCache))
        return false

    wanted := NormalizeBrushName(info.fullName)
    if (wanted = "" || !StickyItemCache.Has(wanted))
        return false

    item := StickyItemCache[wanted]
    if (!IsStickyItemValid(item, wanted)) {
        StickyItemCache.Delete(wanted)
        return false
    }

    if (IsObject(CachedBrushInfo) && CachedBrushInfo.key = brushKey && IsBrushSelected(item))
        return true

    try {
        if (SelectStickyBrushItem(item, 500))
            return true
    } catch {
    }
    StickyItemCache.Delete(wanted)
    return false
}

SelectStickyBrush(info, brushKey)
{
    global FavoritesTargetGroup, StickyItemCache, StickyListCache, StickyCategoryPanelCache
    global StickyGroupHeaderCache, StickyCacheWindowSig, LastFavoriteGroupList, CachedBrushPanelHwnd

    if (info.location != "FAVORITE" || info.fullName = "")
        throw Error("Brush is not registered in Favorites > Sticky.")

    wanted := NormalizeBrushName(info.fullName)
    mainHwnd := GetMainNavWindowHwnd()
    docked := mainHwnd && (CachedBrushPanelHwnd = mainHwnd)
    if (docked) {
        ; Switch to Favorites before using any cached ListItem; its row index is shared
        ; with whichever brush category was previously active.
        activated := ActivateFavoriteBrushCategory()
        if (!activated)
            throw Error("Favorites could not be opened.")
    }
    sig := GetRebelleWindowSig()
    if (sig != StickyCacheWindowSig) {
        ClearStickyUiaCache()
        StickyCacheWindowSig := sig
    }
    if (!docked)
        ClearStickyUiaCache()
    favoritePanel := IsUiaElementAlive(StickyCategoryPanelCache) ? StickyCategoryPanelCache : ""
    if (!favoritePanel && !EnsureBrushCategoryVisible("FAVORITE", &favoritePanel))
        throw Error("Favorites could not be opened.")
    tabResult := EnsureFavoriteTabSelected()
    if (!tabResult)
        throw Error("Could not open the Favorite tab to check Favorites > "
            . FavoritesTargetGroup . ".")
    ; Coming from Recent: the list is rebuilt after the switch. Looking for the Sticky group
    ; or clicking a cached row before that lands on the old content.
    if (tabResult = 2)
        Sleep 120

    categoryId := GetBrushCategoryPanelId("FAVORITE")
    header := IsFavoriteStickyHeaderValid(StickyGroupHeaderCache) ? StickyGroupHeaderCache : ""
    if (!header) {
        box := GetFavoritesBox(categoryId)
        header := box ? FindFavoriteGroupHeader(box) : ""
        if (!header)
            throw Error("Favorites group '" . FavoritesTargetGroup . "' was not found.")
        StickyGroupHeaderCache := header
    }
    groupState := GetFavoriteGroupOpenStateByHeight(header)
    if (groupState != 1) {
        groupState := EnsureFavoriteGroupOpen(header)
        if (groupState = 2) {
            box := GetFavoritesBox(categoryId)
            header := box ? FindFavoriteGroupHeader(box) : ""
            if (!header)
                throw Error("Favorites group '" . FavoritesTargetGroup . "' was not found after opening it.")
            StickyGroupHeaderCache := header
            Sleep 80
        }
    }

    ; Open Sticky before clicking cached or hidden ListItems.
    if (docked && groupState != 2 && TrySelectStickyBrushFromCache(info, brushKey, true))
        return

    LastFavoriteGroupList := ""

    item := ""
    membership := "unknown"
    try {
        item := GetFavoriteGroupBrushItem(info.fullName, &membership, &header, true)
    } catch {
        membership := "unknown"
    }
    if (membership != "found" || !item || !IsFavoriteTabSelected()) {
        if (!EnsureFavoriteTabSelected())
            throw Error("Could not open the Favorite tab to check Favorites > "
                . FavoritesTargetGroup . ".")
        Sleep 120
        item := ""
        membership := "unknown"
        try {
            item := GetFavoriteGroupBrushItem(info.fullName, &membership, &header, true)
        } catch {
            membership := "unknown"
        }
        if (membership = "missing")
            throw Error("The brush for this Sticky was not found in Favorites > "
                . FavoritesTargetGroup . ". You can delete this Sticky.")
        if (membership != "found" || !item)
            throw Error("Could not check Favorites > " . FavoritesTargetGroup . ".")
    }

    if (!SelectStickyBrushItem(item, 500)) {
        ; A closed group keeps its items in the UIA tree (hidden), so verify selection
        ; and refresh after opening it before retrying.
        item := SelectFavoriteBrushByOpeningGroup(info.fullName)
        if (!item)
            throw Error("Could not select the brush in Favorites > " . FavoritesTargetGroup . ".")
    }

    ; Remember the element and its Sticky group list for the next recalls.
    StickyItemCache[wanted] := item
    if (LastFavoriteGroupList)
        StickyListCache := LastFavoriteGroupList
    StickyCategoryPanelCache := favoritePanel
    StickyGroupHeaderCache := header
}

; =====================================================================
; Brush reading and selection (current brush, tool id, lists, panels)
; =====================================================================

IsTextFieldFocused()
{
    try {
        el := UIA.GetFocusedElement()
        return el && el.Type = 50004
    } catch {
        return false
    }
}

; =====================================
; PANEL INTERACTION REFRESH
; =====================================
PanelInteractionRefresh()
{
    global WaterEl, OpacityEl, LastToolId
    WaterEl := ""
    OpacityEl := ""
    LastToolId := ""

    hwnd := GetNavWindowHwnd()
    if (hwnd)
        RefreshUiAState(hwnd)
}

IsPointInPaintModesPanel(x, y)
{
    panel := FindRebelleElement({
        AutomationId: "MainWindow.DockTools.PanelBrushes.frame.framePaintModes"
    })
    if (panel) {
        try {
            for button in panel.FindAll({}) {
                try {
                    if (InStr(button.AutomationId,
                        "MainWindow.DockTools.PanelBrushes.frame.framePaintModes.buttonPaint") != 1
                        || button.IsOffscreen)
                        continue
                    r := button.BoundingRectangle
                    if (x >= r.l && x <= r.r && y >= r.t && y <= r.b)
                        return true
                } catch {
                }
            }
        } catch {
        }
    }

    try {
        element := UIA.ElementFromPoint(x, y)
        Loop 10 {
            automationId := element.AutomationId
            if (InStr(automationId,
                "MainWindow.DockTools.PanelBrushes.frame.framePaintModes.buttonPaint") = 1)
                return true

            element := element.Parent
            if (!element)
                break
        }
    } catch {
    }

    return false
}

; True when the point is on Rebelle's canvas (MainWindow.GLWidget, see treeCanvas.txt). The element under
; the point is read, so a floating panel over the canvas (e.g. the Color panel) is not the canvas.
IsPointOnRebelleCanvas(x, y)
{
    try {
        element := UIA.ElementFromPoint(x, y)
        Loop 3 {                         ; the GLWidget itself, or one of its few children
            if (!element)
                break
            if (element.AutomationId = "MainWindow.GLWidget")
                return true
            element := element.Parent
        }
    } catch {
    }
    return false
}

GetColorDragTarget()
{
    global ColorPanelId, MixingPaletteCanvasId

    MouseGetPos &x, &y
    try {
        element := UIA.ElementFromPoint(x, y)
        Loop 12 {
            if (!element)
                break
            if (element.AutomationId = MixingPaletteCanvasId)
                return "mixingPalette"
            if (element.AutomationId = ColorPanelId)
                return "colorPanel"
            element := element.Parent
        }
    } catch {
    }

    try {
        hwnd := GetNavWindowHwnd()
        if (!hwnd)
            return ""
        root := UIA.ElementFromHandle(hwnd)
        canvas := root.FindFirst({AutomationId: MixingPaletteCanvasId})
        if (canvas && !canvas.IsOffscreen) {
            rect := canvas.BoundingRectangle
            if (rect && x >= rect.l && x < rect.r && y >= rect.t && y < rect.b)
                return "mixingPalette"
        }
    } catch {
    }
    return ""
}

; =====================================
; UIA STATE REFRESH
; =====================================
RefreshUiAState(hwnd)
{
    global WaterEl, OpacityEl
    global LastToolId

    toolId := GetCurrentToolId()
    if (toolId != "" && toolId != LastToolId) {
        LastToolId := toolId
        WaterEl := ""
        OpacityEl := ""
    }

    if (PropsElementsMissing())
        EnsurePropsElements()

    EnsureHexElement()
}

; =====================================
; CURRENT TOOL DETECTION
; =====================================
GetCurrentToolId(hwnd := 0, searchAllWindows := false, knownRoot := "")
{
    global NavWinExe, PropsPanelId, PropsWaterSuffix, PropsOpacitySuffix
    if (!hwnd)
        hwnd := GetNavWindowHwnd()
    if (!hwnd)
        return ""

    panelHwnds := searchAllWindows ? WinGetList("ahk_group " . NavWinExe) : [hwnd]
    try {
        for panelHwnd in panelHwnds {
            try {
                root := (panelHwnd = hwnd && knownRoot) ? knownRoot : UIA.ElementFromHandle(panelHwnd)
                panel := GetPropsPanel(panelHwnd, root)
                if (!panel)
                    continue

                for child in panel.FindAll({}) {
                    if (child.IsOffscreen)
                        continue
                    id := GetPropsToolId(child.AutomationId)
                    if (!id)
                        continue

                    nameAutomationId := InStr(id, ".PanelControlsCombined_")
                        ? id . ".framePresetName.labelPresetName"
                        : id . ".frameToolSettings.labelPresetName"
                    nameElement := panel.FindFirst({AutomationId: nameAutomationId})
                    if (nameElement && !nameElement.IsOffscreen && Trim(nameElement.Name) != "")
                        return id

                    waterSpin := panel.FindFirst({AutomationId: id . PropsWaterSuffix})
                    opacitySpin := panel.FindFirst({AutomationId: id . PropsOpacitySuffix})
                    if ((waterSpin && !waterSpin.IsOffscreen) || (opacitySpin && !opacitySpin.IsOffscreen))
                        return id
                }
            } catch {
            }
        }
    } catch {
    }
    return ""
}

; Name of the selected ListItem inside a brush list panel ("" if none). Visible rows first,
; then rows hidden in a collapsed group.
GetSelectedListItemName(panel)
{
    if (!panel)
        return ""
    items := ""
    try items := panel.FindAll({Type: "ListItem", SelectionItemIsSelected: true})
    if (!IsObject(items))
        return ""
    hiddenName := ""
    for item in items {
        try {
            itemName := Trim(item.Name)
            if (itemName = "")
                continue
            if (!item.IsOffscreen)
                return itemName
            if (hiddenName = "")
                hiddenName := itemName
        } catch {
        }
    }
    return hiddenName
}

; Full name of the brush currently selected, read from the lists only (never from the Properties
; label). Searches every Rebelle window, so it works with docked and floating panels.
;   source "list"     : selected item of the category list
;   source "favorite" : selected item of Favorites (a Sticky brush); favoriteName = its full name,
;                       and the returned name/key follow the Sticky stored for that Favorites brush
; Only the periodic read of SyncWithRebelle uses the cache; every other caller keeps the plain search
; (script-driven changes are not physical input, so a cached "absent" could be stale for them).
GetBrushListPanel(panelId, periodic, hwnd := 0, knownRoot := "")
{
    if (periodic)
        return FindBrushListPanelCached(panelId)

    ; The frames container, when known, answers for every window (docked or floating panels).
    if (GetBrushFramesContainer())
        return FindBrushCategoryPanel(panelId)
    ; Docked panels usually share the Properties window tree; search it before all Rebelle windows.
    if (knownRoot) {
        try {
            panel := knownRoot.FindFirst({AutomationId: panelId})
            if (panel)
                return panel
        } catch {
        }
    } else if (hwnd) {
        try {
            root := UIA.ElementFromHandle(hwnd)
            panel := root.FindFirst({AutomationId: panelId})
            if (panel)
                return panel
        } catch {
        }
    }
    return FindBrushCategoryPanel(panelId)
}

; Same result as FindBrushCategoryPanel, for the periodic brush read only. A found panel is reused
; while its UIA element is alive (no search of the whole tree each read); a panel found absent is
; remembered until the next physical input or BrushPanelMissMs. Other code keeps the plain search.
FindBrushListPanelCached(panelId)
{
    global BrushListPanelCache, BrushListPanelMissTick, BrushPanelMissMs

    if (BrushListPanelCache.Has(panelId)) {
        panel := BrushListPanelCache[panelId]
        try {
            offscreen := panel.IsOffscreen    ; throws when the element no longer exists
            return panel
        } catch {
            BrushListPanelCache.Delete(panelId)
        }
    }
    if (BrushListPanelMissTick.Has(panelId)) {
        missAge := A_TickCount - BrushListPanelMissTick[panelId]
        if (missAge < BrushPanelMissMs && A_TimeIdlePhysical >= missAge)
            return ""
        BrushListPanelMissTick.Delete(panelId)
    }
    panel := FindBrushCategoryPanel(panelId)
    if (panel) {
        BrushListPanelCache[panelId] := panel
        return panel
    }
    BrushListPanelMissTick[panelId] := A_TickCount
    return ""
}

GetCurrentBrushInfo(hwnd := 0, searchAllWindows := false, periodic := false)
{
    global NavWinExe, PropsPanelId, LastToolId, WaterEl, OpacityEl
    global CachedBrushPanelHwnd

    if (!hwnd)
        hwnd := GetNavWindowHwnd()
    if (!hwnd)
        return ""

    panelHwnds := searchAllWindows ? WinGetList("ahk_group " . NavWinExe) : [hwnd]
    ; The window where the brush was found last time (CachedBrushPanelHwnd) is tried first: the
    ; other Rebelle windows usually have no Properties panel, and each costs a tree search.
    if (searchAllWindows && CachedBrushPanelHwnd) {
        for index, candidate in panelHwnds {
            if (candidate = CachedBrushPanelHwnd) {
                panelHwnds.RemoveAt(index)
                panelHwnds.InsertAt(1, candidate)
                break
            }
        }
    }
    for panelHwnd in panelHwnds {
        try {
            root := UIA.ElementFromHandle(panelHwnd)
            toolId := GetCurrentToolId(panelHwnd, false, root)
            if (!toolId)
                continue

            if (toolId != LastToolId) {
                LastToolId := toolId
                WaterEl := ""
                OpacityEl := ""
            }

            panel := GetPropsPanel(panelHwnd, root)
            if (!panel)
                continue

            nameAutomationId := InStr(toolId, ".PanelControlsCombined_")
                ? toolId . ".framePresetName.labelPresetName"
                : toolId . ".frameToolSettings.labelPresetName"
            nameElement := panel.FindFirst({AutomationId: nameAutomationId})
            if (!nameElement)
                continue

            if (!RegExMatch(toolId, "PanelControls(?:Combined|Horizontal|Vertical)_(.+)$", &match))
                continue
            category := match[1]

            ; The Properties label is only a "something is displayed" marker and, at most, a
            ; change detector: it is truncated by Rebelle, so it is never used as an identity.
            labelToken := ""
            try labelToken := Trim(nameElement.Name)

            nameSource := ""
            favoriteName := ""
            favoritesState := -1
            brushName := ResolveSelectedBrushName(category, &nameSource, &favoriteName
                , periodic, panelHwnd, root, &favoritesState)
            if (brushName = "") {
                ; No brush list is on screen: keep the identity already known for this very
                ; brush (same category, same label) instead of reading it from the label.
                cached := IsObject(CachedBrushInfo) ? CachedBrushInfo : ""
                if (IsObject(cached) && cached.HasOwnProp("labelToken") && cached.labelToken = labelToken
                    && labelToken != "" && StrLower(cached.category) = StrLower(category)
                    && cached.nameSource != "label") {
                    brushName := cached.name
                    nameSource := cached.nameSource
                    if (cached.HasOwnProp("fullName"))
                        favoriteName := cached.fullName
                }
            }
            if (brushName = "") {
                ; Last resort (nothing else known): the label. The result is flagged so that no
                ; Sticky is created or looked up from this truncated name.
                brushName := labelToken
                nameSource := "label"
            }
            if (brushName = "")
                continue

            key := StrLower(category . "|" . brushName)
            info := {category: category, name: brushName, key: key, hwnd: panelHwnd
                , nameSource: nameSource, labelToken: labelToken}
            if (favoriteName != "")
                info.fullName := favoriteName
            ; A non-periodic read searched every Rebelle window for Favorites, so this state can be
            ; trusted for a moment (the periodic read may remember a stale "absent").
            if (!periodic) {
                info.favoritesState := favoritesState
                info.readTick := A_TickCount
            }
            return info
        } catch {
            continue
        }
    }
    return ""
}

; =====================================================================
; Properties and color: water / opacity / HEX read and write
; =====================================================================

CaptureStickyBrushValues(brush, &water, &opacity)
{
    global WaterEl, OpacityEl, LastToolId, LastWaterValue, LastOpacityValue

    SetPropsElementsForCategory(brush.category)
    suffix := "_" . brush.category
    if (!OpacityEl || SubStr(LastToolId, -StrLen(suffix)) != suffix)
        return false
    ; brush without a Water field (pencil...): only color and opacity count, water = 0
    noWater := !WaterEl && CategoryHasNoWater(brush.category)
    if (!WaterEl && !noWater)
        return false

    try {
        waterValue := noWater ? 0 : WaterEl.Value
        opacityValue := OpacityEl.Value
    } catch {
        return false
    }
    if (!IsNumber(waterValue) || !IsNumber(opacityValue))
        return false

    water := noWater ? 0 : Max(0, Min(100, Integer(waterValue)))
    opacity := Max(0, Min(100, Integer(opacityValue)))
    if (!noWater)
        LastWaterValue := water
    LastOpacityValue := opacity
    return true
}

SetPropsElementsForCategory(category)
{
    global WaterEl, OpacityEl, LastToolId, PropsElCache, CategorySwitched

    if (!CategorySwitched && PropsElCache.Has(category)) {
        cached := PropsElCache[category]
        if ((cached.water ? IsUiaElementAlive(cached.water) : CategoryHasNoWater(category))
            && IsUiaElementAlive(cached.opacity)) {
            WaterEl := cached.water
            OpacityEl := cached.opacity
            LastToolId := cached.toolId
            return
        }
    }
    SafeMapDelete(PropsElCache, category)

    suffix := "_" . category
    Loop 20 {
        WaterEl := ""
        OpacityEl := ""
        if (EnsurePropsElements() && OpacityEl
            && SubStr(LastToolId, -StrLen(suffix)) = suffix
            && (WaterEl || CategoryHasNoWater(category))) {
            PropsElCache[category] := {water: WaterEl, opacity: OpacityEl, toolId: LastToolId}
            return
        }
        Sleep 50
    }
    EnsurePropsElements()
}

; =====================================
; WATER / OPACITY SPINBOXES
; =====================================
EnsurePropsElements()
{
    global WaterEl, OpacityEl
    global PropsPanelId, PropsWaterSuffix, PropsOpacitySuffix
    global LastToolId, NavWinExe

    WaterEl := ""
    OpacityEl := ""
    for hwnd in WinGetList("ahk_group " . NavWinExe) {
        try {
            root := UIA.ElementFromHandle(hwnd)
            panel := GetPropsPanel(hwnd, root)
            if (!panel)
                continue

            for child in panel.FindAll({}) {
                if (child.IsOffscreen)
                    continue
                toolId := GetPropsToolId(child.AutomationId)
                if (!toolId)
                    continue

                waterSpin := ""
                opacitySpin := ""
                try waterSpin := panel.FindFirst({AutomationId: toolId . PropsWaterSuffix})
                try opacitySpin := panel.FindFirst({AutomationId: toolId . PropsOpacitySuffix})
                if (waterSpin && waterSpin.IsOffscreen)
                    waterSpin := ""
                if (opacitySpin && opacitySpin.IsOffscreen)
                    opacitySpin := ""
                ; Hidden controls can remain in UIA after switching to an opacity-only brush.
                waterExists := waterSpin ? true : false
                waterEdit := waterSpin ? waterSpin.FindFirst({Type: "Edit"}) : ""
                opacityEdit := opacitySpin ? opacitySpin.FindFirst({Type: "Edit"}) : ""
                if (!waterEdit && !opacityEdit)
                    continue

                LastToolId := toolId
                WaterEl := waterEdit
                OpacityEl := opacityEdit
                NoteToolWaterScan(toolId, waterExists, opacityEdit ? true : false)
                return true
            }
        }
        catch {
        }
    }
    return false
}

; Both fields are needed, except for a tool known to have no Water field: its opacity field
; alone is enough (no useless rescan every second).
PropsElementsMissing()
{
    global WaterEl, OpacityEl

    return !OpacityEl || (!WaterEl && !CurrentToolHasNoWater())
}

; Water / opacity shown by the Properties fields, read now (no cached value, no clamp).
; False when they cannot be read. water = "" when the tool has no Water field.
TryReadBrushValues(&water, &opacity)
{
    global WaterEl, OpacityEl

    water := "", opacity := ""
    try {
        if (WaterEl)
            water := Integer(WaterEl.Value)
        opacity := Integer(OpacityEl.Value)
    } catch {
        return false
    }
    return true
}

HasOpacityField()
{
    global OpacityEl

    return OpacityEl ? true : false
}

; Writes color into Rebelle's HEX field (no read-back: the caller confirms with TryReadCurrentHex).
; Returns "" when written, "field" when the HEX field is unavailable, else the error message.
WriteHexColor(color)
{
    global HexEl

    EnsureHexElement()
    if (!HexEl)
        return "field"
    try {
        HexEl.Value := color
    } catch as err {
        HexEl := ""
        return err.Message
    }
    return ""
}

; Returns true when every value that could be written was written. With silent := true a
; failure is not shown (the caller retries). On failure the cached property fields are
; dropped, so the next lookup finds the current ones (panel floating <-> docked).
WriteBrushValues(water, opacity, refresh := true, silent := false)
{
    global WaterEl, OpacityEl, LastWaterValue, LastOpacityValue, PropsElCache

    ; water 0 = not applicable (brush without Water field): never written, never cached
    if (water > 0)
        LastWaterValue := PadRebellePercent(water)          ; rules: PadRebellePercent (1-100)
    LastOpacityValue := PadRebellePercent(opacity)
    if (refresh)
        EnsurePropsElements()

    ok := true
    if (WaterEl && water > 0) {
        try {
            WaterEl.Value := String(LastWaterValue)
        } catch as err {
            ok := false
            if (!silent)
                ShowOSD("Could not set Water value: " . err.Message, 3500)
            WaterEl := ""
            PropsElCache := Map()
        }
    }
    if (OpacityEl) {
        try {
            OpacityEl.Value := String(LastOpacityValue)
        } catch as err {
            ok := false
            if (!silent)
                ShowOSD("Could not set Opacity value: " . err.Message, 3500)
            OpacityEl := ""
            PropsElCache := Map()
        }
    }
    return ok
}

; The HEX color read last in Rebelle, without reading it again (set by ReadHexColorFast / TryReadCurrentHex)
GetLastHexColor()
{
    global LastHexColor
    return LastHexColor
}

ReadHexColorFast()
{
    global HexEl, LastHexColor
    if (!HexEl)
        return LastHexColor

    val := ""
    try val := HexEl.Value
    catch {
        try val := HexEl.Name
        catch {
            HexEl := ""
            return LastHexColor
        }
    }

    if (val && RegExMatch(val, "i)#?([0-9a-f]{6})\b", &m))
        LastHexColor := m[1]

    return LastHexColor
}

TryReadCurrentHex(&color)
{
    global HexEl, LastHexColor

    color := ""
    EnsureHexElement()
    if (!HexEl)
        return false

    value := ""
    try value := HexEl.Value
    catch {
        try value := HexEl.Name
        catch {
            HexEl := ""
            return false
        }
    }

    if (!value || !RegExMatch(value, "i)#?([0-9a-f]{6})\b", &match))
        return false

    color := StrUpper(match[1])
    LastHexColor := color
    return true
}

ReadOpacity()
{
    global OpacityEl, LastOpacityValue
    opacity := LastOpacityValue
    if (OpacityEl) {
        try {
            val := OpacityEl.Value
            if IsNumber(val)
                opacity := Integer(val)
        } catch {
            OpacityEl := ""
        }
    }
    LastOpacityValue := Max(0, Min(100, opacity))
    return LastOpacityValue
}

; Opacity of the brush currently selected, read on the brush itself (never the cached value):
; sticky, plain brush, or the brush just after a click on Global.
; The cached field is cleared at every click and, after a tool change, can belong to a hidden
; panel: it must be on screen, otherwise it is looked up again (at most once per second, the
; lookup is slow when the panels are docked).
; Returns -1 when the opacity cannot be read: the banner is then not shown rather than
; showing a stale value.
ReadBrushOpacityFresh()
{
    global OpacityEl, LastOpacityValue
    static lastLookup := 0

    if (!IsUiaElementAlive(OpacityEl)) {
        if (A_TickCount - lastLookup < 1000)
            return -1
        lastLookup := A_TickCount
        if (!EnsurePropsElements() || !IsUiaElementAlive(OpacityEl))
            return -1
    }
    try {
        val := OpacityEl.Value
        if IsNumber(val) {
            LastOpacityValue := Max(0, Min(100, Integer(val)))
            return LastOpacityValue
        }
    } catch {
        OpacityEl := ""
    }
    return -1
}

ReadWater()
{
    global WaterEl, LastWaterValue

    ; no Water field on this tool: 0 = not applicable (the cached value is left alone)
    if (!WaterEl && CurrentToolHasNoWater())
        return 0
    water := LastWaterValue
    if (WaterEl) {
        try {
            val := WaterEl.Value
            if IsNumber(val)
                water := Integer(val)
        } catch {
            WaterEl := ""
        }
    }
    LastWaterValue := Max(0, Min(100, water))
    return LastWaterValue
}

HasHexField()
{
    global HexEl
    return HexEl ? true : false
}

EnsureHexElement()
{
    global HexEl, ColorHexId, NavWinExe
    static lastWideSearch := 0
    if (HexEl) {
        try {
            _ := HexEl.Name
            return
        } catch {
            HexEl := ""
        }
    }

    hwnd := 0
    try {
        hwnd := GetNavWindowHwnd()
        if (!hwnd)
            return
        root := UIA.ElementFromHandle(hwnd)
        elHex := root.FindFirst({AutomationId: ColorHexId})
        if (elHex) {
            HexEl := elHex
            return
        }
    } catch {
        HexEl := ""
    }
    if (!hwnd)
        return

    ; Not in the active window (e.g. a floating panel without the color panel): the main window, then the
    ; other Rebelle windows. At most once every 2 s after a miss: the field may really be absent.
    if (A_TickCount - lastWideSearch < 2000)
        return
    lastWideSearch := A_TickCount
    mainHwnd := GetMainNavWindowHwnd()
    candidates := mainHwnd ? [mainHwnd] : []
    for other in WinGetList("ahk_group " . NavWinExe)
        if (other != mainHwnd)
            candidates.Push(other)
    for candidate in candidates {
        if (candidate = hwnd)
            continue                        ; already searched above
        try {
            elHex := UIA.ElementFromHandle(candidate).FindFirst({AutomationId: ColorHexId})
            if (elHex) {
                HexEl := elHex
                return
            }
        }
    }
}

; =====================================================================
; Rebelle window
; =====================================================================

GetRebelleWindowSig()
{
    global NavWinExe

    sig := ""
    for hwnd in WinGetList("ahk_group " . NavWinExe)
        sig .= hwnd . ","
    return sig
}

FindRebelleElement(condition)
{
    global NavWinExe

    for hwnd in WinGetList("ahk_group " . NavWinExe) {
        try {
            root := UIA.ElementFromHandle(hwnd)
            element := root.FindFirst(condition)
            if (element)
                return element
        } catch {
        }
    }
    return ""
}

GetMainNavWindowHwnd()
{
    global NavWinExe

    bestHwnd := 0
    bestArea := 0
    for hwnd in WinGetList("ahk_group " . NavWinExe) {
        if (!DllCall("IsWindowVisible", "Ptr", hwnd, "Int")
            || DllCall("GetWindow", "Ptr", hwnd, "UInt", 4, "Ptr")
            || WinGetMinMax("ahk_id " . hwnd) = -1)
            continue

        try {
            WinGetPos(, , &width, &height, "ahk_id " . hwnd)
        } catch {
            continue
        }
        area := width * height
        if (area > bestArea) {
            bestArea := area
            bestHwnd := hwnd
        }
    }
    return bestHwnd
}

GetNavWindowHwnd()
{
    global NavWinExe
    hwnd := WinActive("ahk_group " . NavWinExe)
    return hwnd ? hwnd : WinExist("ahk_group " . NavWinExe)
}

; Rebelle window in the foreground, 0 when Rebelle is not the active application.
GetActiveNavWindowHwnd()
{
    global NavWinExe
    return WinActive("ahk_group " . NavWinExe)
}

; ---- More Rebelle state (moved with the functions that use it) -------------------------------
; Brush categories without a Water field (pencils...): learned once per category from the
; Properties panel. Value 0 = "water not applicable" for those brushes.
global CategoryHasWater := Map()           ; category -> true / false (absent = not learned yet)
global CategoryWaterAbsentScans := Map()   ; category -> consecutive scans without water field
global BrushListPrevL := "", BrushListPrevF := "", BrushListLastSource := "favorite"

; =====================================================================
; UIA primitives (element alive, wait, action without mouse, selected state)
; =====================================================================

IsUiaElementAlive(el)
{
    if (!el)
        return false
    try {
        return !el.IsOffscreen
    } catch {
        return false
    }
}

IsBrushSelected(el)
{
    try {
        return el.SelectionItemPattern.IsSelected
    } catch {
        return false
    }
}

WaitBrushSelected(el, timeoutMs)
{
    start := A_TickCount
    Loop {
        if (IsBrushSelected(el))
            return true
        if (A_TickCount - start >= timeoutMs)
            return false
        Sleep 15
    }
}

; =====================================================================
; Brush categories: panel and button ids, panel lookup, visibility, shortcut switch
; =====================================================================

GetStickyPickerCategoryLabel(category)
{
    ; AQUARELLE_PAINT_WATERCOLOR -> "Watercolor", AQUARELLE_PAINT_EXPRESS_OIL -> "ExpressOil" (all the words
    ; after PAINT_, so that it stays different from "Oil"). Any other id: its last word.
    if RegExMatch(category, "i)(?:^|_)PAINT_(.+)$", &match) {
        label := ""
        for word in StrSplit(match[1], "_")
            label .= StrUpper(SubStr(word, 1, 1)) . StrLower(SubStr(word, 2))
        return label
    }
    parts := StrSplit(category, "_")
    label := parts[parts.Length]
    return StrUpper(SubStr(label, 1, 1)) . StrLower(SubStr(label, 2))
}

ActivateFavoriteBrushCategory()
{
    if (!IsTextFieldFocused() && SendFavoritesShortcut()) {
        Sleep 40
        return true
    }

    favoriteButton := FindRebelleElement({
        AutomationId: "MainWindow.DockTools.PanelBrushes.frame.framePaintModes.buttonFavorite"
    })
    if (!favoriteButton)
        return false
    return favoriteButton.Click()
}

EnsureBrushCategoryVisible(category, &categoryPanel)
{
    categoryId := GetBrushCategoryPanelId(category)
    categoryPanel := FindBrushCategoryPanel(categoryId)
    if (categoryPanel && IsUiaElementAlive(categoryPanel))
        return true

    if (TrySwitchCategoryByShortcut(category, categoryId, &categoryPanel))
        return true

    buttonId := GetBrushCategoryButtonId(category)
    if (buttonId = "")
        return false
    categoryButton := FindRebelleElement({AutomationId: buttonId})
    if (!categoryButton)
        return false
    categoryButton.Click()

    Loop 60 {
        categoryPanel := FindBrushCategoryPanel(categoryId)
        if (categoryPanel && IsUiaElementAlive(categoryPanel))
            return true
        Sleep 30
    }
    return false
}

GetBrushCategoryPanelId(category)
{
    return "MainWindow.DockBrushes.PanelBrushPresets.frameToolSettings.FRAME_" . category
}

; Only the Favorites category has a shortcut (FavoritesShortcut); the others use their button.
TrySwitchCategoryByShortcut(category, categoryId, &panel)
{
    panel := ""
    if (category != "FAVORITE")
        return false
    if (IsTextFieldFocused())
        return false

    if (!SendFavoritesShortcut())
        return false
    start := A_TickCount
    while (A_TickCount - start < 800) {
        found := FindBrushCategoryPanel(categoryId)
        if (found && IsUiaElementAlive(found)) {
            panel := found
            return true
        }
        Sleep 20
    }
    return false
}

; Brush category panels (FRAME_FAVORITE, FRAME_PAINT_...) are direct children of one container, and
; Rebelle shows only one of them at a time. Looking at the container's children costs a few elements
; instead of a search of every Rebelle window. The whole search stays the fallback when the container
; is unknown or its children do not look like category frames.
FindBrushCategoryPanel(categoryId)
{
    container := GetBrushFramesContainer()
    if (container) {
        try {
            sawFrame := false
            for child in container.FindAll({}, 2) {          ; 2 = direct children only
                id := ""
                try id := child.AutomationId
                if (id = categoryId)
                    return child
                if InStr(id, ".FRAME_")
                    sawFrame := true
            }
            if (sawFrame)
                return ""                                     ; another frame is shown: this one is absent
        } catch {
        }
    }
    return FindRebelleElement({AutomationId: categoryId})
}

; The parent of the brush category frames, kept while it is alive. After a miss it is not searched
; again for 2 s, so a closed Brushes panel does not add a search to every lookup.
GetBrushFramesContainer()
{
    global BrushFramesContainer, BrushFramesContainerMissTick
    static containerId := "MainWindow.DockBrushes.PanelBrushPresets.frameToolSettings"

    if (BrushFramesContainer) {
        try {
            offscreen := BrushFramesContainer.IsOffscreen     ; throws when the element no longer exists
            if (!offscreen)
                return BrushFramesContainer
        } catch {
        }
        BrushFramesContainer := ""
    }
    if (BrushFramesContainerMissTick && A_TickCount - BrushFramesContainerMissTick < 2000)
        return ""
    BrushFramesContainer := FindRebelleElement({AutomationId: containerId})
    BrushFramesContainerMissTick := BrushFramesContainer ? 0 : A_TickCount
    return BrushFramesContainer
}

GetBrushCategoryButtonId(category)
{
    if (!RegExMatch(category, "(?:^|_)PAINT_(.+)$", &match))
        return ""

    buttonSuffix := ""
    for word in StrSplit(match[1], "_")
        buttonSuffix .= StrUpper(SubStr(word, 1, 1)) . StrLower(SubStr(word, 2))
    return "MainWindow.DockTools.PanelBrushes.frame.framePaintModes.buttonPaint" . buttonSuffix
}

; =====================================================================
; Favorites groups and brush items: open, select, wait for a new favorite
; =====================================================================

SelectFavoriteGroup(header)
{
    ; Clicking the group NAME selects it as the paste target (no open/close toggle)
    header.Click("left", 1, "", "", false, 0)
}

WaitForNewFavorite(categoryId, before, timeoutMs, &after, &header, panel := "")
{
    after := before

    ; FAST PATH – the new preset collage always lands at the FIRST slot
    ; of the Sticky group. After a short pause we ask Rebelle once whether
    ; the current list already contains the new name. If it does, we return
    ; it immediately instead of waiting up to 800 ms polling.
    if (IsFavoriteStickyHeaderValid(header)) {
        pollStart := A_TickCount
        while (A_TickCount - pollStart < 400) {
            Sleep 15
            names := GetFavoriteGroupBrushNames(header)
            newName := FavoritesNewName(before, names)
            if (newName != "") {
                after := names
                return newName
            }
        }
    }

    ; Fallback: keep the original polling loop (check every 15 ms).
    start := A_TickCount
    while (A_TickCount - start < timeoutMs) {
        Sleep 15
        if (!IsFavoriteStickyHeaderValid(header)) {
            box := GetFavoritesBox(categoryId, panel)
            header := box ? FindFavoriteGroupHeader(box) : ""
        }
        if (!header)
            continue
        after := GetFavoriteGroupBrushNames(header)
        if (after.Length > before.Length)
            return FavoritesNewName(before, after)
    }
    return ""
}

; Selects the brush in Favorites > Sticky only: copies of the same brush in other Favorites groups
; are never selected. Returns "selected" or "NOT selected : <reason>".
SelectFavoriteBrush(name, panel := "")
{
    global FavoritesTargetGroup

    categoryId := GetBrushCategoryPanelId("FAVORITE")
    try {
        box := GetFavoritesBox(categoryId, panel)
        header := box ? FindFavoriteGroupHeader(box) : ""
        if (header) {
            item := FindFavoriteGroupBrushItemInList(header, name, &status)
            if (item && SelectStickyBrushItem(item, 500))
                return "selected"
        }
        ; Not listed (the group may have folded, or the list was rebuilt): open Sticky and search
        ; its list again, still in Sticky only.
        if (SelectFavoriteBrushByOpeningGroup(name))
            return "selected"
        return "NOT selected : not found in Favorites > " . FavoritesTargetGroup
    } catch as err {
        return "NOT selected : " . err.Message
    }
}

GetFavoriteGroupBrushItem(brushName, &status, &headerOut, cacheGroupItems := false)
{
    status := "unknown"
    headerOut := ""
    categoryId := GetBrushCategoryPanelId("FAVORITE")
    if (!EnsureBrushCategoryVisible("FAVORITE", &panel) || !EnsureFavoriteTabSelected())
        return ""

    box := ""
    try box := GetFavoritesBox(categoryId)
    catch
        return ""
    if (!box)
        return ""
    header := FindFavoriteGroupHeader(box)
    if (!header) {
        status := "missing"
        return ""
    }

    item := FindFavoriteGroupBrushItemInList(header, brushName, &status, cacheGroupItems)
    if (status = "found")
        headerOut := header
    return item
}

FavoritesHasBrush(names, brushName)
{
    wanted := NormalizeBrushName(brushName)
    for name in names {
        if (NormalizeBrushName(name) = wanted)
            return true
    }
    return false
}

FavoritesNewName(before, after)
{
    counts := Map()
    for name in before
        counts[name] := counts.Has(name) ? counts[name] + 1 : 1
    for name in after {
        if (counts.Has(name) && counts[name] > 0)
            counts[name] -= 1
        else
            return name
    }
    return ""
}

; Opens Sticky only when its list has no visible height.
EnsureFavoriteGroupOpen(header)
{
    categoryId := GetBrushCategoryPanelId("FAVORITE")
    state := GetFavoriteGroupOpenStateByHeight(header)
    if (state = 1)
        return 1

    start := A_TickCount
    freshHeader := ""
    state := -1
    while (A_TickCount - start < 300) {
        box := GetFavoritesBox(categoryId)
        freshHeader := box ? FindFavoriteGroupHeader(box) : ""
        state := freshHeader ? GetFavoriteGroupOpenStateByHeight(freshHeader) : -1
        if (state = 1)
            return 1
        if (state = 0)
            break
        Sleep 25
    }
    if (state != 0)
        throw Error("Could not confirm the Sticky group is closed.")

    ToggleFavoriteGroup(freshHeader)
    start := A_TickCount
    while (A_TickCount - start < 700) {
        box := GetFavoritesBox(categoryId)
        freshHeader := box ? FindFavoriteGroupHeader(box) : ""
        if (freshHeader && GetFavoriteGroupOpenStateByHeight(freshHeader) = 1)
            return 2
        Sleep 25
    }
    throw Error("Favorites Sticky group did not open.")
}

SelectStickyBrushItem(item, timeoutMs)
{
    if (IsPhysicalLButtonDown())
        throw Error("Refusing to select a brush while the mouse button is down.")
    item.Click("left", 1, "", "", false, 0)
    return WaitBrushSelected(item, timeoutMs)
}

; =====================================================================
; Selected brush name, and what Rebelle tools have no Water field
; =====================================================================

GetFullBrushName(info)
{
    ; Never completes a truncated Properties label: the full name comes from the lists.
    if (info.HasOwnProp("fullName") && info.fullName != "")
        return info.fullName
    if (info.HasOwnProp("nameSource") && info.nameSource = "label") {
        src := "", favName := ""
        name := ResolveSelectedBrushName(info.category, &src, &favName)
        return favName != "" ? favName : name
    }
    return info.name
}

; favoritesState (out): Favorites panel seen visible (1), hidden or absent (0), or not known (-1).
ResolveSelectedBrushName(category, &source, &favoriteName, periodic := false, hwnd := 0, knownRoot := ""
    , &favoritesState := -1)
{
    global BrushListPrevL, BrushListPrevF, BrushListLastSource, FavoriteNameLookup

    source := ""
    favoriteName := ""
    favoritesState := -1

    lname := "", lvis := false, fname := ""
    try {
        lpanel := GetBrushListPanel(GetBrushCategoryPanelId(category), periodic, hwnd, knownRoot)
        lname := GetSelectedListItemName(lpanel)
        lvis := (lname != "") && !lpanel.IsOffscreen
    } catch {
    }
    try {
        ; Favorites keeps its selection while another category is shown: only a visible panel counts.
        fpanel := GetBrushListPanel(GetBrushCategoryPanelId("FAVORITE"), periodic, hwnd, knownRoot)
        favoritesState := (fpanel && !fpanel.IsOffscreen) ? 1 : 0
        if (favoritesState = 1)
            fname := GetSelectedListItemName(fpanel)
    } catch {
    }

    ; A brush and its Favorites copy have the same name: which list holds the selection decides
    ; whether it is the original brush (no Sticky) or a Sticky's copy.
    pick := ""
    if (lname != "" && fname = "")
        pick := "list"
    else if (fname != "" && lname = "")
        pick := "favorite"
    else if (lname != "" && fname != "") {
        if (!lvis)
            pick := "favorite"       ; category list hidden, Favorites visible
        else {
            ; both visible: the one whose selection just changed is the current one
            lchanged := (lname != BrushListPrevL), fchanged := (fname != BrushListPrevF)
            pick := (lchanged != fchanged) ? (lchanged ? "list" : "favorite") : BrushListLastSource
        }
    }
    BrushListPrevL := lname, BrushListPrevF := fname
    if (pick = "")
        return ""
    BrushListLastSource := pick
    source := pick
    if (pick = "list")
        return lname
    favoriteName := fname
    ; A Favorites copy may have been renamed by Rebelle: the script maps it back to its original brush name
    originalName := IsObject(FavoriteNameLookup) ? FavoriteNameLookup.Call(category, fname) : ""
    return originalName != "" ? originalName : fname
}

; Learns which brush categories have no Water field. A category is marked "no water" only
; after two consecutive scans of its on-screen panel found the opacity field but no water
; field at all; once a water field has been seen, the category is never downgraded.
NoteToolWaterScan(toolId, waterExists, opacityFound)
{
    global CategoryHasWater, CategoryWaterAbsentScans

    if (!RegExMatch(toolId, "PanelControls(?:Combined|Horizontal|Vertical)_(.+)$", &m))
        return
    category := m[1]
    if (waterExists) {
        CategoryHasWater[category] := true
        CategoryWaterAbsentScans[category] := 0
        return
    }
    if (!opacityFound)
        return
    if (CategoryHasWater.Has(category) && CategoryHasWater[category])
        return
    scans := (CategoryWaterAbsentScans.Has(category) ? CategoryWaterAbsentScans[category] : 0) + 1
    CategoryWaterAbsentScans[category] := scans
    if (scans >= 2)
        CategoryHasWater[category] := false
}

CategoryHasNoWater(category)
{
    global CategoryHasWater

    return CategoryHasWater.Has(category) && !CategoryHasWater[category]
}

CurrentToolHasNoWater()
{
    category := GetLastToolCategory()
    return category != "" && CategoryHasNoWater(category)
}

; The tool id read last (Properties panel), without reading Rebelle again ("" = unknown)
GetLastToolId()
{
    global LastToolId
    return LastToolId
}

; The brush category of the tool read last, taken from its tool id ("" = unknown)
GetLastToolCategory()
{
    global LastToolId

    if (RegExMatch(LastToolId, "PanelControls(?:Combined|Horizontal|Vertical)_(.+)$", &m))
        return m[1]
    return ""
}

; The Properties container (PropsPanelId) of the window panelHwnd. It keeps its name and survives tool
; changes (only the tool panel inside it changes), so it is kept with its window while it is alive,
; instead of searching the whole window tree at every brush read. root: that window's UIA root.
GetPropsPanel(panelHwnd, root)
{
    global PropsPanelId, PropsPanelCache, PropsPanelCacheHwnd

    if (PropsPanelCache) {
        alive := false
        try alive := !PropsPanelCache.IsOffscreen          ; throws when the element no longer exists
        ; Docking or floating the panel moves it to another window: check the window that holds it now.
        ; Unknown owner (0): its window cannot be told, so it stays valid while that window exists.
        owner := alive ? GetPropsPanelOwnerHwnd(PropsPanelCache) : 0
        if (alive && WinExist("ahk_id " . PropsPanelCacheHwnd)
            && !(owner && owner != PropsPanelCacheHwnd)) {
            ; Rebelle has a single Properties panel: while it lives in another window, this one has none.
            return (PropsPanelCacheHwnd = panelHwnd) ? PropsPanelCache : ""
        }
        PropsPanelCache := "", PropsPanelCacheHwnd := 0
    }
    panel := root.FindFirst({AutomationId: PropsPanelId})
    if (panel) {
        PropsPanelCache := panel
        PropsPanelCacheHwnd := panelHwnd
    }
    return panel
}

; Top-level window that holds the Properties panel: its parent (the dock) has a window of its own
; when floating. 0 when it has none (docked) or it cannot be read.
GetPropsPanelOwnerHwnd(panel)
{
    hwnd := 0
    try hwnd := panel.Parent.NativeWindowHandle
    return hwnd ? DllCall("GetAncestor", "Ptr", hwnd, "UInt", 2, "Ptr") : 0   ; 2 = GA_ROOT
}

GetPropsToolId(automationId)
{
    if (!automationId || !RegExMatch(automationId,
        "^(.*\.PanelControls(?:Combined|Horizontal|Vertical)_[^.]+)", &match))
        return ""
    return match[1]
}
