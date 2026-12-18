#Requires AutoHotkey v2.0
#SingleInstance Force
; PadModel_tests.ahk - tests of the pure core (PadColorChange, PadTargetsOrigin, PadEditOrigin, ComputeMultiMix, PadInfluenceMix, PadClickZone, PadCanvasTouch, PadTakeLive, PadStateCopy, PadAcceptsDot, PadDotColor, PadPipetteWater, PadIsHexColor, PadSavedState, PadSavedPercent, PadRebellePercent). Run on its own.
; Rules: cible de la couleur (O / I / R). Mode Multi seul. Voir la table convenue.

global PureColor := "FFFFFF"
#Include SpectralMix.ahk
#Include ColorUtils.ahk
#Include PadModel.ahk
#Include PadGesture.ahk
#Include PadLayout.ahk

cOrg := "FF0000", cMix := "00FF00", cInf := "0000FF", cNew := "FFFF00"
total := 0
failed := []

S(origin, result, influence, zone) => {origin: origin, result: result, influence: influence, zone: zone}

; Compare only the fields named in expected.
Check(name, actual, expected)
{
    global total, failed
    total++
    for key, want in expected.OwnProps() {
        got := actual.%key%
        if (got !== want) {
            failed.Push(name ": " key " attendu '" want "', obtenu '" got "'")
            return
        }
    }
}

CheckVal(name, got, want)
{
    global total, failed
    total++
    if (got !== want)
        failed.Push(name ": attendu '" want "', obtenu '" got "'")
}

; ---- Cible O (zone origine, ou resultat sans mix) ----------------------------------------
Check("01 Cible O, avec mix: R reste"
    , PadColorChange(S(cOrg, cMix, cInf, "origin"), cNew, true)
    , {origin: cNew, result: cMix, influence: cInf})
Check("03 Cible O, sans mix (R vide): R suit O"
    , PadColorChange(S(cOrg, "", cInf, "origin"), cNew, true)
    , {origin: cNew, result: cNew, influence: cInf})
Check("04 Zone R sans mix (R = O): R suit O"
    , PadColorChange(S(cOrg, cOrg, cInf, "result"), cNew, true)
    , {origin: cNew, result: cNew, influence: cInf})
Check("04c Zone R avec mix: R change, O et I restent"
    , PadColorChange(S(cOrg, cMix, cInf, "result"), cNew, true)
    , {origin: cOrg, result: cNew, influence: cInf})
Check("04d Zone R avec mix, R recoit la couleur de O: R = O, I reste"
    , PadColorChange(S(cOrg, cMix, cInf, "result"), cOrg, true)
    , {origin: cOrg, result: cOrg, influence: cInf})

; ---- Cible I (pad a 3 couleurs) ----------------------------------------------------------
Check("06 Cible I: R reste, I change"
    , PadColorChange(S(cOrg, cMix, cInf, "influence"), cNew, true)
    , {origin: cOrg, result: cMix, influence: cNew})
Check("07 Cible I, R vide: R = O"
    , PadColorChange(S(cOrg, "", cInf, "influence"), cNew, true)
    , {origin: cOrg, result: cOrg, influence: cNew})
Check("09 I recoit la couleur de O: R et I conserves (I = O)"
    , PadColorChange(S(cOrg, cMix, cInf, "influence"), cOrg, true)
    , {origin: cOrg, result: cMix, influence: cOrg})

; ---- Cible R (Maj + glisse: replaceInfluence = false) ------------------------------------
Check("11 Cible R: seul R change"
    , PadColorChange(S(cOrg, cMix, cInf, "influence"), cNew, false)
    , {origin: cOrg, result: cNew, influence: cInf})
Check("12 R recoit la couleur de O: R = O, I conserve"
    , PadColorChange(S(cOrg, cMix, cInf, "influence"), cOrg, false)
    , {origin: cOrg, result: cOrg, influence: cInf})

; ---- Pad sans influence ------------------------------------------------------------------
Check("14 Pad sans influence: I prend la couleur, R = O"
    , PadColorChange(S(cOrg, "", "", "origin"), cNew, true)
    , {origin: cOrg, result: cOrg, influence: cNew, zone: "influence"})
Check("15 Pad sans influence recoit O: R vide"
    , PadColorChange(S(cOrg, "", "", "origin"), cOrg, true)
    , {origin: cOrg, result: "", influence: ""})
