; =====================================================================
; PadRender.ahk  -  GDI+ rendering of the water/opacity pads (Big and Mini)
; Included by the main script (#Include). Do not run it on its own.
;   - GDI+ start/stop, SVG "DropLevel" relief (img\DropLevel.svg)
;   - pad surface lifecycle (CreatePadSurface / DestroyPadSurface)
;   - pad drawing (RenderPadSurfaceGdip) and the Big / Mini wrappers
;   - pad shape (CoinsArrondisA.svg): rounded outline, 1 px light outline and drop shadow
; No UIA / Rebelle access here: only drawing.
; Shared globals read from the main script: PadBandCount, OpacityMaxAtTop,
;   GlobalColorBase, LastGlobalKey, MiniPadRenderCache, MiniPadLastRender.
; Helpers called from the main script: NormalizeHexColor, GetStickyBackground.
; =====================================================================

global DropLevelSvgFile := A_ScriptDir . "\img\DropLevel.svg"
global PadGdipToken := 0
; Zones of a Sticky pad (percent of the pad width): origin | result | influence.
global PadOriginPct := 35               ; the borders never move: origin 0-35, result 35-70, influence 70-100
global PadResultEndPct := 70            ; (no influence yet: the result extends from 35 to 100)

; Zone of a Sticky pad at a horizontal position (percent of the pad width): "origin", "result" or "influence".
; Without an influence the result extends to the right edge.
PadZoneAt(pct, hasInfluence)
{
    if (pct < PadOriginPct)
        return "origin"
    if (!hasInfluence || pct < PadResultEndPct)
        return "result"
    return "influence"
}
global DropLevelSvgData := ""
global DropLevelSvgPaths := Map()

; ---- Pad shape, outline and shadow (see "Pad shape" below) ------------------------------------
global PadShapeSvgFile := A_ScriptDir . "\img\CoinsArrondisA.svg"
global PadContourColor := "acacac"      ; the 1 px outline of a pad (opaque)
global PadShadowAlpha := 0.13         ; opacity of the shadow at the edge of the pad (0 to 1)
global PadShadowPower := 2.0            ; fall-off: 1 = linear, 2 = softer, 3 = shorter
global PadShapePixelOffset := 4         ; GDI+ pixel offset mode of the outline and shadow (4 = half pixel; try 3 if the outline looks blurred)
global PadDrawHighlight := true         ; false = do not draw the white highlight path of DropLevel.svg
global PadShapeDataCache := Map()       ; parsed shape files, by path
global PadShapePaths := Map()           ; outline axis path, by shape file and size
global PadShadowCache := Map()          ; shadow layer (Buffer), by shape file and size

EnsurePadGdipStarted()
{
    global PadGdipToken
    static exitHandlerRegistered := false

    if (PadGdipToken)
        return
    startupInput := Buffer(A_PtrSize = 8 ? 24 : 16, 0)
    NumPut("UInt", 1, startupInput, 0)
    token := 0
    status := DllCall("gdiplus\GdiplusStartup", "Ptr*", &token
        , "Ptr", startupInput, "Ptr", 0, "UInt")
    if (status != 0 || !token)
        throw Error("Could not initialize GDI+ for pad rendering. Status: " . status)
    PadGdipToken := token
    if (!exitHandlerRegistered) {
        OnExit(ShutdownPadGdip)
        exitHandlerRegistered := true
    }
}

ShutdownPadGdip(*)
{
    global PadGdipToken, DropLevelSvgPaths, PadShapePaths, PadShadowCache

    for size, paths in DropLevelSvgPaths {
        if (paths.colorPath)
            DllCall("gdiplus\GdipDeletePath", "Ptr", paths.colorPath, "UInt")
        if (paths.highlightPath)
            DllCall("gdiplus\GdipDeletePath", "Ptr", paths.highlightPath, "UInt")
    }
    DropLevelSvgPaths := Map()
    for size, path in PadShapePaths {
        if (path)
            DllCall("gdiplus\GdipDeletePath", "Ptr", path, "UInt")
    }
    PadShapePaths := Map()
    PadShadowCache := Map()
    if (PadGdipToken) {
        DllCall("gdiplus\GdiplusShutdown", "Ptr", PadGdipToken)
        PadGdipToken := 0
    }
}

GetDropLevelSvgData()
{
    global DropLevelSvgFile, DropLevelSvgData

    if IsObject(DropLevelSvgData)
        return DropLevelSvgData
    if !FileExist(DropLevelSvgFile)
        throw Error("Could not find the pad relief SVG: " . DropLevelSvgFile)

    source := FileRead(DropLevelSvgFile, "UTF-8")
    source := RegExReplace(source, "is)^\s*<\?xml\b[^?]*\?>", "")
    source := RegExReplace(source, "is)<!DOCTYPE\b[^>]*>", "")
    xml := ComObject("Msxml2.DOMDocument.6.0")
    xml.async := false
    xml.resolveExternals := false
    xml.validateOnParse := false
    if !xml.loadXML(source)
        throw Error("Could not parse the pad relief SVG: " . xml.parseError.reason)

    paths := xml.selectNodes("//*[local-name()='path']")
    gradients := xml.selectNodes("//*[local-name()='linearGradient']")
    if (paths.length != 2 || gradients.length != 1)
        throw Error("DropLevel.svg must contain two paths and one linear gradient.")

    colorPath := paths.item(0)
    highlightPath := paths.item(1)
    colorStyle := String(colorPath.getAttribute("style"))
    highlightStyle := String(highlightPath.getAttribute("style"))
    if !InStr(colorStyle, "url(") || !InStr(StrLower(highlightStyle), "fill:white")
        throw Error("DropLevel.svg path order or fills are not supported.")

    gradient := gradients.item(0)
    stops := gradient.selectNodes("./*[local-name()='stop']")
    if (stops.length != 2)
        throw Error("DropLevel.svg must have exactly two gradient stops.")
    firstOffset := Float(stops.item(0).getAttribute("offset"))
    lastOffset := Float(stops.item(1).getAttribute("offset"))
    if (firstOffset != 0 || lastOffset != 1)
        throw Error("DropLevel.svg gradient stops must be at offsets 0 and 1.")
    firstStyle := String(stops.item(0).getAttribute("style"))
    lastStyle := String(stops.item(1).getAttribute("style"))
    if !RegExMatch(firstStyle, "i)stop-opacity\s*:\s*([0-9.]+)", &firstOpacityMatch)
        throw Error("DropLevel.svg first gradient stop has no supported opacity.")
    if !RegExMatch(lastStyle, "i)stop-opacity\s*:\s*([0-9.]+)", &lastOpacityMatch)
        throw Error("DropLevel.svg last gradient stop has no supported opacity.")
    firstOpacity := Float(firstOpacityMatch[1])
    lastOpacity := Float(lastOpacityMatch[1])
    if (firstOpacity < 0 || firstOpacity > 1 || lastOpacity < 0 || lastOpacity > 1)
        throw Error("DropLevel.svg gradient opacity must be between 0 and 1.")
    ; the white highlight: its opacity (fill-opacity and / or opacity, style or attribute; 1 when none)
    highlightOpacity := GetSvgOpacity(highlightPath, highlightStyle, "fill-opacity")
        * GetSvgOpacity(highlightPath, highlightStyle, "opacity")

    viewBoxParts := StrSplit(Trim(RegExReplace(
        StrReplace(String(xml.documentElement.getAttribute("viewBox")), ",", " "), "\s+", " ")), " ")
    if (viewBoxParts.Length != 4)
        throw Error("DropLevel.svg has an invalid viewBox.")
    viewX := Float(viewBoxParts[1]), viewY := Float(viewBoxParts[2])
    viewWidth := Float(viewBoxParts[3]), viewHeight := Float(viewBoxParts[4])
    if (viewWidth <= 0 || viewHeight <= 0)
        throw Error("DropLevel.svg viewBox dimensions must be positive.")

    gradientTransform := String(gradient.getAttribute("gradientTransform"))
    gradientMatrix := gradientTransform != "" ? ParseSvgMatrix(gradientTransform) : [1, 0, 0, 1, 0, 0]
    DropLevelSvgData := {
        colorPathData: String(colorPath.getAttribute("d")),
        colorPathTransforms: GetSvgPathTransforms(colorPath),
        highlightPathData: String(highlightPath.getAttribute("d")),
        highlightPathTransforms: GetSvgPathTransforms(highlightPath),
        viewX: viewX,
        viewY: viewY,
        viewWidth: viewWidth,
        viewHeight: viewHeight,
        gradientX1: Float(gradient.getAttribute("x1")),
        gradientY1: Float(gradient.getAttribute("y1")),
        gradientX2: Float(gradient.getAttribute("x2")),
        gradientY2: Float(gradient.getAttribute("y2")),
        gradientMatrix: gradientMatrix,
        gradientAlpha1: Round(firstOpacity * 255),
        gradientAlpha2: Round(lastOpacity * 255),
        highlightAlpha: Round(highlightOpacity * 255)
    }
    return DropLevelSvgData
}

; Opacity property (0..1) of an SVG node: from its style first, then its attribute; 1 when absent.
; Throws when the value is not a number between 0 and 1.
GetSvgOpacity(node, style, name)
{
    if RegExMatch(style, "i)(?:^|;)\s*" . name . "\s*:\s*([^;]+)", &m)
        text := Trim(m[1])
    else
        text := Trim(String(node.getAttribute(name)))
    if (text = "")
        return 1
    if (!IsNumber(text) || Float(text) < 0 || Float(text) > 1)
        throw Error("DropLevel.svg highlight " . name . " must be between 0 and 1.")
    return Float(text)
}

GetSvgPathTransforms(pathNode)
{
    transforms := []
    parent := pathNode.parentNode
    while (IsObject(parent) && parent.nodeType = 1) {
        transformText := String(parent.getAttribute("transform"))
        if (transformText != "")
            transforms.Push(ParseSvgMatrix(transformText))
        parent := parent.parentNode
    }
    return transforms
}

ParseSvgMatrix(text)
{
    if !RegExMatch(text, "i)matrix\(([^)]+)\)", &match)
        throw Error("Unsupported SVG transform: " . text)
    parts := StrSplit(StrReplace(match[1], " ", ""), ",")
    if (parts.Length != 6)
        throw Error("Invalid SVG matrix transform: " . text)
    return [Float(parts[1]), Float(parts[2]), Float(parts[3])
        , Float(parts[4]), Float(parts[5]), Float(parts[6])]
}

TransformSvgPoint(x, y, transforms, map)
{
    for matrix in transforms {
        transformedX := matrix[1] * x + matrix[3] * y + matrix[5]
        transformedY := matrix[2] * x + matrix[4] * y + matrix[6]
        x := transformedX, y := transformedY
    }
    return {x: map.offsetX + x * map.scale, y: map.offsetY + y * map.scale}
}

CreateDropLevelSvgPath(pathData, transforms, map)
{
    path := 0
    status := DllCall("gdiplus\GdipCreatePath", "Int", 0, "Ptr*", &path, "UInt")
    if (status != 0 || !path)
        throw Error("Could not create a GDI+ path for DropLevel.svg. Status: " . status)

    try {
        data := StrReplace(pathData, ",", " ")
        data := RegExReplace(data, "([A-Za-z])", " $1 ")
        tokens := StrSplit(Trim(RegExReplace(data, "\s+", " ")), " ")
        index := 1
        activeFigure := false
        currentX := 0, currentY := 0

        while (index <= tokens.Length) {
            command := tokens[index]
            index += 1
            if (command = "M") {
                if (activeFigure)
                    throw Error("DropLevel.svg path has an unclosed figure.")
                point := TransformSvgPoint(Float(tokens[index]), Float(tokens[index + 1]), transforms, map)
                index += 2
                EnsurePadGdipStatus(DllCall("gdiplus\GdipStartPathFigure", "Ptr", path, "UInt")
                    , "start SVG path figure")
                currentX := point.x, currentY := point.y
                activeFigure := true
            } else if (command = "C") {
                if (!activeFigure)
                    throw Error("DropLevel.svg cubic curve has no starting point.")
                control1 := TransformSvgPoint(Float(tokens[index]), Float(tokens[index + 1]), transforms, map)
                control2 := TransformSvgPoint(Float(tokens[index + 2]), Float(tokens[index + 3]), transforms, map)
                endpoint := TransformSvgPoint(Float(tokens[index + 4]), Float(tokens[index + 5]), transforms, map)
                index += 6
                EnsurePadGdipStatus(DllCall("gdiplus\GdipAddPathBezier", "Ptr", path
                    , "Float", currentX, "Float", currentY
                    , "Float", control1.x, "Float", control1.y
                    , "Float", control2.x, "Float", control2.y
                    , "Float", endpoint.x, "Float", endpoint.y, "UInt")
                    , "add SVG cubic curve")
                currentX := endpoint.x, currentY := endpoint.y
            } else if (command = "Z") {
                if (!activeFigure)
                    throw Error("DropLevel.svg closes a path with no active figure.")
                EnsurePadGdipStatus(DllCall("gdiplus\GdipClosePathFigure", "Ptr", path, "UInt")
                    , "close SVG path figure")
                activeFigure := false
            } else {
                throw Error("Unsupported SVG path command in DropLevel.svg: " . command)
            }
        }
        if (activeFigure)
            throw Error("DropLevel.svg contains an unclosed path.")
        return path
    } catch as err {
        DllCall("gdiplus\GdipDeletePath", "Ptr", path, "UInt")
        throw err
    }
}

; flipHighlight: the white highlight mirrored top / bottom (option "Max opacity at top": the light stays on the
; light bands). Cached per size and direction.
GetDropLevelSvgPaths(size, flipHighlight := false)
{
    global DropLevelSvgPaths

    cacheKey := size . "|" . (flipHighlight ? 1 : 0)
    if DropLevelSvgPaths.Has(cacheKey)
        return DropLevelSvgPaths[cacheKey]

    data := GetDropLevelSvgData()
    border := 1
    inner := size - 2 * border
    if (inner < 1)
        throw Error("Pad size is too small for its border.")
    scale := Min(inner / data.viewWidth, inner / data.viewHeight)
    map := {
        scale: scale,
        offsetX: border + (inner - data.viewWidth * scale) / 2 - data.viewX * scale,
        offsetY: border + (inner - data.viewHeight * scale) / 2 - data.viewY * scale
    }

    colorPath := CreateDropLevelSvgPath(data.colorPathData, data.colorPathTransforms, map)
    highlightPath := 0
    try {
        highlightPath := CreateDropLevelSvgPath(data.highlightPathData, data.highlightPathTransforms, map)
        if (flipHighlight)
            FlipPathVertically(highlightPath, colorPath)
        gradientTransforms := [data.gradientMatrix]
        for transform in data.colorPathTransforms
            gradientTransforms.Push(transform)
        gradientStart := TransformSvgPoint(data.gradientX1, data.gradientY1, gradientTransforms, map)
        gradientEnd := TransformSvgPoint(data.gradientX2, data.gradientY2, gradientTransforms, map)
        paths := {
            colorPath: colorPath,
            highlightPath: highlightPath,
            gradientStart: gradientStart,
            gradientEnd: gradientEnd,
            alpha1: data.gradientAlpha1,
            alpha2: data.gradientAlpha2,
            highlightAlpha: data.highlightAlpha
        }
        DropLevelSvgPaths[cacheKey] := paths
        return paths
    } catch as err {
        if (highlightPath)
            DllCall("gdiplus\GdipDeletePath", "Ptr", highlightPath, "UInt")
        DllCall("gdiplus\GdipDeletePath", "Ptr", colorPath, "UInt")
        throw err
    }
}

; Mirrors a GDI+ path top / bottom around the vertical center of axisPath (the drop: symmetric itself).
FlipPathVertically(path, axisPath)
{
    bounds := Buffer(16, 0)
    EnsurePadGdipStatus(DllCall("gdiplus\GdipGetPathWorldBounds", "Ptr", axisPath, "Ptr", bounds
        , "Ptr", 0, "Ptr", 0, "UInt"), "measure the drop")
    centerY := NumGet(bounds, 4, "Float") + NumGet(bounds, 12, "Float") / 2
    matrix := 0
    EnsurePadGdipStatus(DllCall("gdiplus\GdipCreateMatrix2", "Float", 1, "Float", 0, "Float", 0, "Float", -1
        , "Float", 0, "Float", 2 * centerY, "Ptr*", &matrix, "UInt"), "create the highlight mirror")
    try {
        EnsurePadGdipStatus(DllCall("gdiplus\GdipTransformPath", "Ptr", path, "Ptr", matrix, "UInt")
            , "mirror the highlight")
    } finally {
        DllCall("gdiplus\GdipDeleteMatrix", "Ptr", matrix, "UInt")
    }
}

; =====================================================================
; Pad shape (CoinsArrondisA.svg): rounded outline + drop shadow
; The SVG holds ONE closed path: the outer edge of the pad (1 px outline included), a square with
; rounded corners (absolute M L H V C Z, flattened transforms). Its viewBox is larger than the
; path: the free border around it is the room of the shadow, in proportion to the pad.
;   - the path scaled to the pad size is the outer edge of the pad;
;   - the same path scaled to the pad inset by half a pixel is the AXIS of the 1 px outline
;     (the outline is stroked on it) and the clip of the pad content;
;   - the shadow is computed here (stacked strokes of decreasing opacity), once per pad size.
; The window of a pad is (size + 2 * margin) pixels wide: margin = PadShadowMargin(size).
; =====================================================================

; Reads and parses the shape once. Throws an Error with a readable message when the file is
; missing or unusable.
GetPadShapeData(file := "")
{
    global PadShapeSvgFile, PadShapeDataCache

    if (file = "")
        file := PadShapeSvgFile
    if PadShapeDataCache.Has(file)
        return PadShapeDataCache[file]
    if !FileExist(file)
        throw Error("Could not find the shape SVG: " . file)

    source := FileRead(file, "UTF-8")
    if RegExMatch(source, "i)\btransform\s*=")
        throw Error("A shape SVG must have flattened transforms (no transform attribute).")
    if !RegExMatch(source, 'i)\bviewBox\s*=\s*"([^"]+)"', &viewBoxMatch)
        throw Error("A shape SVG has no viewBox.")
    viewParts := StrSplit(Trim(RegExReplace(StrReplace(viewBoxMatch[1], ",", " "), "\s+", " ")), " ")
    if (viewParts.Length != 4)
        throw Error("A shape SVG has an invalid viewBox.")
    viewX := Float(viewParts[1]), viewY := Float(viewParts[2])
    viewW := Float(viewParts[3]), viewH := Float(viewParts[4])
    if (viewW <= 0 || viewH <= 0)
        throw Error("A shape SVG viewBox dimensions must be positive.")
    if !RegExMatch(source, 'is)<path\b[^>]*?\sd\s*=\s*"([^"]*)"', &pathMatch)
        throw Error("A shape SVG has no path.")

    ops := ParseSvgPathOps(pathMatch[1])
    minX := "", minY := "", maxX := "", maxY := ""
    for op in ops {
        if (op[1] = "M" || op[1] = "Z")
            continue
        index := 2
        while (index < op.Length) {
            px := op[index], py := op[index + 1]
            if (minX = "" || px < minX)
                minX := px
            if (maxX = "" || px > maxX)
                maxX := px
            if (minY = "" || py < minY)
                minY := py
            if (maxY = "" || py > maxY)
                maxY := py
            index += 2
        }
    }
    if (minX = "")
        throw Error("A shape SVG path is empty.")
    width := maxX - minX, height := maxY - minY
    if (width <= 0 || height <= 0)
        throw Error("A shape SVG path has no size.")

    ; free room between the path and the viewBox (smallest side), in SVG units
    marginUnits := Max(0, Min(minX - viewX, minY - viewY
        , viewX + viewW - maxX, viewY + viewH - maxY))
    data := {ops: ops, minX: minX, minY: minY, width: width, height: height
        , isSquare: Abs(width - height) <= width * 0.01, marginUnits: marginUnits}
    PadShapeDataCache[file] := data
    return data
}

; Pixels of shadow on each side of a shape of this size (0 = no room in the SVG).
; file = "" means the pad shape; the dot passes its own file.
PadShadowMargin(size, file := "")
{
    data := GetPadShapeData(file)
    return Max(0, Round(data.marginUnits * size / data.width))
}

; The shape as a GDI+ path whose bounding square is (left, top, side x side).
CreatePadShapePath(data, left, top, side)
{
    if (!data.isSquare)
        throw Error("The SVG used for a pad or a dot must be a square.")
    path := 0
    EnsurePadGdipStatus(DllCall("gdiplus\GdipCreatePath", "Int", 0, "Ptr*", &path, "UInt")
        , "create the pad shape path")
    try {
        scale := side / data.width
        for op in data.ops {
            kind := op[1]
            if (kind = "M") {
                DllCall("gdiplus\GdipStartPathFigure", "Ptr", path, "UInt")
            } else if (kind = "L") {
                EnsurePadGdipStatus(DllCall("gdiplus\GdipAddPathLine", "Ptr", path
                    , "Float", left + (op[2] - data.minX) * scale, "Float", top + (op[3] - data.minY) * scale
                    , "Float", left + (op[4] - data.minX) * scale, "Float", top + (op[5] - data.minY) * scale
                    , "UInt"), "add a pad shape line")
            } else if (kind = "C") {
                EnsurePadGdipStatus(DllCall("gdiplus\GdipAddPathBezier", "Ptr", path
                    , "Float", left + (op[2] - data.minX) * scale, "Float", top + (op[3] - data.minY) * scale
                    , "Float", left + (op[4] - data.minX) * scale, "Float", top + (op[5] - data.minY) * scale
                    , "Float", left + (op[6] - data.minX) * scale, "Float", top + (op[7] - data.minY) * scale
                    , "Float", left + (op[8] - data.minX) * scale, "Float", top + (op[9] - data.minY) * scale
                    , "UInt"), "add a pad shape curve")
            } else {
                DllCall("gdiplus\GdipClosePathFigure", "Ptr", path, "UInt")
            }
        }
        return path
    } catch as err {
        DllCall("gdiplus\GdipDeletePath", "Ptr", path, "UInt")
        throw err
    }
}

; A capsule (label) shape stretched to w x h: the scale comes from the SHORT side (the height of a
; horizontal capsule, the width of a vertical one), so the rounded ends keep their curve; every point
; beyond the middle of the long side is then moved by the difference of length.
CreateCapsulePath(data, left, top, w, h, vertical := false)
{
    path := 0
    EnsurePadGdipStatus(DllCall("gdiplus\GdipCreatePath", "Int", 0, "Ptr*", &path, "UInt")
        , "create the label shape path")
    try {
        if (vertical) {
            scale := w / data.width
            extra := Max(h, w + 1) - data.height * scale
        } else {
            scale := h / data.height
            extra := Max(w, h + 1) - data.width * scale
        }
        midX := data.minX + data.width / 2
        midY := data.minY + data.height / 2
        for op in data.ops {
            kind := op[1]
            if (kind = "M") {
                DllCall("gdiplus\GdipStartPathFigure", "Ptr", path, "UInt")
            } else if (kind = "L" || kind = "C") {
                pts := []
                index := 2
                while (index < op.Length) {
                    px := op[index], py := op[index + 1]
                    x := left + (px - data.minX) * scale
                    y := top + (py - data.minY) * scale
                    if (vertical) {
                        if (py > midY)
                            y += extra
                    } else if (px > midX) {
                        x += extra
                    }
                    pts.Push(x, y)
                    index += 2
                }
                if (kind = "L") {
                    EnsurePadGdipStatus(DllCall("gdiplus\GdipAddPathLine", "Ptr", path
                        , "Float", pts[1], "Float", pts[2], "Float", pts[3], "Float", pts[4]
                        , "UInt"), "add a label shape line")
                } else {
                    EnsurePadGdipStatus(DllCall("gdiplus\GdipAddPathBezier", "Ptr", path
                        , "Float", pts[1], "Float", pts[2], "Float", pts[3], "Float", pts[4]
                        , "Float", pts[5], "Float", pts[6], "Float", pts[7], "Float", pts[8]
                        , "UInt"), "add a label shape curve")
                }
            } else {
                DllCall("gdiplus\GdipClosePathFigure", "Ptr", path, "UInt")
            }
        }
        return path
    } catch as err {
        DllCall("gdiplus\GdipDeletePath", "Ptr", path, "UInt")
        throw err
    }
}

; Axis of the 1 px outline (the shape inset by half a pixel), cached by pad size, in pad coordinates.
GetPadShapeAxis(size, file := "")
{
    global PadShapePaths, PadShapeSvgFile

    if (file = "")
        file := PadShapeSvgFile
    key := file . "|" . size
    if PadShapePaths.Has(key)
        return PadShapePaths[key]
    if (size < 4)
        throw Error("Shape size is too small for its outline.")
    EnsurePadGdipStarted()
    path := CreatePadShapePath(GetPadShapeData(file), 0.5, 0.5, size - 1)
    PadShapePaths[key] := path
    return path
}

; The shadow layer of a pad: a (size + 2 * margin) square, premultiplied 32-bit pixels, built once
; per size. Transparent inside the pad (so the opacity bands stay readable), black fading out
; to nothing over `margin` pixels outside it.
GetPadShadowBuffer(size, file := "", alpha := "", power := "")
{
    global PadShadowCache, PadShapeSvgFile

    if (file = "")
        file := PadShapeSvgFile
    key := file . "|" . size
    if PadShadowCache.Has(key)
        return PadShadowCache[key]
    buf := BuildPadShadow(size, PadShadowMargin(size, file), file, alpha, power)
    PadShadowCache[key] := buf
    return buf
}

BuildPadShadow(size, margin, file := "", alpha := "", power := "")
{
    global PadShadowAlpha, PadShadowPower, PadShapePixelOffset

    if (alpha = "")
        alpha := PadShadowAlpha
    if (power = "")
        power := PadShadowPower
    win := size + 2 * margin
    buf := Buffer(win * win * 4, 0)
    if (margin < 1)
        return buf

    EnsurePadGdipStarted()
    data := GetPadShapeData(file)
    axis := GetPadShapeAxis(size, file)
    outline := CreatePadShapePath(data, 0, 0, size)
    bitmap := 0, graphics := 0, pen := 0
    try {
        EnsurePadGdipStatus(DllCall("gdiplus\GdipCreateBitmapFromScan0", "Int", win, "Int", win
            , "Int", win * 4, "Int", 0x000E200B, "Ptr", buf.Ptr, "Ptr*", &bitmap, "UInt")
            , "wrap the pad shadow bitmap")
        EnsurePadGdipStatus(DllCall("gdiplus\GdipGetImageGraphicsContext", "Ptr", bitmap
            , "Ptr*", &graphics, "UInt"), "create a pad shadow graphics context")
        EnsurePadGdipStatus(DllCall("gdiplus\GdipSetCompositingMode", "Ptr", graphics
            , "Int", 0, "UInt"), "set pad shadow composition")
        EnsurePadGdipStatus(DllCall("gdiplus\GdipSetSmoothingMode", "Ptr", graphics
            , "Int", 4, "UInt"), "enable antialiasing for the pad shadow")
        EnsurePadGdipStatus(DllCall("gdiplus\GdipSetPixelOffsetMode", "Ptr", graphics
            , "Int", PadShapePixelOffset, "UInt"), "set pad shadow pixel alignment")
        EnsurePadGdipStatus(DllCall("gdiplus\GdipTranslateWorldTransform", "Ptr", graphics
            , "Float", margin, "Float", margin, "Int", 0, "UInt"), "offset the pad shadow")
        ; Nothing is drawn inside the pad (CombineModeExclude). The clip edge is not antialiased,
        ; but it lies under the 1 px outline, which is drawn over it with each render.
        EnsurePadGdipStatus(DllCall("gdiplus\GdipSetClipPath", "Ptr", graphics
            , "Ptr", axis, "Int", 4, "UInt"), "keep the pad itself free of shadow")
        EnsurePadGdipStatus(DllCall("gdiplus\GdipCreatePen1", "UInt", 0xFF000000, "Float", 1
            , "Int", 0, "Ptr*", &pen, "UInt"), "create the pad shadow pen")
        DllCall("gdiplus\GdipSetPenLineJoin", "Ptr", pen, "Int", 2, "UInt")

        ; Stacked strokes of the outline, from the widest to the narrowest. A pixel at distance d
        ; from the pad edge is covered by every stroke wider than d: the opacity of each stroke is
        ; chosen so that the stack gives the wanted profile  PadShadowAlpha * (1 - d / margin) ^ power.
        layers := Min(40, margin * 4)
        targets := []
        Loop layers
            targets.Push(alpha * (1 - (A_Index - 0.5) / layers) ** power)
        outerTarget := 0
        Loop layers {
            band := layers - A_Index + 1                  ; layers, layers - 1, ... 1
            target := targets[band]
            alpha := Round(Max(0, 1 - (1 - target) / (1 - outerTarget)) * 255)
            outerTarget := target
            if (alpha < 1)
                continue
            DllCall("gdiplus\GdipSetPenColor", "Ptr", pen, "UInt", alpha << 24, "UInt")
            DllCall("gdiplus\GdipSetPenWidth", "Ptr", pen, "Float", 2 * band * margin / layers, "UInt")
            EnsurePadGdipStatus(DllCall("gdiplus\GdipDrawPath", "Ptr", graphics, "Ptr", pen
                , "Ptr", outline, "UInt"), "draw the pad shadow")
        }
    } finally {
        if (pen)
            DllCall("gdiplus\GdipDeletePen", "Ptr", pen, "UInt")
        if (graphics)
            DllCall("gdiplus\GdipDeleteGraphics", "Ptr", graphics, "UInt")
        if (bitmap)
            DllCall("gdiplus\GdipDisposeImage", "Ptr", bitmap, "UInt")
        DllCall("gdiplus\GdipDeletePath", "Ptr", outline, "UInt")
    }
    return buf
}

; =====================================================================
; Logos (category icons): an SVG with SEVERAL paths, each with its own fill color
; Same conventions as the other SVG files: absolute M L H V C Z, flattened transforms, no arcs.
; Paths made of two contours (an outline ring) are filled "alternate" (even-odd), which is what GDI+
; does by default and what the SVG asks for, so the holes come out right.
; =====================================================================
global IconDataCache := Map()           ; file -> parsed logo

; Reads a logo once: {paths: [{ops, color}], minX, minY, width, height} (the box of all its paths).
GetIconData(file)
{
    global IconDataCache

    if IconDataCache.Has(file)
        return IconDataCache[file]
    if !FileExist(file)
        throw Error("Could not find the logo: " . file)
    source := FileRead(file, "UTF-8")
    if RegExMatch(source, "i)\btransform\s*=")
        throw Error("A logo SVG must have flattened transforms: " . file)

    paths := []
    minX := "", minY := "", maxX := "", maxY := ""
    pos := 1
    while RegExMatch(source, "is)<path\b([^>]*)>", &m, pos) {
        pos := m.Pos + m.Len
        attrs := m[1]
        if !RegExMatch(attrs, 'i)(?:^|\s)d\s*=\s*"([^"]*)"', &dm)
            continue
        ops := ParseSvgPathOps(dm[1])
        for op in ops {
            if (op[1] = "M" || op[1] = "Z")
                continue
            index := 2
            while (index < op.Length) {
                px := op[index], py := op[index + 1]
                if (minX = "" || px < minX)
                    minX := px
                if (maxX = "" || px > maxX)
                    maxX := px
                if (minY = "" || py < minY)
                    minY := py
                if (maxY = "" || py > maxY)
                    maxY := py
                index += 2
            }
        }
        paths.Push({ops: ops, color: SvgFillColor(attrs)})
    }
    if (!paths.Length)
        throw Error("The logo has no path: " . file)
    width := maxX - minX, height := maxY - minY
    if (width <= 0 || height <= 0)
        throw Error("The logo has no size: " . file)
    data := {paths: paths, minX: minX, minY: minY, width: width, height: height}
    IconDataCache[file] := data
    return data
}

; "RRGGBB" fill color of a <path> (style fill:rgb(...) or fill:#rrggbb, or a fill="#rrggbb" attribute); black if none.
SvgFillColor(attrs)
{
    if RegExMatch(attrs, "i)fill\s*:\s*rgb\(\s*(\d+)\s*,\s*(\d+)\s*,\s*(\d+)\s*\)", &c)
        return Format("{:02X}{:02X}{:02X}", Min(255, Integer(c[1])), Min(255, Integer(c[2])), Min(255, Integer(c[3])))
    if RegExMatch(attrs, "i)fill\s*:\s*#([0-9a-f]{6})", &c)
        return StrUpper(c[1])
    if RegExMatch(attrs, 'i)\bfill\s*=\s*"#([0-9a-f]{6})"', &c)
        return StrUpper(c[1])
    return "000000"
}

; A GDI+ path (even-odd) from parsed path operations: x' = tx + x * scale, y' = ty + y * scale.
CreateOpsPath(ops, scale, tx, ty)
{
    path := 0
    EnsurePadGdipStatus(DllCall("gdiplus\GdipCreatePath", "Int", 0, "Ptr*", &path, "UInt")
        , "create a logo path")
    try {
        for op in ops {
            kind := op[1]
            if (kind = "M") {
                DllCall("gdiplus\GdipStartPathFigure", "Ptr", path, "UInt")
            } else if (kind = "L" || kind = "C") {
                pts := []
                index := 2
                while (index < op.Length) {
                    pts.Push(tx + op[index] * scale, ty + op[index + 1] * scale)
                    index += 2
                }
                if (kind = "L") {
                    EnsurePadGdipStatus(DllCall("gdiplus\GdipAddPathLine", "Ptr", path
                        , "Float", pts[1], "Float", pts[2], "Float", pts[3], "Float", pts[4]
                        , "UInt"), "add a logo line")
                } else {
                    EnsurePadGdipStatus(DllCall("gdiplus\GdipAddPathBezier", "Ptr", path
                        , "Float", pts[1], "Float", pts[2], "Float", pts[3], "Float", pts[4]
                        , "Float", pts[5], "Float", pts[6], "Float", pts[7], "Float", pts[8]
                        , "UInt"), "add a logo curve")
                }
            } else {
                DllCall("gdiplus\GdipClosePathFigure", "Ptr", path, "UInt")
            }
        }
        return path
    } catch as err {
        DllCall("gdiplus\GdipDeletePath", "Ptr", path, "UInt")
        throw err
    }
}

EnsurePadGdipStatus(status, action)
{
    if (status != 0)
        throw Error("GDI+ could not " . action . ". Status: " . status)
}

PadColorWithAlpha(hex, alpha)
{
    red := Integer("0x" . SubStr(hex, 1, 2))
    green := Integer("0x" . SubStr(hex, 3, 2))
    blue := Integer("0x" . SubStr(hex, 5, 2))
    return (alpha << 24) | (red << 16) | (green << 8) | blue
}

FillDropLevelSvg(graphics, paths, hex, size, x, width)
{
    if (width <= 0)
        return
    point1 := Buffer(8, 0), point2 := Buffer(8, 0)
    gradientPadding := 0.05
    gradientSpan := 1 + 2 * gradientPadding
    gradientStartStop := gradientPadding / gradientSpan
    gradientEndStop := 1 - gradientStartStop
    gradientX := paths.gradientEnd.x - paths.gradientStart.x
    gradientY := paths.gradientEnd.y - paths.gradientStart.y
    NumPut("Float", paths.gradientStart.x - gradientX * gradientPadding, point1, 0)
    NumPut("Float", paths.gradientStart.y - gradientY * gradientPadding, point1, 4)
    NumPut("Float", paths.gradientEnd.x + gradientX * gradientPadding, point2, 0)
    NumPut("Float", paths.gradientEnd.y + gradientY * gradientPadding, point2, 4)
    
    color1 := PadColorWithAlpha(hex, paths.alpha1)
    color2 := PadColorWithAlpha(hex, paths.alpha2)
    brush := 0
    EnsurePadGdipStatus(DllCall("gdiplus\GdipCreateLineBrush", "Ptr", point1, "Ptr", point2
        , "UInt", color1, "UInt", color2, "Int", 0, "Ptr*", &brush, "UInt")
        , "create the SVG relief gradient")
    try {
        factors := Buffer(16, 0), positions := Buffer(16, 0)
        NumPut("Float", 0, factors, 0), NumPut("Float", 0, positions, 0)
        NumPut("Float", 0, factors, 4), NumPut("Float", gradientStartStop, positions, 4)
        NumPut("Float", 1, factors, 8), NumPut("Float", gradientEndStop, positions, 8)
        NumPut("Float", 1, factors, 12), NumPut("Float", 1, positions, 12)
        EnsurePadGdipStatus(DllCall("gdiplus\GdipSetLineBlend", "Ptr", brush
            , "Ptr", factors, "Ptr", positions, "Int", 4, "UInt")
            , "set the SVG relief gradient stops")
        border := 1
        ; The pad is already clipped to its rounded outline: narrow that clip (intersect), then
        ; give it back as it was (save / restore) instead of resetting it.
        state := 0
        EnsurePadGdipStatus(DllCall("gdiplus\GdipSaveGraphics", "Ptr", graphics
            , "UInt*", &state, "UInt"), "save the pad graphics state")
        try {
            EnsurePadGdipStatus(DllCall("gdiplus\GdipSetClipRectI", "Ptr", graphics
                , "Int", x, "Int", border, "Int", width, "Int", size - 2 * border
                , "Int", 1, "UInt"), "clip the SVG relief")
            EnsurePadGdipStatus(DllCall("gdiplus\GdipFillPath", "Ptr", graphics
                , "Ptr", brush, "Ptr", paths.colorPath, "UInt"), "draw the SVG relief")
        } finally {
            DllCall("gdiplus\GdipRestoreGraphics", "Ptr", graphics, "UInt", state, "UInt")
        }
    } finally {
        if (brush)
            DllCall("gdiplus\GdipDeleteBrush", "Ptr", brush, "UInt")
    }
}

RenderPadSurfaceGdip(surface, tint, newTint := "", influenceTint := "", paletteLayout := false)
{
    global PadBandCount, PadContourColor, PadShapePixelOffset, PadDrawHighlight, OpacityMaxAtTop

    EnsurePadGdipStarted()
    tint := NormalizeHexColor(tint)
    newTint := (newTint = "") ? "" : NormalizeHexColor(newTint)
    influenceTint := (influenceTint = "") ? "" : NormalizeHexColor(influenceTint)
    if (newTint = tint && !(paletteLayout && influenceTint != ""))
        newTint := ""
    if (!paletteLayout)
        influenceTint := ""
    if (newTint = "" && !(paletteLayout && influenceTint != ""))
        influenceTint := ""
    if (paletteLayout && influenceTint != "" && newTint = "")
        newTint := tint
    ; size = the pad itself; the window (and its bitmap) is win = size + 2 * margin wide: the
    ; margin holds the shadow. The pad is drawn in its own coordinates (0..size), shifted by the margin.
    size := surface.size
    margin := surface.margin
    win := surface.win
    border := 1
    inner := size - 2 * border
    if (inner < 1 || PadBandCount < 1)
        throw Error("Invalid pad dimensions or opacity-band count.")
    paths := GetDropLevelSvgPaths(size, OpacityMaxAtTop)
    axis := GetPadShapeAxis(size)
    shadow := GetPadShadowBuffer(size)
    ; Layer 1: the shadow, already transparent where the pad is. The pad is drawn over it.
    DllCall("RtlMoveMemory", "Ptr", surface.bits, "Ptr", shadow.Ptr, "UPtr", win * win * 4)
    bitmap := 0, graphics := 0, pen := 0
    status := DllCall("gdiplus\GdipCreateBitmapFromScan0", "Int", win, "Int", win
        , "Int", win * 4, "Int", 0x000E200B, "Ptr", surface.bits, "Ptr*", &bitmap, "UInt")
    EnsurePadGdipStatus(status, "wrap the layered-window bitmap")
    try {
        EnsurePadGdipStatus(DllCall("gdiplus\GdipGetImageGraphicsContext", "Ptr", bitmap
            , "Ptr*", &graphics, "UInt"), "create a pad graphics context")
        EnsurePadGdipStatus(DllCall("gdiplus\GdipSetCompositingMode", "Ptr", graphics
            , "Int", 0, "UInt"), "set pad alpha composition")
        EnsurePadGdipStatus(DllCall("gdiplus\GdipSetSmoothingMode", "Ptr", graphics
            , "Int", 0, "UInt"), "set pad edge rendering")
        EnsurePadGdipStatus(DllCall("gdiplus\GdipSetPixelOffsetMode", "Ptr", graphics
            , "Int", 3, "UInt"), "set pad pixel alignment")
        EnsurePadGdipStatus(DllCall("gdiplus\GdipTranslateWorldTransform", "Ptr", graphics
            , "Float", margin, "Float", margin, "Int", 0, "UInt"), "offset the pad inside its window")
        ; The content (background, bands, relief) stays inside the rounded outline. This clip is not
        ; antialiased, but its edge is the axis of the 1 px outline drawn last, which covers it.
        EnsurePadGdipStatus(DllCall("gdiplus\GdipSetClipPath", "Ptr", graphics
            , "Ptr", axis, "Int", 0, "UInt"), "clip the pad to its outline")

        bg := GetStickyBackground()
        if (bg != "") {
            bgBrush := 0
            EnsurePadGdipStatus(DllCall("gdiplus\GdipCreateSolidFill", "UInt", PadColorWithAlpha(bg, 255)
                , "Ptr*", &bgBrush, "UInt"), "create background fill")
            try {
                DllCall("gdiplus\GdipFillRectangleI", "Ptr", graphics, "Ptr", bgBrush
                    , "Int", border, "Int", border, "Int", inner, "Int", inner)
            } finally {
                if (bgBrush)
                    DllCall("gdiplus\GdipDeleteBrush", "Ptr", bgBrush, "UInt")
            }
        }

        if (paletteLayout) {
            originEnd := Round(size * PadOriginPct / 100)
            resultEnd := influenceTint != "" ? Round(size * PadResultEndPct / 100) : size - border
        } else {
            originEnd := size // 2
            resultEnd := originEnd
        }
        brush := 0
        EnsurePadGdipStatus(DllCall("gdiplus\GdipCreateSolidFill", "UInt", 0
            , "Ptr*", &brush, "UInt"), "create reusable band brush")
        try {
            Loop PadBandCount {
                band := A_Index - 1
                bandTop := (band * inner + PadBandCount - 1) // PadBandCount
                bandBottom := ((band + 1) * inner + PadBandCount - 1) // PadBandCount
                y := border + bandTop
                height := bandBottom - bandTop
                if (height <= 0)
                    continue
                ; the fullest band sits where the opacity is highest (bottom, or top with "Max opacity at top")
                alpha := Round((OpacityMaxAtTop ? PadBandCount - band : band + 1) * 255 / PadBandCount)

                DllCall("gdiplus\GdipSetSolidFillColor", "Ptr", brush, "UInt", PadColorWithAlpha(tint, alpha))
                if (newTint = "") {
                    DllCall("gdiplus\GdipFillRectangleI", "Ptr", graphics
                        , "Ptr", brush, "Int", border, "Int", y, "Int", inner, "Int", height)
                } else if (influenceTint = "") {
                    DllCall("gdiplus\GdipFillRectangleI", "Ptr", graphics
                        , "Ptr", brush, "Int", border, "Int", y, "Int", originEnd - border, "Int", height)
                    DllCall("gdiplus\GdipSetSolidFillColor", "Ptr", brush, "UInt", PadColorWithAlpha(newTint, alpha))
                    DllCall("gdiplus\GdipFillRectangleI", "Ptr", graphics
                        , "Ptr", brush, "Int", originEnd, "Int", y, "Int", size - border - originEnd, "Int", height)
                } else {
                    DllCall("gdiplus\GdipFillRectangleI", "Ptr", graphics
                        , "Ptr", brush, "Int", border, "Int", y, "Int", originEnd - border, "Int", height)
                    DllCall("gdiplus\GdipSetSolidFillColor", "Ptr", brush, "UInt", PadColorWithAlpha(newTint, alpha))
                    DllCall("gdiplus\GdipFillRectangleI", "Ptr", graphics
                        , "Ptr", brush, "Int", originEnd, "Int", y, "Int", resultEnd - originEnd, "Int", height)
                    DllCall("gdiplus\GdipSetSolidFillColor", "Ptr", brush, "UInt", PadColorWithAlpha(influenceTint, alpha))
                    DllCall("gdiplus\GdipFillRectangleI", "Ptr", graphics
                        , "Ptr", brush, "Int", resultEnd, "Int", y, "Int", size - border - resultEnd, "Int", height)
                }
            }

            EnsurePadGdipStatus(DllCall("gdiplus\GdipSetSmoothingMode", "Ptr", graphics
                , "Int", 4, "UInt"), "enable antialiasing for the SVG")
            if (newTint = "") {
                FillDropLevelSvg(graphics, paths, tint, size, border, inner)
            } else if (influenceTint = "") {
                FillDropLevelSvg(graphics, paths, tint, size, border, originEnd - border)
                FillDropLevelSvg(graphics, paths, newTint, size, originEnd, size - border - originEnd)
            } else {
                FillDropLevelSvg(graphics, paths, tint, size, border, originEnd - border)
                FillDropLevelSvg(graphics, paths, newTint, size, originEnd, resultEnd - originEnd)
                FillDropLevelSvg(graphics, paths, influenceTint, size, resultEnd, size - border - resultEnd)
            }

            if (PadDrawHighlight) {
                DllCall("gdiplus\GdipSetSolidFillColor", "Ptr", brush, "UInt", (paths.highlightAlpha << 24) | 0xFFFFFF)
                DllCall("gdiplus\GdipFillPath", "Ptr", graphics, "Ptr", brush, "Ptr", paths.highlightPath, "UInt")
            }

            ; Last: the 1 px light outline, antialiased, stroked on the axis of the shape (half a
            ; pixel inside the outer edge, so the straight sides are exactly one pixel wide).
            DllCall("gdiplus\GdipResetClip", "Ptr", graphics, "UInt")
            EnsurePadGdipStatus(DllCall("gdiplus\GdipSetSmoothingMode", "Ptr", graphics
                , "Int", 4, "UInt"), "enable antialiasing for the pad outline")
            EnsurePadGdipStatus(DllCall("gdiplus\GdipSetPixelOffsetMode", "Ptr", graphics
                , "Int", PadShapePixelOffset, "UInt"), "set pad outline pixel alignment")
            EnsurePadGdipStatus(DllCall("gdiplus\GdipCreatePen1", "UInt", PadColorWithAlpha(PadContourColor, 255)
                , "Float", 1, "Int", 0, "Ptr*", &pen, "UInt"), "create the pad outline pen")
            DllCall("gdiplus\GdipSetPenLineJoin", "Ptr", pen, "Int", 2, "UInt")
            EnsurePadGdipStatus(DllCall("gdiplus\GdipDrawPath", "Ptr", graphics, "Ptr", pen
                , "Ptr", axis, "UInt"), "draw the pad outline")
        } finally {
            if (pen)
                DllCall("gdiplus\GdipDeletePen", "Ptr", pen, "UInt")
            if (brush)
                DllCall("gdiplus\GdipDeleteBrush", "Ptr", brush, "UInt")
        }
    } finally {
        if (graphics)
            DllCall("gdiplus\GdipDeleteGraphics", "Ptr", graphics, "UInt")
        if (bitmap)
            DllCall("gdiplus\GdipDisposeImage", "Ptr", bitmap, "UInt")
    }
    return true
}

; ---- Big / Mini pad surface: lifecycle -------------------------------------------------------
; A surface = one layered window + its 32-bit alpha bitmap (DIB section) + memory DC.
; Create builds it (and renders it once), Destroy releases every handle.
CreatePadSurface(key, tint, x, y, size)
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
    if !RenderPadSurface(surface, tint) {
        DestroyPadSurface(surface)
        throw Error("Could not render Big Sticky alpha bitmap.")
    }
    return surface
}

DestroyPadSurface(surface)
{
    try surface.gui.Hide()
    try surface.gui.Destroy()
    if (surface.HasOwnProp("hwnd") && DllCall("user32\IsWindow", "Ptr", surface.hwnd, "Int"))
        DllCall("user32\DestroyWindow", "Ptr", surface.hwnd, "Int")
    try DllCall("gdi32\SelectObject", "Ptr", surface.dc, "Ptr", surface.oldBitmap)
    try DllCall("gdi32\DeleteObject", "Ptr", surface.bitmap)
    try DllCall("gdi32\DeleteDC", "Ptr", surface.dc)
}

RenderPadSurface(surface, tint, newTint := "", influenceTint := "", paletteLayout := false)
{
    tint := NormalizeHexColor(tint)
    newTint := (newTint = "") ? "" : NormalizeHexColor(newTint)
    influenceTint := (influenceTint = "") ? "" : NormalizeHexColor(influenceTint)
    if (newTint = tint && !(paletteLayout && influenceTint != ""))
        newTint := ""
    if (!paletteLayout)
        influenceTint := ""
    if (newTint = "" && !(paletteLayout && influenceTint != ""))
        influenceTint := ""
    if (paletteLayout && influenceTint != "" && newTint = "")
        newTint := tint
    bg := GetStickyBackground()
    RenderPadSurfaceGdip(surface, tint, newTint, influenceTint, paletteLayout)
    if !PushXYPadSurface(surface, tint, bg, newTint, influenceTint, paletteLayout)
        return false
    return true
}

RenderXYPadSurface(surface, tint, newTint := "", influenceTint := "", paletteLayout := false)
{
    global MiniPadRenderCache, OpacityMaxAtTop

    tint := NormalizeHexColor(tint)
    newTint := (newTint = "") ? "" : NormalizeHexColor(newTint)
    influenceTint := (influenceTint = "") ? "" : NormalizeHexColor(influenceTint)
    if (newTint = tint && !(paletteLayout && influenceTint != ""))
        newTint := ""
    if (!paletteLayout)
        influenceTint := ""
    if (newTint = "" && !(paletteLayout && influenceTint != ""))
        influenceTint := ""
    if (paletteLayout && influenceTint != "" && newTint = "")
        newTint := tint
    size := surface.size
    win := surface.win          ; the window holds the pad plus its shadow margin
    bg := GetStickyBackground()
    cacheKey := tint . "|" . newTint . "|" . influenceTint . "|" . paletteLayout . "|" . bg . "|" . size . "|" . OpacityMaxAtTop
    if (MiniPadRenderCache.Has(cacheKey)) {
        DllCall("RtlMoveMemory", "Ptr", surface.bits, "Ptr", MiniPadRenderCache[cacheKey]
            , "UPtr", win * win * 4)
        return PushXYPadSurface(surface, tint, bg, newTint, influenceTint, paletteLayout)
    }

    RenderPadSurfaceGdip(surface, tint, newTint, influenceTint, paletteLayout)
    if (MiniPadRenderCache.Count >= 60) {
        for k in MiniPadRenderCache {
            MiniPadRenderCache.Delete(k)
            break
        }
    }
    copy := Buffer(win * win * 4)
    DllCall("RtlMoveMemory", "Ptr", copy, "Ptr", surface.bits, "UPtr", win * win * 4)
    MiniPadRenderCache[cacheKey] := copy
    return PushXYPadSurface(surface, tint, bg, newTint, influenceTint, paletteLayout)
}

PushXYPadSurface(surface, tint, bg, newTint := "", influenceTint := "", paletteLayout := false)
{
    global MiniPadLastRender

    ; surface.x / surface.y = top-left of the pad; the window starts `margin` pixels before it.
    win := surface.win
    blend := Buffer(4, 0)
    NumPut("UChar", 0, blend, 0), NumPut("UChar", 0, blend, 1)
    NumPut("UChar", 255, blend, 2), NumPut("UChar", 1, blend, 3)
    dst := Buffer(8, 0), src := Buffer(8, 0), dim := Buffer(8, 0)
    NumPut("Int", surface.x - surface.margin, dst, 0), NumPut("Int", surface.y - surface.margin, dst, 4)
    NumPut("Int", win, dim, 0), NumPut("Int", win, dim, 4)
    if !DllCall("user32\UpdateLayeredWindow", "Ptr", surface.hwnd, "Ptr", 0
        , "Ptr", dst, "Ptr", dim, "Ptr", surface.dc, "Ptr", src, "UInt", 0
        , "Ptr", blend, "UInt", 2, "Int")
        return false
    surface.tint := tint
    surface.newTint := newTint
    surface.influenceTint := influenceTint
    surface.paletteLayout := paletteLayout
    surface.bg := bg
    if (surface.key = "__mini_pad__")
        MiniPadLastRender := A_TickCount
    return true
}

; =====================================================================
; Command strip (add / edit / delete / spread) drawn from cmd-sticky-mini.svg
; A second file, cmd-sticky-mini-alt.svg, holds the SAME strip with every button in its second
; state (same viewBox, same coordinates, only the colors differ). Both are rendered once per
; scale; each of the 4 horizontal zones of the strip then shows the normal or the alternative
; picture (ComposeCmdStripSurface), so any button can switch state at almost no cost.
; Each SVG must be exported with FLATTENED transforms: only <path> (M L H V C Z, absolute),
; <circle> and <rect> with a plain fill ("fill:rgb(r,g,b)" or "fill:#rrggbb", optional
; "fill-opacity"). Elements are drawn in document order, scaled from the viewBox to the
; strip size, with alpha (layered window, like the pads).
; =====================================================================

global CmdStripSvgFile := A_ScriptDir . "\img\cmd-sticky-mini.svg"
global CmdStripAltSvgFile := A_ScriptDir . "\img\cmd-sticky-mini-alt.svg"
global CmdStripSvgCache := Map()                  ; parsed files, by path
global CmdStripMargins := Map()                   ; strip window hwnd -> pixels of shadow around the strip
global CmdStripShadowCache := Map()               ; shadow layer (Buffer), by strip size and margin

; Pixels of shadow on each side of the command strip: the same as the pads.
CmdStripShadowMargin()
{
    return PadShadowMargin(UiPadSize())
}

; Shadow margin of a strip window (0 for the PNG fallback). The window is larger than the strip by
; this margin on every side: callers that read its position add it to get the strip's own corner.
CmdStripMargin(hwnd)
{
    global CmdStripMargins

    return CmdStripMargins.Has(hwnd) ? CmdStripMargins[hwnd] : 0
}

; Reads and parses the SVG once. Throws an Error with a readable message when the file is
; not usable (the caller then keeps the PNG strip).
GetCmdStripSvgData(file := "")
{
    global CmdStripSvgFile, CmdStripSvgCache

    if (file = "")
        file := CmdStripSvgFile
    if (CmdStripSvgCache.Has(file))
        return CmdStripSvgCache[file]
    text := FileRead(file, "UTF-8")
    if RegExMatch(text, "i)\btransform\s*=")
        throw Error("The SVG still contains a transform: export it with flattened transforms.")
    if !RegExMatch(text, 'i)<svg\b[^>]*\bviewBox\s*=\s*"\s*(\S+)[\s,]+(\S+)[\s,]+(\S+)[\s,]+(\S+)\s*"', &vb)
        throw Error("The SVG has no viewBox.")
    if (!IsNumber(vb[3]) || !IsNumber(vb[4]) || Number(vb[3]) <= 0 || Number(vb[4]) <= 0)
        throw Error("The SVG viewBox is not valid.")

    elements := []
    pos := 1
    while RegExMatch(text, "i)<(path|circle|rect)\b([^>]*)>", &m, pos) {
        pos := m.Pos + m.Len
        kind := StrLower(m[1])
        attrs := m[2]
        style := GetSvgAttr(attrs, "style")

        color := ""
        if RegExMatch(style, "i)fill\s*:\s*rgb\(\s*(\d+)\s*,\s*(\d+)\s*,\s*(\d+)\s*\)", &f)
            color := Format("{:02X}{:02X}{:02X}", Integer(f[1]), Integer(f[2]), Integer(f[3]))
        else if RegExMatch(style, "i)fill\s*:\s*#([0-9a-f]{6})\b", &f)
            color := StrUpper(f[1])
        if (color = "")
            continue                                  ; fill:none or no fill: nothing to draw
        opacity := 1
        if RegExMatch(style, "i)fill-opacity\s*:\s*([0-9.]+)", &o) && IsNumber(o[1])
            opacity := Min(1, Max(0, Number(o[1])))
        alpha := Round(opacity * 255)

        if (kind = "path") {
            elements.Push({kind: "path", color: color, alpha: alpha, ops: ParseSvgPathOps(GetSvgAttr(attrs, "d"))})
        } else if (kind = "circle") {
            elements.Push({kind: "circle", color: color, alpha: alpha
                , cx: GetSvgNumber(attrs, "cx"), cy: GetSvgNumber(attrs, "cy"), r: GetSvgNumber(attrs, "r")})
        } else {
            elements.Push({kind: "rect", color: color, alpha: alpha
                , x: GetSvgNumber(attrs, "x"), y: GetSvgNumber(attrs, "y")
                , w: GetSvgNumber(attrs, "width"), h: GetSvgNumber(attrs, "height")})
        }
    }
    if (!elements.Length)
        throw Error("The SVG has no drawable element.")
    data := {w: Number(vb[3]), h: Number(vb[4]), elements: elements}
    CmdStripSvgCache[file] := data
    return data
}

GetSvgAttr(attrs, name)
{
    return RegExMatch(attrs, "i)(?:^|\s)" . name . '\s*=\s*"([^"]*)"', &a) ? a[1] : ""
}

GetSvgNumber(attrs, name)
{
    value := GetSvgAttr(attrs, name)
    if !IsNumber(value)
        throw Error("Missing or invalid SVG value: " . name)
    return Number(value)
}

; Path data (absolute M L H V C Z) -> list of ops with explicit start points:
;   ["M"], ["L", x1, y1, x2, y2], ["C", x1, y1, c1x, c1y, c2x, c2y, x2, y2], ["Z"]
ParseSvgPathOps(d)
{
    ops := []
    cmd := ""
    nums := []
    curX := 0, curY := 0, startX := 0, startY := 0
    pos := 1
    while RegExMatch(d, "([A-Za-z])|(-?(?:\d+\.?\d*|\.\d+)(?:[eE][-+]?\d+)?)", &t, pos) {
        pos := t.Pos + t.Len
        if (t[1] != "") {
            cmd := t[1]
            if (nums.Length)
                throw Error("Incomplete SVG path data.")
            if !InStr("MLHVCZ", cmd, true)
                throw Error("Unsupported SVG path command: " . cmd)
            if (cmd = "Z") {
                ops.Push(["Z"])
                curX := startX, curY := startY
            }
            continue
        }
        nums.Push(Number(t[2]))
        need := (cmd = "M" || cmd = "L") ? 2 : (cmd = "H" || cmd = "V") ? 1 : (cmd = "C") ? 6 : 0
        if (need = 0)
            throw Error("Unexpected number in SVG path data.")
        if (nums.Length < need)
            continue
        if (cmd = "M") {
            ops.Push(["M"])
            curX := nums[1], curY := nums[2]
            startX := curX, startY := curY
            cmd := "L"                                ; extra pairs after M are implicit lines
        } else if (cmd = "L") {
            ops.Push(["L", curX, curY, nums[1], nums[2]])
            curX := nums[1], curY := nums[2]
        } else if (cmd = "H") {
            ops.Push(["L", curX, curY, nums[1], curY])
            curX := nums[1]
        } else if (cmd = "V") {
            ops.Push(["L", curX, curY, curX, nums[1]])
            curY := nums[1]
        } else {
            ops.Push(["C", curX, curY, nums[1], nums[2], nums[3], nums[4], nums[5], nums[6]])
            curX := nums[5], curY := nums[6]
        }
        nums := []
    }
    if (nums.Length)
        throw Error("Incomplete SVG path data.")
    if (!ops.Length)
        throw Error("Empty SVG path.")
    return ops
}

; Layered window + 32-bit alpha bitmap of w x h pixels, hidden. Same recipe as the pads;
; DestroyPadSurface() releases it. The normal strip (and the alternative one, when its file
; exists and is usable) are rendered once into plain memory buffers; the window bitmap is composed
; from them. surface.altError holds the reason when the alternative file had to be ignored.
CreateCmdStripSurface(x, y, w, h)
{
    global CmdStripAltSvgFile, CmdStripMargins

    baseData := GetCmdStripSvgData()                  ; fail early, before any window exists
    ; x, y, w, h describe the STRIP. Its window is larger by `margin` pixels on every side (room for the
    ; drop shadow, like the pads); surface.x / surface.y / surface.w / surface.h stay those of the strip.
    margin := CmdStripShadowMargin()
    winW := w + 2 * margin, winH := h + 2 * margin
    g := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x00080000 +E0x08000000")
    g.MarginX := 0, g.MarginY := 0
    g.Show(Format("Hide x{} y{} w{} h{}", x - margin, y - margin, winW, winH))
    bmi := Buffer(40, 0)
    NumPut("UInt", 40, bmi, 0), NumPut("Int", winW, bmi, 4)
    NumPut("Int", -winH, bmi, 8), NumPut("UShort", 1, bmi, 12)
    NumPut("UShort", 32, bmi, 14), NumPut("UInt", 0, bmi, 16)
    NumPut("UInt", winW * winH * 4, bmi, 20)
    screenDC := DllCall("user32\GetDC", "Ptr", 0, "Ptr")
    bits := 0
    try {
        bitmap := DllCall("gdi32\CreateDIBSection", "Ptr", screenDC, "Ptr", bmi
            , "UInt", 0, "Ptr*", &bits, "Ptr", 0, "UInt", 0, "Ptr")
    } finally DllCall("user32\ReleaseDC", "Ptr", 0, "Ptr", screenDC)
    if !bitmap {
        g.Destroy()
        throw Error("Could not create the command strip alpha bitmap.")
    }
    dc := DllCall("gdi32\CreateCompatibleDC", "Ptr", 0, "Ptr")
    oldBitmap := DllCall("gdi32\SelectObject", "Ptr", dc, "Ptr", bitmap, "Ptr")
    surface := {key: "__cmd_strip__", gui: g, hwnd: g.Hwnd, dc: dc, bitmap: bitmap
        , oldBitmap: oldBitmap, bits: bits, x: x, y: y, w: w, h: h
        , margin: margin, winW: winW, winH: winH
        , normal: "", alt: "", altKey: "", altError: ""}
    CmdStripMargins[g.Hwnd] := margin
    try {
        shadow := (margin >= 1) ? GetCmdStripShadowBuffer(w, h, margin, baseData) : ""
        surface.normal := Buffer(winW * winH * 4, 0)
        RenderCmdStripBits(surface.normal.Ptr, w, h, baseData, margin, shadow)
        if FileExist(CmdStripAltSvgFile) {
            try {
                altData := GetCmdStripSvgData(CmdStripAltSvgFile)
                if (altData.w != baseData.w || altData.h != baseData.h)
                    throw Error("its viewBox is not the same as the normal strip")
                alt := Buffer(winW * winH * 4, 0)
                RenderCmdStripBits(alt.Ptr, w, h, altData, margin, shadow)
                surface.alt := alt
            } catch as err {
                surface.alt := ""
                surface.altError := err.Message
            }
        }
        ComposeCmdStripSurface(surface, [false, false, false, false])
    } catch as err {
        DestroyPadSurface(surface)
        throw err
    }
    return surface
}

; altZones: 4 booleans (add, edit, delete, spread), true = that zone shows the alternative strip.
; Copies each zone's rows from the normal or alternative picture into the window bitmap. Returns
; true when the picture changed (the caller then calls PushCmdStripSurface).
ComposeCmdStripSurface(surface, altZones)
{
    key := ""
    for flag in altZones
        key .= flag ? "1" : "0"
    if (!IsObject(surface.alt))
        key := "0000"                                 ; no usable alternative strip
    if (key = surface.altKey)
        return false

    h := surface.h
    m := surface.margin
    stride := surface.winW * 4
    ends := [0, UiStripZoneEnd(1, h), UiStripZoneEnd(2, h), UiStripZoneEnd(3, h), h]
    Loop 4 {
        y0 := ends[A_Index]
        y1 := ends[A_Index + 1]
        if (y1 <= y0)
            continue
        ; Window rows = strip rows + margin; the first zone also takes the top margin, the last the bottom one.
        r0 := (A_Index = 1) ? 0 : y0 + m
        r1 := (A_Index = 4) ? h + 2 * m : y1 + m
        source := (SubStr(key, A_Index, 1) = "1") ? surface.alt : surface.normal
        DllCall("kernel32\RtlMoveMemory", "Ptr", surface.bits + r0 * stride
            , "Ptr", source.Ptr + r0 * stride, "UPtr", (r1 - r0) * stride)
    }
    surface.altKey := key
    return true
}

; Renders one parsed strip SVG into a (w + 2 * margin) x (h + 2 * margin) block of 32-bit premultiplied-alpha
; pixels: the shadow layer (if any) first, then the strip at (margin, margin).
RenderCmdStripBits(bits, w, h, data, margin := 0, shadow := "")
{
    EnsurePadGdipStarted()
    winW := w + 2 * margin, winH := h + 2 * margin
    bitmap := 0, graphics := 0, brush := 0
    EnsurePadGdipStatus(DllCall("gdiplus\GdipCreateBitmapFromScan0", "Int", winW, "Int", winH
        , "Int", winW * 4, "Int", 0x000E200B, "Ptr", bits, "Ptr*", &bitmap, "UInt")
        , "wrap the command strip bitmap")
    try {
        EnsurePadGdipStatus(DllCall("gdiplus\GdipGetImageGraphicsContext", "Ptr", bitmap
            , "Ptr*", &graphics, "UInt"), "create the command strip graphics context")
        if (IsObject(shadow))
            DllCall("kernel32\RtlMoveMemory", "Ptr", bits, "Ptr", shadow.Ptr, "UPtr", winW * winH * 4)
        else
            EnsurePadGdipStatus(DllCall("gdiplus\GdipGraphicsClear", "Ptr", graphics, "UInt", 0)
                , "clear the command strip")
        EnsurePadGdipStatus(DllCall("gdiplus\GdipSetCompositingMode", "Ptr", graphics
            , "Int", 0, "UInt"), "set the command strip alpha composition")
        EnsurePadGdipStatus(DllCall("gdiplus\GdipSetSmoothingMode", "Ptr", graphics
            , "Int", 4, "UInt"), "enable antialiasing for the command strip")
        EnsurePadGdipStatus(DllCall("gdiplus\GdipSetPixelOffsetMode", "Ptr", graphics
            , "Int", 4, "UInt"), "set the command strip pixel alignment")
        ; viewBox units -> pixels (the strip sits at (margin, margin) in its window)
        EnsurePadGdipStatus(DllCall("gdiplus\GdipTranslateWorldTransform", "Ptr", graphics
            , "Float", margin, "Float", margin, "Int", 0, "UInt"), "offset the command strip")
        EnsurePadGdipStatus(DllCall("gdiplus\GdipScaleWorldTransform", "Ptr", graphics
            , "Float", w / data.w, "Float", h / data.h, "Int", 0, "UInt")
            , "scale the command strip")
        EnsurePadGdipStatus(DllCall("gdiplus\GdipCreateSolidFill", "UInt", 0
            , "Ptr*", &brush, "UInt"), "create the command strip brush")

        for el in data.elements {
            DllCall("gdiplus\GdipSetSolidFillColor", "Ptr", brush, "UInt", PadColorWithAlpha(el.color, el.alpha))
            if (el.kind = "circle") {
                DllCall("gdiplus\GdipFillEllipse", "Ptr", graphics, "Ptr", brush
                    , "Float", el.cx - el.r, "Float", el.cy - el.r, "Float", 2 * el.r, "Float", 2 * el.r)
            } else if (el.kind = "rect") {
                DllCall("gdiplus\GdipFillRectangle", "Ptr", graphics, "Ptr", brush
                    , "Float", el.x, "Float", el.y, "Float", el.w, "Float", el.h)
            } else {
                FillCmdStripPath(graphics, brush, el.ops)
            }
        }
    } finally {
        if (brush)
            DllCall("gdiplus\GdipDeleteBrush", "Ptr", brush, "UInt")
        if (graphics)
            DllCall("gdiplus\GdipDeleteGraphics", "Ptr", graphics, "UInt")
        if (bitmap)
            DllCall("gdiplus\GdipDisposeImage", "Ptr", bitmap, "UInt")
    }
}

FillCmdStripPath(graphics, brush, ops)
{
    path := 0
    EnsurePadGdipStatus(DllCall("gdiplus\GdipCreatePath", "Int", 0, "Ptr*", &path, "UInt")   ; 0 = alternate (evenodd)
        , "create a command strip path")
    try {
        for op in ops {
            kind := op[1]
            if (kind = "M") {
                DllCall("gdiplus\GdipStartPathFigure", "Ptr", path)
            } else if (kind = "L") {
                DllCall("gdiplus\GdipAddPathLine", "Ptr", path
                    , "Float", op[2], "Float", op[3], "Float", op[4], "Float", op[5])
            } else if (kind = "C") {
                DllCall("gdiplus\GdipAddPathBezier", "Ptr", path
                    , "Float", op[2], "Float", op[3], "Float", op[4], "Float", op[5]
                    , "Float", op[6], "Float", op[7], "Float", op[8], "Float", op[9])
            } else {
                DllCall("gdiplus\GdipClosePathFigure", "Ptr", path)
            }
        }
        EnsurePadGdipStatus(DllCall("gdiplus\GdipFillPath", "Ptr", graphics, "Ptr", brush
            , "Ptr", path, "UInt"), "draw a command strip path")
    } finally {
        DllCall("gdiplus\GdipDeletePath", "Ptr", path, "UInt")
    }
}

; The outline of the strip (its first path, "bg") as a GDI+ path in window pixels: x' = tx + x * sx.
CreateCmdStripOutline(ops, tx, ty, sx, sy)
{
    path := 0
    EnsurePadGdipStatus(DllCall("gdiplus\GdipCreatePath", "Int", 0, "Ptr*", &path, "UInt")
        , "create the command strip outline")
    for op in ops {
        kind := op[1]
        if (kind = "M") {
            DllCall("gdiplus\GdipStartPathFigure", "Ptr", path)
        } else if (kind = "L") {
            DllCall("gdiplus\GdipAddPathLine", "Ptr", path
                , "Float", tx + op[2] * sx, "Float", ty + op[3] * sy
                , "Float", tx + op[4] * sx, "Float", ty + op[5] * sy)
        } else if (kind = "C") {
            DllCall("gdiplus\GdipAddPathBezier", "Ptr", path
                , "Float", tx + op[2] * sx, "Float", ty + op[3] * sy
                , "Float", tx + op[4] * sx, "Float", ty + op[5] * sy
                , "Float", tx + op[6] * sx, "Float", ty + op[7] * sy
                , "Float", tx + op[8] * sx, "Float", ty + op[9] * sy)
        } else {
            DllCall("gdiplus\GdipClosePathFigure", "Ptr", path)
        }
    }
    return path
}

; The shadow layer of the command strip: a (w + 2 * margin) x (h + 2 * margin) block of premultiplied
; pixels, built once per size and kept (the render then only copies it). Same profile as the pads.
GetCmdStripShadowBuffer(w, h, margin, data)
{
    global CmdStripShadowCache

    key := w . "|" . h . "|" . margin
    if CmdStripShadowCache.Has(key)
        return CmdStripShadowCache[key]
    buf := BuildCmdStripShadow(w, h, margin, data)
    CmdStripShadowCache[key] := buf
    return buf
}

; Stacked strokes of the strip outline, from the widest to the narrowest (same recipe as BuildPadShadow).
; The strip is opaque: nothing is cut out under it.
BuildCmdStripShadow(w, h, margin, data)
{
    global PadShadowAlpha, PadShadowPower

    winW := w + 2 * margin, winH := h + 2 * margin
    buf := Buffer(winW * winH * 4, 0)
    if (margin < 1 || !data.elements.Length || data.elements[1].kind != "path")
        return buf

    EnsurePadGdipStarted()
    outline := CreateCmdStripOutline(data.elements[1].ops, margin, margin, w / data.w, h / data.h)
    bitmap := 0, graphics := 0, pen := 0
    try {
        EnsurePadGdipStatus(DllCall("gdiplus\GdipCreateBitmapFromScan0", "Int", winW, "Int", winH
            , "Int", winW * 4, "Int", 0x000E200B, "Ptr", buf.Ptr, "Ptr*", &bitmap, "UInt")
            , "wrap the command strip shadow bitmap")
        EnsurePadGdipStatus(DllCall("gdiplus\GdipGetImageGraphicsContext", "Ptr", bitmap
            , "Ptr*", &graphics, "UInt"), "create a command strip shadow graphics context")
        EnsurePadGdipStatus(DllCall("gdiplus\GdipSetCompositingMode", "Ptr", graphics
            , "Int", 0, "UInt"), "set command strip shadow composition")
        EnsurePadGdipStatus(DllCall("gdiplus\GdipSetSmoothingMode", "Ptr", graphics
            , "Int", 4, "UInt"), "enable antialiasing for the command strip shadow")
        EnsurePadGdipStatus(DllCall("gdiplus\GdipSetPixelOffsetMode", "Ptr", graphics
            , "Int", 4, "UInt"), "set command strip shadow pixel alignment")
        EnsurePadGdipStatus(DllCall("gdiplus\GdipCreatePen1", "UInt", 0xFF000000, "Float", 1
            , "Int", 0, "Ptr*", &pen, "UInt"), "create the command strip shadow pen")
        DllCall("gdiplus\GdipSetPenLineJoin", "Ptr", pen, "Int", 2, "UInt")

        layers := Min(40, margin * 4)
        targets := []
        Loop layers
            targets.Push(PadShadowAlpha * (1 - (A_Index - 0.5) / layers) ** PadShadowPower)
        outerTarget := 0
        Loop layers {
            band := layers - A_Index + 1                  ; layers, layers - 1, ... 1
            target := targets[band]
            strokeAlpha := Round(Max(0, 1 - (1 - target) / (1 - outerTarget)) * 255)
            outerTarget := target
            if (strokeAlpha < 1)
                continue
            DllCall("gdiplus\GdipSetPenColor", "Ptr", pen, "UInt", strokeAlpha << 24, "UInt")
            DllCall("gdiplus\GdipSetPenWidth", "Ptr", pen, "Float", 2 * band * margin / layers, "UInt")
            EnsurePadGdipStatus(DllCall("gdiplus\GdipDrawPath", "Ptr", graphics, "Ptr", pen
                , "Ptr", outline, "UInt"), "draw the command strip shadow")
        }
    } finally {
        if (pen)
            DllCall("gdiplus\GdipDeletePen", "Ptr", pen, "UInt")
        if (graphics)
            DllCall("gdiplus\GdipDeleteGraphics", "Ptr", graphics, "UInt")
        if (bitmap)
            DllCall("gdiplus\GdipDisposeImage", "Ptr", bitmap, "UInt")
        DllCall("gdiplus\GdipDeletePath", "Ptr", outline, "UInt")
    }
    return buf
}

; Shows the rendered strip at surface.x / surface.y (also used to move it).
PushCmdStripSurface(surface)
{
    blend := Buffer(4, 0)
    NumPut("UChar", 0, blend, 0), NumPut("UChar", 0, blend, 1)
    NumPut("UChar", 255, blend, 2), NumPut("UChar", 1, blend, 3)
    dst := Buffer(8, 0), src := Buffer(8, 0), dim := Buffer(8, 0)
    NumPut("Int", surface.x - surface.margin, dst, 0), NumPut("Int", surface.y - surface.margin, dst, 4)
    NumPut("Int", surface.winW, dim, 0), NumPut("Int", surface.winH, dim, 4)
    return DllCall("user32\UpdateLayeredWindow", "Ptr", surface.hwnd, "Ptr", 0
        , "Ptr", dst, "Ptr", dim, "Ptr", surface.dc, "Ptr", src, "UInt", 0
        , "Ptr", blend, "UInt", 2, "Int")
}
