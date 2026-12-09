' Dismiss on the details views: it ends a title's progress without
' marking it unwatched. The view's onMarked reads the state again.

sub dismiss(item as object)
    netCall("dismissWatchState", { profileId: m.global.profileId, itemId: item.id }, {}, invalid, "onMarked")
end sub
