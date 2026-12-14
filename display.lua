local FBINK = "/mnt/us/libkh/bin/fbink"
local JSON = require("cjson")

local REGULAR = "/usr/java/lib/fonts/Amazon-Ember-Regular.ttf"
local BOLD = "/usr/java/lib/fonts/Amazon-Ember-Bold.ttf"

local LEFT = 50
local PAGE_FILE = "/mnt/us/page"


--------------------------------------------------
-- Settings from /mnt/us/.env
-- (loaded by start_train_display.sh, see .env.example)
--------------------------------------------------

local function env(name, default)
    local value = os.getenv(name)

    if value == nil or value == "" then
        if default ~= nil then
            return default
        end
        error("Missing setting in .env: " .. name)
    end

    return value
end

local DARWIN_API = env("DARWIN_API")
local MAPBOX_API = env("MAPBOX_API")

local HOME = {
    longitude = tonumber(env("HOME_LON")),
    latitude = tonumber(env("HOME_LAT"))
}

local function load_station(code)
    return {
        name = env(code .. "_NAME", code),
        code = code,
        longitude = tonumber(env(code .. "_LON")),
        latitude = tonumber(env(code .. "_LAT"))
    }
end

local function load_page(number)
    local stations = {}

    for code in env("PAGE" .. number .. "_STATIONS"):gmatch("[^,%s]+") do
        table.insert(stations, load_station(code))
    end

    return {
        destination = env("PAGE" .. number .. "_DESTINATION"),
        stations = stations
    }
end

local PAGES = {
    [1] = load_page(1),
    [2] = load_page(2)
}


--------------------------------------------------
-- Basic helpers
--------------------------------------------------

local function text(y, size, value, bold)
    local cmd = string.format(
        '%s -t regular="%s",bold="%s",px=%d,top=%d,left=%d "%s"',
        FBINK,
        REGULAR,
        BOLD,
        size,
        y,
        LEFT,
        value
    )

    os.execute(cmd)
end


local function curl(url, headers)
    local command = 'curl -s '

    if headers then
        for _, header in ipairs(headers) do
            command = command .. '-H "' .. header .. '" '
        end
    end

    command = command .. '"' .. url .. '"'

    local handle = io.popen(command)
    local response = handle:read("*a")
    handle:close()

    return response
end


--------------------------------------------------
-- Page
--------------------------------------------------

local function get_page()
    local f = io.open(PAGE_FILE, "r")

    if not f then
        return 1
    end

    local value = f:read("*a")
    f:close()

    if value == "2" then
        return 2
    end

    return 1
end


--------------------------------------------------
-- Trains
--------------------------------------------------

local function get_trains(station_code, destination_name)
    local url =
        "https://api1.raildata.org.uk/1010-live-departure-board-dep1_2/" ..
        "LDBWS/api/20220120/GetDepartureBoard/" ..
        station_code ..
        "?numRows=20"

    local response = curl(url, {
        "x-apikey: " .. DARWIN_API
    })

    local ok, data = pcall(JSON.decode, response)

    if not ok or not data.trainServices then
        return {}
    end

    local trains = {}

    for _, service in ipairs(data.trainServices) do
        if service.destination
            and service.destination[1]
            and service.destination[1].locationName == destination_name
        then
            table.insert(trains, {
                time = service.std or "--:--",
                status = service.etd or "On time"
            })

            if #trains == 4 then
                break
            end
        end
    end

    return trains
end


--------------------------------------------------
-- Driving time
--------------------------------------------------

local function get_driving_time(station)
    local coordinates =
        HOME.longitude .. "," .. HOME.latitude ..
        ";" ..
        station.longitude .. "," .. station.latitude

    local url =
        "https://api.mapbox.com/directions/v5/mapbox/driving-traffic/" ..
        coordinates ..
        "?access_token=" .. MAPBOX_API ..
        "&overview=false" ..
        "&depart_at=now"

    local response = curl(url)

    local ok, data = pcall(JSON.decode, response)

    if not ok or not data.routes or not data.routes[1] then
        return nil
    end

    return math.floor(data.routes[1].duration / 60 + 0.5)
