' Filmes, Séries and Ao vivo (prints/roku-5-filmes-menu.png): the categories (api/roku/lista/secao) as panels with
' three of their newest posters fanned; one opened, its titles newest first, a page at a time (titulos). And Busca:
' a keyboard on the left, the results (busca) on the right as you type.

sub setupSection()
    for each id in ["sectionTitle", "sectionCaption", "sectionActions", "sectionCats", "mosaic", "titles", "liveList", "vodHub", "vodHubBody", "vodHubTitle", "vodHubCaption", "vodHubPills", "vodTop10Group", "vodTop10Title", "vodTop10Sub", "vodTop10Row", "vodNewGroup", "vodNewTitle", "vodNewSub", "vodNewRow", "vodCatsGroup", "vodCatsTitle", "vodCatsSub", "vodCatsGrid", "catSwitchTimer", "sectionEpgTimer", "query", "keys", "keyActions", "resultsTitle", "searchFilters", "results", "recentBox"]
        m[id] = m.top.findNode(id)
    end for
    m.sectionTitle.font = brandFont(52, "b")
    m.sectionCaption.font = brandFont(24, "r")
    m.vodHubTitle.font = brandFont(52, "b")
    m.vodHubCaption.font = brandFont(24, "r")
    m.vodTop10Title.font = brandFont(32, "b")
    m.vodTop10Sub.font = brandFont(22, "r")
    m.vodNewTitle.font = brandFont(32, "b")
    m.vodNewSub.font = brandFont(22, "r")
    m.vodCatsTitle.font = brandFont(32, "b")
    m.vodCatsSub.font = brandFont(22, "r")
    m.mosaic.observeField("itemSelected", "onMosaic")
    m.titles.observeField("itemSelected", "onTitle")
    m.titles.observeField("itemFocused", "onTitleFocused")
    m.liveList.observeField("itemSelected", "onLiveEpgSelected")
    m.liveList.observeField("itemFocused", "onLiveEpgFocused")
    m.vodTop10Row.observeField("rowItemSelected", "onVodTop10Selected")
    m.vodNewRow.observeField("rowItemSelected", "onVodNewSelected")
    m.vodCatsGrid.observeField("itemSelected", "onVodCatSelected")
    m.sectionCats.observeField("rowItemFocused", "onSectionCatFocused")
    m.sectionCats.observeField("rowItemSelected", "onSectionCatSelected")
    m.catSwitchTimer.observeField("fire", "onCatSwitchFire")
    m.sectionEpgTimer.observeField("fire", "onSectionEpgTimerFire")
    m.titlesState = invalid
    m.mosaicCaption = ""
    m.sectionGroups = []
    m.sectionCatIndex = -1
    m.pendingCatIndex = -1
    m.sectionCatsReady = false
    m.sectionSort = "default"
    m.sectionSortManual = false
    m.sectionActionIndex = 0
    m.lastSectionGroup = {}
    m.sectionAllCache = {}
    m.sectionAllSession = 0
    m.sectionAllKind = ""
    m.sectionAllPending = {}
    m.sectionAllQueue = []
    m.sectionAllInFlight = 0
    m.sectionAllSeen = {}
    m.sectionAllItems = []
    m.sectionAllDoneFolders = 0
    m.sectionAllTotalFolders = 0
    m.sectionAllMoveFocus = false
    m.sectionAllReqSeq = 0
    m.liveListNodeById = {}
    m.vodViewMode = "hub"
    m.vodHubPillIndex = 0
    m.vodHubTotalCount = 0
    m.vodTop10Lift = 0
    m.vodNewLift = 0
    m.vodCatsLift = 0
    m.vodHubCache = {}
    m.vodHubSeq = 0
    m.vodHubPending = {}

    m.query.font = brandFont(30, "r")
    m.resultsTitle.font = brandFont(32, "b")
    m.results.observeField("itemSelected", "onResult")
    m.searchRawItems = []
    m.searchFilter = "all"
    m.searchFilterIndex = 0
    m.searchFilterSpecs = []
    keys = CreateObject("roSGNode", "ContentNode")
    letters = "ABCDEFGHIJKLMNOPQRSTUVWXYZ1234567890"
    for i = 1 to Len(letters)
        k = keys.createChild("ContentNode")
        k.title = Mid(letters, i, 1)
        k.addFields({ size: 34 })
    end for
    m.keys.content = keys
    m.keys.observeField("itemSelected", "onKey")
    m.keyButtons = makeButtons(m.keyActions, [{ label: "Espaço", icon: "" }, { label: "Apagar", icon: "erase" }, { label: "Limpar", icon: "trash" }])
    m.actionIndex = 0
    m.queryText = ""
    m.recentSearches = []
    m.recentLive = []
    m.liveRawGroupIds = []
    m.recentIndex = 0
    m.typing = m.top.findNode("typing")
    m.typing.observeField("fire", "runSearch")
end sub

' ---- A section -------------------------------------------------------------------------------------------------

function stripAccents(rawText as string) as string
    lower = LCase(rawText)
    out = ""
    for i = 1 to Len(lower)
        ch = Mid(lower, i, 1)
        if ch = "á" or ch = "à" or ch = "â" or ch = "ã" or ch = "ä"
            ch = "a"
        else if ch = "é" or ch = "è" or ch = "ê" or ch = "ë"
            ch = "e"
        else if ch = "í" or ch = "ì" or ch = "î" or ch = "ï"
            ch = "i"
        else if ch = "ó" or ch = "ò" or ch = "ô" or ch = "õ" or ch = "ö"
            ch = "o"
        else if ch = "ú" or ch = "ù" or ch = "û" or ch = "ü"
            ch = "u"
        else if ch = "ç"
            ch = "c"
        end if
        out = out + ch
    end for
    return out
end function

function visibleFavoritesForKind(kind as string) as object
    out = []
    for each f in visibleFavorites()
        if text(f.kind) = kind then out.push(f)
    end for
    return out
end function

' Ao vivo: the site's fixed categories (display order). Provider folders are mapped into them by name.
function liveBucketDefs() as object
    return [
        { id: "__b_eventos__", name: "Eventos" },
        { id: "__b_abertos__", name: "Abertos" },
        { id: "__b_esportes__", name: "Esportes" },
        { id: "__b_ppv__", name: "Pay-per-view" },
        { id: "__b_filmes__", name: "Filmes e séries" },
        { id: "__b_noticias__", name: "Notícias" },
        { id: "__b_infantil__", name: "Infantil" },
        { id: "__b_docs__", name: "Documentários" },
        { id: "__b_variedades__", name: "Variedades" },
        { id: "__b_religiosos__", name: "Religiosos" },
        { id: "__b_24h__", name: "24 horas" },
        { id: "__b_4k__", name: "4K e H265" },
        { id: "__b_adultos__", name: "Adultos" }
    ]
end function

function liveBucketFor(groupName as string) as string
    if isAdultText(groupName) then return "__b_adultos__"
    n = " " + stripAccents(groupName) + " "
    rules = [
        { id: "__b_adultos__", kws: ["adult", "xxx", "+18", "18+", "hot "] },
        { id: "__b_4k__", kws: ["4k", "h265", "h.265", "hevc", "uhd"] },
        { id: "__b_24h__", kws: ["24h", "24 h", "24/7", "24 horas"] },
        { id: "__b_ppv__", kws: ["ppv", "pay per view", "pay-per-view", "premiere", "combate"] },
        { id: "__b_eventos__", kws: ["evento", "jogos do dia", "copa "] },
        { id: "__b_esportes__", kws: ["esporte", "sport", "futebol", "espn", "dazn", "nba", "nfl", "ufc", "luta", "fight", "tnt sports", "band sports"] },
        { id: "__b_religiosos__", kws: ["religi", "gospel", "catolic", "evangel", "igreja", "crista"] },
        { id: "__b_infantil__", kws: ["infantil", "kids", "desenho", "crianca", "anime", "cartoon"] },
        { id: "__b_noticias__", kws: ["noticia", "news", "jornal"] },
        { id: "__b_docs__", kws: ["document", "discovery", "nat geo", "natgeo", "national geographic", "history", "ciencia"] },
        { id: "__b_filmes__", kws: ["filme", "serie", "cinema", "movie", "telecine", "hbo", "megapix", "paramount", "warner", "universal"] },
        { id: "__b_variedades__", kws: ["variedade", "entretenimento", "reality", "musica", "music", "lifestyle", "culinaria", "bbb", "fazenda"] },
        { id: "__b_abertos__", kws: ["aberto", "abertos", "globo", "sbt", "record", "band", "redetv", "rede tv", "cultura", "regiona", "nacional", "locais", "canais br"] }
    ]
    for each r in rules
        for each kw in r.kws
            if Instr(1, n, kw) > 0 then return r.id
        end for
    end for
    return ""
end function

sub rememberRecentLive(item as object)
    if item = invalid or text(item.id) = "" then return
    if m.recentLive = invalid then m.recentLive = []
    entry = { id: text(item.id), kind: "live", title: text(item.title), poster: firstOf(text(item.img), text(item.poster)), ext: text(item.ext), rating: "", year: "" }
    kept = [entry]
    for each r in m.recentLive
        if r.id <> entry.id and kept.Count() < 20 then kept.push(r)
    end for
    m.recentLive = kept
    if m.kind = "live" then refreshLivePillCounts()
end sub

sub refreshLivePillCounts()
    if m.kind <> "live" or m.sectionGroups = invalid then return
    if m.sectionCats = invalid or m.sectionCats.content = invalid or m.sectionCats.content.getChildCount() = 0 then return
    catRow = m.sectionCats.content.getChild(0)
    favCnt = visibleFavoritesForKind("live").Count()
    recCnt = 0
    if m.recentLive <> invalid then recCnt = m.recentLive.Count()
    for i = 0 to m.sectionGroups.Count() - 1
        g = m.sectionGroups[i]
        if g.isFav = true
            g.count = favCnt
            if i < catRow.getChildCount() then catRow.getChild(i).title = g.name + "  " + thousands(Int(favCnt))
        else if g.isRecent = true
            g.count = recCnt
            if i < catRow.getChildCount() then catRow.getChild(i).title = g.name + "  " + thousands(Int(recCnt))
        end if
    end for
