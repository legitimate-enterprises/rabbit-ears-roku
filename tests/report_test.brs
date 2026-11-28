function shown(message as string) as object
    return { context: "details", message: message, detail: "getItem 404 not_found" }
end function

function took(state as object, e as object, now = 1764340000 as integer) as boolean
    return reportTake(state, e, uid(state.held.Count()), "2026-11-28T15:04:05Z", now)
end function

sub testUuidIsVersion7WithTheTimeFirst()
    id = reportUuid(1764340000, 123, "C7C33E0B-1D2A-4F3E-9A4B-5C6D7E8F9A0B")
    assertEqual(Len(id), 36, "length")
    assertEqual(Left(id, 13), "019acadb-e57b", "48-bit milliseconds")
    assertEqual(Mid(id, 15, 1), "7", "version")
    assertTrue(apiId(id), "an Id as the spec writes one: " + id)
end sub

sub testUuidForcesTheVariantWhateverTheRandomHex()
    for each nibble in ["0", "3", "7", "c", "f"]
        id = reportUuid(0, 1, "00000000-0000-0000-" + nibble + "000-000000000000")
        assertTrue(Instr(1, "89ab", Mid(id, 20, 1)) > 0, "variant from " + nibble + ": " + id)
        assertEqual(Left(id, 13), "00000000-0001", "time")
    end for
end sub

sub testUuidsDifferByTheirRandomHex()
    a = reportUuid(1764340000, 123, "c7c33e0b-1d2a-4f3e-9a4b-5c6d7e8f9a0b")
    b = reportUuid(1764340000, 123, "c7c33e0b-1d2a-4f3e-9a4b-5c6d7e8f9a0c")
    assertTrue(a <> b, a)
    assertEqual(Right(a, 12), "5c6d7e8f9a0b")
end sub

sub testBodyForAKnownError()
    state = reportState()
    took(state, shown("Not found"))
    body = reportBody("1.0.412", { major: "14", minor: "1", revision: "4", build: "4129" }, state.held)
    assertEqual(body, { appVersion: "1.0.412", osVersion: "Roku OS 14.1.4", entries: [{ id: uid(0), at: "2026-11-28T15:04:05Z", message: "Not found", context: "details", detail: "getItem 404 not_found" }] })
    req = apiRequest("reportClientErrors", {}, {}, body)
    assertEqual([req.method, req.path], ["POST", "/api/v2/client-errors"])
    json = req.body
    for each key in ["appVersion", "osVersion", "entries", "id", "at", "message", "context", "detail"]
        assertTrue(Instr(1, json, Chr(34) + key + Chr(34)) > 0, key)
    end for
end sub

sub testNoDetailIsLeftOut()
    state = reportState()
    took(state, { context: "bif", message: "The previews could not be read.", detail: "" })
    assertEqual(state.held[0].DoesExist("detail"), false)
end sub

sub testSameContextAndMessageOncePerLaunch()
    state = reportState()
    assertTrue(took(state, shown("Not found")), "first")
    assertEqual(took(state, shown("Not found")), false, "again")
    assertTrue(took(state, shown("Gone")), "another message")
    assertTrue(took(state, { context: "grid", message: "Not found", detail: "" }), "another context")
    ' Sent, it is still seen.
    reportNext(state)
    reportSent(state, 204)
    assertEqual(took(state, shown("Not found")), false, "after sending")
end sub

sub testHoldsAtMost25()
    state = reportState()
    for n = 1 to 30
        took(state, shown("error " + n.ToStr()))
    end for
    assertEqual(state.held.Count(), 25)
    assertEqual(state.held[24].message, "error 25")
end sub

sub testTakesAtMost30AnHour()
    state = reportState()
    for n = 1 to 40
        took(state, shown("error " + n.ToStr()), 1000 + n)
        if state.held.Count() = 25
            reportNext(state)
            reportSent(state, 204)
        end if
    end for
    assertEqual(reportNext(state).Count(), 5, "30 taken, 25 of them sent")
    reportSent(state, 204)
    assertEqual(took(state, shown("an hour on"), 1000 + 1 + 3599), false, "the first is within the hour")
    assertTrue(took(state, shown("an hour on"), 1000 + 1 + 3600), "the first has left the hour")
end sub

