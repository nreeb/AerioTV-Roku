' For You, Search and Library, one title page, and the media server's own settings.
' The same title always opens the same page, whichever list it was picked from.

sub init()
    for each id in ["kinds", "subs", "rows", "grid", "page", "pageTitle", "pagePoster", "pageMeta", "pageText", "actions", "pageNote", "status", "player", "pinClock"]
        m[id] = m.top.findNode(id)
    end for
    m.kinds.observeField("selection", "onKind")
    m.kinds.observeField("exitRequested", "onKindsExit")
    m.subs.observeField("selection", "onSub")
    m.subs.observeField("exitRequested", "onSubsExit")
    m.rows.observeField("rowItemSelected", "onRowSelected")
    m.grid.observeField("itemSelected", "onGridSelected")
    m.grid.observeField("itemFocused", "onGridFocused")
    m.actions.observeField("itemSelected", "onAction")
    m.player.observeField("closed", "onPlayerClosed")
    m.pinClock.observeField("fire", "onPinTick")
    m.newsClock = m.top.findNode("newsClock")
    m.newsClock.observeField("fire", "onNewsTick")
    m.tasks = {}
    m.generation = 0
    m.credit = m.top.findNode("credit")
    m.creditText = m.top.findNode("creditText")
    m.status.observeField("text", "updateCredit")
end sub

sub onActive()
    m.top.visible = m.top.active
    if not m.top.active
        cancelTasks()
        m.pinClock.control = "stop"
        m.newsClock.control = "stop"
        m.player.callFunc("stopMedia")
        return
    end if
    config = m.top.config
    m.store = msStoreRead()
    m.kind = config.kind
    m.sub = "foryou"
    m.query = ""
    m.view = "browse"
    m.listCard = invalid
    m.homeRows = {}
    m.homeAge = {}
    m.libraries = {}
    m.shelfAge = {}
    ' Download tags came from the last profile's requests; this one starts with none.
    m.downloads = invalid
    m.quietHome = false
    m.newsClock.control = "start"
    m.saved = []
    m.saved.append(msArray(config.saved))
    startXtreamIndex()
    m.page.visible = false
    m.player.visible = false
    if config.open = "settings" or not msConfigured()
        showSettings()
    else
        ' Back from the playlist's page: the studio, network, collection or search that was up.
        kept = m.kept
        returning = config.open = "back" and kept <> invalid and kept.kind = m.kind and kept.scope = config.scope
        if returning
            m.sub = kept.sub
            m.query = kept.query
        end if
        showBrowse()
        if returning and kept.list <> invalid and kept.query = kept.list.title then openCard(kept.list)
    end if
    m.kept = invalid
end sub

' ---- Tasks ----

sub cancelTasks()
    for each name in m.tasks
        task = m.tasks[name]
        task.unobserveField("result")
        task.unobserveField("partial")
        task.cancelRequested = true
    end for
    m.tasks = {}
end sub

' One task per slot: a newer request replaces the older one.
sub runTask(slot as string, request as object)
    old = m.tasks[slot]
    if old <> invalid
        old.unobserveField("result")
        old.unobserveField("partial")
        old.cancelRequested = true
    end if
    m.generation++
    request.token = slot + ":" + m.generation.toStr()
    request.role = msText(m.top.config.role)
    task = CreateObject("roSGNode", "MediaServerTask")
    tagTaskForCurrentUser(task)
    task.request = request
    task.playlist = playlistSource()
    task.observeField("result", "onTaskResult")
    task.observeField("partial", "onTaskPartial")
    m.tasks[slot] = task
    task.control = "RUN"
end sub

sub startXtreamIndex()
    if m.top.config.xtream <> true or not msConfigured() then return
    if m.indexTask <> invalid and m.indexTask.state = "run" then return
    m.indexKinds = ["movie", "series"]
    nextXtreamIndex()
end sub

sub nextXtreamIndex()
    if m.indexKinds = invalid or m.indexKinds.count() = 0 then return
    m.indexTask = CreateObject("roSGNode", "MediaServerTask")
    tagTaskForCurrentUser(m.indexTask)
    m.indexTask.request = {op: "xtreamIndex", kind: m.indexKinds.shift()}
    m.indexTask.playlist = playlistSource()
    m.indexTask.observeField("result", "onXtreamIndex")
    m.indexTask.control = "RUN"
end sub

