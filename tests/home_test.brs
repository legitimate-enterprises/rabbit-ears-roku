' The local check for a server signed in to at a public address.

sub testAHomeCheckRunsOnlyAwayFromTheServersOwnAddressAndStandsTenMinutes()
    none = { url: "", at: 0 }
    assertTrue(homeDue("https://media.example.com", none, 1000), "never checked")
    assertTrue(not homeDue("http://192.168.1.20:8477", none, 1000), "signed in at home")
    assertTrue(not homeDue("https://media.example.com", { url: "", at: 1000 }, 1599), "a check that found nothing stands")
    assertTrue(not homeDue("https://media.example.com", { url: "http://192.168.1.20:8477", at: 1000 }, 1599), "one that found an address")
    assertTrue(homeDue("https://media.example.com", { url: "http://192.168.1.20:8477", at: 1000 }, 1600), "ten minutes on")
end sub

sub testStreamsPlayFromTheAddressTheCheckConfirmed()
    assertEqual(homeStreamBase("https://media.example.com", { url: "http://192.168.1.20:8477", at: 1000 }, ""), "http://192.168.1.20:8477")
    assertEqual(homeStreamBase("https://media.example.com", { url: "", at: 1000 }, ""), "https://media.example.com")
    assertEqual(homeStreamBase("https://192.168.1.20:8477", { url: "", at: 0 }, "pin"), "http://192.168.1.20:8477", "media of a pinned server over plain HTTP")
end sub

sub testMediaOfAPinnedServerGoesOverPlainHttpAtItsPort()
    assertEqual(homeMediaBase("https://192.168.1.20:8477", "pin"), "http://192.168.1.20:8477")
    assertEqual(homeMediaBase("https://media.example.com", ""), "https://media.example.com", "a public server as it always was")
    assertEqual(homeMediaBase("http://192.168.1.20:8477", ""), "http://192.168.1.20:8477")
end sub

sub testTheCheckIsInTheApi()
    assertEqual(apiRequest("startLocalCheck"), { body: "", method: "POST", path: "/api/v2/local-checks" })
    assertEqual(apiRequest("confirmLocalCheck", { checkId: "c1" }, {}, { nonce: "n", proof: "p" }).path, "/api/v2/local-checks/c1/confirmation")
end sub

' The check only finds a faster path: a reply that is not what the spec
' says finds none rather than failing the playback it runs for.
sub testAMalformedCheckReplyFindsNothing()
    check = { id: "c1", key: "a2V5", addresses: ["http://192.168.1.20:8477"], expiresAt: "2026-11-13T19:00:00Z" }
    assertEqual(homeCheckOf({ ok: true, status: 201, data: check }), check)
    assertEqual(homeCheckOf({ ok: false, status: 404, data: invalid }), invalid, "refused")
    assertEqual(homeCheckOf({ ok: true, status: 204, data: invalid }), invalid, "an empty body")
    assertEqual(homeCheckOf({ ok: true, status: 200, data: [] }), invalid, "not an object")
    assertEqual(homeCheckOf({ ok: true, status: 200, data: { id: "c1", addresses: [] } }), invalid, "no key")
    assertEqual(homeCheckOf({ ok: true, status: 200, data: { id: "c1", key: "a2V5" } }), invalid, "no addresses")
    assertEqual(homeCheckOf({ ok: true, status: 200, data: { id: "c1", key: "a2V5", addresses: ["http://192.168.1.20:8477", 7] } }).addresses, ["http://192.168.1.20:8477"], "an address that is not text is skipped")
end sub

sub testOnlyAReplyCarryingTheProofConfirms()
    assertTrue(homeProves({ ok: true, status: 200, data: { proof: "ab" } }, "ab"))
    assertTrue(not homeProves({ ok: true, status: 200, data: { proof: "cd" } }, "ab"), "another proof")
    assertTrue(not homeProves({ ok: true, status: 204, data: invalid }, "ab"), "an empty body")
    assertTrue(not homeProves({ ok: true, status: 200, data: {} }, "ab"), "no proof")
    assertTrue(not homeProves({ ok: true, status: 200, data: { proof: 7 } }, "ab"), "a proof that is not text")
    assertTrue(not homeProves({ ok: false, status: 404, data: { proof: "ab" } }, "ab"), "refused")
end sub

' A stream may come from the server's plain-http home address, and carries
' its own authorization.
sub testStreamsCarryTheClientHeadersWithoutTheToken()
    agent = {
        calls: []
        SetCertificatesFile: function(f) : m.calls.Push(f) : return true : end function
        SetHeaders: function(h) : m.headers = h : return true : end function
    }
    app = { GetVersion: function() as string : return "1.4.312" : end function }
    device = { GetModelDisplayName: function() as string : return "Roku Ultra" : end function }
    homeStreamSetup(agent, app, device)
    assertEqual(agent.calls, ["common:/certs/ca-bundle.crt"])
    assertEqual(agent.headers, apiClientHeaders(app, device))
    assertEqual(agent.headers["Authorization"], invalid)
end sub
