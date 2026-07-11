#Requires AutoHotkey v2.0
#SingleInstance Force
Persistent

; Roll up a window to a thin title-bar strip, or restore it.
;
;   Ctrl + click on title bar   Toggle roll up / restore
;   Win+Shift+Up                Roll up active window
;   Win+Shift+Down              Restore active window
;
; Apps enforce minimum window heights, so roll-up also clips the window to
; title-bar height when resize alone is not enough. Set titleBarClipHeight
; below (e.g. 96) if tabbed apps like Notepad need a taller visible strip.

titleBarHitZone := 100
titleBarClipHeight := 0   ; 0 = auto; or set pixels, e.g. 48 classic / 96 tabbed
rolledWindows := Map()

OnExit(RestoreAll)

#HotIf MouseInTitleBar()
^$LButton::ToggleRollup(GetWindowUnderMouse())
#HotIf

#HotIf WinExist("A")
#+Up::RollUp(WinExist("A"))
#+Down::Restore(WinExist("A"))
#HotIf

MouseInTitleBar()
{
    global titleBarHitZone

    hwnd := GetWindowUnderMouse()
    if !hwnd
        return false

    CoordMode "Mouse", "Screen"
    MouseGetPos &mx, &my

    lParam := (mx & 0xFFFF) | ((my & 0xFFFF) << 16)
    hit := DllCall("SendMessage", "Ptr", hwnd, "UInt", 0x84, "Ptr", 0, "Ptr", lParam, "Ptr")

    if hit = 2 || (hit >= 10 && hit <= 14)
        return true

    if hit = 1
    {
        try WinGetPos &wx, &wy, &ww,, "ahk_id " hwnd
        catch
            return false
        return mx >= wx && mx < wx + ww && my >= wy && my - wy <= titleBarHitZone
    }

    return false
}

GetWindowUnderMouse()
{
    CoordMode "Mouse", "Screen"
    MouseGetPos ,, &hwnd
    if !hwnd
        return 0
    root := DllCall("GetAncestor", "Ptr", hwnd, "UInt", 2, "Ptr")
    return root ? root : hwnd
}

GetTitleBarClipHeight(hwnd)
{
    global titleBarClipHeight

    if titleBarClipHeight > 0
        return titleBarClipHeight

    dpi := 0
    try dpi := DllCall("User32\GetDpiForWindow", "Ptr", hwnd, "UInt")
    if !dpi
        dpi := A_ScreenDPI

    scale := dpi / 96.0
    return Round((
        DllCall("GetSystemMetrics", "Int", 4)
        + DllCall("GetSystemMetrics", "Int", 33)
        + DllCall("GetSystemMetrics", "Int", 92)
    ) * scale)
}

ApplyRollupClip(hwnd, clipH, width)
{
    rgn := DllCall("CreateRectRgn", "Int", 0, "Int", 0, "Int", width, "Int", clipH, "Ptr")
    DllCall("SetWindowRgn", "Ptr", hwnd, "Ptr", rgn, "Int", true)
}

ClearRollupClip(hwnd)
{
    DllCall("SetWindowRgn", "Ptr", hwnd, "Ptr", 0, "Int", true)
}

ToggleRollup(hwnd)
{
    global rolledWindows

    if rolledWindows.Has(hwnd)
        Restore(hwnd)
    else
        RollUp(hwnd)
}

RollUp(hwnd)
{
    global rolledWindows

    if !hwnd || rolledWindows.Has(hwnd)
        return

    if (WinGetMinMax("ahk_id " hwnd) != 0)
        WinRestore "ahk_id " hwnd

    WinGetPos &x, &y, &w, &h, "ahk_id " hwnd
    clipH := GetTitleBarClipHeight(hwnd)

    rolledWindows[hwnd] := { x: x, y: y, w: w, h: h, clipH: clipH }

    ; Resize as far as the app allows, then clip anything still showing below.
    WinMove x, y, w, clipH, "ahk_id " hwnd
    WinGetPos ,, &wNow, &hNow, "ahk_id " hwnd

    if hNow > clipH
        ApplyRollupClip(hwnd, clipH, wNow)
}

Restore(hwnd)
{
    global rolledWindows

    if !rolledWindows.Has(hwnd)
        return

    old := rolledWindows.Delete(hwnd)
    ClearRollupClip(hwnd)

    if (WinGetMinMax("ahk_id " hwnd) != 0)
        WinRestore "ahk_id " hwnd

    try WinMove old.x, old.y, old.w, old.h, "ahk_id " hwnd
}

RestoreAll(*)
{
    global rolledWindows

    for hwnd, old in rolledWindows.Clone()
    {
        try
        {
            ClearRollupClip(hwnd)
            if (WinGetMinMax("ahk_id " hwnd) != 0)
                WinRestore "ahk_id " hwnd
            WinMove old.x, old.y, old.w, old.h, "ahk_id " hwnd
        }
    }

    rolledWindows := Map()
}