sub onXtreamIndex(event as object)
    if not m.top.active then return
    if event.getData().changed = true
        m.homeRows = {}
        m.libraries = {}
        if m.view = "browse" and m.sub = "foryou" then showForYou()
    end if
    nextXtreamIndex()
end sub

' One rule for every request prompt on these screens: a request server, and not a child.
function requestsOn() as boolean
    return msRequestsAllowed(msHasSeerr(m.store), msText(m.top.config.role))
end function

function playlistSource() as object
    config = m.top.config
    if config.xtream = true then return {xtream: true, baseUrl: config.baseUrl, username: config.username, password: config.password, scope: config.scope}
    if msText(config.apiKey) = "" then return {}
    return {baseUrl: config.baseUrl, apiKey: config.apiKey}
end function

function slotFor(token as dynamic) as string
    if token = invalid then return ""
    slot = token.split(":")[0]
    task = m.tasks[slot]
    if task = invalid or task.request.token <> token then return ""
    return slot
end function

sub onTaskPartial(event as object)
    data = event.getData()
    slot = slotFor(data.token)
    if slot = "art" then addArt(data.art)
    if slot = "list" and data.cards <> invalid then onList({op: "collection", cards: data.cards})
    if slot <> "home" or m.quietHome then return
    ' Rows belong to the tab the task was asked for, which may no longer be the open one.
    kind = m.tasks.home.request.kind
    m.homeRows[kind] = data.rows
    if m.sub = "foryou" and kind = m.kind then drawRows()
end sub

sub onTaskResult(event as object)
    result = event.getData()
    slot = slotFor(result.token)
    if slot = "" then return
    if slot = "home"
        m.store = msStoreRead()
        kind = m.tasks.home.request.kind
        m.homeRows[kind] = result.rows
        noteDownloads(result.rows)
        if m.sub = "foryou" and kind = m.kind then drawRows()
        if msText(result.message) <> "" and m.store.notify then m.top.notice = result.message
    else if slot = "art"
        addArt(result.art)
    else if slot = "cats"
        onCategories(result)
    else if slot = "list"
        onList(result)
    else if slot = "title"
        onTitle(result)
    else if slot = "request"
        if result.ok then openTitle(m.card)
        m.pageNote.text = result.message
    else if slot = "pin"
        onPin(result)
    else if slot = "servers"
        m.store = msStoreRead()
        showSettings()
        if not result.ok then m.pageNote.text = result.message
    else if slot = "seerr"
        m.store = msStoreRead()
        m.homeRows = {}
        showSettings()
        if result.ok then m.pageNote.text = "Connected" else m.pageNote.text = result.message
    end if
end sub

' ---- Browsing ----

sub showBrowse()
    m.view = "browse"
    m.page.visible = false
    permissions = m.top.config.permissions
    m.kinds.items = [{id: "movie", label: "Movies", enabled: permissions.movies}, {id: "series", label: "TV Shows", enabled: permissions.series}, {id: "guide", label: "Live TV", enabled: true}]
    m.kinds.callFunc("configureNavigation")
    m.kinds.selected = m.kind
    drawSubs()
    showSub()
end sub

sub drawSubs()
    ' The holiday in season, one press away. While it is the pick its pill is lit and clears it,
    ' and Library's own bar keeps Search from offering a second way to clear the same thing.
    season = seasonNow()
    seasonOn = msSeasonPicked(m.listCard, m.query, season)
    items = [{id: "foryou", label: "For You", enabled: true}, {id: "library", label: "Library", enabled: true}, {id: "browse", label: "Browse", enabled: true}]
    if season <> invalid then items.push({id: "season", label: season.label, enabled: true})
    m.subs.items = items
    selected = m.sub
    if seasonOn then selected = "season"
    m.subs.selected = selected
    layoutLibrary()
end sub

function seasonNow() as dynamic
    if m.kind <> "movie" then return invalid
    return msSeasonCollection(CreateObject("roDateTime").getMonth())
end function

sub showForYou()
    m.grid.visible = false
    m.rows.visible = true
    drawRows()
    if m.homeRows[m.kind] = invalid then m.status.text = "Loading..."
    ' Shown from the last answer at once, then asked again so badges stay current.
    if m.homeRows[m.kind] = invalid or m.homeAge[m.kind] = invalid or m.homeAge[m.kind].totalSeconds() > 60
        askForHome()
    end if
    focusContent()
end sub

' With rows already up, the answer replaces them whole rather than filling in piece by piece.
sub askForHome()
    m.homeAge[m.kind] = CreateObject("roTimespan")
    m.quietHome = m.homeRows[m.kind] <> invalid
    runTask("home", {op: "home", kind: m.kind, saved: m.saved})
