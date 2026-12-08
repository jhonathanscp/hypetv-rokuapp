' The player (prints/roku-6-player.png): the Roku's Video with the app's own overlay (the title, the coral bar,
' the remote's hints, "A seguir"), from where it stopped. A film or an episode plays straight from the list's panel,
' as any IPTV app; when that fails it goes through the HypeTv server (api/stream, or for a developer's list the
' server's own address without its CDN). A channel plays as HLS (.m3u8: a Roku plays no bare MPEG-TS), and Up/Down
' change it. What went wrong is said in words, and reported to the server (api/report) without the login.

sub setupPlayer()
    for each id in ["player", "videoFrame", "video", "overlay", "playerTitle", "playerSub", "playerEpg", "playerClock", "playerCenter", "vodBar", "timeNow", "timeEnd", "seekFill", "seekThumb", "liveTag", "liveLabel", "hints", "epPill", "nextPill", "pauseDimmer", "pauseDimClock", "pauseDimHint", "statsPanel", "statsTitle", "statsBody", "trackPanel", "trackPanelBg", "trackHeading", "trackRows", "trackHint", "skipIntroPill", "nextCountdown", "nextCountTitle", "nextCountSub", "nextCountHint", "guidePanel", "guideTitle", "guideTabs", "guideRows", "guideEpgSep", "guideEpgNow", "guideEpgNext", "guideHint", "epDrawerPanel", "epDrawerTitle", "epDrawerSeasons", "epDrawerRows", "epDrawerHint", "buffering", "bufferLabel", "playerError", "errorTitle", "errorText", "errorButtons", "overlayTimer", "seekTimer", "saveTimer", "startTimer", "stallTimer", "reconnectTimer", "sleepTimer", "epgTimer", "guideEpgTimer", "pauseDimTimer"]
        m[id] = m.top.findNode(id)
    end for
    m.playerTitle.font = brandFont(52, "b")
    m.playerSub.font = brandFont(28, "r")
    m.playerEpg.font = brandFont(22, "r")
    m.playerClock.font = brandFont(30, "r")
    m.pauseDimClock.font = brandFont(72, "b")
    m.pauseDimHint.font = brandFont(28, "r")
    m.timeNow.font = brandFont(28, "r")
    m.timeEnd.font = brandFont(28, "r")
    m.liveLabel.font = brandFont(26, "b")
    m.bufferLabel.font = brandFont(26, "r")
    m.errorTitle.font = brandFont(44, "b")
    m.errorText.font = brandFont(28, "r")
    m.statsTitle.font = brandFont(22, "b")
    m.statsBody.font = brandFont(20, "mono")
    m.trackHeading.font = brandFont(34, "b")
    m.trackHint.font = brandFont(20, "r")
    m.nextCountTitle.font = brandFont(22, "b")
    m.nextCountSub.font = brandFont(24, "b")
    m.nextCountHint.font = brandFont(20, "r")
    m.guideTitle.font = brandFont(32, "b")
    m.guideEpgNow.font = brandFont(22, "b")
    m.guideEpgNext.font = brandFont(20, "r")
    m.guideHint.font = brandFont(20, "r")
    m.epDrawerTitle.font = brandFont(32, "b")
    m.epDrawerHint.font = brandFont(20, "r")
    m.video.SetCertificatesFile("common:/certs/ca-bundle.crt")
    m.video.InitClientCertificates()
    if m.video.hasField("asyncStopSemantics") then m.video.asyncStopSemantics = true
    if m.video.hasField("enableDecoderStats") then m.video.enableDecoderStats = true
    m.video.notificationInterval = 1
    m.video.observeField("state", "onVideoState")
    m.video.observeField("position", "onVideoPosition")
    if m.video.hasField("bufferingStatus") then m.video.observeField("bufferingStatus", "onBufferingStatus")
    if m.video.hasField("streamInfo") then m.video.observeField("streamInfo", "onStreamInfo")
    m.overlayTimer.observeField("fire", "hideOverlay")
    m.seekTimer.observeField("fire", "applySeek")
    m.saveTimer.observeField("fire", "savePosition")
    m.startTimer.observeField("fire", "onStartTimeout")
    m.stallTimer.observeField("fire", "onStallTick")
    m.reconnectTimer.observeField("fire", "onReconnectFire")
    m.sleepTimer.observeField("fire", "onSleepTick")
    m.epgTimer.observeField("fire", "onEpgTimerFire")
    m.guideEpgTimer.observeField("fire", "onGuideEpgTimerFire")
    m.pauseDimTimer.observeField("fire", "onPauseDimFire")
    m.item = invalid
    m.seekTarget = invalid
    m.nextFocused = false
    m.epPillFocused = false
    m.errorIndex = 0
    m.errorButtonsList = []
    m.pendingStart = false
    m.reconnecting = false
    m.finishedHandled = false
    m.recoverCount = 0
    m.stableSeconds = 0
    m.stallSeconds = 0
    m.lastTickPos = -1
    m.altAttempt = invalid
    m.errorAltAttempt = invalid
    m.bufferPrefix = "Carregando…"
    m.rebufferCount = 0
    m.lastBufferPct = 0
    m.prebufferedKey = ""
    m.trackIndex = 0
    m.trackItems = []
    m.sleepMinutes = 0
    m.zoomMode = "normal"
    m.skipIntroFocused = false
    m.introSkipped = false
    m.nextAutoCancelled = false
    m.guideFilter = 0
    m.guideItems = []
    m.guideIndex = 0
    m.guideScroll = 0
    m.epDrawerSeason = 0
    m.epDrawerIndex = 0
    m.epDrawerScroll = 0
    m.epgCache = {}
    m.epgCacheOrder = []
    m.epgPending = {}
    m.epgReqSeq = 0
    m.prevLiveItem = invalid
    m.prevLiveZapList = invalid
    m.prevLiveZapIndex = 0
    m.lastLiveItem = invalid
    m.lastLiveZapList = invalid
    m.lastLiveZapIndex = 0
    m.liveRecallNotice = ""
end sub

' What `item` is ({ kind, id, ext, title, subtitle, img, start, … }), from `start` seconds.
' Core player timers stopped together whenever a playback (re)starts or fails outright (play/showPlayerError).
sub plyStopCoreTimers()
    m.stallTimer.control = "stop"
    m.reconnectTimer.control = "stop"
    m.startTimer.control = "stop"
    m.epgTimer.control = "stop"
    m.guideEpgTimer.control = "stop"
end sub

sub plyHideJumpPanels()
    m.trackPanel.visible = false
    m.guidePanel.visible = false
    m.epDrawerPanel.visible = false
    m.epPill.visible = false
    m.skipIntroPill.visible = false
    m.nextCountdown.visible = false
end sub

' Live only: the channel being left becomes the Recall target; this one becomes the last live channel.
sub plyRememberLiveSwitch(item as object)
    if item.kind = "live"
        if m.lastLiveItem <> invalid and text(m.lastLiveItem.id) <> text(item.id)
            m.prevLiveItem = m.lastLiveItem
            m.prevLiveZapList = m.lastLiveZapList
            m.prevLiveZapIndex = m.lastLiveZapIndex
        end if
        m.lastLiveItem = item
        m.lastLiveZapList = m.zapList
        m.lastLiveZapIndex = m.zapIndex
        saveLastLive(item)
        rememberRecentLive(item)
    end if
end sub

' A fresh playback: routes, counters and every jump panel back to their starting state.
sub plyResetPlaybackState(item as object, overrideAttempt as dynamic)
    m.item = item
    if item.kind = "live" and m.sleepMinutes = -1 then m.sleepMinutes = 0
    m.attempts = attemptsFor(item, overrideAttempt)
    m.attemptIndex = 0
    m.attemptLog = []
    m.started = false
    m.pendingStart = false
    m.reconnecting = false
    m.finishedHandled = false
    m.recoverCount = 0
    m.stableSeconds = 0
    m.stallSeconds = 0
    m.lastTickPos = -1
    m.rebufferCount = 0
    m.lastBufferPct = 0
    m.lastPosition = 0
    if item.start <> invalid and item.start > 0 then m.lastPosition = Int(item.start)
    m.seekTarget = invalid
    m.nextFocused = false
    m.epPillFocused = false
    m.skipIntroFocused = false
    m.introSkipped = false
    m.nextAutoCancelled = false
    m.errorAltAttempt = invalid
    plyHideJumpPanels()
    applyVideoZoom("normal")
    m.statsPanel.visible = (m.prefs <> invalid and m.prefs.stats = true)
end sub

sub play(item as object, overrideAttempt = invalid as dynamic)
    if m.zone <> "video" then m.beforePlayer = m.zone
    plyStopCoreTimers()
    stopPauseDimmer()
    m.liveRecallNotice = ""
    plyRememberLiveSwitch(item)
    plyResetPlaybackState(item, overrideAttempt)
    m.player.visible = true
    m.playerError.visible = false
    m.playerCenter.visible = false
    m.zone = "video"
    m.remote.setFocus(true)
    paintPlayerInfo()
    paintStats()
    showOverlay(false)
    m.saveTimer.control = "start"
    if m.attempts.Count() = 0
        ext = LCase(text(item.ext))
        showPlayerError("Esse vídeo é ." + ext + ", um formato que a Roku não toca. Tente outra versão do título, se a lista tiver.")
        return
    end if
    m.stallTimer.control = "start"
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

function plyNormalizeBaseUrl(rawBase as string) as string
    base = rawBase
    while Right(base, 1) = "/"
        base = Left(base, Len(base) - 1)
    end while
    if Instr(1, base, "://") = 0 then base = "http://" + base
    return base
end function

