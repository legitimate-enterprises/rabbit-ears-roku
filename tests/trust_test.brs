function me(key as dynamic) as object
    x = { device: {}, account: {}, activeProfileId: uid(1), profiles: [] }
    if key <> invalid then x.serverKey = key
    return x
end function

function pem() as string
    return "-----BEGIN CERTIFICATE-----" + Chr(10) + "MIIB" + Chr(10) + "-----END CERTIFICATE-----" + Chr(10)
end function

sub testTheKeyComesFromMe()
    key = { serverId: uid(9), spkiSha256: string(64, "a"), certificate: pem() }
    assertEqual(trustKey(me(key)), { serverId: uid(9), certificate: pem() })
    assertEqual(trustKey(me(invalid)), invalid, "an older server's Me")
    assertEqual(trustKey(me({ serverId: uid(9) })), invalid, "no certificate")
    assertEqual(trustKey(me({ serverId: "nine", certificate: pem() })), invalid, "not an id")
    assertEqual(trustKey(me({ serverId: uid(9), certificate: "x" })), invalid, "not a certificate")
    assertEqual(trustKey(invalid), invalid, "no Me")
end sub

' Each records the calls a transfer was set up with.
function fakeTransfer() as object
    return {
        calls: []
        SetCertificatesFile: function(f) : m.calls.Push("file " + f) : return true : end function
        EnablePeerVerification: function(on) : m.calls.Push("peer " + on.ToStr()) : end function
        EnableHostVerification: function(on) : m.calls.Push("host " + on.ToStr()) : end function
    }
end function

sub testEachModeSetsUpATransfer()
    x = fakeTransfer()
    trustSetup(x, "pin")
    assertEqual(x.calls, ["file tmp:/server.pem", "peer true", "host false"], "only the server's certificate, no host name")
    x = fakeTransfer()
    trustSetup(x, "first")
    assertEqual(x.calls, ["peer false", "host false"], "any certificate")
    x = fakeTransfer()
    trustSetup(x, "")
    assertEqual(x.calls, ["file common:/certs/ca-bundle.crt"], "the stock bundle alone, as a public server always was")
end sub

sub testUnreachableOrAnotherKeyTriggersRediscovery()
    for each code in [-6, -7, -28]
        assertEqual(trustLost(code, "pin"), "lost", code.ToStr())
        assertEqual(trustLost(code, ""), "lost", code.ToStr() + " at a public address")
    end for
    assertEqual(trustLost(-60, "pin"), "lost", "another certificate at the hint")
    assertEqual(trustLost(-35, "pin"), "lost", "no TLS at the hint")
    assertEqual(trustLost(-60, ""), "", "a public certificate problem is not ours to route around")
    assertEqual(trustLost(-77, "pin"), "bug", "the file is missing")
end sub

sub testAnHttpErrorFromTheRightServerIsNoTrigger()
    for each code in [200, 401, 403, 404, 429, 500, 502, 503]
        assertEqual(trustLost(code, "pin"), "", code.ToStr())
    end for
end sub

sub testACandidateMustNameTheStoredServer()
    ok = apiResult(200, FormatJson({ status: "ok", serverId: uid(9) }))
    assertTrue(trustSame(ok, uid(9)), "the stored id")
    assertTrue(not trustSame(ok, uid(8)), "another server")
    assertTrue(not trustSame(apiResult(200, FormatJson({ status: "ok" })), uid(9)), "an older server, no id")
    assertTrue(not trustSame(apiResult(-60, ""), uid(9)), "another certificate")
    assertTrue(not trustSame(ok, ""), "no id stored")
end sub

sub testAPlainSessionMovesToHttpsAtTheSamePort()
    key = trustKey(me({ serverId: uid(9), certificate: pem() }))
    assertEqual(trustUpgrade("http://192.168.1.20:8477", key), "https://192.168.1.20:8477")
    assertEqual(trustUpgrade("http://192.168.1.20:9000", key), "https://192.168.1.20:9000")
    assertEqual(trustUpgrade("http://192.168.1.20:8477", invalid), "", "an older server stays")
    assertEqual(trustUpgrade("https://192.168.1.20:8477", key), "", "already https")
    assertEqual(trustUpgrade("https://media.example.com", key), "", "a public server")
