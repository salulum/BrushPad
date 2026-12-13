; =====================================================================
; ColorUtils.ahk  -  pure color helpers of the Sticky interface
; Included by the main script (#Include), after SpectralMix.ahk. Do not run it on its own.
; Colors are "RRGGBB" strings. No Windows call, no GUI, no UIA: text and numbers in, text and
; numbers out, so this file can be translated as it is when the script is ported.
; Dependencies: SpectralMixHex (SpectralMix.ahk, left untouched: MIT-licensed code) and one
; global of the main script, PureColor (fallback of NormalizeStickyHexColor).
; =====================================================================

global InfluenceMixModel := "Spectral"  ; "Spectral" = paint-like mix (SpectralMix.ahk); "Linear" = plain blend, to compare

; ---- Hex normalization ------------------------------------------------------------------
; Any "#RRGGBB" / "0xRRGGBB" / "rrggbb" -> "RRGGBB"; anything else falls back to PureColor, then white.
; TODO (port): the PureColor fallback is the only dependency on the main script. Make it a parameter
;   (fallback := "FFFFFF", passed by the caller) so that this file becomes fully pure.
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

; ---- Pad background ---------------------------------------------------------------------
NormalizeStickyBackgroundHex(value)
{
    value := StrUpper(Trim(String(value)))
    value := RegExReplace(value, "^(#|0X)")
    return RegExMatch(value, "^[0-9A-F]{6}$") ? value : "FFFFFF"
}

; ---- Opacity ----------------------------------------------------------------------------
; The color as it comes out at this opacity (0-100), simulated on white.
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

; ---- Influence mix ----------------------------------------------------------------------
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