' The relay/VPS attempt beside the direct one; invalid when a developer list is live (it has only the direct route).
function plyServerAttemptFor(item as object, directUrl as string, fmt as string, ownList as boolean) as dynamic
    if ownList
        if item.kind <> "live" then return { url: directUrl + "?via=vps", format: fmt, how: "servidor", isDirect: false }
        return invalid
    end if
    relay = m.server + "api/stream?u=" + esc(directUrl)
    if item.kind = "live" then relay = relay + "&live=1"
    return { url: relay, format: fmt, how: "servidor", isDirect: false }
end function

function plyRoutePrefFor(item as object) as string
    if m.prefs = invalid then return "auto"
    if item.kind = "live" then return text(m.prefs.liveRoute)
    return text(m.prefs.vodRoute)
end function

' Where to play from, respecting Settings (prefs) or an emergency override from playerError.
function attemptsFor(item as object, overrideAttempt = invalid as dynamic) as object
    m.altAttempt = invalid
    l = currentList()
    if l = invalid then return []
    base = plyNormalizeBaseUrl(text(l.servidor))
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
    directAttempt = { url: direct, format: format, how: "direto", isDirect: true }
    serverAttempt = plyServerAttemptFor(item, direct, format, own)
    if overrideAttempt <> invalid
        if overrideAttempt.isDirect = true
            m.altAttempt = serverAttempt
        else
            m.altAttempt = directAttempt
        end if
        return [overrideAttempt]
    end if
    routePref = plyRoutePrefFor(item)
    if routePref = "direto"
        m.altAttempt = serverAttempt
        return [directAttempt]
    end if
    if routePref = "servidor" and serverAttempt <> invalid
        m.altAttempt = directAttempt
        return [serverAttempt]
    end if
    out = [directAttempt]
    if serverAttempt <> invalid then out.push(serverAttempt)
    return out
end function

sub setContentField(node as object, name as string, value as dynamic)
    if node = invalid then return
    if node.hasField(name)
        node[name] = value
    else
        aa = {}
        aa[name] = value
        node.addFields(aa)
    end if
end sub

function watchdogConfig() as object
    wd = "balanced"
    if m.prefs <> invalid and text(m.prefs.watchdog) <> "" then wd = text(m.prefs.watchdog)
    if wd = "fast" then return { liveStart: 8, vodStart: 14, liveStall: 8, vodStall: 12 }
    if wd = "tolerant" then return { liveStart: 20, vodStart: 30, liveStall: 18, vodStall: 25 }
    return { liveStart: 12, vodStart: 22, liveStall: 12, vodStall: 18 }
end function

function autoNextEnabled() as boolean
    if m.prefs <> invalid and m.prefs.autoNext = false then return false
    return true
end function

function skipIntroSeconds() as integer
    if m.prefs <> invalid and m.prefs.skipIntroSec <> invalid then return numberOf(m.prefs.skipIntroSec)
    return 85
end function

function overlayDuration() as integer
    if m.prefs <> invalid and numberOf(m.prefs.overlaySec) > 0 then return numberOf(m.prefs.overlaySec)
    return 4
end function

function prebufferKeyOf(item as object, a as object) as string
    startSec = 0
    if item.start <> invalid and item.start > 0 then startSec = Int(item.start)
    return text(item.kind) + ":" + text(item.id) + ":" + startSec.ToStr() + ":" + a.url
end function

function buildAttemptContent(item as object, a as object) as object
    c = CreateObject("roSGNode", "ContentNode")
    c.url = a.url
    c.streamFormat = a.format
    c.title = text(item.title)
    c.live = item.kind = "live"
    start = item.start
    if item.kind <> "live" and start <> invalid and start > 10 then c.PlayStart = Int(start) - 3
    if a.format = "hls"
        setContentField(c, "SwitchingStrategy", "full-adaptation")
        if m.prefs <> invalid and numberOf(m.prefs.maxBw) > 0
            setContentField(c, "MaxBandwidth", numberOf(m.prefs.maxBw))
        end if
    end if
    if a.isDirect = true and m.prefs <> invalid and m.prefs.ua = "iptv"
        setContentField(c, "HttpHeaders", ["User-Agent: Lavf/58.76.100"])
    end if
    return c
end function

sub prebufferItem(item as object)
    if item = invalid or m.zone = "video" or m.prefs = invalid or m.prefs.prebuffer <> true then return
    if m.video.state = "stopping" then return
    attempts = attemptsFor(item)
    if attempts.Count() = 0 then return
    a = attempts[0]
    key = prebufferKeyOf(item, a)
    if m.prebufferedKey = key and m.video.content <> invalid then return
    m.prebufferedKey = key
    m.video.content = buildAttemptContent(item, a)
    m.video.control = "prebuffer"
end sub

sub stopPrebuffer()
    m.prebufferedKey = ""
    if m.zone <> "video" and m.video <> invalid and m.video.content <> invalid
        m.video.control = "stop"
        m.video.content = invalid
    end if
end sub

sub startAttempt()
    if m.item = invalid or m.attempts = invalid or m.attemptIndex >= m.attempts.Count() then return
    if m.video.state = "stopping"
        m.pendingStart = true
        return
    end if
    m.pendingStart = false
    launchAttempt()
end sub

sub launchAttempt()
    if m.item = invalid or m.attempts = invalid or m.attemptIndex >= m.attempts.Count() then return
    a = m.attempts[m.attemptIndex]
    wantKey = prebufferKeyOf(m.item, a)
    usePrebuffered = (m.prebufferedKey <> "" and m.prebufferedKey = wantKey and m.video.content <> invalid and m.video.state <> "error" and m.video.state <> "stopped" and m.video.state <> "stopping")
    m.prebufferedKey = ""
    if not usePrebuffered
        m.video.content = buildAttemptContent(m.item, a)
    end if
    wd = watchdogConfig()
    if m.item.kind = "live"
        m.startTimer.duration = wd.liveStart
    else
        m.startTimer.duration = wd.vodStart
    end if
    m.stallSeconds = 0
    m.video.control = "play"
    prefix = "Carregando…"
    if m.recoverCount > 0 then prefix = "Reconectando (" + m.recoverCount.ToStr() + "/3)…"
    showBuffering(true, prefix)
    m.startTimer.control = "stop"
    m.startTimer.control = "start"
    if m.statsPanel.visible then paintStats()
end sub

sub onBufferingStatus()
    if m.item = invalid then return
    bs = m.video.bufferingStatus
    if type(bs) = "roAssociativeArray" and bs.percentage <> invalid
        pct = Int(bs.percentage)
        m.lastBufferPct = pct
        if m.buffering.visible and pct > 0 and pct <= 100 then m.bufferLabel.text = m.bufferPrefix + " " + pct.ToStr() + "%"
    else
        m.lastBufferPct = 0
    end if
    if m.statsPanel.visible then paintStats()
end sub

sub onStreamInfo()
    if m.item <> invalid and m.statsPanel.visible then paintStats()
end sub

sub onStallTick()
    if m.item = invalid or m.playerError.visible or not m.started or m.reconnecting then return
    state = m.video.state
    if state = "paused" or state = "stopped" or state = "stopping" then return
    wd = watchdogConfig()
    limit = wd.vodStall
    if m.item.kind = "live" then limit = wd.liveStall
    if state = "buffering"
        m.stableSeconds = 0
        m.stallSeconds = m.stallSeconds + 2
    else if state = "playing"
        curPos = m.video.position
        frozen = false
        if m.item.kind = "live"
            if m.lastTickPos > 0 and curPos <= m.lastTickPos then frozen = true
        else
            if m.lastTickPos >= 0 and curPos <= m.lastTickPos then frozen = true
        end if
        if frozen
            m.stableSeconds = 0
            m.stallSeconds = m.stallSeconds + 2
        else
            m.stallSeconds = 0
            if curPos > 0 then m.lastTickPos = curPos
            m.stableSeconds = m.stableSeconds + 2
            if m.stableSeconds >= 45 then m.recoverCount = 0
        end if
    end if
    if m.stallSeconds >= limit
        m.stallSeconds = 0
        a = m.attempts[m.attemptIndex]
        m.attemptLog.push(scrub(a.how + ": travou por " + limit.ToStr() + " s"))
        m.video.control = "stop"
        recoverMidPlayback("O vídeo travou durante a reprodução. Confira a conexão ou tente outra rota.")
        return
    end if
    if m.statsPanel.visible then paintStats()
end sub

sub recoverMidPlayback(fallbackReason as string)
    if m.item = invalid then return
    m.startTimer.control = "stop"
    if m.recoverCount < 3
        m.recoverCount = m.recoverCount + 1
        if m.attempts.Count() > 1 then m.attemptIndex = (m.attemptIndex + 1) mod m.attempts.Count()
        if m.item.kind <> "live" and m.lastPosition > 0 then m.item.start = m.lastPosition
        delays = [1.5, 3.0, 5.0]
        delay = delays[m.recoverCount - 1]
        m.reconnecting = true
        m.stallSeconds = 0
        m.lastTickPos = -1
        showBuffering(true, "Reconectando (" + m.recoverCount.ToStr() + "/3)…")
        m.reconnectTimer.control = "stop"
        m.reconnectTimer.duration = delay
        m.reconnectTimer.control = "start"
        return
    end if
    reportFailure(fallbackReason)
    showPlayerError(fallbackReason)
end sub

sub onReconnectFire()
    m.reconnecting = false
    if m.item = invalid or m.playerError.visible then return
    m.stallSeconds = 0
    startAttempt()
end sub

' A way that never starts counts as failed, and the next one is tried: a Roku can sit buffering for good without ever
' saying "error", so the timeout forces fallback to the next route.
sub onStartTimeout()
    if m.item = invalid then return
    a = m.attempts[m.attemptIndex]
    secs = Int(m.startTimer.duration)
    m.attemptLog.push(scrub(a.how + ": não abriu em " + secs.ToStr() + " s"))
    m.video.control = "stop"
    if not m.started and m.attemptIndex < m.attempts.Count() - 1
        m.attemptIndex = m.attemptIndex + 1
        startAttempt()
        return
    end if
    if m.started
        recoverMidPlayback("A reconexão demorou demais. Tente de novo ou use outra rota.")
        return
    end if
    reportFailure("não abriu")
    showPlayerError("Esse vídeo não abriu. Pode ser um formato que esta Roku não toca, a rota escolhida ou a internet.")