Check("16 Maj + glisse sur pad sans influence: R prend la couleur"
    , PadColorChange(S(cOrg, "", "", "origin"), cNew, false)
    , {origin: cOrg, result: cNew, influence: ""})
Check("17 Normalisation: origine '#ff0000' = couleur 'FF0000'"
    , PadColorChange(S("#ff0000", "", "", "origin"), "FF0000", true)
    , {result: ""})

; ---- PadTargetsOrigin --------------------------------------------------------------------
CheckVal("18 zone origine", PadTargetsOrigin("origin", cMix, cOrg), true)
CheckVal("19 zone resultat sans mix (R vide)", PadTargetsOrigin("result", "", cOrg), true)
CheckVal("20 zone resultat sans mix (R = O)", PadTargetsOrigin("result", "#ff0000", cOrg), true)
CheckVal("21 zone resultat avec mix", PadTargetsOrigin("result", cMix, cOrg), false)
CheckVal("22 zone influence", PadTargetsOrigin("influence", "", cOrg), false)
CheckVal("23 zone vide", PadTargetsOrigin("", "", cOrg), false)

; ---- PadEditOrigin -----------------------------------------------------------------------
Check("24 Edit sur pad a 3 couleurs: monocolore, nouvelle origine"
    , PadEditOrigin(S(cOrg, cMix, cInf, "result"), cNew)
    , {origin: cNew, result: "", influence: "", zone: "influence", resetZone: true})
Check("25 Edit sur pad monocolore: meme resultat"
    , PadEditOrigin(S(cOrg, "", "", "origin"), cNew)
    , {origin: cNew, result: "", influence: "", resetZone: true})
Check("26 Edit avec origine brute '#ff0000': origine = nouvelle couleur"
    , PadEditOrigin(S("#ff0000", cMix, cInf, "influence"), cNew)
    , {origin: cNew, result: "", influence: ""})

; ---- ComputeMultiMix (Linear model: exact values; the Spectral model is not tested here) -------
InfluenceMixModel := "Linear"
CheckVal("27 Mix, rate 0: la base", ComputeMultiMix(cMix, cOrg, cInf, 0), cMix)
CheckVal("28 Mix, rate 1: l'influence", ComputeMultiMix(cMix, cOrg, cInf, 1), cInf)
CheckVal("29 Mix, rate -1: l'origine", ComputeMultiMix(cMix, cOrg, cInf, -1), cOrg)

; ---- PadInfluenceMix -----------------------------------------------------------------------
Check("30 Glisse d'influence: R = mix, I gardee, O inchangee, zone = resultat (comme la pastille)"
    , PadInfluenceMix(S(cOrg, cOrg, "", "origin"), cInf, cMix)
    , {origin: cOrg, result: cMix, influence: cInf, zone: "result", resetZone: false})
Check("30b Apres un glisse, une couleur de Rebelle va au resultat (O et I gardees)"
    , PadColorChange(PadInfluenceMix(S(cOrg, cOrg, cInf, "influence"), cInf, cMix), cNew, true)
    , {origin: cOrg, result: cNew, influence: cInf})

; ---- PadClickZone ----------------------------------------------------------------------------
Check("32 Clic, pad monocolore: origine, rien a retenir"
    , PadClickZone(S(cOrg, "", "", "origin"), "result")
    , {color: cOrg, isInfluence: false, zone: ""})
Check("33 Clic zone O (3 couleurs): couleur O, zone retenue"
    , PadClickZone(S(cOrg, cMix, cInf, "influence"), "origin")
    , {color: cOrg, isInfluence: false, zone: "origin"})
Check("34 Clic zone R (3 couleurs): couleur R, zone retenue"
    , PadClickZone(S(cOrg, cMix, cInf, "influence"), "result")
    , {color: cMix, isInfluence: false, zone: "result"})
Check("35 Clic zone I (3 couleurs): couleur I, isInfluence, zone retenue"
    , PadClickZone(S(cOrg, cMix, cInf, "origin"), "influence")
    , {color: cInf, isInfluence: true, zone: "influence"})
Check("36 Clic, mix sans influence: couleur de la zone, rien retenu"
    , PadClickZone(S(cOrg, cMix, "", "origin"), "result")
    , {color: cMix, isInfluence: false, zone: ""})
Check("37 Clic: couleurs brutes normalisees"
    , PadClickZone(S("#ff0000", "#00ff00", "#0000ff", "origin"), "influence")
    , {color: cInf, isInfluence: true, zone: "influence"})

