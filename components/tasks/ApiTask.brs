' Sets response to an apiResult. A composite load runs its requests in
' order and answers with the first failure, or with its parts as data.
sub init()
    m.top.functionName = "work"
end sub

' An error raised while answering, as a reply that lacks what the code
' reads, is reported and answers as an unreadable reply.
sub work()
    try
        m.top.response = answer(m.top.request)
        refresh()
    catch e
        reportError(e.message, reportTrace(e))
        if m.top.response.Count() = 0 then m.top.response = { ok: false, status: 200, data: invalid, code: "http", message: "The server's answer could not be read." }
    end try
end sub

' Hands the scene an error to report, with the load or operation asked as
' its context.
sub reportError(message as dynamic, detail as string)
    context = m.top.request.load
    if context = invalid then context = m.top.request.op
    m.global.clientError = { context: context, message: message, detail: detail }
end sub

function answer(r as object) as object
    ' shortcut: cachefs: is RAM the system shares, evicts when another app
    ' needs it, and empties at reboot, so a launch after one waits on the
    ' server; no other Roku store holds more than the registry's 32 KB.
    m.cache = cacheContext("cachefs:/", cacheSlot, deliver, m.global.cacheExpired)
    if r.load = invalid then return send(r.op, r.params, r.query, r.body)
    a = r.args
    if r.load = "grid"
        result = loadGrid(a)
    else if r.load = "gridStates"
        result = loadGridStates(a)
    else if r.load = "genre"
        result = loadGenre(a)
    else if r.load = "details"
        result = loadDetails(a)
    else if r.load = "play"
        result = loadPlay(a)
    else if r.load = "update"
        result = loadUpdate(a)
    else if r.load = "markAll"
        result = loadMarkAll(a)
    else if r.load = "bif"
        result = loadBif(a)
    else if r.load = "dropBif"
        result = dropBif(a)
    else if r.load = "probe"
        result = loadProbe(a)
    else if r.load = "publics"
        result = loadPublics(a)
    else if r.load = "trust"
        result = loadTrust(a)
    else if r.load = "list"
        offset = 0
        if a.offset <> invalid then offset = a.offset
        result = sendAll(a.op, a.params, a.query, 2000, offset)
        result.rest = apiNextBatch(a.op, a.params, a.query, result.nextOffset)
        ' The profile's states cover every later batch too.
        if a.statesFor <> invalid and result.ok then result.states = decorStates(a.statesFor)
        if a.progressFor <> invalid and result.ok then result.progress = decorProgress(a.progressFor)
    else if r.load = "decor"
        result = done({ states: decorStates(a.profileId), progress: decorProgress(a.profileId) })
    else if r.load = "rest"
        result = sendAll(a.op, a.params, a.query, 0, a.offset)
    else if r.load = "playOrder"
        result = sendAll("listPlaylistPlayOrder", { profileId: a.profileId, playlistId: a.playlistId }, {})
    else if r.load = "media"
        result = loadMedia(a)
    else if r.load = "artist"
        result = loadArtist(a)
    else if r.load = "album"
        result = loadAlbum(a)
    else if r.load = "channel"
        result = loadChannel(a)
    else if r.load = "video"
        result = loadVideo(a)
    else if r.load = "song"
        result = loadSong(a)
    else if r.load = "station"
        result = loadStation(a)
    else if r.load = "favorite"
        result = done({ on: favoriteOf(a.profileId, a.kind, a.itemId) })
    else if r.load = "container"
        result = loadContainer(a)
    else
        result = loadItem(a)
    end if
    return result
end function

' Asks the server behind the answers read from what is kept; the scene has
' views read again when any changed.
sub refresh()
    if cacheRefresh(m.cache) then m.global.cacheVersion = m.global.cacheVersion + 1
end sub

' The snapshot a playback start or verdict sends, after the local check
' its network group reports.
function checkedSnapshot(quality as object) as object
    now = CreateObject("roDateTime").AsSeconds()
    if homeDue(m.global.server, m.global.home, now) then m.global.home = { url: homeFound(), at: now }
    return deviceSnapshot(quality)
end function

