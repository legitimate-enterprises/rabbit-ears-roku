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
    if mode = "pin"
        xfer.SetCertificatesFile(trustFile())
        xfer.EnablePeerVerification(true)
        xfer.EnableHostVerification(false)
    else if mode = "first"
        xfer.EnablePeerVerification(false)
        xfer.EnableHostVerification(false)
    else
        xfer.SetCertificatesFile("common:/certs/ca-bundle.crt")
    end if
end sub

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
    if code = -77 then return "bug"
    if code = -6 or code = -7 or code = -28 then return "lost"
    if mode = "pin" and (code = -60 or code = -35) then return "lost"
    return ""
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
