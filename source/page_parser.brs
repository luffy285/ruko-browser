function parsePage(html as String, baseUrl as String, maxWidth as Integer, font as Object) as Object
    scriptRegex = CreateObject("roRegex", "<script[^>]*>.*?</script\s*>", "is")
    styleRegex = CreateObject("roRegex", "<style[^>]*>.*?</style\s*>", "is")
    commentRegex = CreateObject("roRegex", "<!--.*?-->", "is")
    html = scriptRegex.ReplaceAll(html, " ")
    html = styleRegex.ReplaceAll(html, " ")
    html = commentRegex.ReplaceAll(html, " ")

    lowerHtml = LCase(html)
    bodyStart = Instr(1, lowerHtml, "<body")
    if bodyStart > 0
        bodyContentStart = Instr(bodyStart, html, ">")
        bodyEnd = Instr(bodyContentStart + 1, lowerHtml, "</body")
        if bodyContentStart > 0 and bodyEnd > bodyContentStart
            html = Mid(html, bodyContentStart + 1, bodyEnd - bodyContentStart - 1)
        end if
    end if

    segments = []
    textBuffer = ""
    anchorText = ""
    anchorUrl = ""
    inAnchor = false
    inForm = false
    inVideo = false
    formAction = baseUrl
    formMethod = "get"
    position = 1
    htmlLength = html.Len()

    while position <= htmlLength and segments.Count() < 4000
        if Mid(html, position, 1) = "<"
            tagEnd = Instr(position, html, ">")
            if tagEnd = 0
                if inAnchor
                    anchorText = anchorText + Mid(html, position)
                else
                    textBuffer = textBuffer + Mid(html, position)
                end if
                exit while
            end if

            tag = Mid(html, position, tagEnd - position + 1)
            tagName = getTagName(tag)
            isClosing = Left(LCase(tag), 2) = "</"

            if tagName = "form" and not isClosing
                formActionValue = getAttribute(tag, "action")
                if formActionValue <> ""
                    resolvedAction = resolvePageLink(baseUrl, cleanPageText(formActionValue))
                    if resolvedAction <> ""
                        formAction = resolvedAction
                    else
                        formAction = baseUrl
                    end if
                else
                    formAction = baseUrl
                end if
                formMethod = LCase(getAttribute(tag, "method"))
                if formMethod = ""
                    formMethod = "get"
                end if
                inForm = true
            else if tagName = "form" and isClosing
                inForm = false
            else if tagName = "video" and not isClosing
                inVideo = true
                appendTextSegment(segments, textBuffer)
                textBuffer = ""
                mediaUrl = resolvePageLink(baseUrl, cleanPageText(getAttribute(tag, "src")))
                if mediaUrl <> ""
                    addMediaSegment(segments, "video", mediaUrl, "Play video")
                end if
            else if tagName = "video" and isClosing
                inVideo = false
            else if tagName = "source" and inVideo and not isClosing
                appendTextSegment(segments, textBuffer)
                textBuffer = ""
                mediaUrl = resolvePageLink(baseUrl, cleanPageText(getAttribute(tag, "src")))
                if mediaUrl <> ""
                    if classifyMediaUrl(mediaUrl) = "video"
                        addMediaSegment(segments, "video", mediaUrl, "Play video")
                    end if
                end if
            else if tagName = "img" and not isClosing
                appendTextSegment(segments, textBuffer)
                textBuffer = ""
                mediaUrl = resolvePageLink(baseUrl, cleanPageText(getAttribute(tag, "src")))
                if mediaUrl <> ""
                    label = cleanPageText(getAttribute(tag, "alt"))
                    if label = ""
                        label = "Open image"
                    else
                        label = "Image: " + label
                    end if
                    addMediaSegment(segments, "image", mediaUrl, label)
                end if
            else if tagName = "input" and inForm and not isClosing
                appendTextSegment(segments, textBuffer)
                textBuffer = ""
                inputType = LCase(getAttribute(tag, "type"))
                if inputType = "" or inputType = "text" or inputType = "search" or inputType = "url" or inputType = "email" or inputType = "tel" or inputType = "number"
                    fieldName = getAttribute(tag, "name")
                    fieldLabel = getAttribute(tag, "placeholder")
                    if fieldName = ""
                        fieldName = fieldLabel
                    end if
                    if fieldLabel = ""
                        fieldLabel = fieldName
                    end if
                    if fieldName <> ""
                        if formMethod = "get"
                            segments.Push({
                                kind: "form",
                                text: "Enter " + fieldLabel,
                                url: "",
                                formAction: formAction,
                                formMethod: formMethod,
                                fieldName: fieldName,
                                fieldValue: getAttribute(tag, "value")
                            })
                        else
                            appendTextSegment(segments, "This " + formMethod + " form is not supported.")
                        end if
                    end if
                end if
            else if tagName = "a" and not isClosing and not inAnchor
                appendTextSegment(segments, textBuffer)
                textBuffer = ""
                anchorText = ""
                anchorUrl = getHref(tag)
                inAnchor = true
            else if tagName = "a" and isClosing and inAnchor
                linkText = cleanPageText(anchorText)
                resolved = resolvePageLink(baseUrl, cleanPageText(anchorUrl))
                if linkText <> "" and resolved <> ""
                    kind = classifyMediaUrl(resolved)
                    if kind = ""
                        kind = "link"
                    end if
                    segments.Push({kind: kind, text: linkText, url: resolved})
                else
                    textBuffer = textBuffer + anchorText
                end if
                anchorText = ""
                anchorUrl = ""
                inAnchor = false
            else if inAnchor
                if isBlockTag(tagName)
                    anchorText = anchorText + " "
                end if
            else
                if isBlockTag(tagName)
                    appendTextSegment(segments, textBuffer)
                    textBuffer = ""
                    if segments.Count() > 0
                        if segments[segments.Count() - 1].kind <> "break"
                            segments.Push({kind: "break", text: "", url: ""})
                        end if
                    else
                        segments.Push({kind: "break", text: "", url: ""})
                    end if
                end if
            end if
            position = tagEnd + 1
        else
            nextTag = Instr(position, html, "<")
            if nextTag = 0
                nextTag = htmlLength + 1
            end if
            content = Mid(html, position, nextTag - position)
            if inAnchor
                anchorText = anchorText + content
            else
                textBuffer = textBuffer + content
            end if
            position = nextTag
        end if
    end while

    if inAnchor
        textBuffer = textBuffer + anchorText
    end if
    appendTextSegment(segments, textBuffer)
    return wrapSegments(segments, maxWidth, font)
