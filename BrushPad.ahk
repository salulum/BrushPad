#Requires AutoHotkey v2.0

; ==============
; README
; add ctrl backspace in rebelle's shortcut to remove a brush preset is needed.
; hex field in Color panel is needed.
; ---
; UIA.ahk (github.com/Descolada/UIA-v2, folder Lib) must sit next to this script, in the Lib folder next to this script.
; Third-party: UIA-v2 (c) 2023 Descolada, MIT License (UIA-LICENSE.txt); SpectralMix.ahk translates
;   spectral.js (c) 2025 Ronald van Wijnen, MIT License (notice in that file).
; requirements : AutoHotkey v2.0, rebelle 8 or 7, windows.
; 
; Script : brushpad.ahk 
; Description : preset pad for rebelle.
; Author  : salulum (coded by LLMs)
; version : 0.5
; License : MIT, Copyright (c) 2026 salulum
; ==============


#SingleInstance Force

CheckImageFolder()                      ; before the includes: nothing is loaded or drawn without the images

; Stops with a readable message when the image folder is missing (e.g. the .exe copied alone).
CheckImageFolder()
{
    if DirExist(A_ScriptDir . "\img")
        return
    Suspend(true)                       ; the click on OK must not run the mouse hotkeys: their globals are not set yet
    MsgBox("The 'img' folder is missing.`n`nIt must be next to BrushPad:`n" . A_ScriptDir, "BrushPad", "Iconx")
    ExitApp
}

#Include <UIA>
#Include %A_ScriptDir%\UiScale.ahk   ; size of the Sticky interface (one scale, every metric)
#Include %A_ScriptDir%\PadRender.ahk   ; GDI+ pad rendering + SVG relief
#Include %A_ScriptDir%\DotWindow.ahk   ; color dot window
#Include %A_ScriptDir%\LabelWindow.ahk ; labels: capsule, 1 px outline and text
#Include %A_ScriptDir%\SpectralMix.ahk  ; realistic (paint-like) color mixing for the mix gesture
#Include %A_ScriptDir%\ColorUtils.ahk   ; pure color helpers (hex, blend with white, color mix)
#Include %A_ScriptDir%\PadModel.ahk     ; pure decision of the pad colors (origin / result / influence)
#Include %A_ScriptDir%\PadGesture.ahk   ; pure decision of the pad gestures (press -> action)
#Include %A_ScriptDir%\PadLayout.ahk    ; pure layout of the pads and of the Mini palette (positions)
#Include %A_ScriptDir%\PadData.ahk      ; pad data in memory: colors, targeted zone, Sticky water / opacity
#Include %A_ScriptDir%\PadStore.ahk     ; settings file: loading and saving of the pads and display options
#Include %A_ScriptDir%\PadShortcuts.ahk ; keyboard shortcuts: add-pad hotkey, key capture and lines of the Shortcuts window
#Include %A_ScriptDir%\PadInput.ahk     ; reading of the mouse, pen and keyboard: buttons, window under the pointer, dot, command strip
#Include %A_ScriptDir%\PadPointer.ahk   ; mouse and pen on the pads: hover, press, drag, release
#Include %A_ScriptDir%\PadView.ahk      ; drawing and placing of the pad windows (OSD, pads, names, live zones, badges)
#Include %A_ScriptDir%\RebelleHost.ahk   ; everything that talks to Rebelle (UIA): brush, Favorites, water / opacity / HEX

SetWorkingDir A_ScriptDir
CoordMode "Mouse", "Screen"
CoordMode "Pixel", "Screen"
CoordMode "ToolTip", "Screen"

KeyHistory 0
ListLines 0





; =====================================
; CONFIGURATION
; =====================================


UiSetScale(LoadUiScale())               ; the saved scale, before any size below
ApplyDotMetrics()

; Mini mode: water/opacity pad.
; X = water, Y = opacity, tinted with the current brush color (same rendering and
; background options as the Big Sticky squares).
global MiniPadSize := UiPadSize()       ; side of the square, in pixels (same as the Big squares)
global MiniPadSurface := ""
global MiniPadCmdGui := ""
global MiniPadCmdSurface := ""             ; alpha surface of the SVG command strip ("" = PNG fallback)
global MiniPadVisible := false
global MiniStickyPadShown := false      ; the Mini Sticky pad is shown only once a Sticky exists
global MiniPadRect := {l: 0, t: 0, r: 0, b: 0}
global MiniPadCmdRect := {l: 0, t: 0, r: 0, b: 0}
global MiniGlobalPadSurface := ""           ; Mini: Global pad (always bound to the last Global)
global MiniGlobalPadDot := ""
global MiniGlobalPadVisible := false
global MiniGlobalNameGui := ""            ; name capsule above the Global pad
global MiniGlobalLiveGui := ""            ; live zone under the Global pad (option Live zone)
global MiniStickyLiveGui := ""            ; live zone under the Sticky pad (option Live zone)
global MiniStickyNameGui := ""            ; name capsule above the Sticky pad
global MiniGlobalPadRect := {l: 0, t: 0, r: 0, b: 0}
global MiniPadPendingColor := ""
global MiniPadLastRender := 0
global MiniPadLastDotColor := ""
global MiniPadLastDotAppliedColor := ""
global MiniPadRenderCache := Map()


; Banner preview (translucent bar shown while color/opacity change), per drag space
global BannerOnColorPanel := true
global LiveZoneEnabled := false         ; tray option "Live zone": a live zone under each pad (see Docs/BrushPad_live_plan.md)
global BannerOnMixingPalette := true
global BannerOnWaterOpacityPad := false
global ColorDragTarget := ""
global BannerPreviewMenu := ""

global LastRecallTick := 0
global GlobalColorBase := ""      ; Global color when the current color change started (square split while it changes)
global PadBandCount := 10
global OpacityMaxAtTop := false   ; option "Max opacity at top" (BrushPad UI): 100 at the top of the pads, 1 at the bottom


; =====================================
; GLOBAL VARIABLES
; =====================================

global DotGui := ""
global XYColorSquareGui := ""
global XYColorSquareColor := ""
global XYColorSquareOpacity := -1
global XYColorSquareVisible := false
global XYColorSquareRect := ""
global AppliedColor := "808080"

global LastDotX := 0
global LastDotY := 0
global LastDotVisible := false


global MyGui := ""
global ColorDragActive := false
global ColorDragLastHex := ""
global ColorDragBannerShown := false
global ColorDragStartX := 0
global ColorDragStartY := 0
global ColorDragMoved := false
global ColorDragSawButtonDown := false
global StickyOrphanCount := 0              ; deleted "last pad of a brush": brushes possibly left in Favorites > Sticky
global StickyOrphanReminderStep := 20
global ActiveStickyKey := ""
global LastStickyKey := ""       ; the Sticky shown by the Mini Sticky pad: the last one used, or a replacement (never Global; "" = none yet)
global LastStickyUsed := false   ; true: LastStickyKey is the last Sticky used (grey badge, Mini and Big); false: only shown (replacement)
global MiniPadTintColor := ""
global StickyTileGui := ""
global StickyNameBackgroundGuis := Map()
global StickyTileControls := Map()
global StickyLabelControls := Map()
global StickyTileSignature := ""
global StickyTilePositions := Map()
global StickyUnderlineTop := ""
global StickyUnderlineBottom := ""
global StickyUnderlineShownKey := ""
global StickyTileX := ""
global StickyTileY := ""
global StickyTileAnchorMon := ""
global StickyTileSavedRelX := ""
global StickyTileSavedRelY := ""
global StickyTileHoverKey := ""
global StickyTileHoverTipVisible := false
global MiniPadPreviewKey := ""          ; pad shown while its Mini tile is hovered, not in use; "" when none
global StickyDisplayMode := "Big"
global MiniStickyLayout := "Horizontal"
global BigStickyLayout := "Horizontal"
global StickyModesGui := ""
global ShortcutsGui := ""               ; tray "Shortcuts..." window (ShowShortcutsGui)
global ShortcutsCtrls := ""
global StickyModesCtrls := ""
global BigStickyWindows := Map()
global PadHwndKeys := Map()
global PadLabelKeys := Map()
global BigStickyLabelWindows := Map()   ; one capsule window per Big category bar / brush name
global BigStickyLiveZones := Map()      ; live zone window hwnd -> {key, gui, x, y, w, h} (Big pads, option Live zone)
global BigStickyZDirty := true          ; the layers (labels under pads) must be put in order again
global BigStickyDots := Map()
global PadDragGuards := []
global BigStickyLabelGui := ""
global BigStickyCategoryLabelControls := Map()
global BigStickyBadgeWindows := Map()  ; Big: pad key -> its number / G badge window (ShowBadgeWindow)
global BigStickyBrushLabelControls := Map()
global MiniStickyOrdinals := Map()      ; Mini: Sticky key -> its number (set while the Mini row is built)
global MiniPadTags := Map()             ; Mini: square tags ("G" / Sticky number) on the pad corners
global StickyPaletteSelectionKey := ""      ; temporary active-color marker used by brush sync
global PadLastClickKey := ""            ; pad and zone found by the last click lookup, taken by SelectPadColor
global PadLastClickZone := ""
global StickyPaletteSelectionColor := ""

global StickyBackgroundMode := "White"
global StickyBackgroundHex := "FFFFFF"
global BigStickyCommandGui := ""
global BigStickyCommandSurface := ""        ; alpha surface of the SVG command strip ("" = PNG fallback)
global BigStickyCommandHwnd := 0
global PadHoverTipGui := ""
global PadHoverTipLabel := ""
global BigStickyPositions := Map()
global BigStickyX := ""
global BigStickyY := ""
global BigStickyAnchorMon := ""
global BigStickySavedRelX := ""
global BigStickySavedRelY := ""
global PadHoverKey := ""
global PadHoverTipVisible := false
global PadHoverAction := ""
global PadHoverActionTipVisible := false
global LastObservedBrushKey := ""
global StickyHoldActive := false        ; a held key switched to another tool: the sticky / Global is kept meanwhile
global StickyHoldBrushKey := ""         ; the brush before the hold (the one Rebelle gives back at the release)
global StickyHoldTempKey := ""          ; the temporary tool seen during the hold
global StickyHoldIncludeModifiers := false  ; true: Alt / Shift / Ctrl / Win held down also count as a "hold"
global StickyHoldReleasedTick := 0      ; when the held key was released while the brush was still another one
global StickyHoldGraceMs := 1000        ; Rebelle needs a moment to give the brush back after the release
global StickyHoldDebug := false         ; true: an OSD tells what the hold logic does (to find out why a sticky is lost)
global LeftSticky := ""                 ; the sticky just left because the tool / brush changed: {key, preview, tick}
global LeftStickyMaxAgeMs := 0          ; how long it can be taken back (0 = no limit)
global SpreadStickyColorEnabled := false
global StickySequenceActive := false
global ReturnGlobalColor := ""
global SpreadExitColor := ""
global LastDotSyncKey := ""
global LastCmdBrushKnown := ""            ; last "brush known" state the command strip was refreshed for
global RecallDepth := 0
global RecallSerial := 0
global GlobalTileSelected := false
global SyncIdleSafetyMs := 3000   ; no physical input: SyncWithRebelle still reads at least this often
global PadColorSample := {key: "", hex: ""}   ; last Rebelle color seen for the pad in use (see ReadPadColorChange)

SetFavoriteNameLookup(StickyBrushNameForFavorite)   ; host: Favorites copy name -> Sticky's original brush name
SetBrushDeleteShortcut(LoadShortcut("BrushDelete", GetDefaultBrushDeleteShortcut()))
SetFavoritesShortcut(LoadShortcut("FavoritesCategory", GetDefaultFavoritesShortcut()))
if (!SetAddPadShortcut(LoadShortcut("AddPad", GetDefaultAddPadShortcut())))
    SetAddPadShortcut(GetDefaultAddPadShortcut())
RestoreLastSticky(LoadStickyPresets())
LoadStickyAllowedCategories()
OnExit((*) => FlushStickyPresets())   ; write pending presets on exit/reload

