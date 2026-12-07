' Filmes, Séries and Ao vivo (prints/roku-5-filmes-menu.png): the categories (api/roku/lista/secao) as panels with
' three of their newest posters fanned; one opened, its titles newest first, a page at a time (titulos). And Busca:
' a keyboard on the left, the results (busca) on the right as you type.

sub setupSection()
    for each id in ["sectionTitle", "sectionCaption", "mosaic", "titles", "query", "keys", "keyActions", "resultsTitle", "results"]
        m[id] = m.top.findNode(id)
    end for
    m.sectionTitle.font = brandFont(64, "b")
    m.sectionCaption.font = brandFont(26, "r")
    m.mosaic.observeField("itemSelected", "onMosaic")
    m.titles.observeField("itemSelected", "onTitle")
    m.titles.observeField("itemFocused", "onTitleFocused")
    m.titlesState = invalid
    m.mosaicCaption = ""

    m.query.font = brandFont(30, "r")
    m.resultsTitle.font = brandFont(32, "b")
    m.results.observeField("itemSelected", "onResult")
    keys = CreateObject("roSGNode", "ContentNode")
    letters = "ABCDEFGHIJKLMNOPQRSTUVWXYZ1234567890"
    for i = 1 to Len(letters)
        k = keys.createChild("ContentNode")
        k.title = Mid(letters, i, 1)
        k.addFields({ size: 34 })
    end for
    m.keys.content = keys
    m.keys.observeField("itemSelected", "onKey")
    m.keyButtons = makeButtons(m.keyActions, [{ label: "Espaço", icon: "" }, { label: "Apagar", icon: "erase" }])
    m.actionIndex = 0
    m.queryText = ""
    m.typing = m.top.findNode("typing")
    m.typing.observeField("fire", "runSearch")
end sub

' ---- A section -------------------------------------------------------------------------------------------------

sub showSection(kind as string)
    m.pageId = kind
    m.kind = kind
    showPage("section")
    paintRail()
    m.sectionTitle.text = sectionName(kind)
    m.sectionCaption.text = ""
    m.mosaic.visible = true
    m.titles.visible = false
    m.mosaic.content = invalid
    m.titlesState = invalid
    showLoading(true)
    askApi("section", "secao?kind=" + kind)
    focusZone("mosaic")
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
    root = CreateObject("roSGNode", "ContentNode")
    total = 0
    n = 0
    for each g in arrayOf(data.groups)
        node = root.createChild("ContentNode")
        node.title = text(g.name)
        node.ShortDescriptionLine1 = counted(g.count, m.kind)
        posters = []
        for each p in arrayOf(g.posters)
            if posters.Count() < 3 then posters.push(picture(p))
        end for
        node.addFields({ groupId: text(g.id), posters: posters })
        total = total + Val(text(g.count))
        n = n + 1
    end for
    if n = 0
        say("Essa lista não tem nada aqui.")
        return
    end if
    word = " categorias"
    if m.kind = "live" then word = " pastas"
    m.mosaicCaption = n.ToStr() + word + "  ·  " + counted(total, m.kind)
    m.sectionCaption.text = m.mosaicCaption
    m.mosaic.content = root
    if m.zone = "mosaic" then focusZone("mosaic")
end sub

sub onMosaic()
    node = m.mosaic.content.getChild(m.mosaic.itemSelected)
    if node <> invalid then openGroup(node)
end sub

' A category: its titles, newest first, a page at a time; channels as wide cards with their logos.
sub openGroup(node as object)
    m.titlesState = { group: node.groupId, name: node.title, loaded: 0, total: 0, loading: true, mosaicIndex: m.mosaic.itemFocused }
    m.sectionTitle.text = node.title
    m.sectionCaption.text = ""
    m.mosaic.visible = false
    m.titles.visible = true
    if m.kind = "live"
        m.titles.itemSize = [384, 294]
        m.titles.numColumns = 4
    else
        m.titles.itemSize = [212, 396]
        m.titles.numColumns = 7
    end if
    m.titles.content = CreateObject("roSGNode", "ContentNode")
    m.seq = m.seq + 1
    showLoading(true)
    askApi("titles", "titulos?kind=" + m.kind + "&grupo=" + esc(node.groupId))
    focusZone("titles")