' The server's address on its own network once its reply there proves the
' check's key, as anything may answer at a private address; "" when none
' does within 2 seconds, as an unreachable one never does. No token is sent.
function homeFound() as string
    check = send("startLocalCheck")
    if not check.ok then return ""
    key = CreateObject("roByteArray")
    key.FromBase64String(check.data.key)
    port = CreateObject("roMessagePort")
    tries = {}
    for each base in check.data.addresses
        nonce = CreateObject("roDeviceInfo").GetRandomUUID().Replace("-", "")
        xfer = CreateObject("roUrlTransfer")
        xfer.SetMessagePort(port)
        xfer.SetUrl(base + apiRequest("confirmLocalCheck", { checkId: check.data.id }).path)
        xfer.SetCertificatesFile("common:/certs/ca-bundle.crt")
        xfer.AddHeader("Content-Type", "application/json")
        xfer.SetRequest("POST")
        if xfer.AsyncPostFromString(FormatJson({ nonce: nonce, proof: homeProof(key, "client:" + nonce) })) then tries[xfer.GetIdentity().ToStr()] = { xfer: xfer, base: base, nonce: nonce }
    end for
    found = ""
    clock = CreateObject("roTimespan")
    while found = "" and tries.Count() > 0 and clock.TotalMilliseconds() < 2000
        msg = Wait(2000 - clock.TotalMilliseconds(), port)
        if Type(msg) <> "roUrlEvent" then exit while
        id = msg.GetSourceIdentity().ToStr()
        t = tries[id]
        tries.Delete(id)
        reply = apiResult(msg.GetResponseCode(), msg.GetString())
        if t <> invalid and reply.ok and reply.data.proof = homeProof(key, "server:" + t.nonce) then found = apiServerBase(t.base)
    end while
    for each id in tries
        tries[id].xfer.AsyncCancel()
    end for
    return found
end function

function homeProof(key as object, text as string) as string
    hmac = CreateObject("roHMAC")
    if hmac.Setup("sha256", key) <> 0 then return ""
    message = CreateObject("roByteArray")
    message.FromAsciiString(text)
    return LCase(hmac.Process(message).ToHexString())
end function

' The profile and server reads are kept under, "" while none is active.
function cacheSlot() as string
    if m.global.locked or m.global.token = "" or m.global.profileId = "" then return ""
    return m.global.profileId.ToStr() + " " + trustIdentity(m.global.server, m.global.serverId)
end function

function transfer(path as string) as object
    xfer = CreateObject("roUrlTransfer")
    xfer.SetMessagePort(CreateObject("roMessagePort"))
    xfer.SetUrl(m.global.server + path)
    trustSetup(xfer, m.global.trust)
    xfer.RetainBodyOnError(true)
    ' Asks for gzip, which the server sends for JSON, and inflates it.
    xfer.EnableEncodings(true)
    headers = apiClientHeaders(CreateObject("roAppInfo"), CreateObject("roDeviceInfo"))
    ' Nothing reached on first use, before the certificate is known, gets the token.
    if m.global.token <> "" and m.global.trust <> "first" then headers["Authorization"] = "Bearer " + m.global.token
    for each name in headers
        xfer.AddHeader(name, headers[name])
    end for
    return xfer
end function

' Whether a.base is a Rabbit Ears server: its health, asked before the
' address is chosen, so with no token and for no longer than 5 seconds, in
' a.trust's mode, the stock certificates when none is given.
function loadProbe(a as object) as object
    xfer = CreateObject("roUrlTransfer")
    xfer.SetMessagePort(CreateObject("roMessagePort"))
    xfer.SetUrl(a.base + apiRequest("getHealth").path)
    mode = ""
    if a.trust <> invalid then mode = a.trust
    trustSetup(xfer, mode)
    xfer.AddHeader("Accept", "application/json")
    reply = finish(xfer, xfer.AsyncGetToString(), 5000)
    return apiResult(reply.code, reply.text)
end function

' Whether a.base presents a.key's certificate and is its server: the
' certificate becomes the one every pinned request trusts, then health
' there, with it, must name the key's server.
function loadTrust(a as object) as object
    WriteAsciiFile(trustFile(), a.key.certificate)
    r = loadProbe({ base: a.base, trust: "pin" })
    if trustSame(r, a.key.serverId) then return done({})
    return { ok: false, status: r.status, data: invalid, code: "trust", message: "This server's identity couldn't be confirmed, so nothing was kept. Try again." }
end function

' { publics }: for each found server's address in a.addresses whose health
' gives an https publicUrl that answers health itself, that base by the
' address. Only health is asked, as by loadProbe.
function loadPublics(a as object) as object
    publics = {}
    for each address in a.addresses
        r = loadProbe({ base: apiServerBase(address) })
        public = ""
        if serverReply(r) = "ok" then public = serverPublic(r.data)
        if public <> "" and serverReply(loadProbe({ base: public })) = "ok" then publics[address] = public
    end for
    return done({ publics: publics })
end function

' The reply of a started transfer, or a timeout as roUrlTransfer's own
' code for one.
function finish(xfer as object, started as boolean, waitMs = 20000 as integer) as object
    msg = invalid
    if started then msg = Wait(waitMs, xfer.GetMessagePort())
    if Type(msg) <> "roUrlEvent"
        xfer.AsyncCancel()
        return { code: -28, text: "", type: "", retryAfter: "" }
    end if
    headers = msg.GetResponseHeaders()
    retry = ""
    kind = ""
    if headers <> invalid and headers["retry-after"] <> invalid then retry = headers["retry-after"]
    if headers <> invalid and headers["content-type"] <> invalid then kind = headers["content-type"]
    return { code: msg.GetResponseCode(), text: msg.GetString(), type: kind, retryAfter: retry }
end function

