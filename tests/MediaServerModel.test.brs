sub main()
    if msCleanTitle("EN - The Thing (1982) [4K]") <> "thething" then stop
    if not msSameTitle({tmdbId: "", title: "Up", year: 2009}, {tmdbId: "1", title: "UP (2009)", year: 2009}) then stop
    if msSameTitle({tmdbId: "", title: "The Thing", year: 1982}, {tmdbId: "", title: "The Thing", year: 2011}) then stop
    two = [{title: "Dune", year: 2021, tmdbId: ""}, {title: "Dune", year: 2021, tmdbId: "11"}]
    if msMatch(two, {title: "Dune", year: 2021, tmdbId: "10"}) <> invalid then stop
    if msMatch([two[0]], {title: "Dune", year: 2021, tmdbId: "10"}) = invalid then stop
    if msMatch([two[0]], {title: "Dune", year: 0, tmdbId: "10"}) <> invalid then stop
    card = msCard({title: "A", tmdbId: "5"})
    if msBadge(card) <> "Request" then stop
    card.playlistId = "9"
    if msBadge(card) <> "In Playlist" then stop
    card.status = 5
    if msBadge(card) <> "Plex + Playlist" then stop
    if msRequestLabel(msCard({title: "A", tmdbId: "5", playlistId: "9"}), []) <> "Get on Plex" then stop
    if msRequestLabel(msCard({title: "A", tmdbId: "5"}), []) <> "Request" then stop
    badges = msPageBadges(msCard({title: "A", tmdbId: "5"}))
    if badges.count() <> 1 or badges[0] <> "Not on Plex yet" then stop
    badges = msPageBadges(msCard({title: "A", tmdbId: "5", playlistId: "9", status: 3, downloading: true, percent: 64}))
    if badges.count() <> 2 or badges[0] <> "In Playlist" or badges[1] <> "Downloading 64%" then stop
    badges = msPageBadges(msCard({title: "A", tmdbId: "5", ratingKey: "3", playlistId: "9"}))
    if badges.count() <> 1 or badges[0] <> "Plex + Playlist" then stop
    if msTimeLeft(86 * 60 + 1, 128 * 60) <> "42 min left" then stop
    if msTimeLeft(600, 75 * 60) <> "1h 5m left" then stop
    if msTimeLeft(0, 600) <> "" or msTimeLeft(10, 0) <> "" then stop
    if msRequestLabel(msCard({title: "A", tmdbId: "5", ratingKey: "3"}), []) <> "" then stop
    seasons = msSeerrSeasons({mediaInfo: {seasons: [{seasonNumber: 1, status: 5}]}, seasons: [{seasonNumber: 0}, {seasonNumber: 1}, {seasonNumber: 2}]})
    if seasons.count() <> 2 or not seasons[1].requestable or seasons[0].requestable then stop
    if msRequestLabel(msCard({kind: "series", title: "S", tmdbId: "7"}), seasons) <> "Request Missing Seasons" then stop
    movie = msSeerrCard(ParseJson("{" + chr(34) + "id" + chr(34) + ":12," + chr(34) + "mediaType" + chr(34) + ":" + chr(34) + "movie" + chr(34) + "," + chr(34) + "title" + chr(34) + ":" + chr(34) + "M" + chr(34) + "," + chr(34) + "releaseDate" + chr(34) + ":" + chr(34) + "2020-01-01" + chr(34) + "}"))
    if movie = invalid or movie.tmdbId <> "12" or movie.year <> 2020 or movie.badge <> "Request" then stop
    if msSeerrAddress("192.168.1.5:5055/") <> "http://192.168.1.5:5055" then stop
    if msSeerrAddress("https://user@host") <> "" then stop
    episodes = [{viewOffset: 0, viewCount: 1}, {viewOffset: 0, viewCount: 0, episode: 2}]
    if msNextEpisode(episodes).episode <> 2 then stop
    watch = msStallWatch()
    if msStallTick(watch, 1, false, true) then stop
    if msStallTick(watch, 20, true, true) then stop
    if not msStallTick(watch, 32, true, true) then stop
    listTests()
    profilePlexTests()
    promptTests()
    print "ALL TESTS PASSED"
end sub

