' The Library screen's own code (MediaHub) driving the real library reads (MediaServerTask) against
' stand-in servers: a playlist of more than 3,000 titles and a Plex library. test.mjs leaves the parts
' below out of the screen's files; runTask here queues the request instead of starting a task.

sub main()
    m.playlistRows = playlistTitles(3050)
    newestTests()
    newestOfTwoTests()
    oldestTests()
    nameTests()
    ratingTests()
    smallRatingTests()
    unsortedServerTests()
    failureTests()
    returnTests()
    hiddenAndRailTests()
    tDone("MediaHubLibrary")
end sub

' ---- Stand-in servers ----

function playlistRow(id as integer, name as string, year as dynamic, rating as dynamic, tmdbId = invalid as dynamic) as object
    return {id: id, name: name, year: year, rating: rating, tmdb_id: tmdbId}
end function

' By name: "Title 00001" on, then the oldest, the newest and the best rated at the end of the alphabet.
' Every 40th title has no year.
function playlistTitles(count as integer) as object
    rows = []
    for i = 1 to count
        year = 1950 + (i mod 60)
        if i mod 40 = 0 then year = invalid
        rows.push(playlistRow(i, "Title " + right("00000" + i.toStr(), 5), year, "5.0"))
    end for
    rows.push(playlistRow(90001, "Zulu Best", 1980, "9.9"))
    rows.push(playlistRow(90002, "Zulu Newest", 2026, invalid, "777"))
    rows.push(playlistRow(90003, "Zulu Oldest", 1901, ""))
    return rows
end function

function queryValue(url as string, name as string) as string
    found = CreateObject("roRegex", "[?&]" + name + "=([^&]*)", "").match(url)
    if found.count() < 2 then return ""
    return found[1]
end function

' Dispatcharr's answers as its code gives them: name, year and created_at sort, anything else is
' ignored without an error; "-year" lists titles with no year first and "year" lists them last.
function requestJson(url as string, body = invalid as dynamic, bearer = "" as string, method = "GET" as string) as dynamic
    m.playlistUrls.push(url)
    page = queryValue(url, "page").toInt()
    if m.failPage = m.playlistUrls.count() then return invalid
    size = queryValue(url, "page_size").toInt()
    order = queryValue(url, "ordering")
    if m.serverIgnoresYear = true and instr(1, order, "year") > 0 then order = "name"
    cacheKey = order + "|" + queryValue(url, "year_gte")
    if m.sorted[cacheKey] = invalid then m.sorted[cacheKey] = serverOrder(m.playlistRows, order, queryValue(url, "year_gte") <> "")
    rows = m.sorted[cacheKey]
    out = []
    for i = (page - 1) * size to page * size - 1
        if i < rows.count() then out.push(rows[i])
    end for
    following = invalid
    if page * size < rows.count() then following = "more"
    return {count: rows.count(), next: following, results: out}
end function

function serverOrder(rows as object, order as string, datedOnly as boolean) as object
    dated = []
    undated = []
    for each row in rows
        if row.year = invalid then undated.push(row) else dated.push(row)
    end for
    out = []
    if order = "year,name" or order = "-year,name"
        groups = {}
        for each row in dated
            name = row.year.toStr()
            if groups[name] = invalid then groups[name] = []
            groups[name].push(row)
        end for
        years = groups.keys()
        years.sort()
        if order = "-year,name"
            years.reverse()
            if not datedOnly then out.append(undated)
        end if
        for each year in years
            out.append(groups[year])
        end for
        if order = "year,name" and not datedOnly then out.append(undated)
        return out
    end if
    out.append(rows)
    if order = "-name" then out.reverse()
    return out
end function

function requestPages(path as string) as dynamic
    return invalid
end function

' Plex: one movie library, in the order its "sort" names.
function msHttp(method as string, url as string, headers as object, body = "" as string, timeoutMs = 12000 as integer) as object
    data = {MediaContainer: {Directory: [{key: "1", type: "movie", title: "Films"}]}}
    if instr(1, url, "/all?") > 0
        m.plexUrls.push(url)
        start = queryValue(url, "X-Plex-Container-Start").toInt()
        rows = m.plexOrders[queryValue(url, "sort")]
        if rows = invalid then rows = m.plexOrders["title"]
        page = []
        for i = start to start + 59
            if i < rows.count() then page.push(rows[i])
        end for
        data = {MediaContainer: {Metadata: page}}
    end if
    return {status: 200, data: ParseJson(FormatJson(data)), headers: [], body: ""}
end function

function msReadFile(path as string) as string
    return ""
end function

function msWriteFile(path as string, text as string) as boolean
    return true
end function