sub testBoundsByCharacter()
    assertEqual(reportClip(string(1200, "x"), 1000), string(1000, "x"))
    assertEqual(reportClip("ééé", 2), "éé", "a two-byte character counts one")
    assertEqual(reportClip("short", 100), "short")
    ' brs counts UTF-16 units, so the pair counts two there; a pair is never split.
    clipped = reportClip("😀😀", 3)
    assertTrue(clipped = "😀" or clipped = "😀😀", "kept whole: " + clipped)
end sub

sub testTakeBoundsEveryField()
    state = reportState()
    ' Spaced, as one run this long would read as a token.
    took(state, { context: string(150, "c").Replace("c", "c "), message: string(1500, "m").Replace("m", "m "), detail: string(5000, "d").Replace("d", "d ") })
    e = state.held[0]
    assertEqual([Len(e.context), Len(e.message), Len(e.detail)], [100, 1000, 4000])
    body = reportBody(string(80, "1"), { major: string(300, "9"), minor: "0", revision: "0", build: "1" }, state.held)
    assertEqual([Len(body.appVersion), Len(body.osVersion)], [64, 256])
end sub

sub testAnEmptyMessageStillSays()
    state = reportState()
    took(state, { context: "", message: "", detail: "" })
    assertEqual([state.held[0].context, state.held[0].message], ["unknown", "Unknown error"])
end sub

sub testScrubsUrls()
    assertEqual(reportScrub("GET https://alice:hunter2@media.example.com:8477/api/v2/items?x=1&token=abc#top failed"), "GET https://media.example.com:8477/api/v2/items failed")
    assertEqual(reportScrub("at http://10.0.0.5:8477/a/b."), "at http://10.0.0.5:8477/a/b.")
    assertEqual(reportScrub("two http://a.lan/x?k=1 and HTTP://u@b.lan?k=2"), "two http://a.lan/x and HTTP://b.lan")
end sub

sub testScrubsStreamKeys()
    assertEqual(reportScrub("from /api/v2/streams/Zk9x_secret/0/2/7.ts"), "from /api/v2/streams/[redacted]/0/2/7.ts")
end sub

sub testScrubsTokensAndEmails()
    token = "q0Lh8bW-3Zr_1nV5cXk9dYp2sTf6gJm4aHe7uNo0iRw"
    assertEqual(reportScrub("Authorization: Bearer " + token), "Authorization: Bearer [redacted]")
    assertEqual(reportScrub("token " + token + " expired"), "token [redacted] expired")
    assertEqual(reportScrub("No account for jo.smith+tv@example.co.uk."), "No account for [email].")
    ' An id is no secret.
    assertEqual(reportScrub("getItem " + uid(7) + " 404"), "getItem " + uid(7) + " 404")
end sub

sub testTakeScrubsBeforeHolding()
    state = reportState()
    took(state, { context: "signIn", message: "No account for a@b.io", detail: "Bearer abc" })
    assertEqual([state.held[0].message, state.held[0].detail], ["No account for [email]", "Bearer [redacted]"])
end sub

sub testOneBatchAtATime()
    state = reportState()
    assertEqual(reportNext(state), invalid, "nothing held")
    took(state, shown("one"))
    batch = reportNext(state)
    assertEqual(batch.Count(), 1)
    took(state, shown("two"))
    assertEqual(reportNext(state), invalid, "one in flight")
    reportSent(state, 204)
    assertEqual(reportNext(state).Count(), 1, "the next once answered")
end sub

sub testOutOfReachOr5xxKeepsTheBatch()
    for each status in [-28, 0, 500, 503]
        state = reportState()
        took(state, shown("one"))
        batch = reportNext(state)
        took(state, shown("two"))
        reportSent(state, status)
        assertEqual(state.held.Count(), 2, status.ToStr())
        assertEqual(state.held[0].message, "one", "kept first, with its id")
        assertEqual(state.held[0].id, batch[0].id)
    end for
end sub

sub testKeptBatchStillHoldsAtMost25()
    state = reportState()
    for n = 1 to 10
        took(state, shown("sent " + n.ToStr()))
    end for
    reportNext(state)
    for n = 1 to 20
        took(state, shown("new " + n.ToStr()))
    end for
    reportSent(state, 502)
    assertEqual(state.held.Count(), 25)
    assertEqual([state.held[0].message, state.held[24].message], ["sent 1", "new 15"])
