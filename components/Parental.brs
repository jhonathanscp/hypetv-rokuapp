' Controle parental (the site's, in Configurações; the prototype approved on 2026-11-30): with it on, adult channels,
' films and shows leave every page of this Roku (the server leaves them out of its answers: the x-hypetv-parental
' header, Store.brs listHeaders, server/roku.ts) and "Continuar assistindo" too. Turning it on asks for a PIN of 4
' numbers, twice; turning it off or changing the PIN asks for it. The keypad is the developer code's.
'
' Zones: parentalButtons (the page's buttons), pinPad (the keypad).

sub setupParental()
    for each id in ["parentalPage", "parentalTitle", "parentalLead", "parentalStatus", "parentalStatusBg", "parentalDot", "parentalStatusText", "parentalButtons", "parentalNote", "pinGroup", "pinDots", "pinPad"]
        m[id] = m.top.findNode(id)
    end for
    m.parentalLead.font = brandFont(30, "r")
    m.parentalStatusText.font = brandFont(24, "b")
    m.parentalNote.font = brandFont(24, "r")
    m.pinDots.font = brandFont(34, "r")
    pad = CreateObject("roSGNode", "ContentNode")
    for each k in ["1", "2", "3", "4", "5", "6", "7", "8", "9", "apagar", "0", "ok"]
        c = pad.createChild("ContentNode")
        if k = "apagar"
            c.title = "Apagar"
            c.addFields({ key: k, icon: "erase" })
        else if k = "ok"
            c.title = "Pronto"
            c.addFields({ key: k, icon: "check", white: true })
        else
            c.title = k
            c.addFields({ key: k })
        end if
    end for
    m.pinPad.content = pad
    m.pinPad.observeField("itemSelected", "onPinKey")
    m.parentalButtonsList = []
    m.parentalIndex = 0
    m.pinStep = ""
    m.pinTyped = ""
    m.pinFirst = ""
    m.pinGateAction = ""
    m.pinGateReturn = invalid
    m.parentalFromSettings = false
end sub

function pinLockActive() as boolean
    return m.parental <> invalid and m.parental.on = true and m.prefs <> invalid and m.prefs.pinLock = true
end function

sub requestPinGate(action as string, returnPage as string, returnZone as string)
    prevPageId = m.pageId
    if prevPageId = "" then prevPageId = "home"
    m.pinGateAction = action
    m.pinGateReturn = { page: returnPage, zone: returnZone, pageId: prevPageId }
    m.pageId = "parental"
    showPage("parental")
    startPin("gate")
end sub

sub showParental(fromSettings = false as boolean)
    m.parentalFromSettings = fromSettings
    if fromSettings then m.pageId = "settings" else m.pageId = "parental"
    showPage("parental")
    m.pinStep = ""
    m.pinTyped = ""
    m.pinGateAction = ""
    m.pinGateReturn = invalid
    m.parentalIndex = 0
    paintParental("")
    focusZone("parentalButtons")
end sub

sub paintParental(note as string)
    asking = m.pinStep <> ""
    m.pinGroup.visible = asking
    m.parentalButtons.visible = not asking
    m.parentalStatus.visible = not asking
    isOn = m.parental.on = true
    if asking
        if m.pinStep = "new"
            accentTitle(m.parentalTitle, "Crie um", "PIN", 96, true)
            m.parentalLead.text = "4 números. É o que desliga o controle parental, ou troca o PIN, nesta Roku."
            hint = "Depois, digite de novo para confirmar."
        else if m.pinStep = "again"
            accentTitle(m.parentalTitle, "Repita o", "PIN", 96, true)
            m.parentalLead.text = "Os mesmos 4 números, para conferir."
            hint = "Use as setas e o OK do controle para digitar."
        else if m.pinStep = "gate"
            accentTitle(m.parentalTitle, "Digite o", "PIN", 96, true)
            if m.pinGateAction = "settings"
                m.parentalLead.text = "Proteção ativa: informe o PIN de 4 números para abrir Configurações."
            else if m.pinGateAction = "removeList"
                m.parentalLead.text = "Proteção ativa: informe o PIN de 4 números para remover esta lista."
            else
                m.parentalLead.text = "Proteção ativa: informe o PIN de 4 números para continuar."
            end if
            hint = "Aperte Voltar para cancelar."
        else
            accentTitle(m.parentalTitle, "Digite o", "PIN", 96, true)
            m.parentalLead.text = "O PIN de 4 números criado quando o controle parental foi ligado."
            hint = "Esqueceu? Remova o HypeTv da Roku e instale de novo."
        end if
        dots = ""
        for i = 1 to 4
            if i <= Len(m.pinTyped) then dots = dots + "● " else dots = dots + "○ "
        end for
        m.pinDots.text = dots.Trim()
        m.parentalNote.translation = [168, 712]
    else
        accentTitle(m.parentalTitle, "Controle", "parental", 96, true)
        m.parentalLead.text = "Esconde canais, filmes e séries adultos de todas as telas desta Roku: Início, seções, busca e " + Chr(34) + "Continuar assistindo" + Chr(34) + "."
        if isOn
            m.parentalStatusText.text = "Conteúdo adulto escondido"
            m.parentalDot.blendColor = "0x3ECF8EFF"
            m.parentalButtonsList = makeButtons(m.parentalButtons, [{ label: "Mostrar conteúdo adulto", icon: "", primary: false }, { label: "Trocar o PIN", icon: "", primary: false }])
            hint = "Pede o PIN. Esqueceu? Remova o HypeTv da Roku e instale de novo."
        else
            m.parentalStatusText.text = "Conteúdo adulto aparecendo"
            m.parentalDot.blendColor = "0x6B6B78FF"
            m.parentalButtonsList = makeButtons(m.parentalButtons, [{ label: "Esconder conteúdo adulto", icon: "shield", primary: true }])
            hint = "Para desligar depois, vai pedir um PIN de 4 números."
        end if
        m.parentalStatusBg.width = Int(48 + m.parentalStatusText.boundingRect().width + 28)
        if m.parentalIndex >= m.parentalButtonsList.Count() then m.parentalIndex = 0
        paintButtons(m.parentalButtonsList, m.parentalIndex, m.zone = "parentalButtons")
        m.parentalNote.translation = [168, 812]
    end if
    if note <> ""
        m.parentalNote.text = note
        m.parentalNote.color = "0xFF8A8EFF"
    else
        m.parentalNote.text = hint
        m.parentalNote.color = "0x9A9AA6FF"
    end if
