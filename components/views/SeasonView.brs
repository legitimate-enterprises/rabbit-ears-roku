' params.item is the season; it opens with focus on the episode in
' progress, else the next one to watch.
sub init()
    m.top.observeField("focusedChild", "uiRestore")
    m.global.observeFieldScoped("stateVersion", "reload")
end sub

sub draw()
    season = m.d.item
    m.episodes = m.d.episodes[season.id.ToStr()]
    uiArt(m.top, season, "poster", 96, 96, 280, 420)
    firstEpisode = invalid
    if m.episodes.Count() > 0 then firstEpisode = m.episodes[0]
    y = headerDraw(headerSpec(season, m.d.show, invalid, firstEpisode), 96, 540, 48, 560) + 12
    factsLine([{ text: formatDetailLine(season, "", invalid, m.episodes.Count()) }], 96, y)
    target = libraryPlayTarget(m.episodes, m.d.states)
    m.focus = -1
    if target <> invalid then m.focus = target.index
    ids = []
    for each e in m.episodes
        ids.Push(e.id)
    end for
    m.watchStatus = libraryChildrenStatus(ids, m.d.states)
    m.allWatched = m.watchStatus = "WATCHED"
    row = []
    m.layout = [[]]
    if m.focus >= 0
        m.controls.play = uiButton(m.top, "play", target.label, "p", 0, 0, true, "play")
        row.Push(m.controls.play)
        m.layout[0].Push("play")
    end if
    if libraryShuffles(m.episodes)
        m.controls.shuffle = uiButton(m.top, "shuffle", "Shuffle", "s", 0, 0, true, "shuffle")
        row.Push(m.controls.shuffle)
        m.layout[0].Push("shuffle")
    end if
    uiRow(row, 96, y + 62, 20)
    m.favorite = m.d.favorite
    uiRow([watchedControl(m.top, m.watchStatus, true), favoriteControl(m.top, true)], 96, y + 142, 20)
    m.layout.Push(["watched", "favorite", "list"])
    overview = overviewOf(season)
    if overview = "" then overview = overviewOf(m.d.show)
    l = uiLabel(m.top, overview, 26, false, "sub", 96, y + 230, 560)
    l.maxLines = 3
    list = m.top.CreateChild("MarkupList")
    list.itemComponentName = "EpisodeItem"
    uiGridLayout(list, 712, 96, 1080, 163, 0, 12)
    list.numRows = 5
    list.vertFocusAnimationStyle = "floatingFocus"
    list.drawFocusFeedback = false
    content = CreateObject("roSGNode", "ContentNode")
    for each e in m.episodes
        c = content.CreateChild("ContentNode")
        state = m.d.states[e.id.ToStr()]
        runtime = runtimeOf(e)
        left = ""
        if libraryInProgress(state) then left = formatLeft(runtime, state.positionMs)
        number = ""
        if e.episodeNumber <> invalid then number = e.episodeNumber.ToStr() + ". "
        c.title = number + itemTitle(e)
        c.shortDescriptionLine1 = formatEpisodeIn(e, left)
        c.description = overviewOf(e)
        c.hdPosterUrl = uiArtUrl(e, "poster")
        c.addFields({ itemId: e.id, watchStatus: libraryStateStatus(state) })
        done = libraryResumeFraction({ item: e, state: state, video: false })
        if done <> invalid then c.addFields({ progress: done })
    end for
    list.content = content
    if m.focus > 0 then list.jumpToItem = m.focus
    list.observeFieldScoped("itemSelected", "onPick")
    m.controls.list = list
    ' The list sits right of the column, so right and left cross between them.
    m.layout[0].Push("list")
    headerLayout()
    m.current = "list"
end sub

sub onPick(event as object)
    m.top.navigate = { to: "details", item: m.episodes[event.getData()] }
end sub

function onKeyEvent(key as string, press as boolean) as boolean
    if not press or m.d = invalid then return false
    if itemMenuKey(key) then return true
    if key = "options" and m.current = "list" and m.episodes.Count() > 0
        t = itemMenuTitle(m.episodes[m.controls.list.itemFocused], m.d.states, {})
        t.show = invalid
        itemMenuFor(t, m.d.show)
        itemMenu(t)
        return true
    end if
    if key = "OK" and Left(m.current, 2) = "eb"
        m.top.navigate = headerTarget(m.eyebrow[m.current.Mid(2).ToInt()].ref, m.d.show, invalid)
        return true
    end if
    if key = "OK" and m.current = "play"
        play(m.episodes[m.focus])
        return true
    end if
    if key = "OK" and m.current = "shuffle"
        shuffle(m.episodes, m.d.show)
        return true
    end if
    if key = "OK" and m.current = "watched"
        markAll(m.d.item, not m.allWatched)
        return true
    end if
    if key = "OK" and m.current = "favorite"
        favoriteToggle("season", m.d.item.id)
        return true
    end if
    if key = "left" and m.current = "list"
        uiFocus(m.layout[0][0])
        return true
    end if
    return uiArrow(key)
end function
