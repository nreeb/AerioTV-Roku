' Sign-ins for the media and request servers, kept on this Roku in their own registry sections.
' Profiles share one, except a profile whose own Plex account arrived through Dispatcharr Sync.

' Which profile is in use; "" for none.
sub msStoreOwner(identity as string)
    owner = ""
    if identity <> ""
        bytes = CreateObject("roByteArray")
        bytes.fromAsciiString(identity)
        digest = CreateObject("roEVPDigest")
        digest.setup("md5")
        owner = digest.process(bytes)
    end if
    registry = CreateObject("roRegistrySection", "AerioTVMedia")
    registry.write("owner", owner)
    registry.flush()
end sub

' The active profile's own section name, whether or not it exists yet.
function msOwnSection() as string
    registry = CreateObject("roRegistrySection", "AerioTVMedia")
    if not registry.exists("owner") then return ""
    owner = registry.read("owner")
    if owner = "" then return ""
    return "AerioTVMedia." + owner
end function

function msStoreSection() as string
    own = msOwnSection()
    if own <> "" and CreateObject("roRegistrySection", own).exists("state") then return own
    return "AerioTVMedia"
end function

function msStoreRead() as object
    registry = CreateObject("roRegistrySection", msStoreSection())
    data = invalid
    if registry.exists("state") then data = ParseJson(registry.read("state"))
    if type(data) <> "roAssociativeArray" then data = {}
    for each name in ["clientId", "plexToken", "plexUser", "serverId", "serverName", "serverUri", "serverToken", "seerrUrl", "seerrCookie"]
        if data[name] = invalid then data[name] = ""
    end for
    if type(data.watchlist) <> "roArray" then data.watchlist = []
    if type(data.board) <> "roAssociativeArray" then data.board = {}
    if data.notify = invalid then data.notify = true
    return data
end function

function msStoreWrite(changes as object) as object
    data = msStoreRead()
    for each name in changes
        data[name] = changes[name]
    end for
    registry = CreateObject("roRegistrySection", msStoreSection())
    registry.write("state", FormatJson(data))
    registry.flush()
    return data
end function

' Gives the active profile its own account, starting from nothing but this Roku's choices.
function msStoreOwnAccount(changes as object) as object
    own = msOwnSection()
    if own = "" then return msStoreRead()
    shared = msStoreRead()
    data = {clientId: shared.clientId, notify: shared.notify}
    data.append(changes)
    registry = CreateObject("roRegistrySection", own)
    registry.write("state", FormatJson(data))
    registry.flush()
    return msStoreRead()
end function

' The profile signed out elsewhere: it goes back to the shared sign-in.
sub msStoreDropOwnAccount()
    own = msOwnSection()
    if own = "" then return
    registry = CreateObject("roRegistrySection", own)
    registry.delete("state")
    registry.flush()
end sub

function msHasPlex(store as object) as boolean
    return store.serverUri <> "" and store.serverToken <> ""
end function

function msHasSeerr(store as object) as boolean
    return store.seerrUrl <> "" and store.seerrCookie <> ""
end function

function msConfigured() as boolean
    store = msStoreRead()
    return msHasPlex(store) or msHasSeerr(store)
end function
