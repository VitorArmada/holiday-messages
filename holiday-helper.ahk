; Holiday messages: helper for Windows (AutoHotkey v2)  -  version 7
;
; It waits in the background. When you click "Open WhatsApp" or "Sent, next" on the page,
; it adds the picture and the text to the chat that opens in the WhatsApp app.
; Nothing is sent until you check it and press F8. One press = one person.
;
; The box on the left of the screen says when to wait and when to send.
; F8 = send the message on screen and open the next person.
; F9 = close this script.

#Requires AutoHotkey v2.0
#SingleInstance Force
SetTitleMatchMode 2
CoordMode "Pixel", "Screen"

pageTitle := "Holiday messages"
chatWait := 900     ; milliseconds for the chat to load. Slow PC: try 3000.
readyText := ""     ; the text of the message that is waiting to be sent
failed := false     ; true when the last chat is not complete
busy := false
readyLook := []     ; what the chat looked like when picture and text were in

; Close older copies of this script.
DetectHiddenWindows true
for old in WinGetList("ahk_class AutoHotkey")
    if (old != A_ScriptHwnd && RegExMatch(WinGetTitle(old), "i)next-person|holiday-helper"))
        try WinClose(old)
DetectHiddenWindows false

box := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x08000000")
box.MarginX := 20
box.MarginY := 16
box.SetFont("s20 bold cWhite", "Segoe UI")
boxHead := box.AddText("w320 r1", "")
box.SetFont("s13 norm cWhite", "Segoe UI")
boxBody := box.AddText("w320 r5", "")

Sign("start", "READY  (v7)", "On the page, tick the people, click Send, then click Open WhatsApp.")

lastTitle := OpenTitle()
SetTimer Watch, 150

F8:: PressOnPage()
F9:: ExitApp

; The title of the page. It changes every time somebody is opened: "Holiday messages 1 of 2 [Ana] #1"
OpenTitle() {
    try return WinGetTitle(pageTitle)
    return ""
}

Watch() {
    global lastTitle, busy, readyText
    if busy
        return
    title := OpenTitle()
    if (title = "" || title = lastTitle)
        return
    lastTitle := title
    if !InStr(title, "[") {
        readyText := ""
        return Sign("start", "READY  (v7)", "On the page, tick the people, click Send, then click Open WhatsApp.")
    }
    busy := true
    try Prepare(title)
    finally busy := false
}

Prepare(title) {
    global failed, readyText, readyLook
    readyText := ""
    failed := true
    Sign("wait", "WAIT", "Adding the picture and text.`nDon't touch the mouse or the keyboard.")
    start := A_TickCount
    while !WhatsAppInFront() {
        if (A_TickCount - start > 15000)
            return Problem("WhatsApp did not open. Open it, then click Open again on the page.")
        Sleep 100
    }
    Sleep chatWait
    wrong := FillChat()
    if (wrong != "")
        return Problem(wrong)
    readyLook := Look()
    failed := false
    Sign("go", "CHECK IT", "Name, picture and text all right?`nPress F8: it sends and opens the next person.")
}

; F8: sends the message that is ready, then presses the green button on the page.
; When the last chat was not complete it presses "Open again" instead, and sends nothing.
PressOnPage() {
    global busy, readyText
    if busy
        return
    KeyWait "F8"
    busy := true
    try {
        if !WinExist(pageTitle)
            return Problem("Open the Holiday messages page first, in its own window.")
        if (readyText != "") {
            if !WhatsAppInFront()
                return Sign("bad", "NOT SENT YET", "Click on the WhatsApp chat, then press F8.`nAlready sent it yourself? Click Sent, next on the page.")
            wrong := SendIt()
            if (wrong != "")
                return Problem(wrong)
            readyText := ""
        }
        WinActivate pageTitle
        if !WinWaitActive(pageTitle, , 2)
            return Problem("Could not switch to the page. Click on it and use the green button.")
        Sleep 200
        Send(failed && InStr(OpenTitle(), "[") ? "o" : "n")
    } finally {
        busy := false
    }
}

