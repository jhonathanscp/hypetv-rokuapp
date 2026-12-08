' The brand's type on the Roku (fonts/: Instrument Sans, Instrument Serif italic, Fragment Mono, OFL), cached
' per component instance below: "r" regular, "b" semibold, "serif" the one italic word, "mono" codes and keys.
function brandFont(size as integer, weight as string) as object
    if m.fontCache = invalid then m.fontCache = {}
    cacheKey = weight + ":" + size.ToStr()
    if m.fontCache[cacheKey] <> invalid then return m.fontCache[cacheKey]
    f = CreateObject("roSGNode", "Font")
    if weight = "b"
        f.uri = "pkg:/fonts/InstrumentSans-SemiBold.ttf"
    else if weight = "serif"
        f.uri = "pkg:/fonts/InstrumentSerif-Italic.ttf"
    else if weight = "mono"
        f.uri = "pkg:/fonts/FragmentMono-Regular.ttf"
    else
        f.uri = "pkg:/fonts/InstrumentSans-Regular.ttf"
    end if
    f.size = size
    m.fontCache[cacheKey] = f
    return f
end function
