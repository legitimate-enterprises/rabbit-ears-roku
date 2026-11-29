' What the browse screens show, from items and the profile's watch state.

function libraryInProgress(state as dynamic) as boolean
    return state <> invalid and state.positionMs > 0
end function

' In minutes; invalid when unknown, as a video without a probed duration.
function libraryRuntimeOf(e as object) as dynamic
    if e.video
        if e.item.durationMs = invalid then return invalid
        return Int(e.item.durationMs / 60000)
    end if
    if e.item.metadata <> invalid then return e.item.metadata.runtimeMinutes
    return invalid
end function

' S2 E4 · Woe's Hollow · 23m left in progress; a next episode not yet
' started reads S4 E1 · 49m, a video Channel · 12m left.
function libraryProgressLine(e as object) as string
    runtime = libraryRuntimeOf(e)
    if e.video
        left = formatLeft(runtime, e.state.positionMs)
        if left = "" then return e.item.channelTitle
        return e.item.channelTitle + " · " + left
    end if
    if not libraryInProgress(e.state)
        line = formatEpisodeCode(e.item)
        if formatRuntime(runtime) <> "" then line = line + " · " + formatRuntime(runtime)
        return line
    end if
    left = formatLeft(runtime, e.state.positionMs)
    if e.item.kind <> "episode" then return left
    line = formatEpisodeCode(e.item) + " · " + itemTitle(e.item)
    if left <> "" then line = line + " · " + left
    return line
end function

' Index of the episode Play or Resume starts, as Apple TV picks it, among
' the regular episodes unless there are only specials: the latest played
' in progress, else the first unwatched after the latest watched, else the
' first unwatched, else the first; -1 without episodes. states is keyed by
' item id.
function libraryNextEpisode(episodes as object, states as object) as integer
    regular = []
    for i = 0 to episodes.Count() - 1
        n = episodes[i].seasonNumber
        if n = invalid or n <> 0 then regular.Push(i)
    end for
    if regular.Count() = 0
        for i = 0 to episodes.Count() - 1
            regular.Push(i)
        end for
    end if
    if regular.Count() = 0 then return -1
    started = -1
    startedAt = ""
    watched = -1
    watchedAt = ""
    for k = 0 to regular.Count() - 1
        w = states[episodes[regular[k]].id.ToStr()]
        if w <> invalid
            at = ""
            if w.lastPlayedAt <> invalid then at = w.lastPlayedAt
            if libraryInProgress(w) and (started < 0 or at > startedAt)
                started = k
                startedAt = at
            end if
            if w.watched and (watched < 0 or at > watchedAt)
                watched = k
                watchedAt = at
            end if
        end if
    end for
    if started >= 0 then return regular[started]
    for each from in [watched + 1, 0]
        for k = from to regular.Count() - 1
            w = states[episodes[regular[k]].id.ToStr()]
            if w = invalid or not w.watched then return regular[k]
        end for
    end for
    return regular[0]
end function

' The episode after itemId among its season's episodes, in order; invalid
' after the season finale.
function libraryEpisodeAfter(siblings as object, itemId as string) as dynamic
    for i = 0 to siblings.Count() - 2
        if siblings[i].id = itemId then return siblings[i + 1]
    end for
    return invalid
end function

' The season whose first episode follows a finale of seasonNumber: the
' lowest numbered after it, never the specials, season 0; invalid after the
' series finale.
function libraryNextSeason(seasons as object, seasonNumber as integer) as dynamic
    pick = invalid
    for each s in seasons
        if s.seasonNumber > seasonNumber and s.seasonNumber > 0 and (pick = invalid or s.seasonNumber < pick.seasonNumber) then pick = s
    end for
    return pick
end function

