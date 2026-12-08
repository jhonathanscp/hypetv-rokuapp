' Configurações: preferências locais do player (prefs no roRegistry), teste de rede, limpeza seletiva e resumo do dispositivo.
' Zonas: settings (lista de opções). Esq volta ao rail; OK ou Dir altera / executa a opção em foco.

sub setupSettings()
    for each id in ["settingsPage", "settingsTitle", "settingsCaption", "settingsCounter", "settingsScroll", "settingsList", "settingsInfo", "settingsInfoTitle", "settingsInfoVideo", "settingsInfoStorage", "settingsScrollThumb", "settingsNote", "settingsSlide", "settingsSlideMove"]
        m[id] = m.top.findNode(id)
    end for
    m.settingsTitle.font = brandFont(56, "b")
    m.settingsCaption.font = brandFont(24, "r")
    m.settingsCounter.font = brandFont(24, "b")
    m.settingsInfoTitle.font = brandFont(28, "b")
    m.settingsInfoVideo.font = brandFont(24, "r")
    m.settingsInfoStorage.font = brandFont(24, "r")
    m.settingsNote.font = brandFont(24, "r")
    m.settingsSpecs = [
        { key: "liveRoute", title: "Rota de TV ao Vivo", desc: "Define por onde o sinal dos canais chega. Automático tenta direto na lista e usa o servidor HypeTv como reserva se travar.", values: ["auto", "direto", "servidor"] },
        { key: "vodRoute", title: "Rota de Filmes e Séries", desc: "Define por onde filmes e episódios são carregados. Automático tenta direto na lista e usa o servidor HypeTv se houver falha.", values: ["auto", "direto", "servidor"] },
        { key: "watchdog", title: "Perfil de Estabilidade (Watchdog)", desc: "Define a tolerância antes de reconectar: Agil troca de rota mais rápido; Tolerante espera mais em conexões lentas.", values: ["fast", "balanced", "tolerant"] },
        { key: "maxBw", title: "Qualidade / Limite de Banda HLS", desc: "Limita a taxa máxima de bits em transmissões HLS para evitar travamentos em redes com pouca banda.", values: [0, 10000, 5000, 2500] },
        { key: "ua", title: "Identificação do Player (User-Agent)", desc: "Nome enviado ao servidor na rota direta. Padrão Roku é o nativo; Compatível IPTV ajuda listas que bloqueiam a Roku.", values: ["roku", "iptv"] },
        { key: "seekStep", title: "Avanço e Retrocesso (Setas)", desc: "Quantos segundos o vídeo avança ou volta ao apertar Esquerda ou Direita em filmes e séries.", values: [10, 15, 30] },
        { key: "autoNext", title: "Próximo Episódio Automático", desc: "Mostra a contagem nos últimos 15s e avança automaticamente para o próximo episódio da série.", values: [false, true], isBool: true },
        { key: "skipIntroSec", title: "Salto do Pular Intro", desc: "Define o salto em segundos do botão Pular intro nos primeiros minutos de séries, ou desativa o botão.", values: [0, 60, 85, 90] },
        { key: "overlaySec", title: "Tempo da Barra do Player", desc: "Quantos segundos a barra de controles fica visível na tela antes de esconder automaticamente.", values: [3, 4, 6, 8] },
        { key: "prebuffer", title: "Início Rápido (Fast Start)", desc: "Pré-carrega o filme ou episódio ao abrir a tela de detalhes para começar a tocar mais rápido.", values: [false, true], isBool: true },
        { key: "startPage", title: "Tela Inicial ao Abrir o App", desc: "Escolhe qual tela abre ao iniciar o HypeTv: Início, uma seção do catálogo ou o último canal ao vivo.", values: ["home", "live", "movie", "series", "lastLive"] },
        { key: "parental", title: "Controle Parental", desc: "Esconde canais, filmes e séries adultos de todas as telas desta Roku com um PIN de 4 números.", action: "parental" },
        { key: "pinLock", title: "Proteção com PIN", desc: "Quando o Controle parental está ativo, exige o PIN de 4 números para abrir Configurações ou remover listas.", values: [false, true], isBool: true },
        { key: "stats", title: "Diagnóstico Técnico no Player", desc: "Mostra na tela do vídeo a rota ativa, saída 4K/HDR, codec, bitrate, status do buffer e travamentos.", values: [false, true], isBool: true },
        { key: "netTest", title: "Testar Conexão (Direto vs Servidor)", desc: "Mede a latência atual entre sua Roku, o servidor da lista e o servidor HypeTv.", action: "netTest" },
        { key: "cleanup", title: "Limpeza Seletiva e Restauração", desc: "Direita escolhe a ação; OK confirma a limpeza de dados locais ou restaura os padrões.", action: "cleanup" }
    ]
    m.settingsRows = []
    m.settingsIndex = 0
    m.settingsScrollY = 0
    m.settingsContentH = 1200
    m.cleanupIndex = 0
    m.netTestBusy = false
    m.netTestDirect = ""
    m.netTestServer = ""
    m.netTestDirectTs = invalid
    m.netTestServerTs = invalid
    m.netTestPendingCount = 0
    buildSettingsRows()
