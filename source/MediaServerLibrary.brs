' Rules for the Library header shared with the other AerioTV apps: its sort orders, its title and
' count, which cards carry a source badge, and the playlist matches For You keeps between refreshes.

function msSortOptions() as object
    return [{id: "titleAsc", label: "Title · A to Z"}, {id: "titleDesc", label: "Title · Z to A"}, {id: "yearDesc", label: "Year · Newest"}, {id: "yearAsc", label: "Year · Oldest"}, {id: "ratingDesc", label: "Rating · Highest"}]
end function

function msSortId(value as dynamic) as string
    id = msText(value)
    for each option in msSortOptions()
        if option.id = id then return id
    end for
    return "titleAsc"
end function

' A new list in the chosen order. Ties keep title order, so a year or rating reads A to Z inside.
function msSortCards(cards as object, sortId as string) as object
    out = []
    for each card in cards
        card.sortTitle = msSortKey(card)
        if card.rating = invalid then card.rating = 0.0
        out.push(card)
    end for
    out.sortBy("sortTitle")
    id = msSortId(sortId)
    if id = "titleDesc" then out.sortBy("sortTitle", "r")
    if id = "yearDesc" then out.sortBy("year", "r")
    if id = "yearAsc"
        ' Titles with no year go last rather than first.
        dated = []
        undated = []
        for each card in out
            if card.year > 0 then dated.push(card) else undated.push(card)
        end for
        dated.sortBy("year")
        dated.append(undated)
        out = dated
    end if
    if id = "ratingDesc" then out.sortBy("rating", "r")
    return out
end function

' Only the order A to Z can show a library while it is still loading; the others need all of it.
function msSortNeedsAll(sortId as string) as boolean
    return msSortId(sortId) <> "titleAsc"
end function

' "All Movies", "Results" or the picked collection, studio or network, and the count beside it.
function msLibraryHeading(kind as string, query as string, pickName as string) as string
    if pickName <> "" then return pickName
    if query <> "" then return "Results"
    if kind = "series" then return "All TV Shows"
    return "All Movies"
end function

function msLibraryCount(count as integer, more as boolean) as string
    text = count.toStr()
    if count >= 1000
        rest = (count mod 1000).toStr()
        while len(rest) < 3
            rest = "0" + rest
        end while
        text = (count \ 1000).toStr() + "," + rest
    end if
    if more then text = text + "+"
    return text
end function

function msLibraryEmpty(kind as string, query as string, pickName as string) as string
    if pickName <> "" then return "No " + pickName + " titles found"
    if query <> "" then return "No results"
    if kind = "series" then return "No TV Shows"
    return "No Movies"
end function

' Where a title plays from is shown only while searching or narrowed down; a plain grid shows only
' a download on its way.
function msLibraryBadge(card as object, narrowed as boolean) as string
    if narrowed then return msText(card.badge)
    tag = msDownloadTag(card)
    if tag <> "" then return tag
    return ""
end function

' The Browse by menu: holiday collections first, the one in season tagged, then the studios; for
' shows the networks. Studios and networks need a request server.
function msBrowseByItems(kind as string, month as integer, hasRequests as boolean) as object
    out = []
    if kind = "movie"
        season = msSeasonCollection(month)
        for each collection in msCollections(month)
            label = collection.label
            if season <> invalid and collection.id = season.id then label = label + " · this season"
            out.push({label: label, card: msCard({kind: "collection", title: collection.label, key: "collection:" + collection.id, ratingKey: collection.id})})
        end for
    end if
    if hasRequests
        for each brand in msBrands(kind)
            out.push({label: brand.label, card: msCard({kind: "brand", title: brand.label, key: "brand:" + brand.id.toStr(), ratingKey: brand.id.toStr()})})
        end for
    end if
    return out
end function

' The pills under the header: All, then the playlist's groups that are not hidden.
function msGenrePills(names as object, hidden as object) as object
    out = ["All"]
    skip = msKeySet(hidden)
    for each name in names
        if skip[name] = invalid then out.push(name)
    end for
    return out
end function

function msToggleName(list as object, name as string) as object
    out = []
    found = false
    for each entry in list
        if entry = name then found = true else out.push(entry)
    end for
    if not found then out.push(name)
    return out
end function

' ---- Playlist matches For You keeps between refreshes ----

' A found title is kept an hour, a miss half an hour, so new playlist titles still turn up.
function msMatchCacheLook(cache as object, key as string, now as integer) as dynamic
    entry = cache[key]
    if entry = invalid then return invalid
    ttl = 1800
    if entry.id <> "" then ttl = 3600
    if now - entry.at > ttl then return invalid
    return entry.id
end function

sub msMatchCacheKeep(cache as object, key as string, id as string, now as integer)
    cache[key] = {id: id, at: now}
end sub

sub msMatchCachePrune(cache as object, now as integer)
    stale = []
    for each key in cache
        if msMatchCacheLook(cache, key, now) = invalid then stale.push(key)
    end for
    for each key in stale
        cache.delete(key)
    end for
end sub

function msMatchCacheKey(card as object) as string
    return card.kind + "|" + card.key
end function

' ---- Plex titles linked to the playlist's ----

' A compact index of a Plex library: TMDB id or name and year to rating key.
function msPlexIndex(items as object) as object
    index = {byId: {}, byName: {}}
    for each item in items
        if item.tmdbId <> "" then index.byId[item.tmdbId] = item.ratingKey
        name = msCleanTitle(item.title) + "|" + item.year.toStr()
        if index.byName[name] = invalid then index.byName[name] = []
        index.byName[name].push({title: item.title, year: item.year, tmdbId: item.tmdbId, ratingKey: item.ratingKey})
    end for
    return index
end function

' Marks each card Plex has too. Returns how many changed.
function msPlexLink(cards as object, index as object) as integer
    changed = 0
    for each card in cards
        if card.ratingKey = ""
            key = invalid
            if card.tmdbId <> "" then key = index.byId[card.tmdbId]
            if key = invalid and card.year > 0
                named = index.byName[msCleanTitle(card.title) + "|" + card.year.toStr()]
                if named <> invalid
                    hit = msMatch(named, card)
                    if hit <> invalid then key = hit.ratingKey
                end if
            end if
            if key <> invalid
                card.ratingKey = key
                card.badge = msBadge(card)
                changed++
            end if
        end if
    end for
    return changed
end function
