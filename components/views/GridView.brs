' params: { kind: "movie" or "show" } loads that library.
sub init()
    m.top.observeField("focusedChild", "onFocus")
    m.controls = {}
    m.rings = {}
    m.layout = []
    m.view = "library"
    m.on = {}
    m.pick = invalid
    m.genreIds = invalid
    m.genreOf = ""
    m.genreAsk = ""
    m.count = invalid
    m.note = ""
    m.all = []
    m.items = []
    m.playlists = []
    m.collections = []
    m.stations = []
    m.totals = {}
    m.kidsOnly = false
    m.shared = false
    m.grid = invalid
    m.listed = ""
    m.stale = false
    m.data = { states: {}, progress: {}, genres: [], favorites: {} }
    m.top.observeField("visible", "onVisible")
end sub

sub onParams()
    m.sortKey = librarySortKey(m.top.params.kind, m.global.profileId, "library")
    r = CreateObject("roRegistrySection", registrySection())
    stored = r.Read(m.sortKey)
    m.sort = libraryStoredSort(stored)
    ' A sort no longer offered falls back in its default direction.
    m.reversed = (m.sort = stored and r.Read(m.sortKey + ".reversed") = "true")
    m.x = 96
    m.columns = 7
    makeGrid(false)
    m.current = "grid"
    m.bar = m.top.CreateChild("Group")
    m.bar.translation = [0, 172]
    drawBar()
    m.empty = uiLabel(m.top, "", 30, false, "dim", m.x, 300)
    m.global.observeFieldScoped("stateVersion", "onListingVersion")
    m.global.observeFieldScoped("libraryVersion", "onListingVersion")
    m.global.observeFieldScoped("stationVersion", "onListingVersion")
    m.global.observeFieldScoped("playlistVersion", "onListingVersion")
    load()
    loadShared()
end sub

' The titles load again as a scan changes the library, their states as
' watch states change, and the stations or playlists showing as the server
' says they changed; a view the router dropped stops listening.
sub onListingVersion(event as object)
    if uiDetached()
        m.global.unobserveFieldScoped(event.getField())
        return
    end if
    if event.getField() = "libraryVersion"
        load()
        return
    end if
    if event.getField() = "stateVersion"
        reloadStates()
        return
    end if
    if m.view = "stations" and event.getField() = "stationVersion" then loadStations()
    if m.view = "playlists" and event.getField() = "playlistVersion" then loadPlaylists()
    if event.getField() = "playlistVersion" then loadShared()
end sub

' Posters, or wide tiles four across with two caption lines for stations.
sub makeGrid(wide as boolean)
    if m.grid <> invalid and m.wide = wide then return
    if m.grid <> invalid then m.top.removeChild(m.grid)
    m.wide = wide
    columns = m.columns
    if wide then columns = 4
    m.width = (1920 - 96 - m.x - (columns - 1) * 28) \ columns
    m.artHeight = Int(m.width * 1.5)
    extra = 80
    if wide
        m.artHeight = Int(m.width * 9 / 16)
        extra = 112
    end if
    m.grid = m.top.CreateChild("MarkupGrid")
    m.grid.itemComponentName = "TileItem"
    m.grid.numColumns = columns
    m.grid.numRows = 2
    uiGridLayout(m.grid, m.x, 260, m.width, m.artHeight + extra, 28, 36)
    ' Focus stays on the top row, whole on screen, with the next row peeking
    ' below; the last row too comes up to the top.
    m.grid.vertFocusAnimationStyle = "fixedFocus"
    m.grid.drawFocusFeedback = false
    m.grid.observeFieldScoped("itemSelected", "onPick")
    m.controls.grid = m.grid
end sub