end sub

sub buildSettingsRows()
    clearChildren(m.settingsList)
    m.settingsRows = []
    for i = 0 to m.settingsSpecs.Count() - 1
        spec = m.settingsSpecs[i]
        row = m.settingsList.createChild("Group")
        row.translation = [0, i * 176]
        ring = row.createChild("Poster")
        ring.uri = "pkg:/images/ring_panel.9.png"
        ring.translation = [-9, -9]
        ring.width = 1602
        ring.height = 174
        ring.visible = false
        panel = row.createChild("Poster")
        panel.uri = "pkg:/images/panel.9.png"
        panel.width = 1584
        panel.height = 156
        titleLabel = row.createChild("Label")
        titleLabel.font = brandFont(32, "b")
        titleLabel.color = "0xEDEDF0FF"
        titleLabel.text = spec.title
        titleLabel.translation = [36, 20]
        titleLabel.width = 900
        titleLabel.maxLines = 1
        descLabel = row.createChild("Label")
        descLabel.font = brandFont(24, "r")
        descLabel.color = "0x9A9AA6FF"
        descLabel.text = spec.desc
        descLabel.translation = [36, 66]
        descLabel.width = 900
        descLabel.wrap = true
        descLabel.maxLines = 2
        descLabel.lineSpacing = 6
        pillBg = row.createChild("Poster")
        pillBg.uri = "pkg:/images/pill_glass_sm.9.png"
        pillBg.height = 72
        valLabel = row.createChild("Label")
        valLabel.font = brandFont(26, "b")
        valLabel.color = "0xEDEDF0FF"
        valLabel.height = 72
        valLabel.horizAlign = "center"
        valLabel.vertAlign = "center"
        m.settingsRows.push({ spec: spec, ring: ring, descLabel: descLabel, pillBg: pillBg, valLabel: valLabel })
    end for
    infoY = m.settingsRows.Count() * 176 + 4
    if m.settingsInfo <> invalid then m.settingsInfo.translation = [0, infoY]
    m.settingsContentH = infoY + 192
end sub

sub showSettings()
    m.pageId = "settings"
    showPage("settings")
    paintRail()
    m.settingsNote.text = ""
    m.settingsNote.color = "0x9A9AA6FF"
    paintSettings()
    paintSettingsInfo()
    scrollSettings(true)
    focusZone("settings")
end sub

sub scrollSettings(instant as boolean)
    if m.settingsRows = invalid or m.settingsRows.Count() = 0 then return
    viewH = 750
    maxScroll = m.settingsContentH - viewH
    if maxScroll < 0 then maxScroll = 0
    if m.settingsIndex >= m.settingsRows.Count() - 1
        target = maxScroll
    else
        target = m.settingsIndex * 176 - 176
    end if
    if target < 0 then target = 0
    if target > maxScroll then target = maxScroll
    m.settingsCounter.text = (m.settingsIndex + 1).ToStr() + " de " + m.settingsRows.Count().ToStr()
    thumbH = 736
    if m.settingsContentH > viewH and maxScroll > 0
        thumbH = Int(736 * viewH / m.settingsContentH)
        if thumbH < 72 then thumbH = 72
        if thumbH > 736 then thumbH = 736
    end if
    m.settingsScrollThumb.height = thumbH
    thumbY = 250
    if maxScroll > 0 then thumbY = 250 + Int((736 - thumbH) * target / maxScroll)
    m.settingsScrollThumb.translation = [1784, thumbY]
    if instant
        m.settingsSlide.control = "stop"
        m.settingsScrollY = target
        m.settingsScroll.translation = [16, 14 - target]
        return
    end if
    if target <> m.settingsScrollY
        m.settingsSlide.control = "stop"
        curY = 14 - m.settingsScrollY
        if m.settingsScroll.translation <> invalid then curY = m.settingsScroll.translation[1]
        m.settingsSlideMove.keyValue = [[16, curY], [16, 14 - target]]
        m.settingsScrollY = target
        m.settingsSlide.control = "start"
    end if