; Takes the text out of the chat, adds the picture, then puts the text under it.
; Returns what went wrong, or "" when both are in.
FillChat() {
    global readyText
    name := ""
    if RegExMatch(OpenTitle(), "\[(.*?)\]", &found)
        name := found[1]
    if !PictureCopied()
        return "No picture copied. On the page, click Open again."
    picture := ClipboardAll()

    ; The chat is only ready once its text can be taken out, and it must be for the right name.
    message := ""
    start := A_TickCount
    while (message = "") {
        if (A_TickCount - start > 10000) {
            SetClip(picture)
            return "The text did not show up. On the page, click Open again."
        }
        if !WhatsAppInFront() {
            SetClip(picture)
            return "WhatsApp is not in front. On the page, click Open again."
        }
        SetClip("")
        Send "^a"
        Sleep 80
        Send "^x"
        if ClipWait(0.6) && (name = "" || InStr(A_Clipboard, name))
            message := A_Clipboard
        else
            Sleep 300
    }

    ; Text left over from an earlier try can be in there twice: keep it once.
    again := InStr(message, SubStr(message, 1, 20), , , 2)
    if again
        message := RTrim(SubStr(message, 1, again - 1), " `t`r`n")

    if !SetClip(picture)
        return "The clipboard is busy. On the page, click Open again."
    Sleep 300
    before := Look()
    Send "^v"
    start := A_TickCount
    while !Changed(before, Look()) {
        if (A_TickCount - start > 8000)
            return "The picture did not go in. On the page, click Open again."
        Sleep 200
    }
    Sleep 700
    if !WhatsAppInFront()
        return "WhatsApp is not in front. On the page, click Open again."

    SetClip(message)
    Sleep 150
    Send "^v"
    Sleep 400
    copied := CopyBox()
    SetClip(picture)
    if (Squash(copied) != Squash(message))
        return "The text did not go in. Press Esc in WhatsApp, then click Open again on the page."
    readyText := message
    return ""
}

; The text that is in the box where you type.
CopyBox() {
    SetClip("")
    Send "^a"
    Sleep 80
    Send "^c"
    copied := ClipWait(0.6) ? A_Clipboard : ""
    Send "{Right}"
    return copied
}

; Sends the message that is ready. Returns what went wrong, or "" when it went out.
SendIt() {
    picture := ClipboardAll()
    typed := CopyBox()
    SetClip(picture)
    pictureOpen := !Changed(readyLook, Look())
    if (typed = "")   ; nothing to send: sent by hand already, or the text is not selected
        return pictureOpen ? "Click once on the text under the picture, then press F8." : ""
    if !pictureOpen
        return "The picture is not open any more. On the page, click Open again."
    Sign("wait", "SENDING", "Don't touch the mouse or the keyboard.")
    Send "{Enter}"
    start := A_TickCount
    while !Changed(readyLook, Look()) {
        if (A_TickCount - start > 6000)
            return "It did not send. Press send in WhatsApp yourself, then click Sent, next on the page."
        Sleep 200
    }
    Sleep 1200
    return ""
}

; Colours of 30 points in the chat. The opened picture covers the chat, so most of them change.
Look() {
    points := []
    WinGetPos &x, &y, &w, &h, "A"
    loop 6 {
        column := A_Index
        loop 5
            points.Push(PixelGetColor(Round(x + w * (0.40 + column * 0.085)), Round(y + h * (0.20 + A_Index * 0.10))))
    }
    return points
}

Changed(before, now) {
    count := 0
    for i, colour in before
        if (colour != now[i])
            count += 1
    return count >= 8
}

Squash(text) {
    return RegExReplace(text, "\s+")
}

SetClip(value) {
    loop 5 {
        try {
            A_Clipboard := value
            return true
        }
        Sleep 100
    }
    return false
}

; The WhatsApp app, not a WhatsApp Web tab in a browser.
WhatsAppInFront() {
    try {
        if !InStr(WinGetTitle("A"), "WhatsApp")
            return false
        return !RegExMatch(WinGetProcessName("A"), "i)^(chrome|msedge|firefox|brave|opera)\.exe$")
    }
    return false
}

PictureCopied() {
    return DllCall("IsClipboardFormatAvailable", "UInt", 2) || DllCall("IsClipboardFormatAvailable", "UInt", 8)
}

Problem(text) {
    Sign("bad", "DON'T SEND", text)
}

Sign(kind, head, body) {
    static colours := Map("start", "1F4E79", "wait", "B45309", "go", "15803D", "bad", "B91C1C")
    box.BackColor := colours[kind]
    boxHead.Value := head
    boxBody.Value := body
    box.Show("NoActivate x10 y" Round(A_ScreenHeight - 300 * A_ScreenDPI / 96))
    WinRedraw box
}
