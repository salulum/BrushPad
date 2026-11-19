; =====================================================================
; PadRender.ahk  -  GDI+ rendering of the water/opacity pads (Big and Mini)
; Included by the main script (#Include). Do not run it on its own.
;   - GDI+ start/stop, SVG "DropLevel" relief (DropLevel.svg, next to the script)
;   - pad drawing (RenderPadSurfaceGdip) and the Big / Mini wrappers
; No UIA / Rebelle access here: only drawing.
; Shared globals read from the main script: BigStickyBandCount, StickyColors,
;   GlobalColorBase, StickyGlobalTileKey, MiniPadRenderCache, MiniPadLastRender.
; Helpers called from the main script: NormalizeStickyHexColor, GetStickyBackground.
; =====================================================================

global DropLevelSvgFile := A_ScriptDir . "\DropLevel.svg"
global PadGdipToken := 0
global DropLevelSvgData := ""
global DropLevelSvgPaths := Map()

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
    global PadGdipToken, DropLevelSvgPaths

    for size, paths in DropLevelSvgPaths {
        if (paths.colorPath)
            DllCall("gdiplus\GdipDeletePath", "Ptr", paths.colorPath, "UInt")
        if (paths.highlightPath)
            DllCall("gdiplus\GdipDeletePath", "Ptr", paths.highlightPath, "UInt")
    }
    DropLevelSvgPaths := Map()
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
        gradientAlpha2: Round(lastOpacity * 255)
    }
    return DropLevelSvgData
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

GetDropLevelSvgPaths(size)
{
    global DropLevelSvgPaths

    if DropLevelSvgPaths.Has(size)
        return DropLevelSvgPaths[size]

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
            alpha2: data.gradientAlpha2
        }
        DropLevelSvgPaths[size] := paths
        return paths
    } catch as err {
        if (highlightPath)
            DllCall("gdiplus\GdipDeletePath", "Ptr", highlightPath, "UInt")
        DllCall("gdiplus\GdipDeletePath", "Ptr", colorPath, "UInt")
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
        EnsurePadGdipStatus(DllCall("gdiplus\GdipSetClipRectI", "Ptr", graphics
            , "Int", x, "Int", border, "Int", width, "Int", size - 2 * border
            , "Int", 0, "UInt"), "clip the SVG relief")
        try {
            EnsurePadGdipStatus(DllCall("gdiplus\GdipFillPath", "Ptr", graphics
                , "Ptr", brush, "Ptr", paths.colorPath, "UInt"), "draw the SVG relief")
        } finally {
            DllCall("gdiplus\GdipResetClip", "Ptr", graphics, "UInt")
        }
    } finally {
        if (brush)
            DllCall("gdiplus\GdipDeleteBrush", "Ptr", brush, "UInt")
    }
}

