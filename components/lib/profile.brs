' The profile menu on the browse bar and its Preferences.

' The profile menu's entries; Preferences is an adult's only.
function profileMenu(adult as boolean) as object
    if adult then return ["Switch profile", "Preferences", "Sign out"]
    return ["Switch profile", "Sign out"]
end function

' Preferences as OptionMenu rows: the profile's Hide kids' content, and this
' device's Remember profile with Skip PIN under it while it is on. error,
' why Hide last failed to save, takes the place of its detail.
function profilePreferences(hides as boolean, remember as object, error = "" as string) as object
    hide = { label: "Hide kids' content", detail: "Leave kids' titles out of what you browse", checked: hides, disabled: false }
    if error <> "" then hide.Append({ detail: error, detailTone: "accent" })
    rows = [
        hide
        { label: "Remember profile", detail: "Start as the last profile, not Who's watching", checked: remember.remember, disabled: false }
    ]
    if remember.remember then rows.Push({ label: "Skip PIN", detail: "Start without asking for its PIN", checked: remember.skipPin, disabled: false })
    return rows
end function

' What Who's watching says when unlockProfile, r, fails: a 403 without a
' code of its own is a wrong PIN.
function profileUnlockError(r as object) as string
    if r.code = "pin_locked" then return "Too many tries. Try again in 15 minutes."
    if r.code = "pin_required" then return "This profile needs its PIN."
    if r.status = 403 then return "Wrong PIN."
    return r.message
end function