end sub

function pickInitialSectionCategory(kind as string, groups as object) as integer
    if groups.Count() = 0 then return 0
    if m.lastSectionGroup <> invalid and m.lastSectionGroup[kind] <> invalid
        wantedId = text(m.lastSectionGroup[kind])
        for i = 0 to groups.Count() - 1
            if groups[i].id = wantedId then return i
        end for
    end if
    if kind = "live" or kind = "series"
        for i = 0 to groups.Count() - 1
            if groups[i].isAll = true then return i
        end for
    end if
    keywords = ["lancamento", "recente", "destaque", "novidade", "4k", "aberto", "esporte", "nacional"]
    for each kw in keywords
        for i = 0 to groups.Count() - 1
            g = groups[i]
            if not g.isFav and not g.isAll and Instr(1, stripAccents(g.name), kw) > 0 then return i
        end for
    end for
    for i = 0 to groups.Count() - 1
        if not groups[i].isFav and not groups[i].isAll then return i
    end for
    return 0
end function

function sectionSortOptions(kind as string) as object
    if kind = "live"
        return [{ id: "default", label: "Ordem: Padrão" }, { id: "az", label: "Ordem: A-Z" }]
    end if
    return [
        { id: "default", label: "Ordem: Padrão" },
        { id: "recent", label: "Ordem: Recentes" },
        { id: "rating", label: "Ordem: Nota" },
        { id: "az", label: "Ordem: A-Z" }
    ]
end function

function sectionSortLabel() as string
    for each opt in sectionSortOptions(m.kind)
        if opt.id = m.sectionSort then return opt.label
    end for
    return "Ordem: Padrão"
end function

function sortedSectionItems(rawItems as object, sortMode as string) as object
    if rawItems = invalid or sortMode = "default" or rawItems.Count() < 2 then return rawItems
    wrapped = []
    for each it in rawItems
        if sortMode = "az"
            wrapped.push({ k: stripAccents(text(it.title)), it: it })
        else if sortMode = "recent"
            wrapped.push({ n: Int(Val(text(it.year))), it: it })
        else
            wrapped.push({ n: Int(Val(text(it.rating)) * 100), it: it })
        end if
    end for
    if sortMode = "az"
        wrapped.SortBy("k", "i")
    else
        wrapped.SortBy("n", "r")
    end if
    out = []
    for each w in wrapped
        out.push(w.it)
    end for
    return out
end function

sub paintSectionActions()
    if m.sectionActions = invalid then return
    if m.mosaic.visible or m.sectionGroups = invalid or m.sectionGroups.Count() = 0
        m.sectionActions.visible = false
        return
    end if
    m.sectionActions.visible = true
    clearChildren(m.sectionActions)
    if m.kind = "live"
        specs = [{ label: sectionSortLabel() }]
    else
        specs = [{ label: sectionSortLabel() }, { label: "Ver categorias" }]
    end if
    x = 0
    for i = 0 to specs.Count() - 1
        focused = m.zone = "sectionActions" and m.sectionActionIndex = i
        g = m.sectionActions.createChild("Group")
        g.translation = [x, 0]
        ring = g.createChild("Poster")
        ring.uri = "pkg:/images/ring_pill_sm.9.png"
        ring.translation = [-7, -7]
        ring.height = 70
        ring.visible = focused
        bg = g.createChild("Poster")
        bg.uri = "pkg:/images/pill_glass_sm.9.png"
        bg.height = 56
        lbl = g.createChild("Label")
        lbl.font = brandFont(22, "b")
        lbl.color = "0xEDEDF0FF"
        lbl.text = specs[i].label
        lbl.translation = [26, 0]
        lbl.height = 56
        lbl.vertAlign = "center"
        w = Int(lbl.boundingRect().width + 52)
        if w < 170 then w = 170
        bg.width = w
        lbl.width = w - 52
        ring.width = w + 14
        x = x + w + 16
    end for
    totalW = x - 16
    m.sectionActions.translation = [1824 - totalW, 130]
end sub

function isVodKind(kind as string) as boolean
    return kind = "movie" or kind = "series"
end function

function activeSectionGridZone() as string
    if m.kind = "live" then return "liveList"
    return "titles"
end function

function activeSectionGrid() as object
    if m.kind = "live" then return m.liveList
    return m.titles
end function

sub cancelVodHubFill()
    if m.vodHubSeq = invalid then m.vodHubSeq = 0
    m.vodHubSeq = m.vodHubSeq + 1
    m.vodHubPending = {}
end sub

sub clearVodHubCache()
    cancelVodHubFill()
    m.vodHubCache = {}
end sub

sub showSection(kind as string)
    m.pageId = kind
    m.kind = kind
    showPage("section")
    paintRail()
    m.sectionTitle.text = sectionName(kind)
    m.sectionCaption.text = ""
    m.sectionSort = "default"
    m.sectionSortManual = false
    m.sectionActionIndex = 0
    cancelSectionAllFetch()
    cancelVodHubFill()
    if m.sectionEpgTimer <> invalid then m.sectionEpgTimer.control = "stop"
    m.sectionGroups = []
    m.sectionCatIndex = -1
    m.pendingCatIndex = -1
    m.sectionCatsReady = false
    m.mosaic.visible = false
    m.mosaic.content = invalid
    m.sectionCats.content = invalid
    m.sectionActions.visible = false
    m.liveList.content = invalid
    m.liveListNodeById = {}
    m.titles.content = invalid
    m.titles.itemSize = [212, 396]
    m.titles.numColumns = 7
    m.titlesState = invalid
    if isVodKind(kind)
        m.vodViewMode = "hub"
        m.vodHubPillIndex = 0
        m.vodHubTotalCount = 0
        m.vodTop10Lift = 0
        m.vodNewLift = 0
        m.vodCatsLift = 0
        m.vodHubBody.translation = [0, 0]
        m.vodHubTitle.text = sectionName(kind)
        m.vodHubCaption.text = ""
        m.vodTop10Group.visible = false
        m.vodNewGroup.visible = false
        m.vodCatsGroup.visible = false
        m.vodTop10Row.content = invalid
        m.vodNewRow.content = invalid
        m.vodCatsGrid.content = invalid
        m.sectionTitle.visible = false
        m.sectionCaption.visible = false
        m.sectionCats.visible = false
        m.titles.visible = false
        m.liveList.visible = false
        m.vodHub.visible = true
        paintVodHubPills()
        focusZone("vodHubPills")
    else
        m.vodViewMode = "grid"
        m.vodHub.visible = false
        m.sectionTitle.visible = true
        m.sectionCaption.visible = true
        m.sectionCats.visible = true
        m.liveList.visible = true
        m.titles.visible = false
        focusZone("sectionCats")
    end if
    showLoading(true)
    askApi("section", "secao?kind=" + kind)
end sub

function sectionName(kind as string) as string
    if kind = "movie" then return "Filmes"
    if kind = "series" then return "Séries"
    return "Ao vivo"
end function

' "203 filmes", "1 série", "40 canais".
function counted(n as dynamic, kind as string) as string
    count = Val(text(n))
    if kind = "movie"
        one = "filme"
        many = "filmes"
    else if kind = "series"
        one = "série"
        many = "séries"
    else
        one = "canal"
        many = "canais"
    end if
    if count = 1 then return "1 " + one
    return thousands(Int(count)) + " " + many
end function

' 18240 → "18.240".
function thousands(n as integer) as string
    s = n.ToStr()
    out = ""
    while Len(s) > 3
        out = "." + Right(s, 3) + out
        s = Left(s, Len(s) - 3)
    end while
    return s + out
end function

sub fillSection(data as object)
    if m.kind = "live"
        fillLiveSection(data)
        return
    end if
    mosaicRoot = CreateObject("roSGNode", "ContentNode")
    groupsList = []
    favs = visibleFavoritesForKind(m.kind)
    if favs.Count() > 0
        groupsList.push({ id: "__fav__", name: "Favoritos", count: favs.Count(), isFav: true, isAll: false, mosaicIdx: -1 })
    end if
    rawGroups = arrayOf(data.groups)
    allIdx = -1
    if rawGroups.Count() > 0
        groupsList.push({ id: "__all__", name: "Todos", count: 0, isFav: false, isAll: true, mosaicIdx: -1 })
        allIdx = groupsList.Count() - 1
    end if
    total = 0
    n = 0
    for each g in rawGroups
        node = mosaicRoot.createChild("ContentNode")
        node.title = text(g.name)
        node.ShortDescriptionLine1 = counted(g.count, m.kind)
        posters = []
        for each p in arrayOf(g.posters)
            if posters.Count() < 3 then posters.push(picture(p))
        end for
        node.addFields({ groupId: text(g.id), posters: posters })
        groupsList.push({ id: text(g.id), name: text(g.name), count: Val(text(g.count)), isFav: false, isAll: false, mosaicIdx: n })
        total = total + Val(text(g.count))
        n = n + 1
    end for
    if allIdx >= 0 then groupsList[allIdx].count = total
    if groupsList.Count() = 0
        m.sectionCats.visible = false
        m.sectionActions.visible = false
        m.titles.visible = false
        m.liveList.visible = false
        m.mosaic.visible = false
        m.vodHub.visible = false
        say("Essa lista não tem nada aqui.")
        return
    end if
    word = " categorias"
    if m.kind = "live" then word = " pastas"
    m.mosaicCaption = n.ToStr() + word + "  ·  " + counted(total, m.kind)
    m.mosaic.content = mosaicRoot
    m.sectionGroups = groupsList

    catsRoot = CreateObject("roSGNode", "ContentNode")
    catRow = catsRoot.createChild("ContentNode")
    for each grp in m.sectionGroups
        cn = catRow.createChild("ContentNode")
        cn.title = grp.name
        cn.addFields({ current: false })
    end for

    if isVodKind(m.kind) and m.vodViewMode = "hub"
        m.sectionCatsReady = false
        m.sectionCats.content = catsRoot
        m.sectionCatsReady = true
        m.vodHubTotalCount = total
        m.vodHubCaption.text = m.mosaicCaption
        m.vodCatsGrid.content = mosaicRoot
        m.vodCatsSub.text = m.mosaicCaption
        m.vodCatsGroup.visible = mosaicRoot.getChildCount() > 0
        populateVodHubRows(m.kind)
        layoutVodHub()
        paintVodHubPills()
        if m.zone <> "rail" then focusZone("vodHubPills")
        if m.vodTop10Row.content = invalid or m.vodNewRow.content = invalid
            requestVodHubFallback(m.kind)
        end if
        return
    end if

    initialIdx = pickInitialSectionCategory(m.kind, m.sectionGroups)
    m.sectionCatsReady = false
    m.sectionTitle.visible = true
    m.sectionCaption.visible = true
    m.sectionCats.visible = true
    m.sectionCats.content = catsRoot
    m.sectionCats.jumpToRowItem = [0, initialIdx]
    m.sectionCatsReady = true
    m.mosaic.visible = false
    m.vodHub.visible = false
    m.liveList.visible = (m.kind = "live")
    m.titles.visible = (m.kind <> "live")
    paintSectionActions()
    selectSectionCategory(initialIdx, m.zone <> "rail")
