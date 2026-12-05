sub testHomeFirstOnlyCompletesLaunch()
    s = { launched: false, inDialog: false }
    assertEqual(launchBeacons(s, "TabsView"), ["AppLaunchComplete"])
    assertEqual(launchBeacons(s, "details"), [], "after launch")
end sub

sub testViewsBeforeHomeAreOneDialog()
    s = { launched: false, inDialog: false }
    assertEqual(launchBeacons(s, "SignInView"), ["AppDialogInitiate"])
    assertEqual(launchBeacons(s, "LinkView"), [], "still in the dialog")
    assertEqual(launchBeacons(s, "WhoView"), [], "still in the dialog")
    assertEqual(launchBeacons(s, "TabsView"), ["AppDialogComplete", "AppLaunchComplete"])
end sub

sub testWhoIsWatchingAfterLaunchFiresNothing()
    s = { launched: false, inDialog: false }
    launchBeacons(s, "TabsView")
    assertEqual(launchBeacons(s, "WhoView"), [])
    assertEqual(launchBeacons(s, "TabsView"), [])
end sub

function launchStages(s as object) as object
    out = []
    for each r in s.rows
        out.Push(r.stage)
    end for
    return out
end function

sub testWorkFasterThanTheMinimumStillHoldsEachRowForIt()
    p = launchPace()
    s = launchSplash(["account", "home"], 0)
    launchBegin(s, "account", 0)
    launchBegin(s, "home", 10)
    assertTrue(launchHandOff(s), "hands off")
    r = launchStep(s, 20, p)
    assertEqual(r, { did: [], at: p.row }, "the work is done, and the splash has yet to show any of it")
    assertEqual(launchStep(s, p.row - 1, p).did, [], "just short of the minimum")
    assertEqual(launchStep(s, p.row, p), { did: ["ticked 1 of 2"], at: 2 * p.row })
    assertEqual(launchStep(s, 2 * p.row, p), { did: ["ticked 2 of 2"], at: 2 * p.row + p.settle })
    assertTrue(s.covering, "the last tick shows before the splash lifts")
    assertEqual(launchStep(s, 2 * p.row + p.settle, p), { did: ["lifted"], at: -1 })
    assertTrue(not s.covering, "lifted")
end sub

sub testARowWaitsOnWorkSlowerThanTheMinimum()
    p = launchPace()
    s = launchSplash(["account", "home"], 0)
    launchBegin(s, "account", 0)
    assertEqual(launchStep(s, 3 * p.row, p), { did: [], at: -1 }, "only the launch's next report moves it")
    launchBegin(s, "home", 3 * p.row)
    r = launchStep(s, 3 * p.row, p)
    assertEqual(r.did, ["ticked 1 of 2"], "beginning a stage finishes the one before it")
    assertEqual(launchStep(s, 10 * p.row, p).did, [], "Home's work is not done")
    assertTrue(s.covering, "the launch has not handed off")
end sub

sub testAStageNotExpectedGoesInAheadOfTheRowsNotBegun()
    s = launchSplash(["account", "home"], 0)
    assertTrue(launchBegin(s, "account", 0), "began")
    assertTrue(launchBegin(s, "profile", 0), "began")
    assertEqual(launchStages(s), ["account", "profile", "home"])
    assertTrue(not launchBegin(s, "profile", 0), "begun twice is begun once")
    assertEqual(launchStages(s), ["account", "profile", "home"])
end sub

sub testAHandOffDropsTheRowsThatNeverRan()
    p = launchPace()
    s = launchSplash(["account", "home"], 0)
    launchBegin(s, "account", 0)
    launchHandOff(s)
    assertEqual(launchStages(s), ["account"])
    assertTrue(not launchHandOff(s), "handed off once")
    assertTrue(not launchBegin(s, "home", 0), "a stage after the hand-off is nothing")
    assertEqual(launchStep(s, p.row, p).did, ["ticked 1 of 1"])
    assertEqual(launchStep(s, p.row + p.settle, p).did, ["lifted"])
end sub

sub testASplashWithNoRowsShowsForItsMinimum()
    p = launchPace()
    s = launchSplash([], 0)
    assertEqual(launchStep(s, 10 * p.bare, p), { did: [], at: -1 }, "not before the hand-off")
    s = launchSplash([], 0)
    launchHandOff(s)
    assertEqual(launchStep(s, 10, p), { did: [], at: p.bare })
    assertEqual(launchStep(s, p.bare, p).did, ["lifted"])
end sub

sub testPatienceLiftsASplashWhoseHomeNeverLoads()
    p = launchPace()
    s = launchSplash(["account", "home"], 0)
    launchBegin(s, "account", 0)
    assertEqual(launchStep(s, 2 * p.patience, p).did, [], "patience bounds Home's loading alone")
    launchBegin(s, "home", 1000)
    assertEqual(launchStep(s, 1000, p), { did: ["ticked 1 of 2"], at: 1000 + p.patience })
    assertEqual(launchStep(s, 999 + p.patience, p).did, [])
    assertEqual(launchStep(s, 1000 + p.patience, p).did, ["lifted"])
    assertTrue(not launchBegin(s, "profile", 0), "a stage after the lift is nothing")
end sub

sub testTheRowsShowLastDoneCurrentAndNext()
    s = launchSplash(["account", "profile", "home"], 0)
    assertEqual(launchCurrent(s), 0)
    s.ticked = 3
    assertEqual(launchCurrent(s), 2, "the last row stays in the middle slot, ticked")
    assertEqual([launchShade(0, 1), launchShade(1, 1), launchShade(2, 1), launchShade(3, 1)], [0.5, 1.0, 0.4, 0.0])
    assertEqual(launchCurrent(launchSplash([], 0)), -1)
end sub

sub testEachStageHasItsLabel()
    assertEqual(launchLabels(), { account: "Checking your account", profile: "Opening your profile", home: "Getting Home ready" })
end sub

sub testThePaceKeepsASlideWithinItsRow()
    p = launchPace()
    assertTrue(p.slide <= p.row, "slides would overlap")
end sub
