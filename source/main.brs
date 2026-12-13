sub Main()
    device = CreateObject("roDeviceInfo")
    width = 1280
    height = 720
    if device.GetDisplayType() <> "HDTV"
        width = 720
        height = 480
    end if

    screen = CreateObject("roScreen", false, width, height)
    if screen = invalid
        print "Ruko Browser: could not create display"
        return
    end if

    port = CreateObject("roMessagePort")
    screen.SetPort(port)
    fontRegistry = CreateObject("roFontRegistry")

    state = CreateObject("roAssociativeArray")
    state.screen = screen
    state.port = port
    state.width = screen.GetWidth()
    state.height = screen.GetHeight()
    state.fontRegistry = fontRegistry
    state.titleFont = fontRegistry.GetDefaultFont(34, true, false)
    state.bodyFont = fontRegistry.GetDefaultFont(23, false, false)
    state.lineHeight = 32
    state.sites = loadSavedSites()
    state.history = []

    while true
        selected = showHome(state)
        if selected = ""
            return
        end if

        if selected = "__ENTER_URL__"
            selected = promptForUrl(state)
        end if

        if selected <> ""
            url = normalizeUrl(selected)
            if url <> ""
                rememberSite(state, url)
                browse(state, url)
            else
                showMessage(state, "That address is not supported", "Use a website address beginning with http or https.")
            end if
        end if
    end while
end sub

function showHome(state as Object) as String
    selectedIndex = 0
    while true
        drawHome(state, selectedIndex)
        message = wait(0, state.port)
        if type(message) = "roUniversalControlEvent"
            key = message.GetInt()
            if key = 0
                return ""
            else if key = 2 and selectedIndex > 0
                selectedIndex = selectedIndex - 1
            else if key = 3 and selectedIndex < state.sites.Count()
                selectedIndex = selectedIndex + 1
            else if key = 6
                if selectedIndex = 0
                    return "__ENTER_URL__"
                else
                    return state.sites[selectedIndex - 1]
                end if
            end if
        end if
    end while
end function

sub drawHome(state as Object, selectedIndex as Integer)
    screen = state.screen
    screen.DrawRect(0, 0, state.width, state.height, &h10141DFF)
    screen.DrawRect(0, 0, state.width, 112, &h1B2230FF)
    screen.DrawText("Ruko Browser", 52, 28, &h82AAFFFF, state.titleFont)
    screen.DrawText("A lightweight text browser for your TV", 54, 74, &hA4AFC2FF, state.bodyFont)

    rowY = 160
    rowHeight = 62
    titleGap = 28
    listGap = 64
    if state.height < 600
        rowY = 108
        rowHeight = 44
        titleGap = 20
        listGap = 48
    end if
    drawHomeRow(state, "Enter a website address", 0, selectedIndex, rowY, rowHeight)

    if state.sites.Count() = 0
        screen.DrawText("Your saved websites will appear here.", 70, rowY + rowHeight + 20, &hA4AFC2FF, state.bodyFont)
    else
        screen.DrawText("SAVED WEBSITES", 60, rowY + rowHeight + titleGap, &hA4AFC2FF, state.bodyFont)
        rowY = rowY + rowHeight + listGap
        for i = 0 to state.sites.Count() - 1
            drawHomeRow(state, state.sites[i], i + 1, selectedIndex, rowY, rowHeight)
            rowY = rowY + rowHeight + 8
        end for
    end if

    screen.DrawRect(0, state.height - 58, state.width, 58, &h1B2230FF)
    screen.DrawText("UP / DOWN  Select     OK  Open     BACK  Exit", 52, state.height - 42, &hA4AFC2FF, state.bodyFont)
    screen.Finish()
end sub