end sub

sub fillLiveSection(data as object)
    rawGroups = arrayOf(data.groups)
    if rawGroups.Count() = 0
        m.sectionCats.visible = false
        m.sectionActions.visible = false
        m.titles.visible = false
        m.liveList.visible = false
        m.mosaic.visible = false
        m.vodHub.visible = false
        say("Essa lista não tem nada aqui.")
        return
    end if
    defs = liveBucketDefs()
    buckets = []
    byId = {}
    for each d in defs
        b = { id: d.id, name: d.name, count: 0, rawIds: [] }
        buckets.push(b)
        byId[d.id] = b
    end for
    allRawIds = []
    total = 0
    for each g in rawGroups
        gid = text(g.id)
        cnt = Val(text(g.count))
        if gid <> "" then allRawIds.push(gid)
        total = total + cnt
        bid = liveBucketFor(text(g.name))
        if bid <> "" and byId[bid] <> invalid and gid <> ""
            byId[bid].rawIds.push(gid)
            byId[bid].count = byId[bid].count + cnt
        end if
    end for
    m.liveRawGroupIds = allRawIds

    if m.recentLive = invalid then m.recentLive = []
    favs = visibleFavoritesForKind("live")
    groupsList = [
        { id: "__all__", name: "Todos", count: total, isFav: false, isAll: true, isRecent: false, isBucket: false, mosaicIdx: -1 },
        { id: "__fav__", name: "Favoritos", count: favs.Count(), isFav: true, isAll: false, isRecent: false, isBucket: false, mosaicIdx: -1 },
        { id: "__recent__", name: "Recentes", count: m.recentLive.Count(), isFav: false, isAll: false, isRecent: true, isBucket: false, mosaicIdx: -1 }
    ]
    for each b in buckets
        if b.rawIds.Count() > 0
            groupsList.push({ id: b.id, name: b.name, count: b.count, isFav: false, isAll: false, isRecent: false, isBucket: true, rawIds: b.rawIds, mosaicIdx: -1 })
        end if
    end for

    m.mosaicCaption = counted(total, "live")
    m.mosaic.content = invalid
    m.sectionGroups = groupsList

    catsRoot = CreateObject("roSGNode", "ContentNode")
    catRow = catsRoot.createChild("ContentNode")
    for each grp in m.sectionGroups
        cn = catRow.createChild("ContentNode")
        cn.title = grp.name + "  " + thousands(Int(grp.count))
        cn.addFields({ current: false })
    end for

    initialIdx = 0
    m.sectionActionIndex = 0
    m.sectionCatsReady = false
    m.sectionTitle.visible = true
    m.sectionCaption.visible = true
    m.sectionCats.visible = true
    m.sectionCats.content = catsRoot
    m.sectionCats.jumpToRowItem = [0, initialIdx]
    m.sectionCatsReady = true
    m.mosaic.visible = false
    m.vodHub.visible = false
    m.liveList.visible = true
    m.titles.visible = false
    paintSectionActions()
    selectSectionCategory(initialIdx, m.zone <> "rail")
end sub

' ---- VOD Hub Vitrine (Filmes / Séries) ---------------------------------------------------------------------------

sub paintVodHubPills()
    if m.vodHubPills = invalid then return
    clearChildren(m.vodHubPills)
    allLbl = "Todos os filmes"
    if m.kind = "series" then allLbl = "Todas as séries"
    if m.vodHubTotalCount <> invalid and m.vodHubTotalCount > 0 then allLbl = allLbl + "  " + thousands(m.vodHubTotalCount)
    favCnt = visibleFavoritesForKind(m.kind).Count()
    specs = [
        { label: allLbl },
        { label: "Favoritos  " + favCnt.ToStr() },
        { label: "Recentes" },
        { label: "Categorias" }
    ]
    x = 0
    for i = 0 to specs.Count() - 1
        focused = m.zone = "vodHubPills" and m.vodHubPillIndex = i
        g = m.vodHubPills.createChild("Group")
        g.translation = [x, 0]
        ring = g.createChild("Poster")
        ring.uri = "pkg:/images/ring_pill_sm.9.png"
        ring.translation = [-7, -7]
        ring.height = 68
        ring.visible = focused
        bg = g.createChild("Poster")
        if focused then bg.uri = "pkg:/images/pill_sm.9.png" else bg.uri = "pkg:/images/pill_glass_sm.9.png"
        bg.height = 54
        lbl = g.createChild("Label")
        lbl.font = brandFont(22, "b")
        if focused then lbl.color = "0x0A0A0FFF" else lbl.color = "0xEDEDF0FF"
        lbl.text = specs[i].label
        lbl.translation = [26, 0]
        lbl.height = 54
        lbl.vertAlign = "center"
        w = Int(lbl.boundingRect().width + 52)
        if w < 140 then w = 140
        bg.width = w
        lbl.width = w - 52
        ring.width = w + 14
        x = x + w + 16
    end for
end sub

function extractVodHubRows(kind as string) as object
    top10 = []
    top10Seen = {}
    newest = []
    newestSeen = {}
    if m.homeData <> invalid
        rows = arrayOf(m.homeData.rows)
        for each r in rows
            if isTrue(r.ranked)
                for each it in arrayOf(r.items)
                    if text(it.kind) = kind and top10.Count() < 10
                        itId = text(it.id)
                        if itId <> "" and top10Seen[itId] = invalid
                            top10Seen[itId] = true
                            top10.push(it)
                        end if
                    end if
                end for
            end if
        end for
        newKeywords = ["novo", "nova", "recente", "lancamento", "ultim"]
        for each r in rows
            if not isTrue(r.ranked) and newest.Count() = 0
                rTitle = stripAccents(text(r.title))
                matchedKw = false
                for each kw in newKeywords
                    if Instr(1, rTitle, kw) > 0
                        matchedKw = true
                        exit for
                    end if
                end for
                if matchedKw
                    for each it in arrayOf(r.items)
                        if text(it.kind) = kind and newest.Count() < 20
                            itId = text(it.id)
                            if itId <> "" and newestSeen[itId] = invalid
                                newestSeen[itId] = true
                                newest.push(it)
                            end if
                        end if
                    end for
                end if
            end if
        end for
        if newest.Count() < 6
            for each r in rows
                if not isTrue(r.ranked)
                    for each it in arrayOf(r.items)
                        if text(it.kind) = kind and newest.Count() < 20
                            itId = text(it.id)
                            if itId <> "" and newestSeen[itId] = invalid
                                newestSeen[itId] = true
                                newest.push(it)
                            end if
                        end if
                    end for
                end if
            end for
        end if
    end if
    if m.vodHubCache <> invalid and m.vodHubCache[kind] <> invalid
        cached = m.vodHubCache[kind]
        if top10.Count() < 4 and cached.top10 <> invalid
            for each it in cached.top10
                if top10.Count() >= 10 then exit for
                itId = text(it.id)
                if itId <> "" and top10Seen[itId] = invalid
                    top10Seen[itId] = true
                    top10.push(it)
                end if
            end for
        end if
        if newest.Count() < 4 and cached.newest <> invalid
            for each it in cached.newest
                if newest.Count() >= 20 then exit for
                itId = text(it.id)
                if itId <> "" and newestSeen[itId] = invalid
                    newestSeen[itId] = true
                    newest.push(it)
                end if
            end for
        end if
    end if
    if top10.Count() < 4 and newest.Count() >= 4
        rated = sortedSectionItems(newest, "rating")
        for each it in rated
            if top10.Count() >= 10 then exit for
            itId = text(it.id)
            if itId <> "" and top10Seen[itId] = invalid
                top10Seen[itId] = true
                top10.push(it)
            end if
        end for
    end if
    return { top10: top10, newest: newest }
end function

