function split_client_ip(tag, timestamp, record)
    local client_ip = record["client_ip"]
    if client_ip then
        -- Split the client_ip field into individual IPs
        local ip_list = {}
        local index = 1

        for ip in string.gmatch(client_ip, '([^, ]+)') do
            -- Trim leading/trailing whitespace from each IP
            ip = ip:gsub("^%s*(.-)%s*$", "%1")
            table.insert(ip_list, ip)
            record["server" .. index] = ip
            index = index + 1
        end

        -- Add a new field with the total number of servers/proxies
        record["server_count"] = #ip_list
    end
    return 1, timestamp, record
end