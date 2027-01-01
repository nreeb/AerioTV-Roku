' Settings > General > Time Zone: the zone every time and date on screen uses.
' The Roku turns a moment into local time in its own zone only, and only as well
' as its last system update knows that zone. A TV with old rules shows every
' program an hour early in a place that has stopped changing its clocks. So the
' app brings its own rules: same choices as the Android and Apple apps.
'
' A rule is text, so it fits a global field: minutes from UTC in standard time,
' then the kind of summer time: "-360,us". "" is the Roku's own local time.
' tests/TimeZoneRules.test.brs checks them against the IANA data, release 2026f.

function timeZoneCities() as object
    return [
        {id: "Pacific/Honolulu", title: "Honolulu", rule: "-600"}
        {id: "America/Anchorage", title: "Anchorage", rule: "-540,us"}
        {id: "America/Los_Angeles", title: "Los Angeles", rule: "-480,us"}
        {id: "America/Vancouver", title: "Vancouver", rule: "-480,ca"}
        {id: "America/Phoenix", title: "Phoenix", rule: "-420"}
        {id: "America/Denver", title: "Denver", rule: "-420,us"}
        {id: "America/Edmonton", title: "Edmonton", rule: "-420,ca"}
        {id: "America/Regina", title: "Regina", rule: "-360"}
        {id: "America/Mexico_City", title: "Mexico City", rule: "-360"}
        {id: "America/Chicago", title: "Chicago", rule: "-360,us"}
        {id: "America/Winnipeg", title: "Winnipeg", rule: "-360,ca"}
        {id: "America/Bogota", title: "Bogota", rule: "-300"}
        {id: "America/Panama", title: "Panama", rule: "-300"}
        {id: "America/New_York", title: "New York", rule: "-300,us"}
        {id: "America/Toronto", title: "Toronto", rule: "-300,us"}
        {id: "America/Halifax", title: "Halifax", rule: "-240,us"}
        {id: "America/Puerto_Rico", title: "Puerto Rico", rule: "-240"}
        {id: "America/St_Johns", title: "St. John's", rule: "-210,us"}
        {id: "America/Sao_Paulo", title: "São Paulo", rule: "-180"}
        {id: "America/Argentina/Buenos_Aires", title: "Buenos Aires", rule: "-180"}
        {id: "Europe/London", title: "London", rule: "0,eu"}
        {id: "Europe/Dublin", title: "Dublin", rule: "0,eu"}
        {id: "Europe/Lisbon", title: "Lisbon", rule: "0,eu"}
        {id: "Europe/Madrid", title: "Madrid", rule: "60,eu"}
        {id: "Europe/Paris", title: "Paris", rule: "60,eu"}
        {id: "Europe/Berlin", title: "Berlin", rule: "60,eu"}
        {id: "Europe/Rome", title: "Rome", rule: "60,eu"}
        {id: "Europe/Amsterdam", title: "Amsterdam", rule: "60,eu"}
        {id: "Europe/Stockholm", title: "Stockholm", rule: "60,eu"}
        {id: "Europe/Warsaw", title: "Warsaw", rule: "60,eu"}
        {id: "Africa/Lagos", title: "Lagos", rule: "60"}
        {id: "Africa/Cairo", title: "Cairo", rule: "120,eg"}
        {id: "Africa/Johannesburg", title: "Johannesburg", rule: "120"}
        {id: "Europe/Athens", title: "Athens", rule: "120,eu"}
        {id: "Europe/Bucharest", title: "Bucharest", rule: "120,eu"}
        {id: "Europe/Istanbul", title: "Istanbul", rule: "180"}
        {id: "Europe/Moscow", title: "Moscow", rule: "180"}
        {id: "Asia/Dubai", title: "Dubai", rule: "240"}
        {id: "Asia/Karachi", title: "Karachi", rule: "300"}
        {id: "Asia/Kolkata", title: "Kolkata", rule: "330"}
        {id: "Asia/Dhaka", title: "Dhaka", rule: "360"}
        {id: "Asia/Bangkok", title: "Bangkok", rule: "420"}
        {id: "Asia/Singapore", title: "Singapore", rule: "480"}
        {id: "Asia/Hong_Kong", title: "Hong Kong", rule: "480"}
        {id: "Asia/Manila", title: "Manila", rule: "480"}
        {id: "Australia/Perth", title: "Perth", rule: "480"}
        {id: "Asia/Tokyo", title: "Tokyo", rule: "540"}
        {id: "Asia/Seoul", title: "Seoul", rule: "540"}
        {id: "Australia/Adelaide", title: "Adelaide", rule: "570,au"}
        {id: "Australia/Brisbane", title: "Brisbane", rule: "600"}
        {id: "Australia/Sydney", title: "Sydney", rule: "600,au"}
        {id: "Pacific/Auckland", title: "Auckland", rule: "720,nz"}
    ]
