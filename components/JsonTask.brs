sub init()
    m.top.functionName = "askServer"
end sub

sub askServer()
    http = CreateObject("roUrlTransfer")
    http.SetCertificatesFile("common:/certs/ca-bundle.crt")
    http.InitClientCertificates()
    http.EnableEncodings(true)
    http.RetainBodyOnError(true)
    http.SetUrl(m.top.url)
    headers = m.top.headers
    if headers <> invalid then http.SetHeaders(headers)
    port = CreateObject("roMessagePort")
    http.SetMessagePort(port)
    started = false
    if UCase(m.top.method) = "POST"
        http.AddHeader("content-type", "application/json")
        started = http.AsyncPostFromString(m.top.body)
    else
        started = http.AsyncGetToString()
    end if
    status = 0
    data = invalid
    if started
        timeout = m.top.timeout
        if timeout <= 0 then timeout = 30
        msg = wait(timeout * 1000, port)
        if type(msg) = "roUrlEvent"
            status = msg.GetResponseCode()
            text = msg.GetString()
            if text <> "" and status > 0 then data = ParseJson(text)
        else
            http.AsyncCancel()
        end if
    end if
    if status < 0 then status = 0
    m.top.status = status
    m.top.result = { value: data }
    m.top.done = true
end sub
