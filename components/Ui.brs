' The pieces the pages share: pill buttons, the facts under a title, a title with its one italic word, the system's
' dialogs, and small helpers for the server's JSON.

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
    if primary then l.color = "0x0A0A0FFF" else l.color = "0xEDEDF0FF"
    textX = 40
    if icon <> ""
        ic = g.createChild("Poster")
        ic.uri = "pkg:/images/icon_" + icon + ".png"
        ic.translation = [32, 22]
        ic.width = 32
        ic.height = 32
        if primary then ic.blendColor = "0x0A0A0FFF" else ic.blendColor = "0xEDEDF0FF"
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
            dot.blendColor = "0x5C5C66FF"
            dot.width = 6
            dot.height = 6
            dot.translation = [x + 14, 17]
            x = x + 34
        end if
        if p.star = true
            st = parent.createChild("Poster")
            st.uri = "pkg:/images/icon_star.png"
            st.blendColor = "0xFF7F5CFF"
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
            l.color = "0xEDEDF0FF"
        else
            l.font = brandFont(26, "r")
            l.color = "0xC8C8D0FF"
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
    a.color = "0xEDEDF0FF"
    a.text = plain
    b = parent.createChild("Label")
    b.font = brandFont(Int(size * 1.04), "serif")
    b.color = "0xEDEDF0FF"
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

function kindName(kind as string) as string
    if kind = "movie" then return "Filme"
    if kind = "series" then return "Série"
    if kind = "live" then return "Ao vivo"
    return ""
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
