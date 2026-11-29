' The profile menu on the browse bar and its Preferences.

' The profile menu's entries; Preferences is an adult's only.
function profileMenu(adult as boolean) as object
    if adult then return ["Switch profile", "Preferences", "Sign out"]
    return ["Switch profile", "Sign out"]
end function

' Preferences as OptionMenu rows: the profile's Hide kids' content and skip
' amounts, skips { forward, back } in seconds, and this device's Remember
' profile with Skip PIN under it while it is on. errors, why a row last
' failed to save by its label, takes the place of that row's detail.
function profilePreferences(hides as boolean, skips as object, remember as object, errors = {} as object) as object
    rows = [
        { label: "Hide kids' content", detail: "Leave kids' titles out of what you browse", checked: hides, disabled: false }
        { label: "Skip forward", detail: "How far Right moves", verdict: skips.forward.ToStr() + " seconds", tone: "sub", checked: false, disabled: false }
        { label: "Skip back", detail: "How far Left and Instant Replay move", verdict: skips.back.ToStr() + " seconds", tone: "sub", checked: false, disabled: false }
        { label: "Remember profile", detail: "Start as the last profile, not Who's watching", checked: remember.remember, disabled: false }
    ]
    if remember.remember then rows.Push({ label: "Skip PIN", detail: "Start without asking for its PIN", checked: remember.skipPin, disabled: false })
    for each row in rows
        if errors[row.label] <> invalid then row.Append({ detail: errors[row.label], detailTone: "accent" })
    end for
    return rows
end function

' A skip amount's menu: the four the server takes, seconds checked.
function profileSkipOptions(seconds as integer) as object
    rows = []
    for each n in [10, 20, 30, 60]
        rows.Push({ label: n.ToStr() + " seconds", seconds: n, checked: n = seconds, disabled: false })
    end for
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
