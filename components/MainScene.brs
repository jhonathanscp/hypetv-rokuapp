' The screen's logic: which page is on, where the focus is (m.zone), the menu, the remote and the questions to the
' server (JsonTask). The pages live in their own files: Connect.brs (Conecte sua lista, Código de desenvolvedor,
' Suas listas), Home.brs, Section.brs (Filmes/Séries/Ao vivo and Busca), Detail.brs, Player.brs; Store.brs keeps
' the lists and what was watched on the Roku, Ui.brs draws the shared pieces.
'
' Zones: rail (the menu), connectButtons, pad (the developer code), listGrid and listButtons (Suas listas), hero
' and rows (Início), sectionCats and titles (a section), keys, keyActions and results (Busca), detailButtons, seasons and
' episodes (a title's page), video (the player, over it all).

sub init()
    m.server = "https://hypetvbr.com/" ' the site, put in by build.ts
    ids = ["remote", "backdropGroup", "backdrop", "backdropFade", "backdropFadeMove", "pages", "connect", "devcode", "listsPage", "home", "homeBody", "section", "search", "detail", "detailBody", "topBar", "topFade", "clock", "listChip", "listChipBg", "listName", "rail", "menuPanel", "railItems", "loading", "status", "slide", "slideMove", "spin", "clockTimer", "retry", "apiRetryTimer"]
    for each id in ids
        m[id] = m.top.findNode(id)
    end for
    m.top.backgroundColor = "0x0A0A0FFF"
    m.top.backgroundUri = ""
    darkDialogs()
    m.tasks = {}
    m.taskPaths = {}
    m.apiCache = {}
    m.apiCacheOrder = []
    m.seq = 0
    m.stack = []
    m.zone = ""
    m.page = ""
    m.pageId = ""
    m.railIndex = 0
    m.lift = 0
    m.live = false
    m.failedAsk = invalid
    m.apiRetry = invalid
    m.pendingStartPage = ""
    m.clock.font = brandFont(28, "r")
    m.listName.font = brandFont(24, "b")
    m.status.font = brandFont(28, "r")
    loadStore()
    loadAccountSession()
    setupConnect()
    setupHome()
    setupSection()
    setupDetail()
    setupPlayer()
    setupParental()
    setupSettings()
    buildRail()
    m.clockTimer.observeField("fire", "tick")
    m.retry.observeField("fire", "onRetry")
    m.apiRetryTimer.observeField("fire", "onApiRetryFire")
    m.clockTimer.control = "start"
    tick()
    if m.lists.Count() = 0
        showConnect(false)
    else
        openList(true)
    end if
end sub

' The system's dialogs (the keyboard to type a list, "Sair do HypeTv?") in the app's colours.
sub darkDialogs()
    palette = CreateObject("roSGNode", "RSGPalette")
    if palette = invalid then return
    palette.colors = {
        DialogBackgroundColor: "0x14141BFF", DialogItemColor: "0xC8C8D0FF", DialogTextColor: "0xEDEDF0FF",
        DialogFocusColor: "0xEDEDF0FF", DialogFocusItemColor: "0x0A0A0FFF", DialogSecondaryTextColor: "0x9A9AA6FF",
        DialogSecondaryItemColor: "0x9A9AA6FF", DialogInputFieldColor: "0x1C1C25FF", DialogKeyboardColor: "0x1C1C25FF",
        DialogFootprintColor: "0xEDEDF0FF"
    }
    m.top.palette = palette
end sub

' ---- The server ------------------------------------------------------------------------------------------------

' One request off the screen's thread; its answer comes to onAnswer as "<what>:<seq>". opts: method, body,
' headers, timeout.
sub ask(what as string, url as string, opts = invalid as dynamic)
    task = CreateObject("roSGNode", "JsonTask")
    task.tag = what + ":" + m.seq.ToStr()
    task.url = url
    if opts <> invalid
        if opts.method <> invalid then task.method = opts.method
        if opts.body <> invalid then task.body = opts.body
        if opts.headers <> invalid then task.headers = opts.headers
        if opts.timeout <> invalid then task.timeout = opts.timeout
    end if
    task.observeField("done", "onAnswer")
    m.tasks[task.tag] = task
    task.control = "RUN"
end sub

