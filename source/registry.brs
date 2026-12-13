' The registry section the app keeps everything in. A build whose manifest
' sets registry_section, as the screenshot build does, keeps its own, and
' never reads or writes the one the store channel shares with it.
function registrySection() as string
    section = CreateObject("roAppInfo").GetValue("registry_section")
    if section = "" then return "RabbitEars"
    return section
end function