' Home's candidates, most recently played first: each state in progress,
' each YouTube video in progress and each played show's next episode
' unless that is in progress, as { itemId, state, showId, video }. state is
' invalid for an unplayed episode; showId is set for an episode that is
' some show's next; video is the YouTube video, which is its own state.
' progress is ShowProgress keyed by show id.
function libraryHomeQueue(states as object, progress as object, videos = [] as object) as object
    byId = {}
    for each w in states
        byId[w.itemId.ToStr()] = w
    end for
    showOf = {}
    queue = []
    taken = {}
    for each v in videos
        if libraryInProgress(v)
            ' A video's own watch state is in states too; the video stands for it.
            taken[v.id.ToStr()] = true
            at = ""
            if v.lastPlayedAt <> invalid then at = v.lastPlayedAt
            queue.Push({ itemId: v.id, state: v, video: v, at: at })
        end if
    end for
    for each key in progress
        p = progress[key]
        if p.nextEpisodeId <> invalid
            showOf[p.nextEpisodeId.ToStr()] = p.showId
            w = byId[p.nextEpisodeId.ToStr()]
            if p.lastPlayedAt <> invalid and not libraryInProgress(w) then queue.Push({ itemId: p.nextEpisodeId, state: w, showId: p.showId, at: p.lastPlayedAt })
        end if
    end for
    for each w in states
        if libraryInProgress(w) and not taken.DoesExist(w.itemId.ToStr())
            at = ""
            if w.lastPlayedAt <> invalid then at = w.lastPlayedAt
            queue.Push({ itemId: w.itemId, state: w, showId: showOf[w.itemId.ToStr()], at: at })
        end if
    end for
    queue.SortBy("at", "r")
    return queue
end function

' Home: the hero is the latest title or video in progress and absent when
' none is; Also in progress a dozen of the other ones in progress, Next up a
' dozen of the next episodes not started, and Recently added the newest
' movies and shows. items, keyed by item id, resolves the queue; an entry without one
' counts for nothing. Entries are { item, state, showId, video }, video
' true when item is a YouTube video.
function libraryHome(states as object, items as object, titles as object, progress as object, videos = [] as object) as object
    home = { hero: invalid, also: [], nextUp: [], recent: librarySort(titles, "added") }
    for each q in libraryHomeQueue(states, progress, videos)
        item = items[q.itemId.ToStr()]
        if item <> invalid
            e = { item: item, state: q.state, showId: q.showId, video: q.video <> invalid }
            if home.hero = invalid and libraryInProgress(q.state)
                home.hero = e
            else if libraryInProgress(q.state)
                if home.also.Count() < 12 then home.also.Push(e)
            else if home.nextUp.Count() < 12
                home.nextUp.Push(e)
            end if
        end if
    end for
    return home
end function

' Home's occasion rows: each active occasion, in the server's order, with the
' titles listed for it; one with no title has no row. The row's title is the
' occasion's headline when it has one, else its name, which the occasion's
' own screen keeps.
function libraryHomeOccasions(active as object, lists as object) as object
    rows = []
    for i = 0 to active.Count() - 1
        if lists[i].Count() > 0
            title = active[i].name
            h = active[i].headline
            if h <> invalid and GetInterface(h, "ifString") <> invalid and h.Trim() <> "" then title = h
            rows.Push({ title: title, name: active[i].name, occasion: active[i], items: lists[i] })
        end if
    end for
    return rows
end function

' A details page's occasion rows, as libraryRelated's shelves: each active
' occasion's titles but itemId, titled with the occasion's name; one left
' with no title has no row.
function libraryOccasionRelated(active as object, lists as object, itemId as string) as object
    rows = []
    for i = 0 to active.Count() - 1
        items = []
        for each t in lists[i]
            if t.id <> itemId then items.Push(t)
        end for
        if items.Count() > 0 then rows.Push({ collection: { name: active[i].name }, items: items })
    end for
    return rows
end function