end


--------------------------------------------------
-- Weather
--------------------------------------------------

local function get_weather()
    local url =
        "https://api.open-meteo.com/v1/forecast" ..
        "?latitude=" .. HOME.latitude ..
        "&longitude=" .. HOME.longitude ..
        "&current=temperature_2m,weather_code,is_day" ..
        "&temperature_unit=celsius"

    local response = curl(url)

    local ok, data = pcall(JSON.decode, response)

    if not ok or not data.current then
        return nil
    end

    return {
        temperature = math.floor(data.current.temperature_2m + 0.5),
        weather_code = data.current.weather_code
    }
end


local function weather_description(code)
    if code == 0 then
        return "Clear"
    elseif code <= 3 then
        return "Cloudy"
    elseif code <= 48 then
        return "Foggy"
    elseif code <= 57 then
        return "Drizzle"
    elseif code <= 67 then
        return "Rain"
    elseif code <= 77 then
        return "Snow"
    elseif code <= 82 then
        return "Rain showers"
    elseif code <= 86 then
        return "Snow showers"
    else
        return "Thunderstorm"
    end
end


--------------------------------------------------
-- Date / time
--------------------------------------------------

local function get_datetime()
    return os.date("%A %d %B"), os.date("%H:%M")
end


--------------------------------------------------
-- Draw one station
--------------------------------------------------

local function draw_station(station, trains, driving, destination, title_y, driving_y, header_y, first_train_y)
    text(title_y, 50, station.name, true)

    if driving then
        text(
            driving_y,
            34,
            "Driving: " .. driving .. " min",
            false
        )
    else
        text(
            driving_y,
            34,
            "Driving: unavailable",
            false
        )
    end

    text(
        header_y,
        30,
        "TIME        DESTINATION        STATUS",
        true
    )

    local y = first_train_y

    for _, train in ipairs(trains) do
        text(
            y,
            36,
            train.time .. "       " .. destination .. "    " .. train.status,
            false
        )

        y = y + 60
    end
end


--------------------------------------------------
-- Draw page
--------------------------------------------------

local function draw_page(page_number)
    local page = PAGES[page_number]

    local date_text, time_text = get_datetime()
    local weather = get_weather()

    local station_data = {}

    for _, station in ipairs(page.stations) do
        local trains = get_trains(
            station.code,
            page.destination
        )

        local driving = get_driving_time(station)

        table.insert(station_data, {
            station = station,
            trains = trains,
            driving = driving
        })
    end

    -- Header
    text(40, 64, "TRAIN DEPARTURES", true)
    text(130, 36, date_text, false)
    text(180, 36, time_text, false)

    if weather then
        text(
            230,
            34,
            weather.temperature .. " C   " ..
            weather_description(weather.weather_code),
            false
        )
    else
        text(230, 34, "Weather unavailable", false)
    end

    -- First station
    draw_station(
        station_data[1].station,
        station_data[1].trains,
        station_data[1].driving,
        page.destination,
        300,
        365,
        430,
        485
    )

    -- Second station
    draw_station(
        station_data[2].station,
        station_data[2].trains,
        station_data[2].driving,
        page.destination,
        770,
        835,
        900,
        955
    )

    -- Bottom information
    text(1230, 28, "Updated " .. time_text, false)

    local other_page = PAGES[page_number == 1 and 2 or 1]
    text(1320, 28, "Tap here for " .. other_page.destination, false)
end


--------------------------------------------------
-- Main loop
--------------------------------------------------

local current_page = get_page()
local last_refresh = 0

while true do
    local page = get_page()
    local now = os.time()

    -- Page changed
    if page ~= current_page then
        print("Page changed:", current_page, "->", page)

        -- Clear immediately before making API requests
        os.execute(FBINK .. " -c")

        draw_page(page)

        current_page = page
        last_refresh = now

    -- Normal 5-minute refresh
    elseif now - last_refresh >= 300 then
        print("Refreshing page:", page)

        -- Clear immediately before making API requests
        os.execute(FBINK .. " -c")

        draw_page(page)

        last_refresh = now
    end

    os.execute("sleep 1")
end
