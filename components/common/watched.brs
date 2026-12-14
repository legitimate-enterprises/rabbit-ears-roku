' The details views' watched control: an icon-only button, an amber dot by
' status, that marks the item watched, or unwatched while it is WATCHED.
' m.controls.watched is the button.

function watchedControl(parent as object, status as string, small = false as boolean) as object
    b = watchedButton(status)
    m.controls.watched = uiButton(parent, "watched", b.text, b.kind, 0, 0, small, b.icon)
    return m.controls.watched
end function

' A mark has every view following the profile's state read it again.
sub onMarked()
    m.global.stateVersion = m.global.stateVersion + 1
end sub
