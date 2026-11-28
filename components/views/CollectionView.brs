' params.collection is a Collection. Its movies are read in the server's
' order, release date or the household's own, kept as they arrive, and OK on
' one opens its details. Shuffle plays every one of them, read again whole.
sub init()
    m.top.observeField("focusedChild", "uiRestore")
    m.controls = {}
    m.rings = {}
    m.layout = []
    m.shuffling = false
    m.global.observeFieldScoped("stateVersion", "onStateVersion")
end sub

sub load()
    c = m.top.params.collection
    netLoad("list", { op: "listCollectionMovies", params: { collectionId: c.id }, query: {}, statesFor: m.global.profileId }, "onMovies")
end sub

sub onMovies(event as object)
    r = event.getData()
    if not r.ok
        uiLabel(m.top, "Couldn't load this: " + r.message, 30, false, "dim", 96, 96)
        return
    end if
    c = m.top.params.collection
    m.movies = r.data
    m.states = r.states
    uiArt(m.top, c, "poster", 96, 96, 360, 360, uiCollectionArtUrl(c, "poster"), "collection")
    title = uiLabel(m.top, c.name, 60, true, "text", 96, 476, 560)
    title.maxLines = 2
    y = 476 + Int(title.boundingRect().height) + 12
    uiFacts(m.top, [{ text: smartCaption(collectionCaption(c), c.smart) }], 96, y)
    y = y + 56
    if libraryShuffles(m.movies)
        m.controls.shuffle = uiButton(m.top, "shuffle", "Shuffle", "s", 96, y, true, "shuffle")
        y = y + 88
    end if
    if collectionOrdered(c)
        uiChip(m.top, "In your order", "dim", "order", 48, 24).translation = [96, y]
        y = y + 64
    end if
    if c.overview <> invalid and c.overview <> ""
        text = uiLabel(m.top, c.overview, 26, false, "sub", 96, y, 560)
        text.maxLines = 8
    end if
    if m.movies.Count() = 0
        uiLabel(m.top, "Nothing in this collection yet.", 28, false, "dim", 704, 196)
        return
    end if
    list = m.top.CreateChild("MarkupList")
    list.itemComponentName = "EntryItem"
    uiGridLayout(list, 704, 196, 1128, 96, 0, 6)
    list.numRows = 8
    list.vertFocusAnimationStyle = "floatingFocus"
    list.drawFocusFeedback = false
    list.observeFieldScoped("itemSelected", "onMovie")
    m.controls.movies = list
    m.layout = [["movies"]]
    if m.controls.shuffle <> invalid then m.layout = [["shuffle", "movies"]]
    root = CreateObject("roSGNode", "ContentNode")
    addRows(root, m.movies)
    list.content = root
    batchStart(list, r.rest)
    m.current = "movies"
    if m.top.isInFocusChain() then uiFocus(m.current)
end sub

sub batchRows(rows as object)
    m.movies.Append(rows)
    addRows(m.controls.movies.content, rows)
end sub

sub addRows(root as object, movies as object)
    for each item in movies
        n = root.CreateChild("ContentNode")
        n.title = itemTitle(item)
        n.shortDescriptionLine1 = collectionMovieCaption(item)
        n.hdPosterUrl = uiArtUrl(item, "poster")
        n.addFields({ itemId: item.id, rowWidth: 1128, glyph: "movie" })
        done = libraryResumeFraction({ item: item, state: m.states[item.id.ToStr()], video: false })
        if done <> invalid then n.addFields({ progress: done })
    end for
end sub

sub onMovie(event as object)
    m.top.navigate = { to: "details", item: m.movies[event.getData()] }
end sub

sub onShuffle(event as object)
    m.shuffling = false
    r = event.getData()
    if not r.ok then return
    n = libraryQueueNext(libraryShuffle(r.data, invalid, libraryDraw))
    if n = invalid then return
    n.to = "player"
    m.top.navigate = n
end sub

function onKeyEvent(key as string, press as boolean) as boolean
    if not press or m.controls.movies = invalid then return false
    if itemMenuKey(key) then return true
    if key = "options" and m.current = "movies"
        itemMenu(itemMenuTitle(m.movies[m.controls.movies.itemFocused], m.states, {}))
        return true
    end if
    if key = "OK" and m.current = "shuffle"
        if not m.shuffling then netLoad("rest", { op: "listCollectionMovies", params: { collectionId: m.top.params.collection.id }, query: {}, offset: 0 }, "onShuffle")
        m.shuffling = true
        return true
    end if
    return uiArrow(key)
end function

' Resume bars follow the profile's state, as after playback; a view the
' router dropped stops listening.
sub onStateVersion()
    if uiDetached()
        m.global.unobserveFieldScoped("stateVersion")
    else if m.controls.movies <> invalid
        netLoad("decor", { profileId: m.global.profileId }, "onDecor")
    end if
end sub

' The rows drawn again with the states read, keeping the one in focus.
sub onDecor(event as object)
    r = event.getData()
    if not r.ok then return
    m.states = r.data.states
    m.progress = r.data.progress
    list = m.controls.movies
    at = list.itemFocused
    root = CreateObject("roSGNode", "ContentNode")
    addRows(root, m.movies)
    list.content = root
    if at > 0 then list.jumpToItem = at
end sub