; ---- PadStateCopy: the other fields of a state travel through the functions -----------------
src := {origin: cOrg, result: cMix, influence: cInf, zone: "origin", dot: cMix, water: 5}
cp := PadStateCopy(src)
cp.origin := cNew
Check("38 Copie: l'original ne change pas"
    , src, {origin: cOrg, result: cMix, influence: cInf, zone: "origin", dot: cMix, water: 5})
Check("39 Copie: tous les champs, la copie est independante"
    , cp, {origin: cNew, result: cMix, influence: cInf, zone: "origin", dot: cMix, water: 5})
Check("40 PadColorChange garde les champs supplementaires"
    , PadColorChange({origin: cOrg, result: cMix, influence: cInf, zone: "origin", dot: cMix}, cNew, true)
    , {origin: cNew, dot: cMix})
Check("41 PadEditOrigin garde les champs supplementaires"
    , PadEditOrigin({origin: cOrg, result: cMix, influence: cInf, zone: "result", water: 5}, cNew)
    , {origin: cNew, result: "", influence: "", water: 5})
Check("42 PadInfluenceMix garde les champs supplementaires"
    , PadInfluenceMix({origin: cOrg, result: cOrg, influence: "", zone: "origin", opacity: 70}, cInf, cMix)
    , {result: cMix, influence: cInf, opacity: 70})

; ---- PadAcceptsDot ---------------------------------------------------------------------------
CheckVal("43 Point: accepte l'origine", PadAcceptsDot(S(cOrg, cMix, cInf, "origin"), cOrg), true)
CheckVal("44 Point: accepte le resultat", PadAcceptsDot(S(cOrg, cMix, cInf, "origin"), cMix), true)
CheckVal("45 Point: accepte l'influence", PadAcceptsDot(S(cOrg, cMix, cInf, "origin"), cInf), true)
CheckVal("46 Point: refuse une autre couleur", PadAcceptsDot(S(cOrg, cMix, cInf, "origin"), cNew), false)
CheckVal("47 Point: refuse une couleur vide", PadAcceptsDot(S(cOrg, cMix, cInf, "origin"), ""), false)
CheckVal("48 Point: couleurs brutes normalisees", PadAcceptsDot(S("#ff0000", "", "", "origin"), "ff0000"), true)
CheckVal("49 Point: zones vides ignorees", PadAcceptsDot(S(cOrg, "", "", "origin"), cMix), false)

; ---- PadDotColor -----------------------------------------------------------------------------
CheckVal("50 Couleur du point: la memorisee si acceptee", PadDotColor(S(cOrg, cMix, cInf, "origin"), cInf), cInf)
CheckVal("51 Couleur du point: memorisee refusee, le resultat", PadDotColor(S(cOrg, cMix, cInf, "origin"), cNew), cMix)
CheckVal("52 Couleur du point: rien de memorise, pas de resultat, l'origine", PadDotColor(S(cOrg, "", "", "origin"), ""), cOrg)
CheckVal("53 Couleur du point: origine brute normalisee", PadDotColor(S("#ff0000", "", "", "origin"), ""), cOrg)

; ---- PadPipetteWater -------------------------------------------------------------------------
CheckVal("54 Pipette: source sans eau, la cible garde la sienne", PadPipetteWater(0, 40, true), 40)
CheckVal("55 Pipette: cible sans eau, reste a 0", PadPipetteWater(30, 0, true), 0)
CheckVal("56 Pipette: les deux ont de l'eau, celle de la source", PadPipetteWater(30, 40, true), 30)
CheckVal("57 Pipette: cible sans valeurs, celle de la source", PadPipetteWater(30, 0, false), 30)
CheckVal("58 Pipette: source sans eau, cible sans valeurs, 0", PadPipetteWater(0, 99, false), 0)

; ---- PadIsHexColor / PadSavedState ------------------------------------------------------------
CheckVal("59 Hex: RRGGBB accepte", PadIsHexColor("FF0000"), true)
CheckVal("60 Hex: avec # refuse", PadIsHexColor("#FF0000"), false)
CheckVal("61 Hex: vide refuse", PadIsHexColor(""), false)
Check("62 Charge: tout valide, tout est garde"
    , PadSavedState(cOrg, cMix, cInf, cMix)
    , {origin: cOrg, result: cMix, influence: cInf, dot: cMix})
