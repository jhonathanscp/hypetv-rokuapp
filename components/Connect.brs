' Getting a list onto the Roku, and the lists it keeps:
' - Conecte sua lista (prints/roku-1-conectar.png): a code and its QR (api/roku/codigo, server/rokulink.ts); the phone
'   sends a list on hypetvbr.com/r while the Roku waits on the code. Or the list typed here (the system's keyboard,
'   which the Roku app on a phone and voice can type into).
' - Código de desenvolvedor (prints/roku-1b-codigo-dev.png): the site's code (api/dev), the server's lists for tests.
' - Suas listas: the one in use, another, a new one, * removes.
' Every list is checked (api/roku/lista/conferir) before it's kept.

sub setupConnect()
    for each id in ["connectTitle", "connectLead", "connectSteps", "connectButtons", "connectNote", "qr", "qrWait", "code", "codeHint", "devTitle", "devLead", "devDots", "devCaret", "devNote", "pad", "listsTitle", "listsCaption", "listGrid", "listButtons", "listsNote"]
        m[id] = m.top.findNode(id)
    end for
    accentTitle(m.connectTitle, "Conecte sua", "lista", 96, false)
    m.connectLead.font = brandFont(30, "r")
    m.connectLead.text = "Mande a sua lista Xtream do celular para esta Roku. Ela fica guardada aqui, e você não digita nada na TV."
    y = 0
    steps = ["Aponte a câmera do celular para o código", "Escolha uma das suas listas, ou digite o servidor, o usuário e a senha", "Toque em Mandar para a Roku"]
    for i = 0 to steps.Count() - 1
        circle = m.connectSteps.createChild("Poster")
        circle.uri = "pkg:/images/step.png"
        circle.width = 52
        circle.height = 52
        circle.translation = [0, y]
        n = m.connectSteps.createChild("Label")
        n.font = brandFont(24, "mono")
        n.text = (i + 1).ToStr()
        n.color = "0xEDEDF0FF"
        n.translation = [0, y]
        n.width = 52
        n.height = 52
        n.horizAlign = "center"
        n.vertAlign = "center"
        l = m.connectSteps.createChild("Label")
        l.font = brandFont(28, "r")
        l.color = "0xEDEDF0FF"
        l.wrap = true
        l.maxLines = 2
        l.lineSpacing = 2
        l.width = 840
        l.text = steps[i]
        l.translation = [76, y + 8]
        y = y + heightOf(l, 36) + 40
    end for
    m.connectButtonsList = makeButtons(m.connectButtons, [{ label: "Digitar na TV", icon: "keyboard" }, { label: "Código dev", icon: "code" }, { label: "Entrar na conta", icon: "user" }])
    ' The column ends before the QR card (x 1192): a button that would run under it goes to a second row, and the
    ' note under them with it (a Roku whose fonts draw wider than the simulator's).
    x = 0
    y = 0
    for each b in m.connectButtonsList
        if x > 0 and x + b.width > 990
            x = 0
            y = y + 100
        end if
        b.group.translation = [x, y]
        x = x + b.width + 22
    end for
    m.connectNote.translation = [168, 972 + y]
    m.connectIndex = 0
    m.connectNote.font = brandFont(26, "r")
    m.qrWait.font = brandFont(24, "r")
    m.code.font = brandFont(72, "mono")
    m.codeHint.font = brandFont(26, "r")
    m.codeHint.text = "Sem câmera? Entre em " + siteHost() + "/r" + Chr(10) + "e digite este código"

    accentTitle(m.devTitle, "Código de", "desenvolvedor", 96, true)
    m.devLead.font = brandFont(30, "r")
    m.devDots.font = brandFont(34, "r")
    m.devNote.font = brandFont(24, "r")
    pad = CreateObject("roSGNode", "ContentNode")
    for each k in ["1", "2", "3", "4", "5", "6", "7", "8", "9", "apagar", "0", "ok"]
        c = pad.createChild("ContentNode")
        if k = "apagar"
            c.title = "Apagar"
            c.addFields({ key: k, icon: "erase" })
        else if k = "ok"
            c.title = "Entrar"
            c.addFields({ key: k, icon: "check", white: true })
        else
            c.title = k
            c.addFields({ key: k })
        end if
    end for
    m.pad.content = pad
    m.pad.observeField("itemSelected", "onPadKey")
    m.devTyped = ""

    m.listsTitle.font = brandFont(64, "b")
    m.listsCaption.font = brandFont(26, "r")
    m.listsNote.font = brandFont(24, "r")
    m.listGrid.observeField("itemSelected", "onListChosen")
    m.listButtonsList = []
    m.listButtonIndex = 0
    m.listsNoteBad = false
    m.codeValue = ""
    m.listStatusCache = {}
    m.listStatusPending = {}
    m.listStatusSeq = 0
    m.removeIndex = 0
