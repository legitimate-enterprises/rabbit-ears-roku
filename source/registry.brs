' The registry section the app keeps everything in. A build whose manifest
' sets registry_section, as the screenshot build does, keeps its own, and
' never reads or writes the one the store channel shares with it.
function registrySection() as string
    section = CreateObject("roAppInfo").GetValue("registry_section")
    if section = "" then return "RabbitEars"
    return section
end function

' The app's section; every read and write goes through it.
function registryOpen() as object
    return CreateObject("roRegistrySection", registrySection())
end function

' A flag kept as "1", or no key for off. Reverse order was once kept as
' "true" or "false", and still reads as it was saved.
function registryFlag(value as string) as boolean
    return value = "1" or value = "true"
end function

sub registryWriteFlag(r as object, key as string, flag as boolean)
    if flag then r.Write(key, "1") else r.Delete(key)
end sub

' A profile's sort of one list of a browse screen; its Reverse order is
' the flag at this key + ".reversed".
function registrySortKey(screen as string, profileId as string, view as string) as string
    return "sort." + profileId + "." + screen + "." + view
end function

' The view a Music or YouTube tab last showed on this device.
function registryViewKey(screen as string) as string
    return "media." + screen + ".chip"
end function

' The kinds of library kept for a server, under its trustIdentity.
function registrySectionsKey(identity as string) as string
    return "sections." + identity
end function

' A signed-in adult's own setting on this device: remember or skipPin.
function registryAccountKey(setting as string, accountId as string) as string
    return setting + "." + accountId
end function

' Keys of formats no build reads any more, to delete: grid.<kind>.sort and
' grid.<kind>.chip, and media.<kind>.<view>.sort, all kept for the whole
' device before sorts were kept per profile, so none carries over.
function registryLegacy(keys as object) as object
    legacy = []
    for each key in keys
        parts = key.Split(".")
        if parts[0] = "grid" or (parts[0] = "media" and not (parts.Count() = 3 and parts[2] = "chip")) then legacy.Push(key)
    end for
    return legacy
end function
