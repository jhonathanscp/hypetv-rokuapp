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
    raw = FormatJson(value)
    ' Already on disk byte-for-byte (e.g. episodeMarks unchanged while a movie plays): skip the write+flush.
    if m.regCache <> invalid and m.regCache[key] = raw then return true
    ok = strRegistryWrite(key, raw)
    if not ok
        reclaimRegistrySpace(key)
        ok = strRegistryWrite(key, raw)
    end if
    return ok
end function

' The one checked registry write: Write+Flush, keeping m.regCache (key -> last raw written) honest on both paths.
function strRegistryWrite(key as string, raw as string) as boolean
    if m.regCache = invalid then m.regCache = {}
    r = registry()
    ok = r.Write(key, raw)
    if ok then ok = r.Flush()
    if ok
        m.regCache[key] = raw
    else
        m.regCache.Delete(key)
    end if
    return ok
end function

sub strInvalidateRegCache(key as string)
    if m.regCache <> invalid then m.regCache.Delete(key)
end sub

' Caps and registry thresholds in one place (the section's hard budget is 16384 bytes of key+value).
function strRegistryLimits() as object
    return { progressMax: 14, episodeMarksMax: 160, favoritesMax: 20, progressTitleMax: 70, favoritesTitleMax: 48, reclaimMarksTrim: 80, reclaimMarksFloor: 30, reclaimProgressKeep: 8, reclaimBytesHigh: 14000, reclaimBytesCritical: 14500, registryBudgetBytes: 16384 }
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
    limits = strRegistryLimits()
    r = registry()
    curKey = listKey(currentList())
    epKey = "e" + curKey
    progKey = "p" + curKey
    ' Emergency trims are best-effort (strRegistryWrite still checks Write+Flush and keeps m.regCache honest);
    ' the caller (saveJson) retries its own payload afterwards and reports that result.
    if m.episodeMarks <> invalid and m.episodeMarks.Count() > limits.reclaimMarksTrim
        pruneEpisodeMarks(limits.reclaimMarksTrim)
        if epKey <> protectedKey then strRegistryWrite(epKey, FormatJson(m.episodeMarks))
    end if
    if registryBytesUsed() > limits.reclaimBytesHigh
        if m.episodeMarks <> invalid and m.episodeMarks.Count() > limits.reclaimMarksFloor
            pruneEpisodeMarks(limits.reclaimMarksFloor)
            if epKey <> protectedKey then strRegistryWrite(epKey, FormatJson(m.episodeMarks))
        end if
        if m.progress <> invalid and m.progress.Count() > limits.reclaimProgressKeep
            trimmed = []
            for i = 0 to limits.reclaimProgressKeep - 1
                trimmed.push(m.progress[i])
            end for
            m.progress = trimmed
            if progKey <> protectedKey then strRegistryWrite(progKey, FormatJson(m.progress))
        end if
    end if
    if registryBytesUsed() > limits.reclaimBytesCritical
        keys = r.GetKeyList()
        if keys <> invalid
            for each k in keys
                if Left(k, 1) = "e" and k <> epKey and k <> protectedKey
                    r.Delete(k)
                    strInvalidateRegCache(k)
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

' The stored value when it is one of the allowed ones, else the default already in `out`.
function strAllowedStringValue(rawVal as string, allowedVals as object, fallbackVal as string) as string
    for each allowedVal in allowedVals
        if rawVal = allowedVal then return rawVal
    end for
    return fallbackVal
end function

function strAllowedNumberValue(rawVal as dynamic, allowedVals as object, fallbackVal as dynamic) as dynamic
    for each allowedVal in allowedVals
        if rawVal = allowedVal then return rawVal
    end for
    return fallbackVal
end function