end sub

' "hypetvbr.com", from the site's address.
function siteHost() as string
    return hostOf(m.server)
end function

function hostOf(server as string) as string
    s = server
    at = Instr(1, s, "://")
    if at > 0 then s = Mid(s, at + 3)
    slash = Instr(1, s, "/")
    if slash > 0 then s = Left(s, slash - 1)
    return s
end function

' ---- Conecte sua lista ---------------------------------------------------------------------------------------------

' `canGoBack`: Back returns to the list in use (there is one); on the first run Back leaves the app.
sub showConnect(canGoBack as boolean)
    m.connectBack = canGoBack
    m.pageId = ""
    showPage("connect")
    m.qr.uri = ""
    m.qrWait.visible = true
    m.qrWait.text = "Gerando o código…"
    m.code.text = ""
    m.connectNote.text = ""
    m.connectNote.color = "0x9A9AA6FF"
    m.connectIndex = 0
    focusZone("connectButtons")
    newCode()
end sub

sub newCode()
    m.codeValue = ""
    ask("code", m.server + "api/roku/codigo", { method: "POST", body: "{}", timeout: 20 })
end sub

' The Roku waits on its code (the server holds the question 25 s): the lists, "not yet" (204) or "gone" (404).
sub pollCode()
    ask("poll", m.server + "api/roku/codigo/" + m.codeValue, { timeout: 40 })
end sub

sub stopConnect()
    m.codeValue = ""
    m.retry.control = "stop"
end sub

sub connectRetry()
    if m.codeValue = "" then newCode() else pollCode()
end sub

sub onConnectAnswer(what as string, status as integer, data as dynamic)
    if what = "check"
        onChecked(status, data)
        return
    end if
    if what = "dev"
        onDevAnswer(status, data)
        return
    end if
    if m.page <> "connect" then return
    if what = "code"
        if status = 200 and type(data) = "roAssociativeArray" and text(data.codigo) <> ""
            m.codeValue = text(data.codigo)
            m.code.text = Left(m.codeValue, 3) + " " + Mid(m.codeValue, 4)
            m.qr.uri = m.server + "api/roku/qr.png?c=" + m.codeValue
            m.qrWait.visible = false
            pollCode()
        else
            m.qrWait.text = "Sem conexão com o HypeTv." + Chr(10) + "Tentando de novo…"
            m.retry.control = "start"
        end if
    else if what = "poll"
        if m.codeValue = "" then return
        if status = 200 and type(data) = "roAssociativeArray" and type(data.listas) = "roArray" and data.listas.Count() > 0
            checkLists(data.listas)
        else if status = 404
            newCode()
        else if status = 204
            pollCode()
        else
            m.retry.control = "start"
        end if
    end if
end sub

' A list from the phone or typed here: kept once its panel says the login works.
sub checkLists(lists as object)
    m.pendingLists = lists
    m.connectNote.color = "0xC8C8D0FF"
    m.connectNote.text = "Conferindo a lista…"
    if m.page = "connect" then m.codeValue = ""
    ask("check", m.server + "api/roku/lista/conferir", { headers: listHeaders(lists[0]), timeout: 60 })
end sub

sub onChecked(status as integer, data as dynamic)
    if status = 200 and type(data) = "roAssociativeArray" and isTrue(data.ok)
        addLists(m.pendingLists)
        stopConnect()
        openList()
        return
    end if
    reason = "o painel não respondeu"
    if type(data) = "roAssociativeArray" and text(data.error) <> "" then reason = LCase(Left(text(data.error), 1)) + Mid(text(data.error), 2)
    if status = 0 then reason = "sem conexão com o HypeTv"
    m.connectNote.color = "0xFF8A8EFF"
    m.connectNote.text = "Essa lista não abriu: " + reason + "."
    if m.page = "connect" then newCode()
