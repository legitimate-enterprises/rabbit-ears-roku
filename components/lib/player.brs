' The player's rules that need no Video node.

' Paused as the viewer left it: the Video node is paused, or a re-decided
' stream is held to pause once it plays.
function playerPaused(state as string, hold as boolean) as boolean
    return state = "paused" or hold
end function

' Whether the Video node's position is the loaded stream's own: it reads 0,
' or the stream before, until this one plays.
function playerStarted(state as string, seconds as double) as boolean
    return (state = "playing" or state = "paused") and seconds > 0
end function

' Where the viewer is, in ms: startMs, the stream's positionMs, until
' playerStarted, when the caller passes invalid.
function playerPositionMs(startMs as dynamic, seconds as double) as integer
    if startMs <> invalid then return startMs
    return Int(seconds * 1000)
end function

' What the router plays from a getUpNext answer: { item, editionId, queue,
' index }. From a playlist, queue holds the rows after the one at index, so
' the answered row is taken from it with the rows after; otherwise it is the
' answered item, or the video, whose channelId plays it as one.
function playerUpNext(answer as object, queue as object, index as dynamic) as object
    n = { item: answer.item, editionId: answer.editionId, queue: [], index: invalid }
    if answer.video <> invalid then n.item = answer.video
    if n.item = invalid then n.item = { id: answer.itemId }
    if answer.index = invalid or index = invalid then return n
    skip = answer.index - index
    if skip < 1 or skip > queue.Count() then return n
    n.item = queue[skip - 1]
    for i = skip to queue.Count() - 1
        n.queue.Push(queue[i])
    end for
    n.index = answer.index
    return n
end function

' The seconds one press of Left moves back.
function playerSkipBack() as integer
    return 10
end function

' The seconds one press of Right moves forward.
function playerSkipForward() as integer
    return 10
end function

' Steps a press moves: one more than the press before when it comes the
' same way within 0.6 s of it, up to six, and never fewer than least, 1
' for an arrow and 3 for Rewind or Fast forward. last is 0 for none.
function playerPressSteps(last as integer, sinceMs as integer, sameWay as boolean, least as integer) as integer
    steps = least
    if sameWay and sinceMs <= 600 and last + 1 > steps then steps = last + 1
    if steps > 6 then steps = 6
    return steps
end function

' The stage, 1 to 4, of a scan by how long its key has been held, or 0
' before it scans; least is 1 for an arrow and 2 for Rewind or Fast forward.
function playerScanStage(heldMs as integer, least as integer) as integer
    if heldMs < 500 then return 0
    stage = 1
    if heldMs >= 2000 then stage = 2
    if heldMs >= 4000 then stage = 3
    if heldMs >= 8000 then stage = 4
    if stage < least then stage = least
    return stage
end function

' The seconds each of a scan's four moves a second covers, by stage; the
' same for everyone, whatever the skip amounts.
function playerScanMove(stage as integer) as integer
    return [0, 10, 30, 60, 150][stage]
end function

function playerScanSpeed(stage as integer) as string
    seconds = playerScanMove(stage) * 4
    if seconds < 60 then return seconds.ToStr() + " s a second"
    return (seconds \ 60).ToStr() + " min a second"
end function

' How far a scrub has moved from where it began, as +13:10.
function playerMoved(seconds as dynamic) as string
    if seconds < 0 then return "-" + formatClock(-seconds)
    return "+" + formatClock(seconds)
end function
