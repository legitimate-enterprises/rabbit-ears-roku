function episodes() as object
    return [{ id: 1 }, { id: 2 }, { id: 3 }, { id: 4 }]
end function

sub testNextEpisodeResumesTheOneInProgress()
    states = { "2": { watched: true, positionMs: 0, lastPlayedAt: "2025-02-01T00:00:00Z" }, "3": { watched: false, positionMs: 5000, lastPlayedAt: "2025-02-02T00:00:00Z" } }
    assertEqual(libraryNextEpisode(episodes(), states), 2)
end sub

sub testNextEpisodeAfterTheLatestWatched()
    states = { "1": { watched: true, positionMs: 0, lastPlayedAt: "2025-02-03T00:00:00Z" }, "3": { watched: true, positionMs: 0, lastPlayedAt: "2025-02-01T00:00:00Z" } }
    assertEqual(libraryNextEpisode(episodes(), states), 1)
end sub

sub testNextEpisodeStartsAtTheTop()
    assertEqual(libraryNextEpisode(episodes(), {}), 0)
    all = {}
    for each e in episodes()
        all[e.id.ToStr()] = { watched: true, positionMs: 0, lastPlayedAt: "2025-02-01T00:00:00Z" }
    end for
    assertEqual(libraryNextEpisode(episodes(), all), 0, "all watched starts again at the first")
    assertEqual(libraryNextEpisode([], {}), -1, "no episodes")
end sub

sub testNextEpisodeResumesAnyInProgressBeforeMovingOn()
    states = { "2": { watched: false, positionMs: 9000, lastPlayedAt: "2025-02-01T00:00:00Z" }, "3": { watched: true, positionMs: 0, lastPlayedAt: "2025-02-05T00:00:00Z" } }
    assertEqual(libraryNextEpisode(episodes(), states), 1, "an older episode in progress beats a newer one watched")
end sub

sub testNextEpisodeFallsBackToTheFirstUnwatched()
    states = { "1": { watched: false, positionMs: 0 }, "4": { watched: true, positionMs: 0, lastPlayedAt: "2025-02-05T00:00:00Z" } }
    assertEqual(libraryNextEpisode(episodes(), states), 0, "none unwatched after the latest watched")
end sub

sub testNextEpisodeLeavesOutSpecials()
    eps = [{ id: 1, seasonNumber: 0 }, { id: 2, seasonNumber: 1 }, { id: 3, seasonNumber: 1 }]
    assertEqual(libraryNextEpisode(eps, {}), 1, "the first regular episode")
    started = { "1": { watched: false, positionMs: 9000, lastPlayedAt: "2025-02-05T00:00:00Z" } }
    assertEqual(libraryNextEpisode(eps, started), 1, "a special in progress is not resumed")
    specials = [{ id: 1, seasonNumber: 0 }, { id: 5, seasonNumber: 0 }]
    assertEqual(libraryNextEpisode(specials, { "1": { watched: true, positionMs: 0, lastPlayedAt: "2025-02-05T00:00:00Z" } }), 1, "specials alone are a season of their own")
end sub

sub testEpisodeAfterIsTheNextInItsSeason()
    season = [{ id: uid(1) }, { id: uid(2) }, { id: uid(3) }, { id: uid(4) }]
    assertEqual(libraryEpisodeAfter(season, uid(2)).id, uid(3), "mid-season")
    assertEqual(libraryEpisodeAfter(season, uid(4)), invalid, "season finale")
end sub

sub testNextSeasonSkipsSpecials()
    seasons = [{ id: 31, seasonNumber: 1 }, { id: 30, seasonNumber: 0 }, { id: 32, seasonNumber: 2 }]
    assertEqual(libraryNextSeason(seasons, 1).id, 32, "after a season finale")
    assertEqual(libraryNextSeason(seasons, 2), invalid, "after the series finale")
    assertEqual(libraryNextSeason(seasons, 0).id, 31, "after the specials, never the specials")
end sub

sub testHomeHeroIsTheLatestInProgress()
    states = [{ itemId: 9, watched: false, positionMs: 60000, lastPlayedAt: "2025-03-03T00:00:00Z" }, { itemId: 8, watched: true, positionMs: 0, lastPlayedAt: "2025-03-02T00:00:00Z" }, { itemId: 7, watched: false, positionMs: 1000, lastPlayedAt: "2025-03-01T00:00:00Z" }]
    items = { "9": { id: 9, kind: "episode" }, "7": { id: 7, kind: "movie" } }
    h = libraryHome(states, items, [], {})
    assertEqual(h.hero.item.id, 9)
    assertEqual(h.hero.state.positionMs, 60000)
    assertEqual(h.nextUp.Count(), 0, "an item in progress is Also in progress, not Next up")
    assertEqual(h.also.Count(), 1)
    assertEqual(h.also[0].item.id, 7)
end sub

sub testHomeHasNoHeroWithNothingInProgress()
    states = [{ itemId: 8, watched: true, positionMs: 0, lastPlayedAt: "2025-03-02T00:00:00Z" }]
    h = libraryHome(states, { "8": { id: 8, kind: "movie" } }, [{ id: 1, parsedTitle: "a", addedAt: "2025-01-01T00:00:00Z" }], {})
    assertEqual(h.hero, invalid)
    assertEqual(h.also.Count(), 0)
    assertEqual(h.recent.Count(), 1, "Recently added stays a row")
end sub

sub testAWatchedItemWithAPositionIsInProgress()
    assertTrue(libraryInProgress({ watched: true, positionMs: 5000 }), "played again partway")
    assertTrue(not libraryInProgress({ watched: true, positionMs: 0 }))
    states = [{ itemId: 9, watched: true, positionMs: 60000, lastPlayedAt: "2025-03-03T00:00:00Z" }]
    h = libraryHome(states, { "9": { id: 9, kind: "movie" } }, [], {})
    assertEqual(h.hero.item.id, 9)
end sub

sub testHomeMergesVideosInProgressByWhenPlayed()
    states = [{ itemId: 9, watched: false, positionMs: 1000, lastPlayedAt: "2025-03-02T00:00:00Z" }, { itemId: 50, watched: false, positionMs: 1000, lastPlayedAt: "2025-03-03T00:00:00Z" }]
    videos = [{ id: 50, title: "v", positionMs: 1000, lastPlayedAt: "2025-03-03T00:00:00Z" }, { id: 51, title: "w", positionMs: 2000, watched: true, lastPlayedAt: "2025-03-01T00:00:00Z" }]
    q = libraryHomeQueue(states, {}, videos)
    assertEqual([q[0].itemId, q[1].itemId, q[2].itemId], [50, 9, 51], "a video's own state is not a second entry")
    items = { "9": { id: 9, kind: "movie" }, "50": videos[0], "51": videos[1] }
    h = libraryHome(states, items, [], {}, videos)
    assertEqual([h.hero.item.id, h.also[0].item.id, h.also[1].item.id], [50, 9, 51])
    assertEqual([h.hero.video, h.also[0].video, h.also[1].video], [true, false, true])
