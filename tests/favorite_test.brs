sub testFavoriteToggleCallsAndState()
    on = favoriteCall("episode", uid(1), uid(2), true)
    r = apiRequest(on.op, on.params)
    assertEqual([r.method, r.path, r.body], ["PUT", "/api/v2/profiles/" + uid(1) + "/favorites/" + uid(2), ""])
    off = favoriteCall("video", uid(1), uid(2), false)
    r = apiRequest(off.op, off.params)
    assertEqual([r.method, r.path], ["DELETE", "/api/v2/profiles/" + uid(1) + "/favorites/" + uid(2)])
    assertEqual(favoriteButton(true), { text: "Favorite", kind: "p", icon: "star-fill" }, "on, as Shuffle and Repeat show it")
    assertEqual(favoriteButton(false), { text: "Favorite", kind: "s", icon: "star" })
end sub

sub testOnlyTheEightKindsCanBeStarred()
    for each k in ["movie", "show", "season", "episode", "artist", "album", "song", "video"]
        assertTrue(favoriteCall(k, uid(1), uid(2), true) <> invalid, k)
    end for
    for each k in ["channel", "collection", "playlist", "person", "station"]
        assertEqual(favoriteCall(k, uid(1), uid(2), true), invalid, k)
    end for
end sub

function menuLabels(rows as object) as object
    out = []
    for each r in rows
        out.Push(r.label)
    end for
    return out
end function

sub testATitlesMenuIsPlayMarkDismissFavorite()
    rows = libraryItemMenu({ kind: "movie", unwatched: 1, inProgress: true, favorite: false, details: false })
    assertEqual(menuLabels(rows), ["Play", "Mark watched", "Dismiss", "Add to Favorites"])
    assertEqual(rows[1].id, "watched")
    rows = libraryItemMenu({ kind: "episode", unwatched: 0, inProgress: false, favorite: true, details: true })
    assertEqual(menuLabels(rows), ["Play", "Go to details", "Mark unwatched", "Remove from Favorites"], "a tile that plays opens its details from here")
    assertEqual(rows[2].id, "unwatched")
end sub

sub testAShowOrSeasonMarksAllItsEpisodes()
    assertEqual(menuLabels(libraryItemMenu({ kind: "show", unwatched: 6, inProgress: false, favorite: false, details: false })), ["Play", "Mark all watched", "Add to Favorites"])
    assertEqual(menuLabels(libraryItemMenu({ kind: "season", unwatched: 0, inProgress: false, favorite: false, details: false })), ["Play", "Mark all unwatched", "Add to Favorites"])
end sub

sub testAVideosAndAnAlbumsMenus()
    assertEqual(menuLabels(libraryItemMenu({ kind: "video", unwatched: 0, inProgress: true, favorite: false, details: false })), ["Play", "Mark unwatched", "Dismiss", "Add to Favorites"])
    assertEqual(menuLabels(libraryItemMenu({ kind: "album", favorite: true })), ["Play", "Shuffle", "Remove from Favorites"])
end sub
