sub init()
    m.ring = m.top.findNode("ring")
    m.panel = m.top.findNode("panel")
    m.fan = m.top.findNode("fan")
    m.name = m.top.findNode("name")
    m.count = m.top.findNode("count")
    m.name.font = brandFont(30, "b")
    m.count.font = brandFont(22, "r")
    m.catSig = ""
    m.ringShown = false
    m.laidW = -1
    m.laidH = -1
    ' Three pooled posters, back to front (the newest in front, the others a step darker behind it):
    ' a recycled card reuses them instead of destroying and recreating children on every show().
    m.fanPosters = []
    shades = ["0xFFFFFFFF", "0xB8B8BCFF", "0x76767CFF"]
    for k = 2 to 0 step -1
        p = m.fan.createChild("Poster")
        p.loadDisplayMode = "scaleToZoom"
        p.width = 120
        p.height = 180
        p.loadWidth = 120
        p.loadHeight = 180
        p.blendColor = shades[k]
        p.visible = false
        p.addFields({ k: k })
        m.fanPosters.push(p)
    end for
end sub

sub show()
    c = m.top.itemContent
    if c = invalid then return
    posters = []
    if c.hasField("posters") then posters = c.getField("posters")
    if type(posters) <> "roArray" then posters = []
    n = posters.Count()
    if n > 3 then n = 3
    sig = c.title + "|" + c.ShortDescriptionLine1
    for k = 0 to n - 1
        pUri = posters[k]
        if pUri = invalid then pUri = ""
        sig = sig + "|" + pUri
    end for
    ' Same title, count and posters as last time: the fan and labels already show them.
    if sig <> m.catSig
        m.catSig = sig
        if m.name.text <> c.title then m.name.text = c.title
        if m.count.text <> c.ShortDescriptionLine1 then m.count.text = c.ShortDescriptionLine1
        for each p in m.fanPosters
            k = p.getField("k")
            posterVis = false
            pUri = ""
            if k < n
                pUri = posters[k]
                if pUri = invalid then pUri = ""
            end if
            if pUri <> "" then posterVis = true
            if posterVis and p.uri <> pUri then p.uri = pUri
            if p.visible <> posterVis then p.visible = posterVis
        end for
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
    ringVis = m.top.gridHasFocus and (m.top.itemHasFocus or m.top.focusPercent > 0.5)
    if ringVis = m.ringShown then return
    m.ringShown = ringVis
    m.ring.visible = ringVis
end sub