' Reads go through what is kept, with the writes still queued shown over
' them; a write the server answered has the next read of everything kept
' ask first. A queued write answers once the queue keeps it, and a
' sign-out or a lock waits for the queue to be sent.
function send(op as string, params = {} as object, query = {} as object, body = invalid as dynamic) as object
    if m.global.queue <> invalid and queueOps().DoesExist(op) then return queueSubmit({ op: op, params: params, query: query, body: body }, 10000)
    if m.global.queue <> invalid and queueSettles(op) then queueSubmit({ op: "settle" }, 30000)
    req = apiRequest(op, params, query, body)
    req.waitMs = apiWaitMs(op, query)
    if req.method = "GET"
        reply = cacheGet(m.cache, op, req)
    else
        reply = deliver(req)
        if cacheMarks(op, reply.code)
            m.cache.expired = CreateObject("roDateTime").AsSeconds()
            m.global.cacheExpired = m.cache.expired
        end if
    end if
    r = apiResult(reply.code, reply.text, reply.retryAfter)
    if req.method = "GET" and m.global.queue <> invalid then r = queueOverlay(op, params, query, r, m.global.queue.pending, m.global.profileId)
    if reportWorth(op, r) then reportError(r.message, op + " " + r.status.ToStr() + " " + r.code)
    return r
end function

' Hands the QueueTask a write, or a settle command, and waits up to waitMs
' for its answer.
function queueSubmit(submit as object, waitMs as integer) as object
    q = m.global.queue
    port = CreateObject("roMessagePort")
    q.observeFieldScoped("ack", port)
    submit.id = CreateObject("roDeviceInfo").GetRandomUUID()
    result = { ok: false, status: 0, data: invalid, code: "network", message: "The change could not be kept." }
    if submit.op = "settle"
        q.command = submit
    else
        submit.acting = m.global.profileId
        if submit.acting = "" and m.global.me.account <> invalid then submit.acting = m.global.me.account.id
        q.submit = submit
    end if
    msg = Wait(waitMs, port)
    while msg <> invalid
        if msg.getData().id = submit.id
            result = msg.getData().result
            exit while
        end if
        msg = Wait(waitMs, port)
    end while
    q.unobserveFieldScoped("ack")
    return result
end function

' A request that finds the server lost, as trustLost says, waits for
' rediscovery and goes once more to where it was found.
function deliver(req as object) as object
    since = m.global.rediscovered.gen
    reply = attempt(req)
    lost = trustLost(reply.code, m.global.trust)
    if lost = "bug" then reportError("The server's certificate file is missing.", trustFile())
    if lost = "lost" and m.global.serverCert <> "" and m.global.token <> "" and rediscover(since) then reply = attempt(req)
    ' The scene answers by showing Who's watching, from whichever view asked.
    if reply.code = 403 and apiLocked(apiResult(reply.code, reply.text)) then m.global.locked = true
    ' And by signing in again once the server forgets a device that had a token.
    if reply.code = 401 and m.global.token <> "" and apiSignedOut(apiResult(reply.code, reply.text)) then m.global.signedOut = true
    return reply
end function

' Asks the scene to find the server by its id unless a search ran since
' the request began at since, and waits for the one running or just run:
' whether it found the server.
function rediscover(since as integer) as boolean
    port = CreateObject("roMessagePort")
    m.global.observeFieldScoped("rediscovered", port)
    found = m.global.rediscovered
    if found.gen = since
        m.global.rediscover = { since: since }
        msg = Wait(20000, port)
        while msg <> invalid and msg.getData().gen = since
            msg = Wait(20000, port)
        end while
        found = { found: false }
        if msg <> invalid then found = msg.getData()
    end if
    m.global.unobserveFieldScoped("rediscovered")
    return found.found
end function

function attempt(req as object) as object
    xfer = transfer(req.path)
    xfer.AddHeader("Accept", "application/json")
    xfer.SetRequest(req.method)
    if req.method = "POST" or req.method = "PUT"
        xfer.AddHeader("Content-Type", "application/json")
        reply = finish(xfer, xfer.AsyncPostFromString(req.body))
    else
        reply = finish(xfer, xfer.AsyncGetToString(), req.waitMs)
    end if
    return reply
end function

' Every page of a listing from offset, as one result whose data is the
' items; a max above zero stops after the page that reaches it, with
' nextOffset that of the rows that remain, else invalid; total is the page's
' own, for the lists that carry one.
function sendAll(op as string, params as object, query as object, max = 0 as integer, offset = 0 as dynamic) as object
    items = []
    total = invalid
    while offset <> invalid and (max = 0 or items.Count() < max)
        q = { limit: 200, offset: offset }
        q.Append(query)
        r = send(op, params, q)
        if not r.ok then return r
        items.Append(r.data.items)
        total = r.data.total
        offset = r.data.nextOffset
    end while
    return { ok: true, status: 200, data: items, nextOffset: offset, total: total, code: "", message: "" }
end function

