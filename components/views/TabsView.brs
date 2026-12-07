sub init()
    readProfile()
    m.tabs = libraryTabs(sectionsRead())
    m.global.observeFieldScoped("libraryVersion", "onLibraryVersion")
    m.global.observeFieldScoped("hideVersion", "onHideChanged")
    m.views = {}
    m.tab = 0
    m.onBar = false
    m.top.observeField("focusedChild", "onFocus")
    m.global.observeFieldScoped("serverName", "onServerName")
    m.global.observeFieldScoped("me", "onMe")
    m.page = m.top.CreateChild("Group")
    m.bar = m.top.CreateChild("Group")
    show(0)
    loadLibraries()
end sub

' A view the router dropped stops listening.
sub onLibraryVersion()
    if uiDetached() then m.global.unobserveFieldScoped("libraryVersion") else loadLibraries()
end sub

sub loadLibraries()
    netLoad("list", { op: "listLibraries", params: {}, query: {} }, "onLibraries")
end sub

' A failed answer keeps the tabs as they are. The tab shown stays unless its
' library is gone, and then Home takes its place.
sub onLibraries(event as object)
    r = event.getData()
    if not r.ok then return
    kinds = []
    for each l in r.data
        kinds.Push(l.kind)
    end for
    sectionsSave(kinds)
    tabs = libraryTabs(kinds)
    if FormatJson(tabs) = FormatJson(m.tabs) then return
    shown = m.tabs[m.tab]
    old = m.tabs.Count()
    m.tabs = tabs
    ' The profile sits after the last tab on the bar.
    if m.barIndex <> invalid
        if m.barIndex >= old or m.barIndex > tabs.Count() then m.barIndex = tabs.Count()
    end if
    m.tab = 0
    for i = 0 to tabs.Count() - 1
        if tabs[i] = shown then m.tab = i
    end for
    show(m.tab)
    if m.onBar then focusBar() else focusPage()
end sub

sub readProfile()
    m.profile = profileActive(m.global.me, m.global.profileId)
end sub

' The bar follows the profile's name and color as the household changes;
' signing out empties me.
sub onMe()
    if uiDetached()
        m.global.unobserveFieldScoped("me")
    else if m.global.me.profiles <> invalid
        readProfile()
        drawBar()
    end if
end sub

sub onServerName()
    if uiDetached() then m.global.unobserveFieldScoped("serverName") else drawBar()
end sub

' The bar's own focus: a ring around the tab or the profile while the bar
' has it.
sub drawBar()
    uiClear(m.bar)
    uiImage(m.bar, "brand.png", 96, 64, 40, 40)
    brand = brandLabel(m.bar, m.global.server, 150, 66, 480)
    x = 150 + brand.boundingRect().width + 64
    m.tabNodes = []
    for each t in uiTabs(m.bar, m.tabs, m.tab, x, 66, 40)
        m.tabNodes.Push(t.ring)
    end for
    profile = m.profile
    name = uiLabel(m.bar, profile.name, 26, true, "sub", 0, 74)
    nameW = name.boundingRect().width
    name.translation = [1920 - 96 - nameW, 74]
    ax = 1920 - 96 - nameW - 14 - 52
    uiImage(m.bar, "disc.png", ax, 62, 52, 52, formatProfileColor(profile.color))
    initial = uiLabel(m.bar, UCase(Left(profile.name, 1)), 26, true, "text", ax, 62)
    initial.width = 52
    initial.height = 52
    initial.horizAlign = "center"
    initial.vertAlign = "center"
    uiAvatar(m.bar, profile, ax, 62, 52)
    m.tabNodes.Push(uiRing(m.bar, ax, 62, 1920 - 96 - ax, 52))
    ' Music draws its now-playing chip in the bar, left of the profile.
    if m.views.Music <> invalid then m.views.Music.chipRight = ax - 32
    markBar()
end sub

' The ring leaves with focus, as to the Join banner.
sub markBar()
    for i = 0 to m.tabNodes.Count() - 1
        m.tabNodes[i].visible = m.onBar and i = m.barIndex and m.top.isInFocusChain()
    end for
end sub

