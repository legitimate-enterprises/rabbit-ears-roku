' When a player reports where the viewer is, and what it makes of the
' server ending its session.

' Whether the periodic position report goes: while it plays or stalls, not
' paused, held, finished or failed. A pause's own report is the last until
' it resumes.
function playerReports(state as string, hold as boolean) as boolean
    return (state = "playing" or state = "buffering") and not hold
end function

' Whether a resume reports where it is before it plays, from pausedAt, the
' uptime second it paused, or invalid, to now: after a long pause the
' server may have ended the session, which ends one 30 minutes after its
' last report, and the report's 404 says so.
function playerAsksFirst(pausedAt as dynamic, now as float) as boolean
    return pausedAt <> invalid and now - pausedAt >= limitSeconds("pauseAsk")
end function

' Whether getPlaybackSession's answer r says the server ended the session
' for want of a report, and no one else did: not an admin, not Move here.
function playerReaped(r as object) as boolean
    return r.ok and r.data.endReason = invalid and r.data.movedToDeviceName = invalid
end function
