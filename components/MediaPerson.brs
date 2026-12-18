sub showPerson()
    content = m.top.itemContent
    if content = invalid or content.person = invalid then return
    person = content.person
    m.top.findNode("photo").uri = person.photo
    m.top.findNode("initial").text = left(person.name, 1)
    m.top.findNode("name").text = person.name
    m.top.findNode("role").text = person.role
end sub
