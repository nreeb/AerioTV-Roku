' Every mix of a playlist, Plex, Emby and Jellyfin: sixteen homes, each through the same screens and
' playback. A home without Jellyfin must ask exactly what it asked before there was a Jellyfin: the
' requests of those eight are recorded in tests/fixtures/media-server/requests-before-jellyfin.json,
' taken from the version before it.

sub main()
    for each home in homes()
        recordTests(home)
    end for
    tDone("MediaServerMixes")
end sub

' ---- The homes ----

function homes() as object
    out = []
    for playlist = 0 to 1
        for plex = 0 to 1
            for emby = 0 to 1
                out.push({playlist: playlist = 1, plex: plex = 1, emby: emby = 1, jellyfin: false})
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
    for each key in [keys.embyKey, keys.ratingKey]
        if key <> ""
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

sub recordTests(home as object)
    for each line in requestsOf(home)
        print "RECORD " + homeName(home) + " " + line
    end for
end sub
