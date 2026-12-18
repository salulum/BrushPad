; =====================================================================
; UiScale.ahk  -  one place for the size of the Sticky interface
; Included by the main script (#Include), BEFORE PadRender.ahk and DotWindow.ahk.
; Do not run it on its own.
;
; Every size below is written for 100 %. UiS() applies the current scale to a base
; value in pixels. Derived sizes (strip, zones...) are computed from the pad size so
; that the proportions stay exact at any scale.
;
; The scale is read once, when the script starts, from the settings file:
;   [StickyDisplay]
;   Scale=150
; (a percentage between 50 and 300; 100 or a missing/invalid value = normal size).
; At 100 every function returns exactly the value that used to be a literal in the main
; script. Changing the value needs a restart of the script for now.
; =====================================================================

global UiScaleMin := 50
global UiScaleMax := 300
global UiScalePercent := UiLoadScale()

; Same file as StickyPresetsFile in the main script (that variable does not exist yet
; when this file is included, so the path is repeated here).
UiLoadScale()
{
    return UiClampScale(IniRead(A_ScriptDir . "\StickyBrushPresets.ini", "StickyDisplay", "Scale", "100"))
}

; Any text or number -> an integer between UiScaleMin and UiScaleMax (100 if not a number).
UiClampScale(value)
{
    global UiScaleMin, UiScaleMax

    value := Trim(value, " `t%")
    if (!IsNumber(value))
        return 100
    return Max(UiScaleMin, Min(UiScaleMax, Round(value)))
}

; Applies a new scale while the script runs (the caller rebuilds the windows afterwards).
UiSetScale(percent)
{
    global UiScalePercent

    UiScalePercent := UiClampScale(percent)
}

; Entries of the "UI Scale" list. The current value is added when it is not one of the presets
; (for example Scale=130 typed in the settings file).
UiScaleChoices()
{
    global UiScalePercent
    static presets := [50, 75, 100, 125, 150, 175, 200, 250, 300]

    handled := false
    for value in presets {
        if (value = UiScalePercent)
            handled := true
    }
    choices := []
    for value in presets {
        if (!handled && UiScalePercent < value) {
            choices.Push(UiScalePercent . " %")
            handled := true
        }
        choices.Push(value . " %")
    }
    if (!handled)
        choices.Push(UiScalePercent . " %")
    return choices
}

; Base value (pixels at 100 %) -> pixels at the current scale. A positive base never
; gives less than 1 px.
UiS(base)
{
    global UiScalePercent

    if (base <= 0)
        return base
    return Max(1, Round(base * UiScalePercent / 100))
}

; ---- Pads (Big squares and Mini pad) ----------------------------------------------
UiPadSize()
{
    return UiS(100)
}

; ---- Command strip (add / edit / delete / spread), left of the pad ------------------
; The strip is 34 x 102 at 100 %: its height is the pad plus its 1 px borders, its
; width is a third of its height (the 34:102 viewBox of cmd-sticky-mini.svg).
UiStripW()
{
    return Max(1, Round(UiStripH() / 3))
}

UiStripH()
{
    return UiPadSize() + 2
}

; Gap between the command strip and the Global pad: same as the gap between two pads.
UiStripGap()
{
    return UiBigGap()
}

; Bottom edge of the Add / Edit / Delete zones (Spread takes the rest): 33, 66, 91 of 102.
UiStripZoneEnd(index, height := 0)
{
    static baseEnds := [33, 66, 91]

    if (!height)
        height := UiStripH()
    return Round(height * baseEnds[index] / 102)
}

; Left edge of the Sticky half of the top zone (+): left of it = add a Global, right of it = add a Sticky
; (16.5 of the 34 px of the strip at 100 %, scaled like the zones).
UiStripSplitX(width := 0)
{
    if (!width)
        width := UiStripW()
    return Round(width * 17 / 34)
}

; Vertical center of each command zone, used to anchor its tooltip: 15, 46, 76, 96 of 102.
UiStripCenterY(action)
{
    static baseCenters := Map("globalAdd", 15, "stickyAdd", 15, "stickyEdit", 46, "stickyDelete", 76, "stickySpread", 96)

    return Round(UiStripH() * baseCenters[action] / 102)
}

; ---- Big layout ---------------------------------------------------------------------
UiBigGap()
{
    return UiS(8)
}

UiBigLabelH()
{
    return UiS(18)
}

; Height of the live zone under a pad (same shape and size as a name label: Label-hz.svg at 100 x 20).
UiLiveZoneH()
{
    return UiS(20)
}

UiBigNameH()
{
    return UiS(20)      ; Label-hz.svg at 100 x 20
}

; Smallest footprint kept on screen: strip + category bar + Global square, and Global square + its label.
UiBigBlockW()
{
    return UiStripW() + UiStripGap() + UiBigLabelH() + UiPadSize()
}

UiBigBlockH()
{
    return UiPadSize() + UiBigLabelH()
}

; ---- Fonts ---------------------------------------------------------------------------
; Point size at the current scale, as a whole number of points (never below 6).
UiFont(points)
{
    global UiScalePercent

    return Max(6, Round(points * UiScalePercent / 100))
}

; ---- Mini palette (small tiles, names, titles) --------------------------------------
; One object per scale (rebuilt only when the scale changes).
UiMini()
{
    global UiScalePercent
    static cachedScale := 0, cached := ""

    if (cachedScale != UiScalePercent) {
        tile := UiS(22)
        stepX := UiS(24)
        clusterH := UiS(68)
        cached := {tile: tile, stepX: stepX, gap: stepX - tile, stepY: UiS(26), nameMinW: UiS(56)
            , labelGap: UiS(4), groupGap: UiS(6), clusterGap: UiS(4), clusterH: clusterH
            , rowStep: clusterH + UiS(6), nameY: UiS(26), nameH: UiS(20), titleH: UiS(20)
            , titleGap: UiS(2), categorySpacing: UiS(10), vClusterGap: UiS(6), colMin: UiS(30)
            , padGap: UiS(6), underlineH: UiS(3), tileBelow: UiS(6), globalRaise: UiS(3)}
        cachedScale := UiScalePercent
    }
    return cached
}

; ---- Dot (see DotWindow.ahk) ----------------------------------------------------------
; Total size including the white border; the 1 px frames are hairlines and never scale.
UiDotDiameter()
{
    return UiS(21)
}

; Width of the pure-color band; the applied-color zone takes the rest of the inside.
UiDotTintWidth()
{
    return UiS(5)
}
