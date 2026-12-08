sub init()
    m.ring = m.top.findNode("ring")
    m.bg = m.top.findNode("bg")
    m.icon = m.top.findNode("icon")
    m.letter = m.top.findNode("letter")
    m.keyFontKey = ""
    m.keyStyleKey = ""
    m.ringShown = false
    m.laidW = -1
    m.laidH = -1
    m.laidIconVis = false
end sub

sub show()
    c = m.top.itemContent
    if c = invalid then return
    icon = ""
    if c.hasField("icon") then icon = c.getField("icon")
    white = c.hasField("white") and c.getField("white") = true
    size = 48
    if c.hasField("size") then size = c.getField("size")
    if m.letter.text <> c.title then m.letter.text = c.title
    ' Only touch the icon poster, its font and the key's colors when that part actually changed.
    iconUri = ""
    iconVis = icon <> ""
    if iconVis then iconUri = "pkg:/images/icon_" + icon + ".png"
    if m.icon.uri <> iconUri then m.icon.uri = iconUri
    if m.icon.visible <> iconVis then m.icon.visible = iconVis
    fontKey = "r" + size.ToStr()
    if iconVis
        fontKey = "b22"
        if m.keyFontKey <> fontKey
            m.letter.font = brandFont(22, "b")
            m.keyFontKey = fontKey
        end if
    else if m.keyFontKey <> fontKey
        m.letter.font = brandFont(size, "r")
        m.keyFontKey = fontKey
    end if
    styleKey = "n"
    if white then styleKey = "w"
    if m.keyStyleKey <> styleKey
        m.keyStyleKey = styleKey
        if white
            if m.bg.uri <> "pkg:/images/key_white.9.png" then m.bg.uri = "pkg:/images/key_white.9.png"
            m.letter.color = "0x0A0A0FFF"
            m.icon.blendColor = "0x0A0A0FFF"
        else
            if m.bg.uri <> "pkg:/images/key.9.png" then m.bg.uri = "pkg:/images/key.9.png"
            m.letter.color = "0xEDEDF0FF"
            m.icon.blendColor = "0xC8C8D0FF"
        end if
    end if
    layout()
end sub

sub layout()
    w = m.top.width
    h = m.top.height
    if w <= 0 or h <= 0 then return
    ' Geometry also follows whether the icon is showing, so that state is part of the guard.
    if w = m.laidW and h = m.laidH and m.icon.visible = m.laidIconVis then return
    m.laidW = w
    m.laidH = h
    m.laidIconVis = m.icon.visible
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
    ringVis = m.top.gridHasFocus and (m.top.itemHasFocus or m.top.focusPercent > 0.5)
    if ringVis = m.ringShown then return
    m.ringShown = ringVis
    m.ring.visible = ringVis
end sub
