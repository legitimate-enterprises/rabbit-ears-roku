' The local check: a device signed in at the server's public address
' proves it is on the server's own network, then plays as at home, from
' the address that proved it. A check is { url, at }: the address found,
' "" for none, and the second it ran, 0 for never.

' Whether a playback start runs a check first: the server's address is not
' local, and no check ran in the last 10 minutes, whatever it found; the
' server forgets a confirmation after 15.
function homeDue(server as string, home as object, nowSeconds as integer) as boolean
    if apiLocal(server) then return false
    return home.at = 0 or nowSeconds - home.at >= limitSeconds("localCheck")
end function

' The check a startLocalCheck reply r starts, its addresses only those that
' are text; invalid for a reply that is not a check.
function homeCheckOf(r as object) as dynamic
    if not r.ok or Type(r.data) <> "roAssociativeArray" then return invalid
    d = r.data
    if not homeIsText(d.id) or not homeIsText(d.key) or Type(d.addresses) <> "roArray" then return invalid
    addresses = []
    for each a in d.addresses
        if homeIsText(a) then addresses.Push(a)
    end for
    d.addresses = addresses
    return d
end function

' Whether a confirmLocalCheck reply r carries proof.
function homeProves(r as object, proof as string) as boolean
    if not r.ok or Type(r.data) <> "roAssociativeArray" or not homeIsText(r.data.proof) then return false
    return r.data.proof = proof
end function

function homeIsText(value as dynamic) as boolean
    return Type(value) = "roString" or Type(value) = "String"
end function

function homeStreamBase(server as string, home as object, trust as string) as string
    if home.url <> "" then return home.url
    return homeMediaBase(server, trust)
end function

' Where media bytes and subtitles go, which carry no token: a server
' reached with its pin serves them over plain HTTP at the same host and
' port, which the players reach without trusting its certificate.
function homeMediaBase(server as string, trust as string) as string
    if trust = enumTrustModes().pin then return "http://" + server.Mid(8)
    return server
end function

' The Video and Audio nodes' agent: a stream carries its own authorization,
' and the scene's agent would send the device token to a home address that
' is plain http.
function homeStreamAgent() as object
    agent = CreateObject("roHttpAgent")
    homeStreamSetup(agent, CreateObject("roAppInfo"), CreateObject("roDeviceInfo"))
    return agent
end function

' Sets up the stream agent with the stock certificates and the client's
' headers alone, never the token.
sub homeStreamSetup(agent as object, app as object, device as object)
    agent.SetCertificatesFile("common:/certs/ca-bundle.crt")
    agent.SetHeaders(apiClientHeaders(app, device))
end sub
