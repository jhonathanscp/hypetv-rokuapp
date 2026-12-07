sub init()
    m.ring = m.top.findNode("ring")
    m.bg = m.top.findNode("bg")
    m.icon = m.top.findNode("icon")
    m.letter = m.top.findNode("letter")
end sub

sub show()
    c = m.top.itemContent
    if c = invalid then return
    icon = ""
    if c.hasField("icon") then icon = c.getField("icon")
    white = c.hasField("white") and c.getField("white") = true
    size = 48
    if c.hasField("size") then size = c.getField("size")
    m.letter.text = c.title
    if icon <> ""
        m.icon.uri = "pkg:/images/icon_" + icon + ".png"
        m.icon.visible = true
        m.letter.font = brandFont(22, "b")
    else
        m.icon.visible = false
        m.letter.font = brandFont(size, "r")
    end if
    if white
        m.bg.uri = "pkg:/images/key_white.9.png"
        m.letter.color = "0x0A0A0FFF"
        m.icon.blendColor = "0x0A0A0FFF"
    else
        m.bg.uri = "pkg:/images/key.9.png"
        m.letter.color = "0xEDEDF0FF"
        m.icon.blendColor = "0xC8C8D0FF"
    end if
    layout()
end sub

sub layout()
    w = m.top.width
    h = m.top.height
    if w <= 0 or h <= 0 then return
    m.ring.width = w
    m.ring.height = h
    m.bg.width = w - 18
    m.bg.height = h - 18
    if m.icon.visible
        m.icon.translation = [(w - 34) / 2, h / 2 - 34]
        m.letter.translation = [9, h / 2 + 4]
        m.letter.width = w - 18
        m.letter.height = 30
    else
        m.letter.translation = [9, 9]
        m.letter.width = w - 18
        m.letter.height = h - 18
    end if
end sub

' Its own white ring when in focus, 9 px off the panel (the grid's focus picture is drawn under the neighbours).
sub focus()
    m.ring.visible = m.top.gridHasFocus and (m.top.itemHasFocus or m.top.focusPercent > 0.5)
end sub
