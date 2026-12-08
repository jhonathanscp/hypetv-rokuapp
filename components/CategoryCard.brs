sub init()
    m.ring = m.top.findNode("ring")
    m.panel = m.top.findNode("panel")
    m.fan = m.top.findNode("fan")
    m.name = m.top.findNode("name")
    m.count = m.top.findNode("count")
    m.name.font = brandFont(30, "b")
    m.count.font = brandFont(22, "r")
end sub

sub show()
    c = m.top.itemContent
    if c = invalid then return
    m.name.text = c.title
    m.count.text = c.ShortDescriptionLine1
    m.fan.removeChildrenIndex(m.fan.getChildCount(), 0)
    posters = []
    if c.hasField("posters") then posters = c.getField("posters")
    ' Back to front: the newest in front, the others a step darker behind it.
    shades = ["0xFFFFFFFF", "0xB8B8BCFF", "0x76767CFF"]
    n = posters.Count()
    if n > 3 then n = 3
    for k = n - 1 to 0 step -1
        if posters[k] <> ""
            p = m.fan.createChild("Poster")
            p.loadDisplayMode = "scaleToZoom"
            p.width = 120
            p.height = 180
            p.loadWidth = 120
            p.loadHeight = 180
            p.blendColor = shades[k]
            p.uri = posters[k]
            p.addFields({ k: k })
        end if
    end for
    layout()
end sub

sub layout()
    w = m.top.width
    h = m.top.height
    if w <= 0 or h <= 0 then return
    m.ring.width = w
    m.ring.height = h
    pw = w - 18
    ph = h - 18
    m.panel.width = pw
    m.panel.height = ph
    for i = 0 to m.fan.getChildCount() - 1
        p = m.fan.getChild(i)
        k = p.getField("k")
        p.translation = [9 + pw - 22 - 120 - k * 40, 9 + 26 + k * 10]
    end for
    m.name.translation = [39, 33]
    m.name.width = pw - 160
    m.count.translation = [39, 9 + ph - 54]
    m.count.width = pw - 60
end sub

' Its own white ring when in focus, 9 px off the panel (the grid's focus picture is drawn under the neighbours).
sub focus()
    m.ring.visible = m.top.gridHasFocus and (m.top.itemHasFocus or m.top.focusPercent > 0.5)
end sub