sub drawHomeRow(state as Object, label as String, index as Integer, selectedIndex as Integer, y as Integer, rowHeight as Integer)
    color = &h1B2230FF
    textColor = &hF6F7FBFF
    if index = selectedIndex
        color = &h34445FFF
        textColor = &hFFFFFFFF
    end if
    state.screen.DrawRect(48, y, state.width - 96, rowHeight, color)
    marker = "  "
    if index = selectedIndex
        marker = "> "
    end if
    textY = y + Int((rowHeight - 28) / 2)
    state.screen.DrawText(marker + fitText(label, state.width - 150, state.bodyFont), 68, textY, textColor, state.bodyFont)
end sub

function promptForUrl(state as Object) as String
    value = promptForText(state, "Open a website", "https://")
    if value = "__CANCEL__"
        return ""
    end if
    return value
end function

function promptForText(state as Object, title as String, initialValue as String) as String
    keys = [
        "a", "b", "c", "d", "e", "f", "g", "h",
        "i", "j", "k", "l", "m", "n", "o", "p",
        "q", "r", "s", "t", "u", "v", "w", "x",
        "y", "z", "0", "1", "2", "3", "4", "5",
        "6", "7", "8", "9", ".", "/", "-", "_",
        ":", "?", "&", "=", "@", "SHIFT", "SPACE", "BACKSPACE",
        "CLEAR", "OPEN", "CANCEL"
    ]
    value = initialValue
    selectedIndex = 0
    uppercase = false
    columns = 8
    cellHeight = 48
    if state.height < 600
        cellHeight = 38
    end if
    startY = 164

    while true
        drawKeyboard(state, keys, title, value, selectedIndex, uppercase, columns, cellHeight, startY)
        message = wait(0, state.port)
        if type(message) = "roUniversalControlEvent"
            key = message.GetInt()
            if key = 0
                return "__CANCEL__"
            else if key = 2 and selectedIndex >= columns
                selectedIndex = selectedIndex - columns
            else if key = 3 and selectedIndex + columns < keys.Count()
                selectedIndex = selectedIndex + columns
            else if key = 4 and selectedIndex > 0
                selectedIndex = selectedIndex - 1
            else if key = 5 and selectedIndex < keys.Count() - 1
                selectedIndex = selectedIndex + 1
            else if key = 6
                selected = keys[selectedIndex]
                if selected = "OPEN"
                    return value
                else if selected = "CANCEL"
                    return "__CANCEL__"
                else if selected = "SHIFT"
                    uppercase = not uppercase
                else if selected = "CLEAR"
                    value = ""
                else if selected = "BACKSPACE"
                    if value.Len() > 0
                        value = Left(value, value.Len() - 1)
                    end if
                else if selected = "SPACE"
                    value = value + " "
                else if value.Len() < 512
                    character = selected
                    if uppercase and selected.Len() = 1
                        characterCode = Asc(selected)
                        if characterCode >= 97 and characterCode <= 122
                            character = UCase(selected)
                        end if
                    end if
                    value = value + character
                    uppercase = false
                end if
            end if
        end if
    end while
end function

sub drawKeyboard(state as Object, keys as Object, title as String, value as String, selectedIndex as Integer, uppercase as Boolean, columns as Integer, cellHeight as Integer, startY as Integer)
    screen = state.screen
    screen.DrawRect(0, 0, state.width, state.height, &h10141DFF)
    screen.DrawRect(0, 0, state.width, 112, &h1B2230FF)
    screen.DrawText(fitText(title, state.width - 100, state.titleFont), 52, 28, &h82AAFFFF, state.titleFont)
    screen.DrawText("Use the remote to type", 54, 74, &hA4AFC2FF, state.bodyFont)
    screen.DrawRect(48, 122, state.width - 96, 36, &h27344AFF)
    screen.DrawText(fitText(value, state.width - 120, state.bodyFont), 64, 130, &hFFFFFFFF, state.bodyFont)

    cellWidth = Int((state.width - 96) / columns)
    for i = 0 to keys.Count() - 1
        row = Int(i / columns)
        column = i mod columns
        x = 48 + column * cellWidth
        y = startY + row * cellHeight
        color = &h1B2230FF
        textColor = &hF6F7FBFF
        if i = selectedIndex
            color = &h34445FFF
            textColor = &hFFFFFFFF
        end if
        screen.DrawRect(x + 3, y + 3, cellWidth - 6, cellHeight - 6, color)
        label = keys[i]
        if label = "BACKSPACE"
            label = "DEL"
        else if label = "CLEAR"
            label = "CLR"
        else if label = "SPACE"
            label = "SPACE"
        else if uppercase and label.Len() = 1
            characterCode = Asc(label)
            if characterCode >= 97 and characterCode <= 122
                label = UCase(label)
            end if
        end if
        screen.DrawText(label, x + 12, y + Int(cellHeight / 3), textColor, state.bodyFont)
    end for
    screen.DrawRect(0, state.height - 44, state.width, 44, &h1B2230FF)
    screen.DrawText("ARROWS  Move     OK  Type / select     BACK  Cancel", 52, state.height - 34, &hA4AFC2FF, state.bodyFont)
    screen.Finish()