end sub

' What is on screen is asked for again each minute, so new titles get marked.
sub onNewsTick()
    if m.view <> "browse" or m.sub <> "foryou" or m.player.visible or not msConfigured() then return
    askForHome()
end sub

' What "My Requests" says is coming down, so library cards for those titles can say it too.
sub noteDownloads(rows as object)
    for each row in msArray(rows)
        if row.title = "My Requests"
            if m.downloads = invalid then m.downloads = {}
            for each card in msArray(row.cards)
                key = msDownloadKey(card)
                tag = msDownloadTag(card)
                if tag <> "" then m.downloads[key] = tag else m.downloads.delete(key)
            end for
        end if
    end for
end sub

function cardNode(parent as object, card as object) as object
    node = parent.createChild("ContentNode")
    headers = {}
    if card.playlistId <> "" then headers = dispatcharrRequestHeaders(msText(m.top.config.apiKey), msText(m.global.authHeaderMode), msText(m.global.httpUserAgent))
    shown = card
    tag = invalid
    if m.downloads <> invalid then tag = m.downloads[msDownloadKey(card)]
    if tag <> invalid
        shown = {}
        shown.append(card)
        shown.badge = tag
    end if
    node.addFields({card: shown, headers: headers})
    return node
end function

' The view picked in the row under Movies and TV Shows.
sub showSub()
    if m.sub = "foryou"
        showForYou()
    else if m.sub = "browse"
        showTiles()
    else
        showLibrary()
    end if
end sub

' Browse: holiday collections, studios and networks as tiles. Picking one opens it in Library.
sub showTiles()
    m.grid.visible = false
    m.rows.visible = true
    m.tileRows = msBrowseRows(m.kind, CreateObject("roDateTime").getMonth(), requestsOn())
    drawTiles()
    askForArt()
    focusContent()
end sub

' The tiles with whatever art has arrived; a tile keeps its color until then.
sub drawTiles()
    if m.art = invalid then m.art = msArtCacheRead()
    content = CreateObject("roSGNode", "ContentNode")
    m.shownRows = []
    for each row in msArtApply(m.tileRows, m.art, m.kind)
        parent = content.createChild("ContentNode")
        parent.title = row.title
        for each card in row.cards
            cardNode(parent, card)
        end for
        m.shownRows.push(row.cards)
    end for
    m.rows.content = content
    if content.getChildCount() > 0
        m.status.text = ""
    else if msHasSeerr(m.store)
        m.status.text = "Nothing to browse here."
    else
        m.status.text = "Connect a request server in Setup to browse studios and networks."
    end if
    updateCredit()
end sub

' Logos and backdrops from TMDB, read on the task thread, only with a TMDB key and never while
' a video plays. What is already known is not asked for again.
sub askForArt()
    key = msText(m.top.config.tmdbKey).trim()
    if key = "" or m.tileRows = invalid or mediaPlaying() then return
    running = m.tasks.art
    if running <> invalid and running.state = "run" and running.request.kind = m.kind then return
    if m.art = invalid then m.art = msArtCacheRead()
    wanted = msArtWanted(m.tileRows, m.kind, m.art)
    if wanted.count() > 0 then runTask("art", {op: "browseArt", kind: m.kind, tmdbKey: key, tiles: wanted})
end sub

sub addArt(art as dynamic)
    if type(art) <> "roAssociativeArray" or art.count() = 0 then return
    if m.art = invalid then m.art = {}
    m.art.append(art)
    if m.sub <> "browse" or m.rows.content = invalid or m.shownRows = invalid then return
    ' In place, so the row keeps its place and focus as each picture arrives.
    for r = 0 to m.shownRows.count() - 1
        row = m.rows.content.getChild(r)
        cards = m.shownRows[r]
        for i = 0 to cards.count() - 1
            url = art[msArtKey(cards[i], m.kind)]
            if row <> invalid and url <> invalid
                copy = {}
                copy.append(cards[i])
                copy.poster = url
                cards[i] = copy
                node = row.getChild(i)
                if node <> invalid then node.card = copy
            end if
        end for
    end for
end sub

function mediaPlaying() as boolean
    video = m.player.findNode("video")
    if video = invalid then return false
    return msPlaybackBusy([msText(video.state)])
end function