end sub

sub testHomeRecentlyAddedNewestFirst()
    titles = [{ id: 1, parsedTitle: "a", addedAt: "2025-01-01T00:00:00Z" }, { id: 2, parsedTitle: "b", addedAt: "2025-03-01T00:00:00Z" }, { id: 3, parsedTitle: "c", addedAt: "2025-02-01T00:00:00Z" }]
    h = libraryHome([], {}, titles, {})
    assertEqual(h.hero, invalid)
    assertEqual([h.recent[0].id, h.recent[1].id, h.recent[2].id], [2, 3, 1])
end sub

sub testHomeIsEmptyOnlyWithNothingToShow()
    none = { hero: invalid, onNow: [], also: [], nextUp: [], occasions: [], recent: [], videos: [] }
    assertEqual(libraryHomeEmpty(none), true)
    for each k in ["onNow", "also", "nextUp", "occasions", "recent", "videos"]
        h = {}
        h.Append(none)
        h[k] = [{ id: 1 }]
        assertEqual(libraryHomeEmpty(h), false, k)
    end for
    h = {}
    h.Append(none)
    h.hero = { item: { id: 1 } }
    assertEqual(libraryHomeEmpty(h), false, "a hero")
end sub

sub testNextUpHoldsAShowsNextEpisodeByWhenItWasPlayed()
    states = [{ itemId: 2, watched: true, positionMs: 0, lastPlayedAt: "2025-03-02T00:00:00Z" }, { itemId: 7, watched: false, positionMs: 5000, lastPlayedAt: "2025-03-01T00:00:00Z" }, { itemId: 9, watched: false, positionMs: 5000, lastPlayedAt: "2025-02-01T00:00:00Z" }]
    progress = { "100": { showId: 100, nextEpisodeId: 3, lastPlayedAt: "2025-03-02T00:00:00Z" } }
    q = libraryHomeQueue(states, progress)
    assertEqual([q[0].itemId, q[1].itemId, q[2].itemId], [3, 7, 9])
    assertEqual(q[0].showId, 100)
    assertEqual(q[0].state, invalid, "never played")
    items = { "3": { id: 3, kind: "episode" }, "7": { id: 7, kind: "movie" }, "9": { id: 9, kind: "movie" } }
    h = libraryHome(states, items, [], progress)
    assertEqual(h.hero.item.id, 7)
    assertEqual([h.nextUp[0].item.id, h.also[0].item.id], [3, 9])
    assertEqual(h.nextUp[0].showId, 100)
end sub

sub testNextUpSkipsAShowAtAnEpisodeInProgressOrFinished()
    states = [{ itemId: 2, watched: false, positionMs: 900, lastPlayedAt: "2025-03-03T00:00:00Z" }, { itemId: 21, watched: true, positionMs: 0, lastPlayedAt: "2025-03-02T00:00:00Z" }]
    progress = { "100": { showId: 100, nextEpisodeId: 2, lastPlayedAt: "2025-03-03T00:00:00Z" }, "200": { showId: 200, lastPlayedAt: "2025-03-02T00:00:00Z" }, "300": { showId: 300, nextEpisodeId: 31 } }
    q = libraryHomeQueue(states, progress)
    assertEqual(q.Count(), 1, "show 100 resumes in the hero, 200 is done, 300 never played")
    assertEqual(q[0].itemId, 2)
    assertEqual(q[0].showId, 100, "an episode in progress takes its show from the show it is next in")
end sub

sub testNextUpHoldsADozen()
    states = []
    items = {}
    for id = 1 to 14
        states.Push({ itemId: id, watched: false, positionMs: 1000, lastPlayedAt: "2025-03-01T00:00:00Z" })
        items[id.ToStr()] = { id: id, kind: "movie" }
    end for
    h = libraryHome(states, items, [], {})
    assertEqual(h.hero.item.id, 1)
    assertEqual(h.also.Count(), 12)
end sub

sub testSortByTitle()
    list = librarySort([{ parsedTitle: "b" }, { parsedTitle: "A", metadata: { title: "c" } }, { parsedTitle: "a" }], "title")
    assertEqual([itemTitle(list[0]), itemTitle(list[1]), itemTitle(list[2])], ["a", "b", "c"])
end sub

sub testSortByTitleFilesByTheServersSortTitle()
    items = [{ id: 1, parsedTitle: "The Matrix", sortTitle: "Matrix" }, { id: 2, parsedTitle: "A Quiet Place", sortTitle: "quiet Place" }, { id: 3, parsedTitle: "Die Hard", sortTitle: "Die Hard" }, { id: 4, parsedTitle: "2001", sortTitle: "2001" }, { id: 5, parsedTitle: "Brazil" }]
    assertEqual(ids(librarySort(items, "title")), [4, 5, 3, 1, 2], "digits first, then D, M, Q ignoring case; no sortTitle sorts by the title")
end sub

sub testSortByYearNewestFirst()
    list = librarySort([{ id: 1, parsedTitle: "a", parsedYear: 1995 }, { id: 2, parsedTitle: "b" }, { id: 3, parsedTitle: "c", parsedYear: 2024 }], "year")
    assertEqual(ids(list), [3, 1, 2])
end sub

sub testSortByLastWatchedReadsAShowsProgress()
    states = { "1": { watched: true, positionMs: 0, lastPlayedAt: "2025-01-01T00:00:00Z" } }
    progress = { "2": { showId: 2, seasons: 1, episodes: 2, unwatched: 1, inProgress: false, lastPlayedAt: "2025-03-01T00:00:00Z" } }
    items = [{ id: 1, kind: "movie", parsedTitle: "a" }, { id: 3, kind: "movie", parsedTitle: "c" }, { id: 2, kind: "show", parsedTitle: "b" }]
    assertEqual(ids(librarySort(items, "watched", states, progress)), [2, 1, 3])
end sub

sub testStoredSortIsOneOfTheGridsOrRecentlyAdded()
    assertEqual(librarySorts(), ["added", "title", "year", "watched"])
    assertEqual(libraryStoredSort("year"), "year")
    assertEqual(libraryStoredSort(""), "added", "none stored yet")
    assertEqual(libraryStoredSort("rating"), "added", "a sort the grid no longer offers")
end sub

function ids(items as object) as object
    out = []
    for each i in items
        out.Push(i.id)
    end for
    return out
