' Back is the router's, which gives focus back to Preferences on What's new.
sub init()
    uiLabel(m.top, "What's new", 48, true, "text", 96, 62)
    entries = changelogEntries(ReadAsciiFile("pkg:/changelog-roku.json"))
    if entries.Count() = 0
        uiLabel(m.top, "Nothing here yet.", 30, false, "dim", 96, 200)
        return
    end if
    m.height = 800
    clip = m.top.CreateChild("Group")
    clip.translation = [96, 200]
    clip.clippingRect = [0, 0, 1728, m.height]
    m.content = clip.CreateChild("Group")
    y = 0
    for i = 0 to entries.Count() - 1
        e = entries[i]
        uiLabel(m.content, changelogDate(e.date), 26, true, "dim", 0, y)
        y = y + 48
        tone = uiPick(i = 0, "text", "sub")
        for each change in e.changes
            uiLabel(m.content, "•", 30, false, tone, 8, y)
            sentence = uiLabel(m.content, change, 30, false, tone, 44, y, 1200)
            y = y + Int(sentence.boundingRect().height) + 12
        end for
        y = y + 44
    end for
    m.scroll = 0
    m.bottom = y - 44
end sub

function onKeyEvent(key as string, press as boolean) as boolean
    if not press or m.content = invalid or (key <> "up" and key <> "down") then return false
    delta = 120
    if key = "up" then delta = -delta
    m.scroll = m.scroll + delta
    if m.scroll > m.bottom - m.height then m.scroll = m.bottom - m.height
    if m.scroll < 0 then m.scroll = 0
    m.content.translation = [0, -m.scroll]
    return true
end function