end sub

function normalizeUrl(value as String) as String
    url = value.Trim()
    if url = ""
        return ""
    end if

    lowerUrl = LCase(url)
    if Left(lowerUrl, 7) = "http://" or Left(lowerUrl, 8) = "https://"
        return url
    end if
    if Left(lowerUrl, 11) = "javascript:" or Left(lowerUrl, 5) = "data:"
        return ""
    end if
    if Instr(1, url, " ") > 0
        return ""
    end if
    if Instr(1, lowerUrl, "://") > 0
        return ""
    end if
    if Left(lowerUrl, 4) = "www."
        return "https://" + url
    end if
    colonPosition = Instr(1, url, ":")
    if colonPosition > 0
        host = Left(lowerUrl, colonPosition - 1)
        if Instr(1, host, ".") > 0 or host = "localhost"
            return "https://" + url
        end if
        return ""
    end if
    if Instr(1, url, ".") = 0 and LCase(url) <> "localhost"
        return ""
    end if
    return "https://" + url
end function

sub rememberSite(state as Object, url as String)
    updated = [url]
    for each site in state.sites
        if site <> url and updated.Count() < 4
            updated.Push(site)
        end if
    end for
    state.sites = updated

    registry = CreateObject("roRegistrySection", "rukoBrowser")
    stored = ""
    for each site in state.sites
        if stored <> ""
            stored = stored + Chr(10)
        end if
        stored = stored + site
    end for
    if not registry.Write("sites", stored)
        print "Ruko Browser: failed to save website list"
        return
    end if
    if not registry.Flush()
        print "Ruko Browser: failed to persist website list"
    end if
end sub

function loadSavedSites() as Object
    registry = CreateObject("roRegistrySection", "rukoBrowser")
    if not registry.Exists("sites")
        return []
    end if

    saved = registry.Read("sites")
    if saved = invalid or saved = ""
        return []
    end if

    sites = []
    for each site in saved.Tokenize(Chr(10))
        url = normalizeUrl(site)
        if url <> "" and sites.Count() < 4
            sites.Push(url)
        end if
    end for
    return sites
end function