' A reload after playback refreshes what the stations have on, too.
sub load()
    m.asked = libraryKidsOnly(m.on, libraryHides(m.global.me.profiles, m.global.profileId))
    m.askedGenre = ""
    args = { kind: m.top.params.kind, profileId: m.global.profileId, kidsOnly: m.asked }
    if m.pick <> invalid
        args.genreId = m.pick.id
        m.askedGenre = m.pick.id
    end if
    netLoad("grid", args, "onGrid")
    if m.view = "stations" then loadStations()
end sub

' Only the grid on screen reads its states again; a hidden one does once
' shown. A reload after playback refreshes what the stations have on, too.
sub reloadStates()
    m.stale = not m.top.visible
    if m.stale then return
    netLoad("gridStates", { kind: m.top.params.kind, profileId: m.global.profileId }, "onGridStates")
    if m.view = "stations" then loadStations()
end sub

sub onVisible()
    if m.top.visible and m.stale then reloadStates()
end sub

sub onGridStates(event as object)
    r = event.getData()
    if not r.ok then return
    m.data.Append(r.data)
    if m.view = "library" then refill()
end sub

' Whether the filters need the titles loaded the other way: an adult who
' hides kids' content has the Kids filter's titles from the server, apart
' from the rest.
function rescoped() as boolean
    if m.view <> "library" then return false
    return libraryKidsOnly(m.on, libraryHides(m.global.me.profiles, m.global.profileId)) <> m.kidsOnly
end function

sub loadPlaylists()
    kind = { movie: "movies", show: "tv" }[m.top.params.kind]
    netLoad("list", { op: "listPlaylists", params: { profileId: m.global.profileId }, query: { kind: kind } }, "onPlaylists")
end sub

' A kid has Playlists once one of this kind is shared with them.
sub loadShared()
    if isAdult() then return
    kind = { movie: "movies", show: "tv" }[m.top.params.kind]
    netCall("listPlaylists", { profileId: m.global.profileId }, { kind: kind, limit: 1 }, invalid, "onShared")
end sub

sub onShared(event as object)
    r = event.getData()
    if not r.ok then return
    m.shared = r.data.items.Count() > 0
    if not m.shared and m.current = "playlists" then m.current = "library"
    if not m.shared and m.view = "playlists"
        batchStop()
        m.view = "library"
        fill()
    else
        drawBar()
    end if
end sub

sub loadStations()
    netLoad("list", { op: "listStations", params: {}, query: { kind: { movie: "movies", show: "tv" }[m.top.params.kind] } }, "onStations")
end sub

function isAdult() as boolean
    for each p in m.global.me.profiles
        if p.id = m.global.profileId and p.kind = "adult" then return true
    end for
    return false
end function

function barTabs() as object
    return libraryBar(m.top.params.kind, isAdult(), m.view, m.shared)
end function

function barSorts() as object
    if m.view <> "library" then return []
    sorts = []
    for each sort in librarySorts()
        sorts.Push([sort, { added: "Recently added", title: "Title", watched: "Last watched", year: "Released" }[sort]])
    end for
    return sorts
end function

function barSorted() as string
    return m.sort
end function

function barReversed() as boolean
    return m.reversed
end function

sub barSort(sort as string, reversed as boolean)
    m.sort = sort
    m.reversed = reversed
    r = CreateObject("roRegistrySection", registrySection())
    r.Write(m.sortKey, m.sort)
    r.Write(m.sortKey + ".reversed", uiPick(reversed, "true", "false"))
    r.Flush()
    fill()
end sub

function barPicks() as object
    if m.view <> "library" then return []
    return m.data.genres
end function

' A genre not yet asked loads its ids first.
sub barFiltered()
    if rescoped()
        load()
    else if m.pick <> invalid and m.pick.id <> m.genreOf
        m.genreAsk = m.pick.id
        netLoad("genre", { kind: m.top.params.kind, genreId: m.pick.id, kidsOnly: m.kidsOnly }, "onGenreItems")
    else
        fill()
    end if
end sub

