' The artwork loader's bookkeeping, for a server trusted by its pin, whose
' artwork the scene's HTTP agent cannot fetch. files holds the downloaded
' images by url, the least recently used deleted first once their bytes
' pass budget (tmp: is RAM); waiting the urls asked for and not yet begun,
' the newest last and begun first; posters the posters waiting on each url
' queued or in flight, one download per url.

function artNew(budget as integer) as object
    return { budget: budget, bytes: 0, tick: 0, files: {}, waiting: [], posters: {} }
end function

' The file kept for url, or "" after poster joins the wait for it.
function artWant(s as object, url as string, poster as object) as string
    s.tick = s.tick + 1
    kept = s.files[url]
    if kept <> invalid
        kept.used = s.tick
        return kept.file
    end if
    if s.posters[url] = invalid
        s.posters[url] = []
        s.waiting.Push(url)
    end if
    s.posters[url].Push(poster)
    return ""
end function

' The next url to download, newest first, past those whose every poster
' alive(poster) says is gone; "" when none waits.
function artNext(s as object, alive as function) as string
    while s.waiting.Count() > 0
        url = s.waiting.Pop()
        live = []
        for each p in s.posters[url]
            if alive(p) then live.Push(p)
        end for
        if live.Count() > 0
            s.posters[url] = live
            return url
        end if
        s.posters.Delete(url)
    end while
    return ""
end function

' A download of url ended as file of bytes, "" when it failed: { posters,
' to show file, none on failure so they stay clear; evict, files to
' delete }.
function artDone(s as object, url as string, file as string, bytes as integer) as object
    posters = s.posters[url]
    s.posters.Delete(url)
    if posters = invalid then posters = []
    if file = "" then return { posters: [], evict: [] }
    s.tick = s.tick + 1
    s.files[url] = { file: file, bytes: bytes, used: s.tick }
    s.bytes = s.bytes + bytes
    evict = []
    while s.bytes > s.budget
        oldest = ""
        for each u in s.files
            if u <> url and (oldest = "" or s.files[u].used < s.files[oldest].used) then oldest = u
        end for
        if oldest = "" then exit while
        evict.Push(s.files[oldest].file)
        s.bytes = s.bytes - s.files[oldest].bytes
        s.files.Delete(oldest)
    end while
    return { posters: posters, evict: evict }
end function

' The extension a Poster reads a downloaded image by, from its type.
function artExtension(contentType as string) as string
    t = LCase(contentType)
    if Instr(1, t, "png") > 0 then return ".png"
    if Instr(1, t, "webp") > 0 then return ".webp"
    return ".jpg"
end function
