'' Watch together: a lobby of any number of members until one plays, then
' one shared state they all follow. sinceMs, throughout, is the time since
' the server's answer arrived.

' The one a details screen shows: the one this TV is in, else one open to
' join; invalid for none.
function togetherPick(items as object, me as string) as dynamic
    open = invalid
    for each w in items
        if w.status <> "ended"
            if togetherMember(w, me) <> invalid then return w
            if open = invalid then open = w
        end if
    end for
    return open
end function

' The one the Join banner offers: the newest, as the list comes, that this
' TV is not in and has not dismissed, keyed by id; invalid for none.
function togetherOffer(items as object, me as string, dismissed as object) as dynamic
    for each w in items
        if w.status <> "ended" and togetherMember(w, me) = invalid and not dismissed.DoesExist(w.id) then return w
    end for
    return invalid
end function

' Helga started a Watch Together for Dune. Jason and Wren joined., while
' Helga, its opener, is in it; else Jason and Wren are in a Watch Together
' for Dune. Each name once, for a profile on several devices; the opener's
' other devices joined nothing.
function togetherBanner(w as object) as string
    opener = invalid
    for each x in w.members
        if opener = invalid and w.createdBy <> invalid and x.accountId = w.createdBy then opener = x
    end for
    rest = []
    seen = {}
    for each x in w.members
        if not (opener <> invalid and x.accountId = opener.accountId) and not seen.DoesExist(x.name)
            seen.AddReplace(x.name, true)
            rest.Push(x.name)
        end if
    end for
    if opener = invalid
        verb = " are"
        if rest.Count() = 1 then verb = " is"
        return togetherList(rest) + verb + " in a Watch Together for " + w.title + "."
    end if
    text = opener.name + " started a Watch Together for " + w.title + "."
    if rest.Count() > 0 then text = text + " " + togetherList(rest) + " joined."
    return text
end function

' Where Join goes: the title's details.
function togetherDetails(w as object) as object
    if w.kind = "video" then return { to: "details", view: "VideoView", video: { id: w.itemId } }
    return { to: "details", item: { id: w.itemId, kind: w.kind } }
end function

' Helga, Jason and Wren.
function togetherList(names as object) as string
    if names.Count() < 2 then return names.Join("")
    first = []
    for i = 0 to names.Count() - 2
        first.Push(names[i])
    end for
    return first.Join(", ") + " and " + names.Peek()
end function

' The member this TV is: one profile may watch with itself on two devices,
' and this TV is then only the member the server marks as this device.
function togetherMember(w as object, accountId as string) as dynamic
    for each x in w.members
        if x.accountId = accountId and not togetherElsewhere(x) then return x
    end for
    return invalid
end function

function togetherElsewhere(x as object) as boolean
    return x.thisDevice <> invalid and x.thisDevice = false
end function

' A member as the chip and the lines name them: someone else by name, the
' profile's other device by that device's name.
function togetherName(x as object, me as string) as string
    if x.accountId = me then return x.deviceName
    return x.name
end function

' The members other than this TV, by name, earliest first.
function togetherOthers(w as object, me as string) as object
    names = []
    for each x in w.members
        if x.accountId <> me or togetherElsewhere(x) then names.Push(togetherName(x, me))
    end for
    return names
end function

' The player's chip: In sync with Helga and Jason, or alone in it Watch
' Together.
function togetherSync(w as object, me as string) as string
    others = togetherOthers(w, me)
    if others.Count() = 0 then return "Watch Together"
    return "In sync with " + togetherList(others)
end function

' The lobby's heading: Watch Together · 3 here.
function togetherHere(w as object) as string
    return "Watch Together · " + w.members.Count().ToStr() + " here"
end function

' The lobby's chips: each member's name, this TV's as You.
function togetherChips(w as object, me as string) as object
    names = []
    for each x in w.members
        if x.accountId = me and not togetherElsewhere(x) then names.Push("You") else names.Push(togetherName(x, me))
    end for
    return names
end function

