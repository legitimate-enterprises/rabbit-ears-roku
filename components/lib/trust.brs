' A server is its id and its certificate; its address is a hint. A base is
' reached in one of three modes: "" with the stock CA bundle, as a public
' https server or a plain HTTP one; "pin", trusting only the server's own
' certificate, held in trustFile, as a server on this network; "first",
' verifying nothing, only for the sign-in that returns the certificate.

' Rewritten from the registry at every launch before any request: a
' missing file fails a request only when it is made, as code -77.
function trustFile() as string
    return "tmp:/server.pem"
end function

' The certificate names no host, so the host is never checked against it.
sub trustSetup(xfer as object, mode as string)
    if mode = enumTrustModes().pin
        xfer.SetCertificatesFile(trustFile())
        xfer.EnablePeerVerification(true)
        xfer.EnableHostVerification(false)
    else if mode = enumTrustModes().first
        xfer.EnablePeerVerification(false)
        xfer.EnableHostVerification(false)
    else
        xfer.SetCertificatesFile("common:/certs/ca-bundle.crt")
    end if
end sub

' What sign-in says when the server sent no key to check it by.
function trustRefusedNotice() as string
    return "This server didn't confirm its identity, so nothing was kept. Update the server, then try again."
end function

' The failure of a check whose key the server at status did not prove.
function trustUnconfirmed(status as integer) as object
    return { ok: false, status: status, data: invalid, code: enumAppErrors().trust, message: "This server's identity couldn't be confirmed, so nothing was kept. Try again." }
end function

' Whether base is a Rabbit Ears server: its health, asked in mode with no
' token, as an apiResult; no answer within waitMs is a timeout, -28.
function trustHealth(base as string, mode as string, waitMs as integer) as object
    xfer = CreateObject("roUrlTransfer")
    port = CreateObject("roMessagePort")
    xfer.SetMessagePort(port)
    xfer.SetUrl(base + apiRequest("getHealth").path)
    trustSetup(xfer, mode)
    xfer.AddHeader("Accept", "application/json")
    msg = invalid
    if xfer.AsyncGetToString() then msg = Wait(waitMs, port)
    if Type(msg) <> "roUrlEvent"
        xfer.AsyncCancel()
        return apiResult(limitCode("timeout"), "")
    end if
    return apiResult(msg.GetResponseCode(), msg.GetString())
end function

' The headers of a request to the server reached in mode: the client's,
' and the token, which nothing reached on first use, before the
' certificate is known, gets.
function trustHeaders(app as object, device as object, token as string, mode as string) as object
    headers = apiClientHeaders(app, device)
    if token <> "" and mode <> enumTrustModes().first then headers["Authorization"] = "Bearer " + token
    return headers
end function

' { serverId, certificate } from a Me's serverKey; invalid when it has none.
function trustKey(me as dynamic) as dynamic
    if Type(me) <> "roAssociativeArray" or Type(me.serverKey) <> "roAssociativeArray" then return invalid
    id = serverString(me.serverKey.serverId)
    pem = serverString(me.serverKey.certificate)
    if not apiId(id) or Instr(1, pem, "-----BEGIN CERTIFICATE-----") = 0 then return invalid
    return { serverId: id, certificate: pem }
end function

' What a request's code says of the base asked in mode: "lost" when it is
' out of reach (no such host -6, refused or no route -7, timed out -28)
' or, asked with the pin, presents another certificate (-60) or none
' (-35); "bug" for a missing certificate file (-77); "" for anything
' else, every HTTP status among them.
function trustLost(code as integer, mode as string) as string
    if code = limitCode("noCertFile") then return "bug"
    if code = limitCode("noHost") or code = limitCode("refused") or code = limitCode("timeout") then return "lost"
    if mode = enumTrustModes().pin and (code = limitCode("caCert") or code = limitCode("handshake")) then return "lost"
    return ""
end function

' Whether a request trustLost found lost looks for the server: only one
' signed in to a server whose certificate is kept, which names it.
function trustRediscovers(lost as string, cert as string, token as string) as boolean
    return lost = "lost" and cert <> "" and token <> ""
end function

' Whether a sign-in at base in mode checks the server's key before
' keeping anything: on first use, or at a plain HTTP base it then moves
' to https, when the server gave a key.
function trustChecks(key as dynamic, mode as string, base as string) as boolean
    return key <> invalid and (mode = enumTrustModes().first or serverPlain(base))
end function

' Whether a sign-in in mode whose key was not checked, or failed its check,
' is kept: never on first use, which verified nothing.
function trustKeepsUnchecked(mode as string) as boolean
    return mode <> enumTrustModes().first
end function

' Whether a health reply, asked with the pin, names the server id.
function trustSame(r as object, id as string) as boolean
    return id <> "" and r.ok and Type(r.data) = "roAssociativeArray" and serverString(r.data.serverId) = id
end function

' The https base a plain HTTP session moves to once its Me carries the
' server's key, at the same host and port; "" to stay.
function trustUpgrade(base as string, key as dynamic) as string
    if key = invalid or not serverPlain(base) then return ""
    return "https://" + base.Mid(7)
end function

' Whether a stored hint is a public https address, reached with the stock
' bundle: one that rediscovery leaves stored, using what it found for now.
function trustPublic(hint as string, pinned as boolean) as boolean
    return LCase(Left(hint, 8)) = "https://" and not pinned
end function

' Whether a request that failed as lost, begun when rediscovery had run
' gen times, starts a run now: none is running, and none ran since it
' began, so a run that failed is not repeated by the requests it failed.
function trustRuns(since as integer, gen as integer, running as boolean) as boolean
    return not running and since = gen
end function

' What queued writes, kept answers and known sections are filed under: the
' server's id once known, so a new address keeps them; else its base.
function trustIdentity(server as string, serverId as string) as string
    if serverId <> "" then return serverId
    return server
end function
