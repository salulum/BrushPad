; PadLayout.ahk - layout of the pads and of the Mini palette. Pure: no window, no Ui* call, no global.
; Every size comes in as a parameter (UiScale.ahk is read by the callers in BrushPad.ahk).

; Big layout: positions of the pads, category bars and names (relative to the block origin).
; groups: Map category -> [{key, isGlobal, brushName}]; categories: their order; layout: "Horizontal" | "Vertical".
; originX / originY / mon: where the block sits on its monitor ({l, t, r, b}): limits of the wrap.
BuildBigStickyPositions(groups, categories, layout, originX, originY, mon
    , tileSize, tileGap, labelH, nameH, liveH, stripW)
{
    ; Per pad: the brush name sits ABOVE it, glued to it (nameH). Per category: a vertical bar glued to the
    ; LEFT of its first pad (labelH wide, as high as a pad). Both are drawn under the shadow of the pads.
    ; liveH: room kept UNDER each pad for its live zone (option Live zone), 0 = none.
    ; stripW: margin kept free on the left for the command strip + its gap.
    barW := labelH                      ; width of the vertical category bar
    tiles := Map()
    labels := []                        ; category bars: {text, key, x, y, w, h}
    names := []                         ; brush names: {key, text, x, y}
    maxX := stripW
    maxY := 0
    colStep := tileSize + tileGap       ; horizontal step

    if (layout = "Horizontal") {
        rightExtent := mon.r - originX
        cursorX := stripW
        rowY := 0
        rowH := nameH + tileSize + liveH    ; a row: the name band, the pads, then the live zones
        for category in categories {
            items := groups[category]
            isGlobal := items[1].isGlobal     ; Global is labelled like a brush (name above), not like a category
            if (cursorX + (isGlobal ? 0 : barW) + tileSize > rightExtent && cursorX > stripW) {
                rowY += rowH + tileGap
                cursorX := stripW
            }
            if (!isGlobal) {
                labels.Push({text: category, key: items[1].key, x: cursorX, y: rowY + nameH, w: barW, h: tileSize})
                cursorX += barW
            }
            for entry in items {
                if (cursorX + tileSize > rightExtent && cursorX > stripW) {
                    rowY += rowH + tileGap
                    cursorX := stripW
                }
                px := cursorX
                py := rowY + nameH
                tiles[entry.key] := {x: px, y: py}
                if (isGlobal && entry.key = items[1].key)
                    names.Push({key: entry.key, text: category, x: px, y: rowY})
                else if (entry.brushName != "")
                    names.Push({key: entry.key, text: entry.brushName, x: px, y: rowY})
                maxX := Max(maxX, px + tileSize)
                maxY := Max(maxY, py + tileSize + liveH)
                cursorX += colStep
            }
        }
    } else {
        availableH := mon.b - originY
        columnX := stripW
        cursorY := 0
        for category in categories {
            items := groups[category]
            isGlobal := items[1].isGlobal
            firstCellH := tileSize + liveH + ((isGlobal || items[1].brushName != "") ? nameH : 0)
            if (cursorY + firstCellH > availableH && cursorY > 0) {
                columnX += barW + colStep
                cursorY := 0
            }
            tileY := cursorY
            for index, entry in items {
                hasName := (isGlobal && index = 1) || entry.brushName != ""
                nameOffset := hasName ? nameH : 0
                cellH := tileSize + nameOffset + liveH
                if (tileY + cellH > availableH) {
                    columnX += barW + colStep
                    tileY := 0
                }
                px := columnX + barW
                py := tileY + nameOffset
                tiles[entry.key] := {x: px, y: py}
                if (index = 1 && !isGlobal)
                    labels.Push({text: category, key: entry.key, x: columnX, y: py, w: barW, h: tileSize})
                if (hasName)
                    names.Push({key: entry.key, text: isGlobal ? category : entry.brushName, x: px, y: tileY})
                maxX := Max(maxX, px + tileSize)
                maxY := Max(maxY, tileY + cellH)
                tileY += cellH + tileGap
            }
            cursorY := tileY
        }
    }

    return {tiles: tiles, labels: labels, names: names, width: maxX, height: maxY, liveH: liveH}
}

