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

sub testPreferencesHoldHideRememberAndSkipPin()
    rows = profilePreferences(true, { remember: true, skipPin: false })
    assertEqual(labels(rows), ["Hide kids' content", "Remember profile", "Skip PIN"])
    assertEqual([rows[0].checked, rows[1].checked, rows[2].checked], [true, true, false])
end sub

sub testSkipPinOnlyWhileRemembered()
    rows = profilePreferences(false, { remember: false, skipPin: true })
    assertEqual(labels(rows), ["Hide kids' content", "Remember profile"])
    assertEqual([rows[0].checked, rows[1].checked], [false, false])
end sub

sub testUnlockErrorsReadAsTheAppleBoardsWord()
    assertEqual(profileUnlockError({ ok: false, status: 403, code: "pin_locked", message: "locked" }), "Too many tries. Try again in 15 minutes.")
    assertEqual(profileUnlockError({ ok: false, status: 403, code: "forbidden", message: "no" }), "Wrong PIN.")
    assertEqual(profileUnlockError({ ok: false, status: 403, code: "pin_required", message: "needs" }), "This profile needs its PIN.")
    assertEqual(profileUnlockError({ ok: false, status: 0, code: "network", message: "Can't reach the server." }), "Can't reach the server.")
end sub

sub testAFailedHideSaysWhyUnderIt()
    rows = profilePreferences(false, { remember: false, skipPin: false }, "Can't reach the server.")
    assertEqual([rows[0].detail, rows[0].detailTone], ["Can't reach the server.", "accent"])
    assertEqual(profilePreferences(false, { remember: false, skipPin: false })[0].detailTone, invalid)
end sub
