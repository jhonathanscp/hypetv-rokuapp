' The player (prints/roku-6-player.png): the Roku's Video with the app's own overlay (the title, the coral bar,
' the remote's hints, "A seguir"), from where it stopped. A film or an episode plays straight from the list's panel,
' as any IPTV app; when that fails it goes through the HypeTv server (api/stream, or for a developer's list the
' server's own address without its CDN). A channel plays as HLS (.m3u8: a Roku plays no bare MPEG-TS), and Up/Down
' change it. What went wrong is said in words, and reported to the server (api/report) without the login.

sub setupPlayer()
    for each id in ["player", "video", "overlay", "playerTitle", "playerSub", "playerClock", "playerCenter", "vodBar", "timeNow", "timeEnd", "seekTrack", "seekFill", "seekThumb", "liveTag", "liveLabel", "hints", "nextPill", "buffering", "playerSpinner", "bufferLabel", "playerError", "errorTitle", "errorText", "errorButtons", "overlayTimer", "seekTimer", "saveTimer", "startTimer"]
        m[id] = m.top.findNode(id)
    end for
    m.playerTitle.font = brandFont(52, "b")
    m.playerSub.font = brandFont(28, "r")
    m.playerClock.font = brandFont(30, "r")
    m.timeNow.font = brandFont(28, "r")
    m.timeEnd.font = brandFont(28, "r")
    m.liveLabel.font = brandFont(26, "b")
    m.bufferLabel.font = brandFont(26, "r")
    m.errorTitle.font = brandFont(44, "b")
    m.errorText.font = brandFont(28, "r")
    m.video.SetCertificatesFile("common:/certs/ca-bundle.crt")
    m.video.InitClientCertificates()
    m.video.notificationInterval = 1
    m.video.observeField("state", "onVideoState")
    m.video.observeField("position", "onVideoPosition")
    m.overlayTimer.observeField("fire", "hideOverlay")
    m.seekTimer.observeField("fire", "applySeek")
    m.saveTimer.observeField("fire", "savePosition")
    m.startTimer.observeField("fire", "onStartTimeout")
    m.item = invalid
    m.seekTarget = invalid
    m.nextFocused = false
    m.errorIndex = 0
    m.errorButtonsList = []
end sub

' What `item` is ({ kind, id, ext, title, subtitle, img, start, … }), from `start` seconds.
sub play(item as object)
    if m.zone <> "video" then m.beforePlayer = m.zone
    m.item = item
    m.attempts = attemptsFor(item)
    m.attemptIndex = 0
    m.attemptLog = []
    m.started = false
    m.retriedMid = false
    m.lastPosition = 0
    m.seekTarget = invalid
    m.nextFocused = false
    m.player.visible = true
    m.playerError.visible = false
    m.playerCenter.visible = false
    m.zone = "video"
    m.remote.setFocus(true)
    paintPlayerInfo()
    showOverlay(false)
    m.saveTimer.control = "start"
    if m.attempts.Count() = 0
        ext = LCase(text(item.ext))
        showPlayerError("Esse vídeo é ." + ext + ", um formato que a Roku não toca. Tente outra versão do título, se a lista tiver.")
        return
    end if
    startAttempt()
end sub

' How a Roku plays a file by its extension; "" when it can't (.avi, .wmv, a bare .ts…).
function formatOf(ext as string) as string
    e = LCase(ext)
    if e = "m3u8" then return "hls"
    if e = "mkv" then return "mkv"
    if e = "mp4" or e = "m4v" or e = "mov" or e = "" then return "mp4"
    return ""
end function