sub listTests()
    if msBadge(msCard({title: "A", ratingKey: "1"})) <> "On Plex" then stop
    if msBadge(msCard({title: "A", status: 4})) <> "Partly on Plex" then stop
    if msBadge(msCard({title: "A", status: 4, playlistId: "2"})) <> "Plex + Playlist" then stop
    if msCollections(12)[0].id <> "christmas" or msCollections(10)[0].id <> "halloween" then stop
    ' Browse: the holiday in season first and marked, studios with a request server, networks for shows.
    if msSeasonCollection(12).id <> "christmas" or msSeasonCollection(10).id <> "halloween" then stop
    if msSeasonCollection(7) <> invalid then stop
    december = msBrowseRows("movie", 12, true)
    if december.count() <> 2 or december[0].title <> "Collections" or december[1].title <> "Studios" then stop
    if december[0].cards[0].title <> "Christmas" or december[0].cards[0].badge <> "This season" or december[0].cards[1].badge <> "" then stop
    if december[0].cards[0].kind <> "collection" or december[1].cards[0].kind <> "brand" then stop
    if msBrowseRows("movie", 7, true)[0].cards[0].badge <> "" then stop
    if msBrowseRows("movie", 12, false).count() <> 1 then stop
    shows = msBrowseRows("series", 12, true)
    if shows.count() <> 1 or shows[0].title <> "Networks" or shows[0].cards[0].title <> "Netflix" then stop
    if msBrowseRows("series", 12, false).count() <> 0 then stop
    halloween = msCollection("halloween")
    if not msCollectionMatches(halloween, "The Ghosts of Summer") or msCollectionMatches(halloween, "Ghostbusters Again") then stop
    body = ParseJson("{" + chr(34) + "MediaContainer" + chr(34) + ":{" + chr(34) + "Metadata" + chr(34) + ":[{" + chr(34) + "ratingKey" + chr(34) + ":" + chr(34) + "abc1" + chr(34) + "," + chr(34) + "type" + chr(34) + ":" + chr(34) + "movie" + chr(34) + "," + chr(34) + "title" + chr(34) + ":" + chr(34) + "Heat" + chr(34) + "," + chr(34) + "year" + chr(34) + ":1995,"+ chr(34) + "Guid" + chr(34) + ":[{" + chr(34) + "id" + chr(34) + ":" + chr(34) + "tmdb://949" + chr(34) + "}]},{" + chr(34) + "ratingKey" + chr(34) + ":" + chr(34) + "abc3" + chr(34) + "," + chr(34) + "type" + chr(34) + ":" + chr(34) + "episode" + chr(34) + "," + chr(34) + "title" + chr(34) + ":" + chr(34) + "X" + chr(34) + "}]}}")
    watched = msPlexWatchItems(body)
    if watched.count() <> 1 or watched[0].discoverKey <> "abc1" or watched[0].tmdbId <> "949" or watched[0].kind <> "movie" then stop
    if msPlexWatchItems("nope").count() <> 0 then stop
    if msPlexWatchPick(watched, {kind: "movie", title: "Heat", year: 1995, tmdbId: ""}) = invalid then stop
    if msPlexWatchPick(watched, {kind: "series", title: "Heat", year: 1995, tmdbId: ""}) <> invalid then stop
    if msPlexWatchPick(watched, {kind: "movie", title: "Heat", year: 2001, tmdbId: ""}) <> invalid then stop
    one = msCard({title: "Up", year: 2009, tmdbId: "1", ratingKey: "5"})
    list = msWatchToggle([], one)
    if list.count() <> 1 or msWatchToggle(list, one).count() <> 0 then stop
    waiting = [{key: "movie:1", card: one, state: "waiting"}]
    arrived = [{key: "movie:1", card: one, state: "ready"}]
    if msReadyUpdate({}, arrived, 10).newly.count() <> 0 then stop
    first = msReadyUpdate({}, waiting, 10)
    second = msReadyUpdate(first.board, arrived, 20)
    if second.newly.count() <> 1 or second.board.ready.count() <> 1 then stop
    if msReadyMessage(second.newly) <> "Up is ready to watch" then stop
    third = msReadyUpdate(second.board, arrived, 30)
    if third.newly.count() <> 0 or third.board.ready.count() <> 1 then stop
    if msReadyDismiss(third.board, one).ready.count() <> 0 then stop
    merge = {seen: {}, sources: [{done: false, buffer: [msCard({title: "Alien", ratingKey: "1"}), msCard({title: "Cars", ratingKey: "2"})]}, {done: false, buffer: [msCard({title: "Alien", playlistId: "7"}), msCard({title: "Brave", playlistId: "8"})]}]}
    all = []
    msMergeStep(merge, all)
    if all.count() <> 2 or all[0].playlistId <> "7" or all[1].title <> "Brave" then stop
    merge.sources[1].done = true
    msMergeStep(merge, all)
    if all.count() <> 3 or all[2].title <> "Cars" then stop
end sub

sub promptTests()
    if not msPromptRule(true, false, false, true, false) then stop
    if msPromptRule(false, false, false, true, false) or msPromptRule(true, true, false, true, false) then stop
    if msPromptRule(true, false, true, true, false) or msPromptRule(true, false, false, false, false) or msPromptRule(true, false, false, true, true) then stop
end sub

sub profilePlexTests()
    part = profilePlexAccount({categories: {mediaServers: {data: {plexAccount: {token: "t", name: "Sam", changedAt: 5}, seerr: {url: "http://s"}}}}})
    if part = invalid or part.token <> "t" or part.seerrUrl <> "http://s" then stop
    if profilePlexAccount({categories: {mediaServers: {data: {}}}}) <> invalid then stop
    if not profilePlexIsNews(part, invalid) or profilePlexIsNews(part, 5) or not profilePlexIsNews(part, 4) then stop
    gone = profilePlexAccount({categories: {mediaServers: {data: {plexAccount: {removed: true, changedAt: 9}}}}})
    if profilePlexIsNews(gone, invalid) or not profilePlexIsNews(gone, 5) then stop
end sub