Check("63 Charge: resultat = origine sans influence, pas de resultat"
    , PadSavedState(cOrg, cOrg, "", "")
    , {origin: cOrg, result: "", influence: "", dot: ""})
Check("64 Charge: resultat = origine avec influence, les deux gardes"
    , PadSavedState(cOrg, cOrg, cInf, "")
    , {origin: cOrg, result: cOrg, influence: cInf, dot: ""})
Check("65 Charge: influence sans resultat, ignoree"
    , PadSavedState(cOrg, "", cInf, "")
    , {result: "", influence: ""})
Check("66 Charge: resultat invalide, ignore avec l'influence"
    , PadSavedState(cOrg, "ZZZZZZ", cInf, "")
    , {result: "", influence: ""})
Check("67 Charge: minuscules mises en majuscules"
    , PadSavedState("ff0000", "00ff00", "0000ff", "00ff00")
    , {origin: cOrg, result: cMix, influence: cInf, dot: cMix})
Check("68 Charge: point invalide, ignore"
    , PadSavedState(cOrg, cMix, cInf, "12")
    , {result: cMix, influence: cInf, dot: ""})

; ---- PadSavedPercent ---------------------------------------------------------------------
CheckVal("69 Pourcent: nombre garde", PadSavedPercent("40", 50), 40)
CheckVal("70 Pourcent: au-dessus de 100, 100", PadSavedPercent("150", 50), 100)
CheckVal("71 Pourcent: negatif, 0", PadSavedPercent("-5", 50), 0)
CheckVal("72 Pourcent: vide, la valeur par defaut", PadSavedPercent("", 50), 50)
CheckVal("73 Pourcent: texte, la valeur par defaut", PadSavedPercent("abc", 100), 100)

; ---- PadRebellePercent -------------------------------------------------------------------
CheckVal("74 Rebelle: valeur gardee", PadRebellePercent(40), 40)
CheckVal("75 Rebelle: 0 devient 1", PadRebellePercent(0), 1)
CheckVal("76 Rebelle: au-dessus de 100, 100", PadRebellePercent(150), 100)

; ---- Live zone -----------------------------------------------------------------------------
L(origin, result, influence, zone, live) => {origin: origin, result: result, influence: influence, zone: zone, live: live}
cLive := "808080"
Check("77 Live: zone O, toile pas touchee, regle actuelle et live suit"
    , PadColorChange(L(cOrg, cMix, cInf, "origin", cLive), cNew, true)
    , {origin: cNew, result: cMix, influence: cInf, live: cNew})
Check("78 Live: zone I, live suit"
    , PadColorChange(L(cOrg, cMix, cInf, "influence", cLive), cNew, true)
    , {origin: cOrg, result: cMix, influence: cNew, live: cNew})
Check("79 Live: zone live, seul live change"
    , PadColorChange(L(cOrg, cMix, cInf, "live", cLive), cNew, true)
    , {origin: cOrg, result: cMix, influence: cInf, zone: "live", live: cNew, resetZone: false})
Check("80 Live: zone live, pad monocolore, rien d'autre ne change"
    , PadColorChange(L(cOrg, "", "", "live", cLive), cNew, true)
    , {origin: cOrg, result: "", influence: "", zone: "live", live: cNew})
Check("81 Live: zone live, Maj + glisse va quand meme au resultat"
    , PadColorChange(L(cOrg, cMix, cInf, "live", cLive), cNew, false)
    , {origin: cOrg, result: cNew, influence: cInf, live: cNew})
Check("82 Toile touchee: zone live, live = couleur peinte"
    , PadCanvasTouch(L(cOrg, cMix, cInf, "origin", cLive), "00ff00")
    , {zone: "live", live: cMix, resetZone: false, origin: cOrg, result: cMix, influence: cInf})
Check("83 Toile touchee, couleur illisible: live garde la sienne"
    , PadCanvasTouch(L(cOrg, cMix, cInf, "origin", cLive), "")
    , {zone: "live", live: cLive})
Check("84 Toile touchee puis couleur: seul live change"
    , PadColorChange(PadCanvasTouch(L(cOrg, cMix, cInf, "influence", cLive), cInf), cNew, true)
    , {origin: cOrg, result: cMix, influence: cInf, live: cNew})
Check("85 Clic zone O apres la toile: O reprend les changements"
    , PadColorChange(L(cOrg, cMix, cInf, PadClickZone(L(cOrg, cMix, cInf, "live", cLive), "origin").zone, cLive), cNew, true)
    , {origin: cNew, live: cNew})
