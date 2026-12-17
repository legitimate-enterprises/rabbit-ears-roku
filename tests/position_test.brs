sub testPositionGoesOnlyWhileItPlaysOrStalls()
    assertTrue(playerReports("playing", false), "playing")
    assertTrue(playerReports("buffering", false), "a stall")
    assertTrue(not playerReports("paused", false), "paused")
    assertTrue(not playerReports("buffering", true), "held to pause once it plays")
    assertTrue(not playerReports("finished", false), "the Up Next card is up")
    assertTrue(not playerReports("stopped", false), "stopped")
    assertTrue(not playerReports("error", false), "failed")
end sub

sub testOnlyASessionTheServerReapedStartsAgain()
    assertTrue(playerReaped({ ok: true, data: { id: "s", endedAt: "2026-12-15T10:00:00Z" } }), "ended with no reason")
    assertTrue(not playerReaped({ ok: true, data: { id: "s", endReason: "admin" } }), "stopped by an admin")
    assertTrue(not playerReaped({ ok: true, data: { id: "s", movedToDeviceName: "Kitchen iPad" } }), "moved to another device")
    assertTrue(not playerReaped({ ok: false, status: 404, data: invalid }), "not this profile's")
end sub

sub testAResumeAfterALongPauseReportsFirst()
    assertTrue(not playerAsksFirst(invalid, 5000.0), "never paused")
    assertTrue(not playerAsksFirst(1000.0, 1059.0), "a short pause plays on at once")
    assertTrue(playerAsksFirst(1000.0, 1060.0), "a minute or more")
    assertTrue(playerAsksFirst(1000.0, 3000.0), "past the 30 minutes the server keeps a silent session")
end sub