sub loadPrefs()
    p = loadJson("prefs", {})
    if type(p) <> "roAssociativeArray" then p = {}
    out = defaultPrefs()
    out.liveRoute = strAllowedStringValue(text(p.liveRoute), ["auto", "direto", "servidor"], out.liveRoute)
    out.vodRoute = strAllowedStringValue(text(p.vodRoute), ["auto", "direto", "servidor"], out.vodRoute)
    out.ua = strAllowedStringValue(text(p.ua), ["roku", "iptv"], out.ua)
    out.seekStep = strAllowedNumberValue(numberOf(p.seekStep), [10, 15, 30], out.seekStep)
    out.prebuffer = isTrue(p.prebuffer)
    out.stats = isTrue(p.stats)
    out.watchdog = strAllowedStringValue(text(p.watchdog), ["fast", "balanced", "tolerant"], out.watchdog)
    out.maxBw = strAllowedNumberValue(numberOf(p.maxBw), [0, 10000, 5000, 2500], out.maxBw)
    if p.autoNext <> invalid then out.autoNext = isTrue(p.autoNext)
    if p.skipIntroSec <> invalid
        out.skipIntroSec = strAllowedNumberValue(numberOf(p.skipIntroSec), [0, 60, 85, 90], out.skipIntroSec)
    end if
    out.overlaySec = strAllowedNumberValue(numberOf(p.overlaySec), [3, 4, 6, 8], out.overlaySec)
    out.startPage = strAllowedStringValue(text(p.startPage), ["home", "live", "movie", "series", "lastLive"], out.startPage)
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
    strInvalidateRegCache("p" + key)
    strInvalidateRegCache("e" + key)
    strInvalidateRegCache("f" + key)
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
    entry = { k: k, kind: kind, id: id, title: Left(text(item.title), strRegistryLimits().favoritesTitleMax), ext: text(item.ext), img: compactImg(text(item.img)) }
    out = [entry]
    for each f in keep
        if out.Count() < strRegistryLimits().favoritesMax then out.push(f)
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
        if type(mark) = "roArray" and mark.Count() >= 2 and numberOf(mark[1]) > 0 and not strMarkIsWatched(mark)
            m.episodeMarks.Delete(removedEpId)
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

' Watched to the end under the same rule rememberPlay applies: >= 95% through, or under 90 s left.
function strPlayEnded(posSec as integer, durSec as integer) as boolean
    return posSec >= durSec * 0.95 or durSec - posSec < 90
end function

' An episode mark [t, d, at] (or the [t, d] episodeMark() gives back) already counts as watched.
function strMarkIsWatched(mark as dynamic) as boolean
    if type(mark) <> "roArray" or mark.Count() < 2 then return false
    durSec = numberOf(mark[1])
    if durSec <= 0 then return false
    return numberOf(mark[0]) >= durSec * 0.95
end function

function strProgressKeyFor(item as object) as string
    if item.kind = "series" then return "s" + text(item.sid)
    return "m" + text(item.id)
end function

' One Continuar assistindo entry: of `item` itself, or of its next episode `nxt` (fields from nxt, t/d 0).
function strBuildProgressEntry(item as object, keyStr as string, nxt as dynamic, posSec as integer, durSec as integer, atSec as integer) as object
    src = item
    entryKind = item.kind
    if nxt <> invalid
        src = nxt
        entryKind = "series"
    end if
    return { k: keyStr, kind: entryKind, id: text(src.id), sid: text(item.sid), title: Left(text(item.title), strRegistryLimits().progressTitleMax), ep: text(src.ep), season: text(src.season), episode: text(src.episode), ext: text(src.ext), img: text(src.img), t: posSec, d: durSec, at: atSec }
end function

' Where `item` stopped (Player.brs): to the front of Continuar assistindo, or out of it when it ended. A show stays
' with its next episode when there is one.
sub rememberPlay(item as object, t as dynamic, d as dynamic)
    if item.kind = "live" or t = invalid or d = invalid or d <= 0 then return
    t = Int(t)
    d = Int(d)
    limits = strRegistryLimits()
    ended = strPlayEnded(t, d)
    if item.kind = "series" and text(item.id) <> ""
        if ended then m.episodeMarks[item.id] = [d, d, nowSeconds()] else m.episodeMarks[item.id] = [t, d, nowSeconds()]
        pruneEpisodeMarks(limits.episodeMarksMax)
    end if
    k = strProgressKeyFor(item)
    keep = []
    for each p in m.progress
        if p.k <> k then keep.push(p)
    end for
    entry = invalid
    if not ended and t >= 20
        entry = strBuildProgressEntry(item, k, invalid, t, d, nowSeconds())
    else if ended and item.kind = "series" and item.nextEp <> invalid
        entry = strBuildProgressEntry(item, k, item.nextEp, 0, 0, nowSeconds())
    end if
    out = []
    if entry <> invalid then out.push(entry)
    for each p in keep
        if out.Count() < limits.progressMax then out.push(p)
    end for
    m.progress = out
    saveProgress()
    ' Signed in: to the account too, for the site and the other apps (Account.brs).
    syncUp(item, t, d)
end sub