' Where to play from, in order: the panel itself, then through the HypeTv server.
function attemptsFor(item as object) as object
    l = currentList()
    if l = invalid then return []
    base = text(l.servidor)
    while Right(base, 1) = "/"
        base = Left(base, Len(base) - 1)
    end while
    if Instr(1, base, "://") = 0 then base = "http://" + base
    own = Instr(1, base, "/api/x/") > 0
    ext = text(item.ext)
    path = "movie"
    if item.kind = "series" then path = "series"
    if item.kind = "live"
        path = "live"
        ext = "m3u8"
    end if
    format = formatOf(ext)
    if format = "" then return []
    direct = base + "/" + path + "/" + text(l.usuario) + "/" + text(l.senha) + "/" + text(item.id) + "." + ext
    out = [{ url: direct, format: format, how: "direto" }]
    if own
        ' A developer's list is this server already: the second try skips the panel's CDN (server/filmcdn.ts).
        if item.kind <> "live" then out.push({ url: direct + "?via=vps", format: format, how: "servidor" })
    else
        relay = m.server + "api/stream?u=" + esc(direct)
        if item.kind = "live" then relay = relay + "&live=1"
        out.push({ url: relay, format: format, how: "servidor" })
    end if
    return out
end function

sub startAttempt()
    a = m.attempts[m.attemptIndex]
    c = CreateObject("roSGNode", "ContentNode")
    c.url = a.url
    c.streamFormat = a.format
    c.title = text(m.item.title)
    c.live = m.item.kind = "live"
    start = m.item.start
    if m.item.kind <> "live" and start <> invalid and start > 10 then c.PlayStart = Int(start) - 3
    m.video.content = c
    m.video.control = "play"
    showBuffering(true)
    m.startTimer.control = "stop"
    m.startTimer.control = "start"
end sub

' A way that never starts counts as failed, and the next one is tried: a Roku can sit buffering for good on a film
' (a redirect to the panel's CDN, a file it can't read) without ever saying "error", so the way through the HypeTv
' server, that plays, was never reached. 25 s: a film or a channel that works starts in a few.
sub onStartTimeout()
    if m.item = invalid or m.started then return
    a = m.attempts[m.attemptIndex]
    m.attemptLog.push(scrub(a.how + ": não abriu em 25 s"))
    m.video.control = "stop"
    if m.attemptIndex < m.attempts.Count() - 1
        m.attemptIndex = m.attemptIndex + 1
        startAttempt()
        return
    end if
    reportFailure("não abriu")
    showPlayerError("Esse vídeo não abriu. Pode ser um formato que esta Roku não toca, ou a internet. Tente de novo ou outro título.")
end sub

sub onVideoState()
    state = m.video.state
    if m.item = invalid then return
    if state = "playing"
        m.startTimer.control = "stop"
        m.started = true
        showBuffering(false)
        m.playerCenter.visible = false
        paintPlayerInfo()
        showOverlay(true)
    else if state = "paused"
        m.playerCenter.uri = "pkg:/images/play_big.png"
        m.playerCenter.visible = true
        paintPlayerInfo()
        showOverlay(false)
    else if state = "buffering"
        showBuffering(true)
    else if state = "error"
        failedAttempt()
    else if state = "finished"
        if m.item.kind = "live"
            ' A channel never ends: before it played, this way failed (the next one is tried); after, it dropped
            ' (it's opened again once, then the reason).
            if not m.started
                failedAttempt()
            else if not m.retriedMid
                m.retriedMid = true
                m.attemptLog.push("o canal caiu")
                startAttempt()
            else
                m.attemptLog.push("o canal caiu de novo")
                reportFailure("canal parou")
                showPlayerError("O canal parou de transmitir. Tente de novo em instantes ou troque de canal.")
            end if
            return
        end if
        d = m.video.duration
        if d > 0 then rememberPlay(m.item, d, d)
        n = m.item.nextEp
        if n <> invalid and m.detailData <> invalid and n.si <> invalid
            playEpisode(n.si, n.ei, 0)
        else
            closePlayer()
        end if
    end if
end sub

' One way didn't play: the next one, the same one again once from where it was (a hiccup mid-film), or the reason.
sub failedAttempt()
    m.startTimer.control = "stop"
    a = m.attempts[m.attemptIndex]
    msg = m.video.errorMsg
    detail = ""
    if m.video.hasField("errorStr") then detail = m.video.errorStr
    m.attemptLog.push(scrub(a.how + ": " + m.video.errorCode.ToStr() + " " + msg + " " + detail))
    if not m.started and m.attemptIndex < m.attempts.Count() - 1
        m.attemptIndex = m.attemptIndex + 1
        startAttempt()
        return
    end if
    if m.started and not m.retriedMid
        m.retriedMid = true
        m.item.start = m.lastPosition
        startAttempt()
        return
    end if
    reason = explain(msg + " " + detail)
    reportFailure(reason)
    showPlayerError(reason)
