-- Function to get an IMDSv2 session token
function get_imds_token()
    local handle = io.popen("curl -s -X PUT -H 'X-aws-ec2-metadata-token-ttl-seconds: 21600' http://169.254.169.254/latest/api/token")
    local token = handle:read("*a")
    handle:close()
    token = token:match("^%s*(.-)%s*$")
    return token
end

-- Function to get the EC2 instance's local IP address using IMDSv2
function get_ec2_ip()
    local token = get_imds_token()
    if not token then
        return nil
    end
    local handle = io.popen("curl -s -H 'X-aws-ec2-metadata-token: " .. token .. "' http://169.254.169.254/latest/meta-data/local-ipv4")
    local ip = handle:read("*a")
    handle:close()
    ip = ip:match("^%s*(.-)%s*$")
    return ip
end

-- Function to add the IP address to the log record
function add_ip(tag, timestamp, record)
    local ip = get_ec2_ip()
    if ip then
        record["ip"] = ip
    end
    return 1, timestamp, record
end