' Watch states keyed by item id; with a parentId only those of the episodes
' and seasons under that show or season.
function statesById(profileId as string, parentId = invalid as dynamic) as object
    query = {}
    if parentId <> invalid then query.AddReplace("parentId", parentId)
    r = sendAll("listWatchStates", { profileId: profileId }, query)
    if not r.ok then return r
    byId = {}
    for each w in r.data
        byId[w.itemId.ToStr()] = w
    end for
    return { ok: true, data: byId }
end function

' Watch states that only decorate a screen, as its resume bars: none when
' they fail.
function decorStates(profileId as string, parentId = invalid as dynamic) as object
    r = statesById(profileId, parentId)
    if r.ok then return r.data
    return {}
end function

' The states of the titles played last, one page, for the resume bars of a
' details page's shelves: a title in progress is one played lately; none
' when they fail.
' shortcut: a shelf title in progress but not among the 200 played last
' shows no bar; read each shelf title's state if that comes up.
function recentStates(profileId as string) as object
    byId = {}
    r = send("listWatchStates", { profileId: profileId }, { limit: 200 })
    if not r.ok then return byId
    for each w in r.data.items
        byId[w.itemId.ToStr()] = w
    end for
    return byId
end function

' Show progress that only decorates a screen, as its badges: none when it fails.
function decorProgress(profileId as string) as object
    r = progressById(profileId)
    if r.ok then return r.data
    return {}
end function

function done(data as object) as object
    return { ok: true, status: 200, data: data, code: "", message: "" }
end function

function loadItem(a as object) as object
    return send("getItem", { itemId: a.itemId })
end function

' Whether itemId is among the profile's favorites of kind; a failed
' listing shows it as not one.
function favoriteOf(profileId as string, kind as string, itemId as string) as boolean
    r = sendAll("listFavorites", { profileId: profileId }, { kind: kind })
    if not r.ok then return false
    return libraryFavoriteIds(r.data).DoesExist(itemId)
end function

' A 404 means the profile has no watch state for the item yet.
function stateOf(profileId as string, itemId as string) as dynamic
    r = send("getWatchState", { profileId: profileId, itemId: itemId })
    if r.ok then return r.data
    return invalid
end function

function progressById(profileId as string) as object
    r = sendAll("listShowProgress", { profileId: profileId }, {})
    if not r.ok then return r
    byId = {}
    for each p in r.data
        byId[p.showId.ToStr()] = p
    end for
    return { ok: true, data: byId }
end function

' A library's titles with what its filters, badges and captions read: watch
' states, each show's progress, and the genres of the titles' libraries by
' name. With kidsOnly, the titles are only kids' content, which an adult who
' hides it is otherwise not listed; a chosen genreId comes with its ids.
function loadGrid(a as object) as object
    q = { kind: a.kind }
    if a.kidsOnly = true then q.AddReplace("kidsContent", true)
    items = sendAll("listItems", {}, q)
    if not items.ok then return items
    r = loadGridStates(a)
    if not r.ok then return r
    data = r.data
    data.items = items.data
    data.genreIds = invalid
    if a.genreId <> invalid
        ids = loadGenre(a)
        if not ids.ok then return ids
        data.genreIds = ids.data
    end if
    data.genres = genresOf(items.data)
    return done(data)
end function

' What a watch state or a favorite moves in a grid: the profile's states,
' each show's progress and the favorites of the kind.
function loadGridStates(a as object) as object
    states = statesById(a.profileId)
    if not states.ok then return states
    data = { states: states.data, progress: {}, favorites: {} }
    ' Favorites only feed their filter; failing them leaves it empty.
    favorites = sendAll("listFavorites", { profileId: a.profileId }, { kind: a.kind })
    if favorites.ok then data.favorites = libraryFavoriteIds(favorites.data)
    if a.kind = "show"
        progress = progressById(a.profileId)
        if not progress.ok then return progress
        data.progress = progress.data
    end if
    return done(data)
end function

' The genres of the items' libraries by name. Genres only fill the Genre
' select; failing them leaves it out.
function genresOf(items as object) as object
    genres = []
    libraries = {}
    for each i in items
        libraries[i.libraryId.ToStr()] = i.libraryId
    end for
    seen = {}
    for each key in libraries
        r = sendAll("listGenres", {}, { libraryId: libraries[key] })
        if r.ok
            for each g in r.data
                if not seen.DoesExist(g.name)
                    seen[g.name] = true
                    genres.Push(g)
                end if
            end for
        end if
    end for
    genres.SortBy("name")
    return genres
end function

' The ids of a library's titles in one genre, as a set keyed by id.
function loadGenre(a as object) as object
    q = { kind: a.kind }
    if a.genreId <> invalid then q.AddReplace("genreId", a.genreId)
    if a.kidsOnly = true then q.AddReplace("kidsContent", true)
    r = sendAll("listItems", {}, q)
    if not r.ok then return r
    ids = {}
    for each i in r.data
        ids[i.id.ToStr()] = true
    end for
    return done(ids)
end function

