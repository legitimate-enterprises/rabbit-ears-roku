sub testNoBadgeWhenNothingApplies()
    assertEqual(tileBadges(false, false), [])
    assertEqual(tileBadges(invalid, invalid), [])
end sub

sub testEachBadgeAloneLeavesNoGap()
    assertEqual(tileBadges(true, false), ["users.png"])
    assertEqual(tileBadges(false, true), ["smart.png"])
end sub

sub testBadgesStackLeftwardFromTheCornerInOneOrder()
    assertEqual(tileBadges(true, true), ["users.png", "smart.png"])
end sub