' The profile a lobby member is, from profiles, the household's; a member
' from outside it is its name alone.
function togetherFace(x as object, profiles as object) as object
    for each p in profiles
        if p.id = x.accountId then return p
    end for
    return { name: x.name }
end function

' The leave dialog's line: Helga and Jason are still watching Dune.
function togetherStill(w as object, me as string) as string
    others = togetherOthers(w, me)
    verb = " are"
    if others.Count() = 1 then verb = " is"
    return togetherList(others) + verb + " still watching " + w.title + "."
end function

' What a member's player does with an answer, now invalid for a 404: close,
' then show notice, once it has ended; else play on, noting who left since
' was.
function togetherOutcome(was as object, now as dynamic, me as string) as object
    if now = invalid then return { close: true, notice: "" }
    if now.status = "ended"
        by = ""
        if now.endedByName <> invalid and now.endedById <> me then by = now.endedByName + " ended Watch Together"
        return { close: true, notice: by }
    end if
    here = {}
    for each x in now.members
        here.AddReplace(x.accountId + x.deviceName, true)
    end for
    gone = []
    for each x in was.members
        if not here.DoesExist(x.accountId + x.deviceName) and (x.accountId <> me or togetherElsewhere(x)) then gone.Push(togetherName(x, me))
    end for
    left = ""
    if gone.Count() > 0 then left = togetherList(gone) + " left"
    return { close: false, notice: left }
end function

' none; join while open to this TV; lobby while this TV waits in it for a
' play; joined once it started.
function togetherStage(w as dynamic, me as string) as string
    if w = invalid or w.status = "ended" then return "none"
    if togetherMember(w, me) = invalid then return "join"
    if w.started then return "joined"
    return "lobby"
end function

' Milliseconds until the answer's change takes effect, sinceMs after it
' arrived, on the server's clock less oneWayMs, half the quickest round
' trip, the time the answer took to arrive; zero or less once it has.
' Server instants may pass 32 bits, so only their difference is used.
function togetherDue(w as object, sinceMs as integer, oneWayMs as dynamic) as dynamic
    return w.effectiveAtMs - w.serverTimeMs - oneWayMs - sinceMs
end function

' The shared position: as of the latest change, advancing from its
' instant while playing; a hold's own position while one is in progress.
function togetherExpected(w as object, sinceMs as integer, oneWayMs = 0 as dynamic) as dynamic
    if w.hold <> invalid then return w.hold.positionMs
    past = -togetherDue(w, sinceMs, oneWayMs)
    if w.playing and past > 0 then return w.effectivePositionMs + past
    return w.effectivePositionMs
end function

' How far off the shared position a player may drift before it seeks:
' every seek on a transcoded stream flushes its buffer and may restart
' the server's encoder, so a transcode is left wider than a file read
' as is. A hold waits on the exact frame, whatever the stream.
function togetherAllowance(stream as dynamic, held = false as boolean) as integer
    if held then return 500
    if type(stream) = "roAssociativeArray" and type(stream.entry) = "roAssociativeArray"
        if stream.entry.verdict = "video_transcode" or stream.entry.verdict = "audio_transcode" then return 3000
    end if
    return 500
end function

' What a member's player does to follow the shared state: wait waitMs for
' a change still ahead, else play or pause to match it and seek to seekMs
' (else -1) when more than allowMs off. A seek plays even a paused
' Video node, so a seek into a paused state is a hold, a pause once the
' seek plays, in place of the pause.
function togetherFollow(w as object, sinceMs as integer, oneWayMs as dynamic, paused as boolean, atMs as integer, allowMs = 500 as integer) as object
    ' Quoted keys and AddReplace keep their case; unquoted or dot-assigned ones lowercase.
    r = { "play": false, "pause": false, "seekMs": -1, "waitMs": 0, "hold": false }
    if w.status = "ended" then return r
    due = togetherDue(w, sinceMs, oneWayMs)
    if due > 0
        r.AddReplace("waitMs", due)
        return r
    end if
    r.play = w.playing and paused
    r.pause = not w.playing and not paused
    expected = togetherExpected(w, sinceMs, oneWayMs)
    if Abs(atMs - expected) <= allowMs then return r
    r.AddReplace("seekMs", expected)
    r.hold = not w.playing
    r.pause = false
    return r
