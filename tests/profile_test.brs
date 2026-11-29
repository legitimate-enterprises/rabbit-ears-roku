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
    assertEqual(labels(rows), ["Hide kids' content", "Skip forward", "Skip back", "Remember profile", "Skip PIN"])
    assertEqual([rows[0].checked, rows[3].checked, rows[4].checked], [true, true, false])
end sub

sub testSkipPinOnlyWhileRemembered()
    rows = profilePreferences(false, { forward: 10, back: 10 }, { remember: false, skipPin: true })
    assertEqual(labels(rows), ["Hide kids' content", "Skip forward", "Skip back", "Remember profile"])
    assertEqual([rows[0].checked, rows[3].checked], [false, false])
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
