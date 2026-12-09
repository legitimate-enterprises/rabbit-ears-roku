sub testFavoriteToggleCallsAndState()
    on = favoriteCall("episode", uid(1), uid(2), true)
    r = apiRequest(on.op, on.params)
    assertEqual([r.method, r.path, r.body], ["PUT", "/api/v2/profiles/" + uid(1) + "/favorites/" + uid(2), ""])
    assertEqual(on.params.kind, "episode", "kept for the queue's local view, which no path names")
    off = favoriteCall("video", uid(1), uid(2), false)
    r = apiRequest(off.op, off.params)
    assertEqual([r.method, r.path], ["DELETE", "/api/v2/profiles/" + uid(1) + "/favorites/" + uid(2)])
    assertEqual(favoriteButton(true), { text: "", kind: "p", icon: "star-fill" }, "on, as Shuffle and Repeat show it, a star with no word")
    assertEqual(favoriteButton(false), { text: "", kind: "s", icon: "star" })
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

sub testAnEpisodeTileGoesToItsShowAfterDetails()
    show = { to: "details", item: { id: uid(3), kind: "show" } }
    rows = libraryItemMenu({ kind: "episode", unwatched: 1, inProgress: true, favorite: false, details: true, show: show })
    assertEqual(menuLabels(rows), ["Play", "Go to details", "Go to show", "Mark watched", "Dismiss", "Add to Favorites"])
    assertEqual(rows[2].id, "show")
    assertEqual(menuLabels(libraryItemMenu({ kind: "episode", unwatched: 0, inProgress: false, favorite: false, details: false })), ["Play", "Mark unwatched", "Add to Favorites"], "an episode row on its show's page")
end sub

sub testAVideoGoesToItsChannelBeforeTheStar()
    rows = libraryItemMenu({ kind: "video", unwatched: 1, inProgress: true, favorite: true, details: false, channel: { to: "details" } })
    assertEqual(menuLabels(rows), ["Play", "Mark watched", "Dismiss", "Go to channel", "Remove from Favorites"])
    assertEqual(rows[3].id, "channel")
    assertEqual(menuLabels(libraryItemMenu({ kind: "video", unwatched: 1, inProgress: false, favorite: invalid, details: false, channel: { to: "details" } })), ["Play", "Mark watched", "Go to channel"], "the star unknown")
end sub

sub testAnAlbumGoesToItsArtistAfterShuffle()
    rows = libraryItemMenu({ kind: "album", favorite: false, artist: { to: "details" } })
    assertEqual(menuLabels(rows), ["Play", "Shuffle", "Go to artist", "Add to Favorites"])
    assertEqual(rows[2].id, "artist")
end sub
