' The For list over the menu that opened it, which Back returns to. parent
' is { node, y, heading, rows, chosen, cancelled }: the name of the field of
' m holding the menu's node, where it sits, its heading, its rows as
' libraryItemMenu gives them, and the names of its handlers. Choosing marks
' itemId for that audience.

sub audienceOpen(parent as object, itemId as string, shown as string)
    m.audience = { parent: parent, itemId: itemId }
    audienceMenu("For", true, libraryAudienceChoices(shown), -1, "onAudienceChosen", "onAudienceBack")
end sub

sub audienceMenu(heading as string, back as boolean, options as object, start as integer, chosen as string, cancelled as string)
    p = m.audience.parent
    if m[p.node] <> invalid then m.top.removeChild(m[p.node])
    node = m.top.CreateChild("OptionMenu")
    node.heading = heading
    node.back = back
    node.start = start
    node.options = options
    node.translation = [(1920 - 660) \ 2, p.y - m.top.translation[1]]
    node.observeFieldScoped("chosen", chosen)
    node.observeFieldScoped("cancelled", cancelled)
    node.setFocus(true)
    m[p.node] = node
end sub

sub onAudienceChosen(event as object)
    a = m.audience
    audience = m[a.parent.node].options[event.getData()].audience
    audienceClose()
    netCall("setAudience", { itemId: a.itemId }, {}, { audience: audience }, "onAudienceSet")
end sub

sub onAudienceSet(event as object)
    if event.getData().ok then m.global.stateVersion = m.global.stateVersion + 1
end sub

' Back returns to the menu that opened the list, on its For row.
sub onAudienceBack()
    p = m.audience.parent
    options = []
    for each row in p.rows
        o = { checked: false, disabled: false }
        o.Append(row)
        options.Push(o)
    end for
    audienceMenu(p.heading, false, options, options.Count() - 1, p.chosen, p.cancelled)
end sub

sub audienceClose()
    p = m.audience.parent
    if m[p.node] = invalid then return
    m.top.removeChild(m[p.node])
    m[p.node] = invalid
    if m.current <> invalid then uiFocus(m.current)
end sub