sub browse(state as Object, startUrl as String)
    state.history = []
    url = startUrl
    while url <> ""
        mediaUrl = url
        mediaKind = classifyMediaUrl(url)
        if Left(url, 13) = "ruko-media://"
            kindStart = 14
            kindEnd = Instr(kindStart, url, "/")
            if kindEnd > kindStart
                mediaKind = Mid(url, kindStart, kindEnd - kindStart)
                mediaUrl = Mid(url, kindEnd + 1)
            end if
        end if
        if mediaKind = "image"
            if not showImage(state, mediaUrl)
                showMessage(state, "Could not open this image", fitText(mediaUrl, state.width - 110, state.bodyFont))
            end if
            if state.history.Count() > 0
                url = state.history.Pop()
            else
                return
            end if
        else if mediaKind = "video"
            if not playVideo(state, mediaUrl)
                showMessage(state, "Video could not play", "This stream or video format is not supported by this Roku.")
            end if
            if state.history.Count() > 0
                url = state.history.Pop()
            else
                return
            end if
        else
        drawLoading(state, url)
        html = downloadPage(url)
        if html = invalid or html = ""
            action = showLoadError(state, url)
            if action = "BACK"
                if state.history.Count() > 0
                    url = state.history.Pop()
                else
                    return
                end if
            else if action = "HOME"
                return
            end if
        else
            if html.Len() > 1000000
                html = Left(html, 1000000)
            end if
            rows = parsePage(html, url, state.width - 120, state.bodyFont)
            if rows.Count() = 0
                rows.Push({kind: "text", text: "This page has no readable text or links.", url: ""})
            end if

            action = showPage(state, url, rows)
            if action = "BACK"
                if state.history.Count() > 0
                    url = state.history.Pop()
                else
                    return
                end if
            else if action = "HOME"
                return
            else if action <> ""
                if state.history.Count() >= 30
                    state.history.Shift()
                end if
                state.history.Push(url)
                url = action
                if Left(url, 13) <> "ruko-media://"
                    rememberSite(state, url)
                end if
            else
                return
            end if
        end if
        end if
    end while
end sub

function downloadPage(url as String) as Dynamic
    transfer = CreateObject("roUrlTransfer")
    transfer.SetUrl(url)
    transfer.SetCertificatesFile("common:/certs/ca-bundle.crt")
    return transfer.GetToString()
end function

function showImage(state as Object, url as String) as Boolean
    extension = mediaExtension(url)
    if extension = ""
        extension = "png"
    end if

    path = "tmp:/ruko-browser-image." + extension
    transfer = CreateObject("roUrlTransfer")
    transfer.SetUrl(url)
    transfer.SetCertificatesFile("common:/certs/ca-bundle.crt")
    if not transfer.GetToFile(path)
        return false
    end if

    bitmap = CreateObject("roBitmap", path)
    if bitmap = invalid
        return false
    end if

    imageWidth = bitmap.GetWidth()
    imageHeight = bitmap.GetHeight()
    if imageWidth <= 0 or imageHeight <= 0
        return false
    end if

    availableWidth = state.width - 80
    availableHeight = state.height - 150
    scaleX = availableWidth / imageWidth
    scaleY = availableHeight / imageHeight
    scale = scaleX
    if scaleY < scaleX
        scale = scaleY
    end if
    if scale > 1
        scale = 1
    end if
    drawWidth = Int(imageWidth * scale)
    drawHeight = Int(imageHeight * scale)
    x = Int((state.width - drawWidth) / 2)
    y = Int((state.height - drawHeight) / 2)

    while true
        state.screen.DrawRect(0, 0, state.width, state.height, &h10141DFF)
        state.screen.DrawRect(0, 0, state.width, 72, &h1B2230FF)
        state.screen.DrawText("Image", 44, 18, &h82AAFFFF, state.titleFont)
        state.screen.DrawText(fitText(url, state.width - 100, state.bodyFont), 46, 78, &hA4AFC2FF, state.bodyFont)
        state.screen.DrawScaledObject(x, y, scale, scale, bitmap)
        state.screen.DrawRect(0, state.height - 48, state.width, 48, &h1B2230FF)
        state.screen.DrawText("BACK  Return to page", 46, state.height - 38, &hA4AFC2FF, state.bodyFont)
        state.screen.Finish()

        message = wait(0, state.port)
        if type(message) = "roUniversalControlEvent"
            if message.GetInt() = 0
                return true
            end if
        end if
    end while
end function

