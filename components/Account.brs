' The HypeTv account on the Roku, the same as the site's (api/conta): signed in with the user and password typed on
' the system's keyboard, Continuar assistindo and how far each episode went come and go with the account
' (api/roku/conta, server/rokusync.ts), for the list in use. The developers' lists come with the sign-in too, when the
' account typed their code on another device (api/dev with the token).
'
' The account in the registry: { user, token }. A token the server no longer knows (401) signs the Roku out.

sub loadAccountSession()
    a = loadJson("account", invalid)
    m.account = invalid
    if type(a) = "roAssociativeArray" and text(a.user) <> "" and text(a.token) <> "" then m.account = { user: text(a.user), token: text(a.token) }
    m.accountSeq = 0
end sub

function signedIn() as boolean
    return m.account <> invalid
end function

' The Roku's clock, seconds: when something was watched, to tell which side saw it last.
function nowSeconds() as integer
    return CreateObject("roDateTime").AsSeconds()
end function

' A question about the account: its own tag, so two at once don't take each other's place and an answer arriving
' after the page changed is still taken (onAnswer hands every "acct-" answer here).
sub askAccount(what as string, url as string, opts as object)
    m.accountSeq = m.accountSeq + 1
    ask("acct-" + what + "-" + m.accountSeq.ToStr(), url, opts)
end sub

function accountHeaders(withList as boolean) as object
    h = {}
    if withList then h = listHeaders(currentList())
    if m.account <> invalid then h["authorization"] = "Bearer " + m.account.token
    return h
end function

' ---- Entrar: the user, then the password ----------------------------------------------------------------------

sub signIn()
    m.signing = { usuario: "", senha: "" }
    askAccountField("usuario")
end sub

sub askAccountField(name as string)
    m.signingField = name
    dlg = CreateObject("roSGNode", "StandardKeyboardDialog")
    standard = dlg <> invalid
    if not standard then dlg = CreateObject("roSGNode", "KeyboardDialog")
    if name = "usuario"
        dlg.title = "Entrar na conta"
        guide = "O usuário da sua conta do HypeTv, o mesmo do site " + siteHost()
    else
        dlg.title = "Senha"
        guide = "A senha da conta " + m.signing.usuario
    end if
    if standard then dlg.message = [guide]
    dlg.buttons = ["Continuar", "Cancelar"]
    dlg.text = m.signing[name]
    if name = "senha"
        if standard
            dlg.textEditBox.secureMode = true
        else if dlg.keyboard <> invalid
            dlg.keyboard.textEditBox.secureMode = true
        end if
    end if
    dlg.observeField("buttonSelected", "onAccountField")
    dlg.observeField("wasClosed", "onDialogClosed")
    m.top.dialog = dlg
end sub

sub onAccountField()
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
        askAccountField(m.signingField)
        return
    end if
    m.signing[m.signingField] = value
    if m.signingField = "usuario"
        askAccountField("senha")
        return
    end if
    focusZone(m.zone)
    accountNote("Entrando…", false)
    askAccount("entrar", m.server + "api/conta/entrar", { method: "POST", body: FormatJson({ usuario: m.signing.usuario, senha: m.signing.senha }), timeout: 20 })
end sub

' Where the sign-in shows how it went: under the buttons of the page it was asked from.
sub accountNote(message as string, bad as boolean)
    if m.page = "connect"
        m.connectNote.text = message
        if bad then m.connectNote.color = "0xFF8A8EFF" else m.connectNote.color = "0xC8C8D0FF"
    else if m.page = "lists"
        m.listsNoteBad = bad
        m.listsNote.text = message
        if bad then m.listsNote.color = "0xFF8A8EFF" else m.listsNote.color = "0x9A9AA6FF"
    end if
end sub

sub signOut()
    if m.account <> invalid then askAccount("sair", m.server + "api/conta/sair", { method: "POST", body: "{}", headers: accountHeaders(false), timeout: 10 })
    m.account = invalid
    registry().Delete("account")
    strInvalidateRegCache("account")
    registry().Flush()
end sub

' ---- The answers ----------------------------------------------------------------------------------------------

sub onAccountAnswer(what as string, status as integer, data as dynamic)
    if what = "entrar"
        onSignedIn(status, data)
    else if what = "dev"
        onAccountDevLists(status, data)
    else if what = "baixar"
        if status = 200 and type(data) = "roAssociativeArray" then mergeAccount(data)
        if status = 401 then accountGone()
    else if what = "enviar"
        if status = 401 then accountGone()
    end if
end sub