' Every edition's files of the item; empty when they fail to load.
function filesOf(itemId as string) as object
    r = send("listMediaFiles", {}, { itemId: itemId })
    if r.ok then return r.data.items
    return []
end function

function firstFile(itemId as string, edition = invalid as dynamic, playing = invalid as dynamic) as dynamic
    return libraryEditionFile(filesOf(itemId), edition, playing)
end function

' The occasions in season the title is in, each with its other titles, as a
' details page's rows; a failure leaves the rows out.
function occasionsOf(a as object, item as object) as object
    r = send("listActiveOccasions", { profileId: a.profileId }, { date: formatToday(), itemId: item.id })
    if not r.ok then return []
    active = []
    lists = []
    for each o in r.data.items
        l = send("listItems", {}, { occasionId: o.id, limit: 21 })
        if not l.ok then return []
        active.Push(o)
        lists.Push(l.data.items)
    end for
    return libraryOccasionRelated(active, lists, item.id)
end function

' Credits, the file, the verdict and what relates only decorate details;
' failing them leaves the screen without those lines.
sub decorate(d as object, a as object, item as object)
    credits = send("getItemCredits", { itemId: item.id })
    if credits.ok then d.credits = credits.data
    related = send("getItemRelated", { itemId: item.id })
    if related.ok then d.related = related.data
    d.files = filesOf(item.id)
    d.file = libraryEditionFile(d.files, invalid)
    d.state = stateOf(a.profileId, item.id)
    verdict = send("checkPlayability", { itemId: item.id }, {}, checkedSnapshot({ auto: true }))
    if verdict.ok then d.playability = verdict.data
end sub

' The first episode of the season after a finale of season, never the
' specials; invalid after the series finale or when a lookup fails.
function nextSeasonPremiere(season as object) as dynamic
    seasons = sendAll("listItems", {}, { parentId: season.parentId })
    if not seasons.ok then return invalid
    later = libraryNextSeason(seasons.data, season.seasonNumber)
    if later = invalid then return invalid
    eps = send("listItems", {}, { parentId: later.id, limit: 1 })
    if eps.ok and eps.data.items.Count() > 0 then return eps.data.items[0]
    return invalid
end function

function loadDetails(a as object) as object
    r = send("getItem", { itemId: a.itemId })
    if not r.ok then return r
    item = r.data
    d = { item: item, credits: { cast: [], crew: [] }, favorite: favoriteOf(a.profileId, item.kind, item.id) }
    if item.kind = "movie" or item.kind = "show" then d.occasions = occasionsOf(a, item)
    if item.kind = "movie"
        d.states = recentStates(a.profileId)
        decorate(d, a, item)
    else if item.kind = "episode"
        season = send("getItem", { itemId: item.parentId })
        if not season.ok then return season
        show = send("getItem", { itemId: season.data.parentId })
        if not show.ok then return show
        d.season = season.data
        d.show = show.data
        d.states = decorStates(a.profileId, show.data.id)
        decorate(d, a, item)
    else
        if item.kind = "season"
            show = send("getItem", { itemId: item.parentId })
            if not show.ok then return show
            d.show = show.data
            d.seasons = [item]
        else
            credits = send("getItemCredits", { itemId: item.id })
            if credits.ok then d.credits = credits.data
            seasons = sendAll("listItems", {}, { parentId: item.id })
            if not seasons.ok then return seasons
            ' Specials, season 0, list last.
            d.seasons = []
            specials = []
            for each s in seasons.data
                if s.seasonNumber = 0 then specials.Push(s) else d.seasons.Push(s)
            end for
            d.seasons.Append(specials)
        end if
        d.episodes = {}
        all = []
        for each s in d.seasons
            eps = sendAll("listItems", {}, { parentId: s.id })
            if not eps.ok then return eps
            d.episodes[s.id.ToStr()] = eps.data
            all.Append(eps.data)
        end for
        states = statesById(a.profileId, item.id)
        if not states.ok then return states
        d.states = states.data
        ' A show's occasion shelves hold titles outside it.
        if item.kind = "show" then d.states.Append(recentStates(a.profileId))
        d.next = invalid
        n = libraryNextEpisode(all, d.states)
        if n >= 0 then d.next = all[n]
    end if
    return done(d)
end function

