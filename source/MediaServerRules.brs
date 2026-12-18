' Small rules the media screens, their tasks and the scene share, kept apart so each has one home.

' Every request prompt (Request, Get on Plex, My Requests, request rows, studios and networks,
' request results in search and collections) needs a request server, and never shows to a child.
function msRequestsAllowed(hasSeerr as boolean, role as string) as boolean
    return hasSeerr and lcase(role) <> "child"
end function
