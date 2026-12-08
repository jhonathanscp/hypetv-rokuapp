' The pieces the pages share: pill buttons, the facts under a title, a title with its one italic word, the system's
' dialogs, and small helpers for the server's JSON.

' ---- Palette ---------------------------------------------------------------------------------------------------
' The app's colors in one place (0xRRGGBBAA): assign the result to .color/.blendColor; never compare a node's
' .color read-back (an roInt) against these strings.
function hypColor(name as string) as string
    if name = "bg" then return "0x0A0A0FFF"
    if name = "text" then return "0xEDEDF0FF"
    if name = "muted" then return "0xC8C8D0FF"
    if name = "faint" then return "0x9A9AA6FF"
    if name = "accent" then return "0xFF7F5CFF"
    if name = "error" then return "0xFF8A8EFF"
    if name = "sep" then return "0x5C5C66FF"
    return "0xEDEDF0FF"
end function

' Label color paired with a focused pill: dark text on the white pill, light text otherwise.
function hypFocusLabelColor(focused as boolean) as string
    if focused then return hypColor("bg")
    return hypColor("text")
end function

' ---- Buttons ---------------------------------------------------------------------------------------------------

' A pill button at `x` (76 px tall): white for the action, glass for the rest, an icon and its label; sized to the
' label. The ring stands 9 px off it when in focus (paintButtons).
function makeButton(parent as object, x as integer, label as string, icon as string, primary as boolean) as object
    g = parent.createChild("Group")
    g.translation = [x, 0]
    ring = g.createChild("Poster")
    ring.uri = "pkg:/images/ring_pill.9.png"
    ring.translation = [-9, -9]
    ring.height = 94
    ring.visible = false
    bg = g.createChild("Poster")
    if primary then bg.uri = "pkg:/images/pill.9.png" else bg.uri = "pkg:/images/pill_glass.9.png"
    bg.height = 76
    l = g.createChild("Label")
    l.font = brandFont(28, "b")
    l.text = label
    l.height = 76
    l.vertAlign = "center"
    if primary then l.color = hypColor("bg") else l.color = hypColor("text")
    textX = 40
    if icon <> ""
        ic = g.createChild("Poster")
        ic.uri = "pkg:/images/icon_" + icon + ".png"
        ic.translation = [32, 22]
        ic.width = 32
        ic.height = 32
        if primary then ic.blendColor = hypColor("bg") else ic.blendColor = hypColor("text")
        textX = 80
    end if
    l.translation = [textX, 0]
    w = Int(textX + l.boundingRect().width + 40)
    bg.width = w
    ring.width = w + 18
    return { group: g, ring: ring, width: w }
end function

' A row of buttons from `x`, 22 px apart: [{ label, icon, primary }] → the buttons.
function makeButtons(parent as object, specs as object) as object
    clearChildren(parent)
    out = []
    x = 0
    for each s in specs
        b = makeButton(parent, x, s.label, s.icon, s.primary = true)
        out.push(b)
        x = x + b.width + 22
    end for
    return out
end function

sub paintButtons(list as dynamic, index as dynamic, focused as boolean)
    if list = invalid or index = invalid then return
    for i = 0 to list.Count() - 1
        list[i].ring.visible = focused and i = index
    end for
end sub

' Left/right along a row of buttons; what's past either end is the caller's (the menu, usually). Returns the index.
function moveAlong(list as object, index as integer, key as string) as integer
    if key = "left" and index > 0 then return index - 1
    if key = "right" and index < list.Count() - 1 then return index + 1
    return index
end function

' ---- Text ------------------------------------------------------------------------------------------------------

' The facts under a title: "2026 · ★ 7,8 · 2h 31min · Ação · Aventura", dots between them.
sub makeFacts(parent as object, year as string, rating as string, duration as string, genres as string)
    clearChildren(parent)
    parts = []
    if year <> "" then parts.push({ text: year })
    if rating <> "" then parts.push({ text: rating, star: true })
    if duration <> "" then parts.push({ text: duration })
    if genres <> "" then parts.push({ text: genres })
    x = 0
    for i = 0 to parts.Count() - 1
        p = parts[i]
        if i > 0
            dot = parent.createChild("Poster")
            dot.uri = "pkg:/images/sep.png"
            dot.blendColor = hypColor("sep")
            dot.width = 6
            dot.height = 6
            dot.translation = [x + 14, 17]
            x = x + 34
        end if
        if p.star = true
            st = parent.createChild("Poster")
            st.uri = "pkg:/images/icon_star.png"
            st.blendColor = hypColor("accent")
            st.width = 24
            st.height = 24
            st.translation = [x, 8]
            x = x + 32
        end if
        l = parent.createChild("Label")
        l.text = p.text
        l.translation = [x, 0]
        l.height = 40
        l.vertAlign = "center"
        if p.star = true
            l.font = brandFont(26, "b")
            l.color = hypColor("text")
        else
            l.font = brandFont(26, "r")
            l.color = hypColor("muted")
        end if
        w = l.boundingRect().width
        if x + w > 1500
            l.width = 1500 - x
            w = 1500 - x
        end if
        x = x + w
    end for
