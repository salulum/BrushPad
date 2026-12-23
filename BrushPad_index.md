# Function index (by name, never by line number; to locate one: `grep -n "^Name"`)
In the `BrushPad.ahk` section, `→` gives the role of a function: "glue" (sequence of an action) or "menu, options"; another file name = where its subject belongs (no move planned).

## BrushPad.ahk


### README
- CheckImageFolder: called first at start, stops with a message when the img folder is missing → BrushPad (glue)

### CONFIGURATION

### GLOBAL VARIABLES
- LoadStickyPresets: called at start (function in PadStore.ahk), its result goes to RestoreLastSticky
- LoadStickyAllowedCategories: called at start (function in PadStore.ahk)
- CreateDotGui: creates the color dot window (function in DotWindow.ahk)
- OnMessage → BrushPad (glue)
- OnMessage → BrushPad (glue)
- OnMessage → BrushPad (glue)
- OnMessage → BrushPad (glue)
- InitializeTrayMenu → BrushPad (menu, options)
- Watchdog → BrushPad (glue)

### CLICK HANDLING
- HandleStickyBrushShortcut → BrushPad (glue)
- RunStickyAction: single entry for every Sticky command (Mini strip, Big strip, add-pad shortcut): add / edit / delete → BrushPad (glue)
- SaveStickyBrushAction → BrushPad (glue)
- StoreStickyBrush: stores a Sticky (brush, color, water / opacity) and makes it the active one → BrushPad (glue)
- HandleStickySpreadClick → BrushPad (glue)
- HandleStickyAction → BrushPad (glue)
- ForceFullSync → BrushPad (glue)
- RemovePadKeyData: erases everything a pad keeps by key (result, influence, targeted zone, dot, live, palette selection, Sticky just left); shared by both deletions → BrushPad (glue)
- IsGlobalSelected: A Global is selected when it is the last one and the Global state is on → BrushPad (glue)
- SelectGlobalOnAnodyne: Arriving on an anodyne brush (selected outside the pads, or a Sticky just left): the last Global is selected; nothing is written into Rebelle → BrushPad (glue)
- AddGlobalTile: Adds a Global in the last place (its number follows from its position); starts from the dot color of the previous last Global → BrushPad (glue)
- DeleteGlobalTile: Deletes a Global: the next ones are renumbered by position. The last remaining Global cannot be deleted → BrushPad (glue)
- GetStickyCategoryShortText: Short text of the category labels (thumbnails): only the long names are shortened. → BrushPad (menu, options)
- InitializeTrayMenu → BrushPad (menu, options)
- HandleCanvasTouch(): option Live zone: a stroke starts on the canvas (already checked by the LButton hotkey) -> the pad in use (Sticky of the brush, otherwise the selected Global) targets its live zone (rule PadCanvasTouch); not called on Alt + click (Rebelle's pipette) → BrushPad (glue)
- SpreadStickyLiveToGlobal: options Live zone + Sticky color spread: when a Sticky is left for an anodyne brush, the live of the last Global takes the color of the Sticky's dot and becomes its targeted zone (rule PadTakeLive) → BrushPad (glue)
- ToggleLiveZone: tray option "Live zone" (off by default, saved in StickyDisplay/LiveZone) → BrushPad (menu, options)
- IsBannerEnabled: Banner preview: the translucent bar shown over Rebelle while color / opacity change → BrushPad (menu, options)
- ToggleBannerPreview → BrushPad (menu, options)
- UpdateBannerPreviewMenu → BrushPad (menu, options)
- SetStickyDisplayMode → BrushPad (menu, options)
- SetStickyLayout → BrushPad (menu, options)
- RecallStickyBrush → BrushPad (glue)
- ForceSync → BrushPad (glue)

### UIA CACHE FOR BRUSH RECALL
- SafeMapDelete: deletes a key of a Map if it exists → BrushPad (glue)
- SelectGlobalTile: A Global tile is clicked: it becomes the last Global and is selected (its dot color goes into Rebelle) → BrushPad (glue)
- SelectLastGlobal → BrushPad (glue)
- EditStickyTileColor → BrushPad (glue)
- DeleteStickyPadLocal: Ctrl + Alt + click: removes the pad locally. Deleting the last pad of a brush leaves that brush in Favorites > Sticky: it is counted, with a reminder from time to time → BrushPad (glue)
- CleanStickyFavorites: Deletes, in one batch, the brushes of Favorites > Sticky that no Sticky pad uses anymore: gives GetUsedBrushNames (PadData) to CleanStickyFavoritesCore (RebelleHost), updates the orphan count → BrushPad (glue)
- ResetStickyOrphanCount → BrushPad (glue)
- DeleteStickyTile: deletes a Sticky; if it was the one of the Mini Sticky pad, GetStickyReplacement takes its place, only shown (nothing sent to Rebelle, badge not grey) → BrushPad (glue)
- GetGlobalBadgeState: State of a Global badge: selected, last one (not selected), or other (PadBadgeState) → BrushPad (glue)
- GetStickyBadgeState: state of a Sticky badge, Mini and Big, same rule (PadBadgeState): 1 if active Sticky and no Global selected, 2 if last Sticky used (LastStickyKey and LastStickyUsed) not selected, otherwise 0 → BrushPad (glue)
- GetStickyBackground: background of the pads: "" = transparent, otherwise an opaque RRGGBB → BrushPad (menu, options)
- SetStickyBackground → BrushPad (menu, options)
- SetOpacityMaxAtTop(enabled): option "Max opacity at top" (BrushPad UI window, INI [StickyDisplay] OpacityMaxAtTop); forgets what the pads show, then redraws them with their dots → BrushPad (menu, options)
- OnStickyBackgroundHexChange → BrushPad (menu, options)
- GetStickyCmdAltZones: which zones of the command strip show their alternative look: add, edit, delete when unavailable, spread when on (the last remaining Global cannot be deleted) → PadModel
- GetPadMixEnds: origin and current result of a pad, used by the mix gesture; false if the pad cannot take one → PadModel
- GetPadZoneColorAt: Color of a zone of a Sticky / Global pad at x (percent of the width). Also notes the zone, which SelectPadColor keeps as the targeted one → BrushPad (glue)
- RememberPadDotColor → BrushPad (glue)
- IsMiniStickyPadKey: True for the Sticky bound to the Mini Sticky pad (the Mini pad is served by the Big gestures) → BrushPad (glue)
- RegisterMiniPadSurface: Clicks on the Mini Sticky pad go to the Big gestures, like the Mini Global pad (key = the bound Sticky) → BrushPad (glue)
- SelectPadColor → BrushPad (glue)
- IsPadMixable: can the pad take a mix gesture? → BrushPad (glue)
- CommitPadMix: The mix is applied at release; Edit promotes the Sticky dot's base color. → BrushPad (glue)
- GetCommandStripAction → PadGesture
- RunCommandStripAction → BrushPad (glue)
- ExitStickyAfterBrushCategoryClick → BrushPad (glue)

### WATCHDOG
- Watchdog: shows or hides the pads and starts or stops the timers as Rebelle comes to the front or leaves it (Rebelle through its interface only; pads kept visible if IsInterfaceHoldWindow after Rebelle) → BrushPad (glue)
- IsInterfaceHoldWindow: the window in front keeps the pads shown (window of the script, tray menu, taskbar, notification area, menu) → BrushPad (glue)
- StartColorDragTracking → BrushPad (glue)
- TrackColorDrag → BrushPad (glue)
- FinishColorDragTracking → BrushPad (glue)
- GetStickyModeKey: A brush is in Sticky mode only while its Sticky tile is explicitly selected. → BrushPad (glue)
- RestoreLastSticky(savedKey): at start, the last Sticky used comes back on the Mini Sticky pad; none saved or gone: the first Sticky, only shown → BrushPad (glue)
- SetLastStickyKey(key, used := true): binds a Sticky to the Mini Sticky pad (LastStickyKey); used (LastStickyUsed) = last one used, grey badge in Mini and Big; false = only shown (replacement after a deletion, or first Sticky at start when none is saved); a Global or an anodyne brush is ignored → BrushPad (glue)
- GetMiniPadValues → BrushPad (glue)
- UpdatePadColorFromHex → BrushPad (glue)
- SetPadPaletteResult(key, color, commit, replaceInfluence): color changed in Rebelle -> targeted zone of a Sticky or of the Global in use (never another Global), through SetPaletteResultCore → BrushPad (glue)
- ApplyPadMix: mix gesture (each step and the release): I kept, R = mix, targeted zone = result (rule PadMixResult) → BrushPad (glue)
- ApplyPadEdit: Edit / update / new Sticky: single-colored pad with this origin (rule PadEditOrigin), dot and palette selection → BrushPad (glue)
- SetPaletteResultCore: A color change made in Rebelle (color panel, Alt + click on the canvas, HEX field) lands here: PadColorChange decides, then dot, saving and redraw → BrushPad (glue)
- SetGlobalSpreadColor → BrushPad (glue)
- GetPadInUse: pad in use: the Sticky of the brush, otherwise (anodyne brush) the selected Global; "" = none → BrushPad (glue)
- SendColorToRebelle(color, what): color of a pad sent to Rebelle: WriteHexColor (RebelleHost), NoteRebelleColorWritten, then confirmation by TryReadCurrentHex; messages "what not applied / could not be confirmed" → BrushPad (glue)
- ApplyStickyColor / ApplyGlobalColor / ApplyReturnGlobalColor: through SendColorToRebelle; Sticky: color only (nothing written if already right); Global chosen: color, then water / opacity of the Global in use; back on an anodyne brush: color only → BrushPad (glue)
- NoteRebelleColorWritten: color written into Rebelle by BrushPad (or already taken by a pad): not a change made by the user → BrushPad (glue)
- ReadPadColorChange: is it a change made by the user? color different from the last one seen for the same pad + brush (first read after a change of pad or brush: only remembered) → BrushPad (glue)
- SyncPadColorFromRebelle: single path from Rebelle's color to the pad in use, Sticky or Global (same rules, PadColorChange) → BrushPad (glue)

### COLOR DOT RENDERING & SYNC
- SyncWithRebelle: sync tick: guards → read (RefreshCurrentBrush, ReadHexColorFast) → decisions (SettleStickyHold, OnBrushObserved, return to the Sticky just left, last Sticky, SyncPadColorFromRebelle) → view (UpdateMiniPadDot) → BrushPad (glue)
- SettleStickyHold(brush): key held (temporary tool): back on the original brush = Sticky kept; key released and another brush after the delay = Sticky left, Global selected → BrushPad (glue)
- OnBrushObserved(brush): another brush (or the original brush of the active Sticky): key held = Sticky / Global kept; otherwise Sticky left and last Global selected → BrushPad (glue)
- UpdateMiniPadDot: dot of the Mini Sticky pad (color, position from the last Sticky); hidden in Big, without a pad, or without a Sticky → BrushPad (glue)
- SetPadValues: Writes water / opacity into a pad's stored values and moves its dot (shared by the drag and the pipette) → BrushPad (glue)
- StartPipette → BrushPad (glue)
- PipetteToSelected → BrushPad (glue)
- ClearLeftSticky: The memory of the Sticky just left is dropped by every deliberate action (recall, new Sticky, Global...) → BrushPad (glue)
- ForgetLeftSticky → BrushPad (glue)
- TryReturnToLeftSticky: Back on the brush of the Sticky we left (its Favorites copy), e.g. with B after another tool: the Sticky comes back as it was left → BrushPad (glue)
- StickyHoldLog: Debug aid: with StickyHoldDebug := true an OSD tells what the hold logic does. → BrushPad (menu, options)
- LeaveActiveSticky: Leaves the active Sticky (the brush really changed): back to the Global color → BrushPad (glue)

### HELPERS & CALCULATIONS
- GetDotPosFromValues: position of the dot on the Mini Sticky pad from water / opacity → PadLayout
- MiniGlobalPadGap → PadLayout
- MiniStickyPadEmpty → BrushPad (glue)
- GetMiniStickyPadName: name of the Sticky shown by the Mini Sticky pad (MiniShownStickyKey), "" if none → BrushPad (glue)
- GetPadLiveZoneColor: color shown by the live zone of a pad (rule PadClickZone), one decision for Mini, Big and the live pipette → BrushPad (glue)
- SelectPadLiveZoneOnRelease: press on a live zone: waits for the release (2 s at most), then SelectPadLiveZone (Rebelle refuses a brush selection while the button is down) → BrushPad (glue)
- SelectPadLiveZone: click on the live zone: targeted zone = L, Rebelle gets the live color (same path as a click on a zone, SelectPadColor) → BrushPad (glue)
- RegisterMiniPadTags: The "G" and number squares are served by the Big gestures like the Big labels: click = select, Shift + click on the selected one = edit → BrushPad (glue)

## UiScale.ahk

- UiClampScale: Any text or number -> an integer between UiScaleMin and UiScaleMax (100 if not a number).
- UiSetScale: applies a scale: the saved one at start (LoadUiScale), or a new one while the script runs (the caller then rebuilds the windows).
- UiScaleChoices: Entries of the "UI Scale" list. The current value is added when it is not one of the presets
- UiS: Base value (pixels at 100 %) -> pixels at the current scale. A positive base never
- UiPadSize: size of the pads (Big squares and Mini pads)
- UiStripW: width of the command strip (add / edit / delete / spread), left of the pad: a third of its height
- UiStripH
- UiStripGap: Gap between the command strip and the Global pad (= UiBigGap)
- UiStripZoneEnd: Bottom edge of the Add / Edit / Delete zones (Spread takes the rest): 33, 66, 91 of 102.
- UiStripSplitX: Left edge of the Sticky half of the top zone: left of it = G (add a Global), right of it = B (add a Sticky)
- UiStripCenterY: Vertical center of each command zone, used to anchor its tooltip: 15, 46, 76, 96 of 102.
- UiBigGap: gap between the pads of the Big layout
- UiBigLabelH
- UiBigNameH
- UiLiveZoneH: height of the live zone (20 px at 100 %)
- UiBigBlockW: Smallest footprint kept on screen: strip + category bar + Global square, and Global square + its label
- UiBigBlockH
- UiFont: point size at the current scale, a whole number (never below 6)
- UiMini: sizes of the Mini palette (small tiles, names, titles), one object per scale
- UiDotDiameter: total size of the dot, border included (see DotWindow.ahk)
- UiDotTintWidth: Width of the pure-color band; the applied-color zone takes the rest of the inside.

## PadRender.ahk

- PadZoneAt: Zone of a pad at a horizontal position (percent of the pad width): "origin", "result" or "influence"; without an influence the result extends to the right edge
- EnsurePadGdipStarted
- ShutdownPadGdip
- GetDropLevelSvgData: also reads the opacity of the highlight (highlightAlpha, through GetSvgOpacity; 1 without a value)
- GetSvgOpacity(node, style, name): opacity 0..1 of an SVG node (style, then attribute, 1 if missing)
- GetSvgPathTransforms
- ParseSvgMatrix
- TransformSvgPoint
- CreateDropLevelSvgPath
- GetDropLevelSvgPaths(size, flipHighlight): paths of the drop and of its highlight, cached by size and direction; flipHighlight (option "Max opacity at top") turns the highlight upside down
- FlipPathVertically(path, axisPath): vertical mirror of a GDI+ path around the vertical center of axisPath
- GetPadShapeData: Reads and parses the shape once. Throws an Error with a readable message when the file is missing or unusable
- PadShadowMargin: Pixels of shadow on each side of a shape of this size (0 = no room in the SVG).
- CreatePadShapePath: The shape as a GDI+ path whose bounding square is (left, top, side x side).
- CreateCapsulePath: A capsule (label) shape stretched to w x h: the scale comes from the SHORT side, so the rounded ends keep their curve
- GetPadShapeAxis: Axis of the 1 px outline (the shape inset by half a pixel), cached by pad size, in pad coordinates
- GetPadShadowBuffer: The shadow layer of a pad: a (size + 2 * margin) square, premultiplied 32-bit pixels, built once per size
- BuildPadShadow
- GetIconData: Reads a logo once: {paths: [{ops, color}], minX, minY, width, height} (the box of all its paths)
- SvgFillColor: "RRGGBB" fill color of a <path> (style fill:rgb(...) or fill:#rrggbb, or a fill="#rrggbb" attribute)
- CreateOpsPath: A GDI+ path (even-odd) from parsed path operations: x' = tx + x * scale, y' = ty + y * scale
- EnsurePadGdipStatus
- PadColorWithAlpha
- FillDropLevelSvg
- RenderPadSurfaceGdip
- CreatePadSurface: creates a pad surface = one layered window + its 32-bit alpha bitmap + memory DC, and renders it once
- DestroyPadSurface
- RenderPadSurface
- RenderXYPadSurface
- PushXYPadSurface
- GetCmdStripSvgData: Reads and parses the SVG once. Throws an Error with a readable message when the file is not usable (the caller then keeps the PNG strip)
- GetSvgAttr
- GetSvgNumber
- ParseSvgPathOps: Path data (absolute M L H V C Z) -> list of ops with explicit start points
- CreateCmdStripSurface: Layered window + 32-bit alpha bitmap of w x h pixels, hidden. Same recipe as the pads; DestroyPadSurface releases it
- ComposeCmdStripSurface: altZones: 4 booleans (add, edit, delete, spread), true = that zone shows the alternative strip
- RenderCmdStripBits: Renders one parsed strip SVG into a block of 32-bit premultiplied-alpha pixels: the shadow layer (if any) first, then the strip
- FillCmdStripPath
- CmdStripShadowMargin: Pixels of shadow around the command strip (= pads)
- CmdStripMargin: Shadow margin of a strip window (by hwnd); callers add it to WinGetPos to get the strip corner
- CreateCmdStripOutline: GDI+ path of the strip's first SVG path (bg), in window pixels
- GetCmdStripShadowBuffer: Cached shadow layer of the strip, by size
- BuildCmdStripShadow: Builds that layer (stacked strokes, same profile as the pads, nothing cut out)
- PushCmdStripSurface: Shows the rendered strip at surface.x / surface.y (also used to move it).

## RebelleHost.ahk

- Interface (the only functions the rest of the script may call): listed in the header of the file; everything else is internal.
- SetFavoriteNameLookup(fn): receives from the script, at start, the function name of a Favorites copy → original name (interface); the host no longer reads the Sticky data
- GetFavoritesGroupName: name of the Favorites group of the Stickies ("Sticky"), for the messages (interface)
- GetDefaultBrushDeleteShortcut / GetBrushDeleteShortcut / SetBrushDeleteShortcut(shortcut): Rebelle shortcut that deletes brush presets (hotkey syntax, "^Backspace" by default, to be added in Rebelle's shortcuts); given at start from the INI, section Shortcuts, key BrushDelete (interface)
- GetDefaultFavoritesShortcut / GetFavoritesShortcut / SetFavoritesShortcut(shortcut): Rebelle shortcut of the Favorites category ("+b" by default in Rebelle); given at start from the INI, section Shortcuts, key FavoritesCategory (interface)
- SendFavoritesShortcut: sends this shortcut to Rebelle; false if it is invalid (internal)
- ParseShortcut(shortcut, &mods, &key): splits modifiers (^ + !) and key; false if invalid
- EnsureBrushInFavorites: Makes sure the brush is in Favorites (group 'Sticky').
- GetFavoritesBox
- FindFavoriteGroupHeader
- ToggleFavoriteGroup
- GetFavoriteGroupBrushNames
- FindFavoriteGroupBrushItemInList: Searches only the current Sticky list and returns fresh ListItem elements.
- FindStickyFavoriteBrushItem: Reuses the Sticky header when valid, but always reads the list items fresh.
- SelectFavoriteBrushByOpeningGroup: Opens Sticky if needed, then selects the brush.
- IsRebelle7: the only place that knows the version (process name, kept per window); every Rebelle 7 / 8 difference goes through it, inside the host (internal)
- RebelleHasFavoriteTabs: Favorite / Recent tabs present (Rebelle 8) or not (Rebelle 7)
- RebelleDeletesSeveralBrushes: deletes several selected brushes at once (Rebelle 8) or only one (Rebelle 7)
- IsFavoritePanelShown: Favorites panel shown; without tabs (Rebelle 7), it is the Favorites view
- IsFavoriteTabSelected: without tabs, = IsFavoritePanelShown
- EnsureFavoriteTabSelected: without tabs, 1 if the Favorites panel is shown, nothing to click
- GetFavoriteTabElements
- IsFavoriteStickyHeaderValid
- GetFavoriteGroupOpenStateByHeight
- EnsureFavoriteStickyGroupOpen: Opens Favorites > Sticky before a deletion selection.
- UiaHasAncestorId: True when el, or one of its ancestors, has this AutomationId.
- CanSendBrushDelete: Last check before the delete shortcut, which deletes what is selected in the list that has the keyboard focus: everything must point at Favorites
- IsRebelleDeleteConfirmation: Rebelle's confirmation box (Rebelle 8: AutomationId MainWindow.MessageBox, 3 buttons; Rebelle 7: no AutomationId, QMessageBox / QLabel / QDialogButtonBox, 2 buttons), expected names in the message

### FAVORITES CLEANUP, BRUSH READ AND CACHE
- ReadStickyBrushAndColor: reads the current brush and Rebelle's HEX (context of every Sticky command); quiet = no message
- CacheCurrentBrush: puts the brush just read in the cache (CachedBrushInfo...)
- RefreshCurrentBrush(hwnd): periodic read of the current brush at its own pace (search in every window / fast read of the panel); Alt held = not read again; returns the cached brush
- IsBrushCacheFresh(hwnd): a brush is cached for this window (lets SyncWithRebelle skip an idle tick)
- ForceBrushCheck: the next read reads the brush panel again at once
- GetCachedBrush(onlyIfCurrent): the brush read last ("" = none; onlyIfCurrent: "" too if the tool has no brush); the only read of the cache outside the host
- IsBrushKnown: a brush is known for the current tool (command strip)
- IsOriginalBrush(brush): original brush chosen in its category (not its Favorites copy): never a Sticky
- IsFavoriteCopyBrush(brush): the Favorites copy of the brush (the one a Sticky recalls)
- IsBrushNameReliable(brush): full name (false if read on the Properties label, which Rebelle can truncate)
- BrushWithIdentity(brush, name, key): same brush with the saved identity of a Sticky
- CacheRecalledStickyBrush(category, name, key, navHwnd): after a recall, the Favorites copy becomes the cached brush
- GetBrushPanelHwnd(navHwnd): window of the brush panel (docked or floating) if it still exists, otherwise navHwnd
- CleanStickyFavoritesCore(used): selects and deletes the brushes of Favorites > Sticky missing from used; returns the remaining orphans, -1 if stopped before the end; Rebelle 7: one orphan per pass, repeated as long as the previous one is gone
- WaitForStickyFavoriteRemoval: Confirms removal with repeated fresh searches of Favorites > Sticky.
- WaitForRebelleConfirmation: Rebelle's delete confirmation window

- ClearStickyUiaCache: forgets every UIA element kept for the recall (items, list, panel, header, tabs)
- InvalidateStickyItemsAfterFavoriteRemoval
- IsStickyItemValid
- TrySelectStickyBrushFromCache
- SelectStickyBrush: selects the brush of a Sticky: its copy in Favorites, group 'Sticky'
- IsTextFieldFocused: a text field (UIA Edit) has the focus (interface: condition of the add-pad shortcut)

### PANEL INTERACTION REFRESH
- PanelInteractionRefresh: forgets the water / opacity fields and the tool id, then RefreshUiAState
- IsPointInPaintModesPanel
- IsPointOnRebelleCanvas: is the point on the canvas (UIA element MainWindow.GLWidget, not a floating panel)?
- GetColorDragTarget: color area under the pointer: "colorPanel", "mixingPalette" or ""

### UIA STATE REFRESH
- RefreshUiAState: reads the current tool again; if it changed, its water / opacity fields are looked up again

### CURRENT TOOL DETECTION
- GetCurrentToolId: tool id of the current tool, read in the Properties panel ("" = not found)
- GetSelectedListItemName: Name of the selected ListItem inside a brush list panel ("" if none). Visible rows first, then rows hidden in a collapsed group
- GetBrushListPanel: Full name of the brush currently selected, read from the lists only (never from the Properties label), in every Rebelle window
- FindBrushListPanelCached: Same result as FindBrushCategoryPanel, for the periodic brush read only. A found panel is reused while its UIA element is alive
- GetCurrentBrushInfo
- CaptureStickyBrushValues
- SetPropsElementsForCategory

### WATER / OPACITY SPINBOXES
- EnsurePropsElements: finds the water and opacity fields of the current tool again, in every Rebelle window
- PropsElementsMissing: Both fields are needed, except for a tool known to have no Water field: its opacity field alone is enough
- TryReadBrushValues: water / opacity displayed, read at once (no cache, no limits); false if unreadable; water = "" without a water field
- HasOpacityField: is the opacity field known?
- WriteHexColor: writes the HEX into Rebelle (without reading it back); "" if written, "field" without a HEX field, otherwise the error message
- WriteBrushValues: Returns true when every value that could be written was written. With silent := true a failure is not shown (the caller retries)
- GetLastHexColor: last HEX read in Rebelle (LastHexColor, declared and used in the host only), without reading again (interface)
- ReadHexColorFast
- TryReadCurrentHex
- ReadOpacity
- ReadBrushOpacityFresh: Opacity of the brush currently selected, read on the brush itself (never the cached value); -1 if it cannot be read
- ReadWater
- HasHexField: is the HEX field known?
- EnsureHexElement: HEX field kept while it is alive; otherwise searched in the active window, then (at most once every 2 s after a failure) in the main window and the other Rebelle windows
- GetRebelleWindowSig
- FindRebelleElement
- GetMainNavWindowHwnd
- GetNavWindowHwnd
- GetActiveNavWindowHwnd: Rebelle window in front, otherwise 0 (also used by #HotIf)
- IsUiaElementAlive
- IsBrushSelected
- WaitBrushSelected
- GetStickyPickerCategoryLabel
- ActivateFavoriteBrushCategory: Favorites shortcut (SendFavoritesShortcut), otherwise (text field active) Favorites button of the Tools panel
- EnsureBrushCategoryVisible
- GetBrushCategoryPanelId
- TrySwitchCategoryByShortcut: Favorites only (the only category with a shortcut), waits 800 ms for its panel
- FindBrushCategoryPanel: panel of a category (FRAME_FAVORITE, FRAME_PAINT_…) among the direct children of the frames container; "" if another frame is shown; otherwise searched in every window
- GetBrushFramesContainer: container of the category frames (DockBrushes…frameToolSettings), kept while it is alive; after a failure, no new search for 2 s
- GetBrushCategoryButtonId
- SelectFavoriteGroup
- WaitForNewFavorite
- SelectFavoriteBrush: selects the brush only in Favorites > Sticky (never a copy in another group); fallback: SelectFavoriteBrushByOpeningGroup
- GetFavoriteGroupBrushItem
- FavoritesHasBrush
- FavoritesNewName
- EnsureFavoriteGroupOpen: Opens Sticky only when its list has no visible height.
- SelectStickyBrushItem
- GetFullBrushName
- ResolveSelectedBrushName: also returns favoritesState (1 Favorites visible, 0 hidden, -1 unknown), carried by GetCurrentBrushInfo (non-periodic read) so that EnsureBrushInFavorites sends +b without a search
- NoteToolWaterScan: Learns which brush categories have no Water field: marked after two consecutive scans with opacity but no water; never downgraded once a water field has been seen
- CategoryHasNoWater
- CurrentToolHasNoWater
- GetLastToolId: tool id read last (interface, Rebelle is not read again)
- GetLastToolCategory: category taken from the last tool id ("" = unknown); used by CurrentToolHasNoWater and PipetteToSelected
- GetPropsPanel: Properties container (PropsPanelId) kept with its window while it is alive and has not changed window; "" for the other windows (there is only one Properties panel)
- GetPropsPanelOwnerHwnd: top-level window of the Properties panel (through its dock), 0 if docked or unreadable
- GetPropsToolId

## DotWindow.ahk

- ApplyDotMetrics: Sizes of the dot at the current UI scale (UiScale.ahk). Called by the main script at start (after UiSetScale), and when the scale changes: the dot window must then be rebuilt (CreateDotGui)
- DotShapeSize: Size of the dot shape (outer edge of the outline).
- BuildDotWindow: The one dot used by Big and Mini: a rounded shape with a 1 px outline and a shadow, a narrow band with the pure color and a main zone with the color at the current opacity (simulated on white)
- DotHexColor
- PaintDotWindow: Draws (or redraws) the dot into its window. Nothing is kept: the system holds the picture of a layered window
- DotHalf: Half of the dot WINDOW (dot + shadow room): its center sits on the pad position. The dot is centered in it
- CreateDotGui
- DotGuiWindowExists

## LabelWindow.ahk

- CreateLabelWindow: A hidden, empty label window (layered, never activated). Everything is drawn by ShowLabelWindow
- DestroyLabelWindow
- GetStickyCategoryInitial: First letter of a category, shown in its vertical bar until the icons are there.
- MeasureStickyCategoryLabelWidth: Width of a category label (bold 9 pt Segoe UI at the current UI scale, plus the two rounded ends), cached
- ShowLabelWindow: Draws the label (only if something changed) and puts it at x, y on the screen. Optional fillColor (live zone). Placed by PlaceLabelWindow.
- GetBadgeColors: colors of a badge by state (0 normal BadgeColorNormal, 1 selected BadgeColorSelected, 2 last one not selected BadgeColorLast)
- ShowBadgeWindow: number / G badge (Badge.svg, BadgeWidth x BadgeHeight, bold text centered in the left BadgeTextWidth px); redrawn only if changed; Big and Mini
- PlaceLabelWindow: moves and shows a label or badge window, only if its place changed
- PaintLabelWindow: Draws a label into its window. Nothing is kept: the system holds the picture of a layered window. Parameter badge ({fg, textW}): Badge.svg shape, outline = background, text centered on the left.
- GetCategoryLogoFile: The logo file of a category, or "" if there is none.
- GetLogoGeometry: Size of the logo: every logo has the same height (the height of its drawing, whatever its canvas is); a logo wider than the cell is reduced to fit it
- ShowLogoWindow: Draws the logo (and its shadow) into the label window and puts it in the cell (x, y, cellW, cellH); false if the logo cannot be used
- PaintLogoWindow: Nothing is kept: the system holds the picture of a layered window.

## PadModel.ahk

- PadTargetsOrigin: does a color changed in Rebelle replace the origin? (origin zone, or result zone without a mix)
- PadColorChange: Pure: (state {origin, result, influence, zone} + color + mode) -> new state + resetZone
- PadEditOrigin: Pure: Edit / update -> single-colored pad with this origin (+ resetZone)
- ComputeMultiMix: Pure: mix of the mix gesture (toward the influence if rate > 0, toward the origin if < 0)
- PadMixResult: Pure: state after a mix gesture (R = mix, I kept, targeted zone = result)
- PadClickZone: Pure: click on a zone -> color of the zone + zone to remember ("" = nothing); zone "live" always remembered
- PadCanvasTouch: Pure: press on the canvas -> targeted zone = live, live = painted color
- PadTakeLive: Pure: the live of a pad takes the color of another pad's dot and becomes its targeted zone (anodyne brush + Sticky color spread: last Global <- dot of the last Sticky)
- PadStateCopy: Pure: copy of a state with all its fields (the functions of this file start from it: the extra fields, dot / water / opacity, pass through)
- PadShowsLive: Pure: does the dot show the live? (targeted zone = live and live has a color)
- PadAcceptsDot: Pure: can the dot of the pad take this color? (origin, result or influence; live if PadShowsLive)
- PadDotColor: Pure: color of the dot = the live if PadShowsLive, otherwise the remembered one if accepted, otherwise the result, otherwise the origin
- PadPipetteWater: Pure: water written by the pipette (the target keeps its own if the source or the target has none)
- PadIsHexColor: Pure: "RRGGBB" (without #), the only form saved
- PadSavedState: Pure: state of a pad read from the INI, only what is valid is kept (result, influence, dot, live); same rules for Sticky and Global
- PadSavedPercent: Pure: water or opacity read from the INI, limited to 0–100, otherwise the default value
- PadRebellePercent: Pure: water or opacity sent to Rebelle, limited to 1–100 (the pad keeps 0 = no water; water 0 is not sent)
- PadBadgeState: Pure: state of a Sticky or Global badge (1 selected, 2 last one not selected, 0 other)
- PadReplacementKey(entries, deletedKey): Pure: Sticky that replaces a deleted one in the Mini Sticky pad: same brush, then same category, then any other; the previous one, otherwise the next one
- PadRenderColors: Pure: colors drawn for a pad (Mini and Big) from its state: origin, result (hidden if = origin without influence), influence; normalized

## PadGesture.ahk

- PadPressAction: Pure: press (surface live / strip / pad / label / tile / tileLabel, Alt / Ctrl / Shift, mode, double click, pad in use, dot...) -> action (liveSelect, livePipette, movePalette, moveBig, command, edit, mix, delete, pipette, pipetteDot, select, selectDrag, color, drag, miniGesture, none); one table for Mini and Big
- PadPressActionSurface: pads / labels / strip part of PadPressAction
- PadSoftStart(dx, dy, soft): Pure: start of a dot drag, travel of the pointer -> travel of the dot (dead zone, fine zone, ramp, then speed 1 without catch-up)
- PadGapMove(gap, mouseX, mouseY, back) / PadGapAxis: Pure: gap between the dot and the pointer after the soft start; kept going on, closed on the way back (dot at the speed "back"); settings of both: PadDragSoftStart (BrushPad.ahk)
- PadMixRate(dx, deadZone, span, curve): Pure: horizontal travel of a mix gesture -> rate (-1 origin .. 1 influence)
- PadAxisLockStart(mouseX, mouseY, dotPctX, dotPctY, fromPress) / PadAxisLockMove(lock, mouseX, mouseY, pctX, pctY): Pure: axis lock of a dot drag (Shift): axis chosen after 5 px, the other one keeps its value, no jump of the dot
- PadPressField: field of a press, "" if missing

## PadLayout.ahk

- BuildBigStickyPositions: Big positions of the pads, category bars and names (Horizontal / Vertical, wrapping); liveH = room of the live zone under each pad; stripW = room of the command strip
- BuildMiniStickyClusters: groups of Mini tiles by brush (name above, 4 + rest, or half / half beyond 8); ui = Mini sizes
- PadCategoryGroups: entries (Mini and Big) grouped by category, and order of the categories (Global, known categories, others)
- PadGroupByBrush: each category grouped by brush, in order of first appearance (Big)
- PlaceBigGroup: placement of the Big group: moves the corner back while the group sticks out (left in Horizontal, up in Vertical), size with the Globals, centered the first time, otherwise kept on screen; buildAt(x, y) given by the caller
- MiniLayoutPositions: Mini positions of the tiles, categories and names, block of the pads on the left (Horizontal) or above (Vertical); sizes as parameters
- PadPlacePalette: corner of the Mini palette: centered the first time, otherwise kept on screen
- PadWaterToPct(water) / PadPctToWater(pct): horizontal place of a water value on the pad (% from the left, middle of its cell; 0 = no water: centered), and the reverse (1..100)
- PadOpacityToPct(opacity, maxAtTop): vertical place of an opacity on the pad, in % from the top, in the middle of its cell; maxAtTop = 100 at the top (option "Max opacity at top")
- PadPctToOpacity(pct, maxAtTop): the reverse (place → opacity 0..100), same axis rule

## PadData.ahk

Data of the pads in memory. No color rule, no settings file, no window. The first group is reached only through its functions.
- HasPadInfluence / GetPadInfluence / SetPadInfluence / ClearPadInfluence: only access to PadInfluenceColors
- HasPadResult / GetPadResult / SetPadResult / ClearPadResult: only access to PadResultColors (result color = the mix)
- GetPadTargetZone / SetPadTargetZone: only access to PadTargetZone (default: influence)
- ResetPadTargetZone: forgets the zone clicked last (the target is the influence again)
- ResetPadLiveTargetZones: option Live zone turned off (ToggleLiveZone): the pads that targeted their live zone target the influence again
- HasStickyValues / GetStickyValues / SetStickyValues / DeleteStickyValues: only access to StickyBrushValues ({water, opacity} of a Sticky; SetStickyValues updates the object in place). The values of a Global stay in GlobalValues, handled by the Global functions (GetGlobalValues...)
- HasPadDotColor / GetPadDotColor / SetPadDotColor / ClearPadDotColor: only access to PadDotColors (color of the dot, Sticky and Global)
- GetPadLiveColor / SetPadLiveColor / ClearPadLiveColor: only access to PadLiveColors (live color, Sticky and Global; saved as LiveColor)
- HasStickyOrigin / GetStickyOriginColor / SetStickyOriginColor / DeleteStickyOrigin: only access to StickyColors, with GetStickyKeys (keys of the usable Stickies, for saving, the Big / Mini layouts and HasStickyPads)

### STICKIES
- GetStickyInfo / SetStickyInfo: brush of a Sticky ({brushKey, category, name, group, fullName, location}), "" if unknown; only access to StickyBrushInfo
- SetActiveStickyForBrush(brushKey, key): the Sticky last used for a brush (read by FindActiveStickyForBrush)
- IsActiveStickyForBrush(brushKey, key): is it the Sticky last used for its brush? Only reads; used by the saving
- RestoreSticky(key, info, saved, isActive): puts back a Sticky read from the settings file (origin, colors, brush, water / opacity, active Sticky of its brush, NextStickyId); saved = result of ReadPadSection
- RestorePadColors(key, saved): puts back the result, influence and live of a saved pad (non-empty ones); shared by RestoreSticky and RestoreGlobal
- DeleteStickyData(key): removes a Sticky from the lists (origin, brush, values); its brush keeps an active Sticky if it still has one. Called by DeleteStickyTile
- GetStickyReplacement(key): Sticky to show in the Mini Sticky pad once this one is deleted (PadReplacementKey), "" if none; called by DeleteStickyTile before DeleteStickyData
- GetUsedBrushNames: normalized names of the brushes still used by a pad; CleanStickyFavorites deletes the others from Favorites > Sticky
- CreateStickyId
- HasStickyPads: is there at least one Sticky? The Mini Sticky pad (and its name and tile) appear with the first one
- NormalizeBrushName
- FindStickyIdsForBrush
- StickyInfoMatchesBrushKey
- FindActiveStickyForBrush
- StickyBrushNameForFavorite: name of a Favorites copy → original name of the Sticky's brush ("" if none); given to the host at start (SetFavoriteNameLookup), called by ResolveSelectedBrushName
- NormalizeStickyCategory: "AQUARELLE_PAINT_EXPRESS_OIL", "ExpressOil" and "Express Oil" all give "EXPRESSOIL".
- SetStickyAllowedCategories(names): the categories that accept a new Sticky, normalized (NormalizeStickyCategory)
- IsStickyCategoryAllowed: True when a new Sticky may be created for this brush (a recognized brush of an allowed category)

### GLOBALS
- GetGlobalKeys: every Global in display order (the list itself: to read only)
- RestoreGlobal(key, saved): puts back a Global read from the settings file, in the last place (values, colors, dot, NextGlobalId); saved = result of ReadPadSection
- DeleteGlobalData(key): removes a Global from the list, with its values; the caller (DeleteGlobalTile) chooses the new last Global
- IsGlobalKey: is this the key of a Global (G1, G2...)?
- GetGlobalOrdinal: Displayed number of a Global = its position in the list (0 if it is not a Global)
- IsLastGlobal
- SetLastGlobal: Makes another Global the last one: the gestures now act on it
- SetLastGlobalKey: The given Global becomes the last one (LastGlobalKey)
- GetGlobalLabel(key): Letter + position of a Global ("G1", "G2"...), for the Mini pad tag
- CreateGlobalKey: Adds a Global in the last place, starting from the values of the last Global
- GetGlobalValues: Values of a Global ({color, water, opacity}); an unknown key gives the last Global's
- GetGlobalColor

### ANY PAD (Sticky or Global)
- GetPadOriginColor: Origin color of a pad: Sticky color, or Global color
- SetPadOriginColor: New origin color of a pad: Sticky color, or Global color (GlobalValues[key].color for a Global).
- GetPadAxesSettings: settings on the two axes of a pad, whatever the brush calls them: water (or oiliness) and opacity (or loading); water 0 = single axis, opacity -1 = no stored values
- GetPadValues: Water / opacity of any pad (Sticky or Global) as {water, opacity}
- StorePadValues: Stores water / opacity of a pad (state only, nothing drawn): Global entry or Sticky values
- ResolvePadDotColor: color of the dot of a pad (rule PadDotColor); a remembered color the pad no longer accepts is replaced
- PadAcceptsDotColor: can the dot of this pad take this color? (rule PadAcceptsDot)
- GetTilePipetteColor: color the pipette takes from a Mini tile
- GetPadState / ApplyPadState: reads the state of a pad for PadModel (origin, result, influence, zone, dot, live, water, opacity); writes the new state (only what changes)

## PadStore.ahk
Settings file (StickyBrushPresets.ini), read and written only here. Globals: StickyPresetsFile, GlobalLegacyPending, StickyPresetsDirty, StickyIniWritten.

### ONE KEY OR ONE SECTION
- IniWriteChanged
- ForgetStickyIniSection
- RememberIniFileContent: at start (beginning of LoadStickyPresets), fills StickyIniWritten with the exact text of the INI (existing keys, first occurrence), so the first save writes only what changed
- ReadPadSection: fields common to Sticky and Global read from the INI (colors through PadSavedState, water / opacity through PadSavedPercent); "" if the color is invalid and there is no default
- WritePadSection: writes the fields common to Sticky and Global (LiveColor included); DotColor only if the state has a dot (Global)

### SHORTCUTS
- LoadShortcut(id, defaultShortcut) / SaveShortcut(id, shortcut): section [Shortcuts], id = "BrushDelete", "FavoritesCategory" or "AddPad"; used at start and by ApplyShortcut

### LOADING
- LoadUiScale: saved scale as text ("100" if none), given to UiSetScale at start, before any size
- LoadStickyPresets: loads everything saved (display options, Globals, Stickies); returns the key of the last Sticky used, "" if none
- LoadStickyDisplaySettings: saved display options and positions ([StickyDisplay], [BigLayout], [Layout]); called by LoadStickyPresets
- LoadStickyAllowedCategories: categories that accept a new Sticky, read from the settings file ([StickyDisplay] AllowedCategories; written with the default when missing)
- LoadGlobalPresets: [GlobalList] Count / Last and sections Global1..N; an older file has one [Global] section

### SAVING
- SaveStickyPresets: Presets are written at most once per burst of changes (about 0.8 s after the last one, and on exit), and only the keys whose value changed
- FlushStickyPresets
- SaveStickyPresetsNow
- SaveGlobalPresets

## PadShortcuts.ahk
Keyboard shortcuts of BrushPad. Globals: AddPadHotkey, ShortcutCapture (ShortcutsGui and ShortcutsCtrls, filled by PadView, stay in BrushPad.ahk).

### ADD-PAD HOTKEY
- GetDefaultAddPadShortcut: default shortcut that adds a pad ("Space & b")
- IsAddPadShortcutActive: condition (HotIf) of the add-pad shortcut: Rebelle in front and no text field being edited (IsTextFieldFocused)
- SetAddPadShortcut(shortcut): creates the add-pad hotkey (hotkey syntax; "~" for a two-key combination, fired on release) and turns the old one off; false if refused. Read at start from the INI, section Shortcuts, key AddPad
- GetAddPadShortcut: add-pad shortcut in hotkey syntax, taken from the registered hotkey

### LINES OF THE SHORTCUTS WINDOW
- ApplyShortcut(id, shortcut): Shortcuts window: applies ("BrushDelete" / "FavoritesCategory" / "AddPad") and writes to the INI, section Shortcuts; refused if another row uses it or if it cannot be set
- ShortcutNames / GetShortcutById(id) / IsRebelleShortcutId(id): rows of the Shortcuts window (id → name), current shortcut of a row, is it a Rebelle shortcut (modifier + key required)

### CAPTURE OF THE KEYS
- StartShortcutCapture(id): click on a field of the Shortcuts window: InputHook (keys blocked, 10 s at most); applied when the last key is released (modifiers + key, or two keys except for Rebelle)
- StopShortcutCapture: stops the capture without applying it, the old value comes back (no effect if none is running)
- ShortcutCaptureEnd / ShortcutsGuiActivate: end of the hook (timeout); the window loses activation → capture stopped
- ShortcutModifierSymbol / ShortcutCaptureKeyDown / ShortcutCaptureKeyUp: follow the keys of the capture (Esc cancels; a single key is refused)

## PadInput.ahk
Reading of the mouse, the pen and the keyboard (Windows). These functions only read; no globals of its own (StickyHoldIncludeModifiers stays in BrushPad.ahk).

### BUTTONS AND KEYS
- IsLButtonDown
- IsPhysicalLButtonDown
- IsPointerButtonDown
- PadPressKeys: keys (Alt / Ctrl / Shift) and display mode of a press, for PadPressAction
- WaitModifierKeysUp(timeoutMs): waits until Shift / Ctrl / Alt are released (false if still held); called by RecallStickyBrush before the click in Favorites (avoids a multiple selection)
- IsStickyHoldKeyDown: True while a keyboard key is physically down (mouse buttons never count; Alt / Shift / Ctrl / Win only if StickyHoldIncludeModifiers)

### WINDOW UNDER THE POINTER
- IsMouseOverPads
- IsMouseOverStickyTile
- GetPressWindow(hwnd): window a press or a hover acts on: a dot counts as its pad, even where it sticks out of it
- GetDotPadHwnd(hwnd): window of the pad a dot window belongs to (Big, Mini Global, Mini Sticky), otherwise 0
- IsDotWindow(dotGui, hwnd): is hwnd this dot? (false if its window is destroyed)
- IsPadBadgeWindow: badge (number or G) of a Sticky / Global: window of BigStickyBadgeWindows (Big) or MiniPadTags (Mini)
- GetStickyHoverKeyFromControl: Sticky key under a palette control: a color tile, or the brush name written above its tiles
- GetLiveZoneKey: pad this window is the live zone of (Mini or Big), otherwise ""

### THE DOT
- IsPointOnPadDot(key, x, y, &offsetX, &offsetY): is the point on the dot of the pad? also gives its offset from the center (otherwise 0)
- IsPressOnPadDot: same test at the current pointer position
- DotWindowHitTest: WM_NCHITTEST of a dot: it takes the pointer, its shadow leaves it to the window below

### COMMAND STRIP
- IsBigStickyCommandWindow
- IsMiniPadCmdWindow: is this window the command strip of Mini?
- IsCommandStripWindow
- GetCommandStripGui: The Gui of the command strip (Big or Mini) that this window / control belongs to, or ""
- GetCommandStripUnderMouse: The command strip under the mouse; also returns the mouse Y and the strip's top Y.
- GetCommandStripLocalX: Horizontal position of the mouse inside a command strip window

## PadPointer.ahk
What the mouse and the pen do on the pads, from the press to the release. Globals: the gesture in progress (PadGesture, MixGesture, MiniTilePadGesture, StickyTileMove, BigStickyMove), the pending press (StickyTileMouseKey, StickyTilePendingAction, CommandStripAction), PadMsgTick / PadPressTick, MiniPadPreviewTarget, and the settings PadDragSoftStart, PadMix..., MiniTilePadGesture..., MiniPadPreviewDelayMs. The messages are registered (OnMessage) at start by BrushPad.ahk.

### PRESSES AND RELEASES (WINDOWS MESSAGES)
- StickyTileMouseDown: entry point of every press: tile / Mini name / live zone (pads and strip -> PadMouseDown); action decided by PadPressAction; double = second click of a double click
- DropUnreleasedPress: start of every press: a press still waiting for its release (release lost) is dropped, never applied late; removes the canvas guard
- StickyTileMouseDoubleClick: passes the second click to StickyTileMouseDown (double = true), PadPressAction decides
- StickyTileMouseUp
- PadMouseDown: press on a pad, a label or the strip (Big and Mini pads); action decided by PadPressAction (2 passes: keys, then pad), returned
- GetPadColorAtPoint
- PadMouseUp

### PEN WITHOUT WINDOWS MESSAGE
- PadPollClick: Pen safety net. Light 30 ms poll: the idle path is a single GetAsyncKeyState call.
- PadFindPressTarget: Safety net for the pen, without polling: finds the pad window under the pointer at a press
- PadMessageSeen: True if a Windows mouse-down message was processed for the current press.

### PRESS ON A PAD, DRAG OF ITS DOT
- NewPadGesture(key, action, startX, startY, grabX, grabY, color, onPad): returns the object of a press on a pad that waits for its release (global PadGesture, "" when none); same object for PadMouseDown and ActivateMiniTilePadGesture
- IsPadGestureActive: True while a press on a pad waits for its release (click, edit, delete, drag; not the mix gesture). Uses the logical button state too: with a pen the physical state can read "up" during the whole drag
- TrackPadGesture (decision -> PadGesture)
- ClearPadGestureTip
- FinishPadGesture

### DRAG FROM A MINI TILE
- BeginMiniTilePadGesture
- TrackMiniTilePadGesture
- ActivateMiniTilePadGesture
- CancelMiniTilePadGesturePreview: The press ended (or the pad could not be prepared) before the drag took over: the previous pad is restored

### MIX GESTURE
- IsMixGestureActive: is a mix gesture (Shift + drag) running? (one tracking for the Big pads and the Mini pads)
- BeginMixGesture: creates MixGesture, the mix drag in progress ("" when none)
- TrackMixGesture
- FinishMixGesture: Called by PadMouseUp when the button is released.

### MOVE OF THE PALETTES
- NewPaletteMove(originX, originY): returns the object of a palette move (Ctrl + drag), from the pointer and the palette position at the press; globals StickyTileMove (Mini palette) and BigStickyMove (Big block), "" when none
- BeginStickyTileMove
- TrackStickyTileMove
- FinishStickyTileMove
- BeginBigStickyMove
- TrackBigStickyMove
- FinishBigStickyMove

### HOVER
- StickyTileMouseMove
- PadMouseMove
- TrackPadHover
- TrackStickyTileHover

### PREVIEW OF A MINI TILE
- TargetMiniPadPreview(hwnd): the window under the pointer decides the next preview (Mini tile = its pad, else the pads in use), after MiniPadPreviewDelayMs
- ApplyMiniPadPreview: one-shot timer of the preview; waits while the button is down or a recall runs
- EndMiniPadPreview: back to the pads in use at once (pointer or press on a pad)
- ClearMiniPadPreviewTarget: cancels a pending preview

## PadView.ahk

### OSD NOTIFICATIONS
- ShowOSD: temporary message (MyGui), kept above the other windows
- KeepOsdOnTop
- PlaceOSD: above the visible command strip (Mini or Big), otherwise at the top of Rebelle's screen
- HideOSD

### MINI PADS (pads, names, live zones, tags, dot)
- ShowMiniPad: x, y = top left corner of the block (command strip); strip, Global pad, Sticky pad, names, live zones, badges, dot
- ShowMiniPadNames: name capsules above the Global pad and the Sticky pad (same look as Big)
- ShowMiniPadLiveZones / HideMiniPadLiveZones: option Live zone: live zone under the Mini pads (Label-hz shape, live color, just behind the pad)
- ShowBigPadLiveZones: repaints the live zones of the Big pads (BigStickyLiveZones) with their live
- ShowPadLiveZones: repaints the live zones of the displayed mode (Big or Mini)
- ShowPadLiveZone(gui, x, y, w, h, color): drawing of a live zone, shared by Mini and Big (color decided by the caller, GetPadLiveZoneColor)
- HideMiniPadNames
- ShowMiniPadTags: badges in the corner of the Mini pads ("G" on the Global, number on the Sticky), then RegisterMiniPadTags
- ShowMiniPadTag: badge of a Mini pad (G or number) through ShowBadgeWindow, same badge as Big; clickable like a Big label (RegisterMiniPadTags)
- RaiseMiniPadTags / HideMiniPadTag / HideMiniPadTags
- ShowMiniGlobalPad: Mini Global pad, same look as the Big Global square (colors, influence band, dot)
- HideMiniGlobalPad / HideMiniPad
- MoveDotToPad: puts the dot back on the pad from its selected source (no UIA read)
- RaiseMiniPadDot
- GetMiniPadRenderColors: drawing colors of the Mini Sticky pad (rule PadRenderColors)
- UpdateMiniPadColor / FlushMiniPadColor: redraw of the Mini Sticky pad, spaced out during a color drag

### BIG PADS (surfaces, dots, overlays, command strip, hover tip)
- DestroyStickyCmdStrip
- UpdatePadColor: redraws the surface and the dot of a pad (Big, or Mini Sticky pad), and the Mini Global pad
- CreateBigStickyDot / UpdatePadDot: dot of a pad (color, position from water / opacity)
- RaiseBigStickyDots / RaiseBigStickyLabelWindows / RaiseBigStickyPadWindows / RaiseBigStickyLabelGui / RaiseBigStickyOverlays
- RaiseMiniGlobalOverlays: Mini: badges, then the dot of the Global pad, raised above its surface
- GetBigStickyLabelWindow
- ShowCanvasGuard / RaisePadDragGuard / HidePadDragGuard: transparent window over Rebelle, during a pad drag and from the press on a Mini tile (removed before a brush selection)
- ShowPadDragGuard(key): ShowCanvasGuard, only when the pad of this key is shown
- CreateStickyCmdStrip: command strip from cmd-sticky-mini.svg, "" if missing (PNG fallback)
- RefreshStickyCmdStrips: redraws the visible strips after a change of state
- ShowBigStickyCommand: Big command strip, against the first Global
- MiniShownGlobalKey / MiniShownStickyKey: the Global / the Sticky shown by the two Mini pads: the pad of the hovered tile (MiniPadPreviewKey), otherwise LastGlobalKey / LastStickyKey; read by display, position and clicks only. Selection, sync, saving and Rebelle read LastGlobalKey / LastStickyKey
- ShowMiniPadPreview(key): shows the pad of a Mini tile without selecting it ("" = the pads in use); redrawn only when a shown pad changes
- GetPadSurface / GetPadDot: surface / dot of a key (Mini Global pad, Mini Sticky pad, otherwise Big)
- GetMiniPadDot: the dot of the Mini Sticky pad (DotGui) seen as a Big dot
- SyncMiniDotCache: after an update, the color / position cache of the Mini dot follows
- ShowPadHoverTip / PositionPadHoverTip / HidePadHoverTip: tooltip of the command strip (Big or Mini)

### BIG GROUP (entries, layout, labels, tiles, show / hide)
- RefreshBigStickyGroup / RefreshBigStickyGroupCore: Rebelle's screen, place of the group, then entries, layout, labels, pads
- BuildBigStickyEntries: one entry per Global and per Sticky (colors, water / opacity, category, number), grouped by category, then brush (colors: PadRenderColors; grouping: PadCategoryGroups + PadGroupByBrush)
- CalculateBigStickyLayout: Big layout (Horizontal / Vertical); option Live zone: room for a live zone under each pad; positions by BuildBigStickyPositions, placement by PlaceBigGroup (PadLayout.ahk)
- EnsureBigStickyLabelGui
- RemoveObsoleteBigStickyWindows: destroys the pads and dots of the keys that are gone
- UpdateBigStickyLabels: categories, names and (option Live zone) live zones under the Big pads, noted in BigStickyLiveZones
- UpdateBigStickyTiles: Big pads, dots and badges (ShowBadgeWindow, one per key in BigStickyBadgeWindows, registered in PadLabelKeys)
- FinishBigStickyGroup: command strip, background of the labels, order of the windows
- HideBigStickyGroup: hides the whole Big group (never during a pad drag); keeps the canvas guard while a Mini tile is pressed

### MINI PALETTE (tiles, category / name labels, underline, monitor)
- RefreshPads: entry point of every refresh (Big -> RefreshBigStickyGroup; Mini: screen, place, layout, rendering)
- BuildMiniStickyEntries: Mini tiles (Globals, then Stickies), numbers (MiniStickyOrdinals) and signature
- CalculateMiniStickyLayout: reads the sizes (Ui*), the categories (style, width, logo) and the signature, then MiniLayoutPositions and PadPlacePalette (PadLayout.ahk); writes StickyTileX / StickyTileY
- RenderMiniStickyPalette: window of the tiles (rebuilt if the signature changes), logos / capsules, names, underline, then ShowMiniPad
- GetStickyLabelWindow
- HideStickyTileGui / DestroyStickyTileGui
- UpdateStickyUnderline: underline of the marked tile (active Sticky, otherwise selected Global)
- GetStickyTileCategoryStyle / GetStickyTileTransparentColor
- ShowStickyTileHoverTip: tooltip with the full name of the brush (or "Global color")
- GetStickyTileMonitor: work area of the screen that contains the center of a window

### OPTION WINDOWS, UI SCALE, COLOR BANNER
- ShowStickyModesGui / CloseStickyModesGui / RefreshStickyModesGui: "BrushPad UI" window, formerly "Sticky modes" (Mini / Big, layouts, background, scale, opacity axis)
- ShowShortcutsGui / CloseShortcutsGui / RefreshShortcutsGui: "Shortcuts" window of the tray (Rebelle shortcuts: delete, Favorites; user shortcuts with Default, gestures read-only); a field is a framed text, a click starts StartShortcutCapture
- ShowShortcutCapturePrompt(id): the field shows "Press keys... (Esc to cancel)" during the capture
- ShortcutDisplayText(shortcut) / ShortcutKeyDisplayName(key): hotkey syntax → displayed text ("^Backspace" → "Ctrl + Backspace")
- ShortcutsInfoText: text of the gestures (pads, Mini tiles, live zone, pipette in Rebelle)
- GetStickyPickerMonitorArea: screen where the window opens: the one of Rebelle's main window (otherwise its restored place, otherwise the mouse)
- GetRestoredWindowCenter: center of the rectangle a window (even minimized) comes back to
- OnUiScaleChange / ApplyUiScale: changes the scale while running (destroys the windows of the old size, then refreshes); refused during a drag
- ShowXYColorSquare / HideXYColorSquare: translucent banner over Rebelle during a color / opacity change

## ColorUtils.ahk

Pure color helpers ("RRGGBB"), no Windows call, no global of another file; only dependency: SpectralMixHex. Option ColorMixModel: "Spectral" (default) or "Linear".
- NormalizeHexColor: "#RRGGBB" / "0xRRGGBB" / "rrggbb" -> "RRGGBB"; otherwise white (safety net)
- NormalizeStickyBackgroundHex: background of the pads -> "RRGGBB", otherwise white
- BlendColorWithWhite(hexColor, opacity): the color as it comes out at this opacity (0–100), simulated on white
- MixColors(base, added, rate): pours a color into another one, rate 0 (base) .. 1 (added); model Spectral (SpectralMixHex) or Linear
- MixColorsLinear: channel by channel mix (first version, kept to compare)

## SpectralMix.ahk

Realistic (paint-like) mixing, Kubelka-Munk: translation of spectral.js (Ronald van Wijnen, MIT license), left as it is.
- SpectralMixHex(hexA, hexB, t): only entry point; "RRGGBB" of A and B, t = amount of B (0 .. 1); both ends come back exact
- Internal: SpectralColorData / SpectralReflectance (reflectance curve), SpectralKM (K/S), SpectralInGamut / SpectralGamutMap / SpectralClamp3 / SpectralDeltaE (back into the sRGB gamut through OKLCh), SpectralXyzToOklab / SpectralOklabToXyz / SpectralLrgbToOklab, SpectralCbrt / SpectralAtan2 / SpectralDot / SpectralMulMatVec, SpectralUncompand / SpectralCompand / SpectralToBytes (linear sRGB <-> bytes)

## PadModel_tests.ahk

- Tests of the pure files (PadModel.ahk, PadGesture.ahk and PadLayout.ahk; Big and Mini positions): color change per target O / I / R, Edit, mix gesture, click on a zone, copy of a state, dot, water of the pipette. Standalone file, run on its own (double click): shows N/N OK or the list of failures. Never included by BrushPad.ahk.

## Notes
- Globals: keys GLOBAL-n (GlobalKeys, order = number G1, G2...). LastGlobalKey = last Global used, "the Global in use" (never a Sticky: see LastStickyKey). The color exists only in GlobalValues[key].color; water / opacity: GlobalValues[key].water / .opacity.
- Rule: test a Global key with IsGlobalKey(key) (never a literal). Queries by key: GetGlobalColor(key) / GetGlobalValues(key) / IsGlobalSelected(key). `key = LastGlobalKey` is only for "the Global in use" (gestures, sync, Mini Global pad).
- Press on a Global that is not selected (Big gesture or Mini tile): SetLastGlobal(key) + GlobalTileSelected := false, selected on release (SelectGlobalTile in Mini). Alt + click on a Global = pipette. Ctrl + Alt + click = deletion (DeleteGlobalTile).
- Add / delete: AddGlobalTile (selects the new one) / DeleteGlobalTile (the last remaining Global cannot be deleted); RemovePadKeyData shared with the Stickies.
- Badge: "G" + position; states through GetBadgeColors (LabelWindow.ahk) / GetGlobalBadgeState (0 normal E8E8E8, 1 selected 303030, 2 last one not selected, grey a8a8a8; same rule for the last Sticky used, PadBadgeState); drawn by ShowBadgeWindow (img/Badge.svg stretched, 28 x 18 at 100 %), same function in Big and Mini.
- Anodyne brush: SelectGlobalOnAnodyne() sets GlobalTileSelected := true (nothing written into Rebelle) when the brush changes outside the pads, at start, or when a Sticky is left.
- Command strip: UiStripSplitX() (UiScale.ahk, 16.5/34 of UiStripW). GetCommandStripAction(localX, localY): top zone = "globalAdd" (left) / "stickyAdd" (right).
- Mini: Globals = tiles (category "Global", first group, text = position), without logo or category capsule: only the name "Global" above (brushName of the first Global). Click = SelectGlobalTile; drag = ActivateMiniTilePadGesture (isGlobal branch). Underline: active Sticky, otherwise selected Global.
- Mini: the Sticky pad (surface, name, tag) appears only with the first Sticky (HasStickyPads, MiniStickyPadShown); padBlockW in CalculateMiniStickyLayout depends on it.
- Colors of a pad: decided in PadModel.ahk (pure); BrushPad.ahk reads the state (GetPadState), calls PadColorChange, writes (ApplyPadState), then dot, saving, rendering (SetPaletteResultCore).
