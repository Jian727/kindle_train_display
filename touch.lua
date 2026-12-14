local EVENT = "/dev/input/event1"
local PAGE_FILE = "/mnt/us/page"

local f = assert(io.open(EVENT, "rb"))

local page_file = io.open(PAGE_FILE, "r")
local page = 1

if page_file then
    local value = page_file:read("*a")
    page_file:close()

    if value == "2" then
        page = 2
    end
end

local function save_page()
    local f = assert(io.open(PAGE_FILE, "w"))
    f:write(tostring(page))
    f:close()
end

local x = nil
local y = nil
local touching = false

save_page()

print("Touchscreen page switcher started.")
print("Current page:", page)

while true do
    local data = f:read(16)

    if data and #data == 16 then
        local type = string.byte(data, 9) +
                     string.byte(data, 10) * 256

        local code = string.byte(data, 11) +
                     string.byte(data, 12) * 256

        local b1 = string.byte(data, 13)
        local b2 = string.byte(data, 14)
        local b3 = string.byte(data, 15)
        local b4 = string.byte(data, 16)

        local value = b1 +
                      b2 * 256 +
                      b3 * 65536 +
                      b4 * 16777216

        if value >= 2147483648 then
            value = value - 4294967296
        end

        if type == 3 and code == 53 then
            x = value

        elseif type == 3 and code == 54 then
            y = value

        elseif type == 3 and code == 57 then
            if value >= 0 then
                touching = true
            elseif touching then
                if x and y and y >= 1250 then
                    if page == 1 then
                        page = 2
                    else
                        page = 1
                    end

                    save_page()

                    print("Switched to page:", page)
                    print("Tap:", x, y)
                end

                touching = false
            end
        end
    end
end