sub cancelApiRetry()
    m.apiRetry = invalid
    if m.apiRetryTimer <> invalid then m.apiRetryTimer.control = "stop"
end sub

sub onApiRetryFire()
    r = m.apiRetry
    m.apiRetry = invalid
    if r = invalid or r.seq <> m.seq then return
    if r.what <> "more" then showLoading(true)
    askApi(r.what, r.path, r.attempt)
end sub

function isCacheableApi(what as string) as boolean
    return what = "section" or what = "titles" or what = "detail"
end function

sub clearApiCache()
    m.apiCache = {}
    m.apiCacheOrder = []
end sub

function cacheGetApi(cacheKey as string) as dynamic
    if m.apiCache = invalid then return invalid
    entry = m.apiCache[cacheKey]
    if entry = invalid then return invalid
    if nowSeconds() - entry.at > 300
        m.apiCache.Delete(cacheKey)
        if m.apiCacheOrder <> invalid
            kept = []
            for each ck in m.apiCacheOrder
                if ck <> cacheKey then kept.push(ck)
            end for
            m.apiCacheOrder = kept
        end if
        return invalid
    end if
    if m.apiCacheOrder <> invalid
        touch = []
        for each ck in m.apiCacheOrder
            if ck <> cacheKey then touch.push(ck)
        end for
        touch.push(cacheKey)
        m.apiCacheOrder = touch
    end if
    return entry.data
end function

sub cachePutApi(cacheKey as string, data as object)
    if m.apiCache = invalid then m.apiCache = {}
    if m.apiCacheOrder = invalid then m.apiCacheOrder = []
    m.apiCache[cacheKey] = { data: data, at: nowSeconds() }
    updated = []
    for each ck in m.apiCacheOrder
        if ck <> cacheKey then updated.push(ck)
    end for
    updated.push(cacheKey)
    while updated.Count() > 12
        oldKey = updated[0]
        updated.Delete(0)
        m.apiCache.Delete(oldKey)
    end while
    m.apiCacheOrder = updated
end sub

' api/roku/lista/<path> with the list in use (server/roku.ts); a failure can be asked again with OK.
sub askApi(what as string, path as string, retryAttempt = 0 as integer)
    if retryAttempt = 0 then cancelApiRetry()
    if retryAttempt = 0 and isCacheableApi(what)
        cached = cacheGetApi(what + "|" + path)
        if cached <> invalid
            m.failedAsk = invalid
            say("")
            showLoading(false)
            if what = "section"
                fillSection(cached)
            else if what = "titles"
                fillTitles(cached, false)
            else if what = "detail"
                fillDetail(cached)
            end if
            return
        end if
    end if
    m.lastAsk = { what: what, path: path, attempt: retryAttempt }
    if m.taskPaths = invalid then m.taskPaths = {}
    m.taskPaths[what + ":" + m.seq.ToStr()] = path
    ask(what, m.server + "api/roku/lista/" + path, { headers: listHeaders(currentList()), timeout: 60 })
end sub

function mscIsConnectWhat(what as string) as boolean
    return what = "code" or what = "poll" or what = "check" or what = "dev"
end function

function mscRetryDelayFor(nextTry as integer) as float
    if nextTry = 2 then return 2.5
    return 1.0
end function

' A transient failure of a catalog read: queue the automatic retry (with its backoff) instead of failing now.
function answerTryScheduleApiRetry(what as string, status as integer) as boolean
    canRetry = (what = "home" or what = "section" or what = "titles" or what = "more" or what = "search" or what = "detail")
    transient = (status = 0 or status >= 500)
    if not canRetry or not transient then return false
    if m.lastAsk = invalid or m.lastAsk.what <> what then return false
    prevTry = 0
    if m.lastAsk.attempt <> invalid then prevTry = m.lastAsk.attempt
    if prevTry >= 2 then return false
    nextTry = prevTry + 1
    m.apiRetry = { what: what, path: m.lastAsk.path, seq: m.seq, attempt: nextTry }
    if what <> "more" then showLoading(true)
    m.apiRetryTimer.control = "stop"
    m.apiRetryTimer.duration = mscRetryDelayFor(nextTry)
    m.apiRetryTimer.control = "start"
    return true
end function

