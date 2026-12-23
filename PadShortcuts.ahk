; =====================================================================
; PadShortcuts.ahk  -  the keyboard shortcuts of BrushPad
; Included by the main script (#Include), after PadStore.ahk. Do not run it on its own.
; The add-pad hotkey, the lines of the Shortcuts window, and the capture of the keys typed in it.
; The window itself is drawn by PadView.ahk; the shortcuts sent to Rebelle are kept by RebelleHost.ahk;
; saving is done by PadStore.ahk. The main script registers the saved shortcuts at start.
; =====================================================================

global AddPadHotkey := ""                ; full name of the registered add-pad hotkey ("~Space & b up"), "" = none
global ShortcutCapture := ""            ; {id, hook, held, mods, first, result} while a Shortcuts field captures

GetDefaultAddPadShortcut() => "Space & b"

; Condition of the add-pad shortcut: one named function, so every SetAddPadShortcut works in the same context.
; Rebelle in front and no text field focused (e.g. a layer name: the keys are typed there).
IsAddPadShortcutActive(*) => GetActiveNavWindowHwnd() && !IsTextFieldFocused()

; Registers the add-pad shortcut (hotkey syntax: "Space & b", "^+b"...), active in Rebelle only.
; Two-key combination: "~" keeps the first key working in Rebelle. Modifiers + key: the key is not passed on.
; Fires on release. False (previous shortcut kept) if AutoHotkey refuses it.
SetAddPadShortcut(shortcut)
{
    global AddPadHotkey

    shortcut := Trim(shortcut)
    name := (InStr(shortcut, " & ") ? "~" : "") . shortcut . " up"
    HotIf IsAddPadShortcutActive
    try {
        Hotkey(name, (*) => HandleStickyBrushShortcut(), "On")
    } catch {
        HotIf
        return false
    }
    if (AddPadHotkey != "" && AddPadHotkey != name)
        try Hotkey(AddPadHotkey, "Off")
    HotIf
    AddPadHotkey := name
    return true
}

; The add-pad shortcut in hotkey syntax ("Space & b"), from the registered hotkey name
GetAddPadShortcut() => RegExReplace(AddPadHotkey, "^~|\s+up$")

; Shortcuts window: applies a shortcut (id = "BrushDelete", "FavoritesCategory" or "AddPad") and saves
; it (PadStore). Refused when another line already uses it, or when it cannot be registered.
ApplyShortcut(id, shortcut)
{
    for otherId, otherName in ShortcutNames() {
        if (otherId != id && StrLower(shortcut) = StrLower(GetShortcutById(otherId))) {
            ShowOSD("Already used by: " . otherName, 3000)
            RefreshShortcutsGui()
            return false
        }
    }
    switch id {
        case "AddPad": ok := SetAddPadShortcut(shortcut)
        case "FavoritesCategory": ok := SetFavoritesShortcut(shortcut)
        default: ok := SetBrushDeleteShortcut(shortcut)
    }
    if (!ok) {
        ShowOSD("Shortcut refused.", 2500)
        RefreshShortcutsGui()
        return false
    }
    SaveShortcut(id, shortcut)
    RefreshShortcutsGui()
    if (id = "BrushDelete")
        ShowOSD("Make sure to add the same shortcut in Rebelle's shortcuts.", 3500)
    else if (id = "FavoritesCategory")
        ShowOSD("Make sure Rebelle uses the same shortcut for the Favorites brushes.", 3500)
    return true
}

; The lines of the Shortcuts window: id -> name shown to the user
ShortcutNames() => Map("BrushDelete", "Delete brush preset", "FavoritesCategory", "Favorites brushes"
    , "AddPad", "Add brush / Global pad")

GetShortcutById(id)
{
    switch id {
        case "AddPad": return GetAddPadShortcut()
        case "FavoritesCategory": return GetFavoritesShortcut()
        default: return GetBrushDeleteShortcut()
    }
}

; Rebelle shortcuts (sent to Rebelle) need a modifier + key; a user shortcut may be two keys.
IsRebelleShortcutId(id) => (id = "BrushDelete" || id = "FavoritesCategory")

; Shortcuts window: a click on a field captures the keys. Applied when the last key is released:
; modifiers + key ("^+b") or two keys ("Space & b", not for Rebelle). Esc, the window losing
; activation or 10 s without a result cancel (the previous value comes back).
StartShortcutCapture(id)
{
    global ShortcutCapture

    StopShortcutCapture()
    ih := InputHook("L0 T10")                 ; no text, 10 s at most
    ih.KeyOpt("{All}", "NS")                  ; every key reported and blocked (nothing reaches another window)
    ih.OnKeyDown := ShortcutCaptureKeyDown
    ih.OnKeyUp := ShortcutCaptureKeyUp
    ih.OnEnd := ShortcutCaptureEnd            ; timeout
    ShortcutCapture := {id: id, hook: ih, held: Map(), mods: "", first: "", result: ""}
    OnMessage(0x0006, ShortcutsGuiActivate)   ; WM_ACTIVATE: the capture never outlives the window's focus
    ShowShortcutCapturePrompt(id)
    ih.Start()
}

; Ends a capture without applying it (safe to call when none is running)
StopShortcutCapture()
{
    global ShortcutCapture

    cap := ShortcutCapture
    ShortcutCapture := ""
    OnMessage(0x0006, ShortcutsGuiActivate, 0)
    if (IsObject(cap))
        try cap.hook.Stop()
    RefreshShortcutsGui()
}

; End of a hook (timeout): only the hook of the running capture stops it, never a late one
ShortcutCaptureEnd(ih)
{
    global ShortcutCapture

    if (IsObject(ShortcutCapture) && ShortcutCapture.hook = ih)
        StopShortcutCapture()
}

ShortcutsGuiActivate(wParam, lParam, msg, hwnd)
{
    global ShortcutsGui

    if (IsObject(ShortcutsGui) && hwnd = ShortcutsGui.Hwnd && (wParam & 0xFFFF) = 0)
        StopShortcutCapture()
}

; "^", "+", "!" for Ctrl, Shift, Alt; "#" for Win (ignored); "" for any other key
ShortcutModifierSymbol(name)
{
    switch name {
        case "LControl", "RControl", "Control": return "^"
        case "LShift", "RShift", "Shift": return "+"
        case "LAlt", "RAlt", "Alt": return "!"
        case "LWin", "RWin": return "#"
    }
    return ""
}

ShortcutCaptureKeyDown(ih, vk, sc)
{
    global ShortcutCapture

    cap := ShortcutCapture
    if (!IsObject(cap))
        return
    name := GetKeyName(Format("vk{:x}sc{:x}", vk, sc))
    if (name = "Escape") {
        StopShortcutCapture()
        return
    }
    if (name = "" || cap.held.Has(name))      ; auto-repeat of a held key
        return
    cap.held[name] := true
    mod := ShortcutModifierSymbol(name)
    if (mod = "#")
        return
    if (mod != "") {
        if (!InStr(cap.mods, mod))
            cap.mods .= mod
        return
    }
    if (cap.result != "")
        return
    if (cap.mods != "") {
        ordered := ""
        for m in ["^", "+", "!"]
            if (InStr(cap.mods, m))
                ordered .= m
        cap.result := ordered . name
    } else if (cap.first != "")
        cap.result := cap.first . " & " . name
    else
        cap.first := name
}

ShortcutCaptureKeyUp(ih, vk, sc)
{
    global ShortcutCapture

    cap := ShortcutCapture
    if (!IsObject(cap))
        return
    name := GetKeyName(Format("vk{:x}sc{:x}", vk, sc))
    if (!cap.held.Has(name))                  ; held before the capture started
        return
    cap.held.Delete(name)
    if (cap.held.Count)
        return
    id := cap.id, result := cap.result
    StopShortcutCapture()
    if (result = "") {
        ShowOSD("Use a modifier or two keys.", 2500)
        return
    }
    if (IsRebelleShortcutId(id) && InStr(result, " & ")) {
        ShowOSD("Rebelle needs a modifier + key.", 2500)
        return
    }
    ApplyShortcut(id, result)
}
