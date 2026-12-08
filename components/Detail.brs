' A title's page (prints/roku-4-serie.png): its picture, name, facts, plot, Assistir (or Continuar and Do começo
' when it was started here); a show's seasons as pills and its episodes as stills with how far each went. The
' server's api/roku/lista/titulo answers it; what was watched is the Roku's own (Store.brs).

sub setupDetail()
    for each id in ["detailTitle", "detailFacts", "detailPlot", "detailPeople", "detailButtons", "seasons", "episodes"]
        m[id] = m.top.findNode(id)
    end for
    m.detailTitle.font = brandFont(84, "b")
    m.detailPlot.font = brandFont(27, "r")
    m.detailPeople.font = brandFont(22, "r")
    m.seasons.observeField("rowItemFocused", "onSeasonFocused")
    m.episodes.observeField("rowItemSelected", "onEpisode")
    m.detailButtonsList = []
    m.detailIndex = 0
    m.seasonsLift = 0
    m.seasonList = []
    m.seasonIndex = 0
    m.detailData = invalid
    m.autoPlay = invalid
    m.detailFavIndex = -1
    m.detailWatchedIndex = -1
end sub

' A film's or show's page; Back returns to where it was opened from.
sub openDetail(node as object)
    if m.page <> "detail" then m.stack.push({ page: m.page, zone: m.zone, pageId: m.pageId })
    showPage("detail")
    stopPrebuffer()
    m.detailData = invalid
    m.backdrop.uri = ""
    m.detailTitle.text = text(node.title)
    m.detailPlot.text = ""
    m.detailPeople.text = ""
    clearChildren(m.detailFacts)
    m.detailButtonsList = makeButtons(m.detailButtons, [])
    m.seasons.visible = false
    m.episodes.visible = false
    m.seasons.content = invalid
    m.episodes.content = invalid
    layoutDetail()
    m.detailIndex = 0
    focusZone("detailButtons")
    showLoading(true)
    askApi("detail", "titulo?kind=" + text(node.kind) + "&id=" + esc(text(node.itemId)))
end sub

sub fillDetail(data as object)
    m.detailData = data
    kind = text(data.kind)
    m.backdrop.uri = firstOf(picture(data.backdrop), picture(data.poster))
    m.detailTitle.text = text(data.title)
    m.seasonList = []
    if kind = "series" then m.seasonList = arrayOf(data.seasons)
    length = text(data.duration)
    if kind = "series"
        n = m.seasonList.Count()
        if n = 1
            length = "1 temporada"
        else if n > 1
            length = n.ToStr() + " temporadas"
        end if
    end if
    makeFacts(m.detailFacts, text(data.year), score(data.rating), length, text(data.genres))
    m.detailPlot.text = text(data.plot)
    if kind = "series" then m.detailPlot.maxLines = 2 else m.detailPlot.maxLines = 3
    people = ""
    if kind = "movie"
        if text(data.cast) <> "" then people = "Elenco: " + text(data.cast)
        if text(data.director) <> ""
            if people <> "" then people = people + "   ·   "
            people = people + "Direção: " + text(data.director)
        end if
    end if
    m.detailPeople.text = people

    ' Where to start: a film where it stopped; a show at its episode in Continuar assistindo, or the first one.
    m.target = invalid
    if kind = "movie"
        p = progressOf("m" + text(data.id))
        if p <> invalid
            m.target = { t: p.t }
            specs = [{ label: "Continuar", icon: "play", primary: true }, { label: "Do começo", icon: "restart" }]
        else
            specs = [{ label: "Assistir", icon: "play", primary: true }]
        end if
    else
        specs = []
        at = firstEpisode()
        p = progressOf("s" + text(data.id))
        if p <> invalid
            found = findEpisode(p.id)
            if found <> invalid
                at = found
                at.t = p.t
            end if
        end if
        if at <> invalid
            m.target = at
            label = "Assistir " + episodeLabel(at.si, at.ei)
            if at.t <> invalid and at.t > 0 then label = "Continuar " + episodeLabel(at.si, at.ei)
            specs.push({ label: label, icon: "play", primary: true })
            if at.t <> invalid and at.t > 0 then specs.push({ label: "Do começo", icon: "restart" })
        end if
    end if
    m.detailFavIndex = -1
    if isFavorite(kind, text(data.id))
        specs.push({ label: "Nos favoritos", icon: "check" })
    else
        specs.push({ label: "Favoritar", icon: "star" })
    end if
    m.detailFavIndex = specs.Count() - 1
    m.detailWatchedIndex = -1
    if kind = "movie" or (kind = "series" and m.target <> invalid)
        specs.push({ label: "Marcar como visto", icon: "check" })
        m.detailWatchedIndex = specs.Count() - 1
    end if
    m.detailButtonsList = makeButtons(m.detailButtons, specs)
    if m.detailIndex >= m.detailButtonsList.Count() then m.detailIndex = 0

    if m.seasonList.Count() > 0
        root = CreateObject("roSGNode", "ContentNode")
        row = root.createChild("ContentNode")
        for each s in m.seasonList
            n = row.createChild("ContentNode")
            n.title = "Temporada " + text(s.season)
            n.addFields({ current: false })
        end for
        m.seasons.content = root
        m.seasons.visible = true
        m.episodes.visible = true
        first = 0
        if m.target <> invalid and m.target.si <> invalid then first = m.target.si
        showSeason(first)
        m.seasons.jumpToRowItem = [0, first]
    else
        m.seasons.visible = false
        m.episodes.visible = false
    end if
    layoutDetail()
    if m.zone = "detailButtons" or m.zone = "rail" then paintButtons(m.detailButtonsList, m.detailIndex, m.zone = "detailButtons")
    if m.autoPlay <> invalid
        a = m.autoPlay
        m.autoPlay = invalid
        if a.first = true and m.detailFavIndex <> 0
            pressDetail(0)
        else if a.id <> invalid
            found = findEpisode(a.id)
            if found <> invalid then playEpisode(found.si, found.ei, a.start)
        end if
    else if m.prefs <> invalid and m.prefs.prebuffer = true
        pb = detailPlayItem(false)
        if pb <> invalid then prebufferItem(pb)
    end if
end sub

' Title, facts, plot and people one under the other; the buttons; a show's seasons and episodes below them.
sub layoutDetail()
    y = 190 + heightOf(m.detailTitle, 82) + 24
    m.detailFacts.translation = [168, y]
    y = y + 40 + 22
    m.detailPlot.translation = [168, y]
    if m.detailPlot.text <> "" then y = y + heightOf(m.detailPlot, 80) + 18
    m.detailPeople.translation = [168, y]
    if m.detailPeople.text <> "" then y = y + 34 + 18
    y = y + 18
    m.detailButtons.translation = [168, y]
    seasonsY = y + 76 + 56
    seasonsH = 88 ' keep in sync with the `seasons` RowList itemSize height in MainScene.xml
    m.seasons.translation = [168, seasonsY]
    m.episodes.translation = [168, seasonsY + seasonsH + 36]
    bottom = seasonsY + seasonsH + 36 + 300
    m.seasonsLift = 0
    if bottom > 1050 then m.seasonsLift = bottom - 1050
end sub

function firstEpisode() as dynamic
    for si = 0 to m.seasonList.Count() - 1
        if arrayOf(m.seasonList[si].episodes).Count() > 0 then return { si: si, ei: 0 }
    end for
    return invalid
end function

function findEpisode(id as string) as dynamic
    for si = 0 to m.seasonList.Count() - 1
        eps = arrayOf(m.seasonList[si].episodes)
        for ei = 0 to eps.Count() - 1
            if text(eps[ei].id) = id then return { si: si, ei: ei }
        end for
    end for
    return invalid
end function

function episodeLabel(si as integer, ei as integer) as string
    s = m.seasonList[si]
    ep = arrayOf(s.episodes)[ei]
    return "T" + text(s.season) + " E" + text(ep.episode)
end function

' The episode after (si, ei): the next in its season, or the first of the next season; invalid at the end.
function nextEpisode(si as integer, ei as integer) as dynamic
    eps = arrayOf(m.seasonList[si].episodes)
    if ei + 1 < eps.Count() then return { si: si, ei: ei + 1 }
    for s = si + 1 to m.seasonList.Count() - 1
        if arrayOf(m.seasonList[s].episodes).Count() > 0 then return { si: s, ei: 0 }
    end for
    return invalid
end function

sub onSeasonFocused()
    at = m.seasons.rowItemFocused
    if type(at) = "roArray" and at.Count() = 2 then showSeason(at[1])
end sub

' A season's episodes below its pill (the pill turns white): their stills, how far each went.
sub showSeason(index as integer)
    if index < 0 or index >= m.seasonList.Count() then return
    m.seasonIndex = index
    row = m.seasons.content.getChild(0)
    for i = 0 to row.getChildCount() - 1
        row.getChild(i).current = i = index
    end for
    season = m.seasonList[index]
    d = m.detailData
    fallback = firstOf(picture(d.backdrop), picture(d.poster))
    root = CreateObject("roSGNode", "ContentNode")
    items = root.createChild("ContentNode")
    eps = arrayOf(season.episodes)
    for ei = 0 to eps.Count() - 1
        ep = eps[ei]
        n = items.createChild("ContentNode")
        n.title = text(ep.episode) + ". " + text(ep.title)
        n.HDPosterUrl = firstOf(picture(ep.poster), fallback)
        meta = text(ep.duration)
        progress = -1
        mark = episodeMark(text(ep.id))
        if mark <> invalid and mark[1] > 0
            if mark[0] >= mark[1] * 0.95
                meta = "Visto"
                progress = 1
            else
                meta = leftOf(mark[0], mark[1])
                progress = mark[0] / mark[1]
            end if
        end if
        n.addFields({ mode: "wide", meta: meta, progress: progress, si: index, ei: ei })
    end for
    m.episodes.content = root
end sub

sub onEpisode()
    at = m.episodes.rowItemSelected
    if type(at) <> "roArray" or at.Count() <> 2 then return
    start = 0
    eps = arrayOf(m.seasonList[m.seasonIndex].episodes)
    if at[1] < eps.Count()
        mark = episodeMark(text(eps[at[1]].id))
        if mark <> invalid and mark[1] > 0 and mark[0] < mark[1] * 0.95 then start = mark[0]
    end if
    playEpisode(m.seasonIndex, at[1], start)
end sub

function episodePlayItem(si as integer, ei as integer, start as dynamic) as object
    d = m.detailData
    season = m.seasonList[si]
    ep = arrayOf(season.episodes)[ei]
    label = episodeLabel(si, ei)
    item = { kind: "series", id: text(ep.id), sid: text(d.id), ext: firstOf(text(ep.ext), "mp4"), title: text(d.title), ep: label, season: text(season.season), episode: text(ep.episode), subtitle: label + "  ·  " + text(ep.title), img: firstOf(picture(ep.poster), firstOf(picture(d.backdrop), picture(d.poster))), start: start, si: si, ei: ei }
    after = nextEpisode(si, ei)
    if after <> invalid
        nextSeason = m.seasonList[after.si]
        nextEp = arrayOf(nextSeason.episodes)[after.ei]
        item.nextEp = { id: text(nextEp.id), ep: episodeLabel(after.si, after.ei), title: text(nextEp.title), season: text(nextSeason.season), episode: text(nextEp.episode), ext: firstOf(text(nextEp.ext), "mp4"), img: firstOf(picture(nextEp.poster), firstOf(picture(d.backdrop), picture(d.poster))), si: after.si, ei: after.ei }
    end if
    return item
end function

sub playEpisode(si as integer, ei as integer, start as dynamic)
    play(episodePlayItem(si, ei, start))
end sub

function detailPlayItem(startFromZero as boolean) as dynamic
    d = m.detailData
    if d = invalid then return invalid
    if text(d.kind) = "movie"
        start = 0
        if not startFromZero and m.target <> invalid and m.target.t <> invalid then start = m.target.t
        return { kind: "movie", id: text(d.id), ext: firstOf(text(d.ext), "mp4"), title: text(d.title), subtitle: text(d.year), img: firstOf(picture(d.backdrop), picture(d.poster)), start: start }
    end if
    t = m.target
    if t = invalid then return invalid
    start = 0
    if not startFromZero and t.t <> invalid then start = t.t
    return episodePlayItem(t.si, t.ei, start)
end function

sub markDetailTargetWatched()
    d = m.detailData
    if d = invalid then return
    kind = text(d.kind)
    if kind = "movie"
        dur = parseDurationSeconds(text(d.duration), 5400)
        rememberPlay({ kind: "movie", id: text(d.id), ext: firstOf(text(d.ext), "mp4"), title: text(d.title), img: firstOf(picture(d.backdrop), picture(d.poster)) }, dur, dur)
        fillDetail(d)
        return
    end if
    if kind = "series" and m.target <> invalid
        eps = arrayOf(m.seasonList[m.target.si].episodes)
        if m.target.ei >= 0 and m.target.ei < eps.Count()
            epObj = eps[m.target.ei]
            dur = parseDurationSeconds(text(epObj.duration), 3600)
            epItem = episodePlayItem(m.target.si, m.target.ei, 0)
            rememberPlay(epItem, dur, dur)
            fillDetail(d)
        end if
    end if
end sub

' Assistir / Continuar (from where it stopped) and Do começo.
sub pressDetail(index as integer)
    if index = m.detailFavIndex and m.detailData <> invalid
        d = m.detailData
        toggleFavorite({ kind: text(d.kind), id: text(d.id), title: text(d.title), ext: firstOf(text(d.ext), "mp4"), img: firstOf(picture(d.poster), picture(d.backdrop)) })
        fillDetail(d)
        return
    end if
    if index = m.detailWatchedIndex and m.detailData <> invalid
        markDetailTargetWatched()
        return
    end if
    item = detailPlayItem(index <> 0)
    if item <> invalid then play(item)
end sub

function detailKey(key as string) as boolean
    z = m.zone
    if z = "detailButtons"
        if key = "left" and m.detailIndex = 0
            focusZone("rail")
        else if key = "left" or key = "right"
            m.detailIndex = moveAlong(m.detailButtonsList, m.detailIndex, key)
            paintButtons(m.detailButtonsList, m.detailIndex, true)
        else if key = "down" and m.seasons.visible
            focusZone("seasons")
        else if key = "OK"
            pressDetail(m.detailIndex)
        end if
        return true
    end if
    if z = "seasons"
        if key = "up"
            focusZone("detailButtons")
        else if key = "down"
            focusZone("episodes")
        else if key = "left"
            focusZone("rail")
        end if
        return true
    end if
    if z = "episodes"
        if key = "up"
            focusZone("seasons")
        else if key = "left"
            focusZone("rail")
        else if key = "options" and m.detailData <> invalid and m.seasonIndex < m.seasonList.Count()
            at = m.episodes.rowItemFocused
            if type(at) = "roArray" and at.Count() = 2
                savedSi = m.seasonIndex
                savedEi = at[1]
                eps = arrayOf(m.seasonList[savedSi].episodes)
                if savedEi >= 0 and savedEi < eps.Count()
                    epObj = eps[savedEi]
                    dur = parseDurationSeconds(text(epObj.duration), 3600)
                    epItem = episodePlayItem(savedSi, savedEi, 0)
                    rememberPlay(epItem, dur, dur)
                    fillDetail(m.detailData)
                    showSeason(savedSi)
                    m.seasons.jumpToRowItem = [0, savedSi]
                    m.episodes.jumpToRowItem = [0, savedEi]
                    focusZone("episodes")
                end if
            end if
        end if
        return true
    end if
    return false
end function
