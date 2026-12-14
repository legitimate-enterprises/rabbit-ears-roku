' Writes that wait for the server, each kept as an entry, { id, seq, op,
' params, query, body, acting, at }, sent in seq order through
' replaySyncActions, and shown at once over what the server answers until
' it is answered. acting is the active profile; params keeps the call's
' own, and kind for a favorite.

function queueOps() as object
    return { putFavorite: true, deleteFavorite: true, putWatchState: true, dismissWatchState: true, putWatchStates: true, putYouTubeChannelWatchState: true, setProfilePreferences: true }
end function

' Whether op waits for what is queued to be sent first: a sign-out, and
' the lock at Who's watching, after which the server refuses the writes of
' a profile with a PIN.
function queueSettles(op as string) as boolean
    return op = "signOut" or op = "lockDevice"
end function

' The spec's info.version this build was made from; tests/spec.test.mjs
' holds it to openapi.yaml.
function queueApiVersion() as string
    return "0.52.0"
end function

' The most the registry keeps of the queue, in bytes of its JSON: a
' quarter of the 32 KB a channel has.
function queueBytes() as integer
    return 8192
end function

' SyncActionBatch's maxItems.
function queueBatchLimit() as integer
    return 100
end function

function queueEntry(submit as object, id as string, seq as integer, at as string) as object
    e = { id: id, seq: seq, op: submit.op, params: submit.params, query: submit.query, acting: submit.acting, at: at }
    if submit.body <> invalid then e.body = submit.body
    return e
end function

' Where an operation takes the instant the change was made, which the
' server orders writes by: "query", "body" or "" for none.
function queueAtIn(op as string) as string
    where = { putFavorite: "query", deleteFavorite: "query", dismissWatchState: "query", putWatchState: "body", putWatchStates: "body", putYouTubeChannelWatchState: "body" }[op]
    if where = invalid then return ""
    return where
end function

' The SyncAction that replays an entry, its at in the call too.
function queueSyncAction(e as object) as object
    query = {}
    query.Append(e.query)
    body = e.body
    where = queueAtIn(e.op)
    if where = "query" then query.AddReplace("at", e.at)
    if where = "body"
        body = {}
        body.Append(e.body)
        body.AddReplace("at", e.at)
    end if
    req = apiRequest(e.op, e.params, query)
    a = { id: e.id, seq: e.seq, operationId: e.op, method: req.method, path: Mid(req.path, Len("/api/v2") + 1), actingProfileId: e.acting, at: e.at, touched: [] }
    if body <> invalid then a.body = body
    return a
end function

' The oldest entries, at most limit, as a SyncActionBatch.
function queueBatch(entries as object, limit as integer) as object
    actions = []
    for each e in entries
        if actions.Count() < limit then actions.Push(queueSyncAction(e))
    end for
    return { apiVersion: queueApiVersion(), actions: actions }
end function

' What a replaySyncActions reply r to the actions sent settles: { remove,
' the ids answered, tell, [{ op, code }] for those rejected, stop }. stop is
' "" when every action was answered; "offline" when the server answered
' none or stopped short, or answered one with a result other than accepted
' or rejected, the rest going again later in order; "single" when
' it refused the batch whole, to send again one at a time, an action
' refused alone being dropped; "unsupported" when it replays nothing from
' this build; "refused" when it refused the device.
function queueAnswer(actions as object, r as object) as object
    out = { remove: [], tell: [], stop: "" }
    if r.status = 400 or r.status = 413
        if actions.Count() > 1
            out.stop = "single"
        else
            out.remove.Push(actions[0].id)
            out.tell.Push({ op: actions[0].operationId, code: r.code })
        end if
        return out
    end if
    if not r.ok or Type(r.data) <> "roAssociativeArray" or Type(r.data.results) <> "roArray"
        out.stop = "offline"
        if r.status = 401 then out.stop = "refused"
        return out
    end if
    answered = {}
    for each x in r.data.results
        if x.code <> invalid and x.code = "unsupported_version"
            out.stop = "unsupported"
            return out
        end if
        answered[LCase(x.id)] = x
    end for
    for each a in actions
        x = answered[LCase(a.id)]
        ' A result this build does not know waits, as unanswered, in order.
        if x = invalid or (x.result <> "accepted" and x.result <> "rejected")
            out.stop = "offline"
            return out
        end if
        out.remove.Push(a.id)
        if x.result = "rejected" then out.tell.Push({ op: a.operationId, code: x.code })
    end for
    return out
end function

' What the screen says when the server rejected op.
function queueNotice(op as string) as string
    named = [["Share", "a playlist share"], ["Playlist", "a playlist"], ["Collection", "a collection"], ["Station", "a station"], ["WatchState", "watch progress"], ["Kids", "a kids' content setting"], ["recordPlay", "a play"], ["Preferences", "profile settings"], ["llowItem", "an allow list"], ["Favorite", "a favorite"]]
    for each n in named
        if Instr(1, op, n[0]) > 0 then return "Couldn't save " + n[1] + "."
    end for
    return "Couldn't save a change."
end function

' Whether a rejection's code means this app sent what it should not, which
' is reported as its own error.
function queueClientBug(code as dynamic) as boolean
    if code = invalid then return false
    return code = "not_replayable" or code = "bad_request"
end function