end function

sub testEachProfileKeepsItsOwnSortOfEachList()
    assertEqual(librarySortKey("movie", uid(1), "library"), "sort." + uid(1) + ".movie.library")
    assertTrue(librarySortKey("movie", uid(1), "library") <> librarySortKey("movie", uid(2), "library"), "another profile")
    assertTrue(librarySortKey("music", uid(1), "albums") <> librarySortKey("music", uid(1), "songs"), "another list")
    assertTrue(librarySortKey("movie", uid(1), "library") <> librarySortKey("show", uid(1), "library"), "another screen")
end sub

sub testUnwatchedCountsEpisodesWithoutAWatchedState()
    states = { "11": { watched: true, positionMs: 0 }, "12": { watched: false, positionMs: 900 } }
    assertEqual(libraryUnwatched([11, 12, 13], states), 2)
    assertEqual(libraryUnwatched([], states), 0)
end sub

sub testFilterMoviesByTheirOwnState()
    states = { "1": { watched: true, positionMs: 0 }, "2": { watched: false, positionMs: 5000 } }
    movies = [{ id: 1, kind: "movie" }, { id: 2, kind: "movie" }, { id: 3, kind: "movie" }]
    assertEqual(ids(libraryFilter(movies, {}, states, {})), [1, 2, 3], "no filter")
    assertEqual(ids(libraryFilter(movies, { unwatched: true }, states, {})), [2, 3])
    assertEqual(ids(libraryFilter(movies, { progress: true }, states, {})), [2])
end sub

sub testFilterShowsByTheirProgress()
    progress = { "1": { showId: 1, seasons: 1, episodes: 2, unwatched: 1, inProgress: true }, "2": { showId: 2, seasons: 1, episodes: 1, unwatched: 0, inProgress: false } }
    shows = [{ id: 1, kind: "show" }, { id: 2, kind: "show" }, { id: 3, kind: "show" }]
    assertEqual(ids(libraryFilter(shows, { unwatched: true }, {}, progress)), [1], "a show without progress counts for nothing")
    assertEqual(ids(libraryFilter(shows, { progress: true }, {}, progress)), [1])
end sub

sub testStandingOfAMovieAndAShow()
    states = { "1": { watched: false, positionMs: 900, lastPlayedAt: "2025-01-01T00:00:00Z" } }
    progress = { "2": { showId: 2, seasons: 3, episodes: 24, unwatched: 5, inProgress: false, lastPlayedAt: "2025-02-01T00:00:00Z" } }
    m1 = libraryStanding({ id: 1, kind: "movie" }, states, progress)
    assertEqual([m1.unwatched, m1.inProgress, m1.lastPlayedAt], [1, true, "2025-01-01T00:00:00Z"])
    m3 = libraryStanding({ id: 3, kind: "movie" }, states, progress)
    assertEqual([m3.unwatched, m3.inProgress, m3.lastPlayedAt], [1, false, ""])
    s2 = libraryStanding({ id: 2, kind: "show" }, states, progress)
    assertEqual([s2.unwatched, s2.inProgress, s2.lastPlayedAt], [5, false, "2025-02-01T00:00:00Z"])
    s4 = libraryStanding({ id: 4, kind: "show" }, states, progress)
    assertEqual([s4.unwatched, s4.inProgress, s4.lastPlayedAt], [0, false, ""])
end sub

sub testFilterKidsByTheServersKidsContent()
    items = [{ id: 1, kind: "movie", kidsContent: true, metadata: { contentRating: "PG" } }, { id: 2, kind: "movie", kidsContent: false, metadata: { contentRating: "G" } }, { id: 3, kind: "movie" }, { id: 4, kind: "show", kidsContent: true, metadata: { contentRating: "TV-14" } }, { id: 5, kind: "show", kidsContent: false, metadata: { contentRating: "TV-Y" } }]
    assertEqual(ids(libraryFilter(items, { kids: true }, {}, {})), [1, 4], "an override or a rating, as the server decided")
end sub

sub testFiltersCombineSoEachOneOnMustHold()
    states = { "1": { watched: true, positionMs: 0 }, "2": { watched: false, positionMs: 5000 } }
    items = [{ id: 1, kind: "movie", kidsContent: true }, { id: 2, kind: "movie", kidsContent: true }, { id: 3, kind: "movie", kidsContent: false }, { id: 4, kind: "movie", kidsContent: true }]
    favorites = { "2": true, "3": true, "4": true }
    assertEqual(ids(libraryFilter(items, { unwatched: true, kids: true }, states, {}, favorites)), [2, 4])
    assertEqual(ids(libraryFilter(items, { unwatched: true, kids: true, favorites: true }, states, {}, favorites)), [2, 4])
    assertEqual(ids(libraryFilter(items, { unwatched: true, favorites: true }, states, {}, favorites)), [2, 3, 4])
    assertEqual(ids(libraryFilter(items, { progress: true, favorites: true, kids: true }, states, {}, favorites)), [2])
    assertEqual(ids(libraryFilter(items, { progress: true, favorites: true }, states, {}, { "1": true })), [], "the one in progress is not a favorite")
end sub

sub testKidsChipAsksTheServerOnlyWhileKidsContentIsHidden()
    assertEqual(libraryKidsOnly({ kids: true }, true), true, "hide on, filter on")
    assertEqual(libraryKidsOnly({ kids: true, unwatched: true }, true), true, "with another filter")
    assertEqual(libraryKidsOnly({ kids: true }, false), false, "hide off filters the loaded list")
    assertEqual(libraryKidsOnly({}, true), false, "hide on without the filter")
    assertEqual(libraryKidsOnly({ unwatched: true }, true), false)
end sub

sub testAProfileHidesKidsContentOnlyWhenItsOwnFlagIsOn()
    profiles = [{ id: uid(1), kind: "adult", hideKidsContent: true }, { id: uid(2), kind: "adult" }, { id: uid(3), kind: "kid" }]
    assertEqual(libraryHides(profiles, uid(1)), true)
    assertEqual(libraryHides(profiles, uid(2)), false, "no flag")
    assertEqual(libraryHides(profiles, uid(3)), false, "a kid")
    assertEqual(libraryHides(profiles, uid(9)), false, "unknown")
end sub

sub testEveryTabShowsUntilTheServerHasAnswered()
    assertEqual(libraryTabs(invalid), ["Home", "TV", "Movies", "Music", "YouTube", "Favorites", "Search"])
end sub

sub testTabsFollowTheKindsOfLibraryTheServerHas()
    assertEqual(libraryTabs(["music", "movies", "movies"]), ["Home", "Movies", "Music", "Favorites", "Search"])
    assertEqual(libraryTabs([]), ["Home", "Favorites", "Search"], "no library")