' TMDB's credit under the titles, in the status line's place, with the key line only while
' no key is set. Never under a loading or empty message.
sub updateCredit()
    node = m.rows
    if m.sub = "library" then node = m.grid
    count = 0
    if node.content <> invalid then count = node.content.getChildCount()
    shown = msTmdbCreditShown(m.status.text, count)
    m.credit.visible = shown
    if shown then m.creditText.text = msTmdbCredit(msText(m.top.config.tmdbKey).trim() <> "")
end sub

sub drawRows()
    if m.view <> "browse" or m.sub <> "foryou" then return
    rows = m.homeRows[m.kind]
    if rows = invalid then rows = []
    focused = m.rows.rowItemFocused
    content = CreateObject("roSGNode", "ContentNode")
    m.shownRows = []
    offer = plexOfferRow()
    if offer <> invalid
        shown = [offer]
        shown.append(rows)
        rows = shown
    end if
    for each row in rows
        parent = content.createChild("ContentNode")
        parent.title = row.title
        for each card in row.cards
            cardNode(parent, card)
        end for
        m.shownRows.push(row.cards)
    end for
    hadFocus = m.rows.hasFocus()
    m.rows.content = content
    if focused <> invalid and focused.count() = 2 and focused[0] >= 0 and focused[0] < m.shownRows.count() then m.rows.jumpToRowItem = focused
    if content.getChildCount() > 0
        m.status.text = ""
        if hadFocus then m.rows.setFocus(true)
    else
        m.status.text = "Nothing to show yet. Connect Plex or a request server in AerioTV Settings."
    end if
    updateCredit()
    if m.wantContent = true and content.getChildCount() > 0 then focusContent()
end sub

sub showLibrary()
    m.rows.visible = false
    m.grid.visible = true
    if m.query <> ""
        m.status.text = "Searching..."
        m.grid.content = CreateObject("roSGNode", "ContentNode")
        runTask("list", {op: "search", kind: m.kind, query: m.query})
    else if m.libraries[m.kind] <> invalid and m.shelfAge[m.kind] <> invalid and m.shelfAge[m.kind].totalSeconds() <= 60
        drawGrid(m.libraries[m.kind].all)
    else
        m.status.text = "Loading..."
        m.grid.content = CreateObject("roSGNode", "ContentNode")
        m.libraries.delete(m.kind)
        m.shelfAge[m.kind] = CreateObject("roTimespan")
        runTask("list", {op: "library", kind: m.kind, category: categoryNow()})
    end if
    focusContent()
end sub

sub onList(result as object)
    if m.sub <> "library" then return
    if result.op <> "library"
        drawGrid(result.cards)
        return
    end if
    if m.query <> "" then return
    shelf = m.libraries[m.kind]
    if shelf = invalid then shelf = {all: [], merge: {seen: {}}, done: false}
    shelf.merge.sources = result.sources
    added = msMergeStep(shelf.merge, shelf.all)
    more = false
    for each source in shelf.merge.sources
        if source.buffer.count() > 0 or not source.done then more = true
    end for
    shelf.done = not more
    m.libraries[m.kind] = shelf
    if added = 0 and more
        loadMore()
    else
        drawGrid(shelf.all)
    end if
end sub

sub loadMore()
    runTask("list", {op: "library", kind: m.kind, sources: m.libraries[m.kind].merge.sources})
end sub

sub drawGrid(cards as object)
    focused = m.grid.itemFocused
    content = CreateObject("roSGNode", "ContentNode")
    for each card in cards
        cardNode(content, card)
    end for
    m.shownGrid = cards
    hadFocus = m.grid.hasFocus()
    m.grid.content = content
    if focused > 0 and focused < cards.count() then m.grid.jumpToItem = focused
    if cards.count() = 0
        m.status.text = "No results."
    else
        m.status.text = ""
        if hadFocus or m.wantContent = true then focusContent()
    end if
    updateCredit()
end sub

sub onGridFocused()
    if m.sub <> "library" or m.query <> "" then return
    shelf = m.libraries[m.kind]
    if shelf = invalid or shelf.done or m.grid.itemFocused < shelf.all.count() - 14 then return
    if m.tasks.list <> invalid and m.tasks.list.state = "run" then return
    loadMore()
end sub

sub focusContent()
    node = m.rows
    if m.sub = "library" then node = m.grid
    if node.content <> invalid and node.content.getChildCount() > 0
        m.wantContent = false
        m.kinds.active = false
        m.subs.active = false
        if m.libBar <> invalid then m.libBar.active = false
        node.setFocus(true)
    else
        m.wantContent = true
        m.subs.active = true
    end if
