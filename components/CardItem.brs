sub init()
    for each id in ["rank", "frame", "coverMask", "card", "fallback", "picture", "track", "fill", "corners", "ring", "name", "star", "meta"]
        m[id] = m.top.findNode(id)
    end for
    m.name.font = brandFont(24, "b")
    m.meta.font = brandFont(22, "r")
    m.fallback.font = brandFont(22, "b")
    m.focused = false
    m.boundsMode = ""
    m.layoutSig = ""
end sub

function field(c as object, name as string) as dynamic
    if c = invalid or not c.hasField(name) then return invalid
    return c.getField(name)
end function

function textOf(c as object, name as string) as string
    v = field(c, name)
    if v = invalid then return ""
    return v
end function

sub applyPictureLoadBounds()
    ' Load bounds depend only on the mode: a recycled card in the same mode keeps them as they are.
    if m.mode = m.boundsMode then return
    if m.mode = "wide"
        m.picture.loadDisplayMode = "scaleToZoom"
        m.picture.loadWidth = 384
        m.picture.loadHeight = 216
    else if m.mode = "channel"
        m.picture.loadDisplayMode = "scaleToFit"
        m.picture.loadWidth = 384
        m.picture.loadHeight = 216
    else if m.mode = "channelPoster"
        m.picture.loadDisplayMode = "scaleToFit"
        m.picture.loadWidth = 212
        m.picture.loadHeight = 318
    else
        m.picture.loadDisplayMode = "scaleToZoom"
        m.picture.loadWidth = 212
        m.picture.loadHeight = 318
    end if
    m.boundsMode = m.mode
end sub

sub show()
    m.ring.visible = false
    m.focused = false
    m.name.color = "0xC8C8D0FF"
    c = m.top.itemContent
    if c = invalid then return
    m.mode = textOf(c, "mode")
    if m.mode = "" then m.mode = "poster"
    if m.fallback.text <> c.title then m.fallback.text = c.title
    if m.name.text <> c.title then m.name.text = c.title
    score = textOf(c, "score")
    year = textOf(c, "meta")
    starVis = score <> ""
    if m.star.visible <> starVis then m.star.visible = starVis
    metaText = score + year
    if score <> "" and year <> "" then metaText = score + "  ·  " + year
    if m.meta.text <> metaText then m.meta.text = metaText
    ' layout() applies the picture's load bounds for the mode; the picture goes last, at the size it's drawn.
    layout()
    ' A Roku keeps every pixel it decodes: re-setting the same uri would only invite a reload.
    if m.picture.uri <> c.HDPosterUrl then m.picture.uri = c.HDPosterUrl
    focus()
end sub

sub layout()
    w = m.top.width
    if w <= 0 or m.mode = invalid then return
    c = m.top.itemContent
    ' Everything below is a function of width, mode, rank and progress: a recycled card with the
    ' same four keeps its geometry, so skip the writes (show() above already refreshed text/picture).
    rankPart = ""
    rankVal = field(c, "rank")
    if rankVal <> invalid then rankPart = rankVal.ToStr()
    progPart = ""
    progVal = field(c, "progress")
    if progVal <> invalid then progPart = progVal.ToStr()
    layoutSig = w.ToStr() + "|" + m.mode + "|" + rankPart + "|" + progPart
    if layoutSig = m.layoutSig then return
    m.layoutSig = layoutSig
    left = 0
    m.rank.visible = false
    if m.mode = "rank"
        ' The number's picture (rank_N.png, art.ts): 200×300, "10" 240×300, its right edge 34 px under the poster.
        rank = field(c, "rank")
        if rank = invalid then rank = 1
        left = w - 212
        rw = 200
        if rank >= 10 then rw = 240
        rankUri = "pkg:/images/rank_" + rank.ToStr() + ".png"
        if m.rank.uri <> rankUri then m.rank.uri = rankUri
        m.rank.width = rw
        m.rank.height = 300
        m.rank.translation = [left + 34 - rw, 6]
        m.rank.visible = true
    end if
    pw = w - left
    if m.mode = "wide" or m.mode = "channel"
        ph = Int(pw * 9 / 16)
    else
        ph = Int(pw * 3 / 2)
    end if
    m.frame.translation = [left, 0]
    maskUri = "pkg:/images/mask_poster.png"
    if m.mode = "wide" or m.mode = "channel" then maskUri = "pkg:/images/mask_wide.png"
    if m.coverMask.maskUri <> maskUri then m.coverMask.maskUri = maskUri
    ' The mask is scaled to the cover's drawn size, so one asset serves every card width.
    m.coverMask.maskSize = [pw, ph]
    m.card.width = pw
    m.card.height = ph
    m.corners.width = pw
    m.corners.height = ph
    m.fallback.translation = [16, 0]
    m.fallback.width = pw - 32
    m.fallback.height = ph
    if m.mode = "channel"
        ' A logo, whole, inside the card.
        m.picture.translation = [28, 20]
        m.picture.width = pw - 56
        m.picture.height = ph - 40
    else if m.mode = "channelPoster"
        ' Same tall 2:3 card footprint as movie/series posters, keeping the channel logo uncropped.
        m.picture.translation = [20, 40]
        m.picture.width = pw - 40
        m.picture.height = ph - 80
    else
        m.picture.translation = [0, 0]
        m.picture.width = pw
        m.picture.height = ph
    end if
    applyPictureLoadBounds()
    m.ring.width = pw
    m.ring.height = ph
    progress = field(c, "progress")
    if progress = invalid then progress = -1
    if m.mode = "wide" and progress >= 0
        m.track.translation = [16, ph - 20]
        m.track.width = pw - 32
        m.fill.translation = [16, ph - 20]
        f = progress
        if f > 1 then f = 1
        m.fill.width = Int((pw - 32) * f)
        m.track.visible = true
        m.fill.visible = f > 0
    else
        m.track.visible = false
        m.fill.visible = false
    end if
    m.name.translation = [0, ph + 14]
    m.name.width = pw
    if m.star.visible
        m.star.translation = [0, ph + 52]
        m.meta.translation = [26, ph + 48]
        m.meta.width = pw - 26
    else
        m.meta.translation = [0, ph + 48]
        m.meta.width = pw
    end if
end sub

sub focus()
    inGrid = (m.top.itemHasFocus and m.top.gridHasFocus)
    inRow = m.top.rowListHasFocus and m.top.rowHasFocus and m.top.focusPercent > 0.5
    focused = inGrid or inRow
    if focused = m.focused then return
    m.focused = focused
    m.ring.visible = focused
    if focused then m.name.color = "0xEDEDF0FF" else m.name.color = "0xC8C8D0FF"
end sub