end sub

sub plyHandlePlayingState()
    m.startTimer.control = "stop"
    stopPauseDimmer()
    m.started = true
    m.reconnecting = false
    m.stallSeconds = 0
    m.lastBufferPct = 0
    showBuffering(false)
    m.playerCenter.visible = false
    paintPlayerInfo()
    updateVodPrompts()
    if m.statsPanel.visible then paintStats()
    showOverlay(true)
    if m.item.kind = "live" and supportsXtreamApi(currentList())
        if epgCacheGet(text(m.item.id)) = invalid
            m.epgTimer.control = "stop"
            m.epgTimer.control = "start"
        end if
    end if
end sub

sub plyHandlePausedState()
    m.playerCenter.uri = "pkg:/images/play_big.png"
    m.playerCenter.visible = true
    stopPauseDimmer()
    m.pauseDimTimer.control = "start"
    paintPlayerInfo()
    showOverlay(false)
end sub

sub plyHandleBufferingState()
    stopPauseDimmer()
    if m.started and not m.reconnecting then m.rebufferCount = m.rebufferCount + 1
    prefix = "Carregando…"
    if m.recoverCount > 0 and m.reconnecting then prefix = "Reconectando (" + m.recoverCount.ToStr() + "/3)…"
    showBuffering(true, prefix)
    if m.statsPanel.visible then paintStats()
end sub

sub plyHandleFinishedState()
    stopPauseDimmer()
    if m.item.kind = "live"
        if not m.started
            failedAttempt()
        else
            m.attemptLog.push("o canal caiu")
            recoverMidPlayback("O canal parou de transmitir. Tente de novo em instantes ou troque de canal.")
        end if
        return
    end if
    m.finishedHandled = true
    d = m.video.duration
    if d > 0 then rememberPlay(m.item, d, d)
    n = m.item.nextEp
    if n <> invalid and m.detailData <> invalid and n.si <> invalid and autoNextEnabled() and not m.nextAutoCancelled and m.sleepMinutes <> -1
        playEpisode(n.si, n.ei, 0)
    else
        closePlayer()
    end if
end sub

sub onVideoState()
    state = m.video.state
    if m.item = invalid
        if state = "error" then m.prebufferedKey = ""
        return
    end if
    if state = "stopped"
        if m.pendingStart
            m.pendingStart = false
            launchAttempt()
        end if
        return
    end if
    if state = "playing"
        plyHandlePlayingState()
    else if state = "paused"
        plyHandlePausedState()
    else if state = "buffering"
        plyHandleBufferingState()
    else if state = "error"
        stopPauseDimmer()
        failedAttempt()
    else if state = "finished"
        plyHandleFinishedState()
    end if
end sub

' One way didn't play: the next one before start, or backoff recovery mid-playback.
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
    reason = explain(msg + " " + detail)
    if m.started
        recoverMidPlayback(reason)
        return
    end if
    reportFailure(reason)
    showPlayerError(reason)
end sub

' The Roku's error, in words a viewer can act on.
function explain(what as string) as string
    all = LCase(what)
    if Instr(1, all, "404") > 0 then return "Esse vídeo não está mais no servidor da lista."
    if Instr(1, all, "403") > 0 or Instr(1, all, "401") > 0 or Instr(1, all, "458") > 0 then return "O painel da lista recusou o vídeo. A conta pode ter vencido ou já estar aberta em outras telas."
    if Instr(1, all, "codec") > 0 or Instr(1, all, "unsupported") > 0 or Instr(1, all, "decod") > 0
        caps = deviceVideoCaps()
        if not caps.hevc8 and not caps.hevc10
            return "Esse vídeo usa um formato (como 4K/HEVC) que esta Roku não decodifica. Tente uma versão 1080p na lista."
        end if
        return "Esse vídeo usa um formato que esta Roku não toca."
    end if
    if m.item <> invalid and m.item.kind = "live" then return "O canal não está transmitindo agora. Tente outro canal ou de novo em instantes."
    return "Não deu pra abrir esse vídeo agora. Confira a internet da Roku e tente de novo."
end function

' The list's login (plain and percent-encoded) out of what goes to the server.
function scrub(value as string) as string
    l = currentList()
    out = value
    if l <> invalid
        for each secret in [text(l.senha), text(l.usuario)]
            if secret <> "" and secret <> "-"
                out = out.Replace(secret, "-")
                encSecret = esc(secret)
                if encSecret <> secret then out = out.Replace(encSecret, "-")
            end if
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

function seekStep() as integer
    if m.prefs <> invalid and m.prefs.seekStep <> invalid and m.prefs.seekStep > 0 then return m.prefs.seekStep
    return 10
end function

function isCurrentFavorite() as boolean
    if m.item = invalid then return false
    favKind = text(m.item.kind)
    favId = text(m.item.id)
    if favKind = "series" and text(m.item.sid) <> "" then favId = text(m.item.sid)
    return isFavorite(favKind, favId)
end function

sub toggleCurrentFavorite()
    if m.item = invalid then return
    favKind = text(m.item.kind)
    favId = text(m.item.id)
    favImg = text(m.item.img)
    favExt = text(m.item.ext)
    if favKind = "series" and text(m.item.sid) <> ""
        favId = text(m.item.sid)
        if m.detailData <> invalid then favImg = firstOf(picture(m.detailData.poster), picture(m.detailData.backdrop))
    end if
    toggleFavorite({ kind: favKind, id: favId, title: text(m.item.title), ext: favExt, img: favImg })
end sub

sub paintPlayerInfo()
    item = m.item
    live = item.kind = "live"
    m.playerTitle.text = text(item.title)
    subText = text(item.subtitle)
    if isCurrentFavorite()
        if subText <> "" then subText = subText + "  ·  "
        subText = subText + "Favorito"
    end if
    if m.sleepMinutes <> 0
        if subText <> "" then subText = subText + "  ·  "
        subText = subText + "Sono: " + sleepLabel()
    end if
    if m.liveRecallNotice <> ""
        if subText <> "" then subText = subText + "  ·  "
        subText = subText + m.liveRecallNotice
    end if
    m.playerSub.text = subText
    if live and m.playerEpg <> invalid
        epg = epgCacheGet(text(item.id))
        if epg <> invalid and (epg.nowText <> "" or epg.nextText <> "")
            epgLines = []
            if epg.nowText <> "" then epgLines.push(epg.nowText)
            if epg.nextText <> "" then epgLines.push(epg.nextText)
            m.playerEpg.text = joinStrings(epgLines, Chr(10))
            m.playerEpg.visible = true
        else
            m.playerEpg.text = ""
            m.playerEpg.visible = false
        end if
    else if m.playerEpg <> invalid
        m.playerEpg.text = ""
        m.playerEpg.visible = false
    end if
    m.vodBar.visible = not live
    m.liveTag.visible = live
    m.playerClock.text = m.clock.text
    clearChildren(m.hints)
    x = 0
    okLabel = "Pausar"
    if m.video.state = "paused" then okLabel = "Continuar"
    x = hint(x, ["OK"], okLabel)
    if live
        x = hint(x, ["left"], "Canais")
        x = hint(x, ["up", "down"], "Trocar")
        x = hint(x, ["right"], "Opções / Azul")
    else
        x = hint(x, ["left", "right"], seekStep().ToStr() + " segundos")
        x = hint(x, ["up"], "Opções / Azul")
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
        if c = "OK" or c = "*"
            capW = 44
            if c = "OK" then capW = 52
            cap.width = capW
            l = m.hints.createChild("Label")
            l.font = brandFont(18, "mono")
            l.text = c
            l.color = "0xEDEDF0FF"
            l.translation = [x, 0]
            l.width = capW
            l.height = 40
            l.horizAlign = "center"
            l.vertAlign = "center"
            x = x + capW + 8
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

function hasEpDrawer() as boolean
    return m.item <> invalid and m.item.kind = "series" and m.detailData <> invalid and m.seasonList <> invalid and m.seasonList.Count() > 0
end function

sub paintEpPill(nextW as integer)
    if m.epPill = invalid then return
    clearChildren(m.epPill)
    if not hasEpDrawer()
        m.epPill.visible = false
        m.epPillFocused = false
        return
    end if
    m.epPill.visible = true
    ring = m.epPill.createChild("Poster")
    ring.uri = "pkg:/images/ring_pill_sm.9.png"
    ring.visible = m.epPillFocused
    bg = m.epPill.createChild("Poster")
    if m.epPillFocused then bg.uri = "pkg:/images/pill_sm.9.png" else bg.uri = "pkg:/images/pill_glass_sm.9.png"
    bg.height = 60
    lbl = m.epPill.createChild("Label")
    lbl.font = brandFont(24, "b")
    lbl.color = hypFocusLabelColor(m.epPillFocused)
    lbl.text = "Episódios"
    lbl.translation = [26, 0]
    lbl.height = 60
    lbl.vertAlign = "center"
    w = Int(26 + lbl.boundingRect().width + 26)
    bg.width = w
    ring.translation = [-9, -9]
    ring.width = w + 18
    ring.height = 78
    rightEdge = 1824
    if nextW > 0 then rightEdge = 1824 - nextW - 16
    m.epPill.translation = [rightEdge - w, 952]
end sub

