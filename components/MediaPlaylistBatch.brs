' Several playlist title searches at once. The playlist has no lookup by TMDB id, so checking
' which titles it holds takes one search each; one after another, a For You screen spent minutes.
' Each search still asks the request gate first and reports back to it, like requestJson.

' jobs = [{kind, title}]. Returns, in the same order, the playlist card for each title or invalid.
function playlistMatchBatch(jobs as object, timeoutMs = 8000 as integer) as object
    results = []
    for each job in jobs
        results.push(invalid)
    end for
    source = m.top.playlist
    if source = invalid or msText(source.baseUrl) = "" then return results
    if source.xtream = true
        for i = 0 to jobs.count() - 1
            results[i] = playlistMatch(jobs[i])
        end for
        return results
    end if
    base = normalizeBaseUrl(source.baseUrl)
    m.base = base
    m.key = source.apiKey
    mode = "x-api-key"
    agent = ""
    if m.global <> invalid
        mode = textValue(m.global.authHeaderMode)
        agent = textValue(m.global.httpUserAgent)
    end if
    headers = dispatcharrRequestHeaders(m.key, mode, agent)
    headers["Accept"] = "application/json"
    port = CreateObject("roMessagePort")
    pending = {}
    for i = 0 to jobs.count() - 1
        path = "movies"
        if jobs[i].kind = "series" then path = "series"
        name = CreateObject("roRegex", "\s*\([0-9]{4}\)\s*$", "").replace(jobs[i].title, "")
        url = base + "/api/vod/" + path + "/?page_size=20&page=1&search=" + msEncode(left(name, 120))
        permit = requestGateAcquire(url, m.key)
        if permit.allowed
            transfer = CreateObject("roUrlTransfer")
            transfer.setMessagePort(port)
            transfer.setCertificatesFile("common:/certs/ca-bundle.crt")
            transfer.setUrl(url)
            transfer.setHeaders(headers)
            transfer.enableEncodings(true)
            if transfer.asyncGetToString()
                pending[transfer.getIdentity().toStr()] = {index: i, transfer: transfer, permit: permit}
            else
                requestGateRelease(permit)
            end if
        end if
    end for
    clock = CreateObject("roTimespan")
    clock.mark()
    while pending.count() > 0 and clock.totalMilliseconds() < timeoutMs and not m.top.cancelRequested
        event = wait(100, port)
        if type(event) = "roUrlEvent" and event.getInt() = 1
            id = event.getSourceIdentity().toStr()
            entry = pending[id]
            if entry <> invalid
                pending.delete(id)
                body = event.getString()
                requestGateReportEvent(entry.permit, event)
                if event.getResponseCode() >= 200 and event.getResponseCode() <= 299 and len(body) < 4194304
                    results[entry.index] = msMatch(playlistCardsFrom(jobs[entry.index].kind, ParseJson(body)), jobs[entry.index])
                end if
            end if
        end if
    end while
    for each id in pending
        pending[id].transfer.asyncCancel()
        requestGateRelease(pending[id].permit)
    end for
    return results
end function
