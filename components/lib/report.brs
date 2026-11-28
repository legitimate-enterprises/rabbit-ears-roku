' Errors worth an admin's attention, reported to the server's Logs by
' reportClientErrors. Nothing is kept on the device: entries wait in memory
' for a request that succeeds, and a launch forgets them.

' Whether the failed reply r of op is one to report: an answer the app
' could not read, or a 4xx it did not expect. Out of reach, a timeout and a
' 5xx, which the server logs itself, are not; nor are signing in, a token
' the server forgot, a locked device, a rate limit, and the answers the app
' expects and shows as intended.
function reportWorth(op as string, r as object) as boolean
    if r.ok or r.status <= 0 or r.status >= 500 then return false
    if r.status < 300 then return true
    if r.status < 400 or r.status = 401 or r.status = 429 or apiLocked(r) then return false
    name = LCase(op)
    if { signin: true, createdevicelink: true, polldevicelink: true, reportclienterrors: true }.DoesExist(name) then return false
    ' No watch state yet, Watch together ended, and a PIN missing, wrong or locked.
    if { getwatchstate: 404, getwatchtogether: 404, unlockprofile: 403 }[name] = r.status then return false
    return not (name = "startstationplayback" and r.code = "off_air")
end function

' held waits to be sent and sending is the batch in flight, invalid while
' none is; together they never pass 25, a batch's most. seen keys each
' context and message taken, once per launch, and taken the seconds each
' was taken at, at most 30 an hour, so resends stay well under the
' server's 100 an hour.
function reportState() as object
    return { held: [], sending: invalid, seen: {}, taken: [] }
end function

' Takes e, { context, message, detail }, as an entry of id at the RFC 3339
' time at, scrubbed and bounded to the spec's lengths; false when it is
' left out by the limits above.
function reportTake(state as object, e as object, id as string, at as string, now as integer) as boolean
    recent = []
    for each t in state.taken
        if now - t < 3600 then recent.Push(t)
    end for
    state.taken = recent
    entry = { id: id, at: at, message: reportText(e.message, 1000), context: reportText(e.context, 100) }
    if entry.message = "" then entry.message = "Unknown error"
    if entry.context = "" then entry.context = "unknown"
    key = entry.context + Chr(10) + entry.message
    count = state.held.Count()
    if state.sending <> invalid then count = count + state.sending.Count()
    if count >= 25 or recent.Count() >= 30 or state.seen.DoesExist(key) then return false
    detail = reportText(e.detail, 4000)
    if detail <> "" then entry.AddReplace("detail", detail)
    state.seen[key] = true
    recent.Push(now)
    state.held.Push(entry)
    return true
end function

' The batch to send now, as held moves to sending; invalid with one in
' flight or nothing held.
function reportNext(state as object) as dynamic
    if state.sending <> invalid or state.held.Count() = 0 then return invalid
    state.sending = state.held
    state.held = []
    return state.sending
end function

' After the server answered the batch in flight with status: out of reach
' or a 5xx keeps it, ahead of what was held since and with its ids, for the
' next try; a 204, or a 400, 413 or 429 that would refuse it again, drops it.
sub reportSent(state as object, status as integer)
    if state.sending = invalid then return
    if status <= 0 or status >= 500
        state.sending.Append(state.held)
        state.held = state.sending
    end if
    state.sending = invalid
end sub

' Once the token is cleared or replaced, nothing taken under the last one
' goes with the next, which may be another server or household; the batch
' in flight has its answer ignored. The hourly count stays.
sub reportForget(state as object)
    state.held = []
    state.sending = invalid
    state.seen = {}
end sub

' reportClientErrors' body. app is roAppInfo's major.minor.build and os is
' roDeviceInfo's GetOSVersion().
function reportBody(app as string, os as object, entries as object) as object
    return { appVersion: reportClip(app, 64), osVersion: reportClip("Roku OS " + os.major + "." + os.minor + "." + os.revision, 256), entries: entries }
end function

' A UUIDv7 for the Unix time seconds and millis: 48 bits of milliseconds,
' then the version, and the bits of random, a GetRandomUUID, with the
' variant set whatever they hold.
function reportUuid(seconds as integer, millis as integer, random as string) as string
    ms = seconds * 1000& + millis
    digits = "0123456789abcdef"
    hex = ""
    for i = 1 to 12
        hex = Mid(digits, (ms mod 16) + 1, 1) + hex
        ms = ms \ 16
    end for
    r = LCase(random.Replace("-", ""))
    hex = hex + "7" + Mid(r, 14, 3) + Mid("89ab", (Val(Mid(r, 17, 1), 16) mod 4) + 1, 1) + Mid(r, 18, 15)
    return Left(hex, 8) + "-" + Mid(hex, 9, 4) + "-" + Mid(hex, 13, 4) + "-" + Mid(hex, 17, 4) + "-" + Mid(hex, 21)
end function

' A caught runtime error's number and where it was raised, innermost first.
function reportTrace(e as object) as string
    text = "error " + e.number.ToStr()
    if e.backtrace = invalid then return text
    frames = []
    for i = e.backtrace.Count() - 1 to 0 step -1
        f = e.backtrace[i]
        frames.Push(f.function + " (" + f.filename + ":" + f.line_number.ToStr() + ")")
    end for
    return text + " at " + frames.Join(" < ")
end function

function reportText(text as dynamic, max as integer) as string
    if text = invalid then return ""
    return reportClip(reportScrub(text), max)
end function

' text cut to max characters. A Roku's characters are code points, as the
' server counts; an interpreter counting UTF-16 units may count more, never
' fewer, and a pair cut in two loses its first half.
function reportClip(text as string, max as integer) as string
    if Len(text) <= max then return text
    text = Left(text, max)
    last = Asc(Right(text, 1))
    if last >= &hD800 and last <= &hDBFF then text = Left(text, max - 1)
    return text
end function

' text without credentials: a URL loses its user-info, query and fragment,
' a stream path its key, and a bearer token, any other token-like run and
' an email address are replaced.
function reportScrub(text as string) as string
    out = ""
    url = CreateObject("roRegex", "[a-z][a-z0-9+.-]*://\S+", "i")
    hit = url.Match(text)
    while hit.Count() > 0
        at = Instr(1, text, hit[0])
        out = out + Left(text, at - 1) + reportUrl(hit[0])
        text = Mid(text, at + Len(hit[0]))
        hit = url.Match(text)
    end while
    text = out + text
    ' The server's tokens are 43 characters; an id's 36 are not one.
    rules = [
        ["bearer\s+\S+", "Bearer [redacted]"]
        ["/streams/[^/\s]+", "/streams/[redacted]"]
        ["[a-z0-9_-]{40,}", "[redacted]"]
        ["[a-z0-9._%+-]+@[a-z0-9.-]+\.[a-z]{2,}", "[email]"]
    ]
    for each rule in rules
        text = CreateObject("roRegex", rule[0], "i").ReplaceAll(text, rule[1])
    end for
    return text
end function

function reportUrl(url as string) as string
    scheme = Instr(1, url, "://") + 2
    rest = Mid(url, scheme + 1)
    for each c in ["?", "#"]
        i = Instr(1, rest, c)
        if i > 0 then rest = Left(rest, i - 1)
    end for
    host = rest
    path = ""
    slash = Instr(1, rest, "/")
    if slash > 0
        host = Left(rest, slash - 1)
        path = Mid(rest, slash)
    end if
    parts = host.Split("@")
    return Left(url, scheme) + parts[parts.Count() - 1] + path
end function