' Starts the session with a fresh snapshot, and gathers what the player
' shows around the stream: titles, the file's facts and the next episode.
function loadPlay(a as object) as object
    ' Item operations serve only movies and TV; a YouTube video has its own.
    if a.video
        r = send("getYouTubeVideo", { videoId: a.itemId })
    else
        r = send("getItem", { itemId: a.itemId })
    end if
    if not r.ok then return r
    item = r.data
    p = { item: item, title: "", subtitle: "", nextId: invalid, source: {}, subtitles: [], chapters: [], audio: [] }
    if a.video
        p.title = item.title
        p.subtitle = item.channelTitle
    else
        p.title = itemTitle(item)
    end if
    ' A video has no kind to compare.
    if not a.video and item.kind = "episode"
        season = send("getItem", { itemId: item.parentId })
        if season.ok
            show = send("getItem", { itemId: season.data.parentId })
            if show.ok then p.title = itemTitle(show.data)
        end if
        p.subtitle = formatEpisodeCode(item) + " · " + itemTitle(item)
        siblings = sendAll("listItems", {}, { parentId: item.parentId })
        nextUp = invalid
        if siblings.ok then nextUp = libraryEpisodeAfter(siblings.data, item.id)
        if siblings.ok and nextUp = invalid and season.ok then nextUp = nextSeasonPremiere(season.data)
        if nextUp <> invalid then p.nextId = nextUp.id
    end if
    s = send("startPlayback", {}, {}, apiPlaybackBody(a, checkedSnapshot(a.quality)))
    if not s.ok then return s
    p.stream = s.data
    describeFile(p, item, a.editionId, s.data.mediaFileId)
    return done(p)
end function

' The player's facts of the file in play, the stream's mediaFileId:
' container, chapters, the video codec and the subtitles the viewer may
' pick. A stream that names no file is taken to play the edition's first.
sub describeFile(p as object, item as object, editionId as dynamic, playing as dynamic)
    edition = invalid
    if editionId <> invalid then edition = libraryEdition(item.editions, editionId)
    file = firstFile(item.id, edition, playing)
    if file = invalid then return
    p.container = file.container
    p.chapters = file.chapters
    for each t in file.tracks
        if t.kind = "audio" then p.audio.Push(t)
        if t.kind = "video" and p.source.codec = invalid then p.source = { codec: t.codec, hdrFormat: t.hdrFormat }
        if t.kind = "subtitle" and t.subtitleIsText = true and not t.isForced then p.subtitles.Push(t)
    end for
end sub

' Tunes in with a fresh snapshot: the stream and what is on, with a video
' program's file facts; or, answered off_air, what the station is doing and
' resumesAt. A song needs no facts.
function loadStation(a as object) as object
    r = send("startStationPlayback", { stationId: a.stationId }, {}, apiStationBody(a, checkedSnapshot(a.quality)))
    if r.ok
        p = { stream: r.data.stream, onAir: r.data.onAir, source: {}, subtitles: [], chapters: [], audio: [] }
        now = r.data.onAir.now
        if now.item <> invalid
            ' Only getItem names the editions.
            item = send("getItem", { itemId: now.itemId })
            if item.ok then describeFile(p, item.data, now.editionId, p.stream.mediaFileId) else describeFile(p, now.item, invalid, p.stream.mediaFileId)
        end if
        return done(p)
    end if
    if r.code <> "off_air" then return r
    s = send("getStation", { stationId: a.stationId })
    if not s.ok then return s
    return done({ onAir: s.data.onAir, resumesAt: r.data.resumesAt })
end function

' A mid-playback change: the position first, since group updates carry
' none and the server resumes a restarted stream from it, then each
' { op, body } in order. The last update carries the stream to play.
function loadUpdate(a as object) as object
    path = { sessionId: a.sessionId }
    send("reportPlaybackPosition", path, {}, { positionMs: a.positionMs, paused: a.paused = true })
    r = invalid
    for each u in a.updates
        r = send(u.op, path, {}, u.body)
        if not r.ok then return r
    end for
    return r
end function

function loadMarkAll(a as object) as object
    ' One request, so the server publishes one event and nothing is half marked.
    r = send("putWatchStates", { profileId: a.profileId }, {}, { itemIds: a.itemIds, watched: a.watched })
    if not r.ok then return r
    return done({})
end function

' Fetches the stream's BIF to tmp: and cuts every frame to its
' bifFrameFile, which the player shows as it is. The render thread may not
' touch files, so this task does all of it; the BIF itself goes once cut.
function loadBif(a as object) as object
    file = bifFile(a.sessionId)
    xfer = transfer(a.url)
    reply = finish(xfer, xfer.AsyncGetToFile(file))
    if reply.code <> 200 then return apiResult(reply.code, "")
    head = CreateObject("roByteArray")
    head.ReadFile(file, 0, 64)
    if head.Count() < 64 then return apiResult(0, "")
    bytes = CreateObject("roByteArray")
    bytes.ReadFile(file, 0, bifHeaderBytes(head))
    index = bifIndex(bytes)
    if index = invalid
        reportError("The previews could not be read.", "bif " + bytes.Count().ToStr() + " bytes")
        return apiResult(0, "")
    end if
    for n = 0 to index.frames.Count() - 1
        frame = index.frames[n]
        bytes.ReadFile(file, frame.offset, frame.length)
        bytes.WriteFile(bifFrameFile(a.sessionId, n))
    end for
    DeleteFile(file)
    return done({ file: file, index: index })
end function

' Deletes a session's BIF and frames from tmp:, which outlives the player.
function dropBif(a as object) as object
    fs = CreateObject("roFileSystem")
    for each pattern in bifPatterns(a.sessionId)
        for each name in fs.Match("tmp:/", pattern)
            fs.Delete("tmp:/" + name)
        end for
    end for
    return done({})