sub populateVodHubRows(kind as string)
    data = extractVodHubRows(kind)
    if kind = "movie"
        m.vodTop10Title.text = "Top 10 filmes da semana"
        m.vodTop10Sub.text = "em alta na lista"
        m.vodNewTitle.text = "Filmes novos"
        m.vodNewSub.text = "os últimos que entraram na lista"
    else
        m.vodTop10Title.text = "Top 10 séries da semana"
        m.vodTop10Sub.text = "em alta na lista"
        m.vodNewTitle.text = "Séries novas"
        m.vodNewSub.text = "as últimas que entraram na lista"
    end if
    topItems = data.top10
    if topItems.Count() > 0
        root10 = CreateObject("roSGNode", "ContentNode")
        row10 = root10.createChild("ContentNode")
        rk = 0
        for each it in topItems
            rk = rk + 1
            addItem(row10, it, rk, "rank", true)
        end for
        m.vodTop10Row.content = root10
        m.vodTop10Group.visible = true
    else
        m.vodTop10Row.content = invalid
        m.vodTop10Group.visible = false
    end if

    newItems = data.newest
    if newItems.Count() > 0
        rootNew = CreateObject("roSGNode", "ContentNode")
        rowNew = rootNew.createChild("ContentNode")
        for each it in newItems
            addItem(rowNew, it, 0, "poster", true)
        end for
        m.vodNewRow.content = rootNew
        m.vodNewGroup.visible = true
    else
        m.vodNewRow.content = invalid
        m.vodNewGroup.visible = false
    end if
end sub

sub layoutVodHub()
    curY = 308
    if m.vodTop10Group.visible
        m.vodTop10Sub.translation = [Int(168 + m.vodTop10Title.boundingRect().width + 20), 8]
        m.vodTop10Group.translation = [0, curY]
        m.vodTop10Lift = 0
        curY = curY + 476
    else
        m.vodTop10Lift = 0
    end if
    if m.vodNewGroup.visible
        m.vodNewSub.translation = [Int(168 + m.vodNewTitle.boundingRect().width + 20), 8]
        m.vodNewGroup.translation = [0, curY]
        m.vodNewLift = curY - 160
        if m.vodNewLift < 0 then m.vodNewLift = 0
        curY = curY + 476
    else
        m.vodNewLift = 0
    end if
    if m.vodCatsGroup.visible
        m.vodCatsSub.translation = [Int(168 + m.vodCatsTitle.boundingRect().width + 20), 8]
        m.vodCatsGroup.translation = [0, curY]
        m.vodCatsLift = curY - 160
        if m.vodCatsLift < 0 then m.vodCatsLift = 0
    else
        m.vodCatsLift = 0
    end if
end sub

function vodHubRecentGroupId(kind as string) as string
    if m.sectionGroups = invalid or m.sectionGroups.Count() = 0 then return "__all__"
    keywords = ["lancamento", "novidade", "recente", "destaque", "4k"]
    for each kw in keywords
        for each g in m.sectionGroups
            if g.isFav <> true and g.isAll <> true and Instr(1, stripAccents(g.name), kw) > 0
                return g.id
            end if
        end for
    end for
    for each g in m.sectionGroups
        if g.isFav <> true and g.isAll <> true then return g.id
    end for
    return "__all__"
end function

sub storeVodHubFallback(kind as string, data as object)
    if type(data) <> "roAssociativeArray" then return
    items = arrayOf(data.items)
    if items.Count() = 0 then return
    newest = []
    for i = 0 to items.Count() - 1
        if newest.Count() >= 20 then exit for
        newest.push(items[i])
    end for
    rated = sortedSectionItems(items, "rating")
    top10 = []
    for i = 0 to rated.Count() - 1
        if top10.Count() >= 10 then exit for
        top10.push(rated[i])
    end for
    if m.vodHubCache = invalid then m.vodHubCache = {}
    m.vodHubCache[kind] = { newest: newest, top10: top10 }
end sub

sub requestVodHubFallback(kind as string)
    if m.vodHubCache <> invalid and m.vodHubCache[kind] <> invalid then return
    grpId = vodHubRecentGroupId(kind)
    if grpId = "__all__" or grpId = "__fav__" or grpId = "" then return
    reqPath = "titulos?kind=" + kind + "&grupo=" + esc(grpId)
    cached = cacheGetApi("titles|" + reqPath)
    if type(cached) = "roAssociativeArray"
        storeVodHubFallback(kind, cached)
        if m.page = "section" and m.kind = kind and m.vodViewMode = "hub"
            populateVodHubRows(kind)
            layoutVodHub()
        end if
        return
    end if
    cancelVodHubFill()
    what = "hubfill-" + m.vodHubSeq.ToStr()
    tagKey = what + ":" + m.seq.ToStr()
    m.vodHubPending[tagKey] = { seq: m.vodHubSeq, kind: kind, path: reqPath }
    ask(what, m.server + "api/roku/lista/" + reqPath, { headers: listHeaders(currentList()), timeout: 20 })
end sub

sub onVodHubFillAnswer(tag as string, status as integer, data as dynamic)
    if m.vodHubPending = invalid then return
    info = m.vodHubPending[tag]
    if info = invalid then return
    m.vodHubPending.Delete(tag)
    if info.seq <> m.vodHubSeq then return
    if status = 200 and type(data) = "roAssociativeArray"
        cachePutApi("titles|" + info.path, data)
        storeVodHubFallback(info.kind, data)
        if m.page = "section" and m.kind = info.kind and m.vodViewMode = "hub"
            populateVodHubRows(info.kind)
            layoutVodHub()
        end if
    end if
end sub

sub showVodHub()
    m.catSwitchTimer.control = "stop"
    cancelSectionAllFetch()
    m.vodViewMode = "hub"
    m.seq = m.seq + 1
    cancelApiRetry()
    showLoading(false)
    say("")
    m.sectionTitle.visible = false
    m.sectionCaption.visible = false
    m.sectionActions.visible = false
    m.sectionCats.visible = false
    m.titles.visible = false
    m.liveList.visible = false
    m.mosaic.visible = false
    m.vodHub.visible = true
    m.vodHubBody.translation = [0, 0]
    m.lift = 0
    m.topFade.visible = false
    m.vodCatsGroup.visible = (m.vodCatsGrid.content <> invalid and m.vodCatsGrid.content.getChildCount() > 0)
    populateVodHubRows(m.kind)
    layoutVodHub()
    paintVodHubPills()
    focusZone("vodHubPills")
end sub

sub openVodGrid(targetGroupId as string, forcedSort = "" as string)
    if m.sectionGroups = invalid or m.sectionGroups.Count() = 0 then return
    cancelVodHubFill()
    m.vodViewMode = "grid"
    m.vodHub.visible = false
    m.vodHubBody.translation = [0, 0]
    m.lift = 0
    m.topFade.visible = false
    m.mosaic.visible = false
    m.liveList.visible = false
    m.sectionTitle.visible = true
    m.sectionCaption.visible = true
    m.sectionCats.visible = true
    m.titles.visible = true
    targetIdx = 0
    for i = 0 to m.sectionGroups.Count() - 1
        if m.sectionGroups[i].id = targetGroupId
            targetIdx = i
            exit for
        end if
    end for
    if forcedSort <> ""
        m.sectionSort = forcedSort
        m.sectionSortManual = true
    else
        m.sectionSortManual = false
    end if
    m.sectionCatsReady = false
    m.sectionCats.jumpToRowItem = [0, targetIdx]
    m.sectionCatsReady = true
    paintSectionActions()
    selectSectionCategory(targetIdx, true)
end sub

sub onVodTop10Selected()
    if m.vodTop10Row.content = invalid then return
    at = m.vodTop10Row.rowItemSelected
    if type(at) <> "roArray" or at.Count() < 2 then return
    row = m.vodTop10Row.content.getChild(at[0])
    if row = invalid then return
    node = row.getChild(at[1])
    if node <> invalid then openItem(node, row)
end sub

sub onVodNewSelected()
    if m.vodNewRow.content = invalid then return
    at = m.vodNewRow.rowItemSelected
    if type(at) <> "roArray" or at.Count() < 2 then return
    row = m.vodNewRow.content.getChild(at[0])
    if row = invalid then return
    node = row.getChild(at[1])
    if node <> invalid then openItem(node, row)
end sub

sub onVodCatSelected()
    if m.vodCatsGrid.content = invalid then return
    node = m.vodCatsGrid.content.getChild(m.vodCatsGrid.itemSelected)
    if node <> invalid and node.hasField("groupId")
        openVodGrid(text(node.getField("groupId")), "")
    end if
end sub

sub onSectionCatFocused()
    if not m.sectionCatsReady or m.page <> "section" or not m.sectionCats.visible then return
    at = m.sectionCats.rowItemFocused
    if type(at) <> "roArray" or at.Count() < 2 then return
    idx = at[1]
    if idx < 0 or idx >= m.sectionGroups.Count() or idx = m.pendingCatIndex then return
    m.pendingCatIndex = idx
end sub

sub onCatSwitchFire()
    if m.page <> "section" or m.mosaic.visible then return
    if m.pendingCatIndex >= 0 and m.pendingCatIndex < m.sectionGroups.Count() and m.pendingCatIndex <> m.sectionCatIndex
        selectSectionCategory(m.pendingCatIndex, false)
    end if
end sub

sub onSectionCatSelected()
    at = m.sectionCats.rowItemSelected
    idx = m.sectionCatIndex
    if type(at) = "roArray" and at.Count() >= 2 then idx = at[1]
    m.catSwitchTimer.control = "stop"
    if idx >= 0 and idx < m.sectionGroups.Count()
        grid = activeSectionGrid()
        if idx <> m.sectionCatIndex
            selectSectionCategory(idx, true)
        else if grid.content <> invalid and grid.content.getChildCount() > 0
            focusZone(activeSectionGridZone())
        end if
    end if
end sub