end sub

function parentalKey(key as string) as boolean
    if m.zone <> "parentalButtons" then return true
    ' The keypad's OK that closed it reaches here too, right after: it isn't a press on the page's buttons.
    if key = "OK" and m.pinClosed <> invalid and m.pinClosed.TotalMilliseconds() < 400 then return true
    if key = "left" and m.parentalIndex = 0
        focusZone("rail")
    else if key = "left" or key = "right"
        m.parentalIndex = moveAlong(m.parentalButtonsList, m.parentalIndex, key)
        paintButtons(m.parentalButtonsList, m.parentalIndex, true)
    else if key = "OK"
        if m.parental.on <> true
            startPin("new")
        else if m.parentalIndex = 0
            startPin("off")
        else
            startPin("change")
        end if
    end if
    return true
end function

' The keypad, for one of: "new" (then "again"), "off" (the PIN, then off), "change" (the PIN, then a new one).
sub startPin(stepName as string)
    m.pinStep = stepName
    m.pinTyped = ""
    paintParental("")
    m.pinPad.jumpToItem = 4
    focusZone("pinPad")
end sub

sub onPinKey()
    node = m.pinPad.content.getChild(m.pinPad.itemSelected)
    if node = invalid then return
    k = node.getField("key")
    if k = "apagar"
        if Len(m.pinTyped) > 0 then m.pinTyped = Left(m.pinTyped, Len(m.pinTyped) - 1)
    else if k = "ok"
        pinDone()
        return
    else if Len(m.pinTyped) < 4
        m.pinTyped = m.pinTyped + k
    end if
    paintParental("")
end sub

sub pinDone()
    if Len(m.pinTyped) <> 4
        paintParental("O PIN tem 4 números.")
        return
    end if
    if m.pinStep = "new"
        m.pinFirst = m.pinTyped
        m.pinStep = "again"
        m.pinTyped = ""
        paintParental("")
        m.pinPad.jumpToItem = 4
        return
    end if
    if m.pinStep = "again"
        if m.pinTyped <> m.pinFirst
            m.pinStep = "new"
            m.pinTyped = ""
            paintParental("Os dois PINs não batem. Crie de novo.")
            return
        end if
        m.parental = { on: true, pin: pinHash(m.pinTyped) }
        saveParental()
        leavePin()
        return
    end if
    if pinHash(m.pinTyped) <> m.parental.pin
        m.pinTyped = ""
        paintParental("PIN errado.")
        return
    end if
    if m.pinStep = "gate"
        action = m.pinGateAction
        m.pinGateAction = ""
        m.pinGateReturn = invalid
        m.pinClosed = CreateObject("roTimespan")
        m.pinStep = ""
        m.pinTyped = ""
        if action = "settings"
            showSettings()
        else if action = "removeList"
            showLists()
            if m.removeIndex >= 0 and m.removeIndex < m.lists.Count() then m.listGrid.jumpToItem = m.removeIndex
            confirmRemoveSelectedList()
        else
            showHome()
            enterContent()
        end if
        return
    end if
    if m.pinStep = "off"
        m.parental = { on: false, pin: "" }
        saveParental()
        leavePin()
    else
        m.pinStep = "new"
        m.pinTyped = ""
        paintParental("")
    end if
end sub

' Back to the page from the keypad (Voltar, or the PIN done).
sub leavePin()
    m.pinClosed = CreateObject("roTimespan")
    m.pinStep = ""
    m.pinTyped = ""
    if m.pinGateReturn <> invalid
        ret = m.pinGateReturn
        m.pinGateReturn = invalid
        m.pinGateAction = ""
        if ret.page = "lists"
            showLists()
        else
            m.pageId = ret.pageId
            restorePage(ret)
        end if
        return
    end if
    m.parentalIndex = 0
    paintParental("")
    focusZone("parentalButtons")
end sub

' "Continuar assistindo" kept on this Roku, without what's adult when the controle parental is on (by its title: the
' server's answers are already without them).
function visibleProgress() as object
    if m.parental = invalid or m.parental.on <> true then return m.progress
    out = []
    for each p in m.progress
        if not isAdultText(text(p.title)) then out.push(p)
    end for
    return out
end function

' The site's rule (src/lib/parental.ts): conservative on purpose, "hot" and "sexy" hit real channels and titles.
function isAdultText(value as string) as boolean
    if m.adultRe = invalid then m.adultRe = CreateObject("roRegex", "\b(adult[oa]?s?|xxx|porn\w*|er[oó]tic[oa]?s?|hentai|playboy)\b|\+ ?18\b|\b18 ?\+", "i")
    return m.adultRe.IsMatch(value)
end function