; ui: the Mini sizes (UiMini(): stepX, stepY, gap, tile, nameH, nameMinW).
BuildMiniStickyClusters(categoryEntries, ui, nameY, perCluster := 8, tilesTopY := 14, compactUnnamed := false)
{
    ; One cluster per brush: the name is above the Sticky tiles.
    ; Up to 8 stickys: 4 on the first row then the rest below. Beyond 8: top row = ceil(n/2), bottom row = the rest.
    ; perCluster splits a brush into several clusters (Vertical layout: 8; Horizontal: no split).
    stepX := ui.stepX, minNameW := ui.nameMinW
    brushGroups := Map(), brushOrder := []
    for entry in categoryEntries {
        brushKey := entry.HasOwnProp("brushKey") ? entry.brushKey : entry.key
        if (!brushGroups.Has(brushKey)) {
            brushGroups[brushKey] := []
            brushOrder.Push(brushKey)
        }
        brushGroups[brushKey].Push(entry)
    }

    clusters := []
    for brushKey in brushOrder {
        list := brushGroups[brushKey]
        first := 1
        while (first <= list.Length) {
            count := Min(perCluster, list.Length - first + 1)
            topCount := count <= 8 ? Min(4, count) : Ceil(count / 2)
            botCount := count - topCount
            name := (first = 1 && list[1].HasOwnProp("brushName")) ? list[1].brushName : ""
            clusterTopY := (compactUnnamed && name = "") ? 0 : tilesTopY
            clusterBottomY := clusterTopY + ui.stepY
            w := topCount * stepX - ui.gap
            if (name != "")
                w := Max(w, minNameW)
            clusterH := Max(name != "" ? ui.nameH : 0, clusterTopY + ui.tile)
            if (botCount > 0)
                clusterH := Max(clusterH, clusterBottomY + ui.tile)
            tiles := []
            Loop count {
                i := A_Index
                if (i <= topCount) {
                    rowCount := topCount
                    idx := i
                    ty := clusterTopY
                } else {
                    rowCount := botCount
                    idx := i - topCount
                    ty := clusterBottomY
                }
                entry := list[first + i - 1]
                rowW := rowCount * stepX - ui.gap
                tiles.Push({entry: entry, x: (w - rowW) // 2 + (idx - 1) * stepX, y: ty
                    , indicatorAboveName: false})
            }
            clusters.Push({tiles: tiles, w: w, h: clusterH, name: name})
            first += count
        }
    }
    return clusters
}

; Mini palette: entries grouped by category, and the order of the categories
; (Global first, then the known categories in a fixed order, then the others in Map order).
PadCategoryGroups(entries)
{
    groups := Map()
    for entry in entries {
        if (!groups.Has(entry.category))
            groups[entry.category] := []
        groups[entry.category].Push(entry)
    }
    known := ["Oil", "ExpressOil", "Watercolor", "Ink", "Pencil", "Pastel", "Marker", "Airbrush"]
    categories := []
    if (groups.Has("Global"))
        categories.Push("Global")
    for category in known {
        if (groups.Has(category))
            categories.Push(category)
    }
    for category, list in groups {
        isKnown := (category = "Global")
        for name in known
            isKnown := isKnown || (category = name)
        if (!isKnown)
            categories.Push(category)
    }
    return {groups: groups, categories: categories}
}

; Entries of each category regrouped by brush (brushKey), brushes in the order they first appear.
; groups: Map category -> [entries] (from PadCategoryGroups). Returns a new Map, same keys.
PadGroupByBrush(groups)
{
    result := Map()
    for category, items in groups {
        brushGroups := Map(), brushOrder := []
        for entry in items {
            if (!brushGroups.Has(entry.brushKey)) {
                brushGroups[entry.brushKey] := []
                brushOrder.Push(entry.brushKey)
            }
            brushGroups[entry.brushKey].Push(entry)
        }
        ordered := []
        for brushKey in brushOrder
            for entry in brushGroups[brushKey]
                ordered.Push(entry)
        result[category] := ordered
    }
    return result
}

