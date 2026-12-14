sub testAnEmptyChangelogHasNoEntries()
    assertEqual(changelogParse("[]"), [])
    assertEqual(changelogEntries("[]"), [])
end sub

sub testEntriesKeepTheFilesNewestFirstOrder()
    text = "[{""date"": ""2026-12-05"", ""changes"": [""Shows What's new."", ""Plays faster.""]}, {""date"": ""2026-11-30"", ""changes"": [""Signs in with a code.""]}]"
    entries = changelogEntries(text)
    assertEqual(entries, [{ date: "2026-12-05", changes: ["Shows What's new.", "Plays faster."] }, { date: "2026-11-30", changes: ["Signs in with a code."] }])
    assertEqual(changelogParse(text), entries)
end sub

sub testAMalformedChangelogShowsAsNoneButFailsTheCheck()
    bad = [
        ""
        "[{"
        "{}"
        "[1]"
        "[{""changes"": [""A.""]}]"
        "[{""date"": 20261205, ""changes"": [""A.""]}]"
        "[{""date"": ""Dec 5"", ""changes"": [""A.""]}]"
        "[{""date"": ""2026-13-05"", ""changes"": [""A.""]}]"
        "[{""date"": ""2026-12-05""}]"
        "[{""date"": ""2026-12-05"", ""changes"": []}]"
        "[{""date"": ""2026-12-05"", ""changes"": [""""]}]"
        "[{""date"": ""2026-12-05"", ""changes"": [7]}]"
        "[{""date"": ""2026-11-30"", ""changes"": [""A.""]}, {""date"": ""2026-12-05"", ""changes"": [""B.""]}]"
    ]
    for each text in bad
        assertEqual(changelogParse(text), invalid, text)
        assertEqual(changelogEntries(text), [], text)
    end for
end sub

sub testADateReadsAsItsDayWhateverTheZone()
    assertEqual(changelogDate("2026-12-05"), "December 5, 2026")
    assertEqual(changelogDate("2027-01-01"), "January 1, 2027")
    assertEqual(changelogDate("2026-06-30"), "June 30, 2026")
end sub

' brs.test.mjs puts the root changelog where the package does.
sub testTheShippedChangelogIsWellFormed()
    assertTrue(changelogParse(ReadAsciiFile("pkg:/changelog-roku.json")) <> invalid, "changelog-roku.json is an array, newest first, of { date: YYYY-MM-DD, changes: [sentence] }")
end sub

sub testWhatsNewReadsTheShippedChangelog()
    assertTrue(changelogRead().Count() > 0, "the entries of pkg:/changelog-roku.json")
end sub