end sub

sub onKind()
    choice = m.kinds.selection
    if choice = "guide"
        m.top.exitRequested = true
        return
    end if
    m.kind = choice
    m.query = ""
    showBrowse()
end sub

sub onKindsExit()
    if m.kinds.exitRequested = "back" then m.top.exitRequested = true else m.subs.active = true
end sub

sub onSub()
    choice = m.subs.selection
    if choice = "signin"
        ' A sign-in of this profile's own, so the shared one stays as it is.
        m.store = msStoreOwnAccount({pendingOwn: true})
        showSettings()
        onSetting("signin")
    else if choice = "notnow"
        msDismissPlexPrompt()
        drawSubs()
    else if choice = "season"
        season = seasonNow()
        if msSeasonPicked(m.listCard, m.query, season)
            ' Its lit pill toggles it off, back to the whole library.
            m.query = ""
            m.listCard = invalid
            m.sub = "library"
            drawSubs()
            showLibrary()
        else if season <> invalid
            openCard(msCard({kind: "collection", title: season.label, key: "collection:" + season.id, ratingKey: season.id}))
        end if
    else if choice = "category"
        openCategoryPicker()
    else if choice = "search"
        if m.query <> ""
            ' Clear Search also drops a picked collection, studio or network.
            m.query = ""
            m.listCard = invalid
            m.sub = "library"
            drawSubs()
            showLibrary()
        else
            askText("Search", "", "onSearchText")
        end if
    else
        m.sub = choice
        m.query = ""
        m.listCard = invalid
        drawSubs()
        showSub()
    end if
end sub

sub onSubsExit()
    if m.subs.exitRequested <> "down"
        m.kinds.active = true
    else if libraryBarShown()
        activateLibraryBar()
    else
        focusContent()
    end if
end sub

sub askText(title as string, value as string, callback as string)
    m.dialog = CreateObject("roSGNode", "StandardKeyboardDialog")
    m.dialog.title = title
    m.dialog.textEditBox.voiceEnabled = true
    m.dialog.text = value
    m.dialog.buttons = ["OK", "Cancel"]
    m.dialog.observeField("buttonSelected", callback)
    m.top.getScene().dialog = m.dialog
end sub

function takeText() as string
    text = ""
    if m.dialog.buttonSelected = 0 then text = m.dialog.text.trim()
    m.dialog.close = true
    return text
end function

sub onSearchText()
    text = takeText()
    if text = ""
        focusContent()
        return
    end if
    m.query = text
    m.listCard = invalid
    m.sub = "library"
    drawSubs()
    showLibrary()
end sub

' ---- One title ----

sub onRowSelected()
    picked = m.rows.rowItemSelected
    openCard(m.shownRows[picked[0]][picked[1]])
end sub

sub onGridSelected()
    openCard(m.shownGrid[m.grid.itemSelected])
end sub

sub openCard(card as object)
    if card.kind = "action"
        onPlexOffer(card)
        return
    end if
    if card.kind = "brand" or card.kind = "collection"
        m.listCard = card
        m.sub = "library"
        m.query = card.title
        drawSubs()
        m.rows.visible = false
        m.grid.visible = true
        m.grid.content = CreateObject("roSGNode", "ContentNode")
        m.status.text = "Loading..."
        if card.kind = "brand"
            runTask("list", {op: "brand", kind: m.kind, id: card.ratingKey.toInt()})
        else
            runTask("list", {op: "collection", kind: m.kind, id: card.ratingKey})
        end if
        focusContent()
        return
    end if
    openTitle(card)
end sub

sub openTitle(card as object)
    m.view = "title"
    m.card = card
    m.title = invalid
    m.episodeMode = false
    m.page.visible = true
    m.pageTitle.text = card.title
    m.pagePoster.uri = card.poster
    drawMeta(card)
    m.pageText.text = card.overview
    m.pageNote.text = ""
    setActions([{label: "Loading...", id: ""}])
    m.actions.setFocus(true)
    ' The task must not edit the card a list is still showing.
    copy = {}
    copy.append(card)
    runTask("title", {op: "title", card: copy})
end sub

sub drawMeta(card as object)
    meta = ""
    if card.year > 0 then meta = card.year.toStr()
    if card.kind = "series" then kind = "Series" else kind = "Movie"
    if meta <> "" then meta = meta + "  ·  " + kind else meta = kind
    m.pageMeta.text = meta
    drawBadges(msPageBadges(card))
