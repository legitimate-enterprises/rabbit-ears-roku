function labels(rows as object) as object
    out = []
    for each r in rows
        out.Push(r.label)
    end for
    return out
end function

sub testAdultMenuIsSwitchPreferencesSignOut()
    assertEqual(profileMenu(true), ["Switch profile", "Preferences", "Sign out"])
end sub

sub testKidMenuHasNoPreferences()
    assertEqual(profileMenu(false), ["Switch profile", "Sign out"])
end sub

' What Preferences shows from: the profile's settings and this device's.
function prefs(hides as boolean, forward as integer, back as integer, remember as boolean, skipPin as boolean) as object
    return { hides: hides, skips: { forward: forward, back: back }, remember: { remember: remember, skipPin: skipPin }, homeRows: homeRows(), version: "1.0.250" }
end function

sub testPreferencesAreBrowsingPlaybackAndThisRokuEachSayingItsSetting()
    rows = profileSections(prefs(true, 30, 10, false, false))
    assertEqual(labels(rows), ["Browsing", "Playback", "This Roku", "What's new"])
    assertEqual([rows[0].detail, rows[1].detail, rows[2].detail], ["Kids' content hidden", "30 s ahead, 10 s back", "Remember profile off"])
    assertEqual([rows[0].more, rows[1].more, rows[2].more], [true, true, true], "each opens its settings")
    rows = profileSections(prefs(false, 10, 60, true, false))
    assertEqual([rows[0].detail, rows[1].detail, rows[2].detail], ["Kids' content shown", "10 s ahead, 60 s back", "Remember profile on"])
end sub

sub testWhatsNewIsLastWithTheInstalledVersionAndNoSettings()
    p = prefs(false, 10, 10, false, false)
    row = profileSections(p)[3]
    assertEqual([row.label, row.verdict, row.tone, row.more], ["What's new", "1.0.250", "dim", true])
    assertEqual(profilePreferences("What's new", p), [])
end sub

sub testBrowsingIsHideKidsContentOverHomesRows()
    rows = profilePreferences("Browsing", prefs(true, 10, 10, false, false))
    assertEqual(labels(rows), ["Hide kids' content", "Recently added", "Next up", "On now", "Occasions", "New from your channels"])
    assertEqual([rows[0].key, rows[0].box, rows[0].rule, rows[0].under], ["hideKidsContent", true, true, "Home · after Resume"])
    assertEqual([rows[1].key, rows[1].home, rows[2].home, rows[5].home], ["homeRows", 0, 1, 4], "each Home row by its place in the list")
    assertEqual(profilePreferences("Browsing", prefs(false, 10, 10, false, false))[0].box, false)
end sub

sub testPlaybackIsTheTwoSkipAmountsEachSayingItsOwn()
    rows = profilePreferences("Playback", prefs(false, 60, 20, false, false))
    assertEqual(labels(rows), ["Skip forward", "Skip back"])
    assertEqual([rows[0].key, rows[1].key], ["skipForwardSeconds", "skipBackSeconds"])
    assertEqual([rows[0].verdict, rows[1].verdict], ["60 seconds", "20 seconds"])
    assertEqual([rows[0].more, rows[1].more, rows[0].checked], [true, true, false])
end sub

sub testThisRokuHasSkipPinOnlyWhileRemembered()
    rows = profilePreferences("This Roku", prefs(false, 10, 10, true, false))
    assertEqual(labels(rows), ["Remember profile", "Skip PIN"])
    assertEqual([rows[0].key, rows[0].box, rows[1].key, rows[1].box], ["remember", true, "skipPin", false])
    rows = profilePreferences("This Roku", prefs(false, 10, 10, false, true))
    assertEqual(labels(rows), ["Remember profile"])
    assertEqual(rows[0].box, false)
end sub

sub testASkipAmountOpensItsFourAndABoxNothing()
    p = prefs(false, 20, 60, true, false)
    playback = profilePreferences("Playback", p)
    forward = profileChoices(playback[0], p)
    assertEqual([labels(forward), forward[1].checked], [["10 seconds", "20 seconds", "30 seconds", "60 seconds"], true])
    assertEqual(profileChoices(playback[1], p)[3].checked, true, "Skip back's own amount")
    assertEqual(profileChoices(profilePreferences("This Roku", p)[0], p), [])
    assertEqual(profileChoices(profilePreferences("Browsing", p)[0], p), [])
end sub

sub testAHomeRowOpensItsActions()
    p = prefs(false, 10, 10, false, false)
    browsing = profilePreferences("Browsing", p)
    actions = profileChoices(browsing[2], p)
    assertEqual(labels(actions), ["Show on Home", "Move up", "Move down"])
    assertEqual([actions[0].box, actions[1].disabled, actions[2].disabled], [false, false, false], "Next up, off, second")
    assertEqual(profileChoices(browsing[1], p)[1].disabled, true, "the first cannot move up")
end sub

sub testAChosenAmountSavesItsSeconds()
    p = prefs(false, 10, 10, false, false)
    playback = profilePreferences("Playback", p)
    assertEqual(profileChoiceSave(playback[0], 2, p).body, { skipForwardSeconds: 30 })
    assertEqual(profileChoiceSave(playback[1], 3, p).body, { skipBackSeconds: 60 })
end sub

