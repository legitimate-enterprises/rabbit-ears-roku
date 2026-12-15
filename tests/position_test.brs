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