end sub

' Pills in the poster colors: where it plays from, then how a request stands.
sub drawBadges(badges as object)
    row = m.top.findNode("pageBadges")
    while row.getChildCount() > 0
        row.removeChildIndex(0)
    end while
    for each text in badges
        ink = msBadgeColor(text)
        if left(text, 7) = "Not on " then ink = msBadgeColor("Request")
        pill = row.createChild("Group")
        label = CreateObject("roSGNode", "Label")
        label.font = "font:SmallestBoldSystemFont"
        label.text = text
        label.color = ink
        width = label.boundingRect().width + 32
        fill = pill.createChild("Rectangle")
        fill.width = width
        fill.height = 40
        ' The same hue, faint, behind ink at full strength.
        fill.color = left(ink, 8) + "40"
        label.translation = [16, 6]
        pill.appendChild(label)
    end for
end sub

sub setActions(actions as object)
    m.actionList = actions
    content = CreateObject("roSGNode", "ContentNode")
    for each action in actions
        content.createChild("ContentNode").title = action.label
    end for
    m.actions.content = content
end sub

sub onTitle(result as object)
    if m.view <> "title" then return
    m.title = result
    card = result.card
    m.card = card
    drawMeta(card)
    m.pageText.text = card.overview
    if m.pagePoster.uri = "" then m.pagePoster.uri = card.poster
    drawTitleActions()
end sub

' Every place it can be watched from, then what can be asked for, in the order the other apps use.
sub drawTitleActions()
    result = m.title
    card = result.card
    actions = []
    resuming = false
    ' Every play button first, each named for where it plays from, the playlist's ahead of Plex's.
    if card.playlistId <> "" then actions.push({label: "Play from Playlist", id: "playlist"})
    if card.ratingKey <> ""
        if card.kind = "movie" and result.movie <> invalid
            if result.movie.viewOffset > 0
                resuming = true
                label = "Resume from Plex"
                timeLeft = msTimeLeft(result.movie.viewOffset, result.movie.duration)
                if timeLeft <> "" then label = label + "  ·  " + timeLeft
                actions.push({label: label, id: "plex"})
            else
                actions.push({label: "Play from Plex", id: "plex"})
            end if
        else if card.kind = "series" and result.episodes.count() > 0
            e = result.nextUp
            actions.push({label: "Play S" + e.season.toStr() + " E" + e.episode.toStr() + " from Plex", id: "next"})
        end if
    end if
    label = msRequestLabel(card, result.seasons)
    if label <> "" and requestsOn() then actions.push({label: label, id: "request"})
    label = "Add to Watchlist"
    if msWatchIndex(m.store.watchlist, card) >= 0 or msWatchIndex(m.saved, savedShape(card)) >= 0 or msText(card.plexWatch) <> "" then label = "Remove from Watchlist"
    actions.push({label: label, id: "watchlist"})
    if card.kind = "series" and card.ratingKey <> "" and result.episodes.count() > 0 then actions.push({label: "Episodes on Plex", id: "episodes"})
    if card.kind = "series" and card.playlistId <> "" then actions.push({label: "Episodes in Playlist", id: "playlistEpisodes"})
    if resuming then actions.push({label: "Start Over from Plex", id: "restart"})
    ' A line under the page rather than a row in the list: there is nothing to press.
    line = msStatusLine(card)
    if line <> "" then m.pageNote.text = line
    if card.kind = "series" and requestsOn()
        for each season in result.seasons
            if season.requestable and msRequestLabel(card, result.seasons) <> "" then actions.push({label: "Request Season " + season.number.toStr(), id: "season", number: season.number})
        end for
    end if
    for each entry in msArray(msMap(m.store.board).ready)
        if entry.kind = card.kind and msSameTitle(entry, card) then actions.push({label: "Remove from Ready to Watch", id: "dismiss"})
    end for
    setActions(actions)
    drawBadges(msPageBadges(card))
    if m.page.visible and not m.player.visible then m.actions.setFocus(true)
end sub