sub onGrid(event as object)
    r = event.getData()
    if not r.ok
        m.note = "Couldn't load: " + r.message
        drawBar()
        return
    end if
    ' A library opens on its first poster.
    if m.grid.content = invalid then m.current = "grid"
    m.data = r.data
    m.kidsOnly = m.asked
    if not m.asked then m.count = r.data.items.Count()
    m.genreIds = r.data.genreIds
    m.genreOf = m.askedGenre
    m.all = r.data.items
    refill()
end sub

' A reload keeps the same title in focus while it stays listed.
sub refill()
    was = invalid
    at = m.grid.itemFocused
    if m.grid.content <> invalid and at >= 0 and at < m.items.Count() then was = m.items[at].id
    fill()
    for i = 0 to m.items.Count() - 1
        if m.items[i].id = was then m.grid.jumpToItem = i
    end for
end sub

sub fill()
    listing = { playlists: m.playlists, collections: m.collections, stations: m.stations }[m.view]
    if listing <> invalid
        fillListing(listing)
        return
    end if
    makeGrid(false)
    m.listed = ""
    list = libraryFilter(m.all, m.on, m.data.states, m.data.progress, m.data.favorites)
    if m.pick <> invalid and m.pick.id = m.genreOf
        kept = []
        for each item in list
            if m.genreIds.DoesExist(item.id.ToStr()) then kept.Push(item)
        end for
        list = kept
    end if
    list = librarySort(list, m.sort, m.data.states, m.data.progress, m.reversed)
    m.items = list
    m.note = formatCountOf(list.Count(), m.top.params.kind)
    if barOn() and m.count <> invalid then m.note = formatCountOfAll(list.Count(), m.count, m.top.params.kind, false)
    drawBar()
    root = CreateObject("roSGNode", "ContentNode")
    h = m.artHeight
    for each item in m.items
        c = root.CreateChild("ContentNode")
        c.title = itemTitle(item)
        c.shortDescriptionLine1 = libraryCaption(item, m.data.progress)
        c.hdPosterUrl = uiArtUrl(item, "poster")
        c.addFields({ itemId: item.id, artWidth: m.width, artHeight: h, watchStatus: libraryStatus(item, m.data.states, m.data.progress), glyph: item.kind })
        done = libraryResumeFraction({ item: item, state: m.data.states[item.id.ToStr()], video: false })
        if done <> invalid then c.addFields({ progress: done })
    end for
    m.grid.content = root
    m.empty.text = uiPick(m.items.Count() = 0, libraryEmptyText(m.top.params.kind, m.view), "")
end sub

' The profile's playlists of this tab's kind or the collections it may see,
' as posters, or this tab's kind of stations, as wide tiles.
sub fillListing(items as object)
    makeGrid(m.view = "stations")
    ' A listing loaded again keeps its place.
    at = -1
    if m.listed = m.view then at = m.grid.itemFocused
    m.listed = m.view
    m.items = items
    countNote()
    root = CreateObject("roSGNode", "ContentNode")
    addTiles(root, m.items)
    m.grid.content = root
    ' Until the view's list has answered, an empty one is not known to be empty.
    m.empty.text = uiPick(m.items.Count() = 0 and m.totals.DoesExist(m.view), libraryEmptyText(m.top.params.kind, m.view), "")
    if at > 0 and at < m.items.Count() then m.grid.jumpToItem = at
end sub

' m.items is the view's own list, so the batch joins it too.
sub batchRows(rows as object)
    m.items.Append(rows)
    addTiles(m.grid.content, rows)
    countNote()
end sub

sub countNote()
    noun = { playlists: "playlist", collections: "collection", stations: "station" }[m.view]
    m.note = formatCountOfTotal(m.totals[m.view], m.items.Count(), noun, batchMore())
    drawBar()
end sub