' An occasion's wash, as OccasionWash in the spec draws it on this 1920 x
' 1080 screen: one glow per color, color 2 last so it lies over the
' corners', each image a white spot of side 2 x radius centered on x, y,
' tinted with color, a Poster blend color, at opacity. The spot's falloff
' is drawn for sharpness 0, 35 or 70; a wash takes the nearest. None unless
' there are exactly three valid #RRGGBB colors.
function libraryWash(colors as dynamic, settings as object) as object
    if colors = invalid or colors.Count() <> 3 then return []
    for each c in colors
        if GetInterface(c, "ifString") = invalid or Len(c) <> 7 or Left(c, 1) <> "#" then return []
        for i = 2 to 7
            if Instr(1, "0123456789abcdef", LCase(Mid(c, i, 1))) = 0 then return []
        end for
    end for
    hex = "0123456789ABCDEF"
    b = settings.brightness
    radius = (1536 * settings.reach + 50) \ 100
    image = "glow" + (((settings.sharpness + 17) \ 35) * 35).ToStr() + ".png"
    centers = [[0, 0], [960, 1080], [1920, 0]]
    bases = [0.24, 0.3, 0.24]
    glows = []
    for each i in [0, 2, 1]
        color = "0x"
        for p = 2 to 6 step 2
            v = (Val(Mid(colors[i], p, 2), 16) * (100 - b) + 255 * b + 50) \ 100
            color = color + Mid(hex, v \ 16 + 1, 1) + Mid(hex, v mod 16 + 1, 1)
        end for
        opacity = bases[i] * settings.strength / 100
        if opacity > 1 then opacity = 1
        glows.Push({ color: color + "FF", opacity: opacity, radius: radius, x: centers[i][0], y: centers[i][1], image: image })
    end for
    return glows
end function

' An occasion's Home row: its first titles in the server's order for the
' UTC day, so the row changes daily.
function libraryOccasionRowQuery(occasionId as dynamic) as object
    return { occasionId: occasionId, sort: "daily", limit: 20 }
end function

' Whether the home load, as ApiTask's loadHome answers it, has no row and
' no hero to show.
function libraryHomeEmpty(home as object) as boolean
    if home.hero <> invalid then return false
    for each k in ["onNow", "also", "nextUp", "occasions", "recent", "videos"]
        if home[k].Count() > 0 then return false
    end for
    return true
end function

function librarySorts() as object
    return ["added", "title", "year", "watched"]
end function

' Where a list's sort is kept: each profile's own, per screen and view.
function librarySortKey(screen as string, profileId as string, view as string) as string
    return "sort." + profileId + "." + screen + "." + view
end function

' A grid's remembered sort, while the grid still offers it; else "added".
function libraryStoredSort(stored as string) as string
    for each s in librarySorts()
        if s = stored then return s
    end for
    return "added"
end function

' The web grid's sorts: "added" newest first, "title" A to Z by the
' server's sortTitle, else the title, "watched" most recently played first
' by libraryStanding, and "year" newest first by parsed year. Unplayed and
' undated items go last.
function librarySort(items as object, by as string, states = {} as object, progress = {} as object) as object
    list = []
    for each i in items
        key = i.sortTitle
        if key = invalid then key = itemTitle(i)
        key = LCase(key)
        if by = "added" then key = i.addedAt
        if by = "year"
            key = 0
            if i.parsedYear <> invalid then key = i.parsedYear
        end if
        if by = "watched" then key = libraryStanding(i, states, progress).lastPlayedAt
        list.Push({ key: key, item: i })
    end for
    if by = "title"
        list.SortBy("key")
    else
        list.SortBy("key", "r")
    end if
    out = []
    for each e in list
        out.Push(e.item)
    end for
    return out
end function

' How many of the ids the profile has not watched: a show's "N new".
function libraryUnwatched(ids as object, states as object) as integer
    n = 0
    for each id in ids
        w = states[id.ToStr()]
        if w = invalid or not w.watched then n = n + 1
    end for
    return n
end function

' What the grid reads of an item: a movie's own state or a show's
' ShowProgress, from progress keyed by show id, as { unwatched, inProgress,
' lastPlayedAt }. unwatched counts episodes, or 1 for an unwatched movie;
' lastPlayedAt is "" when nothing was played. A show without progress
' counts for nothing.
function libraryStanding(item as object, states as object, progress as object) as object
    out = { unwatched: 0, inProgress: false, lastPlayedAt: "" }
    if item.kind = "show"
        p = progress[item.id.ToStr()]
        if p = invalid then return out
        out.unwatched = p.unwatched
        out.inProgress = p.inProgress
    else
        p = states[item.id.ToStr()]
        out.inProgress = libraryInProgress(p)
        if p = invalid or not p.watched then out.unwatched = 1
        if p = invalid then return out
    end if
    if p.lastPlayedAt <> invalid then out.lastPlayedAt = p.lastPlayedAt
    return out
