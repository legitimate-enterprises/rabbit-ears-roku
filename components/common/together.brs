' Watch together on Movie, Episode and Video details: More's Watch together,
' Join or Leave, the lobby, or the in-sync chip. The view calls
' togetherStart when it draws its title, lays out its button row with
' togetherRow, hands OK to togetherSelect, plays with togetherPlay, and
' defines redraw(), which a change of stage calls. It polls every 5
' seconds until this TV is in one, then holds a poll for each change; any
' member's Play together opens the player here.

sub togetherStart(item as object)
    ' A redraw clears the view's children, the timer with them; it goes back.
    if m.tgTimer <> invalid and m.tgTimer.getParent() = invalid
        m.top.appendChild(m.tgTimer)
        m.tgTimer.control = "start"
    end if
    if m.tgItem <> invalid then return
    m.tgItem = item
    m.tg = invalid
    m.tgKey = "none"
    m.tgSince = CreateObject("roTimespan")
    m.tgTicks = 0
    m.tgBusy = false
    ' The view's own child, so it goes with the view; a popped view stops it.
    m.tgTimer = m.top.CreateChild("Timer")
    m.tgTimer.duration = 1
    m.tgTimer.repeat = true
    m.tgTimer.observeFieldScoped("fire", "togetherTick")
    m.tgTimer.control = "start"
    m.global.observeFieldScoped("live", "togetherHeard")
    togetherPoll()
end sub

' One opened or ended shows as the server says so, not at the next poll.
sub togetherHeard()
    if m.top.getParent() = invalid
        m.global.unobserveFieldScoped("live")
    else if m.top.visible and not togetherMine() and liveNames(m.global.live.events, "watch_together")
        togetherPoll()
    end if
end sub

' What the router leaves for a view it drops or covers: this TV's Watch
' together, once. The view forgets it, and an answer already in flight is
' ignored, so it does not reappear.
function togetherHeld() as dynamic
    if not togetherMine() then return invalid
    n = { leaveTogether: m.tg.id, leaveScope: "self" }
    m.tg = invalid
    m.tgAsk = "left"
    return n
end function

function togetherMine() as boolean
    return m.tg <> invalid and togetherMember(m.tg, m.global.profileId) <> invalid
end function

' A popped view stops; one under the player waits, since the player
' follows the Watch together itself.
sub togetherTick()
    if m.top.getParent() = invalid
        m.tgTimer.control = "stop"
        return
    end if
    if not m.top.visible then return
    m.tgTicks = m.tgTicks + 1
    if togetherMine() or m.tgTicks mod 5 = 0 then togetherPoll()
end sub

sub togetherPoll()
    if m.tgBusy then return
    if togetherMine()
        togetherAsk("one", "getWatchTogether", { watchTogetherId: m.tg.id }, { "after": m.tg.version })
    else
        togetherAsk("list", "listWatchTogethers", {}, { itemId: m.tgItem.id })
    end if
end sub

' One request at a time: an action replaces a poll in flight, whose answer
' is then never read.
sub togetherAsk(kind as string, op as string, params as object, query as object, body = invalid as dynamic)
    m.tgBusy = true
    m.tgAsk = kind
    netCall(op, params, query, body, "onTogether")
end sub

sub onTogether(event as object)
    m.tgBusy = false
    r = event.getData()
    ask = m.tgAsk
    if r.ok
        if ask = "list" then togetherTake(togetherPick(r.data.items, m.global.profileId))
        if ask = "one" or ask = "act" then togetherTake(r.data)
        if ask = "start" then togetherStarted(r.data)
        if ask = "gone" then togetherTake(invalid)
    else if ask = "one" and r.status = 404
        togetherTake(invalid)
    else if ask = "act" or ask = "gone" or ask = "start"
        d = CreateObject("roSGNode", "StandardMessageDialog")
        d.title = "Watch together"
        d.message = [r.message]
        d.buttons = ["OK"]
        d.observeFieldScoped("buttonSelected", "onTogetherClosed")
        m.top.getScene().dialog = d
    end if
end sub

sub onTogetherClosed()
    m.top.getScene().dialog.close = true
end sub