Check("86 Clic zone live: sa couleur, zone retenue"
    , PadClickZone(L(cOrg, cMix, cInf, "origin", cLive), "live")
    , {color: cLive, isInfluence: false, zone: "live"})
Check("87 Clic zone live, pad monocolore: zone retenue quand meme"
    , PadClickZone(L(cOrg, "", "", "origin", cLive), "live")
    , {color: cLive, zone: "live"})
Check("88 Clic zone live sans live: couleur de la pastille"
    , PadClickZone({origin: cOrg, result: cMix, influence: cInf, zone: "origin", dot: cInf}, "live")
    , {color: cInf, zone: "live"})
Check("88b Clic zone O, pad monocolore en zone live: quitte live, l'influence reprend"
    , PadClickZone(L(cOrg, "", "", "live", cLive), "influence")
    , {color: cOrg, zone: "influence"})
Check("88c Puis une couleur de Rebelle: I la prend"
    , PadColorChange(L(cOrg, "", "", "influence", cLive), cNew, true)
    , {origin: cOrg, result: cOrg, influence: cNew, live: cNew})
Check("88d Clic zone, mix sans influence en zone live: quitte live"
    , PadClickZone(L(cOrg, cMix, "", "live", cLive), "result")
    , {color: cMix, zone: "influence"})
Check("88e Clic zone live sans toucher la toile, puis couleur: seul live change"
    , PadColorChange(L(cOrg, cMix, cInf, PadClickZone(L(cOrg, cMix, cInf, "origin", cLive), "live").zone, cLive), cNew, true)
    , {origin: cOrg, result: cMix, influence: cInf, live: cNew})
CheckVal("88f Point: accepte live en zone live", PadAcceptsDot(L(cOrg, cMix, cInf, "live", cLive), cLive), true)
CheckVal("88g Point: refuse live hors zone live", PadAcceptsDot(L(cOrg, cMix, cInf, "origin", cLive), cLive), false)
CheckVal("88h Couleur du point en zone live: live, meme si autre memorisee", PadDotColor(L(cOrg, cMix, cInf, "live", cLive), cInf), cLive)
CheckVal("88i Couleur du point en zone live sans live: regle habituelle", PadDotColor(L(cOrg, cMix, cInf, "live", ""), cInf), cInf)
Check("89 Edit: live = la nouvelle couleur"
    , PadEditOrigin(L(cOrg, cMix, cInf, "live", cLive), cNew)
    , {origin: cNew, live: cNew})
Check("90 Glisse d'influence: live = le mix"
    , PadInfluenceMix(L(cOrg, cOrg, "", "live", cLive), cInf, cMix)
    , {result: cMix, zone: "result", live: cMix})
Check("91 Spread: le Global prend le live du Sticky, rien d'autre"
    , PadTakeLive(L(cOrg, cMix, cInf, "live", cLive), {origin: cNew, live: "00ff00"})
    , {origin: cOrg, result: cMix, influence: cInf, zone: "live", live: cMix})
Check("92 Spread: Sticky sans live, le Global garde le sien"
    , PadTakeLive(L(cOrg, cMix, cInf, "live", cLive), {origin: cNew})
    , {live: cLive})
Check("93 Live absent de l'etat: PadColorChange l'ajoute"
    , PadColorChange(S(cOrg, "", "", "origin"), cNew, true)
    , {influence: cNew, live: cNew})

Check("94 Charge: live valide garde, en majuscules"
    , PadSavedState(cOrg, "", "", "", "808080"), {live: cLive})
Check("95 Charge: live invalide ou absent, vide"
    , PadSavedState(cOrg, "", "", "", "#80"), {live: ""})
Check("96 Charge: ancien fichier sans live, vide"
    , PadSavedState(cOrg, cMix, cInf, cMix), {live: "", result: cMix})