end function

' Whether the viewer's own play, pause or seek is sent; a player that only
' follows the shared state, or meets a change still ahead, sends nothing.
' Nearer than 2 seconds, or than the drift allowance in force if wider, is
' the player catching up, not a seek.
function togetherLocal(w as object, sinceMs as integer, oneWayMs as dynamic, paused as boolean, atMs as integer, allowMs = 500 as integer) as boolean
    if w.status = "ended" or togetherDue(w, sinceMs, oneWayMs) > 0 then return false
    seekMs = 2000
    if allowMs > seekMs then seekMs = allowMs
    return w.playing = paused or Abs(atMs - togetherExpected(w, sinceMs, oneWayMs)) > seekMs
end function

' Helga paused, while another member's pause holds.
function togetherPausedBy(w as object, me as string) as string
    if w.playing or w.pausedById = invalid or w.pausedById = me or w.pausedByName = invalid then return ""
    return w.pausedByName + " paused"
end function

' Whether the shared state plays or holds playback for everyone to be ready.
function togetherActive(w as object) as boolean
    return w.playing or w.hold <> invalid
end function

' Whether this TV, a member not in the player, opens it: the shared state
' turns to playing or to a hold, or this TV joins or first sees one that does.
function togetherStarts(was as dynamic, now as object, me as string) as boolean
    if not togetherActive(now) or togetherMember(now, me) = invalid then return false
    if was = invalid or was.id <> now.id or not togetherActive(was) then return true
    return togetherMember(was, me) = invalid
end function

' What this TV tells the server of itself in a hold: starting while its
' stream is not yet asked for, ready once the Video node is paused, no longer
' held to pause, on the hold's frame, else buffering.
function togetherStatus(open as boolean, state as string, held as boolean, atMs as integer, holdMs as integer) as string
    if not open then return "starting"
    if state = "paused" and not held and Abs(atMs - holdMs) <= 500 then return "ready"
    return "buffering"
end function

' The waiting list's rows, { text, detail, mark, dim }: a device's name, its
' status in words, its mark (ring, spin or ready) and whether the row is
' dimmed. done shows everyone ready, as the card does for the moment before
' playback starts.
function togetherWaitRows(hold as object, done as boolean) as object
    details = { opening: "(opening the player)", starting: "(starting the stream)", buffering: "(buffering)", ready: "(ready)", not_responding: "(not responding)" }
    marks = { opening: "ring", starting: "spin", buffering: "spin", ready: "ready", not_responding: "ring" }
    rows = []
    for each d in hold.devices
        status = d.status
        if done then status = "ready"
        text = d.name
        if d.deviceName <> invalid then text = text + " · " + d.deviceName
        rows.Push({ text: text, detail: details[status], mark: marks[status], dim: status = "not_responding" })
    end for
    return rows
end function

' An answer older than the state already taken, which polls crossing an
' action's answer can bring.
function togetherStale(was as dynamic, now as object) as boolean
    return was <> invalid and was.id = now.id and now.version < was.version
end function

' What a poll or an action tells the server this TV needs, so it leads no
' further ahead than the slowest member: tripMs, the latest round trip of a
' request that was not held (negative before one), and the least a Roku's
' player takes to start on time. Nothing before a round trip is measured,
' for which the server leads the full second.
function togetherReport(tripMs as integer) as object
    r = {}
    if tripMs < 0 then return r
    r.AddReplace("rttMs", tripMs)
    r.AddReplace("floorMs", 600)
    return r
end function

' Whether the next poll goes at once: after a change, and after a held poll
' that ran out its hold, so no change falls in a gap nobody listens in. A
' failure, or an unchanged answer that came back quick, waits for the tick.
function togetherAsksAgain(answered as boolean, changed as boolean, quick as boolean, tripMs as integer) as boolean
    if not answered then return false
    return changed or (not quick and tripMs >= 1000)
end function
