#Requires AutoHotkey v2.0
#SingleInstance Force
#MaxThreadsPerHotkey 2
Persistent

; Double-tap Left Ctrl to display the launcher, then enter a two-letter code.
; The launcher remains open until Esc is pressed or a recognized code is used.
; Double-tap Left Ctrl again to dismiss the launcher.
; The typed code is hidden and will not be sent to the active application.
;
;   Left Ctrl, Left Ctrl, E, B   Open eBay in the default browser
;   Left Ctrl, Left Ctrl, Y, T   Open YouTube in a new Chrome window
;   Left Ctrl, Left Ctrl, M      Open Gmail in the default browser
;   Left Ctrl, Left Ctrl, G, H   Open GitHub in the default browser
;   Left Ctrl, Left Ctrl, F, B   Open OneCommander
;   Left Ctrl, Left Ctrl, M, C   Open MultiCharts .NET
;   Left Ctrl, Left Ctrl, N, F   Open Netflix in the default browser
;   Left Ctrl, Left Ctrl, T, A   Open Task Manager
;   Esc                Cancel

activeInput := 0
activePopup := 0
activeStatus := 0
launchRows := Map()
selectedCode := ""
typedCode := ""
mTimer := 0

~LCtrl up::
{
    global activeInput
    static lastTapAt := 0

    ; A Ctrl shortcut (such as Ctrl+C) has another key as its prior key.
    ; Only an unmodified Ctrl tap may arm the launcher.
    if (A_PriorKey != "LControl")
    {
        lastTapAt := 0
        return
    }

    if (A_TickCount - lastTapAt > 350)
    {
        lastTapAt := A_TickCount
        return
    }

    lastTapAt := 0
    if IsObject(activeInput)
    {
        CancelLauncher()
        return
    }

    code := CaptureLaunchCode()
    RunLauncherCode(code)
}

CaptureLaunchCode()
{
    global activeInput, activePopup, activeStatus, selectedCode, typedCode, mTimer

    selectedCode := ""
    typedCode := ""
    popup := ShowLauncherPopup()
    activePopup := popup

    input := InputHook("", "{Escape}")
    activeInput := input
    input.VisibleText := false
    input.VisibleNonText := false
    input.OnChar := HandleLauncherCharacter
    input.Start()
    input.Wait()

    if IsObject(mTimer)
        SetTimer mTimer, 0
    mTimer := 0

    code := selectedCode != "" ? selectedCode : typedCode

    ; Launch immediately, but keep the launcher visible with the selected row highlighted.
    if (label := GetLaunchLabel(code)) != ""
    {
        HighlightLaunchRow(code, "Launching " label "...")
        RunLauncherCode(code)
        Sleep 1500
        code := ""
    }
    else if (code != "")
    {
        if IsObject(activeStatus)
            activeStatus.Value := "Not recognized: " StrUpper(code) " — no program will be launched"
        Sleep 1500
        code := ""
    }

    if (activeInput == input)
        activeInput := 0
    if (activePopup == popup)
        activePopup := 0
    activeStatus := 0
    try popup.Destroy()

    return code
}