end sub

function connectKey(key as string) as boolean
    if key = "left" or key = "right"
        m.connectIndex = moveAlong(m.connectButtonsList, m.connectIndex, key)
        paintButtons(m.connectButtonsList, m.connectIndex, true)
    else if key = "OK"
        if m.connectIndex = 0
            typeList()
        else if m.connectIndex = 1
            showDevCode()
        else
            signIn()
        end if
    end if
    return true
end function

' ---- Digitar na TV: the system's keyboard, one field at a time ---------------------------------------------------

sub typeList()
    m.typed = { servidor: "", usuario: "", senha: "" }
    askField("servidor")
end sub

sub askField(name as string)
    m.typingField = name
    dlg = CreateObject("roSGNode", "StandardKeyboardDialog")
    standard = dlg <> invalid
    if not standard then dlg = CreateObject("roSGNode", "KeyboardDialog")
    if name = "servidor"
        dlg.title = "Servidor da lista"
        guide = "O endereço que o seu fornecedor mandou, como http://servidor.com:8080"
    else if name = "usuario"
        dlg.title = "Usuário"
        guide = "O usuário da sua lista Xtream"
    else
        dlg.title = "Senha"
        guide = "A senha da sua lista Xtream"
    end if
    if standard then dlg.message = [guide]
    dlg.buttons = ["Continuar", "Cancelar"]
    dlg.text = m.typed[name]
    if name = "senha"
        if standard
            dlg.textEditBox.secureMode = true
        else if dlg.keyboard <> invalid
            dlg.keyboard.textEditBox.secureMode = true
        end if
    end if
    dlg.observeField("buttonSelected", "onFieldButton")
    dlg.observeField("wasClosed", "onDialogClosed")
    m.top.dialog = dlg
end sub

sub onFieldButton()
    dlg = m.top.dialog
    if dlg = invalid then return
    value = dlg.text.Trim()
    choice = dlg.buttonSelected
    dlg.close = true
    if choice <> 0
        focusZone(m.zone)
        return
    end if
    if value = ""
        askField(m.typingField)
        return
    end if
    m.typed[m.typingField] = value
    if m.typingField = "servidor"
        askField("usuario")
    else if m.typingField = "usuario"
        askField("senha")
    else
        focusZone(m.zone)
        server = m.typed.servidor
        if Instr(1, server, "://") = 0 then server = "http://" + server
        checkLists([{ nome: hostOf(server), servidor: server, usuario: m.typed.usuario, senha: m.typed.senha }])
    end if
end sub

' ---- Código de desenvolvedor ---------------------------------------------------------------------------------------

sub showDevCode()
    stopConnect()
    showPage("devcode")
    m.devTyped = ""
    paintDevCode("")
    m.pad.jumpToItem = 4
    focusZone("pad")
end sub

sub paintDevCode(note as string)
    dots = ""
    for i = 1 to Len(m.devTyped)
        dots = dots + "● "
    end for
    m.devDots.text = dots.Trim()
    x = 204
    if dots <> "" then x = x + Int(m.devDots.boundingRect().width) + 12
    m.devCaret.translation = [x, 760]
    if note <> ""
        m.devNote.text = note
        m.devNote.color = "0xFF8A8EFF"
    else
        m.devNote.text = "Use as setas e o OK do controle para digitar."
        m.devNote.color = "0x9A9AA6FF"
    end if
end sub

sub onPadKey()
    node = m.pad.content.getChild(m.pad.itemSelected)
    if node = invalid then return
    k = node.getField("key")
    if k = "apagar"
        if Len(m.devTyped) > 0 then m.devTyped = Left(m.devTyped, Len(m.devTyped) - 1)
    else if k = "ok"
        sendDevCode()
        return
    else if Len(m.devTyped) < 16
        m.devTyped = m.devTyped + k
    end if
    paintDevCode("")
end sub

sub sendDevCode()
    if m.devTyped = ""
        paintDevCode("Digite o código.")
        return
    end if
    m.devNote.text = "Conferindo o código…"
    m.devNote.color = "0xC8C8D0FF"
    ask("dev", m.server + "api/dev", { method: "POST", body: FormatJson({ code: m.devTyped }), timeout: 20 })
