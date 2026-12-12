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

sub testOnlyTheNineKindsCanBeStarred()
    for each k in ["movie", "show", "season", "episode", "artist", "album", "song", "video", "channel"]
        assertTrue(favoriteCall(k, uid(1), uid(2), true) <> invalid, k)
    end for
    for each k in ["collection", "playlist", "person", "station"]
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

sub testAnEpisodeSeasonOrVideoEndsWithTheForOfItsShowOrChannel()
    for each kind in ["episode", "season", "video"]
        rows = libraryItemMenu({ kind: kind, unwatched: 1, inProgress: false, favorite: false, details: false, audience: "everyone" })
        assertEqual([rows.Peek().id, rows.Peek().verdict, rows[rows.Count() - 2].rule], ["audience", "Everyone", true], kind)
    end for
    assertEqual(menuLabels(libraryItemMenu({ kind: "episode", unwatched: 1, inProgress: false, favorite: false, details: false })), ["Play", "Mark watched", "Add to Favorites"], "a kid's has no For")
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

sub testAnAdultsMovieOrShowMenuEndsWithForAfterARule()
    rows = libraryItemMenu({ kind: "movie", unwatched: 1, inProgress: false, favorite: true, details: false, audience: "kids" })
    assertEqual(menuLabels(rows), ["Play", "Mark watched", "Remove from Favorites", "For"])
    assertEqual([rows[2].rule, rows[3].id, rows[3].verdict, rows[3].more], [true, "audience", "Kids", true], "a rule above For, which names the choice and opens a list")
    assertEqual(menuLabels(libraryItemMenu({ kind: "show", unwatched: 0, inProgress: false, favorite: false, details: false, audience: "adults" })), ["Play", "Mark all unwatched", "Add to Favorites", "For"])
    assertEqual(menuLabels(libraryItemMenu({ kind: "movie", unwatched: 1, inProgress: false, favorite: false, details: false })), ["Play", "Mark watched", "Add to Favorites"], "none for a kid or an episode")
end sub

sub testABareMenuHoldsOnlyFor()
    rows = libraryItemMenu({ kind: "channel", bare: true, favorite: false, audience: "everyone" })
    assertEqual(menuLabels(rows), ["For"])
    assertEqual([rows[0].rule, rows[0].verdict], [invalid, "Everyone"], "no rule with nothing above")
end sub

sub testForsChoicesMarkTheCurrentOne()
    assertEqual(libraryAudienceChoices("everyone"), [{ label: "Adults", audience: "adults", checked: false, disabled: false }, { label: "Everyone", audience: "everyone", checked: true, disabled: false }, { label: "Kids", audience: "kids", checked: false, disabled: false }])
    assertEqual(libraryAudienceRow("adults").verdict, "Adults")
    assertEqual(libraryAudienceRow(invalid), invalid)
end sub

sub testOnlyAnAdultMarksAnAudience()
    profiles = [{ id: "a", kind: "adult" }, { id: "k", kind: "kid" }]
    assertEqual([libraryAdult(profiles, "a"), libraryAdult(profiles, "k"), libraryAdult(profiles, "x")], [true, false, false])
    assertEqual(libraryAudienceFor({ shownAudience: "kids" }, true), "kids")
    assertEqual(libraryAudienceFor({ shownAudience: "kids" }, false), invalid)
    assertEqual(libraryAudienceFor({}, true), invalid)
end sub
