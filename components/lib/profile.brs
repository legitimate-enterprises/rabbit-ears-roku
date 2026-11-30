' The profile menu on the browse bar and its Preferences.

' The profile menu's entries; Preferences is an adult's only.
function profileMenu(adult as boolean) as object
    if adult then return ["Switch profile", "Preferences", "Sign out"]
    return ["Switch profile", "Sign out"]
end function

' Preferences as OptionMenu rows: the profile's Hide kids' content, skip
' amounts, skips { forward, back } in seconds, and Home rows, and this
' device's Remember profile with Skip PIN under it while it is on. errors,
' why a row last failed to save by its label, takes the place of that row's
' detail.
function profilePreferences(hides as boolean, skips as object, remember as object, errors = {} as object) as object
    rows = [
        { label: "Hide kids' content", detail: "Leave kids' titles out of what you browse", checked: hides, disabled: false }
        { label: "Skip forward", detail: "How far Right moves", verdict: skips.forward.ToStr() + " seconds", tone: "sub", checked: false, disabled: false }
        { label: "Skip back", detail: "How far Left and Instant Replay move", verdict: skips.back.ToStr() + " seconds", tone: "sub", checked: false, disabled: false }
        { label: "Home", detail: "Which rows Home shows, and in what order", more: true, checked: false, disabled: false }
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

' Home's rows after Resume, Account.homeRows in the profile's order, as
' OptionMenu rows with each one's box; errors, why a row last failed to
' save by its kind, takes the place of its detail.
function profileHomeRows(rows as object, errors = {} as object) as object
    names = { next_up: "Next up", on_now: "On now", occasion: "Occasions", recently_added: "Recently added", new_videos: "New from your channels" }
    out = []
    for each r in rows
        label = names[r.kind]
        if label = invalid then label = r.kind
        row = { label: label, box: r.enabled, more: true, checked: false, disabled: false }
        if errors[r.kind] <> invalid then row.Append({ detail: errors[r.kind], detailTone: "accent" })
        out.Push(row)
    end for
    return out
end function

' What OK on Home row i offers: its box, and moves that stay in the list.
function profileHomeActions(rows as object, i as integer) as object
    return [
        { label: "Show on Home", box: rows[i].enabled, checked: false, disabled: false }
        { label: "Move up", checked: false, disabled: i = 0 }
        { label: "Move down", checked: false, disabled: i = rows.Count() - 1 }
    ]
end function

' { rows, index }: the whole list setProfilePreferences takes after action
' on row i, and where that row now is; rows stays as it was.
function profileHomeChange(rows as object, i as integer, action as string) as object
    out = []
    for each r in rows
        out.Push({ kind: r.kind, enabled: r.enabled })
    end for
    j = i
    if action = "Show on Home" then out[i].enabled = not out[i].enabled
    if action = "Move up" then j = i - 1
    if action = "Move down" then j = i + 1
    moved = out[i]
    out[i] = out[j]
    out[j] = moved
    return { rows: out, index: j }
end function

' What Who's watching says when unlockProfile, r, fails: a 403 without a
' code of its own is a wrong PIN.
function profileUnlockError(r as object) as string
    if r.code = "pin_locked" then return "Too many tries. Try again in 15 minutes."
    if r.code = "pin_required" then return "This profile needs its PIN."
    if r.status = 403 then return "Wrong PIN."
    return r.message
end function