end sub

sub testStoredOrRefusedDropsTheBatch()
    for each status in [204, 400, 401, 413, 429]
        state = reportState()
        took(state, shown("one"))
        reportNext(state)
        reportSent(state, status)
        assertEqual(state.held.Count(), 0, status.ToStr())
    end for
end sub

function answer(status as integer, code = "" as string) as object
    if status >= 200 and status < 300 then return { ok: false, status: status, data: invalid, code: "http", message: "The server's answer could not be read." }
    return { ok: false, status: status, data: invalid, code: code, message: "m" }
end function

sub testReportsUnreadableAndUnexpected4xxAnswers()
    assertTrue(reportWorth("getItem", answer(200)), "unreadable")
    assertTrue(reportWorth("getItem", answer(404, "not_found")), "404")
    assertTrue(reportWorth("listItems", answer(400, "bad_request")), "400")
    assertTrue(reportWorth("reportPlaybackEvent", answer(409, "conflict")), "no plan entry left")
    assertTrue(reportWorth("setProfilePreferences", answer(403, "forbidden")), "a save the app offered")
    assertTrue(reportWorth("getMe", answer(403, "forbidden")), "403 not locked")
end sub

sub testLeavesOutWhatIsExpected()
    assertEqual(reportWorth("getItem", { ok: true, status: 200, data: {}, code: "", message: "" }), false, "success")
    assertEqual(reportWorth("getItem", answer(0, "network")), false, "network")
    assertEqual(reportWorth("getItem", answer(-28, "network")), false, "timeout")
    assertEqual(reportWorth("getItem", answer(500)), false, "500")
    assertEqual(reportWorth("getItem", answer(503)), false, "503")
    assertEqual(reportWorth("getMe", answer(401, "unauthorized")), false, "401")
    assertEqual(reportWorth("listItems", answer(403, "device_locked")), false, "locked")
    assertEqual(reportWorth("createDeviceLink", answer(429, "too_many_requests")), false, "429")
    assertEqual(reportWorth("unlockProfile", answer(403, "pin_required")), false, "PIN asked")
    assertEqual(reportWorth("unlockProfile", answer(403, "pin_locked")), false, "PIN locked")
    assertEqual(reportWorth("unlockProfile", answer(403, "forbidden")), false, "wrong PIN")
    assertEqual(reportWorth("getWatchState", answer(404, "not_found")), false, "no watch state yet")
    assertEqual(reportWorth("getWatchTogether", answer(404, "not_found")), false, "ended")
    assertEqual(reportWorth("startStationPlayback", answer(409, "off_air")), false, "off the air")
    assertEqual(reportWorth("signIn", answer(400, "bad_request")), false, "sign-in")
    assertEqual(reportWorth("pollDeviceLink", answer(404, "not_found")), false, "sign-in by code")
    assertEqual(reportWorth("reportClientErrors", answer(400, "bad_request")), false, "its own report")
end sub

sub testTraceNamesWhereItFailed()
    e = { number: 236, message: "Member function not found", backtrace: [{ filename: "pkg:/components/tasks/ApiTask.brs", function: "work", line_number: 20 }, { filename: "pkg:/components/tasks/ApiTask.brs", function: "loaddetails", line_number: 523 }] }
    assertEqual(reportTrace(e), "error 236 at loaddetails (pkg:/components/tasks/ApiTask.brs:523) < work (pkg:/components/tasks/ApiTask.brs:20)")
    assertEqual(reportTrace({ number: 1, message: "x" }), "error 1")
end sub

sub testANewTokenForgetsWhatTheLastOneHeld()
    state = reportState()
    took(state, shown("in flight"))
    reportNext(state)
    took(state, shown("held"))
    reportForget(state)
    assertEqual([state.held.Count(), state.sending], [0, invalid], "nothing held or in flight")
    ' The old batch's answer, even one that would keep it, brings nothing back.
    reportSent(state, 503)
    assertEqual(state.held.Count(), 0, "after the old answer")
    assertTrue(took(state, shown("held")), "the same error is taken again for the new session")
    assertEqual(reportNext(state).Count(), 1)
end sub