' "A seguir  E4 · Título" at the bottom right (Down puts the focus on it, OK plays it).
sub paintNext()
    clearChildren(m.nextPill)
    n = invalid
    if m.item <> invalid then n = m.item.nextEp
    m.nextPill.visible = n <> invalid
    if n = invalid
        paintEpPill(0)
        return
    end if
    ring = m.nextPill.createChild("Poster")
    ring.uri = "pkg:/images/ring_pill_sm.9.png"
    ring.visible = m.nextFocused
    bg = m.nextPill.createChild("Poster")
    if m.nextFocused then bg.uri = "pkg:/images/pill_sm.9.png" else bg.uri = "pkg:/images/pill_glass_sm.9.png"
    bg.height = 60
    a = m.nextPill.createChild("Label")
    a.font = brandFont(24, "r")
    if m.nextFocused then a.color = "0x33333DFF" else a.color = "0x9A9AA6FF"
    a.text = "A seguir"
    a.translation = [28, 0]
    a.height = 60
    a.vertAlign = "center"
    b = m.nextPill.createChild("Label")
    b.font = brandFont(24, "b")
    b.color = hypFocusLabelColor(m.nextFocused)
    b.text = n.ep + "  ·  " + n.title
    b.translation = [Int(28 + a.boundingRect().width + 12), 0]
    b.height = 60
    b.vertAlign = "center"
    maxTextW = 560
    if hasEpDrawer() then maxTextW = 420
    if b.boundingRect().width > maxTextW then b.width = maxTextW
    w = Int(28 + a.boundingRect().width + 12 + b.boundingRect().width + 28)
    bg.width = w
    ring.translation = [-9, -9]
    ring.width = w + 18
    ring.height = 78
    m.nextPill.translation = [1824 - w, 952]
    paintEpPill(w)
end sub

function endClockOf(secsLeft as dynamic) as string
    if secsLeft = invalid or secsLeft <= 0 then return ""
    dt = CreateObject("roDateTime")
    dt.FromSeconds(dt.AsSeconds() + Int(secsLeft))
    dt.ToLocalTime()
    return Right("0" + dt.GetHours().ToStr(), 2) + ":" + Right("0" + dt.GetMinutes().ToStr(), 2)
end function

sub paintBar()
    if m.item = invalid or m.item.kind = "live" then return
    d = m.video.duration
    posNow = m.video.position
    if m.seekTarget <> invalid then posNow = m.seekTarget
    if not m.started and m.item.start <> invalid and m.item.start > posNow then posNow = m.item.start
    f = 0
    if d > 0 then f = posNow / d
    if f > 1 then f = 1
    if f < 0 then f = 0
    m.seekFill.width = Int(1728 * f)
    m.seekThumb.translation = [96 + Int(1728 * f) - 14, 896]
    m.timeNow.text = clockOf(posNow)
    if d > 0
        endText = clockOf(d)
        endsAt = endClockOf(d - posNow)
        if endsAt <> "" then endText = endText + "  ·  Termina às " + endsAt
        m.timeEnd.text = endText
    else
        m.timeEnd.text = ""
    end if
end sub

sub onVideoPosition()
    if m.started then m.lastPosition = m.video.position
    if m.overlay.visible then paintBar()
    updateVodPrompts()
end sub

sub showOverlay(autoHide as boolean)
    m.overlay.visible = true
    m.playerClock.text = m.clock.text
    paintBar()
    updateVodPrompts()
    m.overlayTimer.control = "stop"
    m.overlayTimer.duration = overlayDuration()
    if autoHide then m.overlayTimer.control = "start"
end sub

sub hideOverlay()
    if m.video.state = "playing" and not m.playerError.visible and not m.nextFocused and not m.epPillFocused and not m.skipIntroFocused and m.seekTarget = invalid
        m.overlay.visible = false
        m.liveRecallNotice = ""
        if m.skipIntroPill <> invalid then m.skipIntroPill.visible = false
    end if
end sub

sub showBuffering(on as boolean, prefix = "Carregando…" as string)
    m.bufferPrefix = prefix
    m.buffering.visible = on
    if on
        m.bufferLabel.text = prefix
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

sub recallPreviousLiveChannel()
    if m.prevLiveItem = invalid
        m.liveRecallNotice = "Sem canal anterior"
        paintPlayerInfo()
        showOverlay(true)
        return
    end if
    prevItem = m.prevLiveItem
    if m.prevLiveZapList <> invalid then m.zapList = m.prevLiveZapList
    m.zapIndex = m.prevLiveZapIndex
    play(prevItem)
end sub

function friendlyCodec(code as string) as string
    c = LCase(code)
    if c = "" or c = "none" then return "--"
    if Left(c, 4) = "hevc" then return "HEVC"
    if Left(c, 8) = "mpeg4_10" then return "H.264"
    if Left(c, 3) = "vp9" then return "VP9"
    if Left(c, 3) = "aac" then return "AAC"
    if c = "eac3" then return "E-AC3"
    if c = "ac3" then return "AC3"
    return UCase(code)
end function

function formatBitrate(bps as dynamic) as string
    v = numberOf(bps)
    if v <= 0 then return "--"
    if v >= 1000000
        tenths = Int(v / 100000)
        return (tenths \ 10).ToStr() + "." + (tenths mod 10).ToStr() + " Mbps"
    end if
    return Int(v / 1000).ToStr() + " kbps"
end function

sub paintStats()
    if m.statsPanel = invalid or not m.statsPanel.visible or m.item = invalid then return
    routeStr = "--"
    fmtStr = "--"
    if m.attempts <> invalid and m.attemptIndex < m.attempts.Count()
        a = m.attempts[m.attemptIndex]
        if a.isDirect = true then routeStr = "Direto" else routeStr = "Servidor"
        if a.isDirect = true and m.prefs <> invalid and m.prefs.ua = "iptv" then routeStr = routeStr + " (IPTV)"
        fmtStr = UCase(a.format)
    end if
    caps = deviceVideoCaps()
    hdrStr = joinStrings(caps.hdr, "/")
    if hdrStr = "" then hdrStr = "SDR"
    vFmt = "--"
    if m.video.hasField("videoFormat") then vFmt = friendlyCodec(text(m.video.videoFormat))
    aFmt = "--"
    if m.video.hasField("audioFormat") then aFmt = friendlyCodec(text(m.video.audioFormat))
    sBit = "--"
    mBit = "--"
    if m.video.hasField("streamInfo")
        si = m.video.streamInfo
        if type(si) = "roAssociativeArray"
            if si.streamBitrate <> invalid then sBit = formatBitrate(si.streamBitrate)
            if si.measuredBItrate <> invalid then mBit = formatBitrate(si.measuredBItrate)
        end if
    end if
    drops = "0"
    errs = "0"
    if m.video.hasField("decoderStats")
        ds = m.video.decoderStats
        if type(ds) = "roAssociativeArray"
            if ds.frameDropCount <> invalid then drops = numberOf(ds.frameDropCount).ToStr()
            if ds.streamErrorCount <> invalid then errs = numberOf(ds.streamErrorCount).ToStr()
        end if
    end if
    bufStr = m.lastBufferPct.ToStr() + "%"
    if m.video.state = "playing" and m.lastBufferPct = 0 then bufStr = "OK"
    lines = [
        "Rota: " + routeStr + "  |  " + fmtStr,
        "HDMI: " + caps.videoMode + "  |  " + hdrStr,
        "Video: " + vFmt + "  |  Audio: " + aFmt,
        "Bitrate: " + sBit + "  |  Banda: " + mBit,
        "Buffer: " + bufStr + "  |  Rebuffers: " + m.rebufferCount.ToStr(),
        "Rec: " + m.recoverCount.ToStr() + "/3  |  Drops: " + drops + "  |  Erros: " + errs
    ]
    m.statsBody.text = joinStrings(lines, Chr(10))
end sub

' ---- QoL: Sleep timer, Zoom, Skip Intro & Next Countdown ------------------------------------------------------------

function videoZoomModes() as object
    return [
        { id: "normal", label: "Normal (16:9)", sx: 1.0, sy: 1.0 },
        { id: "compact", label: "Reduzido (90%)", sx: 0.9, sy: 0.9 }
    ]
end function

function videoZoomLabel(mode as string) as string
    for each z in videoZoomModes()
        if z.id = mode then return z.label
    end for
    return "Normal (16:9)"
end function

sub applyVideoZoom(mode as string)
    modes = videoZoomModes()
    spec = modes[0]
    for each z in modes
        if z.id = mode
            spec = z
            exit for
        end if
    end for
    m.zoomMode = spec.id
    m.video.translation = [0, 0]
    m.video.width = 1920
    m.video.height = 1080
    if m.videoFrame <> invalid
        m.videoFrame.scaleRotateCenter = [960, 540]
        m.videoFrame.scale = [spec.sx, spec.sy]
    end if
end sub

sub cycleVideoZoom(delta = 1 as integer)
    modes = videoZoomModes()
    curIdx = 0
    for i = 0 to modes.Count() - 1
        if modes[i].id = m.zoomMode
            curIdx = i
            exit for
        end if
    end for
    nextIdx = (curIdx + delta + modes.Count()) mod modes.Count()
    applyVideoZoom(modes[nextIdx].id)
end sub

function sleepLabel() as string
    if m.sleepMinutes = -1 then return "Fim do episódio"
    if m.sleepMinutes > 0 then return m.sleepMinutes.ToStr() + " min"
    return "Desligado"
end function

sub cycleSleepTimer(delta = 1 as integer)
    opts = [0, 15, 30, 60, 90]
    if m.item <> invalid and m.item.kind <> "live" then opts.push(-1)
    curIdx = 0
    for i = 0 to opts.Count() - 1
        if opts[i] = m.sleepMinutes
            curIdx = i
            exit for
        end if
    end for
    nextIdx = (curIdx + delta + opts.Count()) mod opts.Count()
    m.sleepMinutes = opts[nextIdx]
    m.sleepTimer.control = "stop"
    if m.sleepMinutes > 0 then m.sleepTimer.control = "start"
end sub

