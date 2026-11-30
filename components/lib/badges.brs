' The marks a tile draws along its art's bottom trailing edge, nearest the
' corner first and in this order always; a mark that does not apply leaves
' no gap. Each is a flag that may be absent.
function tileBadges(shared as dynamic, smart as dynamic) as object
    out = []
    if shared <> invalid and shared then out.Push("users.png")
    if smart <> invalid and smart then out.Push("smart.png")
    return out
end function