sub selectSectionCategory(idx as integer, moveFocusToTitles as boolean)
    if m.sectionGroups = invalid or idx < 0 or idx >= m.sectionGroups.Count() then return
    cancelSectionAllFetch()
    if m.sectionEpgTimer <> invalid then m.sectionEpgTimer.control = "stop"
    g = m.sectionGroups[idx]
    m.sectionCatIndex = idx
    m.pendingCatIndex = idx
    if m.lastSectionGroup = invalid then m.lastSectionGroup = {}
    m.lastSectionGroup[m.kind] = g.id
    if not m.sectionSortManual
        if m.kind <> "live" and (g.isAll = true or g.isBucket = true)
            m.sectionSort = "az"
        else
            m.sectionSort = "default"
        end if
        paintSectionActions()
    end if
    if m.sectionCats.content <> invalid and m.sectionCats.content.getChildCount() > 0
        catRow = m.sectionCats.content.getChild(0)
        for i = 0 to catRow.getChildCount() - 1
            catRow.getChild(i).current = i = idx
        end for
    end if

    if g.isFav = true
        m.seq = m.seq + 1
        cancelApiRetry()
        showLoading(false)
        say("")
        favRaw = []
        for each f in visibleFavoritesForKind(m.kind)
            favRaw.push({ id: f.id, kind: f.kind, title: f.title, poster: f.img, ext: f.ext, rating: "", year: "" })
        end for
        m.titlesState = { group: g.id, name: g.name, isFav: true, isRecent: false, isAll: false, loaded: favRaw.Count(), total: favRaw.Count(), loading: false, mosaicIndex: -1, rawItems: favRaw }
        renderTitlesGrid(false)
        m.sectionCaption.text = g.name + "  ·  " + counted(favRaw.Count(), m.kind)
        if favRaw.Count() = 0
            say("Nenhum favorito aqui ainda.")
        else if moveFocusToTitles
            focusZone(activeSectionGridZone())
        end if
        return
    end if

    if g.isRecent = true
        m.seq = m.seq + 1
        cancelApiRetry()
        showLoading(false)
        say("")
        recRaw = []
        if m.recentLive <> invalid
            for each r in m.recentLive
                recRaw.push(r)
            end for
        end if
        m.titlesState = { group: g.id, name: g.name, isFav: false, isRecent: true, isAll: false, loaded: recRaw.Count(), total: recRaw.Count(), loading: false, mosaicIndex: -1, rawItems: recRaw }
        renderTitlesGrid(false)
        m.sectionCaption.text = g.name + "  ·  " + counted(recRaw.Count(), m.kind)
        if recRaw.Count() = 0
            say("Nenhum canal assistido nesta sessão.")
        else if moveFocusToTitles
            focusZone(activeSectionGridZone())
        end if
        return
    end if

    if g.isAll = true or g.isBucket = true
        m.seq = m.seq + 1
        cancelApiRetry()
        say("")
        cacheKey = m.kind
        if g.isBucket = true then cacheKey = "live|" + g.id
        cachedAll = invalid
        if m.sectionAllCache <> invalid then cachedAll = m.sectionAllCache[cacheKey]
        if cachedAll <> invalid
            showLoading(false)
            m.titlesState = { group: g.id, name: g.name, isFav: false, isRecent: false, isAll: true, bucketId: g.id, loaded: cachedAll.Count(), total: cachedAll.Count(), loading: false, mosaicIndex: -1, rawItems: cachedAll }
            renderTitlesGrid(false)
            m.sectionCaption.text = g.name + "  ·  " + counted(cachedAll.Count(), m.kind)
            if cachedAll.Count() = 0
                if m.kind = "live" then say("Nenhum canal encontrado.") else say("Nenhuma série encontrada.")
            else if moveFocusToTitles
                focusZone(activeSectionGridZone())
            end if
            return
        end if
        startSectionAllFetch(g, moveFocusToTitles)
        return
    end if

    m.seq = m.seq + 1
    cancelApiRetry()
    say("")
    m.titlesState = { group: g.id, name: g.name, isFav: false, isAll: false, loaded: 0, total: 0, loading: true, mosaicIndex: g.mosaicIdx, rawItems: [] }
    m.liveListNodeById = {}
    activeSectionGrid().content = invalid
    m.sectionCaption.text = g.name
    showLoading(true)
    if moveFocusToTitles then focusZone(activeSectionGridZone())
    askApi("titles", "titulos?kind=" + m.kind + "&grupo=" + esc(g.id))
end sub

sub cancelSectionAllFetch()
    if m.sectionAllSession = invalid then m.sectionAllSession = 0
    m.sectionAllSession = m.sectionAllSession + 1
    m.sectionAllPending = {}
    m.sectionAllQueue = []
    m.sectionAllInFlight = 0
end sub

sub clearSectionAllCache()
    cancelSectionAllFetch()
    m.sectionAllCache = {}
end sub

sub startSectionAllFetch(g as object, moveFocusToTitles as boolean)
    cancelSectionAllFetch()
    q = []
    if g.isBucket = true and g.rawIds <> invalid
        for each gid in g.rawIds
            q.push({ groupId: gid, offset: 0, isFirstPage: true })
        end for
    else if m.kind = "live" and m.liveRawGroupIds <> invalid
        for each gid in m.liveRawGroupIds
            q.push({ groupId: gid, offset: 0, isFirstPage: true })
        end for
    else if m.sectionGroups <> invalid
        for each grp in m.sectionGroups
            if grp.isFav <> true and grp.isAll <> true and grp.isRecent <> true and grp.isBucket <> true
                q.push({ groupId: grp.id, offset: 0, isFirstPage: true })
            end if
        end for
    end if
    m.sectionAllKind = m.kind
    m.sectionAllGroupId = g.id
    m.sectionAllName = g.name
    if g.isBucket = true
        m.sectionAllCacheKey = "live|" + g.id
    else
        m.sectionAllCacheKey = m.kind
    end if
    m.sectionAllQueue = q
    m.sectionAllPending = {}
    m.sectionAllInFlight = 0
    m.sectionAllSeen = {}
    m.sectionAllItems = []
    m.sectionAllDoneFolders = 0
    m.sectionAllTotalFolders = q.Count()
    m.sectionAllMoveFocus = moveFocusToTitles
    m.titlesState = { group: g.id, name: g.name, isFav: false, isRecent: false, isAll: true, bucketId: g.id, loaded: 0, total: 0, loading: true, mosaicIndex: -1, rawItems: [] }
    m.liveListNodeById = {}
    activeSectionGrid().content = invalid
    if q.Count() = 0
        finishSectionAllFetch()
        return
    end if
    if m.kind = "live"
        m.sectionCaption.text = g.name + "  ·  Carregando canais…"
    else
        m.sectionCaption.text = g.name + "  ·  Carregando séries…"
    end if
    showLoading(true)
    pumpSectionAllQueue()
end sub

sub ingestSectionAllItems(data as object, job as object)
    capLimit = 800
    incoming = arrayOf(data.items)
    for each it in incoming
        if m.sectionAllItems.Count() >= capLimit then exit for
        rawId = text(it.id)
        if rawId = "" then rawId = LCase(text(it.title))
        if rawId <> "" and m.sectionAllSeen[rawId] = invalid
            m.sectionAllSeen[rawId] = true
            m.sectionAllItems.push(it)
        end if
    end for
    if job.isFirstPage = true
        m.sectionAllDoneFolders = m.sectionAllDoneFolders + 1
        if m.page = "section" and m.kind = m.sectionAllKind and m.titlesState <> invalid and m.titlesState.isAll = true and m.titlesState.group = m.sectionAllGroupId
            m.sectionCaption.text = m.sectionAllName + "  ·  Carregando (" + m.sectionAllDoneFolders.ToStr() + "/" + m.sectionAllTotalFolders.ToStr() + ")…"
        end if
    end if
    cnt = incoming.Count()
    if cnt > 0 and data.total <> invalid and m.sectionAllItems.Count() < capLimit
        totalInGrp = Val(text(data.total))
        nextOffset = job.offset + cnt
        if nextOffset < totalInGrp
            m.sectionAllQueue.push({ groupId: job.groupId, offset: nextOffset, isFirstPage: false })
        end if
    end if
end sub

sub pumpSectionAllQueue()
    capLimit = 800
    while m.sectionAllInFlight < 6 and m.sectionAllQueue.Count() > 0 and m.sectionAllItems.Count() < capLimit
        job = m.sectionAllQueue[0]
        m.sectionAllQueue.Delete(0)
        reqPath = "titulos?kind=" + m.sectionAllKind + "&grupo=" + esc(job.groupId)
        if job.offset > 0 then reqPath = reqPath + "&de=" + job.offset.ToStr()
        cached = invalid
        if job.offset = 0 then cached = cacheGetApi("titles|" + reqPath)
        if type(cached) = "roAssociativeArray"
            ingestSectionAllItems(cached, job)
        else
            m.sectionAllReqSeq = m.sectionAllReqSeq + 1
            what = "secall-" + m.sectionAllSession.ToStr() + "-" + m.sectionAllReqSeq.ToStr()
            tagKey = what + ":" + m.seq.ToStr()
            m.sectionAllPending[tagKey] = { session: m.sectionAllSession, groupId: job.groupId, offset: job.offset, isFirstPage: job.isFirstPage, path: reqPath }
            m.sectionAllInFlight = m.sectionAllInFlight + 1
            ask(what, m.server + "api/roku/lista/" + reqPath, { headers: listHeaders(currentList()), timeout: 20 })
        end if
    end while
    if m.sectionAllInFlight = 0 and (m.sectionAllQueue.Count() = 0 or m.sectionAllItems.Count() >= capLimit)
        finishSectionAllFetch()
    end if
end sub

sub onSectionAllAnswer(tag as string, status as integer, data as dynamic)
    if m.sectionAllPending = invalid then return
    job = m.sectionAllPending[tag]
    if job = invalid then return
    m.sectionAllPending.Delete(tag)
    if job.session <> m.sectionAllSession then return
    if m.sectionAllInFlight > 0 then m.sectionAllInFlight = m.sectionAllInFlight - 1
    if status = 200 and type(data) = "roAssociativeArray"
        if job.offset = 0 then cachePutApi("titles|" + job.path, data)
        ingestSectionAllItems(data, job)
    else if job.isFirstPage = true
        m.sectionAllDoneFolders = m.sectionAllDoneFolders + 1
    end if
    pumpSectionAllQueue()
