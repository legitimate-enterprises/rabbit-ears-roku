' Shared by Music, Artist, Album and Playlist: starting the queue.

' more, the "list" load's args for the songs after these, makes the queue grow
' as it plays; it is the whole list when those are the first of it.
sub playSongs(songs as object, index as integer, from as string, shuffle = false as boolean, playlistId = invalid as dynamic, more = invalid as dynamic)
    if songs.Count() = 0 then return
    m.global.music.command = { op: "play", songs: songs, index: index, from: from, shuffle: shuffle, playlistId: playlistId, more: more }
end sub