end sub

sub testMusicBarHasPlaylistsForAKid()
    assertEqual(ids(libraryBar("music", false, "songs").views), ["albums", "artists", "songs", "playlists", "stations"], "a kid's shared playlists")
end sub

sub testSearchSectionsHoldTheNonEmptyLists()
    r = { movies: [{ id: 1 }], shows: [], episodes: [{ id: 2 }], people: [{ id: 5 }], artists: [{ id: 6 }], albums: [{ id: 7 }], songs: [{ id: 3 }], channels: [{ id: 8 }], videos: [{ id: 4 }] }
    s = searchSections(r)
    titles = []
    for each x in s
        titles.Push(x.title)
    end for
    assertEqual(titles, ["Movies", "TV", "Songs", "Albums", "Artists", "Videos", "Channels", "People"])
    assertEqual(s[7].kind, "people")
    assertEqual(s[1].items.Count(), 1)
    assertEqual(searchSections({ movies: [], shows: [], episodes: [], people: [], artists: [], albums: [], songs: [], channels: [], videos: [] }).Count(), 0)
end sub

sub testSearchSectionsJoinEpisodesThenShows()
    r = { movies: [], shows: [{ id: 1 }], episodes: [{ id: 2 }, { id: 3 }], people: [], artists: [], albums: [], songs: [], channels: [], videos: [] }
    s = searchSections(r)
    assertEqual(s.Count(), 1)
    assertEqual([s[0].items[0].id, s[0].items[2].id], [2, 1])
end sub

function texts(items as object) as object
    out = []
    for each i in items
        out.Push(i.text)
    end for
    return out
end function

sub testTheLibraryFiltersAndCollectionsPlaylistsAndStationsDoNot()
    movies = libraryBar("movie", true, "library")
    assertEqual(texts(movies.views), ["Movies", "Collections", "Playlists", "Stations"])
    assertEqual(ids(movies.views), ["library", "collections", "playlists", "stations"])
    assertEqual([movies.view, texts(movies.filters), movies.pick], ["library", ["Unwatched", "In progress", "Favorites", "Kids"], "genre"])
    assertEqual(ids(movies.filters), ["unwatched", "progress", "favorites", "kids"])
    kid = libraryBar("movie", false, "library")
    assertEqual([texts(kid.views), ids(kid.filters), kid.pick], [["Movies", "Collections", "Playlists", "Stations"], ["unwatched", "progress", "favorites"], "genre"], "shared playlists but no Kids for a kid")
    shows = libraryBar("show", true, "stations")
    assertEqual([texts(shows.views), shows.view, shows.filters, shows.pick], [["Shows", "Playlists", "Stations"], "stations", [], ""], "the order is the content")
    for each view in ["collections", "playlists"]
        bar = libraryBar("movie", true, view)
        assertEqual([bar.filters, bar.pick], [[], ""], view)
    end for
end sub

sub testMusicAndYouTubeListsHaveTheirOwnFilters()
    music = libraryBar("music", true, "songs")
    assertEqual([texts(music.views), music.view, texts(music.filters), music.pick], [["Albums", "Artists", "Songs", "Playlists", "Stations"], "songs", ["Favorites"], "genre"])
    assertEqual(ids(music.views), ["albums", "artists", "songs", "playlists", "stations"])
    for each view in ["albums", "artists"]
        bar = libraryBar("music", true, view)
        assertEqual([ids(bar.filters), bar.pick], [["favorites"], "genre"], view)
    end for
    for each view in ["playlists", "stations"]
        bar = libraryBar("music", true, view)
        assertEqual([bar.filters, bar.pick], [[], ""], view)
    end for
    videos = libraryBar("youtube", true, "videos")
    assertEqual([ids(videos.views), texts(videos.views)], [["videos", "channels"], ["Videos", "Channels"]])
    assertEqual([texts(videos.filters), videos.pick], [["Unwatched", "In progress", "Favorites"], "channel"])
    channels = libraryBar("youtube", false, "channels")
    assertEqual([ids(channels.filters), channels.pick], [["unwatched"], ""], "a channel cannot be favorited")
end sub

sub testFilterLabelSaysWhatIsOn()
    filters = libraryBar("movie", true, "library").filters
    assertEqual(libraryFilterText(filters, {}, invalid), "None")
    assertEqual(libraryFilterText(filters, { unwatched: true }, "Comedy"), "Unwatched · Comedy")
    assertEqual(libraryFilterText(filters, { kids: true, unwatched: true }, invalid), "Unwatched · Kids", "the menu's order")
    assertEqual(libraryFilterText(filters, {}, "Drama"), "Drama")
end sub

function cuts() as object
    return [
        { id: 31, name: "Standard", isDefault: true, runtimeMs: 7920000, copies: [{ mediaFileId: 301, quality: "1080p" }] }
        { id: 32, name: "Extended", isDefault: false, runtimeMs: 13680000, copies: [{ mediaFileId: 302, quality: "4K" }, { mediaFileId: 303, quality: "1080p" }] }
    ]
end function

sub testPreselectedEditionHoldsTheSavedPositionElseTheDefault()
    assertEqual(libraryPreselectedEdition(cuts(), { watched: false, positionMs: 60000, editionId: 32 }).id, 32, "the position's edition")
    assertEqual(libraryPreselectedEdition(cuts(), invalid).id, 31, "never played")
    assertEqual(libraryPreselectedEdition(cuts(), { watched: true, positionMs: 0, editionId: 32 }).id, 31, "watched holds no position")
    assertEqual(libraryPreselectedEdition(cuts(), { watched: false, positionMs: 60000 }).id, 31, "a position without an edition is the default's")
    assertEqual(libraryPreselectedEdition(cuts(), { watched: false, positionMs: 60000, editionId: 99 }).id, 31, "an edition gone from the title")
    assertEqual(libraryPreselectedEdition(invalid, invalid), invalid, "no editions")
end sub

sub testResumeIsOfferedOnlyOnTheEditionHoldingThePosition()
    standard = cuts()[0]
    extended = cuts()[1]
    onExtended = { watched: false, positionMs: 60000, editionId: 32 }
    assertTrue(libraryResumes(onExtended, extended), "its own edition")
    assertTrue(not libraryResumes(onExtended, standard), "another edition starts from the beginning")
    assertTrue(libraryResumes({ watched: false, positionMs: 60000 }, standard), "no edition named is the default's")
    assertTrue(not libraryResumes({ watched: false, positionMs: 60000 }, extended))
    assertTrue(libraryResumes(onExtended, invalid), "one edition: as before")
    assertTrue(not libraryResumes({ watched: true, positionMs: 0, editionId: 32 }, extended), "nothing to resume")
    assertTrue(not libraryResumes(invalid, extended))