end sub

sub finishSectionAllFetch()
    if m.page <> "section" or m.kind <> m.sectionAllKind or m.titlesState = invalid or m.titlesState.isAll <> true or m.titlesState.group <> m.sectionAllGroupId then return
    if m.sectionAllCache = invalid then m.sectionAllCache = {}
    if m.sectionAllItems.Count() > 0 then m.sectionAllCache[m.sectionAllCacheKey] = m.sectionAllItems
    showLoading(false)
    m.titlesState.rawItems = m.sectionAllItems
    m.titlesState.loaded = m.sectionAllItems.Count()
    m.titlesState.total = m.sectionAllItems.Count()
    m.titlesState.loading = false
    renderTitlesGrid(false)
    m.sectionCaption.text = m.sectionAllName + "  ·  " + counted(m.sectionAllItems.Count(), m.kind)
    if m.sectionAllItems.Count() = 0
        if m.kind = "live" then say("Nenhum canal encontrado.") else say("Nenhuma série encontrada.")
    else
        say("")
        if m.sectionAllMoveFocus and m.zone = "sectionCats" then focusZone(activeSectionGridZone())
    end if
end sub

function addLiveEpgItem(parent as object, it as object, chNumInt as integer) as object
    n = parent.createChild("ContentNode")
    chId = text(it.id)
    n.title = text(it.title)
    n.HDPosterUrl = picture(it.poster)
    epgNowVal = ""
    epgNextVal = ""
    epgStartVal = 0
    epgEndVal = 0
    epgNextStartVal = 0
    epg = epgCacheGet(chId)
    if epg <> invalid and epg.nowTitle <> invalid
        if text(epg.nowTitle) <> ""
            epgNowVal = text(epg.nowTitle)
            epgStartVal = Int(Val(text(epg.nowStartTs)))
            epgEndVal = Int(Val(text(epg.nowEndTs)))
            epgNextVal = text(epg.nextTitle)
            epgNextStartVal = Int(Val(text(epg.nextStartTs)))
        else if text(epg.nextTitle) <> ""
            epgNowVal = text(epg.nextTitle)
            epgStartVal = Int(Val(text(epg.nextStartTs)))
        end if
    end if
    n.addFields({ itemId: chId, kind: "live", ext: text(it.ext), chNum: chNumInt.ToStr(), epgNow: epgNowVal, epgNext: epgNextVal, epgStart: epgStartVal, epgEnd: epgEndVal, epgNextStart: epgNextStartVal, isFav: isFavorite("live", chId) })
    if m.liveListNodeById = invalid then m.liveListNodeById = {}
    if chId <> "" then m.liveListNodeById[chId] = n
    return n
end function

sub applyEpgEntryToNode(node as object, epg as object)
    if node = invalid or epg = invalid then return
    if epg.nowTitle = invalid
        node.epgStart = 0
        node.epgEnd = 0
        node.epgNextStart = 0
        node.epgNow = ""
        node.epgNext = ""
        return
    end if
    if text(epg.nowTitle) <> ""
        node.epgStart = Int(Val(text(epg.nowStartTs)))
        node.epgEnd = Int(Val(text(epg.nowEndTs)))
        node.epgNextStart = Int(Val(text(epg.nextStartTs)))
        node.epgNow = text(epg.nowTitle)
        node.epgNext = text(epg.nextTitle)
    else if text(epg.nextTitle) <> ""
        node.epgStart = Int(Val(text(epg.nextStartTs)))
        node.epgEnd = 0
        node.epgNextStart = 0
        node.epgNow = text(epg.nextTitle)
        node.epgNext = ""
    else
        node.epgStart = 0
        node.epgEnd = 0
        node.epgNextStart = 0
        node.epgNow = ""
        node.epgNext = ""
    end if
end sub

sub updateSectionLiveEpg(sid as string)
    if sid = "" or m.liveListNodeById = invalid then return
    node = m.liveListNodeById[sid]
    if node = invalid then return
    epg = epgCacheGet(sid)
    if epg <> invalid
        applyEpgEntryToNode(node, epg)
    else
        node.epgStart = 0
        node.epgEnd = 0
        node.epgNextStart = 0
        node.epgNow = ""
        node.epgNext = ""
    end if
end sub

sub refreshLiveListFavorites()
    if m.liveList = invalid or m.liveList.content = invalid then return
    for i = 0 to m.liveList.content.getChildCount() - 1
        node = m.liveList.content.getChild(i)
        if node <> invalid and node.hasField("itemId")
            node.isFav = isFavorite("live", text(node.itemId))
        end if
    end for
end sub

sub scheduleSectionEpgFetch()
    if m.sectionEpgTimer = invalid then return
    m.sectionEpgTimer.control = "stop"
    if m.page <> "section" or m.kind <> "live" or not m.liveList.visible then return
    if m.liveList.content = invalid or m.liveList.content.getChildCount() = 0 then return
    if not supportsXtreamApi(currentList()) then return
    m.sectionEpgTimer.control = "start"
end sub

sub onSectionEpgTimerFire()
    if m.page <> "section" or m.kind <> "live" or not m.liveList.visible then return
    if m.liveList.content = invalid or not supportsXtreamApi(currentList()) then return
    totalCnt = m.liveList.content.getChildCount()
    if totalCnt = 0 then return
    focusedIdx = m.liveList.itemFocused
    if focusedIdx < 0 then focusedIdx = 0
    startIdx = focusedIdx - 1
    if startIdx < 0 then startIdx = 0
    endIdx = focusedIdx + 7
    if endIdx >= totalCnt then endIdx = totalCnt - 1
    for i = startIdx to endIdx
        node = m.liveList.content.getChild(i)
        if node <> invalid and node.hasField("itemId")
            sid = text(node.itemId)
            if sid <> ""
                epg = epgCacheGet(sid)
                if epg <> invalid and epg.nowTitle <> invalid
                    applyEpgEntryToNode(node, epg)
                else
                    if text(node.epgNow) = "" then node.epgNow = "__loading__"
                    fetchEpgForChannel(sid)
                end if
            end if
        end if
    end for
end sub

sub refreshSectionFavorites()
    if m.kind = "live" then refreshLivePillCounts()
    if m.page <> "section" or m.titlesState = invalid or m.titlesState.isFav <> true then return
    favRaw = []
    for each f in visibleFavoritesForKind(m.kind)
        favRaw.push({ id: f.id, kind: f.kind, title: f.title, poster: f.img, ext: f.ext, rating: "", year: "" })
    end for
    m.titlesState.rawItems = favRaw
    m.titlesState.loaded = favRaw.Count()
    m.titlesState.total = favRaw.Count()
    renderTitlesGrid(false)
    m.sectionCaption.text = m.titlesState.name + "  ·  " + counted(favRaw.Count(), m.kind)
    if favRaw.Count() = 0 then say("Nenhum favorito aqui ainda.") else say("")
end sub

sub renderTitlesGrid(preserveFocus as boolean)
    s = m.titlesState
    if s = invalid then return
    grid = activeSectionGrid()
    prevFocus = grid.itemFocused
    content = CreateObject("roSGNode", "ContentNode")
    ordered = sortedSectionItems(s.rawItems, m.sectionSort)
    if m.kind = "live"
        m.liveListNodeById = {}
        chNumInt = 0
        for each it in ordered
            chNumInt = chNumInt + 1
            addLiveEpgItem(content, it, chNumInt)
        end for
    else
        for each it in ordered
            addItem(content, it, 0, "poster", false)
        end for
    end if
    if content.getChildCount() = 0
        grid.content = invalid
        return
    end if
    grid.content = content
    if preserveFocus and prevFocus >= 0 and prevFocus < content.getChildCount()
        grid.jumpToItem = prevFocus
    else if not preserveFocus
        grid.jumpToItem = 0
    end if
    if m.kind = "live" then scheduleSectionEpgFetch()
end sub

sub onMosaic()
    node = m.mosaic.content.getChild(m.mosaic.itemSelected)
    if node = invalid then return
    targetIdx = -1
    if m.sectionGroups <> invalid
        for i = 0 to m.sectionGroups.Count() - 1
            if not m.sectionGroups[i].isFav and not m.sectionGroups[i].isAll and m.sectionGroups[i].id = node.groupId
                targetIdx = i
                exit for
            end if
        end for
    end if
    m.mosaic.visible = false
    m.sectionCats.visible = true
    m.liveList.visible = (m.kind = "live")
    m.titles.visible = (m.kind <> "live")
    paintSectionActions()
    if targetIdx >= 0
        m.sectionCatsReady = false
        m.sectionCats.jumpToRowItem = [0, targetIdx]
        m.sectionCatsReady = true
        selectSectionCategory(targetIdx, true)
    end if
end sub

sub fillTitles(data as object, more as boolean)
    s = m.titlesState
    grid = activeSectionGrid()
    if s = invalid or not grid.visible then return
    if s.rawItems = invalid then s.rawItems = []
    incoming = arrayOf(data.items)
    for each it in incoming
        s.rawItems.push(it)
    end for
    count = incoming.Count()
    s.loaded = s.loaded + count
    if more and count = 0
        s.total = s.loaded
    else if data.total <> invalid
        s.total = Val(text(data.total))
    else
        s.total = s.loaded
    end if
    s.loading = false
    m.titlesState = s
    if more and m.sectionSort = "default" and grid.content <> invalid
        if m.kind = "live"
            chNumInt = grid.content.getChildCount()
            for each it in incoming
                chNumInt = chNumInt + 1
                addLiveEpgItem(grid.content, it, chNumInt)
            end for
            scheduleSectionEpgFetch()
        else
            for each it in incoming
                addItem(grid.content, it, 0, "poster", false)
            end for
        end if
    else
        renderTitlesGrid(more)
    end if
    m.sectionCaption.text = s.name + "  ·  " + counted(s.total, m.kind)
    if s.total = 0 then say("Nada nessa categoria.") else say("")
