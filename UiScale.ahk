; =====================================================================
; UiScale.ahk  -  one place for the size of the Sticky interface
; Included by the main script (#Include), BEFORE PadRender.ahk and DotWindow.ahk.
; Do not run it on its own.
;
; Every size below is written for 100 %. UiS() applies the current scale to a base
; value in pixels. Derived sizes (strip, zones...) are computed from the pad size so
; that the proportions stay exact at any scale.
;
; Step 1: the scale is fixed at 100, so every function returns exactly the value that
; used to be written as a literal in the main script.
; =====================================================================

global UiScalePercent := 100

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
; width is 34 % of the pad.
UiStripW()
{
    return Max(1, Round(UiPadSize() * 34 / 100))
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
