#Requires AutoHotkey v2.0

; ==============
; README
; add ctrl backspace in rebelle's shortcut to remove a brush preset is needed.
; hex field in Color panel is needed.
; ---
; UIA.ahk (github.com/Descolada/UIA-v2, folder Lib) must sit next to this script, in the Lib folder next to this script.
; Third-party: UIA-v2 (c) 2023 Descolada, MIT License (Lib\UIA-LICENSE.txt); SpectralMix.ahk translates
;   spectral.js (c) 2025 Ronald van Wijnen, MIT License (notice in that file).
; requirements : AutoHotkey v2.0, rebelle 8 or 7, windows.
; 
; Script : brushpad.ahk 
; Description : preset pad for rebelle.
; Author  : salulum (coded by LLMs)
; version : 0.5
; License : MIT, Copyright (c) 2026 salulum
; ==============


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
global AddPadHotkey := ""                ; full name of the registered add-pad hotkey ("~Space & b up"), "" = none
global LiveZoneEnabled := false         ; tray option "Live zone": a live zone under each pad (see BrushPad_live_plan.md)
global BannerOnMixingPalette := true
global BannerOnWaterOpacityPad := false
global ColorDragTarget := ""
global BannerPreviewMenu := ""

; Dot size/colors (DotDiameter, TintWidth...) now live in DotWindow.ahk
global LastRecallTick := 0
global GlobalColorBase := ""      ; Global color when the current color change started (square split while it changes)
global PadBandCount := 10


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
global PadShiftActive := false
global PadShiftAxis := ""
global PadShiftStartMX := 0
global PadShiftStartMY := 0
global PadShiftStartPctX := 0
global PadShiftStartPctY := 0
global PadShiftStartWater := 0
global PadShiftStartOpacity := 0
global ColorDragActive := false
global ColorDragLastHex := ""
global ColorDragBannerShown := false
global ColorDragStartX := 0
global ColorDragStartY := 0
global ColorDragMoved := false
global ColorDragSawButtonDown := false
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
global LastStickyKey := ""       ; the last Sticky: grey badge (Mini and Big), shown by the Mini Sticky pad (never Global; "" = none yet)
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
global StickyTileMoveActive := false
global StickyTileMoveStartX := 0
global StickyTileMoveStartY := 0
global StickyTileMoveOriginX := 0
global StickyTileMoveOriginY := 0
global StickyTileHoverKey := ""
global StickyTileHoverTipVisible := false
global StickyDisplayMode := "Big"
global MiniStickyLayout := "Horizontal"
global BigStickyLayout := "Horizontal"
global StickyModesGui := ""
global ShortcutsGui := ""               ; tray "Shortcuts..." window (ShowShortcutsGui)
global ShortcutsCtrls := ""
global ShortcutCapture := ""            ; {id, hook, held, mods, first, result} while a Shortcuts field captures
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
global PadInfluenceDeadZone := 4        ; px of movement before the drag counts (a tap does nothing)
global PadInfluenceSpan := 1.2          ; drag length for 100 %, in pad widths
global PadInfluenceCurve := 1.7         ; > 1: finer control for the first values (1 = straight)

; The old Auto-save active sticky color option is obsolete: Stickies commit color only through Edit.
global StickyBackgroundMode := "White"
global StickyBackgroundHex := "FFFFFF"
global StickyAllowedCategories := Map()   ; categories that accept a NEW Sticky (normalized, see NormalizeStickyCategory)
global BigStickyCommandGui := ""
global BigStickyCommandSurface := ""        ; alpha surface of the SVG command strip ("" = PNG fallback)
global BigStickyCommandHwnd := 0
global CommandStripAction := ""
global PadHoverTipGui := ""
global PadHoverTipLabel := ""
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
global PadGestureKey := ""
global PadGestureStartX := 0
global PadGestureStartY := 0
global PadGrabOffsetX := 0
global PadGrabOffsetY := 0
global PadGestureMoved := false
global PadGestureRamped := false      ; the soft start of a pad drag is over (see TrackPadGesture)
global PadGesturePendingSelect := false
global PadGestureColor := ""
global PadGestureOnPad := false
global PadLastModifiedKey := ""
global PadLastModifier := ""
global PadLastModifiedTick := 0
global PadHoverKey := ""
global PadHoverTipVisible := false
global PadHoverAction := ""
global PadHoverActionTipVisible := false
global PadMsgTick := 0
global PadPressTick := 0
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
global LastCmdBrushKnown := ""            ; last "brush known" state the command strip was refreshed for
global RecallDepth := 0
global RecallSerial := 0
global GlobalTileSelected := false
global SyncIdleSafetyMs := 3000   ; no physical input: SyncDotColor still reads at least this often
global PadColorSample := {key: "", hex: ""}   ; last Rebelle color seen for the pad in use (see ReadPadColorChange)

SetFavoriteNameLookup(StickyBrushNameForFavorite)   ; host: Favorites copy name -> Sticky's original brush name
SetBrushDeleteShortcut(IniRead(StickyPresetsFile, "Shortcuts", "BrushDelete", GetDefaultBrushDeleteShortcut()))
SetFavoritesShortcut(IniRead(StickyPresetsFile, "Shortcuts", "FavoritesCategory", GetDefaultFavoritesShortcut()))
if (!SetAddPadShortcut(IniRead(StickyPresetsFile, "Shortcuts", "AddPad", GetDefaultAddPadShortcut())))
    SetAddPadShortcut(GetDefaultAddPadShortcut())
LoadStickyPresets()
LoadStickyAllowedCategories()
OnExit((*) => FlushStickyPresets())   ; write pending presets on exit/reload

; Initialize color dot
CreateDotGui(GetLastHexColor(), AppliedColor)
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
#HotIf GetActiveNavWindowHwnd() and !IsMouseOverStickyTile() and !IsMouseOverPads()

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