end sub

' The Roku's error, in words a viewer can act on.
function explain(what as string) as string
    all = LCase(what)
    if Instr(1, all, "404") > 0 then return "Esse vídeo não está mais no servidor da lista."
    if Instr(1, all, "403") > 0 or Instr(1, all, "401") > 0 or Instr(1, all, "458") > 0 then return "O painel da lista recusou o vídeo. A conta pode ter vencido ou já estar aberta em outras telas."
    if Instr(1, all, "codec") > 0 or Instr(1, all, "unsupported") > 0 or Instr(1, all, "decod") > 0 then return "Esse vídeo usa um formato que esta Roku não toca."
    if m.item <> invalid and m.item.kind = "live" then return "O canal não está transmitindo agora. Tente outro canal ou de novo em instantes."
    return "Não deu pra abrir esse vídeo agora. Confira a internet da Roku e tente de novo."
end function

' The list's login out of what goes to the server.
function scrub(value as string) as string
    l = currentList()
    out = value
    if l <> invalid
        for each secret in [text(l.senha), text(l.usuario)]
            if Len(secret) > 2 then out = out.Replace(secret, "-")
        end for
    end if
    return out
end function

sub reportFailure(reason as string)
    di = CreateObject("roDeviceInfo")
    body = { what: "roku-player", live: m.item.kind = "live", started: m.started, reason: reason, ext: text(m.item.ext), attempts: m.attemptLog, ua: "Roku " + di.GetModel() }
    ask("report", m.server + "api/report", { method: "POST", body: FormatJson(body), timeout: 10 })
end sub

' ---- The overlay ------------------------------------------------------------------------------------------------

sub paintPlayerInfo()
    item = m.item
    live = item.kind = "live"
    m.playerTitle.text = text(item.title)
    m.playerSub.text = text(item.subtitle)
    m.vodBar.visible = not live
    m.liveTag.visible = live
    m.playerClock.text = m.clock.text
    clearChildren(m.hints)
    x = 0
    okLabel = "Pausar"
    if m.video.state = "paused" then okLabel = "Continuar"
    x = hint(x, ["OK"], okLabel)
    if live
        x = hint(x, ["up", "down"], "Trocar de canal")
    else
        x = hint(x, ["left", "right"], "10 segundos")
    end if
    paintNext()
    paintBar()
end sub

' A remote hint: key caps (a word or an arrow) and what they do; returns where the next one goes.
function hint(x as integer, caps as object, label as string) as integer
    for each c in caps
        cap = m.hints.createChild("Poster")
        cap.uri = "pkg:/images/kbd.9.png"
        cap.translation = [x, 0]
        cap.height = 40
        if c = "OK"
            cap.width = 52
            l = m.hints.createChild("Label")
            l.font = brandFont(18, "mono")
            l.text = "OK"
            l.color = "0xEDEDF0FF"
            l.translation = [x, 0]
            l.width = 52
            l.height = 40
            l.horizAlign = "center"
            l.vertAlign = "center"
            x = x + 52 + 8
        else
            cap.width = 44
            icon = m.hints.createChild("Poster")
            icon.uri = "pkg:/images/icon_" + c + ".png"
            icon.translation = [x + 11, 9]
            icon.width = 22
            icon.height = 22
            x = x + 44 + 8
        end if
    end for
    l = m.hints.createChild("Label")
    l.font = brandFont(24, "r")
    l.text = label
    l.color = "0xC8C8D0FF"
    l.translation = [x + 4, 0]
    l.height = 40
    l.vertAlign = "center"
    return Int(x + 4 + l.boundingRect().width + 44)
end function