end function

' A title tile's caption, runtime first: 2h 46m · 2024, or 58m · 4
' seasons; an episode's leads with its code, S4 E1 · 49m. progress is
' ShowProgress keyed by show id.
function libraryCaption(item as object, progress as object) as string
    runtime = ""
    if item.metadata <> invalid and item.metadata.runtimeMinutes <> invalid and item.metadata.runtimeMinutes > 0 then runtime = formatRuntime(item.metadata.runtimeMinutes)
    if item.kind = "episode"
        if runtime = "" then return formatEpisodeCode(item)
        return formatEpisodeCode(item) + " · " + runtime
    end if
    parts = []
    if runtime <> "" then parts.Push(runtime)
    if item.kind = "show"
        p = progress[item.id.ToStr()]
        if p <> invalid then parts.Push(formatCountOf(p.seasons, "season"))
    else if formatYear(item) <> ""
        parts.Push(formatYear(item))
    end if
    return parts.Join(" · ")
end function

' A title tile's TileItem badge: "dot" for an unwatched movie, "6 new" for
' a show with unwatched episodes, else "".
function libraryBadge(item as object, states as object, progress as object) as string
    if item.kind <> "movie" and item.kind <> "show" then return ""
    unwatched = libraryStanding(item, states, progress).unwatched
    if unwatched = 0 then return ""
    if item.kind = "movie" then return "dot"
    return unwatched.ToStr() + " new"
end function

' What a browse tab of kind shows in place of an empty view's tiles, with
' filtered whether a filter is on; "" for a view that shows nothing.
function libraryEmptyText(kind as string, view as string, filtered = false as boolean) as string
    if view = "library" then return "No " + kind + "s match."
    if filtered and view <> "collections" and view <> "playlists" and view <> "stations" then return "No " + view + " match."
    text = { collections: "No collections yet.", playlists: "No playlists yet.", stations: "No stations yet.", videos: "No videos yet." }[view]
    if text <> invalid then return text
    return ""
end function

' The browse tabs: Home, Favorites and Search always, and each of TV,
' Movies, Music and YouTube when kinds, the kinds of the server's libraries,
' has its own; every one while kinds is invalid, as before the server has
' answered.
function libraryTabs(kinds as dynamic) as object
    tabs = ["Home"]
    for each t in [["TV", "tv"], ["Movies", "movies"], ["Music", "music"], ["YouTube", "youtube"]]
        if kinds = invalid or libraryHasKind(kinds, t[1]) then tabs.Push(t[0])
    end for
    tabs.Push("Favorites")
    tabs.Push("Search")
    return tabs
end function

function libraryHasKind(kinds as object, kind as string) as boolean
    for each k in kinds
        if k = kind then return true
    end for
    return false
end function

' A browse screen's view tabs, the one view shows, and its controls:
' filters, the Filter menu's toggles as [{ id, text }], and pick, "genre"
' or "channel" for the one-value filter it offers, else "". screen is
' movie, show, music or youtube. Kids is an adult's, as a kid's library is
' already filtered; a kid's Playlists holds those shared with them.
' Collections, playlists and stations, whose order is their content, have
' none. YouTube channels cannot be favorited.
function libraryBar(screen as string, adult as boolean, view as string) as object
    unwatched = { id: "unwatched", text: "Unwatched" }
    progress = { id: "progress", text: "In progress" }
    favorites = { id: "favorites", text: "Favorites" }
    filters = []
    pick = ""
    if screen = "music"
        views = [{ id: "albums", text: "Albums" }, { id: "artists", text: "Artists" }, { id: "songs", text: "Songs" }]
        views.Push({ id: "playlists", text: "Playlists" })
        views.Push({ id: "stations", text: "Stations" })
        if view = "albums" or view = "artists" or view = "songs"
            filters = [favorites]
            pick = "genre"
        end if
    else if screen = "youtube"
        views = [{ id: "videos", text: "Videos" }, { id: "channels", text: "Channels" }]
        if view = "videos"
            filters = [unwatched, progress, favorites]
            pick = "channel"
        end if
        if view = "channels" then filters = [unwatched]
    else
        views = [{ id: "library", text: { movie: "Movies", show: "Shows" }[screen] }]
        if screen = "movie" then views.Push({ id: "collections", text: "Collections" })
        views.Push({ id: "playlists", text: "Playlists" })
        views.Push({ id: "stations", text: "Stations" })
        if view = "library"
            filters = [unwatched, progress, favorites]
            if adult then filters.Push({ id: "kids", text: "Kids" })
            pick = "genre"
        end if
    end if
    return { views: views, view: view, filters: filters, pick: pick }