function plexRow(key as string, title as string, year as integer, rating as float, tmdbId = "" as string) as object
    row = {ratingKey: key, type: "movie", title: title}
    if year > 0 then row.year = year
    if rating > 0 then row.audienceRating = rating
    if tmdbId <> "" then row.Guid = [{id: "tmdb://" + tmdbId}]
    return row
end function

' ---- The screen ----

sub runTask(slot as string, request as object)
    m.pending = {slot: slot, request: request}
end sub

' A node per card on every page would take the suite minutes; what is shown is read from shownGrid.
function cardNode(parent as object, card as object) as object
    return invalid
end function

sub drawLibBar()
end sub

sub drawGenres()
end sub

' Runs what the screen asked for until it asks for nothing more; how many reads it took.
function pump() as integer
    reads = 0
    while m.pending <> invalid
        request = m.pending.request
        m.pending = invalid
        reads++
        if reads > 400 then stop
        m.top.request = {token: "list:1", role: "admin"}
        result = opLibrary(request)
        result.op = "library"
        onList(result)
    end while
    return reads
end function

sub openLibrary(sort as string, withPlex = false as boolean)
    tRegistryReset()
    store = {clientId: "c", libSort: {movie: sort}}
    if withPlex
        store.plexToken = "t"
        store.serverId = "s"
        store.serverUri = "http://plex.test"
        store.serverToken = "t"
    end if
    msStoreWrite(store)
    m.store = msStoreRead()
    m.playlistUrls = []
    m.plexUrls = []
    m.sorted = {}
    m.pending = invalid
    m.failPage = -1
    m.serverIgnoresYear = false
    m.top = {active: true, config: {baseUrl: "http://playlist.test", apiKey: "k", role: "admin"}, playlist: {baseUrl: "http://playlist.test", apiKey: "k"}, request: {token: "list:1"}, cancelRequested: false}
    m.global = {authHeaderMode: "", httpUserAgent: ""}
    m.view = "browse"
    m.sub = "library"
    m.kind = "movie"
    m.query = ""
    m.listCard = invalid
    m.libraries = {}
    m.shelfAge = {}
    m.providers = {}
    m.providerFor = {}
    m.plexIndex = {}
    m.categoryFor = invalid
    m.hiddenView = invalid
    m.shownGrid = []
    m.tasks = {}
    m.downloads = invalid
    m.wantLetter = invalid
    m.wantContent = false
    no = function() as boolean
        return false
    end function
    m.rows = {visible: false, content: invalid, hasFocus: no, setFocus: invalid}
    m.grid = {visible: true, content: invalid, itemFocused: 0, jumpToItem: -1, hasFocus: no, setFocus: function(on as boolean) as boolean
        return on
    end function}
    m.kinds = {active: false}
    m.subs = {active: true}
    m.status = {text: "", translation: [0, 0]}
    m.credit = {translation: [0, 0], visible: false}
    m.creditText = {text: ""}
    m.libHeader = {visible: false}
    m.libTitle = {text: "", localBoundingRect: function() as object
        return {width: 100}
    end function}
    m.libCount = {text: "", translation: [0, 0], width: 0}
    m.libBar = {translation: [1000, 149], active: false}
    m.genres = {visible: false}
    m.rail = {visible: false, itemSelected: 0}
    m.categoryPicker = {visible: false}
    showLibrary()
end sub

function shownTitles(count = 0 as integer) as object
    out = []
    for each card in m.shownGrid
        if count = 0 or out.count() < count then out.push(card.title)
    end for
    return out
end function

function shownAt(title as string) as integer
    for i = 0 to m.shownGrid.count() - 1
        if m.shownGrid[i].title = title then return i
    end for
    return -1
end function

' Reads on to the end of the library, as scrolling does.
sub scrollToEnd()
    while not m.libraries.movie.done
        m.grid.itemFocused = m.shownGrid.count() - 1
        onGridFocused()
        if m.pending = invalid then stop
        pump()
    end while
end sub

' ---- The orders ----

sub newestTests()
    openLibrary("yearDesc")
    reads = pump()
    tEqual(m.shownGrid[0].title, "Zulu Newest", "the newest of the whole library, though last in the alphabet")
    tCheck(reads <= 2, "shown after the first page")
    tEqual(m.shownGrid[1].year, 2009, "then the next year")
    tEqual(m.libCount.text, "60+", "the count says more is to come")
    ' A smaller one, read to its end.
    kept = m.playlistRows
    m.playlistRows = playlistTitles(600)
    openLibrary("yearDesc")
    pump()
    first = shownTitles()
    scrollToEnd()
    tEqual(m.shownGrid.count(), 603, "every title once")
    tEqual(FormatJson(shownTitles(60)), FormatJson(first), "the first rows stay where they were")
    last = 9999
    undated = 0
    for each card in m.shownGrid
        if card.year = 0 then undated++
        if card.year > 0 and undated > 0 then tCheck(false, "a dated title after an undated one")
        if card.year > last then tCheck(false, "a year out of order")
        last = card.year
    end for
    tEqual(undated, 15, "titles with no year last")
    tEqual(m.libCount.text, "603", "the count is whole")
    m.playlistRows = kept
