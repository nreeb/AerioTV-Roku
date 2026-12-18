' Where the media server screens join the app.

function mediaHubAllowed() as boolean
    ' A child profile's limits are the playlist server's; these servers know nothing of them.
    role = currentUserSettingsRole()
    return role = "admin" or role = "user"
end function

' A profile became active: use its account, and take one another device left for it. Only with
' Dispatcharr Sync switched on for this Roku.
sub adoptProfileSignIn()
    msStoreOwner(textValue(m.accountIdentity))
    if m.accountIdentity = "" or m.apiKey = "" or not mediaHubAllowed() then return
    connection = connectionStoreEntry(m.connectionStore, m.selectedConnectionId)
    if connection = invalid or connection.provider <> "dispatcharr" then return
    if not loadDispatcharrSyncSettings(m.registry).enabled then return
    m.adoptTask = CreateObject("roSGNode", "MediaServerTask")
    m.adoptTask.request = {op: "adopt", baseUrl: normalizeBaseUrl(m.baseUrl), apiKey: m.apiKey, authMode: textValue(m.global.authHeaderMode), userAgent: textValue(m.global.httpUserAgent)}
    m.adoptTask.control = "RUN"
end sub

function openMediaHub(kind as string, open as string) as boolean
    if userProfileGateClosed() or not mediaHubAllowed() then return false
    msStoreOwner(textValue(m.accountIdentity))
    if open <> "settings" and (m.mediaBypass = true or not msConfigured()) then return false
    stopPlayback()
    m.guide.active = false
    m.guide.visible = false
    m.screen.visible = false
    m.page = "media"
    if m.mediaHub = invalid
        m.mediaHub = m.top.findNode("mediaHub")
        m.mediaHub.observeField("exitRequested", "onMediaHubExit")
        m.mediaHub.observeField("playlistRequested", "onMediaPlaylist")
        m.mediaHub.observeField("watchlistRemoved", "onMediaWatchlistRemoved")
        m.mediaHub.observeField("notice", "onMediaNotice")
    end if
    connection = connectionStoreEntry(m.connectionStore, m.selectedConnectionId)
    xtream = connection <> invalid and connection.provider = "xtream"
    key = m.apiKey
    username = ""
    password = ""
    if xtream
        key = ""
        username = m.xcUsername
        password = m.xcPassword
    end if
    saved = []
    progress = []
    for each entry in vodState(m.accountPreferences.vod)
        if entry.watchlist and not entry.hidden and (entry.kind = "movie" or entry.kind = "series") then saved.push(entry)
        ' The playlist's titles in progress, for For You's Continue Watching and Resume buttons.
        if not entry.hidden and (entry.kind = "movie" or entry.kind = "episode") and vodResumePosition(entry, entry.duration) > 0 then progress.push({kind: entry.kind, id: entry.id, title: entry.title, seriesId: entry.seriesId, seriesTitle: entry.seriesTitle, position: entry.position, duration: entry.duration, touch: entry.touch})
    end for
    progress.sortBy("touch", "r")
    m.mediaHub.config = {kind: kind, open: open, xtream: xtream, baseUrl: m.baseUrl, apiKey: key, username: username, password: password, scope: m.accountIdentity, role: currentUserSettingsRole(), saved: saved, progress: progress, tmdbKey: textValue(m.registry.read("tmdbApiKey")), permissions: {movies: m.capabilities.movies = "allowed", series: m.capabilities.series = "allowed"}}
    m.mediaHub.active = true
    m.mediaHub.setFocus(true)
    return true
end function

sub closeMediaHub()
    if m.mediaHub = invalid then return
    m.mediaHub.active = false
    m.mediaHub.config = {}
end sub

sub onMediaHubExit()
    closeMediaHub()
    m.page = "guide"
    m.guide.visible = true
    m.guide.active = true
    resumePendingVodDeepLink()
end sub

' The playlist's own page, and back to here when it closes.
sub onMediaPlaylist(event as object)
    selected = event.getData()
    closeMediaHub()
    m.mediaHubReturn = selected.kind
    m.mediaBypass = true
    openVodLibrary(selected.kind)
    m.mediaBypass = false
    if m.page <> "library" or selected.id = "" then return
    connection = connectionStoreEntry(m.connectionStore, m.selectedConnectionId)
    if connection <> invalid and connection.provider = "xtream"
        m.vod.searchSelection = {direct: true, accountScope: m.accountIdentity, kind: selected.kind, id: selected.id, query: selected.query, play: selected.play = true}
    else
        m.vod.searchSelection = {accountScope: normalizeBaseUrl(m.baseUrl) + "|" + m.serverAccountId, kind: selected.kind, id: selected.id, query: selected.query, play: selected.play = true}
    end if
end sub

function reopenMediaHub() as boolean
    kind = m.mediaHubReturn
    m.mediaHubReturn = invalid
    if kind = invalid then return false
    return openMediaHub(kind, "back")
end function

sub onMediaWatchlistRemoved(event as object)
    saveVodChange(event.getData(), {watchlist: false})
end sub

sub onMediaNotice(event as object)
    m.top.findNode("mediaReady").callFunc("announce", event.getData())
end sub

sub onMediaReadyDue()
    if userProfileGateClosed() or not mediaHubAllowed() then return
    watcher = m.top.findNode("mediaReady")
    ' Nothing in the background while a video plays: live TV, the playlist's titles or Plex.
    if mediaPlaybackBusy()
        watcher.callFunc("later")
        return
    end if
    watcher.callFunc("check")
end sub

function mediaPlaybackBusy() as boolean
    states = []
    if m.video <> invalid then states.push(textValue(m.video.state))
    for each path in [["onDemandPlayer", "mediaVideo"], ["mediaHub", "player", "video"]]
        node = m.top
        for each id in path
            if node <> invalid then node = node.findNode(id)
        end for
        if node <> invalid then states.push(textValue(node.state))
    end for
    return msPlaybackBusy(states)
end function

' Tells Plex what was watched from the playlist, once per playback, when Setup's "Update Plex from
' playlist playback" is on and Plex has the title.
sub reportPlaylistToPlex(item as object, progress as object, identity as string)
    if m.plexReported = identity then return
    if item.kind <> "movie" and item.kind <> "episode" then return
    store = msStoreRead()
    if not msHasPlex(store) or store.playlistWatch = false then return
    m.plexReported = identity
    position = int(progress.position)
    if progress.finished = true then position = int(progress.duration)
    task = CreateObject("roSGNode", "MediaServerTask")
    task.request = {op: "playlistPlayed", kind: item.kind, tmdbId: textValue(item.tmdbId), title: textValue(item.title), year: textValue(item.year).toInt(), seriesTmdbId: textValue(item.seriesTmdbId), seriesTitle: textValue(item.seriesTitle), season: textValue(item.season).toInt(), episode: textValue(item.episode).toInt(), position: position, duration: int(progress.duration)}
    task.control = "RUN"
    m.plexWatchTask = task
end sub