end function

' A tab's remembered view while its bar still offers it, else its first.
' Movies and TV always open on their library.
function libraryStoredView(screen as string, stored as string) as string
    views = libraryBar(screen, false, "").views
    if screen = "music" or screen = "youtube"
        for each v in views
            if v.id = stored then return stored
        end for
    end if
    return views[0].id
end function

' The Filter button's label: the filters on, in the menu's order, then the
' pick's name; "None" without any.
function libraryFilterText(filters as object, on as object, pickName as dynamic) as string
    parts = []
    for each f in filters
        if on.DoesExist(f.id) then parts.Push(f.text)
    end for
    if pickName <> invalid then parts.Push(pickName)
    if parts.Count() = 0 then return "None"
    return parts.Join(" · ")
end function

' The titles every filter on keeps: on is a set of "unwatched",
' "progress", "favorites" and "kids". Favorites keeps the ids in favorites,
' as libraryFavoriteIds gives them; Kids keeps what the server marks
' kidsContent, a title's override or its rating.
function libraryFilter(items as object, on as object, states as object, progress as object, favorites = {} as object) as object
    out = []
    for each item in items
        standing = libraryStanding(item, states, progress)
        keep = true
        if on.DoesExist("unwatched") and standing.unwatched = 0 then keep = false
        if on.DoesExist("progress") and not standing.inProgress then keep = false
        if on.DoesExist("kids") and item.kidsContent <> true then keep = false
        if on.DoesExist("favorites") and not favorites.DoesExist(item.id.ToStr()) then keep = false
        if keep then out.Push(item)
    end for
    return out
end function

' Whether the Kids filter loads its titles from the server: an adult who
' hides kids' content has none in the unfiltered listing.
function libraryKidsOnly(on as object, hides as boolean) as boolean
    return on.DoesExist("kids") and hides
end function

' Whether the profile is an adult who hides kids' content.
function libraryHides(profiles as object, profileId as string) as boolean
    for each p in profiles
        if p.id = profileId then return p.kind = "adult" and p.hideKidsContent = true
    end for
    return false
end function

' The edition with this id, else the default; invalid without editions.
function libraryEdition(editions as dynamic, id as dynamic) as dynamic
    if editions = invalid or editions.Count() = 0 then return invalid
    found = editions[0]
    for each e in editions
        if id <> invalid and e.id = id then return e
        if e.isDefault and not found.isDefault then found = e
    end for
    return found
end function

' The edition the saved position belongs to, else the default.
function libraryPreselectedEdition(editions as dynamic, state as dynamic) as dynamic
    id = invalid
    if libraryInProgress(state) then id = state.editionId
    return libraryEdition(editions, id)
end function

' Resume is offered only on the edition the position belongs to; a
' position naming none belongs to the default. Without a chosen edition
' it is the title's own progress.
function libraryResumes(state as dynamic, edition as dynamic) as boolean
    if not libraryInProgress(state) then return false
    if edition = invalid then return true
    if state.editionId = invalid then return edition.isDefault
    return state.editionId = edition.id
end function

' A resume bar's fill, 0 to 1, for e as libraryRuntimeOf reads it: invalid
' unless playing it, in edition when one is chosen, resumes, or when its
' runtime is unknown. A show resumes an episode, never itself.
function libraryResumeFraction(e as object, edition = invalid as dynamic) as dynamic
    if not libraryResumes(e.state, edition) then return invalid
    ms = invalid
    if e.video
        ms = e.item.durationMs
    else if e.item.kind = "show"
        return invalid
    else if edition <> invalid and edition.runtimeMs <> invalid
        ms = edition.runtimeMs
    else if e.item.metadata <> invalid and e.item.metadata.runtimeMinutes <> invalid
        ms = e.item.metadata.runtimeMinutes * 60000
    end if
    if ms = invalid or ms <= 0 then return invalid
    if e.state.positionMs >= ms then return 1
    return e.state.positionMs / ms
