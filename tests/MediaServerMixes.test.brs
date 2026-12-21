' Every mix of a playlist, Plex, Emby and Jellyfin: sixteen homes, each through the same screens and
' playback. A home without Jellyfin must ask exactly what it asked before there was a Jellyfin: the
' requests of those eight are recorded in tests/fixtures/media-server/requests-before-jellyfin.json,
' taken from the version before it. Changes made on purpose since are carried into it: Ready to Watch
' reads a profile's latest 100 requests, not 40.

sub main()
    before = tFixture("requests-before-jellyfin")
    counts = {}
    for each home in homes()
        lines = requestsOf(home)
        counts[homeName(home)] = lines.count() - screens(home).count()
        if home.jellyfin then jellyfinTests(home, lines) else unchangedTests(home, lines, before[homeName(home)])
        shownTests(home)
    end for
    budgetTests(counts)
    tDone("MediaServerMixes")
end sub

' ---- The homes ----

function homes() as object
    out = []
    for jellyfin = 0 to 1
        for playlist = 0 to 1
            for plex = 0 to 1
                for emby = 0 to 1
                    out.push({playlist: playlist = 1, plex: plex = 1, emby: emby = 1, jellyfin: jellyfin = 1})
                end for
            end for
        end for
    end for
    return out
end function

function homeName(home as object) as string
    parts = []
    for each part in ["playlist", "plex", "emby", "jellyfin"]
        if home[part] then parts.push(part)
    end for
    if parts.count() = 0 then return "nothing"
    return parts.join("+")
end function

function homeStore(home as object) as object
    store = {clientId: "client-1"}
    if home.plex then store.append({plexToken: "fake-account-token", plexUser: "testuser", serverId: "srv-1", serverName: "Basement", serverUri: "http://plex.test:32400", serverToken: "fake-server-token"})
    if home.emby then store.append({emby: {id: "8d3c", name: "Home Emby", address: "http://emby.test:8096", token: "token-secret", userId: "user-1", userName: "alex"}})
    store.append({seerrUrl: "http://seerr.test:5055", seerrCookie: "connect.sid=s", board: {waiting: ["movie:900110"], ready: [], dismissed: []}})
    if home.jellyfin then store.append({jellyfin: {id: "7c1d", name: "Home Jellyfin", address: "http://jellyfin.test:8096", token: "jellyfin-secret", userId: "a001", userName: "alex"}})
    if home.jellyfin and not home.plex then store.seerrKind = "Jellyfin"
    if home.emby and not home.plex then store.seerrKind = "Emby"
    return store
end function

sub freshTask()
    m.store = msStoreRead()
    m.signedInAgain = invalid
    m.seerrBaseChecked = invalid
    m.ahead = invalid
    m.silent = invalid
    m.plexSections = invalid
    m.embyViews = invalid
end sub

sub useHome(home as object)
    tRegistryReset()
    tHttpReset()
    msStoreWrite(homeStore(home))
    m.tPlaylist = []
    m.top = {request: {role: "admin"}, playlist: invalid, cancelRequested: false, result: invalid, partial: invalid, functionName: ""}
    if home.playlist then m.top.playlist = {baseUrl: "http://playlist.test", apiKey: "fake-playlist-key"}
    m.global = invalid
    freshTask()
    plexRoutes()
    embyRoutes()
    seerrRoutes()
    if home.jellyfin then jellyfinRoutes()
end sub

' The playlist's own requests, counted beside the servers'.
function requestJson(url as string, body = invalid as dynamic, bearer = "" as string, method = "GET" as string) as dynamic
    GetGlobalAA().tRequests.push({method: method, url: url, headers: {}, body: ""})
    return tFixture("dispatcharr-movies")
end function

function requestPages(path as string) as dynamic
    GetGlobalAA().tRequests.push({method: "GET", url: "http://playlist.test" + path, headers: {}, body: ""})
    return []
end function

' The playlist's searches pass its request gate first: noted there, and not let through.
function requestGateAcquire(url as string, key as string, probe = false as boolean) as object
    GetGlobalAA().tRequests.push({method: "GET", url: url, headers: {}, body: ""})
    return {allowed: false}
end function

sub plexRoutes()
    tRoute("GET", "plex.test:32400/library/sections", 200, tFixture("plex-sections"))
    tRoute("GET", "/all?type=1", 200, tFixture("plex-movies"))
    tRoute("GET", "/all?type=2", 200, tFixture("plex-shows"))
    tRoute("GET", "plex.test:32400/library/metadata/", 200, tFixture("plex-movies"))
    tRoute("GET", "/allLeaves", 200, tFixture("plex-episodes"))
    tRoute("GET", "/library/onDeck", 200, tFixture("plex-ondeck"))
    tRoute("GET", "/similar", 200, tFixture("plex-movies"))
    tRoute("GET", "/recentlyAdded", 200, tFixture("plex-movies"))
    tRoute("GET", "/:/", 200, {})
end sub