sub onSignedIn(status as integer, data as dynamic)
    if status = 200 and type(data) = "roAssociativeArray" and text(data.token) <> ""
        m.account = { user: text(data.usuario), token: text(data.token) }
        saveJson("account", m.account)
        accountNote("Conta " + m.account.user + " conectada.", false)
        if m.page = "lists" then paintListButtons()
        ' The developers' lists, when the account has them; then what was watched, for the list in use.
        askAccount("dev", m.server + "api/dev", { method: "POST", body: "{}", headers: accountHeaders(false), timeout: 20 })
        syncDown()
        return
    end if
    reason = "Usuário ou senha incorretos."
    if type(data) = "roAssociativeArray" and text(data.error) <> "" then reason = text(data.error) + "."
    if status = 0 then reason = "Sem conexão com o HypeTv."
    accountNote("Não deu pra entrar: " + LCase(Left(reason, 1)) + Mid(reason, 2), true)
end sub

' The developers' lists the account keeps: the ones this Roku doesn't have yet join its lists (the one in use stays).
sub onAccountDevLists(status as integer, data as dynamic)
    if status <> 200 or type(data) <> "roAssociativeArray" or text(data.key) = "" then return
    added = false
    first = m.lists.Count() = 0
    for each l in arrayOf(data.lists)
        servidor = m.server + "api/x/k/" + text(data.key) + "/" + text(l.id)
        have = false
        for each mine in m.lists
            if mine.servidor = servidor then have = true
        end for
        if not have
            m.lists.push({ nome: "[dev] " + text(l.name), servidor: servidor, usuario: "-", senha: "-" })
            added = true
        end if
    end for
    if not added then return
    saveLists()
    if first
        useList(0)
        stopConnect()
        openList()
    else if m.page = "lists"
        fillListGrid()
    end if
end sub

' The server no longer knows the token (signed out on another device, say): signed out here too.
sub accountGone()
    if m.account = invalid then return
    m.account = invalid
    registry().Delete("account")
    strInvalidateRegCache("account")
    registry().Flush()
    if m.page = "lists" then paintListButtons()
end sub

' ---- Continuar assistindo with the account ----------------------------------------------------------------------

' What the account has of the list in use (when the list opens, and after signing in).
sub syncDown()
    if m.account = invalid or currentList() = invalid then return
    askAccount("baixar", m.server + "api/roku/conta", { headers: accountHeaders(true), timeout: 20 })
end sub

' What was just played (Store.brs rememberPlay), where it stopped.
sub syncUp(item as object, t as integer, d as integer)
    if m.account = invalid or currentList() = invalid then return
    if item.kind <> "movie" and item.kind <> "series" then return
    body = { item: { kind: item.kind, id: text(item.id), sid: text(item.sid), title: Left(text(item.title), 300), season: text(item.season), episode: text(item.episode), ext: text(item.ext), img: text(item.img), t: t, d: d, at: nowSeconds() } }
    askAccount("enviar", m.server + "api/roku/conta", { method: "POST", body: FormatJson(body), headers: accountHeaders(true), timeout: 20 })
end sub

' The account's and the Roku's together, entry by entry, the one watched last winning; what the account says was
' finished after the Roku last saw it leaves Continuar assistindo.
sub mergeAccount(data as object)
    limits = strRegistryLimits()
    byKey = {}
    for each p in m.progress
        if type(p) = "roAssociativeArray" and text(p.k) <> "" then byKey[p.k] = p
    end for
    for each r in arrayOf(data.itens)
        if type(r) = "roAssociativeArray" and text(r.k) <> ""
            mine = byKey[r.k]
            if mine = invalid or numberOf(mine.at) < numberOf(r.at) then byKey[r.k] = r
        end if
    end for
    done = data.vistos
    if type(done) = "roAssociativeArray"
        for each k in done
            mine = byKey[k]
            if mine <> invalid and numberOf(mine.at) < numberOf(done[k]) then byKey.Delete(k)
        end for
    end if
    merged = []
    for each k in byKey
        p = byKey[k]
        p.at = numberOf(p.at)
        merged.push(p)
    end for
    merged.SortBy("at", "r")
    m.progress = []
    for each p in merged
        if m.progress.Count() < limits.progressMax then m.progress.push(p)
    end for
    marks = data.episodios
    if type(marks) = "roAssociativeArray"
        for each id in marks
            v = marks[id]
            if type(v) = "roArray" and v.Count() >= 3 and numberOf(v[1]) > 0
                mine = m.episodeMarks[id]
                mineAt = 0
                if type(mine) = "roArray" and mine.Count() >= 3 then mineAt = numberOf(mine[2])
                if type(mine) <> "roArray" or mineAt < numberOf(v[2]) then m.episodeMarks[id] = [numberOf(v[0]), numberOf(v[1]), numberOf(v[2])]
            end if
        end for
    end if
    pruneEpisodeMarks(limits.episodeMarksMax)
    saveProgress()
    refreshContinue()
end sub

function numberOf(v as dynamic) as integer
    t = type(v)
    if t = "roInt" or t = "Integer" or t = "roInteger" then return v
    if t = "roFloat" or t = "Float" or t = "Double" or t = "roDouble" or t = "LongInteger" or t = "roLongInteger" then return Int(v)
    if t = "roString" or t = "String" then return Val(v)
    return 0
end function