end sub

' A big title in Instrument Sans with its last word in Instrument Serif italic ("Conecte sua lista").
sub accentTitle(parent as object, plain as string, accent as string, size as integer, breakLine as boolean)
    clearChildren(parent)
    a = parent.createChild("Label")
    a.font = brandFont(size, "b")
    a.color = hypColor("text")
    a.text = plain
    b = parent.createChild("Label")
    b.font = brandFont(Int(size * 1.04), "serif")
    b.color = hypColor("text")
    b.text = accent
    if breakLine
        b.translation = [0, Int(size * 1.02)]
    else
        b.translation = [Int(a.boundingRect().width + size * 0.22), 0]
    end if
end sub

' A label's height as drawn (its text wrapped), or `fallback` when the box can't say yet.
function heightOf(label as object, fallback as integer) as integer
    rect = label.localBoundingRect()
    if rect <> invalid and rect.height > 0 then return Int(rect.height)
    return fallback
end function

' ---- The system's dialogs -------------------------------------------------------------------------------------------

' A question with buttons (StandardMessageDialog, or the older Dialog): `handler` gets buttonSelected.
sub confirm(title as string, message as string, buttons as object, handler as string)
    dlg = CreateObject("roSGNode", "StandardMessageDialog")
    standard = dlg <> invalid
    if not standard then dlg = CreateObject("roSGNode", "Dialog")
    dlg.title = title
    if message <> ""
        if standard then dlg.message = [message] else dlg.message = message
    end if
    dlg.buttons = buttons
    dlg.observeField("buttonSelected", handler)
    dlg.observeField("wasClosed", "onDialogClosed")
    m.top.dialog = dlg
end sub

sub onDialogClosed()
    if m.top.dialog = invalid then focusZone(m.zone)
end sub

' ---- The server's JSON -----------------------------------------------------------------------------------------------

' A number or text from JSON as text ("123", not " 123"); "" for anything else.
function text(value as dynamic) as string
    if value = invalid then return ""
    kind = type(value)
    if kind = "roString" or kind = "String" then return value
    if kind = "roInt" or kind = "roInteger" or kind = "Integer" or kind = "roLongInteger" or kind = "LongInteger" then return value.ToStr()
    if kind = "roFloat" or kind = "Float" or kind = "roDouble" or kind = "Double"
        if value = Int(value) then return Int(value).ToStr()
        return Str(value).Trim()
    end if
    return ""
end function

function isTrue(value as dynamic) as boolean
    kind = type(value)
    if kind = "roBoolean" or kind = "Boolean" then return value
    return false
end function

function arrayOf(value as dynamic) as object
    if type(value) = "roArray" then return value
    return []
end function

function firstOf(a as string, b as string) as string
    if a <> "" then return a
    return b
end function

' "7.5" → "7,5"; nothing for none or zero.
function score(rating as dynamic) as string
    v = Val(text(rating))
    if v <= 0 then return ""
    n = Int(v * 10 + 0.5)
    return (n \ 10).ToStr() + "," + (n mod 10).ToStr()
end function

' A picture from the server: "api/img?u=…" put after the server, TMDB's and other full addresses as they are.
function picture(uri as dynamic) as string
    u = text(uri)
    if u = "" then return ""
    if Left(u, 4) = "http" then return u
    return m.server + u
end function

' Percent-encoding for a URL's query or a header (a Roku won't make a roUrlTransfer on the screen's thread to do it).
function esc(value as string) as string
    ba = CreateObject("roByteArray")
    ba.FromAsciiString(value)
    hex = "0123456789ABCDEF"
    out = ""
    for each b in ba
        if (b >= 48 and b <= 57) or (b >= 65 and b <= 90) or (b >= 97 and b <= 122) or b = 45 or b = 46 or b = 95 or b = 126
            out = out + Chr(b)
        else
            out = out + "%" + Mid(hex, (b \ 16) + 1, 1) + Mid(hex, (b mod 16) + 1, 1)
        end if
    end for
    return out