sub onSleepTick()
    if m.item = invalid or m.sleepMinutes <= 0
        m.sleepTimer.control = "stop"
        return
    end if
    m.sleepMinutes = m.sleepMinutes - 1
    if m.sleepMinutes <= 0
        m.sleepMinutes = 0
        m.sleepTimer.control = "stop"
        closePlayer()
        return
    end if
    paintPlayerInfo()
    if m.trackPanel.visible then paintTrackPanel()
end sub

function canSkipIntro() as boolean
    if m.item = invalid or m.item.kind <> "series" or not m.started or m.introSkipped then return false
    if skipIntroSeconds() <= 0 then return false
    if m.trackPanel.visible or m.guidePanel.visible or m.epDrawerPanel.visible or m.playerError.visible then return false
    d = m.video.duration
    curPos = m.video.position
    return (d > 240 and curPos >= 0 and curPos <= 300)
end function

sub paintSkipIntro()
    clearChildren(m.skipIntroPill)
    ring = m.skipIntroPill.createChild("Poster")
    ring.uri = "pkg:/images/ring_pill_sm.9.png"
    ring.visible = m.skipIntroFocused
    bg = m.skipIntroPill.createChild("Poster")
    if m.skipIntroFocused then bg.uri = "pkg:/images/pill_sm.9.png" else bg.uri = "pkg:/images/pill_glass_sm.9.png"
    bg.height = 60
    lbl = m.skipIntroPill.createChild("Label")
    lbl.font = brandFont(24, "b")
    lbl.color = hypFocusLabelColor(m.skipIntroFocused)
    lbl.text = "Pular intro (+" + skipIntroSeconds().ToStr() + "s)"
    lbl.translation = [28, 0]
    lbl.height = 60
    lbl.vertAlign = "center"
    w = Int(28 + lbl.boundingRect().width + 28)
    bg.width = w
    ring.translation = [-9, -9]
    ring.width = w + 18
    ring.height = 78
    m.skipIntroPill.translation = [1824 - w, 770]
end sub

sub applySkipIntro()
    if m.item = invalid then return
    sSec = skipIntroSeconds()
    if sSec <= 0 then return
    m.introSkipped = true
    m.skipIntroFocused = false
    m.skipIntroPill.visible = false
    targetPos = m.video.position + sSec
    d = m.video.duration
    if d > 10 and targetPos > d - 5 then targetPos = d - 5
    m.video.seek = targetPos
    showOverlay(true)
end sub

sub updateVodPrompts()
    if m.item = invalid or m.item.kind <> "series" or not m.started or m.trackPanel.visible or m.guidePanel.visible or m.epDrawerPanel.visible or m.playerError.visible
        if m.skipIntroPill <> invalid then m.skipIntroPill.visible = false
        if m.nextCountdown <> invalid then m.nextCountdown.visible = false
        m.skipIntroFocused = false
        return
    end if
    d = m.video.duration
    curPos = m.video.position
    showSkip = (canSkipIntro() and m.overlay.visible)
    if showSkip
        paintSkipIntro()
        m.skipIntroPill.visible = true
    else
        m.skipIntroPill.visible = false
        m.skipIntroFocused = false
    end if
    secsLeft = Int(d - curPos)
    showNext = (m.item.nextEp <> invalid and autoNextEnabled() and not m.nextAutoCancelled and m.sleepMinutes <> -1 and d > 60 and secsLeft > 0 and secsLeft <= 15)
    if showNext
        m.nextCountTitle.text = "Próximo episódio em " + secsLeft.ToStr() + "s"
        m.nextCountSub.text = m.item.nextEp.ep + "  ·  " + m.item.nextEp.title
        m.nextCountdown.visible = true
    else
        m.nextCountdown.visible = false
    end if
end sub

' ---- Live EPG (Xtream get_short_epg) & Pause Dimmer ---------------------------------------------------------------

sub clearEpgCache()
    m.epgCache = {}
    m.epgCacheOrder = []
    m.epgPending = {}
end sub

function epgCacheGet(streamId as string) as dynamic
    if m.epgCache = invalid or streamId = "" then return invalid
    entry = m.epgCache[streamId]
    if entry = invalid then return invalid
    if nowSeconds() - entry.at > 300
        m.epgCache.Delete(streamId)
        if m.epgCacheOrder <> invalid
            kept = []
            for each ek in m.epgCacheOrder
                if ek <> streamId then kept.push(ek)
            end for
            m.epgCacheOrder = kept
        end if
        return invalid
    end if
    return entry
end function

sub epgCachePut(streamId as string, entry as object)
    if m.epgCache = invalid then m.epgCache = {}
    if m.epgCacheOrder = invalid then m.epgCacheOrder = []
    m.epgCache[streamId] = entry
    updated = []
    for each ek in m.epgCacheOrder
        if ek <> streamId then updated.push(ek)
    end for
    updated.push(streamId)
    while updated.Count() > 120
        oldId = updated[0]
        updated.Delete(0)
        m.epgCache.Delete(oldId)
    end while
    m.epgCacheOrder = updated
end sub

function epgEntryTimeRange(entry as object) as string
    if type(entry) <> "roAssociativeArray" then return ""
    tStart = formatEpochTime(entry.start_timestamp)
    tEnd = formatEpochTime(firstOf(text(entry.stop_timestamp), text(entry.end_timestamp)))
    if tStart = ""
        rawStart = text(entry.start).Trim()
        if Len(rawStart) >= 16 then tStart = Mid(rawStart, 12, 5)
    end if
    if tEnd = ""
        rawEnd = text(firstOf(text(entry.end), text(entry.stop))).Trim()
        if Len(rawEnd) >= 16 then tEnd = Mid(rawEnd, 12, 5)
    end if
    if tStart <> "" and tEnd <> "" then return tStart + " - " + tEnd
    return tStart
end function

sub fetchEpgForChannel(streamId as string)
    if streamId = "" or not supportsXtreamApi(currentList()) then return
    if epgCacheGet(streamId) <> invalid then return
    if m.epgPending = invalid then m.epgPending = {}
    for each k in m.epgPending
        if m.epgPending[k] = streamId then return
    end for
    m.epgReqSeq = m.epgReqSeq + 1
    what = "epg-" + m.epgReqSeq.ToStr()
    tagKey = what + ":" + m.seq.ToStr()
    m.epgPending[tagKey] = streamId
    ask(what, xtreamBaseUrl(currentList()) + "&action=get_short_epg&stream_id=" + esc(streamId) + "&limit=2", { timeout: 8 })
end sub

sub onEpgTimerFire()
    if m.item = invalid or m.item.kind <> "live" then return
    fetchEpgForChannel(text(m.item.id))
end sub

sub onGuideEpgTimerFire()
    if not m.guidePanel.visible or m.guideItems = invalid then return
    if m.guideIndex < 0 or m.guideIndex >= m.guideItems.Count() then return
    ch = m.guideItems[m.guideIndex]
    if ch.disabled = true then return
    fetchEpgForChannel(text(ch.id))
end sub

sub onEpgAnswer(tag as string, status as integer, data as dynamic)
    if m.epgPending = invalid then return
    sid = m.epgPending[tag]
    if sid = invalid then return
    m.epgPending.Delete(tag)
    nowText = ""
    nextText = ""
    nowTitle = ""
    nextTitle = ""
    nowStartTs = 0
    nowEndTs = 0
    nextStartTs = 0
    if status = 200 and type(data) = "roAssociativeArray"
        list = arrayOf(data.epg_listings)
        if list.Count() > 0 and type(list[0]) = "roAssociativeArray"
            t0 = decodeXtreamText(list[0].title)
            r0 = epgEntryTimeRange(list[0])
            nowTitle = t0
            nowStartTs = Int(Val(text(list[0].start_timestamp)))
            nowEndTs = Int(Val(firstOf(text(list[0].stop_timestamp), text(list[0].end_timestamp))))
            if t0 <> ""
                if r0 <> "" then nowText = "Agora: " + t0 + " (" + r0 + ")" else nowText = "Agora: " + t0
            end if
        end if
        if list.Count() > 1 and type(list[1]) = "roAssociativeArray"
            t1 = decodeXtreamText(list[1].title)
            r1 = epgEntryTimeRange(list[1])
            nextTitle = t1
            nextStartTs = Int(Val(text(list[1].start_timestamp)))
            if t1 <> ""
                if r1 <> "" then nextText = "A seguir: " + t1 + " (" + r1 + ")" else nextText = "A seguir: " + t1
            end if
        end if
    end if
    epgCachePut(sid, {
        nowText: nowText, nextText: nextText,
        nowTitle: nowTitle, nextTitle: nextTitle,
        nowStartTs: nowStartTs, nowEndTs: nowEndTs, nextStartTs: nextStartTs,
        at: nowSeconds()
    })
    if m.item <> invalid and m.item.kind = "live" and text(m.item.id) = sid
        paintPlayerInfo()
    end if
    if m.guidePanel <> invalid and m.guidePanel.visible
        paintGuideEpg()
    end if
    if m.page = "section" and m.kind = "live"
        updateSectionLiveEpg(sid)
    end if
end sub

sub stopPauseDimmer()
    if m.pauseDimTimer <> invalid then m.pauseDimTimer.control = "stop"
    if m.pauseDimmer <> invalid then m.pauseDimmer.visible = false
end sub

sub onPauseDimFire()
    if m.item = invalid or m.playerError.visible or m.video.state <> "paused" then return
    if m.guidePanel.visible or m.trackPanel.visible or m.epDrawerPanel.visible then return
    if m.pauseDimClock <> invalid and m.clock <> invalid then m.pauseDimClock.text = m.clock.text
    if m.pauseDimmer <> invalid then m.pauseDimmer.visible = true
end sub

' ---- Live Channel Mini-Guide ---------------------------------------------------------------------------------------

