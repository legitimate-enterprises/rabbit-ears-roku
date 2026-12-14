sub testAFlagReadsEveryFormItWasKeptIn()
    assertTrue(registryFlag("1"), "1")
    assertTrue(registryFlag("true"), "a Reverse order kept before flags were 1")
    for each v in ["", "false", "0"]
        assertTrue(not registryFlag(v), v)
    end for
end sub

' Each key keeps the spelling earlier builds wrote, so what a person saved
' is read after an update.
sub testEachKeyIsSpelledAsItWasKept()
    assertEqual(registrySortKey("movie", uid(1), "library"), "sort." + uid(1) + ".movie.library")
    assertEqual(registryViewKey("music"), "media.music.chip")
    assertEqual(registrySectionsKey(uid(3)), "sections." + uid(3))
    assertEqual(registrySectionsKey("http://tv.local:8477"), "sections.http://tv.local:8477")
    assertEqual(registryAccountKey("remember", uid(2)), "remember." + uid(2))
    assertEqual(registryAccountKey("skipPin", uid(2)), "skipPin." + uid(2))
end sub

sub testEachListKeepsItsOwnSortPerProfile()
    assertTrue(registrySortKey("movie", uid(1), "library") <> registrySortKey("movie", uid(2), "library"), "another profile")
    assertTrue(registrySortKey("music", uid(1), "albums") <> registrySortKey("music", uid(1), "songs"), "another list")
    assertTrue(registrySortKey("movie", uid(1), "library") <> registrySortKey("show", uid(1), "library"), "another screen")
end sub
