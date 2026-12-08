' Início (prints/roku-2-inicio.png, roku-3-inicio-fileiras.png): the week's top film over its picture, its facts,
' Assistir (Continuar when it was started here) and Detalhes; below, Continuar assistindo (Store.brs) and the site's
' rows (api/roku/lista/inicio): Top 10 with the big numbers, the award winners, the newest films and shows. Down,
' the rows slide up under the top bar and the picture dims.

sub setupHome()
    for each id in ["heroTitle", "heroFacts", "heroPlot", "heroButtons", "rows"]
        m[id] = m.top.findNode(id)
    end for
    m.heroTitle.font = brandFont(84, "b")
    m.heroPlot.font = brandFont(27, "r")
    m.rows.rowLabelFont = brandFont(32, "b")
    m.rows.observeField("rowItemSelected", "onRowItem")
    m.heroButtonsList = []
    m.heroIndex = 0
    m.homeData = invalid
    m.hero = invalid
    m.rowsLift = 0
    m.pendingRemoveContinue = ""
end sub

sub showHome()
    m.pageId = "home"
    showPage("home")
    paintRail()
    if m.zone = "rows" then
        fadeBackdropTo(0.0, true)
    else
        fadeBackdropTo(1.0, true)
    end if
    if m.homeData = invalid
        clearHome()
        showLoading(true)
        askApi("home", "inicio")
    else
        fillHome(m.homeData)
    end if
end sub

sub clearHome()
    m.backdrop.uri = ""
    m.heroTitle.text = ""
    m.heroPlot.text = ""
    clearChildren(m.heroFacts)
    clearChildren(m.heroButtons)
    m.heroButtonsList = []
    m.hero = invalid
    m.rows.content = invalid
end sub

sub fillHome(data as object)
    m.homeData = data
    live = isTrue(data.live)
    if live <> m.live
        m.live = live
        buildRail()
    end if
    if m.page <> "home" then return
    showHero(data.hero)
    buildRows()
    if m.rows.content = invalid and m.hero = invalid then say("Essa lista ainda não tem nada para mostrar aqui.")
    if m.zone = "hero" and m.heroButtonsList.Count() = 0 and m.rows.content <> invalid
        focusZone("rows")
    else if m.zone <> "rail"
        focusZone(m.zone)
    end if
    if m.pendingStartPage <> invalid and m.pendingStartPage <> "" and m.zone <> "video"
        targetPage = m.pendingStartPage
        m.pendingStartPage = ""
        if targetPage = "movie" or targetPage = "series"
            showSection(targetPage)
            return
        else if targetPage = "live" and m.live = true
            showSection("live")
            return
        else if targetPage = "lastLive" and m.live = true
            ll = invalid
            if m.prefs <> invalid then ll = m.prefs.lastLive
            if type(ll) = "roAssociativeArray" and text(ll.id) <> "" and text(ll.lk) = listKey(currentList())
                m.zapList = [{ id: text(ll.id), title: text(ll.title), img: "" }]
                m.zapIndex = 0
                play({ kind: "live", id: text(ll.id), title: text(ll.title), subtitle: "", img: "", ext: "m3u8" })
            else
                showSection("live")
            end if
            return
        end if
    end if
end sub

' After the player: Continuar assistindo again, and the hero's Assistir/Continuar.
sub refreshContinue()
    if m.homeData = invalid or m.page <> "home" then return
    showHero(m.homeData.hero)
    buildRows()
end sub

' ---- The hero --------------------------------------------------------------------------------------------------