sub openGuidePanel()
    if m.item = invalid or m.item.kind <> "live" then return
    m.overlayTimer.control = "stop"
    m.overlay.visible = false
    m.trackPanel.visible = false
    m.epDrawerPanel.visible = false
    m.guideFilter = 0
    m.guideScroll = 0
    buildGuideItems()
    m.guideIndex = 0
    for i = 0 to m.guideItems.Count() - 1
        if m.guideItems[i].disabled <> true and text(m.guideItems[i].id) = text(m.item.id)
            m.guideIndex = i
            exit for
        end if
    end for
    paintGuidePanel()
    m.guidePanel.visible = true
    scheduleGuideEpgFetch()
end sub

sub closeGuidePanel()
    m.guideEpgTimer.control = "stop"
    m.guidePanel.visible = false
    showOverlay(true)
end sub

sub scheduleGuideEpgFetch()
    if m.guideEpgTimer = invalid then return
    m.guideEpgTimer.control = "stop"
    if not supportsXtreamApi(currentList()) then return
    if m.guideItems = invalid or m.guideIndex < 0 or m.guideIndex >= m.guideItems.Count() then return
    ch = m.guideItems[m.guideIndex]
    if ch.disabled = true or text(ch.id) = "" then return
    if epgCacheGet(text(ch.id)) = invalid then m.guideEpgTimer.control = "start"
end sub

sub paintGuideEpg()
    if m.guideEpgSep = invalid then return
    if not supportsXtreamApi(currentList()) or m.guideItems = invalid or m.guideIndex < 0 or m.guideIndex >= m.guideItems.Count()
        m.guideEpgSep.visible = false
        m.guideEpgNow.visible = false
        m.guideEpgNext.visible = false
        return
    end if
    ch = m.guideItems[m.guideIndex]
    if ch.disabled = true or text(ch.id) = ""
        m.guideEpgSep.visible = false
        m.guideEpgNow.visible = false
        m.guideEpgNext.visible = false
        return
    end if
    m.guideEpgSep.visible = true
    epg = epgCacheGet(text(ch.id))
    if epg = invalid
        m.guideEpgNow.text = "Carregando programação…"
        m.guideEpgNow.visible = true
        m.guideEpgNext.visible = false
    else if epg.nowText = "" and epg.nextText = ""
        m.guideEpgNow.text = "Sem informação de programação"
        m.guideEpgNow.visible = true
        m.guideEpgNext.visible = false
    else if epg.nowText <> ""
        m.guideEpgNow.text = epg.nowText
        m.guideEpgNow.visible = true
        if epg.nextText <> ""
            m.guideEpgNext.text = epg.nextText
            m.guideEpgNext.visible = true
        else
            m.guideEpgNext.visible = false
        end if
    else
        m.guideEpgNow.text = epg.nextText
        m.guideEpgNow.visible = true
        m.guideEpgNext.visible = false
    end if
end sub

sub buildGuideItems()
    m.guideItems = []
    if m.guideFilter = 0
        if m.zapList <> invalid
            for each ch in m.zapList
                m.guideItems.push({ id: text(ch.id), title: text(ch.title), img: text(ch.img), disabled: false })
            end for
        end if
    else
        for each f in visibleFavorites()
            if text(f.kind) = "live"
                m.guideItems.push({ id: text(f.id), title: text(f.title), img: text(f.img), disabled: false })
            end if
        end for
        if m.guideItems.Count() = 0
            m.guideItems.push({ id: "", title: "Nenhum canal favorito (Play ou Amarelo para salvar)", img: "", disabled: true })
        end if
    end if
end sub

sub paintGuidePanel()
    if m.guideIndex >= m.guideItems.Count() then m.guideIndex = m.guideItems.Count() - 1
    if m.guideIndex < 0 then m.guideIndex = 0
    maxRows = 8
    if m.guideIndex < m.guideScroll then m.guideScroll = m.guideIndex
    if m.guideIndex >= m.guideScroll + maxRows then m.guideScroll = m.guideIndex - maxRows + 1
    if m.guideScroll < 0 then m.guideScroll = 0

    clearChildren(m.guideTabs)
    tabNames = ["Todos", "Favoritos"]
    xTab = 0
    for ti = 0 to tabNames.Count() - 1
        bg = m.guideTabs.createChild("Poster")
        if ti = m.guideFilter then bg.uri = "pkg:/images/pill_sm.9.png" else bg.uri = "pkg:/images/pill_glass_sm.9.png"
        bg.height = 50
        bg.translation = [xTab, 0]
        lbl = m.guideTabs.createChild("Label")
        lbl.font = brandFont(22, "b")
        lbl.text = tabNames[ti]
        lbl.height = 50
        lbl.horizAlign = "center"
        lbl.vertAlign = "center"
        lbl.color = hypFocusLabelColor(ti = m.guideFilter)
        tw = Int(lbl.boundingRect().width + 44)
        if tw < 140 then tw = 140
        bg.width = tw
        lbl.width = tw
        lbl.translation = [xTab, 0]
        xTab = xTab + tw + 14
    end for

    clearChildren(m.guideRows)
    endIdx = m.guideScroll + maxRows - 1
    if endIdx >= m.guideItems.Count() then endIdx = m.guideItems.Count() - 1
    curId = ""
    if m.item <> invalid then curId = text(m.item.id)
    for rowIdx = m.guideScroll to endIdx
        ch = m.guideItems[rowIdx]
        visIdx = rowIdx - m.guideScroll
        yRow = visIdx * 72
        focused = rowIdx = m.guideIndex
        isPlaying = (ch.disabled <> true and ch.id = curId)
        rowGroup = m.guideRows.createChild("Group")
        rowGroup.translation = [0, yRow]
        if focused
            ring = rowGroup.createChild("Poster")
            ring.uri = "pkg:/images/ring_panel.9.png"
            ring.translation = [-7, -7]
            ring.width = 538
            ring.height = 78
        end if
        bgRow = rowGroup.createChild("Poster")
        bgRow.uri = "pkg:/images/panel.9.png"
        bgRow.width = 524
        bgRow.height = 64
        if isPlaying
            dot = rowGroup.createChild("Poster")
            dot.uri = "pkg:/images/dot.png"
            dot.translation = [18, 27]
            dot.width = 10
            dot.height = 10
        end if
        lblRow = rowGroup.createChild("Label")
        if isPlaying then lblRow.font = brandFont(24, "b") else lblRow.font = brandFont(24, "r")
        if ch.disabled = true
            lblRow.color = "0x9A9AA6FF"
        else if focused or isPlaying
            lblRow.color = "0xEDEDF0FF"
        else
            lblRow.color = "0xC8C8D0FF"
        end if
        lblRow.text = ch.title
        lblRow.translation = [38, 0]
        lblRow.width = 432
        lblRow.height = 64
        lblRow.vertAlign = "center"
        lblRow.maxLines = 1
        if ch.disabled <> true and isFavorite("live", ch.id)
            st = rowGroup.createChild("Poster")
            st.uri = "pkg:/images/icon_star.png"
            st.translation = [480, 20]
            st.width = 24
            st.height = 24
            st.blendColor = "0xFF7F5CFF"
        end if
    end for
    paintGuideEpg()
end sub

function guideKey(key as string) as boolean
    if key = "options" then return false
    if key = "back"
        closeGuidePanel()
        return true
    end if
    if key = "left" or key = "right"
        m.guideFilter = (m.guideFilter + 1) mod 2
        m.guideScroll = 0
        buildGuideItems()
        m.guideIndex = 0
        if m.item <> invalid
            for i = 0 to m.guideItems.Count() - 1
                if m.guideItems[i].disabled <> true and m.guideItems[i].id = text(m.item.id)
                    m.guideIndex = i
                    exit for
                end if
            end for
        end if
        paintGuidePanel()
        scheduleGuideEpgFetch()
        return true
    end if
    if key = "up" and m.guideIndex > 0
        m.guideIndex = m.guideIndex - 1
        paintGuidePanel()
        scheduleGuideEpgFetch()
        return true
    end if
    if key = "down" and m.guideIndex < m.guideItems.Count() - 1
        m.guideIndex = m.guideIndex + 1
        paintGuidePanel()
        scheduleGuideEpgFetch()
        return true
    end if
    if (key = "play" or key = "yellow") and m.guideIndex < m.guideItems.Count()
        ch = m.guideItems[m.guideIndex]
        if ch.disabled <> true
            toggleFavorite({ kind: "live", id: ch.id, title: ch.title, ext: "m3u8", img: ch.img })
            if m.guideFilter = 1 then buildGuideItems()
            paintGuidePanel()
        end if
        return true
    end if
    if key = "OK" and m.guideIndex < m.guideItems.Count()
        ch = m.guideItems[m.guideIndex]
        if ch.disabled = true then return true
        if m.guideFilter = 1
            newList = []
            for each g in m.guideItems
                if g.disabled <> true then newList.push({ id: g.id, title: g.title, img: g.img })
            end for
            m.zapList = newList
        end if
        m.zapIndex = m.guideIndex
        m.guideEpgTimer.control = "stop"
        m.guidePanel.visible = false
        playZap()
        return true
    end if
    return true
end function

' ---- Series Episode Drawer -----------------------------------------------------------------------------------------

sub openEpDrawer()
    if not hasEpDrawer() then return
    m.overlayTimer.control = "stop"
    m.overlay.visible = false
    m.trackPanel.visible = false
    m.guidePanel.visible = false
    m.epDrawerSeason = 0
    if m.item.si <> invalid and m.item.si >= 0 and m.item.si < m.seasonList.Count() then m.epDrawerSeason = m.item.si
    m.epDrawerIndex = 0
    if m.item.ei <> invalid then m.epDrawerIndex = m.item.ei
    m.epDrawerScroll = 0
    paintEpDrawer()
    m.epDrawerPanel.visible = true
end sub

sub closeEpDrawer()
    m.epDrawerPanel.visible = false
    updateVodPrompts()
    showOverlay(true)