end function

' "1:02:05" / "12:05" for a position in seconds.
function clockOf(seconds as dynamic) as string
    s = 0
    if seconds <> invalid then s = Int(seconds)
    if s < 0 then s = 0
    h = s \ 3600
    mm = (s mod 3600) \ 60
    ss = s mod 60
    tail = Right("0" + mm.ToStr(), 2) + ":" + Right("0" + ss.ToStr(), 2)
    if h > 0 then return h.ToStr() + ":" + tail
    return mm.ToStr() + ":" + Right("0" + ss.ToStr(), 2)
end function

' "faltam 19 min", "faltam 1h 41min".
function leftOf(t as dynamic, d as dynamic) as string
    if t = invalid or d = invalid or d <= 0 then return ""
    rest = Int((d - t) / 60)
    if rest < 1 then rest = 1
    if rest >= 60 then return "faltam " + (rest \ 60).ToStr() + "h " + Right("0" + (rest mod 60).ToStr(), 2) + "min"
    return "faltam " + rest.ToStr() + " min"
end function

sub clearChildren(node as object)
    node.removeChildrenIndex(node.getChildCount(), 0)
end sub

function joinStrings(items as object, sep as string) as string
    out = ""
    for each item in items
        if out <> "" then out = out + sep
        out = out + text(item)
    end for
    return out
end function

function deviceVideoCaps() as object
    if m.deviceCaps <> invalid then return m.deviceCaps
    caps = { videoMode: "N/D", is4k: false, hevc8: false, hevc10: false, hdr: [] }
    di = CreateObject("roDeviceInfo")
    if di <> invalid
        vm = text(di.GetVideoMode())
        if vm <> ""
            caps.videoMode = vm
            caps.is4k = Left(vm, 5) = "2160p"
        end if
        c10 = di.CanDecodeVideo({ Codec: "hevc", Profile: "main10", Level: "5.1" })
        if type(c10) = "roAssociativeArray" and c10.result = true then caps.hevc10 = true
        c8 = di.CanDecodeVideo({ Codec: "hevc", Profile: "main", Level: "5.1" })
        if type(c8) = "roAssociativeArray" and c8.result = true then caps.hevc8 = true
        dp = di.GetDisplayProperties()
        if type(dp) = "roAssociativeArray"
            if dp.dolbyVision = true then caps.hdr.push("Dolby Vision")
            if dp.hdr10 = true then caps.hdr.push("HDR10")
            if dp.hlg = true then caps.hdr.push("HLG")
        end if
    end if
    m.deviceCaps = caps
    return caps
end function

' ---- Xtream helpers & formatting --------------------------------------------------------------------------------

function supportsXtreamApi(l as dynamic) as boolean
    if l = invalid then return false
    return text(l.servidor) <> "" and text(l.usuario) <> "" and text(l.senha) <> ""
end function

function xtreamBaseUrl(l as object) as string
    base = text(l.servidor)
    while Right(base, 1) = "/"
        base = Left(base, Len(base) - 1)
    end while
    if Instr(1, base, "://") = 0 then base = "http://" + base
    return base + "/player_api.php?username=" + esc(text(l.usuario)) + "&password=" + esc(text(l.senha))
end function

function isValidUtf8Bytes(ba as object) as boolean
    if ba = invalid or ba.Count() = 0 then return false
    cnt = ba.Count()
    idx = 0
    while idx < cnt
        b = ba[idx]
        if b < 128
            if b < 32 and b <> 9 and b <> 10 and b <> 13 then return false
            if b = 127 then return false
            idx = idx + 1
        else if b >= 194 and b <= 223
            if idx + 1 >= cnt then return false
            b2 = ba[idx + 1]
            if b2 < 128 or b2 > 191 then return false
            if b = 194 and b2 < 160 then return false
            idx = idx + 2
        else if b >= 224 and b <= 239
            if idx + 2 >= cnt then return false
            b2 = ba[idx + 1]
            b3 = ba[idx + 2]
            if b2 < 128 or b2 > 191 or b3 < 128 or b3 > 191 then return false
            if b = 224 and b2 < 160 then return false
            idx = idx + 3
        else if b >= 240 and b <= 244
            if idx + 3 >= cnt then return false
            b2 = ba[idx + 1]
            b3 = ba[idx + 2]
            b4 = ba[idx + 3]
            if b2 < 128 or b2 > 191 or b3 < 128 or b3 > 191 or b4 < 128 or b4 > 191 then return false
            idx = idx + 4
        else
            return false
        end if
    end while
    return true
