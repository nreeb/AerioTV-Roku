sub showEpisode()
    content = m.top.itemContent
    if content = invalid or content.episode = invalid then return
    e = content.episode
    m.top.findNode("still").uri = e.still
    m.top.findNode("number").text = "E" + e.episode.toStr()
    m.top.findNode("title").text = e.title
    m.top.findNode("line").text = e.line
    watched = e.viewCount > 0 and e.viewOffset = 0
    m.top.findNode("watched").visible = watched
    m.top.findNode("watchedFill").visible = watched
    progress = e.viewOffset > 0 and e.duration > 0
    m.top.findNode("track").visible = progress
    m.top.findNode("fill").visible = progress
    if progress then m.top.findNode("fill").width = 400 * e.viewOffset / e.duration
end sub

sub showFocus()
    scale = 1.0 + 0.05 * m.top.focusPercent
    m.top.scaleRotateCenter = [200, 112]
    m.top.scale = [scale, scale]
end sub