end sub

sub paintEpDrawer()
    if not hasEpDrawer() then return
    if m.epDrawerSeason < 0 then m.epDrawerSeason = 0
    if m.epDrawerSeason >= m.seasonList.Count() then m.epDrawerSeason = m.seasonList.Count() - 1
    clearChildren(m.epDrawerSeasons)
    sCount = m.seasonList.Count()
    maxTabs = 5
    winStart = m.epDrawerSeason - 2
    if winStart + maxTabs > sCount then winStart = sCount - maxTabs
    if winStart < 0 then winStart = 0
    winEnd = winStart + maxTabs - 1
    if winEnd >= sCount then winEnd = sCount - 1
    xTab = 0
    for si = winStart to winEnd
        sObj = m.seasonList[si]
        bg = m.epDrawerSeasons.createChild("Poster")
        if si = m.epDrawerSeason then bg.uri = "pkg:/images/pill_sm.9.png" else bg.uri = "pkg:/images/pill_glass_sm.9.png"
        bg.height = 50
        bg.translation = [xTab, 0]
        lbl = m.epDrawerSeasons.createChild("Label")
        lbl.font = brandFont(22, "b")
        lbl.text = "T" + text(sObj.season)
        lbl.height = 50
        lbl.horizAlign = "center"
        lbl.vertAlign = "center"
        lbl.color = hypFocusLabelColor(si = m.epDrawerSeason)
        tw = Int(lbl.boundingRect().width + 36)
        if tw < 88 then tw = 88
        bg.width = tw
        lbl.width = tw
        lbl.translation = [xTab, 0]
        xTab = xTab + tw + 12
    end for

    clearChildren(m.epDrawerRows)
    eps = arrayOf(m.seasonList[m.epDrawerSeason].episodes)
    if eps.Count() = 0
        rowGroup = m.epDrawerRows.createChild("Group")
        bgRow = rowGroup.createChild("Poster")
        bgRow.uri = "pkg:/images/panel.9.png"
        bgRow.width = 584
        bgRow.height = 64
        lblRow = rowGroup.createChild("Label")
        lblRow.font = brandFont(24, "r")
        lblRow.color = "0x9A9AA6FF"
        lblRow.text = "Nenhum episódio nesta temporada"
        lblRow.translation = [24, 0]
        lblRow.width = 536
        lblRow.height = 64
        lblRow.vertAlign = "center"
        return
    end if
    if m.epDrawerIndex >= eps.Count() then m.epDrawerIndex = eps.Count() - 1
    if m.epDrawerIndex < 0 then m.epDrawerIndex = 0
    maxRows = 9
    if m.epDrawerIndex < m.epDrawerScroll then m.epDrawerScroll = m.epDrawerIndex
    if m.epDrawerIndex >= m.epDrawerScroll + maxRows then m.epDrawerScroll = m.epDrawerIndex - maxRows + 1
    if m.epDrawerScroll < 0 then m.epDrawerScroll = 0
    endIdx = m.epDrawerScroll + maxRows - 1
    if endIdx >= eps.Count() then endIdx = eps.Count() - 1
    curSi = -1
    curEi = -1
    if m.item <> invalid and m.item.si <> invalid and m.item.ei <> invalid
        curSi = m.item.si
        curEi = m.item.ei
    end if
    for rowIdx = m.epDrawerScroll to endIdx
        ep = eps[rowIdx]
        visIdx = rowIdx - m.epDrawerScroll
        yRow = visIdx * 72
        focused = rowIdx = m.epDrawerIndex
        isPlaying = (m.epDrawerSeason = curSi and rowIdx = curEi)
        rowGroup = m.epDrawerRows.createChild("Group")
        rowGroup.translation = [0, yRow]
        if focused
            ring = rowGroup.createChild("Poster")
            ring.uri = "pkg:/images/ring_panel.9.png"
            ring.translation = [-7, -7]
            ring.width = 598
            ring.height = 78
        end if
        bgRow = rowGroup.createChild("Poster")
        bgRow.uri = "pkg:/images/panel.9.png"
        bgRow.width = 584
        bgRow.height = 64
        if isPlaying
            dot = rowGroup.createChild("Poster")
            dot.uri = "pkg:/images/dot.png"
            dot.translation = [18, 27]
            dot.width = 10
            dot.height = 10
        end if
        mark = episodeMark(text(ep.id))
        watched = (mark <> invalid and mark[1] > 0 and mark[0] >= mark[1] * 0.95)
        lblRow = rowGroup.createChild("Label")
        if isPlaying then lblRow.font = brandFont(24, "b") else lblRow.font = brandFont(24, "r")
        if focused or isPlaying then lblRow.color = "0xEDEDF0FF" else lblRow.color = "0xC8C8D0FF"
        lblRow.text = text(ep.episode) + ". " + text(ep.title)
        lblRow.translation = [38, 0]
        if watched then lblRow.width = 436 else lblRow.width = 526
        lblRow.height = 64
        lblRow.vertAlign = "center"
        lblRow.maxLines = 1
        if watched
            wLbl = rowGroup.createChild("Label")
            wLbl.font = brandFont(20, "b")
            wLbl.color = "0xFF7F5CFF"
            wLbl.text = "Visto"
            wLbl.translation = [482, 0]
            wLbl.width = 84
            wLbl.height = 64
            wLbl.horizAlign = "right"
            wLbl.vertAlign = "center"
        end if
    end for
end sub

function epDrawerKey(key as string) as boolean
    if key = "options" then return false
    if key = "back" or key = "blue"
        closeEpDrawer()
        return true
    end if
    if not hasEpDrawer()
        closeEpDrawer()
        return true
    end if
    if key = "left" and m.epDrawerSeason > 0
        m.epDrawerSeason = m.epDrawerSeason - 1
        m.epDrawerIndex = 0
        m.epDrawerScroll = 0
        paintEpDrawer()
        return true
    end if
    if key = "right" and m.epDrawerSeason < m.seasonList.Count() - 1
        m.epDrawerSeason = m.epDrawerSeason + 1
        m.epDrawerIndex = 0
        m.epDrawerScroll = 0
        paintEpDrawer()
        return true
    end if
    eps = arrayOf(m.seasonList[m.epDrawerSeason].episodes)
    if key = "up" and m.epDrawerIndex > 0
        m.epDrawerIndex = m.epDrawerIndex - 1
        paintEpDrawer()
        return true
    end if
    if key = "down" and m.epDrawerIndex < eps.Count() - 1
        m.epDrawerIndex = m.epDrawerIndex + 1
        paintEpDrawer()
        return true
    end if
    if key = "OK" and m.epDrawerIndex >= 0 and m.epDrawerIndex < eps.Count()
        start = 0
        mark = episodeMark(text(eps[m.epDrawerIndex].id))
        if mark <> invalid and mark[1] > 0 and mark[0] < mark[1] * 0.95 then start = mark[0]
        savePosition()
        m.epDrawerPanel.visible = false
        playEpisode(m.epDrawerSeason, m.epDrawerIndex, start)
        return true
    end if
    return true
end function

' ---- Player Options Panel ------------------------------------------------------------------------------------------

sub openTrackPanel()
    if m.item = invalid then return
    m.overlayTimer.control = "stop"
    m.overlay.visible = false
    m.guidePanel.visible = false
    m.epDrawerPanel.visible = false
    m.trackIndex = 0
    paintTrackPanel()
    m.trackPanel.visible = true
end sub

sub closeTrackPanel()
    m.trackPanel.visible = false
    updateVodPrompts()
    showOverlay(true)
end sub

sub buildTrackItems()
    m.trackItems = []
    if hasEpDrawer()
        m.trackItems.push({ id: "episodes", label: "Episódios (Temporadas)", active: false, disabled: false })
    end if
    m.trackItems.push({ id: "sleep", label: "Temporizador: " + sleepLabel(), active: (m.sleepMinutes <> 0), disabled: false })
    m.trackItems.push({ id: "zoom", label: "Tela: " + videoZoomLabel(m.zoomMode), active: (m.zoomMode <> "normal"), disabled: false })
    if m.item <> invalid
        favOn = isCurrentFavorite()
        favLabel = "Adicionar aos favoritos"
        if favOn then favLabel = "Nos favoritos (remover)"
        m.trackItems.push({ id: "fav", label: favLabel, active: favOn, disabled: false })
    end if
end sub

sub paintTrackPanel()
    buildTrackItems()
    if m.trackItems.Count() = 0 then return
    if m.trackIndex >= m.trackItems.Count() then m.trackIndex = m.trackItems.Count() - 1
    if m.trackIndex < 0 then m.trackIndex = 0
    panelH = 152 + m.trackItems.Count() * 84
    if m.trackPanelBg <> invalid then m.trackPanelBg.height = panelH
    m.trackHint.translation = [32, panelH - 52]
    m.trackPanel.translation = [1180, Int((1080 - panelH) / 2)]

    clearChildren(m.trackRows)
    for rowIdx = 0 to m.trackItems.Count() - 1
        it = m.trackItems[rowIdx]
        yRow = rowIdx * 84
        focused = rowIdx = m.trackIndex
        rowGroup = m.trackRows.createChild("Group")
        rowGroup.translation = [0, yRow]
        if focused
            ring = rowGroup.createChild("Poster")
            ring.uri = "pkg:/images/ring_panel.9.png"
            ring.translation = [-7, -7]
            ring.width = 594
            ring.height = 88
        end if
        bgRow = rowGroup.createChild("Poster")
        bgRow.uri = "pkg:/images/panel.9.png"
        bgRow.width = 580
        bgRow.height = 74
        if it.active = true
            dot = rowGroup.createChild("Poster")
            dot.uri = "pkg:/images/dot.png"
            dot.translation = [20, 32]
            dot.width = 10
            dot.height = 10
        end if
        lblRow = rowGroup.createChild("Label")
        if it.active = true then lblRow.font = brandFont(25, "b") else lblRow.font = brandFont(25, "r")
        if focused or it.active = true
            lblRow.color = "0xEDEDF0FF"
        else
            lblRow.color = "0xC8C8D0FF"
        end if
        lblRow.text = it.label
        lblRow.translation = [44, 0]
        lblRow.width = 516
        lblRow.height = 74
        lblRow.vertAlign = "center"
        lblRow.maxLines = 1
    end for
