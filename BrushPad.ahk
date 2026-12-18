#Requires AutoHotkey v2.0
; Mini sticky tiles: clicking and dragging on a tile now moves the dot on the pad, reducing the interaction from two clicks to one.
; Add category logos and preserve paint influence when returning from another tool
; Use Ronald van Wijnen's formula for paint influence
; Add a basic paint influence formula using Alt-click-drag on a two-color split pad
; Add rounded pads and labels; category logos still need to be text-free; Alt-click any brush to copy a pad's presets (eventually, pads may not be linked to brushes)
; Color command buttons gray or blue based on brush category permissions
; Implement Spread button states in cmd-sticky-mini.svg and add cmd-sticky-mini-alt.svg
; Center the Sticky settings window on Rebelle's current monitor
; Add scale list, category labels, and UI scaling for Mini mode
; Fix typo in command SVG filename
; Implement the vector command
; Rename main script to BrushPad and add vector command icon
; Implement UI scaling
; Add UI scale configuration, fixed at 100%
; Stop tracking INI files
; Simplify INI file ignore rules
; Ignore generated files and INI files
; Git usage starts here; the entries above are from Git history.
; Clean initial version
; NMV3_41 fix2: while a Big pad is being dragged (even with a pen, where the physical button state is not reliable)
;   the Big group is neither refreshed nor hidden: the pads no longer vanish while the dot keeps following the pointer.
; NMV3_41 fix1 (deleting Stickys): the delete shortcut is sent only after a last-moment check that what is selected
;   and focused is the Favorites panel (never a brush in its original category); the cached item of the Sticky click
;   is reused; the removal is detected by a cheap probe of the clicked item; messages come sooner.
; NMV3_37 fix21. Changes since fix5, in short:
;  - The brush identity never comes from the Properties label (Rebelle truncates it): the name is read from the
;    selected list item (category list, else Favorites), in every Rebelle window (docked or floating), and names are
;    matched exactly, never as a substring.
;  - The active Sticky is derived from what is selected: a brush read from its category list is not a Sticky, only its
;    Favorites copy is. Recalling a Sticky while its original brush is selected opens Favorites.
;  - CPU: SyncDotColor skips a tick when no physical input happened since the previous read (and reads at least
;    every SyncIdleSafetyMs); the brush list panels are cached between periodic reads.
;  - Clicking a brush category while a Sticky is active no longer stops the periodic sync (SetTimer with a negative
;    period had turned it into a one-shot until the next return to Rebelle).
;  - One dot (ring, band, opacity simulated on white) for Big and Mini, always on the live color. The Big squares and
;    the Mini pad are split while a color is edited (left = color before the change, right = color being edited).
;  - The background (Transparent / White / Hex) is shared by Big and Mini.
; NMV3_37 fix5: selected brush names are resolved across Rebelle windows when panels float.
; NMV3_37 fix4: adding a Sticky while on a Sticky reuses that Sticky's stored brush identity (no name lookup).
; NMV3_37 fix3: a Sticky is only created when the brush name comes from the selected list item (not the Properties label).
; NMV3_37 fix: adding a Sticky to a brush that already has one also selects the brush in Favorites > Sticky.
; NMV3_37: Sticky identity uses the selected brush item's full name, with category from Properties.
; NMV3_38: Big tile placement adds space only for labels that are actually present.
; NMV3_37: Big categories use the normal Sticky gap; labels retain their own space.
; NMV3_36: Mini water/opacity tooltip disappears with the banner.
; NMV3_35: vertical Mini spacing uses actual row counts and keeps tiles below brush names.
; NMV3_41: discard stale Mini color-dot windows before using them.
; NMV3_40: horizontal Mini labels share a 20px band with all Sticky tiles below it.
; NMV3_39: horizontal Mini Global label sits above its tile; category titles align with brush names.
; NMV3_38: remove the gap between mini Sticky brush names and their color tiles.
; NMV3_37: mini Sticky brush names sit above their color tiles.
; NMV3_36: mini Sticky category labels size to their displayed text.
; NMV3_35: identify the selected brush from its visible preset-name field, not only Water/Opacity controls.
; NMV3_34: brush categories without a Water field (pencils): learned once, water 0 = not applicable.
; NMV3_33: Edit / Delete do nothing (message) while the Global square is selected.
; NMV3_32: Mini tile tooltip shows the full brush name.
; NMV3_31: the banner shows the opacity read on the selected brush (fresh read, hidden when unreadable).
; NMV3_30: fix "Gui has no window" in RaiseMiniPadDot / MoveDotToPad (stale dot window).
; NMV3_29: Vertical layout: brush rows centered in their column, pad block and palette centered on each other.
; NMV3_28: Mini layout is Horizontal (default) or Vertical only; "Automatic" removed, any other saved value = Horizontal.
; NMV3_26: the Mini water/opacity pad has the same drag guard as the Big squares.
; NMV3_25: switching from the Recent tab no longer toggles Favorite back off, and waits for the list.
; NMV3_24: presets saved once per burst (changed keys only); pad renders cached per color;
;   palette refresh deferred after a sticky recall.
; NMV3_18: Mini mode no longer uses the "XY-Water-Opacity3" reference panel. It has its own
;   water/opacity pad (MiniPadSize) uses the selected Global/Sticky water/opacity values and the
;   live brush color, with the Big background
;   options and the add/edit/delete/spread strip. Tray menu "Banner preview..." enables the
;   banner per space (color panel / mixing palette / water opacity pad, the last one off by default).
#SingleInstance Force

#Include <UIA>
#Include %A_ScriptDir%\UiScale.ahk   ; size of the Sticky interface (one scale, every metric)
#Include %A_ScriptDir%\PadRender.ahk   ; GDI+ pad rendering + SVG relief
#Include %A_ScriptDir%\DotWindow.ahk   ; color dot window
#Include %A_ScriptDir%\LabelWindow.ahk ; labels: capsule, 1 px outline and text
#Include %A_ScriptDir%\SpectralMix.ahk  ; realistic (paint-like) color mixing for the influence
#Include %A_ScriptDir%\ColorUtils.ahk   ; pure color helpers (hex, blend with white, influence mix)
#Include %A_ScriptDir%\PadModel.ahk     ; pure decision of the pad colors (origin / result / influence)
#Include %A_ScriptDir%\PadGesture.ahk   ; pure decision of the pad gestures (press -> action)
#Include %A_ScriptDir%\PadLayout.ahk    ; pure layout of the pads and of the Mini palette (positions)
#Include %A_ScriptDir%\RebelleHost.ahk   ; everything that talks to Rebelle (UIA): brush, Favorites, water / opacity / HEX

SetWorkingDir A_ScriptDir
CoordMode "Mouse", "Screen"
CoordMode "Pixel", "Screen"
CoordMode "ToolTip", "Screen"

KeyHistory 0
ListLines 0


; ==============
; README
; add ctrl backspace in rebelle's shortcut to remove a brush preset is needed.
;
; UIA.ahk (github.com/Descolada/UIA-v2, folder Lib) must sit next to this script
; requirements : AutoHotkey v2.0, rebelle 8, windows.
; 
; Script : brushpad.ahk 
; Description : preset pad for rebelle.
; Author  : salulum (coded with the help of LLMs)
; version : 0.5
; License : MIT, Copyright (c) 2026 salulum
; ==============


; =====================================
; CONFIGURATION
; =====================================
global NavWinExe := "RebelleGroup"
GroupAdd NavWinExe, "ahk_exe Rebelle 8.exe"
GroupAdd NavWinExe, "ahk_exe Rebelle 7.exe"


; Mini mode: water/opacity pad. It replaces the "XY-Water-Opacity3" reference panel:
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
global MiniGlobalPadSurface := ""           ; Mini: Global pad (always bound to Global, display only for now)
global MiniGlobalPadDot := ""
global MiniGlobalPadVisible := false
global MiniGlobalNameGui := ""            ; name capsule above the Global pad
global MiniGlobalLiveGui := ""            ; live zone under the Global pad (option Live zone)
global MiniStickyLiveGui := ""            ; live zone under the Sticky pad (option Live zone)
global MiniStickyNameGui := ""            ; name capsule above the Sticky pad
global MiniStickyPadName := ""            ; last Sticky name shown (kept while no Sticky is active)
global MiniGlobalPadRect := {l: 0, t: 0, r: 0, b: 0}
global MiniPadPendingColor := ""
global MiniPadLastRender := 0
global MiniPadLastDotColor := ""
global MiniPadLastDotAppliedColor := ""
global MiniPadRenderCache := Map()


; Banner preview (translucent bar shown while color/opacity change), per drag space
global BannerOnColorPanel := true
global LiveZoneEnabled := false         ; tray option "Live zone": a live zone under each pad (see BrushPad_live_plan.md)
global BannerOnMixingPalette := true
global BannerOnWaterOpacityPad := false
global ColorDragTarget := ""
global BannerPreviewMenu := ""

; Dot size/colors (DotDiameter, TintWidth...) now live in DotWindow.ahk
global LastRecallTick := 0
global GlobalColorBase := ""      ; Global color when the current color change started (square split while it changes)
global BigStickyBandCount := 10


; =====================================
; GLOBAL VARIABLES
; =====================================
global LastToolId := ""

global DotGui := ""
global XYColorSquareGui := ""
global XYColorSquareColor := ""
global XYColorSquareOpacity := -1
global XYColorSquareVisible := false
global XYColorSquareRect := ""
global PureColor := "808080"
global AppliedColor := "808080"

global LastDotX := 0
global LastDotY := 0
global LastDotVisible := false


global MyGui := ""
global BigShiftActive := false
global BigShiftAxis := ""
global BigShiftStartMX := 0
global BigShiftStartMY := 0
global BigShiftStartPctX := 0
global BigShiftStartPctY := 0
global BigShiftStartWater := 0
global BigShiftStartOpacity := 0
global ColorDragActive := false
global ColorDragLastHex := ""
global ColorDragBannerShown := false
global ColorDragStartX := 0
global ColorDragStartY := 0
global ColorDragMoved := false
global ColorDragSawButtonDown := false
global SyncAwaitingGesture := false
global SyncExpectedWater := 0
global SyncExpectedOpacity := 0
global SyncExpectedToolId := ""
global IgnorePanelRefreshUntil := 0
global StickyColors := Map()
global StickyBrushInfo := Map()
global StickyBrushValues := Map()
global ActiveStickyByBrush := Map()
global NextStickyId := 1
global StickyOrphanCount := 0              ; deleted "last pad of a brush": brushes possibly left in Favorites > Sticky
global StickyOrphanReminderStep := 20
global ActiveStickyKey := ""
global StickyPresetsFile := A_ScriptDir . "\StickyBrushPresets.ini"
global StickyGlobalTileKey := "GLOBAL-1"   ; key of the Global in use = LastGlobalKey (name kept until every use knows several Globals)
global GlobalKeys := ["GLOBAL-1"]          ; every Global in display order: the displayed number (G1, G2...) is the position
global LastGlobalKey := "GLOBAL-1"         ; the Global selected last: the one the gestures act on (= StickyGlobalTileKey)
global NextGlobalId := 2
global GlobalValues := Map()               ; key -> {color, water, opacity}: the only place of a Global's values
global GlobalLegacyPending := false        ; an older single [Global] section was converted to G1: delete it at the next save
global MiniPadSourceKey := ""       ; Sticky bound to the Mini Sticky pad (never Global; "" = none yet)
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
global StickyTileMouseKey := ""
global StickyTilePendingAction := ""
global MiniTilePadGesture := ""
global MiniTilePadGestureSerial := 0
global MiniTilePadGestureDragThreshold := 6
global MiniTilePadGestureHoldMs := 450
global StickyTileLastModifiedKey := ""
global StickyTileLastModifier := ""
global StickyTileLastModifiedTick := 0
global StickyTileMoveActive := false
global StickyTileMoveStartX := 0
global StickyTileMoveStartY := 0
global StickyTileMoveOriginX := 0
global StickyTileMoveOriginY := 0
global StickyTileHoverKey := ""
global StickyTileHoverTipVisible := false
global StickyDisplayMode := "Big"
global MiniStickyLayout := "Horizontal"
global BigStickyLayout := "Auto"
global StickyModesGui := ""
global StickyModesCtrls := ""
global BigStickyWindows := Map()
global BigStickyHwndKeys := Map()
global BigStickyLabels := Map()
global BigStickyLabelWindows := Map()   ; one capsule window per Big category bar / brush name
global BigStickyLiveZones := Map()      ; live zone window hwnd -> {key, gui, x, y, w, h} (Big pads, option Live zone)
global BigStickyZDirty := true          ; the layers (labels under pads) must be put in order again
global BigStickyDots := Map()
global BigStickyDragGuards := []
global BigStickyLabelGui := ""
global BigStickyCategoryLabelControls := Map()
global BigStickyBadgeWindows := Map()  ; Big: pad key -> its number / G badge window (ShowBadgeWindow)
global BigStickyBrushLabelControls := Map()
global MiniStickyOrdinals := Map()      ; Mini: Sticky key -> its number (set while the Mini row is built)
global MiniPadTags := Map()             ; Mini: square tags ("G" / Sticky number) on the pad corners
global StickyPaletteResults := Map()       ; key -> current result color, kept separate from saved origin
global StickyInfluenceColors := Map()       ; key -> persistent influence color
global StickyPaletteDotColors := Map()      ; key -> remembered dot color for this run
global PadLiveColors := Map()               ; key -> live color of the pad (Sticky or Global), saved as LiveColor
global StickyPaletteSelectionKey := ""      ; temporary active-color marker used by brush sync
global PadTargetZone := Map()           ; key -> "origin" | "result" | "influence" | "live": zone clicked last (Multi mix: where a color change made in Rebelle goes)
global PadLastClickKey := ""            ; pad and zone found by the last click lookup, taken by SelectStickyPaletteColor
global PadLastClickZone := ""
global StickyPaletteSelectionColor := ""

; ---- Influence (Alt + drag on the split Big pad): see "Influence" further down ----
global InfluenceActive := false         ; an influence gesture (Shift + drag) is running, on a Big pad or on the Mini pad
global InfluenceKey := ""               ; pad whose influence gesture is running
global InfluenceOrigin := ""
global InfluenceColor := ""             ; B, the influence color
global InfluenceMix := ""               ; the mixed color shown now
global InfluenceBase := ""              ; color the drag starts from (the current mix; Multi mix goes from it)
global InfluenceClickColor := ""
global InfluenceStartX := 0
global InfluenceMoved := false
global InfluenceLastRate := 2             ; impossible rate: forces the first update (rates are in -1..1)
global BigInfluenceDeadZone := 4        ; px of movement before the drag counts (a tap does nothing)
global BigInfluenceSpan := 1.2          ; drag length for 100 %, in pad widths
global BigInfluenceCurve := 1.7         ; > 1: finer control for the first values (1 = straight)

; The old Auto-save active sticky color option is obsolete: Stickies commit color only through Edit.
global StickyBackgroundMode := "White"
global StickyBackgroundHex := "FFFFFF"
global StickyAllowedCategories := Map()   ; categories that accept a NEW Sticky (normalized, see NormalizeStickyCategory)
global BigStickyCommandGui := ""
global BigStickyCommandSurface := ""        ; alpha surface of the SVG command strip ("" = PNG fallback)
global BigStickyCommandHwnd := 0
global BigStickyCommandAction := ""
global BigStickyHoverTipGui := ""
global BigStickyHoverTipLabel := ""
global BigStickyPositions := Map()
global BigStickyX := ""
global BigStickyY := ""
global BigStickyAnchorMon := ""
global BigStickySavedRelX := ""
global BigStickySavedRelY := ""
global BigStickyMoveActive := false
global BigStickyMoveStartX := 0
global BigStickyMoveStartY := 0
global BigStickyMoveOriginX := 0
global BigStickyMoveOriginY := 0
global BigStickyGestureKey := ""
global BigStickyGestureStartX := 0
global BigStickyGestureStartY := 0
global BigStickyGrabOffsetX := 0
global BigStickyGrabOffsetY := 0
global BigStickyGestureMoved := false
global BigStickyGestureRamped := false      ; the soft start of a pad drag is over (see TrackBigStickyGesture)
global BigStickyGesturePendingSelect := false
global BigStickyGestureColor := ""
global BigStickyGestureOnPad := false
global BigStickyLastModifiedKey := ""
global BigStickyLastModifier := ""
global BigStickyLastModifiedTick := 0
global BigStickyHoverKey := ""
global BigStickyHoverTipVisible := false
global BigStickyHoverAction := ""
global BigStickyHoverActionTipVisible := false
global BigStickyMsgTick := 0
global BigStickyPressTick := 0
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
global StickyPresetsDirty := false
global StickyIniWritten := Map()
global CachedBrushInfo := ""
global BrushReadFailed := false           ; the last periodic read of the current brush found none (tool without brush)

global LastCmdBrushKnown := ""            ; last "brush known" state the command strip was refreshed for
global CachedBrushHwnd := 0
global CachedBrushPanelHwnd := 0
global LastBrushCheck := 0
global LastBrushSearch := 0
global LastFavoriteGroupList := ""
global RecallDepth := 0
global RecallSerial := 0
global GlobalTileSelected := false
global SyncIdleSafetyMs := 3000   ; no physical input: SyncDotColor still reads at least this often
global PadColorSample := {key: "", hex: ""}   ; last Rebelle color seen for the pad in use (see ReadPadColorChange)
global FavoritesTargetGroup := "Sticky"

LoadStickyPresets()
LoadStickyAllowedCategories()
OnExit((*) => FlushStickyPresets())   ; write pending presets on exit/reload

; Initialize color dot
CreateDotGui(PureColor, AppliedColor)
OnMessage(0x0201, StickyTileMouseDown)
OnMessage(0x0202, StickyTileMouseUp)
OnMessage(0x0203, StickyTileMouseDoubleClick)
OnMessage(0x0200, StickyTileMouseMove)
InitializeTrayMenu()

; Timers
SetTimer Watchdog, 100
Watchdog()

; =====================================
; CLICK HANDLING
; =====================================
#HotIf WinActive("ahk_group " . NavWinExe) and !IsMouseOverStickyTile() and !IsMouseOverBigSticky()

~*LButton::
{
    global ActiveStickyKey

    if (ActiveStickyKey != "" && HasStickyOrigin(ActiveStickyKey)) {
        MouseGetPos &clickX, &clickY
        if (IsPointInPaintModesPanel(clickX, clickY))
            SetTimer ExitStickyAfterBrushCategoryClick, -350
    }
    ; Alt + click on the canvas is Rebelle's pipette, not a stroke: the targeted zone stays (it takes the picked color)
    if (LiveZoneEnabled && !GetKeyState("Alt", "P")) {
        MouseGetPos &touchX, &touchY
        SetTimer HandleCanvasTouch.Bind(touchX, touchY), -1     ; after the click: UIA reads do not delay it
    }
    StartColorDragTracking()
}

#HotIf

#HotIf WinActive("ahk_group " . NavWinExe)

~Space & b up::HandleStickyBrushShortcut()

#HotIf


NormalizeBrushName(name)
{
    return StrLower(Trim(RegExReplace(name, "\s+", " ")))
}

HandleStickyBrushShortcut()
{
    ; Space + B = add, immediately. Edit = the edit button, or Shift + click on the selected pad's number.
    RunStickyAction("stickyAdd")
}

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

