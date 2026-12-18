' The playlist's categories in Library, as on the other AerioTV apps: a Category pill opens the
' list, and picking one shows that category's titles. All Categories goes back to the full
' library with the media server's titles merged in.

function categoriesOffered() as boolean
    return m.sub = "library" and m.query = "" and m.top.config.xtream <> true and msText(m.top.config.apiKey) <> ""
end function

function categoryNow() as string
    if m.categoryFor = invalid then m.categoryFor = {}
    return msText(m.categoryFor[m.kind])
end function

function categoryPill() as object
    label = categoryNow()
    if label = "" then label = "Categories"
    if len(label) > 18 then label = left(label, 16) + "..."
    return {id: "category", label: label, enabled: true}
end function

sub openCategoryPicker()
    if m.categoryNames = invalid then m.categoryNames = {}
    m.categoryPicker = m.top.findNode("categoryPicker")
    m.categoryList = m.top.findNode("categoryList")
    if m.categoryListWatched <> true
        m.categoryList.observeField("itemSelected", "onCategoryPicked")
        m.categoryListWatched = true
    end if
    names = m.categoryNames[m.kind]
    if names = invalid
        m.status.text = "Loading categories..."
        m.categoryWanted = true
        runTask("cats", {op: "categories", kind: m.kind})
        return
    end if
    m.categoryWanted = false
    if names.count() = 0
        m.status.text = "This playlist has no categories."
        return
    end if
    content = CreateObject("roSGNode", "ContentNode")
    content.createChild("ContentNode").title = "All Categories"
    picked = 0
    for i = 0 to names.count() - 1
        content.createChild("ContentNode").title = names[i]
        if names[i] = categoryNow() then picked = i + 1
    end for
    m.categoryList.content = content
    m.categoryList.jumpToItem = picked
    m.categoryPicker.visible = true
    m.subs.active = false
    m.categoryList.setFocus(true)
end sub

sub onCategories(result as object)
    if m.categoryNames = invalid then m.categoryNames = {}
    if result.ok then m.categoryNames[result.kind] = result.names else m.categoryNames[result.kind] = []
    if m.status.text = "Loading categories..." then m.status.text = ""
    if m.categoryWanted = true and result.kind = m.kind then openCategoryPicker()
end sub

sub onCategoryPicked()
    index = m.categoryList.itemSelected
    names = m.categoryNames[m.kind]
    name = ""
    if index > 0 and names <> invalid and index <= names.count() then name = names[index - 1]
    closeCategoryPicker()
    if name = categoryNow() then return
    m.categoryFor[m.kind] = name
    ' The cached library belongs to the old pick.
    m.libraries.delete(m.kind)
    m.shelfAge.delete(m.kind)
    drawSubs()
    showLibrary()
end sub

function closeCategoryPicker() as boolean
    if m.categoryPicker = invalid or not m.categoryPicker.visible then return false
    m.categoryPicker.visible = false
    focusContent()
    return true
end function