' "A seguir  E4 · Título" at the bottom right (Down puts the focus on it, OK plays it).
sub paintNext()
    clearChildren(m.nextPill)
    n = invalid
    if m.item <> invalid then n = m.item.nextEp
    m.nextPill.visible = n <> invalid
    if n = invalid then return
    ring = m.nextPill.createChild("Poster")
    ring.uri = "pkg:/images/ring_pill_sm.9.png"
    ring.visible = m.nextFocused
    bg = m.nextPill.createChild("Poster")
    bg.uri = "pkg:/images/pill_glass_sm.9.png"
    bg.height = 60
    a = m.nextPill.createChild("Label")
    a.font = brandFont(24, "r")
    a.color = "0x9A9AA6FF"
    a.text = "A seguir"
    a.translation = [28, 0]
    a.height = 60
    a.vertAlign = "center"
    b = m.nextPill.createChild("Label")
    b.font = brandFont(24, "b")
    b.color = "0xEDEDF0FF"
    b.text = n.ep + "  ·  " + n.title
    b.translation = [Int(28 + a.boundingRect().width + 12), 0]
    b.height = 60
    b.vertAlign = "center"
    if b.boundingRect().width > 560 then b.width = 560
    w = Int(28 + a.boundingRect().width + 12 + b.boundingRect().width + 28)
    bg.width = w
    ring.translation = [-9, -9]
    ring.width = w + 18
    ring.height = 78
    m.nextPill.translation = [1824 - w, 952]
end sub

sub paintBar()
    if m.item = invalid or m.item.kind = "live" then return
    d = m.video.duration
    now = m.video.position
    if m.seekTarget <> invalid then now = m.seekTarget
    if not m.started and m.item.start <> invalid and m.item.start > now then now = m.item.start
    f = 0
    if d > 0 then f = now / d
    if f > 1 then f = 1
    if f < 0 then f = 0
    m.seekFill.width = Int(1728 * f)
    m.seekThumb.translation = [96 + Int(1728 * f) - 14, 896]
    m.timeNow.text = clockOf(now)
    if d > 0 then m.timeEnd.text = clockOf(d) else m.timeEnd.text = ""
end sub

sub onVideoPosition()
    if m.started then m.lastPosition = m.video.position
    if m.overlay.visible then paintBar()
end sub

sub showOverlay(autoHide as boolean)
    m.overlay.visible = true
    m.playerClock.text = m.clock.text
    paintBar()
    m.overlayTimer.control = "stop"
    if autoHide then m.overlayTimer.control = "start"
end sub

sub hideOverlay()
    if m.video.state = "playing" and not m.playerError.visible and not m.nextFocused and m.seekTarget = invalid then m.overlay.visible = false
end sub

sub showBuffering(on as boolean)
    m.buffering.visible = on
    if on
        m.bufferLabel.text = "Carregando…"
        m.spin.control = "start"
    else if not m.loading.visible
        m.spin.control = "stop"
    end if
end sub

' ---- Seeking -----------------------------------------------------------------------------------------------------

' Left/Right add up (10 s a press, a minute with the rewind/forward keys) and the jump happens once they stop.
sub seekBy(delta as integer)
    if m.item.kind = "live" then return
    d = m.video.duration
    if d <= 0 then return
    if m.seekTarget = invalid then m.seekTarget = m.video.position
    m.seekTarget = m.seekTarget + delta
    if m.seekTarget < 0 then m.seekTarget = 0
    if m.seekTarget > d - 5 then m.seekTarget = d - 5
    showOverlay(false)
    m.seekTimer.control = "stop"
    m.seekTimer.control = "start"
end sub

sub applySeek()
    if m.seekTarget = invalid then return
    m.video.seek = m.seekTarget
    m.seekTarget = invalid
    showOverlay(true)
end sub

' ---- Channels -------------------------------------------------------------------------------------------------------

' A channel, and its neighbours (the category it was picked from) for Up and Down.
sub playChannel(node as object, siblings as dynamic)
    m.zapList = []
    m.zapIndex = 0
    if siblings <> invalid
        for i = 0 to siblings.getChildCount() - 1
            c = siblings.getChild(i)
            if c.hasField("kind") and c.kind = "live"
                if c.itemId = node.itemId then m.zapIndex = m.zapList.Count()
                m.zapList.push({ id: c.itemId, title: c.title, img: c.HDPosterUrl })
            end if
        end for
    end if
    if m.zapList.Count() = 0 then m.zapList.push({ id: node.itemId, title: node.title, img: node.HDPosterUrl })
    playZap()
