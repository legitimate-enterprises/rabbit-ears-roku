' The mini player, the now-playing chip over every view while a song plays.

' The mini player's width, which the tab bar leaves room for.
function chipWidth() as integer
    return 420
end function

' Whether the mini player shows over view, the top view's subtype, as the
' music's now stands: while a song plays, over every view but Now playing
' and the video player.
function chipShown(view as string, now as object) as boolean
    return now.song <> invalid and view <> "NowPlayingView" and view <> "PlayerView"
end function

' How far the views move down to leave the mini player room: the tab bar
' sits level with it and moves for none.
function chipRoom(view as string, now as object) as integer
    if chipShown(view, now) and view <> "TabsView" then return 60
    return 0
end function

' What key does to the mini player: "focus" it from the view below, "open"
' Now playing from it, "view" to hand focus back, "none" for a key it keeps,
' or "" for one it leaves to the view, or to the Join banner above it when
' banner is whether one shows.
function chipKey(key as string, focused as boolean, shown as boolean, banner as boolean) as string
    if not focused
        if shown and key = "up" then return "focus"
        return ""
    end if
    if not shown or key = "down" or key = "back" then return "view"
    if key = "OK" then return "open"
    if key = "up" and banner then return ""
    return "none"
end function