end function

function sanitizeUiText(raw as string) as string
    if raw = "" then return ""
    s = raw.Replace(Chr(8226), " - ").Replace(Chr(8212), " - ").Replace(Chr(8211), " - ").Replace(Chr(8722), " - ")
    s = s.Replace(Chr(8230), "...").Replace(Chr(8220), Chr(34)).Replace(Chr(8221), Chr(34)).Replace(Chr(8216), "'").Replace(Chr(8217), "'").Replace(Chr(160), " ")
    out = ""
    for i = 1 to Len(s)
        ch = Mid(s, i, 1)
        code = Asc(ch)
        if (code >= 32 and code <= 126) or (code >= 160 and code <= 255 and code <> 173)
            out = out + ch
        end if
    end for
    while Instr(1, out, "  ") > 0
        out = out.Replace("  ", " ")
    end while
    return out.Trim()
end function

function decodeXtreamText(raw as dynamic) as string
    s = text(raw).Trim()
    if s = "" then return ""
    if Len(s) >= 4 and (Len(s) mod 4) = 0
        if m.b64Re = invalid then m.b64Re = CreateObject("roRegex", "^[A-Za-z0-9+/]+={0,2}$", "")
        if m.b64Re.IsMatch(s)
            ba = CreateObject("roByteArray")
            ba.FromBase64String(s)
            if ba.Count() > 0 and isValidUtf8Bytes(ba)
                decoded = ba.ToAsciiString()
                decoded = decoded.Replace(Chr(13), " ").Replace(Chr(10), " ").Trim()
                if decoded <> "" then return sanitizeUiText(decoded)
            end if
        end if
    end if
    return sanitizeUiText(s)
end function

function formatEpochDate(epochVal as dynamic) as string
    raw = LCase(text(epochVal).Trim())
    if raw = "" or raw = "null" then return ""
    secVal = Val(raw)
    if secVal <= 0 then return ""
    dt = CreateObject("roDateTime")
    dt.FromSeconds(Int(secVal))
    dt.ToLocalTime()
    dd = Right("0" + dt.GetDayOfMonth().ToStr(), 2)
    mm = Right("0" + dt.GetMonth().ToStr(), 2)
    yyyy = dt.GetYear().ToStr()
    return dd + "/" + mm + "/" + yyyy
end function

function formatEpochTime(epochVal as dynamic) as string
    raw = LCase(text(epochVal).Trim())
    if raw = "" or raw = "null" then return ""
    secVal = Val(raw)
    if secVal <= 0 then return ""
    dt = CreateObject("roDateTime")
    dt.FromSeconds(Int(secVal))
    dt.ToLocalTime()
    hh = Right("0" + dt.GetHours().ToStr(), 2)
    mm = Right("0" + dt.GetMinutes().ToStr(), 2)
    return hh + ":" + mm
end function

function parseDurationSeconds(durText as string, fallback = 3600 as integer) as integer
    s = LCase(text(durText).Trim())
    if s = "" then return fallback
    if Instr(1, s, ":") > 0
        parts = s.Split(":")
        if parts.Count() = 3
            total = Int(Val(parts[0])) * 3600 + Int(Val(parts[1])) * 60 + Int(Val(parts[2]))
            if total > 0 then return total
        else if parts.Count() = 2
            total = Int(Val(parts[0])) * 60 + Int(Val(parts[1]))
            if total > 0 then return total
        end if
    end if
    totalSec = 0
    hAt = Instr(1, s, "h")
    if hAt > 1
        hrs = Int(Val(Left(s, hAt - 1)))
        if hrs > 0 then totalSec = totalSec + hrs * 3600
        restStr = Mid(s, hAt + 1).Trim()
        mins = Int(Val(restStr))
        if mins > 0 then totalSec = totalSec + mins * 60
        if totalSec > 0 then return totalSec
    end if
    minsOnly = Int(Val(s))
    if minsOnly > 0 then return minsOnly * 60
    return fallback
end function