function playVideo(state as Object, url as String) as Boolean
    extension = mediaExtension(url)
    streamFormat = "mp4"
    if extension = "m3u8"
        streamFormat = "hls"
    end if

    player = CreateObject("roVideoPlayer")
    playerPort = CreateObject("roMessagePort")
    player.SetMessagePort(playerPort)
    content = {
        Title: "Web video"
        ContentType: "movie"
        StreamFormat: streamFormat
        Stream: {Url: url}
    }
    player.SetContentList([content])
    player.Play()

    while true
        message = wait(0, playerPort)
        if type(message) = "roVideoPlayerEvent"
            if message.IsFullResult()
                return true
            else if message.IsRequestFailed()
                print "Ruko Browser: video playback failed for " + url
                return false
            end if
        else if type(message) = "roUniversalControlEvent"
            if message.GetInt() = 0
                player.Stop()
                return true
            end if
        end if
    end while
end function

sub drawLoading(state as Object, url as String)
    state.screen.DrawRect(0, 0, state.width, state.height, &h10141DFF)
    state.screen.DrawRect(0, 0, state.width, 112, &h1B2230FF)
    state.screen.DrawText("Loading page", 52, 28, &h82AAFFFF, state.titleFont)
    state.screen.DrawText(fitText(url, state.width - 110, state.bodyFont), 54, 74, &hA4AFC2FF, state.bodyFont)
    state.screen.DrawText("Fetching page text...", 54, 175, &hF6F7FBFF, state.bodyFont)
    state.screen.Finish()
end sub

function showLoadError(state as Object, url as String) as String
    state.screen.DrawRect(0, 0, state.width, state.height, &h10141DFF)
    state.screen.DrawText("Could not load this page", 52, 90, &hFFFFFFFF, state.titleFont)
    state.screen.DrawText(fitText(url, state.width - 110, state.bodyFont), 54, 148, &hA4AFC2FF, state.bodyFont)
    state.screen.DrawText("Check the address and your internet connection.", 54, 216, &hF6F7FBFF, state.bodyFont)
    state.screen.DrawText("OK  Try again     BACK  Previous page     OPTIONS  Home", 54, state.height - 62, &hA4AFC2FF, state.bodyFont)
    state.screen.Finish()

    while true
        message = wait(0, state.port)
        if type(message) = "roUniversalControlEvent"
            key = message.GetInt()
            if key = 0
                return "BACK"
            else if key = 6
                return "RETRY"
            else if key = 10
                return "HOME"
            end if
        end if
    end while
end function

function showPage(state as Object, url as String, rows as Object) as String
    selectedIndex = 0
    firstVisible = 0
    availableHeight = state.height - 230
    visibleCount = Int(availableHeight / state.lineHeight)
    if visibleCount < 1
        visibleCount = 1
    end if

    while true
        drawPage(state, url, rows, selectedIndex, firstVisible, visibleCount)
        message = wait(0, state.port)
        if type(message) = "roUniversalControlEvent"
            key = message.GetInt()
            if key = 0
                return "BACK"
            else if key = 10
                return "HOME"
            else if key = 2 and selectedIndex > 0
                selectedIndex = selectedIndex - 1
            else if key = 3 and selectedIndex < rows.Count() - 1
                selectedIndex = selectedIndex + 1
            else if (key = 4 or key = 8) and selectedIndex > 0
                selectedIndex = selectedIndex - visibleCount
                if selectedIndex < 0
                    selectedIndex = 0
                end if
            else if (key = 5 or key = 9) and selectedIndex < rows.Count() - 1
                selectedIndex = selectedIndex + visibleCount
                if selectedIndex >= rows.Count()
                    selectedIndex = rows.Count() - 1
                end if
            else if key = 6
                if rows[selectedIndex].kind = "link"
                    return rows[selectedIndex].url
                else if rows[selectedIndex].kind = "image" or rows[selectedIndex].kind = "video"
                    return "ruko-media://" + rows[selectedIndex].kind + "/" + rows[selectedIndex].url
                else if rows[selectedIndex].kind = "form"
                    row = rows[selectedIndex]
                    value = promptForText(state, fitText(row.text, state.width - 110, state.bodyFont), row.fieldValue)
                    if value <> "__CANCEL__"
                        return buildFormUrl(row, value)
                    end if
                end if
            end if

            if selectedIndex < firstVisible
                firstVisible = selectedIndex
            else if selectedIndex >= firstVisible + visibleCount
                firstVisible = selectedIndex - visibleCount + 1
            end if
        end if
    end while