sub answerFillApi(what as string, data as dynamic)
    if what = "home"
        fillHome(data)
    else if what = "section"
        fillSection(data)
    else if what = "titles" or what = "more"
        fillTitles(data, what = "more")
    else if what = "search"
        fillResults(data)
    else if what = "detail"
        fillDetail(data)
    end if
end sub

sub onAnswer(event as object)
    task = event.getRoSGNode()
    tag = task.tag
    m.tasks.Delete(tag)
    reqPath = invalid
    if m.taskPaths <> invalid
        reqPath = m.taskPaths[tag]
        m.taskPaths.Delete(tag)
    end if
    parts = tag.Split(":")
    what = parts[0]
    data = invalid
    if task.result <> invalid then data = task.result.value
    status = task.status
    ' The account's (Account.brs): taken whatever page is on.
    if Left(what, 5) = "acct-"
        onAccountAnswer(what.Split("-")[1], status, data)
        return
    end if
    if Left(what, 4) = "epg-"
        onEpgAnswer(tag, status, data)
        return
    end if
    if Left(what, 6) = "lstat-"
        onListStatusAnswer(tag, status, data)
        return
    end if
    if Left(what, 8) = "nettest-"
        onNetTestAnswer(Mid(what, 9), status, data)
        return
    end if
    if Left(what, 7) = "secall-"
        onSectionAllAnswer(tag, status, data)
        return
    end if
    if Left(what, 8) = "hubfill-"
        onVodHubFillAnswer(tag, status, data)
        return
    end if
    ' An answer to a question asked before the latest move is dropped.
    if Val(parts[1]) <> m.seq then return
    if mscIsConnectWhat(what)
        onConnectAnswer(what, status, data)
        return
    end if
    if what = "report" then return
    showLoading(false)
    if status <> 200 or type(data) <> "roAssociativeArray"
        if answerTryScheduleApiRetry(what, status) then return
        if what = "more" and m.titlesState <> invalid then m.titlesState.loading = false
        failed(status, data)
        return
    end if
    cancelApiRetry()
    m.failedAsk = invalid
    say("")
    if isCacheableApi(what) and reqPath <> invalid
        cachePutApi(what + "|" + reqPath, data)
    end if
    answerFillApi(what, data)
end sub

' What went wrong, in words; OK asks again.
sub failed(status as integer, data as dynamic)
    reason = ""
    if type(data) = "roAssociativeArray" and data.error <> invalid then reason = data.error
    if status = 0
        reason = "Sem conexão com o HypeTv. Confira a internet da Roku."
    else if reason = ""
        reason = "Não deu pra carregar agora."
    end if
    m.failedAsk = m.lastAsk
    say(reason + Chr(10) + "Aperte OK para tentar de novo.")
end sub

sub retryFailed()
    a = m.failedAsk
    m.failedAsk = invalid
    if a = invalid then return
    cancelApiRetry()
    say("")
    if a.what = "more" and m.titlesState <> invalid
        m.titlesState.loading = true
    else
        showLoading(true)
    end if
    askApi(a.what, a.path, 0)
end sub

' ---- Pages and the menu ------------------------------------------------------------------------------------------

' The list in use: its pages from the server, Início first.
sub openList(applyStart = false as boolean)
    updateListChip()
    m.live = false
    m.homeData = invalid
    clearApiCache()
    clearEpgCache()
    clearSectionAllCache()
    clearVodHubCache()
    m.lastLiveMeta = invalid
    m.lastSectionGroup = {}
    m.searchRawItems = []
    m.prevLiveItem = invalid
    m.lastLiveItem = invalid
    m.prevLiveZapList = invalid
    m.lastLiveZapList = invalid
    m.stack = []
    m.recentSearches = []
    m.recentLive = []
    m.pendingStartPage = ""
    if applyStart and m.prefs <> invalid
        sp = text(m.prefs.startPage)
        if sp <> "" and sp <> "home" then m.pendingStartPage = sp
    end if
    buildRail()
    showHome()
    focusZone("hero")
    ' Signed in: Continuar assistindo of this list as the account has it (Account.brs).
    syncDown()
end sub