' A new stage redraws the view, moving focus off a control it removed.
sub togetherTake(now as dynamic)
    if now <> invalid and now.status = "ended" then now = invalid
    if now <> invalid and togetherStale(m.tg, now) then return
    was = m.tg
    m.tg = now
    m.tgSince.Mark()
    ' Not while the player is on top: a held poll may answer then.
    if now <> invalid and togetherStarts(was, now, m.global.profileId) and m.top.visible then togetherOpen(invalid)
    stage = togetherStage(now, m.global.profileId)
    key = stage
    if now <> invalid
        key = key + now.id.ToStr()
        for each x in now.members
            key = key + "," + x.name + x.deviceName
        end for
    end if
    if key = m.tgKey then return
    m.tgKey = key
    redraw()
end sub

function togetherButton(id as string, text as string, kind as string, icon as string) as object
    b = uiButton(m.top, id, text, kind, 0, 0, false, icon)
    m.controls[id] = b
    return b
end function

' Lays out the view's button row, row[0] its Play, then the buttons of
' after and More, whose menu holds the rows of actions, { id, label } for
' Start over and Dismiss, then Watch together's: Watch together, Join or
' Leave, then For after a rule when audience, the shown audience of the
' movie, or of the show or channel the title follows, is set; For marks
' audienceId, which is the title's own unless it follows another. The part after Play goes on a line of its own when the row would
' pass the right margin, under the lobby while this TV waits in one.
' m.layout[0] holds the row's ids. Answers how far the content below moves
' down.
function togetherRow(row as object, x as integer, y as integer, width as integer, after = [] as object, actions = [] as object, audience = invalid as dynamic, audienceId = invalid as dynamic) as integer
    me = m.global.profileId
    stage = togetherStage(m.tg, me)
    part = []
    ids = []
    for each b in after
        part.Push(b)
        ids.Push(b.id)
    end for
    m.moreMenu = invalid
    m.moreRows = []
    m.moreRows.Append(actions)
    if stage = "none"
        m.moreRows.Push({ id: "together", label: "Watch together" })
    else if stage = "join"
        m.moreRows.Push({ id: "join", label: "Join " + togetherName(m.tg.members[0], me) })
    else
        row[0].text = "Play together"
        m.moreRows.Push({ id: "leave", label: "Leave" })
    end if
    m.moreAudience = audience
    m.moreAudienceId = audienceId
    if audienceId = invalid then m.moreAudienceId = m.tgItem.id
    forRow = libraryAudienceRow(audience)
    if forRow <> invalid
        m.moreRows.Peek().rule = true
        m.moreRows.Push(forRow)
    end if
    part.Push(togetherButton("more", "", "s", "more"))
    ids.Push("more")
    if stage = "joined" then part.Push(uiChip(m.top, togetherSync(m.tg, me), "ok", "users", 76, 30))
    extra = 0
    if stage = "lobby"
        extra = togetherLobby(x, y, width) + 32
        y = y + extra
    end if
    uiRow(row, x, y, 24)
    last = row[row.Count() - 1]
    right = last.translation[0] + last.boundingRect().width
    w = 0
    for each n in part
        w = w + n.boundingRect().width + 24
    end for
    if right + w > 1824
        uiRow(part, x, y + 96, 24)
        m.layout.Push(ids)
        extra = extra + 96
    else
        uiRow(part, right + 24, y, 24)
        m.layout[0].Append(ids)
    end if
    return extra
end function

' The lobby, width wide from x, y: who is here, and that it waits for a
' play. Answers its height.
function togetherLobby(x as integer, y as integer, width as integer) as integer
    me = m.global.profileId
    card = m.top.CreateChild("Group")
    card.translation = [x, y]
    shape = uiShape(card, 16, 0, 0, width, 0, uiColor("card"))
    uiImage(card, "users.png", 32, 30, 30, 30, uiColor("ok"))
    uiLabel(card, togetherHere(m.tg), 30, true, "ok", 76, 24)
    cx = 32
    cy = 88
    for each name in togetherChips(m.tg, me)
        chip = uiChip(card, name, "text", "dot", 56, 26)
        cw = Int(chip.boundingRect().width)
        if cx > 32 and cx + cw > width - 32
            cx = 32
            cy = cy + 72
        end if
        chip.translation = [cx, cy]
        cx = cx + cw + 16
    end for
    hint = uiLabel(card, "The lobby will stay open until someone presses play.", 26, false, "sub", 32, cy + 80, width - 64)
    h = cy + 80 + Int(hint.boundingRect().height) + 30
    shape.height = h
    return h