end sub

' Two sources, a title both have, and a Plex title with no year. The first page comes from the big
' library; a small one is read to its end.
sub newestOfTwoTests()
    m.plexOrders = {title: []}
    m.plexOrders["year:desc,titleSort"] = [plexRow("p1", "Zulu Newest Film", 2026, 7.0, "777"), plexRow("p2", "Middle", 2005, 6.0), plexRow("p3", "Undated Film", 0, 0.0)]
    openLibrary("yearDesc", true)
    pump()
    tEqual(m.shownGrid[0].badge, "Plex + Playlist", "one title for the copies of both")
    kept = m.playlistRows
    m.playlistRows = playlistTitles(200)
    openLibrary("yearDesc", true)
    pump()
    scrollToEnd()
    tEqual(m.shownGrid.count(), 205, "each title once")
    at = shownAt("Middle")
    tEqual([m.shownGrid[at - 1].year, m.shownGrid[at + 1].year], [2006, 2005], "Plex's title among the playlist's of its year, by name")
    tCheck(shownAt("Undated Film") >= 205 - 6, "Plex's undated title among the undated")
    m.playlistRows = kept
end sub

sub oldestTests()
    m.plexOrders = {title: []}
    ' Plex may list titles with no year first.
    m.plexOrders["year,titleSort"] = [plexRow("p3", "Undated Film", 0, 0.0), plexRow("p1", "Early", 1905, 6.0), plexRow("p2", "Late", 2024, 6.0)]
    openLibrary("yearAsc", true)
    pump()
    tEqual(shownTitles(2), ["Zulu Oldest", "Early"], "the oldest of both sources")
    kept = m.playlistRows
    m.playlistRows = playlistTitles(200)
    openLibrary("yearAsc", true)
    pump()
    scrollToEnd()
    tEqual(m.shownGrid.count(), 206, "every title once")
    tEqual(m.shownGrid[206 - 7].year, 2026, "the newest is the last dated title")
    for i = 206 - 6 to 205
        if m.shownGrid[i].year <> 0 then tCheck(false, "a dated title among the undated")
    end for
    tEqual(m.shownGrid[205].title, "Undated Film", "titles with no year last, by name")
    m.playlistRows = kept
end sub

sub nameTests()
    m.plexOrders = {title: [plexRow("p1", "Alpha", 2001, 6.0), plexRow("p2", "Zulu Zebra", 2001, 6.0)]}
    m.plexOrders["title:desc"] = [plexRow("p2", "Zulu Zebra", 2001, 6.0), plexRow("p1", "Alpha", 2001, 6.0)]
    openLibrary("titleDesc", true)
    pump()
    tEqual(shownTitles(3), ["Zulu Zebra", "Zulu Oldest", "Zulu Newest"], "Z to A starts at the end of the whole library")
    tCheck(m.rail.visible, "with the letter rail")
    openLibrary("titleAsc", true)
    pump()
    tEqual(shownTitles(2), ["Alpha", "Title 00001"], "A to Z as before")
    ' Lower-case names, which Dispatcharr lists after "Z", still land in their place.
    kept = m.playlistRows
    m.playlistRows = [playlistRow(1, "Echo", 2001, ""), playlistRow(2, "Yard", 2001, ""), playlistRow(3, "alfa", 2001, ""), playlistRow(4, "xXx", 2001, "")]
    openLibrary("titleDesc", true)
    pump()
    scrollToEnd()
    tEqual(shownTitles(), ["Zulu Zebra", "Yard", "xXx", "Echo", "Alpha", "alfa"], "Z to A ignores case")
    m.playlistRows = kept
end sub

sub ratingTests()
    m.plexOrders = {title: []}
    m.plexOrders["audienceRating:desc,titleSort"] = [plexRow("p1", "Loved", 2001, 9.1), plexRow("p2", "Liked", 2002, 6.0), plexRow("p3", "Unrated", 2003, 0.0)]
    openLibrary("ratingDesc", true)
    reads = pump()
    tCheck(reads <= 3, "shown without reading the whole playlist")
    tEqual(shownTitles(4), ["Loved", "Liked", "Unrated", "Title 00001"], "Plex by rating, then the playlist A to Z")
    tEqual(m.libCount.text, "62+   ·   Playlist titles shown A to Z, not by rating", "and the screen says so")
end sub

