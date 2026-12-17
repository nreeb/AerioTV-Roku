' Sign-ins for the media and request servers, kept on this Roku and shared by its profiles,
' as on Android by default. Its own registry section, so nothing else is touched.

function msStoreRead() as object
    registry = CreateObject("roRegistrySection", "AerioTVMedia")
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
    registry = CreateObject("roRegistrySection", "AerioTVMedia")
    registry.write("state", FormatJson(data))
    registry.flush()
    return data
end function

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