end sub

function cleanupActionLabel(idx as integer) as string
    if idx = 0 then return "Limpar Continuar assistindo"
    if idx = 1 then return "Limpar marcas de episódios"
    if idx = 2 then return "Limpar cache em memória"
    return "Restaurar padrões"
end function

function setRouteLabel(optVal as dynamic) as string
    v = text(optVal)
    if v = "direto" then return "Sempre Direto"
    if v = "servidor" then return "Sempre Servidor (Relay)"
    return "Automático (Direto - Servidor)"
end function

function setWatchdogLabel(optVal as dynamic) as string
    v = text(optVal)
    if v = "fast" then return "Agil (8s/14s)"
    if v = "tolerant" then return "Tolerante (20s/30s)"
    return "Equilibrado (12s/22s)"
end function

function setMaxBwLabel(optVal as dynamic) as string
    bw = numberOf(optVal)
    if bw = 10000 then return "10 Mbps"
    if bw = 5000 then return "5 Mbps"
    if bw = 2500 then return "2,5 Mbps"
    return "Sem limite (Auto)"
end function

function setStartPageLabel(optVal as dynamic) as string
    sp = text(optVal)
    if sp = "live" then return "Ao vivo"
    if sp = "movie" then return "Filmes"
    if sp = "series" then return "Séries"
    if sp = "lastLive" then return "Último canal"
    return "Início"
end function

function setOnOffLabel(optVal as dynamic) as string
    if isTrue(optVal) then return "Ativado"
    return "Desativado"
end function

function settingsOptionLabel(key as string, optVal as dynamic) as string
    if key = "liveRoute" or key = "vodRoute" then return setRouteLabel(optVal)
    if key = "watchdog" then return setWatchdogLabel(optVal)
    if key = "maxBw" then return setMaxBwLabel(optVal)
    if key = "ua"
        if text(optVal) = "iptv" then return "Compatível IPTV"
        return "Padrão Roku"
    end if
    if key = "seekStep"
        return numberOf(optVal).ToStr() + " segundos"
    end if
    if key = "skipIntroSec"
        sk = numberOf(optVal)
        if sk <= 0 then return "Desativado"
        return sk.ToStr() + "s"
    end if
    if key = "overlaySec"
        return numberOf(optVal).ToStr() + "s"
    end if
    if key = "startPage" then return setStartPageLabel(optVal)
    if key = "parental"
        if m.parental <> invalid and m.parental.on = true then return "Ativado (Gerenciar)"
        return "Desativado (Configurar)"
    end if
    if key = "pinLock"
        if isTrue(optVal) then return "Exigir PIN"
        return "Desativado"
    end if
    if key = "prebuffer" or key = "stats" or key = "autoNext" then return setOnOffLabel(optVal)
    if key = "netTest"
        if m.netTestBusy = true then return "Testando…"
        return "Testar agora"
    end if
    if key = "cleanup"
        return cleanupActionLabel(m.cleanupIndex)
    end if
    return text(optVal)
end function

function netTestSummaryText() as string
    parts = []
    if m.netTestDirect <> "" then parts.push(m.netTestDirect)
    if m.netTestServer <> "" then parts.push(m.netTestServer)
    if parts.Count() = 0 then return "Mede a latência atual entre sua Roku, o servidor da lista e o servidor HypeTv."
    return joinStrings(parts, "   ·   ")
end function

sub paintSettings()
    if m.settingsRows = invalid or m.settingsRows.Count() = 0 then return
    if m.prefs = invalid then loadPrefs()
    focusedZone = m.zone = "settings"
    for i = 0 to m.settingsRows.Count() - 1
        r = m.settingsRows[i]
        focused = focusedZone and i = m.settingsIndex
        r.ring.visible = focused
        if r.spec.key = "netTest"
            r.descLabel.text = netTestSummaryText()
        else if r.spec.key = "pinLock"
            if m.parental = invalid or m.parental.on <> true
                r.descLabel.text = r.spec.desc + " (Controle parental desligado no momento.)"
            else
                r.descLabel.text = r.spec.desc
            end if
        else
            r.descLabel.text = r.spec.desc
        end if
        r.valLabel.text = settingsOptionLabel(r.spec.key, m.prefs[r.spec.key])
        r.valLabel.width = 0
        w = Int(r.valLabel.boundingRect().width + 64)
        if w < 280 then w = 280
        if w > 580 then w = 580
        x = 1548 - w
        r.pillBg.translation = [x, 42]
        r.pillBg.width = w
        r.valLabel.translation = [x, 42]
        r.valLabel.width = w
        if focused
            if r.pillBg.uri <> "pkg:/images/pill_sm.9.png" then r.pillBg.uri = "pkg:/images/pill_sm.9.png"
        else
            if r.pillBg.uri <> "pkg:/images/pill_glass_sm.9.png" then r.pillBg.uri = "pkg:/images/pill_glass_sm.9.png"
        end if
        r.valLabel.color = hypFocusLabelColor(focused)
    end for
