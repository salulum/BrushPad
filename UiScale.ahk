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

; Bottom edge of the Add / Edit / Delete zones (Spread takes the rest): 31, 62, 91 of 102.
UiStripZoneEnd(index)
{
    static baseEnds := [31, 62, 91]

    return Round(UiStripH() * baseEnds[index] / 102)
}

; Vertical center of each command zone, used to anchor its tooltip: 15, 46, 76, 96 of 102.
UiStripCenterY(action)
{
    static baseCenters := Map("stickyAdd", 15, "stickyEdit", 46, "stickyDelete", 76, "stickySpread", 96)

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

UiBigNameH()
{
    return UiS(18)
}

; Smallest footprint kept on screen: strip + Global square, and Global square + its label.
UiBigBlockW()
{
    return UiStripW() + UiPadSize()
}

UiBigBlockH()
{
    return UiPadSize() + UiBigLabelH()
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
