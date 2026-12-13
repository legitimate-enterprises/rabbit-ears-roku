' params.kind is music or youtube. Sorting and filtering are mostly the
' server's, so every view, sort or filter change reloads the listing. Each
' view keeps its own filters while the app runs.
sub init()
    m.top.observeField("focusedChild", "onFocus")
    m.controls = {}
    m.rings = {}
    m.layout = []
    m.items = []
    m.total = invalid
    m.all = invalid
    m.note = ""
    m.x = 96
    m.on = {}
    m.pick = invalid
    m.kept = {}
    m.genres = []
    m.channels = []
    m.grid = invalid
    m.shape = ""
    m.chipNode = invalid
    m.keep = invalid
    m.shared = false
    m.sorts = { albums: "added", songs: "title", videos: "newest", channels: "title" }
    m.reversed = {}
end sub

sub onParams()
    m.music = m.top.params.kind = "music"
    ' The view is this device's and each list's sort the profile's, kept
    ' across launches.
    r = CreateObject("roRegistrySection", registrySection())
    stored = r.Read(storeKey("chip"))
    ' A kid's remembered Playlists stays until the server says none is shared.
    m.shared = stored = "playlists"
    m.chip = libraryStoredView(m.top.params.kind, stored, isAdult() or m.shared)
    ' A sort no longer offered falls back in its default direction; a stored
    ' Oldest is Newest reversed, as on tvOS.
    for each chip in m.sorts
        stored = r.Read(sortKey(chip))
        for each s in sortsOf(chip)
            if s[0] = stored
                m.sorts[chip] = stored
                m.reversed[chip] = r.Read(sortKey(chip) + ".reversed") = "true"
            end if
        end for
        if chip = "videos" and stored = "oldest" then m.reversed.videos = true
    end for
    m.current = m.chip
    m.bar = m.top.CreateChild("Group")
    m.bar.translation = [0, 172]
    if m.music
        m.chipNode = nowChip()
        placeChip()
        m.global.music.observeFieldScoped("now", "onNow")
        nowRow()
    else
        drawBar()
    end if
    m.global.observeFieldScoped("stationVersion", "onListingVersion")
    m.global.observeFieldScoped("playlistVersion", "onListingVersion")
    loadShared()
    ' Unwatched dots follow playback, and Favorites a star toggled.
    m.global.observeFieldScoped("stateVersion", "onStateVersion")
    m.empty = uiLabel(m.top, "", 30, false, "dim", m.x, 300)
    load()
end sub

sub placeChip()
    if m.chipNode <> invalid then m.chipNode.translation = [m.top.chipRight, 44]
end sub

' The chip takes a row above the bar while something plays.
sub onNow()
    if uiDetached() then m.global.music.unobserveFieldScoped("now") else nowRow()
end sub

sub nowRow()
    m.above = invalid
    if m.global.music.now.song <> invalid
        m.above = [["chip"]]
    else if m.current = "chip"
        m.current = m.chip
    end if
    drawBar()
end sub

' The stations or playlists showing load again as the server says they
' changed, keeping their place.
sub onListingVersion(event as object)
    if uiDetached()
        m.global.unobserveFieldScoped(event.getField())
        return
    end if
    if event.getField() = "playlistVersion" then loadShared()
    if m.grid <> invalid and event.getField() = { stations: "stationVersion", playlists: "playlistVersion" }[m.chip]
        m.keep = m.grid.itemFocused
        load()
    end if
end sub

' A kid has Playlists once a music one is shared with them.
sub loadShared()
    if not isAdult() then netCall("listPlaylists", { profileId: m.global.profileId }, { kind: m.top.params.kind, limit: 1 }, invalid, "onShared")
end sub

sub onShared(event as object)
    r = event.getData()
    if not r.ok then return
    m.shared = r.data.items.Count() > 0
    first = "albums"
    if not m.music then first = "videos"
    if not m.shared and m.current = "playlists" then m.current = first
    if not m.shared and m.chip = "playlists" then choose(first) else drawBar()
end sub

sub onStateVersion()
    if uiDetached()
        m.global.unobserveFieldScoped("stateVersion")
    else if not m.music or m.on.DoesExist("favorites")
        load()
    end if
end sub

sub load()
    batchStop()
    args = { kind: m.top.params.kind, chip: m.chip, sort: m.sorts[m.chip], reversed: barReversed(), profileId: m.global.profileId, genres: m.genres.Count() = 0, on: m.on }
    if m.pick <> invalid then args.filterId = m.pick.id
    netLoad("media", args, "onMedia")
end sub

