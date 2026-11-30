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

sub testPreferencesHoldHideSkipsRememberAndSkipPin()
    rows = profilePreferences(true, { forward: 30, back: 10 }, { remember: true, skipPin: false })
    assertEqual(labels(rows), ["Hide kids' content", "Skip forward", "Skip back", "Home", "Remember profile", "Skip PIN"])
    assertEqual([rows[0].checked, rows[4].checked, rows[5].checked], [true, true, false])
    assertEqual(rows[3].more, true, "Home opens its rows")
end sub

sub testSkipPinOnlyWhileRemembered()
    rows = profilePreferences(false, { forward: 10, back: 10 }, { remember: false, skipPin: true })
    assertEqual(labels(rows), ["Hide kids' content", "Skip forward", "Skip back", "Home", "Remember profile"])
    assertEqual([rows[0].checked, rows[4].checked], [false, false])
end sub

sub testTheSkipRowsSayEachAmount()
    rows = profilePreferences(false, { forward: 60, back: 20 }, { remember: false, skipPin: false })
    assertEqual([rows[1].verdict, rows[2].verdict], ["60 seconds", "20 seconds"])
    assertEqual([rows[1].checked, rows[2].checked], [false, false])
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
    skips = { forward: 10, back: 10 }
    off = { remember: false, skipPin: false }
    rows = profilePreferences(false, skips, off, { "Hide kids' content": "Can't reach the server." })
    assertEqual([rows[0].detail, rows[0].detailTone], ["Can't reach the server.", "accent"])
    assertEqual(rows[1].detailTone, invalid, "the others as they were")
    rows = profilePreferences(false, skips, off, { "Skip back": "Can't reach the server." })
    assertEqual([rows[2].detail, rows[2].detailTone], ["Can't reach the server.", "accent"])
    assertEqual(rows[0].detailTone, invalid, "Hide as it was")
    assertEqual(profilePreferences(false, skips, off)[0].detailTone, invalid)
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