end function

sub drawPage(state as Object, url as String, rows as Object, selectedIndex as Integer, firstVisible as Integer, visibleCount as Integer)
    state.screen.DrawRect(0, 0, state.width, state.height, &h10141DFF)
    state.screen.DrawRect(0, 0, state.width, 112, &h1B2230FF)
    state.screen.DrawText("Ruko Browser", 52, 20, &h82AAFFFF, state.titleFont)
    state.screen.DrawText(fitText(url, state.width - 110, state.bodyFont), 54, 68, &hA4AFC2FF, state.bodyFont)

    top = 138
    for visible = 0 to visibleCount - 1
        index = firstVisible + visible
        if index < rows.Count()
            row = rows[index]
            y = top + visible * state.lineHeight
            if index = selectedIndex
                state.screen.DrawRect(42, y - 4, state.width - 84, state.lineHeight, &h27344AFF)
                state.screen.DrawText(">", 52, y, &h82AAFFFF, state.bodyFont)
            end if
            color = &hF6F7FBFF
            if row.kind = "link" or row.kind = "image" or row.kind = "video" or row.kind = "form"
                color = &h82AAFFFF
            end if
            if index = selectedIndex and row.kind = "link"
                color = &hFFFFFFFF
            end if
            state.screen.DrawText(fitText(row.text, state.width - 150, state.bodyFont), 82, y, color, state.bodyFont)
        end if
    end for

    state.screen.DrawRect(0, state.height - 58, state.width, 58, &h1B2230FF)
    state.screen.DrawText("UP / DOWN  Move     OK  Open item / type     BACK  Previous     OPTIONS  Home", 52, state.height - 42, &hA4AFC2FF, state.bodyFont)
    state.screen.Finish()
end sub

function showMessage(state as Object, title as String, detail as String) as Void
    state.screen.DrawRect(0, 0, state.width, state.height, &h10141DFF)
    state.screen.DrawText(title, 52, 90, &hFFFFFFFF, state.titleFont)
    state.screen.DrawText(detail, 54, 152, &hA4AFC2FF, state.bodyFont)
    state.screen.DrawText("Press BACK to continue.", 54, state.height - 62, &hA4AFC2FF, state.bodyFont)
    state.screen.Finish()
    wait(0, state.port)
end function

function buildFormUrl(row as Object, value as String) as String
    url = row.formAction
    fragmentPosition = Instr(1, url, "#")
    fragment = ""
    if fragmentPosition > 0
        fragment = Mid(url, fragmentPosition)
        url = Left(url, fragmentPosition - 1)
    end if

    separator = "?"
    if Instr(1, url, "?") > 0
        separator = "&"
    end if
    return url + separator + encodeQueryComponent(row.fieldName) + "=" + encodeQueryComponent(value) + fragment
end function

function encodeQueryComponent(value as String) as String
    encoded = ""
    hexDigits = "0123456789ABCDEF"
    for i = 1 to value.Len()
        character = Mid(value, i, 1)
        code = Asc(character)
        if (code >= 48 and code <= 57) or (code >= 65 and code <= 90) or (code >= 97 and code <= 122) or character = "-" or character = "_" or character = "." or character = "~"
            encoded = encoded + character
        else
            high = Int(code / 16) + 1
            low = (code mod 16) + 1
            encoded = encoded + "%" + Mid(hexDigits, high, 1) + Mid(hexDigits, low, 1)
        end if
    end for
    return encoded
end function

function fitText(value as String, maxWidth as Integer, font as Object) as String
    text = value
    if font.GetOneLineWidth(text, maxWidth) <= maxWidth
        return text
    end if
    while text.Len() > 3 and font.GetOneLineWidth(text + "...", maxWidth) > maxWidth
        text = Left(text, text.Len() - 1)
    end while
    return text + "..."
end function
