' Library's own header, as on the other AerioTV apps: the top strip keeps only For You, Library,
' Browse and the holiday chip, and Library's tools (search, categories) sit in a bar above its grid.

sub setUpLibraryBar()
    if m.libBar <> invalid then return
    m.libBar = m.top.findNode("libBar")
    m.libBar.observeField("selection", "onLibBar")
    m.libBar.observeField("exitRequested", "onLibBarExit")
end sub

function libraryBarShown() as boolean
    return m.libBar <> invalid and m.libBar.visible
end function

' Places the bar, the grid and the status line for the open view.
sub layoutLibrary()
    setUpLibraryBar()
    shown = m.view = "browse" and m.sub = "library"
    m.libBar.visible = shown
    if not shown
        m.libBar.active = false
        m.grid.translation = [120, 200]
        m.status.translation = [96, 150]
        m.credit.translation = [0, 0]
        return
    end if
    ' The bar takes the status line's place; the status and TMDB's credit move under the grid.
    m.grid.translation = [120, 210]
    m.status.translation = [96, 1034]
    m.credit.translation = [0, 884]
    drawLibraryBar()
end sub

sub drawLibraryBar()
    search = "Search"
    if m.query <> "" and not msSeasonPicked(m.listCard, m.query, seasonNow()) then search = "Clear Search"
    items = [{id: "search", label: search, enabled: true}]
    if categoriesOffered() then items.push(categoryPill())
    m.libBar.items = items
    m.libBar.selected = ""
end sub

sub onLibBar()
    choice = m.libBar.selection
    if choice = "category"
        openCategoryPicker()
    else if choice = "search"
        if m.query <> ""
            ' Clear Search also drops a picked collection, studio or network.
            m.query = ""
            m.listCard = invalid
            drawSubs()
            showLibrary()
        else
            askText("Search", "", "onSearchText")
        end if
    end if
end sub

sub onLibBarExit()
    if m.libBar.exitRequested = "down" then focusContent() else activateSubs()
end sub

sub activateLibraryBar()
    m.kinds.active = false
    m.subs.active = false
    m.libBar.active = true
end sub

sub activateSubs()
    if m.libBar <> invalid then m.libBar.active = false
    m.subs.active = true
end sub

' The sign-in offer as the first row of For You rather than two extra pills in the top strip.
function plexOfferRow() as dynamic
    if not msAsksForPlex() then return invalid
    signIn = msCard({kind: "action", title: "Sign In to Plex", key: "action:signin", subtitle: "See your Plex library here"})
    later = msCard({kind: "action", title: "Not Now", key: "action:notnow", subtitle: "Hide this for this profile"})
    return {title: "Plex", cards: [signIn, later]}
end function

sub onPlexOffer(card as object)
    if card.key = "action:signin"
        ' A sign-in of this profile's own, so the shared one stays as it is.
        m.store = msStoreOwnAccount({pendingOwn: true})
        showSettings()
        onSetting("signin")
    else
        msDismissPlexPrompt()
        drawRows()
    end if
end sub