sub showPage(name as string)
    m.page = name
    if name <> "home" then m.pendingStartPage = ""
    m.connect.visible = name = "connect"
    m.devcode.visible = name = "devcode"
    m.listsPage.visible = name = "lists"
    m.parentalPage.visible = name = "parental"
    m.settingsPage.visible = name = "settings"
    m.home.visible = name = "home"
    m.section.visible = name = "section"
    m.search.visible = name = "search"
    m.detail.visible = name = "detail"
    full = name = "connect" or name = "devcode"
    m.topBar.visible = not full
    m.rail.visible = not full
    m.backdropGroup.visible = name = "home" or name = "detail"
    if name = "detail" then fadeBackdropTo(1.0, true)
    m.homeBody.translation = [0, 0]
    m.detailBody.translation = [0, 0]
    if m.vodHubBody <> invalid then m.vodHubBody.translation = [0, 0]
    m.lift = 0
    m.topFade.visible = false
    m.seq = m.seq + 1
    cancelApiRetry()
    cancelSectionAllFetch()
    cancelVodHubFill()
    if m.catSwitchTimer <> invalid then m.catSwitchTimer.control = "stop"
    if m.sectionEpgTimer <> invalid then m.sectionEpgTimer.control = "stop"
    if name <> "detail" then stopPrebuffer()
    m.failedAsk = invalid
    say("")
    showLoading(false)
    paintDim()
end sub

sub buildRail()
    m.railItems.removeChildrenIndex(m.railItems.getChildCount(), 0)
    m.railList = [
        { id: "refresh", label: "Atualizar catálogo", icon: "restart" },
        { id: "home", label: "Início", icon: "home" },
        { id: "search", label: "Busca", icon: "search" },
        { id: "movie", label: "Filmes", icon: "movie" },
        { id: "series", label: "Séries", icon: "series" }
    ]
    if m.live = true then m.railList.push({ id: "live", label: "Ao vivo", icon: "live" })
    m.railList.push({ id: "settings", label: "Configurações", icon: "settings" })
    m.railList.push({ id: "lists", label: "Suas listas", icon: "list" })
    for i = 0 to m.railList.Count() - 1
        item = m.railList[i]
        y = 148 + i * 94
        if item.id = "lists" then y = 928
        if item.id = "settings" then y = 834
        g = m.railItems.createChild("Group")
        g.translation = [0, y]
        pill = g.createChild("Poster")
        pill.uri = "pkg:/images/pill.9.png"
        pill.translation = [20, 0]
        pill.height = 80
        pill.visible = false
        dot = g.createChild("Poster")
        dot.uri = "pkg:/images/dot.png"
        dot.translation = [6, 36]
        dot.width = 8
        dot.height = 8
        icon = g.createChild("Poster")
        icon.uri = "pkg:/images/icon_" + item.icon + ".png"
        icon.translation = [43, 23]
        icon.width = 34
        icon.height = 34
        label = g.createChild("Label")
        label.text = item.label
        label.translation = [102, 0]
        label.height = 80
        label.vertAlign = "center"
        label.font = brandFont(30, "b")
        item.pill = pill
        item.dot = dot
        item.iconNode = icon
        item.labelNode = label
    end for
    if m.railIndex >= m.railList.Count() then m.railIndex = 0
    paintRail()
end sub

sub paintRail()
    open = m.zone = "rail"
    m.menuPanel.visible = open
    for i = 0 to m.railList.Count() - 1
        item = m.railList[i]
        current = item.id = m.pageId
        focused = open and i = m.railIndex
        item.pill.visible = focused
        if open then item.pill.width = 340 else item.pill.width = 80
        item.labelNode.visible = open
        item.dot.visible = current
        if focused
            color = "0x0A0A0FFF"
        else if current
            color = "0xEDEDF0FF"
        else
            color = "0x8F8F9AFF"
        end if
        item.iconNode.blendColor = color
        item.labelNode.color = color
    end for
    paintDim()
end sub

' The page dims behind the open menu, and its picture while rows are slid up under the top bar.
sub paintDim()
    level = 1.0
    if m.zone = "rail" then level = 0.38
    m.pages.opacity = level
    m.topBar.opacity = level
    paintBackdrop()
end sub

' Início's picture belongs to the hero alone: it fades out under the rows; Detail keeps its title's picture.
sub paintBackdrop()
    if m.backdropGroup = invalid then return
    target = 1.0
    if m.page = "home" and m.zone <> "hero" then target = 0.0
    if m.zone = "rail" then target = target * 0.38
    fadeBackdropTo(target)
