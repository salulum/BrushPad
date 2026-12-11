#Requires AutoHotkey v2.0
; Mini sticky tiles: clicking and dragging on a tile now moves the dot on the pad, reducing the interaction from two clicks to one.
; Rewrite all commit messages in clear english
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

global PropsPanelId := "MainWindow.DockProperties.PanelControls"
global PropsWaterSuffix := ".frameToolSettings.spinboxWater"
global PropsOpacitySuffix := ".frameToolSettings.spinboxOpacity"
global ColorPanelId := "MainWindow.DockColorAndColorSeet.PanelColorAndColorSet"
global MixingPaletteCanvasId := "MainWindow.DockPaleteMixer.PanelColorMixingPalette.ImageWidget"

; Mini mode: water/opacity pad. It replaces the "XY-Water-Opacity3" reference panel:
; X = water, Y = opacity, tinted with the current brush color (same rendering and
; background options as the Big Sticky squares).
global MiniPadSize := UiPadSize()       ; side of the square, in pixels (same as the Big squares)
global MiniPadSurface := ""
global MiniPadCmdGui := ""
global MiniPadCmdSurface := ""             ; alpha surface of the SVG command strip ("" = PNG fallback)
global MiniPadVisible := false
global MiniPadRect := {l: 0, t: 0, r: 0, b: 0}
global MiniPadCmdRect := {l: 0, t: 0, r: 0, b: 0}
global MiniGlobalPadSurface := ""           ; Mini: Global pad (always bound to Global, display only for now)
global MiniGlobalPadDot := ""
global MiniGlobalPadVisible := false
global MiniGlobalNameGui := ""            ; name capsule above the Global pad
global MiniStickyNameGui := ""            ; name capsule above the Sticky pad
global MiniStickyPadName := ""            ; last Sticky name shown (kept while no Sticky is active)
global MiniGlobalPadRect := {l: 0, t: 0, r: 0, b: 0}
global MiniPadPendingColor := ""
global MiniPadLastRender := 0
global MiniPadLastDotColor := ""
global MiniPadLastDotAppliedColor := ""
global MiniPadRenderCache := Map()

; Brush categories without a Water field (pencils...): learned once per category from the
; Properties panel. Value 0 = "water not applicable" for those brushes.
global CategoryHasWater := Map()           ; category -> true / false (absent = not learned yet)
global CategoryWaterAbsentScans := Map()   ; category -> consecutive scans without water field
global XYPadDragGuard := ""
global XYPadDragGuardVisible := false

; Banner preview (translucent bar shown while color/opacity change), per drag space
global BannerOnColorPanel := true
global BannerOnMixingPalette := true
global BannerOnWaterOpacityPad := false
global ColorDragTarget := ""
global BannerPreviewMenu := ""

; Dot size/colors (DotDiameter, TintWidth...) now live in DotWindow.ahk
global LastRecallTick := 0
global BrushListPrevL := "", BrushListPrevF := "", BrushListLastSource := "favorite"
global GlobalColorBase := ""      ; Global color when the current color change started (square split while it changes)
global BigStickyBandCount := 10

global ColorHexId := "MainWindow.DockColorAndColorSeet.PanelColorAndColorSet.color_panel_splitter.widget.widget_color_sliders.frameSliders.frameHEX.lineEditHEX"

; =====================================
; GLOBAL VARIABLES
; =====================================
global WaterEl := ""
global OpacityEl := ""
global HexEl := ""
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

global PendingValid := false
global PendingX := 0
global PendingY := 0
global PendingWater := 0
global PendingOpacity := 0

global MyGui := ""
global LastWaterValue := 50
global LastOpacityValue := 100
global XYGestureActive := false
global XYGestureMiniTileRelative := false
global XYGestureMiniTileStartX := 0
global XYGestureMiniTileStartY := 0
global XYGestureMiniTileStartWater := 50
global XYGestureMiniTileStartOpacity := 100
global XYShiftLockActive := false
global XYShiftLockAxis := ""
global XYShiftStartX := 0
global XYShiftStartY := 0
global XYShiftStartPctX := 0
global XYShiftStartPctY := 0
global XYShiftStartWater := 0
global XYShiftStartOpacity := 0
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
global StickyGlobalTileKey := "__sticky_global_color__"
global MiniPadSourceKey := ""       ; Sticky bound to the Mini Sticky pad (never Global; "" = none yet)
global MiniPadTintColor := ""
global GlobalColor := "808080"
global GlobalWater := 50
global GlobalOpacity := 100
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
global BigStickyZDirty := true          ; the layers (labels under pads) must be put in order again
global BigStickyDots := Map()
global BigStickyDragGuards := []
global BigStickyLabelGui := ""
global BigStickyCategoryLabelControls := Map()
global BigStickyOrdinalLabelControls := Map()
global BigStickyBrushLabelControls := Map()
global BigStickyOrdinalStyle := Map()
global MiniStickyOrdinals := Map()      ; Mini: Sticky key -> its number (set while the Mini row is built)
global MiniPadTags := Map()             ; Mini: square tags ("G" / Sticky number) on the pad corners
global StickyPaletteResults := Map()       ; key -> current result color, kept separate from saved origin
global StickyInfluenceColors := Map()       ; key -> persistent influence color
global StickyPaletteDotColors := Map()      ; key -> remembered dot color for this run
global StickyPaletteSelectionKey := ""      ; temporary active-color marker used by brush sync
global StickyPaletteSelectionColor := ""

; ---- Influence (Alt + drag on the split Big pad): see "Influence" further down ----
global BigInfluenceKey := ""            ; pad whose influence gesture is running
global BigInfluenceMemory := Map()      ; key -> {origin, influence, result}: re-influence until edited
global BigInfluenceOrigin := ""
global BigInfluenceColor := ""          ; B, the influence color
global BigInfluenceMix := ""            ; the mixed color shown now
global BigInfluenceClickColor := ""
global BigInfluenceStartX := 0
global BigInfluenceMoved := false
global BigInfluenceLastRate := -1
global BigInfluenceDeadZone := 4        ; px of movement before the drag counts (a tap does nothing)
global BigInfluenceSpan := 1.2          ; drag length for 100 %, in pad widths
global BigInfluenceCurve := 1.7         ; > 1: finer control for the first values (1 = straight)
global InfluenceMixModel := "Spectral"  ; "Spectral" = paint-like mix (SpectralMix.ahk); "Linear" = plain blend, to compare
global MiniInfluenceActive := false     ; the same gesture on the Mini pad
global MiniInfluenceKey := ""
global MiniInfluenceOrigin := ""
global MiniInfluenceColor := ""
global MiniInfluenceMix := ""
global MiniInfluenceClickColor := ""
global MiniInfluenceStartX := 0
global MiniInfluenceMoved := false
global MiniInfluenceLastRate := -1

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
global StickyShortcutPending := false
global StickyPrefetch := ""   ; {brush, color, tick} read while waiting for a possible 2nd press
global ReturnGlobalColor := ""
global SpreadExitColor := ""
global LastDotSyncKey := ""
global StickyPresetsDirty := false
global StickyIniWritten := Map()
global CachedBrushInfo := ""
global BrushReadFailed := false           ; the last periodic read of the current brush found none (tool without brush)
global PipettePendingKey := ""           ; Sticky whose pipette (Alt + click) waits for the double-click delay
global PipettePendingColor := ""
global LastCmdBrushKnown := ""            ; last "brush known" state the command strip was refreshed for
global CachedBrushHwnd := 0
global CachedBrushPanelHwnd := 0
global LastBrushCheck := 0
global LastBrushSearch := 0
global BrushUiaCache := Map()
global StickyItemCache := Map()
global StickyFavoritesCacheDirty := false
global StickyCacheWindowSig := ""
global StickyListCache := ""
global StickyCategoryPanelCache := ""
global StickyGroupHeaderCache := ""
global FavoriteTabCache := ""
global RecentTabCache := ""
global FavoriteTabsWindowSig := ""
global LastFavoriteGroupList := ""
global PropsElCache := Map()
global CategorySwitched := false
global RecallDepth := 0
global RecallSerial := 0
global GlobalTileSelected := false
global GlobalColorSampleCold := true
global SyncIdleSafetyMs := 3000   ; no physical input: SyncDotColor still reads at least this often
global BrushListPanelCache := Map()      ; panel AutomationId -> UIA element (periodic brush read only)
global BrushListPanelMissTick := Map()   ; panel AutomationId -> tick when it was found absent
global GlobalColorSampleKey := ""
global GlobalColorSampleHex := ""
global CategoryShortcuts := Map("watercolor", "+w", "ink", "+i", "favorite", "+b")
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
#HotIf IsMouseOverXYPad()

~*LButton::
{
    global XYGestureActive, PendingValid, XYGestureMiniTileRelative
    global MiniPadSourceKey

    ; Prevent resetting state if a gesture is already active
    if (XYGestureActive || MiniInfluenceActive)
        return

    PendingValid := false
    HideXYPadDragGuard()               ; safety: never keep a guard from a previous press
    MouseGetPos &mX, &mY

    if GetKeyState("Ctrl", "P") {
        ; Ctrl + drag on the pad block moves the whole palette
        BeginStickyTileMove()
        return
    }

    try {
        state := GetXYPositionFast(mX, mY, &pctX, &pctY)
        if ((state = "zone" || state = "tolerance") && MiniPadSourceKey = "")
            return                  ; no Sticky bound to the Sticky pad yet
        if (state = "zone" || state = "tolerance") {
            clickedColor := GetMiniPadColorAtPoint(mX, &pressedOnDot)
            if GetKeyState("Alt", "P") {
                if (IsMiniInfluenceTarget())
                    BeginMiniInfluence(mX, clickedColor)
                else
                    SchedulePipette(MiniPadSourceKey, clickedColor)
                return
            }
            if (!pressedOnDot) {
                ; also selects the Sticky (tile, brush, indicator) when it was not the active one
                SelectStickyPaletteColor(MiniPadSourceKey, clickedColor)
                return
            }
        }

        if (state = "stickySpread") {
            HandleStickySpreadClick()
            return
        }

        if (state = "stickyDelete" || state = "stickyEdit" || state = "stickyAdd") {
            brush := GetCurrentBrushInfo(GetNavWindowHwnd(), true)
            if (!IsObject(brush)) {
                ShowOSD("Cannot identify the current brush.", 3000)
                return
            }
            CacheCurrentBrush(brush, GetNavWindowHwnd(), true)

            if (!TryReadCurrentHex(&color)) {
                ShowOSD("Cannot read Rebelle's current HEX color.", 3000)
                return
            }

            HandleStickyAction(state, brush, color, "Mini command strip")
            return
        }

        if (state != "zone" && state != "tolerance") {
            return
        }

        XYGestureActive := true
        XYGestureMiniTileRelative := false
        ShowXYPadDragGuard()           ; like the Big squares: no drawing until the pen is released
        BeginXYGestureAxisLock(mX, mY, pctX, pctY)
        SetTimer HideXYColorSquare, 0
        UpdateXYGesturePoint(mX, mY, pctX, pctY)
        SetTimer TrackXYGesture, 20
    } catch {
        XYGestureActive := false
        HideXYPadDragGuard()
    }
}

#HotIf

#HotIf WinActive("ahk_group " . NavWinExe) and !IsMouseOverXYPad() and !IsMouseOverStickyTile() and !IsMouseOverBigSticky()

~*LButton::
{
    global ActiveStickyKey, StickyColors

    if (ActiveStickyKey != "" && StickyColors.Has(ActiveStickyKey)) {
        MouseGetPos &clickX, &clickY
        if (IsPointInPaintModesPanel(clickX, clickY))
            SetTimer ExitStickyAfterBrushCategoryClick, -350
    }
    StartColorDragTracking()
}

#HotIf

#HotIf WinActive("ahk_group " . NavWinExe)

~Space & b up::HandleStickyBrushShortcut()

