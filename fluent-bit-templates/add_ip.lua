function get_ec2_ip()
    local handle = io.popen("curl -s http://169.254.169.254/latest/meta-data/local-ipv4")
    local ip = handle:read("*a")
    handle:close()
    ip = ip:match("^%s*(.-)%s*$")
    return ip
end

function add_ip(tag, timestamp, record)
    local ip = get_ec2_ip()
    if ip then
        record["ip"] = ip
    end
    return 1, timestamp, record
end