end function

' OK on More or one of Watch together's rows; false for any other.
function togetherSelect(id as string) as boolean
    if id = "more"
        moreOpen()
    else if id = "together"
        togetherAsk("act", "openWatchTogether", {}, {}, { itemId: m.tgItem.id })
    else if id = "join"
        togetherAsk("act", "joinWatchTogether", { watchTogetherId: m.tg.id }, {})
    else if id = "leave"
        togetherAsk("gone", "leaveWatchTogether", { watchTogetherId: m.tg.id }, { scope: "self" })
    else
        return false
    end if
    return true
end function

' Plays the title. In a Watch together, Play together plays for every
' member, and each member's player opens as the shared state turns to
' playing.
sub togetherPlay(positionMs as dynamic)
    if positionMs = invalid and togetherMine()
        at = togetherExpected(m.tg, m.tgSince.TotalMilliseconds())
        togetherAsk("start", "setWatchTogetherState", { watchTogetherId: m.tg.id }, {}, { "playing": true, "positionMs": at })
        return
    end if
    togetherOpen(positionMs)
end sub

' Play together's answer; one that was already playing or holding opens no player
' by itself.
sub togetherStarted(now as object)
    playing = m.tg <> invalid and togetherActive(m.tg)
    togetherTake(now)
    if playing and m.tg <> invalid and togetherActive(m.tg) then togetherOpen(invalid)
end sub

' Opens the player. In a Watch together it follows it, from the shared
' position unless positionMs says otherwise.
sub togetherOpen(positionMs as dynamic)
    n = { to: "player", item: m.tgItem }
    if togetherMine()
        n.together = m.tg
        if positionMs = invalid then positionMs = togetherExpected(m.tg, m.tgSince.TotalMilliseconds())
    end if
    if positionMs <> invalid then n.positionMs = positionMs
    if m.audioTrackId <> invalid then n.audioTrackId = m.audioTrackId
    ' A Watch together plays the default edition.
    if m.edition <> invalid and not togetherMine() then n.editionId = m.edition.id
    m.top.navigate = n
end sub

' The rows of More's menu above Watch together's: Start over when startOver,
' and Dismiss while the title is in progress.
function moreActions(state as dynamic, startOver as boolean) as object
    rows = []
    if startOver then rows.Push({ id: "start", label: "Start over" })
    if libraryInProgress(state) then rows.Push({ id: "dismiss", label: "Dismiss" })
    return rows
end function

' More's menu over the view, its rows in m.moreRows.
sub moreOpen()
    options = []
    for each r in m.moreRows
        o = { checked: false, disabled: false }
        o.Append(r)
        options.Push(o)
    end for
    m.moreMenu = m.top.CreateChild("OptionMenu")
    m.moreMenu.heading = "More"
    m.moreMenu.options = options
    m.moreMenu.translation = [(1920 - 660) \ 2, 200]
    m.moreMenu.observeFieldScoped("chosen", "onMoreChosen")
    m.moreMenu.observeFieldScoped("cancelled", "moreClose")
    m.moreMenu.setFocus(true)
end sub

sub onMoreChosen(event as object)
    id = m.moreRows[event.getData()].id
    if id = "audience"
        audienceOpen({ node: "moreMenu", y: 200, heading: "More", rows: m.moreRows, chosen: "onMoreChosen", cancelled: "moreClose" }, m.moreAudienceId, m.moreAudience)
        return
    end if
    moreClose()
    if id = "start"
        togetherPlay(0)
    else if id = "dismiss"
        dismiss(m.tgItem)
    else
        togetherSelect(id)
    end if
end sub

sub moreClose()
    if m.moreMenu = invalid then return
    m.top.removeChild(m.moreMenu)
    m.moreMenu = invalid
    uiFocus(m.current)
end sub