end sub

sub testEditionLabelReadsNameRuntimeAndCopies()
    assertEqual(libraryEditionLabel(cuts()[1]), "Extended · 3h 48m · 4K, 1080p")
    assertEqual(libraryEditionLabel(cuts()[0]), "Standard · 2h 12m · 1080p")
    assertEqual(libraryEditionLabel({ name: "Director's Cut", copies: [{ mediaFileId: 1 }, { mediaFileId: 2, quality: "1080p" }, { mediaFileId: 3, quality: "1080p" }] }), "Director's Cut · 1080p", "no runtime, a copy without video, a quality named once")
    assertEqual(libraryEditionLabel({ name: "Theatrical", copies: [] }), "Theatrical")
end sub

sub testEditionFileIsItsFirstCopyElseTheItemsFirst()
    files = [{ id: 301 }, { id: 303 }, { id: 302 }]
    assertEqual(libraryEditionFile(files, cuts()[1]).id, 302, "the tallest copy of the chosen cut")
    assertEqual(libraryEditionFile(files, invalid).id, 301, "no edition chosen: as before")
    assertEqual(libraryEditionFile(files, { id: 33, copies: [] }).id, 301, "a cut without files")
    assertEqual(libraryEditionFile([], cuts()[0]), invalid)
end sub

sub testThePlayersFileIsTheOneTheStreamNames()
    files = [{ id: 301 }, { id: 303 }, { id: 302 }]
    assertEqual(libraryEditionFile(files, cuts()[1], 303).id, 303, "the copy the server plays, not the cut's first")
    assertEqual(libraryEditionFile(files, invalid, 303).id, 303, "the default cut's copy, not the item's first file")
    assertEqual(libraryEditionFile(files, cuts()[1], invalid).id, 302, "a stream that names no file")
    assertEqual(libraryEditionFile(files, cuts()[1], 999).id, 302, "a file the listing lacks")
end sub

sub testProgressLineOfAVideoWithoutADuration()
    video = { video: true, item: { title: "V", channelTitle: "Chan" }, state: { positionMs: 540000 } }
    assertEqual(libraryProgressLine(video), "Chan", "no duration: the channel alone")
    video.item.durationMs = 1080000
    assertEqual(libraryProgressLine(video), "Chan · 9m left")
    assertEqual(libraryRuntimeOf(video), 18)
end sub

' An ItemRelated as the server sends it: two collections of other films
' and a franchise neighbor on each side.
function relatedAnswer() as object
    text = "{""collections"":[{""collection"":{""id"":1,""name"":""The Lord of the Rings""},""items"":[{""id"":11,""kind"":""movie"",""parsedTitle"":""a"",""metadata"":{""title"":""The Fellowship of the Ring""}},{""id"":13,""kind"":""movie"",""parsedTitle"":""c"",""metadata"":{""title"":""The Return of the King""}}]},{""collection"":{""id"":2,""name"":""Favorites""},""items"":[{""id"":21,""kind"":""movie"",""parsedTitle"":""The Hobbit""}]}],"
    text = text + """similar"":[],"
    text = text + """previous"":{""id"":11,""kind"":""movie"",""parsedTitle"":""a"",""metadata"":{""title"":""The Fellowship of the Ring""}},""next"":{""id"":13,""kind"":""movie"",""parsedTitle"":""c"",""metadata"":{""title"":""The Return of the King""}}}"
    return apiResult(200, text).data
end function

sub testRelatedIsOneShelfPerCollectionInOrder()
    shelves = []
    for each s in libraryRelated(relatedAnswer())
        ids = []
        for each item in s.items
            ids.Push(item.id)
        end for
        shelves.Push([s.collection.name, ids])
    end for
    assertEqual(shelves, [["The Lord of the Rings", [11, 13]], ["Favorites", [21]]])
end sub

sub testRelatedIsEmptyUntilAnAnswerAndWhenItIsEmpty()
    assertEqual(libraryRelated(invalid), [], "loading or failed")
    assertEqual(libraryRelated(apiResult(200, "{""collections"":[],""similar"":[]}").data), [], "empty")
end sub

sub testNeighborsNameTheFilmTheyOpenInPlace()
    n = libraryNeighbors(relatedAnswer())
    assertEqual(n.Count(), 2)
    assertEqual(n[0].id, "previous")
    assertEqual(n[0].text, "Previous: The Fellowship of the Ring")
    assertEqual(n[0].navigate.item.id, 11)
    assertEqual(n[1].id, "next")
    assertEqual(n[1].text, "Next: The Return of the King")
    assertEqual(n[1].navigate.to, "details")
    assertTrue(n[0].navigate.replace and n[1].navigate.replace, "replace the page rather than stack one")
end sub

sub testNeighborsOfAnEpisodeNameItsCode()
    text = "{""collections"":[],""similar"":[],""next"":{""id"":40,""kind"":""episode"",""parsedTitle"":""Pilot"",""seasonNumber"":2,""episodeNumber"":1}}"
    n = libraryNeighbors(apiResult(200, text).data)
    assertEqual(n.Count(), 1, "no previous at the first episode")
    assertEqual(n[0].id, "next")
    assertEqual(n[0].text, "Next: S2 E1")
end sub

sub testNoNeighborsWithoutThem()
    assertEqual(libraryNeighbors(invalid), [], "loading or failed")
    assertEqual(libraryNeighbors(apiResult(200, "{""collections"":[],""similar"":[]}").data), [], "neither")
end sub

sub testOccasionRowsKeepTheServersOrderAndSkipAnEmptyOne()
    active = [{ id: 8, name: "Halloween" }, { id: 7, name: "Christmas" }, { id: 6, name: "Easter" }]
    rows = libraryHomeOccasions(active, [[{ id: 1 }], [{ id: 2 }, { id: 3 }], []])
    assertEqual([rows[0].name, rows[1].name], ["Halloween", "Christmas"])
    assertEqual(rows.Count(), 2)
    assertEqual(rows[1].items.Count(), 2)
    assertEqual(libraryHomeOccasions([], []).Count(), 0)
end sub

sub testAnOccasionsRowIsTitledByItsHeadlineElseItsName()
    active = [{ id: 7, name: "Christmas", headline: "Ho, Ho, Ho!" }, { id: 8, name: "Halloween" }, { id: 9, name: "Easter", headline: "  " }]
    rows = libraryHomeOccasions(active, [[{ id: 1 }], [{ id: 2 }], [{ id: 3 }]])
    assertEqual([rows[0].title, rows[1].title, rows[2].title], ["Ho, Ho, Ho!", "Halloween", "Easter"])
    assertEqual([rows[0].name, rows[1].name, rows[2].name], ["Christmas", "Halloween", "Easter"])
    assertEqual(rows[0].occasion.id, 7)
