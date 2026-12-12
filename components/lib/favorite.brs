' The call that stars or unstars itemId for profileId, as { op, params };
' invalid for a kind that is no FavoriteKind. params keeps
' kind, which no path names, for the queue's local view.
function favoriteCall(kind as string, profileId as string, itemId as string, on as boolean) as dynamic
    if not { movie: true, show: true, season: true, episode: true, artist: true, album: true, song: true, video: true, channel: true }.DoesExist(kind) then return invalid
    op = "deleteFavorite"
    if on then op = "putFavorite"
    return { op: op, params: { profileId: profileId, itemId: itemId, kind: kind } }
end function

' The Favorite toggle as a details button draws it: a star with no word,
' filled and lit while on as Shuffle and Repeat are.
function favoriteButton(on as boolean) as object
    if on then return { text: "", kind: "p", icon: "star-fill" }
    return { text: "", kind: "s", icon: "star" }
end function

' A tile's options-key menu as { id, label } rows.
' t is { kind, unwatched, inProgress, favorite, details }: unwatched
' counts what Mark would mark, inProgress whether the item has its own
' resume position, favorite whether it is starred, and details whether the
' tile plays when selected, so the menu opens its details. show, channel
' and artist, set where the tile is not already on that page, add Go to
' show to an episode, Go to channel to a video and Go to artist to an
' album, which otherwise has only Play, Shuffle and its star. audience, the
' shown audience of an adult's movie or show, ends the menu with For after a
' rule; bare is a menu of For alone.
function libraryItemMenu(t as object) as object
    rows = []
    if t.bare <> true then rows = libraryTitleMenu(t)
    row = libraryAudienceRow(t.audience)
    if row <> invalid
        if rows.Count() > 0 then rows.Peek().rule = true
        rows.Push(row)
    end if
    return rows
end function

function libraryTitleMenu(t as object) as object
    rows = [{ id: "play", label: "Play" }]
    if t.kind = "album"
        rows.Push({ id: "shuffle", label: "Shuffle" })
        if t.artist <> invalid then rows.Push({ id: "artist", label: "Go to artist" })
    else
        if t.details = true then rows.Push({ id: "details", label: "Go to details" })
        if t.show <> invalid then rows.Push({ id: "show", label: "Go to show" })
        ' A show or season marks every episode under it.
        all = ""
        if t.kind = "show" or t.kind = "season" then all = "all "
        if t.unwatched > 0
            rows.Push({ id: "watched", label: "Mark " + all + "watched" })
        else
            rows.Push({ id: "unwatched", label: "Mark " + all + "unwatched" })
        end if
        if t.inProgress then rows.Push({ id: "dismiss", label: "Dismiss" })
        if t.channel <> invalid then rows.Push({ id: "channel", label: "Go to channel" })
    end if
    if t.favorite = true then rows.Push({ id: "favorite", label: "Remove from Favorites" })
    if t.favorite = false then rows.Push({ id: "favorite", label: "Add to Favorites" })
    return rows
end function