sub showHero(hero as dynamic)
    clearChildren(m.heroFacts)
    m.heroButtonsList = makeButtons(m.heroButtons, [])
    if type(hero) <> "roAssociativeArray"
        m.hero = invalid
        m.backdrop.uri = ""
        m.heroTitle.text = ""
        m.heroPlot.text = ""
        m.rows.translation = [168, 160]
        m.rowsLift = 0
        return
    end if
    m.hero = hero
    m.backdrop.uri = firstOf(picture(hero.backdrop), picture(hero.poster))
    m.heroTitle.text = text(hero.title)
    makeFacts(m.heroFacts, text(hero.year), score(hero.rating), text(hero.duration), text(hero.genres))
    m.heroPlot.text = text(hero.plot)
    p = progressOf(heroKey(hero))
    label = "Assistir"
    if p <> invalid then label = "Continuar"
    m.heroButtonsList = makeButtons(m.heroButtons, [{ label: label, icon: "play", primary: true }, { label: "Detalhes", icon: "info" }])
    if m.heroIndex >= m.heroButtonsList.Count() then m.heroIndex = 0
    y = 196 + heightOf(m.heroTitle, 82) + 24
    m.heroFacts.translation = [168, y]
    y = y + 40 + 22
    m.heroPlot.translation = [168, y]
    if m.heroPlot.text <> "" then y = y + heightOf(m.heroPlot, 80) + 38 else y = y + 16
    m.heroButtons.translation = [168, y]
    rowsY = y + 76 + 58
    if rowsY < 700 then rowsY = 700
    m.rows.translation = [168, rowsY]
    m.rowsLift = rowsY - 150
    paintButtons(m.heroButtonsList, m.heroIndex, m.zone = "hero")
end sub

function heroKey(hero as object) as string
    if text(hero.kind) = "series" then return "s" + text(hero.id)
    return "m" + text(hero.id)
end function

sub pressHero(index as integer)
    hero = m.hero
    if hero = invalid then return
    node = { kind: text(hero.kind), itemId: text(hero.id), title: text(hero.title), HDPosterUrl: picture(hero.poster) }
    if index = 0 and node.kind = "movie"
        start = 0
        p = progressOf(heroKey(hero))
        if p <> invalid then start = p.t
        play({ kind: "movie", id: node.itemId, ext: firstOf(text(hero.ext), "mp4"), title: node.title, img: firstOf(picture(hero.backdrop), picture(hero.poster)), start: start })
        return
    end if
    ' A show's Assistir opens its page and plays from where it was (or the first episode); Back lands on the page.
    if index = 0 then m.autoPlay = { first: true }
    openDetail(node)
end sub

' ---- The rows ----------------------------------------------------------------------------------------------------

sub buildRows()
    root = CreateObject("roSGNode", "ContentNode")
    sizes = []
    heights = []
    watched = visibleProgress()
    if watched.Count() > 0
        r = root.createChild("ContentNode")
        r.title = "Continuar assistindo"
        for each p in watched
            addContinue(r, p)
        end for
        sizes.push([352, 276])
        heights.push(276 + 72)
    end if
    favs = visibleFavorites()
    if favs.Count() > 0
        r = root.createChild("ContentNode")
        r.title = "Favoritos"
        for each f in favs
            mode = "poster"
            if text(f.kind) = "live" then mode = "channelPoster"
            addItem(r, { id: f.id, kind: f.kind, title: f.title, poster: f.img, ext: f.ext, rating: "", year: "" }, 0, mode, true)
        end for
        sizes.push([212, 396])
        heights.push(396 + 72)
    end if
    rows = []
    if m.homeData <> invalid then rows = arrayOf(m.homeData.rows)
    for each row in rows
        items = arrayOf(row.items)
        if items.Count() > 0
            r = root.createChild("ContentNode")
            r.title = text(row.title)
            ranked = isTrue(row.ranked)
            i = 0
            for each it in items
                i = i + 1
                mode = "poster"
                if text(it.kind) = "live" then mode = "channel"
                rank = 0
                if ranked
                    mode = "rank"
                    rank = i
                end if
                addItem(r, it, rank, mode, true)
            end for
            if ranked
                sizes.push([378, 396])
            else
                sizes.push([212, 396])
            end if
            heights.push(396 + 72)
        end if
    end for
    if sizes.Count() = 0
        m.rows.content = invalid
        return
    end if
    m.rows.rowItemSize = sizes
    m.rows.rowHeights = heights
    m.rows.content = root
end sub