function queueSaved(state as object) as string
    return FormatJson({ server: state.server, seq: state.seq, entries: state.entries })
end function

' The state kept, lost when it could not be read.
function queueLoad(text as string) as object
    none = { server: "", seq: 0, entries: [], lost: false }
    if text = "" then return none
    p = ParseJson(text)
    if Type(p) <> "roAssociativeArray" or Type(p.entries) <> "roArray"
        none.lost = true
        return none
    end if
    return { server: p.server, seq: p.seq, entries: p.entries, lost: false }
end function

function queueFits(state as object) as boolean
    return Len(queueSaved(state)) <= queueBytes()
end function

' r, a read's apiResult, with the entries waiting shown over it: the
' favorites, watch states, videos' marks and profile preferences they
' change. A watch state the server has yet to make answers as made. Marks
' a show or season stands for reach only its own state; active is the
' profile the videos' marks are of.
' shortcut: Home's rows and show progress, which the server derives, show a
' write only once it is sent; showing them sooner takes a local replica.
function queueOverlay(op as string, params as object, query as object, r as object, entries as object, active as string) as object
    if entries.Count() = 0 then return r
    name = LCase(op)
    if name = "getwatchstate" and r.status = 404
        s = { itemId: params.itemId, watched: false, positionMs: 0, playCount: 0 }
        if queueMark(s, params.itemId, invalid, params.profileId, entries) then return { ok: true, status: 200, data: s, code: "", message: "" }
        return r
    end if
    if not r.ok or r.data = invalid then return r
    last = name.Left(4) = "list" and r.data.nextOffset = invalid
    if name = "listfavorites"
        queueFavorites(r.data.items, params.profileId, query.kind, entries, last)
    else if name = "listwatchstates"
        queueStates(r.data.items, params.profileId, entries, last)
    else if name = "getwatchstate"
        queueMark(r.data, params.itemId, invalid, params.profileId, entries)
    else if name = "listyoutubevideos"
        for each v in r.data.items
            queueMark(v, v.id, v.channelId, active, entries)
        end for
    else if name = "getyoutubevideo"
        queueMark(r.data, r.data.id, r.data.channelId, active, entries)
    else if name = "getme"
        queuePreferences(r.data.profiles, entries)
    end if
    return r
end function

' Applies to state, the watch state of itemId, a video's of channelId, the
' marks profileId's entries make; whether any did. The server stamps every
' mark as the latest play, which libraryNextEpisode reads.
function queueMark(state as object, itemId as string, channelId as dynamic, profileId as string, entries as object) as boolean
    applied = false
    for each e in entries
        op = LCase(e.op)
        mine = e.params.profileId = profileId
        if mine and op = "putwatchstate" and e.params.itemId = itemId
            state.watched = e.body.watched
            state.positionMs = 0
            if e.body.positionMs <> invalid then state.positionMs = e.body.positionMs
            state.lastPlayedAt = e.at
            applied = true
        else if mine and op = "putwatchstates" and queueHas(e.body.itemIds, itemId)
            state.watched = e.body.watched
            state.positionMs = 0
            state.lastPlayedAt = e.at
            applied = true
        else if mine and op = "dismisswatchstate" and e.params.itemId = itemId
            state.positionMs = 0
            applied = true
        else if mine and op = "putyoutubechannelwatchstate" and channelId <> invalid and e.params.channelId = channelId
            state.watched = e.body.watched
            state.positionMs = 0
            applied = true
        end if
    end for
    return applied
end function

function queueHas(ids as object, id as string) as boolean
    for each x in ids
        if x = id then return true
    end for
    return false
end function

' A listWatchStates page's states marked, and on the last page those the
' server has yet to make.
sub queueStates(items as object, profileId as string, entries as object, last as boolean)
    listed = {}
    for each s in items
        queueMark(s, s.itemId, invalid, profileId, entries)
        listed[s.itemId] = true
    end for
    if not last then return
    for each e in entries
        ids = []
        if e.op = "putWatchState" then ids = [e.params.itemId]
        if e.op = "putWatchStates" then ids = e.body.itemIds
        for each id in ids
            if e.params.profileId = profileId and not listed.DoesExist(id)
                s = { itemId: id, watched: false, positionMs: 0, playCount: 0 }
                queueMark(s, id, invalid, profileId, entries)
                items.Push(s)
                listed[id] = true
            end if
        end for
    end for
end sub

' A listFavorites page of kind, any when invalid: one unstarred leaves any
' page, and one starred joins the last.
sub queueFavorites(items as object, profileId as string, kind as dynamic, entries as object, last as boolean)
    for each e in entries
        op = LCase(e.op)
        starred = op = "putfavorite"
        if (starred or op = "deletefavorite") and e.params.profileId = profileId and (kind = invalid or e.params.kind = kind)
            at = -1
            for i = 0 to items.Count() - 1
                if items[i].itemId = e.params.itemId then at = i
            end for
            if not starred and at >= 0 then items.Delete(at)
            if starred and at < 0 and last then items.Push({ itemId: e.params.itemId, kind: e.params.kind, createdAt: e.at })
        end if
    end for
end sub

sub queuePreferences(profiles as object, entries as object)
    for each e in entries
        if e.op = "setProfilePreferences"
            for each p in profiles
                if p.id = e.params.profileId then p.Append(e.body)
            end for
        end if
    end for
end sub