end sub

sub testAWashBrightensEachColorAndGlowsColorTwoLastFromTheBottomCenter()
    wash = libraryWash(["#1F6B45", "#B3263E", "#E0B252"], { strength: 200, brightness: 15, sharpness: 0, reach: 100 })
    assertEqual(washGlows(wash), [["0x418161FF", 480, 1536, 0, 0, "glow0.png"], ["0xE5BE6CFF", 480, 1536, 1920, 0, "glow0.png"], ["0xBE475BFF", 600, 1536, 960, 1080, "glow0.png"]])
end sub

sub testAWashCapsItsOpacityAtOneAndScalesItsRadiusByTheReach()
    wash = libraryWash(["#1F6B45", "#B3263E", "#E0B252"], { strength: 400, brightness: 0, sharpness: 40, reach: 140 })
    assertEqual(washGlows(wash), [["0x1F6B45FF", 960, 2150, 0, 0, "glow35.png"], ["0xE0B252FF", 960, 2150, 1920, 0, "glow35.png"], ["0xB3263EFF", 1000, 2150, 960, 1080, "glow35.png"]])
end sub

sub testAWashTakesTheGlowNearestItsSharpness()
    colors = ["#1F6B45", "#B3263E", "#E0B252"]
    for each c in [[17, "glow0.png"], [18, "glow35.png"], [52, "glow35.png"], [53, "glow70.png"], [70, "glow70.png"]]
        assertEqual(libraryWash(colors, { strength: 100, brightness: 0, sharpness: c[0], reach: 100 })[0].image, c[1], c[0].ToStr())
    end for
end sub

sub testAWashNeedsThreeValidColors()
    wash = { strength: 200, brightness: 15, sharpness: 0, reach: 100 }
    assertEqual(libraryWash(["#c8102e", "#00843d", "#ffd100"], { strength: 100, brightness: 0, sharpness: 0, reach: 100 })[0].color, "0xC8102EFF", "lowercase")
    assertEqual(libraryWash(["#C8102E", "#00843D"], wash).Count(), 0, "two")
    assertEqual(libraryWash([], wash).Count(), 0, "none")
    assertEqual(libraryWash(invalid, wash).Count(), 0, "absent")
    assertEqual(libraryWash(["#C8102E", "#00843D", "nope"], wash).Count(), 0, "one bad")
    assertEqual(libraryWash(["C8102E", "#00843D", "#FFD100"], wash).Count(), 0, "no hash")
    assertEqual(libraryWash(["#C8102E0", "#00843D", "#FFD100"], wash).Count(), 0, "long")
    assertEqual(libraryWash(["#C8102G", "#00843D", "#FFD100"], wash).Count(), 0, "not hex")
end sub

' Each glow as [color, opacity in thousandths, radius, x, y, image].
function washGlows(wash as object) as object
    out = []
    for each g in wash
        out.Push([g.color, Int(g.opacity * 1000 + 0.5), g.radius, g.x, g.y, g.image])
    end for
    return out
end function

sub testADetailsRowHoldsTheOtherMembersOfEachOccasionAndSkipsAnEmptyOne()
    active = [{ id: uid(7), name: "Christmas" }, { id: uid(8), name: "Halloween" }]
    rows = libraryOccasionRelated(active, [[{ id: uid(31) }, { id: uid(32) }], [{ id: uid(31) }]], uid(31))
    assertEqual(rows.Count(), 1)
    assertEqual(rows[0].collection.name, "Christmas")
    assertEqual(rows[0].items.Count(), 1)
    assertEqual(rows[0].items[0].id, uid(32))
end sub

sub testActiveOccasionsForATitleAskForItsId()
    r = apiRequest("listActiveOccasions", { profileId: uid(3) }, { date: "2026-12-05", itemId: uid(31) })
    assertEqual(r.path, "/api/v2/profiles/" + uid(3) + "/occasions?date=2026-12-05&itemId=" + uid(31))
end sub

sub testActiveOccasionsAskForTheDeviceDateAndEachOneItsTitles()
    r = apiRequest("listActiveOccasions", { profileId: 3 }, { date: "2026-12-05" })
    assertEqual(r.path, "/api/v2/profiles/3/occasions?date=2026-12-05")
    assertEqual(apiRequest("listItems", {}, libraryOccasionRowQuery(8)).path, "/api/v2/items?limit=20&occasionId=8&sort=daily")
end sub

sub testCrewLinesGroupEachJobInCreditOrder()
    crew = [{ name: "Michael Bay", job: "Director" }, { name: "David Weisberg", job: "Writer" }, { name: "Mark Rosner", job: "Writer" }, { name: "Jonathan Hensleigh", job: "Screenplay" }, { name: "X" }]
    assertEqual(libraryCrewLines(crew, [], false), [["Director", "Michael Bay"], ["Writer", "David Weisberg, Mark Rosner"], ["Screenplay", "Jonathan Hensleigh"], ["Crew", "X"]])
end sub

sub testEpisodeCrewLinesReadAsTheBoardsDoAndNameGuestStars()
    crew = [{ name: "A", job: "Director" }, { name: "B", job: "Writer" }]
    cast = [{ name: "C" }, { name: "D" }, { name: "E" }, { name: "F" }]
    assertEqual(libraryCrewLines(crew, cast, true), [["Directed by", "A"], ["Written by", "B"], ["Guest stars", "C, D, E"]])
    assertEqual(libraryCrewLines([], [], true), [])
end sub

sub testSeasonCountLeavesOutSpecials()
    assertEqual(libraryRegularSeasons([{ seasonNumber: 0 }, { seasonNumber: 1 }, { seasonNumber: 2 }]), 2)
end sub

sub testSelectingANextUpEpisodePlaysItResumingItsEdition()
    never = { item: { id: 3, kind: "episode" }, state: invalid, video: false }
    assertEqual(libraryNextUpRoute(never), { to: "player", item: never.item, editionId: invalid })
    kept = { item: { id: 4, kind: "episode" }, state: { itemId: 4, editionId: 9, positionMs: 100 }, video: false }
    assertEqual(libraryNextUpRoute(kept), { to: "player", item: kept.item, editionId: 9 })
    clip = { item: { id: 5, title: "Clip" }, state: invalid, video: true }
    assertEqual(libraryNextUpRoute(clip), { to: "details", view: "VideoView", video: clip.item }, "a video keeps its details")
end sub

