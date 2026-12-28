sub loadXmltvWindow()
    start = m.top.windowStart
    url = m.top.guideUrl
    if normalizeBaseUrl(url) = ""
        if m.top.providerType <> "xtream"
            publishXmltvResult({ok: false, windowStart: start, message: "Set an XMLTV guide URL for this connection."})
            return
        end if
        base = normalizeBaseUrl(m.top.baseUrl)
        expected = base + "/xmltv.php?"
        query = mid(url, len(expected) + 1)
        escapedValue = "([A-Za-z0-9_.~-]|%[0-9A-F]{2}){1,64}"
        accountQuery = CreateObject("roRegex", "^username=" + escapedValue + "&password=" + escapedValue + "$", "")
        if base = "" or left(url, len(expected)) <> expected or not accountQuery.isMatch(query)
            publishXmltvResult({ok: false, windowStart: start, message: "Invalid Xtream guide endpoint."})
            return
        end if
    end if
    path = "tmp:/aeriotv-xmltv-" + CreateObject("roDeviceInfo").getRandomUUID() + ".xml"
    download = xmltvDownloadToFile(url, path, m.top.providerType <> "xtream")
    if not download.ok
        publishXmltvResult({ok: false, windowStart: start, message: download.message})
        return
    end if
    neighbors = m.top.neighborWindows
    result = xmltvReadDownloadedWindows(path, start, m.top.allowedKeys, neighbors)
    if m.top.cancelRequested = true
        publishXmltvResult({ok: false, windowStart: start, message: "XMLTV load cancelled."})
        return
    end if
    if not result.ok
        publishXmltvResult({ok: false, windowStart: start, message: result.message})
        return
    end if
    now = CreateObject("roDateTime").asSeconds()
    index = result.index
    if result.neighbors = true
        index = xmltvIndexSlice(result.index, start, start + 10800)
        ' Show the wanted window first. The result follows once the others are
        ' stored, because the guide asks for the next window as soon as it has it.
        m.top.cached = {ok: true, windowStart: start, index: index, fetched: now, source: "xmltv"}
        for each other in neighbors
            slice = xmltvIndexSlice(result.index, other, other + 10800)
            metadataCacheWrite(m.top.scope, "xmltv", other.toStr(), m.top.generation, now, metadataCacheGuidePayload(slice))
        end for
    end if
    metadataCacheWrite(m.top.scope, "xmltv", start.toStr(), m.top.generation, now, metadataCacheGuidePayload(index))
    publishXmltvResult({ok: true, windowStart: start, index: index, fetched: now, source: "xmltv"})
end sub

sub publishXmltvResult(result as object)
    m.key = ""
    m.top.apiKey = ""
    m.top.guideUrl = ""
    if m.top.cancelRequested <> true then m.top.result = result
end sub