sub embyRoutes()
    tRoute("GET", "/Users/user-1/Views", 200, tFixture("emby/views"))
    tRoute("GET", "IncludeItemTypes=Movie", 200, tFixture("emby/movies-page-1"))
    tRoute("GET", "IncludeItemTypes=Series", 200, tFixture("emby/series-page"))
    tRoute("GET", "/Items/Resume?IncludeItemTypes=Movie", 200, {Items: [tFixture("emby/item-movie")], TotalRecordCount: 1})
    tRoute("GET", "/Items/Resume?IncludeItemTypes=Episode", 200, tFixture("emby/resume"))
    tRoute("GET", "/Shows/NextUp?UserId", 200, tFixture("emby/nextup"))
    tRoute("GET", "/Items/Latest?ParentId=lib-movies", 200, tFixture("emby/latest-movies"))
    tRoute("GET", "/Items/Latest?ParentId=lib-shows", 200, tFixture("emby/latest-episodes"))
    tRoute("GET", "Filters=IsFavorite", 200, tFixture("emby/favorites"))
    tRoute("GET", "/Items/101?", 200, tFixture("emby/item-movie"))
    tRoute("GET", "/Items/200?", 200, tFixture("emby/series-page").Items[0])
    tRoute("GET", "/Shows/200/Episodes", 200, tFixture("emby/episodes"))
    tRoute("*", "/emby/Sessions/", 204, invalid)
    tRoute("*", "/PlayedItems/", 200, tFixture("emby/played"))
    tRoute("*", "/FavoriteItems/", 200, tFixture("emby/favorite"))
end sub

' Jellyfin has Arrival (0101) and Breaking Bad (0200), as the others do.
sub jellyfinRoutes()
    at = "jellyfin.test:8096"
    tRoute("*", at + "/", 200, {Items: [], TotalRecordCount: 0})
    tRoute("GET", at + "/UserViews", 200, tFixture("jellyfin/views"))
    for each path in ["/Items?", "/UserItems/Resume?", "/Items/Latest?"]
        tRoute("GET", at + path, 200, tFixture("jellyfin/movies-page-1"))
    end for
    tRoute("GET", at + "/Shows/NextUp", 200, tFixture("jellyfin/nextup"))
    tRoute("GET", at + "/Items/00000000000000000000000000000101?", 200, tFixture("jellyfin/movies-page-1").Items[1])
    tRoute("GET", at + "/Items/00000000000000000000000000000200?", 200, tFixture("jellyfin/series-page").Items[0])
    tRoute("GET", at + "/Shows/00000000000000000000000000000200/Episodes", 200, tFixture("jellyfin/episodes"))
end sub

sub seerrRoutes()
    tRoute("GET", "/api/v1/auth/me", 200, tFixture("seerr-me"))
    tRoute("GET", "/api/v1/request?", 200, tFixture("seerr-requests"))
    tRoute("GET", "/api/v1/discover/", 200, tFixture("seerr-page"))
    tRoute("GET", "/api/v1/search?", 200, tFixture("seerr-page"))
    tRoute("GET", "/api/v1/movie/", 200, tFixture("seerr-movie"))
    tRoute("GET", "/api/v1/tv/", 200, tFixture("seerr-tv"))
end sub

function runOp(request as object) as object
    request.role = "admin"
    m.top.request = request
    m.top.result = invalid
    runMediaRequest()
    return m.top.result
end function

' ---- What each home asks ----

' The keys a title goes by where this home has it.
function copyKeys(home as object) as object
    out = {embyKey: "", ratingKey: ""}
    if home.jellyfin then out.jellyfinKey = "jellyfin-7c1d:00000000000000000000000000000101"
    if home.emby then out.embyKey = "emby-8d3c:101"
    if home.plex then out.ratingKey = "101"
    return out
end function

function screens(home as object) as object
    keys = copyKeys(home)
    movie = {title: "Arrival", year: 2016, tmdbId: "329865"}
    movie.append(keys)
    unknown = {title: "Arrival", year: 2016, tmdbId: "329865"}
    all = [
        {op: "home", kind: "movie"}
        {op: "home", kind: "series"}
        {op: "library", kind: "movie"}
        {op: "library", kind: "series"}
        {op: "plexIndex", kind: "movie"}
        {op: "search", kind: "movie", query: "arrival"}
        {op: "collection", id: "christmas"}
        {op: "title", card: msCard(movie)}
        {op: "title", card: msCard(unknown)}
        {op: "title", card: msCard({kind: "series", title: "Breaking Bad", year: 2008, tmdbId: "1396"})}
        {op: "ready"}
        {op: "playlistPlayed", kind: "movie", title: "Arrival", year: 2016, tmdbId: "329865", position: 600, duration: 6942, state: "playing"}
        {op: "playlistPlayed", kind: "movie", title: "Arrival", year: 2016, tmdbId: "329865", position: 6900, duration: 6942, state: "stopped"}
        {op: "playlistPlexState", key: "k", kind: "episode", seriesTitle: "Breaking Bad", seriesTmdbId: "1396", season: 1, episode: 2}
    ]
    for each key in [keys.embyKey, keys.jellyfinKey, keys.ratingKey]
        if msText(key) <> ""
            all.push({op: "item", ratingKey: key})
            copy = {key: key, duration: 6942, session: "abc", started: false, transcoding: false}
            item = {ratingKey: key, plexType: "movie", tmdbId: "329865", title: "Arrival", year: 2016}
            all.push({op: "playReport", state: "playing", position: 60, copy: copy, others: invalid, item: item})
            all.push({op: "playReport", state: "stopped", position: 6900, copy: copy, others: invalid, item: item})
            all.push({op: "plexMark", mark: "watched", ratingKey: key, keys: [key]})
        end if
    end for
    all.push({op: "embyWatch", on: true, kind: "movie", key: "", title: "Arrival", year: 2016, tmdbId: "329865"})
    return all