end function

' A show's or season's resume bar: that of the episode libraryNextEpisode
' picks, which its play action plays.
function libraryNextEpisodeFraction(episodes as object, states as object) as dynamic
    i = libraryNextEpisode(episodes, states)
    if i < 0 then return invalid
    return libraryResumeFraction({ item: episodes[i], state: states[episodes[i].id.ToStr()], video: false })
end function

' Extended · 3h 48m · 4K, 1080p: the cut, its runtime and its copies.
function libraryEditionLabel(edition as object) as string
    parts = [edition.name]
    if edition.runtimeMs <> invalid then parts.Push(formatDuration(edition.runtimeMs))
    qualities = []
    seen = {}
    for each c in edition.copies
        if c.quality <> invalid and not seen.DoesExist(c.quality)
            seen.AddReplace(c.quality, true)
            qualities.Push(c.quality)
        end if
    end for
    parts.Push(qualities.Join(", "))
    return formatParts(parts)
end function

' The file whose tracks details and the player describe: the one a stream
' names as playing, since the server picks the copy; before a stream, the
' chosen edition's first copy, else the item's first file.
function libraryEditionFile(files as object, edition as dynamic, playing = invalid as dynamic) as dynamic
    if files.Count() = 0 then return invalid
    ids = []
    if playing <> invalid then ids.Push(playing)
    if edition <> invalid and edition.copies.Count() > 0 then ids.Push(edition.copies[0].mediaFileId)
    for each id in ids
        for each f in files
            if f.id = id then return f
        end for
    end for
    return files[0]
end function

' Search's sections for SearchResult's non-empty lists, as { title, kind,
' items }; kind names the list. Shows and episodes share one section.
function searchSections(r as object) as object
    out = []
    shows = []
    shows.Append(r.episodes)
    shows.Append(r.shows)
    ' Movies, TV, music, YouTube, then people; within each, the most specific kind first.
    for each s in [["Movies", "movies", r.movies], ["TV", "shows", shows], ["Songs", "songs", r.songs], ["Albums", "albums", r.albums], ["Artists", "artists", r.artists], ["Videos", "videos", r.videos], ["Channels", "channels", r.channels], ["People", "people", r.people]]
        if s[2].Count() > 0 then out.Push({ title: s[0], kind: s[1], items: s[2] })
    end for
    return out
end function

' The Favorites tab's sections, as searchSections' { title, kind, items }
' with kind naming Search's tiles: one per FavoriteKind with an item, in
' the order Movies, Shows, Seasons, Episodes, Artists, Albums, Songs,
' Videos. favorites is listFavorites' rows, most recently starred first;
' items, keyed by item id, resolves them, and a row it lacks, as an item
' gone or hidden since, is left out.
function libraryFavoriteSections(favorites as object, items as object) as object
    out = []
    for each s in [["Movies", "movie", "movies"], ["Shows", "show", "shows"], ["Seasons", "season", "shows"], ["Episodes", "episode", "shows"], ["Artists", "artist", "artists"], ["Albums", "album", "albums"], ["Songs", "song", "songs"], ["Videos", "video", "videos"]]
        list = []
        for each f in favorites
            item = items[f.itemId.ToStr()]
            if f.kind = s[1] and item <> invalid then list.Push(item)
        end for
        if list.Count() > 0 then out.Push({ title: s[0], kind: s[2], items: list })
    end for
    return out
end function

' The item ids of listFavorites' rows, as a set.
function libraryFavoriteIds(favorites as object) as object
    out = {}
    for each f in favorites
        out[f.itemId.ToStr()] = true
    end for
    return out
end function

' The shelves of an ItemRelated, one { collection, items } per collection
' in order. None while the answer is still to come or after it failed
' (invalid).
function libraryRelated(related as dynamic) as object
    if related = invalid then return []
    return related.collections
