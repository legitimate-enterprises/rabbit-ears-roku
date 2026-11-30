sub init()
    readProfile()
    m.tabs = libraryTabs(sectionsRead())
    m.global.observeFieldScoped("libraryVersion", "onLibraryVersion")
    m.global.observeFieldScoped("hideVersion", "onHideChanged")
    m.views = {}
    m.tab = 0
    m.onBar = false
    m.prefErrors = {}
    m.homeErrors = {}
    m.homeList = false
    m.homeRow = -1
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
    m.profile = invalid
    for each p in m.global.me.profiles
        if p.id = m.global.profileId then m.profile = p
    end for
    if m.profile = invalid then m.profile = m.global.me.account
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

sub markBar()
    for i = 0 to m.tabNodes.Count() - 1
        m.tabNodes[i].visible = m.onBar and i = m.barIndex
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
    if not m.top.hasFocus() then return
    if m.onBar then focusBar() else focusPage()
end sub

sub openProfile()
    m.prefs = false
    m.skipMenu = invalid
    m.homeList = false
    m.homeRow = -1
    options = []
    for each label in profileMenu(m.profile.kind = "adult")
        options.Push({ label: label, checked: false, disabled: false })
    end for
    showMenu(m.profile.name, options)
end sub

' Back from Preferences returns to the profile menu, from a skip amount's
' menu or Home's rows to Preferences, and from a Home row's actions to
' Home's rows.
sub openPreferences()
    m.prefs = true
    m.skipMenu = invalid
    m.homeList = false
    m.homeRow = -1
    skips = { forward: playerSkipForward(m.profile), back: playerSkipBack(m.profile) }
    showMenu("Preferences", profilePreferences(libraryHides(m.global.me.profiles, m.profile.id), skips, rememberRead(m.global.me), m.prefErrors))
end sub

' Home's rows, focused on row start, else the first.
sub openHomeRows(start = -1 as integer)
    m.homeList = true
    m.homeRow = -1
    showMenu("Home", profileHomeRows(homeRowsOf(m.profile), m.homeErrors), start)
end sub

' Row i's actions, focused on action start.
sub openHomeActions(i as integer, start = -1 as integer)
    m.homeRow = i
    showMenu(profileHomeRows(homeRowsOf(m.profile))[i].label, profileHomeActions(homeRowsOf(m.profile), i), start)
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
        m.menu.observeFieldScoped("cancelled", "onMenuCancelled")
    end if
    m.menu.heading = heading
    m.menu.start = start
    m.menu.options = options
    m.menu.setFocus(true)
end sub

sub onMenuCancelled()
    if m.homeRow >= 0
        openHomeRows(m.homeRow)
    else if m.skipMenu <> invalid or m.homeList
        openPreferences()
    else if m.prefs
        openProfile()
    else
        closeMenu()
    end if
end sub

sub onProfileChosen(event as object)
    o = m.menu.options[event.getData()]
    label = o.label
    if m.homeRow >= 0
        rows = homeRowsOf(m.profile)
        m.homeSave = profileHomeChange(rows, m.homeRow, label)
        m.homeSave.Append({ kind: rows[m.homeRow].kind, action: event.getData() })
        netCall("setProfilePreferences", { profileId: m.profile.id }, {}, { homeRows: m.homeSave.rows }, "onHomeSaved")
    else if m.homeList
        openHomeActions(event.getData(), 0)
    else if m.skipMenu <> invalid
        m.skipSave = { label: m.skipMenu.label, key: m.skipMenu.key, seconds: o.seconds }
        body = {}
        body.AddReplace(m.skipSave.key, o.seconds)
        netCall("setProfilePreferences", { profileId: m.profile.id }, {}, body, "onSkipSaved")
    else if label = "Switch profile"
        closeMenu()
        m.top.navigate = { to: "WhoView" }
    else if label = "Preferences"
        openPreferences()
    else if label = "Sign out"
        netCall("signOut", {}, {}, invalid, "onSignedOut")
    else if label = "Hide kids' content"
        m.hide = not libraryHides(m.global.me.profiles, m.profile.id)
        body = {}
        body.AddReplace("hideKidsContent", m.hide)
        netCall("setProfilePreferences", { profileId: m.profile.id }, {}, body, "onHideSaved")
    else if label = "Skip forward"
        showMenu(label, profileSkipOptions(playerSkipForward(m.profile)))
        m.skipMenu = { label: label, key: "skipForwardSeconds" }
    else if label = "Skip back"
        showMenu(label, profileSkipOptions(playerSkipBack(m.profile)))
        m.skipMenu = { label: label, key: "skipBackSeconds" }
    else if label = "Home"
        openHomeRows()
    else
        s = rememberRead(m.global.me)
        if label = "Remember profile" then s.remember = not s.remember else s.skipPin = not s.skipPin
        rememberSave(m.global.me, s)
        openPreferences()
    end if
end sub

' The profile keeps the choice, and every tab loads again as the server now
' answers; a failed save leaves the toggle as it was and says why under it.
sub onHideSaved(event as object)
    r = event.getData()
    m.prefErrors.Delete("Hide kids' content")
    if not r.ok
        m.prefErrors["Hide kids' content"] = r.message
        if m.menu <> invalid and m.prefs then openPreferences()
        return
    end if
    who = m.global.me
    for each p in who.profiles
        if p.id = m.profile.id then p.AddReplace("hideKidsContent", m.hide)
    end for
    m.global.me = who
    onHideChanged()
end sub

' The profile keeps the amount, which the player reads, and Preferences
' shows it; a failed save leaves it as it was and says why under it.
sub onSkipSaved(event as object)
    r = event.getData()
    s = m.skipSave
    m.prefErrors.Delete(s.label)
    if r.ok
        who = m.global.me
        for each p in who.profiles
            if p.id = m.profile.id then p.AddReplace(s.key, s.seconds)
        end for
        m.global.me = who
        readProfile()
    else
        m.prefErrors[s.label] = r.message
    end if
    if m.menu <> invalid and m.prefs then openPreferences()
end sub

' The profile keeps the rows as the server now states them and Home asks
' for itself again; the actions stay open on the row where it now is. A
' failed save leaves the rows as they were and says why under that row.
sub onHomeSaved(event as object)
    r = event.getData()
    s = m.homeSave
    m.homeErrors.Delete(s.kind)
    if not r.ok
        m.homeErrors[s.kind] = r.message
        if m.menu <> invalid and m.homeRow >= 0 then openHomeRows(m.homeRow)
        return
    end if
    who = m.global.me
    for each p in who.profiles
        if p.id = m.profile.id then p.AddReplace("homeRows", r.data.homeRows)
    end for
    m.global.me = who
    readProfile()
    v = m.views.Home
    if v <> invalid
        m.page.removeChild(v)
        m.views.Delete("Home")
        if m.tabs[m.tab] = "Home" then show(m.tab)
    end if
    if m.menu <> invalid and m.homeRow >= 0 then openHomeActions(s.index, s.action)
end sub

' Every tab loads again, as when this device's own toggle saved.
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
    if m.menu = invalid then return
    if m.prefs then openPreferences() else openProfile()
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
            return key = "up"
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