end function

' A Music or YouTube tab's view: its listing in the chosen sort with the
' filters in a.on and a.filterId, the Genre menu's genres for Music, and
' every channel for YouTube's Channel menu and captions. total is the
' rows that match, when known, and all, while a filter is on, those that
' match none.
' shortcut: Favorites loads every page and keeps the profile's favorites,
' as no list takes a favorite parameter; slow on a very large library,
' until the API filters on favorites.
function loadMedia(a as object) as object
    ' AddReplace keeps a key's case; dot assignment would lowercase it.
    q = {}
    if a.sort <> invalid then q.sort = a.sort
    on = a.on
    if on = invalid then on = {}
    reversed = a.reversed = true
    ' Videos' Newest reversed is the server's Oldest, which pages.
    if reversed and a.sort = "newest"
        q.sort = "oldest"
        reversed = false
    end if
    max = 2000
    ' shortcut: the server sorts one way only, so a reversed list loads whole,
    ' as one filtered to favorites does; a direction parameter would page it.
    if on.DoesExist("favorites") or reversed then max = 0
    rest = invalid
    if a.kind = "music"
        if a.filterId <> invalid then q.AddReplace("genreId", a.filterId)
        ops = { albums: "listMusicAlbums", artists: "listMusicArtists", songs: "listMusicSongs" }
        if a.chip = "playlists"
            r = sendAll("listPlaylists", { profileId: a.profileId }, { kind: "music" })
        else if a.chip = "stations"
            r = sendAll("listStations", {}, { kind: "music" })
        else
            r = sendAll(ops[a.chip], {}, q, max)
            rest = apiNextBatch(ops[a.chip], {}, q, r.nextOffset)
        end if
        if not r.ok then return r
        data = { items: r.data, rest: rest, genres: [], channels: [], total: r.total, all: r.total }
        if a.genres = true then data.genres = genresOf(r.data)
        if a.filterId <> invalid
            whole = send(ops[a.chip], {}, { limit: 1 })
            data.all = invalid
            if whole.ok then data.all = whole.data.total
        end if
        if on.DoesExist("favorites")
            kept = favoritesOnly(r.data, a.profileId, { albums: "album", artists: "artist", songs: "song" }[a.chip])
            if not kept.ok then return kept
            data.items = kept.data
            data.total = kept.data.Count()
        end if
        if reversed then data.items = libraryReversed(data.items, a.sort)
        return done(data)
    end if
    if a.chip = "playlists" or a.chip = "stations"
        if a.chip = "playlists" then r = sendAll("listPlaylists", { profileId: a.profileId }, { kind: "youtube" }) else r = sendAll("listStations", {}, { kind: "youtube" })
        if not r.ok then return r
        return done({ items: r.data, rest: invalid, genres: [], channels: [], total: r.total, all: r.total })
    end if
    channels = sendAll("listYouTubeChannels", {}, { sort: "title" })
    if not channels.ok then return channels
    data = { items: [], rest: invalid, genres: [], channels: channels.data, total: invalid, all: invalid }
    if a.chip = "channels"
        r = done(channels.data)
        if a.sort = "latest" then r = sendAll("listYouTubeChannels", {}, q)
        if not r.ok then return r
        data.items = r.data
        if on.DoesExist("unwatched")
            data.all = r.data.Count()
            data.items = []
            for each c in r.data
                if c.unwatchedCount > 0 then data.items.Push(c)
            end for
            data.total = data.items.Count()
        end if
        if on.DoesExist("favorites")
            data.all = r.data.Count()
            kept = favoritesOnly(data.items, a.profileId, "channel")
            if not kept.ok then return kept
            data.items = kept.data
            data.total = kept.data.Count()
        end if
        if reversed then data.items = libraryReversed(data.items, a.sort)
        return done(data)
    end if
    if a.filterId <> invalid then q.AddReplace("channelId", a.filterId)
    if on.DoesExist("unwatched") then q.AddReplace("unwatched", true)
    if on.DoesExist("progress") then q.AddReplace("inProgress", true)
    r = sendAll("listYouTubeVideos", {}, q, max)
    if not r.ok then return r
    data.items = r.data
    data.rest = apiNextBatch("listYouTubeVideos", {}, q, r.nextOffset)
    ' Every video is some channel's.
    data.all = 0
    for each c in channels.data
        data.all = data.all + c.videoCount
    end for
    if on.DoesExist("favorites")
        kept = favoritesOnly(r.data, a.profileId, "video")
        if not kept.ok then return kept
        data.items = kept.data
        data.total = kept.data.Count()
    end if
    if reversed then data.items = libraryReversed(data.items, a.sort)
    return done(data)
end function

' items that the profile favorited as kind, in their order.
function favoritesOnly(items as object, profileId as string, kind as string) as object
    r = sendAll("listFavorites", { profileId: profileId }, { kind: kind })
    if not r.ok then return r
    return done(libraryFilter(items, { favorites: true }, {}, {}, libraryFavoriteIds(r.data)))