sub onMedia(event as object)
    r = event.getData()
    if not r.ok
        m.items = []
        m.note = "Couldn't load: " + r.message
        drawBar()
        return
    end if
    if r.data.genres.Count() > 0 then m.genres = r.data.genres
    m.channels = r.data.channels
    m.items = r.data.items
    m.total = r.data.total
    m.all = r.data.all
    fill(r.data.rest)
end sub

function isAdult() as boolean
    for each p in m.global.me.profiles
        if p.id = m.global.profileId and p.kind = "adult" then return true
    end for
    return false
end function

function barTabs() as object
    return libraryBar(m.top.params.kind, isAdult(), m.chip, m.shared)
end function

function storeKey(name as string) as string
    return "media." + m.top.params.kind + "." + name
end function

function sortKey(chip as string) as string
    return librarySortKey(m.top.params.kind, m.global.profileId, chip)
end function

sub store(key as string, value as string)
    r = CreateObject("roRegistrySection", registrySection())
    r.Write(key, value)
    r.Flush()
end sub

' Each view's sorts as [value, name], first the default; [] for none.
function sortsOf(chip as string) as object
    sorts = {
        albums: [["added", "Recently added"], ["title", "Title"], ["artist", "Artist"], ["year", "Year"]]
        songs: [["title", "Title"], ["artist", "Artist"], ["album", "Album"], ["added", "Recently added"], ["popular", "Popular"]]
        videos: [["newest", "Newest"], ["title", "Title"], ["channel", "Channel"], ["length", "Length"], ["played", "Recently played"]]
        channels: [["title", "Title"], ["latest", "Latest video"]]
    }[chip]
    if sorts = invalid then return []
    return sorts
end function

function barSorts() as object
    return sortsOf(m.chip)
end function

function barSorted() as string
    return m.sorts[m.chip]
end function

function barReversed() as boolean
    return m.reversed[m.chip] = true
end function

sub barSort(sort as string, reversed as boolean)
    m.sorts[m.chip] = sort
    m.reversed[m.chip] = reversed
    store(sortKey(m.chip), sort)
    store(sortKey(m.chip) + ".reversed", uiPick(reversed, "true", "false"))
    load()
end sub

' Genre picks Music's albums, artists and songs, Channel YouTube's videos.
function barPicks() as object
    pick = barTabs().pick
    list = []
    if pick = "genre" then list = m.genres
    if pick = "channel" then list = m.channels
    out = []
    for each f in list
        name = f.name
        if name = invalid then name = f.title
        out.Push({ id: f.id, name: name })
    end for
    return out
end function

sub barFiltered()
    load()
end sub

' Artists and channels are round, albums, songs, music playlists and
' stations square, videos wide.
function shapeOf(chip as string) as string
    if chip = "artists" or chip = "channels" then return "round"
    if m.music or chip = "playlists" or chip = "stations" then return "square"
    return "wide"
end function

sub makeGrid(shape as string)
    if m.grid <> invalid then m.top.removeChild(m.grid)
    m.shape = shape
    columns = 7
    if shape = "wide" then columns = 4
    m.width = (1920 - 2 * m.x - (columns - 1) * 28) \ columns
    m.artHeight = m.width
    if shape = "wide" then m.artHeight = Int(m.width * 9 / 16)
    m.grid = m.top.CreateChild("MarkupGrid")
    m.grid.itemComponentName = "TileItem"
    m.grid.numColumns = columns
    m.grid.numRows = 2
    ' Station tiles have a second caption line.
    uiGridLayout(m.grid, m.x, 260, m.width, m.artHeight + 112, 28, 36)
    ' Focus stays on the top row, whole on screen, with the next row peeking
    ' below; the last row too comes up to the top.
    m.grid.vertFocusAnimationStyle = "fixedFocus"
    m.grid.drawFocusFeedback = false
    m.grid.observeFieldScoped("itemSelected", "onPick")
    m.controls.grid = m.grid
end sub

sub fill(rest as dynamic)
    if shapeOf(m.chip) <> m.shape then makeGrid(shapeOf(m.chip))
    batchStart(m.grid, rest)
    root = CreateObject("roSGNode", "ContentNode")
    addTiles(root, m.items)
    m.grid.content = root
    if m.keep <> invalid and m.keep > 0 and m.keep < m.items.Count() then m.grid.jumpToItem = m.keep
    m.keep = invalid
    m.empty.text = uiPick(m.items.Count() = 0, libraryEmptyText(m.top.params.kind, m.chip, barOn()), "")
    countNote()
end sub

sub batchRows(rows as object)
    m.items.Append(rows)
    addTiles(m.grid.content, rows)
    countNote()
end sub

