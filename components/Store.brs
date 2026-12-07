' What stays on the Roku (its registry, 16 KB for the whole app): the lists sent from a phone or typed here, the one
' in use, and per list what was being watched (Continuar assistindo) and how far each episode went. A list's login
' goes nowhere but this registry and, with each request, to the HypeTv server (api/roku/lista/…) and its panel.

function registry() as object
    if m.reg = invalid then m.reg = CreateObject("roRegistrySection", "HypeTv")
    return m.reg
end function

function loadJson(key as string, fallback as dynamic) as dynamic
    r = registry()
    if not r.Exists(key) then return fallback
    v = ParseJson(r.Read(key))
    if v = invalid then return fallback
    return v
end function

sub saveJson(key as string, value as dynamic)
    r = registry()
    r.Write(key, FormatJson(value))
    r.Flush()
end sub

sub loadStore()
    m.lists = []
    for each l in arrayOf(loadJson("lists", []))
        if type(l) = "roAssociativeArray" and text(l.servidor) <> "" and text(l.usuario) <> "" then m.lists.push(l)
    end for
    m.listIndex = Val(text(loadJson("current", 0)))
    if m.listIndex < 0 or m.listIndex >= m.lists.Count() then m.listIndex = 0
    loadProgress()
    loadParental()
end sub

' Controle parental (Parental.brs): { on, pin }, the PIN as a hash, for the whole Roku (every list).
sub loadParental()
    p = loadJson("parental", {})
    if type(p) <> "roAssociativeArray" then p = {}
    m.parental = { on: p.on = true, pin: text(p.pin) }
end sub

sub saveParental()
    saveJson("parental", m.parental)
    ' Início was asked with the old setting: it asks again when it opens.
    m.homeData = invalid
end sub

function pinHash(pin as string) as string
    bytes = CreateObject("roByteArray")
    bytes.FromAsciiString("hypetv-roku-pin:" + pin)
    digest = CreateObject("roEVPDigest")
    digest.Setup("sha256")
    return digest.Process(bytes)
end function

function currentList() as dynamic
    if m.lists.Count() = 0 then return invalid
    return m.lists[m.listIndex]
end function

' The list's login for api/roku/lista/… (server/index.ts rokuList), each value percent-encoded.
function listHeaders(l as dynamic) as object
    if l = invalid then return {}
    h = { "x-hypetv-servidor": esc(text(l.servidor)), "x-hypetv-usuario": esc(text(l.usuario)), "x-hypetv-senha": esc(text(l.senha)) }
    ' Controle parental on: the server leaves what's adult out of every answer (server/roku.ts).
    if m.parental <> invalid and m.parental.on = true then h["x-hypetv-parental"] = "1"
    return h
end function

' Adds lists (the same server and user replaces the old one) and makes the first of them the one in use.
sub addLists(lists as object)
    first = -1
    for each l in lists
        entry = { nome: text(l.nome), servidor: text(l.servidor), usuario: text(l.usuario), senha: text(l.senha) }
        if entry.nome = "" then entry.nome = "Minha lista"
        at = -1
        for i = 0 to m.lists.Count() - 1
            if m.lists[i].servidor = entry.servidor and m.lists[i].usuario = entry.usuario then at = i
        end for
        if at >= 0
            m.lists[at] = entry
        else
            m.lists.push(entry)
            at = m.lists.Count() - 1
        end if
        if first < 0 then first = at
    end for
    if first >= 0 then m.listIndex = first
    saveLists()
    loadProgress()
end sub

sub removeList(index as integer)
    if index < 0 or index >= m.lists.Count() then return
    key = listKey(m.lists[index])
    registry().Delete("p" + key)
    registry().Delete("e" + key)
    m.lists.Delete(index)
    if m.listIndex >= m.lists.Count() then m.listIndex = 0
    saveLists()
    loadProgress()
end sub

sub useList(index as integer)
    if index < 0 or index >= m.lists.Count() then return
    m.listIndex = index
    saveJson("current", m.listIndex)
    loadProgress()
end sub

sub saveLists()
    saveJson("lists", m.lists)
    saveJson("current", m.listIndex)
end sub

' A short name for a list in the registry's keys (its server and user, hashed).
function listKey(l as dynamic) as string
    if l = invalid then return "none"
    ba = CreateObject("roByteArray")
    ba.FromAsciiString(text(l.servidor) + Chr(10) + text(l.usuario))
    d = CreateObject("roEVPDigest")
    d.Setup("md5")
    return Left(d.Process(ba), 10)
end function

' ---- What was watched ----------------------------------------------------------------------------------------------

sub loadProgress()
    key = listKey(currentList())
    m.progress = arrayOf(loadJson("p" + key, []))
    m.episodeMarks = loadJson("e" + key, {})
    if type(m.episodeMarks) <> "roAssociativeArray" then m.episodeMarks = {}
end sub

sub saveProgress()
    key = listKey(currentList())
    saveJson("p" + key, m.progress)
    saveJson("e" + key, m.episodeMarks)
end sub

' What was watched of a film ("m<id>") or a show ("s<id>"); invalid when nothing.
function progressOf(k as string) as dynamic
    for each p in m.progress
        if p.k = k then return p
    end for
    return invalid
end function

' An episode's [seconds, length], or invalid.
function episodeMark(id as string) as dynamic
    v = m.episodeMarks[id]
    ' [seconds, length], or with when (Account.brs) as a third.
    if type(v) = "roArray" and v.Count() >= 2 then return [v[0], v[1]]
    return invalid
end function

' Where `item` stopped (Player.brs): to the front of Continuar assistindo, or out of it when it ended. A show stays
' with its next episode when there is one.
sub rememberPlay(item as object, t as dynamic, d as dynamic)
    if item.kind = "live" or t = invalid or d = invalid or d <= 0 then return
    t = Int(t)
    d = Int(d)
    ended = t >= d * 0.95 or d - t < 90
    if item.kind = "series" and text(item.id) <> ""
        if ended then m.episodeMarks[item.id] = [d, d, nowSeconds()] else m.episodeMarks[item.id] = [t, d, nowSeconds()]
        if m.episodeMarks.Count() > 160
            for each k in m.episodeMarks
                m.episodeMarks.Delete(k)
                exit for
            end for
        end if
    end if
    k = "m" + text(item.id)
    if item.kind = "series" then k = "s" + text(item.sid)
    keep = []
    for each p in m.progress
        if p.k <> k then keep.push(p)
    end for
    entry = invalid
    if not ended and t >= 20
        entry = { k: k, kind: item.kind, id: text(item.id), sid: text(item.sid), title: Left(text(item.title), 70), ep: text(item.ep), season: text(item.season), episode: text(item.episode), ext: text(item.ext), img: text(item.img), t: t, d: d, at: nowSeconds() }
    else if ended and item.kind = "series" and item.nextEp <> invalid
        n = item.nextEp
        entry = { k: k, kind: "series", id: text(n.id), sid: text(item.sid), title: Left(text(item.title), 70), ep: text(n.ep), season: text(n.season), episode: text(n.episode), ext: text(n.ext), img: text(n.img), t: 0, d: 0, at: nowSeconds() }
    end if
    out = []
    if entry <> invalid then out.push(entry)
    for each p in keep
        if out.Count() < 14 then out.push(p)
    end for
    m.progress = out
    saveProgress()
    ' Signed in: to the account too, for the site and the other apps (Account.brs).
    syncUp(item, t, d)
end sub