end function

' Artist details: the artist, Popular's five and the albums newest first.
function loadArtist(a as object) as object
    artist = send("getMusicArtist", { artistId: a.artistId })
    if not artist.ok then return artist
    popular = send("listMusicSongs", {}, { artistId: a.artistId, sort: "popular", limit: 5 })
    if not popular.ok then return popular
    albums = sendAll("listMusicAlbums", {}, { artistId: a.artistId, sort: "year" })
    if not albums.ok then return albums
    return done({ artist: artist.data, popular: popular.data.items, albums: albums.data, favorite: favoriteOf(a.profileId, "artist", a.artistId), songFavorites: songFavoriteIds(a.profileId) })
end function

' Album details: the album and its songs in disc then track order.
function loadAlbum(a as object) as object
    album = send("getMusicAlbum", { albumId: a.albumId })
    if not album.ok then return album
    songs = sendAll("listMusicSongs", {}, { albumId: a.albumId })
    if not songs.ok then return songs
    return done({ album: album.data, songs: songs.data, favorite: favoriteOf(a.profileId, "album", a.albumId), songFavorites: songFavoriteIds(a.profileId) })
end function

' The songs the profile starred, keyed by id; none when the list fails.
function songFavoriteIds(profileId as string) as object
    r = sendAll("listFavorites", { profileId: profileId }, { kind: "song" })
    if r.ok then return libraryFavoriteIds(r.data)
    return {}
end function

' Channel details: the channel and its videos newest first.
' A playlist's or collection's place for the profile: its rows in play order,
' none for a music playlist, which keeps no place, the progress through them,
' invalid for none, its star and the profile's watch states.
function loadContainer(a as object) as object
    rows = { ok: true, data: [] }
    progress = invalid
    if a.kind = "playlist"
        if not a.music
            rows = sendAll("listPlaylistPlayOrder", { profileId: a.profileId, playlistId: a.id }, {})
            p = send("getPlaylistProgress", { profileId: a.profileId, playlistId: a.id })
            if p.ok then progress = p.data
        end if
    else
        rows = sendAll("listCollectionMovies", { collectionId: a.id }, {})
        p = send("getCollectionProgress", { profileId: a.profileId, collectionId: a.id })
        if p.ok then progress = p.data
    end if
    if not rows.ok then return rows
    return done({ rows: rows.data, progress: progress, favorite: favoriteOf(a.profileId, a.kind, a.id), states: decorStates(a.profileId) })
end function

function loadChannel(a as object) as object
    r = send("getYouTubeChannel", { channelId: a.channelId })
    if not r.ok then return r
    q = { channelId: a.channelId, sort: "newest" }
    videos = sendAll("listYouTubeVideos", {}, q, 2000)
    if not videos.ok then return videos
    return done({ channel: r.data, videos: videos.data, rest: apiNextBatch("listYouTubeVideos", {}, q, videos.nextOffset), favorite: favoriteOf(a.profileId, "channel", a.channelId) })
end function

' Video details: the video, its file and this device's verdict, its
' neighbors in its channel and four more from it.
function loadVideo(a as object) as object
    r = send("getYouTubeVideo", { videoId: a.videoId })
    if not r.ok then return r
    d = { video: r.data, file: firstFile(a.videoId), playability: invalid, related: invalid, more: [], channel: invalid, favorite: favoriteOf(a.profileId, "video", a.videoId) }
    ' The channel's audience is what For names; without it More has none.
    channel = send("getYouTubeChannel", { channelId: r.data.channelId })
    if channel.ok then d.channel = channel.data
    verdict = send("checkPlayability", { itemId: a.videoId }, {}, checkedSnapshot({ auto: true }))
    if verdict.ok then d.playability = verdict.data
    ' shortcut: reads the whole channel to find two videos; when large channels
    ' open slowly, the server needs a related operation for videos.
    siblings = sendAll("listYouTubeVideos", {}, { channelId: r.data.channelId, sort: "oldest" })
    if siblings.ok then d.related = libraryVideoNeighbors(siblings.data, a.videoId)
    more = send("listYouTubeVideos", {}, { channelId: r.data.channelId, sort: "newest", limit: 5 })
    if more.ok
        for each v in more.data.items
            if v.id <> a.videoId and d.more.Count() < 4 then d.more.Push(v)
        end for
    end if
    return done(d)
end function

' An audio-only session for one song from its start, or from positionMs
' for a song held when a station stopped; playlistId stamps the playlist as
' recently played.
function loadSong(a as object) as object
    body = { profileId: a.profileId, itemId: a.songId, positionMs: 0, snapshot: checkedSnapshot({}) }
    if a.positionMs <> invalid then body.AddReplace("positionMs", a.positionMs)
    if a.playlistId <> invalid then body.AddReplace("playlistId", a.playlistId)
    return send("startPlayback", {}, {}, body)
end function
