' The active profile's Plex account as another app sent it through Dispatcharr Sync. This Roku
' only receives it. Invalid when the synced copy holds none.
function profilePlexAccount(envelope as dynamic) as dynamic
    if type(envelope) <> "roAssociativeArray" then return invalid
    category = msMap(msMap(envelope["categories"])["mediaServers"])
    data = msMap(category["data"])
    part = msMap(data["plexAccount"])
    if part.count() = 0 then return invalid
    removed = msTrue(part["removed"])
    token = msText(part["token"])
    if not removed and token = "" then return invalid
    return {removed: removed, token: token, name: msText(part["name"]), serverId: msText(part["serverId"]), changedAt: msNumber(part["changedAt"]), seerrUrl: msText(msMap(data["seerr"])["url"])}
end function

' Whether what arrived is news to this profile; "ownAt" is invalid when it has no account here.
function profilePlexIsNews(part as object, ownAt as dynamic) as boolean
    if ownAt = invalid then return not part.removed
    return part.changedAt > ownAt
end function