; Big group placement: the corner steps back (left in Horizontal, up in Vertical) while the group does not
; fit the screen; then the group size (Global pads included) and the corner: centered on the first show,
; otherwise kept on screen. buildAt(x, y) -> positions (BuildBigStickyPositions, other arguments fixed by
; the caller). sizes: {tileSize, tileGap, nameH, liveH, blockW}. Returns {layoutData, x, y, groupW, groupH}.
PlaceBigGroup(layout, x, y, mon, sizes, globalKeys, centerOnFirstShow, buildAt)
{
    tileSize := sizes.tileSize, tileGap := sizes.tileGap, nameH := sizes.nameH, liveH := sizes.liveH
    workW := mon.r - mon.l, workH := mon.b - mon.t
    layoutData := buildAt(x, y)
    if (layout = "Horizontal") {
        while (layoutData.height > workH && x > mon.l) {
            nextX := Max(mon.l, x - tileSize - tileGap)
            if (nextX = x)
                break
            x := nextX
            layoutData := buildAt(x, y)
        }
    } else {
        while (layoutData.width > workW && y > mon.t) {
            nextY := Max(mon.t, y - (tileSize + nameH + liveH + tileGap))
            if (nextY = y)
                break
            y := nextY
            layoutData := buildAt(x, y)
        }
    }
    groupW := layoutData.width, groupH := layoutData.height
    for globalKey in globalKeys {
        globalPos := layoutData.tiles[globalKey]
        groupW := Max(groupW, globalPos.x + tileSize)
        groupH := Max(groupH, globalPos.y + tileSize + liveH + 1)
    }
    if (centerOnFirstShow) {
        x := mon.l + Max(0, (workW - groupW) // 2)
        y := mon.t + Max(0, (workH - groupH) // 2)
    } else {
        if (layout = "Vertical")
            x := groupW <= workW ? Max(mon.l, Min(x, mon.r - groupW)) : mon.l
        else
            x := Max(mon.l, Min(x, mon.r - sizes.blockW))
        y := groupH <= workH ? Max(mon.t, Min(y, mon.b - groupH)) : mon.t
    }
    return {layoutData: layoutData, x: x, y: y, groupW: groupW, groupH: groupH}
}

; Mini palette: positions of the tiles, category labels (logo or title) and brush names, relative to
; the palette corner, with the pad block (command strip + pads) left of the palette (Horizontal) or above it (Vertical).
; categories / groups: from PadCategoryGroups. cats: Map category -> {labelW, logoFile, style: {text, background, foreground}}.
; sizes: {ui (UiMini()), layout, maxWidth, monH, logoW, logoH, logoGap, rowStep, padBlockW, padBlockH}.
; Returns {tilePositions, labelPositions, namePositions, paletteW, paletteH, padShiftX}.
MiniLayoutPositions(categories, groups, cats, sizes)
{
    ui := sizes.ui
    layout := sizes.layout
    nameY := ui.nameY, nameH := ui.nameH
    brushNameY := 0
    logoW := sizes.logoW, logoH := sizes.logoH, logoGap := sizes.logoGap
    tilePositions := []
    labelPositions := []
    namePositions := []
    paletteW := 0
    paletteH := 0

    padOffX := 0, padOffY := 0
    contentShiftX := 0, padShiftX := 0
    if (layout = "Vertical")
        padOffY := sizes.padBlockH + ui.padGap
    else
        padOffX := sizes.padBlockW + ui.padGap

    if (layout = "Vertical") {
        ; Categories one under the other. A category logo sits left of its first cluster;
        ; categories without a logo keep the existing title above the clusters.
        titleH := ui.titleH
        titleGap := ui.titleGap
        verticalClusterGap := ui.vClusterGap
        categoryClusters := Map()
        categoryClusterWidths := Map()
        colWidth := ui.colMin
        for category in categories {
            categoryClusters[category] := BuildMiniStickyClusters(groups[category], ui, nameY, 8, nameH, true)
            clusterColumnW := ui.colMin
            for cluster in categoryClusters[category]
                clusterColumnW := Max(clusterColumnW, cluster.w)
            categoryClusterWidths[category] := clusterColumnW
            if (cats[category].logoFile != "")
                colWidth := Max(colWidth, logoW + logoGap + clusterColumnW)
            else
                colWidth := Max(colWidth, Max(cats[category].labelW, clusterColumnW))
        }
        x := 0
        y := 0
        for category in categories {
            logoFile := cats[category].logoFile
            labelStyle := cats[category].style
            hasLogo := logoFile != ""
            labelW := hasLogo ? logoW : cats[category].labelW
            clusterColumnW := categoryClusterWidths[category]
            categoryGroupW := hasLogo ? labelW + logoGap + clusterColumnW : 0
            categoryGroupX := x
            if (hasLogo)
                categoryGroupX := x + ((colWidth - categoryGroupW) // 2)
            needLabel := true
            for cluster in categoryClusters[category] {
                if (hasLogo)
                    blockH := (needLabel ? Max(cluster.h, logoH) : cluster.h) + verticalClusterGap
                else
                    blockH := cluster.h + verticalClusterGap
                        + (needLabel && category != "Global" ? titleH + titleGap : 0)
                logoSlotUsed := false
                logoSlotH := cluster.h
                if (y > 0 && y + blockH > sizes.monH - padOffY) {
                    x += colWidth + ui.groupGap
                    y := 0
                    categoryGroupX := x
                    if (hasLogo)
                        categoryGroupX := x + ((colWidth - categoryGroupW) // 2)
                    needLabel := true
                }
                if (needLabel) {
                    if (category = "Global") {
                        clusterY := y
                    } else if (hasLogo) {
                        logoSlotH := Max(cluster.h, logoH)
                        logoY := y + (logoSlotH - logoH) // 2
                        logoSlotUsed := true
                        labelPositions.Push({category: category, logoFile: logoFile
                            , x: categoryGroupX, y: logoY, w: labelW, h: logoH
                            , text: labelStyle.text, background: labelStyle.background
                            , foreground: labelStyle.foreground})
                        clusterY := y + (logoSlotH - cluster.h) // 2
                    } else {
                        labelPositions.Push({category: category, logoFile: ""
                            , x: x + (colWidth - labelW) // 2, y: y, w: labelW, h: titleH, text: labelStyle.text
                            , background: labelStyle.background, foreground: labelStyle.foreground})
                        y += titleH + titleGap
                        clusterY := y
                    }
                    needLabel := false
                } else {
                    clusterY := y
                }
                if (hasLogo)
                    clusterX := categoryGroupX + labelW + logoGap
                else
                    clusterX := x + ((colWidth - cluster.w) // 2)
                for t in cluster.tiles
                    tilePositions.Push({entry: t.entry, x: clusterX + t.x, y: clusterY + t.y
                        , indicatorAboveName: t.indicatorAboveName})
                if (cluster.name != "")
                    namePositions.Push({key: cluster.tiles[1].entry.key, text: cluster.name
                        , x: clusterX, y: clusterY + brushNameY, w: cluster.w})
                paletteH := Max(paletteH, clusterY + cluster.h)
                if (logoSlotUsed)
                    paletteH := Max(paletteH, y + logoSlotH)
                y := y + (logoSlotUsed ? logoSlotH : cluster.h) + verticalClusterGap
                paletteW := Max(paletteW, x + colWidth)
            }
            y += ui.categorySpacing
        }
    } else {
        row := 0
        x := 0
        for category in categories {
            labelW := cats[category].labelW
            logoFile := cats[category].logoFile
            labelStyle := cats[category].style
            hasLogo := logoFile != ""
            categorySlotW := hasLogo ? logoW : labelW
            categorySlotGap := hasLogo ? logoGap : (category = "Global" ? 0 : ui.labelGap)
            clusters := BuildMiniStickyClusters(groups[category], ui, nameY, 100000, nameH)
            needLabel := true
            for cluster in clusters {
                Loop {
                    start := needLabel ? x + categorySlotW + categorySlotGap : x
                    if (x = 0 || start + cluster.w <= sizes.maxWidth - padOffX)
                        break
                    row += 1
                    x := 0
                    needLabel := true
                }
                if (needLabel) {
                    if (category != "Global") {
                        labelPositions.Push({category: category, logoFile: logoFile
                            , x: x, y: row * sizes.rowStep + brushNameY, w: categorySlotW
                            , h: hasLogo ? logoH : ui.titleH, text: labelStyle.text
                            , background: labelStyle.background, foreground: labelStyle.foreground})
                    }
                    start := x + categorySlotW + categorySlotGap
                    needLabel := false
                    paletteW := Max(paletteW, x + categorySlotW)
                }
                baseY := row * sizes.rowStep
                for t in cluster.tiles
                    tilePositions.Push({entry: t.entry, x: start + t.x, y: baseY + t.y
                        , indicatorAboveName: t.indicatorAboveName})
                if (cluster.name != "")
                    namePositions.Push({key: cluster.tiles[1].entry.key, text: cluster.name
                        , x: start, y: baseY + brushNameY, w: cluster.w})
                paletteW := Max(paletteW, start + cluster.w)
                x := start + cluster.w + ui.clusterGap
            }
            x += ui.groupGap - ui.clusterGap
        }
        paletteH := row * sizes.rowStep + Max(ui.clusterH, logoH)
    }

    ; Vertical layout: the pad block and the palette content are centered on each other
    ; (the narrower one is shifted right by half the difference).
    if (layout = "Vertical") {
        contentShiftX := Max(0, (sizes.padBlockW - paletteW) // 2)
        padShiftX := Max(0, (paletteW - sizes.padBlockW) // 2)
    }

    ; shift the palette content to make room for the pad block
    for list in [tilePositions, labelPositions, namePositions] {
        for position in list {
            position.x += padOffX + contentShiftX
            position.y += padOffY
        }
    }
    if (layout = "Vertical") {
        paletteW := Max(paletteW, sizes.padBlockW)
        paletteH += padOffY
    } else {
        paletteW := Max(paletteW + padOffX, sizes.padBlockW)
        paletteH := Max(paletteH, sizes.padBlockH)
    }
    return {tilePositions: tilePositions, labelPositions: labelPositions, namePositions: namePositions
        , paletteW: paletteW, paletteH: paletteH, padShiftX: padShiftX}
}

; Corner of the Mini palette on its monitor ({l, t, r, b}): centered on the first show,
; otherwise kept where it is but inside the monitor (the top edge wins when it is too high).
PadPlacePalette(mon, x, y, w, h, centerOnFirstShow)
{
    if (centerOnFirstShow)
        return {x: mon.l + Max(0, ((mon.r - mon.l) - w) // 2), y: mon.t + Max(0, ((mon.b - mon.t) - h) // 2)}
    y := (h <= mon.b - mon.t) ? Max(mon.t, Min(y, mon.b - h)) : mon.t
    return {x: Max(mon.l, Min(x, mon.r - w)), y: y}
}

; ---- Water axis ----------------------------------------------------------------------------
; Horizontal place of a water value on a pad, in percent of its zone from the left (0..100), at the middle of
; its 1% cell. 0 = no water: centered.
PadWaterToPct(water)
{
    return water > 0 ? Max(0, Min(100, water - 0.5)) : 50
}

; Water (1..100) at a horizontal place of the pad (percent of its zone from the left, clamped first).
; Exact inverse of PadWaterToPct for 1..100.
PadPctToWater(pct)
{
    return Min(100, Floor(Max(0, Min(100, pct))) + 1)
}

; ---- Opacity axis --------------------------------------------------------------------------
; Vertical place of an opacity on a pad, in percent of its zone from the top (0..100), at the middle of
; its 1% cell. Normal: 1 at the top, 100 at the bottom. maxAtTop: 100 at the top, 1 at the bottom.
PadOpacityToPct(opacity, maxAtTop := false)
{
    pct := opacity - 0.5
    if (maxAtTop)
        pct := 100 - pct
    return Max(0, Min(100, pct))
}

; Opacity (0..100) at a vertical place of the pad (percent of its zone from the top, clamped first).
; Exact inverse of PadOpacityToPct for 1..100, same axis rule.
PadPctToOpacity(pct, maxAtTop := false)
{
    pct := Max(0, Min(100, pct))
    if (maxAtTop)
        pct := 100 - pct
    return Max(0, Min(100, Floor(pct) + 1))
}