end sub

sub onDevAnswer(status as integer, data as dynamic)
    if m.page <> "devcode" then return
    if status = 200 and type(data) = "roAssociativeArray" and text(data.key) <> "" and arrayOf(data.lists).Count() > 0
        lists = []
        for each l in data.lists
            lists.push({ nome: "[dev] " + text(l.name), servidor: m.server + "api/x/k/" + text(data.key) + "/" + text(l.id), usuario: "-", senha: "-" })
        end for
        addLists(lists)
        openList()
        return
    end if
    reason = "Código inválido."
    if type(data) = "roAssociativeArray" and text(data.error) <> "" then reason = text(data.error) + "."
    if status = 0 then reason = "Sem conexão com o HypeTv."
    m.devTyped = ""
    paintDevCode(reason)
end sub

function devKey(key as string) as boolean
    return true
end function

' ---- Suas listas ------------------------------------------------------------------------------------------------------

sub showLists()
    m.pageId = "lists"
    showPage("lists")
    fillListGrid()
    fetchListsStatus()
    m.listButtonIndex = 0
    m.listsNoteBad = false
    m.listsNote.text = ""
    m.listsNote.color = "0x9A9AA6FF"
    paintListButtons()
    focusZone("listGrid")
end sub

' Adicionar lista, and under it the account: Entrar na conta, or Sair da conta with who is signed in.
sub paintListButtons()
    clearChildren(m.listButtons)
    m.listButtonsList = [makeButton(m.listButtons, 0, "Adicionar lista", "plus", false)]
    row = m.listButtons.createChild("Group")
    row.translation = [0, 100]
    if signedIn()
        m.listButtonsList.push(makeButton(row, 0, "Sair da conta", "user", false))
        if m.listsNote.text = "" or m.listsNoteBad <> true then m.listsNote.text = "Conta " + m.account.user + ": o que você assiste aqui continua no site e nos outros aparelhos."
        m.listsNote.color = "0x9A9AA6FF"
        m.listsNoteBad = false
    else
        m.listButtonsList.push(makeButton(row, 0, "Entrar na conta", "user", false))
        if m.listsNoteBad <> true then m.listsNote.text = "Entre com a conta do site para continuar de onde parou em qualquer aparelho."
    end if
    if m.listButtonIndex >= m.listButtonsList.Count() then m.listButtonIndex = 0
    paintButtons(m.listButtonsList, m.listButtonIndex, m.zone = "listButtons")
end sub

function listDescriptionFor(l as object) as string
    cached = ""
    if m.listStatusCache <> invalid and m.listStatusCache[listKey(l)] <> invalid
        cached = text(m.listStatusCache[listKey(l)])
    end if
    if Instr(1, text(l.servidor), "/api/x/k/") > 0
        if cached <> "" then return "Lista de desenvolvedor  ·  " + cached
        return "Lista de desenvolvedor"
    end if
    if cached <> ""
        return cached + "  ·  " + hostOf(text(l.servidor))
    end if
    return hostOf(text(l.servidor)) + "  ·  " + text(l.usuario)
end function

sub fillListGrid(keepFocus = -1 as integer)
    root = CreateObject("roSGNode", "ContentNode")
    for i = 0 to m.lists.Count() - 1
        l = m.lists[i]
        n = root.createChild("ContentNode")
        n.title = text(l.nome)
        n.description = listDescriptionFor(l)
        n.addFields({ current: i = m.listIndex, icon: "list" })
    end for
    m.listGrid.content = root
    targetIdx = m.listIndex
    if keepFocus >= 0 and keepFocus < m.lists.Count() then targetIdx = keepFocus
    if m.lists.Count() > 0 then m.listGrid.jumpToItem = targetIdx
end sub

sub fetchListsStatus()
    if m.lists = invalid or m.lists.Count() = 0 then return
    if m.listStatusCache = invalid then m.listStatusCache = {}
    if m.listStatusPending = invalid then m.listStatusPending = {}
    for each l in m.lists
        if supportsXtreamApi(l)
            lk = listKey(l)
            if m.listStatusCache[lk] = invalid
                m.listStatusSeq = m.listStatusSeq + 1
                what = "lstat-" + m.listStatusSeq.ToStr()
                tagKey = what + ":" + m.seq.ToStr()
                m.listStatusPending[tagKey] = lk
                ask(what, xtreamBaseUrl(l), { timeout: 10 })
            end if
        end if
    end for