#HotIf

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
    panel := FindBrushCategoryPanel(categoryId)
    if (!panel || !IsUiaElementAlive(panel)) {
        if (!TrySwitchCategoryByShortcut("FAVORITE", categoryId, &panel))
            throw Error("Favorites category not reachable")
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

SelectFavoriteGroup(header)
{
    ; Clicking the group NAME selects it as the paste target (no open/close toggle)
    header.Click("left", 1, "", "", false, 0)
}

ToggleFavoriteGroup(header)
{
    ; Clicking the arrow opens a closed group (and closes an open one)
    images := header.Parent.FindAll({Type: "Image"}, 2)
    if (images.Length = 0)
        throw Error("The group header arrow image was not found.")
    images[1].Click("left", 1, "", "", false, 0)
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


SelectFavoriteBrush(name, panel := "")
{
    global FavoritesTargetGroup

    ; Same info shape as a sticky brush, with FAVORITE as category
    ; The brush was just added to / found in the Sticky group: no need to look its group up.
    group := FavoritesTargetGroup
    info := {category: "FAVORITE", name: name, group: group}
    key := StrLower("FAVORITE|" . name)
    try {
        SelectBrush(info, key, true, panel)
        return "selected"
    } catch as err {
        return "NOT selected : " . err.Message
    }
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

NormalizeBrushName(name)
{
    return StrLower(Trim(RegExReplace(name, "\s+", " ")))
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

HandleStickyBrushShortcut()
{
    global StickyShortcutPending, StickyPrefetch

    if (StickyShortcutPending) {
        SetTimer CommitStickyBrushShortcut, 0
        StickyShortcutPending := false
        StickyPrefetch := ""
        EditCurrentStickyBrush()
        return
    }

    StickyShortcutPending := true
    StickyPrefetch := ""
    ; Short fixed wait for a possible 2nd press (edit), capped by the system double-click time.
    waitMs := Min(DllCall("GetDoubleClickTime", "UInt"), 300)

    ; Read brush and color first. Critical defers a 2nd press until the reads are done.
    ; The wait only starts after the reads, so a 2nd press made during them is still seen.
    Critical "On"
    try {
        hwnd := GetNavWindowHwnd()
        if (hwnd) {
            brush := GetCurrentBrushInfo(hwnd, true)
            if (IsObject(brush) && TryReadCurrentHex(&color)) {
                CacheCurrentBrush(brush, hwnd, true)
                StickyPrefetch := {brush: brush, color: color, tick: A_TickCount}
            }
        }
    }
    SetTimer CommitStickyBrushShortcut, -waitMs   ; still inside Critical: no gap before Critical "Off"
    Critical "Off"
}

EditCurrentStickyBrush()
{
    hwnd := GetNavWindowHwnd()
    if (!hwnd) {
        ShowOSD("Rebelle window was not found.", 2500)
        return
    }

    brush := GetCurrentBrushInfo(hwnd, true)
    if (!IsObject(brush)) {
        ShowOSD("Cannot identify the current brush.", 3000)
        return
    }
    CacheCurrentBrush(brush, hwnd, true)

    if (!TryReadCurrentHex(&color)) {
        ShowOSD("Cannot read Rebelle's current HEX color.", 3000)
        return
    }

    HandleStickyAction("stickyEdit", brush, color)
}

CommitStickyBrushShortcut()
{
    global StickyShortcutPending, StickyPrefetch

    StickyShortcutPending := false
    pre := StickyPrefetch
    StickyPrefetch := ""
    if (IsObject(pre) && A_TickCount - pre.tick < 2000) {
        SaveStickyBrushAction(pre.brush, pre.color, "", false, "shortcut")
        return
    }

    hwnd := GetNavWindowHwnd()
    if (!hwnd) {
        ShowOSD("Rebelle window was not found.", 2500)
        return
    }

    brush := GetCurrentBrushInfo(hwnd, true)
    if (!IsObject(brush)) {
        ShowOSD("Cannot identify the current brush.", 3000)
        return
    }
    CacheCurrentBrush(brush, hwnd, true)

    if (!TryReadCurrentHex(&color)) {
        ShowOSD("Cannot read Rebelle's current HEX color.", 3000)
        return
    }

    SaveStickyBrushAction(brush, color, "", false, "shortcut")
}

SaveStickyBrushAction(brush, color, stickyId := "", isUpdate := false, source := "zone")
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

    if (isUpdate) {
        ShowOSD("Sticky updated: " . displayName . note, 1500)
    } else {
        verb := source = "zone" ? "added" : "saved"
        ShowOSD("Sticky " . verb . ": " . displayName . note, note = "" ? 1500 : 2000)
        ; When EnsureBrushInFavorites ran, Rebelle is already on the Favorites copy.
        RecallStickyBrush(stickyId, GetNavWindowHwnd(), !favoriteSelectionRequired)
    }
    SetTimer RefreshStickySync, -1
    return true
}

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
    global StickyColors, StickyBrushInfo, StickyBrushValues, LastObservedBrushKey, ActiveStickyKey
    global StickyPaletteResults, StickyInfluenceColors, StickyPaletteDotColors
    global StickyPaletteSelectionKey, StickyPaletteSelectionColor
    global ActiveStickyByBrush
    global StickySequenceActive, ReturnGlobalColor, GlobalColor, SpreadExitColor, GlobalTileSelected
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
    StickyColors[stickyId] := color
    if (StickyPaletteResults.Has(stickyId))
        StickyPaletteResults.Delete(stickyId)
    if (StickyInfluenceColors.Has(stickyId))
        StickyInfluenceColors.Delete(stickyId)
    RememberStickyPaletteDotColor(stickyId, color)
    if (StickyPaletteSelectionKey = stickyId)
        StickyPaletteSelectionKey := "", StickyPaletteSelectionColor := ""
    StickyBrushInfo[stickyId] := {
        brushKey: brush.key,
        category: brush.category,
        name: brush.name,
        group: groupName,
        fullName: fullName,
        location: location
    }
    StickyBrushValues[stickyId] := {water: water, opacity: opacity}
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
    global StickyColors, NextStickyId
    loop {
        key := "STICKY-" . NextStickyId
        NextStickyId += 1
        if (!StickyColors.Has(key))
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
    global StickyColors, ActiveStickyByBrush
    if (ActiveStickyByBrush.Has(brushKey) && StickyColors.Has(ActiveStickyByBrush[brushKey]))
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

HandleStickyAction(action, brush, color, source := "")
{
    global GlobalTileSelected, StickyGlobalTileKey

    ; Edit promotes Global's active color; Delete has no Global target.
    if (GlobalTileSelected && action = "stickyEdit") {
        EditStickyTileColor(StickyGlobalTileKey)
        return
    }
    if (GlobalTileSelected && action = "stickyDelete") {
        ShowOSD("Global is selected: no Sticky to "
            . "delete.", 2500)
        return
    }

    stickyId := GetStickyModeKey(brush)
    if (action = "stickyDelete") {
        if (stickyId != "")
            DeleteStickyPadLocal(stickyId)      ; same path as Alt + double click: the brush stays in Favorites > Sticky
        else
            ShowOSD("No Sticky selected to delete.", 2500)
        return
    }

    if (action = "stickyEdit") {
        if (stickyId = "") {
            ShowOSD("No Sticky selected to modify.", 2500)
            return
        }
        SaveStickyBrushAction(brush, color, stickyId, true, "zone")
    } else {
        if (!IsStickyCategoryAllowed(brush)) {
            ShowOSD("No Sticky for this tool"
                . ((IsObject(brush) && brush.HasOwnProp("category")) ? " (" . brush.category . ")" : "") . ".", 3000)
            return
        }
        SaveStickyBrushAction(brush, color, "", false, "zone")
    }
}

RefreshStickySync()
{
    global LastBrushCheck, LastDotSyncKey

    LastBrushCheck := 0
    LastDotSyncKey := ""
    SyncDotColor()
}

LoadStickyPresets()
{
    global BannerOnColorPanel, BannerOnMixingPalette, BannerOnWaterOpacityPad
    global StickyPresetsFile, StickyColors, StickyBrushInfo, StickyBrushValues
    global StickyPaletteResults, StickyInfluenceColors, StickyPaletteDotColors, StickyGlobalTileKey
    global StickyTileSavedRelX, StickyTileSavedRelY, GlobalColor
    global ActiveStickyByBrush, NextStickyId
    global StickyDisplayMode, MiniStickyLayout, BigStickyLayout, BigStickySavedRelX, BigStickySavedRelY
    global GlobalWater, GlobalOpacity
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

    try {
        savedGlobalColor := StrUpper(IniRead(StickyPresetsFile, "Global", "Color", ""))
        if RegExMatch(savedGlobalColor, "i)^[0-9a-f]{6}$")
            GlobalColor := savedGlobalColor
        paletteResult := StrUpper(IniRead(StickyPresetsFile, "Global", "PaletteResult", ""))
        influenceColor := StrUpper(IniRead(StickyPresetsFile, "Global", "InfluenceColor", ""))
        dotColor := StrUpper(IniRead(StickyPresetsFile, "Global", "DotColor", ""))
        if (RegExMatch(paletteResult, "i)^[0-9a-f]{6}$")
            && (paletteResult != GlobalColor || RegExMatch(influenceColor, "i)^[0-9a-f]{6}$")))
            StickyPaletteResults[StickyGlobalTileKey] := paletteResult
        if (RegExMatch(influenceColor, "i)^[0-9a-f]{6}$")
            && StickyPaletteResults.Has(StickyGlobalTileKey))
            StickyInfluenceColors[StickyGlobalTileKey] := influenceColor
        if (RegExMatch(dotColor, "i)^[0-9a-f]{6}$"))
            StickyPaletteDotColors[StickyGlobalTileKey] := dotColor
        GlobalWater := Max(0, Min(100, Integer(IniRead(StickyPresetsFile, "Global", "Water", 50))))
        GlobalOpacity := Max(0, Min(100, Integer(IniRead(StickyPresetsFile, "Global", "Opacity", 100))))
    }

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
            color := StrUpper(IniRead(StickyPresetsFile, section, "Color", ""))
            paletteResult := StrUpper(IniRead(StickyPresetsFile, section, "PaletteResult", ""))
            influenceColor := StrUpper(IniRead(StickyPresetsFile, section, "InfluenceColor", ""))
            category := IniRead(StickyPresetsFile, section, "Category", "")
            name := IniRead(StickyPresetsFile, section, "Name", "")
            groupName := IniRead(StickyPresetsFile, section, "Group", "")
            fullName := IniRead(StickyPresetsFile, section, "FullName", "")
            location := IniRead(StickyPresetsFile, section, "Location", "")
            water := Integer(IniRead(StickyPresetsFile, section, "Water", 50))
            opacity := Integer(IniRead(StickyPresetsFile, section, "Opacity", 100))
            active := IniRead(StickyPresetsFile, section, "Active", "0")
        } catch {
            continue
        }
        if (key = "" || category = "" || name = "" || !RegExMatch(color, "i)^[0-9a-f]{6}$"))
            continue

        StickyColors[key] := color
        if (RegExMatch(paletteResult, "i)^[0-9a-f]{6}$") && (paletteResult != color || RegExMatch(influenceColor, "i)^[0-9a-f]{6}$")))
            StickyPaletteResults[key] := paletteResult
        if (RegExMatch(influenceColor, "i)^[0-9a-f]{6}$") && StickyPaletteResults.Has(key))
            StickyInfluenceColors[key] := influenceColor
        StickyBrushInfo[key] := {brushKey: brushKey, category: category, name: name, group: groupName
            , fullName: fullName, location: location}
        StickyBrushValues[key] := {
            water: Max(0, Min(100, water)),
            opacity: Max(0, Min(100, opacity))
        }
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

SaveStickyPresetsNow()
{
    global StickyIniWritten
    global BannerOnColorPanel, BannerOnMixingPalette, BannerOnWaterOpacityPad
    global StickyPresetsFile, StickyColors, StickyBrushInfo, StickyBrushValues
    global StickyPaletteResults, StickyInfluenceColors, StickyPaletteDotColors, StickyGlobalTileKey
    global StickyTileX, StickyTileY, StickyTileAnchorMon, GlobalColor
    global ActiveStickyByBrush
    global StickyDisplayMode, MiniStickyLayout, BigStickyLayout, BigStickyX, BigStickyY
    global BigStickyAnchorMon, UiScalePercent
    global GlobalWater, GlobalOpacity
	global StickyBackgroundMode, StickyBackgroundHex
    global StickyOrphanCount

    try {
        if (!FileExist(StickyPresetsFile))
            StickyIniWritten := Map()       ; file gone: everything must be written again
        oldCount := Max(0, Integer(IniRead(StickyPresetsFile, "StickyPresets", "Count", 0)))
        index := 0
        for key, color in StickyColors {
            if (!StickyBrushInfo.Has(key) || !StickyBrushValues.Has(key))
                continue
            index += 1
            section := "Sticky" . index
            info := StickyBrushInfo[key]
            values := StickyBrushValues[key]
            IniWriteChanged(key, StickyPresetsFile, section, "Key")
            IniWriteChanged(info.HasOwnProp("brushKey") ? info.brushKey : key
                , StickyPresetsFile, section, "BrushKey")
            IniWriteChanged(color, StickyPresetsFile, section, "Color")
            IniWriteChanged(StickyPaletteResults.Has(key) ? StickyPaletteResults[key] : ""
                , StickyPresetsFile, section, "PaletteResult")
            IniWriteChanged(StickyInfluenceColors.Has(key) ? StickyInfluenceColors[key] : ""
                , StickyPresetsFile, section, "InfluenceColor")
            IniWriteChanged(info.category, StickyPresetsFile, section, "Category")
            IniWriteChanged(info.name, StickyPresetsFile, section, "Name")
            IniWriteChanged(info.group, StickyPresetsFile, section, "Group")
            IniWriteChanged(info.fullName, StickyPresetsFile, section, "FullName")
            IniWriteChanged(info.location, StickyPresetsFile, section, "Location")
            IniWriteChanged(values.water, StickyPresetsFile, section, "Water")
            IniWriteChanged(values.opacity, StickyPresetsFile, section, "Opacity")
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
        IniWriteChanged(GlobalColor, StickyPresetsFile, "Global", "Color")
        IniWriteChanged(StickyPaletteResults.Has(StickyGlobalTileKey)
            ? StickyPaletteResults[StickyGlobalTileKey] : ""
            , StickyPresetsFile, "Global", "PaletteResult")
        IniWriteChanged(StickyInfluenceColors.Has(StickyGlobalTileKey)
            ? StickyInfluenceColors[StickyGlobalTileKey] : ""
            , StickyPresetsFile, "Global", "InfluenceColor")
        IniWriteChanged(StickyPaletteDotColors.Has(StickyGlobalTileKey)
            ? StickyPaletteDotColors[StickyGlobalTileKey] : GetStickyPaletteDotColor(StickyGlobalTileKey)
            , StickyPresetsFile, "Global", "DotColor")
        IniWriteChanged(GlobalWater, StickyPresetsFile, "Global", "Water")
        IniWriteChanged(GlobalOpacity, StickyPresetsFile, "Global", "Opacity")
        IniWriteChanged(StickyDisplayMode, StickyPresetsFile, "StickyDisplay", "Mode")
        IniWriteChanged(MiniStickyLayout, StickyPresetsFile, "StickyDisplay", "MiniLayout")
        IniWriteChanged(BigStickyLayout, StickyPresetsFile, "StickyDisplay", "BigLayout")
        IniWriteChanged(StickyBackgroundMode, StickyPresetsFile, "StickyDisplay", "Background")
        IniWriteChanged(StickyBackgroundHex, StickyPresetsFile, "StickyDisplay", "BackgroundHex")
        IniWriteChanged(UiScalePercent, StickyPresetsFile, "StickyDisplay", "Scale")
        IniWriteChanged(BannerOnColorPanel ? "1" : "0", StickyPresetsFile, "StickyDisplay", "BannerOnColorPanel")
        IniWriteChanged(BannerOnMixingPalette ? "1" : "0", StickyPresetsFile, "StickyDisplay", "BannerOnMixingPalette")
        IniWriteChanged(BannerOnWaterOpacityPad ? "1" : "0", StickyPresetsFile, "StickyDisplay", "BannerOnWaterOpacityPad")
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
    global StickyDisplayMode, XYGestureActive, PendingValid, XYGestureMiniTileRelative

    StickyDisplayMode := mode = "Big" ? "Big" : "Mini"
    if (StickyDisplayMode = "Big") {
        XYGestureActive := false, PendingValid := false
        XYGestureMiniTileRelative := false
        SetTimer TrackXYGesture, 0
        HideXYColorSquare()
    }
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




GetRebelleWindowSig()
{
    global NavWinExe

    sig := ""
    for hwnd in WinGetList("ahk_group " . NavWinExe)
        sig .= hwnd . ","
    return sig
}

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

GetStickyItemFromCache(wanted)
{
    global StickyItemCache, StickyListCache, StickyCacheWindowSig

    ; A different set of Rebelle windows (panel floating <-> docked) makes every cached element stale.
    sig := GetRebelleWindowSig()
    if (sig != StickyCacheWindowSig) {
        ClearStickyUiaCache()
        StickyCacheWindowSig := sig
    }

    if (StickyItemCache.Has(wanted)) {
        item := StickyItemCache[wanted]
        if IsStickyItemValid(item, wanted)
            return item
        StickyItemCache.Delete(wanted)
    }
    if (!StickyListCache || !IsUiaElementAlive(StickyListCache)) {
        StickyListCache := ""
        return ""
    }
    ; The Sticky group list is known and visible: only look inside it (no root search).
    try {
        for candidate in StickyListCache.FindAll({Type: "ListItem"}) {
            try {
                if (NormalizeBrushName(candidate.Name) = wanted) {
                    StickyItemCache[wanted] := candidate
                    return candidate
                }
            }
        }
    } catch {
        StickyListCache := ""
    }
    return ""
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

ActivateFavoriteBrushCategory()
{
    if (!IsTextFieldFocused()) {
        Send "+b"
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

IsFavoriteTabSelected()
{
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
        FavoriteTabCache := FindRebelleElement({AutomationId: favoriteTabId})
        RecentTabCache := FindRebelleElement({AutomationId: recentTabId})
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

RecallStickyBrush(key, hwnd, forceBrushSelect := false, colorOverride := "")
{
    global StickyBrushInfo, StickyColors, StickyBrushValues, ActiveStickyKey
    global StickySequenceActive, ReturnGlobalColor, GlobalColor, ActiveStickyByBrush
    global LastObservedBrushKey, CachedBrushPanelHwnd, SyncAwaitingGesture
    global SpreadExitColor, StickyPaletteSelectionKey, StickyPaletteSelectionColor, StickyPaletteDotColors
    global StickyPaletteResults, StickyInfluenceColors
    global MiniPadTintColor
    global RecallDepth, RecallSerial, GlobalTileSelected, StickyDisplayMode, BrushListLastSource, LastRecallTick
    global StickyGlobalTileKey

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

        if (StickyDisplayMode = "Mini" && IsObject(CachedBrushInfo)
            && GetStickyModeKey(CachedBrushInfo) = "") {
            liveHex := ""
            if (TryReadCurrentHex(&liveHex)
                && MirrorGlobalColorFromLive(CachedBrushInfo.key, liveHex)) {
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

        if (!StickyColors.Has(key))
            throw Error("Sticky color is no longer available.")
        applyColor := colorOverride != "" ? NormalizeStickyHexColor(colorOverride)
            : (StickyPaletteResults.Has(key) ? StickyPaletteResults[key] : StickyColors[key])
        if (!ApplyStickyColor({category: info.category, name: info.name}, applyColor))
            return
        if (colorOverride != "" || !StickyPaletteDotColors.Has(key)
            || !IsStickyPaletteDotColor(key, StickyPaletteDotColors[key]))
            RememberStickyPaletteDotColor(key, applyColor)
        StickyPaletteSelectionKey := key
        StickyPaletteSelectionColor := applyColor
        if (!StickySequenceActive) {
            ReturnGlobalColor := GetStickyPaletteDotColor(StickyGlobalTileKey)
            StickySequenceActive := true
            SpreadExitColor := ""
            SaveStickyPresets()
        }
        if (StickyBrushValues.Has(key)) {
            SetPropsElementsForCategory(info.category)
            values := StickyBrushValues[key]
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

GetCachedElement(cacheKey)
{
    global BrushUiaCache

    if (!BrushUiaCache.Has(cacheKey))
        return ""
    el := BrushUiaCache[cacheKey]
    if (IsUiaElementAlive(el))
        return el
    BrushUiaCache.Delete(cacheKey)
    return ""
}

GetCachedBrushItem(cacheKey, name)
{
    global BrushUiaCache

    el := GetCachedElement(cacheKey)
    if (!el)
        return ""
    try {
        if (StrLower(Trim(el.Name)) = StrLower(name))
            return el
    } catch {
    }
    BrushUiaCache.Delete(cacheKey)
    return ""
}

GetBrushCategoryPanelId(category)
{
    return "MainWindow.DockBrushes.PanelBrushPresets.frameToolSettings.FRAME_" . category
}

TrySwitchCategoryByShortcut(category, categoryId, &panel)
{
    global CategoryShortcuts

    panel := ""
    label := StrLower(GetStickyPickerCategoryLabel(category))
    if (!CategoryShortcuts.Has(label))
        return false
    if (IsTextFieldFocused())
        return false

    Send CategoryShortcuts[label]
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

IsTextFieldFocused()
{
    try {
        el := UIA.GetFocusedElement()
        return el && el.Type = 50004
    } catch {
        return false
    }
}

WaitUiaElementSettled(el, timeoutMs := 500)
{
    start := A_TickCount
    prev := ""
    Loop {
        cur := ""
        try {
            if (!el.IsOffscreen) {
                r := el.BoundingRectangle
                if (r.r > r.l && r.b > r.t)
                    cur := r.l . "," . r.t . "," . r.r . "," . r.b
            }
        }
        if (cur != "" && cur = prev)
            return true
        prev := cur
        if (A_TickCount - start >= timeoutMs)
            return false
        Sleep 40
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

SelectStickyBrushItem(item, timeoutMs)
{
    if (IsPhysicalLButtonDown())
        throw Error("Refusing to select a brush while the mouse button is down.")
    item.Click("left", 1, "", "", false, 0)
    return WaitBrushSelected(item, timeoutMs)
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

PerformUiaActionWithoutMouse(el, actionDescription)
{
    if (!el.Click())
        throw Error("UI Automation could not " . actionDescription . " without mouse input.")
}

SelectBrush(info, key, activateWithMouse := false, knownPanel := "")
{
    global BrushUiaCache, CategorySwitched

    panelKey := "panel|" . info.category
    itemKey := "item|" . key
    buttonId := GetBrushCategoryButtonId(info.category)
    buttonKey := "btn|" . buttonId

    hadCache := BrushUiaCache.Has(panelKey) || BrushUiaCache.Has(itemKey)
        || BrushUiaCache.Has(buttonKey)
    CategorySwitched := false
    try {
        SelectBrushOnce(info, key, activateWithMouse, knownPanel)
        return
    } catch as err {
        if (!hadCache)
            throw err
    }

    SafeMapDelete(BrushUiaCache, panelKey)
    SafeMapDelete(BrushUiaCache, itemKey)
    SafeMapDelete(BrushUiaCache, buttonKey)
    CategorySwitched := false
    SelectBrushOnce(info, key, activateWithMouse)
}

SelectBrushOnce(info, key, activateWithMouse := false, knownPanel := "")
{
    global BrushUiaCache, CategorySwitched, CachedBrushInfo
    global FavoritesTargetGroup

    categoryId := GetBrushCategoryPanelId(info.category)
    panelKey := "panel|" . info.category
    itemKey := "item|" . key

    currentCategory := IsObject(CachedBrushInfo) ? CachedBrushInfo.category : ""
    categoryPanel := ""
    if (currentCategory = info.category)
        categoryPanel := GetCachedElement(panelKey)
    else {
        SafeMapDelete(BrushUiaCache, panelKey)
        SafeMapDelete(BrushUiaCache, itemKey)
    }
    if (!categoryPanel && knownPanel && IsUiaElementAlive(knownPanel))
        categoryPanel := knownPanel
    if (!categoryPanel)
        categoryPanel := FindBrushCategoryPanel(categoryId)

    if (!categoryPanel && TrySwitchCategoryByShortcut(info.category, categoryId, &categoryPanel)) {
        CategorySwitched := true
    }
    if (!categoryPanel) {
        buttonId := GetBrushCategoryButtonId(info.category)
        if (buttonId = "")
            throw Error("Cannot switch to brush category: " . info.category)
        buttonKey := "btn|" . buttonId
        categoryButton := GetCachedElement(buttonKey)
        if (!categoryButton) {
            categoryButton := FindRebelleElement({AutomationId: buttonId})
            if (!categoryButton)
                throw Error("Brush category button was not found: " . buttonId)
            BrushUiaCache[buttonKey] := categoryButton
        }
        PerformUiaActionWithoutMouse(categoryButton, "switch brush category")
        CategorySwitched := true

        Loop 60 {
            categoryPanel := FindBrushCategoryPanel(categoryId)
            if (categoryPanel && IsUiaElementAlive(categoryPanel))
                break
            Sleep 30
        }
    }
    if (!categoryPanel)
        throw Error("Brush category panel was not found: " . info.category)

    if (info.group != "") {
        if (StrLower(info.category) != "favorite"
            || NormalizeBrushName(info.group) != NormalizeBrushName(FavoritesTargetGroup))
            throw Error("Unexpected brush group for Favorites selection: " . info.group)

        groupHeader := categoryPanel.FindFirst({Name: info.group, Type: "Text"})
        if (!groupHeader)
            throw Error("Brush group was not found: " . info.group)
        openResult := EnsureFavoriteGroupOpen(groupHeader)

        ; Already open (1): the panel is unchanged. Only re-read it after we opened the group.
        if (openResult != 1 || !IsUiaElementAlive(categoryPanel))
            categoryPanel := FindBrushCategoryPanel(categoryId)
        if (!categoryPanel)
            throw Error("Favorites panel disappeared after opening Sticky.")
        SafeMapDelete(BrushUiaCache, itemKey)
    }
    BrushUiaCache[panelKey] := categoryPanel

    if (CategorySwitched)
        SafeMapDelete(BrushUiaCache, itemKey)
    brush := GetCachedBrushItem(itemKey, info.name)
    if (!brush)
        brush := FindBrushListItem(categoryPanel, info.name)
    if (brush && CategorySwitched)
        WaitUiaElementSettled(brush, 500)
    if (brush && (activateWithMouse || !IsBrushSelected(brush)))
        SelectBrushItem(brush, activateWithMouse, 250)

    if (!brush)
        throw Error("Brush was not found in the category: " . info.name)

    if (!IsBrushSelected(brush)) {
        SelectBrushItem(brush, activateWithMouse, 400)
    }
    if (!IsBrushSelected(brush))
        throw Error("Rebelle did not select the brush.")

    BrushUiaCache[itemKey] := brush
    return brush
}

SelectBrushItem(brush, activateWithMouse, timeoutMs)
{
    if (activateWithMouse)
        brush.Click("left", 1, "", "", false, 0)
    else
        PerformUiaActionWithoutMouse(brush, "select brush")
    return WaitBrushSelected(brush, timeoutMs)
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

StickyTileMouseDown(wParam, lParam, msg, hwnd)
{
    global StickyTileControls, StickyTileMouseKey, StickyTilePendingAction
    global StickyTileLastModifiedKey, StickyTileLastModifier, StickyTileLastModifiedTick
    global StickyLabelControls
    global BigStickyHwndKeys, BigStickyLabels
    global StickyDisplayMode, StickyGlobalTileKey, StickyColors
    global MiniTilePadGesture, MiniTilePadGestureSerial

    if (BigStickyHwndKeys.Has(hwnd) || BigStickyLabels.Has(hwnd) || IsBigStickyCommandWindow(hwnd)) {
        BigStickyMouseDown(hwnd, lParam)
        return 0
    }

    if (StickyLabelControls.Has(hwnd)) {
        ; A label only serves as a handle : Ctrl + drag moves the whole palette
        if GetKeyState("Ctrl", "P") {
            StickyTileMouseKey := "__label__"
            StickyTilePendingAction := "move"
            DllCall("SetCapture", "Ptr", hwnd)
            BeginStickyTileMove()
            return 0
        }
        return
    }
    if (!StickyTileControls.Has(hwnd))
        return

    key := StickyTileControls[hwnd]
    StickyTileMouseKey := key
    StickyTilePendingAction := "select"
    DllCall("SetCapture", "Ptr", hwnd)

    modifier := GetStickyTileModifier()
    if (modifier != "") {
        doubleClickTime := DllCall("GetDoubleClickTime", "UInt")
        if (StickyTileLastModifiedKey = key && StickyTileLastModifier = modifier
            && A_TickCount - StickyTileLastModifiedTick <= doubleClickTime) {
            if (modifier = "Alt")
                CancelPendingPipette()              ; Alt + double click = delete, not a pipette
            StickyTilePendingAction := GetStickyTileActionForModifier(modifier)
            StickyTileLastModifiedKey := ""
            StickyTileLastModifier := ""
            StickyTileLastModifiedTick := 0
        } else {
            StickyTilePendingAction := "ignore"
            StickyTileLastModifiedKey := key
            StickyTileLastModifier := modifier
            StickyTileLastModifiedTick := A_TickCount
            if (modifier = "Alt")
                SchedulePipette(key)                ; Alt + click: pipette, unless a second click follows
        }
        return 0
    }

    if GetKeyState("Ctrl", "P") {
        StickyTilePendingAction := "move"
        BeginStickyTileMove()
        return 0
    }

    if (IsObject(MiniTilePadGesture))
        MiniTilePadGesture.released := true
    if (StickyDisplayMode = "Mini"
        && StickyColors.Has(key)) {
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
            released: false,
            previewReady: false,
            finishScheduled: false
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
    if (gesture.phase = "activating") {
        if (!IsPhysicalLButtonDown() && !gesture.released) {
            gesture.released := true
            MouseGetPos &releaseX, &releaseY
            gesture.releaseX := releaseX
            gesture.releaseY := releaseY
            QueueMiniTilePadGestureFinish(gesture, releaseX, releaseY)
        }
        if (gesture.released)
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
    global StickyDisplayMode, StickyColors
    global StickyGlobalTileKey, MiniPadVisible, MiniPadSourceKey
    global XYGestureActive, PendingValid
    global XYGestureMiniTileRelative, XYGestureMiniTileStartX, XYGestureMiniTileStartY
    global XYGestureMiniTileStartWater, XYGestureMiniTileStartOpacity
    global XYShiftLockActive, XYShiftLockAxis, MiniTilePadGesture

    key := gesture.key
    if (!IsObject(MiniTilePadGesture) || MiniTilePadGesture.token != gesture.token)
        return
    gesture.phase := "previewing"
    gesture.previewReady := false
    SetTimer TrackMiniTilePadGesture, 0
    try {
        if (StickyDisplayMode != "Mini" || !StickyColors.Has(key)) {
            CancelMiniTilePadGesturePreview(gesture)
            return
        }

        gesture.previousSourceKey := MiniPadSourceKey
        XYGestureMiniTileRelative := true
        XYGestureActive := true
        SetMiniPadSource(key)
        RefreshStickyTileRow()
        if (!MiniPadVisible || MiniPadSourceKey != key) {
            CancelMiniTilePadGesturePreview(gesture, "Mini pad is not ready for this tile.")
            return
        }
        MoveDotToPad(true)

        GetMiniPadValues(&padColor, &water, &opacity)
        XYGestureMiniTileStartWater := water > 0 ? water : 50
        XYGestureMiniTileStartOpacity := Max(1, Min(100, Integer(opacity)))
        XYGestureMiniTileStartX := gesture.startX
        XYGestureMiniTileStartY := gesture.startY
        PendingValid := false
        XYShiftLockActive := false
        XYShiftLockAxis := ""
        if (gesture.released || !IsPhysicalLButtonDown()) {
            gesture.previewReady := true
            QueueMiniTilePadGestureFinish(gesture)
            return
        }
        ShowXYPadDragGuard()
        if (gesture.released || !IsPhysicalLButtonDown()) {
            gesture.previewReady := true
            QueueMiniTilePadGestureFinish(gesture)
            return
        }
        SetTimer TrackXYGesture, 0
        SetTimer TrackXYGesture, 20
        gesture.previewReady := true
        if (gesture.released || !IsPhysicalLButtonDown())
            QueueMiniTilePadGestureFinish(gesture)
    } catch as err {
        CancelMiniTilePadGesturePreview(gesture)
        ShowOSD("Mini pad drag could not start:`n" . err.Message, 3500)
    }
}

QueueMiniTilePadGestureFinish(gesture, releaseX := "", releaseY := "")
{
    global MiniTilePadGesture

    if (!IsObject(gesture) || !IsObject(MiniTilePadGesture)
        || MiniTilePadGesture.token != gesture.token)
        return
    if (!gesture.HasOwnProp("releaseX") || !gesture.HasOwnProp("releaseY")) {
        if (IsNumber(releaseX) && IsNumber(releaseY)) {
            gesture.releaseX := releaseX
            gesture.releaseY := releaseY
        } else {
            MouseGetPos &x, &y
            gesture.releaseX := x
            gesture.releaseY := y
        }
    }
    gesture.released := true
    gesture.phase := "released"
    SetTimer TrackMiniTilePadGesture, 0
    SetTimer TrackXYGesture, 0
    if (!gesture.HasOwnProp("finishScheduled") || !gesture.finishScheduled) {
        gesture.finishScheduled := true
        SetTimer (*) => CompleteMiniTilePadGesture(gesture), -1
    }
}

CompleteMiniTilePadGesture(gesture)
{
    global MiniTilePadGesture, StickyGlobalTileKey, StickyDisplayMode
    global ActiveStickyKey, CachedBrushInfo, MiniPadSourceKey
    global XYGestureActive, StickyTileMouseKey

    if (!IsObject(MiniTilePadGesture) || MiniTilePadGesture.token != gesture.token)
        return
    if (!gesture.previewReady) {
        SetTimer (*) => CompleteMiniTilePadGesture(gesture), -10
        return
    }
    if (IsPhysicalLButtonDown() || StickyTileMouseKey != "") {
        SetTimer (*) => CompleteMiniTilePadGesture(gesture), -10
        return
    }
    if (gesture.phase != "released")
        return

    HideXYPadDragGuard()
    gesture.phase := "committing"
    try {
        if (StickyDisplayMode != "Mini")
            throw Error("Mini display mode changed during the gesture.")
        alreadyActive := ActiveStickyKey = gesture.key && IsObject(CachedBrushInfo)
            && GetStickyModeKey(CachedBrushInfo) = gesture.key
        if (!alreadyActive)
            RecallStickyBrush(gesture.key, gesture.targetHwnd)
        if (ActiveStickyKey != gesture.key || !IsObject(CachedBrushInfo)
            || GetStickyModeKey(CachedBrushInfo) != gesture.key
            || MiniPadSourceKey != gesture.key)
            throw Error("The Sticky brush could not be activated.")

        XYGestureActive := true
        FinishXYGesture({x: gesture.releaseX, y: gesture.releaseY})
        gesture.phase := "complete"
        MiniTilePadGesture := ""
    } catch as err {
        CancelMiniTilePadGesturePreview(gesture)
        ShowOSD("Mini pad drag could not be completed:`n" . err.Message, 3500)
    }
}

CancelMiniTilePadGesturePreview(gesture, message := "")
{
    global MiniTilePadGesture, XYGestureActive, PendingValid
    global XYGestureMiniTileRelative, XYShiftLockActive, XYShiftLockAxis
    global StickyDisplayMode

    XYGestureActive := false
    PendingValid := false
    XYGestureMiniTileRelative := false
    XYShiftLockActive := false
    XYShiftLockAxis := ""
    SetTimer TrackMiniTilePadGesture, 0
    SetTimer TrackXYGesture, 0
    HideXYPadDragGuard()
    HideXYColorSquare()
    if (gesture.HasOwnProp("previousSourceKey")) {
        SetMiniPadSource(gesture.previousSourceKey)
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
    global StickyTileControls, StickyTileMouseKey, StickyTilePendingAction
    global StickyTileLastModifiedKey, StickyTileLastModifier, StickyTileLastModifiedTick
    global BigStickyHwndKeys, BigStickyLabels, BigStickyGestureKey, BigStickyGesturePendingSelect
    global BigStickyLastModifiedKey, BigStickyLastModifier, BigStickyLastModifiedTick

    if (BigStickyHwndKeys.Has(hwnd) || BigStickyLabels.Has(hwnd)) {
        key := BigStickyHwndKeys.Has(hwnd) ? BigStickyHwndKeys[hwnd] : BigStickyLabels[hwnd]
        modifier := GetStickyTileModifier()
        doubleClickTime := DllCall("GetDoubleClickTime", "UInt")
        if (modifier != "" && BigStickyLastModifiedKey = key
            && BigStickyLastModifier = modifier
            && A_TickCount - BigStickyLastModifiedTick <= doubleClickTime) {
            if (modifier = "Alt")
                CancelPendingPipette()              ; Alt + double click = delete, not a pipette
            BigStickyGestureKey := key
            BigStickyGesturePendingSelect := GetStickyTileActionForModifier(modifier)
            BigStickyLastModifiedKey := "", BigStickyLastModifier := ""
            BigStickyLastModifiedTick := 0
            DllCall("SetCapture", "Ptr", hwnd)
            return 0
        }
        return
    }

    if (!StickyTileControls.Has(hwnd))
        return

    modifier := GetStickyTileModifier()
    if (modifier = "") {
        ; Fast second click of "click then click-drag": Windows sends it as a double click.
        ; Handle it like a normal press so the pad gesture and its drag guard start (pen would paint otherwise).
        return StickyTileMouseDown(wParam, lParam, msg, hwnd)
    }

    key := StickyTileControls[hwnd]
    doubleClickTime := DllCall("GetDoubleClickTime", "UInt")
    if (StickyTileLastModifiedKey != key || StickyTileLastModifier != modifier
        || A_TickCount - StickyTileLastModifiedTick > doubleClickTime)
        return

    if (modifier = "Alt")
        CancelPendingPipette()                      ; Alt + double click = delete, not a pipette
    StickyTileMouseKey := key
    StickyTilePendingAction := GetStickyTileActionForModifier(modifier)
    StickyTileLastModifiedKey := ""
    StickyTileLastModifier := ""
    StickyTileLastModifiedTick := 0
    DllCall("SetCapture", "Ptr", hwnd)
    return 0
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

    if (BigStickyHwndKeys.Has(hwnd) || BigStickyLabels.Has(hwnd) || IsBigStickyCommandWindow(hwnd)) {
        BigStickyMouseMove(hwnd)
        return
    }
    if (IsMiniPadCmdWindow(hwnd)) {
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
    return panel
}

ShowStickyTileHoverTip()
{
    global StickyTileHoverKey, StickyTileHoverTipVisible
    global StickyBrushInfo, StickyGlobalTileKey, StickyTilePositions

    key := StickyTileHoverKey
    if (key = "" || !StickyTilePositions.Has(key))
        return

    if (key = StickyGlobalTileKey) {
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

GetStickyTileModifier()
{
    if GetKeyState("Alt", "P")
        return "Alt"
    if GetKeyState("Shift", "P")
        return "Shift"
    return ""
}

GetStickyTileActionForModifier(modifier)
{
    if (modifier = "Alt")
        return "delete"
    if (modifier = "Shift")
        return "update"
    return "edit"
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
        if (MiniTilePadGesture.phase = "pending") {
            MiniTilePadGesture.released := true
            MiniTilePadGesture.phase := "cancelled"
            MiniTilePadGesture := ""
            SetTimer TrackMiniTilePadGesture, 0
        } else if (MiniTilePadGesture.phase = "activating"
            || MiniTilePadGesture.phase = "previewing"
            || MiniTilePadGesture.phase = "released") {
            MiniTilePadGesture.released := true
            if (!MiniTilePadGesture.HasOwnProp("releaseX")
                || !MiniTilePadGesture.HasOwnProp("releaseY")) {
                MouseGetPos &releaseX, &releaseY
                MiniTilePadGesture.releaseX := releaseX
                MiniTilePadGesture.releaseY := releaseY
            }
            QueueMiniTilePadGestureFinish(MiniTilePadGesture
                , MiniTilePadGesture.releaseX, MiniTilePadGesture.releaseY)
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
        if (key != StickyGlobalTileKey)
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
        SetTimer (*) => RecallStickyBrush(key, targetHwnd), -1
        return 0
    }
    return 0
}

SelectGlobalSticky(color := "")
{
    global GlobalColor, StickySequenceActive, ReturnGlobalColor, ActiveStickyKey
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
        InvalidateGlobalColorSample()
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
    global StickyGlobalTileKey, StickyColors, ActiveStickyKey
    global StickyPaletteResults, StickyInfluenceColors, StickyPaletteDotColors
    global StickyPaletteSelectionKey, StickyPaletteSelectionColor
    global GlobalColor, GlobalColorBase, GlobalTileSelected, ReturnGlobalColor, StickySequenceActive
    global BigInfluenceMemory

    if (key = StickyGlobalTileKey) {
        color := GetStickyPaletteDotColor(key)
        if (GlobalTileSelected && !ApplyGlobalColor(color))
            return
        GlobalColor := color
        if (StickyPaletteResults.Has(key))
            StickyPaletteResults.Delete(key)
        if (StickyInfluenceColors.Has(key))
            StickyInfluenceColors.Delete(key)
        if (BigInfluenceMemory.Has(key))
            BigInfluenceMemory.Delete(key)
        GlobalColorBase := ""
        RememberStickyPaletteDotColor(key, color)
        if (StickyPaletteSelectionKey = key)
            StickyPaletteSelectionKey := "", StickyPaletteSelectionColor := ""
        if (StickySequenceActive)
            ReturnGlobalColor := color
        SaveStickyPresets()
        RefreshStickyTileRow()
        ShowOSD("Global color updated: #" . color, 1200)
        return
    }
    if (!StickyColors.Has(key))
        return

    if (StickyPaletteResults.Has(key)) {
        color := NormalizeStickyHexColor(StickyPaletteResults[key])
    } else if (!TryReadCurrentHex(&color)) {
        ShowOSD("Cannot read Rebelle's current HEX color.", 3000)
        return
    }

    if (ActiveStickyKey = key) {
        brush := GetCurrentBrushInfo(GetNavWindowHwnd(), true)
        if (!IsObject(brush) || GetStickyModeKey(brush) != key) {
            ShowOSD("Cannot confirm the active Sticky brush.", 3000)
            return
        }
        if (!ApplyStickyColor(brush, color))
            return
    }

    StickyColors[key] := color
    if (StickyPaletteResults.Has(key))
        StickyPaletteResults.Delete(key)
    if (StickyInfluenceColors.Has(key))
        StickyInfluenceColors.Delete(key)
    RememberStickyPaletteDotColor(key, color)
    if (StickyPaletteSelectionKey = key)
        StickyPaletteSelectionKey := "", StickyPaletteSelectionColor := ""
    SaveStickyPresets()
    RefreshStickyTileRow()
    ShowOSD("Sticky color saved: #" . color, 1500)
}

UpdateSelectedStickyFromCurrent(key)
{
    global StickyGlobalTileKey, GlobalTileSelected, ActiveStickyKey
    global StickyColors, StickyBrushInfo, StickyBrushValues
    global StickyPaletteResults, StickyInfluenceColors, StickyPaletteDotColors
    global StickyPaletteSelectionKey, StickyPaletteSelectionColor

    if (key = StickyGlobalTileKey) {
        if (GlobalTileSelected)
            EditStickyTileColor(key)
        return
    }
    if (key != ActiveStickyKey || !StickyColors.Has(key)
        || !StickyBrushInfo.Has(key) || !StickyBrushValues.Has(key))
        return

    if (!TryReadCurrentHex(&color)) {
        ShowOSD("Cannot read Rebelle's current HEX color.", 3000)
        return
    }
    water := ReadWater()
    opacity := ReadOpacity()

    StickyColors[key] := color
    if (StickyPaletteResults.Has(key))
        StickyPaletteResults.Delete(key)
    if (StickyInfluenceColors.Has(key))
        StickyInfluenceColors.Delete(key)
    RememberStickyPaletteDotColor(key, color)
    if (StickyPaletteSelectionKey = key)
        StickyPaletteSelectionKey := "", StickyPaletteSelectionColor := ""
    values := StickyBrushValues[key]
    values.water := water
    values.opacity := opacity
    StickyBrushValues[key] := values

    SaveStickyPresets()
    RefreshStickyTileRow()
    ShowOSD("Sticky updated: " . StickyBrushInfo[key].name, 1500)
}

ApplyGlobalColor(color)
{
    global HexEl, PureColor, GlobalWater, GlobalOpacity

    if (!RegExMatch(color, "i)^[0-9a-f]{6}$")) {
        ShowOSD("Global color is unavailable.", 2500)
        return false
    }
    EnsureHexElement()
    if (!HexEl) {
        ShowOSD("Global color not applied: HEX field unavailable.", 3000)
        return false
    }
    try {
        HexEl.Value := color
    } catch as err {
        HexEl := ""
        ShowOSD("Global color not applied: " . err.Message, 3500)
        return false
    }
    if (!TryReadCurrentHex(&actualColor) || actualColor != color) {
        ShowOSD("Global color update could not be confirmed.", 3000)
        return false
    }
    PureColor := color
    EnsurePropsElements()
    WriteBrushValues(GlobalWater, GlobalOpacity, false)
    return true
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
; Alt + double click: removes the pad locally. Deleting the last pad of a brush leaves that brush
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

; Last check before Ctrl+Backspace, which deletes what is selected in the list that has the keyboard focus.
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
        if (GetFavoriteTabElements(&favoriteTab, &recentTab)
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

IsRebelleDeleteConfirmation(hwnd, expectedPid, expectedNames)
{
    try {
        if (WinGetPID("ahk_id " . hwnd) != expectedPid)
            return false

        root := UIA.ElementFromHandle(hwnd)
        if (root.Type != 50032 || root.AutomationId != "MainWindow.MessageBox"
            || root.ClassName != "QMessageBox")
            return false

        label := root.FindFirst({AutomationId: "MainWindow.MessageBox.qt_msgbox_label"})
        if (!label)
            return false

        message := NormalizeBrushName(label.Name)
        if (!expectedNames.Length)
            return false
        for brushName in expectedNames
            if (!InStr(message, NormalizeBrushName(brushName)))
                return false

        buttonBox := root.FindFirst({AutomationId: "MainWindow.MessageBox.qt_msgbox_buttonbox"
            , ClassName: "QDialogButtonBox"})
        return buttonBox && buttonBox.FindAll({Type: "Button"}).Length = 3
    } catch {
        return false
    }
}

DeleteStickyTile(key, showMessage := true)
{
    global StickyColors, StickyBrushInfo, StickyBrushValues
    global StickyPaletteResults, StickyInfluenceColors, StickyPaletteDotColors
    global StickyPaletteSelectionKey, StickyPaletteSelectionColor
    global ActiveStickyKey, ActiveStickyByBrush
    global StickySequenceActive, ReturnGlobalColor, SpreadExitColor

    if (!StickyColors.Has(key))
        return
    info := StickyBrushInfo.Has(key) ? StickyBrushInfo[key] : ""
    brushKey := IsObject(info) && info.HasOwnProp("brushKey") ? info.brushKey : key
    StickyColors.Delete(key)
    if (StickyBrushInfo.Has(key))
        StickyBrushInfo.Delete(key)
    if (StickyBrushValues.Has(key))
        StickyBrushValues.Delete(key)
    if (StickyPaletteResults.Has(key))
        StickyPaletteResults.Delete(key)
    if (StickyInfluenceColors.Has(key))
        StickyInfluenceColors.Delete(key)
    if (StickyPaletteDotColors.Has(key))
        StickyPaletteDotColors.Delete(key)
    if (StickyPaletteSelectionKey = key)
        StickyPaletteSelectionKey := "", StickyPaletteSelectionColor := ""

    ForgetLeftSticky(key)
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
            || !StickyColors.Has(ActiveStickyByBrush[brushKey]))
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

CreateBigStickySurface(key, tint, x, y, size)
{
    ; x, y, size describe the PAD. Its window is larger by `margin` pixels on every side (room for
    ; the drop shadow, see PadRender.ahk): surface.x / surface.y / surface.size stay those of the
    ; pad, so every position and mouse calculation of the script is unchanged.
    margin := PadShadowMargin(size)
    win := size + 2 * margin
    g := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x00080000 +E0x08000000")
    g.MarginX := 0, g.MarginY := 0
    g.Show(Format("Hide x{} y{} w{} h{}", x - margin, y - margin, win, win))
    bmi := Buffer(40, 0)
    NumPut("UInt", 40, bmi, 0), NumPut("Int", win, bmi, 4)
    NumPut("Int", -win, bmi, 8), NumPut("UShort", 1, bmi, 12)
    NumPut("UShort", 32, bmi, 14), NumPut("UInt", 0, bmi, 16)
    NumPut("UInt", win * win * 4, bmi, 20)
    screenDC := DllCall("user32\GetDC", "Ptr", 0, "Ptr")
    bits := 0
    try {
        bitmap := DllCall("gdi32\CreateDIBSection", "Ptr", screenDC, "Ptr", bmi
            , "UInt", 0, "Ptr*", &bits, "Ptr", 0, "UInt", 0, "Ptr")
    } finally DllCall("user32\ReleaseDC", "Ptr", 0, "Ptr", screenDC)
    if !bitmap {
        g.Destroy()
        throw Error("Could not create Big Sticky alpha bitmap.")
    }
    dc := DllCall("gdi32\CreateCompatibleDC", "Ptr", 0, "Ptr")
    oldBitmap := DllCall("gdi32\SelectObject", "Ptr", dc, "Ptr", bitmap, "Ptr")
    surface := {key: key, tint: "", gui: g, hwnd: g.Hwnd, dc: dc, bitmap: bitmap
        , oldBitmap: oldBitmap, bits: bits, x: x, y: y, size: size, margin: margin, win: win}
    if !RenderBigStickySurface(surface, tint) {
        DestroyBigStickySurface(surface)
        throw Error("Could not render Big Sticky alpha bitmap.")
    }
    return surface
}

; Badge look: not selected = dark number on a light background,
; selected (active sticky) = light number on a dark background.
SetBigStickyOrdinalStyle(key, ctrl, isActive)
{
    global BigStickyOrdinalStyle

    state := isActive ? 1 : 0
    if (BigStickyOrdinalStyle.Has(key) && BigStickyOrdinalStyle[key] = state)
        return
    BigStickyOrdinalStyle[key] := state
    ctrl.SetFont(Format("s{} Bold c{}", UiFont(9), isActive ? "FFFFFF" : "303030"), "Segoe UI")
    ctrl.Opt("Background" . (isActive ? "303030" : "E8E8E8"))
    ctrl.Redraw()
}

; ---- Big Sticky background --------------------------------------------------------
NormalizeStickyBackgroundHex(value)
{
    value := StrUpper(Trim(String(value)))
    value := RegExReplace(value, "^(#|0X)")
    return RegExMatch(value, "^[0-9A-F]{6}$") ? value : "FFFFFF"
}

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
    global BigStickyLabelGui, BigStickyLabels, BigStickyOrdinalStyle, BigStickyLabelWindows
    global BigStickyCategoryLabelControls, BigStickyOrdinalLabelControls, BigStickyBrushLabelControls
    global XYGestureActive

    percent := UiClampScale(percent)
    if (percent = UiScalePercent)
        return true
    if (XYGestureActive || IsBigStickyGestureActive())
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
        BigStickyZDirty := true
        BigStickyOrdinalStyle.Clear()
        BigStickyCategoryLabelControls.Clear()
        BigStickyOrdinalLabelControls.Clear()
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
    global BigStickyWindows, BigStickyDots, StickyColors, StickyPaletteResults, StickyInfluenceColors
    global GlobalColor, StickyGlobalTileKey, MiniGlobalPadVisible, MiniGlobalPadRect

    if BigStickyWindows.Has(key) {
        old := ""
        newColor := "", influenceColor := "", paletteLayout := false
        if (key = StickyGlobalTileKey) {
            old := GlobalColor
            newColor := StickyPaletteResults.Has(key) ? StickyPaletteResults[key] : ""
            influenceColor := StickyInfluenceColors.Has(key) ? StickyInfluenceColors[key] : ""
            paletteLayout := true
        } else if StickyColors.Has(key) {
            old := StickyColors[key]
            newColor := StickyPaletteResults.Has(key) ? StickyPaletteResults[key] : ""
            influenceColor := StickyInfluenceColors.Has(key) ? StickyInfluenceColors[key] : ""
            paletteLayout := true
        }
        surface := BigStickyWindows[key]
        if !RenderBigStickySurface(surface, old, newColor, influenceColor, paletteLayout)
            return false
    }
    if BigStickyDots.Has(key) {
        dot := BigStickyDots[key]
        shown := GetStickyPaletteDotColor(key)
        applied := BlendColorWithWhite(shown, dot.opacity)
        PaintDotWindow(dot.gui.Hwnd, shown, applied)
        dot.color := shown
        dot.appliedColor := applied
    }
    if (key = StickyGlobalTileKey && MiniGlobalPadVisible)
        ShowMiniGlobalPad(MiniGlobalPadRect.l, MiniGlobalPadRect.t)
    return true
}

DestroyBigStickySurface(surface)
{
    try surface.gui.Hide()
    try surface.gui.Destroy()
    if (surface.HasOwnProp("hwnd") && DllCall("user32\IsWindow", "Ptr", surface.hwnd, "Int"))
        DllCall("user32\DestroyWindow", "Ptr", surface.hwnd, "Int")
    try DllCall("gdi32\SelectObject", "Ptr", surface.dc, "Ptr", surface.oldBitmap)
    try DllCall("gdi32\DeleteObject", "Ptr", surface.bitmap)
    try DllCall("gdi32\DeleteDC", "Ptr", surface.dc)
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

NormalizeStickyHexColor(color)
{
    global PureColor

    color := StrUpper(Trim(String(color)))
    color := RegExReplace(color, "^(#|0X)")
    if RegExMatch(color, "^[0-9A-F]{6}$")
        return color

    fallback := StrUpper(Trim(String(PureColor)))
    fallback := RegExReplace(fallback, "^(#|0X)")
    return RegExMatch(fallback, "^[0-9A-F]{6}$") ? fallback : "FFFFFF"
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
    global BigStickyLabelGui

    if IsObject(BigStickyLabelGui)
        DllCall("SetWindowPos", "Ptr", BigStickyLabelGui.Hwnd, "Ptr", -1
            , "Int", 0, "Int", 0, "Int", 0, "Int", 0, "UInt", 0x13)
}

RaiseBigStickyOverlays()
{
    RaiseBigStickyLabelGui()
    RaiseBigStickyDots()
    RaiseMiniGlobalOverlays()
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

; Edit stays available for selected Global or Sticky; Delete requires a selected Sticky.
; "No brush known" = nothing cached, or the last periodic read found none (tool without brush).
GetStickyCmdAltZones()
{
    global SpreadStickyColorEnabled, CachedBrushInfo, BrushReadFailed, GlobalTileSelected

    brush := BrushReadFailed ? "" : CachedBrushInfo
    addUnavailable := !IsStickyCategoryAllowed(brush)
    stickyId := GetStickyModeKey(brush)
    editUnavailable := !GlobalTileSelected && stickyId = ""
    deleteUnavailable := stickyId = ""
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
    global BigStickyX, BigStickyY
    if !BigStickyPositions.Has("__sticky_global_color__")
        return
    pos := BigStickyPositions["__sticky_global_color__"]
    x := BigStickyX + pos.x - UiStripW()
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
    global BigStickyHwndKeys, BigStickyLabels
    MouseGetPos(, , &windowHwnd, &controlHwnd, 2)
    return BigStickyHwndKeys.Has(controlHwnd) || BigStickyLabels.Has(controlHwnd)
        || BigStickyHwndKeys.Has(windowHwnd) || BigStickyLabels.Has(windowHwnd)
        || IsBigStickyCommandWindow(controlHwnd) || IsBigStickyCommandWindow(windowHwnd)
}

IsBigStickyCommandWindow(hwnd)
{
    global BigStickyCommandHwnd, BigStickyCommandGui
    if (BigStickyCommandHwnd && hwnd = BigStickyCommandHwnd)
        return true
    return IsObject(BigStickyCommandGui) && hwnd = BigStickyCommandGui.Hwnd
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


BigStickyMouseDown(hwnd, lParam)
{
    global BigStickyHwndKeys, BigStickyLabels, BigStickyGestureKey
    global BigStickyGesturePendingSelect, BigStickyGestureMoved, BigStickyCommandAction
    global BigStickyGestureStartX, BigStickyGestureStartY, BigStickyGrabOffsetX, BigStickyGrabOffsetY
    global BigStickyGestureColor, BigStickyGestureOnPad, BigInfluenceClickColor
    global BigStickyLastModifiedKey, BigStickyLastModifier, BigStickyLastModifiedTick
    global BigStickyDots, DotDiameter, DotOuterWidth
    global ActiveStickyKey, GlobalTileSelected
    global StickyGlobalTileKey, GlobalColor, StickyColors
    global BigStickyHoverTipVisible, BigStickyHoverActionTipVisible
	global BigShiftActive

    global BigStickyMsgTick
    BigStickyMsgTick := A_TickCount
    SetTimer TrackBigStickyHover, 0
    SetTimer ShowBigStickyHoverTip, 0
    if (BigStickyHoverTipVisible || BigStickyHoverActionTipVisible)
        HideBigStickyHoverTip()
    BigStickyHoverTipVisible := false, BigStickyHoverActionTipVisible := false

    if GetKeyState("Ctrl", "P") {
        BeginBigStickyMove()
        DllCall("SetCapture", "Ptr", hwnd)
        return
    }
    if IsBigStickyCommandWindow(hwnd) {
        BigStickyCommandAction := GetBigStickyCommandAction(lParam >> 16 & 0xFFFF)
        DllCall("SetCapture", "Ptr", hwnd)
        return
    }
    if (!BigStickyHwndKeys.Has(hwnd) && !BigStickyLabels.Has(hwnd))
        return

    key := BigStickyHwndKeys.Has(hwnd) ? BigStickyHwndKeys[hwnd] : BigStickyLabels[hwnd]
    modifier := GetStickyTileModifier()
    MouseGetPos &pressX, &pressY
    isPad := BigStickyHwndKeys.Has(hwnd)
    if (isPad)
        clickedColor := GetBigStickyColorAtPoint(key, pressX, &pressedOnDot)
    else {
        clickedColor := key = StickyGlobalTileKey ? GetStickyPaletteDotColor(key)
            : (StickyColors.Has(key) ? StickyColors[key] : "")
        pressedOnDot := false
    }
    ; Shift pressed on the dot = drag with axis lock, not a modified double-click.
    if (modifier = "Shift" && IsPressOnBigStickyDot(key))
        modifier := ""
    ; Alt on the split pad being edited = influence drag (Alt + click on ANY other pad stays the pipette)
    if (modifier = "Alt" && isPad && IsBigStickyInfluenceTarget(key)) {
        doubleClickTime := DllCall("GetDoubleClickTime", "UInt")
        if (BigStickyLastModifiedKey = key && BigStickyLastModifier = modifier
            && A_TickCount - BigStickyLastModifiedTick <= doubleClickTime) {
            CancelPendingPipette()
            BigStickyGestureKey := key
            BigStickyGesturePendingSelect := "delete"
            BigStickyLastModifiedKey := "", BigStickyLastModifier := ""
            BigStickyLastModifiedTick := 0
            DllCall("SetCapture", "Ptr", hwnd)
            return
        }
        BigStickyLastModifiedKey := key, BigStickyLastModifier := modifier
        BigStickyLastModifiedTick := A_TickCount
        BigInfluenceClickColor := clickedColor
        BeginBigStickyInfluence(key, hwnd)
        return
    }
    if (modifier != "") {
        doubleClickTime := DllCall("GetDoubleClickTime", "UInt")
        if (BigStickyLastModifiedKey = key && BigStickyLastModifier = modifier
            && A_TickCount - BigStickyLastModifiedTick <= doubleClickTime) {
            if (modifier = "Alt")
                CancelPendingPipette()              ; Alt + double click = delete, not a pipette
            BigStickyGestureKey := key
            BigStickyGesturePendingSelect := GetStickyTileActionForModifier(modifier)
            BigStickyLastModifiedKey := "", BigStickyLastModifier := ""
            BigStickyLastModifiedTick := 0
            DllCall("SetCapture", "Ptr", hwnd)
        } else {
            BigStickyLastModifiedKey := key, BigStickyLastModifier := modifier
            BigStickyLastModifiedTick := A_TickCount
            if (modifier = "Alt")
                SchedulePipette(key, clickedColor)  ; Alt + click: selected paint, unless a second click follows
        }
        return
    }

    BigStickyGestureKey := key
    BigStickyGesturePendingSelect := false
    BigStickyGestureMoved := false
    BigStickyGestureOnPad := isPad
	BigShiftActive := false
    BigStickyGestureStartX := pressX, BigStickyGestureStartY := pressY
        BigStickyGrabOffsetX := 0, BigStickyGrabOffsetY := 0
    onDot := false
    dot := GetBigPadDot(key)
    if IsObject(dot) {
        half := (DotDiameter + 2 * DotOuterWidth) / 2
        if (Abs(BigStickyGestureStartX - dot.centerX) <= half
            && Abs(BigStickyGestureStartY - dot.centerY) <= half) {
            BigStickyGrabOffsetX := BigStickyGestureStartX - dot.centerX
            BigStickyGrabOffsetY := BigStickyGestureStartY - dot.centerY
            onDot := true
        }
    }
    if (onDot)
        clickedColor := GetStickyPaletteDotColor(key)
    BigStickyGestureColor := clickedColor
    ; The Global square counts as inactive until it has been selected, exactly like an
    ; inactive sticky : a drag then selects it (color included) instead of only
    ; changing water/opacity.
    needsSelect := (key = "__sticky_global_color__")
        ? !GlobalTileSelected : (key != ActiveStickyKey)
    if (needsSelect) {
        ; Inactive sticky: a press on the dot allows an immediate drag (applied on release
        ; together with the selection); a press elsewhere only selects, as before.
        if (onDot) {
            BigStickyGesturePendingSelect := "selectdrag"
            SetTimer HideXYColorSquare, 0
            SetTimer TrackBigStickyGesture, 15
        } else {
            ; The label selects its associated color; the dot keeps priority when it overlaps.
            BigStickyGesturePendingSelect := "select"
        }
    } else if (isPad && !onDot) {
        BigStickyGesturePendingSelect := "color"
    } else if (!isPad && !onDot) {
        BigStickyGesturePendingSelect := "select"
    } else {
        SetTimer HideXYColorSquare, 0
        SetTimer TrackBigStickyGesture, 15
    }
    if (BigStickyGesturePendingSelect != "select")
        ShowBigStickyDragGuard(key)
    DllCall("SetCapture", "Ptr", hwnd)
	RaiseBigStickyOverlays()
    SetTimer RaiseBigStickyOverlays, -30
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
        if (h && (BigStickyHwndKeys.Has(h) || BigStickyLabels.Has(h) || IsBigStickyCommandWindow(h))) {
            if IsBigStickyCommandWindow(h) {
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
    global StickyDisplayMode, BigStickyPressTick, RecallDepth, MiniGlobalPadVisible

    down := IsPhysicalLButtonDown()
    if (!down && !wasDown)
        return
    if (down && !wasDown) {                       ; press
        wasDown := true
        target := 0, fallbackActive := false
        ; Big mode, or Mini mode with its Global pad shown (the only Mini pad served by the Big gestures)
        if ((StickyDisplayMode != "Big" && !MiniGlobalPadVisible) || RecallDepth > 0)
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
    global BigStickyGestureColor, BigStickyGestureOnPad
    global BigStickyMoveActive, BigStickyCommandAction

    HideBigStickyDragGuard()
    DllCall("ReleaseCapture")
    SetTimer ClearBigStickyGestureTip, 0
    ToolTip()                                     ; value tooltip stops as soon as the click is released
    if (BigStickyGestureKey != "" && BigStickyGestureMoved)
        SetTimer HideXYColorSquare, -500
    if (BigInfluenceKey != "") {
        FinishBigStickyInfluence()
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
    BigStickyGestureMoved := false
    BigStickyGestureColor := "", BigStickyGestureOnPad := false
    SetTimer TrackBigStickyGesture, 0

    if (action = "delete") {
        if (key != "__sticky_global_color__")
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
    if (action = "color") {
        if (!moved)
            SelectStickyPaletteColor(key, clickedColor, GetNavWindowHwnd())
        return 0
    }
    if (action = "select" || !moved) {
        if (clickedOnPad) {
            SelectStickyPaletteColor(key, clickedColor, GetNavWindowHwnd())
        } else if (key = "__sticky_global_color__") {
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
        if (key = "__sticky_global_color__") {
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
    global BigStickyWindows, BigStickyX, BigStickyY, StickyBrushValues, StickyGlobalTileKey
    global GlobalWater, GlobalOpacity, GlobalColor, BigStickyDots, StickyColors
    global StickyPaletteResults, StickyInfluenceColors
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
    global BigStickyGrabOffsetX, BigStickyGrabOffsetY
    zx := mx - BigStickyGrabOffsetX - (padSurface.x + 1)
    zy := my - BigStickyGrabOffsetY - (padSurface.y + 1)
    size := padSurface.size
    zoneSize := size - 2
    ; Click/drag safety: below this total movement (|dx| + |dy|, in px) the press stays a plain click,
    ; so the dot does not move. Raise it to tolerate more hand shake, lower it for a more reactive drag.
    if (Abs(mx - BigStickyGestureStartX) + Abs(my - BigStickyGestureStartY) < 8)
        return
    BigStickyGestureMoved := true
    pctX := Max(0, Min(100, zx / zoneSize * 100))
    pctY := Max(0, Min(100, zy / zoneSize * 100))
	if GetKeyState("Shift", "P") {
        if (!BigShiftActive) {
            ; The lock engages now: remember the current values and cursor position.
            BigShiftActive := true, BigShiftAxis := ""
            BigShiftStartMX := mx, BigShiftStartMY := my
            BigShiftStartPctX := pctX, BigShiftStartPctY := pctY
            if (key = StickyGlobalTileKey) {
                BigShiftStartWater := GlobalWater, BigShiftStartOpacity := GlobalOpacity
            } else {
                BigShiftStartWater := StickyBrushValues[key].water
                BigShiftStartOpacity := StickyBrushValues[key].opacity
            }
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
    noWaterTile := (key != StickyGlobalTileKey && StickyBrushValues[key].water = 0)
    if (noWaterTile)
        water := 0
    if (key = StickyGlobalTileKey) {
        GlobalWater := water, GlobalOpacity := opacity
        entry := {key: key, color: GlobalColor
            , newColor: StickyPaletteResults.Has(key) ? StickyPaletteResults[key] : ""
            , influenceColor: StickyInfluenceColors.Has(key) ? StickyInfluenceColors[key] : ""
            , paletteLayout: true, dotColor: GetStickyPaletteDotColor(key)
            , water: water, opacity: opacity}
    } else {
        values := StickyBrushValues[key]
        values.water := water, values.opacity := opacity
        StickyBrushValues[key] := values
        entry := {key: key, color: StickyColors[key]
            , newColor: StickyPaletteResults.Has(key) ? StickyPaletteResults[key] : ""
            , dotColor: GetStickyPaletteDotColor(key), water: water, opacity: opacity}
    }
    bigDot := GetBigPadDot(key)
    UpdateBigStickyDot(bigDot, entry)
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
    global StickyGlobalTileKey, GlobalWater, GlobalOpacity, StickyBrushInfo
    global StickyBrushValues, ActiveStickyKey, WaterEl, OpacityEl
    if (key = StickyGlobalTileKey) {
        if (OpacityEl)                  ; the Water field may not exist (pencil...)
            WriteBrushValues(GlobalWater, GlobalOpacity)
    } else if (key = ActiveStickyKey && StickyBrushInfo.Has(key)) {
        info := StickyBrushInfo[key]
        SetPropsElementsForCategory(info.category)
        values := StickyBrushValues[key]
        WriteBrushValues(values.water, values.opacity)
    }
    SaveStickyPresets()
}

; =====================================================================
; Influence: Alt + drag on the split Big pad.
;   pad zones  = the saved origin, current result, and (when present) influence color.
;   Alt + drag mixes origin and influence; during the drag the result follows the rate (0 .. 1).
;   release    = the mixed color is written into Rebelle; the influence stays in memory so the next
;                drag can start again from the origin. Clicking a zone selects its color for the dot;
;                "Edit" promotes the dot's base color to origin.
; The calculation itself is MixInfluenceColors (below): the gesture only produces a rate.
; =====================================================================
; Returns the saved origin and current color used by influence calculations.
GetBigInfluenceEnds(key, &origin, &current)
{
    global StickyGlobalTileKey, GlobalColor
    global ActiveStickyKey, StickyColors, StickyPaletteResults, StickyInfluenceColors

    origin := "", current := ""
    if (key = StickyGlobalTileKey) {
        if (!StickyPaletteResults.Has(key))
            return false
        origin := NormalizeStickyHexColor(GlobalColor)
        current := NormalizeStickyHexColor(StickyPaletteResults[key])
        if (current = origin && !StickyInfluenceColors.Has(key))
            return false
    } else {
        if (key != ActiveStickyKey || !StickyColors.Has(key) || !StickyPaletteResults.Has(key))
            return false
        origin := NormalizeStickyHexColor(StickyColors[key])
        current := NormalizeStickyHexColor(StickyPaletteResults[key])
        if (current = origin && !StickyInfluenceColors.Has(key))
            return false
    }
    return (origin != current) || StickyInfluenceColors.Has(key)
}

GetStickyPaletteColorAt(key, x, &isInfluence := false)
{
    global StickyGlobalTileKey, GlobalColor, GlobalColorBase, StickyColors
    global StickyPaletteResults, StickyInfluenceColors

    isInfluence := false
    if (key = StickyGlobalTileKey) {
        origin := NormalizeStickyHexColor(GlobalColor)
        if (!StickyPaletteResults.Has(key))
            return origin
        result := NormalizeStickyHexColor(StickyPaletteResults[key])
        if (!StickyInfluenceColors.Has(key))
            return x < 42.5 ? origin : result
        if (x < 42.5)
            return origin
        if (x < 85)
            return result
        isInfluence := true
        return NormalizeStickyHexColor(StickyInfluenceColors[key])
    }
    if (!StickyColors.Has(key))
        return ""
    origin := NormalizeStickyHexColor(StickyColors[key])
    if (!StickyPaletteResults.Has(key))
        return origin
    result := NormalizeStickyHexColor(StickyPaletteResults[key])
    if (!StickyInfluenceColors.Has(key))
        return x < 42.5 ? origin : result
    if (x < 42.5)
        return origin
    if (x < 85)
        return result
    isInfluence := true
    return NormalizeStickyHexColor(StickyInfluenceColors[key])
}

GetStickyPaletteDotColor(key)
{
    global StickyGlobalTileKey, GlobalColor, StickyColors
    global StickyPaletteResults, StickyPaletteDotColors

    if (key = StickyGlobalTileKey) {
        if (StickyPaletteDotColors.Has(key)) {
            remembered := NormalizeStickyHexColor(StickyPaletteDotColors[key])
            if (IsStickyPaletteDotColor(key, remembered))
                return remembered
            StickyPaletteDotColors.Delete(key)
        }
        color := StickyPaletteResults.Has(key)
            ? NormalizeStickyHexColor(StickyPaletteResults[key]) : NormalizeStickyHexColor(GlobalColor)
        StickyPaletteDotColors[key] := color
        return color
    }
    if (!StickyColors.Has(key))
        return ""
    if (StickyPaletteDotColors.Has(key)) {
        remembered := NormalizeStickyHexColor(StickyPaletteDotColors[key])
        if (IsStickyPaletteDotColor(key, remembered))
            return remembered
        StickyPaletteDotColors.Delete(key)
    }
    if (StickyPaletteResults.Has(key))
        color := NormalizeStickyHexColor(StickyPaletteResults[key])
    else
        color := NormalizeStickyHexColor(StickyColors[key])
    StickyPaletteDotColors[key] := color
    return color
}

IsStickyPaletteDotColor(key, color)
{
    global StickyGlobalTileKey, GlobalColor, StickyColors, StickyPaletteResults, StickyInfluenceColors

    if (color = "")
        return false
    color := NormalizeStickyHexColor(color)
    if (key = StickyGlobalTileKey) {
        if (color = NormalizeStickyHexColor(GlobalColor))
            return true
        if (StickyPaletteResults.Has(key)
            && color = NormalizeStickyHexColor(StickyPaletteResults[key]))
            return true
        return StickyInfluenceColors.Has(key)
            && color = NormalizeStickyHexColor(StickyInfluenceColors[key])
    }
    if (!StickyColors.Has(key))
        return false
    if (color = NormalizeStickyHexColor(StickyColors[key]))
        return true
    if (StickyPaletteResults.Has(key)
        && color = NormalizeStickyHexColor(StickyPaletteResults[key]))
        return true
    return StickyInfluenceColors.Has(key)
        && color = NormalizeStickyHexColor(StickyInfluenceColors[key])
}

RememberStickyPaletteDotColor(key, color)
{
    global StickyPaletteDotColors, MiniPadSourceKey, MiniPadTintColor, StickyGlobalTileKey

    if (!IsStickyPaletteDotColor(key, color))
        return false
    color := NormalizeStickyHexColor(color)
    StickyPaletteDotColors[key] := color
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

    if (key = StickyGlobalTileKey && StickyDisplayMode != "Big")
        return (MiniGlobalPadVisible && IsObject(MiniGlobalPadSurface)) ? MiniGlobalPadSurface : ""
    return BigStickyWindows.Has(key) ? BigStickyWindows[key] : ""
}

GetBigPadDot(key)
{
    global BigStickyDots, StickyGlobalTileKey, StickyDisplayMode
    global MiniGlobalPadDot, MiniGlobalPadVisible

    if (key = StickyGlobalTileKey && StickyDisplayMode != "Big")
        return (MiniGlobalPadVisible && IsObject(MiniGlobalPadDot)) ? MiniGlobalPadDot : ""
    return BigStickyDots.Has(key) ? BigStickyDots[key] : ""
}

GetBigStickyColorAtPoint(key, x, &isDot := false)
{
    global BigStickyWindows

    isDot := IsPressOnBigStickyDot(key)
    if (isDot)
        return GetStickyPaletteDotColor(key)
    surface := GetBigPadSurface(key)
    if !IsObject(surface)
        return ""
    pctX := Max(0, Min(100, (x - surface.x) / surface.size * 100))
    return GetStickyPaletteColorAt(key, pctX, &isInfluence)
}

SelectStickyPaletteColor(key, color, hwnd := 0)
{
    global StickyGlobalTileKey, GlobalColor, ActiveStickyKey, CachedBrushInfo
    global StickyPaletteSelectionKey, StickyPaletteSelectionColor, MiniPadTintColor
    global GlobalColorBase

    if (color = "" || !RegExMatch(color, "i)^[0-9a-f]{6}$"))
        return false
    color := StrUpper(color)
    if (key = StickyGlobalTileKey) {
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

BeginBigStickyInfluence(key, hwnd)
{
    global BigInfluenceKey, BigInfluenceOrigin, BigInfluenceColor, BigInfluenceMix, BigInfluenceMemory
    global BigInfluenceStartX, BigInfluenceMoved, BigInfluenceLastRate
    global PipettePendingKey, PipettePendingColor, StickyColors, StickyInfluenceColors
    global StickyGlobalTileKey, GlobalColor, BigInfluenceClickColor
    global StickyPaletteSelectionKey, StickyPaletteSelectionColor

    GetBigInfluenceEnds(key, &origin, &current)
    influence := current
    if (StickyInfluenceColors.Has(key))
        influence := NormalizeStickyHexColor(StickyInfluenceColors[key])
    pend := PipettePendingKey
    if (pend != "" && pend != key) {
        ; Alt + click on another pad just before: its color is the influence (it is not applied here;
        ; the pending pipette is dropped as soon as the drag really starts)
        pendColor := PipettePendingColor != "" ? PipettePendingColor
            : ((pend = StickyGlobalTileKey) ? GetStickyPaletteDotColor(pend) : (StickyColors.Has(pend) ? StickyColors[pend] : ""))
        if (pendColor != "")
            influence := NormalizeStickyHexColor(pendColor)
    } else if (key = StickyGlobalTileKey && BigInfluenceMemory.Has(key)) {
        ; the right half is still our last mix: keep the influence color we had
        mem := BigInfluenceMemory[key]
        if (mem.origin = origin && mem.result = current)
            influence := mem.influence
    }
    BigInfluenceKey := key
    BigInfluenceOrigin := origin
    BigInfluenceColor := influence
    BigInfluenceClickColor := BigInfluenceClickColor != "" ? BigInfluenceClickColor : current
    if (StickyPaletteSelectionKey = key)
        StickyPaletteSelectionKey := "", StickyPaletteSelectionColor := ""
    BigInfluenceMix := current
    BigInfluenceMoved := false
    BigInfluenceLastRate := -1
    MouseGetPos &mx
    BigInfluenceStartX := mx
    try ShowBigStickyDragGuard(key)         ; nothing reaches the canvas during the drag
    DllCall("SetCapture", "Ptr", hwnd)
    SetTimer TrackBigStickyInfluence, 15
    RaiseBigStickyOverlays()
    SetTimer RaiseBigStickyOverlays, -30
}

TrackBigStickyInfluence()
{
    global BigInfluenceKey, BigInfluenceOrigin, BigInfluenceColor, BigInfluenceMix
    global BigInfluenceStartX, BigInfluenceMoved, BigInfluenceLastRate
    global BigInfluenceDeadZone, BigInfluenceSpan, BigInfluenceCurve
    global PipettePendingKey, BigStickyWindows
    global BigStickyLastModifiedKey, BigStickyLastModifier, BigStickyLastModifiedTick
    global StickyInfluenceColors, StickyGlobalTileKey

    if (BigInfluenceKey = "") {
        SetTimer TrackBigStickyInfluence, 0
        return
    }
    if !IsLButtonDown() {
        SetTimer TrackBigStickyInfluence, 0
        return BigStickyMouseUp()
    }
    MouseGetPos &mx
    dx := mx - BigInfluenceStartX
    if (!BigInfluenceMoved) {
        if (Abs(dx) < BigInfluenceDeadZone)
            return                          ; still a tap: nothing changes
        BigInfluenceMoved := true
        BigStickyLastModifiedKey := "", BigStickyLastModifier := "", BigStickyLastModifiedTick := 0
        StickyInfluenceColors[BigInfluenceKey] := BigInfluenceColor
        if (PipettePendingKey != "")
            CancelPendingPipette()          ; the drag took over: no pipette of the other pad
    }
    span := UiPadSize() * BigInfluenceSpan
    u := Max(0, Min(1, (dx - BigInfluenceDeadZone) / span))
    rate := u ** BigInfluenceCurve
    if (rate = BigInfluenceLastRate)
        return
    BigInfluenceLastRate := rate
    mix := MixInfluenceColors(BigInfluenceOrigin, BigInfluenceColor, rate)
    BigInfluenceMix := mix
    ShowBigStickyInfluencePreview(BigInfluenceKey, mix)
    surface := GetBigPadSurface(BigInfluenceKey)
    if IsObject(surface) {
        ToolTip("Influence " . Round(rate * 100) . " %"
            , surface.x + surface.size // 2 - 40, surface.y + surface.size + 6)
    }
}

; Shows the mix in the right half (the saved color stays on the left), without touching Rebelle.
ShowBigStickyInfluencePreview(key, mix)
{
    global StickyGlobalTileKey, GlobalColor, StickyPaletteResults

    StickyPaletteResults[key] := mix
    RememberStickyPaletteDotColor(key, mix)
    UpdateBigStickyColor(key, mix)
}

; Called by BigStickyMouseUp when the button is released.
FinishBigStickyInfluence()
{
    global BigInfluenceKey, BigInfluenceMoved, BigInfluenceOrigin, BigInfluenceColor, BigInfluenceMix
    global BigInfluenceMemory, BigInfluenceClickColor
    global StickyGlobalTileKey, StickyPaletteResults, StickyInfluenceColors

    SetTimer TrackBigStickyInfluence, 0
    key := BigInfluenceKey
    moved := BigInfluenceMoved
    origin := BigInfluenceOrigin, influence := BigInfluenceColor, mix := BigInfluenceMix
    BigInfluenceKey := "", BigInfluenceMoved := false
    if (!moved) {
        clickColor := BigInfluenceClickColor
        BigInfluenceClickColor := ""
        if (clickColor != "")
            SchedulePipette(key, clickColor)
        return                              ; a tap: nothing happened, the sync stays as it was
    }
    BigInfluenceClickColor := ""
    BigInfluenceMemory[key] := {origin: origin, influence: influence, result: mix}
    StickyInfluenceColors[key] := influence
    StickyPaletteResults[key] := mix
    RememberStickyPaletteDotColor(key, mix)
    SaveStickyPresets()
    CommitBigStickyInfluence(key, mix)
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
                InvalidateGlobalColorSample()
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

; ---- THE CALCULATION ---------------------------------------------------------------------------------
; origin, influence: "RRGGBB"; rate: the quantity of paint B added, 0 (origin only) .. 1 (influence only).
; Returns "RRGGBB". The two ends come back exactly. Model: see SpectralMix.ahk (Kubelka-Munk).
MixInfluenceColors(origin, influence, rate)
{
    global InfluenceMixModel

    rate := Max(0, Min(1, rate))
    if (InfluenceMixModel = "Linear")
        return MixInfluenceColorsLinear(origin, influence, rate)
    return SpectralMixHex(origin, influence, rate)
}

; Plain blend channel by channel (the first, temporary version): kept to compare with the paint-like mix.
MixInfluenceColorsLinear(origin, influence, rate)
{
    a := Integer("0x" . origin), b := Integer("0x" . influence)
    result := 0
    for shift in [16, 8, 0] {
        ca := (a >> shift) & 0xFF, cb := (b >> shift) & 0xFF
        result |= (Round(ca + (cb - ca) * rate) << shift)
    }
    return Format("{:06X}", result)
}

; ---- Influence on the MINI pad (same rules as the Big pads) ----------------------------------------
; The Mini pad is split when the live color (MiniPadTintColor) differs from the saved color of the active
; Sticky (or the Global base): left = saved color, right = live color. Alt + drag on that split pad = influence.
; (Alt + click on a palette tile stays the pipette; the Mini pad itself has no other use for Alt.)

; The ends of the split Mini pad. False if it is not split.
GetMiniInfluenceEnds(&origin, &current, &key)
{
    global MiniPadTintColor, MiniPadSourceKey, StickyColors, StickyGlobalTileKey
    global StickyPaletteResults, StickyInfluenceColors

    origin := "", current := "", key := ""
    if (MiniPadTintColor = "")
        return false
    live := NormalizeStickyHexColor(MiniPadTintColor)
    GetMiniPadRenderColors(live, &left, &right, &influence, &paletteLayout)
    if (right = "")
        return false
    origin := NormalizeStickyHexColor(left)
    current := NormalizeStickyHexColor(right)
    key := MiniPadSourceKey
    return StickyPaletteResults.Has(key)
        && (origin != current || StickyInfluenceColors.Has(key))
}

IsMiniInfluenceTarget()
{
    return GetMiniInfluenceEnds(&origin, &current, &key)
}

BeginMiniInfluence(mouseX, clickColor := "")
{
    global MiniInfluenceActive, MiniInfluenceKey, MiniInfluenceOrigin, MiniInfluenceColor, MiniInfluenceMix
    global MiniInfluenceStartX, MiniInfluenceMoved, MiniInfluenceLastRate
    global BigInfluenceMemory, PipettePendingKey, PipettePendingColor
    global StickyColors, StickyInfluenceColors, StickyGlobalTileKey, GlobalColor, MiniInfluenceClickColor
    global StickyPaletteSelectionKey, StickyPaletteSelectionColor

    GetMiniInfluenceEnds(&origin, &current, &key)
    influence := current
    if (StickyInfluenceColors.Has(key))
        influence := NormalizeStickyHexColor(StickyInfluenceColors[key])
    pend := PipettePendingKey
    if (pend != "" && pend != key) {
        ; Alt + click on a tile just before: its color is the influence (dropped pipette once the drag starts)
        pendColor := PipettePendingColor != "" ? PipettePendingColor
            : ((pend = StickyGlobalTileKey) ? GetStickyPaletteDotColor(pend) : (StickyColors.Has(pend) ? StickyColors[pend] : ""))
        if (pendColor != "")
            influence := NormalizeStickyHexColor(pendColor)
    } else if (key = StickyGlobalTileKey && BigInfluenceMemory.Has(key)) {
        mem := BigInfluenceMemory[key]
        if (mem.origin = origin && mem.result = current)
            influence := mem.influence
    }
    MiniInfluenceActive := true
    MiniInfluenceKey := key
    MiniInfluenceOrigin := origin
    MiniInfluenceColor := influence
    MiniInfluenceClickColor := clickColor != "" ? clickColor : current
    if (StickyPaletteSelectionKey = key)
        StickyPaletteSelectionKey := "", StickyPaletteSelectionColor := ""
    MiniInfluenceMix := current
    MiniInfluenceStartX := mouseX
    MiniInfluenceMoved := false
    MiniInfluenceLastRate := -1
    SetTimer HideXYColorSquare, 0
    try ShowXYPadDragGuard()                ; nothing reaches the canvas during the drag
    SetTimer TrackMiniInfluence, 15
}

TrackMiniInfluence()
{
    global MiniInfluenceActive, MiniInfluenceOrigin, MiniInfluenceColor, MiniInfluenceMix
    global MiniInfluenceStartX, MiniInfluenceMoved, MiniInfluenceLastRate
    global BigInfluenceDeadZone, BigInfluenceSpan, BigInfluenceCurve
    global PipettePendingKey, MiniPadRect, BigStickyLastModifiedKey, BigStickyLastModifier
    global BigStickyLastModifiedTick
    global MiniInfluenceKey, StickyPaletteResults, StickyGlobalTileKey, StickyInfluenceColors

    if (!MiniInfluenceActive) {
        SetTimer TrackMiniInfluence, 0
        return
    }
    if !IsLButtonDown() {
        SetTimer TrackMiniInfluence, 0
        return FinishMiniInfluence()
    }
    MouseGetPos &mx
    dx := mx - MiniInfluenceStartX
    if (!MiniInfluenceMoved) {
        if (Abs(dx) < BigInfluenceDeadZone)
            return                          ; still a tap: nothing changes
        MiniInfluenceMoved := true
        BigStickyLastModifiedKey := "", BigStickyLastModifier := "", BigStickyLastModifiedTick := 0
        StickyInfluenceColors[MiniInfluenceKey] := MiniInfluenceColor
        if (PipettePendingKey != "")
            CancelPendingPipette()          ; the drag took over: no pipette of the other tile
    }
    span := UiPadSize() * BigInfluenceSpan
    u := Max(0, Min(1, (dx - BigInfluenceDeadZone) / span))
    rate := u ** BigInfluenceCurve
    if (rate = MiniInfluenceLastRate)
        return
    MiniInfluenceLastRate := rate
    mix := MixInfluenceColors(MiniInfluenceOrigin, MiniInfluenceColor, rate)
    MiniInfluenceMix := mix
    StickyPaletteResults[MiniInfluenceKey] := mix
    RememberStickyPaletteDotColor(MiniInfluenceKey, mix)
    UpdateMiniPadColor(mix, true)           ; the right half shows the mix; Rebelle is not touched yet
    ToolTip("Influence " . Round(rate * 100) . " %", MiniPadRect.l, MiniPadRect.b + 6)
}

FinishMiniInfluence()
{
    global MiniInfluenceActive, MiniInfluenceMoved, MiniInfluenceKey, MiniInfluenceOrigin
    global MiniInfluenceColor, MiniInfluenceMix, BigInfluenceMemory, MiniInfluenceClickColor
    global StickyGlobalTileKey, StickyPaletteResults, StickyInfluenceColors

    SetTimer TrackMiniInfluence, 0
    if (!MiniInfluenceActive)
        return
    key := MiniInfluenceKey
    moved := MiniInfluenceMoved
    origin := MiniInfluenceOrigin, influence := MiniInfluenceColor, mix := MiniInfluenceMix
    clickColor := MiniInfluenceClickColor
    MiniInfluenceActive := false, MiniInfluenceMoved := false
    MiniInfluenceClickColor := ""
    HideXYPadDragGuard()
    ToolTip()
    if (!moved) {
        if (clickColor != "")
            SchedulePipette(key, clickColor)
        return                              ; a tap: nothing happened
    }
    BigInfluenceMemory[key] := {origin: origin, influence: influence, result: mix}
    StickyInfluenceColors[key] := influence
    StickyPaletteResults[key] := mix
    RememberStickyPaletteDotColor(key, mix)
    SaveStickyPresets()
    CommitBigStickyInfluence(key, mix)      ; the mix goes into Rebelle
}

GetBigStickyCommandAction(localY)
{
    if (localY < UiStripZoneEnd(1))
        return "stickyAdd"
    if (localY < UiStripZoneEnd(2))
        return "stickyEdit"
    if (localY < UiStripZoneEnd(3))
        return "stickyDelete"
    return "stickySpread"
}

RunBigStickyCommand(action)
{
    if (action = "stickySpread") {
        HandleStickySpreadClick()
        return
    }
    hwnd := GetNavWindowHwnd()
    brush := GetCurrentBrushInfo(hwnd, true)
    if (!IsObject(brush)) {
        ShowOSD("Cannot identify the current brush.", 3000)
        return
    }
    CacheCurrentBrush(brush, hwnd, true)
    if (!TryReadCurrentHex(&color)) {
        ShowOSD("Cannot read Rebelle's current HEX color.", 3000)
        return
    }
    HandleStickyAction(action, brush, color, "Big command strip")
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
        action := GetBigStickyCommandAction(my - y)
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
    if (GetBigStickyCommandAction(my - panelY) != BigStickyHoverAction)
        return
    labels := Map("stickyAdd", "Add sticky color", "stickyEdit", "Edit sticky color"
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
        action := GetBigStickyCommandAction(my - panelY)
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
    global StickyColors, StickyBrushInfo, StickyBrushValues, StickyGlobalTileKey
    global GlobalColor, GlobalWater, GlobalOpacity
    global StickyPaletteResults, StickyInfluenceColors

    entries := [{key: StickyGlobalTileKey, color: GlobalColor, category: "Global"
        , name: "Global color", label: "", brushKey: "", water: GlobalWater
        , opacity: GlobalOpacity, isGlobal: true, brushName: ""}]
    presetOrdinals := Map()
    for key, color in StickyColors {
        if (!StickyBrushInfo.Has(key) || !StickyBrushValues.Has(key))
            continue
        info := StickyBrushInfo[key]
        category := GetStickyPickerCategoryLabel(info.category)
        brushKey := info.HasOwnProp("brushKey") ? info.brushKey : key
        ordinal := presetOrdinals.Has(brushKey) ? presetOrdinals[brushKey] + 1 : 1
        presetOrdinals[brushKey] := ordinal
        values := StickyBrushValues[key]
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
        if (entry.key = StickyGlobalTileKey) {
            if (StickyPaletteResults.Has(entry.key))
                entry.newColor := StickyPaletteResults[entry.key]
            entry.influenceColor := StickyInfluenceColors.Has(entry.key) ? StickyInfluenceColors[entry.key] : ""
            entry.paletteLayout := true
            entry.dotColor := GetStickyPaletteDotColor(entry.key)
        } else {
            entry.newColor := StickyPaletteResults.Has(entry.key) ? StickyPaletteResults[entry.key] : ""
            entry.influenceColor := StickyInfluenceColors.Has(entry.key) ? StickyInfluenceColors[entry.key] : ""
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
    global BigStickyLayout, BigStickyX, BigStickyY, StickyGlobalTileKey

    tileSize := UiPadSize(), tileGap := UiBigGap(), labelH := UiBigLabelH(), nameH := UiBigNameH()
    layout := BigStickyLayout
    workW := mon.r - mon.l, workH := mon.b - mon.t
    if (layout = "Auto") {
        hCandidate := BuildBigStickyPositions(entriesData.groups, entriesData.categories, "Horizontal", BigStickyX, BigStickyY
            , mon, tileSize, tileGap, labelH, nameH)
        vCandidate := BuildBigStickyPositions(entriesData.groups, entriesData.categories, "Vertical", BigStickyX, BigStickyY
            , mon, tileSize, tileGap, labelH, nameH)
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
        , mon, tileSize, tileGap, labelH, nameH)
    if (layout = "Horizontal") {
        while (layoutData.height > workH && BigStickyX > mon.l) {
            nextX := Max(mon.l, BigStickyX - tileSize - tileGap)
            if (nextX = BigStickyX)
                break
            BigStickyX := nextX
            layoutData := BuildBigStickyPositions(entriesData.groups, entriesData.categories, layout, BigStickyX, BigStickyY
                , mon, tileSize, tileGap, labelH, nameH)
        }
    } else {
        while (layoutData.width > workW && BigStickyY > mon.t) {
            nextY := Max(mon.t, BigStickyY - (tileSize + nameH + tileGap))
            if (nextY = BigStickyY)
                break
            BigStickyY := nextY
            layoutData := BuildBigStickyPositions(entriesData.groups, entriesData.categories, layout, BigStickyX, BigStickyY
                , mon, tileSize, tileGap, labelH, nameH)
        }
    }
    globalPos := layoutData.tiles[StickyGlobalTileKey]
    groupW := Max(layoutData.width, globalPos.x + tileSize)
    groupH := Max(layoutData.height, globalPos.y + UiPadSize() + 1)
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
    global BigStickyX, BigStickyY, BigStickyLabelWindows, BigStickyLabels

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
    unusedLabels := []
    for id, lbl in BigStickyLabelWindows {
        if !activeLabels.Has(id)
            unusedLabels.Push(id)
    }
    for id in unusedLabels {
        lbl := BigStickyLabelWindows[id]
        if BigStickyLabels.Has(lbl.Hwnd)
            BigStickyLabels.Delete(lbl.Hwnd)
        DestroyLabelWindow(lbl)
        BigStickyLabelWindows.Delete(id)
    }
}

UpdateBigStickyTiles(entries, layoutData)
{
    global BigStickyWindows, BigStickyHwndKeys, BigStickyDots, BigStickyPositions
    global BigStickyOrdinalLabelControls, BigStickyLabels, BigStickyLabelGui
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

        ordinalText := entry.isGlobal ? "G" : entry.label      ; Global: the letter G in the same square
        if (ordinalText != "") {
            activeOrdinals[entry.key] := true
            if !BigStickyOrdinalLabelControls.Has(entry.key) {
                ctrl := BigStickyLabelGui.Add("Text", Format("x0 y0 w{} h{} Hidden Center +0x200 c303030 BackgroundE8E8E8", UiS(22), UiS(18))
                    , ordinalText)
                BigStickyOrdinalLabelControls[entry.key] := ctrl
            }
            ctrl := BigStickyOrdinalLabelControls[entry.key]
            ctrl.Text := ordinalText
            ctrl.Move(pos.x + UiS(4), pos.y + UiS(3), UiS(22), UiS(18))
            ctrl.Opt("-Hidden")
            BigStickyLabels[ctrl.Hwnd] := entry.key
            SetBigStickyOrdinalStyle(entry.key, ctrl, entry.isGlobal ? GlobalTileSelected : entry.key = ActiveStickyKey)
        }
    }
    for key, ctrl in BigStickyOrdinalLabelControls {
        if !activeOrdinals.Has(key) {
            ctrl.Opt("+Hidden")
            if BigStickyLabels.Has(ctrl.Hwnd)
                BigStickyLabels.Delete(ctrl.Hwnd)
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

BuildBigStickyPositions(groups, categories, layout, originX, originY, mon
    , tileSize, tileGap, labelH, nameH := 18)
{
    ; Per pad: the brush name sits ABOVE it, glued to it (nameH). Per category: a vertical bar glued to the
    ; LEFT of its first pad (labelH wide, as high as a pad). Both are drawn under the shadow of the pads.
    stripW := UiStripW()                ; margin kept free on the left for the command strip
    barW := labelH                      ; width of the vertical category bar
    tiles := Map()
    labels := []                        ; category bars: {text, key, x, y, w, h}
    names := []                         ; brush names: {key, text, x, y}
    maxX := stripW
    maxY := 0
    colStep := tileSize + tileGap       ; horizontal step

    if (layout = "Horizontal") {
        rightExtent := mon.r - originX
        cursorX := stripW
        rowY := 0
        rowH := nameH + tileSize        ; a row: the name band, then the pads
        for category in categories {
            items := groups[category]
            isGlobal := items[1].isGlobal     ; Global is labelled like a brush (name above), not like a category
            if (cursorX + (isGlobal ? 0 : barW) + tileSize > rightExtent && cursorX > stripW) {
                rowY += rowH + tileGap
                cursorX := stripW
            }
            if (!isGlobal) {
                labels.Push({text: category, key: items[1].key, x: cursorX, y: rowY + nameH, w: barW, h: tileSize})
                cursorX += barW
            }
            for entry in items {
                if (cursorX + tileSize > rightExtent && cursorX > stripW) {
                    rowY += rowH + tileGap
                    cursorX := stripW
                }
                px := cursorX
                py := rowY + nameH
                tiles[entry.key] := {x: px, y: py}
                if (isGlobal)
                    names.Push({key: entry.key, text: category, x: px, y: rowY})
                else if (entry.brushName != "")
                    names.Push({key: entry.key, text: entry.brushName, x: px, y: rowY})
                maxX := Max(maxX, px + tileSize)
                maxY := Max(maxY, py + tileSize)
                cursorX += colStep
            }
        }
    } else {
        availableH := mon.b - originY
        columnX := stripW
        cursorY := 0
        for category in categories {
            items := groups[category]
            isGlobal := items[1].isGlobal
            firstCellH := tileSize + ((isGlobal || items[1].brushName != "") ? nameH : 0)
            if (cursorY + firstCellH > availableH && cursorY > 0) {
                columnX += barW + colStep
                cursorY := 0
            }
            tileY := cursorY
            for index, entry in items {
                hasName := isGlobal || entry.brushName != ""
                nameOffset := hasName ? nameH : 0
                cellH := tileSize + nameOffset
                if (tileY + cellH > availableH) {
                    columnX += barW + colStep
                    tileY := 0
                }
                px := columnX + barW
                py := tileY + nameOffset
                tiles[entry.key] := {x: px, y: py}
                if (index = 1 && !isGlobal)
                    labels.Push({text: category, key: entry.key, x: columnX, y: py, w: barW, h: tileSize})
                if (hasName)
                    names.Push({key: entry.key, text: isGlobal ? category : entry.brushName, x: px, y: tileY})
                maxX := Max(maxX, px + tileSize)
                maxY := Max(maxY, tileY + cellH)
                tileY += cellH + tileGap
            }
            cursorY := tileY
        }
    }

    return {tiles: tiles, labels: labels, names: names, width: maxX, height: maxY}
}

HideBigStickyGroup()
{
    global BigStickyWindows, BigStickyDots, BigStickyLabelGui, BigStickyCommandGui, BigStickyLabelWindows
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
    global StickyColors, StickyBrushInfo, StickyBrushValues, StickyGlobalTileKey, GlobalColor
    global MiniStickyOrdinals

    MiniStickyOrdinals := Map()
    entries := []
    signature := "mini|"      ; never empty: the palette and its pads stay up even with no Sticky
    presetOrdinals := Map()
    for key, color in StickyColors {
        if (!StickyBrushInfo.Has(key) || !StickyBrushValues.Has(key))
            continue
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
    global MiniStickyLayout, StickyTileX, StickyTileY
    global CategoryLogoHeight, CategoryLogoWidthMini, CategoryLogoGapMini

    ui := UiMini()
    tileSize := ui.tile
    maxWidth := mon.r - mon.l
    monH := mon.b - mon.t
    categoryLabelWidths := Map()
    categoryLogoFiles := Map()
    labelGap := ui.labelGap
    groupGap := ui.groupGap
    clusterGap := ui.clusterGap
    clusterH := ui.clusterH         ; name band + 2 Sticky rows (underline included)
    miniLogoHeight := UiS(CategoryLogoHeight)
    miniLogoWidth := UiS(CategoryLogoWidthMini)
    miniLogoGap := UiS(CategoryLogoGapMini)
    rowStep := Max(clusterH, miniLogoHeight) + UiS(6)
    nameY := ui.nameY
    brushNameY := 0
    nameH := ui.nameH
    groups := Map()
    for entry in entries {
        if (!groups.Has(entry.category))
            groups[entry.category] := []
        groups[entry.category].Push(entry)
    }

    orderedCategories := []
    if (groups.Has("Global"))
        orderedCategories.Push("Global")

    for category in ["Oil", "ExpressOil", "Watercolor", "Ink", "Pencil", "Pastel", "Marker", "Airbrush"] {
        if (groups.Has(category))
            orderedCategories.Push(category)
    }

    for category, groupEntries in groups {
        if (category != "Global"
            && category != "Oil" && category != "ExpressOil" && category != "Watercolor"
            && category != "Ink" && category != "Pencil" && category != "Pastel"
            && category != "Marker" && category != "Airbrush")
            orderedCategories.Push(category)
    }

    for category in orderedCategories {
        labelStyle := GetStickyTileCategoryStyle(category)
        categoryLabelWidths[category] := MeasureStickyCategoryLabelWidth(labelStyle.text)
        categoryLogoFiles[category] := GetCategoryLogoFile(category)
        signature .= "|MiniLogo:" . category . ":" . categoryLogoFiles[category]
    }
    signature .= "|MiniLogoHeight:" . miniLogoHeight
    signature .= "|MiniLogoWidth:" . miniLogoWidth . "|MiniLogoGap:" . miniLogoGap

    tilePositions := []
    labelPositions := []
    namePositions := []
    paletteW := 0
    paletteH := 0
    layout := (MiniStickyLayout = "Vertical") ? "Vertical" : "Horizontal"
    signature .= "|Layout:" . layout . "|Cluster"

    ; Water/opacity pad block (command strip + square): left of the palette in
    ; Horizontal layout, above it in Vertical layout.
    padBlockW := UiStripW() + MiniPadSize + MiniGlobalPadGap() + MiniPadSize   ; strip + Global pad + Sticky pad
    padBlockH := UiBigNameH() + MiniPadSize + 2   ; name band + pads
    padGap := ui.padGap
    padOffX := 0, padOffY := 0
    contentShiftX := 0, padShiftX := 0
    if (layout = "Vertical")
        padOffY := padBlockH + padGap
    else
        padOffX := padBlockW + padGap
    signature .= "|Pad:" . MiniPadSize

    if (layout = "Vertical") {
        ; Categories one under the other. A category logo sits left of its first cluster;
        ; categories without a logo keep the existing title above the clusters.
        titleH := ui.titleH
        titleGap := ui.titleGap
        categorySpacing := ui.categorySpacing
        verticalClusterGap := ui.vClusterGap
        categoryClusters := Map()
        categoryClusterWidths := Map()
        colWidth := ui.colMin
        for category in orderedCategories {
            categoryClusters[category] := BuildMiniStickyClusters(groups[category], nameY, 8, nameH, true)
            clusterColumnW := ui.colMin
            for cluster in categoryClusters[category]
                clusterColumnW := Max(clusterColumnW, cluster.w)
            categoryClusterWidths[category] := clusterColumnW
            if (categoryLogoFiles[category] != "")
                colWidth := Max(colWidth, miniLogoWidth + miniLogoGap + clusterColumnW)
            else
                colWidth := Max(colWidth, Max(categoryLabelWidths[category], clusterColumnW))
        }
        x := 0
        y := 0
        for category in orderedCategories {
            logoFile := categoryLogoFiles[category]
            hasLogo := logoFile != ""
            labelW := hasLogo ? miniLogoWidth : categoryLabelWidths[category]
            clusterColumnW := categoryClusterWidths[category]
            categoryGroupW := hasLogo ? labelW + miniLogoGap + clusterColumnW : 0
            categoryGroupX := x
            if (hasLogo)
                categoryGroupX := x + ((colWidth - categoryGroupW) // 2)
            needLabel := true
            for cluster in categoryClusters[category] {
                if (hasLogo)
                    blockH := (needLabel ? Max(cluster.h, miniLogoHeight) : cluster.h) + verticalClusterGap
                else
                    blockH := cluster.h + verticalClusterGap
                        + (needLabel ? titleH + titleGap : 0)
                logoSlotUsed := false
                logoSlotH := cluster.h
                if (y > 0 && y + blockH > monH - padOffY) {
                    x += colWidth + groupGap
                    y := 0
                    categoryGroupX := x
                    if (hasLogo)
                        categoryGroupX := x + ((colWidth - categoryGroupW) // 2)
                    needLabel := true
                }
                if (needLabel) {
                    labelStyle := GetStickyTileCategoryStyle(category)
                    if (hasLogo) {
                        logoSlotH := Max(cluster.h, miniLogoHeight)
                        logoY := y + (logoSlotH - miniLogoHeight) // 2
                        logoSlotUsed := true
                        labelPositions.Push({category: category, logoFile: logoFile
                            , x: categoryGroupX, y: logoY, w: labelW, h: miniLogoHeight
                            , text: labelStyle.text, background: labelStyle.background
                            , foreground: labelStyle.foreground})
                        clusterY := y + (logoSlotH - cluster.h) // 2
                    } else {
                        labelPositions.Push({category: category, logoFile: ""
                            , x: x + (colWidth - labelW) // 2, y: y, w: labelW, h: titleH, text: labelStyle.text
                            , background: labelStyle.background, foreground: labelStyle.foreground})
                        y += titleH + titleGap
                        clusterY := y
                    }
                    needLabel := false
                } else {
                    clusterY := y
                }
                if (hasLogo)
                    clusterX := categoryGroupX + labelW + miniLogoGap
                else
                    clusterX := x + ((colWidth - cluster.w) // 2)
                for t in cluster.tiles
                    tilePositions.Push({entry: t.entry, x: clusterX + t.x, y: clusterY + t.y
                        , indicatorAboveName: t.indicatorAboveName})
                if (cluster.name != "")
                    namePositions.Push({key: cluster.tiles[1].entry.key, text: cluster.name
                        , x: clusterX, y: clusterY + brushNameY, w: cluster.w})
                paletteH := Max(paletteH, clusterY + cluster.h)
                if (logoSlotUsed)
                    paletteH := Max(paletteH, y + logoSlotH)
                y := y + (logoSlotUsed ? logoSlotH : cluster.h) + verticalClusterGap
                paletteW := Max(paletteW, x + colWidth)
            }
            y += categorySpacing
        }
    } else {
        row := 0
        x := 0
        for category in orderedCategories {
            labelW := categoryLabelWidths[category]
            logoFile := categoryLogoFiles[category]
            hasLogo := logoFile != ""
            categorySlotW := hasLogo ? miniLogoWidth : labelW
            categorySlotGap := hasLogo ? miniLogoGap : labelGap
            clusters := BuildMiniStickyClusters(groups[category], nameY, 100000, nameH)
            needLabel := true
            for cluster in clusters {
                Loop {
                    start := needLabel ? x + categorySlotW + categorySlotGap : x
                    if (x = 0 || start + cluster.w <= maxWidth - padOffX)
                        break
                    row += 1
                    x := 0
                    needLabel := true
                }
                if (needLabel) {
                    labelStyle := GetStickyTileCategoryStyle(category)
                    labelPositions.Push({category: category, logoFile: logoFile
                        , x: x, y: row * rowStep + brushNameY, w: categorySlotW
                        , h: hasLogo ? miniLogoHeight : ui.titleH, text: labelStyle.text
                        , background: labelStyle.background, foreground: labelStyle.foreground})
                    start := x + categorySlotW + categorySlotGap
                    needLabel := false
                    paletteW := Max(paletteW, x + categorySlotW)
                }
                baseY := row * rowStep
                for t in cluster.tiles
                    tilePositions.Push({entry: t.entry, x: start + t.x, y: baseY + t.y
                        , indicatorAboveName: t.indicatorAboveName})
                if (cluster.name != "")
                    namePositions.Push({key: cluster.tiles[1].entry.key, text: cluster.name
                        , x: start, y: baseY + brushNameY, w: cluster.w})
                paletteW := Max(paletteW, start + cluster.w)
                x := start + cluster.w + clusterGap
            }
            x += groupGap - clusterGap
        }
        paletteH := row * rowStep + Max(clusterH, miniLogoHeight)
    }

    ; Vertical layout: the pad block and the palette content are centered on each other
    ; (the narrower one is shifted right by half the difference).
    if (layout = "Vertical") {
        contentShiftX := Max(0, (padBlockW - paletteW) // 2)
        padShiftX := Max(0, (paletteW - padBlockW) // 2)
    }

    ; shift the palette content to make room for the pad block
    for position in tilePositions {
        position.x += padOffX + contentShiftX
        position.y += padOffY
    }
    for position in labelPositions {
        position.x += padOffX + contentShiftX
        position.y += padOffY
    }
    for position in namePositions {
        position.x += padOffX + contentShiftX
        position.y += padOffY
    }
    if (layout = "Vertical") {
        paletteW := Max(paletteW, padBlockW)
        paletteH += padOffY
    } else {
        paletteW := Max(paletteW + padOffX, padBlockW)
        paletteH := Max(paletteH, padBlockH)
    }

    if (centerOnFirstShow) {
        StickyTileX := mon.l + Max(0, ((mon.r - mon.l) - paletteW) // 2)
        StickyTileY := mon.t + Max(0, ((mon.b - mon.t) - paletteH) // 2)
    } else {
        if (paletteH <= mon.b - mon.t)
            StickyTileY := Max(mon.t, Min(StickyTileY, mon.b - paletteH))
        else
            StickyTileY := mon.t
        StickyTileX := Max(mon.l, Min(StickyTileX, mon.r - paletteW))
    }

    return {signature: signature, ui: ui, tileSize: tileSize
        , tilePositions: tilePositions, labelPositions: labelPositions, namePositions: namePositions
        , paletteW: paletteW, paletteH: paletteH, nameH: nameH, padShiftX: padShiftX}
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
                , label.text, false, label.text != "Global")  ; Global: like a brush name, not a category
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

BuildMiniStickyClusters(categoryEntries, nameY, perCluster := 8, tilesTopY := 14, compactUnnamed := false)
{
    ; One cluster per brush: the name is above the Sticky tiles.
    ; Up to 8 stickys: 4 on the first row then the rest below. Beyond 8: top row = ceil(n/2), bottom row = the rest.
    ; perCluster splits a brush into several clusters (Vertical layout: 8; Horizontal: no split).
    global StickyGlobalTileKey
    ui := UiMini()
    stepX := ui.stepX, minNameW := ui.nameMinW
    brushGroups := Map(), brushOrder := []
    for entry in categoryEntries {
        brushKey := entry.HasOwnProp("brushKey") ? entry.brushKey : entry.key
        if (!brushGroups.Has(brushKey)) {
            brushGroups[brushKey] := []
            brushOrder.Push(brushKey)
        }
        brushGroups[brushKey].Push(entry)
    }

    clusters := []
    for brushKey in brushOrder {
        list := brushGroups[brushKey]
        first := 1
        while (first <= list.Length) {
            count := Min(perCluster, list.Length - first + 1)
            topCount := count <= 8 ? Min(4, count) : Ceil(count / 2)
            botCount := count - topCount
            name := (first = 1 && list[1].HasOwnProp("brushName")) ? list[1].brushName : ""
            clusterTopY := (compactUnnamed && name = "") ? 0 : tilesTopY
            clusterBottomY := clusterTopY + ui.stepY
            w := topCount * stepX - ui.gap
            if (name != "")
                w := Max(w, minNameW)
            clusterH := Max(name != "" ? ui.nameH : 0, clusterTopY + ui.tile)
            if (botCount > 0)
                clusterH := Max(clusterH, clusterBottomY + ui.tile)
            tiles := []
            Loop count {
                i := A_Index
                if (i <= topCount) {
                    rowCount := topCount
                    idx := i
                    ty := clusterTopY
                } else {
                    rowCount := botCount
                    idx := i - topCount
                    ty := clusterBottomY
                }
                entry := list[first + i - 1]
                rowW := rowCount * stepX - ui.gap
                tiles.Push({entry: entry, x: (w - rowW) // 2 + (idx - 1) * stepX, y: ty
                    , indicatorAboveName: false})
            }
            clusters.Push({tiles: tiles, w: w, h: clusterH, name: name})
            first += count
        }
    }
    return clusters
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
    global StickyUnderlineShownKey

    if (!IsObject(StickyUnderlineTop) || !IsObject(StickyUnderlineBottom))
        return
    ui := UiMini()

    if (ActiveStickyKey != "" && StickyTilePositions.Has(ActiveStickyKey)) {
        pos := StickyTilePositions[ActiveStickyKey]
        if (pos.indicatorAboveName) {
            StickyUnderlineTop.Move(pos.x, pos.y - 2 * ui.underlineH)
            StickyUnderlineBottom.Move(pos.x, pos.y - ui.underlineH)
        } else {
            StickyUnderlineTop.Move(pos.x, pos.y + ui.tile)
            StickyUnderlineBottom.Move(pos.x, pos.y + ui.tile + ui.underlineH)
        }
        StickyUnderlineTop.Visible := true
        StickyUnderlineBottom.Visible := true
        StickyUnderlineShownKey := ActiveStickyKey
    } else if (StickyUnderlineShownKey != "") {
        StickyUnderlineTop.Visible := false
        StickyUnderlineBottom.Visible := false
        StickyUnderlineShownKey := ""
    }
}

GetStickyTileCategoryStyle(category)
{
    normalized := StrLower(category)
    if (normalized = "global")
        return {text: "Glob", background: "454545", foreground: "FFFFFF"}
    if (normalized = "watercolor")
        return {text: "WCo", background: "C4CBF8", foreground: "000000"}
    if (normalized = "ink")
        return {text: "Ink", background: "000000", foreground: "FFFFFF"}
    return {text: GetStickyCategoryShortText(category), background: "454545", foreground: "FFFFFF"}
}

MeasureStickyCategoryLabelWidth(text)
{
    global UiScalePercent
    static widthCache := Map()
    cacheKey := text . "|" . UiScalePercent
    if (widthCache.Has(cacheKey))
        return widthCache[cacheKey]

    screenDC := DllCall("user32\GetDC", "Ptr", 0, "Ptr")
    if (!screenDC)
        throw Error("Could not measure the Sticky category label.")

    font := 0
    oldFont := 0
    try {
        dpiY := DllCall("gdi32\GetDeviceCaps", "Ptr", screenDC, "Int", 90, "Int")
        if (dpiY <= 0)
            throw Error("Could not read the display DPI for Sticky category labels.")
        fontHeight := -DllCall("Kernel32\MulDiv", "Int", UiFont(9), "Int", dpiY, "Int", 72, "Int")
        font := DllCall("gdi32\CreateFontW", "Int", fontHeight, "Int", 0, "Int", 0, "Int", 0
            , "Int", 700, "UInt", 0, "UInt", 0, "UInt", 0, "UInt", 1, "UInt", 0
            , "UInt", 0, "UInt", 5, "UInt", 0, "Str", "Segoe UI", "Ptr")
        if (!font)
            throw Error("Could not create the Sticky category label font.")
        oldFont := DllCall("gdi32\SelectObject", "Ptr", screenDC, "Ptr", font, "Ptr")
        if (!oldFont)
            throw Error("Could not select the Sticky category label font.")

        size := Buffer(8, 0)
        if (!DllCall("gdi32\GetTextExtentPoint32W", "Ptr", screenDC, "Str", text
            , "Int", StrLen(text), "Ptr", size, "Int"))
            throw Error("Could not measure the Sticky category label text.")
        width := Max(UiS(36), NumGet(size, 0, "Int") + UiS(20))     ; + the two rounded ends
        widthCache[cacheKey] := width
        return width
    } finally {
        if (oldFont)
            DllCall("gdi32\SelectObject", "Ptr", screenDC, "Ptr", oldFont, "Ptr")
        if (font)
            DllCall("gdi32\DeleteObject", "Ptr", font, "Int")
        DllCall("user32\ReleaseDC", "Ptr", 0, "Ptr", screenDC, "Int")
    }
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

FindBrushCategoryPanel(categoryId)
{
    return FindRebelleElement({AutomationId: categoryId})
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

GetBrushCategoryButtonId(category)
{
    if (!RegExMatch(category, "(?:^|_)PAINT_(.+)$", &match))
        return ""

    buttonSuffix := ""
    for word in StrSplit(match[1], "_")
        buttonSuffix .= StrUpper(SubStr(word, 1, 1)) . StrLower(SubStr(word, 2))
    return "MainWindow.DockTools.PanelBrushes.frame.framePaintModes.buttonPaint" . buttonSuffix
}

GetBrushGroupName(brush)
{
    global NavWinExe

    categoryId := "MainWindow.DockBrushes.PanelBrushPresets.frameToolSettings.FRAME_" . brush.category
    for hwnd in WinGetList("ahk_group " . NavWinExe) {
        try {
            root := UIA.ElementFromHandle(hwnd)
            categoryPanel := root.FindFirst({AutomationId: categoryId})
            if (!categoryPanel)
                continue
            brushItem := FindBrushListItem(categoryPanel, brush.name)
            if (!brushItem)
                continue
            groupContainer := brushItem.Parent.Parent
            groupHeader := groupContainer.FindFirst({Type: "Text"})
            if (groupHeader)
                return groupHeader.Name
        } catch {
        }
    }
    return ""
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

#HotIf XYGestureActive

~*LButton Up::
{
    FinishXYGesture()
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

; =====================================
; PANEL INTERACTION REFRESH
; =====================================
PanelInteractionRefresh()
{
    global WaterEl, OpacityEl, LastToolId
    global SyncAwaitingGesture
    WaterEl := ""
    OpacityEl := ""
    LastToolId := ""
    SyncAwaitingGesture := false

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

ExitStickyAfterBrushCategoryClick()
{
    global ActiveStickyKey, StickyColors, StickySequenceActive, ReturnGlobalColor
    global SpreadStickyColorEnabled, SpreadExitColor, CachedBrushInfo
    global GlobalTileSelected

    key := ActiveStickyKey
    if (key = "" || !StickyColors.Has(key))
        return

    SpreadExitColor := ""
    TryReadCurrentHex(&SpreadExitColor)
    if (!SpreadStickyColorEnabled && ReturnGlobalColor != "") {
        brush := IsObject(CachedBrushInfo) ? CachedBrushInfo : {name: "selected brush"}
        ApplyReturnGlobalColor(brush, ReturnGlobalColor)
    } else if (SpreadStickyColorEnabled && RegExMatch(SpreadExitColor, "i)^[0-9a-f]{6}$")) {
        SetGlobalSpreadColor(SpreadExitColor)
    }

    ActiveStickyKey := ""
    ClearLeftSticky()
    StickySequenceActive := false
    GlobalTileSelected := false
    ReturnGlobalColor := ""
    RefreshStickyTileRow()
    ; keep the periodic timer: a negative period would turn it into a one-shot and stop the sync
    SetTimer SyncDotColor, 450
}

TrackXYGesture()
{
    global XYGestureActive, MiniPadVisible, XYGestureMiniTileRelative
    global MiniTilePadGesture
    if (!XYGestureActive)
        return

    if !IsPhysicalLButtonDown() {
        if (XYGestureMiniTileRelative && IsObject(MiniTilePadGesture)
            && (MiniTilePadGesture.phase = "previewing"
                || MiniTilePadGesture.phase = "released")) {
            MouseGetPos &releaseX, &releaseY
            QueueMiniTilePadGestureFinish(MiniTilePadGesture, releaseX, releaseY)
            return
        }
        FinishXYGesture()
        return
    }

    MouseGetPos &x, &y
    if (!XYGestureActive)
        return

    if (!MiniPadVisible)
        return

    if (XYGestureMiniTileRelative) {
        UpdateMiniTilePadXYGesture(x, y)
        return
    }

    ; the drag keeps working outside the square: the position is clamped to its edges
    state := GetXYPositionFast(x, y, &pctX, &pctY, true)
    if (XYGestureActive && state = "zone")
        UpdateXYGesturePoint(x, y, pctX, pctY)
}

UpdateMiniTilePadXYGesture(x, y, allowAfterRelease := false)
{
    global MiniPadSize, XYGestureMiniTileStartX, XYGestureMiniTileStartY
    global XYGestureMiniTileStartWater, XYGestureMiniTileStartOpacity
    global PendingValid, PendingWater, PendingOpacity

    zone := Max(1, MiniPadSize - 2)
    water := Max(1, Min(100, Round(XYGestureMiniTileStartWater
        + (x - XYGestureMiniTileStartX) * 100 / zone)))
    opacity := Max(1, Min(100, Round(XYGestureMiniTileStartOpacity
        + (y - XYGestureMiniTileStartY) * 100 / zone)))

    if (PendingValid && water = PendingWater && opacity = PendingOpacity)
        return
    if (!PendingValid && water = XYGestureMiniTileStartWater
        && opacity = XYGestureMiniTileStartOpacity)
        return

    UpdateXYGesturePoint(x, y, water - 1, opacity - 1, allowAfterRelease)
}

BeginXYGestureAxisLock(x, y, pctX, pctY)
{
    global XYShiftLockActive, XYShiftLockAxis
    global XYShiftStartX, XYShiftStartY, XYShiftStartPctX, XYShiftStartPctY
    global XYShiftStartWater, XYShiftStartOpacity
    global MiniPadVisible

    XYShiftLockActive := GetKeyState("Shift", "P")
    XYShiftLockAxis := ""
    if (!XYShiftLockActive)
        return

    XYShiftStartX := x
    XYShiftStartY := y
    XYShiftStartPctX := pctX
    XYShiftStartPctY := pctY
    if (MiniPadVisible)
        GetMiniPadValues(&padColor, &XYShiftStartWater, &XYShiftStartOpacity)
    else {
        XYShiftStartWater := ReadWater()
        XYShiftStartOpacity := ReadOpacity()
    }
}

ConstrainXYGestureAxis(x, y, &pctX, &pctY)
{
    global XYShiftLockActive, XYShiftLockAxis
    global XYShiftStartX, XYShiftStartY, XYShiftStartPctX, XYShiftStartPctY
    global XYShiftStartWater, XYShiftStartOpacity

    if (!XYShiftLockActive)
        return

    if (XYShiftLockAxis = "") {
        dx := Abs(x - XYShiftStartX)
        dy := Abs(y - XYShiftStartY)
        if (Max(dx, dy) >= 5)
            XYShiftLockAxis := dx >= dy ? "horizontal" : "vertical"
    }

    if (XYShiftLockAxis = "horizontal") {
        pctX := XYShiftStartWater - 0.5 + (pctX - XYShiftStartPctX)
        pctY := XYShiftStartOpacity - 0.5
    } else if (XYShiftLockAxis = "vertical") {
        pctX := XYShiftStartWater - 0.5
        pctY := XYShiftStartOpacity - 0.5 + (pctY - XYShiftStartPctY)
    } else {
        pctX := XYShiftStartWater - 0.5
        pctY := XYShiftStartOpacity - 0.5
    }
}

UpdateXYGesturePoint(x, y, pctX, pctY, allowAfterRelease := false)
{
    global PendingValid, PendingX, PendingY, PendingWater, PendingOpacity, XYGestureActive
    global DotDiameter, DotOuterWidth
    global XYShiftLockActive, MiniPadVisible

    if (!XYGestureActive && !allowAfterRelease)
        return

    ConstrainXYGestureAxis(x, y, &pctX, &pctY)
    PendingWater := Max(1, Min(100, Floor(pctX) + 1))
    PendingOpacity := Max(1, Min(100, Floor(pctY) + 1))
    if (!MiniPadVisible && CurrentToolHasNoWater())
        PendingWater := 0               ; brush without Water field: the X axis is ignored
    PendingX := x
    PendingY := y
    PendingValid := true
    ; the dot sits on the exact value position (Shift lock, or pointer outside the
    ; square while dragging)
    if (GetDotPosFromValues(PendingWater, PendingOpacity, &dotX, &dotY)) {
        PendingX := dotX
        PendingY := dotY
    }
    if (MiniPadVisible)
        GetMiniPadValues(&padColor, &padWater, &padOpacity)
    UpdateDot(PendingX, PendingY, PendingOpacity, MiniPadVisible ? padColor : "")
    RaiseXYPadDragGuard()
    ; same value tooltip as the Big squares
    ; shown right under the dot, roughly centered on it
    ToolTip((PendingWater > 0 ? "Water " . PendingWater . "  /  " : "") . "Opacity " . PendingOpacity
        , Integer(PendingX) - 65, Integer(PendingY) + DotDiameter // 2 + DotOuterWidth + 6)
    SetTimer ClearBigStickyGestureTip, 0
    SetTimer ClearBigStickyGestureTip, -500
    ShowXYColorSquare(PendingOpacity, "waterOpacityPad")
}

FinishXYGesture(finalPosition := "")
{
    global XYGestureActive, PendingValid, PendingX, PendingY
    global PendingWater, PendingOpacity, SyncAwaitingGesture
    global SyncExpectedWater, SyncExpectedOpacity, SyncExpectedToolId
    global LastToolId, IgnorePanelRefreshUntil
    global XYShiftLockActive, XYShiftLockAxis
    global MiniPadVisible, XYGestureMiniTileRelative, MiniPadSourceKey, ActiveStickyKey

    HideXYPadDragGuard()
    if (!XYGestureActive)
        return

    if (PendingValid) {
        SyncExpectedWater := -1
        SyncExpectedOpacity := -1
        SyncExpectedToolId := LastToolId
        SyncAwaitingGesture := true
        IgnorePanelRefreshUntil := A_TickCount + 350
    }

    XYGestureActive := false
    SetTimer TrackXYGesture, 0

	
    if (IsObject(finalPosition)) {
        x := finalPosition.x
        y := finalPosition.y
    } else {
        MouseGetPos &x, &y
    }
    if (MiniPadVisible && XYGestureMiniTileRelative) {
        UpdateMiniTilePadXYGesture(x, y, true)
    } else if (MiniPadVisible) {
        state := GetXYPositionFast(x, y, &pctX, &pctY, true)
        if (state = "zone")
            UpdateXYGesturePoint(x, y, pctX, pctY, true)
    }

    if (PendingValid) {
        SyncExpectedWater := PendingWater
        SyncExpectedOpacity := PendingOpacity
        SyncExpectedToolId := LastToolId
        if (MiniPadVisible)
            GetMiniPadValues(&padColor, &padWater, &padOpacity)
        UpdateDot(PendingX, PendingY, PendingOpacity, MiniPadVisible ? padColor : "")
        if (MiniPadVisible && MiniPadSourceKey != "" && MiniPadSourceKey != ActiveStickyKey) {
            ; Sticky pad on a Sticky that is not active: keep the dragged values, then select it
            ; (the recall writes its stored water/opacity into the brush), like Big.
            CommitMiniPadValues(PendingWater, PendingOpacity)
            recallKey := MiniPadSourceKey, recallHwnd := GetNavWindowHwnd()
            recallColor := GetStickyPaletteDotColor(recallKey)
            SetTimer (*) => RecallStickyBrush(recallKey, recallHwnd, false, recallColor), -1
        } else {
            WriteBrushValues(PendingWater, PendingOpacity)
            if (MiniPadVisible)
                CommitMiniPadValues(PendingWater, PendingOpacity)
            else
                SaveActiveStickyValues(PendingWater, PendingOpacity)
        }
        SyncExpectedWater := PendingWater
        SyncExpectedOpacity := PendingOpacity
        SyncExpectedToolId := LastToolId
        SyncAwaitingGesture := true
        SetTimer HideXYColorSquare, -500
    } else {
        HideXYColorSquare()
		
    }
    PendingValid := false
    XYGestureMiniTileRelative := false
    XYShiftLockActive := false
    XYShiftLockAxis := ""

    ; Done last: UpdateXYGesturePoint above re-displays the value tooltip and re-arms its timer
    SetTimer ClearBigStickyGestureTip, 0
    ToolTip()                                     ; value tooltip stops as soon as the click is released
}

SaveActiveStickyValues(water, opacity)
{
    global ActiveStickyKey, StickyBrushValues

    if (ActiveStickyKey = "" || !StickyBrushValues.Has(ActiveStickyKey))
        return
    StickyBrushValues[ActiveStickyKey] := {
        water: Max(0, Min(100, Integer(water))),
        opacity: Max(0, Min(100, Integer(opacity)))
    }
    SaveStickyPresets()
}

; =====================================
; WATCHDOG
; =====================================
Watchdog()
{
    static wasActive := false, hotkeysSuspended := false, lastActive := 0
    global NavWinExe, DotGui, LastDotSyncKey, XYGestureActive

    hwnd := WinActive("ahk_group " . NavWinExe)
	if (IsPointerButtonDown() || IsBigStickyGestureActive() || XYGestureActive)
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
            if (!XYGestureActive)
                SetTimer TrackXYGesture, 0
            LastDotSyncKey := ""
            if (DotGuiWindowExists())
                DotGui.Hide()
        }
        if (!XYGestureActive && !IsPointerButtonDown() && !hotkeysSuspended) {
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
        if (XYGestureActive && IsPointerButtonDown())
            SetTimer TrackXYGesture, 20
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
    global ColorDragTarget, GlobalColorBase, GlobalColor

    if (ColorDragActive)
        FinishColorDragTracking()
    target := GetColorDragTarget()
    if (target = "")
        return
    ColorDragTarget := target
    GlobalColorBase := GlobalColor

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
    global GlobalColorBase, GlobalColor, StickyGlobalTileKey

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
        wasSplit := NormalizeStickyHexColor(GlobalColorBase) != NormalizeStickyHexColor(GlobalColor)
        GlobalColorBase := ""
        if (wasSplit)
            UpdateBigStickyColor(StickyGlobalTileKey, GlobalColor)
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
    global GlobalTileSelected, ActiveStickyKey, StickyColors, StickyBrushInfo

    if (GlobalTileSelected || !IsObject(brush) || ActiveStickyKey = ""
        || !StickyColors.Has(ActiveStickyKey) || !StickyBrushInfo.Has(ActiveStickyKey))
        return ""
    ; the original brush selected in its category is not a Sticky (only its Favorites copy is)
    if (brush.HasOwnProp("nameSource") && brush.nameSource = "list")
        return ""

    info := StickyBrushInfo[ActiveStickyKey]
    return StickyInfoMatchesBrushKey(info, brush.key) ? ActiveStickyKey : ""
}

SetMiniPadSource(key)
{
    global MiniPadSourceKey, StickyColors, StickyBrushValues
    global MiniPadTintColor
    global LastDotSyncKey, MiniPadLastDotColor, MiniPadLastDotAppliedColor

    ; The Sticky pad only follows Stickies: Global (and anodyne brushes) leave it as it is.
    if (key = "" || !StickyColors.Has(key) || !StickyBrushValues.Has(key))
        return
    MiniPadSourceKey := key
    MiniPadTintColor := GetStickyPaletteDotColor(key)
    LastDotSyncKey := ""
    MiniPadLastDotColor := ""
    MiniPadLastDotAppliedColor := ""
}

GetMiniPadValues(&color, &water, &opacity)
{
    global MiniPadSourceKey, MiniPadTintColor, ActiveStickyKey
    global StickyColors, StickyBrushValues

    if (MiniPadSourceKey = "" || !StickyColors.Has(MiniPadSourceKey) || !StickyBrushValues.Has(MiniPadSourceKey)) {
        ; The bound Sticky is gone: take the active one, otherwise the pad stays empty
        MiniPadSourceKey := (ActiveStickyKey != "" && StickyColors.Has(ActiveStickyKey)
            && StickyBrushValues.Has(ActiveStickyKey)) ? ActiveStickyKey : ""
        MiniPadTintColor := MiniPadSourceKey != "" ? GetStickyPaletteDotColor(MiniPadSourceKey) : ""
    }
    if (MiniPadSourceKey = "") {
        color := "808080", water := 50, opacity := 100       ; neutral, no dot
        return
    }
    color := GetStickyPaletteDotColor(MiniPadSourceKey)      ; the dot color of a Big pad
    water := StickyBrushValues[MiniPadSourceKey].water
    opacity := StickyBrushValues[MiniPadSourceKey].opacity
}

CommitMiniPadValues(water, opacity)
{
    global MiniPadSourceKey, StickyBrushValues
    global LastDotSyncKey, MiniPadLastDotColor, MiniPadLastDotAppliedColor

    water := Max(0, Min(100, Integer(water)))
    opacity := Max(0, Min(100, Integer(opacity)))
    if (MiniPadSourceKey != "" && StickyBrushValues.Has(MiniPadSourceKey)) {
        values := StickyBrushValues[MiniPadSourceKey]
        if (values.water > 0)
            values.water := water
        values.opacity := opacity
        StickyBrushValues[MiniPadSourceKey] := values
    }
    LastDotSyncKey := ""
    MiniPadLastDotColor := ""
    MiniPadLastDotAppliedColor := ""
    SaveStickyPresets()
}

UpdateBigStickyColorFromHex(color, commit := false)
{
    global StickyDisplayMode, CachedBrushInfo, StickyColors, StickyGlobalTileKey, GlobalTileSelected

    ; Same in Big and Mini: the Sticky / Global pads follow the color panel while it is dragged
    if (!RegExMatch(color, "i)^[0-9a-f]{6}$")
        || !IsObject(CachedBrushInfo) || BigInfluenceKey != "")     ; not during an influence drag
        return

    color := StrUpper(color)
    stickyId := GetStickyModeKey(CachedBrushInfo)
    if (stickyId != "") {
        SetStickyPaletteResult(stickyId, color, commit, true)
        return
    }

    ; Option 2: an anodyne brush only feeds Global while the Global tile is selected
    if (GlobalTileSelected)
        SetGlobalPaletteResult(color, commit, true)
}

SetStickyPaletteResult(key, color, commit := false, replaceInfluence := false)
{
    global StickyGlobalTileKey, StickyColors

    if (key = StickyGlobalTileKey)
        return SetGlobalPaletteResult(color, commit, replaceInfluence)
    if (!StickyColors.Has(key))
        return false
    return SetPaletteResultCore(key, color, StickyColors[key], commit, replaceInfluence)
}

SetGlobalPaletteResult(color, commit := false, replaceInfluence := true)
{
    global StickyGlobalTileKey, GlobalColor
    global BigInfluenceMemory

    if (!RegExMatch(color, "i)^[0-9a-f]{6}$"))
        return false
    key := StickyGlobalTileKey
    if (BigInfluenceMemory.Has(key))
        BigInfluenceMemory.Delete(key)
    return SetPaletteResultCore(key, color, GlobalColor, commit, replaceInfluence)
}

; Applies the same origin/result/influence transitions to Global and Sticky palettes.
SetPaletteResultCore(key, color, originColor, commit, replaceInfluence)
{
    global StickyPaletteResults, StickyInfluenceColors
    global StickyPaletteSelectionKey, StickyPaletteSelectionColor

    if (!RegExMatch(color, "i)^[0-9a-f]{6}$"))
        return false
    color := StrUpper(color)
    originColor := NormalizeStickyHexColor(originColor)
    if (StickyPaletteSelectionKey = key)
        StickyPaletteSelectionKey := "", StickyPaletteSelectionColor := ""

    if (replaceInfluence && StickyInfluenceColors.Has(key)) {
        if (color = originColor) {
            if (StickyPaletteResults.Has(key))
                StickyPaletteResults.Delete(key)
            StickyInfluenceColors.Delete(key)
        } else {
            StickyPaletteResults[key] := color
            StickyInfluenceColors[key] := color
        }
    } else if (color = originColor && !StickyInfluenceColors.Has(key)) {
        if (StickyPaletteResults.Has(key))
            StickyPaletteResults.Delete(key)
    } else {
        StickyPaletteResults[key] := color
    }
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

InvalidateGlobalColorSample()
{
    global GlobalColorSampleKey
    GlobalColorSampleKey := ""
}

MirrorGlobalColorFromLive(brushKey, hex)
{
    global GlobalColorSampleCold, GlobalColorSampleKey, GlobalColorSampleHex, GlobalTileSelected

    if (!RegExMatch(hex, "i)^[0-9a-f]{6}$"))
        return false
    hex := StrUpper(hex)
    changed := false
    if (GlobalColorSampleCold) {
        GlobalColorSampleCold := false
    } else if (GlobalColorSampleKey != "" && GlobalColorSampleKey = brushKey
        && hex != GlobalColorSampleHex) {
        ; Option 2: an anodyne brush only feeds Global while the Global tile is selected
        if (GlobalTileSelected)
            changed := SetGlobalPaletteResult(hex, true, true)
    } else {
        changed := false
    }
    GlobalColorSampleKey := brushKey
    GlobalColorSampleHex := hex
    return changed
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
                panel := root.FindFirst({AutomationId: PropsPanelId})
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

; Exact (never substring) lookup of a ListItem by brush name inside a panel.
FindBrushListItem(panel, name)
{
    wanted := NormalizeBrushName(name)
    if (!panel || wanted = "")
        return ""
    ; Fast path: UIA name search, accepted only when the name is exactly the wanted one.
    try {
        item := panel.FindFirst({Name: name, Type: "ListItem"})
        if (item && NormalizeBrushName(item.Name) = wanted)
            return item
    } catch {
    }
    ; A short name can hit a longer one first ("Ink" / "Ink Pen"): scan for the exact match.
    try {
        for item in panel.FindAll({Type: "ListItem"}) {
            try {
                if (NormalizeBrushName(item.Name) = wanted)
                    return item
            } catch {
            }
        }
    } catch {
    }
    return ""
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

; Full name of the brush currently selected, read from the lists only (never from the Properties
; label). Searches every Rebelle window, so it works with docked and floating panels.
;   source "list"     : selected item of the category list
;   source "favorite" : selected item of Favorites (a Sticky brush); favoriteName = its full name,
;                       and the returned name/key follow the Sticky stored for that Favorites brush
; Only the periodic read of SyncDotColor uses the cache; every other caller keeps the plain search
; (script-driven changes are not physical input, so a cached "absent" could be stale for them).
GetBrushListPanel(panelId, periodic, hwnd := 0, knownRoot := "")
{
    if (periodic)
        return FindBrushListPanelCached(panelId)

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
; remembered until the next physical input or SyncIdleSafetyMs. Other code keeps the plain search.
FindBrushListPanelCached(panelId)
{
    global BrushListPanelCache, BrushListPanelMissTick, SyncIdleSafetyMs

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
        if (missAge < SyncIdleSafetyMs && A_TimeIdlePhysical >= missAge)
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

ResolveSelectedBrushName(category, &source, &favoriteName, periodic := false, hwnd := 0, knownRoot := "")
{
    global BrushListPrevL, BrushListPrevF, BrushListLastSource

    source := ""
    favoriteName := ""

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
        if (fpanel && !fpanel.IsOffscreen)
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
    stored := FindStickyIdentityByFavoriteName(category, fname)
    return IsObject(stored) ? stored.name : fname
}

GetCurrentBrushInfo(hwnd := 0, searchAllWindows := false, periodic := false)
{
    global NavWinExe, PropsPanelId, LastToolId, WaterEl, OpacityEl

    if (!hwnd)
        hwnd := GetNavWindowHwnd()
    if (!hwnd)
        return ""

    panelHwnds := searchAllWindows ? WinGetList("ahk_group " . NavWinExe) : [hwnd]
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

            panel := root.FindFirst({AutomationId: PropsPanelId})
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
            brushName := ResolveSelectedBrushName(category, &nameSource, &favoriteName
                , periodic, panelHwnd, root)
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
            return info
        } catch {
            continue
        }
    }
    return ""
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
            panel := root.FindFirst({AutomationId: PropsPanelId})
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
    global LastToolId

    if (RegExMatch(LastToolId, "PanelControls(?:Combined|Horizontal|Vertical)_(.+)$", &m))
        return CategoryHasNoWater(m[1])
    return false
}

; Both fields are needed, except for a tool known to have no Water field: its opacity field
; alone is enough (no useless rescan every second).
PropsElementsMissing()
{
    global WaterEl, OpacityEl

    return !OpacityEl || (!WaterEl && !CurrentToolHasNoWater())
}

GetPropsToolId(automationId)
{
    if (!automationId || !RegExMatch(automationId,
        "^(.*\.PanelControls(?:Combined|Horizontal|Vertical)_[^.]+)", &match))
        return ""
    return match[1]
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
    global PureColor, AppliedColor, XYGestureActive, SyncAwaitingGesture
    global SyncExpectedWater, SyncExpectedOpacity, SyncExpectedToolId, LastToolId
    global StickyColors, LastObservedBrushKey
    global SpreadStickyColorEnabled, StickySequenceActive, ReturnGlobalColor
    global LastDotSyncKey, RecallDepth, RecallSerial, GlobalTileSelected
    global MiniPadSourceKey, MiniPadTintColor
    global MiniPadLastDotColor, MiniPadLastDotAppliedColor
    global GlobalColorSampleCold
    global CachedBrushInfo, CachedBrushHwnd, CachedBrushPanelHwnd
    global LastBrushCheck, LastBrushSearch, BrushReadFailed, LastCmdBrushKnown
    global StickyBrushValues, ActiveStickyKey, GlobalColor
    global SpreadExitColor, StickyDisplayMode
    global StickyPaletteResults, StickyInfluenceColors, StickyPaletteSelectionKey, StickyPaletteSelectionColor
    global StickyHoldActive, StickyHoldBrushKey, StickyHoldTempKey, StickyHoldReleasedTick, StickyHoldGraceMs

    if (!WinActive("ahk_group " . NavWinExe) || XYGestureActive || IsPointerButtonDown()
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
            if (ActiveStickyKey != "" && StickyColors.Has(ActiveStickyKey))
                LeaveActiveSticky(brush)
            RefreshStickyTileRow()
        }
    }
    originalSelected := IsObject(brush) && ActiveStickyKey != "" && StickyColors.Has(ActiveStickyKey)
        && brush.HasOwnProp("nameSource") && brush.nameSource = "list" && A_TickCount - LastRecallTick > 2000
    if (IsObject(brush) && (brush.key != LastObservedBrushKey || originalSelected)) {
        previousBrushKey := LastObservedBrushKey
        LastObservedBrushKey := brush.key
        ; NOT excluded for a brush taken from the list: a temporary tool (eraser...) is exactly that
        holdable := (ActiveStickyKey != "" && StickyColors.Has(ActiveStickyKey)) || GlobalTileSelected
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
            GlobalTileSelected := false     ; the brush changed: no explicit global mode anymore
            if (ActiveStickyKey != "" && StickyColors.Has(ActiveStickyKey)) {
                StickyHoldLog("brush changed, no key held: sticky left")
                LeaveActiveSticky(brush)
            }
        }
        if (refresh)
            RefreshStickyTileRow()
    }
    ; Back on the brush of the sticky we left (e.g. with B after another tool): bring it back as it was
    if (IsObject(LeftSticky) && IsObject(brush) && ActiveStickyKey = "" && !GlobalTileSelected && !StickyHoldActive)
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
        && RegExMatch(newPureColor, "i)^[0-9a-f]{6}$") && !MiniInfluenceActive)
        MiniPadTintColor := GetStickyPaletteDotColor(currentStickyId)
    refreshStickySquares := false
    if (currentStickyId != "" && StickyColors.Has(currentStickyId) && !MiniInfluenceActive
        && BigInfluenceKey = "" && RegExMatch(newPureColor, "i)^[0-9a-f]{6}$")) {
        newPureColor := StrUpper(newPureColor)
        if (StickyPaletteSelectionKey = currentStickyId) {
            if (newPureColor != StickyPaletteSelectionColor) {
                StickyPaletteSelectionKey := "", StickyPaletteSelectionColor := ""
                beforeResult := StickyPaletteResults.Has(currentStickyId)
                    ? StickyPaletteResults[currentStickyId] : ""
                beforeInfluence := StickyInfluenceColors.Has(currentStickyId)
                    ? StickyInfluenceColors[currentStickyId] : ""
                SetStickyPaletteResult(currentStickyId, newPureColor, true, true)
                refreshStickySquares := beforeResult != (StickyPaletteResults.Has(currentStickyId)
                    ? StickyPaletteResults[currentStickyId] : "")
                    || beforeInfluence != (StickyInfluenceColors.Has(currentStickyId)
                    ? StickyInfluenceColors[currentStickyId] : "")
            }
        } else if (newPureColor != StickyColors[currentStickyId]) {
            beforeResult := StickyPaletteResults.Has(currentStickyId)
                ? StickyPaletteResults[currentStickyId] : ""
            beforeInfluence := StickyInfluenceColors.Has(currentStickyId)
                ? StickyInfluenceColors[currentStickyId] : ""
            if (newPureColor != StickyColors[currentStickyId]
                || (beforeInfluence != "" && beforeInfluence != newPureColor)) {
                SetStickyPaletteResult(currentStickyId, newPureColor, true, true)
                refreshStickySquares := beforeResult != (StickyPaletteResults.Has(currentStickyId)
                    ? StickyPaletteResults[currentStickyId] : "")
                    || beforeInfluence != (StickyInfluenceColors.Has(currentStickyId)
                    ? StickyInfluenceColors[currentStickyId] : "")
            }
        } else if (StickyPaletteResults.Has(currentStickyId)
            && !StickyInfluenceColors.Has(currentStickyId)) {
            StickyPaletteResults.Delete(currentStickyId)
            SaveStickyPresets()
            UpdateBigStickyColor(currentStickyId, newPureColor)
            refreshStickySquares := true
        }
    }
    if (IsObject(brush) && currentStickyId = "") {
        if (MirrorGlobalColorFromLive(brush.key, newPureColor)) {
            refreshStickySquares := true
            SaveStickyPresets()
        }
    } else if (currentStickyId != "") {
        GlobalColorSampleCold := false
        InvalidateGlobalColorSample()
    }
    if (IsObject(brush) && currentStickyId = "")
        SpreadExitColor := ""
    if refreshStickySquares
        RefreshStickyTileRow()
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
    if (padColor != MiniPadLastDotColor || padAppliedColor != MiniPadLastDotAppliedColor
        || !DotGuiWindowExists())
        CreateDotGui(padColor, padAppliedColor, false)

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
; Alt + click on a Sticky (Mini tile, Big pad or its labels) or on Global: the CURRENT brush is dipped in
; that paint. Only the paint is copied (color, water, opacity); the brush stays the same, with its own
; size and behaviour. Nothing else is touched: the selection of Stickies is not changed.
; "Water" and "Opacity" are the same two controls (spinboxWater / spinboxOpacity) in every category, even
; if oils call them Oiliness and Loading. A tool that has no Water field (pencil, pastel, airbrush, marker)
; simply ignores the water: WriteBrushValues only writes the fields that exist.
; Alt + click = pipette. It runs once the double-click delay has passed without a second click, because
; Alt + double click on the same Sticky is the DELETE gesture and must not be preceded by a pipette.
; The second click of a double click calls CancelPendingPipette() (three places: Mini press, Big press and
; the system double-click message). A later Alt + click on another Sticky replaces the pending one.
SchedulePipette(key, color := "")
{
    global PipettePendingKey, PipettePendingColor

    PipettePendingKey := key
    PipettePendingColor := color
    SetTimer RunPendingPipette, -(DllCall("GetDoubleClickTime", "UInt") + 40)
}

CancelPendingPipette()
{
    global PipettePendingKey, PipettePendingColor

    PipettePendingKey := ""
    PipettePendingColor := ""
    SetTimer RunPendingPipette, 0
}

RunPendingPipette()
{
    global PipettePendingKey, PipettePendingColor

    key := PipettePendingKey
    color := PipettePendingColor
    PipettePendingKey := ""
    PipettePendingColor := ""
    if (key = "")
        return
    PipetteStickyToCurrentBrush(key, GetNavWindowHwnd(), color)
}

PipetteStickyToCurrentBrush(key, hwnd, colorOverride := "")
{
    global StickyColors, StickyBrushValues, StickyGlobalTileKey
    global GlobalColor, GlobalWater, GlobalOpacity, GlobalTileSelected
    global StickyPaletteSelectionKey, StickyPaletteSelectionColor, MiniPadTintColor
    global RecallDepth, RecallSerial

    if (RecallDepth > 0)                          ; a recall or another pipette is running
        return
    RecallDepth += 1
    try {
        water := 0, opacity := -1
        if (key = StickyGlobalTileKey) {
            color := GetStickyPaletteDotColor(StickyGlobalTileKey)
            water := GlobalWater, opacity := GlobalOpacity
        } else {
            if (!StickyColors.Has(key))
                return
            color := StickyColors[key]
            if (StickyBrushValues.Has(key)) {
                water := StickyBrushValues[key].water
                opacity := StickyBrushValues[key].opacity
            }
        }
        if (colorOverride != "")
            color := NormalizeStickyHexColor(colorOverride)

        ; The paint only needs the color / opacity / water fields of the current tool, not a brush recognized
        ; by the Sticky logic. When the tool has no color field, ApplyStickyColor says so.
        brush := GetCurrentBrushInfo(hwnd, true)
        target := IsObject(brush) ? brush : {name: "the current tool", category: ""}
        if (!ApplyStickyColor(target, color))
            return
        targetStickyKey := IsObject(brush) ? GetStickyModeKey(brush) : ""
        if (targetStickyKey != "") {
            RememberStickyPaletteDotColor(targetStickyKey, color)
            StickyPaletteSelectionKey := targetStickyKey
            StickyPaletteSelectionColor := color
            SetMiniPadSource(targetStickyKey)
            MiniPadTintColor := GetStickyPaletteDotColor(targetStickyKey)
            UpdateBigStickyColor(targetStickyKey, MiniPadTintColor)
            MoveDotToPad(true)
        } else if (IsObject(brush) && key != StickyGlobalTileKey && GlobalTileSelected) {
            SetGlobalPaletteResult(color, true, true)
            RefreshStickyTileRow()
        }
        if (opacity >= 0)
            WriteBrushValues(water, opacity)      ; looks up the fields of the current tool; water 0 = not written
    } catch as err {
        ShowOSD("Pipette: " . err.Message, 3500)
    } finally {
        RecallDepth := Max(0, RecallDepth - 1)
        RecallSerial += 1
        SetTimer RefreshStickySyncLight, -1
    }
}

ApplyStickyColor(brush, color)
{
    global HexEl, PureColor

    EnsureHexElement()
    if (!HexEl) {
        ShowOSD("Sticky color not applied: HEX field unavailable.", 3000)
        return false
    }

    try {
        currentValue := HexEl.Value
    } catch as err {
        HexEl := ""
        ShowOSD("Sticky color not applied: cannot read HEX field.`n" . err.Message, 3500)
        return false
    }

    if (currentValue && RegExMatch(currentValue, "i)#?([0-9a-f]{6})\b", &match)
        && StrUpper(match[1]) = color) {
        PureColor := color
        return true
    }

    try {
        HexEl.Value := color
    } catch as err {
        ShowOSD("Sticky color not applied to " . brush.name . ".`n" . err.Message, 3500)
        return false
    }

    actualColor := ""
    if (!TryReadCurrentHex(&actualColor) || actualColor != color) {
        ShowOSD("HEX update could not be confirmed for " . brush.name
            . ". Expected #" . color . (actualColor != "" ? ", read #" . actualColor : ""), 3500)
        return false
    }

    return true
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
    global LeftSticky, LeftStickyMaxAgeMs, StickyColors, StickyBrushInfo, ActiveStickyKey, ActiveStickyByBrush
    global StickySequenceActive, ReturnGlobalColor, GlobalColor, StickyGlobalTileKey
    global StickyPaletteSelectionKey, StickyPaletteSelectionColor, MiniPadTintColor
    global RecallDepth, RecallSerial, LastObservedBrushKey, LastRecallTick

    ls := LeftSticky
    key := ls.key
    if (!StickyColors.Has(key) || !StickyBrushInfo.Has(key)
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
    color := (ls.preview != "") ? ls.preview : NormalizeStickyHexColor(StickyColors[key])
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
    global LeftSticky, StickyColors, StickyBrushInfo
    global StickyPaletteSelectionKey, StickyPaletteSelectionColor

    leftKey := ActiveStickyKey
    ActiveStickyKey := ""
    SpreadExitColor := ""
    TryReadCurrentHex(&SpreadExitColor)
    ; Remember how the sticky was left (its edited color, if the pad was split) so that coming back to its
    ; own brush (the Favorites copy) puts it back as it was. Not for the anodyne copy of the same brush.
    LeftSticky := ""
    if (leftKey != "" && StickyColors.Has(leftKey) && StickyBrushInfo.Has(leftKey) && IsObject(brush)
        && !StickyInfoMatchesBrushKey(StickyBrushInfo[leftKey], brush.key)) {
        saved := NormalizeStickyHexColor(StickyColors[leftKey])
        preview := ""
        if (StickyPaletteSelectionKey = leftKey && StickyPaletteSelectionColor != "")
            preview := NormalizeStickyHexColor(StickyPaletteSelectionColor)
        else if RegExMatch(SpreadExitColor, "i)^[0-9a-f]{6}$")
            preview := NormalizeStickyHexColor(SpreadExitColor)
        if (preview = saved)
            preview := ""
        LeftSticky := {key: leftKey, preview: preview, tick: A_TickCount}
    }
    if (SpreadStickyColorEnabled && IsObject(brush)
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

ApplyReturnGlobalColor(brush, color)
{
    global HexEl

    EnsureHexElement()
    if (!HexEl) {
        ShowOSD("Global HEX not restored: HEX field unavailable.", 3000)
        return false
    }

    try {
        HexEl.Value := color
    } catch as err {
        ShowOSD("Global HEX not restored after " . brush.name . ".`n" . err.Message, 3500)
        return false
    }

    actualColor := ""
    if (!TryReadCurrentHex(&actualColor) || actualColor != color) {
        ShowOSD("Global HEX restore could not be confirmed after " . brush.name
            . ". Expected #" . color . (actualColor != "" ? ", read #" . actualColor : ""), 3500)
        return false
    }

    return true
}

; Returns true when every value that could be written was written. With silent := true a
; failure is not shown (the caller retries). On failure the cached property fields are
; dropped, so the next lookup finds the current ones (panel floating <-> docked).
WriteBrushValues(water, opacity, refresh := true, silent := false)
{
    global WaterEl, OpacityEl, LastWaterValue, LastOpacityValue, PropsElCache

    ; water 0 = not applicable (brush without Water field): never written, never cached
    if (water > 0)
        LastWaterValue := Max(0, Min(100, Integer(water)))
    LastOpacityValue := Max(0, Min(100, Integer(opacity)))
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

ReadHexColorFast()
{
    global HexEl, PureColor
    if (!HexEl)
        return PureColor

    val := ""
    try val := HexEl.Value
    catch {
        try val := HexEl.Name
        catch {
            HexEl := ""
            return PureColor
        }
    }

    if (val && RegExMatch(val, "i)#?([0-9a-f]{6})\b", &m))
        PureColor := m[1]

    return PureColor
}

TryReadCurrentHex(&color)
{
    global HexEl, PureColor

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
    PureColor := color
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

BlendColorWithWhite(hexColor, opacity)
{
    hexColor := NormalizeStickyHexColor(hexColor)
    opacity := Max(0, Min(100, opacity))
    factor := opacity / 100

    r := Integer("0x" . SubStr(hexColor, 1, 2))
    g := Integer("0x" . SubStr(hexColor, 3, 2))
    b := Integer("0x" . SubStr(hexColor, 5, 2))

    r := Round(r * factor + 255 * (1 - factor))
    g := Round(g * factor + 255 * (1 - factor))
    b := Round(b * factor + 255 * (1 - factor))

    return Format("{:02X}{:02X}{:02X}", r, g, b)
}

EnsureHexElement()
{
    global HexEl, ColorHexId
    if (HexEl) {
        try {
            _ := HexEl.Name
            return
        } catch {
            HexEl := ""
        }
    }

    try {
        hwnd := GetNavWindowHwnd()
        if (!hwnd)
            return
        root := UIA.ElementFromHandle(hwnd)
        elHex := root.FindFirst({AutomationId: ColorHexId})
        if (elHex)
            HexEl := elHex
    } catch {
        HexEl := ""
    }
}

GetNavWindowHwnd()
{
    global NavWinExe
    hwnd := WinActive("ahk_group " . NavWinExe)
    return hwnd ? hwnd : WinExist("ahk_group " . NavWinExe)
}

IsMouseOverStickyTile()
{
    global StickyTileControls

    MouseGetPos(, , , &controlHwnd, 2)
    return StickyTileControls.Has(controlHwnd)
}

; =====================================
; MINI WATER / OPACITY PAD
; A square (same rendering and background options as the Big Sticky squares) that
; replaces the reference panel: X = water, Y = opacity, tinted with the current brush
; color. A command strip (add / edit / delete / spread) sits on its left.
; =====================================
IsMouseOverXYPad()
{
    global MiniPadVisible, MiniPadRect, MiniPadCmdRect, StickyDisplayMode

    if (StickyDisplayMode = "Big" || !MiniPadVisible)
        return false
    MouseGetPos &x, &y
    return PointInPadRect(x, y, MiniPadRect) || PointInPadRect(x, y, MiniPadCmdRect)
        || IsPressOnMiniPadDot()
}

PointInPadRect(x, y, rect)
{
    return x >= rect.l && x < rect.r && y >= rect.t && y < rect.b
}

; Returns "zone" (position in pctX / pctY, 0-100), a command ("stickyAdd", "stickyEdit",
; "stickyDelete", "stickySpread") or "outside". With clamp, a pointer outside the square
; still gives "zone", the position being clamped to its edges (drag in progress).
GetXYPositionFast(mX, mY, &pctX, &pctY, clamp := false)
{
    global MiniPadVisible, MiniPadRect, MiniPadCmdRect, MiniPadSize

    pctX := 0, pctY := 0
    if (!MiniPadVisible)
        return "outside"
    if (!clamp) {
        onDot := IsPressOnMiniPadDot()
        if (!onDot && PointInPadRect(mX, mY, MiniPadCmdRect))
            return GetBigStickyCommandAction(mY - MiniPadCmdRect.t)
        if (!PointInPadRect(mX, mY, MiniPadRect) && !onDot)
            return "outside"
    }
    zone := MiniPadSize - 2
    pctX := Max(0, Min(100, (mX - (MiniPadRect.l + 1) + 0.5) / zone * 100))
    pctY := Max(0, Min(100, (mY - (MiniPadRect.t + 1) + 0.5) / zone * 100))
    return "zone"
}

IsPressOnMiniPadDot()
{
    global MiniPadVisible, LastDotVisible, LastDotX, LastDotY, DotDiameter, DotOuterWidth

    if (!MiniPadVisible || !LastDotVisible)
        return false
    MouseGetPos &mx, &my
    half := (DotDiameter + 2 * DotOuterWidth) / 2
    return Abs(mx - LastDotX) <= half && Abs(my - LastDotY) <= half
}

GetMiniPadColorAtPoint(x, &isDot := false)
{
    global MiniPadRect, MiniPadSize, MiniPadSourceKey

    isDot := IsPressOnMiniPadDot()
    if (isDot)
        return GetStickyPaletteDotColor(MiniPadSourceKey)

    pctX := Max(0, Min(100, (x - MiniPadRect.l) / MiniPadSize * 100))
    GetMiniPadValues(&liveColor, &water, &opacity)
    GetMiniPadRenderColors(liveColor, &leftColor, &rightColor, &influenceColor, &paletteLayout)
    if (rightColor = "")
        return NormalizeStickyHexColor(leftColor)
    if (!paletteLayout)
        return pctX < 50 ? NormalizeStickyHexColor(leftColor) : NormalizeStickyHexColor(rightColor)
    if (influenceColor = "")
        return pctX < 42.5 ? NormalizeStickyHexColor(leftColor) : NormalizeStickyHexColor(rightColor)
    if (pctX < 42.5)
        return NormalizeStickyHexColor(leftColor)
    if (pctX < 85)
        return NormalizeStickyHexColor(rightColor)
    return NormalizeStickyHexColor(influenceColor)
}

; x, y = top-left of the pad block (the command strip); the square starts one strip width to the right.
ShowMiniPad(x, y)
{
    global MiniPadSize, MiniPadSurface, MiniPadCmdGui, MiniPadCmdSurface, MiniPadVisible
    global MiniPadRect, MiniPadCmdRect, LastDotSyncKey
    global MiniPadPendingColor

    ; Order (like Big): command strip, Global pad (glued), gap, Sticky pad
    globalPadX := x + UiStripW()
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
    moved := !wasVisible || MiniPadRect.l != padX || MiniPadRect.t != padY

    try {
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
        surface.gui.Move(padX - surface.margin, padY - surface.margin)
        surface.gui.Show("NoActivate")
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
    ShowMiniGlobalPad(globalPadX, padY)
    ShowMiniPadNames(globalPadX, padX, padY - nameH, nameH)
    ShowMiniPadTags(globalPadX, padX, padY)
    if (moved) {
        LastDotSyncKey := ""
        MoveDotToPad()
    }
    RaiseMiniPadDot()
}

; Drag guard for the water/opacity pad (same idea as the Big squares' one): while the dot
; is being dragged, a nearly invisible window covers Rebelle so that the pen cannot draw on
; the canvas until it is released. It is hidden on release, when the pad hides, and at the
; start of any new press.
ShowXYPadDragGuard()
{
    global XYPadDragGuard, XYPadDragGuardVisible, MiniPadSurface

    appHwnd := GetMainNavWindowHwnd()
    if (!appHwnd)
        appHwnd := GetNavWindowHwnd()
    if (!appHwnd)
        return
    WinGetPos(&x, &y, &width, &height, "ahk_id " . appHwnd)
    if (width <= 0 || height <= 0)
        return

    if (!IsObject(XYPadDragGuard)) {
        guard := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x00080000 +E0x08000000")
        guard.BackColor := "000000"
        WinSetTransparent(1, guard.Hwnd)
        XYPadDragGuard := guard
    }
    XYPadDragGuard.Show(Format("NoActivate x{} y{} w{} h{}", x, y, width, height))
    XYPadDragGuardVisible := true
    RaiseXYPadDragGuard()
    if (IsObject(MiniPadSurface))
        DllCall("SetCapture", "Ptr", MiniPadSurface.hwnd)
}

RaiseXYPadDragGuard()
{
    global XYPadDragGuard, XYPadDragGuardVisible

    if (XYPadDragGuardVisible && IsObject(XYPadDragGuard))
        DllCall("SetWindowPos", "Ptr", XYPadDragGuard.Hwnd, "Ptr", -1
            , "Int", 0, "Int", 0, "Int", 0, "Int", 0, "UInt", 0x13)
}

HideXYPadDragGuard()
{
    global XYPadDragGuard, XYPadDragGuardVisible

    if (!XYPadDragGuardVisible)
        return
    XYPadDragGuardVisible := false
    DllCall("ReleaseCapture")
    if (IsObject(XYPadDragGuard))
        try XYPadDragGuard.Hide()
}

MiniGlobalPadGap()
{
    return UiS(8)
}

; Name of the Sticky bound to the Mini Sticky pad. A key that is not a Sticky keeps the last name.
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
ShowMiniPadNames(globalX, stickyX, y, nameH)
{
    global MiniGlobalNameGui, MiniStickyNameGui, MiniPadSize

    if (!IsObject(MiniGlobalNameGui))
        MiniGlobalNameGui := CreateLabelWindow(true)
    if (!IsObject(MiniStickyNameGui))
        MiniStickyNameGui := CreateLabelWindow(true)
    ShowLabelWindow(MiniGlobalNameGui, globalX, y, MiniPadSize, nameH, "Global")
    ShowLabelWindow(MiniStickyNameGui, stickyX, y, MiniPadSize, nameH, GetMiniStickyPadName())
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
    global GlobalTileSelected, ActiveStickyKey, MiniPadSourceKey, MiniStickyOrdinals

    offX := UiS(4), offY := UiS(3)
    ShowMiniPadTag("global", globalX + offX, y + offY, "G", GlobalTileSelected)
    ordinal := (MiniPadSourceKey != "" && MiniStickyOrdinals.Has(MiniPadSourceKey))
        ? String(MiniStickyOrdinals[MiniPadSourceKey]) : ""
    stickyActive := !GlobalTileSelected && ActiveStickyKey != "" && ActiveStickyKey = MiniPadSourceKey
    ShowMiniPadTag("sticky", stickyX + offX, y + offY, ordinal, stickyActive)
}

; Click-through square window. It is repainted only when its text or its state changes.
ShowMiniPadTag(id, x, y, text, isActive)
{
    global MiniPadTags

    if (text = "") {
        HideMiniPadTag(id)
        return
    }
    w := UiS(22), h := UiS(18)
    state := isActive ? 1 : 0
    tag := MiniPadTags.Has(id) ? MiniPadTags[id] : ""
    if (IsObject(tag) && tag.w != w) {              ; the UI scale changed
        try tag.gui.Destroy()
        tag := ""
    }
    if (!IsObject(tag)) {
        g := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x80020")
        g.MarginX := 0, g.MarginY := 0
        ctrl := g.Add("Text", Format("x0 y0 w{} h{} Center +0x200", w, h), text)
        g.Show(Format("Hide x0 y0 w{} h{}", w, h))
        WinSetTransparent(255, g.Hwnd)
        tag := {gui: g, ctrl: ctrl, w: w, text: "", state: -1}
        MiniPadTags[id] := tag
    }
    if (tag.text != text || tag.state != state) {
        tag.text := text
        tag.state := state
        tag.ctrl.Text := text
        tag.ctrl.SetFont(Format("s{} Bold c{}", UiFont(9), state ? "FFFFFF" : "303030"), "Segoe UI")
        tag.ctrl.Opt("Background" . (state ? "303030" : "E8E8E8"))
        tag.gui.BackColor := state ? "303030" : "E8E8E8"
        tag.ctrl.Redraw()
    }
    tag.gui.Show(Format("NoActivate x{} y{} w{} h{}", x, y, w, h))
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
    global MiniPadSize, StickyGlobalTileKey, GlobalColor, GlobalWater, GlobalOpacity
    global StickyPaletteResults, StickyInfluenceColors, BigStickyHwndKeys

    key := StickyGlobalTileKey
    left := NormalizeStickyHexColor(GlobalColor)
    right := StickyPaletteResults.Has(key) ? NormalizeStickyHexColor(StickyPaletteResults[key]) : ""
    influence := StickyInfluenceColors.Has(key) ? NormalizeStickyHexColor(StickyInfluenceColors[key]) : ""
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

        entry := {key: key, color: left, newColor: right, dotColor: GetStickyPaletteDotColor(key)
            , water: GlobalWater, opacity: GlobalOpacity}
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

    HideXYPadDragGuard()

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
    appliedColor := BlendColorWithWhite(color, opacity)
    if (color != MiniPadLastDotColor || appliedColor != MiniPadLastDotAppliedColor)
        CreateDotGui(color, appliedColor, false)
    if (!GetDotPosFromValues(water, opacity, &dotX, &dotY))
        return
    LastDotX := dotX
    LastDotY := dotY
    LastDotVisible := true
    try {
        DotGui.Move(Integer(dotX - DotHalf()), Integer(dotY - DotHalf()))
        DotGui.Show("NoActivate")
    }
}

RaiseMiniPadDot()
{
    global DotGui, MiniPadVisible

    if (!MiniPadVisible)
        return
    RaiseMiniPadTags()                  ; the square tags stay under the dot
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
    global MiniPadSourceKey, StickyColors
    global StickyPaletteResults, StickyInfluenceColors

    leftColor := liveColor, rightColor := ""
    influenceColor := "", paletteLayout := false
    ; Exactly like a Big pad (BuildBigStickyEntries): only the stored data of the Sticky is drawn,
    ; never the live color of Rebelle (which may belong to Global).
    if (MiniPadSourceKey != "" && StickyColors.Has(MiniPadSourceKey)) {
        paletteLayout := true
        leftColor := NormalizeStickyHexColor(StickyColors[MiniPadSourceKey])
        if (StickyPaletteResults.Has(MiniPadSourceKey))
            rightColor := NormalizeStickyHexColor(StickyPaletteResults[MiniPadSourceKey])
        if (StickyInfluenceColors.Has(MiniPadSourceKey))
            influenceColor := NormalizeStickyHexColor(StickyInfluenceColors[MiniPadSourceKey])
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