end sub

' Smoothly moves backdropGroup.opacity; `instant` jumps (page entry) instead of animating.
sub fadeBackdropTo(target as float, instant = false as boolean)
    if m.backdropGroup = invalid then return
    if m.backdropFade = invalid
        m.backdropGroup.opacity = target
        return
    end if
    if instant
        m.backdropFade.control = "stop"
        m.backdropGroup.opacity = target
        m.backdropFadeMove.keyValue = [target, target]
        return
    end if
    cur = m.backdropGroup.opacity
    m.backdropFade.control = "stop"
    if cur = target
        m.backdropGroup.opacity = target
        return
    end if
    m.backdropFadeMove.keyValue = [cur, target]
    m.backdropFade.control = "start"
end sub

function railIndexOf(id as string) as integer
    for i = 0 to m.railList.Count() - 1
        if m.railList[i].id = id then return i
    end for
    return 0
end function

sub refreshCatalog()
    m.homeData = invalid
    clearApiCache()
    clearEpgCache()
    clearSectionAllCache()
    clearVodHubCache()
    m.listStatusCache = {}
    say("Atualizando catálogo...")
    if m.page = "section"
        showSection(m.kind)
    else if m.page = "detail" and m.detailData <> invalid
        m.seq = m.seq + 1
        cancelApiRetry()
        showLoading(true)
        focusZone("detailButtons")
        askApi("detail", "titulo?kind=" + text(m.detailData.kind) + "&id=" + esc(text(m.detailData.id)))
    else if m.page = "search" and Len(m.queryText.Trim()) >= 2
        runSearch()
        focusZone("keys")
    else
        showHome()
        enterContent()
    end if
end sub

sub openRailItem()
    m.pendingStartPage = ""
    id = m.railList[m.railIndex].id
    if id = "refresh"
        refreshCatalog()
        return
    end if
    m.stack = []
    if id = "home"
        showHome()
        enterContent()
    else if id = "search"
        showSearch()
    else if id = "lists"
        showLists()
    else if id = "settings"
        if pinLockActive()
            requestPinGate("settings", m.page, "rail")
            return
        end if
        showSettings()
    else if id = "parental"
        showParental()
    else
        showSection(id)
    end if
end sub

' The list's name in the top bar, the pill sized to it, the clock beside it.
sub updateListChip()
    l = currentList()
    name = "HypeTv"
    if l <> invalid then name = l.nome
    m.listName.text = name
    w = m.listName.boundingRect().width
    if w > 360
        w = 360
        m.listName.width = 360
    else
        m.listName.width = 0
    end if
    chip = Int(62 + w + 28)
    m.listChipBg.width = chip
    m.listChip.translation = [1824 - chip, 58]
    m.clock.translation = [1824 - chip - 28 - 200, 56]
end sub

' ---- The focus and the remote ----------------------------------------------------------------------------------

