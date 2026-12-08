sub init()
    m.ring = m.top.findNode("ring")
    m.bg = m.top.findNode("bg")
    m.name = m.top.findNode("name")
    m.name.font = brandFont(24, "b")
end sub

sub show()
    m.ring.visible = false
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
    focus()
end sub

sub layout()
    w = m.top.width
    h = m.top.height
    if w <= 0 or h <= 0 then return
    if h >= 72
        padX = 9
        pillH = 58
        padY = Int((h - pillH) / 2)
        m.bg.translation = [padX, padY]
        m.bg.width = w - padX * 2
        m.bg.height = pillH
        m.name.translation = [padX + 16, padY]
        m.name.width = w - (padX + 16) * 2
        m.name.height = pillH
        m.name.maxLines = 1
        m.ring.translation = [0, padY - 9]
        m.ring.width = w
        m.ring.height = pillH + 18
    else
        m.bg.translation = [0, 0]
        m.bg.width = w
        m.bg.height = h
        m.name.translation = [16, 0]
        m.name.width = w - 32
        m.name.height = h
        m.name.maxLines = 1
        m.ring.translation = [-9, -9]
        m.ring.width = w + 18
        m.ring.height = h + 18
    end if
end sub

sub focus()
    m.ring.visible = m.top.focusPercent > 0.5 and m.top.rowListHasFocus and m.top.rowHasFocus
end sub
