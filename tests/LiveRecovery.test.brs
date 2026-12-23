sub main()
    resetLive()
    original = m.video.content
    if not retryInterruptedLive("finished", 0, "") then stop
    if m.liveRetryCount <> 1 or m.startupRetryCount <> 3 then stop
    if m.video.content.serial = original.serial or m.video.content.url <> original.url then stop
    if m.video.control <> "play" or m.streamReady then stop
    if m.activeAudioProfile <> "7" or not m.mini then stop
    m.streamReady = true
    if retryInterruptedLive("finished", 0, "") then stop

    for each refusal in ["HTTP 403", "HTTP 429", "connection limit reached"]
        resetLive()
        if retryInterruptedLive("error", -5, "buffering is stalled " + refusal) then stop
    end for
    for each detail in ["HTTP 503: channel is stopping", "HTTP 503: channel stopping", "Response code: 503, temporarily unavailable"]
        resetLive()
        m.video.state = "error"
        if retryInterruptedLive("error", -2, detail)
            print "Explicit 503 with temporary condition must not reconnect immediately: "; detail
            stop
        end if
        if m.liveRetryCount <> 0 or m.video.content.serial <> 1 or not m.streamReady then stop
    end for
    for each detail in ["read timed out", "HTTP 503", "temporarily unavailable", "HTTP 500: channel is stopping"]
        resetLive()
        m.video.state = "error"
        if not retryInterruptedLive("error", -2, detail) then stop
        if m.liveRetryCount <> 1 or m.startupRetryCount <> m.startupRetryLimit then stop
    end for
    resetLive()
    if retryInterruptedLive("error", -5, "unsupported codec") then stop
    m.video.state = "paused"
    if retryInterruptedLive("finished", 0, "") then stop
    resetLive()
    m.streamReady = false
    if retryInterruptedLive("finished", 0, "") then stop
    resetLive()
    m.pendingChannel = {uuid: "new"}
    if retryInterruptedLive("finished", 0, "") then stop
    resetLive()
    m.recoveryTask = {}
    if retryInterruptedLive("finished", 0, "") then stop

    resetLive()
    m.video.state = "buffering"
    checkLivePlayback()
    m.liveBufferWatch.clock = elapsedClock(19999)
    checkLivePlayback()
    if m.liveRetryCount <> 0 then stop
    m.liveBufferWatch.clock = elapsedClock(20000)
    checkLivePlayback()
    if m.liveRetryCount <> 1 then stop

    resetLive()
    m.video.state = "buffering"
    checkLivePlayback()
    m.video.state = "paused"
    checkLivePlayback()
    if m.liveBufferWatch <> invalid or m.liveRetryCount <> 0 then stop
    resetLive()
    m.video.state = "buffering"
    checkLivePlayback()
    m.video.content = testContent(9)
    m.liveBufferWatch.clock = elapsedClock(99999)
    checkLivePlayback()
    if m.liveRetryCount <> 0 then stop

    ' Frozen while "playing": the playhead ran, then stops for 12 seconds. One reconnect.
    resetLive()
    m.video.state = "playing"
    runPlayhead(5.0)
    m.frozenWatch.clock = elapsedClock(14999)
    checkFrozenPlayhead()
    if m.liveRetryCount <> 0 then stop
    m.frozenWatch.clock = elapsedClock(15000)
    checkFrozenPlayhead()
    if m.liveRetryCount <> 1 or m.streamReady or m.video.control <> "play" then stop
    checkFrozenPlayhead()
    if m.frozenWatch <> invalid then stop
    ' With the reconnect used, the next stop is said once and nothing is started or failed.
    m.streamReady = true
    m.video.state = "playing"
    m.notice = ""
    m.failed = false
    serial = m.video.content.serial
    runPlayhead(1.0)
    m.frozenWatch.clock = elapsedClock(15000)
    checkFrozenPlayhead()
    if m.liveRetryCount <> 1 or m.video.content.serial <> serial or m.failed = true then stop
    if instr(1, m.notice, "Playback looks frozen") = 0 then stop
    m.notice = ""
    m.frozenWatch.clock = elapsedClock(60000)
    checkFrozenPlayhead()
    if m.notice <> "" then stop
    ' A playhead that never moves or jumps once, a pause, a channel switch and a new reader all stand back.
    resetLive()
    m.video.state = "playing"
    m.video.position = 0
    checkFrozenPlayhead()
    m.frozenWatch.clock = elapsedClock(99999)
    checkFrozenPlayhead()
    if m.liveRetryCount <> 0 then stop
    m.video.position = 900.0
    checkFrozenPlayhead()
    m.frozenWatch.clock = elapsedClock(199999)
    checkFrozenPlayhead()
    if m.liveRetryCount <> 0 or instr(1, m.notice, "frozen") > 0 then stop
    runPlayhead(3.0)
    m.video.state = "paused"
    checkFrozenPlayhead()
    if m.frozenWatch <> invalid then stop
    m.video.state = "playing"
    runPlayhead(10.0)
    m.pendingChannel = {uuid: "new"}
    m.frozenWatch.clock = elapsedClock(99999)
    checkFrozenPlayhead()
    if m.frozenWatch <> invalid or m.liveRetryCount <> 0 then stop
    m.pendingChannel = invalid
    runPlayhead(20.0)
    m.video.content = testContent(9)
    m.frozenWatch.clock = elapsedClock(99999)
    checkFrozenPlayhead()
    if m.liveRetryCount <> 0 or m.frozenWatch.content.serial <> 9 then stop
    print "ALL TESTS PASSED"
end sub

' A playhead seen at four positions a second apart: three moves, the least that counts as running.
sub runPlayhead(start as float)
    for i = 0 to 3
        m.video.position = start + i
        checkFrozenPlayhead()
        m.frozenWatch.clock = elapsedClock(i * 1000 + 1000)
    end for
    m.frozenWatch.clock = elapsedClock(3000)
end sub

sub resetLive()
    m.startupRetryLimit = 3
    m.liveRetryCount = 0
    m.liveBufferWatch = invalid
    m.playingChannel = {uuid: "live"}
    m.video = {state: "finished", content: testContent(1), control: "play"}
    m.streamReady = true
    m.pendingChannel = invalid
    m.heldZap = ""
    m.recoveryTask = invalid
    m.sourceTask = invalid
    m.sourceWatchState = invalid
    m.page = "guide"
    m.mini = true
    m.audioCheck = {control: "stop"}
    m.banner = {playbackState: "finished"}
    m.activeAudioProfile = "7"
end sub

function testContent(serial)
    return {serial: serial, url: "https://example.test/live?output_profile=7", isSameNode: function(other)
        return m.serial = other.serial
    end function, clone: function(deep)
        return testContent(m.serial + 1)
    end function}
end function

function elapsedClock(milliseconds)
    return {milliseconds: milliseconds, totalMilliseconds: function()
        return m.milliseconds
    end function}
end function

sub beginStartupWatch(content, recovering)
    m.watched = content
end sub

sub showNotice(message)
    m.notice = message
end sub

sub failLivePlayback(code, detail)
    m.failed = true
end sub