end sub

sub fillTitles(data as object, more as boolean)
    s = m.titlesState
    if s = invalid then return
    content = m.titles.content
    if not more or content = invalid
        content = CreateObject("roSGNode", "ContentNode")
        s.loaded = 0
    end if
    mode = "poster"
    if m.kind = "live" then mode = "channel"
    count = 0
    for each it in arrayOf(data.items)
        addItem(content, it, 0, mode, false)
        count = count + 1
    end for
    s.loaded = s.loaded + count
    if data.total <> invalid then s.total = Val(text(data.total))
    s.loading = false
    m.titlesState = s
    if not more then m.titles.content = content
    m.sectionCaption.text = counted(s.total, m.kind)
    if s.total = 0 then say("Nada nessa categoria.")
end sub

sub onTitle()
    node = m.titles.content.getChild(m.titles.itemSelected)
    if node <> invalid then openItem(node, m.titles.content)
end sub

' The next page of a category when the focus gets near the end of what's loaded.
sub onTitleFocused()
    s = m.titlesState
    if s = invalid or s.loading or s.loaded >= s.total then return
    if m.titles.itemFocused < s.loaded - 21 then return
    s.loading = true
    m.titlesState = s
    m.lastAsk = invalid
    ask("more", m.server + "api/roku/lista/titulos?kind=" + m.kind + "&grupo=" + esc(s.group) + "&de=" + s.loaded.ToStr(), { headers: listHeaders(currentList()), timeout: 60 })
end sub

sub backToMosaic()
    m.titles.visible = false
    m.mosaic.visible = true
    m.sectionTitle.text = sectionName(m.kind)
    m.sectionCaption.text = m.mosaicCaption
    m.seq = m.seq + 1
    say("")
    showLoading(false)
    if m.titlesState <> invalid and m.titlesState.mosaicIndex <> invalid then m.mosaic.jumpToItem = m.titlesState.mosaicIndex
    focusZone("mosaic")
end sub

function sectionKey(key as string) as boolean
    if key = "left" and (m.zone = "mosaic" or m.zone = "titles")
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
    if m.results.content = invalid then m.resultsTitle.text = "Digite o nome de um filme ou série"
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
    else if Len(m.queryText) > 0
        m.queryText = Left(m.queryText, Len(m.queryText) - 1)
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

sub runSearch()
    q = m.queryText.Trim()
    if Len(q) < 2
        m.results.content = invalid
        m.resultsTitle.text = "Digite o nome de um filme ou série"
        return
    end if
    m.seq = m.seq + 1
    m.resultsTitle.text = "Buscando…"
    askApi("search", "busca?q=" + esc(q))
end sub

sub fillResults(data as object)
    root = CreateObject("roSGNode", "ContentNode")
    n = 0
    for each it in arrayOf(data.items)
        mode = "poster"
        if text(it.kind) = "live" then mode = "channel"
        addItem(root, it, 0, mode, false)
        n = n + 1
    end for
    q = m.queryText.Trim()
    if n = 0
        m.results.content = invalid
        m.resultsTitle.text = "Nada encontrado para " + Chr(34) + q + Chr(34)
    else
        m.results.content = root
        m.resultsTitle.text = "Resultados para " + Chr(34) + q + Chr(34)
    end if
end sub

sub onResult()
    node = m.results.content.getChild(m.results.itemSelected)
    if node <> invalid then openItem(node, invalid)
end sub

function searchKey(key as string) as boolean
    z = m.zone
    if z = "keys"
        if key = "down"
            focusZone("keyActions")
        else if key = "right" and m.results.content <> invalid
            focusZone("results")
        else if key = "left"
            focusZone("rail")
        end if
        return true
    end if
    if z = "keyActions"
        if key = "left" and m.actionIndex = 0
            focusZone("rail")
        else if key = "left" or key = "right"
            if key = "right" and m.actionIndex = m.keyButtons.Count() - 1 and m.results.content <> invalid
                focusZone("results")
                return true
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
    if z = "results"
        if key = "left" then focusZone("keys")
        return true
    end if
    return false
end function