end sub

sub applyTrackSelection(delta = 1 as integer)
    if m.trackItems = invalid or m.trackIndex >= m.trackItems.Count() then return
    it = m.trackItems[m.trackIndex]
    if it.disabled = true then return
    if it.id = "episodes"
        openEpDrawer()
        return
    else if it.id = "sleep"
        cycleSleepTimer(delta)
        paintPlayerInfo()
    else if it.id = "zoom"
        cycleVideoZoom(delta)
    else if it.id = "fav" and m.item <> invalid
        toggleCurrentFavorite()
        paintPlayerInfo()
    end if
    paintTrackPanel()
end sub

function trackKey(key as string) as boolean
    if key = "options" then return false
    if key = "back" or key = "blue"
        closeTrackPanel()
        return true
    end if
    if key = "up" and m.trackIndex > 0
        m.trackIndex = m.trackIndex - 1
        paintTrackPanel()
        return true
    end if
    if key = "down" and m.trackIndex < m.trackItems.Count() - 1
        m.trackIndex = m.trackIndex + 1
        paintTrackPanel()
        return true
    end if
    if key = "left"
        applyTrackSelection(-1)
        return true
    end if
    if key = "right" or key = "OK"
        applyTrackSelection(1)
        return true
    end if
    return true
end function

' ---- The remote and leaving ----------------------------------------------------------------------------------------

' A long pause dimmed the screen: any key but * ("options", already released below) only wakes it.
function plyWakeFromPauseDimmer() as boolean
    if m.pauseDimmer = invalid or not m.pauseDimmer.visible then return false
    m.pauseDimmer.visible = false
    if m.video.state = "paused"
        m.playerCenter.uri = "pkg:/images/play_big.png"
        m.playerCenter.visible = true
        m.pauseDimTimer.control = "stop"
        m.pauseDimTimer.control = "start"
        showOverlay(false)
    else
        showOverlay(true)
    end if
    return true
end function

' The "next episode in Xs" card eats OK (go now) and Back (stay on the credits); other keys fall through.
function plyNextCountdownKey(key as string) as boolean
    if not m.nextCountdown.visible then return false
    if key = "OK"
        playNext()
        return true
    end if
    if key = "back"
        m.nextAutoCancelled = true
        m.nextCountdown.visible = false
        return true
    end if
    return false
end function

sub plyClearPillFocus()
    m.skipIntroFocused = false
    m.epPillFocused = false
    m.nextFocused = false
end sub

sub plyPaintSkipAndNext()
    paintSkipIntro()
    paintNext()
end sub

' VOD up: climb from "A seguir" to Episodes to Pular intro, or open Opções when no pill has the focus.
sub plyVodPillFocusUp()
    if m.nextFocused and hasEpDrawer()
        m.nextFocused = false
        m.epPillFocused = true
        plyPaintSkipAndNext()
        showOverlay(false)
    else if (m.nextFocused or m.epPillFocused) and canSkipIntro()
        plyClearPillFocus()
        m.skipIntroFocused = true
        plyPaintSkipAndNext()
        showOverlay(false)
    else if m.skipIntroFocused or m.epPillFocused or m.nextFocused
        plyClearPillFocus()
        plyPaintSkipAndNext()
        showOverlay(true)
    else
        openTrackPanel()
    end if
end sub

' VOD down: the reverse climb, landing on the first pill that applies (intro, episodes, then next).
sub plyVodPillFocusDown()
    if not m.skipIntroFocused and not m.epPillFocused and not m.nextFocused
        if canSkipIntro()
            m.skipIntroFocused = true
            showOverlay(false)
        else if hasEpDrawer()
            m.epPillFocused = true
            showOverlay(false)
        else if m.item.nextEp <> invalid
            m.nextFocused = true
            showOverlay(false)
        else
            showOverlay(true)
        end if
        plyPaintSkipAndNext()
    else if m.skipIntroFocused
        m.skipIntroFocused = false
        if hasEpDrawer()
            m.epPillFocused = true
            showOverlay(false)
        else if m.item.nextEp <> invalid
            m.nextFocused = true
            showOverlay(false)
        else
            showOverlay(true)
        end if
        plyPaintSkipAndNext()
    else if m.epPillFocused
        m.epPillFocused = false
        if m.item.nextEp <> invalid
            m.nextFocused = true
            showOverlay(false)
        else
            showOverlay(true)
        end if
        plyPaintSkipAndNext()
    else
        plyClearPillFocus()
        plyPaintSkipAndNext()
        showOverlay(true)
    end if
end sub

function playerKey(key as string) as boolean
    if key = "options" then return false
    if plyWakeFromPauseDimmer() then return true
    if m.playerError.visible then return errorKey(key)
    if m.epDrawerPanel.visible then return epDrawerKey(key)
    if m.trackPanel.visible then return trackKey(key)
    if m.guidePanel.visible then return guideKey(key)
    if plyNextCountdownKey(key) then return true
    if key = "back"
        closePlayer()
        return true
    end if
    live = m.item.kind = "live"
    if key = "blue"
        openTrackPanel()
    else if key = "yellow"
        toggleCurrentFavorite()
        paintPlayerInfo()
        showOverlay(true)
    else if key = "OK" or key = "play"
        if m.skipIntroPill.visible and m.skipIntroFocused and key = "OK"
            applySkipIntro()
            return true
        end if
        if m.epPill.visible and m.epPillFocused and key = "OK"
            m.epPillFocused = false
            openEpDrawer()
            return true
        end if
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
    else if key = "left"
        if live
            openGuidePanel()
        else
            seekBy(-seekStep())
        end if
    else if key = "replay"
        if live
            recallPreviousLiveChannel()
        else
            seekBy(-seekStep())
        end if
    else if key = "right"
        if live
            openTrackPanel()
        else
            seekBy(seekStep())
        end if
    else if key = "rewind"
        seekBy(-60)
    else if key = "fastforward"
        seekBy(60)
    else if key = "up"
        if live
            zap(-1)
        else
            plyVodPillFocusUp()
        end if
    else if key = "down"
        if live
            zap(1)
        else
            plyVodPillFocusDown()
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
    if m.item = invalid or m.item.kind = "live" or not m.started or m.finishedHandled then return
    d = m.video.duration
    posNow = m.video.position
    if d > 0 and posNow > 0 then rememberPlay(m.item, posNow, d)
end sub

sub closePlayer()
    savePosition()
    m.video.control = "stop"
    m.video.content = invalid
    m.saveTimer.control = "stop"
    m.overlayTimer.control = "stop"
    m.seekTimer.control = "stop"
    m.startTimer.control = "stop"
    m.stallTimer.control = "stop"
    m.reconnectTimer.control = "stop"
    m.sleepTimer.control = "stop"
    m.epgTimer.control = "stop"
    m.guideEpgTimer.control = "stop"
    stopPauseDimmer()
    m.sleepMinutes = 0
    applyVideoZoom("normal")
    m.pendingStart = false
    m.reconnecting = false
    m.finishedHandled = false
    m.epPillFocused = false
    m.prebufferedKey = ""
    plyHideJumpPanels()
    m.statsPanel.visible = false
    m.player.visible = false
    m.playerError.visible = false
    showBuffering(false)
    m.item = invalid
    back = m.beforePlayer
    if back = invalid or back = "" or back = "video" then back = "rail"
    m.zone = back
    if m.page = "home" then refreshContinue()
    if m.page = "section" and m.kind = "live"
        if m.titlesState <> invalid and m.titlesState.isFav = true
            refreshSectionFavorites()
            if back = "liveList" and m.liveList.content = invalid then back = "sectionCats"
        else
            refreshLiveListFavorites()
        end if
    end if
    if m.page = "detail" and m.detailData <> invalid then fillDetail(m.detailData)
    focusZone(back)
end sub

' ---- When it doesn't play ------------------------------------------------------------------------------------------

function oppositeAttemptForError() as dynamic
    if m.altAttempt <> invalid then return m.altAttempt
    if m.attempts <> invalid and m.attempts.Count() > 1
        nextIdx = (m.attemptIndex + 1) mod m.attempts.Count()
        return m.attempts[nextIdx]
    end if
    return invalid
end function

sub showPlayerError(reason as string)
    plyStopCoreTimers()
    stopPauseDimmer()
    m.pendingStart = false
    m.reconnecting = false
    m.video.control = "stop"
    showBuffering(false)
    m.overlay.visible = false
    plyHideJumpPanels()
    m.statsPanel.visible = false
    m.errorText.text = reason
    m.errorAltAttempt = oppositeAttemptForError()
    specs = [{ label: "Tentar de novo", icon: "restart", primary: true }]
    if m.errorAltAttempt <> invalid
        if m.errorAltAttempt.isDirect = true
            specs.push({ label: "Tentar Direto", icon: "play" })
        else
            specs.push({ label: "Tentar via Servidor", icon: "play" })
        end if
    end if
    specs.push({ label: "Voltar", icon: "" })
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
    else if key = "OK" and m.errorAltAttempt <> invalid and m.errorIndex = 1
        item = m.item
        item.start = m.lastPosition
        play(item, m.errorAltAttempt)
    else if key = "OK" or key = "back"
        closePlayer()
    else if (key = "up" or key = "down") and m.item <> invalid and m.item.kind = "live"
        m.playerError.visible = false
        if key = "up" then zap(-1) else zap(1)
    end if
    return true
end function