end function

sub appendTextSegment(segments as Object, text as String)
    clean = cleanPageText(text)
    if clean <> ""
        segments.Push({kind: "text", text: clean, url: ""})
    end if
end sub

function getTagName(tag as String) as String
    value = LCase(tag.Trim())
    if Left(value, 2) = "</"
        value = Mid(value, 3)
    else if Left(value, 1) = "<"
        value = Mid(value, 2)
    end if
    value = CreateObject("roRegex", "\s", "").ReplaceAll(value, " ")

    endPosition = Instr(1, value, ">")
    if endPosition > 0
        value = Left(value, endPosition - 1)
    end if
    spacePosition = Instr(1, value, " ")
    if spacePosition > 0
        value = Left(value, spacePosition - 1)
    end if
    if Right(value, 1) = "/"
        value = Left(value, value.Len() - 1)
    end if
    return value
end function

function isBlockTag(name as String) as Boolean
    return name = "p" or name = "div" or name = "br" or name = "li" or name = "ul" or name = "ol" or name = "h1" or name = "h2" or name = "h3" or name = "h4" or name = "section" or name = "article" or name = "tr" or name = "blockquote" or name = "hr"
end function

function getHref(tag as String) as String
    return getAttribute(tag, "href")
end function

function cleanPageText(value as String) as String
    result = value
    result = CreateObject("roRegex", "&amp;", "i").ReplaceAll(result, "&")
    result = CreateObject("roRegex", "&lt;", "i").ReplaceAll(result, "<")
    result = CreateObject("roRegex", "&gt;", "i").ReplaceAll(result, ">")
    result = CreateObject("roRegex", "&quot;", "i").ReplaceAll(result, Chr(34))
    result = CreateObject("roRegex", "&#39;|&apos;", "i").ReplaceAll(result, "'")
    result = CreateObject("roRegex", "&nbsp;|&#160;", "i").ReplaceAll(result, " ")
    result = CreateObject("roRegex", "&copy;", "i").ReplaceAll(result, "(c)")
    result = CreateObject("roRegex", "&[^;\s]+;", "i").ReplaceAll(result, " ")
    result = CreateObject("roRegex", "[\r\n\t ]+", "i").ReplaceAll(result, " ")
    return result.Trim()
end function

