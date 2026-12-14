' Roku's launch timer: AppLaunchComplete once home first shows, and every
' view before it (sign-in, Link a TV, Who's watching, a retry) inside one
' AppDialogInitiate and AppDialogComplete pair, so the viewer's time there
' is not counted as launch.

' The beacons that showing view fires, in order. state is { launched,
' inDialog } and is updated in place.
function launchBeacons(state as object, view as string) as object
    if state.launched then return []
    if view <> "TabsView"
        if state.inDialog then return []
        state.inDialog = true
        return ["AppDialogInitiate"]
    end if
    state.launched = true
    if not state.inDialog then return ["AppLaunchComplete"]
    state.inDialog = false
    return ["AppDialogComplete", "AppLaunchComplete"]
end function

' The splash over a launch. The launch runs as fast as it can and reports
' each stage; the splash ticks a row only once its work is done and it has
' been the current row for the pace's row, and lifts once the launch has
' handed off and every row shows ticked. Times are ms on one clock.

' The splash's timings, in ms, all here for tuning.
function launchPace() as object
    return {
        ' The least time a row is the current one, its slide included.
        row: 200
        ' A row's slide up one slot; no longer than row, or slides overlap.
        slide: 150
        ' The name, server and rows fading in under the logo.
        fadeIn: 250
        ' The splash's fade out over the screen beneath.
        fadeOut: 300
        ' How long the last tick shows before the splash lifts.
        settle: 150
        ' The least time a splash with no rows shows, as before sign-in.
        bare: 600
        ' The longest the splash covers Home's loading; past it Home shows as it is.
        patience: 15000
    }
end function

' Where and as large as splash_fhd.png draws the logo, so Roku's own splash
' hands over to the app's without a jump.
function launchLogo() as object
    return { x: 840, y: 420, w: 240, h: 240 }
end function

' Each stage's row, by stage: the work a launch names on its splash.
function launchLabels() as object
    return { account: "Checking your account", profile: "Opening your profile", home: "Getting Home ready" }
end function

' A splash up at nowMs over a launch expected to run stages. ticked rows
' show ticked; the row after them is the current one, since since.
function launchSplash(stages as object, nowMs as integer) as object
    rows = []
    for each stage in stages
        rows.Push({ stage: stage, begun: false, done: false })
    end for
    return { rows: rows, ticked: 0, handedOff: false, covering: true, started: nowMs, since: nowMs, browsed: -1 }
end function

' The work of stage has started, so all begun before it is done. A stage
' not expected goes in ahead of the rows not yet begun. False when nothing
' changes: a stage begun before, or one after the hand-off.
function launchBegin(s as object, stage as string, nowMs as integer) as boolean
    if not s.covering or s.handedOff then return false
    for each r in s.rows
        if r.stage = stage and r.begun then return false
    end for
    rows = []
    placed = false
    for each r in s.rows
        if not placed and not r.begun
            rows.Push({ stage: stage, begun: true, done: false })
            placed = true
        end if
        r.done = r.begun
        if r.stage <> stage then rows.Push(r)
    end for
    if not placed then rows.Push({ stage: stage, begun: true, done: false })
    s.rows = rows
    ' Patience bounds Home's loading alone; the work before it ends in an answer of its own.
    if stage = "home" then s.browsed = nowMs
    return true
end function

' The launch has reached the screen it opens on: rows only expected never
' ran and are dropped. False after the first.
function launchHandOff(s as object) as boolean
    if not s.covering or s.handedOff then return false
    s.handedOff = true
    launchEnd(s)
    return true
end function

sub launchEnd(s as object)
    rows = []
    for each r in s.rows
        if r.begun
            r.done = true
            rows.Push(r)
        end if
    end for
    s.rows = rows
end sub

' Takes the splash as far as nowMs allows. did lists what happened, as
' "ticked 1 of 2" and "lifted"; at is when to step again, -1 when only the
' launch's next report can move it.
function launchStep(s as object, nowMs as integer, pace as object) as object
    did = []
    deadline = -1
    if s.browsed >= 0 then deadline = s.browsed + pace.patience
    while s.covering
        if deadline >= 0 and nowMs >= deadline
            launchEnd(s)
            s.covering = false
            did.Push("lifted")
        else if s.ticked < s.rows.Count() and s.rows[s.ticked].done
            due = s.since + pace.row
            if nowMs < due
                if deadline >= 0 and deadline < due then due = deadline
                return { did: did, at: due }
            end if
            s.ticked = s.ticked + 1
            s.since = nowMs
            did.Push("ticked " + s.ticked.ToStr() + " of " + s.rows.Count().ToStr())
        else if s.handedOff and s.ticked = s.rows.Count()
            due = s.since + pace.settle
            if s.rows.Count() = 0 then due = s.started + pace.bare
            if nowMs < due then return { did: did, at: due }
            s.covering = false
            did.Push("lifted")
        else
            return { did: did, at: deadline }
        end if
    end while
    return { did: did, at: -1 }
end function

' The row in the middle slot; the last stays there, ticked, until the
' splash lifts. -1 with no rows.
function launchCurrent(s as object) as integer
    if s.ticked < s.rows.Count() then return s.ticked
    return s.rows.Count() - 1
end function

' The opacity of row index around the current one: the last done dimmed,
' the next dimmer, and the rest out of their slots.
function launchShade(index as integer, current as integer) as float
    if index = current then return 1.0
    if index = current - 1 then return 0.5
    if index = current + 1 then return 0.4
    return 0.0
end function