; Initialize color dot
CreateDotGui(GetLastHexColor(), AppliedColor)
OnMessage(0x0201, StickyTileMouseDown)
OnMessage(0x0202, StickyTileMouseUp)
OnMessage(0x0203, StickyTileMouseDoubleClick)
OnMessage(0x0200, StickyTileMouseMove)
OnMessage(0x0084, DotWindowHitTest)
InitializeTrayMenu()

; Timers
SetTimer Watchdog, 100
Watchdog()

; =====================================
; CLICK HANDLING
; =====================================
#HotIf GetActiveNavWindowHwnd() and !IsMouseOverStickyTile() and !IsMouseOverPads()

~*LButton::
{
    global ActiveStickyKey

    MouseGetPos &clickX, &clickY
    ; A stroke on the canvas is asked first (about 3 ms): the panel searches below take about 100 ms per press.
    ; Alt + click on the canvas is Rebelle's pipette, not a stroke: the targeted zone stays (it takes the picked color)
    if (!GetKeyState("Alt", "P") && IsPointOnRebelleCanvas(clickX, clickY)) {
        if (ColorDragActive)
            FinishColorDragTracking()
        if (LiveZoneEnabled)
            SetTimer HandleCanvasTouch, -1          ; after the click: UIA reads do not delay it
        return
    }
    if (ActiveStickyKey != "" && HasStickyOrigin(ActiveStickyKey)
        && IsPointInPaintModesPanel(clickX, clickY))
        SetTimer ExitStickyAfterBrushCategoryClick, -350
    StartColorDragTracking()
}

#HotIf


HandleStickyBrushShortcut()
{
    ; The add-pad shortcut (Space + B by default) = add, immediately. Edit = the edit button, or Shift + click on the selected pad's number.
    RunStickyAction("stickyAdd")
}

; Single entry for every Sticky command (Mini strip, Big strip, the add-pad shortcut): add / edit / delete.
; pre = {brush, color, tick} already read (shortcut prefetch); otherwise both are read now.
RunStickyAction(action, pre := "")
{
    if (IsObject(pre) && A_TickCount - pre.tick < 2000) {
        HandleStickyAction(action, pre.brush, pre.color)
        return
    }
    if (ReadStickyBrushAndColor(&brush, &color))
        HandleStickyAction(action, brush, color)
}

