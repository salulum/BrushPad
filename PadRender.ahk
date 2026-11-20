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

global CmdStripSvgFile := A_ScriptDir . "\cmd-sticky-mini.svg"
global CmdStripAltSvgFile := A_ScriptDir . "\cmd-sticky-mini-alt.svg"
global CmdStripSvgCache := Map()                  ; parsed files, by path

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
; DestroyBigStickySurface() releases it. The normal strip (and the alternative one, when its file
; exists and is usable) are rendered once into plain memory buffers; the window bitmap is composed
; from them. surface.altError holds the reason when the alternative file had to be ignored.
CreateCmdStripSurface(x, y, w, h)
{
    global CmdStripAltSvgFile

    baseData := GetCmdStripSvgData()                  ; fail early, before any window exists
    g := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x00080000 +E0x08000000")
    g.MarginX := 0, g.MarginY := 0
    g.Show(Format("Hide x{} y{} w{} h{}", x, y, w, h))
    bmi := Buffer(40, 0)
    NumPut("UInt", 40, bmi, 0), NumPut("Int", w, bmi, 4)
    NumPut("Int", -h, bmi, 8), NumPut("UShort", 1, bmi, 12)
    NumPut("UShort", 32, bmi, 14), NumPut("UInt", 0, bmi, 16)
    NumPut("UInt", w * h * 4, bmi, 20)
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
        , normal: "", alt: "", altKey: "", altError: ""}
    try {
        surface.normal := Buffer(w * h * 4, 0)
        RenderCmdStripBits(surface.normal.Ptr, w, h, baseData)
        if FileExist(CmdStripAltSvgFile) {
            try {
                altData := GetCmdStripSvgData(CmdStripAltSvgFile)
                if (altData.w != baseData.w || altData.h != baseData.h)
                    throw Error("its viewBox is not the same as the normal strip")
                alt := Buffer(w * h * 4, 0)
                RenderCmdStripBits(alt.Ptr, w, h, altData)
                surface.alt := alt
            } catch as err {
                surface.alt := ""
                surface.altError := err.Message
            }
        }
        ComposeCmdStripSurface(surface, [false, false, false, false])
    } catch as err {
        DestroyBigStickySurface(surface)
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
    stride := surface.w * 4
    ends := [0, UiStripZoneEnd(1, h), UiStripZoneEnd(2, h), UiStripZoneEnd(3, h), h]
    Loop 4 {
        y0 := ends[A_Index]
        y1 := ends[A_Index + 1]
        if (y1 <= y0)
            continue
        source := (SubStr(key, A_Index, 1) = "1") ? surface.alt : surface.normal
        DllCall("kernel32\RtlMoveMemory", "Ptr", surface.bits + y0 * stride
            , "Ptr", source.Ptr + y0 * stride, "UPtr", (y1 - y0) * stride)
    }
    surface.altKey := key
    return true
}

; Renders one parsed strip SVG into a w x h block of 32-bit premultiplied-alpha pixels.
RenderCmdStripBits(bits, w, h, data)
{
    EnsurePadGdipStarted()
    bitmap := 0, graphics := 0, brush := 0
    EnsurePadGdipStatus(DllCall("gdiplus\GdipCreateBitmapFromScan0", "Int", w, "Int", h
        , "Int", w * 4, "Int", 0x000E200B, "Ptr", bits, "Ptr*", &bitmap, "UInt")
        , "wrap the command strip bitmap")
    try {
        EnsurePadGdipStatus(DllCall("gdiplus\GdipGetImageGraphicsContext", "Ptr", bitmap
            , "Ptr*", &graphics, "UInt"), "create the command strip graphics context")
        EnsurePadGdipStatus(DllCall("gdiplus\GdipGraphicsClear", "Ptr", graphics, "UInt", 0)
            , "clear the command strip")
        EnsurePadGdipStatus(DllCall("gdiplus\GdipSetCompositingMode", "Ptr", graphics
            , "Int", 0, "UInt"), "set the command strip alpha composition")
        EnsurePadGdipStatus(DllCall("gdiplus\GdipSetSmoothingMode", "Ptr", graphics
            , "Int", 4, "UInt"), "enable antialiasing for the command strip")
        EnsurePadGdipStatus(DllCall("gdiplus\GdipSetPixelOffsetMode", "Ptr", graphics
            , "Int", 4, "UInt"), "set the command strip pixel alignment")
        ; viewBox units -> pixels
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

; Shows the rendered strip at surface.x / surface.y (also used to move it).
PushCmdStripSurface(surface)
{
    blend := Buffer(4, 0)
    NumPut("UChar", 0, blend, 0), NumPut("UChar", 0, blend, 1)
    NumPut("UChar", 255, blend, 2), NumPut("UChar", 1, blend, 3)
    dst := Buffer(8, 0), src := Buffer(8, 0), dim := Buffer(8, 0)
    NumPut("Int", surface.x, dst, 0), NumPut("Int", surface.y, dst, 4)
    NumPut("Int", surface.w, dim, 0), NumPut("Int", surface.h, dim, 4)
    return DllCall("user32\UpdateLayeredWindow", "Ptr", surface.hwnd, "Ptr", 0
        , "Ptr", dst, "Ptr", dim, "Ptr", surface.dc, "Ptr", src, "UInt", 0
        , "Ptr", blend, "UInt", 2, "Int")
}
