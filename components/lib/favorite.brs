' Starring an item: the call that toggles it and the button that shows it.

' The call that makes itemId, an item of kind, a favorite of profileId or
' no longer one, as { op, params }; invalid for a kind that is no
' FavoriteKind, as a channel. Neither sends at: the call goes now.
function favoriteCall(kind as string, profileId as string, itemId as string, on as boolean) as dynamic
    if not { movie: true, show: true, season: true, episode: true, artist: true, album: true, song: true, video: true }.DoesExist(kind) then return invalid
    op = "deleteFavorite"
    if on then op = "putFavorite"
    return { op: op, params: { profileId: profileId, itemId: itemId } }
end function

' The Favorite toggle as a details button draws it, lit while on as
' Shuffle and Repeat are.
function favoriteButton(on as boolean) as object
    if on then return { text: "Favorite", kind: "p", icon: "star-fill" }
    return { text: "Favorite", kind: "s", icon: "star" }
end function

' A tile's options-key menu, as Apple TV's long press, as { id, label }
' rows. t is { kind, unwatched, inProgress, favorite, details }: unwatched
' counts what Mark would mark, inProgress whether the item has its own
' resume position, favorite whether it is starred, and details whether the
' tile plays when selected, so the menu opens its details. An album has
' only Play, Shuffle and its star.
function libraryItemMenu(t as object) as object
    rows = [{ id: "play", label: "Play" }]
    if t.kind = "album"
        rows.Push({ id: "shuffle", label: "Shuffle" })
    else
        if t.details = true then rows.Push({ id: "details", label: "Go to details" })
        ' A show or season marks every episode under it.
        all = ""
        if t.kind = "show" or t.kind = "season" then all = "all "
        if t.unwatched > 0
            rows.Push({ id: "watched", label: "Mark " + all + "watched" })
        else
            rows.Push({ id: "unwatched", label: "Mark " + all + "unwatched" })
        end if
        if t.inProgress then rows.Push({ id: "dismiss", label: "Dismiss" })
    end if
    if t.favorite = true then rows.Push({ id: "favorite", label: "Remove from Favorites" })
    if t.favorite = false then rows.Push({ id: "favorite", label: "Add to Favorites" })
    return rows
end function