sub onAction()
    if m.view = "settings"
        onSetting(m.actionList[m.actions.itemSelected].id)
        return
    end if
    action = m.actionList[m.actions.itemSelected]
    card = m.card
    if action.id = "watchlist"
        toggleWatchlist(card)
    else if action.id = "dismiss"
        dismissReady(card)
        drawTitleActions()
    else if action.id = "playlist" or action.id = "playlistEpisodes"
        m.kept = {kind: m.kind, scope: m.top.config.scope, sub: m.sub, query: m.query, list: m.listCard}
        m.top.playlistRequested = {kind: card.kind, id: card.playlistId, query: card.title, play: action.id = "playlist"}
    else if action.id = "plex"
        play(card.ratingKey, m.title.movie.viewOffset)
    else if action.id = "restart"
        play(card.ratingKey, 0)
    else if action.id = "next"
        play(m.title.nextUp.ratingKey, m.title.nextUp.viewOffset)
    else if action.id = "episode"
        play(action.ratingKey, action.start)
    else if action.id = "episodes"
        m.episodeMode = true
        actions = []
        for each e in m.title.episodes
            label = "S" + e.season.toStr() + " E" + e.episode.toStr() + "  " + e.title
            if e.viewCount > 0 then label = label + "  (Watched)"
            actions.push({label: label, id: "episode", ratingKey: e.ratingKey, start: e.viewOffset})
        end for
        setActions(actions)
    else if action.id = "request" or action.id = "season"
        seasons = []
        if action.id = "season"
            seasons.push(action.number)
        else if card.kind = "series"
            for each season in m.title.seasons
                if season.requestable then seasons.push(season.number)
            end for
        end if
        m.pageNote.text = "Requesting..."
        runTask("request", {op: "request", kind: card.kind, tmdbId: card.tmdbId, seasons: seasons})
    end if
end sub

' The playlist's own To Watch entries carry a title and an id, nothing else.
function savedShape(card as object) as object
    return {kind: card.kind, title: card.title, year: card.year, tmdbId: "", playlistId: card.playlistId}
end function

sub toggleWatchlist(card as object)
    m.store = msStoreRead()
    saved = msWatchIndex(m.saved, savedShape(card))
    plexKey = msText(card.plexWatch)
    removing = saved >= 0 or msWatchIndex(m.store.watchlist, card) >= 0 or plexKey <> ""
    if removing
        card.plexWatch = ""
        if saved >= 0
            m.top.watchlistRemoved = m.saved[saved]
            m.saved.delete(saved)
        end if
        if msWatchIndex(m.store.watchlist, card) >= 0 then m.store = msStoreWrite({watchlist: msWatchToggle(m.store.watchlist, card)})
    else
        m.store = msStoreWrite({watchlist: msWatchToggle(m.store.watchlist, card)})
    end if
    ' The Plex watchlist follows, when this profile is signed in to Plex.
    if m.store.plexToken <> "" then runTask("plexWatch", {op: "plexWatch", on: not removing, key: plexKey, kind: card.kind, title: card.title, year: card.year, tmdbId: card.tmdbId})
    m.homeRows = {}
    at = m.actions.itemFocused
    drawTitleActions()
    m.actions.jumpToItem = at
end sub

sub dismissReady(card as object)
    m.store = msStoreWrite({board: msReadyDismiss(msStoreRead().board, card)})
    m.homeRows = {}
end sub

sub closePage()
    if m.view = "title" and m.episodeMode = true
        m.episodeMode = false
        drawTitleActions()
        return
    end if
    m.view = "browse"
    m.page.visible = false
    layoutLibrary()
    if m.sub = "foryou" and m.homeRows[m.kind] = invalid then showForYou() else focusContent()
    ' Art held back while a video played is asked for now.
    if m.sub = "browse" then askForArt()
end sub

' ---- Playback ----

sub play(ratingKey as string, start as integer)
    ' A For You refresh still running reads the whole Plex library, and Browse art reads TMDB;
    ' both wait until playback ends.
    for each slot in ["home", "art"]
        task = m.tasks[slot]
        if task <> invalid
            task.unobserveField("result")
            task.unobserveField("partial")
            task.cancelRequested = true
            m.tasks.delete(slot)
            if slot = "home" then m.homeAge.delete(m.kind)
        end if
    end for
    dismissReady(m.card)
    m.player.visible = true
    m.player.request = {ratingKey: ratingKey, start: start}
    m.player.setFocus(true)
    m.player.callFunc("focusPlayer")
end sub

sub onPlayerClosed()
    m.player.visible = false
    if m.card <> invalid and m.view = "title"
        ' Watched state and resume position have moved.
        m.homeRows = {}
        openTitle(m.card)
    end if
end sub

' ---- Setup ----

