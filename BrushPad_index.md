# Index des fonctions (par nom, jamais par numéro de ligne; pour localiser: `grep -n "^Nom"`)


## BrushPad.ahk


### README

### CONFIGURATION

### GLOBAL VARIABLES
- LoadStickyPresets
- LoadStickyAllowedCategories
- CreateDotGui: Initialize color dot
- OnMessage
- OnMessage
- OnMessage
- OnMessage
- InitializeTrayMenu
- Watchdog

### CLICK HANDLING
- NormalizeBrushName
- HandleStickyBrushShortcut
- ReadStickyBrushAndColor: Reads the current brush and Rebelle's HEX color (the context of every Sticky command).
- RunStickyAction: Single entry for every Sticky command (Mini strip, Big strip, Space+b): add / edit / delet
- SaveStickyBrushAction
- HandleStickySpreadClick
- CreateStickyId
- FindStickyIdsForBrush
- StickyInfoMatchesBrushKey
- FindActiveStickyForBrush
- LoadStickyAllowedCategories: ---- Categories that accept a new Sticky -------------------------------------------------
- NormalizeStickyCategory: "AQUARELLE_PAINT_EXPRESS_OIL", "ExpressOil" and "Express Oil" all give "EXPRESSOIL".
- IsStickyCategoryAllowed: True when a new Sticky may be created for this brush (a recognized brush of an allowed cat
- HandleStickyAction
- RefreshStickySync
- IsGlobalKey: =====================================
- GetGlobalOrdinal: Displayed number of a Global = its position in the list (0 if it is not a Global)
- StoreLiveGlobalValues: The live water / opacity (GlobalWater / GlobalOpacity) belong to LastGlobalKey: copy 
- SetLastGlobal: Makes another Global the last one: the live values now are its values
- LoadLiveGlobalValues: The given Global becomes the last one: its stored values become the live values
- CreateGlobalKey: Adds a Global in the last place, starting from the live values of the last Global
- RemovePadKeyData: Per-key data shared by Sticky and Global pads (used by both deletions)
- GetGlobalLiveValues: Live values for the last Global, stored values for the others
- GetGlobalColor
- IsLastGlobal
- IsGlobalSelected: A Global is selected when it is the last one and the Global state is on
- SelectGlobalOnAnodyne: Arriving on an anodyne brush (selected outside the pads, or a sticky just left): the last 
- GetLastGlobalLabel: Letter + position of the last Global ("G1", "G2"...), for the Mini pad tag
- AddGlobalTile: Adds a Global in the last place (its number follows from its position); starts from the dot color of the previous last Global
- DeleteGlobalTile: Deletes a Global: the next ones are renumbered by position. The last remaining Global cann
- LoadOneGlobal
- LoadGlobalPresets: [GlobalList] Count / Last and sections Global1..N. An older file has one [Global] section:
- SaveGlobalPresets
- LoadStickyPresets
- SaveStickyPresets: Presets are written at most once per burst of changes (about 0.8 s after the last one,
- FlushStickyPresets
- IniWriteChanged
- ForgetStickyIniSection
- SaveStickyPresetsNow
- GetStickyCategoryShortText: Short text of the category labels (thumbnails): only the long names are shortened.
- InitializeTrayMenu
- SetSimpleOrMultiMix: Influence mix mode (Shift + drag on a split pad): Simple = two-color mix from the origin (
- UpdateMixModeMenu
- IsBannerEnabled: Banner preview: the translucent bar shown over Rebelle while color/opacity change,
- ToggleBannerPreview
- UpdateBannerPreviewMenu
- SetStickyDisplayMode
- SetStickyLayout
- ShowStickyModesGui
- CloseStickyModesGui
- RefreshStickyModesGui
- GetStickyPickerMonitorArea: Picks the monitor the Sticky picker opens on : the one holding Rebelle's main
- GetRestoredWindowCenter: Center of the rectangle a (possibly minimized) window returns to when restored.
- RecallStickyBrush
- RefreshStickySyncLight

### UIA CACHE FOR BRUSH RECALL
- SafeMapDelete: =====================================
- StickyTileMouseDown
- TrackMiniTilePadGesture
- BeginMiniTilePadGesture
- ActivateMiniTilePadGesture
- CancelMiniTilePadGesturePreview: The press ended (or the pad could not be prepared) before the drag took over: the previous
- StickyTileMouseDoubleClick
- GetStickyHoverKeyFromControl: Sticky key under a palette control: a color tile, or the brush name written above its tile
- StickyTileMouseMove
- IsMiniPadCmdWindow: =====================================
- IsCommandStripWindow
- GetCommandStripGui: The Gui of the command strip (Big or Mini) that this window/control belongs to, or "".
- GetCommandStripUnderMouse: The command strip under the mouse; also returns the mouse Y and the strip's top Y.
- GetCommandStripLocalX: Horizontal position of the mouse inside a command strip window
- ShowStickyTileHoverTip
- TrackStickyTileHover
- StickyTileMouseUp
- SelectGlobalTile: A Global tile is clicked: it becomes the last Global and is selected (its color goes into 
- SelectGlobalSticky
- EditStickyTileColor
- UpdateSelectedStickyFromCurrent
- BeginStickyTileMove
- TrackStickyTileMove
- FinishStickyTileMove
- DeleteStickyPadLocal: Ctrl + Alt + click: removes the pad locally. Deleting the last pad of a brush leaves that 
- CleanStickyFavorites: Deletes, in one batch, the brushes of Favorites > Sticky that no Sticky pad uses anymore.
- CleanStickyFavoritesCore
- ResetStickyOrphanCount
- WaitForStickyFavoriteRemoval: Confirms removal with repeated fresh searches of Favorites > Sticky.
- WaitForRebelleConfirmation
- DeleteStickyTile
- GetStickyTileMonitor
- GetBadgeColors: Badge look: 0 = not selected: dark number on a light background; 1 = selected (active stic
- GetGlobalBadgeState: State of a Global badge: selected, last one (not selected), or other
- SetBigStickyOrdinalStyle
- GetStickyBackground: ---- Big Sticky background --------------------------------------------------------
- SetStickyBackground
- OnStickyBackgroundHexChange
- OnUiScaleChange: ---- UI scale ----------------------------------------------------------------------
- ApplyUiScale: Changes the scale of the Sticky interface while the script runs: every window built at the
- DestroyStickyCmdStrip
- UpdateBigStickyColor
- CreateBigStickyDot
- UpdateBigStickyDot
- RaiseBigStickyDots
- GetBigStickyLabelWindow
- RaiseBigStickyLabelWindows
- RaiseBigStickyPadWindows
- RaiseBigStickyLabelGui
- RaiseBigStickyOverlays
- RaiseMiniGlobalOverlays: Mini: a press on the Global pad brings its surface above its dot and the square tags (same
- ShowBigStickyDragGuard
- RaiseBigStickyDragGuard
- HideBigStickyDragGuard
- CreateStickyCmdStrip: The command strip drawn from cmd-sticky-mini.svg (layered window with alpha), or "" when t
- GetStickyCmdAltZones: Edit and Delete available for a selected Global or Sticky (the last Global cannot be deleted).
- RefreshStickyCmdStrips: Redraws the visible command strips after a state change.
- ShowBigStickyCommand
- IsMouseOverBigSticky
- IsBigStickyCommandWindow
- IsBigStickyOrdinalLabel: The number (or G) label of a Sticky / Global: a Big label control, or a Mini square.
- IsPressOnBigStickyDot
- BigStickyMouseDown
- BigStickyFindPressTarget: Safety net for the pen, without polling: triggered by the
- BigStickyMessageSeen: True if a Windows mouse-down message was processed for the current press.
- IsPhysicalLButtonDown
- BigStickyPollClick: Pen safety net. Light 30 ms poll: the idle path is a single GetAsyncKeyState call.
- BigStickyMouseUp
- TrackBigStickyGesture
- ClearBigStickyGestureTip
- FinishBigStickyGesture
- GetBigInfluenceEnds: =====================================================================
- GetStickyPaletteColorAt: Color of a zone of a Sticky / Global pad at x (percent of the width). Also notes the zone 
- GetStickyPaletteDotColor
- IsStickyPaletteDotColor
- RememberStickyPaletteDotColor
- GetBigPadSurface: Pad surface / dot of a key: the Mini Global pad when Mini mode is on and the key is Global
- IsMiniStickyPadKey: True for the Sticky bound to the Mini Sticky pad (the Mini pad is served by the Big gestur
- GetMiniPadDot: The Mini Sticky pad dot is the single DotGui window; this object lets the Big gestures dri
- SyncMiniDotCache: After a Big dot update: the Mini dot's color cache and position follow what was painted.
- RegisterMiniPadSurface: Clicks on the Mini Sticky pad go to the Big gestures, like the Mini Global pad (key = the 
- GetBigPadDot
- GetBigStickyColorAtPoint
- SelectStickyPaletteColor
- IsBigStickyInfluenceTarget
- IsBigInfluenceActive: ---- Influence gesture: one tracking for the Big pads and the Mini pad -------------------
- BeginInfluence
- TrackInfluence
- ComputeInfluenceMix: Mix of an influence drag, chosen by the Mix mode option (tray menu).
- ComputeSimpleMix: Simple: two-color mix, always computed from the origin (the current behavior).
- ComputeMultiMix: Multi: the mix starts from the current mix (never reset to the origin) and moves toward th
- FinishInfluence: Called by BigStickyMouseUp when the button is released.
- CommitBigStickyInfluence: The mix is applied at release; Edit promotes the Sticky dot's base color.
- GetBigStickyCommandAction
- RunBigStickyCommand
- BeginBigStickyMove
- TrackBigStickyMove
- FinishBigStickyMove
- BigStickyMouseMove
- ShowBigStickyHoverTip
- PositionBigStickyHoverTip: Anchored to the command strip it describes (Big or Mini), on its left when there is room.
- HideBigStickyHoverTip
- TrackBigStickyHover
- RefreshBigStickyGroup
- RefreshBigStickyGroupCore
- BuildBigStickyEntries
- CalculateBigStickyLayout
- EnsureBigStickyLabelGui
- RemoveObsoleteBigStickyWindows
- UpdateBigStickyLabels
- UpdateBigStickyTiles
- FinishBigStickyGroup
- HideBigStickyGroup
- RefreshStickyTileRow
- BuildMiniStickyEntries
- CalculateMiniStickyLayout
- RenderMiniStickyPalette
- GetStickyLabelWindow
- BuildMiniStickyClusters
- HideStickyTileGui
- DestroyStickyTileGui
- UpdateStickyUnderline
- GetStickyTileCategoryStyle
- GetStickyTileTransparentColor
- CacheCurrentBrush
- ExitStickyAfterBrushCategoryClick

### WATCHDOG
- Watchdog: =====================================
- IsLButtonDown
- IsBigStickyGestureActive: True while a Big pad is being dragged. Uses the logical button state too: with a pen the p
- IsPointerButtonDown
- StartColorDragTracking
- TrackColorDrag
- FinishColorDragTracking
- GetStickyModeKey: A brush is in Sticky mode only while its Sticky tile is explicitly selected.
- SetMiniPadSource
- GetMiniPadValues
- UpdateBigStickyColorFromHex
- SetStickyPaletteResult
- SetGlobalPaletteResult
- TargetsOrigin: Applies the same origin/result/influence transitions to Global and Sticky palettes.
- SetPadOriginColor: New origin color of a pad: Sticky color, or Global color (GlobalValues[key].color for a Global).
- SetPaletteResultCore: A color change made in Rebelle (color panel, Alt + click on the canvas, HEX field) lands h
- SetGlobalSpreadColor
- InvalidateGlobalColorSample
- MirrorGlobalColorFromLive
- FindStickyIdentityByFavoriteName: Maps the name of the selected Favorites item back to the brush identity stored with its St
- ShowXYColorSquare
- HideXYColorSquare

### COLOR DOT RENDERING & SYNC
- SyncDotColor: =====================================
- GetStickySourceColor: ---- Pipette -----------------------------------------------------------------------------
- GetStickyPadValues
- SetPadValues: Writes water / opacity into a pad's stored values and moves its dot (the drag and the pipe
- StartPipette
- PipetteToSelected
- ClearLeftSticky: The memory of the sticky just left is dropped by every deliberate action (recall, new stic
- ForgetLeftSticky
- TryReturnToLeftSticky: Back on the brush of the sticky we left (its Favorites copy), e.g. with B after another to
- StickyHoldLog: Debug aid: with StickyHoldDebug := true an OSD tells what the hold logic does.
- LeaveActiveSticky: Leaves the active sticky (the brush really changed): back to the Global color, as before.
- IsStickyHoldKeyDown: True while a keyboard key is physically down (mouse buttons never count; Alt / Shift / Ctr

### HELPERS & CALCULATIONS
- GetDotPosFromValues: =====================================
- IsMouseOverStickyTile
- ShowMiniPad: x, y = top-left of the pad block (the command strip); the square starts one strip width to
- MiniGlobalPadGap
- HasStickyPads: Name of the Sticky bound to the Mini Sticky pad. A key that is not a Sticky keeps the last
- MiniStickyPadEmpty
- GetMiniStickyPadName
- ShowMiniPadNames: Name capsules above the Global pad and the Sticky pad (same look as the Big names).
- HideMiniPadNames
- ShowMiniPadTags: Square tags in the corner of the Mini pads, same look as the Big number square: "G" on the
- RegisterMiniPadTags: The "G" and number squares are served by the Big gestures like the Big labels: click = sel
- ShowMiniPadTag: Square window (clickable like a Big label, see RegisterMiniPadTags). Repainted only when i
- RaiseMiniPadTags
- HideMiniPadTag
- HideMiniPadTags
- ShowMiniGlobalPad: Mini Global pad: same look as the Big Global square (split colors, influence band, dot),
- HideMiniGlobalPad
- HideMiniPad
- MoveDotToPad: Puts the dot back on the pad from its selected source (no UIA read).
- RaiseMiniPadDot
- GetMiniPadRenderColors: Re-renders the pad when the brush color changes. Renders are spaced out (a color drag
- UpdateMiniPadColor
- FlushMiniPadColor

### OSD NOTIFICATIONS
- ShowOSD: =====================================
- KeepOsdOnTop
- PlaceOSD
- HideOSD

## UiScale.ahk

- UiLoadScale: Same file as StickyPresetsFile in the main script (that variable does not exist yet
- UiClampScale: Any text or number -> an integer between UiScaleMin and UiScaleMax (100 if not a number).
- UiSetScale: Applies a new scale while the script runs (the caller rebuilds the windows afterwards).
- UiScaleChoices: Entries of the "UI Scale" list. The current value is added when it is not one of the prese
- UiS: Base value (pixels at 100 %) -> pixels at the current scale. A positive base never
- UiPadSize: ---- Pads (Big squares and Mini pad) ----------------------------------------------
- UiStripW: ---- Command strip (add / edit / delete / spread), left of the pad ------------------
- UiStripH
- UiStripZoneEnd: Bottom edge of the Add / Edit / Delete zones (Spread takes the rest): 31, 62, 91 of 102.
- UiStripSplitX: Left edge of the Sticky half of the top zone (+): left of it = add a Global, right of it =
- UiStripCenterY: Vertical center of each command zone, used to anchor its tooltip: 15, 46, 76, 96 of 102.
- UiBigGap: ---- Big layout ---------------------------------------------------------------------
- UiBigLabelH
- UiBigNameH
- UiBigBlockW: Smallest footprint kept on screen: strip + category bar + Global square, and Global square
- UiBigBlockH
- UiFont: ---- Fonts ---------------------------------------------------------------------------
- UiMini: ---- Mini palette (small tiles, names, titles) --------------------------------------
- UiDotDiameter: ---- Dot (see DotWindow.ahk) ----------------------------------------------------------
- UiDotTintWidth: Width of the pure-color band; the applied-color zone takes the rest of the inside.

## PadRender.ahk

- PadZoneAt: Zone of a Sticky pad at a horizontal position (percent of the pad width): "origin", "resul
- EnsurePadGdipStarted
- ShutdownPadGdip
- GetDropLevelSvgData
- GetSvgPathTransforms
- ParseSvgMatrix
- TransformSvgPoint
- CreateDropLevelSvgPath
- GetDropLevelSvgPaths
- GetPadShapeData: Reads and parses the shape once. Throws an Error with a readable message when the file is
- PadShadowMargin: Pixels of shadow on each side of a shape of this size (0 = no room in the SVG).
- CreatePadShapePath: The shape as a GDI+ path whose bounding square is (left, top, side x side).
- CreateCapsulePath: A capsule (label) shape stretched to w x h: the scale comes from the SHORT side (the heigh
- GetPadShapeAxis: Axis of the 1 px outline (the shape inset by half a pixel), cached by pad size, in pad coo
- GetPadShadowBuffer: The shadow layer of a pad: a (size + 2 * margin) square, premultiplied 32-bit pixels, buil
- BuildPadShadow
- GetIconData: Reads a logo once: {paths: [{ops, color}], minX, minY, width, height} (the box of all its 
- SvgFillColor: "RRGGBB" fill color of a <path> (style fill:rgb(...) or fill:#rrggbb, or a fill="#rrggbb" 
- CreateOpsPath: A GDI+ path (even-odd) from parsed path operations: x' = tx + x * scale, y' = ty + y * sca
- EnsurePadGdipStatus
- PadColorWithAlpha
- FillDropLevelSvg
- RenderPadSurfaceGdip
- CreateBigStickySurface: ---- Big / Mini pad surface: lifecycle ---------------------------------------------------
- DestroyBigStickySurface
- RenderBigStickySurface
- RenderXYPadSurface
- PushXYPadSurface
- GetCmdStripSvgData: Reads and parses the SVG once. Throws an Error with a readable message when the file is
- GetSvgAttr
- GetSvgNumber
- ParseSvgPathOps: Path data (absolute M L H V C Z) -> list of ops with explicit start points:
- CreateCmdStripSurface: Layered window + 32-bit alpha bitmap of w x h pixels, hidden. Same recipe as the pads;
- ComposeCmdStripSurface: altZones: 4 booleans (add, edit, delete, spread), true = that zone shows the alternative s
- RenderCmdStripBits: Renders one parsed strip SVG into a w x h block of 32-bit premultiplied-alpha pixels.
- FillCmdStripPath
- PushCmdStripSurface: Shows the rendered strip at surface.x / surface.y (also used to move it).

## RebelleHost.ahk

- EnsureBrushInFavorites: Makes sure the brush is in Favorites (group 'Sticky').
- GetFavoritesBox
- FindFavoriteGroupHeader
- ToggleFavoriteGroup
- GetFavoriteGroupBrushNames
- FindFavoriteGroupBrushItemInList: Searches only the current Sticky list and returns fresh ListItem elements.
- FindStickyFavoriteBrushItem: Reuses the Sticky header when valid, but always reads the list items fresh.
- SelectFavoriteBrushByOpeningGroup: Opens Sticky if needed, then selects the brush.
- IsFavoriteTabSelected
- EnsureFavoriteTabSelected
- GetFavoriteTabElements
- IsFavoriteStickyHeaderValid
- GetFavoriteGroupOpenStateByHeight
- EnsureFavoriteStickyGroupOpen: Opens Favorites > Sticky before a deletion selection.
- UiaHasAncestorId: True when el, or one of its ancestors, has this AutomationId.
- CanSendBrushDelete: Last check before Ctrl+Backspace, which deletes what is selected in the list that has the 
- IsRebelleDeleteConfirmation
- ClearStickyUiaCache: Sticky stored in Favorites : select the copy there (full name, group 'Sticky').
- InvalidateStickyItemsAfterFavoriteRemoval
- IsStickyItemValid
- GetStickyItemFromCache
- TrySelectStickyBrushFromCache
- SelectStickyBrush
- GetCachedElement
- GetCachedBrushItem
- IsTextFieldFocused
- SelectBrush
- SelectBrushOnce
- GetBrushGroupName

### PANEL INTERACTION REFRESH
- PanelInteractionRefresh: =====================================
- IsPointInPaintModesPanel
- GetColorDragTarget

### UIA STATE REFRESH
- RefreshUiAState: =====================================

### CURRENT TOOL DETECTION
- GetCurrentToolId: =====================================
- GetSelectedListItemName: Name of the selected ListItem inside a brush list panel ("" if none). Visible rows first,
- FindBrushListItem: Exact (never substring) lookup of a ListItem by brush name inside a panel.
- GetBrushListPanel: Full name of the brush currently selected, read from the lists only (never from the Proper
- FindBrushListPanelCached: Same result as FindBrushCategoryPanel, for the periodic brush read only. A found panel is 
- GetCurrentBrushInfo
- CaptureStickyBrushValues
- SetPropsElementsForCategory
- ApplyGlobalColor

### WATER / OPACITY SPINBOXES
- EnsurePropsElements: =====================================
- PropsElementsMissing: Both fields are needed, except for a tool known to have no Water field: its opacity field
- ApplyStickyColor
- ApplyReturnGlobalColor
- WriteBrushValues: Returns true when every value that could be written was written. With silent := true a
- ReadHexColorFast
- TryReadCurrentHex
- ReadOpacity
- ReadBrushOpacityFresh: Opacity of the brush currently selected, read on the brush itself (never the cached value)
- ReadWater
- EnsureHexElement
- GetRebelleWindowSig
- FindRebelleElement
- GetMainNavWindowHwnd
- GetNavWindowHwnd
- IsUiaElementAlive
- WaitUiaElementSettled
- IsBrushSelected
- WaitBrushSelected
- PerformUiaActionWithoutMouse
- GetStickyPickerCategoryLabel
- ActivateFavoriteBrushCategory
- EnsureBrushCategoryVisible
- GetBrushCategoryPanelId
- TrySwitchCategoryByShortcut
- FindBrushCategoryPanel
- GetBrushCategoryButtonId
- SelectFavoriteGroup
- WaitForNewFavorite
- SelectFavoriteBrush
- GetFavoriteGroupBrushItem
- FavoritesHasBrush
- FavoritesNewName
- EnsureFavoriteGroupOpen: Opens Sticky only when its list has no visible height.
- SelectStickyBrushItem
- SelectBrushItem
- GetFullBrushName
- ResolveSelectedBrushName
- NoteToolWaterScan: Learns which brush categories have no Water field. A category is marked "no water" only
- CategoryHasNoWater
- CurrentToolHasNoWater
- GetPropsToolId

## DotWindow.ahk

- ApplyDotMetrics
- ApplyDotMetrics: Sizes of the dot at the current UI scale (UiScale.ahk). Also called when the scale changes
- DotShapeSize: Size of the dot shape (outer edge of the outline).
- BuildDotWindow: The one dot used by Big and Mini: a rounded shape with a 1 px outline and a shadow, a narr
- DotHexColor
- PaintDotWindow: Draws (or redraws) the dot into its window. Nothing is kept: the system holds the picture 
- DotHalf: Half of the dot WINDOW (dot + shadow room): its center sits on the pad position. The dot i
- CreateDotGui
- DotGuiWindowExists

## LabelWindow.ahk

- CreateLabelWindow: A hidden, empty label window (layered, never activated). Everything is drawn by ShowLabelW
- DestroyLabelWindow
- GetStickyCategoryInitial: First letter of a category, shown in its vertical bar until the icons are there.
- MeasureStickyCategoryLabelWidth: Width of a category label (bold 9 pt Segoe UI at the current UI scale, plus the two rounde
- ShowLabelWindow: Draws the label (only if something changed) and puts it at x, y on the screen.
- PaintLabelWindow: Draws a label into its window. Nothing is kept: the system holds the picture of a layered 
- GetCategoryLogoFile: The logo file of a category, or "" if there is none.
- GetLogoGeometry: Size of the logo: every logo has the same height (the height of its drawing, whatever its 
- ShowLogoWindow: Draws the logo (and its shadow) into the label window and puts it in the cell (x, y, cellW
- PaintLogoWindow: Nothing is kept: the system holds the picture of a layered window.

## Notes
- Globals: clés GLOBAL-n (GlobalKeys, ordre = numéro G1, G2...). LastGlobalKey = dernier Global sélectionné; StickyGlobalTileKey = alias de LastGlobalKey ("le Global en cours"). La couleur n'existe que dans GlobalValues[key].color (plus de variable GlobalColor); Water/Opacity = valeurs live de LastGlobalKey (GlobalWater/GlobalOpacity), stockées par StoreLiveGlobalValues.
- Règle: tester une clé Global avec IsGlobalKey(key) (jamais un littéral). Requêtes par clé: GetGlobalColor(key) / GetGlobalLiveValues(key) / IsGlobalSelected(key). `key = StickyGlobalTileKey` ne reste que pour "le Global en cours" (gestes, sync, pad Global Mini).
- Appui sur un Global non sélectionné (geste Big ou tuile Mini): SetLastGlobal(key) + GlobalTileSelected := false, sélection au relâchement (SelectGlobalTile en Mini). Alt+clic sur Global = clic. Ctrl+Alt+clic = suppression (DeleteGlobalTile).
- Ajout/suppression: AddGlobalTile (sélectionne le nouveau) / DeleteGlobalTile (dernier Global non supprimable); RemovePadKeyData partagé avec les stickys.
- Badge: "G"+position; états via GetBadgeColors / GetGlobalBadgeState (0 normal, 1 sélectionné 303030, 2 dernier non sélectionné gris 6A6A6A), même code Big et Mini.
- Anodine: SelectGlobalOnAnodyne() met GlobalTileSelected := true (sans écrire dans Rebelle) quand la brush change hors pads, au démarrage, ou à la sortie d'un sticky.
- Bandeau: UiStripSplitX() (UiScale.ahk, 16.5/34 de UiStripW). GetBigStickyCommandAction(localX, localY): zone du haut = "globalAdd" (gauche) / "stickyAdd" (droite).
- Mini: Globals = tuiles (catégorie "Global", 1er groupe, texte = position), sans logo ni capsule de catégorie: seul le nom "Global" au-dessus (brushName du 1er Global). Clic = SelectGlobalTile; glisser = ActivateMiniTilePadGesture (branche isGlobal). Soulignement: sticky actif, sinon Global sélectionné.
- Mini: le pad Sticky (surface, nom, tag) n'apparaît qu'au premier sticky (HasStickyPads, MiniStickyPadShown); padBlockW dans CalculateMiniStickyLayout en dépend.
- Plan terminé (étapes 1 à 5 + Mini).