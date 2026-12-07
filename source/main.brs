' HypeTv on Roku: the lists people keep (sent from a phone or typed here) on a SceneGraph screen (MainScene). The
' HypeTv server works out its pages (api/roku/lista/…, server/roku.ts); films, episodes and channels play straight
' from the list's panel, or through the server when that fails.
sub Main()
    screen = CreateObject("roSGScreen")
    port = CreateObject("roMessagePort")
    screen.setMessagePort(port)
    scene = screen.CreateScene("MainScene")
    screen.show()
    ' "Sair do HypeTv?" → Sair: the scene says so and the app ends.
    scene.observeField("exitApp", port)
    while true
        msg = wait(0, port)
        kind = type(msg)
        if kind = "roSGScreenEvent" and msg.isScreenClosed() then return
        if kind = "roSGNodeEvent" and msg.getField() = "exitApp" then return
    end while
end sub