end function

' "system", the cities, then "UTC-11" to "UTC+14" for a place not in the list.
function timeZoneChoices() as object
    choices = ["system"]
    for each city in timeZoneCities()
        choices.push(city.id)
    end for
    for hours = -11 to 14
        choices.push(timeZoneFixedTitle(hours))
    end for
    return choices
end function

function timeZoneFixedTitle(hours as integer) as string
    if hours = 0 then return "UTC"
    if hours > 0 then return "UTC+" + hours.toStr()
    return "UTC" + hours.toStr()
end function

' "Winnipeg", "UTC-5", "Automatic". A choice nobody knows is Automatic.
function timeZoneTitle(choice as dynamic) as string
    for each city in timeZoneCities()
        if city.id = choice then return city.title
    end for
    for hours = -11 to 14
        if timeZoneFixedTitle(hours) = choice then return choice
    end for
    return "Automatic"
end function

' The rule for a choice. deviceZone is what the Roku calls its own zone. In the
' three that stopped changing their clocks Automatic uses the app's rule, which
' is the same as the Roku's once the Roku has been updated.
function timeZoneRule(choice as dynamic, deviceZone as dynamic) as string
    for each city in timeZoneCities()
        if city.id = choice then return city.rule
    end for
    for hours = -11 to 14
        if timeZoneFixedTitle(hours) = choice then return (hours * 60).toStr()
    end for
    if deviceZone = "Canada/Central" then return "-360,ca"
    if deviceZone = "Canada/Mountain" then return "-420,ca"
    if deviceZone = "Canada/Pacific" then return "-480,ca"
    return ""
end function

' Minutes from UTC at that moment. The rule must not be "".
function timeZoneOffset(rule as string, epoch as integer) as integer
    parts = rule.split(",")
    standard = parts[0].toInt()
    if parts.count() < 2 then return standard
    kind = parts[1]
    ' Winnipeg, Edmonton and Vancouver kept their 2026 summer time for good.
    if kind = "ca"
        if epoch >= timeZoneSunday(2026, 3, 2) + 7200 - standard * 60 then return standard + 60
        kind = "us"
    end if
    date = CreateObject("roDateTime")
    date.fromSeconds(epoch)
    year = date.getYear()
    south = false
    if kind = "us"
        starts = timeZoneSunday(year, 3, 2) + 7200 - standard * 60
        ends = timeZoneSunday(year, 11, 1) + 3600 - standard * 60
    else if kind = "eu"
        starts = timeZoneSunday(year, 4, 0) + 3600
        ends = timeZoneSunday(year, 11, 0) + 3600
    else if kind = "eg"
        ' Last Friday of April, and the end of the last Thursday of October.
        starts = timeZoneWeekday(year, 5, 0, 5) - standard * 60
        ends = timeZoneWeekday(year, 11, 0, 4) + 86400 - (standard + 60) * 60
    else
        south = true
        starts = timeZoneSunday(year, 10, 1) + 7200 - standard * 60
        if kind = "nz" then starts = timeZoneSunday(year, 10, 0) + 7200 - standard * 60
        ends = timeZoneSunday(year, 4, 1) + 7200 - standard * 60
    end if
    if south
        summer = epoch >= starts or epoch < ends
    else
        summer = epoch >= starts and epoch < ends
    end if
    if summer then return standard + 60
    return standard
end function

' Midnight UTC of the nth Sunday of a month; 0 is the last one of the month before.
function timeZoneSunday(year as integer, month as integer, nth as integer) as integer
    return timeZoneWeekday(year, month, nth, 0)
end function

function timeZoneWeekday(year as integer, month as integer, nth as integer, weekday as integer) as integer
    first = CreateObject("roDateTime")
    text = month.toStr()
    if month < 10 then text = "0" + text
    first.fromISO8601String(year.toStr() + "-" + text + "-01T00:00:00Z")
    start = first.asSeconds()
    ' 1970-01-01 was a Thursday.
    ahead = (weekday - (start \ 86400 + 4) mod 7 + 7) mod 7
    return start + (ahead + (nth - 1) * 7) * 86400
end function
