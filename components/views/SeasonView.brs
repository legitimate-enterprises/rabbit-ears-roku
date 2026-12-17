' params.item is the season; it opens with focus on the episode in
' progress, else the next one to watch.
sub init()
    m.top.observeField("focusedChild", "uiRestore")
    m.global.observeFieldScoped("stateVersion", "reload")
    m.global.observeFieldScoped("watch", "onWatch")
end sub

' The router drops the view: an observer left on m.global would keep it alive.
function close() as dynamic
    m.global.unobserveFieldScoped("stateVersion")
    m.global.unobserveFieldScoped("watch")
    return invalid
end function

sub draw()
    season = m.d.item
    m.episodes = m.d.episodes[season.id.ToStr()]
    uiArt(m.top, season, "poster", uiMargin(), uiMargin(), 280, 420)
    firstEpisode = invalid
    if m.episodes.Count() > 0 then firstEpisode = m.episodes[0]
    y = headerDraw(headerSpec(season, m.d.show, invalid, firstEpisode), uiMargin(), 540, 48, 560) + 12
    factsLine([{ text: formatDetailLine(season, "", invalid, m.episodes.Count()) }], uiMargin(), y)
    target = controlsPlayTarget(m.episodes, m.d.states)
    m.focus = -1
    if target <> invalid then m.focus = target.index
    ids = []
    for each e in m.episodes
        ids.Push(e.id)
    end for
    m.watchStatus = libraryChildrenStatus(ids, m.d.states)
    m.allWatched = m.watchStatus = "WATCHED"
    row = []
    m.layout = [controlsButtonIds(m.focus >= 0, libraryShuffles(m.episodes))]
    span = ""
    if m.focus >= 0
        span = target.span
        m.controls.play = uiButton(m.top, "play", target.label, "p", 0, 0, true, "play")
        row.Push(m.controls.play)
    end if
    if libraryShuffles(m.episodes)
        m.controls.shuffle = uiButton(m.top, "shuffle", "", "s", 0, 0, true, "shuffle")
        row.Push(m.controls.shuffle)
    end if
    m.favorite = m.d.favorite
    row.Push(watchedControl(m.top, m.watchStatus, true))
    row.Push(favoriteControl(m.top, true))
    m.controls.more = uiButton(m.top, "more", "", "s", 0, 0, true, "more")
    row.Push(m.controls.more)
    if m.focus >= 0 then containerRow(m.top, row, span, 712, uiMargin(), 20, 380) else uiRow(row, 712, uiMargin(), 20)
    overview = overviewOf(season)
    if overview = "" then overview = overviewOf(m.d.show)
    l = uiLabel(m.top, overview, 26, false, "sub", uiMargin(), y + 70, 560)
    l.maxLines = 6
    list = m.top.CreateChild("MarkupList")
    list.itemComponentName = "EpisodeItem"
    uiGridLayout(list, 712, 196, 1080, 163, 0, 12)
    list.numRows = 4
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
    m.layout.Push(["list"])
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
        t.season = invalid
        itemMenuFor(t, m.d.show)
        itemMenu(t)
        return true
    end if
    if key = "OK" and Left(m.current, 2) = "eb"
        m.top.navigate = headerTarget(m.eyebrow[m.current.Mid(2).ToInt()].ref, m.d.show, invalid)
        return true
    end if
    if key = "OK" and m.current = "more"
        t = itemMenuSeason(m.d.item, m.episodes, m.d.states)
        t.top = false
        t.show = { id: m.d.show.id, kind: enumKinds().show }
        t.season = invalid
        itemMenuFor(t, m.d.show)
        itemMenu(t)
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
        favoriteToggle(enumKinds().season, m.d.item.id)
        return true
    end if
    return uiArrow(key)
end function
