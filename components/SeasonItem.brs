sub init()
    m.ring = m.top.findNode("ring")
    m.bg = m.top.findNode("bg")
    m.name = m.top.findNode("name")
    m.name.font = brandFont(24, "b")
    m.name.maxLines = 1
    m.boundCurrent = invalid
    m.ringShown = false
    m.laidW = -1
    m.laidH = -1
end sub

sub show()
    m.ring.visible = false
    m.ringShown = false
    c = m.top.itemContent
    if c = invalid then return
    if m.name.text <> c.title then m.name.text = c.title
    current = c.hasField("current") and c.getField("current") = true
    ' The pill's picture and ink follow `current` only: a recycled pill in the same state keeps both.
    if current <> m.boundCurrent
        m.boundCurrent = current
        if current
            if m.bg.uri <> "pkg:/images/pill_sm.9.png" then m.bg.uri = "pkg:/images/pill_sm.9.png"
            m.name.color = "0x0A0A0FFF"
        else
            if m.bg.uri <> "pkg:/images/pill_glass_sm.9.png" then m.bg.uri = "pkg:/images/pill_glass_sm.9.png"
            m.name.color = "0xEDEDF0FF"
        end if
    end if
    focus()
end sub

sub layout()
    w = m.top.width
    h = m.top.height
    if w <= 0 or h <= 0 then return
    if w = m.laidW and h = m.laidH then return
    m.laidW = w
    m.laidH = h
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
        m.ring.translation = [-9, -9]
        m.ring.width = w + 18
        m.ring.height = h + 18
    end if
end sub

sub focus()
    ringVis = m.top.focusPercent > 0.5 and m.top.rowListHasFocus and m.top.rowHasFocus
    if ringVis = m.ringShown then return
    m.ringShown = ringVis
    m.ring.visible = ringVis
end sub
