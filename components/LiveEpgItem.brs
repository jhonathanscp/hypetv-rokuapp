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
    m.epgClock = invalid
    m.titleRawCache = invalid
    m.titleCleanCache = ""
    m.nowRawCache = invalid
    m.nowCleanCache = ""
    m.nextRawCache = invalid
    m.nextCleanCache = ""
    m.laidW = -1
    m.laidH = -1
end sub

function epgClock() as object
    if m.epgClock = invalid then m.epgClock = CreateObject("roDateTime")
    return m.epgClock
end function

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
    dt = epgClock()
    dt.FromSeconds(ts)
    dt.ToLocalTime()
    return Right("0" + dt.GetHours().ToStr(), 2) + ":" + Right("0" + dt.GetMinutes().ToStr(), 2)
end function

function sanitizeEpgText(raw as string) as string
    if raw = "" then return ""
    s = raw.Replace(Chr(8226), " - ").Replace(Chr(8212), " - ").Replace(Chr(8211), " - ").Replace(Chr(8722), " - ")
    s = s.Replace(Chr(8230), "...").Replace(Chr(8220), Chr(34)).Replace(Chr(8221), Chr(34)).Replace(Chr(8216), "'").Replace(Chr(8217), "'").Replace(Chr(160), " ")
    out = ""
    for i = 1 to Len(s)
        ch = Mid(s, i, 1)
        code = Asc(ch)
        if (code >= 32 and code <= 126) or (code >= 160 and code <= 255 and code <> 173)
            out = out + ch
        end if
    end for
    while Instr(1, out, "  ") > 0
        out = out.Replace("  ", " ")
    end while
    return out.Trim()
end function

sub show()
    m.ring.visible = false
    m.focused = false
    m.panel.opacity = 0.55
    m.name.color = "0xC8C8D0FF"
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
    ' Sanitizing is a pure function of the raw title: reuse the last result for the same raw text.
    if c.title = m.titleRawCache
        cleanTitle = m.titleCleanCache
    else
        cleanTitle = sanitizeEpgText(c.title)
        m.titleRawCache = c.title
        m.titleCleanCache = cleanTitle
    end if
    if m.name.text <> cleanTitle then m.name.text = cleanTitle
    posterUri = c.HDPosterUrl
    if m.logoFallback.text <> cleanTitle then m.logoFallback.text = cleanTitle
    logoFallbackVis = posterUri = ""
    if m.logoFallback.visible <> logoFallbackVis then m.logoFallback.visible = logoFallbackVis
    if m.logo.uri <> posterUri then m.logo.uri = posterUri
    paintFav()
    paintEpg()
    layout()
    focus()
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
    rawNow = strFieldOf(m.boundContent, "epgNow")
    rawNext = strFieldOf(m.boundContent, "epgNext")
    ' Same raw EPG text as last paint: the sanitized form cannot differ, so reuse it.
    nowTxt = rawNow
    if rawNow <> "__loading__"
        if rawNow = m.nowRawCache
            nowTxt = m.nowCleanCache
        else
            nowTxt = sanitizeEpgText(rawNow)
            m.nowRawCache = rawNow
            m.nowCleanCache = nowTxt
        end if
    end if
    if rawNext = m.nextRawCache
        nextTxt = m.nextCleanCache
    else
        nextTxt = sanitizeEpgText(rawNext)
        m.nextRawCache = rawNext
        m.nextCleanCache = nextTxt
    end if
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
            ' A fresh clock reads "now"; the shared epgClock() above was just set to the program's end by clockOfEpoch().
            nowSec = CreateObject("roDateTime").AsSeconds()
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
    if w = m.laidW and h = m.laidH then return
    m.laidW = w
    m.laidH = h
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
    isFocused = m.top.gridHasFocus and (m.top.itemHasFocus or m.top.focusPercent > 0.5)
    if isFocused = m.focused then return
    m.focused = isFocused
    m.ring.visible = isFocused
    if isFocused
        m.panel.opacity = 1.0
        m.name.color = "0xEDEDF0FF"
    else
        m.panel.opacity = 0.55
        m.name.color = "0xC8C8D0FF"
    end if
end sub