; ---- Gestures: PadPressAction -------------------------------------------------------------
G(s, extra := "") {
    press := {surface: s, mode: "Big"}
    if IsObject(extra)
        for k, v in extra.OwnProps()
            press.%k% := v
    return PadPressAction(press)
}
; Live zone
CheckVal("G01 Live: clic = selection du live", G("live"), "liveSelect")
CheckVal("G02 Live: Alt = pipette du live", G("live", {alt: true}), "livePipette")
CheckVal("G03 Live: Ctrl + Alt = rien", G("live", {alt: true, ctrl: true}), "none")
CheckVal("G04 Live: double-clic = rien", G("live", {double: true}), "none")
; Ctrl alone = move
CheckVal("G05 Big: Ctrl = deplace le bloc Big", G("pad", {ctrl: true}), "moveBig")
CheckVal("G06 Mini pad: Ctrl = deplace la palette", G("pad", {ctrl: true, mode: "Mini"}), "movePalette")
CheckVal("G07 Bande: Ctrl passe avant la commande", G("strip", {ctrl: true}), "moveBig")
CheckVal("G08 Tuile Mini: Ctrl = deplace la palette", G("tile", {ctrl: true, mode: "Mini"}), "movePalette")
CheckVal("G09 Nom Mini: Ctrl = deplace la palette", G("tileLabel", {ctrl: true, mode: "Mini"}), "movePalette")
CheckVal("G10 Nom Mini: sans Ctrl = rien", G("tileLabel", {mode: "Mini"}), "none")
; Command strip
CheckVal("G11 Bande: clic = commande", G("strip"), "command")
CheckVal("G12 Bande: Alt = commande", G("strip", {alt: true}), "command")
; Shift
CheckVal("G13 Shift + numero du pad en cours = edit", G("label", {shift: true, onOrdinal: true, selected: true}), "edit")
CheckVal("G14 Shift + numero d'un pad pas en cours = selection", G("label", {shift: true, onOrdinal: true}), "select")
CheckVal("G15 Shift + nom du pad en cours = selection", G("label", {shift: true, selected: true}), "select")
CheckVal("G16 Shift sur le pad en cours, hors pastille = influence"
    , G("pad", {shift: true, selected: true, influenceTarget: true}), "influence")
CheckVal("G17 Shift seul sur Sticky pas en cours = selection (Shift ne change rien)"
    , G("pad", {shift: true}), "select")
CheckVal("G18 Shift sur Global pas selectionne = pas d'influence"
    , G("pad", {shift: true, isGlobal: true, influenceTarget: true}), "select")
CheckVal("G19 Shift sur la pastille = glisse (blocage d'axe)"
    , G("pad", {shift: true, selected: true, influenceTarget: true, onDotInfluence: true, onDotDrag: true}), "drag")
CheckVal("G20 Shift, pad pas cible d'influence = couleur", G("pad", {shift: true, selected: true}), "color")
; Alt / Ctrl + Alt
CheckVal("G21 Pad: Ctrl + Alt = suppression", G("pad", {alt: true, ctrl: true}), "delete")
CheckVal("G22 Etiquette: Ctrl + Alt = suppression", G("label", {alt: true, ctrl: true}), "delete")
CheckVal("G23 Tuile: Ctrl + Alt = suppression", G("tile", {alt: true, ctrl: true, mode: "Mini"}), "delete")
CheckVal("G24 Pad: Alt sur la pastille = pipette complete", G("pad", {alt: true, onDotPipette: true}), "pipetteDot")
CheckVal("G25 Pad: Alt sur une zone = pipette couleur", G("pad", {alt: true}), "pipette")
CheckVal("G26 Etiquette: Alt = pipette couleur", G("label", {alt: true, onDotPipette: true}), "pipette")
CheckVal("G27 Tuile: Alt = pipette couleur", G("tile", {alt: true, mode: "Mini"}), "pipette")
CheckVal("G28 Global: Alt + clic = pipette, pas de selection", G("pad", {alt: true, isGlobal: true}), "pipette")
; Plain press
CheckVal("G29 Pad pas en cours, zone = selection", G("pad"), "select")
CheckVal("G30 Pad pas en cours, pastille = selection + glisse", G("pad", {onDotDrag: true}), "selectDrag")
CheckVal("G31 Pad en cours, zone = couleur", G("pad", {selected: true}), "color")
CheckVal("G32 Pad en cours, pastille = glisse", G("pad", {selected: true, onDotDrag: true}), "drag")
CheckVal("G33 Etiquette du pad en cours = selection", G("label", {selected: true}), "select")
CheckVal("G34 Etiquette, pastille par-dessus = glisse", G("label", {selected: true, onDotDrag: true}), "drag")
CheckVal("G35 Global pas le dernier, pastille = selection + glisse"
    , G("pad", {isGlobal: true, onDotDrag: true}), "selectDrag")