sub showSettings()
    m.view = "settings"
    m.pinClock.control = "stop"
    m.store = msStoreRead()
    m.page.visible = true
    m.pagePoster.uri = ""
    m.pageTitle.text = "Media Server Integration"
    m.pageMeta.text = ""
    drawBadges([])
    m.pageNote.text = ""
    plex = "Plex: not connected"
    if m.store.plexToken <> ""
        plex = "Signed in as " + m.store.plexUser
        if m.store.serverName <> "" then plex += chr(10) + "Server: " + m.store.serverName
    end if
    requests = "Request server: not connected"
    if msHasSeerr(m.store) then requests = "Request server: " + m.store.seerrUrl
    m.pageText.text = "Browse and play your Plex libraries in AerioTV." + chr(10) + plex + chr(10) + chr(10) + "Find and request movies and shows. Signs in with your Plex account." + chr(10) + requests
    actions = []
    if m.store.plexToken = ""
        actions.push({label: "Sign In to Plex", id: "signin"})
    else
        actions.push({label: "Reconnect", id: "servers"})
        actions.push({label: "Server Address", id: "address"})
        if msHasSeerr(m.store) then actions.push({label: "Disconnect", id: "disconnect"})
        actions.push({label: "Sign Out", id: "signout"})
    end if
    if msHasSeerr(m.store)
        state = "Off"
        if m.store.notify then state = "On"
        actions.push({label: "Notify Me When Ready: " + state, id: "notify"})
    end if
    if msConfigured() then actions.push({label: "Browse Libraries", id: "browse"})
    setActions(actions)
    m.actions.setFocus(true)
end sub

sub onSetting(id as string)
    if id = "signin"
        m.pageNote.text = "Contacting Plex..."
        runTask("pin", {op: "pinCreate"})
    else if id = "servers"
        m.pageNote.text = "Connecting..."
        runTask("servers", {op: "plexServers"})
    else if id = "address"
        askText("Request server address", m.store.seerrUrl, "onAddressText")
    else if id = "disconnect"
        msStoreWrite({seerrUrl: "", seerrCookie: ""})
        m.homeRows = {}
        showSettings()
    else if id = "signout"
        msStoreWrite({plexToken: "", plexUser: "", serverId: "", serverName: "", serverUri: "", serverToken: "", seerrUrl: "", seerrCookie: "", watchlist: [], board: {}})
        m.homeRows = {}
        m.libraries = {}
        showSettings()
    else if id = "notify"
        msStoreWrite({notify: not m.store.notify})
        showSettings()
    else if id = "browse"
        m.sub = "foryou"
        showBrowse()
    end if
end sub

sub onAddressText()
    text = takeText()
    m.actions.setFocus(true)
    if text = "" then return
    m.pageNote.text = "Connecting..."
    runTask("seerr", {op: "seerrSignIn", address: text})
end sub

sub onPin(result as object)
    if result.op = "pinCreate"
        if not result.ok
            m.pageNote.text = result.message
            return
        end if
        m.pin = result.pin
        m.pinTries = 0
        m.pageNote.text = "Go to plex.tv/link and enter " + m.pin.code
        m.pinClock.control = "start"
    else if result.ok
        m.pinClock.control = "stop"
        m.pageNote.text = "Connecting..."
        runTask("servers", {op: "plexServers"})
    end if
end sub

sub onPinTick()
    m.pinTries++
    if m.view <> "settings" or m.pinTries > 200
        m.pinClock.control = "stop"
        return
    end if
    if m.tasks.pin <> invalid and m.tasks.pin.state = "run" then return
    runTask("pin", {op: "pinCheck", pin: m.pin})
end sub

function onKeyEvent(key as string, press as boolean) as boolean
    if not m.top.active or not press then return false
    if m.player.visible then return true
    if key = "back"
        if closeCategoryPicker() then return true
        if m.view = "title"
            closePage()
        else if m.view = "settings"
            m.pinClock.control = "stop"
            msDropUnfinishedSignIn()
            m.store = msStoreRead()
            if msConfigured() and m.top.config.open <> "settings" then showBrowse() else m.top.exitRequested = true
        else if libraryBarShown() and m.libBar.active
            activateSubs()
        else if not m.subs.active and not m.kinds.active
            activateSubs()
        else
            m.top.exitRequested = true
        end if
        return true
    end if
    if key = "up" and m.view = "browse" and (m.rows.hasFocus() or m.grid.hasFocus())
        if m.sub = "library" and libraryBarShown() then activateLibraryBar() else activateSubs()
        return true
    end if
    return false
end function