RenderPadSurfaceGdip(surface, tint, newTint := "")
{
    global BigStickyBandCount

    EnsurePadGdipStarted()
    tint := NormalizeStickyHexColor(tint)
    newTint := (newTint = "") ? "" : NormalizeStickyHexColor(newTint)
    if (newTint = tint)
        newTint := ""
    size := surface.size
    border := 1
    inner := size - 2 * border
    if (inner < 1 || BigStickyBandCount < 1)
        throw Error("Invalid pad dimensions or opacity-band count.")
    paths := GetDropLevelSvgPaths(size)
    bitmap := 0, graphics := 0
    status := DllCall("gdiplus\GdipCreateBitmapFromScan0", "Int", size, "Int", size
        , "Int", size * 4, "Int", 0x000E200B, "Ptr", surface.bits, "Ptr*", &bitmap, "UInt")
    EnsurePadGdipStatus(status, "wrap the layered-window bitmap")
    try {
        EnsurePadGdipStatus(DllCall("gdiplus\GdipGetImageGraphicsContext", "Ptr", bitmap
            , "Ptr*", &graphics, "UInt"), "create a pad graphics context")
        EnsurePadGdipStatus(DllCall("gdiplus\GdipGraphicsClear", "Ptr", graphics, "UInt", 0)
            , "clear a pad surface")
        EnsurePadGdipStatus(DllCall("gdiplus\GdipSetCompositingMode", "Ptr", graphics
            , "Int", 0, "UInt"), "set pad alpha composition")
        EnsurePadGdipStatus(DllCall("gdiplus\GdipSetSmoothingMode", "Ptr", graphics
            , "Int", 0, "UInt"), "set pad edge rendering")
        EnsurePadGdipStatus(DllCall("gdiplus\GdipSetPixelOffsetMode", "Ptr", graphics
            , "Int", 3, "UInt"), "set pad pixel alignment")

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

        split := size // 2
        brush := 0
        EnsurePadGdipStatus(DllCall("gdiplus\GdipCreateSolidFill", "UInt", 0
            , "Ptr*", &brush, "UInt"), "create reusable band brush")
        try {
            Loop BigStickyBandCount {
                band := A_Index - 1
                bandTop := (band * inner + BigStickyBandCount - 1) // BigStickyBandCount
                bandBottom := ((band + 1) * inner + BigStickyBandCount - 1) // BigStickyBandCount
                y := border + bandTop
                height := bandBottom - bandTop
                if (height <= 0)
                    continue
                alpha := Round((band + 1) * 255 / BigStickyBandCount)

                DllCall("gdiplus\GdipSetSolidFillColor", "Ptr", brush, "UInt", PadColorWithAlpha(tint, alpha))
                if (newTint = "") {
                    DllCall("gdiplus\GdipFillRectangleI", "Ptr", graphics
                        , "Ptr", brush, "Int", border, "Int", y, "Int", inner, "Int", height)
                } else {
                    DllCall("gdiplus\GdipFillRectangleI", "Ptr", graphics
                        , "Ptr", brush, "Int", border, "Int", y, "Int", split - border, "Int", height)
                    DllCall("gdiplus\GdipSetSolidFillColor", "Ptr", brush, "UInt", PadColorWithAlpha(newTint, alpha))
                    DllCall("gdiplus\GdipFillRectangleI", "Ptr", graphics
                        , "Ptr", brush, "Int", split, "Int", y, "Int", size - border - split, "Int", height)
                }
            }

            EnsurePadGdipStatus(DllCall("gdiplus\GdipSetSmoothingMode", "Ptr", graphics
                , "Int", 4, "UInt"), "enable antialiasing for the SVG")
            if (newTint = "") {
                FillDropLevelSvg(graphics, paths, tint, size, border, inner)
            } else {
                FillDropLevelSvg(graphics, paths, tint, size, border, split - border)
                FillDropLevelSvg(graphics, paths, newTint, size, split, size - border - split)
            }

            DllCall("gdiplus\GdipSetSolidFillColor", "Ptr", brush, "UInt", 0xFFFFFFFF)
            DllCall("gdiplus\GdipFillPath", "Ptr", graphics, "Ptr", brush, "Ptr", paths.highlightPath, "UInt")

            EnsurePadGdipStatus(DllCall("gdiplus\GdipSetSmoothingMode", "Ptr", graphics
                , "Int", 0, "UInt"), "set crisp pad borders")
            DllCall("gdiplus\GdipSetSolidFillColor", "Ptr", brush, "UInt", 0xFF303030)
            DllCall("gdiplus\GdipFillRectangleI", "Ptr", graphics, "Ptr", brush, "Int", 0, "Int", 0, "Int", size, "Int", border)
            DllCall("gdiplus\GdipFillRectangleI", "Ptr", graphics, "Ptr", brush, "Int", 0, "Int", size - border, "Int", size, "Int", border)
            DllCall("gdiplus\GdipFillRectangleI", "Ptr", graphics, "Ptr", brush, "Int", 0, "Int", border, "Int", border, "Int", inner)
            DllCall("gdiplus\GdipFillRectangleI", "Ptr", graphics, "Ptr", brush, "Int", size - border, "Int", border, "Int", border, "Int", inner)
        } finally {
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

RenderBigStickySurface(surface, tint, newTint := "")
{
    tint := NormalizeStickyHexColor(tint)
    newTint := (newTint = "") ? "" : NormalizeStickyHexColor(newTint)
    if (newTint = tint)
        newTint := ""
    bg := GetStickyBackground()
    RenderPadSurfaceGdip(surface, tint, newTint)
    if !PushXYPadSurface(surface, tint, bg, newTint)
        return false
    return true
}

RenderXYPadSurface(surface, tint, newTint := "")
{
    global MiniPadRenderCache

    tint := NormalizeStickyHexColor(tint)
    newTint := (newTint = "") ? "" : NormalizeStickyHexColor(newTint)
    if (newTint = tint)
        newTint := ""
    size := surface.size
    bg := GetStickyBackground()
    cacheKey := tint . "|" . newTint . "|" . bg . "|" . size
    if (MiniPadRenderCache.Has(cacheKey)) {
        DllCall("RtlMoveMemory", "Ptr", surface.bits, "Ptr", MiniPadRenderCache[cacheKey]
            , "UPtr", size * size * 4)
        return PushXYPadSurface(surface, tint, bg, newTint)
    }

    RenderPadSurfaceGdip(surface, tint, newTint)
    if (MiniPadRenderCache.Count >= 60) {
        for k in MiniPadRenderCache {
            MiniPadRenderCache.Delete(k)
            break
        }
    }
    copy := Buffer(size * size * 4)
    DllCall("RtlMoveMemory", "Ptr", copy, "Ptr", surface.bits, "UPtr", size * size * 4)
    MiniPadRenderCache[cacheKey] := copy
    return PushXYPadSurface(surface, tint, bg, newTint)
}

PushXYPadSurface(surface, tint, bg, newTint := "")
{
    global MiniPadLastRender

    size := surface.size
    blend := Buffer(4, 0)
    NumPut("UChar", 0, blend, 0), NumPut("UChar", 0, blend, 1)
    NumPut("UChar", 255, blend, 2), NumPut("UChar", 1, blend, 3)
    dst := Buffer(8, 0), src := Buffer(8, 0), dim := Buffer(8, 0)
    NumPut("Int", surface.x, dst, 0), NumPut("Int", surface.y, dst, 4)
    NumPut("Int", size, dim, 0), NumPut("Int", size, dim, 4)
    if !DllCall("user32\UpdateLayeredWindow", "Ptr", surface.hwnd, "Ptr", 0
        , "Ptr", dst, "Ptr", dim, "Ptr", surface.dc, "Ptr", src, "UInt", 0
        , "Ptr", blend, "UInt", 2, "Int")
        return false
    surface.tint := tint
    surface.newTint := newTint
    surface.bg := bg
    if (surface.key = "__mini_pad__")
        MiniPadLastRender := A_TickCount
    return true
}