' Shared by Music, Artist, Album and Playlist: starting the queue and the
' now-playing chip.

' more, the "list" load's args for the songs after these, makes the queue grow
' as it plays; it is the whole list when those are the first of it.
sub playSongs(songs as object, index as integer, from as string, shuffle = false as boolean, playlistId = invalid as dynamic, more = invalid as dynamic)
    if songs.Count() = 0 then return
    m.global.music.command = { op: "play", songs: songs, index: index, from: from, shuffle: shuffle, playlistId: playlistId, more: more }
end sub

' The chip at the top right; m.layout gains a row for it while it shows.
function nowChip() as object
    chip = m.top.CreateChild("NowChip")
    chip.translation = [1824, 64]
    m.controls.chip = chip
    return chip
end function

sub openNowPlaying()
    m.top.navigate = { to: "details", view: "NowPlayingView" }
end sub