sub addTiles(root as object, rows as object)
    for each x in rows
        if m.view = "stations"
            root.appendChild(stationTile(x, m.width, m.artHeight))
        else if m.view = "playlists"
            c = root.CreateChild("ContentNode")
            c.title = x.name
            c.shortDescriptionLine1 = playlistCaption(x)
            ' A playlist with no art keeps its placeholder block.
            c.hdPosterUrl = ""
            colorId = x.id
            if x.imageUrl <> invalid
                c.hdPosterUrl = m.global.server + x.imageUrl
            else if x.artItemId <> invalid
                c.hdPosterUrl = uiArtUrl(x, "poster")
                colorId = x.artItemId
            end if
            c.addFields({ itemId: colorId, artWidth: m.width, artHeight: m.artHeight, watchStatus: "", glyph: "playlist", shared: x.shared, smart: x.smart = true })
        else
            c = root.CreateChild("ContentNode")
            c.title = x.name
            c.shortDescriptionLine1 = collectionCaption(x)
            c.hdPosterUrl = uiArtUrl(x, "poster")
            c.addFields({ itemId: x.id, artWidth: m.width, artHeight: m.artHeight, watchStatus: libraryCollectionStatus(x), glyph: "collection" })
        end if
    end for
end sub

sub onStations(event as object)
    r = event.getData()
    if r.ok then m.stations = r.data
    listed("stations", r)
end sub

sub onCollections(event as object)
    r = event.getData()
    if r.ok then m.collections = r.data
    listed("collections", r)
end sub

sub onPlaylists(event as object)
    r = event.getData()
    if r.ok then m.playlists = r.data
    listed("playlists", r)
end sub

' The view's further batches load while it shows. Choosing the view drew
' its grid, so fill keeps the m.grid the batches watch.
sub listed(view as string, r as object)
    if r.ok then m.totals[view] = r.total
    if r.ok and m.view = view then batchStart(m.grid, r.rest)
    fill()
end sub

sub onFocus()
    uiBlur()
    if m.top.hasFocus() and m.current <> invalid then uiFocus(m.current)
end sub

sub onPick(event as object)
    x = m.items[event.getData()]
    if m.view = "playlists"
        m.top.navigate = { to: "details", view: "PlaylistView", list: x }
    else if m.view = "collections"
        m.top.navigate = { to: "details", view: "CollectionView", collection: x }
    else if m.view = "stations"
        stationTuneIn(x)
    else
        m.top.navigate = { to: "details", item: x }
    end if
end sub

sub onGenreItems(event as object)
    r = event.getData()
    if r.ok
        m.genreIds = r.data
        m.genreOf = m.genreAsk
    else if m.pick <> invalid and m.pick.id = m.genreAsk
        m.pick = invalid
    end if
    fill()
end sub

function onKeyEvent(key as string, press as boolean) as boolean
    if not press then return false
    if itemMenuKey(key) then return true
    if key = "options" and m.current = "grid" and m.grid.content <> invalid and m.listed = "" and m.items.Count() > 0
        item = m.items[m.grid.itemFocused]
        itemMenu(itemMenuTitle(item, m.data.states, m.data.progress, m.data.favorites.DoesExist(item.id.ToStr())))
        return true
    end if
    if key = "options" and m.current = "grid" and m.grid.content <> invalid and m.view = "playlists" and m.playlists.Count() > 0
        itemMenu(itemMenuContainer(m.playlists[m.grid.itemFocused], "playlist"))
        return true
    end if
    if key = "options" and m.current = "grid" and m.grid.content <> invalid and m.view = "collections" and m.collections.Count() > 0
        itemMenu(itemMenuContainer(m.collections[m.grid.itemFocused], "collection"))
        return true
    end if
    if barKey(key) then return true
    if key = "OK" and m.current <> "grid"
        if m.current = m.view then return true
        batchStop()
        m.view = m.current
        if m.view = "playlists" then loadPlaylists()
        if m.view = "collections" then netLoad("list", { op: "listCollections", params: {}, query: {} }, "onCollections")
        if m.view = "stations" then loadStations()
        fill()
        return true
    end if
    return uiArrow(key)
end function