' A title from the server as a row's or grid's item (CardItem).
function addItem(parent as object, it as object, rank as integer, mode as string, inRow as boolean) as object
    n = parent.createChild("ContentNode")
    kind = text(it.kind)
    n.title = text(it.title)
    n.HDPosterUrl = picture(it.poster)
    n.addFields({ itemId: text(it.id), kind: kind, ext: text(it.ext), score: score(it.rating), meta: text(it.year), rank: rank, mode: mode })
    return n
end function

' A film or show from Continuar assistindo: its still, how far it went, what's left.
sub addContinue(parent as object, p as object)
    n = parent.createChild("ContentNode")
    n.title = text(p.title)
    n.HDPosterUrl = picture(p.img)
    meta = leftOf(p.t, p.d)
    progress = 0.0
    if p.d <> invalid and p.d > 0 then progress = p.t / p.d
    if p.kind = "series"
        ep = "T" + text(p.season) + " E" + text(p.episode)
        if p.d = invalid or p.d = 0 then meta = "Próximo episódio"
        meta = ep + "  ·  " + meta
    end if
    n.addFields({ mode: "wide", meta: meta, progress: progress, pk: text(p.k) })
end sub

sub onRowItem()
    at = m.rows.rowItemSelected
    row = m.rows.content.getChild(at[0])
    if row = invalid then return
    node = row.getChild(at[1])
    if node = invalid then return
    if node.hasField("pk")
        resume(node.getField("pk"))
    else
        openItem(node, row)
    end if
end sub

' Continuar assistindo: a film plays from where it stopped; a show opens its page and plays its episode from there.
sub resume(k as string)
    p = progressOf(k)
    if p = invalid then return
    if p.kind = "movie"
        play({ kind: "movie", id: p.id, ext: p.ext, title: p.title, img: p.img, start: p.t })
    else
        m.autoPlay = { id: p.id, start: p.t }
        openDetail({ kind: "series", itemId: p.sid, title: p.title, HDPosterUrl: "" })
    end if
end sub

' A channel plays at once (Up and Down change it to its neighbours in `siblings`); a film or a show opens its page.
sub openItem(node as object, siblings as dynamic)
    if node.kind = "live"
        playChannel(node, siblings)
    else
        openDetail({ kind: node.kind, itemId: node.itemId, title: node.title, HDPosterUrl: node.HDPosterUrl })
    end if
end sub

function homeKey(key as string) as boolean
    z = m.zone
    if z = "hero"
        if key = "left" and m.heroIndex = 0
            focusZone("rail")
        else if key = "left" or key = "right"
            m.heroIndex = moveAlong(m.heroButtonsList, m.heroIndex, key)
            paintButtons(m.heroButtonsList, m.heroIndex, true)
        else if key = "down" and m.rows.content <> invalid
            focusZone("rows")
        else if key = "OK"
            pressHero(m.heroIndex)
        end if
        return true
    end if
    if z = "rows"
        if key = "up" and m.heroButtonsList.Count() > 0
            focusZone("hero")
            return true
        end if
        if key = "left"
            focusZone("rail")
            return true
        end if
        if key = "options" and m.rows.content <> invalid
            at = m.rows.rowItemFocused
            if type(at) = "roArray" and at.Count() = 2
                row = m.rows.content.getChild(at[0])
                if row <> invalid
                    node = row.getChild(at[1])
                    if node <> invalid and node.hasField("pk")
                        m.pendingRemoveContinue = text(node.getField("pk"))
                        confirm("Remover de Continuar assistindo?", text(node.title), ["Remover", "Cancelar"], "onRemoveContinueChosen")
                        return true
                    end if
                end if
            end if
        end if
    end if
    return false
end function

sub onRemoveContinueChosen()
    choice = m.top.dialog.buttonSelected
    m.top.dialog.close = true
    if choice = 0 and m.pendingRemoveContinue <> ""
        removeContinueItem(m.pendingRemoveContinue)
        m.pendingRemoveContinue = ""
        refreshContinue()
        if m.rows.content <> invalid
            focusZone("rows")
        else
            focusZone("hero")
        end if
        return
    end if
    m.pendingRemoveContinue = ""
    focusZone("rows")
end sub
