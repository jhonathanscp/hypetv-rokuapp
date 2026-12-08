sub init()
    for each id in ["panel", "logoBg", "logoFallback", "logo", "name", "nowLbl", "untilLbl", "track", "fill", "sep", "nextHead", "nextLbl", "favStar", "ring"]
        m[id] = m.top.findNode(id)
    end for
    m.logoFallback.font = brandFont(16, "b")
    m.name.font = brandFont(26, "b")
    m.nowLbl.font = brandFont(20, "r")
    m.untilLbl.font = brandFont(18, "r")
    m.nextHead.font = brandFont(18, "b")
    m.nextLbl.font = brandFont(22, "r")
    m.panel.opacity = 0.55
    m.focused = false
    m.boundContent = invalid
end sub

function fieldOf(c as dynamic, fieldName as string) as dynamic
    if c = invalid or not c.hasField(fieldName) then return invalid
    return c.getField(fieldName)
end function

function strFieldOf(c as dynamic, fieldName as string) as string
    v = fieldOf(c, fieldName)
    if v = invalid then return ""
    return v
end function

function intFieldOf(c as dynamic, fieldName as string) as integer
    v = fieldOf(c, fieldName)
    if v = invalid then return 0
    return Int(v)
end function

function clockOfEpoch(ts as integer) as string
    if ts <= 0 then return ""
    dt = CreateObject("roDateTime")
    dt.FromSeconds(ts)
    dt.ToLocalTime()
    return Right("0" + dt.GetHours().ToStr(), 2) + ":" + Right("0" + dt.GetMinutes().ToStr(), 2)
end function

sub show()
    c = m.top.itemContent
    if m.boundContent <> invalid
        m.boundContent.unobserveField("epgNow")
        m.boundContent.unobserveField("epgNext")
        m.boundContent.unobserveField("isFav")
    end if
    m.boundContent = c
    if c = invalid then return
    c.observeField("epgNow", "onEpgChanged")
    c.observeField("epgNext", "onEpgChanged")
    c.observeField("isFav", "onFavChanged")
    m.name.text = c.title
    posterUri = c.HDPosterUrl
    m.logoFallback.text = c.title
    m.logoFallback.visible = (posterUri = "")
    m.logo.uri = posterUri
    paintFav()
    paintEpg()
    layout()
end sub

sub onEpgChanged()
    paintEpg()
end sub

sub onFavChanged()
    paintFav()
end sub

sub paintFav()
    isFav = fieldOf(m.boundContent, "isFav") = true
    m.favStar.visible = isFav
end sub

sub paintEpg()
    if m.boundContent = invalid then return
    nowTxt = strFieldOf(m.boundContent, "epgNow")
    nextTxt = strFieldOf(m.boundContent, "epgNext")
    sTs = intFieldOf(m.boundContent, "epgStart")
    eTs = intFieldOf(m.boundContent, "epgEnd")
    nTs = intFieldOf(m.boundContent, "epgNextStart")

    if nowTxt = "__loading__"
        m.nowLbl.text = "Carregando programação..."
        m.nowLbl.color = "0x9A9AA6FF"
        m.untilLbl.text = ""
        m.untilLbl.visible = false
        m.track.visible = false
        m.fill.visible = false
    else if nowTxt = ""
        m.nowLbl.text = "Ao vivo"
        m.nowLbl.color = "0x9A9AA6FF"
        m.untilLbl.text = ""
        m.untilLbl.visible = false
        m.track.visible = false
        m.fill.visible = false
    else
        m.nowLbl.text = nowTxt
        m.nowLbl.color = "0xC8C8D0FF"
        endClock = clockOfEpoch(eTs)
        if endClock <> ""
            m.untilLbl.text = "até " + endClock
            m.untilLbl.visible = true
        else
            m.untilLbl.text = ""
            m.untilLbl.visible = false
        end if
        if sTs > 0 and eTs > sTs
            nowDt = CreateObject("roDateTime")
            nowSec = nowDt.AsSeconds()
            frac = (nowSec - sTs) / (eTs - sTs)
            if frac < 0 then frac = 0
            if frac > 1 then frac = 1
            m.track.visible = true
            m.fill.visible = true
            m.fill.width = Int(560 * frac + 0.5)
        else
            m.track.visible = false
            m.fill.visible = false
        end if
    end if

    if nextTxt <> "" and nowTxt <> "__loading__"
        nextClock = clockOfEpoch(nTs)
        if nextClock <> ""
            m.nextHead.text = "A seguir  ·  " + nextClock
        else
            m.nextHead.text = "A seguir"
        end if
        m.nextLbl.text = nextTxt
        m.sep.visible = true
        m.nextHead.visible = true
        m.nextLbl.visible = true
    else
        m.sep.visible = false
        m.nextHead.visible = false
        m.nextLbl.visible = false
    end if
end sub

sub layout()
    w = m.top.width
    h = m.top.height
    if w <= 0 or h <= 0 then return
    m.ring.translation = [0, 0]
    m.ring.width = w
    m.ring.height = h
    m.panel.translation = [6, 4]
    m.panel.width = w - 12
    m.panel.height = h - 8
    m.logoBg.translation = [24, 12]
    m.logoBg.width = 72
    m.logoBg.height = 72
    m.logoFallback.translation = [28, 12]
    m.logoFallback.width = 64
    m.logoFallback.height = 72
    m.logo.translation = [30, 18]
    m.logo.width = 60
    m.logo.height = 60
    m.name.translation = [120, 14]
    m.name.width = 560
    m.nowLbl.translation = [120, 50]
    m.nowLbl.width = 440
    m.untilLbl.translation = [560, 50]
    m.untilLbl.width = 120
    m.track.translation = [120, 80]
    m.track.width = 560
    m.track.height = 4
    m.fill.translation = [120, 80]
    m.fill.height = 4
    m.sep.translation = [720, 20]
    m.sep.width = 2
    m.sep.height = 56
    m.nextHead.translation = [748, 18]
    m.nextHead.width = w - 820
    m.nextLbl.translation = [748, 48]
    m.nextLbl.width = w - 820
    m.favStar.translation = [w - 56, 37]
end sub

sub focus()
    focused = m.top.gridHasFocus and (m.top.itemHasFocus or m.top.focusPercent > 0.5)
    if focused = m.focused then return
    m.focused = focused
    m.ring.visible = focused
    if focused
        m.panel.opacity = 1.0
        m.name.color = "0xEDEDF0FF"
    else
        m.panel.opacity = 0.55
        m.name.color = "0xC8C8D0FF"
    end if
    paintEpg()
end sub