sub testAHomeRowsActionSavesTheWholeNewList()
    p = prefs(false, 10, 10, false, false)
    browsing = profilePreferences("Browsing", p)
    off = profileChoiceSave(browsing[1], 0, p)
    assertEqual(off.body.homeRows[0], { kind: "recently_added", enabled: false })
    assertEqual([off.body.homeRows.Count(), off.index], [5, 0])
    down = profileChoiceSave(browsing[3], 2, p)
    assertEqual([down.body.homeRows[2].kind, down.body.homeRows[3].kind, down.index], ["occasion", "on_now", 3])
    assertEqual(p.homeRows[2].kind, "on_now", "the profile's list as it was until the save")
end sub

sub testTheActiveProfileElseTheAccount()
    who = { account: { id: uid(1), name: "Ada" }, profiles: [{ id: uid(1), name: "Ada" }, { id: uid(2), name: "Bea" }] }
    assertEqual(profileActive(who, uid(2)).name, "Bea")
    assertEqual(profileActive({ account: { id: uid(1), name: "Ada" }, profiles: [] }, uid(1)).name, "Ada")
end sub

sub testASkipAmountIsOneOfTheFourWithItsOwnChecked()
    rows = profileSkipOptions(30)
    assertEqual(labels(rows), ["10 seconds", "20 seconds", "30 seconds", "60 seconds"])
    assertEqual([rows[0].checked, rows[1].checked, rows[2].checked, rows[3].checked], [false, false, true, false])
    assertEqual([rows[0].seconds, rows[3].seconds], [10, 60])
end sub

sub testUnlockErrorsReadAsTheAppleBoardsWord()
    assertEqual(profileUnlockError({ ok: false, status: 403, code: "pin_locked", message: "locked" }), "Too many tries. Try again in 15 minutes.")
    assertEqual(profileUnlockError({ ok: false, status: 403, code: "forbidden", message: "no" }), "Wrong PIN.")
    assertEqual(profileUnlockError({ ok: false, status: 403, code: "pin_required", message: "needs" }), "This profile needs its PIN.")
    assertEqual(profileUnlockError({ ok: false, status: 0, code: "network", message: "Can't reach the server." }), "Can't reach the server.")
end sub

sub testAFailedSaveSaysWhyUnderItsRow()
    p = prefs(false, 10, 10, false, false)
    rows = profilePreferences("Browsing", p, { "Hide kids' content": "Can't reach the server." })
    assertEqual([rows[0].detail, rows[0].detailTone], ["Can't reach the server.", "accent"])
    assertEqual(rows[1].detailTone, invalid, "the others as they were")
    rows = profilePreferences("Browsing", p, { next_up: "Can't reach the server." })
    assertEqual([rows[2].detail, rows[2].detailTone], ["Can't reach the server.", "accent"], "a Home row by its kind")
    assertEqual(rows[0].detailTone, invalid, "Hide as it was")
    rows = profilePreferences("Playback", p, { "Skip back": "Can't reach the server." })
    assertEqual([rows[1].detail, rows[1].detailTone], ["Can't reach the server.", "accent"])
    assertEqual(rows[0].detailTone, invalid, "Skip forward as it was")
    assertEqual(profilePreferences("Browsing", p)[0].detailTone, invalid)
end sub

' Account.homeRows as the server sends it, in the profile's order.
function homeRows() as object
    return [{ kind: "recently_added", enabled: true }, { kind: "next_up", enabled: false }, { kind: "on_now", enabled: true }, { kind: "occasion", enabled: true }, { kind: "new_videos", enabled: true }]
end function

sub testHomeListsEachRowInTheProfilesOrderWithItsBoxAndNoResume()
    rows = profileHomeRows(homeRows())
    assertEqual(labels(rows), ["Recently added", "Next up", "On now", "Occasions", "New from your channels"])
    assertEqual([rows[0].box, rows[1].box, rows[2].box], [true, false, true])
    assertEqual(rows[1].more, true, "a row opens its actions")
    assertEqual(labels(profileHomeRows([])), [], "none sent, none listed")
end sub

sub testAHomeRowsActionsAreShowAndMovesWithinTheList()
    rows = homeRows()
    first = profileHomeActions(rows, 0)
    assertEqual(labels(first), ["Show on Home", "Move up", "Move down"])
    assertEqual([first[0].box, first[1].disabled, first[2].disabled], [true, true, false])
    last = profileHomeActions(rows, 4)
    assertEqual([last[1].disabled, last[2].disabled], [false, true])
    assertEqual(profileHomeActions(rows, 1)[0].box, false)
end sub

sub testShowingAndMovingAHomeRowMakeTheWholeNewList()
    rows = homeRows()
    off = profileHomeChange(rows, 0, "Show on Home")
    assertEqual(off.rows[0], { kind: "recently_added", enabled: false })
    assertEqual(off.index, 0)
    assertEqual(rows[0].enabled, true, "the profile's list as it was until the save")
    up = profileHomeChange(rows, 2, "Move up")
    assertEqual([up.rows[1].kind, up.rows[2].kind, up.index], ["on_now", "next_up", 1])
    down = profileHomeChange(rows, 2, "Move down")
    assertEqual([down.rows[2].kind, down.rows[3].kind, down.index], ["occasion", "on_now", 3])
    assertEqual(down.rows.Count(), 5, "every kind once")
end sub

sub testAHomeRowThatFailedToSaveSaysWhy()
    rows = profileHomeRows(homeRows(), { next_up: "Can't reach the server." })
    assertEqual([rows[1].detail, rows[1].detailTone], ["Can't reach the server.", "accent"])
    assertEqual(rows[0].detailTone, invalid)
end sub