end sub

sub onTitle()
    if m.titles.content = invalid then return
    node = m.titles.content.getChild(m.titles.itemSelected)
    if node <> invalid then openItem(node, m.titles.content)
end sub

sub onLiveEpgSelected()
    if m.liveList.content = invalid then return
    node = m.liveList.content.getChild(m.liveList.itemSelected)
    if node <> invalid then openItem(node, m.liveList.content)
end sub

sub onLiveEpgFocused()
    scheduleSectionEpgFetch()
    s = m.titlesState
    if s = invalid or s.isFav = true or s.isAll = true or s.loading or s.loaded >= s.total then return
    if m.liveList.itemFocused < s.loaded - 12 then return
    s.loading = true
    m.titlesState = s
    askApi("more", "titulos?kind=" + m.kind + "&grupo=" + esc(s.group) + "&de=" + s.loaded.ToStr())
end sub

' The next page of a category when the focus gets near the end of what's loaded.
sub onTitleFocused()
    s = m.titlesState
    if s = invalid or s.isFav = true or s.isAll = true or s.loading or s.loaded >= s.total then return
    if m.titles.itemFocused < s.loaded - 21 then return
    s.loading = true
    m.titlesState = s
    askApi("more", "titulos?kind=" + m.kind + "&grupo=" + esc(s.group) + "&de=" + s.loaded.ToStr())
end sub

sub openSectionMosaic()
    m.catSwitchTimer.control = "stop"
    if m.sectionEpgTimer <> invalid then m.sectionEpgTimer.control = "stop"
    cancelSectionAllFetch()
    m.sectionCats.visible = false
    m.sectionActions.visible = false
    m.titles.visible = false
    m.liveList.visible = false
    m.mosaic.visible = true
    m.sectionTitle.text = sectionName(m.kind)
    m.sectionCaption.text = m.mosaicCaption
    say("")
    showLoading(false)
    if m.titlesState <> invalid and m.titlesState.mosaicIndex <> invalid and m.titlesState.mosaicIndex >= 0
        m.mosaic.jumpToItem = m.titlesState.mosaicIndex
    end if
    focusZone("mosaic")
end sub

sub closeSectionMosaic()
    m.mosaic.visible = false
    m.sectionCats.visible = true
    m.liveList.visible = (m.kind = "live")
    m.titles.visible = (m.kind <> "live")
    paintSectionActions()
    if m.titlesState <> invalid
        m.sectionCaption.text = m.titlesState.name + "  ·  " + counted(m.titlesState.total, m.kind)
    end if
    grid = activeSectionGrid()
    if grid.content <> invalid and grid.content.getChildCount() > 0
        focusZone(activeSectionGridZone())
    else
        focusZone("sectionCats")
    end if
end sub

function sectionKey(key as string) as boolean
    z = m.zone
    grid = activeSectionGrid()
    if z = "vodHubPills"
        if key = "left"
            if m.vodHubPillIndex > 0
                m.vodHubPillIndex = m.vodHubPillIndex - 1
                paintVodHubPills()
            else
                focusZone("rail")
            end if
        else if key = "right"
            if m.vodHubPillIndex < 3
                m.vodHubPillIndex = m.vodHubPillIndex + 1
                paintVodHubPills()
            end if
        else if key = "down"
            if m.vodTop10Group.visible
                focusZone("vodTop10")
            else if m.vodNewGroup.visible
                focusZone("vodNew")
            else if m.vodCatsGroup.visible
                focusZone("vodCats")
            end if
        else if key = "OK"
            if m.vodHubPillIndex = 0
                openVodGrid("__all__", "az")
            else if m.vodHubPillIndex = 1
                if visibleFavoritesForKind(m.kind).Count() > 0
                    openVodGrid("__fav__", "")
                else
                    m.vodViewMode = "grid"
                    m.vodHub.visible = false
                    m.vodHubBody.translation = [0, 0]
                    m.lift = 0
                    m.topFade.visible = false
                    m.sectionTitle.visible = true
                    m.sectionCaption.visible = true
                    m.sectionCaption.text = "Favoritos  ·  " + counted(0, m.kind)
                    m.sectionCats.visible = true
                    m.sectionActions.visible = false
                    m.titles.visible = true
                    m.titles.content = invalid
                    say("Nenhum favorito aqui ainda.")
                    focusZone("sectionCats")
                end if
            else if m.vodHubPillIndex = 2
                openVodGrid(vodHubRecentGroupId(m.kind), "recent")
            else if m.vodCatsGroup.visible
                focusZone("vodCats")
            end if
        end if
        return true
    end if
    if z = "vodTop10"
        if key = "up"
            focusZone("vodHubPills")
            return true
        else if key = "down"
            if m.vodNewGroup.visible
                focusZone("vodNew")
            else if m.vodCatsGroup.visible
                focusZone("vodCats")
            end if
            return true
        else if key = "left"
            focusZone("rail")
            return true
        end if
        return false
    end if
    if z = "vodNew"
        if key = "up"
            if m.vodTop10Group.visible
                focusZone("vodTop10")
            else
                focusZone("vodHubPills")
            end if
            return true
        else if key = "down"
            if m.vodCatsGroup.visible then focusZone("vodCats")
            return true
        else if key = "left"
            focusZone("rail")
            return true
        end if
        return false
    end if
    if z = "vodCats"
        if key = "up"
            if m.vodNewGroup.visible
                focusZone("vodNew")
            else if m.vodTop10Group.visible
                focusZone("vodTop10")
            else
                focusZone("vodHubPills")
            end if
            return true
        else if key = "left"
            focusZone("rail")
            return true
        end if
        return false
    end if
    if z = "sectionActions"
        if key = "left"
            if m.sectionActionIndex > 0
                m.sectionActionIndex = 0
                paintSectionActions()
            else if m.sectionCats.visible
                focusZone("sectionCats")
            else
                focusZone("rail")
            end if
        else if key = "right"
            if m.kind <> "live" and m.sectionActionIndex = 0
                m.sectionActionIndex = 1
                paintSectionActions()
            end if
        else if key = "down"
            if m.sectionCats.visible
                focusZone("sectionCats")
            else if grid.visible and grid.content <> invalid and grid.content.getChildCount() > 0
                focusZone(activeSectionGridZone())
            end if
        else if key = "OK"
            if m.sectionActionIndex = 0
                opts = sectionSortOptions(m.kind)
                curIdx = 0
                for i = 0 to opts.Count() - 1
                    if opts[i].id = m.sectionSort
                        curIdx = i
                        exit for
                    end if
                end for
                m.sectionSort = opts[(curIdx + 1) mod opts.Count()].id
                m.sectionSortManual = true
                paintSectionActions()
                renderTitlesGrid(false)
            else if m.kind <> "live"
                openSectionMosaic()
            end if
        end if
        return true
    end if
    if z = "sectionCats"
        if key = "up"
            if m.sectionActions.visible
                focusZone("sectionActions")
                return true
            end if
        else if key = "down"
            m.catSwitchTimer.control = "stop"
            if grid.content <> invalid and grid.content.getChildCount() > 0 then focusZone(activeSectionGridZone())
            return true
        else if key = "left"
            focusZone("rail")
            return true
        end if
        return false
    end if
    if z = "titles"
        if key = "up"
            focusZone("sectionCats")
            return true
        end if
        if key = "left"
            focusZone("rail")
            return true
        end if
        return false
    end if
    if z = "liveList"
        if key = "up"
            focusZone("sectionCats")
            return true
        end if
        if key = "left"
            focusZone("rail")
            return true
        end if
        if (key = "options" or key = "yellow") and m.liveList.content <> invalid
            focusedCh = m.liveList.itemFocused
            if focusedCh >= 0 and focusedCh < m.liveList.content.getChildCount()
                chNode = m.liveList.content.getChild(focusedCh)
                if chNode <> invalid and chNode.hasField("itemId")
                    nowFav = toggleFavorite({ kind: "live", id: text(chNode.itemId), title: text(chNode.title), ext: firstOf(text(chNode.ext), "m3u8"), img: text(chNode.HDPosterUrl) })
                    chNode.isFav = nowFav
                    refreshLivePillCounts()
                    if m.titlesState <> invalid and m.titlesState.isFav = true
                        refreshSectionFavorites()
                        if m.liveList.content = invalid then focusZone("sectionCats")
                    end if
                end if
            end if
            return true
        end if
        return false
    end if
    if z = "mosaic" and key = "left"
        focusZone("rail")
        return true
    end if
    return false
end function

' ---- Busca ----------------------------------------------------------------------------------------------------------

sub showSearch()
    m.pageId = "search"
    showPage("search")
    paintRail()
    updateQuery()
    if m.searchRawItems = invalid or m.searchRawItems.Count() = 0
        m.resultsTitle.text = "Digite o nome de um filme ou série"
    end if
    paintSearchFilters()
    paintRecentSearches()
    focusZone("keys")
end sub

sub onKey()
    node = m.keys.content.getChild(m.keys.itemSelected)
    if node = invalid then return
    m.queryText = m.queryText + LCase(node.title)
    typed()
end sub

sub keyAction()
    if m.actionIndex = 0
        if m.queryText <> "" and Right(m.queryText, 1) <> " " then m.queryText = m.queryText + " "
    else if m.actionIndex = 1
        if Len(m.queryText) > 0 then m.queryText = Left(m.queryText, Len(m.queryText) - 1)
    else
        m.queryText = ""
        m.typing.control = "stop"
        m.searchRawItems = []
        m.searchFilter = "all"
        m.searchFilterIndex = 0
        m.results.content = invalid
        m.resultsTitle.text = "Digite o nome de um filme ou série"
        updateQuery()
        paintSearchFilters()
        paintRecentSearches()
        return
    end if
    typed()
end sub