' A list small enough to hold is read whole and sorted.
sub smallRatingTests()
    kept = m.playlistRows
    m.playlistRows = [playlistRow(1, "Fine", 2001, "5.0"), playlistRow(2, "Great", 2001, "9.5"), playlistRow(3, "None", 2001, invalid)]
    for i = 4 to 150
        m.playlistRows.push(playlistRow(i, "Other " + right("000" + i.toStr(), 3), 2001, "1.0"))
    end for
    m.plexOrders = {title: []}
    m.plexOrders["audienceRating:desc,titleSort"] = [plexRow("p1", "Loved", 2001, 9.1)]
    openLibrary("ratingDesc", true)
    pump()
    tEqual(shownTitles(3), ["Great", "Loved", "Fine"], "both sources by rating")
    scrollToEnd()
    tEqual(m.shownGrid[150].title, "None", "no rating last")
    tEqual(m.libCount.text, "151", "with nothing to add")
    m.playlistRows = kept
end sub

' A server that ignores the order asked for is not shown as if it had sorted.
sub unsortedServerTests()
    m.plexOrders = {title: [plexRow("p1", "Alpha", 1990, 6.0), plexRow("p2", "Beta", 2020, 6.0)]}
    openLibrary("yearDesc", true)
    pump()
    tEqual(m.shownGrid[0].title, "Zulu Newest", "the source that sorts leads")
    tCheck(instr(1, m.libCount.text, "Plex titles shown A to Z, not by year") > 0, "Plex said to be unsorted")
    tEqual(shownAt("Alpha"), -1, "its titles wait for the sorted ones")
    openLibrary("yearDesc")
    m.serverIgnoresYear = true
    pump()
    tCheck(instr(1, m.libCount.text, "Playlist titles shown A to Z, not by year") > 0, "the same for the playlist")
    tEqual(m.shownGrid[0].title, "Title 00001", "A to Z as it says")
end sub

sub failureTests()
    openLibrary("yearDesc")
    m.failPage = 3
    pump()
    scrollToEnd()
    tEqual(m.shownGrid.count(), 120, "a page that fails ends the list")
    tEqual(m.libCount.text, "120+", "which is not called whole")
end sub

sub returnTests()
    openLibrary("yearDesc")
    pump()
    asked = m.playlistUrls.count()
    showLibrary()
    tCheck(m.pending = invalid and m.playlistUrls.count() = asked, "back within a minute, nothing is read again")
    m.store = msStoreWrite({libSort: {movie: "yearAsc"}})
    showLibrary()
    pump()
    tEqual(m.shownGrid[0].title, "Zulu Oldest", "another order is asked for")
    ' A library dropped while its next titles were on their way starts again whole.
    m.grid.itemFocused = m.shownGrid.count() - 1
    onGridFocused()
    m.libraries = {}
    pump()
    tEqual(shownTitles(1), ["Zulu Oldest"], "read again from the start")
    tEqual(m.libraries.movie.merge.sources.count(), 1, "with every source")
    ' A library read to its end is put in any order here.
    kept = m.playlistRows
    m.playlistRows = [playlistRow(1, "Fine", 2001, "5.0"), playlistRow(2, "Great", 1999, "9.5")]
    openLibrary("yearDesc")
    pump()
    m.store = msStoreWrite({libSort: {movie: "ratingDesc"}})
    showLibrary()
    tCheck(m.pending = invalid, "nothing to read")
    tEqual(shownTitles(), ["Great", "Fine"], "by rating")
    m.playlistRows = kept
end sub

sub hiddenAndRailTests()
    openLibrary("yearDesc")
    hidden = []
    for i = 0 to 29
        ' The newest year's titles after the first: "Title 00059", "Title 00119" and on.
        hidden.push({key: "playlist:" + (59 + i * 60).toStr(), kind: "movie", title: "Title " + right("00000" + (59 + i * 60).toStr(), 5), year: 2009, tmdbId: "", ratingKey: "", playlistId: (59 + i * 60).toStr(), poster: ""})
    end for
    m.store = msStoreWrite({hiddenTitles: {movie: hidden}})
    pump()
    tEqual(shownAt("Title 00059"), -1, "hidden titles are left out")
    shown = m.shownGrid.count()
    m.grid.itemFocused = shown - 1
    onGridFocused()
    tCheck(m.pending <> invalid, "and the end of what is shown still reads on")
    pump()
    tCheck(m.shownGrid.count() > shown, "with more titles")
    tCheck(not m.rail.visible, "no letter rail by year")
    m.plexOrders = {title: []}
    openLibrary("titleDesc")
    pump()
    m.wantLetter = "T"
    jumpToLetter()
    pump()
    tEqual(m.shownGrid[m.grid.jumpToItem].title, "Title 03050", "the rail finds a letter in Z to A")
end sub