CheckVal("G36 Tuile Mini avec pad = geste Mini", G("tile", {mode: "Mini", hasPad: true}), "miniGesture")
CheckVal("G37 Tuile Mini sans pad = selection", G("tile", {mode: "Mini"}), "select")
CheckVal("G38 Tuile en mode Big = selection", G("tile", {hasPad: true}), "select")
; Double click
CheckVal("G39 Double-clic Big sans touche = rien", G("pad", {double: true, selected: true}), "none")
CheckVal("G40 Double-clic Big + Shift = comme un appui"
    , G("pad", {double: true, shift: true, selected: true, influenceTarget: true}), "influence")
CheckVal("G41 Double-clic Big + Ctrl + Alt = suppression", G("label", {double: true, alt: true, ctrl: true}), "delete")
CheckVal("G42 Double-clic tuile = comme un appui", G("tile", {double: true, mode: "Mini", hasPad: true}), "miniGesture")
CheckVal("G43 Double-clic bande = rien", G("strip", {double: true}), "none")
CheckVal("G44 Surface inconnue = rien", G("other"), "none")

; ---- Layout: BuildBigStickyPositions --------------------------------------------------------
; stripW 40, pad 100, gap 10, category bar 20, name 18
BigGroups() {
    groups := Map()
    groups["Global"] := [{key: "G1", isGlobal: true, brushName: ""}]
    groups["Oil"] := [{key: "S1", isGlobal: false, brushName: "Round"}, {key: "S2", isGlobal: false, brushName: ""}]
    return groups
}
Big(layout, r, b, liveH := 0) => BuildBigStickyPositions(BigGroups(), ["Global", "Oil"], layout, 0, 0
    , {l: 0, t: 0, r: r, b: b}, 100, 10, 20, 18, liveH, 40)
lay := Big("Horizontal", 1000, 800)
Check("L01 Big H: Global apres la bande, sous son nom", lay.tiles["G1"], {x: 40, y: 18})
Check("L02 Big H: barre de categorie avant le 1er Sticky", lay.labels[1], {x: 150, y: 18, w: 20, h: 100, text: "Oil"})
Check("L03 Big H: Sticky apres la barre", lay.tiles["S1"], {x: 170, y: 18})
Check("L04 Big H: Sticky suivant", lay.tiles["S2"], {x: 280, y: 18})
Check("L05 Big H: noms (Global = categorie, Sticky sans nom: aucun)", {n: lay.names.Length, t1: lay.names[1].text, t2: lay.names[2].text}
    , {n: 2, t1: "Global", t2: "Round"})
Check("L06 Big H: taille", lay, {width: 380, height: 118})
lay := Big("Horizontal", 300, 800)
Check("L07 Big H: retour a la ligne", lay.tiles["S2"], {x: 40, y: 146})
Check("L08 Big H: hauteur apres retour", lay, {height: 246})
Check("L09 Big H: zone live sous les pads", Big("Horizontal", 1000, 800, 20), {height: 138, liveH: 20})
lay := Big("Vertical", 1000, 800)
Check("L10 Big V: Global, barre a gauche", lay.tiles["G1"], {x: 60, y: 18})
Check("L11 Big V: 1er Sticky sous le Global, avec nom", lay.tiles["S1"], {x: 60, y: 146})
Check("L12 Big V: barre de categorie", lay.labels[1], {x: 40, y: 146})
Check("L13 Big V: Sticky sans nom colle", lay.tiles["S2"], {x: 60, y: 256})
Check("L14 Big V: taille", lay, {width: 160, height: 356})
lay := Big("Vertical", 1000, 300)
Check("L15 Big V: nouvelle colonne", lay.tiles["S2"], {x: 190, y: 0})
Check("L16 Big V: largeur apres colonne", lay, {width: 290})

; ---- Layout: Mini palette --------------------------------------------------------------------
MiniUi() => {stepX: 26, stepY: 26, gap: 4, tile: 22, nameH: 14, nameMinW: 40, nameY: 0, padGap: 10
    , titleH: 16, titleGap: 2, vClusterGap: 6, colMin: 60, groupGap: 12, categorySpacing: 8
    , labelGap: 4, clusterGap: 8, clusterH: 66}
