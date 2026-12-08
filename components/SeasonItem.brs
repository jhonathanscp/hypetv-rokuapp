sub init()
    m.ring = m.top.findNode("ring")
    m.bg = m.top.findNode("bg")
    m.name = m.top.findNode("name")
    m.name.font = brandFont(24, "b")
end sub

sub show()
    c = m.top.itemContent
    if c = invalid then return
    m.name.text = c.title
    current = c.hasField("current") and c.getField("current") = true
    if current
        m.bg.uri = "pkg:/images/pill_sm.9.png"
        m.name.color = "0x0A0A0FFF"
    else
        m.bg.uri = "pkg:/images/pill_glass_sm.9.png"
        m.name.color = "0xEDEDF0FF"
    end if
end sub

sub layout()
    w = m.top.width
    h = m.top.height
    m.bg.width = w
    m.bg.height = h
    m.name.translation = [16, 0]
    m.name.width = w - 32
    m.name.height = h
    m.name.maxLines = 1
    m.ring.translation = [-9, -9]
    m.ring.width = w + 18
    m.ring.height = h + 18
end sub

sub focus()
    m.ring.visible = m.top.focusPercent > 0.5 and m.top.rowListHasFocus and m.top.rowHasFocus
end sub