' Moves the focus to a zone: lists and grids take it themselves; for the menu and buttons, drawn here, the remote
' goes to `remote`. Not to the scene: a Roku leaves the focus on a list when the node asking for it is above the list,
' and the list went on moving under the open menu (Início's rows, with ▲▼ on the menu).
sub focusZone(zone as string)
    m.zone = zone
    node = invalid
    if zone = "rows" then node = m.rows
    if zone = "titles" then node = m.titles
    if zone = "liveList" then node = m.liveList
    if zone = "sectionCats" then node = m.sectionCats
    if zone = "vodTop10" then node = m.vodTop10Row
    if zone = "vodNew" then node = m.vodNewRow
    if zone = "vodCats" then node = m.vodCatsGrid
    if zone = "keys" then node = m.keys
    if zone = "results" then node = m.results
    if zone = "seasons" then node = m.seasons
    if zone = "episodes" then node = m.episodes
    if zone = "pad" then node = m.pad
    if zone = "listGrid" then node = m.listGrid
    if zone = "pinPad" then node = m.pinPad
    if node <> invalid
        node.setFocus(true)
    else
        m.remote.setFocus(true)
    end if
    if zone = "rail" then m.railIndex = railIndexOf(m.pageId)
    paintRail()
    paintButtons(m.heroButtonsList, m.heroIndex, zone = "hero")
    paintButtons(m.detailButtonsList, m.detailIndex, zone = "detailButtons")
    paintButtons(m.parentalButtonsList, m.parentalIndex, zone = "parentalButtons")
    paintButtons(m.keyButtons, m.actionIndex, zone = "keyActions")
    paintButtons(m.connectButtonsList, m.connectIndex, zone = "connectButtons")
    paintButtons(m.listButtonsList, m.listButtonIndex, zone = "listButtons")
    if m.page = "settings" then paintSettings()
    if m.page = "section" and m.vodHub <> invalid and m.vodHub.visible then paintVodHubPills()
    if m.page = "search"
        paintSearchFilters()
        paintRecentSearches()
    end if
    ' Início's rows and a show's episodes slide up under the top bar; the title comes back with the focus.
    if m.page = "home"
        if zone = "rows" then lift(m.homeBody, m.rowsLift) else lift(m.homeBody, 0)
    else if m.page = "detail"
        if zone = "seasons" or zone = "episodes" then lift(m.detailBody, m.seasonsLift) else lift(m.detailBody, 0)
    else if m.page = "section" and m.vodHub <> invalid and m.vodHub.visible
        if zone = "vodTop10"
            lift(m.vodHubBody, m.vodTop10Lift)
        else if zone = "vodNew"
            lift(m.vodHubBody, m.vodNewLift)
        else if zone = "vodCats"
            lift(m.vodHubBody, m.vodCatsLift)
        else
            lift(m.vodHubBody, 0)
        end if
    end if
    paintBackdrop()
end sub

sub lift(body as object, by as dynamic)
    if by = invalid then by = 0
    if by = m.lift then return
    m.slide.control = "stop"
    m.slideMove.fieldToInterp = body.id + ".translation"
    m.slideMove.keyValue = [[0, -m.lift], [0, -by]]
    m.lift = by
    m.topFade.visible = by > 0
    m.slide.control = "start"
    paintBackdrop()
end sub

' Into the page on screen, from the menu (Right or OK on the page's own item).
sub enterContent()
    p = m.page
    if p = "home"
        if m.heroButtonsList <> invalid and m.heroButtonsList.Count() > 0
            focusZone("hero")
        else if m.rows.content <> invalid
            focusZone("rows")
        else
            focusZone("hero")
        end if
    else if p = "section"
        if m.vodHub <> invalid and m.vodHub.visible
            focusZone("vodHubPills")
        else if m.liveList.visible and m.liveList.content <> invalid and m.liveList.content.getChildCount() > 0
            focusZone("liveList")
        else if m.titles.visible and m.titles.content <> invalid and m.titles.content.getChildCount() > 0
            focusZone("titles")
        else if m.sectionCats.visible
            focusZone("sectionCats")
        else
            focusZone("rail")
        end if
    else if p = "search"
        focusZone("keys")
    else if p = "detail"
        focusZone("detailButtons")
    else if p = "lists"
        focusZone("listGrid")
    else if p = "settings"
        focusZone("settings")
    else if p = "parental"
        focusZone("parentalButtons")
    end if
end sub

function onKeyEvent(key as string, press as boolean) as boolean
    if not press then return false
    if m.zone = "video" then return playerKey(key)
    if key = "back" then return goBack()
    if m.zone = "rail" then return railKey(key)
    if key = "OK" and m.failedAsk <> invalid
        retryFailed()
        return true
    end if
    p = m.page
    if p = "connect" then return connectKey(key)
    if p = "devcode" then return devKey(key)
    if p = "lists" then return listsKey(key)
    if p = "settings" then return settingsKey(key)
    if p = "parental" then return parentalKey(key)
    if p = "home" then return homeKey(key)
    if p = "section" then return sectionKey(key)
    if p = "search" then return searchKey(key)
    if p = "detail" then return detailKey(key)
    return false
end function

function railKey(key as string) as boolean
    if key = "up" and m.railIndex > 0
        m.railIndex = m.railIndex - 1
    else if key = "down" and m.railIndex < m.railList.Count() - 1
        m.railIndex = m.railIndex + 1
    else if key = "OK"
        if m.railList[m.railIndex].id = "refresh"
            refreshCatalog()
        else if m.railList[m.railIndex].id = m.pageId and m.pageId <> "lists" and m.pageId <> "settings"
            enterContent()
        else
            openRailItem()
        end if
        return true
    else if key = "right"
        enterContent()
        return true
    end if
    paintRail()
    return true