NormalizeBrushName(name)
{
    return StrLower(Trim(RegExReplace(name, "\s+", " ")))
}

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
    global StickyBrushInfo, ActiveStickyKey, GlobalTileSelected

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
            brush := BrushWithIdentity(brush, activeInfo.name
                , activeInfo.HasOwnProp("brushKey") ? activeInfo.brushKey : brush.key)
        }
    }
    ; A new Sticky stores the brush identity for good: never build it from a name the host may
    ; have truncated (Rebelle's Properties label).
    if (!isUpdate && !IsBrushNameReliable(brush)) {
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
    global LastDotSyncKey

    ForceBrushCheck()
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
    RestorePadColors(key, saved)
    if (saved.dot != "")
        SetPadDotColor(key, saved.dot)
    GlobalValues[key] := {color: saved.origin, water: saved.water, opacity: saved.opacity}
}

; Colors a pad keeps besides its origin (result, influence, live), as read by ReadPadSection.
; Shared by the Sticky and Global loading; only non-empty values are restored.
RestorePadColors(key, saved)
{
    if (saved.result != "")
        SetPadResult(key, saved.result)
    if (saved.influence != "")
        SetPadInfluence(key, saved.influence)
    if (saved.live != "")
        SetPadLiveColor(key, saved.live)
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
    global StickyPresetsFile, StickyBrushInfo
    global ActiveStickyByBrush, NextStickyId
    global StickyOrphanCount

    RememberIniFileContent()
    try StickyOrphanCount := Max(0, Integer(IniRead(StickyPresetsFile, "StickyCleanup", "OrphanCount", "0")))
    LoadStickyDisplaySettings()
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
        RestorePadColors(key, saved)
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
    ; the last Sticky comes back on the Mini Sticky pad (grey badge), not selected; ignored if it no longer exists
    last := ""
    try last := IniRead(StickyPresetsFile, "StickyPresets", "Last", "")
    SetLastStickyKey(last)
}

; Display options and saved positions of the pads ([StickyDisplay], [BigLayout], [Layout]): not pad data.
LoadStickyDisplaySettings()
{
    global BannerOnColorPanel, BannerOnMixingPalette, BannerOnWaterOpacityPad, LiveZoneEnabled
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
    global StickyOrphanCount, LastStickyKey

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
        ; the last Sticky (grey badge, Mini Sticky pad), like [GlobalList] Last; "" if none or deleted
        IniWriteChanged((LastStickyKey != "" && HasStickyOrigin(LastStickyKey)) ? LastStickyKey : ""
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

GetDefaultAddPadShortcut() => "Space & b"

; Condition of the add-pad shortcut: one named function, so every SetAddPadShortcut works in the same context.
; Rebelle in front and no text field focused (e.g. a layer name: the keys are typed there).
IsAddPadShortcutActive(*) => GetActiveNavWindowHwnd() && !IsTextFieldFocused()

; Registers the add-pad shortcut (hotkey syntax: "Space & b", "^+b"...), active in Rebelle only.
; Two-key combination: "~" keeps the first key working in Rebelle. Modifiers + key: the key is not passed on.
; Fires on release. False (previous shortcut kept) if AutoHotkey refuses it.
SetAddPadShortcut(shortcut)
{
    global AddPadHotkey

    shortcut := Trim(shortcut)
    name := (InStr(shortcut, " & ") ? "~" : "") . shortcut . " up"
    HotIf IsAddPadShortcutActive
    try {
        Hotkey(name, (*) => HandleStickyBrushShortcut(), "On")
    } catch {
        HotIf
        return false
    }
    if (AddPadHotkey != "" && AddPadHotkey != name)
        try Hotkey(AddPadHotkey, "Off")
    HotIf
    AddPadHotkey := name
    return true
}

; The add-pad shortcut in hotkey syntax ("Space & b"), from the registered hotkey name
GetAddPadShortcut() => RegExReplace(AddPadHotkey, "^~|\s+up$")

; Shortcuts window: applies a shortcut (id = "BrushDelete", "FavoritesCategory" or "AddPad") and saves
; it in the INI. Refused when another line already uses it, or when it cannot be registered.
ApplyShortcut(id, shortcut)
{
    global StickyPresetsFile

    for otherId, otherName in ShortcutNames() {
        if (otherId != id && StrLower(shortcut) = StrLower(GetShortcutById(otherId))) {
            ShowOSD("Already used by: " . otherName, 3000)
            RefreshShortcutsGui()
            return false
        }
    }
    switch id {
        case "AddPad": ok := SetAddPadShortcut(shortcut)
        case "FavoritesCategory": ok := SetFavoritesShortcut(shortcut)
        default: ok := SetBrushDeleteShortcut(shortcut)
    }
    if (!ok) {
        ShowOSD("Shortcut refused.", 2500)
        RefreshShortcutsGui()
        return false
    }
    IniWriteChanged(shortcut, StickyPresetsFile, "Shortcuts", id)
    RefreshShortcutsGui()
    if (id = "BrushDelete")
        ShowOSD("Make sure to add the same shortcut in Rebelle's shortcuts.", 3500)
    else if (id = "FavoritesCategory")
        ShowOSD("Make sure Rebelle uses the same shortcut for the Favorites brushes.", 3500)
    return true
}

; The lines of the Shortcuts window: id -> name shown to the user
ShortcutNames() => Map("BrushDelete", "Delete brush preset", "FavoritesCategory", "Favorites brushes"
    , "AddPad", "Add brush / Global pad")

GetShortcutById(id)
{
    switch id {
        case "AddPad": return GetAddPadShortcut()
        case "FavoritesCategory": return GetFavoritesShortcut()
        default: return GetBrushDeleteShortcut()
    }
}

; Rebelle shortcuts (sent to Rebelle) need a modifier + key; a user shortcut may be two keys.
IsRebelleShortcutId(id) => (id = "BrushDelete" || id = "FavoritesCategory")

; Shortcuts window: a click on a field captures the keys. Applied when the last key is released:
; modifiers + key ("^+b") or two keys ("Space & b", not for Rebelle). Esc, the window losing
; activation or 10 s without a result cancel (the previous value comes back).
StartShortcutCapture(id)
{
    global ShortcutCapture

    StopShortcutCapture()
    ih := InputHook("L0 T10")                 ; no text, 10 s at most
    ih.KeyOpt("{All}", "NS")                  ; every key reported and blocked (nothing reaches another window)
    ih.OnKeyDown := ShortcutCaptureKeyDown
    ih.OnKeyUp := ShortcutCaptureKeyUp
    ih.OnEnd := ShortcutCaptureEnd            ; timeout
    ShortcutCapture := {id: id, hook: ih, held: Map(), mods: "", first: "", result: ""}
    OnMessage(0x0006, ShortcutsGuiActivate)   ; WM_ACTIVATE: the capture never outlives the window's focus
    ShowShortcutCapturePrompt(id)
    ih.Start()
}

; Ends a capture without applying it (safe to call when none is running)
StopShortcutCapture()
{
    global ShortcutCapture

    cap := ShortcutCapture
    ShortcutCapture := ""
    OnMessage(0x0006, ShortcutsGuiActivate, 0)
    if (IsObject(cap))
        try cap.hook.Stop()
    RefreshShortcutsGui()
}

; End of a hook (timeout): only the hook of the running capture stops it, never a late one
ShortcutCaptureEnd(ih)
{
    global ShortcutCapture

    if (IsObject(ShortcutCapture) && ShortcutCapture.hook = ih)
        StopShortcutCapture()
}

ShortcutsGuiActivate(wParam, lParam, msg, hwnd)
{
    global ShortcutsGui

    if (IsObject(ShortcutsGui) && hwnd = ShortcutsGui.Hwnd && (wParam & 0xFFFF) = 0)
        StopShortcutCapture()
}

; "^", "+", "!" for Ctrl, Shift, Alt; "#" for Win (ignored); "" for any other key
ShortcutModifierSymbol(name)
{
    switch name {
        case "LControl", "RControl", "Control": return "^"
        case "LShift", "RShift", "Shift": return "+"
        case "LAlt", "RAlt", "Alt": return "!"
        case "LWin", "RWin": return "#"
    }
    return ""
}

ShortcutCaptureKeyDown(ih, vk, sc)
{
    global ShortcutCapture

    cap := ShortcutCapture
    if (!IsObject(cap))
        return
    name := GetKeyName(Format("vk{:x}sc{:x}", vk, sc))
    if (name = "Escape") {
        StopShortcutCapture()
        return
    }
    if (name = "" || cap.held.Has(name))      ; auto-repeat of a held key
        return
    cap.held[name] := true
    mod := ShortcutModifierSymbol(name)
    if (mod = "#")
        return
    if (mod != "") {
        if (!InStr(cap.mods, mod))
            cap.mods .= mod
        return
    }
    if (cap.result != "")
        return
    if (cap.mods != "") {
        ordered := ""
        for m in ["^", "+", "!"]
            if (InStr(cap.mods, m))
                ordered .= m
        cap.result := ordered . name
    } else if (cap.first != "")
        cap.result := cap.first . " & " . name
    else
        cap.first := name
}

ShortcutCaptureKeyUp(ih, vk, sc)
{
    global ShortcutCapture

    cap := ShortcutCapture
    if (!IsObject(cap))
        return
    name := GetKeyName(Format("vk{:x}sc{:x}", vk, sc))
    if (!cap.held.Has(name))                  ; held before the capture started
        return
    cap.held.Delete(name)
    if (cap.held.Count)
        return
    id := cap.id, result := cap.result
    StopShortcutCapture()
    if (result = "") {
        ShowOSD("Use a modifier or two keys.", 2500)
        return
    }
    if (IsRebelleShortcutId(id) && InStr(result, " & ")) {
        ShowOSD("Rebelle needs a modifier + key.", 2500)
        return
    }
    ApplyShortcut(id, result)
}

InitializeTrayMenu()
{
    global BannerPreviewMenu

    A_TrayMenu.Add("Sticky modes...", (*) => ShowStickyModesGui())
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

; A press in Rebelle (option "Live zone" on): on the canvas, the pad in use targets its live zone again and
; live takes the color being painted (rule: PadCanvasTouch). The pad in use: the Sticky of the current brush,
; else (anodyne brush) the marked Global.
HandleCanvasTouch(x, y)
{
    global LiveZoneEnabled, StickyGlobalTileKey

    if (!LiveZoneEnabled || !IsPointOnRebelleCanvas(x, y))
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
    RefreshStickyTileRow()                  ; the Mini layout makes room for the live zones (or gives it back)
    ShowMiniPadLiveZones()
    if (!LiveZoneEnabled)
        RefreshStickySyncLight()            ; the dot no longer shows the live color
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
    RefreshStickyTileRow()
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
    RefreshStickyTileRow()
}

RecallStickyBrush(key, hwnd, forceBrushSelect := false, colorOverride := "")
{
    global StickyBrushInfo, ActiveStickyKey
    global StickySequenceActive, ReturnGlobalColor, ActiveStickyByBrush
    global LastObservedBrushKey
    global SpreadExitColor, StickyPaletteSelectionKey, StickyPaletteSelectionColor
    global MiniPadTintColor
    global RecallDepth, RecallSerial, GlobalTileSelected, StickyDisplayMode, LastRecallTick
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
                RefreshStickyTileRow()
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
        applyColor := colorOverride != "" ? NormalizeStickyHexColor(colorOverride)
            : GetStickyPaletteDotColor(key)
        if (!ApplyStickyColor({category: info.category, name: info.name}, applyColor))
            return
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

        Critical "On"
        ActiveStickyKey := key
        ClearLeftSticky()
        LastRecallTick := A_TickCount
        SetLastStickyKey(key)
        MiniPadTintColor := GetStickyPaletteDotColor(key)
        ActiveStickyByBrush[brushKey] := key
        CacheRecalledStickyBrush(info.category, info.name, brushKey, hwnd)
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
    global StickyLabelControls
    global PadHwndKeys, PadLabelKeys
    global StickyDisplayMode, StickyGlobalTileKey
    global MiniTilePadGesture, MiniTilePadGestureSerial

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
    global StickyDisplayMode, MiniPadVisible, LastStickyKey, ActiveStickyKey
    global MiniTilePadGesture, StickyTileMouseKey, StickyTilePendingAction
    global PadGestureKey, PadGesturePendingSelect, PadGestureMoved, PadGestureOnPad
    global PadGestureStartX, PadGestureStartY, PadGrabOffsetX, PadGrabOffsetY
    global PadGestureColor, PadShiftActive, PadGestureRamped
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
        gesture.previousSourceKey := LastStickyKey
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
        RefreshStickyTileRow()
        if (!MiniPadVisible || (isGlobal ? !MiniGlobalPadVisible : LastStickyKey != key)) {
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
        dot := GetPadDot(key)
        if (!IsObject(dot)) {
            CancelMiniTilePadGesturePreview(gesture, "Mini pad is not ready for this tile.")
            return
        }
        ; The press now belongs to the Big pad gesture: same engine as a drag started on the pad dot. The grab
        ; offset keeps the dot where it is (the drag is relative to the press point on the tile); an inactive
        ; Sticky keeps the dragged values, then is selected on release (the recall writes them into the brush).
        StickyTileMouseKey := "", StickyTilePendingAction := ""
        PadGestureKey := key
        PadGesturePendingSelect := (isGlobal ? !IsGlobalSelected(key) : key != ActiveStickyKey) ? "selectdrag" : false
        PadGestureMoved := false, PadGestureRamped := false
        PadGestureOnPad := false
        PadGestureStartX := gesture.startX, PadGestureStartY := gesture.startY
        PadGrabOffsetX := gesture.startX - dot.centerX
        PadGrabOffsetY := gesture.startY - dot.centerY
        PadGestureColor := GetStickyPaletteDotColor(key)
        PadShiftActive := false
        MiniTilePadGesture := ""
        SetTimer HideXYColorSquare, 0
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
        SetLastStickyKey(gesture.previousSourceKey)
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
    global StickyTileControls, PadHwndKeys, PadLabelKeys

    ; Windows sends a fast second click as a double click: PadPressAction decides (Big: only with a
    ; modifier; a tile: like a normal press, which keeps the pad gesture and its drag guard working).
    if (!PadHwndKeys.Has(hwnd) && !PadLabelKeys.Has(hwnd) && !StickyTileControls.Has(hwnd))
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
    global PadHwndKeys, PadLabelKeys

    if (PadHwndKeys.Has(hwnd) || PadLabelKeys.Has(hwnd) || IsCommandStripWindow(hwnd)) {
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
    global PadGestureKey, BigStickyMoveActive, CommandStripAction
    global MiniTilePadGesture

    if (PadGestureKey != "" || BigStickyMoveActive || CommandStripAction != "")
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
    ; Same rule as a Sticky (RecallStickyBrush): back where it was left, Rebelle gets the dot color
    SetLastGlobal(key)
    SelectGlobalSticky(GetStickyPaletteDotColor(key))
}

SelectGlobalSticky(color := "")
{
    global StickySequenceActive, ReturnGlobalColor, ActiveStickyKey
    global LastObservedBrushKey, SpreadExitColor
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
        if IsObject(cachedBrush := GetCachedBrush())
            LastObservedBrushKey := cachedBrush.key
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
    UpdatePadColor(key, color)        ; repaint pad + dot (Big or Mini)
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
    global RecallDepth, RecallSerial, StickyBrushInfo
    static busy := false

    if (busy)
        return
    busy := true
    RecallDepth += 1
    RecallSerial += 1
    try {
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
        remaining := CleanStickyFavoritesCore(used)     ; RebelleHost: -1 = stopped before the end
        if (remaining >= 0)
            ResetStickyOrphanCount(remaining)
    } finally {
        busy := false
        RecallDepth := Max(0, RecallDepth - 1)
        RecallSerial += 1
        SetTimer RefreshStickySyncLight, -1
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
    ; Always rebuilt at once (like DeleteGlobalTile): a pad left on screen without its data would
    ; show its live zone in white until the next RefreshStickySync.
    RefreshStickyTileRow()
    SaveStickyPresets()
    if (showMessage) {
        if IsObject(info)
            ShowOSD("Sticky removed: " . info.category . " / " . info.name, 2500)
        else
            ShowOSD("Sticky removed.", 2000)
    }
    SetTimer RefreshStickySync, -1
}

; State of a Global badge: selected, last one (not selected), or other
GetGlobalBadgeState(key)
{
    return PadBadgeState(IsGlobalSelected(key), IsLastGlobal(key))
}

; State of a Sticky badge, Mini and Big, same rule as a Global: selected (1) when it is the active Sticky and no
; Global is selected; grey (2) when it is the last Sticky (the one of the Mini Sticky pad) but not selected; else 0.
GetStickyBadgeState(key)
{
    global GlobalTileSelected, ActiveStickyKey, LastStickyKey

    if (key = "")
        return 0
    return PadBadgeState(!GlobalTileSelected && key = ActiveStickyKey, key = LastStickyKey)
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

; Edit and Delete are available for a selected Global or Sticky (the last Global cannot be deleted).
; "No brush known" = nothing cached, or the last periodic read found none (tool without brush).
GetStickyCmdAltZones()
{
    global SpreadStickyColorEnabled, GlobalTileSelected, GlobalKeys

    brush := GetCachedBrush(true)
    addUnavailable := !IsStickyCategoryAllowed(brush)
    stickyId := GetStickyModeKey(brush)
    editUnavailable := !GlobalTileSelected && stickyId = ""
    deleteUnavailable := GlobalTileSelected ? GlobalKeys.Length <= 1 : stickyId = ""
    return [addUnavailable, editUnavailable, deleteUnavailable, SpreadStickyColorEnabled ? true : false]
}

IsMouseOverPads()
{
    global PadHwndKeys, PadLabelKeys, MiniPadSurface, MiniPadVisible
    MouseGetPos(, , &windowHwnd, &controlHwnd, 2)
    ; the Mini Sticky pad counts even when no Sticky is bound to it (its surface is then not registered)
    if (MiniPadVisible && IsObject(MiniPadSurface)
        && (controlHwnd = MiniPadSurface.hwnd || windowHwnd = MiniPadSurface.hwnd))
        return true
    return PadHwndKeys.Has(controlHwnd) || PadLabelKeys.Has(controlHwnd)
        || PadHwndKeys.Has(windowHwnd) || PadLabelKeys.Has(windowHwnd)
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
IsPadBadgeWindow(key, hwnd)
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

IsPressOnPadDot(key)
{
    global BigStickyDots, DotDiameter, DotOuterWidth

    dot := GetPadDot(key)
    if !IsObject(dot)
        return false
    MouseGetPos &mx, &my
    half := (DotDiameter + 2 * DotOuterWidth) / 2
    return Abs(mx - dot.centerX) <= half && Abs(my - dot.centerY) <= half
}


; Returns the action decided by PadPressAction. double = second click of a double click.
PadMouseDown(hwnd, lParam, double := false)
{
    global PadHwndKeys, PadLabelKeys, PadGestureKey
    global PadGesturePendingSelect, PadGestureMoved, CommandStripAction
    global PadGestureStartX, PadGestureStartY, PadGrabOffsetX, PadGrabOffsetY
    global PadGestureColor, PadGestureOnPad, PadGestureRamped
    global PadLastClickKey, PadLastClickZone
    global PadLastModifiedKey, PadLastModifier, PadLastModifiedTick
    global BigStickyDots, DotDiameter, DotOuterWidth
    global ActiveStickyKey, GlobalTileSelected
    global StickyGlobalTileKey
    global PadHoverTipVisible, PadHoverActionTipVisible
    global StickyDisplayMode, StickyTileMouseKey, StickyTilePendingAction
	global PadShiftActive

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
        clickedColor := IsGlobalKey(key) ? GetStickyPaletteDotColor(key)
            : GetStickyOriginColor(key)
        pressedOnDot := false
    }
    ; Grab of the dot (the dot keeps priority over a label it overlaps)
    onDot := false, grabX := 0, grabY := 0
    dot := GetPadDot(key)
    if IsObject(dot) {
        half := (DotDiameter + 2 * DotOuterWidth) / 2
        if (Abs(pressX - dot.centerX) <= half && Abs(pressY - dot.centerY) <= half)
            onDot := true, grabX := pressX - dot.centerX, grabY := pressY - dot.centerY
    }
    ; Second pass with the pad (same rules for Sticky and Global)
    press.isGlobal := IsGlobalKey(key)
    press.selected := IsGlobalKey(key) ? IsGlobalSelected(key) : (key = ActiveStickyKey)
    press.onOrdinal := !isPad && IsPadBadgeWindow(key, hwnd)
    press.influenceTarget := isPad && IsPadInfluenceTarget(key)
    press.onDotInfluence := isPad && IsPressOnPadDot(key)
    press.onDotPipette := pressedOnDot
    press.onDotDrag := onDot
    action := PadPressAction(press)

    switch action {
        case "edit":
            ; Shift + click on the number (or G) of the selected pad = edit, like the edit button (applied on release)
            PadGestureKey := key
            PadGesturePendingSelect := "stickyEdit"
            DllCall("SetCapture", "Ptr", hwnd)
            return action
        case "influence":
            ; Shift on the split pad being edited, off the dot (Shift on the dot stays the axis lock)
            BeginInfluence(key, hwnd, , clickedColor)
            return action
        case "delete":
            ; Ctrl + Alt + click = delete (applied on release)
            PadGestureKey := key
            PadGesturePendingSelect := "delete"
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
    PadGestureKey := key
    PadGesturePendingSelect := false
    PadGestureMoved := false, PadGestureRamped := false
    PadGestureOnPad := isPad
	PadShiftActive := false
    PadGestureStartX := pressX, PadGestureStartY := pressY
    PadGrabOffsetX := grabX, PadGrabOffsetY := grabY
    if (onDot)
        clickedColor := GetStickyPaletteDotColor(key)
    PadGestureColor := clickedColor
    ; A pad not in use (the Global square until it has been selected, like an inactive sticky):
    ; a press on the dot allows an immediate drag, applied on release together with the selection
    ; ("selectDrag"); a press elsewhere only selects. A pad in use: zone = its color, dot = drag.
    switch action {
        case "selectDrag":
            PadGesturePendingSelect := "selectdrag"
        case "select", "color":
            PadGesturePendingSelect := action
    }
    if (action = "selectDrag" || action = "drag") {
        SetTimer HideXYColorSquare, 0
        SetTimer TrackPadGesture, 15
    }
    if (PadGesturePendingSelect != "select")
        ShowPadDragGuard(key)
    DllCall("SetCapture", "Ptr", hwnd)
	RaiseBigStickyOverlays()
    SetTimer RaiseBigStickyOverlays, -30
    return action
}

; Safety net for the pen, without polling: triggered by the
; ~*LButton hotkeys (event-driven). If no Windows message was processed for the press,
; we start the click on the big square ourselves.
PadFindPressTarget(&lParam)
{
    global PadHwndKeys, PadLabelKeys

    lParam := 0
    MouseGetPos(&mx, &my, &winHwnd, &ctlHwnd, 2)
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

IsPhysicalLButtonDown()
{
    return (DllCall("user32\GetAsyncKeyState", "Int", 0x01, "Short") & 0x8000) != 0
}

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
    if (!t || RecallDepth > 0 || PadMessageSeen())
        return
    if (!wasFallback)                             ; short click: released before the 60 ms check
        PadMouseDown(t, lp)
    PadMouseUp()
}

PadMouseUp()
{
    global PadGestureKey, PadGesturePendingSelect, PadGestureMoved
    global PadGestureColor, PadGestureOnPad, PadGestureRamped
    global BigStickyMoveActive, CommandStripAction

    HidePadDragGuard()
    DllCall("ReleaseCapture")
    SetTimer ClearPadGestureTip, 0
    ToolTip()                                     ; value tooltip stops as soon as the click is released
    if (PadGestureKey != "" && PadGestureMoved)
        SetTimer HideXYColorSquare, -500
    if (IsPadInfluenceActive()) {
        FinishInfluence()
        return 0
    }
    if (BigStickyMoveActive) {
        FinishBigStickyMove()
        return 0
    }
    if (CommandStripAction != "") {
        action := CommandStripAction
        CommandStripAction := ""
        RunCommandStripAction(action)
        return 0
    }
    if (PadGestureKey = "")
        return
    key := PadGestureKey
    action := PadGesturePendingSelect
    moved := PadGestureMoved
    clickedColor := PadGestureColor
    clickedOnPad := PadGestureOnPad
    PadGestureKey := "", PadGesturePendingSelect := false
    PadGestureMoved := false, PadGestureRamped := false
    PadGestureColor := "", PadGestureOnPad := false
    SetTimer TrackPadGesture, 0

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
    FinishPadGesture(key)
    return 0
}

TrackPadGesture()
{
    global PadGestureKey, PadGesturePendingSelect, PadGestureMoved
    global PadGestureStartX, PadGestureStartY, BigStickyPositions
    global BigStickyWindows, BigStickyX, BigStickyY, StickyGlobalTileKey
    global BigStickyDots
	global PadShiftActive, PadShiftAxis, PadShiftStartMX, PadShiftStartMY
    global PadShiftStartPctX, PadShiftStartPctY, PadShiftStartWater, PadShiftStartOpacity
    global DotDiameter, DotOuterWidth
    if (PadGestureKey = "" || PadGesturePendingSelect = "select")
        return
    if !IsLButtonDown() {
        SetTimer TrackPadGesture, 0
        return PadMouseUp()
    }
    MouseGetPos &mx, &my
    key := PadGestureKey
    padSurface := GetPadSurface(key)      ; Big pad, or the Mini Global pad
    global PadGrabOffsetX, PadGrabOffsetY, PadGestureRamped
    size := padSurface.size
    zoneSize := size - 2
    ; Click/drag safety: below this total movement (|dx| + |dy|, in px) the press stays a plain click,
    ; so the dot does not move. Raise it to tolerate more hand shake, lower it for a more reactive drag.
    ; Latched: once the threshold has been crossed it no longer applies, so coming back over the start point does not freeze the dot.
    if (!PadGestureMoved && Abs(mx - PadGestureStartX) + Abs(my - PadGestureStartY) < 8)
        return
    PadGestureMoved := true
	; Soft start: after the 8 px threshold the dot trails the pointer by a lag that first grows slightly
    ; (slow start, ~0.4x over the first 10 px), then fades out over 50 px. 1:1 afterwards. Peak speed ~1.4x.
    ; Continuous at both ends (no jump). Shift (axis lock) keeps the raw pointer for now.
    px := mx, py := my
    if (!PadGestureRamped && !GetKeyState("Shift", "P")) {
        rx := mx - PadGestureStartX, ry := my - PadGestureStartY
        dist := Abs(rx) + Abs(ry)
        if (dist >= 58) {
            PadGestureRamped := true
        } else if (dist <= 8) {
            ; back near the start after the latch: the dot stays at the start (lag = dist at 8 px, no jump)
            px := PadGestureStartX, py := PadGestureStartY
        } else {
         t := (dist - 8) / 50
         lag := 8 + t * (30 + t * (-84 + t * 46))
         k := (dist - lag) / dist
         px := PadGestureStartX + rx * k
         py := PadGestureStartY + ry * k
        }
    }
    zx := px - PadGrabOffsetX - (padSurface.x + 1)
    zy := py - PadGrabOffsetY - (padSurface.y + 1)
    pctX := Max(0, Min(100, zx / zoneSize * 100))
    pctY := Max(0, Min(100, zy / zoneSize * 100))
	if GetKeyState("Shift", "P") {
        if (!PadShiftActive) {
            ; The lock engages now: remember the current values and cursor position.
            PadShiftActive := true, PadShiftAxis := ""
            PadShiftStartMX := mx, PadShiftStartMY := my
            PadShiftStartPctX := pctX, PadShiftStartPctY := pctY
            startValues := GetPadValues(key)
            PadShiftStartWater := startValues.water, PadShiftStartOpacity := startValues.opacity
        }
        if (PadShiftAxis = "") {
            dx := Abs(mx - PadShiftStartMX), dy := Abs(my - PadShiftStartMY)
            if (Max(dx, dy) >= 5)
                PadShiftAxis := dx >= dy ? "horizontal" : "vertical"
        }
        if (PadShiftAxis = "horizontal") {
            pctX := PadShiftStartWater - 0.5 + (pctX - PadShiftStartPctX)
            pctY := PadShiftStartOpacity - 0.5
        } else if (PadShiftAxis = "vertical") {
            pctX := PadShiftStartWater - 0.5
            pctY := PadShiftStartOpacity - 0.5 + (pctY - PadShiftStartPctY)
        } else {
            pctX := PadShiftStartWater - 0.5
            pctY := PadShiftStartOpacity - 0.5
        }
        pctX := Max(0, Min(100, pctX)), pctY := Max(0, Min(100, pctY))
    } else {
        PadShiftActive := false
    }
    water := Max(0, Min(100, Floor(pctX) + 1))
    opacity := Max(0, Min(100, Floor(pctY) + 1))
    ; a sticky of a brush without Water field keeps water 0 (not applicable)
    noWaterTile := (!IsGlobalKey(key) && GetPadValues(key).water = 0)
    if (noWaterTile)
        water := 0
    bigDot := SetPadValues(key, water, opacity)
    RaisePadDragGuard()
    bannerColor := GetStickyPaletteDotColor(key)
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
    global StickyGlobalTileKey, StickyBrushInfo
    global ActiveStickyKey
    if (key = StickyGlobalTileKey) {
        if (HasOpacityField()) {        ; the Water field may not exist (pencil...)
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
GetPadInfluenceEnds(key, &origin, &current)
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
    global LastStickyKey, MiniPadTintColor, StickyGlobalTileKey

    if (!IsStickyPaletteDotColor(key, color))
        return false
    color := NormalizeStickyHexColor(color)
    SetPadDotColor(key, color)
    if (LastStickyKey = key)
        MiniPadTintColor := color
    return true
}

; True for the Sticky bound to the Mini Sticky pad (the Mini pad is served by the Big gestures).
IsMiniStickyPadKey(key)
{
    global StickyDisplayMode, LastStickyKey, StickyGlobalTileKey

    return StickyDisplayMode != "Big" && key != "" && key != StickyGlobalTileKey && key = LastStickyKey
}

; Clicks on the Mini Sticky pad go to the Big gestures, like the Mini Global pad (key = the bound Sticky).
RegisterMiniPadSurface()
{
    global MiniPadSurface, LastStickyKey, PadHwndKeys

    if (!IsObject(MiniPadSurface))
        return
    if (LastStickyKey != "")
        PadHwndKeys[MiniPadSurface.hwnd] := LastStickyKey
    else if (PadHwndKeys.Has(MiniPadSurface.hwnd))
        PadHwndKeys.Delete(MiniPadSurface.hwnd)
    RegisterMiniPadTags()
}

GetPadColorAtPoint(key, x, &isDot := false)
{
    global BigStickyWindows, PadLastClickKey, PadLastClickZone

    isDot := IsPressOnPadDot(key)
    if (isDot) {
        PadLastClickKey := key, PadLastClickZone := ""      ; the dot is not a zone: the target stays
        return GetStickyPaletteDotColor(key)
    }
    surface := GetPadSurface(key)
    if !IsObject(surface)
        return ""
    pctX := Max(0, Min(100, (x - surface.x) / surface.size * 100))
    return GetStickyPaletteColorAt(key, pctX, &isInfluence)
}

SelectStickyPaletteColor(key, color, hwnd := 0)
{
    global StickyGlobalTileKey, ActiveStickyKey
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
    brush := GetCachedBrush()
    if (!IsObject(brush))
        brush := GetCurrentBrushInfo(GetNavWindowHwnd(), true)
    if (!IsObject(brush) || !ApplyStickyColor(brush, color))
        return false
    RememberStickyPaletteDotColor(key, color)
    StickyPaletteSelectionKey := key
    StickyPaletteSelectionColor := color
    SetLastStickyKey(key)
    MiniPadTintColor := color
    UpdatePadColor(key, color)
    MoveDotToPad(true)
    RefreshStickySync()
    return true
}

IsPadInfluenceTarget(key)
{
    return GetPadInfluenceEnds(key, &origin, &current)
}

; ---- Influence gesture: one tracking for the Big pads and the Mini pad ------------------------------
; key = the pad (Big, Mini Global or Mini Sticky), hwnd = its window, captured.
IsPadInfluenceActive()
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

    GetPadInfluenceEnds(key, &origin, &current)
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
    try ShowPadDragGuard(key)         ; nothing reaches the canvas during the drag
    DllCall("SetCapture", "Ptr", hwnd)
    SetTimer TrackInfluence, 15
    RaiseBigStickyOverlays()
    SetTimer RaiseBigStickyOverlays, -30
}

TrackInfluence()
{
    global InfluenceActive, InfluenceKey, InfluenceOrigin, InfluenceColor, InfluenceMix, InfluenceBase
    global InfluenceStartX, InfluenceMoved, InfluenceLastRate
    global PadInfluenceDeadZone, PadInfluenceSpan, PadInfluenceCurve
    global PadLastModifiedKey, PadLastModifier, PadLastModifiedTick

    if (!InfluenceActive) {
        SetTimer TrackInfluence, 0
        return
    }
    if !IsLButtonDown() {
        SetTimer TrackInfluence, 0
        return PadMouseUp()           ; releases the capture and the guard, then FinishInfluence
    }
    MouseGetPos &mx
    dx := mx - InfluenceStartX
    if (!InfluenceMoved) {
        if (Abs(dx) < PadInfluenceDeadZone)
            return                          ; still a tap: nothing changes
        InfluenceMoved := true
        PadLastModifiedKey := "", PadLastModifier := "", PadLastModifiedTick := 0
    }
    ; Direction of the drag = what is poured into the result: LEFT = the influence (the zone on the right
    ; flows toward the result), RIGHT = the origin (the zone on the left flows toward it).
    span := UiPadSize() * PadInfluenceSpan
    ; Multi: from the mix the drag started with. rate > 0 = toward the influence, rate < 0 = toward the origin.
    u := Max(0, Min(1, (Abs(dx) - PadInfluenceDeadZone) / span))
    rate := (dx < 0 ? 1 : -1) * (u ** PadInfluenceCurve)
    if (rate = InfluenceLastRate)
        return
    InfluenceLastRate := rate
    mix := ComputeMultiMix(InfluenceBase, InfluenceOrigin, InfluenceColor, rate)
    InfluenceMix := mix
    ApplyPadInfluenceMix(InfluenceKey, InfluenceColor, mix)       ; the right half shows the mix; Rebelle is not touched yet
    RememberStickyPaletteDotColor(InfluenceKey, mix)
    tip := (rate < 0 ? "Origin " . Round(-rate * 100) : "Influence " . Round(rate * 100)) . " %"
    UpdatePadColor(InfluenceKey, mix)
    surface := GetPadSurface(InfluenceKey)
    if IsObject(surface)
        ToolTip(tip, surface.x + surface.size // 2 - 40, surface.y + surface.size + 6)
}

; Called by PadMouseUp when the button is released.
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
    CommitPadInfluence(key, mix)      ; the mix goes into Rebelle
}

; The mix is applied at release; Edit promotes the Sticky dot's base color.
CommitPadInfluence(key, mix)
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

GetCommandStripAction(localX, localY)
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
    global StickyGlobalTileKey

    if (!IsGlobalKey(StickyGlobalTileKey) || stickyKey = "" || !HasStickyOrigin(stickyKey))
        return false
    old := GetPadState(StickyGlobalTileKey)
    next := PadTakeLive(old, GetPadState(stickyKey))
    if (next.live = old.live && next.zone = old.zone)
        return false
    ApplyPadState(StickyGlobalTileKey, old, next)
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
            SetTimer SyncDotColor, 0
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
        SetTimer SyncDotColor, 450
        SetTimer PadPollClick, 30
    }

    if (IsPointerButtonDown() || IsPadGestureActive())
        return

    RefreshStickyTileRow()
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

IsLButtonDown()
{
    return GetKeyState("LButton") || GetKeyState("LButton", "P")
        || ((DllCall("user32\GetAsyncKeyState", "Int", 0x01, "Short") & 0x8000) != 0)
}

; True while a Big pad is being dragged. Uses the logical button state too: with a pen the physical state
; (IsPointerButtonDown) can read "up" during the whole drag.
IsPadGestureActive()
{
    global PadGestureKey

    return PadGestureKey != "" && IsLButtonDown()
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
    GlobalColorBase := GetGlobalColor(StickyGlobalTileKey)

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
        UpdatePadColorFromHex(StrUpper(ReadHexColorFast()), true)
        UpdateMiniPadColor(StrUpper(ReadHexColorFast()), true)
    }

    if (GlobalColorBase != "") {
        wasSplit := NormalizeStickyHexColor(GlobalColorBase) != NormalizeStickyHexColor(GetGlobalColor(StickyGlobalTileKey))
        GlobalColorBase := ""
        if (wasSplit)
            UpdatePadColor(StickyGlobalTileKey, GetGlobalColor(StickyGlobalTileKey))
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
    if (IsOriginalBrush(brush))
        return ""

    info := StickyBrushInfo[ActiveStickyKey]
    return StickyInfoMatchesBrushKey(info, brush.key) ? ActiveStickyKey : ""
}

SetLastStickyKey(key)
{
    global LastStickyKey
    global MiniPadTintColor
    global LastDotSyncKey, MiniPadLastDotColor, MiniPadLastDotAppliedColor

    ; The Sticky pad only follows Stickies: Global (and anodyne brushes) leave it as it is.
    if (key = "" || !HasStickyOrigin(key) || !HasStickyValues(key))
        return
    LastStickyKey := key
    MiniPadTintColor := GetStickyPaletteDotColor(key)
    LastDotSyncKey := ""       ; the dot is rebuilt only if its colors really differ (see MoveDotToPad)
    RegisterMiniPadSurface()
}

GetMiniPadValues(&color, &water, &opacity)
{
    global LastStickyKey, MiniPadTintColor, ActiveStickyKey

    if (LastStickyKey = "" || !HasStickyOrigin(LastStickyKey) || !HasStickyValues(LastStickyKey)) {
        ; The bound Sticky is gone: take the active one, otherwise the pad stays empty
        LastStickyKey := (ActiveStickyKey != "" && HasStickyOrigin(ActiveStickyKey)
            && HasStickyValues(ActiveStickyKey)) ? ActiveStickyKey : ""
        MiniPadTintColor := LastStickyKey != "" ? GetStickyPaletteDotColor(LastStickyKey) : ""
    }
    if (LastStickyKey = "") {
        color := "808080", water := 50, opacity := 100       ; neutral, no dot
        return
    }
    color := GetStickyPaletteDotColor(LastStickyKey)      ; the dot color of a Big pad
    values := GetPadValues(LastStickyKey)
    water := values.water
    opacity := values.opacity
}

UpdatePadColorFromHex(color, commit := false)
{
    global StickyDisplayMode, StickyGlobalTileKey, GlobalTileSelected

    ; Same in Big and Mini: the Sticky / Global pads follow the color panel while it is dragged
    brush := GetCachedBrush()
    if (!RegExMatch(color, "i)^[0-9a-f]{6}$")
        || !IsObject(brush) || IsPadInfluenceActive())     ; not during an influence drag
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
    global StickyGlobalTileKey

    if (IsGlobalKey(key) ? key != StickyGlobalTileKey : !HasStickyOrigin(key))
        return false
    return SetPaletteResultCore(key, color, GetPadOriginColor(key), commit, replaceInfluence)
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
;   - TrackColorDrag (every 25 ms while the color panel is dragged) -> UpdatePadColorFromHex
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
    global StickyPaletteSelectionKey, StickyPaletteSelectionColor, LiveZoneEnabled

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
    UpdatePadColor(key, color)
    if (LiveZoneEnabled)
        ShowPadLiveZones()                  ; live follows every color change: repainted with the pad zones
    return true
}

SetGlobalSpreadColor(color)
{
    global StickyGlobalTileKey

    if (!RegExMatch(color, "i)^[0-9a-f]{6}$"))
        return false
    return SetPadPaletteResult(StickyGlobalTileKey, color, true, true)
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

; The Global chosen on purpose (its tile, edit, influence): color, then water / opacity of the Global in use.
ApplyGlobalColor(color)
{
    global StickyGlobalTileKey

    if (!RegExMatch(color, "i)^[0-9a-f]{6}$")) {
        ShowOSD("Global color is unavailable.", 2500)
        return false
    }
    if (!SendColorToRebelle(color, "Global color"))
        return false
    EnsurePropsElements()
    values := GetPadValues(StickyGlobalTileKey)         ; water / opacity of the Global in use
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
    if (!PadIsHexColor(hex) || IsPadInfluenceActive())
        return false
    hex := StrUpper(hex)
    padKey := GetPadInUse(brush)
    sampleKey := (padKey != "") ? padKey . "|" . brush.key : ""
    if (!ReadPadColorChange(sampleKey, hex))
        return false
    return SetPadPaletteResult(padKey, hex, true, true)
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

; =====================================
; COLOR DOT RENDERING & SYNC
; =====================================
; (the dot window itself: DotWindow.ahk)
SyncDotColor()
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
        && RegExMatch(newPureColor, "i)^[0-9a-f]{6}$") && !IsPadInfluenceActive())
        MiniPadTintColor := GetStickyPaletteDotColor(currentStickyId)
    ; A color changed in Rebelle goes to the pad in use, Sticky or Global (one path, same rules)
    refreshStickySquares := SyncPadColorFromRebelle(brush, newPureColor)
    if (IsObject(brush) && currentStickyId = "")
        SpreadExitColor := ""
    ; ---- View ----
    if refreshStickySquares
        RefreshStickyTileRow()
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
            RefreshStickyTileRow()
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
            RefreshStickyTileRow()
    }
}

; The dot of the Mini Sticky pad: color and place from the last Sticky's values (hidden in Big, with no
; pad shown, or with no Sticky bound yet). Repainted / moved only when something changed.
UpdateMiniPadDot()
{
    global DotGui, LastDotVisible, LastDotX, LastDotY, LastDotSyncKey
    global LastStickyKey, MiniPadLastDotColor, MiniPadLastDotAppliedColor
    global StickyDisplayMode, MiniPadVisible, MiniPadRect

    if (StickyDisplayMode = "Big" || !MiniPadVisible) {
        ; No pad (Big mode, or palette hidden): no dot to position.
        if (DotGuiWindowExists())
            DotGui.Hide()
        LastDotSyncKey := ""
        return
    }

    GetMiniPadValues(&padColor, &padWater, &padOpacity)
    if (LastStickyKey = "") {           ; no Sticky bound yet: the Sticky pad shows no dot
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
    syncKey := LastStickyKey . "|" . padWater . "|" . padOpacity . "|" . padColor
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
    global ActiveStickyKey, StickyGlobalTileKey, GlobalTileSelected
    global RecallDepth, RecallSerial

    color := StrUpper(NormalizeStickyHexColor(color))
    if (!RegExMatch(color, "i)^[0-9a-f]{6}$") || RecallDepth > 0 || IsPadInfluenceActive())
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
            SetPadPaletteResult(key, color, true, true)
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
    global LeftSticky, LeftStickyMaxAgeMs, StickyBrushInfo, ActiveStickyKey, ActiveStickyByBrush, GlobalTileSelected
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
    if (!IsFavoriteCopyBrush(brush))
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
    SetLastStickyKey(key)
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

; Waits until Shift, Ctrl and Alt are physically released (at most timeoutMs). False if still held.
WaitModifierKeysUp(timeoutMs)
{
    start := A_TickCount
    while (GetKeyState("Shift", "P") || GetKeyState("Ctrl", "P") || GetKeyState("Alt", "P")) {
        if (A_TickCount - start >= timeoutMs)
            return false
        Sleep 10
    }
    return true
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
    global LastStickyKey
    return LastStickyKey = ""
}

GetMiniStickyPadName()
{
    global LastStickyKey, StickyGlobalTileKey, StickyBrushInfo, MiniStickyPadName

    if (LastStickyKey != StickyGlobalTileKey && StickyBrushInfo.Has(LastStickyKey)) {
        info := StickyBrushInfo[LastStickyKey]
        MiniStickyPadName := (info.HasOwnProp("fullName") && info.fullName != "") ? info.fullName : info.name
    }
    return MiniStickyPadName
}

; The pad whose live zone this window shows, Mini or Big (option Live zone), or "".
GetLiveZoneKey(hwnd)
{
    global MiniGlobalLiveGui, MiniStickyLiveGui, StickyGlobalTileKey, LastStickyKey, BigStickyLiveZones

    if (IsObject(MiniGlobalLiveGui) && hwnd = MiniGlobalLiveGui.Hwnd)
        return StickyGlobalTileKey
    if (IsObject(MiniStickyLiveGui) && hwnd = MiniStickyLiveGui.Hwnd)
        return LastStickyKey
    return BigStickyLiveZones.Has(hwnd) ? BigStickyLiveZones[hwnd].key : ""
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

; The "G" and number squares are served by the Big gestures like the Big labels: click = select,
; Shift + click on the selected one = edit.
RegisterMiniPadTags()
{
    global MiniPadTags, PadLabelKeys, LastStickyKey, StickyGlobalTileKey

    for id, key in Map("global", StickyGlobalTileKey, "sticky", LastStickyKey) {
        if (!MiniPadTags.Has(id))
            continue
        hwnd := MiniPadTags[id].gui.Hwnd
        if (key != "")
            PadLabelKeys[hwnd] := key
        else if (PadLabelKeys.Has(hwnd))
            PadLabelKeys.Delete(hwnd)
    }
}