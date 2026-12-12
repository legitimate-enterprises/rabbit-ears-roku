' The options key's menu on a tile, its rows from libraryItemMenu. The
' view calls itemMenuKey first in its onKeyEvent and itemMenu with the
' focused tile's target, { item, kind, unwatched, inProgress, details,
' play, open, favorite, show, channel, artist, audience, bare }: play and open are the
' navigations Play and Go to details make, play invalid for an album, and
' favorite whether it is starred, invalid to ask the server. show is an
' episode's show, or { seasonId } to find it through its season; channel
' and artist are navigations. A view on the page Go to would open sets it
' invalid. audience is the shown audience For names, set for an adult's movie
' or show; bare, for a menu of For alone.
' Whatever the menu changes, the views that show watch state read it again.

sub itemMenu(target as object)
    itemMenuClose()
    m.menuTarget = target
    starrable = favoriteCall(target.kind, m.global.profileId, target.item.id, true) <> invalid
    if not starrable or target.favorite <> invalid
        itemMenuShow(target.favorite)
        return
    end if
    netLoad("favorite", { profileId: m.global.profileId, kind: target.kind, itemId: target.item.id }, "onItemMenuFavorite")
end sub

' A failed answer leaves the star out rather than guess it.
sub onItemMenuFavorite(event as object)
    r = event.getData()
    on = invalid
    if r.ok then on = r.data.on
    itemMenuShow(on)
end sub

sub itemMenuShow(favorite as dynamic)
    t = m.menuTarget
    t.favorite = favorite
    m.menuRows = libraryItemMenu(t)
    options = []
    for each row in m.menuRows
        o = { checked: false, disabled: false }
        o.Append(row)
        options.Push(o)
    end for
    title = t.item.title
    if t.kind <> "video" and t.kind <> "album" and t.kind <> "channel" then title = itemTitle(t.item)
    m.menuNode = m.top.CreateChild("OptionMenu")
    m.menuNode.heading = title
    m.menuNode.options = options
    ' A details page may have risen; the menu stays where the screen shows it.
    m.menuNode.translation = [(1920 - 660) \ 2, 300 - m.top.translation[1]]
    m.menuNode.observeFieldScoped("chosen", "onItemMenuChosen")
    m.menuNode.observeFieldScoped("cancelled", "itemMenuClose")
    m.menuNode.setFocus(true)
end sub

' The options key closes the menu it opened; true while the menu has the key.
function itemMenuKey(key as string) as boolean
    if m.menuNode = invalid then return false
    if key = "options" then itemMenuClose()
    return true
end function

sub itemMenuClose()
    if m.menuNode = invalid then return
    m.top.removeChild(m.menuNode)
    m.menuNode = invalid
    if m.current <> invalid then uiFocus(m.current)
end sub

sub onItemMenuChosen(event as object)
    id = m.menuRows[event.getData()].id
    t = m.menuTarget
    if id = "audience"
        audienceOpen({ node: "menuNode", y: 300, heading: m.menuNode.heading, rows: m.menuRows, chosen: "onItemMenuChosen", cancelled: "itemMenuClose" }, itemMenuHolderId(t), t.audience)
        return
    end if
    itemMenuClose()
    profileId = m.global.profileId
    itemId = t.item.id
    if id = "play" and t.kind = "album"
        netLoad("album", { albumId: itemId, profileId: profileId }, "onItemMenuAlbum")
        m.menuShuffle = false
    else if id = "shuffle"
        netLoad("album", { albumId: itemId, profileId: profileId }, "onItemMenuAlbum")
        m.menuShuffle = true
    else if id = "play"
        m.top.navigate = t.play
    else if id = "details"
        m.top.navigate = t.open
    else if id = "show" and t.show.id <> invalid
        m.top.navigate = { to: "details", item: t.show }
    else if id = "show"
        netCall("getItem", { itemId: t.show.seasonId }, {}, invalid, "onItemMenuSeason")
    else if id = "channel"
        m.top.navigate = t.channel
    else if id = "artist"
        m.top.navigate = t.artist
    else if (id = "watched" or id = "unwatched") and (t.kind = "show" or t.kind = "season")
        netLoad("markAll", { profileId: profileId, itemIds: [itemId], watched: id = "watched" }, "onItemMenuDone")
    else if id = "watched" or id = "unwatched"
        netCall("putWatchState", { profileId: profileId, itemId: itemId }, {}, { watched: id = "watched", positionMs: 0 }, "onItemMenuDone")
    else if id = "dismiss"
        netCall("dismissWatchState", { profileId: profileId, itemId: itemId }, {}, invalid, "onItemMenuDone")
    else if id = "favorite"
        c = favoriteCall(t.kind, profileId, itemId, t.favorite <> true)
        netCall(c.op, c.params, {}, invalid, "onItemMenuDone")
    end if
end sub

' The item For marks: the target's own unless it follows a show's or a
' channel's audience.
function itemMenuHolderId(t as object) as string
    if t.audienceId <> invalid then return t.audienceId
    return t.item.id
end function

' Has t, the menu of an episode, season or video, end with For naming the
' audience of holder, its show or channel, and marking that.
sub itemMenuFor(t as object, holder as object)
    t.audience = libraryAudienceFor(holder, libraryAdult(m.global.me.profiles, m.global.profileId))
    t.audienceId = holder.id
end sub

sub onItemMenuDone(event as object)
    if event.getData().ok then m.global.stateVersion = m.global.stateVersion + 1
end sub

sub onItemMenuSeason(event as object)
    r = event.getData()
    if r.ok and r.data.parentId <> invalid then m.top.navigate = { to: "details", item: { id: r.data.parentId, kind: "show" } }
end sub

' An album plays from its first song, or shuffled from a random one.
sub onItemMenuAlbum(event as object)
    r = event.getData()
    if not r.ok or r.data.songs.Count() = 0 then return
    songs = r.data.songs
    index = 0
    if m.menuShuffle then index = Rnd(songs.Count()) - 1
    m.global.music.command = { op: "play", songs: songs, index: index, from: r.data.album.title, shuffle: m.menuShuffle, playlistId: invalid, more: invalid }
end sub

' A movie, show, season or episode's target, from states keyed by item id
' and progress keyed by show id. A show plays its next episode, and opens
' its details when the server names none; a season always opens them.
' plays is true for a tile that plays when selected.
function itemMenuTitle(item as object, states as object, progress as object, favorite = invalid as dynamic, plays = false as boolean) as object
    toDetails = { to: "details", item: item }
    toPlayer = { to: "player", item: item }
    if item.kind = "show"
        p = progress[item.id.ToStr()]
        toPlayer = toDetails
        if p <> invalid and p.nextEpisodeId <> invalid then toPlayer = { to: "player", item: { id: p.nextEpisodeId } }
    else if item.kind = "season"
        toPlayer = toDetails
    end if
    standing = libraryStanding(item, states, progress)
    ' A show the progress lacks has had nothing played: all of it is unwatched.
    if item.kind = "show" and progress[item.id.ToStr()] = invalid then standing.unwatched = 1
    inProgress = item.kind <> "show" and item.kind <> "season" and standing.inProgress
    toShow = invalid
    if item.kind = "episode" and item.parentId <> invalid then toShow = { seasonId: item.parentId }
    audience = invalid
    if item.kind = "movie" or item.kind = "show" then audience = libraryAudienceFor(item, libraryAdult(m.global.me.profiles, m.global.profileId))
    return { item: item, kind: item.kind, unwatched: standing.unwatched, inProgress: inProgress, details: plays, play: toPlayer, open: toDetails, favorite: favorite, show: toShow, audience: audience }
end function

' A YouTube video's target; it carries its own watch state.
function itemMenuVideo(v as object, favorite = invalid as dynamic) as object
    unwatched = 1
    if v.watched then unwatched = 0
    channel = { to: "details", view: "ChannelView", channel: { id: v.channelId, title: v.channelTitle } }
    return { item: v, kind: "video", unwatched: unwatched, inProgress: v.positionMs > 0, details: false, play: { to: "player", item: v }, open: { to: "details", view: "VideoView", video: v }, favorite: favorite, channel: channel }
end function

function itemMenuAlbum(album as object, favorite = invalid as dynamic) as object
    artist = { to: "details", view: "ArtistView", artist: { id: album.artistId, name: album.artistName } }
    return { item: album, kind: "album", details: false, favorite: favorite, artist: artist }
end function

' A season's target on its show's page, from its episodes: Play resumes
' or starts the episode to watch next, else the first.
function itemMenuSeason(season as object, episodes as object, states as object) as object
    t = itemMenuTitle(season, states, {})
    ids = []
    for each e in episodes
        ids.Push(e.id)
    end for
    t.unwatched = libraryUnwatched(ids, states)
    i = libraryNextEpisode(episodes, states)
    if i < 0 then i = 0
    if episodes.Count() > 0 then t.play = { to: "player", item: episodes[i] }
    return t
end function