end function

' Back: the player, a title's page, a category, then the menu; from the menu, Início; from Início's menu, leave.
function goBack() as boolean
    p = m.page
    if p = "connect"
        if m.connectBack
            stopConnect()
            openList()
            return true
        end if
        return false
    end if
    if p = "devcode"
        showConnect(m.connectBack)
        return true
    end if
    if p = "parental" and m.pinStep <> ""
        leavePin()
        return true
    end if
    if p = "parental" and m.parentalFromSettings = true
        m.parentalFromSettings = false
        showSettings()
        return true
    end if
    if p = "detail" and m.stack.Count() > 0
        was = m.stack.Pop()
        m.pageId = was.pageId
        restorePage(was)
        return true
    end if
    if p = "section" and isVodKind(m.kind) and m.vodViewMode = "grid" and m.zone <> "rail"
        showVodHub()
        return true
    end if
    if m.zone <> "rail"
        focusZone("rail")
        return true
    end if
    if m.pageId <> "home"
        m.stack = []
        showHome()
        focusZone("rail")
        return true
    end if
    confirm("Sair do HypeTv?", "", ["Sair", "Ficar"], "onExitChosen")
    return true
end function

sub onExitChosen()
    choice = m.top.dialog.buttonSelected
    m.top.dialog.close = true
    if choice = 0 then m.top.exitApp = true else focusZone("rail")
end sub

' Back to a page as it was left (its content is still there).
sub restorePage(was as object)
    page = was.page
    m.page = page
    m.home.visible = page = "home"
    m.section.visible = page = "section"
    m.search.visible = page = "search"
    m.detail.visible = page = "detail"
    m.listsPage.visible = page = "lists"
    m.parentalPage.visible = page = "parental"
    m.settingsPage.visible = page = "settings"
    m.backdropGroup.visible = page = "home" or page = "detail"
    if page = "detail" then fadeBackdropTo(1.0, true)
    m.homeBody.translation = [0, 0]
    m.detailBody.translation = [0, 0]
    if m.vodHubBody <> invalid then m.vodHubBody.translation = [0, 0]
    m.lift = 0
    m.topFade.visible = false
    m.seq = m.seq + 1
    cancelApiRetry()
    cancelSectionAllFetch()
    cancelVodHubFill()
    if m.catSwitchTimer <> invalid then m.catSwitchTimer.control = "stop"
    if m.sectionEpgTimer <> invalid then m.sectionEpgTimer.control = "stop"
    if page <> "detail" then stopPrebuffer()
    say("")
    showLoading(false)
    if page = "home" and m.homeData <> invalid
        showHero(m.homeData.hero)
        refreshContinue()
    end if
    if page = "section" and m.vodHub <> invalid and m.vodHub.visible
        paintVodHubPills()
    end if
    if page = "section" and m.titlesState <> invalid and m.titlesState.isFav = true
        refreshSectionFavorites()
        if was.zone = "titles" and m.titles.content = invalid then was.zone = "sectionCats"
        if was.zone = "liveList" and m.liveList.content = invalid then was.zone = "sectionCats"
    end if
    if page = "detail" and was.data <> invalid then fillDetail(was.data)
    focusZone(was.zone)
end sub

' ---- Little things -----------------------------------------------------------------------------------------------

sub say(message as string)
    m.status.text = message
    m.status.visible = message <> ""
end sub

sub showLoading(on as boolean)
    m.loading.visible = on
    if on
        m.spin.control = "start"
    else if not m.buffering.visible
        m.spin.control = "stop"
    end if
end sub

sub onRetry()
    if m.page = "connect" then connectRetry()
end sub

sub tick()
    clockNow = CreateObject("roDateTime")
    clockNow.ToLocalTime()
    m.clock.text = Right("0" + clockNow.GetHours().ToStr(), 2) + ":" + Right("0" + clockNow.GetMinutes().ToStr(), 2)
    if m.playerClock <> invalid then m.playerClock.text = m.clock.text
    if m.pauseDimClock <> invalid then m.pauseDimClock.text = m.clock.text
end sub
