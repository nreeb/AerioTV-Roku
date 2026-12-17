' Rules for the holiday collections, the watchlist, ready notices and the merged library.

function msCollections(month as integer) as object
    all = [
        {id: "christmas", label: "Christmas", months: [11, 12], words: "christmas|xmas|santa|noel|grinch|scrooge|nutcracker|reindeer|rudolph|frosty|elf|north pole|polar express|mistletoe|snowman|yule|jingle|krampus|home alone|love actually|wonderful life", keywords: ["christmas", "xmas", "santa claus", "christmas tree", "christmas special", "christmas eve", "holiday season"], search: ["christmas", "xmas", "santa", "grinch", "scrooge", "nutcracker", "rudolph"]},
        {id: "halloween", label: "Halloween", months: [9, 10], words: "halloween|haunted|haunting|ghost|witch|zombie|vampire|werewolf|frankenstein|dracula|hocus pocus|trick r treat|pumpkin|spooky|scream|nightmare|exorcist|conjuring|evil dead|poltergeist|beetlejuice|addams family|casper|goosebumps|coraline", keywords: ["halloween", "trick or treating", "halloween party", "jack-o'-lantern"], search: ["halloween", "hocus pocus", "trick r treat", "pumpkin"]},
        {id: "thanksgiving", label: "Thanksgiving", months: [11], words: "thanksgiving|pilgrim|harvest|planes trains|turkey day|friendsgiving", keywords: ["thanksgiving"], search: ["thanksgiving", "friendsgiving"]},
        {id: "valentines", label: "Valentine's", months: [1, 2], words: "valentine|cupid|romeo|love story|love actually|sleepless in seattle|when harry met sally|the notebook", keywords: ["valentine's day"], search: ["valentine", "cupid"]},
        {id: "easter", label: "Easter", months: [3, 4], words: "easter|bunny|egg hunt|peter rabbit|passion of the christ|easter parade", keywords: ["easter", "easter bunny", "easter egg hunt"], search: ["easter", "peter rabbit"]}
    ]
    inSeason = []
    others = []
    for each collection in all
        found = false
        for each m1 in collection.months
            if m1 = month then found = true
        end for
        if found then inSeason.push(collection) else others.push(collection)
    end for
    inSeason.append(others)
    return inSeason
end function

function msCollection(id as string) as dynamic
    for each collection in msCollections(1)
        if collection.id = id then return collection
    end for
    return invalid
end function

' Whole words, a plural "s" allowed.
function msCollectionMatches(collection as object, title as string) as boolean
    return CreateObject("roRegex", "\b(?:" + collection.words + ")s?\b", "i").isMatch(title)
end function

' ---- Watchlist ----

function msWatchIndex(list as object, card as object) as integer
    for i = 0 to list.count() - 1
        if list[i].kind = card.kind and msSameTitle(list[i], card) then return i
    end for
    return -1
end function

' Only what a row needs, since the registry is small.
function msWatchEntry(card as object) as object
    entry = {}
    for each name in ["kind", "title", "year", "tmdbId", "poster", "ratingKey", "playlistId"]
        entry[name] = card[name]
    end for
    return entry
end function

function msWatchToggle(list as object, card as object) as object
    out = []
    at = msWatchIndex(list, card)
    if at < 0 then out.push(msWatchEntry(card))
    for i = 0 to list.count() - 1
        if i <> at and out.count() < 24 then out.push(list[i])
    end for
    return out
end function

' ---- Ready to Watch ----

function msKeySet(keys as dynamic) as object
    out = {}
    for each key in msArray(keys)
        out[key] = true
    end for
    return out
end function

' Folds the latest requests into the board. A request's state is "ready", "waiting"
' or "closed". Only a title this Roku saw waiting is announced.
function msReadyUpdate(board as dynamic, requests as object, now as integer) as object
    old = msMap(board)
    waiting = {}
    for each request in requests
        if request.state = "waiting" then waiting[request.key] = true
    end for
    wasWaiting = msKeySet(old.waiting)
    dismissed = {}
    dismissedList = []
    for each key in msArray(old.dismissed)
        if not waiting.doesExist(key) and dismissedList.count() < 60
            dismissed[key] = true
            dismissedList.push(key)
        end if
    end for
    newly = []
    taken = {}
    for each request in requests
        key = request.key
        if request.state = "ready" and not waiting.doesExist(key) and wasWaiting.doesExist(key) and not dismissed.doesExist(key) and not taken.doesExist(key)
            card = msWatchEntry(request.card)
            card.key = key
            card.readyAt = now
            newly.push(card)
            taken[key] = true
        end if
    end for
    ready = []
    ready.append(newly)
    for each card in msArray(old.ready)
        if ready.count() < 12 and not taken.doesExist(card.key) and not waiting.doesExist(card.key) and not dismissed.doesExist(card.key) then ready.push(card)
    end for
    waitingList = []
    for each key in waiting
        if waitingList.count() < 40 then waitingList.push(key)
    end for
    return {board: {waiting: waitingList, ready: ready, dismissed: dismissedList}, newly: newly}
end function

function msReadyDismiss(board as dynamic, card as object) as object
    old = msMap(board)
    ready = []
    dismissed = []
    dismissed.append(msArray(old.dismissed))
    for each entry in msArray(old.ready)
        if entry.kind = card.kind and msSameTitle(entry, card)
            dismissed.push(entry.key)
        else
            ready.push(entry)
        end if
    end for
    return {waiting: msArray(old.waiting), ready: ready, dismissed: dismissed}
end function

function msReadyMessage(newly as object) as string
    if newly.count() = 0 then return ""
    if newly.count() = 1 then return newly[0].title + " is ready to watch"
    return newly.count().toStr() + " requests are ready to watch"
end function

' ---- One library from several sorted sources ----

function msSortKey(card as object) as string
    return lcase(msText(card.title))
end function

' Takes from the sources' buffers in name order until one that has more runs dry.
' A title already listed gains the other copy instead of appearing twice.
function msMergeStep(merge as object, all as object, limit = 60 as integer) as integer
    added = 0
    while added < limit
        pick = invalid
        for each source in merge.sources
            if source.buffer.count() = 0
                if not source.done then return added
            else if pick = invalid
                pick = source
            else if msSortKey(source.buffer[0]) < msSortKey(pick.buffer[0])
                pick = source
            end if
        end for
        if pick = invalid then return added
        card = pick.buffer.shift()
        keys = ["n:" + card.kind + msCleanTitle(card.title) + "|" + card.year.toStr()]
        if card.tmdbId <> "" then keys.unshift("t:" + card.kind + card.tmdbId)
        at = invalid
        for each key in keys
            if at = invalid
                at = merge.seen[key]
                ' The same name under another id is another film.
                if at <> invalid and card.tmdbId <> "" and all[at].tmdbId <> "" and all[at].tmdbId <> card.tmdbId then at = invalid
            end if
        end for
        if at <> invalid
            hit = all[at]
            for each name in ["playlistId", "ratingKey", "tmdbId", "poster"]
                if hit[name] = "" then hit[name] = card[name]
            end for
            hit.badge = msBadge(hit)
        else
            at = all.count()
            all.push(card)
            added++
        end if
        for each key in keys
            merge.seen[key] = at
        end for
    end while
    return added
end function