end sub

function settingsDeviceSummary() as string
    caps = deviceVideoCaps()
    hevcText = "Não"
    if caps.hevc10
        hevcText = "Sim (10-bit)"
    else if caps.hevc8
        hevcText = "Sim (8-bit)"
    end if
    hdrText = joinStrings(caps.hdr, " / ")
    if hdrText = "" then hdrText = "SDR"
    return "Saída HDMI: " + caps.videoMode + "   ·   HEVC (H.265): " + hevcText + "   ·   Display: " + hdrText
end function

sub paintSettingsInfo()
    m.settingsInfoVideo.text = settingsDeviceSummary()
    used = registryBytesUsed()
    kbTenths = Int((used * 10) / 1024)
    kbStr = (kbTenths \ 10).ToStr() + "," + (kbTenths mod 10).ToStr()
    listsCount = 0
    if m.lists <> invalid then listsCount = m.lists.Count()
    m.settingsInfoStorage.text = "Armazenamento local (roRegistry): " + kbStr + " KB / 16 KB   ·   Listas salvas: " + listsCount.ToStr()
    if used > 13500
        m.settingsInfoStorage.color = "0xFF8A8EFF"
    else
        m.settingsInfoStorage.color = "0x9A9AA6FF"
    end if
end sub

sub runConnectionTest()
    if m.netTestBusy = true then return
    m.netTestBusy = true
    m.netTestDirect = ""
    m.netTestServer = "Servidor HypeTv: testando…"
    m.netTestPendingCount = 1
    m.netTestServerTs = CreateObject("roTimespan")
    ask("nettest-server", m.server, { timeout: 8 })
    curList = currentList()
    if supportsXtreamApi(curList)
        m.netTestDirect = "Direto: testando…"
        m.netTestPendingCount = m.netTestPendingCount + 1
        m.netTestDirectTs = CreateObject("roTimespan")
        ask("nettest-direct", xtreamBaseUrl(curList), { timeout: 8 })
    else if curList <> invalid and text(curList.servidor) <> ""
        srvUrl = text(curList.servidor)
        if Instr(1, srvUrl, "://") = 0 then srvUrl = "http://" + srvUrl
        m.netTestDirect = "Direto: testando…"
        m.netTestPendingCount = m.netTestPendingCount + 1
        m.netTestDirectTs = CreateObject("roTimespan")
        ask("nettest-direct", srvUrl, { timeout: 8 })
    else
        m.netTestDirect = "Direto: Sem lista"
    end if
    m.settingsNote.color = "0x9A9AA6FF"
    m.settingsNote.text = "Testando conexão…"
    paintSettings()
end sub

function setNetTestSideText(sideLabel as string, tsSpan as dynamic, statusCode as integer) as string
    if statusCode > 0
        ms = 0
        if tsSpan <> invalid then ms = tsSpan.TotalMilliseconds()
        return sideLabel + ": " + ms.ToStr() + " ms (OK)"
    end if
    return sideLabel + ": Falhou"
end function

sub onNetTestAnswer(side as string, status as integer, data as dynamic)
    if m.netTestBusy <> true then return
    if side = "direct"
        m.netTestDirect = setNetTestSideText("Direto", m.netTestDirectTs, status)
        m.netTestPendingCount = m.netTestPendingCount - 1
    else if side = "server"
        m.netTestServer = setNetTestSideText("Servidor HypeTv", m.netTestServerTs, status)
        m.netTestPendingCount = m.netTestPendingCount - 1
    end if
    if m.netTestPendingCount <= 0
        m.netTestBusy = false
        if m.page = "settings"
            m.settingsNote.color = "0x9A9AA6FF"
            m.settingsNote.text = "Teste de conexão concluído."
            paintSettings()
        end if
    end if