sub show(i as integer)
    m.tab = i
    for each name in m.views
        m.views[name].visible = false
    end for
    key = m.tabs[i]
    v = m.views[key]
    if v = invalid
        if key = "Home"
            v = CreateObject("roSGNode", "HomeView")
        else if key = "Search"
            v = CreateObject("roSGNode", "SearchView")
        else if key = "Music" or key = "YouTube"
            v = CreateObject("roSGNode", "MediaView")
            v.params = { kind: LCase(key) }
        else
            v = CreateObject("roSGNode", "GridView")
            v.params = { kind: { TV: "show", Movies: "movie" }[key] }
        end if
        v.observeFieldScoped("navigate", "onNavigate")
        m.page.appendChild(v)
        m.views[key] = v
    end if
    v.visible = true
    drawBar()
end sub

sub onNavigate(event as object)
    m.top.navigate = event.getData()
end sub

sub focusPage()
    m.onBar = false
    markBar()
    m.views[m.tabs[m.tab]].setFocus(true)
end sub

sub focusBar()
    m.onBar = true
    m.barIndex = m.tab
    m.bar.setFocus(true)
    markBar()
end sub

sub onFocus()
    markBar()
    if not m.top.hasFocus() then return
    if m.homeShown <> invalid
        preferencesClosed()
        return
    end if
    if m.onBar then focusBar() else focusPage()
end sub

' The profile menu, focused on entry start, else the first.
sub openProfile(start = -1 as integer)
    options = []
    for each label in profileMenu(m.profile.kind = "adult")
        options.Push({ label: label, checked: false, disabled: false })
    end for
    showMenu(m.profile.name, options, start)
end sub

' Back from Preferences returns to the profile menu on Preferences, its
' second entry; Home asks for itself again if its rows changed there.
sub preferencesClosed()
    if FormatJson(homeRowsOf(m.profile)) <> m.homeShown
        v = m.views.Home
        if v <> invalid
            m.page.removeChild(v)
            m.views.Delete("Home")
            if m.tabs[m.tab] = "Home" then show(m.tab)
        end if
    end if
    m.homeShown = invalid
    openProfile(1)
end sub

function homeRowsOf(profile as object) as object
    if profile.homeRows = invalid then return []
    return profile.homeRows
end function

sub showMenu(heading as string, options as object, start = -1 as integer)
    if m.menu = invalid
        m.menu = m.top.CreateChild("OptionMenu")
        m.menu.translation = [1920 - 96 - 660, 130]
        m.menu.observeFieldScoped("chosen", "onProfileChosen")
        m.menu.observeFieldScoped("cancelled", "closeMenu")
    end if
    m.menu.heading = heading
    m.menu.start = start
    m.menu.options = options
    m.menu.setFocus(true)
end sub

sub onProfileChosen(event as object)
    label = m.menu.options[event.getData()].label
    if label = "Switch profile"
        closeMenu()
        m.top.navigate = { to: "WhoView" }
    else if label = "Preferences"
        ' The bar keeps the profile's ring for the menu to reopen under.
        m.homeShown = FormatJson(homeRowsOf(m.profile))
        m.top.removeChild(m.menu)
        m.menu = invalid
        m.top.navigate = { to: "details", view: "PreferencesView" }
    else if label = "Sign out"
        netCall("signOut", {}, {}, invalid, "onSignedOut")
    end if
end sub

' Every tab loads again, as when Preferences saved Hide kids' content.
sub onHideChanged()
    if uiDetached()
        m.global.unobserveFieldScoped("hideVersion")
        return
    end if
    for each name in m.views
        m.page.removeChild(m.views[name])
    end for
    m.views = {}
    show(m.tab)
    if m.menu <> invalid then openProfile()
end sub

sub closeMenu()
    m.top.removeChild(m.menu)
    m.menu = invalid
    focusBar()
end sub

function onKeyEvent(key as string, press as boolean) as boolean
    if not press then return false
    if m.onBar
        if key = "left" and m.barIndex > 0
            m.barIndex = m.barIndex - 1
        else if key = "right" and m.barIndex < m.tabs.Count()
            m.barIndex = m.barIndex + 1
        else if key = "down" or (key = "OK" and m.barIndex < m.tabs.Count())
            focusPage()
            return true
        else if key = "OK"
            openProfile()
            return true
        else if key = "back" and m.tab <> 0
            show(0)
            focusPage()
            return true
        else
            ' Up goes on to the Join banner above the bar.
            return false
        end if
        if m.barIndex < m.tabs.Count() then show(m.barIndex)
        markBar()
        return true
    end if
    if key = "up"
        focusBar()
        return true
    end if
    ' Back climbs one level: a tab returns to Home, Home leaves the app.
    if key = "back" and m.tab <> 0
        show(0)
        focusPage()
        return true
    end if
    return false
end function