; Single entry for every Sticky command (Mini strip, Big strip, Space+b): add / edit / delete.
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
    global StickyBrushInfo, FavoritesTargetGroup, ActiveStickyKey, GlobalTileSelected

    displayName := brush.name
    if (isUpdate && (stickyId = "" || !StickyBrushInfo.Has(stickyId))) {
        ShowOSD("No existing Sticky preset to modify.", 2500)
        return false
    }
    if (isUpdate) {
        color := GetStickyPaletteDotColor(stickyId)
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
    if (!isUpdate && ActiveStickyKey != "" && !GlobalTileSelected && StickyBrushInfo.Has(ActiveStickyKey)) {
        activeInfo := StickyBrushInfo[ActiveStickyKey]
        if (StrLower(activeInfo.category) = StrLower(brush.category)) {
            relatedId := ActiveStickyKey
            brush := {category: brush.category, name: activeInfo.name
                , key: activeInfo.HasOwnProp("brushKey") ? activeInfo.brushKey : brush.key
                , hwnd: brush.hwnd, nameSource: "sticky"}
        }
    }
    ; A new Sticky stores the brush identity for good: never build it from the Properties label,
    ; which Rebelle may truncate.
    if (!isUpdate && brush.HasOwnProp("nameSource") && brush.nameSource = "label") {
        ShowOSD("Brush name not accessible", 2500)
        return
    }

    note := ""
    if (relatedId != "" && StickyBrushInfo.Has(relatedId)) {
        oldInfo := StickyBrushInfo[relatedId]
        groupName := oldInfo.group
        fullName := oldInfo.fullName
        location := oldInfo.location
    } else {
        groupName := GetBrushGroupName(brush)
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
                ShowOSD("Sticky not saved: create the '" . FavoritesTargetGroup
                    . "' group in Favorites first.", 3500)
                return false
            } else {
                ShowOSD("Sticky not saved: the brush could not be confirmed in Favorites > "
                    . FavoritesTargetGroup . ".", 3500)
                return false
            }
        }
    }

    ; Adding the favorite usually selects its copy. Use its live brush identity when
    ; it can be confirmed, but do not let UIA's category/name reporting block saving.
    if (favoriteSelectionRequired && location = "FAVORITE" && fullName != "") {
        hwnd := GetNavWindowHwnd()
        selectedBrush := ""
        Loop 20 {
            candidate := GetCurrentBrushInfo(hwnd, false)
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

    if (!isUpdate) {                        ; an update shows no message
        ShowOSD("Sticky added: " . displayName . note, note = "" ? 1500 : 2000)
        ; When EnsureBrushInFavorites ran, Rebelle is already on the Favorites copy.
        ; Its own color is given: a new pad starts on its zones (influence first), not on live
        RecallStickyBrush(stickyId, GetNavWindowHwnd(), !favoriteSelectionRequired, color)
    }
    SetTimer RefreshStickySync, -1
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
    global StickyBrushInfo, LastObservedBrushKey, ActiveStickyKey
    global StickyPaletteSelectionKey, StickyPaletteSelectionColor
    global ActiveStickyByBrush
    global StickySequenceActive, ReturnGlobalColor, SpreadExitColor, GlobalTileSelected
    global StickyGlobalTileKey

    if (stickyId = "") {
        stickyId := FindActiveStickyForBrush(brush.key)
        if (stickyId = "")
            stickyId := CreateStickyId()
    }

    if (location = "" && StickyBrushInfo.Has(stickyId)) {
        old := StickyBrushInfo[stickyId]
        if (old.location != "") {
            fullName := old.fullName
            location := old.location
            groupName := old.group
        }
    }
    if (!StickySequenceActive) {
        ReturnGlobalColor := GetStickyPaletteDotColor(StickyGlobalTileKey)
        SpreadExitColor := ""
        StickySequenceActive := true
    }
    GlobalTileSelected := false
    SetStickyOriginColor(stickyId, color)       ; the key may not exist yet: ApplyPadEdit needs its origin
    ApplyPadEdit(stickyId, color)
    StickyBrushInfo[stickyId] := {
        brushKey: brush.key,
        category: brush.category,
        name: brush.name,
        group: groupName,
        fullName: fullName,
        location: location
    }
    SetStickyValues(stickyId, water, opacity)
    ActiveStickyKey := stickyId
    ClearLeftSticky()
    ActiveStickyByBrush[brush.key] := stickyId
    LastObservedBrushKey := brush.key
    SaveStickyPresets()
    RefreshStickyTileRow()
    return stickyId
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

; ---- Categories that accept a new Sticky ---------------------------------------------------------
; White list in the settings file ([StickyDisplay] AllowedCategories=Oil,ExpressOil,...). It is written
; with the default value when missing, so it can be edited there. Only the creation of a Sticky (Add)
; is concerned: existing Stickies stay usable whatever their category.
LoadStickyAllowedCategories()
{
    global StickyPresetsFile, StickyAllowedCategories
    static defaults := "Oil,ExpressOil,Watercolor,Ink,Pencil,Pastel,Marker,Airbrush"

    allowed := ""
    try allowed := Trim(IniRead(StickyPresetsFile, "StickyDisplay", "AllowedCategories", ""))
    if (allowed = "") {
        allowed := defaults
        try IniWrite(allowed, StickyPresetsFile, "StickyDisplay", "AllowedCategories")
    }
    list := Map()
    for item in StrSplit(allowed, ",") {
        key := NormalizeStickyCategory(item)
        if (key != "")
            list[key] := true
    }
    StickyAllowedCategories := list
}

; "AQUARELLE_PAINT_EXPRESS_OIL", "ExpressOil" and "Express Oil" all give "EXPRESSOIL".
NormalizeStickyCategory(category)
{
    category := Trim(category)
    if RegExMatch(category, "i)(?:^|_)PAINT_(.+)$", &match)
        category := match[1]
    return StrUpper(StrReplace(StrReplace(category, "_", ""), " ", ""))
}

; True when a new Sticky may be created for this brush (a recognized brush of an allowed category).
IsStickyCategoryAllowed(brush)
{
    global StickyAllowedCategories

    if (!IsObject(brush) || !brush.HasOwnProp("category"))
        return false
    return StickyAllowedCategories.Has(NormalizeStickyCategory(brush.category))
}

HandleStickyAction(action, brush, color)
{
    global GlobalTileSelected, StickyGlobalTileKey

    ; Edit promotes Global's active color; Delete has no Global target.
    if (GlobalTileSelected && action = "stickyEdit") {
        EditStickyTileColor(StickyGlobalTileKey)
        return
    }
    if (GlobalTileSelected && action = "stickyDelete") {
        DeleteGlobalTile(StickyGlobalTileKey)       ; same action as Ctrl + Alt + click on the Global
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

RefreshStickySync()
{
    global LastBrushCheck, LastDotSyncKey

    LastBrushCheck := 0
    LastDotSyncKey := ""
    SyncDotColor()
}

; =====================================
; GLOBALS (G1, G2...): stickys without brush
; =====================================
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

; Makes another Global the last one: the gestures now act on it
SetLastGlobal(key)
{
    global GlobalValues, LastGlobalKey

    if (!IsGlobalKey(key) || key = LastGlobalKey || !GlobalValues.Has(key))
        return false
    SetLastGlobalKey(key)
    return true
}

; The given Global becomes the last one (LastGlobalKey and its alias StickyGlobalTileKey)
SetLastGlobalKey(key)
{
    global LastGlobalKey, StickyGlobalTileKey

    LastGlobalKey := key, StickyGlobalTileKey := key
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

; Everything a pad keeps per key, erased when it is deleted (result, influence and its memory, target zone, dot,
; palette selection, left Sticky). Shared by the Sticky and Global deletions.
RemovePadKeyData(key)
{
    global StickyPaletteSelectionKey, StickyPaletteSelectionColor

    ClearPadResult(key)
    ClearPadInfluence(key)
    ResetPadTargetZone(key)
    ClearPadDotColor(key)
    if (StickyPaletteSelectionKey = key)
        StickyPaletteSelectionKey := "", StickyPaletteSelectionColor := ""
    ForgetLeftSticky(key)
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

IsLastGlobal(key)
{
    global LastGlobalKey

    return key = LastGlobalKey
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

; Letter + position of the last Global ("G1", "G2"...), for the Mini pad tag
GetLastGlobalLabel()
{
    global LastGlobalKey

    return "G" . GetGlobalOrdinal(LastGlobalKey)
}

; Adds a Global in the last place (its number follows from its position)
AddGlobalTile()
{
    global LastGlobalKey

    color := GetStickyPaletteDotColor(LastGlobalKey)    ; the dot color (influence if selected) starts the new Global
    key := CreateGlobalKey()
    SetLastGlobal(key)                      ; the new Global is selected at once, like a sticky just added
    SetPadOriginColor(key, color)
    if (!SelectGlobalSticky(color)) { ; failed: at least the row shows the new pad
        SaveStickyPresets()
        RefreshStickyTileRow()
    }
    SetTimer RefreshStickySync, -1
    return key
}

; Deletes a Global: the next ones are renumbered by position. The last remaining Global cannot be deleted.
DeleteGlobalTile(key, showMessage := true)
{
    global GlobalKeys, GlobalValues, LastGlobalKey

    position := GetGlobalOrdinal(key)
    if (!position)
        return false
    if (GlobalKeys.Length <= 1) {
        ShowOSD("At least one Global is required.", 2000)
        return false
    }
    wasLast := (key = LastGlobalKey)
    GlobalKeys.RemoveAt(position)
    if (GlobalValues.Has(key))
        GlobalValues.Delete(key)
    RemovePadKeyData(key)
    if (wasLast) {
        ; the previous Global (the next one if the first was deleted) becomes the last one, not selected
        SetLastGlobalKey(GlobalKeys[Max(position - 1, 1)])
    }
    RefreshStickyTileRow()
    SaveStickyPresets()
    if (showMessage)
        ShowOSD("Global removed.", 2000)
    SetTimer RefreshStickySync, -1
    return true
}

LoadOneGlobal(section, key)
{
    global GlobalValues

    saved := ReadPadSection(section, "808080")
    if (saved.result != "")
        SetPadResult(key, saved.result)
    if (saved.influence != "")
        SetPadInfluence(key, saved.influence)
    if (saved.dot != "")
        SetPadDotColor(key, saved.dot)
    if (saved.live != "")
        SetPadLiveColor(key, saved.live)
    GlobalValues[key] := {color: saved.origin, water: saved.water, opacity: saved.opacity}
}

; [GlobalList] Count / Last and sections Global1..N. An older file has one [Global] section: it becomes G1.
LoadGlobalPresets()
{
    global StickyPresetsFile, GlobalKeys, GlobalValues, LastGlobalKey, StickyGlobalTileKey, NextGlobalId
    global GlobalLegacyPending

    GlobalKeys := [], GlobalValues := Map()
    count := 0
    try count := Max(0, Integer(IniRead(StickyPresetsFile, "GlobalList", "Count", 0)))
    if (count = 0) {
        GlobalKeys.Push("GLOBAL-1")
        LoadOneGlobal("Global", "GLOBAL-1")
        GlobalLegacyPending := FileExist(StickyPresetsFile) ? true : false
    } else {
        Loop count {
            key := ""
            try key := IniRead(StickyPresetsFile, "Global" . A_Index, "Key", "")
            if (!RegExMatch(key, "^GLOBAL-(\d+)$", &idMatch) || IsGlobalKey(key))
                continue
            GlobalKeys.Push(key)
            LoadOneGlobal("Global" . A_Index, key)
            NextGlobalId := Max(NextGlobalId, Integer(idMatch[1]) + 1)
        }
        if (GlobalKeys.Length = 0) {
            GlobalKeys.Push("GLOBAL-1")
            LoadOneGlobal("Global", "GLOBAL-1")
        }
    }
    last := ""
    try last := IniRead(StickyPresetsFile, "GlobalList", "Last", "")
    LastGlobalKey := IsGlobalKey(last) ? last : GlobalKeys[1]
    StickyGlobalTileKey := LastGlobalKey
}

SaveGlobalPresets()
{
    global StickyPresetsFile, GlobalKeys, GlobalValues, LastGlobalKey, GlobalLegacyPending

    oldCount := 0
    try oldCount := Max(0, Integer(IniRead(StickyPresetsFile, "GlobalList", "Count", 0)))
    for i, key in GlobalKeys {
        section := "Global" . i
        values := GlobalValues[key]
        IniWriteChanged(key, StickyPresetsFile, section, "Key")
        WritePadSection(section, {origin: values.color, result: GetPadResult(key)
            , influence: GetPadInfluence(key)
            , dot: HasPadDotColor(key) ? GetPadDotColor(key)
                : (key = LastGlobalKey ? GetStickyPaletteDotColor(key) : values.color)
            , live: GetPadLiveColor(key)
            , water: values.water, opacity: values.opacity})
    }
    IniWriteChanged(GlobalKeys.Length, StickyPresetsFile, "GlobalList", "Count")
    IniWriteChanged(LastGlobalKey, StickyPresetsFile, "GlobalList", "Last")
    Loop Max(0, oldCount - GlobalKeys.Length) {
        IniDelete(StickyPresetsFile, "Global" . (GlobalKeys.Length + A_Index))
        ForgetStickyIniSection("Global" . (GlobalKeys.Length + A_Index))
    }
    if (GlobalLegacyPending) {              ; the older [Global] section is now G1 (Global1)
        GlobalLegacyPending := false
        IniDelete(StickyPresetsFile, "Global")
        ForgetStickyIniSection("Global")
    }
}

LoadStickyPresets()
{
    global BannerOnColorPanel, BannerOnMixingPalette, BannerOnWaterOpacityPad, LiveZoneEnabled
    global StickyPresetsFile, StickyBrushInfo
    global StickyGlobalTileKey
    global StickyTileSavedRelX, StickyTileSavedRelY
    global ActiveStickyByBrush, NextStickyId
    global StickyDisplayMode, MiniStickyLayout, BigStickyLayout, BigStickySavedRelX, BigStickySavedRelY
	global StickyBackgroundMode, StickyBackgroundHex
    global StickyOrphanCount

    try StickyOrphanCount := Max(0, Integer(IniRead(StickyPresetsFile, "StickyCleanup", "OrphanCount", "0")))
    try {
        mode := IniRead(StickyPresetsFile, "StickyDisplay", "Mode", "Big")
        StickyDisplayMode := (mode = "Big") ? "Big" : "Mini"
        layout := IniRead(StickyPresetsFile, "StickyDisplay", "MiniLayout", "Auto")
        MiniStickyLayout := (layout = "Vertical") ? "Vertical" : "Horizontal"
        layout := IniRead(StickyPresetsFile, "StickyDisplay", "BigLayout", "Auto")
        BigStickyLayout := (layout = "Horizontal" || layout = "Vertical") ? layout : "Auto"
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

    LoadGlobalPresets()

    count := 0
    try {
        count := Max(0, Integer(IniRead(StickyPresetsFile, "StickyPresets", "Count", 0)))
    } catch {
        return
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

        SetStickyOriginColor(key, saved.origin)
        if (saved.result != "")
            SetPadResult(key, saved.result)
        if (saved.influence != "")
            SetPadInfluence(key, saved.influence)
        if (saved.live != "")
            SetPadLiveColor(key, saved.live)
        StickyBrushInfo[key] := {brushKey: brushKey, category: category, name: name, group: groupName
            , fullName: fullName, location: location}
        SetStickyValues(key, saved.water, saved.opacity)
        if (!ActiveStickyByBrush.Has(brushKey))
            ActiveStickyByBrush[brushKey] := key
        if (active = "1")
            ActiveStickyByBrush[brushKey] := key
        if (RegExMatch(key, "i)^STICKY-(\d+)$", &idMatch))
            NextStickyId := Max(NextStickyId, Integer(idMatch[1]) + 1)
    }
}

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

SaveStickyPresetsNow()
{
    global StickyIniWritten
    global BannerOnColorPanel, BannerOnMixingPalette, BannerOnWaterOpacityPad
    global StickyPresetsFile, StickyBrushInfo
    global StickyGlobalTileKey
    global StickyTileX, StickyTileY, StickyTileAnchorMon
    global ActiveStickyByBrush
    global StickyDisplayMode, MiniStickyLayout, BigStickyLayout, BigStickyX, BigStickyY
    global BigStickyAnchorMon, UiScalePercent
	global StickyBackgroundMode, StickyBackgroundHex
    global StickyOrphanCount

    try {
        if (!FileExist(StickyPresetsFile))
            StickyIniWritten := Map()       ; file gone: everything must be written again
        oldCount := Max(0, Integer(IniRead(StickyPresetsFile, "StickyPresets", "Count", 0)))
        index := 0
        for key in GetStickyKeys() {
            color := GetStickyOriginColor(key)
            index += 1
            section := "Sticky" . index
            info := StickyBrushInfo[key]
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
            IniWriteChanged(ActiveStickyByBrush.Has(brushKey)
                && ActiveStickyByBrush[brushKey] = key ? "1" : "0"
                , StickyPresetsFile, section, "Active")
        }
        IniWriteChanged(index, StickyPresetsFile, "StickyPresets", "Count")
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

    A_TrayMenu.Add("Sticky modes...", (*) => ShowStickyModesGui())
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

; A press in Rebelle (option "Live zone" on): on the canvas, the pad in use targets its live zone again and
; live takes the color being painted (rule: PadCanvasTouch). The pad in use: the Sticky of the current brush,
; else (anodyne brush) the marked Global.
HandleCanvasTouch(x, y)
{
    global LiveZoneEnabled, CachedBrushInfo, StickyGlobalTileKey

    if (!LiveZoneEnabled || !IsPointOnRebelleCanvas(x, y))
        return
    key := GetPadInUse(CachedBrushInfo)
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
    SaveStickyPresets()
    RefreshStickyTileRow()                  ; the Mini layout makes room for the live zones (or gives it back)
    ShowMiniPadLiveZones()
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
    RefreshStickyTileRow()
}

SetStickyLayout(mode, layout, *)
{
    global MiniStickyLayout, BigStickyLayout

    if (mode = "Big")
        BigStickyLayout := (layout = "Horizontal" || layout = "Vertical") ? layout : "Auto"
    else
        MiniStickyLayout := (layout = "Vertical") ? "Vertical" : "Horizontal"
    RefreshStickyModesGui()
    SaveStickyPresets()
    RefreshStickyTileRow()
}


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

    layouts := ["Horizontal", "Vertical", "Automatic"]      ; Big
    miniLayouts := ["Horizontal", "Vertical"]
    g := Gui("+AlwaysOnTop +ToolWindow", "Sticky modes")
    g.SetFont("s9")

    ; ---- Mini Sticky ----
    g.Add("GroupBox", "x10 y8 w240 h78", "Mini Sticky")
    rMini := g.Add("Radio", "x24 y30 w210", "Use Mini Sticky")
    g.Add("Text", "x24 y60 w60", "Layout")
    ddMini := g.Add("DropDownList", "x90 y56 w140", miniLayouts)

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

    rMini.OnEvent("Click", (*) => SetStickyDisplayMode("Mini"))
    rBig.OnEvent("Click", (*) => SetStickyDisplayMode("Big"))
    ddMini.OnEvent("Change", (ctrl, *) => SetStickyLayout("Mini", ctrl.Text))
    ddBig.OnEvent("Change", (ctrl, *) => SetStickyLayout("Big", ctrl.Text))
    ddBg.OnEvent("Change", (ctrl, *) => SetStickyBackground(ctrl.Text))
    edHex.OnEvent("Change", OnStickyBackgroundHexChange)
    ddScale.OnEvent("Change", OnUiScaleChange)
    g.OnEvent("Close", CloseStickyModesGui)
    g.OnEvent("Escape", CloseStickyModesGui)

    StickyModesGui := g
    StickyModesCtrls := {mini: rMini, big: rBig, ddMini: ddMini, ddBig: ddBig
        , ddBg: ddBg, edHex: edHex, ddScale: ddScale}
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
	global StickyBackgroundMode, StickyBackgroundHex, UiScalePercent

    if (!IsObject(StickyModesGui) || !IsObject(StickyModesCtrls))
        return
    try {
        c := StickyModesCtrls
        c.mini.Value := (StickyDisplayMode = "Big") ? 0 : 1
        c.big.Value := (StickyDisplayMode = "Big") ? 1 : 0
        c.ddMini.Choose(MiniStickyLayout)
        c.ddBig.Choose(BigStickyLayout = "Auto" ? "Automatic" : BigStickyLayout)
        c.ddScale.Choose(UiScalePercent . " %")
		c.ddBg.Choose(StickyBackgroundMode)
        if (c.edHex.Value != StickyBackgroundHex)
            c.edHex.Value := StickyBackgroundHex
			c.edHex.Enabled := (StickyBackgroundMode = "Hex")
    }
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


RecallStickyBrush(key, hwnd, forceBrushSelect := false, colorOverride := "")
{
    global StickyBrushInfo, ActiveStickyKey
    global StickySequenceActive, ReturnGlobalColor, ActiveStickyByBrush
    global LastObservedBrushKey, CachedBrushPanelHwnd, SyncAwaitingGesture
    global SpreadExitColor, StickyPaletteSelectionKey, StickyPaletteSelectionColor
    global MiniPadTintColor
    global RecallDepth, RecallSerial, GlobalTileSelected, StickyDisplayMode, BrushListLastSource, LastRecallTick
    global StickyGlobalTileKey, LiveZoneEnabled

    if (!StickyBrushInfo.Has(key)) {
        ShowOSD("Sticky brush details are unavailable.", 2500)
        return
    }

    info := StickyBrushInfo[key]
    brushKey := info.HasOwnProp("brushKey") ? info.brushKey : key
    stage := "activating Rebelle"
    RecallDepth += 1
    RecallSerial += 1
    try {
        if (!hwnd || !WinExist("ahk_id " . hwnd))
            hwnd := GetNavWindowHwnd()
        if (!hwnd)
            throw Error("Rebelle window was not found.")
        activateHwnd := (CachedBrushPanelHwnd && WinExist("ahk_id " . CachedBrushPanelHwnd))
            ? CachedBrushPanelHwnd : hwnd
        if (!WinActive("ahk_id " . activateHwnd)) {
            WinActivate("ahk_id " . activateHwnd)
            if (!WinWaitActive("ahk_id " . activateHwnd, , 2))
                throw Error("Rebelle did not become active.")
        }

        ; A change made in Rebelle just before this click (the sync may not have seen it yet) goes to the
        ; Global of the anodyne brush first
        if (StickyDisplayMode = "Mini" && IsObject(CachedBrushInfo)
            && GetStickyModeKey(CachedBrushInfo) = "") {
            currentHex := ""
            if (TryReadCurrentHex(&currentHex)
                && SyncPadColorFromRebelle(CachedBrushInfo, currentHex)) {
                RefreshStickyTileRow()
                SaveStickyPresets()
            }
        }
        GlobalTileSelected := false

        ; forceBrushSelect: right after adding a Sticky to a brush that already had one, the
        ; brush selected in Rebelle is still the category's copy, not the Favorites > Sticky one.
        alreadySelectedStickyBrush := !forceBrushSelect && IsObject(CachedBrushInfo)
            && CachedBrushInfo.key = brushKey
            && GetStickyModeKey(CachedBrushInfo) != ""
        if (!alreadySelectedStickyBrush) {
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
        applyColor := colorOverride != "" ? NormalizeStickyHexColor(colorOverride)
            : (HasPadResult(key) ? GetPadResult(key) : GetStickyOriginColor(key))
        ; Live zone on: back on a Sticky, Rebelle gets its live (the last color used) and live is the target
        liveClick := (LiveZoneEnabled && colorOverride = "") ? PadClickZone(GetPadState(key), "live") : ""
        if (IsObject(liveClick))
            applyColor := liveClick.color
        if (!ApplyStickyColor({category: info.category, name: info.name}, applyColor))
            return
        if (IsObject(liveClick))
            SetPadTargetZone(key, liveClick.zone)
        if (colorOverride != "" || !HasPadDotColor(key)
            || !IsStickyPaletteDotColor(key, GetPadDotColor(key)))
            RememberStickyPaletteDotColor(key, applyColor)
        StickyPaletteSelectionKey := key
        StickyPaletteSelectionColor := applyColor
        if (!StickySequenceActive) {
            ReturnGlobalColor := GetStickyPaletteDotColor(StickyGlobalTileKey)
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

        panelHwnd := (CachedBrushPanelHwnd && WinExist("ahk_id " . CachedBrushPanelHwnd))
            ? CachedBrushPanelHwnd : hwnd
        Critical "On"
        ActiveStickyKey := key
        ClearLeftSticky()
        BrushListLastSource := "favorite"
        LastRecallTick := A_TickCount
        SetMiniPadSource(key)
        MiniPadTintColor := GetStickyPaletteDotColor(key)
        ActiveStickyByBrush[brushKey] := key
        SyncAwaitingGesture := false
        CacheCurrentBrush({category: info.category, name: info.name, key: brushKey, hwnd: panelHwnd
            , nameSource: "favorite"}, hwnd, true)
        LastObservedBrushKey := brushKey
        Critical "Off"
        SaveStickyPresets()

        ; The brush is applied: the palette/pad refresh no longer holds up the recall.
        SetTimer RefreshStickyTileRow, -1
    } catch as err {
        ShowOSD(stage . ": " . err.Message, 3500)
    } finally {
        RecallDepth := Max(0, RecallDepth - 1)
        RecallSerial += 1
        SetTimer RefreshStickySyncLight, -1
    }
}

RefreshStickySyncLight()
{
    global LastDotSyncKey

    LastDotSyncKey := ""
    SyncDotColor()
}

; =====================================
; UIA CACHE FOR BRUSH RECALL
; =====================================
SafeMapDelete(m, key)
{
    if (m.Has(key))
        m.Delete(key)
}

; Modifier keys and display mode of a press, for PadPressAction (PadGesture.ahk)
PadPressKeys(surface, double := false)
{
    global StickyDisplayMode
    return {surface: surface, double: double, mode: StickyDisplayMode
        , alt: GetKeyState("Alt", "P"), ctrl: GetKeyState("Ctrl", "P"), shift: GetKeyState("Shift", "P")}
}

; double = second click of a double click (StickyTileMouseDoubleClick)
StickyTileMouseDown(wParam, lParam, msg, hwnd, double := false)
{
    global StickyTileControls, StickyTileMouseKey, StickyTilePendingAction
    global StickyTileLastModifiedKey, StickyTileLastModifier, StickyTileLastModifiedTick
    global StickyLabelControls
    global BigStickyHwndKeys, BigStickyLabels
    global StickyDisplayMode, StickyGlobalTileKey
    global MiniTilePadGesture, MiniTilePadGestureSerial

    liveKey := GetLiveZoneKey(hwnd)
    if (liveKey = "" && (BigStickyHwndKeys.Has(hwnd) || BigStickyLabels.Has(hwnd) || IsCommandStripWindow(hwnd)))
        return BigStickyMouseDown(hwnd, lParam, double) = "none" ? "" : 0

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

    switch action {
        case "none":
            return (surface = "live") ? 0 : ""
        case "livePipette":
            ; the live color goes to the targeted zone of the selected pad
            StartPipette(PadClickZone(GetPadState(liveKey), "live").color)
            return 0
        case "liveSelect":
            SetTimer (*) => SelectPadLiveZone(liveKey), -1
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
                StartPipette(GetStickySourceColor(key))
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
    }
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
        if (IsObject(MiniTilePadGesture) && MiniTilePadGesture.token = gesture.token)
            MiniTilePadGesture := ""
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

ActivateMiniTilePadGesture(gesture)
{
    global StickyDisplayMode, MiniPadVisible, MiniPadSourceKey, ActiveStickyKey
    global MiniTilePadGesture, StickyTileMouseKey, StickyTilePendingAction
    global BigStickyGestureKey, BigStickyGesturePendingSelect, BigStickyGestureMoved, BigStickyGestureOnPad
    global BigStickyGestureStartX, BigStickyGestureStartY, BigStickyGrabOffsetX, BigStickyGrabOffsetY
    global BigStickyGestureColor, BigShiftActive, BigStickyGestureRamped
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
        gesture.previousSourceKey := MiniPadSourceKey
        if (isGlobal) {
            ; The Global pad shows the pressed Global (its values are the live ones); it is selected on release.
            gesture.previousGlobalKey := LastGlobalKey
            gesture.previousGlobalSelected := GlobalTileSelected
            if (!IsGlobalSelected(key)) {
                SetLastGlobal(key)
                GlobalTileSelected := false
            }
        } else
            SetMiniPadSource(key)
        RefreshStickyTileRow()
        if (!MiniPadVisible || (isGlobal ? !MiniGlobalPadVisible : MiniPadSourceKey != key)) {
            CancelMiniTilePadGesturePreview(gesture, "Mini pad is not ready for this tile.")
            return
        }
        if (!isGlobal)
            MoveDotToPad(true)
        if (gesture.released || !IsPhysicalLButtonDown()) {
            ; released before the pad was ready: a plain tile click
            MiniTilePadGesture := ""
            targetHwnd := gesture.targetHwnd
            SetTimer (*) => (isGlobal ? SelectGlobalTile(key) : RecallStickyBrush(key, targetHwnd)), -1
            return
        }
        dot := GetBigPadDot(key)
        if (!IsObject(dot)) {
            CancelMiniTilePadGesturePreview(gesture, "Mini pad is not ready for this tile.")
            return
        }
        ; The press now belongs to the Big pad gesture: same engine as a drag started on the pad dot. The grab
        ; offset keeps the dot where it is (the drag is relative to the press point on the tile); an inactive
        ; Sticky keeps the dragged values, then is selected on release (the recall writes them into the brush).
        StickyTileMouseKey := "", StickyTilePendingAction := ""
        BigStickyGestureKey := key
        BigStickyGesturePendingSelect := (isGlobal ? !IsGlobalSelected(key) : key != ActiveStickyKey) ? "selectdrag" : false
        BigStickyGestureMoved := false, BigStickyGestureRamped := false
        BigStickyGestureOnPad := false
        BigStickyGestureStartX := gesture.startX, BigStickyGestureStartY := gesture.startY
        BigStickyGrabOffsetX := gesture.startX - dot.centerX
        BigStickyGrabOffsetY := gesture.startY - dot.centerY
        BigStickyGestureColor := GetStickyPaletteDotColor(key)
        BigShiftActive := false
        MiniTilePadGesture := ""
        SetTimer HideXYColorSquare, 0
        ShowBigStickyDragGuard(key)
        SetTimer TrackBigStickyGesture, 15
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
    HideBigStickyDragGuard()
    HideXYColorSquare()
    if (gesture.HasOwnProp("previousSourceKey")) {
        SetMiniPadSource(gesture.previousSourceKey)
        if (gesture.HasOwnProp("previousGlobalKey")) {      ; a Global tile was pressed: the previous Global comes back
            SetLastGlobal(gesture.previousGlobalKey)
            GlobalTileSelected := gesture.previousGlobalSelected
        }
        if (StickyDisplayMode = "Mini")
            RefreshStickyTileRow()
        MoveDotToPad(true)
    }
    if (IsObject(MiniTilePadGesture) && MiniTilePadGesture.token = gesture.token)
        MiniTilePadGesture := ""
    if (message != "")
        ShowOSD(message, 3000)
}

StickyTileMouseDoubleClick(wParam, lParam, msg, hwnd)
{
    global StickyTileControls, BigStickyHwndKeys, BigStickyLabels

    ; Windows sends a fast second click as a double click: PadPressAction decides (Big: only with a
    ; modifier; a tile: like a normal press, which keeps the pad gesture and its drag guard working).
    if (!BigStickyHwndKeys.Has(hwnd) && !BigStickyLabels.Has(hwnd) && !StickyTileControls.Has(hwnd))
        return
    return StickyTileMouseDown(wParam, lParam, msg, hwnd, true)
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

StickyTileMouseMove(wParam, lParam, msg, hwnd)
{
    global StickyTileControls, StickyTileHoverKey, StickyTileHoverTipVisible
    global BigStickyHwndKeys, BigStickyLabels

    if (BigStickyHwndKeys.Has(hwnd) || BigStickyLabels.Has(hwnd) || IsCommandStripWindow(hwnd)) {
        BigStickyMouseMove(hwnd)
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
}

; =====================================
; COMMAND STRIP (+ / edit / - / spread image), Big and Mini
; Both modes use the same strip image and the same tooltip (BigStickyHover* functions).
; =====================================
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

ShowStickyTileHoverTip()
{
    global StickyTileHoverKey, StickyTileHoverTipVisible
    global StickyBrushInfo, StickyGlobalTileKey, StickyTilePositions

    key := StickyTileHoverKey
    if (key = "" || !StickyTilePositions.Has(key))
        return

    if (IsGlobalKey(key)) {
        tipText := "Global color"
    } else if (StickyBrushInfo.Has(key)) {
        info := StickyBrushInfo[key]
        ; full brush name as it is in Favorites (the short label can be cut)
        tipText := (info.fullName != "") ? info.fullName : info.name
    } else {
        return
    }

    ToolTip(tipText)
    StickyTileHoverTipVisible := true
}

TrackStickyTileHover()
{
    global StickyTileControls, StickyTileHoverKey, StickyTileHoverTipVisible

    MouseGetPos(, , , &controlHwnd, 2)
    key := GetStickyHoverKeyFromControl(controlHwnd)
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

StickyTileMouseUp(wParam, lParam, msg, hwnd)
{
    global StickyTileMouseKey, StickyTilePendingAction, StickyTileMoveActive
    global StickyGlobalTileKey
    global BigStickyGestureKey, BigStickyMoveActive, BigStickyCommandAction
    global MiniTilePadGesture

    if (BigStickyGestureKey != "" || BigStickyMoveActive || BigStickyCommandAction != "")
        return BigStickyMouseUp()

    if (StickyTileMouseKey = "")
        return

    key := StickyTileMouseKey
    action := StickyTilePendingAction
    if (IsObject(MiniTilePadGesture) && MiniTilePadGesture.key = key) {
        MiniTilePadGesture.released := true
        if (MiniTilePadGesture.phase = "pending") {         ; a tap: no drag started
            MiniTilePadGesture := ""
            SetTimer TrackMiniTilePadGesture, 0
        }
    }
    StickyTileMouseKey := ""
    StickyTilePendingAction := ""
    DllCall("ReleaseCapture")

    if (StickyTileMoveActive) {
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
    if (action = "edit") {
        EditStickyTileColor(key)
        return 0
    }
    if (action = "update") {
        UpdateSelectedStickyFromCurrent(key)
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

; A Global tile is clicked: it becomes the last Global and is selected (its color goes into Rebelle)
SelectGlobalTile(key)
{
    global LiveZoneEnabled

    SetLastGlobal(key)
    if (!LiveZoneEnabled) {
        SelectGlobalSticky(GetStickyPaletteDotColor(key))
        return
    }
    ; Live zone on (same rule as a Sticky, RecallStickyBrush): Rebelle gets the live and live is the target
    liveClick := PadClickZone(GetPadState(key), "live")
    if (SelectGlobalSticky(liveClick.color))
        SetPadTargetZone(key, liveClick.zone)
}

SelectGlobalSticky(color := "")
{
    global StickySequenceActive, ReturnGlobalColor, ActiveStickyKey
    global CachedBrushInfo, LastObservedBrushKey, SpreadExitColor
    global GlobalTileSelected, StickyGlobalTileKey
    global StickyPaletteSelectionKey, StickyPaletteSelectionColor, GlobalColorBase
    global RecallDepth, RecallSerial

    if (color = "")
        color := GetStickyPaletteDotColor(StickyGlobalTileKey)
    ; The color is written into Rebelle, then the selection state changes. A sync running in between
    ; would read the Global color as an edit (of the Sticky left, or of Global's right half): it is
    ; held back until the state is consistent, and any read it already started is dropped.
    RecallDepth += 1
    try {
        if !ApplyGlobalColor(color)
            return false
        RememberStickyPaletteDotColor(StickyGlobalTileKey, color)
        SaveStickyPresets()
        GlobalColorBase := ""
        StickyPaletteSelectionKey := "", StickyPaletteSelectionColor := ""
        GlobalTileSelected := true      ; explicit: edits now go to the global values
        StickySequenceActive := false
        ReturnGlobalColor := ""
        SpreadExitColor := ""
        ActiveStickyKey := ""
        ClearLeftSticky()
        if IsObject(CachedBrushInfo)
            LastObservedBrushKey := CachedBrushInfo.key
    } finally {
        RecallDepth := Max(0, RecallDepth - 1)
        RecallSerial += 1
    }
    RefreshStickyTileRow()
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
    color := GetStickyPaletteDotColor(key)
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
    RefreshStickyTileRow()
    UpdateBigStickyColor(key, color)        ; repaint pad + dot (Big or Mini)
    SetTimer RefreshStickySync, -1          ; Mini pad cache (as SaveStickyBrushAction does)
 }

UpdateSelectedStickyFromCurrent(key)
{
    global StickyGlobalTileKey, GlobalTileSelected, ActiveStickyKey
    global StickyBrushInfo
    global StickyPaletteSelectionKey, StickyPaletteSelectionColor

    if (key = StickyGlobalTileKey) {
        if (GlobalTileSelected)
            EditStickyTileColor(key)
        return
    }
    if (key != ActiveStickyKey || !HasStickyOrigin(key)
        || !StickyBrushInfo.Has(key) || !HasStickyValues(key))
        return

    if (!TryReadCurrentHex(&color)) {
        ShowOSD("Cannot read Rebelle's current HEX color.", 3000)
        return
    }
    water := ReadWater()
    opacity := ReadOpacity()

    SetStickyOriginColor(key, color)
    ApplyPadEdit(key, color)
    SetStickyValues(key, water, opacity)

    SaveStickyPresets()
    RefreshStickyTileRow()
}

BeginStickyTileMove()
{
    global StickyTileMoveActive, StickyTileMoveStartX, StickyTileMoveStartY
    global StickyTileMoveOriginX, StickyTileMoveOriginY, StickyTileX, StickyTileY

    MouseGetPos &StickyTileMoveStartX, &StickyTileMoveStartY
    StickyTileMoveOriginX := StickyTileX
    StickyTileMoveOriginY := StickyTileY
    StickyTileMoveActive := true
    SetTimer TrackStickyTileMove, 20
}

TrackStickyTileMove()
{
    global StickyTileMoveActive, StickyTileMoveStartX, StickyTileMoveStartY
    global StickyTileMoveOriginX, StickyTileMoveOriginY, StickyTileX, StickyTileY

    if (!StickyTileMoveActive)
        return
    if (!GetKeyState("LButton") && !GetKeyState("LButton", "P")) {
        FinishStickyTileMove()
        return
    }

    MouseGetPos &x, &y
    StickyTileX := StickyTileMoveOriginX + x - StickyTileMoveStartX
    StickyTileY := StickyTileMoveOriginY + y - StickyTileMoveStartY
    RefreshStickyTileRow()
}

FinishStickyTileMove()
{
    global StickyTileMoveActive

    if (!StickyTileMoveActive)
        return
    StickyTileMoveActive := false
    SetTimer TrackStickyTileMove, 0
    SaveStickyPresets()
}
; Ctrl + Alt + click: removes the pad locally. Deleting the last pad of a brush leaves that brush
; in Favorites > Sticky, so it is counted; every StickyOrphanReminderStep of them, remind the user.
DeleteStickyPadLocal(key)
{
    global StickyBrushInfo, StickyOrphanCount, StickyOrphanReminderStep

    isLastPad := false
    if (StickyBrushInfo.Has(key)) {
        info := StickyBrushInfo[key]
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
        CleanStickyFavoritesCore()
    } finally {
        busy := false
        RecallDepth := Max(0, RecallDepth - 1)
        RecallSerial += 1
        SetTimer RefreshStickySyncLight, -1
    }
}

CleanStickyFavoritesCore(isRetry := false)
{
    global StickyBrushInfo, FavoritesTargetGroup, StickyGroupHeaderCache

    ; Brush names still used by a pad.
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

    mainHwnd := GetMainNavWindowHwnd()
    if (!mainHwnd) {
        ShowOSD("Cannot find Rebelle's main window.", 3000)
        return
    }
    WinActivate("ahk_id " . mainHwnd)
    if (!WinWaitActive("ahk_id " . mainHwnd, , 2)) {
        ShowOSD("Rebelle could not be activated.", 3000)
        return
    }

    ShowOSD("Looking for orphan brushes...", 3000)
    try {
        EnsureFavoriteStickyGroupOpen(&header)
    } catch as err {
        ShowOSD(err.Message, 3500)
        return
    }
    StickyGroupHeaderCache := header
    if (!IsFavoriteStickyHeaderValid(header)) {
        ShowOSD("Could not check Favorites > " . FavoritesTargetGroup . ".", 3500)
        return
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
        return
    }
    if (!orphans.Length) {
        ResetStickyOrphanCount(0)
        ShowOSD("No orphan brush in Favorites > " . FavoritesTargetGroup . ".", 2500)
        return
    }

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
        return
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
                CleanStickyFavoritesCore(true)
                return
            }
            focusInfo := ""
            try {
                f := UIA.GetFocusedElement()
                focusInfo := " | focus: " . f.AutomationId . " / " . f.Type
            }
            ShowOSD("Not deleted (" . why . ")" . focusInfo . ".", 5000)
            return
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

    Send "^{Backspace}"
    Sleep 120
    confirmationHwnd := WaitForRebelleConfirmation(mainHwnd, expectedNames, 3000)
    if (!confirmationHwnd) {
        ShowOSD("Rebelle's deletion confirmation was not detected; nothing was deleted.", 3500)
        return
    }
    if (!WinWaitClose("ahk_id " . confirmationHwnd, , 60)) {
        ShowOSD("Deletion was not confirmed.", 3500)
        return
    }

    ; The confirmation modal swallowed the key-up events of "^{Backspace}"
    ; above, so Rebelle/Qt keeps a stale chord: pressing Ctrl alone later
    ; reformed Ctrl+Backspace and reopened the deletion dialog. Any key
    ; event resynchronizes Qt, so purge the stuck keys, then send one
    ; complete press/release of an inert key (F24 is unused here) to force
    ; that resync while the focus is back in Rebelle's main window.
    if (WinActive("ahk_id " . mainHwnd)) {
        Send "{Backspace up}"
        Sleep 10
        Send "{Ctrl up}"
        Sleep 10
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
    ResetStickyOrphanCount(orphans.Length - removed)
    ShowOSD(removed . " orphan brush(es) removed from Favorites > " . FavoritesTargetGroup . ".", 3000)
}

ResetStickyOrphanCount(remaining)
{
    global StickyOrphanCount

    StickyOrphanCount := Max(0, remaining)
    SaveStickyPresets()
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

DeleteStickyTile(key, showMessage := true)
{
    global StickyBrushInfo
    global StickyPaletteSelectionKey, StickyPaletteSelectionColor
    global ActiveStickyKey, ActiveStickyByBrush
    global StickySequenceActive, ReturnGlobalColor, SpreadExitColor

    if (!HasStickyOrigin(key))
        return
    info := StickyBrushInfo.Has(key) ? StickyBrushInfo[key] : ""
    brushKey := IsObject(info) && info.HasOwnProp("brushKey") ? info.brushKey : key
    DeleteStickyOrigin(key)
    if (StickyBrushInfo.Has(key))
        StickyBrushInfo.Delete(key)
    DeleteStickyValues(key)
    RemovePadKeyData(key)
    wasActive := ActiveStickyKey = key
    if (wasActive) {
        ActiveStickyKey := ""
        StickySequenceActive := false
        ReturnGlobalColor := ""
        SpreadExitColor := ""
    }
    remaining := FindStickyIdsForBrush(brushKey)
    if (remaining.Length) {
        if (!ActiveStickyByBrush.Has(brushKey)
            || !HasStickyOrigin(ActiveStickyByBrush[brushKey]))
            ActiveStickyByBrush[brushKey] := remaining[1]
    } else {
        if (ActiveStickyByBrush.Has(brushKey))
            ActiveStickyByBrush.Delete(brushKey)
    }
    if (wasActive) {
        RefreshStickyTileRow()
    }
    SaveStickyPresets()
    if (showMessage) {
        if IsObject(info)
            ShowOSD("Sticky removed: " . info.category . " / " . info.name, 2500)
        else
            ShowOSD("Sticky removed.", 2000)
    }
    SetTimer RefreshStickySync, -1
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

; State of a Global badge: selected, last one (not selected), or other
GetGlobalBadgeState(key)
{
    if (IsGlobalSelected(key))
        return 1
    return IsLastGlobal(key) ? 2 : 0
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
    RefreshStickyTileRow()
    RefreshStickyModesGui()
}

OnStickyBackgroundHexChange(ctrl, *)
{
    value := RegExReplace(StrUpper(Trim(ctrl.Value)), "^(#|0X)")
    if RegExMatch(value, "^[0-9A-F]{6}$")      ; apply only a complete value
        SetStickyBackground("Hex", value)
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
    global MiniPadCmdRect, MiniPadRenderCache, PureColor, AppliedColor, LastDotSyncKey
    global BigStickyWindows, BigStickyHwndKeys, BigStickyDots, BigStickyPositions
    global BigStickyCommandGui, BigStickyCommandHwnd, BigStickyCommandSurface
    global BigStickyLabelGui, BigStickyLabels, BigStickyLabelWindows, BigStickyLiveZones
    global BigStickyCategoryLabelControls, BigStickyBadgeWindows, BigStickyBrushLabelControls
    global MiniGlobalPadDot

    percent := UiClampScale(percent)
    if (percent = UiScalePercent)
        return true
    if (IsBigStickyGestureActive())
        return false

    wasCritical := A_IsCritical
    Critical "On"
    try {
        DestroyStickyTileGui()                        ; Mini palette; also hides the Mini pad
        HideBigStickyGroup()                          ; also resets the hover tooltips

        for key, surface in BigStickyWindows
            DestroyBigStickySurface(surface)
        BigStickyWindows.Clear()
        BigStickyHwndKeys.Clear()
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
        BigStickyLabels.Clear()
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
            DestroyBigStickySurface(MiniPadSurface)
        MiniPadSurface := ""
        MiniPadRenderCache := Map()
        ; The Mini Global pad dot: ShowMiniGlobalPad rebuilds it at the new size only when it is gone
        if (IsObject(MiniGlobalPadDot))
            try MiniGlobalPadDot.gui.Destroy()
        MiniGlobalPadDot := ""

        UiSetScale(percent)
        MiniPadSize := UiPadSize()
        ApplyDotMetrics()
        if (PureColor != "" && AppliedColor != "")
            CreateDotGui(PureColor, AppliedColor)     ; same colors, new size
        LastDotSyncKey := ""
    } finally {
        Critical wasCritical
    }

    SaveStickyPresets()
    RefreshStickyTileRow()
    RefreshStickyModesGui()
    return true
}

DestroyStickyCmdStrip(strip, surface)
{
    if (IsObject(surface))
        DestroyBigStickySurface(surface)
    else if (IsObject(strip))
        try strip.Destroy()
}


UpdateBigStickyColor(key, color)
{
    global BigStickyWindows, BigStickyDots
    global StickyGlobalTileKey, MiniGlobalPadVisible, MiniGlobalPadRect

    ; Big pad, or the Mini Sticky pad (served by the same functions)
    surface := IsMiniStickyPadKey(key) ? GetBigPadSurface(key)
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
        if !RenderBigStickySurface(surface, old, newColor, influenceColor, paletteLayout)
            return false
    }
    dot := IsMiniStickyPadKey(key) ? GetBigPadDot(key)
        : (BigStickyDots.Has(key) ? BigStickyDots[key] : "")
    if IsObject(dot) {
        shown := GetStickyPaletteDotColor(key)
        applied := BlendColorWithWhite(shown, dot.opacity)
        PaintDotWindow(dot.gui.Hwnd, shown, applied)
        dot.color := shown
        dot.appliedColor := applied
        SyncMiniDotCache(dot)
    }
    if (key = StickyGlobalTileKey && MiniGlobalPadVisible)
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
    UpdateBigStickyDot(dot, entry)
    return dot
}

UpdateBigStickyDot(dot, entry)
{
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
    pctX := (entry.water > 0) ? Max(0, Min(100, entry.water - 0.5)) : 50   ; no water: centered
    pctY := Max(0, Min(100, entry.opacity - 0.5))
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
    RaiseBigStickyDragGuard()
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

ShowBigStickyDragGuard(key)
{
    global BigStickyWindows, BigStickyDragGuards

    HideBigStickyDragGuard()
    if !IsObject(GetBigPadSurface(key))
        return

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
    BigStickyDragGuards.Push(guard)
    RaiseBigStickyDragGuard()
}

RaiseBigStickyDragGuard()
{
    global BigStickyDragGuards

    for guard in BigStickyDragGuards
        DllCall("SetWindowPos", "Ptr", guard.Hwnd, "Ptr", -1
            , "Int", 0, "Int", 0, "Int", 0, "Int", 0, "UInt", 0x13)
}

HideBigStickyDragGuard()
{
    global BigStickyDragGuards

    for guard in BigStickyDragGuards {
        guard.Hide()
        guard.Destroy()
    }
    BigStickyDragGuards := []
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

; Edit and Delete are available for a selected Global or Sticky (the last Global cannot be deleted).
; "No brush known" = nothing cached, or the last periodic read found none (tool without brush).
GetStickyCmdAltZones()
{
    global SpreadStickyColorEnabled, CachedBrushInfo, BrushReadFailed, GlobalTileSelected, GlobalKeys

    brush := BrushReadFailed ? "" : CachedBrushInfo
    addUnavailable := !IsStickyCategoryAllowed(brush)
    stickyId := GetStickyModeKey(brush)
    editUnavailable := !GlobalTileSelected && stickyId = ""
    deleteUnavailable := GlobalTileSelected ? GlobalKeys.Length <= 1 : stickyId = ""
    return [addUnavailable, editUnavailable, deleteUnavailable, SpreadStickyColorEnabled ? true : false]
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
    global BigStickyX, BigStickyY, GlobalKeys
    if !BigStickyPositions.Has(GlobalKeys[1])       ; the strip sits against the first Global
        return
    pos := BigStickyPositions[GlobalKeys[1]]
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

IsMouseOverBigSticky()
{
    global BigStickyHwndKeys, BigStickyLabels, MiniPadSurface, MiniPadVisible
    MouseGetPos(, , &windowHwnd, &controlHwnd, 2)
    ; the Mini Sticky pad counts even when no Sticky is bound to it (its surface is then not registered)
    if (MiniPadVisible && IsObject(MiniPadSurface)
        && (controlHwnd = MiniPadSurface.hwnd || windowHwnd = MiniPadSurface.hwnd))
        return true
    return BigStickyHwndKeys.Has(controlHwnd) || BigStickyLabels.Has(controlHwnd)
        || BigStickyHwndKeys.Has(windowHwnd) || BigStickyLabels.Has(windowHwnd)
        || IsCommandStripWindow(controlHwnd) || IsCommandStripWindow(windowHwnd)
}

IsBigStickyCommandWindow(hwnd)
{
    global BigStickyCommandHwnd, BigStickyCommandGui
    if (BigStickyCommandHwnd && hwnd = BigStickyCommandHwnd)
        return true
    return IsObject(BigStickyCommandGui) && hwnd = BigStickyCommandGui.Hwnd
}

; The number (or G) label of a Sticky / Global: a Big label control, or a Mini square.
IsBigStickyOrdinalLabel(key, hwnd)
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

IsPressOnBigStickyDot(key)
{
    global BigStickyDots, DotDiameter, DotOuterWidth

    dot := GetBigPadDot(key)
    if !IsObject(dot)
        return false
    MouseGetPos &mx, &my
    half := (DotDiameter + 2 * DotOuterWidth) / 2
    return Abs(mx - dot.centerX) <= half && Abs(my - dot.centerY) <= half
}


; Returns the action decided by PadPressAction. double = second click of a double click.
BigStickyMouseDown(hwnd, lParam, double := false)
{
    global BigStickyHwndKeys, BigStickyLabels, BigStickyGestureKey
    global BigStickyGesturePendingSelect, BigStickyGestureMoved, BigStickyCommandAction
    global BigStickyGestureStartX, BigStickyGestureStartY, BigStickyGrabOffsetX, BigStickyGrabOffsetY
    global BigStickyGestureColor, BigStickyGestureOnPad, BigStickyGestureRamped
    global PadLastClickKey, PadLastClickZone
    global BigStickyLastModifiedKey, BigStickyLastModifier, BigStickyLastModifiedTick
    global BigStickyDots, DotDiameter, DotOuterWidth
    global ActiveStickyKey, GlobalTileSelected
    global StickyGlobalTileKey
    global BigStickyHoverTipVisible, BigStickyHoverActionTipVisible
    global StickyDisplayMode, StickyTileMouseKey, StickyTilePendingAction
	global BigShiftActive

    surface := IsCommandStripWindow(hwnd) ? "strip" : BigStickyHwndKeys.Has(hwnd) ? "pad"
        : BigStickyLabels.Has(hwnd) ? "label" : ""
    press := PadPressKeys(surface, double)
    ; First pass on the keys only: a move, a command or nothing needs no pad lookup
    action := PadPressAction(press)
    if (action = "none" && double)
        return action                                   ; second click left to Windows, as a plain release

    global BigStickyMsgTick
    BigStickyMsgTick := A_TickCount
    SetTimer TrackBigStickyHover, 0
    SetTimer ShowBigStickyHoverTip, 0
    if (BigStickyHoverTipVisible || BigStickyHoverActionTipVisible)
        HideBigStickyHoverTip()
    BigStickyHoverTipVisible := false, BigStickyHoverActionTipVisible := false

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
            BigStickyCommandAction := GetBigStickyCommandAction((lParam & 0xFFFF) - stripM, (lParam >> 16 & 0xFFFF) - stripM)
            DllCall("SetCapture", "Ptr", hwnd)
            return action
    }

    key := BigStickyHwndKeys.Has(hwnd) ? BigStickyHwndKeys[hwnd] : BigStickyLabels[hwnd]
    MouseGetPos &pressX, &pressY
    isPad := BigStickyHwndKeys.Has(hwnd)
    if (isPad)
        clickedColor := GetBigStickyColorAtPoint(key, pressX, &pressedOnDot)
    else {
        clickedColor := IsGlobalKey(key) ? GetStickyPaletteDotColor(key)
            : GetStickyOriginColor(key)
        pressedOnDot := false
    }
    ; Grab of the dot (the dot keeps priority over a label it overlaps)
    onDot := false, grabX := 0, grabY := 0
    dot := GetBigPadDot(key)
    if IsObject(dot) {
        half := (DotDiameter + 2 * DotOuterWidth) / 2
        if (Abs(pressX - dot.centerX) <= half && Abs(pressY - dot.centerY) <= half)
            onDot := true, grabX := pressX - dot.centerX, grabY := pressY - dot.centerY
    }
    ; Second pass with the pad (same rules for Sticky and Global)
    press.isGlobal := IsGlobalKey(key)
    press.selected := IsGlobalKey(key) ? IsGlobalSelected(key) : (key = ActiveStickyKey)
    press.onOrdinal := !isPad && IsBigStickyOrdinalLabel(key, hwnd)
    press.influenceTarget := isPad && IsBigStickyInfluenceTarget(key)
    press.onDotInfluence := isPad && IsPressOnBigStickyDot(key)
    press.onDotPipette := pressedOnDot
    press.onDotDrag := onDot
    action := PadPressAction(press)

    switch action {
        case "edit":
            ; Shift + click on the number (or G) of the selected pad = edit, like the edit button (applied on release)
            BigStickyGestureKey := key
            BigStickyGesturePendingSelect := "stickyEdit"
            DllCall("SetCapture", "Ptr", hwnd)
            return action
        case "influence":
            ; Shift on the split pad being edited, off the dot (Shift on the dot stays the axis lock)
            BeginInfluence(key, hwnd, , clickedColor)
            return action
        case "delete":
            ; Ctrl + Alt + click = delete (applied on release)
            BigStickyGestureKey := key
            BigStickyGesturePendingSelect := "delete"
            DllCall("SetCapture", "Ptr", hwnd)
            return action
        case "pipette", "pipetteDot":
            ; Alt + click = pipette, instant
            PadLastClickKey := "", PadLastClickZone := ""     ; the lookup above must not retarget a zone
            if (action = "pipetteDot") {                      ; dot = color + water + opacity
                GetStickyPadValues(key, &water, &opacity)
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
    BigStickyGestureKey := key
    BigStickyGesturePendingSelect := false
    BigStickyGestureMoved := false, BigStickyGestureRamped := false
    BigStickyGestureOnPad := isPad
	BigShiftActive := false
    BigStickyGestureStartX := pressX, BigStickyGestureStartY := pressY
    BigStickyGrabOffsetX := grabX, BigStickyGrabOffsetY := grabY
    if (onDot)
        clickedColor := GetStickyPaletteDotColor(key)
    BigStickyGestureColor := clickedColor
    ; A pad not in use (the Global square until it has been selected, like an inactive sticky):
    ; a press on the dot allows an immediate drag, applied on release together with the selection
    ; ("selectDrag"); a press elsewhere only selects. A pad in use: zone = its color, dot = drag.
    switch action {
        case "selectDrag":
            BigStickyGesturePendingSelect := "selectdrag"
        case "select", "color":
            BigStickyGesturePendingSelect := action
    }
    if (action = "selectDrag" || action = "drag") {
        SetTimer HideXYColorSquare, 0
        SetTimer TrackBigStickyGesture, 15
    }
    if (BigStickyGesturePendingSelect != "select")
        ShowBigStickyDragGuard(key)
    DllCall("SetCapture", "Ptr", hwnd)
	RaiseBigStickyOverlays()
    SetTimer RaiseBigStickyOverlays, -30
    return action
}

; Safety net for the pen, without polling: triggered by the
; ~*LButton hotkeys (event-driven). If no Windows message was processed for the press,
; we start the click on the big square ourselves.
BigStickyFindPressTarget(&lParam)
{
    global BigStickyHwndKeys, BigStickyLabels

    lParam := 0
    MouseGetPos(&mx, &my, &winHwnd, &ctlHwnd, 2)
    for h in [ctlHwnd, winHwnd] {
        if (h && (BigStickyHwndKeys.Has(h) || BigStickyLabels.Has(h) || IsCommandStripWindow(h))) {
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
BigStickyMessageSeen()
{
    global BigStickyMsgTick, BigStickyPressTick
    return BigStickyMsgTick && Abs(BigStickyMsgTick - BigStickyPressTick) <= 200
}

IsPhysicalLButtonDown()
{
    return (DllCall("user32\GetAsyncKeyState", "Int", 0x01, "Short") & 0x8000) != 0
}

; Pen safety net. Light 30 ms poll: the idle path is a single GetAsyncKeyState call.
; No conditional hotkeys (they make the input hook wait for the busy script thread,
; which slows down the physical clicks sent during a sticky recall).
BigStickyPollClick()
{
    static wasDown := false, fallbackActive := false, target := 0, lp := 0, pressTick := 0
    global StickyDisplayMode, BigStickyPressTick, RecallDepth, MiniGlobalPadVisible, MiniPadVisible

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
        BigStickyPressTick := pressTick
        target := BigStickyFindPressTarget(&lp)
        return
    }
    if (down) {                                   ; held
        if (target && !fallbackActive && RecallDepth = 0 && A_TickCount - pressTick >= 60
            && !BigStickyMessageSeen()) {
            fallbackActive := true
            BigStickyMouseDown(target, lp)
        }
        return
    }
    wasDown := false                              ; release
    t := target, wasFallback := fallbackActive
    target := 0, fallbackActive := false
    if (!t || RecallDepth > 0 || BigStickyMessageSeen())
        return
    if (!wasFallback)                             ; short click: released before the 60 ms check
        BigStickyMouseDown(t, lp)
    BigStickyMouseUp()
}

BigStickyMouseUp()
{
    global BigStickyGestureKey, BigStickyGesturePendingSelect, BigStickyGestureMoved
    global BigStickyGestureColor, BigStickyGestureOnPad, BigStickyGestureRamped
    global BigStickyMoveActive, BigStickyCommandAction

    HideBigStickyDragGuard()
    DllCall("ReleaseCapture")
    SetTimer ClearBigStickyGestureTip, 0
    ToolTip()                                     ; value tooltip stops as soon as the click is released
    if (BigStickyGestureKey != "" && BigStickyGestureMoved)
        SetTimer HideXYColorSquare, -500
    if (IsBigInfluenceActive()) {
        FinishInfluence()
        return 0
    }
    if (BigStickyMoveActive) {
        FinishBigStickyMove()
        return 0
    }
    if (BigStickyCommandAction != "") {
        action := BigStickyCommandAction
        BigStickyCommandAction := ""
        RunBigStickyCommand(action)
        return 0
    }
    if (BigStickyGestureKey = "")
        return
    key := BigStickyGestureKey
    action := BigStickyGesturePendingSelect
    moved := BigStickyGestureMoved
    clickedColor := BigStickyGestureColor
    clickedOnPad := BigStickyGestureOnPad
    BigStickyGestureKey := "", BigStickyGesturePendingSelect := false
    BigStickyGestureMoved := false, BigStickyGestureRamped := false
    BigStickyGestureColor := "", BigStickyGestureOnPad := false
    SetTimer TrackBigStickyGesture, 0

    if (action = "delete") {
        if (IsGlobalKey(key))
            DeleteGlobalTile(key)
        else
            DeleteStickyPadLocal(key)             ; local only: the brush stays in Favorites > Sticky (see CleanStickyFavorites)
        return 0
    }
    if (action = "edit") {
        EditStickyTileColor(key)
        return 0
    }
    if (action = "stickyEdit") {
        RunStickyAction("stickyEdit")
        return 0
    }
    if (action = "update") {
        UpdateSelectedStickyFromCurrent(key)
        return 0
    }
    if (action = "color") {
        if (!moved)
            SelectStickyPaletteColor(key, clickedColor, GetNavWindowHwnd())
        return 0
    }
    if (action = "select" || !moved) {
        if (clickedOnPad) {
            SelectStickyPaletteColor(key, clickedColor, GetNavWindowHwnd())
        } else if (IsGlobalKey(key)) {
            SetLastGlobal(key)
            SelectGlobalSticky(clickedColor)
        } else {
            targetHwnd := GetNavWindowHwnd()
            SetTimer (*) => RecallStickyBrush(key, targetHwnd, false, clickedColor), -1
        }
        return 0
    }
	if (action = "selectdrag") {
        ; Dragged on an inactive sticky: keep the new values, then select it (the recall
        ; writes the stored water/opacity into the brush).
        SaveStickyPresets()
        if (IsGlobalKey(key)) {
            ; Global : applies its color, then its (dragged) water/opacity.
            SelectStickyPaletteColor(key, clickedColor, GetNavWindowHwnd())
            return 0
        }
        targetHwnd := GetNavWindowHwnd()
        SetTimer (*) => RecallStickyBrush(key, targetHwnd, false, clickedColor), -1
        return 0
    }
    FinishBigStickyGesture(key)
    return 0
}

TrackBigStickyGesture()
{
    global BigStickyGestureKey, BigStickyGesturePendingSelect, BigStickyGestureMoved
    global BigStickyGestureStartX, BigStickyGestureStartY, BigStickyPositions
    global BigStickyWindows, BigStickyX, BigStickyY, StickyGlobalTileKey
    global BigStickyDots
	global BigShiftActive, BigShiftAxis, BigShiftStartMX, BigShiftStartMY
    global BigShiftStartPctX, BigShiftStartPctY, BigShiftStartWater, BigShiftStartOpacity
    global DotDiameter, DotOuterWidth
    if (BigStickyGestureKey = "" || BigStickyGesturePendingSelect = "select")
        return
    if !IsLButtonDown() {
        SetTimer TrackBigStickyGesture, 0
        return BigStickyMouseUp()
    }
    MouseGetPos &mx, &my
    key := BigStickyGestureKey
    padSurface := GetBigPadSurface(key)      ; Big pad, or the Mini Global pad
    global BigStickyGrabOffsetX, BigStickyGrabOffsetY, BigStickyGestureRamped
    size := padSurface.size
    zoneSize := size - 2
    ; Click/drag safety: below this total movement (|dx| + |dy|, in px) the press stays a plain click,
    ; so the dot does not move. Raise it to tolerate more hand shake, lower it for a more reactive drag.
    ; Latched: once the threshold has been crossed it no longer applies, so coming back over the start point does not freeze the dot.
    if (!BigStickyGestureMoved && Abs(mx - BigStickyGestureStartX) + Abs(my - BigStickyGestureStartY) < 8)
        return
    BigStickyGestureMoved := true
	; Soft start: after the 8 px threshold the dot trails the pointer by a lag that first grows slightly
    ; (slow start, ~0.4x over the first 10 px), then fades out over 50 px. 1:1 afterwards. Peak speed ~1.4x.
    ; Continuous at both ends (no jump). Shift (axis lock) keeps the raw pointer for now.
    px := mx, py := my
    if (!BigStickyGestureRamped && !GetKeyState("Shift", "P")) {
        rx := mx - BigStickyGestureStartX, ry := my - BigStickyGestureStartY
        dist := Abs(rx) + Abs(ry)
        if (dist >= 58) {
            BigStickyGestureRamped := true
        } else if (dist <= 8) {
            ; back near the start after the latch: the dot stays at the start (lag = dist at 8 px, no jump)
            px := BigStickyGestureStartX, py := BigStickyGestureStartY
        } else {
         t := (dist - 8) / 50
         lag := 8 + t * (30 + t * (-84 + t * 46))
         k := (dist - lag) / dist
         px := BigStickyGestureStartX + rx * k
         py := BigStickyGestureStartY + ry * k
        }
    }
    zx := px - BigStickyGrabOffsetX - (padSurface.x + 1)
    zy := py - BigStickyGrabOffsetY - (padSurface.y + 1)
    pctX := Max(0, Min(100, zx / zoneSize * 100))
    pctY := Max(0, Min(100, zy / zoneSize * 100))
	if GetKeyState("Shift", "P") {
        if (!BigShiftActive) {
            ; The lock engages now: remember the current values and cursor position.
            BigShiftActive := true, BigShiftAxis := ""
            BigShiftStartMX := mx, BigShiftStartMY := my
            BigShiftStartPctX := pctX, BigShiftStartPctY := pctY
            startValues := GetPadValues(key)
            BigShiftStartWater := startValues.water, BigShiftStartOpacity := startValues.opacity
        }
        if (BigShiftAxis = "") {
            dx := Abs(mx - BigShiftStartMX), dy := Abs(my - BigShiftStartMY)
            if (Max(dx, dy) >= 5)
                BigShiftAxis := dx >= dy ? "horizontal" : "vertical"
        }
        if (BigShiftAxis = "horizontal") {
            pctX := BigShiftStartWater - 0.5 + (pctX - BigShiftStartPctX)
            pctY := BigShiftStartOpacity - 0.5
        } else if (BigShiftAxis = "vertical") {
            pctX := BigShiftStartWater - 0.5
            pctY := BigShiftStartOpacity - 0.5 + (pctY - BigShiftStartPctY)
        } else {
            pctX := BigShiftStartWater - 0.5
            pctY := BigShiftStartOpacity - 0.5
        }
        pctX := Max(0, Min(100, pctX)), pctY := Max(0, Min(100, pctY))
    } else {
        BigShiftActive := false
    }
    water := Max(0, Min(100, Floor(pctX) + 1))
    opacity := Max(0, Min(100, Floor(pctY) + 1))
    ; a sticky of a brush without Water field keeps water 0 (not applicable)
    noWaterTile := (!IsGlobalKey(key) && GetPadValues(key).water = 0)
    if (noWaterTile)
        water := 0
    bigDot := SetPadValues(key, water, opacity)
    RaiseBigStickyDragGuard()
    bannerColor := GetStickyPaletteDotColor(key)
    ShowXYColorSquare(opacity, "waterOpacityPad", bannerColor)
    ; shown right under the dot, roughly centered on it
    ToolTip((noWaterTile ? "" : "Water " . water . "  /  ") . "Opacity " . opacity
        , Integer(bigDot.centerX) - 65, Integer(bigDot.centerY) + DotDiameter // 2 + DotOuterWidth + 6)
    SetTimer ClearBigStickyGestureTip, 0
    SetTimer ClearBigStickyGestureTip, -1200
}

ClearBigStickyGestureTip()
{
    ToolTip()
}

FinishBigStickyGesture(key)
{
    global StickyGlobalTileKey, StickyBrushInfo
    global ActiveStickyKey, WaterEl, OpacityEl
    if (key = StickyGlobalTileKey) {
        if (OpacityEl) {                ; the Water field may not exist (pencil...)
            values := GetPadValues(key)
            WriteBrushValues(values.water, values.opacity)
        }
    } else if (key = ActiveStickyKey && StickyBrushInfo.Has(key)) {
        info := StickyBrushInfo[key]
        SetPropsElementsForCategory(info.category)
        values := GetPadValues(key)
        WriteBrushValues(values.water, values.opacity)
    }
    SaveStickyPresets()
}

; =====================================================================
; Influence: Shift + drag (off the dot) on the split Big pad.
;   pad zones  = the saved origin, current result, and (when present) influence color.
;   Shift + drag mixes origin and influence; during the drag the result follows the rate (0 .. 1).
;   release    = the mixed color is written into Rebelle; the influence stays in memory so the next
;                drag can start again from the origin. Clicking a zone selects its color for the dot;
;                "Edit" promotes the dot's base color to origin.
; The calculation itself is MixInfluenceColors (below): the gesture only produces a rate.
; =====================================================================
; Returns the saved origin and current color used by influence calculations.
GetBigInfluenceEnds(key, &origin, &current)
{
    global StickyGlobalTileKey
    global ActiveStickyKey

    origin := "", current := ""
    if (IsGlobalKey(key)) {
        if (!HasPadResult(key))
            return false
        origin := NormalizeStickyHexColor(GetGlobalColor(key))
        current := NormalizeStickyHexColor(GetPadResult(key))
        if (current = origin && !HasPadInfluence(key))
            return false
    } else {
        if (key != ActiveStickyKey || !HasStickyOrigin(key) || !HasPadResult(key))
            return false
        origin := NormalizeStickyHexColor(GetStickyOriginColor(key))
        current := NormalizeStickyHexColor(GetPadResult(key))
        if (current = origin && !HasPadInfluence(key))
            return false
    }
    return (origin != current) || HasPadInfluence(key)
}

; Color of a zone of a Sticky / Global pad at x (percent of the width). Also notes the zone in
; PadLastClickKey / PadLastClickZone: SelectStickyPaletteColor keeps it as the target of the next color
; changes made in Rebelle (Multi mix). A single-colored pad has no distinct zone: nothing is noted.
GetStickyPaletteColorAt(key, x, &isInfluence := false)
{
    global StickyGlobalTileKey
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

; Color of the dot of a Sticky / Global pad (rule: PadDotColor). A remembered color the pad no longer accepts is replaced.
GetStickyPaletteDotColor(key)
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
IsStickyPaletteDotColor(key, color)
{
    if (!IsGlobalKey(key) && !HasStickyOrigin(key))
        return false
    return PadAcceptsDot(GetPadState(key), color)
}

RememberStickyPaletteDotColor(key, color)
{
    global MiniPadSourceKey, MiniPadTintColor, StickyGlobalTileKey

    if (!IsStickyPaletteDotColor(key, color))
        return false
    color := NormalizeStickyHexColor(color)
    SetPadDotColor(key, color)
    if (MiniPadSourceKey = key)
        MiniPadTintColor := color
    return true
}

; Pad surface / dot of a key: the Mini Global pad when Mini mode is on and the key is Global,
; otherwise the Big one. Lets the Big gestures (drag, pipette, influence) serve both pads.
GetBigPadSurface(key)
{
    global BigStickyWindows, StickyGlobalTileKey, StickyDisplayMode
    global MiniGlobalPadSurface, MiniGlobalPadVisible
    global MiniPadSurface, MiniPadVisible

    if (key = StickyGlobalTileKey && StickyDisplayMode != "Big")
        return (MiniGlobalPadVisible && IsObject(MiniGlobalPadSurface)) ? MiniGlobalPadSurface : ""
    if (IsMiniStickyPadKey(key))
        return (MiniPadVisible && IsObject(MiniPadSurface)) ? MiniPadSurface : ""
    return BigStickyWindows.Has(key) ? BigStickyWindows[key] : ""
}

; True for the Sticky bound to the Mini Sticky pad (the Mini pad is served by the Big gestures).
IsMiniStickyPadKey(key)
{
    global StickyDisplayMode, MiniPadSourceKey, StickyGlobalTileKey

    return StickyDisplayMode != "Big" && key != "" && key != StickyGlobalTileKey && key = MiniPadSourceKey
}

; The Mini Sticky pad dot is the single DotGui window; this object lets the Big gestures drive it like a Big dot
; (UpdateBigStickyDot repaints and moves it in place, the window is not rebuilt).
GetMiniPadDot()
{
    global DotGui, MiniPadVisible, MiniPadRect, MiniPadSize, MiniPadSourceKey
    global LastDotX, LastDotY, MiniPadLastDotColor, MiniPadLastDotAppliedColor
    static dot := ""

    if (!MiniPadVisible || !DotGuiWindowExists())
        return ""
    if (!IsObject(dot) || dot.gui != DotGui)
        dot := {gui: DotGui, key: "", x: 0, y: 0, size: MiniPadSize, color: "", opacity: 0
            , appliedColor: "", centerX: 0, centerY: 0, mini: true}
    dot.key := MiniPadSourceKey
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

; Clicks on the Mini Sticky pad go to the Big gestures, like the Mini Global pad (key = the bound Sticky).
RegisterMiniPadSurface()
{
    global MiniPadSurface, MiniPadSourceKey, BigStickyHwndKeys

    if (!IsObject(MiniPadSurface))
        return
    if (MiniPadSourceKey != "")
        BigStickyHwndKeys[MiniPadSurface.hwnd] := MiniPadSourceKey
    else if (BigStickyHwndKeys.Has(MiniPadSurface.hwnd))
        BigStickyHwndKeys.Delete(MiniPadSurface.hwnd)
    RegisterMiniPadTags()
}

GetBigPadDot(key)
{
    global BigStickyDots, StickyGlobalTileKey, StickyDisplayMode
    global MiniGlobalPadDot, MiniGlobalPadVisible

    if (key = StickyGlobalTileKey && StickyDisplayMode != "Big")
        return (MiniGlobalPadVisible && IsObject(MiniGlobalPadDot)) ? MiniGlobalPadDot : ""
    if (IsMiniStickyPadKey(key))
        return GetMiniPadDot()
    return BigStickyDots.Has(key) ? BigStickyDots[key] : ""
}

GetBigStickyColorAtPoint(key, x, &isDot := false)
{
    global BigStickyWindows, PadLastClickKey, PadLastClickZone

    isDot := IsPressOnBigStickyDot(key)
    if (isDot) {
        PadLastClickKey := key, PadLastClickZone := ""      ; the dot is not a zone: the target stays
        return GetStickyPaletteDotColor(key)
    }
    surface := GetBigPadSurface(key)
    if !IsObject(surface)
        return ""
    pctX := Max(0, Min(100, (x - surface.x) / surface.size * 100))
    return GetStickyPaletteColorAt(key, pctX, &isInfluence)
}

SelectStickyPaletteColor(key, color, hwnd := 0)
{
    global StickyGlobalTileKey, ActiveStickyKey, CachedBrushInfo
    global StickyPaletteSelectionKey, StickyPaletteSelectionColor, MiniPadTintColor
    global GlobalColorBase
    global PadLastClickKey, PadLastClickZone

    ; the zone just clicked becomes the target of the next color changes made in Rebelle (Multi mix)
    if (PadLastClickKey = key && PadLastClickZone != "")
        SetPadTargetZone(key, PadLastClickZone)
    PadLastClickKey := "", PadLastClickZone := ""

    if (color = "" || !RegExMatch(color, "i)^[0-9a-f]{6}$"))
        return false
    color := StrUpper(color)
    if (IsGlobalKey(key)) {
        SetLastGlobal(key)
        if !SelectGlobalSticky(color)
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
    brush := IsObject(CachedBrushInfo) ? CachedBrushInfo : GetCurrentBrushInfo(GetNavWindowHwnd(), true)
    if (!IsObject(brush) || !ApplyStickyColor(brush, color))
        return false
    RememberStickyPaletteDotColor(key, color)
    StickyPaletteSelectionKey := key
    StickyPaletteSelectionColor := color
    SetMiniPadSource(key)
    MiniPadTintColor := color
    UpdateBigStickyColor(key, color)
    MoveDotToPad(true)
    RefreshStickySync()
    return true
}

IsBigStickyInfluenceTarget(key)
{
    return GetBigInfluenceEnds(key, &origin, &current)
}

; ---- Influence gesture: one tracking for the Big pads and the Mini pad ------------------------------
; key = the pad (Big, Mini Global or Mini Sticky), hwnd = its window, captured.
IsBigInfluenceActive()
{
    global InfluenceActive
    return InfluenceActive
}

BeginInfluence(key, hwnd, startX := "", clickColor := "")
{
    global InfluenceActive, InfluenceKey, InfluenceOrigin, InfluenceColor, InfluenceMix, InfluenceBase
    global InfluenceStartX, InfluenceMoved, InfluenceLastRate, InfluenceClickColor
    global StickyGlobalTileKey
    global StickyPaletteSelectionKey, StickyPaletteSelectionColor

    GetBigInfluenceEnds(key, &origin, &current)
    influence := current
    if (HasPadInfluence(key))
        influence := NormalizeStickyHexColor(GetPadInfluence(key))
    ; Multi mix: the drag starts from the current mix (InfluenceBase) and moves toward the influence or the origin.
    if (startX = "")
        MouseGetPos &startX
    InfluenceActive := true
    InfluenceKey := key
    InfluenceOrigin := origin
    InfluenceColor := influence
    InfluenceClickColor := clickColor != "" ? clickColor : current
    if (StickyPaletteSelectionKey = key)
        StickyPaletteSelectionKey := "", StickyPaletteSelectionColor := ""
    InfluenceMix := current
    InfluenceBase := current
    InfluenceStartX := startX
    InfluenceMoved := false
    InfluenceLastRate := 2
    try ShowBigStickyDragGuard(key)         ; nothing reaches the canvas during the drag
    DllCall("SetCapture", "Ptr", hwnd)
    SetTimer TrackInfluence, 15
    RaiseBigStickyOverlays()
    SetTimer RaiseBigStickyOverlays, -30
}

TrackInfluence()
{
    global InfluenceActive, InfluenceKey, InfluenceOrigin, InfluenceColor, InfluenceMix, InfluenceBase
    global InfluenceStartX, InfluenceMoved, InfluenceLastRate
    global BigInfluenceDeadZone, BigInfluenceSpan, BigInfluenceCurve
    global BigStickyLastModifiedKey, BigStickyLastModifier, BigStickyLastModifiedTick

    if (!InfluenceActive) {
        SetTimer TrackInfluence, 0
        return
    }
    if !IsLButtonDown() {
        SetTimer TrackInfluence, 0
        return BigStickyMouseUp()           ; releases the capture and the guard, then FinishInfluence
    }
    MouseGetPos &mx
    dx := mx - InfluenceStartX
    if (!InfluenceMoved) {
        if (Abs(dx) < BigInfluenceDeadZone)
            return                          ; still a tap: nothing changes
        InfluenceMoved := true
        BigStickyLastModifiedKey := "", BigStickyLastModifier := "", BigStickyLastModifiedTick := 0
    }
    ; Direction of the drag = what is poured into the result: LEFT = the influence (the zone on the right
    ; flows toward the result), RIGHT = the origin (the zone on the left flows toward it).
    span := UiPadSize() * BigInfluenceSpan
    ; Multi: from the mix the drag started with. rate > 0 = toward the influence, rate < 0 = toward the origin.
    u := Max(0, Min(1, (Abs(dx) - BigInfluenceDeadZone) / span))
    rate := (dx < 0 ? 1 : -1) * (u ** BigInfluenceCurve)
    if (rate = InfluenceLastRate)
        return
    InfluenceLastRate := rate
    mix := ComputeMultiMix(InfluenceBase, InfluenceOrigin, InfluenceColor, rate)
    InfluenceMix := mix
    ApplyPadInfluenceMix(InfluenceKey, InfluenceColor, mix)       ; the right half shows the mix; Rebelle is not touched yet
    RememberStickyPaletteDotColor(InfluenceKey, mix)
    tip := (rate < 0 ? "Origin " . Round(-rate * 100) : "Influence " . Round(rate * 100)) . " %"
    UpdateBigStickyColor(InfluenceKey, mix)
    surface := GetBigPadSurface(InfluenceKey)
    if IsObject(surface)
        ToolTip(tip, surface.x + surface.size // 2 - 40, surface.y + surface.size + 6)
}

; Called by BigStickyMouseUp when the button is released.
FinishInfluence()
{
    global InfluenceActive, InfluenceKey, InfluenceOrigin, InfluenceColor, InfluenceMix
    global InfluenceMoved, InfluenceClickColor

    SetTimer TrackInfluence, 0
    if (!InfluenceActive)
        return
    key := InfluenceKey
    moved := InfluenceMoved
    origin := InfluenceOrigin, influence := InfluenceColor, mix := InfluenceMix
    clickColor := InfluenceClickColor
    InfluenceActive := false, InfluenceMoved := false, InfluenceKey := ""
    InfluenceClickColor := ""
    if (!moved) {
        return                              ; a tap: nothing happened, the sync stays as it was
    }
    ApplyPadInfluenceMix(key, influence, mix)
    RememberStickyPaletteDotColor(key, mix)
    SaveStickyPresets()
    CommitBigStickyInfluence(key, mix)      ; the mix goes into Rebelle
}

; The mix is applied at release; Edit promotes the Sticky dot's base color.
CommitBigStickyInfluence(key, mix)
{
    global StickyGlobalTileKey, RecallDepth, RecallSerial
    global StickyPaletteSelectionKey, StickyPaletteSelectionColor

    if (RecallDepth > 0)
        return
    RecallDepth += 1
    try {
        if (key = StickyGlobalTileKey) {
            if (ApplyGlobalColor(mix)) {
                RememberStickyPaletteDotColor(key, mix)
                SaveStickyPresets()
            }
        } else {
            brush := GetCurrentBrushInfo(GetNavWindowHwnd(), true)
            target := IsObject(brush) ? brush : {name: "the current tool", category: ""}
            if (ApplyStickyColor(target, mix)) {
                RememberStickyPaletteDotColor(key, mix)
                StickyPaletteSelectionKey := key
                StickyPaletteSelectionColor := mix
            }
        }
    } catch as err {
        ShowOSD("Influence not applied: " . err.Message, 3500)
    } finally {
        RecallDepth := Max(0, RecallDepth - 1)
        RecallSerial += 1
        SetTimer RefreshStickySyncLight, -1
    }
}

; ---- Influence on the MINI pad (same rules as the Big pads) ----------------------------------------
; The Mini pad is split when the live color (MiniPadTintColor) differs from the saved color of the active
; Sticky (or the Global base): left = saved color, right = live color. Shift + drag (off the dot) on that split pad = influence.
; (Ctrl + Alt + click on a tile deletes it; Alt + click = pipette.)

GetBigStickyCommandAction(localX, localY)
{
    if (localX < 0 || localY < 0 || localX >= UiStripW() || localY >= UiStripH())
        return ""                              ; on the shadow around the strip: not a button
    if (localY < UiStripZoneEnd(1))         ; top zone (+): left of the split = Global, right = Sticky
        return localX < UiStripSplitX() ? "globalAdd" : "stickyAdd"
    if (localY < UiStripZoneEnd(2))
        return "stickyEdit"
    if (localY < UiStripZoneEnd(3))
        return "stickyDelete"
    return "stickySpread"
}

RunBigStickyCommand(action)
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

BeginBigStickyMove()
{
    global BigStickyMoveActive, BigStickyMoveStartX, BigStickyMoveStartY
    global BigStickyMoveOriginX, BigStickyMoveOriginY, BigStickyX, BigStickyY
    MouseGetPos &BigStickyMoveStartX, &BigStickyMoveStartY
    BigStickyMoveOriginX := BigStickyX, BigStickyMoveOriginY := BigStickyY
    BigStickyMoveActive := true
    SetTimer TrackBigStickyMove, 20
}

TrackBigStickyMove()
{
    global BigStickyMoveActive, BigStickyMoveStartX, BigStickyMoveStartY
    global BigStickyMoveOriginX, BigStickyMoveOriginY, BigStickyX, BigStickyY
    global BigStickyAnchorMon
    if !BigStickyMoveActive
        return
    if !IsLButtonDown() {
        FinishBigStickyMove()
        return
    }
    MouseGetPos &x, &y
    desiredX := BigStickyMoveOriginX + x - BigStickyMoveStartX
    desiredY := BigStickyMoveOriginY + y - BigStickyMoveStartY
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
    global BigStickyMoveActive
    if !BigStickyMoveActive
        return
    BigStickyMoveActive := false
    SetTimer TrackBigStickyMove, 0
    SaveStickyPresets()
}

BigStickyMouseMove(hwnd)
{
    global BigStickyHwndKeys, BigStickyLabels, BigStickyHoverKey
    global BigStickyHoverTipVisible, BigStickyHoverAction, BigStickyHoverActionTipVisible
    if IsCommandStripWindow(hwnd) {
        MouseGetPos &mx, &my
        WinGetPos(&x, &y,,, "ahk_id " . GetCommandStripGui(hwnd).Hwnd)
        stripM := CmdStripMargin(GetCommandStripGui(hwnd).Hwnd)
        x += stripM, y += stripM
        action := GetBigStickyCommandAction(mx - x, my - y)
        if (action != BigStickyHoverAction) {
            BigStickyHoverAction := action
            if (BigStickyHoverTipVisible || BigStickyHoverActionTipVisible)
                HideBigStickyHoverTip()
            BigStickyHoverTipVisible := false, BigStickyHoverActionTipVisible := false
            SetTimer ShowBigStickyHoverTip, 0
            SetTimer ShowBigStickyHoverTip, -800
        }
        SetTimer TrackBigStickyHover, 50
        return
    }
    if (!BigStickyHwndKeys.Has(hwnd) && !BigStickyLabels.Has(hwnd))
        return
    key := BigStickyHwndKeys.Has(hwnd) ? BigStickyHwndKeys[hwnd] : BigStickyLabels[hwnd]
    if (key = BigStickyHoverKey)
        return
    BigStickyHoverKey := key
    BigStickyHoverAction := ""
    if (BigStickyHoverTipVisible || BigStickyHoverActionTipVisible)
        HideBigStickyHoverTip()
    BigStickyHoverTipVisible := false, BigStickyHoverActionTipVisible := false
    SetTimer ShowBigStickyHoverTip, 0
    SetTimer ShowBigStickyHoverTip, -450
    SetTimer TrackBigStickyHover, 50
}

ShowBigStickyHoverTip()
{
    global BigStickyHoverAction, BigStickyHoverActionTipVisible
    global BigStickyHoverTipGui, BigStickyHoverTipLabel

    if (BigStickyHoverAction = "" || GetKeyState("LButton", "P"))
        return
    panel := GetCommandStripUnderMouse(&my, &panelY)
    if (!IsObject(panel))
        return
    if (GetBigStickyCommandAction(GetCommandStripLocalX(panel), my - panelY) != BigStickyHoverAction)
        return
    labels := Map("globalAdd", "Add Global color", "stickyAdd", "Add sticky color", "stickyEdit", "Edit sticky color"
        , "stickyDelete", "Delete sticky color", "stickySpread", "Sticky color spread")
    if !IsObject(BigStickyHoverTipGui) {
        tip := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x20")
        tip.BackColor := "FFFBEA"
        tip.MarginX := 6, tip.MarginY := 5
        tip.SetFont("s9 Norm c202020", "Segoe UI")
        BigStickyHoverTipLabel := tip.Add("Text", "w150 h20", "")
        BigStickyHoverTipGui := tip
    }
    BigStickyHoverTipLabel.Text := labels[BigStickyHoverAction]
    PositionBigStickyHoverTip(panel)
    BigStickyHoverActionTipVisible := true
}

; Anchored to the command strip it describes (Big or Mini), on its left when there is room.
PositionBigStickyHoverTip(panel)
{
    global BigStickyHoverAction, BigStickyHoverTipGui

    if (!IsObject(panel) || !IsObject(BigStickyHoverTipGui) || BigStickyHoverAction = "")
        return
    WinGetPos(&panelX, &panelY, &panelW,, "ahk_id " . panel.Hwnd)
    stripM := CmdStripMargin(panel.Hwnd)
    panelX += stripM, panelY += stripM, panelW -= 2 * stripM
    tipW := 162, tipH := 30
    mon := GetStickyTileMonitor(panel.Hwnd)
    x := panelX - tipW - 4
    if (x < mon.l + 4)
        x := panelX + panelW + 4      ; no room on the left: show it on the right of the strip
    y := Max(mon.t + 4, Min(panelY + UiStripCenterY(BigStickyHoverAction) - tipH // 2, mon.b - tipH - 4))
    BigStickyHoverTipGui.Show(Format("NoActivate x{} y{} w{} h{}", x, y, tipW, tipH))
}

HideBigStickyHoverTip()
{
    global BigStickyHoverTipGui, BigStickyHoverActionTipVisible
    if IsObject(BigStickyHoverTipGui)
        try BigStickyHoverTipGui.Hide()
    BigStickyHoverActionTipVisible := false
}

TrackBigStickyHover()
{
    global BigStickyHwndKeys, BigStickyLabels, BigStickyHoverKey
    global BigStickyHoverAction, BigStickyHoverActionTipVisible

    panel := GetCommandStripUnderMouse(&my, &panelY)
    if (IsObject(panel) && !GetKeyState("LButton", "P")) {
        action := GetBigStickyCommandAction(GetCommandStripLocalX(panel), my - panelY)
        if (action != BigStickyHoverAction) {
            BigStickyHoverAction := action
            HideBigStickyHoverTip()
            SetTimer ShowBigStickyHoverTip, 0
            SetTimer ShowBigStickyHoverTip, -450
        } else if (BigStickyHoverActionTipVisible) {
            PositionBigStickyHoverTip(panel)
        }
        return
    }
    SetTimer TrackBigStickyHover, 0
    SetTimer ShowBigStickyHoverTip, 0
    BigStickyHoverKey := "", BigStickyHoverAction := ""
    HideBigStickyHoverTip()
}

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
    global StickyBrushInfo, StickyGlobalTileKey, GlobalKeys

    entries := []
    for globalKey in GlobalKeys {            ; every Global, in order (G1, G2...)
        values := GetGlobalValues(globalKey)
        entries.Push({key: globalKey, color: values.color, category: "Global"
            , name: "Global color", label: "", brushKey: "", water: values.water
            , opacity: values.opacity, isGlobal: true, brushName: ""})
    }
    presetOrdinals := Map()
    for key in GetStickyKeys() {
        color := GetStickyOriginColor(key)
        info := StickyBrushInfo[key]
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

    for entry in entries {
        entry.newColor := ""
        entry.influenceColor := ""
        entry.paletteLayout := false
        entry.dotColor := entry.color
        if (entry.isGlobal) {
            if (HasPadResult(entry.key))
                entry.newColor := GetPadResult(entry.key)
            entry.influenceColor := GetPadInfluence(entry.key)
            entry.paletteLayout := true
            entry.dotColor := GetStickyPaletteDotColor(entry.key)
        } else {
            entry.newColor := GetPadResult(entry.key)
            entry.influenceColor := GetPadInfluence(entry.key)
            entry.paletteLayout := true
            entry.dotColor := GetStickyPaletteDotColor(entry.key)
        }
    }

    for entry in entries {
        entry.color := NormalizeStickyHexColor(entry.color)
        if (entry.newColor != "") {
            entry.newColor := NormalizeStickyHexColor(entry.newColor)
            if (entry.newColor = entry.color && entry.influenceColor = "")
                entry.newColor := ""
        }
        if (entry.influenceColor != "")
            entry.influenceColor := NormalizeStickyHexColor(entry.influenceColor)
        if (entry.dotColor != "")
            entry.dotColor := NormalizeStickyHexColor(entry.dotColor)
    }

    groups := Map()
    for entry in entries {
        if (!groups.Has(entry.category))
            groups[entry.category] := []
        groups[entry.category].Push(entry)
    }
    for category, items in groups {
        brushGroups := Map(), brushOrder := []
        for entry in items {
            if (!brushGroups.Has(entry.brushKey)) {
                brushGroups[entry.brushKey] := []
                brushOrder.Push(entry.brushKey)
            }
            brushGroups[entry.brushKey].Push(entry)
        }
        ordered := []
        for brushKey in brushOrder
            for entry in brushGroups[brushKey]
                ordered.Push(entry)
        groups[category] := ordered
    }

    categories := []
    if (groups.Has("Global"))
        categories.Push("Global")
    for category in ["Oil", "ExpressOil", "Watercolor", "Ink", "Pencil", "Pastel", "Marker", "Airbrush"] {
        if (groups.Has(category))
            categories.Push(category)
    }
    for category, items in groups {
        if (category != "Global"
            && category != "Oil" && category != "ExpressOil" && category != "Watercolor"
            && category != "Ink" && category != "Pencil" && category != "Pastel"
            && category != "Marker" && category != "Airbrush")
            categories.Push(category)
    }
    return {entries: entries, groups: groups, categories: categories}
}

CalculateBigStickyLayout(entriesData, mon, centerOnFirstShow)
{
    global BigStickyLayout, BigStickyX, BigStickyY, StickyGlobalTileKey, GlobalKeys, LiveZoneEnabled

    tileSize := UiPadSize(), tileGap := UiBigGap(), labelH := UiBigLabelH(), nameH := UiBigNameH()
    liveH := LiveZoneEnabled ? UiLiveZoneH() : 0      ; the live zone under each pad (option Live zone)
    stripW := UiStripW() + UiStripGap()               ; room for the command strip + its gap
    layout := BigStickyLayout
    workW := mon.r - mon.l, workH := mon.b - mon.t
    if (layout = "Auto") {
        hCandidate := BuildBigStickyPositions(entriesData.groups, entriesData.categories, "Horizontal", BigStickyX, BigStickyY
            , mon, tileSize, tileGap, labelH, nameH, liveH, stripW)
        vCandidate := BuildBigStickyPositions(entriesData.groups, entriesData.categories, "Vertical", BigStickyX, BigStickyY
            , mon, tileSize, tileGap, labelH, nameH, liveH, stripW)
        hFits := hCandidate.width <= workW && hCandidate.height <= workH
        vFits := vCandidate.width <= workW && vCandidate.height <= workH
        if (hFits && ((workW >= workH) || !vFits))
            layout := "Horizontal"
        else if vFits
            layout := "Vertical"
        else
            layout := (workW >= workH) ? "Horizontal" : "Vertical"
    }
    layoutData := BuildBigStickyPositions(entriesData.groups, entriesData.categories, layout, BigStickyX, BigStickyY
        , mon, tileSize, tileGap, labelH, nameH, liveH, stripW)
    if (layout = "Horizontal") {
        while (layoutData.height > workH && BigStickyX > mon.l) {
            nextX := Max(mon.l, BigStickyX - tileSize - tileGap)
            if (nextX = BigStickyX)
                break
            BigStickyX := nextX
            layoutData := BuildBigStickyPositions(entriesData.groups, entriesData.categories, layout, BigStickyX, BigStickyY
                , mon, tileSize, tileGap, labelH, nameH, liveH, stripW)
        }
    } else {
        while (layoutData.width > workW && BigStickyY > mon.t) {
            nextY := Max(mon.t, BigStickyY - (tileSize + nameH + liveH + tileGap))
            if (nextY = BigStickyY)
                break
            BigStickyY := nextY
            layoutData := BuildBigStickyPositions(entriesData.groups, entriesData.categories, layout, BigStickyX, BigStickyY
                , mon, tileSize, tileGap, labelH, nameH, liveH, stripW)
        }
    }
    groupW := layoutData.width, groupH := layoutData.height
    for globalKey in GlobalKeys {
        globalPos := layoutData.tiles[globalKey]
        groupW := Max(groupW, globalPos.x + tileSize)
        groupH := Max(groupH, globalPos.y + UiPadSize() + liveH + 1)
    }
    if (centerOnFirstShow) {
        BigStickyX := mon.l + Max(0, (workW - groupW) // 2)
        BigStickyY := mon.t + Max(0, (workH - groupH) // 2)
    } else {
        if (layout = "Vertical")
            BigStickyX := groupW <= workW ? Max(mon.l, Min(BigStickyX, mon.r - groupW)) : mon.l
        else
            BigStickyX := Max(mon.l, Min(BigStickyX, mon.r - UiBigBlockW()))
        BigStickyY := groupH <= workH ? Max(mon.t, Min(BigStickyY, mon.b - groupH)) : mon.t
    }
    layoutData.tileSize := tileSize
    layoutData.nameH := nameH
    layoutData.groupW := groupW
    layoutData.groupH := groupH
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
    global BigStickyWindows, BigStickyHwndKeys, BigStickyDots, BigStickyPositions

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
        if BigStickyHwndKeys.Has(surface.hwnd)
            BigStickyHwndKeys.Delete(surface.hwnd)
        DestroyBigStickySurface(surface)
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
    global BigStickyX, BigStickyY, BigStickyLabelWindows, BigStickyLabels, BigStickyLiveZones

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
        BigStickyLabels[lbl.Hwnd] := position.key
    }
    for position in layoutData.names {
        id := "name|" . position.key
        activeLabels[id] := true
        lbl := GetBigStickyLabelWindow(id)
        ShowLabelWindow(lbl, BigStickyX + position.x, BigStickyY + position.y
            , layoutData.tileSize, layoutData.nameH, position.text)
        BigStickyLabels[lbl.Hwnd] := position.key
    }
    ; Live zones (option Live zone): glued under each pad, filled with its live color (rule: PadClickZone).
    ; Kept out of BigStickyLabels: a click on a live zone is not a click on the pad's name.
    if (layoutData.liveH > 0) {
        for key, pos in layoutData.tiles {
            id := "live|" . key
            activeLabels[id] := true
            lbl := GetBigStickyLabelWindow(id)
            zone := {key: key, gui: lbl, x: BigStickyX + pos.x, y: BigStickyY + pos.y + layoutData.tileSize
                , w: layoutData.tileSize, h: layoutData.liveH}
            BigStickyLiveZones[lbl.Hwnd] := zone
            ShowLabelWindow(lbl, zone.x, zone.y, zone.w, zone.h, "", false, false
                , PadClickZone(GetPadState(key), "live").color)
        }
    }
    unusedLabels := []
    for id, lbl in BigStickyLabelWindows {
        if !activeLabels.Has(id)
            unusedLabels.Push(id)
    }
    for id in unusedLabels {
        lbl := BigStickyLabelWindows[id]
        if BigStickyLabels.Has(lbl.Hwnd)
            BigStickyLabels.Delete(lbl.Hwnd)
        if BigStickyLiveZones.Has(lbl.Hwnd)
            BigStickyLiveZones.Delete(lbl.Hwnd)
        DestroyLabelWindow(lbl)
        BigStickyLabelWindows.Delete(id)
    }
}

UpdateBigStickyTiles(entries, layoutData)
{
    global BigStickyWindows, BigStickyHwndKeys, BigStickyDots, BigStickyPositions
    global BigStickyBadgeWindows, BigStickyLabels, BigStickyLabelGui
    global BigStickyX, BigStickyY, ActiveStickyKey, BigStickyZDirty, GlobalTileSelected

    activeOrdinals := Map()
    for entry in entries {
        pos := layoutData.tiles[entry.key]
        if !BigStickyWindows.Has(entry.key) {
            surface := CreateBigStickySurface(entry.key, entry.color, BigStickyX + pos.x
                , BigStickyY + pos.y, layoutData.tileSize)
            BigStickyWindows[entry.key] := surface
            BigStickyHwndKeys[surface.hwnd] := entry.key
        } else {
            surface := BigStickyWindows[entry.key]
        }
        surface.x := BigStickyX + pos.x, surface.y := BigStickyY + pos.y
        if ((surface.tint != entry.color || surface.newTint != entry.newColor
            || !surface.HasOwnProp("influenceTint") || surface.influenceTint != entry.influenceColor
            || !surface.HasOwnProp("paletteLayout") || surface.paletteLayout != entry.paletteLayout
            || surface.bg != GetStickyBackground())
        && !RenderBigStickySurface(surface, entry.color, entry.newColor
            , entry.influenceColor, entry.paletteLayout))
            throw Error("Could not update Big Sticky color surface.")
        surface.gui.Move(surface.x - surface.margin, surface.y - surface.margin)
        surface.gui.Show("NoActivate")

        if !BigStickyDots.Has(entry.key)
            BigStickyDots[entry.key] := CreateBigStickyDot(entry, surface.x, surface.y, layoutData.tileSize)
        dot := BigStickyDots[entry.key]
        dot.x := surface.x, dot.y := surface.y
        UpdateBigStickyDot(dot, entry)
        BigStickyPositions[entry.key] := pos

        ordinalText := entry.isGlobal ? "G" . GetGlobalOrdinal(entry.key) : entry.label      ; Global: the letter G in the same square
        if (ordinalText != "") {
            activeOrdinals[entry.key] := true
            if !BigStickyBadgeWindows.Has(entry.key)
                BigStickyBadgeWindows[entry.key] := CreateLabelWindow()      ; clickable: served by the Big gestures
            badge := BigStickyBadgeWindows[entry.key]
            ShowBadgeWindow(badge, BigStickyX + pos.x + UiS(4), BigStickyY + pos.y + UiS(3), ordinalText
                , entry.isGlobal ? GetGlobalBadgeState(entry.key) : (entry.key = ActiveStickyKey ? 1 : 0))
            BigStickyLabels[badge.Hwnd] := entry.key
        }
    }
    for key, badge in BigStickyBadgeWindows {
        if !activeOrdinals.Has(key) {
            try badge.Hide()
            if BigStickyLabels.Has(badge.Hwnd)
                BigStickyLabels.Delete(badge.Hwnd)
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
    global BigStickyWindows, BigStickyDots, BigStickyLabelGui, BigStickyCommandGui, BigStickyLabelWindows
    global BigStickyBadgeWindows
    global BigStickyHoverTipVisible, BigStickyZDirty, BigStickyHoverActionTipVisible, BigStickyHoverKey, BigStickyHoverAction
    global MiniPadVisible
    if (IsBigStickyGestureActive())
        return          ; never hide the pads (or destroy the drag guard) while one is being dragged
    HideBigStickyDragGuard()
    ; Mini mode refreshes call this every few hundred ms: while the Mini pad is shown, the shared
    ; command tooltip belongs to the Mini strip and must not be reset here.
    if (!MiniPadVisible) {
        SetTimer TrackBigStickyHover, 0
        SetTimer ShowBigStickyHoverTip, 0
        if (BigStickyHoverTipVisible || BigStickyHoverActionTipVisible)
            HideBigStickyHoverTip()
        BigStickyHoverTipVisible := false, BigStickyHoverActionTipVisible := false
        BigStickyHoverKey := "", BigStickyHoverAction := ""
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

RefreshStickyTileRow()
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

    ; Anchored on the Rebelle window (like Big): the reference panel is no longer needed.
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
    global StickyBrushInfo, StickyGlobalTileKey
    global MiniStickyOrdinals, GlobalKeys

    MiniStickyOrdinals := Map()
    entries := []
    signature := "mini|"      ; never empty: the palette and its pads stay up even with no Sticky
    presetOrdinals := Map()
    for globalKey in GlobalKeys {            ; the Globals are tiles too, in the "Global" group (first), numbered by position
        ordinal := GetGlobalOrdinal(globalKey)
        globalColor := StrUpper(NormalizeStickyHexColor(GetGlobalColor(globalKey)))
        MiniStickyOrdinals[globalKey] := ordinal
        entries.Push({key: globalKey, color: globalColor, category: "Global", brushKey: ""
            , label: String(ordinal), brushName: ordinal = 1 ? "Global" : ""})
        signature .= StrLen(globalKey) . ":" . globalKey . "::" . globalColor . ":Global:" . (ordinal = 1 ? "Global" : "") . "|"
    }
    for key in GetStickyKeys() {
        color := GetStickyOriginColor(key)
        info := StickyBrushInfo[key]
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
    grouped := MiniCategoryGroups(entries)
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
        ; (category and brush-name labels are not controls any more: see the label windows below)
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

#HotIf ColorDragActive

~*LButton Up::
{
    FinishColorDragTracking()
}

#HotIf

#HotIf WinActive("ahk_group " . NavWinExe) and !IsMouseOverStickyTile()

~LButton Up::
{
    global SyncAwaitingGesture, IgnorePanelRefreshUntil

    if (SyncAwaitingGesture && A_TickCount < IgnorePanelRefreshUntil)
        return

    SetTimer PanelInteractionRefresh, -100
}

#HotIf

; Sticky color spread with the live zone on: leaving a Sticky for an anodyne brush, the marked Global
; takes the Sticky's live (rule: PadTakeLive); its other zones stay as they are.
SpreadStickyLiveToGlobal(stickyKey)
{
    global StickyGlobalTileKey

    if (!IsGlobalKey(StickyGlobalTileKey) || stickyKey = "" || !HasStickyOrigin(stickyKey))
        return false
    old := GetPadState(StickyGlobalTileKey)
    next := PadTakeLive(old, GetPadState(stickyKey))
    if (next.live = old.live)
        return false
    ApplyPadState(StickyGlobalTileKey, old, next)
    SaveStickyPresets()
    ShowMiniPadLiveZones()
    return true
}

ExitStickyAfterBrushCategoryClick()
{
    global ActiveStickyKey, StickySequenceActive, ReturnGlobalColor
    global SpreadStickyColorEnabled, SpreadExitColor, CachedBrushInfo
    global GlobalTileSelected, LiveZoneEnabled

    key := ActiveStickyKey
    if (key = "" || !HasStickyOrigin(key))
        return

    SpreadExitColor := ""
    TryReadCurrentHex(&SpreadExitColor)
    if (!SpreadStickyColorEnabled && ReturnGlobalColor != "") {
        brush := IsObject(CachedBrushInfo) ? CachedBrushInfo : {name: "selected brush"}
        ApplyReturnGlobalColor(brush, ReturnGlobalColor)
    } else if (SpreadStickyColorEnabled && LiveZoneEnabled) {
        SpreadStickyLiveToGlobal(key)
    } else if (SpreadStickyColorEnabled && RegExMatch(SpreadExitColor, "i)^[0-9a-f]{6}$")) {
        SetGlobalSpreadColor(SpreadExitColor)
    }

    ActiveStickyKey := ""
    ClearLeftSticky()
    StickySequenceActive := false
    ReturnGlobalColor := ""
    SelectGlobalOnAnodyne()                 ; the sticky is left: back on the last Global
    RefreshStickyTileRow()
    ; keep the periodic timer: a negative period would turn it into a one-shot and stop the sync
    SetTimer SyncDotColor, 450
}

; =====================================
; WATCHDOG
; =====================================
Watchdog()
{
    static wasActive := false, hotkeysSuspended := false, lastActive := 0
    global NavWinExe, DotGui, LastDotSyncKey

    hwnd := WinActive("ahk_group " . NavWinExe)
    if (IsPointerButtonDown() || IsBigStickyGestureActive())
        return
    if (!hwnd) {
        HideStickyTileGui()
        HideBigStickyGroup()
        if (wasActive) {
            wasActive := false
            lastActive := 0
            SetTimer Watchdog, 100
            SetTimer SyncDotColor, 0
            SetTimer BigStickyPollClick, 0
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
        SetTimer SyncDotColor, 450
        SetTimer BigStickyPollClick, 30
    }

    if (IsPointerButtonDown() || IsBigStickyGestureActive())
        return

    RefreshStickyTileRow()
    if (hwnd != lastActive) {
        lastActive := hwnd
        RefreshUiAState(hwnd)
    }
}

IsLButtonDown()
{
    return GetKeyState("LButton") || GetKeyState("LButton", "P")
        || ((DllCall("user32\GetAsyncKeyState", "Int", 0x01, "Short") & 0x8000) != 0)
}

; True while a Big pad is being dragged. Uses the logical button state too: with a pen the physical state
; (IsPointerButtonDown) can read "up" during the whole drag.
IsBigStickyGestureActive()
{
    global BigStickyGestureKey

    return BigStickyGestureKey != "" && IsLButtonDown()
}

IsPointerButtonDown()
{
    return GetKeyState("LButton", "P")
        || GetKeyState("RButton", "P")
        || GetKeyState("MButton", "P")
}

StartColorDragTracking()
{
    global ColorDragActive, ColorDragLastHex, ColorDragBannerShown
    global ColorDragStartX, ColorDragStartY, ColorDragMoved, ColorDragSawButtonDown
    global ColorDragTarget, GlobalColorBase

    if (ColorDragActive)
        FinishColorDragTracking()
    target := GetColorDragTarget()
    if (target = "")
        return
    ColorDragTarget := target
    GlobalColorBase := GetGlobalColor(StickyGlobalTileKey)

    logicalButtonDown := GetKeyState("LButton")
    physicalButtonDown := GetKeyState("LButton", "P")
    MouseGetPos &ColorDragStartX, &ColorDragStartY
    EnsureHexElement()
    ColorDragLastHex := StrUpper(ReadHexColorFast())
    ColorDragBannerShown := false
    ColorDragMoved := false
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

    UpdateBigStickyColorFromHex(color)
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
    global GlobalColorBase, StickyGlobalTileKey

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
        UpdateBigStickyColorFromHex(StrUpper(ReadHexColorFast()), true)
        UpdateMiniPadColor(StrUpper(ReadHexColorFast()), true)
    }

    if (GlobalColorBase != "") {
        wasSplit := NormalizeStickyHexColor(GlobalColorBase) != NormalizeStickyHexColor(GetGlobalColor(StickyGlobalTileKey))
        GlobalColorBase := ""
        if (wasSplit)
            UpdateBigStickyColor(StickyGlobalTileKey, GetGlobalColor(StickyGlobalTileKey))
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
    global GlobalTileSelected, ActiveStickyKey, StickyBrushInfo

    if (GlobalTileSelected || !IsObject(brush) || ActiveStickyKey = ""
        || !HasStickyOrigin(ActiveStickyKey) || !StickyBrushInfo.Has(ActiveStickyKey))
        return ""
    ; the original brush selected in its category is not a Sticky (only its Favorites copy is)
    if (brush.HasOwnProp("nameSource") && brush.nameSource = "list")
        return ""

    info := StickyBrushInfo[ActiveStickyKey]
    return StickyInfoMatchesBrushKey(info, brush.key) ? ActiveStickyKey : ""
}

SetMiniPadSource(key)
{
    global MiniPadSourceKey
    global MiniPadTintColor
    global LastDotSyncKey, MiniPadLastDotColor, MiniPadLastDotAppliedColor

    ; The Sticky pad only follows Stickies: Global (and anodyne brushes) leave it as it is.
    if (key = "" || !HasStickyOrigin(key) || !HasStickyValues(key))
        return
    MiniPadSourceKey := key
    MiniPadTintColor := GetStickyPaletteDotColor(key)
    LastDotSyncKey := ""       ; the dot is rebuilt only if its colors really differ (see MoveDotToPad)
    RegisterMiniPadSurface()
}

GetMiniPadValues(&color, &water, &opacity)
{
    global MiniPadSourceKey, MiniPadTintColor, ActiveStickyKey

    if (MiniPadSourceKey = "" || !HasStickyOrigin(MiniPadSourceKey) || !HasStickyValues(MiniPadSourceKey)) {
        ; The bound Sticky is gone: take the active one, otherwise the pad stays empty
        MiniPadSourceKey := (ActiveStickyKey != "" && HasStickyOrigin(ActiveStickyKey)
            && HasStickyValues(ActiveStickyKey)) ? ActiveStickyKey : ""
        MiniPadTintColor := MiniPadSourceKey != "" ? GetStickyPaletteDotColor(MiniPadSourceKey) : ""
    }
    if (MiniPadSourceKey = "") {
        color := "808080", water := 50, opacity := 100       ; neutral, no dot
        return
    }
    color := GetStickyPaletteDotColor(MiniPadSourceKey)      ; the dot color of a Big pad
    values := GetPadValues(MiniPadSourceKey)
    water := values.water
    opacity := values.opacity
}

UpdateBigStickyColorFromHex(color, commit := false)
{
    global StickyDisplayMode, CachedBrushInfo, StickyGlobalTileKey, GlobalTileSelected

    ; Same in Big and Mini: the Sticky / Global pads follow the color panel while it is dragged
    if (!RegExMatch(color, "i)^[0-9a-f]{6}$")
        || !IsObject(CachedBrushInfo) || IsBigInfluenceActive())     ; not during an influence drag
        return

    color := StrUpper(color)
    ; The pad in use: the Sticky of the brush, or the selected Global of an anodyne brush
    padKey := GetPadInUse(CachedBrushInfo)
    if (padKey != "")
        SetStickyPaletteResult(padKey, color, commit, true)
}

SetStickyPaletteResult(key, color, commit := false, replaceInfluence := false)
{
    global StickyGlobalTileKey

    if (key = StickyGlobalTileKey)
        return SetGlobalPaletteResult(color, commit, replaceInfluence)
    if (!HasStickyOrigin(key))
        return false
    return SetPaletteResultCore(key, color, GetStickyOriginColor(key), commit, replaceInfluence)
}

SetGlobalPaletteResult(color, commit := false, replaceInfluence := true)
{
    global StickyGlobalTileKey

    if (!RegExMatch(color, "i)^[0-9a-f]{6}$"))
        return false
    key := StickyGlobalTileKey
    return SetPaletteResultCore(key, color, GetGlobalColor(key), commit, replaceInfluence)
}

; ---- Influence color of a pad: the only place that touches StickyInfluenceColors ----
HasPadInfluence(key)
{
    global StickyInfluenceColors
    return StickyInfluenceColors.Has(key)
}

GetPadInfluence(key)
{
    global StickyInfluenceColors
    return StickyInfluenceColors.Has(key) ? StickyInfluenceColors[key] : ""
}

SetPadInfluence(key, color)
{
    global StickyInfluenceColors
    StickyInfluenceColors[key] := color
}

ClearPadInfluence(key)
{
    global StickyInfluenceColors
    if (StickyInfluenceColors.Has(key))
        StickyInfluenceColors.Delete(key)
}

; ---- Result color (the mix) of a pad: the only place that touches StickyPaletteResults ----
HasPadResult(key)
{
    global StickyPaletteResults
    return StickyPaletteResults.Has(key)
}

GetPadResult(key)
{
    global StickyPaletteResults
    return StickyPaletteResults.Has(key) ? StickyPaletteResults[key] : ""
}

SetPadResult(key, color)
{
    global StickyPaletteResults
    StickyPaletteResults[key] := color
}

ClearPadResult(key)
{
    global StickyPaletteResults
    if (StickyPaletteResults.Has(key))
        StickyPaletteResults.Delete(key)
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

; Edit / update / new Sticky: the pad becomes single-colored with this color as its origin (rule: PadEditOrigin).
; The dot takes the color and the palette selection is dropped.
ApplyPadEdit(key, color)
{
    global StickyPaletteSelectionKey, StickyPaletteSelectionColor

    old := GetPadState(key)
    ApplyPadState(key, old, PadEditOrigin(old, color))
    RememberStickyPaletteDotColor(key, color)
    if (StickyPaletteSelectionKey = key)
        StickyPaletteSelectionKey := "", StickyPaletteSelectionColor := ""
}

; Influence drag (each step and the release): the pad keeps the influence color and its result is the mix
; (rule: PadInfluenceMix); the target zone becomes the result.
ApplyPadInfluenceMix(key, influence, mix)
{
    old := GetPadState(key)
    ApplyPadState(key, old, PadInfluenceMix(old, influence, mix))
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

; ---- Dot color of a pad (Sticky or Global): the only place that touches StickyPaletteDotColors ----
HasPadDotColor(key)
{
    global StickyPaletteDotColors
    return StickyPaletteDotColors.Has(key)
}

GetPadDotColor(key)
{
    global StickyPaletteDotColors
    return StickyPaletteDotColors.Has(key) ? StickyPaletteDotColors[key] : ""
}

SetPadDotColor(key, color)
{
    global StickyPaletteDotColors
    StickyPaletteDotColors[key] := color
}

ClearPadDotColor(key)
{
    global StickyPaletteDotColors
    if (StickyPaletteDotColors.Has(key))
        StickyPaletteDotColors.Delete(key)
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

; A color change made in Rebelle (color panel, Alt + click on the canvas, HEX field) lands here.
;
; Where the color comes from: RebelleHost.ahk reads the HEX field by UIA (ReadHexColorFast / TryReadCurrentHex)
; and writes it back (ApplyGlobalColor / ApplyStickyColor). Callers, all in this file:
;   - TrackColorDrag (every 25 ms while the color panel is dragged) -> UpdateBigStickyColorFromHex
;   - SyncPadColorFromRebelle (from the sync of Watchdog), for the pad in use: a Sticky, or the Global of an anodyne brush
; Two readers see the same change, so every branch below must give the same result when called twice
; with the same color. The color taken is noted (NoteRebelleColorWritten): the sync does not take it again.
; Live zone targeted (zone "live"): only the live color changes (PadColorChange).
;
; The pad has three zones: origin (O) | result (R) | influence (I) (35 / 35 / 30, PadRender.ahk).
; The decision is made by PadColorChange (PadModel.ahk). The zone clicked last (PadTargetZone, set by
; SelectStickyPaletteColor; the dot shows which color is the current one) decides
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
    global StickyPaletteSelectionKey, StickyPaletteSelectionColor

    if (!RegExMatch(color, "i)^[0-9a-f]{6}$"))
        return false
    color := StrUpper(color)
    ; a real change of color ends the selection made by a click on a zone
    if (StickyPaletteSelectionKey = key)
        StickyPaletteSelectionKey := "", StickyPaletteSelectionColor := ""

    old := GetPadState(key)
    ApplyPadState(key, old, PadColorChange(old, color, replaceInfluence))
    NoteRebelleColorWritten(color)      ; taken: the sync must not see it as a new change
    RememberStickyPaletteDotColor(key, color)
    if (commit)
        SaveStickyPresets()
    UpdateBigStickyColor(key, color)
    return true
}

SetGlobalSpreadColor(color)
{
    if (!RegExMatch(color, "i)^[0-9a-f]{6}$"))
        return false
    return SetGlobalPaletteResult(color, true, true)
}

; ---- Rebelle color -> pad in use: one path for a Sticky and a Global ------------------------------
; The pad in use: the Sticky of the brush, else (anodyne brush) the selected Global. "" = none.
GetPadInUse(brush)
{
    global GlobalTileSelected, StickyGlobalTileKey

    if (!IsObject(brush))
        return ""
    stickyKey := GetStickyModeKey(brush)
    if (stickyKey != "")
        return HasStickyOrigin(stickyKey) ? stickyKey : ""
    return (GlobalTileSelected && IsGlobalKey(StickyGlobalTileKey)) ? StickyGlobalTileKey : ""
}

; A color written to Rebelle by BrushPad (RebelleHost: ApplyStickyColor, ApplyGlobalColor...) or already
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
    if (!PadIsHexColor(hex) || IsBigInfluenceActive())
        return false
    hex := StrUpper(hex)
    padKey := GetPadInUse(brush)
    sampleKey := (padKey != "") ? padKey . "|" . brush.key : ""
    if (!ReadPadColorChange(sampleKey, hex))
        return false
    return SetStickyPaletteResult(padKey, hex, true, true)        ; a Global key goes to SetGlobalPaletteResult
}

; Maps the name of the selected Favorites item back to the brush identity stored with its Sticky.
FindStickyIdentityByFavoriteName(category, favoriteName)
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
            return info
    }
    return ""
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

    color := color != "" ? NormalizeStickyHexColor(color) : ReadHexColorFast()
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

; =====================================
; COLOR DOT RENDERING & SYNC
; =====================================
; (the dot window itself: DotWindow.ahk)
SyncDotColor()
{
    static lastPropsRefresh := 0, lastSyncTick := 0, lastSyncSerial := -1, lastSeenSticky := ""
    global SyncIdleSafetyMs
    global NavWinExe, DotGui, DotDiameter, LastDotVisible, LastDotX, LastDotY, HexEl
    global PureColor, AppliedColor, SyncAwaitingGesture
    global SyncExpectedWater, SyncExpectedOpacity, SyncExpectedToolId, LastToolId
    global LastObservedBrushKey
    global SpreadStickyColorEnabled, StickySequenceActive, ReturnGlobalColor
    global LastDotSyncKey, RecallDepth, RecallSerial, GlobalTileSelected
    global MiniPadSourceKey, MiniPadTintColor
    global MiniPadLastDotColor, MiniPadLastDotAppliedColor
    global LiveZoneEnabled
    global CachedBrushInfo, CachedBrushHwnd, CachedBrushPanelHwnd
    global LastBrushCheck, LastBrushSearch, BrushReadFailed, LastCmdBrushKnown
    global ActiveStickyKey
    global SpreadExitColor, StickyDisplayMode
    global StickyPaletteSelectionKey, StickyPaletteSelectionColor
    global StickyHoldActive, StickyHoldBrushKey, StickyHoldTempKey, StickyHoldReleasedTick, StickyHoldGraceMs

    if (!WinActive("ahk_group " . NavWinExe) || IsPointerButtonDown()
        || IsBigStickyGestureActive() || RecallDepth > 0)
        return

    hwnd := GetNavWindowHwnd()
    if (!hwnd)
        return

    ; Nothing can have changed without a physical input (click, key, pen) since the last read: skip the UIA
    ; reads. Any pending state, a recall, or SyncIdleSafetyMs elapsed forces a read.
    sinceSync := A_TickCount - lastSyncTick
    if (lastSyncTick && HexEl && IsObject(CachedBrushInfo) && hwnd = CachedBrushHwnd
        && !SyncAwaitingGesture && RecallSerial = lastSyncSerial && !PropsElementsMissing()
        && sinceSync < SyncIdleSafetyMs && A_TimeIdlePhysical >= sinceSync)
        return
    lastSyncTick := A_TickCount
    lastSyncSerial := RecallSerial

    if (!HexEl)
        EnsureHexElement()

    if (PropsElementsMissing() && A_TickCount - lastPropsRefresh >= 1000) {
        EnsurePropsElements()
        lastPropsRefresh := A_TickCount
    }

    if (SyncAwaitingGesture) {
        if (LastToolId != SyncExpectedToolId) {
            SyncAwaitingGesture := false
        } else if (SyncExpectedWater < 0 || SyncExpectedOpacity < 0) {
            return
        } else {
            try {
                currentWater := WaterEl ? Integer(WaterEl.Value) : SyncExpectedWater   ; no Water field
                currentOpacity := Integer(OpacityEl.Value)
                if (currentWater = SyncExpectedWater && currentOpacity = SyncExpectedOpacity) {
                    SyncAwaitingGesture := false
                } else {
                    return
                }
            } catch {
                return
            }
        }
    }

    ; A sticky recall can interrupt this tick (UIA calls are slow). If one ran meanwhile,
    ; the brush/hex values read here are stale: drop this tick instead of acting on them.
    startSerial := RecallSerial
    previousToolId := LastToolId
    panelCacheInvalid := !IsObject(CachedBrushInfo)
        || !CachedBrushPanelHwnd || !WinExist("ahk_id " . CachedBrushPanelHwnd)
    if (hwnd != CachedBrushHwnd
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
    brush := CachedBrushInfo
    ; The command strip only needs to know whether a brush is known: refresh it when that changes.
    cmdBrushKnown := IsObject(brush) && !BrushReadFailed
    if (cmdBrushKnown != LastCmdBrushKnown) {
        LastCmdBrushKnown := cmdBrushKnown
        RefreshStickyCmdStrips()
    }
    if (PropsElementsMissing() && (LastToolId != previousToolId || A_TickCount - lastPropsRefresh >= 1000)) {
        EnsurePropsElements()
        lastPropsRefresh := A_TickCount
    }

    if (RecallDepth > 0 || RecallSerial != startSerial)
        return
    ; A key held down in Rebelle switched to another tool (eraser...): the sticky / Global was kept.
    ; Settle it now: back on the original brush = nothing was lost; key released but still another
    ; brush for a while = it was a real change, leave the sticky as usual.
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
            RefreshStickyTileRow()
        }
    }
    originalSelected := IsObject(brush) && ActiveStickyKey != "" && HasStickyOrigin(ActiveStickyKey)
        && brush.HasOwnProp("nameSource") && brush.nameSource = "list" && A_TickCount - LastRecallTick > 2000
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
            RefreshStickyTileRow()
    }
    ; Back on the brush of the sticky we left (e.g. with B after another tool): bring it back as it was
    if (IsObject(LeftSticky) && IsObject(brush) && ActiveStickyKey = "" && !StickyHoldActive)
        TryReturnToLeftSticky(brush)
    newPureColor := ReadHexColorFast()
    if (RecallDepth > 0 || RecallSerial != startSerial)
        return
    currentStickyId := GetStickyModeKey(brush)
    ; The Sticky pad follows the active Sticky only (an anodyne brush leaves it as it was)
    if (StickyDisplayMode = "Mini" && currentStickyId != "" && currentStickyId != lastSeenSticky) {
        lastSeenSticky := currentStickyId
        SetMiniPadSource(currentStickyId)
    }
    if (StickyDisplayMode = "Mini" && currentStickyId != "" && currentStickyId = MiniPadSourceKey
        && RegExMatch(newPureColor, "i)^[0-9a-f]{6}$") && !IsBigInfluenceActive())
        MiniPadTintColor := GetStickyPaletteDotColor(currentStickyId)
    ; A color changed in Rebelle goes to the pad in use, Sticky or Global (one path, same rules)
    refreshStickySquares := SyncPadColorFromRebelle(brush, newPureColor)
    if (IsObject(brush) && currentStickyId = "")
        SpreadExitColor := ""
    if refreshStickySquares
        RefreshStickyTileRow()
    if (LiveZoneEnabled)
        ShowPadLiveZones()                  ; repainted only when a live color changed
    if (StickyDisplayMode = "Big" || !MiniPadVisible) {
        ; No pad (Big mode, or palette hidden): no dot to position.
        if (DotGuiWindowExists())
            DotGui.Hide()
        LastDotSyncKey := ""
        return
    }

    GetMiniPadValues(&padColor, &padWater, &padOpacity)
    if (MiniPadSourceKey = "") {           ; no Sticky bound yet: the Sticky pad shows no dot
        if (DotGuiWindowExists())
            DotGui.Hide()
        LastDotSyncKey := ""
        return
    }
    padColor := StrUpper(NormalizeStickyHexColor(padColor))
    padAppliedColor := BlendColorWithWhite(padColor, padOpacity)
    if (!DotGuiWindowExists())
        CreateDotGui(padColor, padAppliedColor, false)
    else if (padColor != MiniPadLastDotColor || padAppliedColor != MiniPadLastDotAppliedColor) {
        PaintDotWindow(DotGui.Hwnd, padColor, padAppliedColor)        ; in place, no new window
        MiniPadLastDotColor := padColor
        MiniPadLastDotAppliedColor := padAppliedColor
    }

    UpdateMiniPadColor(padColor)
    syncKey := MiniPadSourceKey . "|" . padWater . "|" . padOpacity . "|" . padColor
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
; SetStickyPaletteResult, the call the sync makes too: Simple = influence; Multi = the zone targeted last
; (origin / influence); never the mix. Same code for Big, Mini and Global.
GetStickySourceColor(key)
{
    global StickyGlobalTileKey

    if (IsGlobalKey(key))
        return GetStickyPaletteDotColor(key)
    return GetStickyOriginColor(key)
}

GetStickyPadValues(key, &water, &opacity)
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
    GetStickyPadValues(key, &water, &opacity)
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

; Writes water / opacity into a pad's stored values and moves its dot (the drag and the pipette share it).
SetPadValues(key, water, opacity)
{
    StorePadValues(key, water, opacity)
    if (IsGlobalKey(key)) {
        entry := {key: key, color: GetGlobalColor(key)
            , newColor: GetPadResult(key)
            , influenceColor: GetPadInfluence(key)
            , paletteLayout: true, dotColor: GetStickyPaletteDotColor(key)
            , water: water, opacity: opacity}
    } else {
        entry := {key: key, color: GetStickyOriginColor(key)
            , newColor: GetPadResult(key)
            , dotColor: GetStickyPaletteDotColor(key), water: water, opacity: opacity}
    }
    bigDot := GetBigPadDot(key)
    if IsObject(bigDot) {
        UpdateBigStickyDot(bigDot, entry)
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
    global ActiveStickyKey, StickyGlobalTileKey, GlobalTileSelected
    global RecallDepth, RecallSerial, WaterEl, OpacityEl, LastToolId

    color := StrUpper(NormalizeStickyHexColor(color))
    if (!RegExMatch(color, "i)^[0-9a-f]{6}$") || RecallDepth > 0 || IsBigInfluenceActive())
        return
    hwnd := GetNavWindowHwnd()
    if (!hwnd)
        return
    ; Receiving pad: the selected Sticky, else Global when selected, else none (only Rebelle changes)
    key := (ActiveStickyKey != "" && HasStickyOrigin(ActiveStickyKey)) ? ActiveStickyKey
        : (GlobalTileSelected ? StickyGlobalTileKey : "")
    RecallDepth += 1
    try {
        brush := GetCurrentBrushInfo(hwnd, true)
        target := IsObject(brush) ? brush : {name: "the current tool", category: ""}
        if (!ApplyStickyColor(target, color))     ; a tool without color field says so, the pad is left alone
            return
        if (key != "")
            SetStickyPaletteResult(key, color, true, true)
        if (opacity >= 0) {
            if (key != "") {
                ; a source or a target without Water keeps the target's water
                pipetteTarget := GetPadValues(key)
                water := PadPipetteWater(water, pipetteTarget.water, key = StickyGlobalTileKey || HasStickyValues(key))
                SetPadValues(key, water, opacity)
            }
			; bind the fields of THIS tool first (as the sticky drag does), then write; water 0 = not written
            ; category from the brush, else from the current tool id (anodyne brush: no brush info)
            cat := IsObject(brush) ? brush.category : ""
            if (cat = "" && RegExMatch(LastToolId, "PanelControls(?:Combined|Horizontal|Vertical)_(.+)$", &m))
                cat := m[1]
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
        SetTimer RefreshStickySyncLight, -1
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
    global LeftSticky, LeftStickyMaxAgeMs, StickyBrushInfo, ActiveStickyKey, ActiveStickyByBrush
    global StickySequenceActive, ReturnGlobalColor, StickyGlobalTileKey
    global StickyPaletteSelectionKey, StickyPaletteSelectionColor, MiniPadTintColor
    global RecallDepth, RecallSerial, LastObservedBrushKey, LastRecallTick

    ls := LeftSticky
    key := ls.key
    if (!HasStickyOrigin(key) || !StickyBrushInfo.Has(key)
        || (LeftStickyMaxAgeMs > 0 && A_TickCount - ls.tick > LeftStickyMaxAgeMs)) {
        LeftSticky := ""
        return
    }
    if (!StickyInfoMatchesBrushKey(StickyBrushInfo[key], brush.key))
        return
    if (!brush.HasOwnProp("nameSource") || brush.nameSource != "favorite")
        return                              ; the anodyne copy (category list) never brings the sticky back
    if (RecallDepth > 0)
        return

    LeftSticky := ""
    color := (ls.preview != "") ? ls.preview : NormalizeStickyHexColor(GetStickyOriginColor(key))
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
        ReturnGlobalColor := GetStickyPaletteDotColor(StickyGlobalTileKey)
        StickySequenceActive := true
    }
    ActiveStickyByBrush[brush.key] := key
    SetMiniPadSource(key)
    MiniPadTintColor := GetStickyPaletteDotColor(key)
    if (ls.preview != "") {
        StickyPaletteSelectionKey := key
        StickyPaletteSelectionColor := ls.preview
        RememberStickyPaletteDotColor(key, ls.preview)
        MiniPadTintColor := GetStickyPaletteDotColor(key)
    }
    LastRecallTick := A_TickCount
    LastObservedBrushKey := brush.key
    SaveStickyPresets()
    SetTimer RefreshStickyTileRow, -1
    SetTimer RefreshStickySyncLight, -1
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
    global LeftSticky, StickyBrushInfo, LiveZoneEnabled
    global StickyPaletteSelectionKey, StickyPaletteSelectionColor

    leftKey := ActiveStickyKey
    ActiveStickyKey := ""
    SpreadExitColor := ""
    TryReadCurrentHex(&SpreadExitColor)
    ; Remember how the sticky was left (its edited color, if the pad was split) so that coming back to its
    ; own brush (the Favorites copy) puts it back as it was. Not for the anodyne copy of the same brush.
    LeftSticky := ""
    if (leftKey != "" && HasStickyOrigin(leftKey) && StickyBrushInfo.Has(leftKey) && IsObject(brush)
        && !StickyInfoMatchesBrushKey(StickyBrushInfo[leftKey], brush.key)) {
        saved := NormalizeStickyHexColor(GetStickyOriginColor(leftKey))
        preview := ""
        if (StickyPaletteSelectionKey = leftKey && StickyPaletteSelectionColor != "")
            preview := NormalizeStickyHexColor(StickyPaletteSelectionColor)
        else if RegExMatch(SpreadExitColor, "i)^[0-9a-f]{6}$")
            preview := NormalizeStickyHexColor(SpreadExitColor)
        if (preview = saved)
            preview := ""
        LeftSticky := {key: leftKey, preview: preview, tick: A_TickCount}
    }
    if (LiveZoneEnabled && SpreadStickyColorEnabled && IsObject(brush) && GetStickyModeKey(brush) = "")
        SpreadStickyLiveToGlobal(leftKey)
    else if (SpreadStickyColorEnabled && IsObject(brush)
        && GetStickyModeKey(brush) = "" && RegExMatch(SpreadExitColor, "i)^[0-9a-f]{6}$"))
        SetGlobalSpreadColor(SpreadExitColor)
    else if (!SpreadStickyColorEnabled && ReturnGlobalColor != "")
        ApplyReturnGlobalColor(brush, ReturnGlobalColor)
    StickySequenceActive := false
    ReturnGlobalColor := ""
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

; =====================================
; HELPERS & CALCULATIONS
; =====================================
GetDotPosFromValues(water, opacity, &dotX, &dotY)
{
    global MiniPadVisible, MiniPadRect, MiniPadSize
    dotX := 0, dotY := 0

    if (MiniPadVisible) {
        ; Mini pad: the zone is the square minus its 1 px border
        zone := MiniPadSize - 2
        dotX := MiniPadRect.l + 1 + zone * (Max(0, Min(100, (water > 0) ? water - 0.5 : 50)) / 100)   ; no water: centered
        dotY := MiniPadRect.t + 1 + zone * (Max(0, Min(100, opacity - 0.5)) / 100)
        return true
    }

    return false
}

IsMouseOverStickyTile()
{
    global StickyTileControls

    MouseGetPos(, , , &controlHwnd, 2)
    return StickyTileControls.Has(controlHwnd)
}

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
    color := NormalizeStickyHexColor(color)
    MiniPadPendingColor := ""
    SetTimer FlushMiniPadColor, 0
    bg := GetStickyBackground()
    wasVisible := MiniPadVisible
    stickyWanted := HasStickyPads()
    moved := !wasVisible || MiniPadRect.l != padX || MiniPadRect.t != padY || stickyWanted != MiniStickyPadShown

    try {
        if (stickyWanted) {
        if (!IsObject(MiniPadSurface))
            MiniPadSurface := CreateBigStickySurface("__mini_pad__", color, padX, padY, MiniPadSize)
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
        MoveDotToPad()
    }
    RaiseMiniPadDot()
}

MiniGlobalPadGap()
{
    return UiS(8)
}

; Name of the Sticky bound to the Mini Sticky pad. A key that is not a Sticky keeps the last name.
; The Mini Sticky pad (and its name and tile) appear with the first Sticky: before, only the Global pad exists
HasStickyPads()
{
    return GetStickyKeys().Length > 0
}

MiniStickyPadEmpty()
{
    global MiniPadSourceKey
    return MiniPadSourceKey = ""
}

GetMiniStickyPadName()
{
    global MiniPadSourceKey, StickyGlobalTileKey, StickyBrushInfo, MiniStickyPadName

    if (MiniPadSourceKey != StickyGlobalTileKey && StickyBrushInfo.Has(MiniPadSourceKey)) {
        info := StickyBrushInfo[MiniPadSourceKey]
        MiniStickyPadName := (info.HasOwnProp("fullName") && info.fullName != "") ? info.fullName : info.name
    }
    return MiniStickyPadName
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
    global MiniGlobalPadSurface, MiniPadSurface, StickyGlobalTileKey, MiniPadSourceKey

    if (!LiveZoneEnabled || !MiniPadVisible) {
        HideMiniPadLiveZones()
        return
    }
    if (!IsObject(MiniGlobalLiveGui))
        MiniGlobalLiveGui := CreateLabelWindow()
    if (!IsObject(MiniStickyLiveGui))
        MiniStickyLiveGui := CreateLabelWindow()
    zones := [{gui: MiniGlobalLiveGui, key: StickyGlobalTileKey, rect: MiniGlobalPadRect
            , surface: MiniGlobalPadSurface, shown: MiniGlobalPadVisible}
        , {gui: MiniStickyLiveGui, key: MiniPadSourceKey, rect: MiniPadRect
            , surface: MiniPadSurface, shown: MiniStickyPadShown}]
    for zone in zones {
        if (!zone.shown || zone.key = "" || !IsObject(zone.rect)) {
            try zone.gui.Hide()
            continue
        }
        color := PadClickZone(GetPadState(zone.key), "live").color
        ShowLabelWindow(zone.gui, zone.rect.l, zone.rect.b, MiniPadSize, UiLiveZoneH(), "", false, false, color)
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

; The pad whose live zone this window shows, Mini or Big (option Live zone), or "".
GetLiveZoneKey(hwnd)
{
    global MiniGlobalLiveGui, MiniStickyLiveGui, StickyGlobalTileKey, MiniPadSourceKey, BigStickyLiveZones

    if (IsObject(MiniGlobalLiveGui) && hwnd = MiniGlobalLiveGui.Hwnd)
        return StickyGlobalTileKey
    if (IsObject(MiniStickyLiveGui) && hwnd = MiniStickyLiveGui.Hwnd)
        return MiniPadSourceKey
    return BigStickyLiveZones.Has(hwnd) ? BigStickyLiveZones[hwnd].key : ""
}

; Repaints the live zones of the Big pads with their live color (a zone is redrawn only when its color changed).
ShowBigPadLiveZones()
{
    global BigStickyLiveZones

    for hwnd, zone in BigStickyLiveZones {
        if (!DllCall("user32\IsWindowVisible", "Ptr", hwnd, "Int"))
            continue
        ShowLabelWindow(zone.gui, zone.x, zone.y, zone.w, zone.h, "", false, false
            , PadClickZone(GetPadState(zone.key), "live").color)
    }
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

; A click on the live zone of a pad: Rebelle gets its live, and live becomes the target of the next
; color changes, canvas touched or not (rule: PadClickZone). Same path as a zone click (SelectStickyPaletteColor).
SelectPadLiveZone(key)
{
    global PadLastClickKey, PadLastClickZone

    if (key = "" || (!IsGlobalKey(key) && !HasStickyOrigin(key)))
        return
    click := PadClickZone(GetPadState(key), "live")
    PadLastClickKey := key, PadLastClickZone := click.zone
    SelectStickyPaletteColor(key, click.color)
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
    global GlobalTileSelected, ActiveStickyKey, MiniPadSourceKey, MiniStickyOrdinals, StickyGlobalTileKey

    offX := UiS(4), offY := UiS(3)
    ShowMiniPadTag("global", globalX + offX, y + offY, GetLastGlobalLabel(), GetGlobalBadgeState(StickyGlobalTileKey))
    ordinal := (MiniPadSourceKey != "" && MiniStickyOrdinals.Has(MiniPadSourceKey))
        ? String(MiniStickyOrdinals[MiniPadSourceKey]) : ""
    stickyActive := !GlobalTileSelected && ActiveStickyKey != "" && ActiveStickyKey = MiniPadSourceKey
    ShowMiniPadTag("sticky", stickyX + offX, y + offY, ordinal, stickyActive)
    RegisterMiniPadTags()
}

; The "G" and number squares are served by the Big gestures like the Big labels: click = select,
; Shift + click on the selected one = edit.
RegisterMiniPadTags()
{
    global MiniPadTags, BigStickyLabels, MiniPadSourceKey, StickyGlobalTileKey

    for id, key in Map("global", StickyGlobalTileKey, "sticky", MiniPadSourceKey) {
        if (!MiniPadTags.Has(id))
            continue
        hwnd := MiniPadTags[id].gui.Hwnd
        if (key != "")
            BigStickyLabels[hwnd] := key
        else if (BigStickyLabels.Has(hwnd))
            BigStickyLabels.Delete(hwnd)
    }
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
; always bound to Global (never to a Sticky or to an anodyne brush). Display only for now.
ShowMiniGlobalPad(x, y)
{
    global MiniGlobalPadSurface, MiniGlobalPadDot, MiniGlobalPadVisible, MiniGlobalPadRect
    global MiniPadSize, StickyGlobalTileKey
    global BigStickyHwndKeys

    key := StickyGlobalTileKey
    left := NormalizeStickyHexColor(GetGlobalColor(key))
    right := HasPadResult(key) ? NormalizeStickyHexColor(GetPadResult(key)) : ""
    influence := HasPadInfluence(key) ? NormalizeStickyHexColor(GetPadInfluence(key)) : ""
    bg := GetStickyBackground()

    try {
        if (IsObject(MiniGlobalPadSurface) && MiniGlobalPadSurface.size != MiniPadSize) {
            if (BigStickyHwndKeys.Has(MiniGlobalPadSurface.hwnd))
                BigStickyHwndKeys.Delete(MiniGlobalPadSurface.hwnd)
            DestroyBigStickySurface(MiniGlobalPadSurface)
            MiniGlobalPadSurface := ""
        }
        if (!IsObject(MiniGlobalPadSurface))
            MiniGlobalPadSurface := CreateBigStickySurface("__mini_global_pad__", left, x, y, MiniPadSize)
        surface := MiniGlobalPadSurface
        BigStickyHwndKeys[surface.hwnd] := key     ; clicks on this pad go to the Big gestures, as Global
        surface.x := x, surface.y := y
        if (surface.tint != left || surface.newTint != right
            || !surface.HasOwnProp("influenceTint") || surface.influenceTint != influence
            || !surface.HasOwnProp("paletteLayout") || surface.paletteLayout != true
            || surface.bg != bg) {
            if !RenderBigStickySurface(surface, left, right, influence, true)
                throw Error("Could not update the Global pad.")
        }
        surface.gui.Move(x - surface.margin, y - surface.margin)
        surface.gui.Show("NoActivate")

        values := GetPadValues(key)
        entry := {key: key, color: left, newColor: right, dotColor: GetStickyPaletteDotColor(key)
            , water: values.water, opacity: values.opacity}
        if (IsObject(MiniGlobalPadDot) && !DllCall("user32\IsWindow", "Ptr", MiniGlobalPadDot.gui.Hwnd, "Int"))
            MiniGlobalPadDot := ""
        if (!IsObject(MiniGlobalPadDot))
            MiniGlobalPadDot := CreateBigStickyDot(entry, x, y, MiniPadSize)
        dot := MiniGlobalPadDot
        dot.x := x, dot.y := y
        UpdateBigStickyDot(dot, entry)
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
    global MiniPadSurface, MiniPadCmdGui, MiniPadVisible, BigStickyHoverAction

    if (IsObject(MiniPadSurface))
        try MiniPadSurface.gui.Hide()
    ; Only when the Mini pad was really shown: this function is also called on every refresh
    ; in Big mode, where it must not touch the Big command tooltip.
    if (MiniPadVisible) {
        SetTimer TrackBigStickyHover, 0
        SetTimer ShowBigStickyHoverTip, 0
        BigStickyHoverAction := ""
        HideBigStickyHoverTip()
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
    global MiniPadVisible, DotGui, DotDiameter, NavWinExe
    global LastDotX, LastDotY, LastDotVisible
    global MiniPadLastDotColor, MiniPadLastDotAppliedColor

    if (!MiniPadVisible || !DotGuiWindowExists()
        || (!force && !WinActive("ahk_group " . NavWinExe)))
        return
    GetMiniPadValues(&color, &water, &opacity)
    if (MiniStickyPadEmpty())
        return
    color := StrUpper(NormalizeStickyHexColor(color))
    dot := GetMiniPadDot()
    if (!IsObject(dot))
        return
    ; same call as the Big dots: repainted and moved in place, never rebuilt
    try {
        UpdateBigStickyDot(dot, {key: dot.key, color: color, dotColor: color, water: water, opacity: opacity})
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
    global MiniPadSourceKey

    leftColor := liveColor, rightColor := ""
    influenceColor := "", paletteLayout := false
    ; Exactly like a Big pad (BuildBigStickyEntries): only the stored data of the Sticky is drawn,
    ; never the live color of Rebelle (which may belong to Global).
    if (MiniPadSourceKey != "" && HasStickyOrigin(MiniPadSourceKey)) {
        paletteLayout := true
        leftColor := NormalizeStickyHexColor(GetStickyOriginColor(MiniPadSourceKey))
        if (HasPadResult(MiniPadSourceKey))
            rightColor := NormalizeStickyHexColor(GetPadResult(MiniPadSourceKey))
         if (HasPadInfluence(MiniPadSourceKey))
            influenceColor := NormalizeStickyHexColor(GetPadInfluence(MiniPadSourceKey))
        if (rightColor != "" && rightColor = leftColor && influenceColor = "")
            rightColor := ""
    }
}

UpdateMiniPadColor(color, force := false)
{
    global MiniPadSurface, MiniPadVisible, MiniPadLastRender, MiniPadPendingColor, MiniPadTintColor
    global MiniPadSourceKey, ActiveStickyKey

    ; The Sticky pad only takes the live color while its own Sticky is the active one. A color
    ; change made for Global (color panel, anodyne brush) never reaches it.
    if (MiniPadSourceKey = "") {
        MiniPadTintColor := ""
        return
    }
    if (ActiveStickyKey != MiniPadSourceKey)
        color := GetStickyPaletteDotColor(MiniPadSourceKey)
    color := NormalizeStickyHexColor(color)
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