function resolvePageLink(baseUrl as String, href as String) as String
    link = href.Trim()
    lowerLink = LCase(link)
    if link = "" or Left(link, 1) = "#"
        return ""
    end if
    if Left(lowerLink, 11) = "javascript:" or Left(lowerLink, 7) = "mailto:" or Left(lowerLink, 5) = "data:" or Left(lowerLink, 4) = "tel:"
        return ""
    end if
    if Left(lowerLink, 7) = "http://" or Left(lowerLink, 8) = "https://"
        return link
    end if
    if Left(link, 1) <> "/" and Left(link, 1) <> "?"
        colonPosition = Instr(1, link, ":")
        slashPosition = Instr(1, link, "/")
        if colonPosition > 0
            if slashPosition = 0 or colonPosition < slashPosition
                return ""
            end if
        end if
    end if

    schemeEnd = Instr(1, baseUrl, "://")
    if schemeEnd = 0
        return ""
    end if
    scheme = Left(baseUrl, schemeEnd - 1)
    authorityStart = schemeEnd + 3
    pathStart = Instr(authorityStart, baseUrl, "/")
    if pathStart = 0
        origin = baseUrl
        basePath = "/"
    else
        origin = Left(baseUrl, pathStart - 1)
        basePath = Mid(baseUrl, pathStart)
    end if

    queryStart = Instr(1, basePath, "?")
    if queryStart > 0
        basePath = Left(basePath, queryStart - 1)
    end if
    fragmentStart = Instr(1, basePath, "#")
    if fragmentStart > 0
        basePath = Left(basePath, fragmentStart - 1)
    end if

    if Left(link, 2) = "//"
        return scheme + ":" + link
    else if Left(link, 1) = "/"
        return origin + link
    else if Left(link, 1) = "?"
        return origin + basePath + link
    end if

    slash = Instr(1, basePath, "/")
    lastSlash = 0
    while slash > 0
        lastSlash = slash
        slash = Instr(slash + 1, basePath, "/")
    end while
    if lastSlash > 0
        directory = Left(basePath, lastSlash)
    else
        directory = "/"
    end if
    return origin + directory + link
end function

function wrapSegments(segments as Object, maxWidth as Integer, font as Object) as Object
    rows = []
    for each segment in segments
        if segment.kind = "break"
            if rows.Count() > 0
                if rows[rows.Count() - 1].text <> ""
                    rows.Push({kind: "text", text: "", url: ""})
                end if
            end if
        else
            words = segment.text.Tokenize(" ")
            line = ""
            for each word in words
                candidate = word
                if line <> ""
                    candidate = line + " " + word
                end if
                if line <> "" and font.GetOneLineWidth(candidate, maxWidth) > maxWidth
                    pushWrappedRow(rows, segment, line)
                    line = word
                else
                    line = candidate
                end if
            end for
            if line <> ""
                pushWrappedRow(rows, segment, line)
            end if
        end if
        if rows.Count() >= 2000
            exit for
        end if
    end for

    while rows.Count() > 0
        if rows[rows.Count() - 1].text <> ""
            exit while
        end if
        rows.Pop()
    end while
    return rows
end function

sub pushWrappedRow(rows as Object, segment as Object, text as String)
    row = {kind: segment.kind, text: text, url: segment.url}
    if segment.kind = "form"
        row.formAction = segment.formAction
        row.formMethod = segment.formMethod
        row.fieldName = segment.fieldName
        row.fieldValue = segment.fieldValue
    end if
    rows.Push(row)
end sub

sub addMediaSegment(segments as Object, kind as String, url as String, label as String)
    if url = ""
        return
    end if
    for each segment in segments
        if segment.kind = kind and segment.url = url
            return
        end if
    end for
    segments.Push({kind: kind, text: label, url: url})
end sub

function mediaExtension(url as String) as String
    value = LCase(url)
    query = Instr(1, value, "?")
    if query > 0
        value = Left(value, query - 1)
    end if
    fragment = Instr(1, value, "#")
    if fragment > 0
        value = Left(value, fragment - 1)
    end if
    dot = Instr(1, value, ".")
    lastDot = 0
    while dot > 0
        lastDot = dot
        dot = Instr(dot + 1, value, ".")
    end while
    slash = Instr(1, value, "/")
    lastSlash = 0
    while slash > 0
        lastSlash = slash
        slash = Instr(slash + 1, value, "/")
    end while
    if lastDot <= lastSlash or lastDot = 0
        return ""
    end if
    return Mid(value, lastDot + 1)
end function

function classifyMediaUrl(url as String) as String
    extension = mediaExtension(url)
    if extension = "jpg" or extension = "jpeg" or extension = "png"
        return "image"
    end if
    if extension = "mp4" or extension = "m3u8"
        return "video"
    end if
    return ""
end function

function getAttribute(tag as String, name as String) as String
    quote = Chr(34)
    pattern = LCase(name) + "\s*=\s*[" + quote + "']([^" + quote + "']*)[" + quote + "']"
    regex = CreateObject("roRegex", pattern, "i")
    matches = regex.Match(tag)
    if matches <> invalid
        if matches.Count() > 1
            return matches[1]
        end if
    end if

    pattern = LCase(name) + "\s*=\s*([^\s>]+)"
    unquoted = CreateObject("roRegex", pattern, "i")
    matches = unquoted.Match(tag)
    if matches <> invalid
        if matches.Count() > 1
            return matches[1]
        end if
    end if
    return ""
end function