sub countNote()
    noun = { albums: "album", artists: "artist", playlists: "playlist", songs: "song", stations: "station", videos: "video", channels: "channel" }[m.chip]
    m.note = formatCountOfTotal(m.total, m.items.Count(), noun, batchMore())
    shown = m.items.Count()
    if m.total <> invalid then shown = m.total
    if barOn() and m.all <> invalid then m.note = formatCountOfAll(shown, m.all, noun, m.total = invalid and batchMore())
    drawBar()
end sub

sub addTiles(root as object, rows as object)
    today = formatToday()
    if m.chip = "stations"
        for each x in rows
            root.appendChild(stationTile(x, m.width, m.artHeight))
        end for
        return
    end if
    for each x in rows
        t = { title: x.title, caption: "", artId: x.id, watchStatus: "" }
        if m.chip = "albums" or m.chip = "songs" then t.caption = x.artistName
        if m.chip = "songs" then t.artId = x.albumId
        if m.chip = "artists" then t = { title: x.name, caption: formatCountOf(x.albumCount, "album"), artId: x.id, watchStatus: "" }
        if m.chip = "channels" then t.caption = formatChannelCaption(x)
        if m.chip = "playlists" then t = { title: x.name, caption: playlistCaption(x), artId: x.artItemId, watchStatus: "" }
        if m.chip = "videos"
            t.caption = formatVideoSubline(x, today, true)
            t.watchStatus = libraryStateStatus(x)
        end if
        c = root.CreateChild("ContentNode")
        c.title = t.title
        c.shortDescriptionLine1 = t.caption
        ' A playlist with no art keeps its placeholder block.
        c.hdPosterUrl = ""
        colorId = x.id
        if m.chip = "playlists" and x.imageUrl <> invalid
            c.hdPosterUrl = m.global.server + x.imageUrl
        else if t.artId <> invalid
            c.hdPosterUrl = uiArtUrl(x, "poster")
            colorId = t.artId
        end if
        c.addFields({ itemId: colorId, artWidth: m.width, artHeight: m.artHeight, watchStatus: t.watchStatus, glyph: m.chip, round: shapeOf(m.chip) = "round", shared: m.chip = "playlists" and x.shared, smart: m.chip = "playlists" and x.smart = true })
        if m.chip = "videos"
            done = libraryResumeFraction({ item: x, state: x, video: true })
            if done <> invalid then c.addFields({ progress: done })
        end if
    end for
end sub

sub onFocus()
    uiBlur()
    if m.top.hasFocus() and m.current <> invalid then uiFocus(m.current)
end sub

sub onPick(event as object)
    i = event.getData()
    x = m.items[i]
    views = { albums: ["AlbumView", "album"], artists: ["ArtistView", "artist"], videos: ["VideoView", "video"], channels: ["ChannelView", "channel"] }
    views.playlists = ["PlaylistView", "list"]
    v = views[m.chip]
    if v <> invalid
        n = { to: "details", view: v[0] }
        n[v[1]] = x
        m.top.navigate = n
    else if m.chip = "songs"
        ' A copy: the player appends the rows it loads as the queue plays.
        songs = []
        songs.Append(m.items)
        more = invalid
        if batchMore() then more = m.batch.rest
        playSongs(songs, i, "Songs", false, invalid, more)
    else if m.chip = "stations"
        stationTuneIn(x)
    end if
end sub

function onKeyEvent(key as string, press as boolean) as boolean
    if not press then return false
    if itemMenuKey(key) then return true
    if key = "options" and m.current = "grid" and m.grid <> invalid and m.items.Count() > 0
        x = m.items[m.grid.itemFocused]
        if m.chip = "videos" then itemMenu(itemMenuVideo(x))
        if m.chip = "albums" then itemMenu(itemMenuAlbum(x))
        if m.chip = "songs" then itemMenu(itemMenuSong(x, invalid))
        if m.chip = "artists" then itemMenu(itemMenuContainer(x, "artist"))
        if m.chip = "channels" then itemMenu(itemMenuContainer(x, "channel"))
        if m.chip = "playlists" then itemMenu(itemMenuContainer(x, "playlist"))
        return true
    end if
    if barKey(key) then return true
    if key = "OK" and m.current = "chip"
        openNowPlaying()
    else if key = "OK" and m.current = m.chip
        ' The view showing stays as it is.
    else if key = "OK" and m.current <> "grid"
        choose(m.current)
    else
        return uiArrow(key)
    end if
    return true
end function

sub choose(chip as string)
    m.kept[m.chip] = { on: m.on, pick: m.pick }
    m.chip = chip
    kept = m.kept[m.chip]
    if kept = invalid then kept = { on: {}, pick: invalid }
    m.on = kept.on
    m.pick = kept.pick
    store(storeKey("chip"), m.chip)
    m.items = []
    m.total = invalid
    m.all = invalid
    m.note = ""
    if m.grid <> invalid then m.grid.content = invalid
    drawBar()
    load()
end sub
