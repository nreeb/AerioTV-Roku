sub init()
    m.poster = m.top.findNode("poster")
    m.badge = m.top.findNode("badge")
    m.badgeFill = m.top.findNode("badgeFill")
    m.logo = m.top.findNode("logo")
end sub

sub showCard()
    content = m.top.itemContent
    if content = invalid or content.card = invalid then return
    ' A Browse tile's art arrives after the tile is drawn, on the same item.
    if m.watched = invalid or not m.watched.isSameNode(content)
        if m.watched <> invalid then m.watched.unobserveFieldScoped("card")
        content.observeFieldScoped("card", "showCard")
        m.watched = content
    end if
    card = content.card
    action = card.kind = "action"
    for each id in ["actionPlate", "actionLabel"]
        m.top.findNode(id).visible = action
    end for
    for each id in ["back", "placeholder", "poster", "title", "subtitle"]
        m.top.findNode(id).visible = not action
    end for
    if action
        m.top.findNode("actionLabel").text = card.title
        plate = "0x14283FFF"
        ink = "0xE8F3FAFF"
        if card.key = "action:signin"
            plate = "0x1AC4D8FF"
            ink = "0x0A1628FF"
        end if
        m.top.findNode("actionPlate").color = plate
        m.top.findNode("actionLabel").color = ink
        for each id in ["badge", "badgeFill", "ratingFill", "rating", "progressTrack", "progressFill", "logoPlate", "logo", "shade", "shadeLow", "artName"]
            m.top.findNode(id).visible = false
        end for
        return
    end if
    m.top.findNode("title").text = card.title
    m.top.findNode("placeholder").text = card.title
    subtitle = card.subtitle
    if subtitle = "" and card.year > 0 then subtitle = card.year.toStr()
    m.top.findNode("subtitle").text = subtitle
    ' A Browse tile's art: a studio's or network's logo on its plate, or a collection's backdrop.
    logoTile = card.kind = "brand" and card.poster <> ""
    artTile = card.kind = "collection" and card.poster <> ""
    picture = card.poster
    if logoTile then picture = ""
    m.top.findNode("placeholder").visible = not logoTile
    for each id in ["logoPlate", "logo"]
        m.top.findNode(id).visible = logoTile
    end for
    if logoTile and m.logo.uri <> card.poster then m.logo.uri = card.poster
    ' The logo sits on a tint of its own, as on the other AerioTV apps.
    if logoTile then m.top.findNode("logoPlate").color = msTileHue(card.title)
    for each id in ["shade", "shadeLow", "artName"]
        m.top.findNode(id).visible = artTile
    end for
    if artTile then m.top.findNode("artName").text = card.title
    if m.poster.uri <> picture
        ' Playlist artwork lives on the playlist server and needs its key.
        if content.headers <> invalid and content.headers.count() > 0 and instr(1, card.poster, "/api/vod/") > 0
            agent = CreateObject("roHttpAgent")
            agent.setCertificatesFile("common:/certs/ca-bundle.crt")
            agent.setHeaders(content.headers)
            m.poster.setHttpAgent(agent)
        end if
        m.poster.uri = picture
    end if
    shown = card.badge <> ""
    m.badge.visible = shown
    m.badgeFill.visible = shown
    if shown
        m.badge.text = card.badge
        m.badgeFill.width = m.badge.localBoundingRect().width + 16
        ' Top right, as on the other AerioTV apps.
        m.badgeFill.translation = [212 - m.badgeFill.width, 8]
        m.badge.translation = [220 - m.badgeFill.width, 8]
        ' A collection's "This season" tag stays top left, clear of its emoji corner.
        if card.kind = "collection"
            m.badgeFill.translation = [8, 8]
            m.badge.translation = [16, 8]
        end if
        m.badgeFill.color = msBadgeColor(card.badge)
        m.badge.color = "0x06121EFF"
        if card.badge = "Downloading" then m.badge.color = "0xFFFFFFFF"
    end if
    rating = msRatingText(card.rating)
    if card.kind = "brand" or card.kind = "collection" then rating = ""
    m.top.findNode("rating").visible = rating <> ""
    m.top.findNode("ratingFill").visible = rating <> ""
    if rating <> "" then m.top.findNode("rating").text = "★ " + rating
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