SaveStickyBrushAction(brush, color, stickyId := "", isUpdate := false)
{
    global ActiveStickyKey, GlobalTileSelected

    displayName := brush.name
    if (isUpdate && (stickyId = "" || !IsObject(GetStickyInfo(stickyId)))) {
        ShowOSD("No existing Sticky preset to modify.", 2500)
        return false
    }
    if (isUpdate) {
        color := ResolvePadDotColor(stickyId)
        if (color = "") {
            ShowOSD("Sticky update not saved: the selected palette color is unavailable.", 3000)
            return false
        }
    }
    favoriteSelectionRequired := false

    if (!CaptureStickyBrushValues(brush, &water, &opacity)) {
        ShowOSD("Sticky not saved: could not read Opacity (and Water when available) for "
            . displayName . ".", 3000)
        return false
    }

    relatedId := stickyId
    if (!isUpdate && relatedId = "")
        relatedId := FindActiveStickyForBrush(brush.key)

    ; Adding while a Sticky of this brush is active: Favorites is displayed, so the category list
    ; (where the full brush name is read) is not available. The new Sticky shares the stored
    ; identity of the active one instead of reading the name again.
    activeInfo := GetStickyInfo(ActiveStickyKey)
    if (!isUpdate && ActiveStickyKey != "" && !GlobalTileSelected && IsObject(activeInfo)) {
        if (StrLower(activeInfo.category) = StrLower(brush.category)) {
            relatedId := ActiveStickyKey
            brush := BrushWithIdentity(brush, activeInfo.name
                , activeInfo.HasOwnProp("brushKey") ? activeInfo.brushKey : brush.key)
        }
    }
    ; A new Sticky stores the brush identity for good: never build it from a name the host may
    ; have truncated (Rebelle's Properties label).
    if (!isUpdate && !IsBrushNameReliable(brush)) {
        ShowOSD("Brush name not accessible", 2500)
        return false
    }

    oldInfo := GetStickyInfo(relatedId)
    if (relatedId != "" && IsObject(oldInfo)) {
        groupName := oldInfo.group
        fullName := oldInfo.fullName
        location := oldInfo.location
    } else {
        ; With fullName = "", EnsureBrushInFavorites always runs below, and its result (res.group)
        ; gives the group, or the save stops.
        groupName := ""
        fullName := ""
        location := ""
    }

    ; Keep every saved Sticky associated with its Favorites > Sticky brush.
    if (location != "FAVORITE" || fullName = "") {
        res := ""
        try {
            res := EnsureBrushInFavorites(brush)
        } catch as err {
            ShowOSD("Sticky not saved: Favorites > Sticky could not be updated.`n"
                . err.Message, 3500)
            return false
        }
        if (IsObject(res)) {
            if (res.status = "exists" || res.status = "added") {
                fullName := res.name
                location := "FAVORITE"
                groupName := res.group
                favoriteSelectionRequired := true
            } else if (res.status = "nogroup") {
                ShowOSD("Sticky not saved: create the '" . GetFavoritesGroupName()
                    . "' group in Favorites first.", 3500)
                return false
            } else {
                ShowOSD("Sticky not saved: the brush could not be confirmed in Favorites > "
                    . GetFavoritesGroupName() . ".", 3500)
                return false
            }
        }
    }

    ; Adding the favorite usually selects its copy. Use its live brush identity when
    ; it can be confirmed, but do not let UIA's category/name reporting block saving.
    if (favoriteSelectionRequired && location = "FAVORITE" && fullName != "") {
        hwnd := GetNavWindowHwnd()
        ; Read in the window where the brush was just found (Properties may be a floating window,
        ; not the active one); the wider search below stays the fallback.
        readHwnd := GetBrushPanelHwnd(hwnd)
        selectedBrush := ""
        Loop 20 {
            candidate := GetCurrentBrushInfo(readHwnd, false)
            if (IsObject(candidate)
                && NormalizeBrushName(GetFullBrushName(candidate)) = NormalizeBrushName(fullName)) {
                selectedBrush := candidate
                break
            }

            ; Detached panels may live in another top-level window. Try the wider search only when
            ; the anchored window has no current brush info, and only every few polls.
            if (!IsObject(candidate) && Mod(A_Index, 5) = 0) {
                candidate := GetCurrentBrushInfo(hwnd, true)
                if (IsObject(candidate)
                    && NormalizeBrushName(GetFullBrushName(candidate)) = NormalizeBrushName(fullName)) {
                    selectedBrush := candidate
                    break
                }
            }
            Sleep 50
        }
        if (IsObject(selectedBrush)) {
            brush := selectedBrush
            CacheCurrentBrush(brush, hwnd, true)
            ApplyStickyColor(brush, color)
        }
    }

    if (isUpdate && !ApplyStickyColor(brush, color)) {
        ShowOSD("Sticky update not saved: the selected color could not be applied.", 3000)
        return false
    }

    if (!isUpdate && FindStickyIdsForBrush(brush.key).Length > 0)
        stickyId := CreateStickyId()
    stickyId := StoreStickyBrush(brush, color, groupName, fullName, location, stickyId, water, opacity)

    if (!isUpdate) {
        ; No message on success: the new pad is visible. For a test, enable this line:
        ; ShowOSD("Sticky added: " . displayName, 1500)
        ; When EnsureBrushInFavorites ran, Rebelle is already on the Favorites copy.
        ; Its own color is given: a new pad starts on its zones (influence first), not on live
        RecallStickyBrush(stickyId, GetNavWindowHwnd(), !favoriteSelectionRequired, color)
    }
    SetTimer ForceFullSync, -1
    return true
}

HandleStickySpreadClick()
{
    global SpreadStickyColorEnabled

    SpreadStickyColorEnabled := !SpreadStickyColorEnabled
    ShowOSD("Spread Sticky Color: " . (SpreadStickyColorEnabled ? "ON" : "OFF"), 2500)
    RefreshStickyCmdStrips()
}

StoreStickyBrush(brush, color, groupName, fullName := "", location := "", stickyId := ""
    , water := "", opacity := "")
{
    global LastObservedBrushKey, ActiveStickyKey
    global StickyPaletteSelectionKey, StickyPaletteSelectionColor
    global StickySequenceActive, ReturnGlobalColor, SpreadExitColor, GlobalTileSelected
    global LastGlobalKey

    if (stickyId = "") {
        stickyId := FindActiveStickyForBrush(brush.key)
        if (stickyId = "")
            stickyId := CreateStickyId()
    }

    old := GetStickyInfo(stickyId)
    if (location = "" && IsObject(old)) {
        if (old.location != "") {
            fullName := old.fullName
            location := old.location
            groupName := old.group
        }
    }
    if (!StickySequenceActive) {
        ReturnGlobalColor := ResolvePadDotColor(LastGlobalKey)
        SpreadExitColor := ""
        StickySequenceActive := true
    }
    GlobalTileSelected := false
    SetStickyOriginColor(stickyId, color)       ; the key may not exist yet: ApplyPadEdit needs its origin
    ApplyPadEdit(stickyId, color)
    SetStickyInfo(stickyId, {
        brushKey: brush.key,
        category: brush.category,
        name: brush.name,
        group: groupName,
        fullName: fullName,
        location: location
    })
    SetStickyValues(stickyId, water, opacity)
    ActiveStickyKey := stickyId
    ClearLeftSticky()
    SetActiveStickyForBrush(brush.key, stickyId)
    LastObservedBrushKey := brush.key
    SaveStickyPresets()
    RefreshPads()
    return stickyId
}

HandleStickyAction(action, brush, color)
{
    global GlobalTileSelected, LastGlobalKey

    ; Edit promotes Global's active color; Delete has no Global target.
    if (GlobalTileSelected && action = "stickyEdit") {
        EditStickyTileColor(LastGlobalKey)
        return
    }
    if (GlobalTileSelected && action = "stickyDelete") {
        DeleteGlobalTile(LastGlobalKey)       ; same action as Ctrl + Alt + click on the Global
        return
    }

    stickyId := GetStickyModeKey(brush)
    if (action = "stickyDelete") {
        if (stickyId != "")
            DeleteStickyPadLocal(stickyId)      ; same path as Ctrl + Alt + click: the brush stays in Favorites > Sticky
        else
            ShowOSD("No Sticky selected to delete.", 2500)
        return
    }

    if (action = "stickyEdit") {
        if (stickyId = "") {
            ShowOSD("No Sticky selected to modify.", 2500)
            return
        }
        SaveStickyBrushAction(brush, color, stickyId, true)
    } else {
        if (!IsStickyCategoryAllowed(brush)) {
            ShowOSD("No Sticky for this tool"
                . ((IsObject(brush) && brush.HasOwnProp("category")) ? " (" . brush.category . ")" : "") . ".", 3000)
            return
        }
        SaveStickyBrushAction(brush, color)
    }
}

ForceFullSync()
{
    global LastDotSyncKey

    ForceBrushCheck()
    LastDotSyncKey := ""
    SyncWithRebelle()
}

; =====================================
; GLOBALS (G1, G2...): stickys without brush
; =====================================

; Everything a pad keeps per key, erased when it is deleted (result, influence and its memory, target zone, dot,
; live color, palette selection, left Sticky). Shared by the Sticky and Global deletions.
RemovePadKeyData(key)
{
    global StickyPaletteSelectionKey, StickyPaletteSelectionColor

    ClearPadResult(key)
    ClearPadInfluence(key)
    ResetPadTargetZone(key)
    ClearPadDotColor(key)
    ClearPadLiveColor(key)
    if (StickyPaletteSelectionKey = key)
        StickyPaletteSelectionKey := "", StickyPaletteSelectionColor := ""
    ForgetLeftSticky(key)
}

; A Global is selected when it is the last one and the Global state is on
IsGlobalSelected(key)
{
    global GlobalTileSelected, LastGlobalKey

    return GlobalTileSelected && key = LastGlobalKey
}

; Arriving on an anodyne brush (selected outside the pads, or a sticky just left): the last Global is selected.
; Nothing is written into Rebelle (its color stays); the next color changes made there go to this Global.
SelectGlobalOnAnodyne()
{
    global GlobalTileSelected, ActiveStickyKey

    if (ActiveStickyKey != "" || GlobalTileSelected)
        return
    GlobalTileSelected := true
}

; Adds a Global in the last place (its number follows from its position)
AddGlobalTile()
{
    global LastGlobalKey

    color := ResolvePadDotColor(LastGlobalKey)    ; the dot color (influence if selected) starts the new Global
    key := CreateGlobalKey()
    SetLastGlobal(key)                      ; the new Global is selected at once, like a sticky just added
    SetPadOriginColor(key, color)
    if (!SelectLastGlobal(color)) { ; failed: at least the row shows the new pad
        SaveStickyPresets()
        RefreshPads()
    }
    SetTimer ForceFullSync, -1
    return key
}

; Deletes a Global: the next ones are renumbered by position. The last remaining Global cannot be deleted.
DeleteGlobalTile(key, showMessage := true)
{
    global LastGlobalKey

    position := GetGlobalOrdinal(key)
    if (!position)
        return false
    if (GetGlobalKeys().Length <= 1) {
        ShowOSD("At least one Global is required.", 2000)
        return false
    }
    wasLast := (key = LastGlobalKey)
    DeleteGlobalData(key)
    RemovePadKeyData(key)
    if (wasLast) {
        ; the previous Global (the next one if the first was deleted) becomes the last one, not selected
        SetLastGlobalKey(GetGlobalKeys()[Max(position - 1, 1)])
    }
    RefreshPads()
    SaveStickyPresets()
    if (showMessage)
        ShowOSD("Global removed.", 2000)
    SetTimer ForceFullSync, -1
    return true
}

; Short text of the category labels (thumbnails): only the long names are shortened.
GetStickyCategoryShortText(label)
{
    normalized := StrLower(label)
    if (normalized = "expressoil")
        return "EOils"
    if (normalized = "airbrush")
        return "AirBr"
    return label
}

InitializeTrayMenu()
{
    global BannerPreviewMenu

    A_TrayMenu.Add("BrushPad UI...", (*) => ShowStickyModesGui())
    A_TrayMenu.Add("Shortcuts...", (*) => ShowShortcutsGui())
    A_TrayMenu.Add("Clean Sticky Favorites", (*) => CleanStickyFavorites())

    BannerPreviewMenu := Menu()
    BannerPreviewMenu.Add("On color panel", ToggleBannerPreview.Bind("colorPanel"))
    BannerPreviewMenu.Add("On mixing palette", ToggleBannerPreview.Bind("mixingPalette"))
    BannerPreviewMenu.Add("On water opacity pad", ToggleBannerPreview.Bind("waterOpacityPad"))
    UpdateBannerPreviewMenu()
    A_TrayMenu.Add("Banner preview...", BannerPreviewMenu)
    A_TrayMenu.Add("Live zone", ToggleLiveZone)
    if (LiveZoneEnabled)
        A_TrayMenu.Check("Live zone")
}

; A stroke starts on the canvas (option "Live zone" on): the pad in use targets its live zone again and
; live takes the color being painted (rule: PadCanvasTouch). The pad in use: the Sticky of the current brush,
; else (anodyne brush) the marked Global.
HandleCanvasTouch()
{
    global LiveZoneEnabled, LastGlobalKey

    if (!LiveZoneEnabled)
        return
    key := GetPadInUse(GetCachedBrush())
    if (key = "")
        return
    painted := ""
    TryReadCurrentHex(&painted)
    old := GetPadState(key)
    next := PadCanvasTouch(old, painted)
    if (next.zone = old.zone && next.live = old.live)
        return
    ApplyPadState(key, old, next)
    SaveStickyPresets()
    ShowPadLiveZones()
}

; Tray option "Live zone" (off by default): a touch on the canvas makes the live zone the target of the pad.
ToggleLiveZone(*)
{
    global LiveZoneEnabled

    LiveZoneEnabled := !LiveZoneEnabled
    if (LiveZoneEnabled)
        A_TrayMenu.Check("Live zone")
    else
        A_TrayMenu.Uncheck("Live zone")
    if (!LiveZoneEnabled)
        ResetPadLiveTargetZones()           ; a color made in Rebelle must reach the pad zones again
    SaveStickyPresets()
    RefreshPads()                  ; the Mini layout makes room for the live zones (or gives it back)
    ShowMiniPadLiveZones()
    if (!LiveZoneEnabled)
        ForceSync()            ; the dot no longer shows the live color
}

; Banner preview: the translucent bar shown over Rebelle while color/opacity change,
; enabled separately for each space where a drag can happen.
IsBannerEnabled(space)
{
    global BannerOnColorPanel, BannerOnMixingPalette, BannerOnWaterOpacityPad

    if (space = "colorPanel")
        return BannerOnColorPanel
    if (space = "mixingPalette")
        return BannerOnMixingPalette
    if (space = "waterOpacityPad")
        return BannerOnWaterOpacityPad
    if (space = "canvas")                   ; pipette on the canvas: no banner (no option for it)
        return false
    return true
}

ToggleBannerPreview(space, *)
{
    global BannerOnColorPanel, BannerOnMixingPalette, BannerOnWaterOpacityPad

    if (space = "colorPanel")
        BannerOnColorPanel := !BannerOnColorPanel
    else if (space = "mixingPalette")
        BannerOnMixingPalette := !BannerOnMixingPalette
    else if (space = "waterOpacityPad")
        BannerOnWaterOpacityPad := !BannerOnWaterOpacityPad
    if (!IsBannerEnabled(space))
        HideXYColorSquare()
    UpdateBannerPreviewMenu()
    SaveStickyPresets()
}

UpdateBannerPreviewMenu()
{
    global BannerPreviewMenu, BannerOnColorPanel, BannerOnMixingPalette, BannerOnWaterOpacityPad

    if (!IsObject(BannerPreviewMenu))
        return
    states := Map("On color panel", BannerOnColorPanel
        , "On mixing palette", BannerOnMixingPalette
        , "On water opacity pad", BannerOnWaterOpacityPad)
    for item, enabled in states {
        if (enabled)
            BannerPreviewMenu.Check(item)
        else
            BannerPreviewMenu.Uncheck(item)
    }
}

SetStickyDisplayMode(mode, *)
{
    global StickyDisplayMode

    StickyDisplayMode := mode = "Big" ? "Big" : "Mini"
    if (StickyDisplayMode = "Big")
        HideXYColorSquare()
    RefreshStickyModesGui()
    SaveStickyPresets()
    RefreshPads()
}

SetStickyLayout(mode, layout, *)
{
    global MiniStickyLayout, BigStickyLayout

    if (mode = "Big")
        BigStickyLayout := (layout = "Vertical") ? "Vertical" : "Horizontal"
    else
        MiniStickyLayout := (layout = "Vertical") ? "Vertical" : "Horizontal"
    RefreshStickyModesGui()
    SaveStickyPresets()
    RefreshPads()
}

RecallStickyBrush(key, hwnd, forceBrushSelect := false, colorOverride := "")
{
    global ActiveStickyKey
    global StickySequenceActive, ReturnGlobalColor
    global LastObservedBrushKey
    global SpreadExitColor, StickyPaletteSelectionKey, StickyPaletteSelectionColor
    global MiniPadTintColor
    global RecallDepth, RecallSerial, GlobalTileSelected, StickyDisplayMode, LastRecallTick
    global LastGlobalKey

    info := GetStickyInfo(key)
    if (!IsObject(info)) {
        ShowOSD("Sticky brush details are unavailable.", 2500)
        return
    }

    brushKey := info.HasOwnProp("brushKey") ? info.brushKey : key
    stage := "activating Rebelle"
    RecallDepth += 1
    RecallSerial += 1
    try {
        if (!hwnd || !WinExist("ahk_id " . hwnd))
            hwnd := GetNavWindowHwnd()
        if (!hwnd)
            throw Error("Rebelle window was not found.")
        activateHwnd := GetBrushPanelHwnd(hwnd)
        ; Any Rebelle window in front is enough: its shortcuts work from a floating panel too, and the
        ; recall writes through UIA. Activating a floating panel would only take the focus off the canvas.
        if (!GetActiveNavWindowHwnd()) {
            prevDelay := A_WinDelay
            SetWinDelay -1                 ; WinWaitActive below already waits for it
            WinActivate("ahk_id " . activateHwnd)
            SetWinDelay prevDelay
            if (!WinWaitActive("ahk_id " . activateHwnd, , 2))
                throw Error("Rebelle did not become active.")
        }

        ; A change made in Rebelle just before this click (the sync may not have seen it yet) goes to the
        ; Global of the anodyne brush first
        cachedBrush := GetCachedBrush()
        if (StickyDisplayMode = "Mini" && IsObject(cachedBrush)
            && GetStickyModeKey(cachedBrush) = "") {
            currentHex := ""
            if (TryReadCurrentHex(&currentHex)
                && SyncPadColorFromRebelle(cachedBrush, currentHex)) {
                RefreshPads()
                SaveStickyPresets()
            }
        }
        GlobalTileSelected := false

        ; forceBrushSelect: right after adding a Sticky to a brush that already had one, the
        ; brush selected in Rebelle is still the category's copy, not the Favorites > Sticky one.
        cachedBrush := GetCachedBrush()
        alreadySelectedStickyBrush := !forceBrushSelect && IsObject(cachedBrush)
            && cachedBrush.key = brushKey
            && GetStickyModeKey(cachedBrush) != ""
        if (!alreadySelectedStickyBrush) {
            ; Shift / Ctrl held during the click in Favorites would multi-select brushes there
            if (!WaitModifierKeysUp(1500))
                throw Error("release Shift / Ctrl / Alt, then click the pad again.")
            stage := "selecting " . info.name
            ; Forced selection (adding a Sticky): never trust the cached "already selected" shortcut,
            ; Favorites keeps its selection while another category is displayed.
            fromCache := forceBrushSelect ? false : TrySelectStickyBrushFromCache(info, brushKey)
            if (!fromCache) {
                SelectStickyBrush(info, brushKey)
            }
        }

        if (!HasStickyOrigin(key))
            throw Error("Sticky color is no longer available.")
        ; Back on a Sticky: it is where it was left. Rebelle gets the dot color (the targeted zone,
        ; or live when live is the target); the targeted zone does not change. Live zone on or off.
        applyColor := colorOverride != "" ? NormalizeHexColor(colorOverride)
            : ResolvePadDotColor(key)
        if (!ApplyStickyColor({category: info.category, name: info.name}, applyColor))
            return
        if (colorOverride != "" || !HasPadDotColor(key)
            || !PadAcceptsDotColor(key, GetPadDotColor(key)))
            RememberPadDotColor(key, applyColor)
        StickyPaletteSelectionKey := key
        StickyPaletteSelectionColor := applyColor
        if (!StickySequenceActive) {
            ReturnGlobalColor := ResolvePadDotColor(LastGlobalKey)
            StickySequenceActive := true
            SpreadExitColor := ""
            SaveStickyPresets()
        }
        if (HasStickyValues(key)) {
            SetPropsElementsForCategory(info.category)
            values := GetPadValues(key)
            if (!WriteBrushValues(values.water, values.opacity, false, true)) {
                ; Stale cached fields (e.g. panel floating <-> docked): look them up
                ; again and retry once; a second failure is reported.
                SetPropsElementsForCategory(info.category)
                WriteBrushValues(values.water, values.opacity, false)
            }
        }

        Critical "On"
        ActiveStickyKey := key
        ClearLeftSticky()
        LastRecallTick := A_TickCount
        SetLastStickyKey(key)
        MiniPadTintColor := ResolvePadDotColor(key)
        SetActiveStickyForBrush(brushKey, key)
        CacheRecalledStickyBrush(info.category, info.name, brushKey, hwnd)
        LastObservedBrushKey := brushKey
        Critical "Off"
        SaveStickyPresets()

        ; The brush is applied: the palette/pad refresh no longer holds up the recall.
        SetTimer RefreshPads, -1
    } catch as err {
        ShowOSD(stage . ": " . err.Message, 3500)
    } finally {
        RecallDepth := Max(0, RecallDepth - 1)
        RecallSerial += 1
        SetTimer ForceSync, -1
    }
}

ForceSync()
{
    global LastDotSyncKey

    LastDotSyncKey := ""
    SyncWithRebelle()
}

; =====================================
; UIA CACHE FOR BRUSH RECALL
; =====================================
SafeMapDelete(m, key)
{
    if (m.Has(key))
        m.Delete(key)
}


; A Global tile is clicked: it becomes the last Global and is selected (its color goes into Rebelle)
SelectGlobalTile(key)
{
    ; Same rule as a Sticky (RecallStickyBrush): back where it was left, Rebelle gets the dot color
    SetLastGlobal(key)
    SelectLastGlobal(ResolvePadDotColor(key))
}

SelectLastGlobal(color := "")
{
    global StickySequenceActive, ReturnGlobalColor, ActiveStickyKey
    global LastObservedBrushKey, SpreadExitColor
    global GlobalTileSelected, LastGlobalKey
    global StickyPaletteSelectionKey, StickyPaletteSelectionColor, GlobalColorBase
    global RecallDepth, RecallSerial

    if (color = "")
        color := ResolvePadDotColor(LastGlobalKey)
    ; The color is written into Rebelle, then the selection state changes. A sync running in between
    ; would read the Global color as an edit (of the Sticky left, or of Global's right half): it is
    ; held back until the state is consistent, and any read it already started is dropped.
    RecallDepth += 1
    try {
        if !ApplyGlobalColor(color)
            return false
        RememberPadDotColor(LastGlobalKey, color)
        SaveStickyPresets()
        GlobalColorBase := ""
        StickyPaletteSelectionKey := "", StickyPaletteSelectionColor := ""
        GlobalTileSelected := true      ; explicit: edits now go to the global values
        StickySequenceActive := false
        ReturnGlobalColor := ""
        SpreadExitColor := ""
        ActiveStickyKey := ""
        ClearLeftSticky()
        if IsObject(cachedBrush := GetCachedBrush())
            LastObservedBrushKey := cachedBrush.key
    } finally {
        RecallDepth := Max(0, RecallDepth - 1)
        RecallSerial += 1
    }
    RefreshPads()
    return true
}

 EditStickyTileColor(key)
 {

    global ActiveStickyKey
    global StickyPaletteSelectionKey, StickyPaletteSelectionColor
    global GlobalColorBase, ReturnGlobalColor, StickySequenceActive
 
    isGlobal := IsGlobalKey(key)
    if (!isGlobal && !HasStickyOrigin(key))
        return

    ; one path for Sticky and Global: the dot color becomes the pad's origin
    color := ResolvePadDotColor(key)
    if (color = "")
        return

    ; Rebelle is touched only if this pad is the one currently in use
    if (isGlobal) {
        if (IsGlobalSelected(key) && !ApplyGlobalColor(color))
            return
    } else if (ActiveStickyKey = key) {
        brush := GetCurrentBrushInfo(GetNavWindowHwnd(), true)
        if (!IsObject(brush) || GetStickyModeKey(brush) != key) {
            ShowOSD("Cannot confirm the active Sticky brush.", 3000)
            return
        }
        if (!ApplyStickyColor(brush, color))
            return
    }

    ApplyPadEdit(key, color)
    if (isGlobal && IsLastGlobal(key)) {
        GlobalColorBase := ""
        if (StickySequenceActive)
            ReturnGlobalColor := color
    }
    SaveStickyPresets()
    RefreshPads()
    UpdatePadColor(key, color)        ; repaint pad + dot (Big or Mini)
    SetTimer ForceFullSync, -1          ; Mini pad cache (as SaveStickyBrushAction does)
 }

; Ctrl + Alt + click: removes the pad locally. Deleting the last pad of a brush leaves that brush
; in Favorites > Sticky, so it is counted; every StickyOrphanReminderStep of them, remind the user.
DeleteStickyPadLocal(key)
{
    global StickyOrphanCount, StickyOrphanReminderStep

    isLastPad := false
    info := GetStickyInfo(key)
    if (IsObject(info)) {
        brushKey := info.HasOwnProp("brushKey") ? info.brushKey : key
        isLastPad := FindStickyIdsForBrush(brushKey).Length <= 1
    }
    DeleteStickyTile(key, false)
    if (!isLastPad)
        return

    StickyOrphanCount += 1
    SaveStickyPresets()
    if (Mod(StickyOrphanCount, StickyOrphanReminderStep) = 0)
        ShowOSD(StickyOrphanCount . " brushes (in Favorite Sticky group) might have no Sticky pad.`nUse 'Clean Sticky Favorites' in the tray menu.", 5000)
}

; Deletes, in one batch, the brushes of Favorites > Sticky that no Sticky pad uses anymore.
; Only the Sticky group of the Favorite category is ever read or selected.
CleanStickyFavorites()
{
    global RecallDepth, RecallSerial
    static busy := false

    if (busy)
        return
    busy := true
    RecallDepth += 1
    RecallSerial += 1
    try {
        remaining := CleanStickyFavoritesCore(GetUsedBrushNames())     ; RebelleHost: -1 = stopped before the end
        if (remaining >= 0)
            ResetStickyOrphanCount(remaining)
    } finally {
        busy := false
        RecallDepth := Max(0, RecallDepth - 1)
        RecallSerial += 1
        SetTimer ForceSync, -1
    }
}

ResetStickyOrphanCount(remaining)
{
    global StickyOrphanCount

    StickyOrphanCount := Max(0, remaining)
    SaveStickyPresets()
}

DeleteStickyTile(key, showMessage := true)
{
    global StickyPaletteSelectionKey, StickyPaletteSelectionColor
    global ActiveStickyKey, LastStickyKey
    global StickySequenceActive, ReturnGlobalColor, SpreadExitColor

    if (!HasStickyOrigin(key))
        return
    info := GetStickyInfo(key)
    wasShown := LastStickyKey = key
    replacement := wasShown ? GetStickyReplacement(key) : ""
    DeleteStickyData(key)
    RemovePadKeyData(key)
    wasActive := ActiveStickyKey = key
    if (wasActive) {
        ActiveStickyKey := ""
        StickySequenceActive := false
        ReturnGlobalColor := ""
        SpreadExitColor := ""
    }
    if (wasShown) {
        ; Another Sticky takes its place in the Mini Sticky pad: only shown, Rebelle does not change
        LastStickyKey := ""
        SetLastStickyKey(replacement, false)
    }
    ; Always rebuilt at once (like DeleteGlobalTile): a pad left on screen without its data would
    ; show its live zone in white until the next ForceFullSync.
    RefreshPads()
    if (wasShown)
        MoveDotToPad(true)
    SaveStickyPresets()
    if (showMessage) {
        if IsObject(info)
            ShowOSD("Sticky removed: " . info.category . " / " . info.name, 2500)
        else
            ShowOSD("Sticky removed.", 2000)
    }
    SetTimer ForceFullSync, -1
}

; State of a Global badge: selected, last one (not selected), or other
GetGlobalBadgeState(key)
{
    return PadBadgeState(IsGlobalSelected(key), IsLastGlobal(key))
}

; State of a Sticky badge, Mini and Big, same rule as a Global: selected (1) when it is the active Sticky and no
; Global is selected; grey (2) when it is the last Sticky used but not selected; else 0 (also a replacement that
; the Mini Sticky pad only shows after a deletion).
GetStickyBadgeState(key)
{
    global GlobalTileSelected, ActiveStickyKey, LastStickyKey, LastStickyUsed

    if (key = "")
        return 0
    return PadBadgeState(!GlobalTileSelected && key = ActiveStickyKey, LastStickyUsed && key = LastStickyKey)
}

; ---- Big Sticky background --------------------------------------------------------
; "" = transparent; otherwise the opaque RRGGBB pad background.
GetStickyBackground()
{
    global StickyBackgroundMode, StickyBackgroundHex

    if (StickyBackgroundMode = "White")
        return "FFFFFF"
    if (StickyBackgroundMode = "Hex")
        return NormalizeStickyBackgroundHex(StickyBackgroundHex)
    return ""
}

SetStickyBackground(mode, hex := "")
{
    global StickyBackgroundMode, StickyBackgroundHex

    StickyBackgroundMode := (mode = "White" || mode = "Hex") ? mode : "Transparent"
    if (hex != "")
        StickyBackgroundHex := NormalizeStickyBackgroundHex(hex)
    SaveStickyPresets()
    RefreshPads()
    RefreshStickyModesGui()
}

; Option "Max opacity at top" (BrushPad UI): 100 at the top of the pads, 1 at the bottom. The pads are
; redrawn only when a color changes: what they show is forgotten, then pads and dots are redrawn.
SetOpacityMaxAtTop(enabled)
{
    global OpacityMaxAtTop, BigStickyWindows, MiniPadSurface, MiniGlobalPadSurface, LastDotSyncKey

    enabled := enabled ? true : false
    if (enabled = OpacityMaxAtTop)
        return
    OpacityMaxAtTop := enabled
    for key, surface in BigStickyWindows
        surface.tint := ""
    for surface in [MiniPadSurface, MiniGlobalPadSurface] {
        if (IsObject(surface))
            surface.tint := ""
    }
    LastDotSyncKey := ""
    SaveStickyPresets()
    RefreshPads()
    MoveDotToPad(true)
    RefreshStickyModesGui()
}

OnStickyBackgroundHexChange(ctrl, *)
{
    value := RegExReplace(StrUpper(Trim(ctrl.Value)), "^(#|0X)")
    if RegExMatch(value, "^[0-9A-F]{6}$")      ; apply only a complete value
        SetStickyBackground("Hex", value)
}

; Edit and Delete are available for a selected Global or Sticky (the last Global cannot be deleted).
; "No brush known" = nothing cached, or the last periodic read found none (tool without brush).
GetStickyCmdAltZones()
{
    global SpreadStickyColorEnabled, GlobalTileSelected

    brush := GetCachedBrush(true)
    addUnavailable := !IsStickyCategoryAllowed(brush)
    stickyId := GetStickyModeKey(brush)
    editUnavailable := !GlobalTileSelected && stickyId = ""
    deleteUnavailable := GlobalTileSelected ? GetGlobalKeys().Length <= 1 : stickyId = ""
    return [addUnavailable, editUnavailable, deleteUnavailable, SpreadStickyColorEnabled ? true : false]
}


; =====================================================================
; Mix gesture: Shift + drag (off the dot) on a split pad, Big or Mini.
;   pad zones  = the saved origin, current result, and (when present) influence color.
;   Shift + drag pours the influence (left) or the origin (right) into the result, which follows the rate.
;   release    = the mixed color is written into Rebelle; the influence stays in memory so the next
;                drag can use it again. Clicking a zone selects its color for the dot;
;                "Edit" promotes the dot's base color to origin.
; The calculation itself is MixColors (ColorUtils.ahk): the gesture only produces a rate.
; =====================================================================
; Returns the saved origin and current color used by the mix gesture.
GetPadMixEnds(key, &origin, &current)
{
    global LastGlobalKey
    global ActiveStickyKey

    origin := "", current := ""
    if (IsGlobalKey(key)) {
        if (!HasPadResult(key))
            return false
        origin := NormalizeHexColor(GetGlobalColor(key))
        current := NormalizeHexColor(GetPadResult(key))
        if (current = origin && !HasPadInfluence(key))
            return false
    } else {
        if (key != ActiveStickyKey || !HasStickyOrigin(key) || !HasPadResult(key))
            return false
        origin := NormalizeHexColor(GetStickyOriginColor(key))
        current := NormalizeHexColor(GetPadResult(key))
        if (current = origin && !HasPadInfluence(key))
            return false
    }
    return (origin != current) || HasPadInfluence(key)
}

; Color of a zone of a Sticky / Global pad at x (percent of the width). Also notes the zone in
; PadLastClickKey / PadLastClickZone: SelectPadColor keeps it as the target of the next color
; changes made in Rebelle (Multi mix). A single-colored pad has no distinct zone: nothing is noted.
GetPadZoneColorAt(key, x, &isInfluence := false)
{
    global LastGlobalKey
    global PadLastClickKey, PadLastClickZone

    isInfluence := false
    PadLastClickKey := key, PadLastClickZone := ""
    if (IsGlobalKey(key))
        origin := GetGlobalColor(key)
    else if (HasStickyOrigin(key))
        origin := GetStickyOriginColor(key)
    else
        return ""
    state := GetPadState(key)
    click := PadClickZone(state, PadZoneAt(x, state.influence != ""))      ; rule: PadClickZone
    PadLastClickZone := click.zone
    isInfluence := click.isInfluence
    return click.color
}

RememberPadDotColor(key, color)
{
    global LastStickyKey, MiniPadTintColor, LastGlobalKey

    if (!PadAcceptsDotColor(key, color))
        return false
    color := NormalizeHexColor(color)
    SetPadDotColor(key, color)
    if (LastStickyKey = key)
        MiniPadTintColor := color
    return true
}

; True for the Sticky bound to the Mini Sticky pad (the Mini pad is served by the Big gestures).
IsMiniStickyPadKey(key)
{
    global StickyDisplayMode

    return StickyDisplayMode != "Big" && key != "" && key != MiniShownGlobalKey() && key = MiniShownStickyKey()
}

; Clicks on the Mini Sticky pad go to the Big gestures, like the Mini Global pad (key = the bound Sticky).
RegisterMiniPadSurface()
{
    global MiniPadSurface, PadHwndKeys

    if (!IsObject(MiniPadSurface))
        return
    key := MiniShownStickyKey()
    if (key != "")
        PadHwndKeys[MiniPadSurface.hwnd] := key
    else if (PadHwndKeys.Has(MiniPadSurface.hwnd))
        PadHwndKeys.Delete(MiniPadSurface.hwnd)
    RegisterMiniPadTags()
}

SelectPadColor(key, color, hwnd := 0)
{
    global LastGlobalKey, ActiveStickyKey
    global StickyPaletteSelectionKey, StickyPaletteSelectionColor, MiniPadTintColor
    global GlobalColorBase
    global PadLastClickKey, PadLastClickZone

    ; the zone just clicked becomes the target of the next color changes made in Rebelle (Multi mix)
    if (PadLastClickKey = key && PadLastClickZone != "")
        SetPadTargetZone(key, PadLastClickZone)
    PadLastClickKey := "", PadLastClickZone := ""

    if (!PadIsHexColor(color))
        return false
    color := StrUpper(color)
    if (IsGlobalKey(key)) {
        SetLastGlobal(key)
        if !SelectLastGlobal(color)
            return false
        GlobalColorBase := ""
        StickyPaletteSelectionKey := "", StickyPaletteSelectionColor := ""
        SaveStickyPresets()
        MoveDotToPad(true)
        return true
    }
    if (key != ActiveStickyKey) {
        targetHwnd := hwnd ? hwnd : GetNavWindowHwnd()
        SetTimer (*) => RecallStickyBrush(key, targetHwnd, false, color), -1
        return true
    }
    brush := GetCachedBrush()
    if (!IsObject(brush))
        brush := GetCurrentBrushInfo(GetNavWindowHwnd(), true)
    if (!IsObject(brush) || !ApplyStickyColor(brush, color))
        return false
    RememberPadDotColor(key, color)
    StickyPaletteSelectionKey := key
    StickyPaletteSelectionColor := color
    SetLastStickyKey(key)
    MiniPadTintColor := color
    UpdatePadColor(key, color)
    MoveDotToPad(true)
    ForceFullSync()
    return true
}

IsPadMixable(key)
{
    return GetPadMixEnds(key, &origin, &current)
}

; The mix is applied at release; Edit promotes the Sticky dot's base color.
CommitPadMix(key, mix)
{
    global LastGlobalKey, RecallDepth, RecallSerial
    global StickyPaletteSelectionKey, StickyPaletteSelectionColor

    if (RecallDepth > 0)
        return
    RecallDepth += 1
    try {
        if (key = LastGlobalKey) {
            if (ApplyGlobalColor(mix)) {
                RememberPadDotColor(key, mix)
                SaveStickyPresets()
            }
        } else {
            brush := GetCurrentBrushInfo(GetNavWindowHwnd(), true)
            target := IsObject(brush) ? brush : {name: "the current tool", category: ""}
            if (ApplyStickyColor(target, mix)) {
                RememberPadDotColor(key, mix)
                StickyPaletteSelectionKey := key
                StickyPaletteSelectionColor := mix
            }
        }
    } catch as err {
        ShowOSD("Mix not applied: " . err.Message, 3500)
    } finally {
        RecallDepth := Max(0, RecallDepth - 1)
        RecallSerial += 1
        SetTimer ForceSync, -1
    }
}

; ---- Mix gesture on the MINI pad (same rules as the Big pads) --------------------------------------
; The Mini pad is split when the live color (MiniPadTintColor) differs from the saved color of the active
; Sticky (or the Global base): left = saved color, right = live color. Shift + drag (off the dot) on that split pad = mix gesture.
; (Ctrl + Alt + click on a tile deletes it; Alt + click = pipette.)

GetCommandStripAction(localX, localY)
{
    if (localX < 0 || localY < 0 || localX >= UiStripW() || localY >= UiStripH())
        return ""                              ; on the shadow around the strip: not a button
    if (localY < UiStripZoneEnd(1))         ; top zone: G (left of the split) = Global, B (right) = Sticky
        return localX < UiStripSplitX() ? "globalAdd" : "stickyAdd"
    if (localY < UiStripZoneEnd(2))
        return "stickyEdit"
    if (localY < UiStripZoneEnd(3))
        return "stickyDelete"
    return "stickySpread"
}

RunCommandStripAction(action)
{
    if (action = "globalAdd") {
        AddGlobalTile()
        return
    }
    if (action = "stickySpread") {
        HandleStickySpreadClick()
        return
    }
    RunStickyAction(action)
}

#HotIf ColorDragActive

~*LButton Up::
{
    FinishColorDragTracking()
}

#HotIf

#HotIf GetActiveNavWindowHwnd() and !IsMouseOverStickyTile()

~LButton Up::
{
    SetTimer PanelInteractionRefresh, -100
}

#HotIf

; Sticky color spread with the live zone on: leaving a Sticky for an anodyne brush, the marked Global's live
; takes the color of the Sticky's dot (what Rebelle still has) and becomes its target (rule: PadTakeLive);
; its other zones stay as they are.
SpreadStickyLiveToGlobal(stickyKey)
{
    global LastGlobalKey

    if (!IsGlobalKey(LastGlobalKey) || stickyKey = "" || !HasStickyOrigin(stickyKey))
        return false
    old := GetPadState(LastGlobalKey)
    next := PadTakeLive(old, GetPadState(stickyKey))
    if (next.live = old.live && next.zone = old.zone)
        return false
    ApplyPadState(LastGlobalKey, old, next)
    SaveStickyPresets()
    ShowMiniPadLiveZones()
    return true
}

ExitStickyAfterBrushCategoryClick()
{
    global ActiveStickyKey, StickySequenceActive, ReturnGlobalColor
    global SpreadStickyColorEnabled, SpreadExitColor
    global GlobalTileSelected, LiveZoneEnabled

    key := ActiveStickyKey
    if (key = "" || !HasStickyOrigin(key))
        return

    SpreadExitColor := ""
    TryReadCurrentHex(&SpreadExitColor)
    if (!SpreadStickyColorEnabled && ReturnGlobalColor != "") {
        brush := GetCachedBrush()
        if (!IsObject(brush))
            brush := {name: "selected brush"}
        ApplyReturnGlobalColor(brush, ReturnGlobalColor)
    } else if (SpreadStickyColorEnabled && LiveZoneEnabled) {
        SpreadStickyLiveToGlobal(key)
    } else if (SpreadStickyColorEnabled && PadIsHexColor(SpreadExitColor)) {
        SetGlobalSpreadColor(SpreadExitColor)
    }

    ActiveStickyKey := ""
    ClearLeftSticky()
    StickySequenceActive := false
    ReturnGlobalColor := ""
    SelectGlobalOnAnodyne()                 ; the sticky is left: back on the last Global
    RefreshPads()
    ; keep the periodic timer: a negative period would turn it into a one-shot and stop the sync
    SetTimer SyncWithRebelle, 450
}

; =====================================
; WATCHDOG
; =====================================
Watchdog()
{
    static wasActive := false, hotkeysSuspended := false, lastActive := 0
    global DotGui, LastDotSyncKey

    hwnd := GetActiveNavWindowHwnd()
    if (IsPointerButtonDown() || IsPadGestureActive())
        return
    ; Coming from Rebelle into the tray menu, the taskbar or a window of this script: the pads stay shown
    ; (the tray options can be seen at work). Display only: the hotkeys need Rebelle active anyway.
    if (!hwnd && wasActive && IsInterfaceHoldWindow())
        return
    if (!hwnd) {
        HideStickyTileGui()
        HideBigStickyGroup()
        if (wasActive) {
            wasActive := false
            lastActive := 0
            SetTimer Watchdog, 100
            SetTimer SyncWithRebelle, 0
            SetTimer PadPollClick, 0
            LastDotSyncKey := ""
            if (DotGuiWindowExists())
                DotGui.Hide()
        }
        if (!IsPointerButtonDown() && !hotkeysSuspended) {
            Suspend(true)
            hotkeysSuspended := true
        }
        return
    }

    if (!wasActive) {
        if (hotkeysSuspended) {
            Suspend(false)
            hotkeysSuspended := false
        }
        wasActive := true
        SetTimer Watchdog, 350
        SetTimer SyncWithRebelle, 450
        SetTimer PadPollClick, 30
    }

    if (IsPointerButtonDown() || IsPadGestureActive())
        return

    RefreshPads()
    if (hwnd != lastActive) {
        lastActive := hwnd
        RefreshUiAState(hwnd)
    }
}

; True when the foreground window keeps the pads shown after Rebelle: a window of this script (its hidden
; window, the tray menu, its option windows), the taskbar, the notification area, or a menu.
IsInterfaceHoldWindow()
{
    fg := DllCall("user32\GetForegroundWindow", "Ptr")
    if (!fg)
        return false
    pid := 0
    DllCall("user32\GetWindowThreadProcessId", "Ptr", fg, "UInt*", &pid)
    if (pid = DllCall("kernel32\GetCurrentProcessId", "UInt"))
        return true
    buf := Buffer(512)
    DllCall("user32\GetClassNameW", "Ptr", fg, "Ptr", buf, "Int", 256)
    cls := StrGet(buf)
    return cls = "Shell_TrayWnd" || cls = "NotifyIconOverflowWindow" || cls = "#32768"
}

StartColorDragTracking()
{
    global ColorDragActive, ColorDragLastHex, ColorDragBannerShown
    global ColorDragStartX, ColorDragStartY, ColorDragMoved, ColorDragSawButtonDown
    global ColorDragTarget, GlobalColorBase

    if (ColorDragActive)
        FinishColorDragTracking()
    ; Alt + click = Rebelle's pipette: like a drag in the color panel, the pad follows the HEX field
    ; from the press on (no move needed), on the mixing palette and on the canvas
    pipette := GetKeyState("Alt", "P")
    target := GetColorDragTarget()
    if (target = "" && pipette) {
        MouseGetPos &px, &py
        if (IsPointOnRebelleCanvas(px, py))
            target := "canvas"
    }
    if (target = "")
        return
    ColorDragTarget := target
    GlobalColorBase := GetGlobalColor(LastGlobalKey)

    logicalButtonDown := GetKeyState("LButton")
    physicalButtonDown := GetKeyState("LButton", "P")
    MouseGetPos &ColorDragStartX, &ColorDragStartY
    EnsureHexElement()
    ; Pipette: Rebelle may already have changed the HEX field at the press, so the first read counts
    ColorDragLastHex := pipette ? "" : StrUpper(ReadHexColorFast())
    ColorDragBannerShown := false
    ColorDragMoved := pipette
    ColorDragSawButtonDown := logicalButtonDown || physicalButtonDown
    ColorDragActive := true
    SetTimer TrackColorDrag, 25
}

TrackColorDrag()
{
    global ColorDragActive, ColorDragLastHex, ColorDragBannerShown
    global ColorDragStartX, ColorDragStartY, ColorDragMoved, ColorDragSawButtonDown

    if (!ColorDragActive)
        return

    logicalButtonDown := GetKeyState("LButton")
    physicalButtonDown := GetKeyState("LButton", "P")
    buttonDown := logicalButtonDown || physicalButtonDown
    if (buttonDown)
        ColorDragSawButtonDown := true
    else if (ColorDragSawButtonDown) {
        FinishColorDragTracking()
        return
    }

    MouseGetPos &x, &y
    if (Abs(x - ColorDragStartX) > 2 || Abs(y - ColorDragStartY) > 2)
        ColorDragMoved := true

    EnsureHexElement()
    color := StrUpper(ReadHexColorFast())
    if (color = ColorDragLastHex) {
        return
    }
    ColorDragLastHex := color
    if (!ColorDragMoved)
        return

    UpdatePadColorFromHex(color)
    UpdateMiniPadColor(color)
    ColorDragBannerShown := true
    opacity := ReadBrushOpacityFresh()
    if (opacity >= 0)
        ShowXYColorSquare(opacity, ColorDragTarget)
}

FinishColorDragTracking()
{
    global ColorDragActive, ColorDragLastHex, ColorDragBannerShown
    global ColorDragStartX, ColorDragStartY, ColorDragMoved, ColorDragSawButtonDown
    global GlobalColorBase, LastGlobalKey

    if (ColorDragActive) {
        MouseGetPos &x, &y
        if (Abs(x - ColorDragStartX) > 2 || Abs(y - ColorDragStartY) > 2)
            ColorDragMoved := true

        EnsureHexElement()
        color := StrUpper(ReadHexColorFast())
        if (color != ColorDragLastHex) {
            ColorDragLastHex := color
            if (ColorDragMoved) {
                ColorDragBannerShown := true
                SetTimer HideXYColorSquare, 0
                opacity := ReadBrushOpacityFresh()
                if (opacity >= 0)
                    ShowXYColorSquare(opacity, ColorDragTarget)
            }
        }
    }

    if (ColorDragMoved) {
        UpdatePadColorFromHex(StrUpper(ReadHexColorFast()), true)
        UpdateMiniPadColor(StrUpper(ReadHexColorFast()), true)
    }

    if (GlobalColorBase != "") {
        wasSplit := NormalizeHexColor(GlobalColorBase) != NormalizeHexColor(GetGlobalColor(LastGlobalKey))
        GlobalColorBase := ""
        if (wasSplit)
            UpdatePadColor(LastGlobalKey, GetGlobalColor(LastGlobalKey))
        UpdateMiniPadColor(MiniPadTintColor, true)    ; the Mini pad is whole again (no-op when unchanged)
    }
    ColorDragActive := false
    ColorDragSawButtonDown := false
    SetTimer TrackColorDrag, 0
    if (ColorDragBannerShown)
        SetTimer HideXYColorSquare, -500
    ColorDragBannerShown := false
}

; A brush is in Sticky mode only while its Sticky tile is explicitly selected.
GetStickyModeKey(brush)
{
    global GlobalTileSelected, ActiveStickyKey

    if (GlobalTileSelected || !IsObject(brush) || ActiveStickyKey = ""
        || !HasStickyOrigin(ActiveStickyKey) || !IsObject(info := GetStickyInfo(ActiveStickyKey)))
        return ""
    ; the original brush selected in its category is not a Sticky (only its Favorites copy is)
    if (IsOriginalBrush(brush))
        return ""

    return StickyInfoMatchesBrushKey(info, brush.key) ? ActiveStickyKey : ""
}

; Binds a Sticky to the Mini Sticky pad. used := false: only shown there (replacement after a deletion),
; its badge is not grey.
SetLastStickyKey(key, used := true)
{
    global LastStickyKey, LastStickyUsed
    global MiniPadTintColor
    global LastDotSyncKey, MiniPadLastDotColor, MiniPadLastDotAppliedColor

    ; The Sticky pad only follows Stickies: Global (and anodyne brushes) leave it as it is.
    if (key = "" || !HasStickyOrigin(key) || !HasStickyValues(key))
        return
    LastStickyKey := key
    LastStickyUsed := used
    MiniPadTintColor := ResolvePadDotColor(key)
    LastDotSyncKey := ""       ; the dot is rebuilt only if its colors really differ (see MoveDotToPad)
    RegisterMiniPadSurface()
}

; At start: the last Sticky used comes back on the Mini Sticky pad (grey badge), not selected. None saved, or it no
; longer exists: the first Sticky is only shown, so the pad is never empty while a Sticky exists.
RestoreLastSticky(savedKey)
{
    SetLastStickyKey(savedKey)
    stickyKeys := GetStickyKeys()
    if (MiniStickyPadEmpty() && stickyKeys.Length)
        SetLastStickyKey(stickyKeys[1], false)
}

GetMiniPadValues(&color, &water, &opacity)
{
    global LastStickyKey, LastStickyUsed, MiniPadTintColor, ActiveStickyKey

    if (LastStickyKey = "" || !HasStickyOrigin(LastStickyKey) || !HasStickyValues(LastStickyKey)) {
        ; The bound Sticky is gone: take the active one, otherwise the pad stays empty
        LastStickyKey := (ActiveStickyKey != "" && HasStickyOrigin(ActiveStickyKey)
            && HasStickyValues(ActiveStickyKey)) ? ActiveStickyKey : ""
        LastStickyUsed := LastStickyKey != ""
        MiniPadTintColor := LastStickyKey != "" ? ResolvePadDotColor(LastStickyKey) : ""
    }
    key := MiniShownStickyKey()
    if (key = "") {
        color := "808080", water := 50, opacity := 100       ; neutral, no dot
        return
    }
    color := ResolvePadDotColor(key)      ; the dot color of a Big pad
    values := GetPadValues(key)
    water := values.water
    opacity := values.opacity
}

UpdatePadColorFromHex(color, commit := false)
{
    global StickyDisplayMode, LastGlobalKey, GlobalTileSelected

    ; Same in Big and Mini: the Sticky / Global pads follow the color panel while it is dragged
    brush := GetCachedBrush()
    if (!PadIsHexColor(color)
        || !IsObject(brush) || IsMixGestureActive())     ; not during a mix gesture
        return

    color := StrUpper(color)
    ; The pad in use: the Sticky of the brush, or the selected Global of an anodyne brush
    padKey := GetPadInUse(brush)
    if (padKey != "")
        SetPadPaletteResult(padKey, color, commit, true)
}

; New color for the active zone of a pad after a color change made in Rebelle (rule PadColorChange):
; a Sticky, or the Global in use (never another Global).
SetPadPaletteResult(key, color, commit, replaceInfluence)
{
    global LastGlobalKey

    if (IsGlobalKey(key) ? key != LastGlobalKey : !HasStickyOrigin(key))
        return false
    return SetPaletteResultCore(key, color, GetPadOriginColor(key), commit, replaceInfluence)
}

; Edit / update / new Sticky: the pad becomes single-colored with this color as its origin (rule: PadEditOrigin).
; The dot takes the color and the palette selection is dropped.
ApplyPadEdit(key, color)
{
    global StickyPaletteSelectionKey, StickyPaletteSelectionColor

    old := GetPadState(key)
    ApplyPadState(key, old, PadEditOrigin(old, color))
    RememberPadDotColor(key, color)
    if (StickyPaletteSelectionKey = key)
        StickyPaletteSelectionKey := "", StickyPaletteSelectionColor := ""
}

; Mix gesture (each step and the release): the pad keeps the influence color and its result is the mix
; (rule: PadMixResult); the target zone becomes the result.
ApplyPadMix(key, influence, mix)
{
    old := GetPadState(key)
    ApplyPadState(key, old, PadMixResult(old, influence, mix))
}

; A color change made in Rebelle (color panel, Alt + click on the canvas, HEX field) lands here.
;
; Where the color comes from: RebelleHost.ahk reads the HEX field by UIA (ReadHexColorFast / TryReadCurrentHex)
; and writes it back (ApplyGlobalColor / ApplyStickyColor). Callers, all in this file:
;   - TrackColorDrag (every 25 ms while the color panel is dragged) -> UpdatePadColorFromHex
;   - SyncPadColorFromRebelle (from the sync of Watchdog), for the pad in use: a Sticky, or the Global of an anodyne brush
; Two readers see the same change, so every branch below must give the same result when called twice
; with the same color. The color taken is noted (NoteRebelleColorWritten): the sync does not take it again.
; Live zone targeted (zone "live"): only the live color changes (PadColorChange).
;
; The pad has three zones: origin (O) | result (R) | influence (I) (35 / 35 / 30, PadRender.ahk).
; The decision is made by PadColorChange (PadModel.ahk). The zone clicked last (PadTargetZone, set by
; SelectPadColor; the dot shows which color is the current one) decides
; what a change made in Rebelle replaces:
;   - zone O: O changes. R stays when there is a mix, else it follows O;
;   - zone I (pad with 3 colors): I changes, R stays;
;   - zone R with a mix: only R changes;
;   - zone R without a mix (R = O): same as zone O;
;   - Shift + drag (replaceInfluence = false): only R changes;
;   - pad without influence: I takes the color and R = O; a color equal to O leaves R empty.
; A color given back to O does not reset the pad: I keeps its influence.
;   originColor : the left color (Sticky color, or Global color)
;   color       : the new color read from Rebelle
SetPaletteResultCore(key, color, originColor, commit, replaceInfluence)
{
    global StickyPaletteSelectionKey, StickyPaletteSelectionColor, LiveZoneEnabled

    if (!PadIsHexColor(color))
        return false
    color := StrUpper(color)
    ; a real change of color ends the selection made by a click on a zone
    if (StickyPaletteSelectionKey = key)
        StickyPaletteSelectionKey := "", StickyPaletteSelectionColor := ""

    old := GetPadState(key)
    ApplyPadState(key, old, PadColorChange(old, color, replaceInfluence))
    NoteRebelleColorWritten(color)      ; taken: the sync must not see it as a new change
    RememberPadDotColor(key, color)
    if (commit)
        SaveStickyPresets()
    UpdatePadColor(key, color)
    if (LiveZoneEnabled)
        ShowPadLiveZones()                  ; live follows every color change: repainted with the pad zones
    return true
}

SetGlobalSpreadColor(color)
{
    global LastGlobalKey

    if (!PadIsHexColor(color))
        return false
    return SetPadPaletteResult(LastGlobalKey, color, true, true)
}

; ---- Rebelle color -> pad in use: one path for a Sticky and a Global ------------------------------
; The pad in use: the Sticky of the brush, else (anodyne brush) the selected Global. "" = none.
GetPadInUse(brush)
{
    global GlobalTileSelected, LastGlobalKey

    if (!IsObject(brush))
        return ""
    stickyKey := GetStickyModeKey(brush)
    if (stickyKey != "")
        return HasStickyOrigin(stickyKey) ? stickyKey : ""
    return (GlobalTileSelected && IsGlobalKey(LastGlobalKey)) ? LastGlobalKey : ""
}

; ---- Color sent to Rebelle for a pad --------------------------------------------------------------
; Write (RebelleHost: WriteHexColor), note it right away as written by the script (the periodic read never
; takes it for a user change), then confirm by reading it back. what: subject of the messages.
SendColorToRebelle(color, what)
{
    err := WriteHexColor(color)
    if (err != "") {
        ShowOSD(what . " not applied: " . (err = "field" ? "HEX field unavailable." : err), 3500)
        return false
    }
    NoteRebelleColorWritten(color)      ; written by BrushPad: not a change made by the user

    actualColor := ""
    if (!TryReadCurrentHex(&actualColor) || actualColor != color) {
        ShowOSD(what . " could not be confirmed. Expected #" . color
            . (actualColor != "" ? ", read #" . actualColor : ""), 3500)
        return false
    }
    return true
}

; Color only (the Sticky's water / opacity are written when it is recalled or its dot is moved).
ApplyStickyColor(brush, color)
{
    if (TryReadCurrentHex(&currentColor) && currentColor = color) {
        NoteRebelleColorWritten(color)
        return true
    }
    return SendColorToRebelle(color, "Sticky color (" . brush.name . ")")
}

; The Global chosen on purpose (its tile, edit, mix): color, then water / opacity of the Global in use.
ApplyGlobalColor(color)
{
    global LastGlobalKey

    if (!PadIsHexColor(color)) {
        ShowOSD("Global color is unavailable.", 2500)
        return false
    }
    if (!SendColorToRebelle(color, "Global color"))
        return false
    EnsurePropsElements()
    values := GetPadValues(LastGlobalKey)         ; water / opacity of the Global in use
    WriteBrushValues(values.water, values.opacity, false)
    return true
}

; Back on an anodyne brush: the Global's color only, the brush keeps its water / opacity.
ApplyReturnGlobalColor(brush, color)
{
    return SendColorToRebelle(color, "Global color after " . brush.name)
}

; A color written to Rebelle by BrushPad (ApplyStickyColor, ApplyGlobalColor...) or already
; taken by a pad is not a change made by the user: it becomes the color last seen.
NoteRebelleColorWritten(color)
{
    global PadColorSample

    if (PadIsHexColor(color))
        PadColorSample.hex := StrUpper(color)
}

; Is hex a change made by the user in Rebelle? Only a color different from the one last seen for the same
; pad and brush (sampleKey). The first read after a pad or brush switch is only remembered: the color a
; switch loads is not a change. sampleKey "" = no pad in use: forget.
ReadPadColorChange(sampleKey, hex)
{
    global PadColorSample

    if (sampleKey = "" || PadColorSample.key != sampleKey) {
        PadColorSample.key := sampleKey, PadColorSample.hex := hex
        return false
    }
    if (hex = PadColorSample.hex)
        return false
    PadColorSample.hex := hex
    return true
}

; A color read in Rebelle goes to the pad in use, Sticky or Global, by the same rules (PadColorChange,
; through SetPaletteResultCore). Returns true when a pad took it.
SyncPadColorFromRebelle(brush, hex)
{
    if (!PadIsHexColor(hex) || IsMixGestureActive())
        return false
    hex := StrUpper(hex)
    padKey := GetPadInUse(brush)
    sampleKey := (padKey != "") ? padKey . "|" . brush.key : ""
    if (!ReadPadColorChange(sampleKey, hex))
        return false
    return SetPadPaletteResult(padKey, hex, true, true)
}

; =====================================
; COLOR DOT RENDERING & SYNC
; =====================================
; (the dot window itself: DotWindow.ahk)
SyncWithRebelle()
{
    static lastPropsRefresh := 0, lastSyncTick := 0, lastSyncSerial := -1, lastSeenSticky := ""
    global SyncIdleSafetyMs
    global RecallDepth, RecallSerial
    global LastStickyKey, MiniPadTintColor
    global LiveZoneEnabled, LastCmdBrushKnown
    global ActiveStickyKey, LeftSticky, StickyHoldActive
    global SpreadExitColor, StickyDisplayMode

    if (!GetActiveNavWindowHwnd() || IsPointerButtonDown()
        || IsPadGestureActive() || RecallDepth > 0)
        return

    hwnd := GetNavWindowHwnd()
    if (!hwnd)
        return

    ; Nothing can have changed without a physical input (click, key, pen) since the last read: skip the UIA
    ; reads. Any pending state, a recall, or SyncIdleSafetyMs elapsed forces a read.
    sinceSync := A_TickCount - lastSyncTick
    if (lastSyncTick && HasHexField() && IsBrushCacheFresh(hwnd)
        && RecallSerial = lastSyncSerial && !PropsElementsMissing()
        && sinceSync < SyncIdleSafetyMs && A_TimeIdlePhysical >= sinceSync)
        return
    lastSyncTick := A_TickCount
    lastSyncSerial := RecallSerial

    if (!HasHexField())
        EnsureHexElement()

    if (PropsElementsMissing() && A_TickCount - lastPropsRefresh >= 1000) {
        EnsurePropsElements()
        lastPropsRefresh := A_TickCount
    }

    ; A sticky recall can interrupt this tick (UIA calls are slow). If one ran meanwhile,
    ; the brush/hex values read here are stale: drop this tick instead of acting on them.
    startSerial := RecallSerial
    previousToolId := GetLastToolId()
    brush := RefreshCurrentBrush(hwnd)      ; host: its own pace; Alt held = not read again (rule 11)
    ; The command strip only needs to know whether a brush is known: refresh it when that changes.
    cmdBrushKnown := IsBrushKnown()
    if (cmdBrushKnown != LastCmdBrushKnown) {
        LastCmdBrushKnown := cmdBrushKnown
        RefreshStickyCmdStrips()
    }
    if (PropsElementsMissing() && (GetLastToolId() != previousToolId || A_TickCount - lastPropsRefresh >= 1000)) {
        EnsurePropsElements()
        lastPropsRefresh := A_TickCount
    }

    if (RecallDepth > 0 || RecallSerial != startSerial)
        return
    ; ---- Decisions: the brush read above, then the color read below ----
    SettleStickyHold(brush)
    OnBrushObserved(brush)
    ; Back on the brush of the sticky we left (e.g. with B after another tool): bring it back as it was
    if (IsObject(LeftSticky) && IsObject(brush) && ActiveStickyKey = "" && !StickyHoldActive)
        TryReturnToLeftSticky(brush)
    newPureColor := ReadHexColorFast()
    if (RecallDepth > 0 || RecallSerial != startSerial)
        return
    currentStickyId := GetStickyModeKey(brush)
    ; The last Sticky (Mini Sticky pad, grey badge in Mini and Big) follows the active Sticky only
    ; (an anodyne brush leaves it as it was)
    if (currentStickyId != "" && currentStickyId != lastSeenSticky) {
        lastSeenSticky := currentStickyId
        SetLastStickyKey(currentStickyId)
    }
    if (StickyDisplayMode = "Mini" && currentStickyId != "" && currentStickyId = LastStickyKey
        && PadIsHexColor(newPureColor) && !IsMixGestureActive())
        MiniPadTintColor := ResolvePadDotColor(currentStickyId)
    ; A color changed in Rebelle goes to the pad in use, Sticky or Global (one path, same rules)
    refreshStickySquares := SyncPadColorFromRebelle(brush, newPureColor)
    if (IsObject(brush) && currentStickyId = "")
        SpreadExitColor := ""
    ; ---- View ----
    if refreshStickySquares
        RefreshPads()
    if (LiveZoneEnabled)
        ShowPadLiveZones()                  ; repainted only when a live color changed
    UpdateMiniPadDot()
}

; A key held down in Rebelle switched to another tool (eraser...): the sticky / Global was kept.
; Settle it now: back on the original brush = nothing was lost; key released but still another
; brush for a while = it was a real change, leave the sticky as usual.
SettleStickyHold(brush)
{
    global StickyHoldActive, StickyHoldBrushKey, StickyHoldTempKey, StickyHoldReleasedTick, StickyHoldGraceMs
    global LastObservedBrushKey, GlobalTileSelected, ActiveStickyKey

    if (StickyHoldActive && IsObject(brush)) {
        if (LastObservedBrushKey != StickyHoldTempKey) {
            StickyHoldActive := false
            StickyHoldLog("hold cancelled (another action took over)")
        } else if (brush.key = StickyHoldBrushKey) {
            StickyHoldActive := false
            LastObservedBrushKey := brush.key
            StickyHoldLog("back on the original brush: sticky kept")
        } else if (IsStickyHoldKeyDown()) {
            StickyHoldReleasedTick := 0
        } else if (StickyHoldReleasedTick = 0) {
            StickyHoldReleasedTick := A_TickCount       ; released: wait, Rebelle may not have given the brush back yet
        } else if (A_TickCount - StickyHoldReleasedTick > StickyHoldGraceMs) {
            StickyHoldActive := false
            StickyHoldLog("key released, still another brush: sticky left")
            GlobalTileSelected := false
            if (ActiveStickyKey != "" && HasStickyOrigin(ActiveStickyKey))
                LeaveActiveSticky(brush)
            SelectGlobalOnAnodyne()
            RefreshPads()
        }
    }
}

; Another brush in Rebelle (or its original selected in its category while its Sticky is active):
; a key held = temporary tool, the sticky / Global is kept; otherwise the sticky is left and the
; last Global is selected (anodyne brush).
OnBrushObserved(brush)
{
    global StickyHoldActive, StickyHoldBrushKey, StickyHoldTempKey, StickyHoldReleasedTick
    global LastObservedBrushKey, GlobalTileSelected, ActiveStickyKey, LastRecallTick

    originalSelected := IsObject(brush) && ActiveStickyKey != "" && HasStickyOrigin(ActiveStickyKey)
        && IsOriginalBrush(brush) && A_TickCount - LastRecallTick > 2000
    if (IsObject(brush) && (brush.key != LastObservedBrushKey || originalSelected)) {
        previousBrushKey := LastObservedBrushKey
        LastObservedBrushKey := brush.key
        ; NOT excluded for a brush taken from the list: a temporary tool (eraser...) is exactly that
        holdable := (ActiveStickyKey != "" && HasStickyOrigin(ActiveStickyKey)) || GlobalTileSelected
        refresh := true
        if (holdable && (StickyHoldActive || IsStickyHoldKeyDown())) {
            ; temporary tool (a key is held): keep the sticky / Global, do not touch Rebelle's color
            if (!StickyHoldActive) {
                StickyHoldActive := true
                StickyHoldBrushKey := previousBrushKey
                StickyHoldReleasedTick := 0
                StickyHoldLog("key held: sticky kept (tool " . brush.key . ")")
            }
            StickyHoldTempKey := brush.key
            refresh := (previousBrushKey != brush.key)   ; no refresh at every tick during the hold
        } else {
            StickyHoldActive := false
            GlobalTileSelected := false
            if (ActiveStickyKey != "" && HasStickyOrigin(ActiveStickyKey)) {
                StickyHoldLog("brush changed, no key held: sticky left")
                LeaveActiveSticky(brush)
            }
            SelectGlobalOnAnodyne()         ; anodyne brush: the last Global is selected
        }
        if (refresh)
            RefreshPads()
    }
}

; The dot of the Mini Sticky pad: color and place from the last Sticky's values (hidden in Big, with no
; pad shown, or with no Sticky bound yet). Repainted / moved only when something changed.
UpdateMiniPadDot()
{
    global DotGui, LastDotVisible, LastDotX, LastDotY, LastDotSyncKey
    global MiniPadLastDotColor, MiniPadLastDotAppliedColor
    global StickyDisplayMode, MiniPadVisible, MiniPadRect

    if (StickyDisplayMode = "Big" || !MiniPadVisible) {
        ; No pad (Big mode, or palette hidden): no dot to position.
        if (DotGuiWindowExists())
            DotGui.Hide()
        LastDotSyncKey := ""
        return
    }

    GetMiniPadValues(&padColor, &padWater, &padOpacity)
    key := MiniShownStickyKey()
    if (key = "") {                     ; no Sticky bound yet: the Sticky pad shows no dot
        if (DotGuiWindowExists())
            DotGui.Hide()
        LastDotSyncKey := ""
        return
    }
    padColor := StrUpper(NormalizeHexColor(padColor))
    padAppliedColor := BlendColorWithWhite(padColor, padOpacity)
    if (!DotGuiWindowExists())
        CreateDotGui(padColor, padAppliedColor, false)
    else if (padColor != MiniPadLastDotColor || padAppliedColor != MiniPadLastDotAppliedColor) {
        PaintDotWindow(DotGui.Hwnd, padColor, padAppliedColor)        ; in place, no new window
        MiniPadLastDotColor := padColor
        MiniPadLastDotAppliedColor := padAppliedColor
    }

    UpdateMiniPadColor(padColor)
    syncKey := key . "|" . padWater . "|" . padOpacity . "|" . padColor
        . "|" . MiniPadRect.l . "," . MiniPadRect.t

    if (syncKey = LastDotSyncKey && IsObject(DotGui))
        return
    LastDotSyncKey := syncKey

    if (GetDotPosFromValues(padWater, padOpacity, &dotX, &dotY)) {
        LastDotX := dotX
        LastDotY := dotY
        LastDotVisible := true
    }

    if (!LastDotVisible || !DotGuiWindowExists())
        return

    DotGui.Move(Integer(LastDotX - DotHalf()), Integer(LastDotY - DotHalf()))
    DotGui.Show("NoActivate")
    RaiseMiniPadDot()
}

; ---- Pipette ---------------------------------------------------------------------------------------
; Alt + click: the paint under the pointer goes onto the CURRENT brush and into the selected pad (or Global),
; like paint taken from a palette. Zone / tile / label: the color only. Dot: color + water + opacity.
; The brush itself never changes (size and behaviour stay). The pad receives the color through
; SetPadPaletteResult, the call the sync makes too: Simple = influence; Multi = the zone targeted last
; (origin / influence); never the mix. Same code for Big, Mini and Global.

; Writes water / opacity into a pad's stored values and moves its dot (the drag and the pipette share it).
SetPadValues(key, water, opacity)
{
    StorePadValues(key, water, opacity)
    if (IsGlobalKey(key)) {
        entry := {key: key, color: GetGlobalColor(key)
            , newColor: GetPadResult(key)
            , influenceColor: GetPadInfluence(key)
            , paletteLayout: true, dotColor: ResolvePadDotColor(key)
            , water: water, opacity: opacity}
    } else {
        entry := {key: key, color: GetStickyOriginColor(key)
            , newColor: GetPadResult(key)
            , dotColor: ResolvePadDotColor(key), water: water, opacity: opacity}
    }
    bigDot := GetPadDot(key)
    if IsObject(bigDot) {
        UpdatePadDot(bigDot, entry)
        SyncMiniDotCache(bigDot)
    }
    return bigDot
}

StartPipette(color, water := 0, opacity := -1)
{
    SetTimer (*) => PipetteToSelected(color, water, opacity), -1     ; out of the mouse message
}

PipetteToSelected(color, water := 0, opacity := -1)
{
    global ActiveStickyKey, LastGlobalKey, GlobalTileSelected
    global RecallDepth, RecallSerial

    color := StrUpper(NormalizeHexColor(color))
    if (!PadIsHexColor(color) || RecallDepth > 0 || IsMixGestureActive())
        return
    hwnd := GetNavWindowHwnd()
    if (!hwnd)
        return
    ; Receiving pad: the selected Sticky, else Global when selected, else none (only Rebelle changes)
    key := (ActiveStickyKey != "" && HasStickyOrigin(ActiveStickyKey)) ? ActiveStickyKey
        : (GlobalTileSelected ? LastGlobalKey : "")
    RecallDepth += 1
    try {
        brush := GetCurrentBrushInfo(hwnd, true)
        target := IsObject(brush) ? brush : {name: "the current tool", category: ""}
        if (!ApplyStickyColor(target, color))     ; a tool without color field says so, the pad is left alone
            return
        if (key != "")
            SetPadPaletteResult(key, color, true, true)
        if (opacity >= 0) {
            if (key != "") {
                ; a source or a target without Water keeps the target's water
                pipetteTarget := GetPadValues(key)
                water := PadPipetteWater(water, pipetteTarget.water, key = LastGlobalKey || HasStickyValues(key))
                SetPadValues(key, water, opacity)
            }
			; bind the fields of THIS tool first (as the sticky drag does), then write; water 0 = not written
            ; category from the brush, else from the current tool id (anodyne brush: no brush info)
            cat := IsObject(brush) ? brush.category : ""
            if (cat = "")
                cat := GetLastToolCategory()
            if (cat != "")
                SetPropsElementsForCategory(cat)
            if (!WriteBrushValues(water, opacity, cat = ""))
                ShowOSD("Pipette: water / opacity not written.", 2500)
        }
		
    } catch as err {
        ShowOSD("Pipette: " . err.Message, 3500)
    } finally {
        RecallDepth := Max(0, RecallDepth - 1)
        RecallSerial += 1
        SetTimer ForceSync, -1
    }
}

; The memory of the sticky just left is dropped by every deliberate action (recall, new sticky, Global, ...).
ClearLeftSticky()
{
    global LeftSticky

    LeftSticky := ""
}

ForgetLeftSticky(key)
{
    global LeftSticky

    if (IsObject(LeftSticky) && LeftSticky.key = key)
        LeftSticky := ""
}

; Back on the brush of the sticky we left (its Favorites copy), e.g. with B after another tool: the sticky
; comes back as it was left. The color is written again (leaving put the Global color into Rebelle).
TryReturnToLeftSticky(brush)
{
    global LeftSticky, LeftStickyMaxAgeMs, ActiveStickyKey, GlobalTileSelected
    global StickySequenceActive, ReturnGlobalColor, LastGlobalKey
    global StickyPaletteSelectionKey, StickyPaletteSelectionColor, MiniPadTintColor
    global RecallDepth, RecallSerial, LastObservedBrushKey, LastRecallTick

    ls := LeftSticky
    key := ls.key
    if (!HasStickyOrigin(key) || !IsObject(info := GetStickyInfo(key))
        || (LeftStickyMaxAgeMs > 0 && A_TickCount - ls.tick > LeftStickyMaxAgeMs)) {
        LeftSticky := ""
        return
    }
    if (!StickyInfoMatchesBrushKey(info, brush.key))
        return
    if (!IsFavoriteCopyBrush(brush))
        return                              ; the anodyne copy (category list) never brings the sticky back
    if (RecallDepth > 0)
        return

    LeftSticky := ""
    color := (ls.preview != "") ? ls.preview : NormalizeHexColor(GetStickyOriginColor(key))
    ok := false
    RecallDepth += 1
    try {
        ok := ApplyStickyColor(brush, color)
    } catch as err {
        ShowOSD("Could not bring the sticky back: " . err.Message, 3000)
    } finally {
        RecallDepth := Max(0, RecallDepth - 1)
        RecallSerial += 1
    }
    if (!ok)
        return
    ActiveStickyKey := key
    GlobalTileSelected := false             ; in a sticky: the Global is not selected
    if (!StickySequenceActive) {
        ReturnGlobalColor := ResolvePadDotColor(LastGlobalKey)
        StickySequenceActive := true
    }
    SetActiveStickyForBrush(brush.key, key)
    SetLastStickyKey(key)
    MiniPadTintColor := ResolvePadDotColor(key)
    if (ls.preview != "") {
        StickyPaletteSelectionKey := key
        StickyPaletteSelectionColor := ls.preview
        RememberPadDotColor(key, ls.preview)
        MiniPadTintColor := ResolvePadDotColor(key)
    }
    LastRecallTick := A_TickCount
    LastObservedBrushKey := brush.key
    SaveStickyPresets()
    SetTimer RefreshPads, -1
    SetTimer ForceSync, -1
}

; Debug aid: with StickyHoldDebug := true an OSD tells what the hold logic does.
StickyHoldLog(text)
{
    global StickyHoldDebug

    if (StickyHoldDebug)
        ShowOSD("Hold: " . text, 2500)
}

; Leaves the active sticky (the brush really changed): back to the Global color, as before.
LeaveActiveSticky(brush)
{
    global ActiveStickyKey, SpreadExitColor, SpreadStickyColorEnabled, ReturnGlobalColor, StickySequenceActive
    global LeftSticky, LiveZoneEnabled
    global StickyPaletteSelectionKey, StickyPaletteSelectionColor

    leftKey := ActiveStickyKey
    ActiveStickyKey := ""
    SpreadExitColor := ""
    TryReadCurrentHex(&SpreadExitColor)
    ; Remember how the sticky was left (its edited color, if the pad was split) so that coming back to its
    ; own brush (the Favorites copy) puts it back as it was. Not for the anodyne copy of the same brush.
    LeftSticky := ""
    if (leftKey != "" && HasStickyOrigin(leftKey) && IsObject(leftInfo := GetStickyInfo(leftKey)) && IsObject(brush)
        && !StickyInfoMatchesBrushKey(leftInfo, brush.key)) {
        saved := NormalizeHexColor(GetStickyOriginColor(leftKey))
        preview := ""
        if (StickyPaletteSelectionKey = leftKey && StickyPaletteSelectionColor != "")
            preview := NormalizeHexColor(StickyPaletteSelectionColor)
        else if PadIsHexColor(SpreadExitColor)
            preview := NormalizeHexColor(SpreadExitColor)
        if (preview = saved)
            preview := ""
        LeftSticky := {key: leftKey, preview: preview, tick: A_TickCount}
    }
    if (LiveZoneEnabled && SpreadStickyColorEnabled && IsObject(brush) && GetStickyModeKey(brush) = "")
        SpreadStickyLiveToGlobal(leftKey)
    else if (SpreadStickyColorEnabled && IsObject(brush)
        && GetStickyModeKey(brush) = "" && PadIsHexColor(SpreadExitColor))
        SetGlobalSpreadColor(SpreadExitColor)
    else if (!SpreadStickyColorEnabled && ReturnGlobalColor != "")
        ApplyReturnGlobalColor(brush, ReturnGlobalColor)
    StickySequenceActive := false
    ReturnGlobalColor := ""
}

; =====================================
; HELPERS & CALCULATIONS
; =====================================
GetDotPosFromValues(water, opacity, &dotX, &dotY)
{
    global MiniPadVisible, MiniPadRect, MiniPadSize, OpacityMaxAtTop
    dotX := 0, dotY := 0

    if (MiniPadVisible) {
        ; Mini pad: the zone is the square minus its 1 px border
        zone := MiniPadSize - 2
        dotX := MiniPadRect.l + 1 + zone * PadWaterToPct(water) / 100
        dotY := MiniPadRect.t + 1 + zone * PadOpacityToPct(opacity, OpacityMaxAtTop) / 100
        return true
    }

    return false
}

MiniGlobalPadGap()
{
    return UiS(8)
}

MiniStickyPadEmpty()
{
    return MiniShownStickyKey() = ""
}

; Name of the Sticky bound to the Mini Sticky pad, "" if none.
GetMiniStickyPadName()
{
    info := GetStickyInfo(MiniShownStickyKey())
    if (!IsObject(info))
        return ""
    return info.fullName != "" ? info.fullName : info.name
}

; Color shown by the live zone of a pad (rule: PadClickZone): one decision for Mini and Big.
GetPadLiveZoneColor(key)
{
    return PadClickZone(GetPadState(key), "live").color
}

; A press on a live zone acts on release, like a click on the pad: Rebelle refuses a brush selection
; while the button is down (SelectStickyBrushItem). Waits at most 2 s, then selects anyway.
SelectPadLiveZoneOnRelease(key)
{
    start := A_TickCount
    while (IsPhysicalLButtonDown() && A_TickCount - start < 2000)
        Sleep 10
    SelectPadLiveZone(key)
}

; A click on the live zone of a pad: Rebelle gets its live, and live becomes the target of the next
; color changes, canvas touched or not (rule: PadClickZone). Same path as a zone click (SelectPadColor).
SelectPadLiveZone(key)
{
    global PadLastClickKey, PadLastClickZone

    if (key = "" || (!IsGlobalKey(key) && !HasStickyOrigin(key)))
        return
    click := PadClickZone(GetPadState(key), "live")
    PadLastClickKey := key, PadLastClickZone := click.zone
    SelectPadColor(key, click.color)
}

; The "G" and number squares are served by the Big gestures like the Big labels: click = select,
; Shift + click on the selected one = edit.
RegisterMiniPadTags()
{
    global MiniPadTags, PadLabelKeys

    for id, key in Map("global", MiniShownGlobalKey(), "sticky", MiniShownStickyKey()) {
        if (!MiniPadTags.Has(id))
            continue
        hwnd := MiniPadTags[id].gui.Hwnd
        if (key != "")
            PadLabelKeys[hwnd] := key
        else if (PadLabelKeys.Has(hwnd))
            PadLabelKeys.Delete(hwnd)
    }
}
