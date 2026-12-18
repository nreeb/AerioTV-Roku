sub init()
    m.top.focusable = true
    m.cells = []
end sub

sub drawButtons()
    m.top.removeChildrenIndex(m.top.getChildCount(), 0)
    m.cells = []
    x = 0
    y = 0
    height = 64
    for each item in m.top.items
        kind = item.kind
        if kind = invalid then kind = "normal"
        label = CreateObject("roSGNode", "Label")
        font = CreateObject("roSGNode", "Font")
        font.uri = "font:BoldSystemFontFile"
        font.size = 24
        label.font = font
        label.text = item.label
        width = label.localBoundingRect().width + 56
        note = invalid
        if kind = "status"
            note = CreateObject("roSGNode", "Label")
            small = CreateObject("roSGNode", "Font")
            small.uri = "font:SystemFontFile"
            small.size = 18
            note.font = small
            note.text = msNote(item)
            noteWidth = note.localBoundingRect().width + 56
            if noteWidth > width then width = noteWidth
        end if
        if width < 150 then width = 150
        if x > 0 and x + width > m.top.maxWidth
            x = 0
            y += height + 14
        end if
        ring = m.top.createChild("AerioSurface")
        ring.translation = [x, y]
        ring.width = width
        ring.height = height
        ring.radius = height / 2
        fill = m.top.createChild("AerioSurface")
        fill.translation = [x + 3, y + 3]
        fill.width = width - 6
        fill.height = height - 6
        fill.radius = (height - 6) / 2
        m.top.appendChild(label)
        label.width = width
        label.horizAlign = "center"
        label.vertAlign = "center"
        label.translation = [x, y]
        label.height = height
        bar = invalid
        if note <> invalid
            label.height = 40
            label.translation = [x, y + 2]
            m.top.appendChild(note)
            note.width = width
            note.horizAlign = "center"
            note.translation = [x, y + 34]
            percent = item.percent
            if percent <> invalid and percent >= 0
                bar = m.top.createChild("Rectangle")
                bar.translation = [x + 28, y + height - 8]
                bar.height = 4
                bar.width = (width - 56) * percent / 100
                bar.color = "0x1AC4D8FF"
            end if
        end if
        m.cells.push({ring: ring, fill: fill, label: label, note: note, kind: kind, id: item.id})
        x += width + 14
    end for
    m.top.bottom = y + height
    if m.top.focusIndex >= m.cells.count() or not focusable(m.top.focusIndex) then m.top.focusIndex = nextFocusable(-1, 1)
    paint()
end sub

function msNote(item as object) as string
    if item.note = invalid then return ""
    return item.note
end function

function focusable(index as integer) as boolean
    return index >= 0 and index < m.cells.count() and m.cells[index].kind <> "status"
end function

function nextFocusable(from as integer, direction as integer) as integer
    i = from + direction
    while i >= 0 and i < m.cells.count()
        if focusable(i) then return i
        i += direction
    end while
    if focusable(from) then return from
    return 0
end function

sub activate()
    if m.top.active then m.top.setFocus(true)
    paint()
end sub

sub paint()
    for i = 0 to m.cells.count() - 1
        cell = m.cells[i]
        fill = "0x14283FFF"
        ink = "0xE8F3FAFF"
        ring = "0x00000000"
        if cell.kind = "primary"
            fill = "0x1AC4D8FF"
            ink = "0x0A1628FF"
        else if cell.kind = "request"
            fill = "0x3B9BFFFF"
            ink = "0x06121EFF"
        else if cell.kind = "status"
            fill = "0x0D1E33FF"
            ring = "0x1AC4D866"
        end if
        if m.top.active and i = m.top.focusIndex
            ring = "0xE8F3FAFF"
            if cell.kind = "normal"
                fill = "0xE8F3FAFF"
                ink = "0x0A1628FF"
            end if
        end if
        cell.fill.color = fill
        cell.ring.color = ring
        cell.label.color = ink
        if cell.note <> invalid then cell.note.color = "0x9EB5C9FF"
    end for
end sub

function onKeyEvent(key as string, press as boolean) as boolean
    if not press or not m.top.active then return false
    if key = "left" or key = "right"
        direction = 1
        if key = "left" then direction = -1
        m.top.focusIndex = nextFocusable(m.top.focusIndex, direction)
        paint()
        return true
    end if
    if key = "OK"
        if focusable(m.top.focusIndex) then m.top.selection = m.cells[m.top.focusIndex].id
        return true
    end if
    if key = "up" or key = "down"
        m.top.exitRequested = key
        return true
    end if
    return false
end function