sub testResumeBarIsTheStartedTitlesWatchedFraction()
    movie = { id: 1, kind: "movie", metadata: { runtimeMinutes: 60 } }
    assertEqual(libraryResumeFraction({ item: movie, state: { watched: false, positionMs: 1800000 }, video: false }), 0.5, "started, not finished")
    assertEqual(libraryResumeFraction({ item: movie, state: { watched: true, positionMs: 0 }, video: false }), invalid, "finished")
    assertEqual(libraryResumeFraction({ item: movie, state: invalid, video: false }), invalid, "never played")
    assertEqual(libraryResumeFraction({ item: movie, state: { watched: false, positionMs: 4000000 }, video: false }), 1, "past its runtime")
    assertEqual(libraryResumeFraction({ item: { id: 2, kind: "movie" }, state: { watched: false, positionMs: 1000 }, video: false }), invalid, "runtime unknown")
    assertEqual(libraryResumeFraction({ item: { id: 3, kind: "show", metadata: { runtimeMinutes: 60 } }, state: { watched: false, positionMs: 1800000 }, video: false }), invalid, "a show resumes an episode, never itself")
end sub

sub testResumeBarFollowsTheEditionPlayWouldPlay()
    onExtended = { watched: false, positionMs: 6840000, editionId: 32 }
    movie = { id: 1, kind: "movie", metadata: { runtimeMinutes: 132 } }
    assertEqual(libraryResumeFraction({ item: movie, state: onExtended, video: false }, cuts()[1]), 0.5, "the edition's own runtime")
    assertEqual(libraryResumeFraction({ item: movie, state: onExtended, video: false }, cuts()[0]), invalid, "another edition starts from the beginning")
end sub

sub testResumeBarOfAYouTubeVideo()
    v = { id: 5, title: "Clip", watched: false, positionMs: 270000, durationMs: 1080000 }
    assertEqual(libraryResumeFraction({ item: v, state: v, video: true }), 0.25, "its own position and duration")
    v.positionMs = 0
    assertEqual(libraryResumeFraction({ item: v, state: v, video: true }), invalid, "not started")
    assertEqual(libraryResumeFraction({ item: { id: 6, positionMs: 1000 }, state: { positionMs: 1000 }, video: true }), invalid, "no duration")
end sub

sub testShowResumeBarIsItsNextEpisodesWhenThatOneIsStarted()
    eps = [{ id: 1, metadata: { runtimeMinutes: 40 } }, { id: 2, metadata: { runtimeMinutes: 40 } }, { id: 3, metadata: { runtimeMinutes: 40 } }]
    started = { "1": { watched: true, positionMs: 0, lastPlayedAt: "2025-02-01T00:00:00Z" }, "2": { watched: false, positionMs: 600000, lastPlayedAt: "2025-02-02T00:00:00Z" } }
    assertEqual(libraryNextEpisodeFraction(eps, started), 0.25, "resumes episode 2")
    unstarted = { "1": { watched: true, positionMs: 0, lastPlayedAt: "2025-02-01T00:00:00Z" } }
    assertEqual(libraryNextEpisodeFraction(eps, unstarted), invalid, "plays episode 2 from the beginning")
    all = {}
    for each e in eps
        all[e.id.ToStr()] = { watched: true, positionMs: 0, lastPlayedAt: "2025-02-01T00:00:00Z" }
    end for
    assertEqual(libraryNextEpisodeFraction(eps, all), invalid, "all watched")
end sub

' A draw that always takes the first of the rows left, so a shuffle's order
' is known.
function drawFirst(n as integer) as integer
    GetGlobalAA().draws.Push(n)
    return 0
end function

function episode(id as integer, season as integer, number as integer) as object
    return { id: id, kind: "episode", parsedTitle: "Ep" + id.ToStr(), seasonNumber: season, episodeNumber: number }
end function

sub testShuffleIsOneFlatOrderAcrossSeasonsWithSpecials()
    GetGlobalAA().draws = []
    eps = [episode(11, 1, 1), episode(12, 1, 2), episode(21, 2, 1), episode(1, 0, 1)]
    rows = libraryShuffle(eps, { parsedTitle: "Show" }, drawFirst)
    ids = []
    for each r in rows
        ids.Push(r.id)
    end for
    assertEqual(ids, [12, 21, 1, 11], "season 1 split up, the special among them")
    assertEqual(GetGlobalAA().draws, [4, 3, 2], "each row drawn from those not yet placed")
    assertEqual(rows[0].title, "Show · S1 E2 · Ep12", "the card names the episode as getUpNext does")
end sub

sub testShuffleSkipsOnlyTitlesWhoseFilesAreMissing()
    GetGlobalAA().draws = []
    movies = [{ id: 1, parsedTitle: "A" }, { id: 2, parsedTitle: "B", unavailable: true }, { id: 3, parsedTitle: "C", unavailable: false }]
    rows = libraryShuffle(movies, invalid, drawFirst)
    assertEqual(rows, [{ id: 3, title: "C" }, { id: 1, title: "A" }], "a movie's card names the movie")
end sub

sub testShuffleOfNothingOrOneTitle()
    GetGlobalAA().draws = []
    assertEqual(libraryShuffle([], invalid, drawFirst), [])
    assertEqual(libraryQueueNext([]), invalid, "no queue")
    assertEqual(libraryShuffle([{ id: 7, parsedTitle: "Only" }], invalid, drawFirst), [{ id: 7, title: "Only" }])
    assertEqual(GetGlobalAA().draws, [], "nothing to draw")
end sub

sub testTheRealDrawStaysInRange()
    for i = 1 to 200
        j = libraryDraw(3)
        if j < 0 or j > 2 then assertEqual(j, "0 to 2")
    end for
end sub

' The same rows play each from its start, in order, and stop after the last.
sub testAShuffledQueuePlaysEachRowFromItsStartToTheEnd()
    n = libraryQueueNext([{ id: 3, title: "C" }, { id: 1, title: "A" }])
    assertEqual(n.item.id, 3, "the first row")
    assertEqual(n.positionMs, 0, "from the start, not resumed")
    assertTrue(n.shuffle, "the player follows the queue, not getUpNext")
    assertEqual(n.title, "C", "the Up next card's title")
    n = libraryQueueNext(n.queue)
    assertEqual(n.item.id, 1, "the next row")
    assertEqual(n.positionMs, 0, "a later row from the start too")
    assertEqual(n.queue, [], "the last row")
    assertEqual(libraryQueueNext(n.queue), invalid, "nothing after it")
end sub

