sub init()
    m.ring = m.top.findNode("ring")
    for each id in ["panel", "icon", "name", "about", "dot", "current"]
        m[id] = m.top.findNode(id)
    end for
    m.name.font = brandFont(30, "b")
    m.about.font = brandFont(22, "r")
    m.current.font = brandFont(22, "b")
    m.ringShown = false
    m.laidW = -1
    m.laidH = -1
end sub

sub show()
    c = m.top.itemContent
    if c = invalid then return
    if m.name.text <> c.title then m.name.text = c.title
    if m.about.text <> c.description then m.about.text = c.description
    current = c.hasField("current") and c.getField("current") = true
    if m.dot.visible <> current then m.dot.visible = current
    if m.current.visible <> current then m.current.visible = current
    if c.hasField("icon") and c.getField("icon") <> ""
        iconUri = "pkg:/images/icon_" + c.getField("icon") + ".png"
        if m.icon.uri <> iconUri then m.icon.uri = iconUri
    end if
    layout()
end sub

sub layout()
    w = m.top.width
    h = m.top.height
    if w <= 0 or h <= 0 then return
    if w = m.laidW and h = m.laidH then return
    m.laidW = w
    m.laidH = h
    m.ring.width = w
    m.ring.height = h
    m.panel.width = w - 18
    m.panel.height = h - 18
    m.icon.translation = [40, (h - 36) / 2]
    m.name.translation = [100, h / 2 - 40]
    m.name.width = w - 360
    m.about.translation = [100, h / 2 + 4]
    m.about.width = w - 320
    m.current.translation = [w - 200, (h - 30) / 2]
    m.current.width = 160
    m.dot.translation = [w - 200 + 160 - 96, (h - 10) / 2]
end sub

' Its own white ring when in focus, 9 px off the panel (the grid's focus picture is drawn under the neighbours).
sub focus()
    ringVis = m.top.gridHasFocus and (m.top.itemHasFocus or m.top.focusPercent > 0.5)
    if ringVis = m.ringShown then return
    m.ringShown = ringVis
    m.ring.visible = ringVis
end sub