MiniEntries(n, brushKey := "b1", name := "Round") {
    list := []
    Loop n
        list.Push({key: brushKey "-" A_Index, category: "Oil", brushKey: brushKey, brushName: A_Index = 1 ? name : ""})
    return list
}
cl := BuildMiniStickyClusters(MiniEntries(1), MiniUi(), 0, 100000, 14)
Check("L17 Mini: 1 tuile, largeur du nom", cl[1], {w: 40, h: 36, name: "Round"})
Check("L18 Mini: 1 tuile centree sous le nom", cl[1].tiles[1], {x: 9, y: 14})
cl := BuildMiniStickyClusters(MiniEntries(5), MiniUi(), 0, 100000, 14)
Check("L19 Mini: 5 tuiles = 4 + 1", cl[1], {w: 100, h: 62})
Check("L20 Mini: 5e tuile centree en bas", cl[1].tiles[5], {x: 39, y: 40})
cl := BuildMiniStickyClusters(MiniEntries(10), MiniUi(), 0, 100000, 14)
Check("L21 Mini: 10 tuiles = 5 + 5", {n: cl.Length, w: cl[1].w}, {n: 1, w: 126})
cl := BuildMiniStickyClusters(MiniEntries(10), MiniUi(), 0, 8, 14, true)
Check("L22 Mini V: 10 tuiles = 8 + 2, la suite sans nom ni marge",
    {n: cl.Length, name2: cl[2].name, y2: cl[2].tiles[1].y}, {n: 2, name2: "", y2: 0})

catEntries := []
for c in ["Ink", "Zed", "Global", "Oil", "Abc"]
    catEntries.Push({key: "k" A_Index, category: c})
order := ""
for c in MiniCategoryGroups(catEntries).categories
    order .= (order = "" ? "" : ",") c
CheckVal("L23 Mini: ordre des categories", order, "Global,Oil,Ink,Abc,Zed")

MiniCats() {
    cats := Map()
    cats["Global"] := {labelW: 0, logoFile: "", style: {text: "Global", background: "", foreground: ""}}
    cats["Oil"] := {labelW: 50, logoFile: "oil.svg", style: {text: "Oil", background: "", foreground: ""}}
    return cats
}
MiniLayout(categories, layout, maxWidth) {
    groups := Map()
    groups["Global"] := [{key: "G1", category: "Global", brushKey: "", brushName: "Global"}]
    groups["Oil"] := [{key: "S1", category: "Oil", brushKey: "b1", brushName: "Round"}]
    return MiniLayoutPositions(categories, groups, MiniCats(), {ui: MiniUi(), layout: layout
        , maxWidth: maxWidth, monH: 800, logoW: 30, logoH: 40, logoGap: 4, rowStep: 72
        , padBlockW: 150, padBlockH: 120})
}
lay := MiniLayout(["Global"], "Horizontal", 1000)
Check("L24 Mini H: tuile apres le bloc des pads", lay.tilePositions[1], {x: 169, y: 14})
Check("L25 Mini H: nom au-dessus", lay.namePositions[1], {x: 160, y: 0, text: "Global"})
Check("L26 Mini H: taille (hauteur = bloc des pads)", lay, {paletteW: 200, paletteH: 120})
lay := MiniLayout(["Global", "Oil"], "Horizontal", 260)
Check("L27 Mini H: retour a la ligne, logo en tete", lay.labelPositions[1], {x: 160, y: 72, h: 40, text: "Oil"})
Check("L28 Mini H: tuile apres le logo", lay.tilePositions[2], {x: 203, y: 86})
Check("L29 Mini H: hauteur sur 2 rangees", lay, {paletteH: 138})
lay := MiniLayout(["Global"], "Vertical", 1000)
Check("L30 Mini V: palette sous les pads, centree", lay.tilePositions[1], {x: 64, y: 144})
Check("L31 Mini V: taille", lay, {paletteW: 150, paletteH: 166, padShiftX: 0})

mon := {l: 0, t: 0, r: 1000, b: 800}
Check("L32 Palette centree au 1er affichage", PadPlacePalette(mon, 0, 0, 200, 100, true), {x: 400, y: 350})
Check("L33 Palette ramenee dans l'ecran", PadPlacePalette(mon, 950, 750, 200, 100, false), {x: 800, y: 700})
Check("L34 Palette plus haute que l'ecran: en haut", PadPlacePalette(mon, -50, 300, 200, 900, false), {x: 0, y: 0})

; ---- Resume ------------------------------------------------------------------------------
if (failed.Length = 0)
    MsgBox(total "/" total " OK", "PadModel tests")
else {
    msg := (total - failed.Length) "/" total " OK`n"
    for line in failed
        msg .= "`n" line
    MsgBox(msg, "PadModel tests", "Icon!")
}
ExitApp