end sub

sub onListStatusAnswer(tag as string, status as integer, data as dynamic)
    if m.listStatusPending = invalid then return
    lk = m.listStatusPending[tag]
    if lk = invalid then return
    m.listStatusPending.Delete(tag)
    if status <> 200 or type(data) <> "roAssociativeArray" then return
    ui = data.user_info
    if type(ui) <> "roAssociativeArray" then return
    parts = []
    stRaw = LCase(text(ui.status).Trim())
    stText = text(ui.status).Trim()
    if stRaw = "active"
        stText = "Ativa"
    else if stRaw = "expired"
        stText = "Expirada"
    else if stRaw = "disabled" or stRaw = "banned"
        stText = "Suspensa"
    end if
    if stText <> "" then parts.push(stText)
    expDate = formatEpochDate(ui.exp_date)
    if expDate <> ""
        parts.push("Vence em " + expDate)
    else
        parts.push("Sem vencimento")
    end if
    maxCons = text(ui.max_connections).Trim()
    if Val(maxCons) > 0
        actCons = text(ui.active_cons).Trim()
        if actCons = "" then actCons = "0"
        parts.push(actCons + "/" + maxCons + " telas")
    end if
    summary = joinStrings(parts, "  ·  ")
    if summary = "" then return
    if m.listStatusCache = invalid then m.listStatusCache = {}
    m.listStatusCache[lk] = summary
    if m.page = "lists" and m.listGrid <> invalid
        focusedIdx = m.listGrid.itemFocused
        fillListGrid(focusedIdx)
    end if
end sub

sub confirmRemoveSelectedList()
    if m.lists = invalid or m.removeIndex < 0 or m.removeIndex >= m.lists.Count() then return
    confirm("Remover " + text(m.lists[m.removeIndex].nome) + "?", "Ela sai desta Roku, com o que você estava assistindo nela.", ["Remover", "Cancelar"], "onRemoveChosen")
end sub

sub onListChosen()
    i = m.listGrid.itemSelected
    useList(i)
    openList()
end sub

function listsKey(key as string) as boolean
    if m.zone = "listGrid"
        if key = "right"
            focusZone("listButtons")
        else if key = "left"
            focusZone("rail")
        else if key = "options" and m.lists.Count() > 0
            m.removeIndex = m.listGrid.itemFocused
            if pinLockActive()
                requestPinGate("removeList", "lists", "listGrid")
            else
                confirmRemoveSelectedList()
            end if
        end if
        return true
    end if
    if m.zone = "listButtons"
        if key = "left"
            focusZone("listGrid")
        else if key = "up" and m.listButtonIndex > 0
            m.listButtonIndex = m.listButtonIndex - 1
            paintButtons(m.listButtonsList, m.listButtonIndex, true)
        else if key = "down" and m.listButtonIndex < m.listButtonsList.Count() - 1
            m.listButtonIndex = m.listButtonIndex + 1
            paintButtons(m.listButtonsList, m.listButtonIndex, true)
        else if key = "OK" and m.listButtonIndex = 0
            showConnect(true)
        else if key = "OK" and signedIn()
            confirm("Sair da conta " + m.account.user + "?", "O que você já assistiu continua nesta Roku.", ["Sair", "Cancelar"], "onSignOutChosen")
        else if key = "OK"
            signIn()
        end if
        return true
    end if
    return false
end function

sub onSignOutChosen()
    choice = m.top.dialog.buttonSelected
    m.top.dialog.close = true
    if choice = 0
        signOut()
        m.listsNoteBad = false
        m.listsNote.text = ""
        m.listsNote.color = "0x9A9AA6FF"
        paintListButtons()
    end if
    focusZone("listButtons")
end sub

sub onRemoveChosen()
    choice = m.top.dialog.buttonSelected
    m.top.dialog.close = true
    if choice <> 0
        focusZone("listGrid")
        return
    end if
    removeList(m.removeIndex)
    m.homeData = invalid
    if m.lists.Count() = 0
        showConnect(false)
    else
        updateListChip()
        showLists()
    end if
end sub