end sub

sub playZap()
    c = m.zapList[m.zapIndex]
    play({ kind: "live", id: c.id, title: c.title, subtitle: "", img: c.img, ext: "m3u8" })
end sub

sub zap(direction as integer)
    n = m.zapList.Count()
    if n < 2 then return
    m.zapIndex = (m.zapIndex + direction + n) mod n
    playZap()
end sub

' ---- The remote and leaving ----------------------------------------------------------------------------------------

function playerKey(key as string) as boolean
    if m.playerError.visible then return errorKey(key)
    if key = "back"
        closePlayer()
        return true
    end if
    live = m.item.kind = "live"
    if key = "OK" or key = "play"
        if m.nextFocused and key = "OK"
            playNext()
            return true
        end if
        if m.video.state = "paused"
            m.video.control = "resume"
        else if m.video.state = "playing"
            m.video.control = "pause"
        end if
        showOverlay(true)
    else if key = "left" or key = "replay"
        seekBy(-10)
    else if key = "right"
        seekBy(10)
    else if key = "rewind"
        seekBy(-60)
    else if key = "fastforward"
        seekBy(60)
    else if key = "up"
        if live
            zap(-1)
        else
            m.nextFocused = false
            paintNext()
            showOverlay(true)
        end if
    else if key = "down"
        if live
            zap(1)
        else
            m.nextFocused = m.item.nextEp <> invalid
            paintNext()
            showOverlay(not m.nextFocused)
        end if
    else
        showOverlay(true)
    end if
    return true
end function

sub playNext()
    n = m.item.nextEp
    if n = invalid or m.detailData = invalid then return
    savePosition()
    playEpisode(n.si, n.ei, 0)
end sub

' Where it was, for Continuar assistindo (every 15 s, and when leaving).
sub savePosition()
    if m.item = invalid or m.item.kind = "live" or not m.started then return
    d = m.video.duration
    now = m.video.position
    if d > 0 and now > 0 then rememberPlay(m.item, now, d)
end sub

sub closePlayer()
    savePosition()
    m.video.control = "stop"
    m.video.content = invalid
    m.saveTimer.control = "stop"
    m.overlayTimer.control = "stop"
    m.seekTimer.control = "stop"
    m.startTimer.control = "stop"
    m.player.visible = false
    m.playerError.visible = false
    showBuffering(false)
    m.item = invalid
    back = m.beforePlayer
    if back = invalid or back = "" or back = "video" then back = "rail"
    m.zone = back
    if m.page = "home" then refreshContinue()
    if m.page = "detail" and m.detailData <> invalid then fillDetail(m.detailData)
    focusZone(back)
end sub

' ---- When it doesn't play ------------------------------------------------------------------------------------------

sub showPlayerError(reason as string)
    m.video.control = "stop"
    showBuffering(false)
    m.overlay.visible = false
    m.errorText.text = reason
    specs = [{ label: "Tentar de novo", icon: "restart", primary: true }, { label: "Voltar", icon: "" }]
    m.errorButtonsList = makeButtons(m.errorButtons, specs)
    w = 0
    for each b in m.errorButtonsList
        w = w + b.width + 22
    end for
    m.errorButtons.translation = [Int((1920 - (w - 22)) / 2), 640]
    m.errorIndex = 0
    paintButtons(m.errorButtonsList, 0, true)
    m.playerError.visible = true
end sub

function errorKey(key as string) as boolean
    if key = "left" or key = "right"
        m.errorIndex = moveAlong(m.errorButtonsList, m.errorIndex, key)
        paintButtons(m.errorButtonsList, m.errorIndex, true)
    else if key = "OK" and m.errorIndex = 0
        item = m.item
        item.start = m.lastPosition
        play(item)
    else if key = "OK" or key = "back"
        closePlayer()
    else if (key = "up" or key = "down") and m.item <> invalid and m.item.kind = "live"
        m.playerError.visible = false
        if key = "up" then zap(-1) else zap(1)
    end if
    return true
end function
