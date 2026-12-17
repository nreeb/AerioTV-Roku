sub init()
    m.poster = m.top.findNode("poster")
    m.badge = m.top.findNode("badge")
    m.badgeFill = m.top.findNode("badgeFill")
end sub

sub showCard()
    content = m.top.itemContent
    if content = invalid or content.card = invalid then return
    card = content.card
    m.top.findNode("title").text = card.title
    m.top.findNode("placeholder").text = card.title
    subtitle = card.subtitle
    if subtitle = "" and card.year > 0 then subtitle = card.year.toStr()
    m.top.findNode("subtitle").text = subtitle
    if m.poster.uri <> card.poster
        ' Playlist artwork lives on the playlist server and needs its key.
        if content.headers <> invalid and content.headers.count() > 0 and instr(1, card.poster, "/api/vod/") > 0
            agent = CreateObject("roHttpAgent")
            agent.setCertificatesFile("common:/certs/ca-bundle.crt")
            agent.setHeaders(content.headers)
            m.poster.setHttpAgent(agent)
        end if
        m.poster.uri = card.poster
    end if
    shown = card.badge <> ""
    m.badge.visible = shown
    m.badgeFill.visible = shown
    if shown
        m.badge.text = card.badge
        m.badgeFill.width = m.badge.localBoundingRect().width + 16
        m.badgeFill.color = msBadgeColor(card.badge)
        m.badge.color = "0x06121EFF"
        if card.badge = "Downloading" then m.badge.color = "0xFFFFFFFF"
    end if
    progress = card.progress > 0
    m.top.findNode("progressTrack").visible = progress
    m.top.findNode("progressFill").visible = progress
    if progress then m.top.findNode("progressFill").width = 220 * card.progress
end sub

sub showFocus()
    scale = 1.0 + 0.06 * m.top.focusPercent
    m.top.scaleRotateCenter = [110, 165]
    m.top.scale = [scale, scale]
end sub
