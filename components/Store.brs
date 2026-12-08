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

function saveJson(key as string, value as dynamic) as boolean
    r = registry()
    raw = FormatJson(value)
    ok = r.Write(key, raw)
    if ok then ok = r.Flush()
    if not ok
        reclaimRegistrySpace(key)
        ok = r.Write(key, raw)
        if ok then ok = r.Flush()
    end if
    return ok
end function

function registryBytesUsed() as integer
    r = registry()
    keys = r.GetKeyList()
    if keys = invalid then return 0
    total = 0
    for each k in keys
        total = total + Len(k) + Len(r.Read(k)) + 2
    end for
    return total
end function

sub reclaimRegistrySpace(protectedKey as string)
    r = registry()
    curKey = listKey(currentList())
    epKey = "e" + curKey
    progKey = "p" + curKey
    if m.episodeMarks <> invalid and m.episodeMarks.Count() > 80
        pruneEpisodeMarks(80)
        if epKey <> protectedKey then r.Write(epKey, FormatJson(m.episodeMarks))
    end if
    if registryBytesUsed() > 14000
        if m.episodeMarks <> invalid and m.episodeMarks.Count() > 30
            pruneEpisodeMarks(30)
            if epKey <> protectedKey then r.Write(epKey, FormatJson(m.episodeMarks))
        end if
        if m.progress <> invalid and m.progress.Count() > 8
            trimmed = []
            for i = 0 to 7
                trimmed.push(m.progress[i])
            end for
            m.progress = trimmed
            if progKey <> protectedKey then r.Write(progKey, FormatJson(m.progress))
        end if
    end if
    if registryBytesUsed() > 14500
        keys = r.GetKeyList()
        if keys <> invalid
            for each k in keys
                if Left(k, 1) = "e" and k <> epKey and k <> protectedKey
                    r.Delete(k)
                end if
            end for
        end if
    end if
    r.Flush()
end sub

sub pruneEpisodeMarks(limit = 160 as integer)
    if m.episodeMarks = invalid or m.episodeMarks.Count() <= limit then return
    entries = []
    for each k in m.episodeMarks
        v = m.episodeMarks[k]
        ts = 0
        if type(v) = "roArray" and v.Count() >= 3 then ts = numberOf(v[2])
        entries.push({ id: k, at: ts })
    end for
    entries.SortBy("at")
    removeCount = entries.Count() - limit
    for i = 0 to removeCount - 1
        m.episodeMarks.Delete(entries[i].id)
    end for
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
    loadPrefs()
end sub

function defaultPrefs() as object
    return {
        liveRoute: "auto",
        vodRoute: "auto",
        ua: "roku",
        seekStep: 10,
        prebuffer: false,
        stats: false,
        watchdog: "balanced",
        maxBw: 0,
        autoNext: true,
        skipIntroSec: 85,
        overlaySec: 4,
        startPage: "home",
        pinLock: false,
        lastLive: invalid
    }
end function

sub loadPrefs()
    p = loadJson("prefs", {})
    if type(p) <> "roAssociativeArray" then p = {}
    out = defaultPrefs()
    lr = text(p.liveRoute)
    if lr = "auto" or lr = "direto" or lr = "servidor" then out.liveRoute = lr
    vr = text(p.vodRoute)
    if vr = "auto" or vr = "direto" or vr = "servidor" then out.vodRoute = vr
    ua = text(p.ua)
    if ua = "roku" or ua = "iptv" then out.ua = ua
    stepSec = numberOf(p.seekStep)
    if stepSec = 10 or stepSec = 15 or stepSec = 30 then out.seekStep = stepSec
    out.prebuffer = isTrue(p.prebuffer)
    out.stats = isTrue(p.stats)
    wd = text(p.watchdog)
    if wd = "fast" or wd = "balanced" or wd = "tolerant" then out.watchdog = wd
    bw = numberOf(p.maxBw)
    if bw = 0 or bw = 10000 or bw = 5000 or bw = 2500 then out.maxBw = bw
    if p.autoNext <> invalid then out.autoNext = isTrue(p.autoNext)
    if p.skipIntroSec <> invalid
        sk = numberOf(p.skipIntroSec)
        if sk = 0 or sk = 60 or sk = 85 or sk = 90 then out.skipIntroSec = sk
    end if
    ov = numberOf(p.overlaySec)
    if ov = 3 or ov = 4 or ov = 6 or ov = 8 then out.overlaySec = ov
    sp = text(p.startPage)
    if sp = "home" or sp = "live" or sp = "movie" or sp = "series" or sp = "lastLive" then out.startPage = sp
    out.pinLock = isTrue(p.pinLock)
    if type(p.lastLive) = "roAssociativeArray" and text(p.lastLive.id) <> ""
        out.lastLive = { id: text(p.lastLive.id), title: Left(text(p.lastLive.title), 40), lk: text(p.lastLive.lk) }
    end if
    m.prefs = out