end function

' Previous and Next of an ItemRelated, as { id, text, navigate } for each
' neighbor it names. The text names the destination, since the audio guide
' reads only a button's text; navigate replaces the page, so Back skips it.
function libraryNeighbors(related as dynamic) as object
    out = []
    if related = invalid then return out
    for each n in [["previous", "Previous"], ["next", "Next"]]
        item = related[n[0]]
        if item <> invalid
            name = itemTitle(item)
            if item.kind = "episode" then name = formatEpisodeCode(item)
            out.Push({ id: n[0], text: n[1] + ": " + name, navigate: { to: "details", item: item, replace: true } })
        end if
    end for
    return out
end function

' Each crew job once, in credit order, with everyone who held it. An
' episode words Director and Writer as its board does and adds its first
' three cast as Guest stars.
function libraryCrewLines(crew as object, cast as object, episode as boolean) as object
    order = []
    names = {}
    for each c in crew
        job = "Crew"
        if c.job <> invalid then job = c.job
        if episode and job = "Director" then job = "Directed by"
        if episode and job = "Writer" then job = "Written by"
        if not names.DoesExist(job)
            order.Push(job)
            names[job] = []
        end if
        names[job].Push(c.name)
    end for
    lines = []
    for each job in order
        lines.Push([job, names[job].Join(", ")])
    end for
    if episode and cast.Count() > 0
        guests = []
        for i = 0 to cast.Count() - 1
            if i = 3 then exit for
            guests.Push(cast[i].name)
        end for
        lines.Push(["Guest stars", guests.Join(", ")])
    end if
    return lines
end function

' A show's seasons as its caption counts them: Specials are no season.
function libraryRegularSeasons(seasons as object) as integer
    n = 0
    for each s in seasons
        if s.seasonNumber <> 0 then n = n + 1
    end for
    return n
end function

' Where selecting a Next up entry goes: an episode plays, in the edition it
' left off in; a video opens its details.
function libraryNextUpRoute(e as object) as object
    if e.video then return { to: "details", view: "VideoView", video: e.item }
    editionId = invalid
    if e.state <> invalid then editionId = e.state.editionId
    return { to: "player", item: e.item, editionId: editionId }
end function

' Whether Shuffle is offered for items: one of them has a file.
function libraryShuffles(items as object) as boolean
    for each item in items
        if item.unavailable = invalid or not item.unavailable then return true
    end for
    return false
end function

' Shuffle's rows for items, the episodes of the show series or of one of
' its seasons, or with series invalid a collection's movies: every title
' whose files are not all missing, watched or not, as { id, title } in one
' random order, title what the Up next card names. random(n) answers 0 to
' n - 1.
function libraryShuffle(items as object, series as dynamic, random as function) as object
    rows = []
    for each item in items
        if item.unavailable = invalid or not item.unavailable
            title = itemTitle(item)
            if series <> invalid then title = itemTitle(series) + " · " + formatEpisodeCode(item) + " · " + title
            rows.Push({ id: item.id, title: title })
        end if
    end for
    for i = rows.Count() - 1 to 1 step -1
        j = random(i + 1)
        t = rows[i]
        rows[i] = rows[j]
        rows[j] = t
    end for
    return rows
end function

function libraryDraw(n as integer) as integer
    return Rnd(n) - 1
end function

' The player's params for the first of a Shuffle's rows, with the rest
' queued after it; invalid with none. Every row plays from its start, which
' positionMs 0 asks of startPlayback, where an absent one resumes.
function libraryQueueNext(rows as object) as dynamic
    if rows.Count() = 0 then return invalid
    rest = []
    for i = 1 to rows.Count() - 1
        rest.Push(rows[i])
    end for
    return { item: rows[0], title: rows[0].title, queue: rest, shuffle: true, positionMs: 0 }
end function

' The server-relative address of a YouTubeVideo's channel's avatar.
function libraryChannelArtPath(v as object) as string
    return apiArtPath(v, "channelPosterUrl", "getItemArtwork", { itemId: v.channelId, kind: "poster" })
end function