end function

' One home's requests in order, as text: the method, the address, what was sent, and which sign-in
' went along. Play sessions are new every time, so they read as one word.
function requestsOf(home as object) as object
    useHome(home)
    session = CreateObject("roRegex", "[0-9a-f]{32}", "")
    out = []
    at = 0
    for each request in screens(home)
        freshTask()
        runOp(request)
        all = tRequests()
        out.push("# " + request.op)
        for i = at to all.count() - 1
            sent = all[i]
            line = sent.method + " " + sent.url
            if msText(sent.body) <> "" then line += " " + sent.body
            for each name in ["X-Plex-Token", "X-Emby-Token", "Authorization", "Cookie"]
                if msText(sent.headers[name]) <> "" then line += " " + name
            end for
            out.push(session.replaceAll(line, "SESSION"))
        end for
        at = all.count()
    end for
    return out
end function

sub unchangedTests(home as object, lines as object, before as object)
    name = homeName(home)
    tEqual(lines.count(), before.count(), name + ": as many requests as before Jellyfin")
    for i = 0 to lines.count() - 1
        if i < before.count() and lines[i] <> before[i]
            tEqual(lines[i], before[i], name + ": the same request as before Jellyfin")
            return
        end if
    end for
    tCheck(true, name + ": the same requests in the same order")
end sub

sub jellyfinTests(home as object, lines as object)
    name = homeName(home)
    asked = {}
    leaks = 0
    for each sent in tRequests()
        host = mid(sent.url, 8)
        host = left(host, instr(1, host, "/") - 1)
        asked[host] = true
        if instr(1, sent.url, "secret") > 0 or instr(1, sent.url, "fake-") > 0 then leaks++
        carried = FormatJson(sent.headers)
        toJellyfin = left(host, 8) = "jellyfin"
        if toJellyfin <> (instr(1, carried, "jellyfin-secret") > 0) then leaks++
        if toJellyfin and (sent.headers["X-Emby-Token"] <> invalid or sent.headers["X-Plex-Token"] <> invalid) then leaks++
    end for
    tEqual(leaks, 0, name + ": each server hears only its own token, and never in an address")
    tEqual([asked["jellyfin.test:8096"] = true, asked["emby.test:8096"] = true, asked["plex.test:32400"] = true, asked["playlist.test"] = true], [true, home.emby, home.plex, home.playlist], name + ": only what is set up is asked")
end sub

' The words on screen in one home: the badge, the play buttons and the request server's name.
sub shownTests(home as object)
    name = homeName(home)
    useHome(home)
    kinds = []
    if home.emby then kinds.push("Emby")
    if home.jellyfin then kinds.push("Jellyfin")
    if home.plex then kinds.push("Plex")
    tEqual(msKindsOn(m.store), kinds, name + ": its servers, by name")
    word = "Plex"
    if kinds.count() = 1 then word = kinds[0]
    if kinds.count() > 1 then word = "Media Server"
    tEqual(msNamesFor(m.store).name, word, name + ": what a badge calls them")
    if kinds.count() = 0 then return
    card = msCard({title: "Arrival", year: 2016, tmdbId: "329865"})
    card.append(copyKeys(home))
    result = runOp({op: "title", card: card})
    ids = []
    for each button in msPlayButtons(result)
        ids.push(button.id)
    end for
    wanted = []
    for each kind in kinds
        wanted.push(lcase(kind))
    end for
    tEqual(ids, wanted, name + ": one play button for each server, in the order of their names")
end sub

' Another server costs no more than the requests a home with only that server makes.
sub budgetTests(counts as object)
    for each home in homes()
        if home.jellyfin and (home.playlist or home.plex or home.emby)
            without = {playlist: home.playlist, plex: home.plex, emby: home.emby, jellyfin: false}
            tCheck(counts[homeName(home)] <= counts[homeName(without)] + counts["jellyfin"], homeName(home) + ": " + counts[homeName(home)].toStr() + " requests, no more than its parts, " + counts[homeName(without)].toStr() + " and " + counts["jellyfin"].toStr())
        end if
    end for
end sub
