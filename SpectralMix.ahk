; =====================================================================
; SpectralMix.ahk  -  realistic (paint-like) color mixing, used by the influence gesture
;
; Method: Kubelka-Munk, single constant. Each sRGB color is turned into a reflectance curve (38 bands) by
; weighting seven base curves (white, cyan, magenta, yellow, red, green, blue); the curves are mixed through
; their K/S in proportion to the quantity of each paint (weighted by luminance), then converted back to
; sRGB; a result outside the sRGB gamut is brought back by reducing its chroma in OKLCh.
;
; Origin: derived from spectral.js by Ronald van Wijnen (https://github.com/rvanwijnen/spectral.js).
;   From spectral.js: the method and its data (base reflectance curves, CIE color matching functions and
;   conversion matrices, copied as they are); the steps of the mix rewritten in AutoHotkey.
;   Written for BrushPad: the two-color entry SpectralMixHex, the cache of recent pairs, the AutoHotkey helpers.
;
; MIT License
;
; Copyright (c) 2025 Ronald van Wijnen   (spectral.js: method and data)
; Copyright (c) 2026 salulum             (AutoHotkey translation and BrushPad entry)
;
; Permission is hereby granted, free of charge, to any person obtaining a
; copy of this software and associated documentation files (the "Software"),
; to deal in the Software without restriction, including without limitation
; the rights to use, copy, modify, merge, publish, distribute, sublicense,
; and/or sell copies of the Software, and to permit persons to whom the
; Software is furnished to do so, subject to the following conditions:
;
; The above copyright notice and this permission notice shall be included in
; all copies or substantial portions of the Software.
;
; THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
; IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
; FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
; AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
; LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING
; FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER
; DEALINGS IN THE SOFTWARE.
; =====================================================================

global SpectralBands := 38
global SpectralEpsilon := 0.000000000000000222044604925031308   ; Number.EPSILON
global SpectralCache := Map()           ; "A|B" -> K/S curves and luminance of the pair (rebuilt only when the colors change)

global SpectralW := [
    1.001160727187639932, 1.001160651597279960, 1.001160319227470064, 1.001158672707890052,
    1.001152598445520070, 1.001132525289980091, 1.001085006633269936, 1.000996878894530040,
    1.000865251522740085, 1.000696290009400080, 1.000504961148880101, 1.000308081879919930,
    1.000119666020129916, 0.999952765968406987, 0.999821836899297045, 0.999738609557592972,
    0.999709551639611949, 0.999731930210627007, 0.999799436346194947, 0.999900330316671027,
    1.000020406526110017, 1.000144787936579904, 1.000259979034120006, 1.000355796970890054,
    1.000427537802689892, 1.000476233448879926, 1.000507209675080000, 1.000525191563730099,
    1.000535096068960073, 1.000540220974819983, 1.000542728167840067, 1.000543895690870100,
    1.000544482121509926, 1.000544769599919892, 1.000544898877619993, 1.000544962546890071,
    1.000544989270579999, 1.000544996993000035
]

global SpectralC := [
    0.970585001322961993, 0.970592498143424964, 0.970625348729891035, 0.970786806119017021,
    0.971368673228248047, 0.973163230621251985, 0.976740223158764964, 0.981587605491377024,
    0.986280265652949018, 0.989949147689134001, 0.992492701538419952, 0.994145680405255971,
    0.995183975033211987, 0.995756750110817990, 0.995912818286709967, 0.995606157834527994,
    0.994597600961854011, 0.992215715492369976, 0.986236452783249007, 0.967943337264540959,
    0.891285004244942947, 0.536202477862052995, 0.154108119001878013, 0.057457509322892897,
    0.031534987310700702, 0.022263392008633500, 0.018202284149243901, 0.016299055973264000,
    0.015365623933461300, 0.014911156873397601, 0.014695433989823500, 0.014596414671771901,
    0.014547015669965500, 0.014522877189949501, 0.014512034111896501, 0.014506694093983200,
    0.014504450731447901, 0.014503800946463899
]

global SpectralM := [
    0.990673557319987963, 0.990671524961978966, 0.990662582353420973, 0.990618107644794965,
    0.990451480878710044, 0.989871081400203967, 0.988286608759640028, 0.984290692797504030,
    0.973934905625306047, 0.941817838460144996, 0.817390326195155947, 0.432472805065728994,
    0.138453978258869986, 0.053734721694003298, 0.029217499667323100, 0.021313651750858999,
    0.020134953018113601, 0.024132309628066201, 0.037223614522362697, 0.076050655270660100,
    0.205375471942398996, 0.541268903460438988, 0.815841685086486024, 0.912817704123976004,
    0.946339830166961993, 0.959927696331991043, 0.966260595230312047, 0.969325970058424025,
    0.970854536721398986, 0.971605066528127947, 0.971962769757392042, 0.972127272274509013,
    0.972209417745812043, 0.972249577678424015, 0.972267621998741949, 0.972276509462150051,
    0.972280243306874015, 0.972281324826560045
]

global SpectralY := [
    0.021052337178930600, 0.021056462751741400, 0.021074617869503799, 0.021164905844875299,
    0.021502795727250400, 0.022673879904156102, 0.025823564969362899, 0.033487938563985097,
    0.051906966374030701, 0.100749014833472997, 0.239129899706847004, 0.534804312272748050,
    0.797807578643029980, 0.911449894067383970, 0.953797963004507032, 0.971241615465428976,
    0.979303123807587994, 0.983380119507574979, 0.985461246567755023, 0.986435046976605001,
    0.986738250670140982, 0.986617882445032013, 0.986277776758643032, 0.985860592444055994,
    0.985474927676210033, 0.985176934765558010, 0.984971574014181006, 0.984846303415711999,
    0.984775351811199018, 0.984738066625264974, 0.984719648311764950, 0.984711023391939055,
    0.984706683300676011, 0.984704554393091014, 0.984703596309369988, 0.984703124077552006,
    0.984702925615089986, 0.984702868122794950
]

global SpectralR := [
    0.031560573777720702, 0.031552071833014901, 0.031514821551365799, 0.031331804498270201,
    0.030672985772552699, 0.028648047698960701, 0.024645040704570902, 0.019296075366365101,
    0.014206661222055600, 0.010294260887860901, 0.007619146052181100, 0.005898041083542000,
    0.004823324778171300, 0.004229874835063300, 0.004059917129934100, 0.004353369559467600,
    0.005343442597020100, 0.007691720101046300, 0.013596979573653601, 0.031697544266111502,
    0.107861196355249003, 0.463812603168703985, 0.847055405272010953, 0.943185409393918039,
    0.968862150696558011, 0.978030667473603010, 0.982043643854305981, 0.983923623718707008,
    0.984845484154382000, 0.985294275814596054, 0.985507295219825052, 0.985605071539837008,
    0.985653849933577964, 0.985677685033882978, 0.985688391806122000, 0.985693664690030946,
    0.985695879848204948, 0.985696521463761965
]

global SpectralG := [
    0.009556074755421201, 0.009558158012085099, 0.009567324544458800, 0.009612912629734899,
    0.009783709040184300, 0.010378622705870999, 0.012002645237856701, 0.016097772147392199,
    0.026706190223167999, 0.059555544018588098, 0.186039826532825997, 0.570579820116159042,
    0.861467768400292044, 0.945879089767657999, 0.970465486474304972, 0.978413630284450053,
    0.979589031411223998, 0.975533536908631982, 0.962288755397813000, 0.923121574513120047,
    0.793434018943111052, 0.459270135902428989, 0.185574103666303003, 0.088177495995537203,
    0.054363022876669997, 0.040628844706071900, 0.034221520431697003, 0.031118579095696600,
    0.029570889833613400, 0.028810873934892799, 0.028448627132459700, 0.028282030172473101,
    0.028198837649023700, 0.028158165534203701, 0.028139891021638601, 0.028130890166581098,
    0.028127108680581599, 0.028126013361209599
]

global SpectralB := [
    0.979404752502013976, 0.979400706843129965, 0.979382903470261024, 0.979294364945593965,
    0.978963014608570048, 0.977814466694043039, 0.974724321133836002, 0.967198482343972987,
    0.949079657530574994, 0.900850128940977046, 0.763150445462239979, 0.465922171649318984,
    0.201263280451005000, 0.087752441341962306, 0.045717679329167898, 0.028470605052184302,
    0.020527176756985000, 0.016530279231021100, 0.014513510721285800, 0.013600350863768700,
    0.013360425876957099, 0.013548894314568001, 0.013959435636699200, 0.014443425575356999,
    0.014885444062140599, 0.015225429699974600, 0.015459284818020900, 0.015601802648596100,
    0.015682487128193600, 0.015724876436061502, 0.015745810878412099, 0.015755612335022501,
    0.015760544396491102, 0.015762963751527800, 0.015764052562910601, 0.015764589232951001,
    0.015764814777264900, 0.015764880114961601
]

global SpectralCmfX := [
    0.000064691998957600, 0.000219409899813200, 0.001120574350934300, 0.003766613411711100,
    0.011880553603799001, 0.023286442419177100, 0.034559418196974702, 0.037223790116200597,
    0.032418376109148599, 0.021233205609380999, 0.010490990768542100, 0.003295837579793100,
    0.000507035163380100, 0.000948674205714100, 0.006273718099831800, 0.016864624189777501,
    0.028689649025981000, 0.042674812469173103, 0.056254748131137698, 0.069470397267715797,
    0.083053151699829103, 0.086126096300225705, 0.090466137684776904, 0.085003865059127701,
    0.070906669107448805, 0.050628891637364497, 0.035473961885263999, 0.021468210259706501,
    0.012516456761911701, 0.006804581639016500, 0.003464565794652600, 0.001497609750695900,
    0.000769700480928000, 0.000407368058131500, 0.000169010403161400, 0.000095224515036500,
    0.000049030987295800, 0.000019996149222200
]

global SpectralCmfY := [
    0.000001844289444000, 0.000006205323586500, 0.000031009604679900, 0.000104748384926900,
    0.000353640529953800, 0.000951471405644400, 0.002282263174831800, 0.004207329043473000,
    0.006688798371901400, 0.009888396019356500, 0.015249451449631100, 0.021418310944972301,
    0.033422930157506803, 0.051310013491851200, 0.070402083939948998, 0.087838707260351701,
    0.094249053618408504, 0.097956670271893101, 0.094152185686260798, 0.086781023748675301,
    0.078856533863201295, 0.063526702620355494, 0.053741416756820003, 0.042646064357412000,
    0.031617349279270797, 0.020885205921390999, 0.013860110136015199, 0.008102640203839899,
    0.004630102258803000, 0.002491380005131900, 0.001259303367737800, 0.000541646522168000,
    0.000277952892006700, 0.000147108067385400, 0.000061032747292700, 0.000034387322952300,
    0.000017705986005300, 0.000007220974913000
]

global SpectralCmfZ := [
    0.000305017147638000, 0.001036806666357400, 0.005313136332399200, 0.017954392589953599,
    0.057077581534548498, 0.113651618936287002, 0.173358726183549999, 0.196206575558657004,
    0.186082370706295991, 0.139950475383207013, 0.089174529426864907, 0.047896211351707497,
    0.028145625395795199, 0.016137662295051401, 0.007759101921521400, 0.004296148373661800,
    0.002005509212215600, 0.000861471109880200, 0.000369038717765200, 0.000191428728857400,
    0.000149555585897500, 0.000092310928510400, 0.000068134918233700, 0.000028826365569600,
    0.000015767182055300, 0.000003940604102700, 0.000001584012587000, 0.000000000000000000,
    0.000000000000000000, 0.000000000000000000, 0.000000000000000000, 0.000000000000000000,
    0.000000000000000000, 0.000000000000000000, 0.000000000000000000, 0.000000000000000000,
    0.000000000000000000, 0.000000000000000000
]

global SpectralXyzRgb := [
    [3.240969941904522589, -1.537383177570093906, -0.498610760293003386],
    [-0.969243636280879617, 1.875967501507720181, 0.041555057407175591],
    [0.055630079696993663, -0.203976958888976517, 1.056971514242878607]
]

global SpectralRgbXyz := [
    [0.412390799265959340, 0.357584339383878014, 0.180480788401834291],
    [0.212639005871510273, 0.715168678767756028, 0.072192315360733714],
    [0.019330818715591822, 0.119194779794625977, 0.950532152249660700]
]

global SpectralXyzLms := [
    [0.819022437996703045, 0.361906260052890394, -0.128873781520987912],
    [0.032983653932388501, 0.929286861586343438, 0.036144666350642403],
    [0.048177189359624201, 0.264239531752730794, 0.633547828469430918]
]

global SpectralLmsXyz := [
    [1.226879875845924284, -0.557814994460217095, 0.281391045665964679],
    [-0.040575745214800799, 1.112286803280317038, -0.071711058065516406],
    [-0.076372936674660094, -0.421493332402243182, 1.586924019836781552]
]

global SpectralLmsLab := [
    [0.210454268309313991, 0.793617774702305434, -0.004072043011619300],
    [1.977998532431168410, -2.428592242048579930, 0.450593709617411020],
    [0.025904042465547800, 0.782771712457529634, -0.808675754923077417]
]

global SpectralLabLms := [
    [1.000000000000000000, 0.396337777376174927, 0.215803757309913607],
    [1.000000000000000000, -0.105561345815658597, -0.063854172825813293],
    [1.000000000000000000, -0.089484177529811901, -1.291485548019409180]
]


; ---- the mix ---------------------------------------------------------------------------------------
; hexA, hexB: "RRGGBB" (upper case); t: quantity of paint B in the mix, 0 (only A) .. 1 (only B).
; Returns "RRGGBB". The two ends are returned as they are.
SpectralMixHex(hexA, hexB, t)
{
    global SpectralCache, SpectralBands, SpectralCmfX, SpectralCmfY, SpectralCmfZ, SpectralXyzRgb

    t := Max(0, Min(1, t))
    if (t <= 0)
        return hexA
    if (t >= 1)
        return hexB
    key := hexA . "|" . hexB
    if SpectralCache.Has(key) {
        pair := SpectralCache[key]
    } else {
        pair := {a: SpectralColorData(hexA), b: SpectralColorData(hexB)}
        if (SpectralCache.Count > 24)
            SpectralCache := Map()
        SpectralCache[key] := pair
    }
    ca := pair.a, cb := pair.b

    ; quantity of each paint, weighted by its luminance (a dark paint weighs less)
    wa := ca.lum * (1 - t) ** 2
    wb := cb.lum * t ** 2
    total := wa + wb
    r := []
    Loop SpectralBands {
        i := A_Index
        r.Push(SpectralKM((ca.ks[i] * wa + cb.ks[i] * wb) / total))
    }
    xyz := [SpectralDot(SpectralCmfX, r), SpectralDot(SpectralCmfY, r), SpectralDot(SpectralCmfZ, r)]
    lrgb := SpectralMulMatVec(SpectralXyzRgb, xyz)
    if (SpectralInGamut(lrgb))
        bytes := SpectralToBytes(lrgb)
    else
        bytes := SpectralGamutMap(xyz, lrgb)
    return Format("{:02X}{:02X}{:02X}", bytes[1], bytes[2], bytes[3])
}

; K/S curve and luminance of an "RRGGBB" color.
SpectralColorData(hex)
{
    global SpectralBands, SpectralCmfY, SpectralEpsilon

    refl := SpectralReflectance(hex)
    ks := []
    Loop SpectralBands {
        v := refl[A_Index]
        ks.Push((1 - v) ** 2 / (2 * v))
    }
    return {ks: ks, lum: Max(SpectralEpsilon, SpectralDot(SpectralCmfY, refl))}
}

; Reflectance curve (38 bands) of an "RRGGBB" color: its linear RGB is split into the weights of the
; seven base curves.
SpectralReflectance(hex)
{
    global SpectralBands, SpectralEpsilon
    global SpectralW, SpectralC, SpectralM, SpectralY, SpectralR, SpectralG, SpectralB

    lr := SpectralUncompand(Integer("0x" . SubStr(hex, 1, 2)) / 255)
    lg := SpectralUncompand(Integer("0x" . SubStr(hex, 3, 2)) / 255)
    lb := SpectralUncompand(Integer("0x" . SubStr(hex, 5, 2)) / 255)
    w := Min(lr, lg, lb)
    nr := lr - w, ng := lg - w, nb := lb - w
    wc := Min(ng, nb)
    wm := Min(nr, nb)
    wy := Min(nr, ng)
    wr := Max(0, Min(nr - nb, nr - ng))
    wg := Max(0, Min(ng - nb, ng - nr))
    wb := Max(0, Min(nb - ng, nb - nr))
    out := []
    Loop SpectralBands {
        i := A_Index
        out.Push(Max(SpectralEpsilon, w * SpectralW[i] + wc * SpectralC[i] + wm * SpectralM[i] + wy * SpectralY[i]
            + wr * SpectralR[i] + wg * SpectralG[i] + wb * SpectralB[i]))
    }
    return out
}

SpectralKM(ks)
{
    return 1 + ks - Sqrt(ks * ks + 2 * ks)
}

; ---- gamut: a color outside sRGB is brought back by reducing its chroma (OKLCh), as in spectral.js -------
SpectralInGamut(lrgb)
{
    for v in lrgb {
        if (v < 0 || v > 1)
            return false
    }
    return true
}

SpectralGamutMap(xyz, lrgb)
{
    global SpectralXyzRgb

    jnd := 0.03, e := 0.0001
    lab := SpectralXyzToOklab(xyz)
    L := lab[1]
    if (L >= 1)
        return [255, 255, 255]
    if (L <= 0)
        return [0, 0, 0]
    chroma0 := Sqrt(lab[2] * lab[2] + lab[3] * lab[3])
    h := SpectralAtan2(lab[3], lab[2])

    lo := 0, hi := chroma0, loInGamut := true
    current := lrgb
    clipped := SpectralLrgbToOklab(SpectralClamp3(current))
    err := SpectralDeltaE(clipped, SpectralLrgbToOklab(current))
    if (err < jnd)
        return SpectralToBytes(SpectralMulMatVec(SpectralXyzRgb, SpectralOklabToXyz(clipped)))

    while (hi - lo > e) {
        chroma := (lo + hi) / 2
        labN := [L, chroma * Cos(h), chroma * Sin(h)]
        current := SpectralMulMatVec(SpectralXyzRgb, SpectralOklabToXyz(labN))
        if (loInGamut && SpectralInGamut(current)) {
            lo := chroma
        } else {
            clipped := SpectralLrgbToOklab(SpectralClamp3(current))
            err := SpectralDeltaE(clipped, labN)
            if (err < jnd) {
                if (jnd - err < e)
                    break
                loInGamut := false
                lo := chroma
            } else {
                hi := chroma
            }
        }
    }
    return SpectralToBytes(SpectralMulMatVec(SpectralXyzRgb, SpectralOklabToXyz(clipped)))
}

SpectralClamp3(v)
{
    return [Max(0, Min(1, v[1])), Max(0, Min(1, v[2])), Max(0, Min(1, v[3]))]
}

SpectralDeltaE(a, b)
{
    return Sqrt((a[1] - b[1]) ** 2 + (a[2] - b[2]) ** 2 + (a[3] - b[3]) ** 2)
}

SpectralCbrt(x)
{
    return (x < 0) ? -((-x) ** (1 / 3)) : x ** (1 / 3)
}

SpectralXyzToOklab(xyz)
{
    global SpectralXyzLms, SpectralLmsLab

    lms := SpectralMulMatVec(SpectralXyzLms, xyz)
    return SpectralMulMatVec(SpectralLmsLab, [SpectralCbrt(lms[1]), SpectralCbrt(lms[2]), SpectralCbrt(lms[3])])
}

SpectralOklabToXyz(lab)
{
    global SpectralLabLms, SpectralLmsXyz

    lms := SpectralMulMatVec(SpectralLabLms, lab)
    return SpectralMulMatVec(SpectralLmsXyz, [lms[1] ** 3, lms[2] ** 3, lms[3] ** 3])
}

SpectralLrgbToOklab(lrgb)
{
    global SpectralRgbXyz

    return SpectralXyzToOklab(SpectralMulMatVec(SpectralRgbXyz, lrgb))
}

; atan2 (AutoHotkey only has ATan): angle in radians of the point (x, y)
SpectralAtan2(y, x)
{
    static pi := 3.141592653589793

    if (x > 0)
        return ATan(y / x)
    if (x < 0)
        return (y >= 0) ? ATan(y / x) + pi : ATan(y / x) - pi
    if (y > 0)
        return pi / 2
    return (y < 0) ? -pi / 2 : 0
}

; ---- small helpers ---------------------------------------------------------------------------------------
SpectralDot(a, b)
{
    sum := 0
    Loop a.Length
        sum += a[A_Index] * b[A_Index]
    return sum
}

SpectralMulMatVec(m, v)
{
    return [SpectralDot(m[1], v), SpectralDot(m[2], v), SpectralDot(m[3], v)]
}

SpectralUncompand(x)
{
    return (x > 0.04045) ? ((x + 0.055) / 1.055) ** 2.4 : x / 12.92
}

SpectralCompand(x)
{
    return (x > 0.0031308) ? 1.055 * x ** (1 / 2.4) - 0.055 : x * 12.92
}

; linear RGB -> three bytes 0..255 (sRGB), rounded
SpectralToBytes(lrgb)
{
    out := []
    for v in lrgb
        out.Push(Max(0, Min(255, Round(SpectralCompand(v) * 255))))
    return out
}