end sub

sub testOnlyALanHintIsReplacedDurably()
    assertTrue(trustPublic("https://media.example.com", false), "public: the address stays stored")
    assertTrue(not trustPublic("https://192.168.1.20:8477", true), "kept with the pin: replaced")
    assertTrue(not trustPublic("http://192.168.1.20:8477", false), "plain HTTP: replaced")
end sub

sub testRediscoveryRunsOnceForTheRequestsAWaitFailed()
    assertTrue(trustRuns(3, 3, false), "nothing ran since the request began")
    assertTrue(not trustRuns(3, 3, true), "one is running: never two at once")
    assertTrue(not trustRuns(3, 4, false), "one ran since: its answer stands, no loop")
end sub

sub testQueuedWritesFollowTheServerNotItsAddress()
    assertEqual(trustIdentity("https://192.168.1.20:8477", uid(9)), uid(9))
    assertEqual(trustIdentity("https://media.example.com", ""), "https://media.example.com", "before its id is known")
end sub

function fakeApp() as object
    return { GetVersion: function() as string : return "1.4.312" : end function }
end function

function fakeDevice() as object
    return { GetModelDisplayName: function() as string : return "Roku Ultra" : end function }
end function

' Nothing reached on first use, before the certificate is known, gets the token.
sub testEveryRequestCarriesTheClientAndTheTokenOnlyOnceTrusted()
    h = trustHeaders(fakeApp(), fakeDevice(), "t0k", "pin")
    assertEqual([h["X-Client-Version"], h["X-Device-Model"], h["Authorization"]], ["1.4.312", "Roku Ultra", "Bearer t0k"])
    assertEqual(trustHeaders(fakeApp(), fakeDevice(), "t0k", "")["Authorization"], "Bearer t0k", "a public server")
    assertEqual(trustHeaders(fakeApp(), fakeDevice(), "t0k", "first")["Authorization"], invalid, "first use")
    assertEqual(trustHeaders(fakeApp(), fakeDevice(), "", "pin").Count(), 2, "signed out")
end sub

sub testOnlyASignedInServerWithAKeptCertificateIsLookedFor()
    assertTrue(trustRediscovers("lost", pem(), "t0k"))
    assertTrue(not trustRediscovers("", pem(), "t0k"), "an answer")
    assertTrue(not trustRediscovers("bug", pem(), "t0k"), "a missing file")
    assertTrue(not trustRediscovers("lost", "", "t0k"), "no certificate names it")
    assertTrue(not trustRediscovers("lost", pem(), ""), "signed out")
end sub

' Sign-in on first use keeps nothing until the server's key checks out.
sub testSignInOnFirstUseKeepsNothingUntilTheKeyChecksOut()
    key = { serverId: uid(9), certificate: pem() }
    assertTrue(trustChecks(key, "first", "https://192.168.1.20:8477"), "first use checks the key")
    assertTrue(not trustChecks(invalid, "first", "https://192.168.1.20:8477"), "no key to check")
    assertTrue(not trustKeepsUnchecked("first"), "so first use keeps nothing, and neither does a failed check")
    assertTrue(trustChecks(key, "", "http://192.168.1.20:8477"), "a plain base checks before it moves to https")
    assertTrue(not trustChecks(key, "", "https://media.example.com"), "a public server")
    assertTrue(not trustChecks(key, "pin", "https://192.168.1.20:8477"), "one already pinned")
    assertTrue(trustKeepsUnchecked(""), "a plain base whose check failed stays as it was")
    assertTrue(trustKeepsUnchecked("pin"))
end sub

sub testTheTwoWaysAnIdentityFailsSayWhatToDo()
    assertEqual(trustRefusedNotice(), "This server didn't confirm its identity, so nothing was kept. Update the server, then try again.")
    r = trustUnconfirmed(200)
    assertEqual([r.ok, r.status, r.code, r.message], [false, 200, "trust", "This server's identity couldn't be confirmed, so nothing was kept. Try again."])
end sub