end sub

sub confirmCleanupAction()
    title = cleanupActionLabel(m.cleanupIndex) + "?"
    msg = "Esta ação afeta apenas os dados desta Roku."
    if m.cleanupIndex = 0 then msg = "Apaga os itens da fileira Continuar assistindo da lista em uso."
    if m.cleanupIndex = 1 then msg = "Apaga as marcas de progresso de todos os episódios desta lista."
    if m.cleanupIndex = 2 then msg = "Limpa o cache em memória de categorias, detalhes, EPG e status."
    if m.cleanupIndex = 3 then msg = "Volta todas as preferências de Configurações para os valores originais."
    confirm(title, msg, ["Confirmar", "Cancelar"], "onCleanupChosen")
end sub

sub onCleanupChosen()
    choice = m.top.dialog.buttonSelected
    m.top.dialog.close = true
    if choice <> 0
        focusZone("settings")
        return
    end if
    if m.cleanupIndex = 0
        m.progress = []
        saveProgress()
        m.settingsNote.text = "Continuar assistindo limpo."
    else if m.cleanupIndex = 1
        m.episodeMarks = {}
        saveProgress()
        m.settingsNote.text = "Marcas de episódios limpas."
    else if m.cleanupIndex = 2
        clearApiCache()
        clearEpgCache()
        clearSectionAllCache()
        clearVodHubCache()
        m.listStatusCache = {}
        m.homeData = invalid
        m.lastSectionGroup = {}
        m.settingsNote.text = "Cache em memória limpo."
    else
        m.prefs = defaultPrefs()
        savePrefs()
        m.settingsNote.text = "Configurações restauradas ao padrão."
    end if
    m.settingsNote.color = "0x9A9AA6FF"
    paintSettings()
    paintSettingsInfo()
    focusZone("settings")
end sub

' Where the current value sits in the card's option list (0 when it is not one of them).
function setSettingValueIndex(vals as object, curVal as dynamic, isBoolFlag as boolean) as integer
    for i = 0 to vals.Count() - 1
        if isBoolFlag
            if isTrue(vals[i]) = isTrue(curVal) then return i
        else if text(vals[i]) = text(curVal)
            return i
        end if
    end for
    return 0
end function

sub cycleSetting(index as integer, viaOk = false as boolean)
    if index < 0 or index >= m.settingsSpecs.Count() then return
    if m.prefs = invalid then loadPrefs()
    spec = m.settingsSpecs[index]
    if spec.action = "parental"
        showParental(true)
        return
    end if
    if spec.action = "netTest"
        runConnectionTest()
        return
    end if
    if spec.action = "cleanup"
        if viaOk
            confirmCleanupAction()
        else
            m.cleanupIndex = (m.cleanupIndex + 1) mod 4
            paintSettings()
        end if
        return
    end if
    vals = spec.values
    cur = m.prefs[spec.key]
    curIndex = setSettingValueIndex(vals, cur, spec.isBool = true)
    nextIndex = (curIndex + 1) mod vals.Count()
    m.prefs[spec.key] = vals[nextIndex]
    if spec.key = "startPage" and text(vals[nextIndex]) = "lastLive" and m.lastLiveMeta <> invalid
        m.prefs.lastLive = m.lastLiveMeta
    end if
    ok = savePrefs()
    if ok
        m.settingsNote.color = "0x9A9AA6FF"
        m.settingsNote.text = "Configuração salva nesta Roku."
    else
        m.settingsNote.color = "0xFF8A8EFF"
        m.settingsNote.text = "Espaço cheio no registro da Roku. Remova listas antigas se o erro continuar."
    end if
    paintSettings()
    paintSettingsInfo()
end sub

function settingsKey(key as string) as boolean
    if key = "left"
        focusZone("rail")
        return true
    end if
    if key = "up" and m.settingsIndex > 0
        m.settingsIndex = m.settingsIndex - 1
        paintSettings()
        scrollSettings(false)
        return true
    end if
    if key = "down" and m.settingsIndex < m.settingsRows.Count() - 1
        m.settingsIndex = m.settingsIndex + 1
        paintSettings()
        scrollSettings(false)
        return true
    end if
    if key = "OK"
        cycleSetting(m.settingsIndex, true)
        return true
    end if
    if key = "right"
        cycleSetting(m.settingsIndex, false)
        return true
    end if
    return true
end function