ShowLauncherPopup()
{
    global activeStatus, launchRows

    launchRows := Map()
    popup := Gui("+AlwaysOnTop +ToolWindow -Caption", "Quick Launcher")
    popup.MarginX := 22
    popup.MarginY := 16
    popup.SetFont("s12", "Segoe UI")
    popup.AddText("xm ym", "Quick Launcher")
    popup.SetFont("s10", "Segoe UI")
    ebayText := popup.AddText("xm y+10 w300 +0x200", "EB    Open eBay")
    youtubeText := popup.AddText("xm y+6 w300 +0x200", "YT    Open YouTube in a new Chrome window")
    gmailText := popup.AddText("xm y+6 w300 +0x200", "M     Open Gmail")
    githubText := popup.AddText("xm y+6 w300 +0x200", "GH    Open GitHub")
    oneCommanderText := popup.AddText("xm y+6 w300 +0x200", "FB    Open OneCommander")
    multiChartsText := popup.AddText("xm y+6 w300 +0x200", "MC    Open MultiCharts .NET")
    netflixText := popup.AddText("xm y+6 w300 +0x200", "NF    Open Netflix")
    taskManagerText := popup.AddText("xm y+6 w300 +0x200", "TA    Open Task Manager")
    activeStatus := popup.AddText("xm y+16 w300 h46 +0x200", "Type a shortcut code, or click an item")
    activeStatus.SetFont("s11 bold c0078D4")
    ebayText.OnEvent("Click", SelectLaunchCode.Bind("eb"))
    youtubeText.OnEvent("Click", SelectLaunchCode.Bind("yt"))
    gmailText.OnEvent("Click", SelectLaunchCode.Bind("m"))
    githubText.OnEvent("Click", SelectLaunchCode.Bind("gh"))
    oneCommanderText.OnEvent("Click", SelectLaunchCode.Bind("fb"))
    multiChartsText.OnEvent("Click", SelectLaunchCode.Bind("mc"))
    netflixText.OnEvent("Click", SelectLaunchCode.Bind("nf"))
    taskManagerText.OnEvent("Click", SelectLaunchCode.Bind("ta"))
    launchRows["eb"] := ebayText
    launchRows["yt"] := youtubeText
    launchRows["m"] := gmailText
    launchRows["gh"] := githubText
    launchRows["fb"] := oneCommanderText
    launchRows["mc"] := multiChartsText
    launchRows["nf"] := netflixText
    launchRows["ta"] := taskManagerText
    popup.Show("AutoSize Center")

    return popup
}

SelectLaunchCode(code, *)
{
    global activeInput, selectedCode

    selectedCode := code
    if IsObject(activeInput)
        activeInput.Stop()
}

HandleLauncherCharacter(input, character)
{
    global mTimer, selectedCode, typedCode

    typedCode .= StrLower(character)

    ; M has a short grace period so MC can launch MultiCharts.
    if (typedCode = "m")
    {
        mTimer := ResolveSingleM.Bind(input)
        SetTimer mTimer, -700
    }
    else if (StrLen(typedCode) >= 2)
    {
        if IsObject(mTimer)
            SetTimer mTimer, 0
        mTimer := 0
        selectedCode := typedCode
        input.Stop()
    }
}

ResolveSingleM(input)
{
    global activeInput, mTimer, selectedCode, typedCode

    mTimer := 0
    if (activeInput == input && typedCode = "m")
    {
        selectedCode := "m"
        input.Stop()
    }
}

CancelLauncher()
{
    global activeInput, activePopup, activeStatus, mTimer, selectedCode

    selectedCode := ""
    if IsObject(mTimer)
        SetTimer mTimer, 0
    mTimer := 0
    if IsObject(activeInput)
        activeInput.Stop()
    if IsObject(activePopup)
        try activePopup.Destroy()
    activeInput := 0
    activePopup := 0
    activeStatus := 0
}

HighlightLaunchRow(code, status)
{
    global activePopup, activeStatus, launchRows

    if launchRows.Has(code)
    {
        row := launchRows[code]
        row.Opt("cFFFFFF Background008C45")
        row.SetFont("bold")
    }
    if IsObject(activeStatus)
        activeStatus.Value := status
    ; Force the selected green row to draw before the program takes focus.
    if IsObject(activePopup)
        try activePopup.Show("AutoSize Center")
}

GetLaunchLabel(code)
{
    if (code = "eb")
        return "eBay"
    if (code = "yt")
        return "YouTube"
    if (code = "m")
        return "Gmail"
    if (code = "gh")
        return "GitHub"
    if (code = "fb")
        return "OneCommander"
    if (code = "mc")
        return "MultiCharts .NET"
    if (code = "nf")
        return "Netflix"
    if (code = "ta")
        return "Task Manager"
    return ""
}

RunLauncherCode(code)
{
    if (code = "eb")
        Run "https://www.ebay.com"
    else if (code = "yt")
        Run '"C:\Program Files\Google\Chrome\Application\chrome.exe" --new-window https://www.youtube.com'
    else if (code = "m")
        Run "https://mail.google.com"
    else if (code = "gh")
        Run "https://github.com"
    else if (code = "fb")
        Run "shell:AppsFolder\44576milosp.OneCommander_p0rg76fmnrgsm!App"
    else if (code = "mc")
        Run '"C:\Program Files\TS Support\MultiCharts .NET64 Special Edition\MultiCharts64.exe"'
    else if (code = "nf")
        Run "https://www.netflix.com"
    else if (code = "ta")
        Run "taskmgr.exe"
}
