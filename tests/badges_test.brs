sub testNoBadgeWhenNothingApplies()
    assertEqual(tileBadges(false, false, false), [])
    assertEqual(tileBadges(invalid, invalid, invalid), [])
end sub

sub testEachBadgeAloneLeavesNoGap()
    assertEqual(tileBadges(true, false, false), ["users.png"])
    assertEqual(tileBadges(false, true, false), ["order.png"])
    assertEqual(tileBadges(false, false, true), ["smart.png"])
end sub

sub testBadgesStackLeftwardFromTheCornerInOneOrder()
    assertEqual(tileBadges(true, false, true), ["users.png", "smart.png"])
    assertEqual(tileBadges(false, true, true), ["order.png", "smart.png"])
    assertEqual(tileBadges(true, true, false), ["users.png", "order.png"])
    assertEqual(tileBadges(true, true, true), ["users.png", "order.png", "smart.png"])
end sub