sub typed()
    updateQuery()
    m.typing.control = "stop"
    m.typing.control = "start"
end sub

sub updateQuery()
    if m.queryText = ""
        m.query.text = "Buscar filmes e séries"
        m.query.color = "0x9A9AA6FF"
    else
        m.query.text = m.queryText + "_"
        m.query.color = "0xEDEDF0FF"
    end if
end sub

sub rememberSearch(term as string)
    if Len(term) < 2 then return
    if m.recentSearches = invalid then m.recentSearches = []
    lower = LCase(term)
    out = [term]
    for each prev in m.recentSearches
        if LCase(prev) <> lower and out.Count() < 5 then out.push(prev)
    end for
    m.recentSearches = out
end sub

sub paintRecentSearches()
    if m.recentBox = invalid then return
    if m.results.content <> invalid or m.recentSearches = invalid or m.recentSearches.Count() = 0
        m.recentBox.visible = false
        return
    end if
    m.recentBox.visible = true
    clearChildren(m.recentBox)
    if m.recentIndex >= m.recentSearches.Count() then m.recentIndex = 0
    if m.recentIndex < 0 then m.recentIndex = 0
    heading = m.recentBox.createChild("Label")
    heading.font = brandFont(26, "b")
    heading.color = "0x9A9AA6FF"
    heading.text = "Buscas recentes"
    heading.translation = [0, 0]
    for i = 0 to m.recentSearches.Count() - 1
        rowGroup = m.recentBox.createChild("Group")
        rowGroup.translation = [0, 48 + i * 74]
        focused = m.zone = "recent" and i = m.recentIndex
        if focused
            ring = rowGroup.createChild("Poster")
            ring.uri = "pkg:/images/ring_panel.9.png"
            ring.translation = [-7, -7]
            ring.width = 774
            ring.height = 76
        end if
        bg = rowGroup.createChild("Poster")
        bg.uri = "pkg:/images/panel.9.png"
        bg.width = 760
        bg.height = 62
        ic = rowGroup.createChild("Poster")
        ic.uri = "pkg:/images/icon_search.png"
        ic.translation = [22, 19]
        ic.width = 24
        ic.height = 24
        ic.blendColor = "0x9A9AA6FF"
        lbl = rowGroup.createChild("Label")
        lbl.font = brandFont(24, "r")
        if focused then lbl.color = "0xEDEDF0FF" else lbl.color = "0xC8C8D0FF"
        lbl.text = m.recentSearches[i]
        lbl.translation = [64, 0]
        lbl.width = 668
        lbl.height = 62
        lbl.vertAlign = "center"
        lbl.maxLines = 1
    end for
end sub

sub paintSearchFilters()
    if m.searchFilters = invalid then return
    if m.searchRawItems = invalid or m.searchRawItems.Count() = 0
        m.searchFilters.visible = false
        return
    end if
    allCount = m.searchRawItems.Count()
    movieCount = 0
    seriesCount = 0
    liveCount = 0
    for each it in m.searchRawItems
        k = text(it.kind)
        if k = "movie"
            movieCount = movieCount + 1
        else if k = "series"
            seriesCount = seriesCount + 1
        else if k = "live"
            liveCount = liveCount + 1
        end if
    end for
    m.searchFilterSpecs = [
        { id: "all", label: "Todos (" + allCount.ToStr() + ")" },
        { id: "movie", label: "Filmes (" + movieCount.ToStr() + ")" },
        { id: "series", label: "Séries (" + seriesCount.ToStr() + ")" },
        { id: "live", label: "Ao vivo (" + liveCount.ToStr() + ")" }
    ]
    if m.searchFilterIndex >= m.searchFilterSpecs.Count() then m.searchFilterIndex = 0
    m.searchFilters.visible = true
    clearChildren(m.searchFilters)
    x = 0
    for i = 0 to m.searchFilterSpecs.Count() - 1
        sp = m.searchFilterSpecs[i]
        active = (sp.id = m.searchFilter)
        focused = (m.zone = "searchFilters" and i = m.searchFilterIndex)
        g = m.searchFilters.createChild("Group")
        g.translation = [x, 0]
        ring = g.createChild("Poster")
        ring.uri = "pkg:/images/ring_pill_sm.9.png"
        ring.translation = [-7, -7]
        ring.height = 62
        ring.visible = focused
        bg = g.createChild("Poster")
        if active then bg.uri = "pkg:/images/pill_sm.9.png" else bg.uri = "pkg:/images/pill_glass_sm.9.png"
        bg.height = 48
        lbl = g.createChild("Label")
        if active then lbl.font = brandFont(22, "b") else lbl.font = brandFont(22, "r")
        if active then lbl.color = "0x0A0A0FFF" else lbl.color = "0xEDEDF0FF"
        lbl.text = sp.label
        lbl.translation = [22, 0]
        lbl.height = 48
        lbl.vertAlign = "center"
        w = Int(lbl.boundingRect().width + 44)
        if w < 120 then w = 120
        bg.width = w
        lbl.width = w - 44
        ring.width = w + 14
        x = x + w + 14
    end for
end sub

sub applySearchFilter()
    root = CreateObject("roSGNode", "ContentNode")
    n = 0
    if m.searchRawItems <> invalid
        for each it in m.searchRawItems
            k = text(it.kind)
            if m.searchFilter = "all" or k = m.searchFilter
                mode = "poster"
                if k = "live" then mode = "channelPoster"
                addItem(root, it, 0, mode, false)
                n = n + 1
            end if
        end for
    end if
    if n = 0 then m.results.content = invalid else m.results.content = root
    paintSearchFilters()
end sub

sub runSearch()
    q = m.queryText.Trim()
    if Len(q) < 2
        m.searchRawItems = []
        m.searchFilter = "all"
        m.searchFilterIndex = 0
        m.results.content = invalid
        m.resultsTitle.text = "Digite o nome de um filme ou série"
        paintSearchFilters()
        paintRecentSearches()
        return
    end if
    m.seq = m.seq + 1
    cancelApiRetry()
    m.resultsTitle.text = "Buscando…"
    if m.searchFilters <> invalid then m.searchFilters.visible = false
    askApi("search", "busca?q=" + esc(q))
end sub

sub fillResults(data as object)
    raw = arrayOf(data.items)
    m.searchRawItems = raw
    m.searchFilter = "all"
    m.searchFilterIndex = 0
    q = m.queryText.Trim()
    if raw.Count() = 0
        m.results.content = invalid
        m.resultsTitle.text = "Nada encontrado para " + Chr(34) + q + Chr(34)
        paintSearchFilters()
        paintRecentSearches()
    else
        rememberSearch(q)
        m.recentBox.visible = false
        m.resultsTitle.text = "Resultados para " + Chr(34) + q + Chr(34)
        applySearchFilter()
    end if
end sub

sub onResult()
    if m.results.content = invalid then return
    node = m.results.content.getChild(m.results.itemSelected)
    if node <> invalid then openItem(node, m.results.content)
end sub

function searchKey(key as string) as boolean
    z = m.zone
    if z = "keys"
        if key = "down"
            focusZone("keyActions")
        else if key = "right"
            if m.results.content <> invalid
                focusZone("results")
            else if m.searchFilters <> invalid and m.searchFilters.visible
                focusZone("searchFilters")
            else if m.recentBox <> invalid and m.recentBox.visible
                focusZone("recent")
            end if
        else if key = "left"
            focusZone("rail")
        end if
        return true
    end if
    if z = "keyActions"
        if key = "left" and m.actionIndex = 0
            focusZone("rail")
        else if key = "left" or key = "right"
            if key = "right" and m.actionIndex = m.keyButtons.Count() - 1
                if m.results.content <> invalid
                    focusZone("results")
                    return true
                else if m.searchFilters <> invalid and m.searchFilters.visible
                    focusZone("searchFilters")
                    return true
                else if m.recentBox <> invalid and m.recentBox.visible
                    focusZone("recent")
                    return true
                end if
            end if
            m.actionIndex = moveAlong(m.keyButtons, m.actionIndex, key)
            paintButtons(m.keyButtons, m.actionIndex, true)
        else if key = "up"
            focusZone("keys")
        else if key = "OK"
            keyAction()
        end if
        return true
    end if
    if z = "searchFilters"
        if key = "left"
            if m.searchFilterIndex > 0
                m.searchFilterIndex = m.searchFilterIndex - 1
                paintSearchFilters()
            else
                focusZone("keys")
            end if
        else if key = "right" and m.searchFilterSpecs <> invalid and m.searchFilterIndex < m.searchFilterSpecs.Count() - 1
            m.searchFilterIndex = m.searchFilterIndex + 1
            paintSearchFilters()
        else if key = "down" and m.results.content <> invalid
            focusZone("results")
        else if key = "OK" and m.searchFilterSpecs <> invalid and m.searchFilterIndex < m.searchFilterSpecs.Count()
            m.searchFilter = m.searchFilterSpecs[m.searchFilterIndex].id
            applySearchFilter()
        end if
        return true
    end if
    if z = "recent"
        if key = "left"
            focusZone("keys")
        else if key = "up" and m.recentIndex > 0
            m.recentIndex = m.recentIndex - 1
            paintRecentSearches()
        else if key = "down" and m.recentSearches <> invalid and m.recentIndex < m.recentSearches.Count() - 1
            m.recentIndex = m.recentIndex + 1
            paintRecentSearches()
        else if key = "OK" and m.recentSearches <> invalid and m.recentIndex < m.recentSearches.Count()
            m.queryText = m.recentSearches[m.recentIndex]
            updateQuery()
            m.recentBox.visible = false
            focusZone("keys")
            runSearch()
        end if
        return true
    end if
    if z = "results"
        if key = "up" and m.searchFilters <> invalid and m.searchFilters.visible
            focusZone("searchFilters")
        else if key = "left"
            focusZone("keys")
        end if
        return true
    end if
    return false
end function