sub testChannelArtIsTheVideosChannelPosterUrl()
    v = { id: uid(5), channelId: uid(2), posterUrl: "/api/v2/artwork/youtube/t.jpg", channelPosterUrl: "/api/v2/artwork/youtube/c.jpg" }
    assertEqual(libraryChannelArtPath(v), "/api/v2/artwork/youtube/c.jpg")
    v.Delete("channelPosterUrl")
    assertEqual(libraryChannelArtPath(v), "/api/v2/items/" + uid(2) + "/artwork/poster", "a reply without the field")
end sub

sub testFavoriteSectionsFollowKindOrderMostRecentlyStarredFirst()
    favorites = []
    items = {}
    n = 0
    ' The server's order, newest first, across kinds.
    for each k in ["video", "movie", "song", "episode", "album", "movie", "artist", "season", "show"]
        n = n + 1
        favorites.Push({ itemId: uid(n), kind: k, createdAt: "2026-01-0" + (10 - n).ToStr() + "T00:00:00Z" })
        items[uid(n)] = { id: uid(n), kind: k }
    end for
    s = libraryFavoriteSections(favorites, items)
    assertEqual(texts(titled(s)), ["Movies", "Shows", "Seasons", "Episodes", "Artists", "Albums", "Songs", "Videos"])
    assertEqual(ids(s[0].items), [uid(2), uid(6)], "most recently starred first")
    kinds = []
    for each x in s
        kinds.Push(x.kind)
    end for
    assertEqual(kinds, ["movies", "shows", "shows", "shows", "artists", "albums", "songs", "videos"], "Search's tiles")
end sub

sub testFavoriteSectionsLeaveOutWhatDidNotLoadAndEmptyKinds()
    favorites = [{ itemId: uid(1), kind: "movie", createdAt: "2026-01-02T00:00:00Z" }, { itemId: uid(2), kind: "album", createdAt: "2026-01-01T00:00:00Z" }]
    items = {}
    items[uid(2)] = { id: uid(2) }
    s = libraryFavoriteSections(favorites, items)
    assertEqual(texts(titled(s)), ["Albums"], "a movie gone or hidden since")
    assertEqual(libraryFavoriteSections([], {}), [])
end sub

function titled(sections as object) as object
    out = []
    for each x in sections
        out.Push({ text: x.title })
    end for
    return out
end function

sub testFavoritesFilterKeepsTheProfilesFavorites()
    movies = [{ id: uid(1), kind: "movie" }, { id: uid(2), kind: "movie" }, { id: uid(3), kind: "movie" }]
    favorites = libraryFavoriteIds([{ itemId: uid(3), kind: "movie", createdAt: "2026-01-02T00:00:00Z" }, { itemId: uid(1), kind: "movie", createdAt: "2026-01-01T00:00:00Z" }])
    assertEqual(ids(libraryFilter(movies, { favorites: true }, {}, {}, favorites)), [uid(1), uid(3)], "the grid's own order")
    assertEqual(ids(libraryFilter(movies, { favorites: true }, {}, {})), [], "none without favorites")
    assertEqual(ids(libraryFilter(movies, {}, {}, {}, favorites)).Count(), 3)
end sub

sub testTileCaptionLeadsWithRuntime()
    progress = { "2": { showId: 2, seasons: 4 }, "3": { showId: 3, seasons: 1 } }
    assertEqual(libraryCaption({ id: 1, kind: "movie", parsedYear: 2024, metadata: { runtimeMinutes: 166 } }, progress), "2h 46m · 2024")
    assertEqual(libraryCaption({ id: 2, kind: "show", parsedYear: 2019, metadata: { runtimeMinutes: 58 } }, progress), "58m · 4 seasons")
    assertEqual(libraryCaption({ id: 3, kind: "show", parsedYear: 2019 }, progress), "1 season")
    assertEqual(libraryCaption({ id: 4, kind: "show", parsedYear: 2019 }, progress), "", "a show without progress has no count")
    assertEqual(libraryCaption({ id: 5, kind: "episode", seasonNumber: 4, episodeNumber: 1, metadata: { runtimeMinutes: 49 } }, progress), "S4 E1 · 49m")
end sub

sub testTileBadgeIsADotOrANewCount()
    states = { "1": { watched: true, positionMs: 0 } }
    progress = { "3": { showId: 3, unwatched: 6, inProgress: false }, "4": { showId: 4, unwatched: 0, inProgress: false } }
    assertEqual(libraryBadge({ id: 1, kind: "movie" }, states, progress), "", "watched")
    assertEqual(libraryBadge({ id: 2, kind: "movie" }, states, progress), "dot", "never played")
    assertEqual(libraryBadge({ id: 3, kind: "show" }, states, progress), "6 new")
    assertEqual(libraryBadge({ id: 4, kind: "show" }, states, progress), "")
    assertEqual(libraryBadge({ id: 5, kind: "episode" }, states, progress), "", "only movies and shows are marked")
end sub

sub testEmptyListingsSayWhatIsMissing()
    assertEqual(libraryEmptyText("movie", "library"), "No movies match.")
    assertEqual(libraryEmptyText("show", "library", true), "No shows match.")
    assertEqual(libraryEmptyText("movie", "collections"), "No collections yet.")
    assertEqual(libraryEmptyText("show", "playlists"), "No playlists yet.")
    assertEqual(libraryEmptyText("music", "stations"), "No stations yet.")
    assertEqual(libraryEmptyText("youtube", "videos"), "No videos yet.")
    assertEqual(libraryEmptyText("youtube", "videos", true), "No videos match.")
    assertEqual(libraryEmptyText("music", "albums"), "", "Music's own tabs say nothing")
    assertEqual(libraryEmptyText("music", "songs", true), "No songs match.", "until a filter leaves nothing")
    assertEqual(libraryEmptyText("youtube", "channels"), "")
    assertEqual(libraryEmptyText("youtube", "channels", true), "No channels match.")
end sub

sub testStoredViewIsOneTheBarStillOffers()
    assertEqual(libraryStoredView("show", "playlists"), "library", "Movies and TV open on their library")
    assertEqual(libraryStoredView("movie", ""), "library", "none stored yet")
    assertEqual(libraryStoredView("music", "stations"), "stations")
    assertEqual(libraryStoredView("music", "videos"), "albums")
    assertEqual(libraryStoredView("youtube", "unwatched"), "videos", "a filter is no view")
    assertEqual(libraryStoredView("youtube", "channels"), "channels")
    assertEqual(libraryStoredView("youtube", "albums"), "videos")
end sub

sub testShuffleIsOfferedWhileSomethingCanPlay()
    assertTrue(libraryShuffles([{ id: 1, unavailable: true }, { id: 2 }]))
    assertTrue(not libraryShuffles([{ id: 1, unavailable: true }]), "every file missing")
    assertTrue(not libraryShuffles([]), "nothing in it")
end sub