end sub

function savePrefs() as boolean
    if m.prefs = invalid then m.prefs = defaultPrefs()
    return saveJson("prefs", m.prefs)
end function

sub saveLastLive(item as object)
    if item = invalid or text(item.id) = "" then return
    lk = listKey(currentList())
    meta = { id: text(item.id), title: Left(text(item.title), 40), lk: lk }
    m.lastLiveMeta = meta
    if m.prefs = invalid then loadPrefs()
    if m.prefs.startPage = "lastLive"
        cur = m.prefs.lastLive
        if cur = invalid or text(cur.id) <> meta.id or text(cur.lk) <> meta.lk
            m.prefs.lastLive = meta
            savePrefs()
        end if
    end if
end sub

' Controle parental (Parental.brs): { on, pin }, the PIN as a hash, for the whole Roku (every list).
sub loadParental()
    p = loadJson("parental", {})
    if type(p) <> "roAssociativeArray" then p = {}
    m.parental = { on: p.on = true, pin: text(p.pin) }
end sub

sub saveParental()
    saveJson("parental", m.parental)
    ' Início and cached catalog answers were asked with the old setting.
    m.homeData = invalid
    clearApiCache()
    clearSectionAllCache()
    clearVodHubCache()
    m.lastSectionGroup = {}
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
    registry().Delete("f" + key)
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
    loadFavorites()
end sub

function compactImg(uri as string) as string
    if uri = "" then return ""
    if m.server <> invalid and m.server <> "" and Left(uri, Len(m.server)) = m.server
        return Mid(uri, Len(m.server) + 1)
    end if
    return uri
end function

function favKey(kind as string, id as string) as string
    if kind = "series" then return "s" + id
    if kind = "live" then return "l" + id
    return "m" + id
end function

sub loadFavorites()
    key = listKey(currentList())
    m.favorites = arrayOf(loadJson("f" + key, []))
end sub

function saveFavorites() as boolean
    key = listKey(currentList())
    return saveJson("f" + key, m.favorites)
end function

function isFavorite(kind as string, id as string) as boolean
    if m.favorites = invalid or id = "" then return false
    k = favKey(kind, id)
    for each f in m.favorites
        if type(f) = "roAssociativeArray" and text(f.k) = k then return true
    end for
    return false
end function

function toggleFavorite(item as object) as boolean
    if item = invalid or text(item.id) = "" then return false
    if m.favorites = invalid then m.favorites = []
    kind = text(item.kind)
    id = text(item.id)
    k = favKey(kind, id)
    keep = []
    found = false
    for each f in m.favorites
        if type(f) = "roAssociativeArray" and text(f.k) = k
            found = true
        else
            keep.push(f)
        end if
    end for
    if found
        m.favorites = keep
        saveFavorites()
        return false
    end if
    entry = { k: k, kind: kind, id: id, title: Left(text(item.title), 48), ext: text(item.ext), img: compactImg(text(item.img)) }
    out = [entry]
    for each f in keep
        if out.Count() < 20 then out.push(f)
    end for
    m.favorites = out
    saveFavorites()
    return true
end function

function visibleFavorites() as object
    if m.favorites = invalid then return []
    if m.parental = invalid or m.parental.on <> true then return m.favorites
    out = []
    for each f in m.favorites
        if not isAdultText(text(f.title)) then out.push(f)
    end for
    return out
end function

sub saveProgress()
    key = listKey(currentList())
    saveJson("p" + key, m.progress)
    saveJson("e" + key, m.episodeMarks)
end sub

sub removeContinueItem(pk as string)
    if pk = "" or m.progress = invalid then return
    keep = []
    removedEpId = ""
    for each p in m.progress
        if p.k = pk
            if text(p.kind) = "series" then removedEpId = text(p.id)
        else
            keep.push(p)
        end if
    end for
    m.progress = keep
    if removedEpId <> "" and m.episodeMarks <> invalid
        mark = m.episodeMarks[removedEpId]
        if type(mark) = "roArray" and mark.Count() >= 2 and numberOf(mark[1]) > 0
            if numberOf(mark[0]) < numberOf(mark[1]) * 0.95
                m.episodeMarks.Delete(removedEpId)
            end if
        end if
    end if
    saveProgress()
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
        pruneEpisodeMarks(160)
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
